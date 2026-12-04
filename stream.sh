#!/bin/bash
set +m

# ═══════════════════════════════════════════════════
#  SXB Broadcast — V22 (Lightweight Copy + Infinite Timer)
# ═══════════════════════════════════════════════════

STREAMER="DRB7H"
UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"

RESTREAM_KEY="${RESTREAM_KEY:-re_12688978_event4bf619a154df42af8e26e9da0d357d80}"
[ -z "$RESTREAM_KEY" ] && { echo "❌ مفتاح Restream فارغ"; exit 1; }

RESTREAM_URL="rtmp://live.restream.io/live/$RESTREAM_KEY"
WORKDIR="/tmp/standby_sxb"
mkdir -p "$WORKDIR"

# ═══════════════════════════════════════════════════
#  1. توليد صورة شاشة التوقف
# ═══════════════════════════════════════════════════
if [ ! -f "$WORKDIR/offline.png" ]; then
    echo "🎨 تصميم شاشة التوقف..."
    cat > /tmp/make_offline.py <<'PYEOF'
from PIL import Image, ImageDraw, ImageFont
import os
import arabic_reshaper
from bidi.algorithm import get_display

W, H = 1920, 1080
WORKDIR = os.environ["WORKDIR"]
FONT_AR = os.path.expanduser("~/.fonts/Changa-Bold.ttf")
STREAMER = os.environ.get("STREAMER", "DRB7H")

def ar(text):
    return get_display(arabic_reshaper.reshape(text))

def load_font(path, size):
    try:
        return ImageFont.truetype(path, size)
    except:
        return ImageFont.load_default()

# خلفية داكنة
bg = Image.new("RGB", (W, H), (15, 15, 20))
d = ImageDraw.Draw(bg)

# النص الرئيسي (البث توقف من عنده)
font_main = load_font(FONT_AR, 100)
text_main = ar("البث توقف من عنده")
d.text((W//2, H//2 - 150), text_main, font=font_main, fill=(255, 255, 255), anchor="mm")

# اسم الستريمر (اختياري، تحت النص بشوي)
font_sub = load_font(FONT_AR, 60)
text_sub = ar(f"الستريمر: {STREAMER}")
d.text((W//2, H//2 - 30), text_sub, font=font_sub, fill=(200, 200, 200), anchor="mm")

# نترك مساحة فارغة تحت للعداد
bg.save(f"{WORKDIR}/offline.png")
print("Offline UI Generated!")
PYEOF

    WORKDIR="$WORKDIR" STREAMER="$STREAMER" python3 /tmp/make_offline.py
fi

# ═══════════════════════════════════════════════════
#  منطق التسليم والتسلّم
# ═══════════════════════════════════════════════════
echo "🔍 البحث عن رنات قديمة شغالة..."
OLD_RUNS=$(gh run list --workflow="main.yml" --status=in_progress --json databaseId --jq '.[].databaseId' 2>/dev/null | awk -v m="$GITHUB_RUN_ID" '$1 != m')

if [ -n "$OLD_RUNS" ]; then
    for R in $OLD_RUNS; do
        timeout 10 gh run cancel "$R" 2>/dev/null || true
    done
    echo "⏳ انتظار 3 ثوانٍ لتحرير اتصال Restream..."
    sleep 3
fi

# ═══════════════════════════════════════════════════
#  دوال البث الخفيفة
# ═══════════════════════════════════════════════════
CURRENT_PID=""

kill_stream() {
    if [ -n "$CURRENT_PID" ]; then
        kill -TERM "$CURRENT_PID" 2>/dev/null
        sleep 1
        kill -KILL "$CURRENT_PID" 2>/dev/null
        wait "$CURRENT_PID" 2>/dev/null
        CURRENT_PID=""
    fi
    pkill -P $$ 2>/dev/null
}

start_live() {
    echo "🔴 بث مباشر: $STREAMER (Zero-CPU Copy)"
    (
        streamlink --http-header "User-Agent=$UA" "https://kick.com/$STREAMER" best --stdout 2>/dev/null | \
        ffmpeg -hide_banner -loglevel warning -nostdin \
            -thread_queue_size 512 \
            -fflags +genpts+discardcorrupt \
            -err_detect ignore_err \
            -i pipe:0 \
            -c:v copy \
            -c:a aac -b:a 160k -ar 44100 -ac 2 \
            -f flv "$RESTREAM_URL"
    ) >/dev/null 2>&1 &
    CURRENT_PID=$!
}

start_offline() {
    echo "⏳ البث متوقف (عداد لا نهائي)..."
    # eif\:pts\:hms تحسب الوقت المنقضي وتطبعه بصيغة ساعات:دقائق:ثواني
    ffmpeg -hide_banner -loglevel warning -nostdin \
        -re -loop 1 -i "$WORKDIR/offline.png" \
        -f lavfi -i "anullsrc=r=44100:cl=stereo" \
        -vf "drawtext=fontfile=$HOME/.fonts/Orbitron-Bold.ttf:text='%{pts\:hms}':fontcolor=red:fontsize=120:x=(w-text_w)/2:y=(h-text_h)/2+100" \
        -c:v libx264 -preset ultrafast -tune zerolatency -threads 1 -pix_fmt yuv420p -g 30 -r 30 \
        -c:a aac -b:a 128k -ar 44100 -ac 2 \
        -t 21600 -f flv "$RESTREAM_URL" >/dev/null 2>&1 &
    CURRENT_PID=$!
}

# ═══════════════════════════════════════════════════
#  الحلقة الرئيسية
# ═══════════════════════════════════════════════════
echo "🚀 بدء المراقبة..."

MODE=""
trap 'kill_stream; exit 0' INT TERM

while true; do
    # فحص حالة الستريمر عبر API كيك (أسرع وأخف)
    IS_LIVE=$(curl -s -m 5 -A "$UA" "https://kick.com/api/v2/channels/$STREAMER" | grep -o '"is_live":true')

    if [ -n "$IS_LIVE" ]; then
        if [ "$MODE" != "LIVE" ]; then
            kill_stream
            start_live
            MODE="LIVE"
        elif ! kill -0 "$CURRENT_PID" 2>/dev/null; then
            echo "⚠️ انقطع البث المباشر، إعادة المحاولة..."
            start_live
        fi
        sleep 5
    else
        if [ "$MODE" != "OFFLINE" ]; then
            kill_stream
            start_offline
            MODE="OFFLINE"
        elif ! kill -0 "$CURRENT_PID" 2>/dev/null; then
            echo "⚠️ توقفت شاشة الانتظار، إعادة التشغيل..."
            start_offline
        fi
        sleep 10
    fi
done
