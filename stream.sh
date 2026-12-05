#!/bin/bash
set +m

# ═══════════════════════════════════════════════════
#  DRB7H Broadcast — LEGENDARY V26 (Purple & Gold)
# ═══════════════════════════════════════════════════

STREAMER="DRB7H"
TITLE_AR="بث كرفان دربحه"
UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"

RESTREAM_KEY="${RESTREAM_KEY:-re_12688978_event4bf619a154df42af8e26e9da0d357d80}"
[ -z "$RESTREAM_KEY" ] && { echo "❌ مفتاح Restream فارغ"; exit 1; }

RESTREAM_URL="rtmp://live.restream.io/live/$RESTREAM_KEY"
WORKDIR="/tmp/standby_drb7h"
mkdir -p "$WORKDIR"

# ⬇️⬇️⬇️ مدة الانتظار (1800 ثانية = 30 دقيقة) ⬇️⬇️⬇️
MAX_OFFLINE=1800 

# ═══════════════════════════════════════════════════
#  1. تصميم شاشة الانتظار (الأسطورة - بنفسجي وذهبي)
# ═══════════════════════════════════════════════════
if [ ! -f "$WORKDIR/standby.png" ]; then
    echo "🎨 تصميم شاشة الانتظار (الأسطورة)..."
    cat > /tmp/make_ui.py <<'PYEOF'
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import os
import arabic_reshaper
from bidi.algorithm import get_display

W, H = 1920, 1080
WORKDIR = os.environ["WORKDIR"]
FONT_AR = os.path.expanduser("~/.fonts/Changa-Bold.ttf")
FONT_EN = os.path.expanduser("~/.fonts/Orbitron-Bold.ttf")
TITLE = os.environ.get("TITLE_AR", "بث كرفان دربحه")
STREAMER = os.environ.get("STREAMER", "DRB7H")

def ar(text):
    return get_display(arabic_reshaper.reshape(text))

def load_font(path, size):
    try:
        return ImageFont.truetype(path, size)
    except:
        return ImageFont.load_default()

# خلفية بنفسجية غامقة جداً
bg = Image.new("RGB", (W, H), (15, 0, 25))

# توهج ذهبي فخم في الزوايا
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse([-200, -200, 500, 500], fill=(255, 215, 0, 50)) 
gd.ellipse([W-500, H-500, W+200, H+200], fill=(255, 215, 0, 50)) 
glow = glow.filter(ImageFilter.GaussianBlur(300))
bg = bg.convert("RGBA")
bg = Image.alpha_composite(bg, glow)

# شبكة خفيفة تعطي طابع التكنولوجيا
grid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
gd = ImageDraw.Draw(grid)
for x in range(0, W, 100): gd.line([(x,0),(x,H)], fill=(255, 215, 0, 6), width=1)
for y in range(0, H, 100): gd.line([(0,y),(W,y)], fill=(255, 215, 0, 6), width=1)
bg = Image.alpha_composite(bg, grid)

d = ImageDraw.Draw(bg)
center_x = W // 2

# اسم الستريمر (ذهبي لامع)
font_streamer = load_font(FONT_EN, 160)
d.text((center_x, H//2 - 100), STREAMER, font=font_streamer, fill=(255, 215, 0), anchor="mm")

# العنوان العربي (أبيض ناصع)
font_title = load_font(FONT_AR, 70)
d.text((center_x, H//2 + 50), ar(TITLE), font=font_title, fill=(255, 255, 255), anchor="mm")

# رسالة الانتظار (بنفسجي فاتح)
font_sub = load_font(FONT_AR, 50)
d.text((center_x, H//2 + 150), ar("جاري انتظار عودة البث..."), font=font_sub, fill=(200, 150, 255), anchor="mm")

bg.convert("RGB").save(f"{WORKDIR}/standby.png")
PYEOF
    WORKDIR="$WORKDIR" STREAMER="$STREAMER" TITLE_AR="$TITLE_AR" python3 /tmp/make_ui.py
fi

# ═══════════════════════════════════════════════════
#  منطق التشغيل (State Machine)
# ═══════════════════════════════════════════════════
OLD_RUNS=$(gh run list --workflow="main.yml" --status=in_progress --json databaseId --jq '.[].databaseId' 2>/dev/null | awk -v m="$GITHUB_RUN_ID" '$1 != m')
if [ -n "$OLD_RUNS" ]; then
    for R in $OLD_RUNS; do timeout 10 gh run cancel "$R" 2>/dev/null || true; done
    sleep 3
fi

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
    pkill -f "kick.com/$STREAMER" 2>/dev/null
}

start_live() {
    echo "🔴 بث مباشر: $STREAMER (Zero-CPU Legendary Copy)"
    (
        streamlink --http-header "User-Agent=$UA" "https://kick.com/$STREAMER" best --stdout 2>/dev/null | \
        ffmpeg -hide_banner -loglevel warning -nostdin \
            -thread_queue_size 512 -fflags +genpts+discardcorrupt -err_detect ignore_err \
            -i pipe:0 -c:v copy -c:a aac -b:a 160k -ar 44100 -ac 2 \
            -max_muxing_queue_size 4096 -flvflags no_duration_filesize \
            -f flv "$RESTREAM_URL"
    ) >/dev/null 2>&1 &
    CURRENT_PID=$!
}

start_standby() {
    local REMAINING=$1
    echo "⏳ شاشة انتظار (متبقي: $REMAINING ثانية)..."
    ffmpeg -hide_banner -loglevel warning -nostdin \
        -re -loop 1 -i "$WORKDIR/standby.png" \
        -f lavfi -i "anullsrc=r=44100:cl=stereo" \
        -vf "drawtext=fontfile=$HOME/.fonts/Orbitron-Bold.ttf:text='%{eif\:floor(${REMAINING}-t)/60\:d\:2}\:%{eif\:mod(${REMAINING}-t\,60)\:d\:2}':x=(w-text_w)/2:y=h-250:fontsize=100:fontcolor=#FFD700:box=1:boxcolor=black@0.5:boxborderw=20" \
        -c:v libx264 -preset ultrafast -tune zerolatency -threads 1 -pix_fmt yuv420p -g 60 -r 30 \
        -c:a aac -b:a 128k -ar 44100 -ac 2 \
        -t "$REMAINING" -f flv "$RESTREAM_URL" >/dev/null 2>&1 &
    CURRENT_PID=$!
}

echo "🚀 بدء المراقبة (الأسطورة)..."
trap 'kill_stream; exit 0' INT TERM

# التعديل الجوهري: تشغيل شاشة الانتظار فوراً عند بداية السكربت
OFFLINE_START=$(date +%s)
MODE="STANDBY"
start_standby "$MAX_OFFLINE"

while true; do
    NOW=$(date +%s)
    IS_LIVE=$(curl -s -m 5 -A "$UA" "https://kick.com/api/v2/channels/$STREAMER" | grep -o '"is_live":true')

    if [ -n "$IS_LIVE" ]; then
        # الستريمر يبث حالياً
        OFFLINE_START=0
        if [ "$MODE" != "LIVE" ]; then
            kill_stream
            start_live
            MODE="LIVE"
            echo "🟢 الستريمر متصل! تحويل للبث المباشر..."
        elif ! kill -0 "$CURRENT_PID" 2>/dev/null; then
            start_live 
        fi
        sleep 5
    else
        # الستريمر طافي
        if [ "$MODE" = "LIVE" ]; then
            # كان يبث وطفى -> نبدأ العداد من جديد
            OFFLINE_START=$NOW
            kill_stream
            start_standby "$MAX_OFFLINE"
            MODE="STANDBY"
            echo "📴 طفى البث! بدء عداد الـ 30 دقيقة..."
        elif [ "$MODE" = "STANDBY" ]; then
            ELAPSED=$((NOW - OFFLINE_START))
            REMAINING=$((MAX_OFFLINE - ELAPSED))
            
            if [ "$REMAINING" -le 0 ]; then
                # انتهى الوقت -> قطع الإرسال
                kill_stream
                MODE="DEAD"
                echo "🛑 انتهت الـ 30 دقيقة. تم قطع الإرسال."
            elif ! kill -0 "$CURRENT_PID" 2>/dev/null; then
                start_standby "$REMAINING" 
            fi
        elif [ "$MODE" = "DEAD" ]; then
            # نسكت تماماً ولا نرسل شي لريستريم لحد ما يرجع يبث
            sleep 10
        fi
        sleep 10
    fi
done
