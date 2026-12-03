#!/bin/bash
set +m

# ═══════════════════════════════════════════════════
#  SXB Broadcast — Infinite Handoff (3s Gap)
# ═══════════════════════════════════════════════════

STREAMER="w1pey"
TITLE_AR="بث  ريسبكت "
SUBTITLE_AR="تكبيس عشان البث يستمر وما ينحضر"
LOGO_URL="https://h.top4top.io/p_3966xt60d0.png"
UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"

RESTREAM_KEY="${RESTREAM_KEY:-re_12688978_event4bf619a154df42af8e26e9da0d357d80}"
[ -z "$RESTREAM_KEY" ] && { echo "❌ مفتاح Restream فارغ"; exit 1; }

RESTREAM_URL="rtmp://live.restream.io/live/$RESTREAM_KEY"
WORKDIR="/tmp/standby_sxb"
mkdir -p "$WORKDIR"

# ═══════════════════════════════════════════════════
#  ⭐ إعدادات النص العلوي (Overlay Text)
# ═══════════════════════════════════════════════════
OVERLAY_MODE="B"                  # A = يظهر النص | B = ما يظهر أبداً
OVERLAY_TEXT="فولو وشير لاهنتو"   # النص اللي يطلع فوق البث
OVERLAY_COLOR="white"             # اللون
OVERLAY_FONT_SIZE="60"            # حجم الخط
OVERLAY_INTERVAL_MIN="5"          # كل كم دقيقة يظهر
OVERLAY_DURATION_SEC="10"         # كم ثانية يظل ظاهر (0 = يظهر دائماً)
OVERLAY_Y_POS="80"                # المسافة من أعلى الشاشة

build_overlay_filter() {
    [ "$OVERLAY_MODE" = "A" ] || { echo ""; return; }

    local enable="1"
    if [ "${OVERLAY_DURATION_SEC:-0}" -gt 0 ] 2>/dev/null; then
        local interval_s=$(( ${OVERLAY_INTERVAL_MIN:-5} * 60 ))
        enable="lt(mod(t,${interval_s}),${OVERLAY_DURATION_SEC})"
    fi

    local tf="$WORKDIR/overlay.txt"
    printf '%s' "$OVERLAY_TEXT" > "$tf"

    echo "drawtext=fontfile=$HOME/.fonts/Cairo-var.ttf:textfile='$tf':fontcolor=${OVERLAY_COLOR:-white}:fontsize=${OVERLAY_FONT_SIZE:-60}:x=(w-text_w)/2:y=${OVERLAY_Y_POS:-80}:borderw=3:bordercolor=black@0.8:shadowx=2:shadowy=2:shadowcolor=black@0.6:enable='$enable'"
}

# 1. توليد شاشة الانتظار (الاستايل الجديد)
if [ ! -f "$WORKDIR/standby.ts" ]; then
    echo "🎨 تصميم شاشة الانتظار (Gaming Neon Style)..."
    cat > /tmp/make_ui.py <<'PYEOF'
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import urllib.request, io, os

W, H = 1920, 1080
WORKDIR = os.environ["WORKDIR"]
FONT_AR = os.path.expanduser("~/.fonts/Cairo-var.ttf")
FONT_EN = os.path.expanduser("~/.fonts/Orbitron-var.ttf")
TITLE = os.environ.get("TITLE_AR", "توقف البث")
SUBTITLE = os.environ.get("SUBTITLE_AR", "جاري الانتظار...")
STREAMER = os.environ.get("STREAMER", "ABO8ALYY")
LOGO_URL = os.environ.get("LOGO_URL", "https://h.top4top.io/p_3966xt60d0.png")

def load_font(path, size, weight=700):
    try:
        font = ImageFont.truetype(path, size)
        axes = font.get_variation_axes()
        if len(axes) == 1: font.set_variation_by_axes([weight])
        elif len(axes) == 2: font.set_variation_by_axes([0, weight])
        return font
    except: return ImageFont.load_default()

# 1. الخلفية: أسود ورمادي غامق
bg = Image.new("RGB", (W, H), (10, 10, 15))
d = ImageDraw.Draw(bg)

# 2. البنفسجي المتدرج (النيون) في الأسفل واليمين
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
# التدرج الغامق
gd.ellipse([W - 1400, H - 1400, W + 400, H + 400], fill=(80, 0, 150, 220))
# التدرج الفاتح المضيء
gd.ellipse([W - 700, H - 700, W + 200, H + 200], fill=(180, 70, 255, 255))
glow = glow.filter(ImageFilter.GaussianBlur(280))
bg = bg.convert("RGBA")
bg = Image.alpha_composite(bg, glow)

# إضافة شبكة خفيفة (Gaming Grid)
grid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
gd = ImageDraw.Draw(grid)
for x in range(0, W, 120): gd.line([(x,0),(x,H)], fill=(255, 255, 255, 8), width=1)
for y in range(0, H, 120): gd.line([(0,y),(W,y)], fill=(255, 255, 255, 8), width=1)
bg = Image.alpha_composite(bg, grid)

# 3. النصوص (أبيض ناصع - محاذاة لليمين)
right_x = W - 180

# كلمة RESPECT
font_respect = load_font(FONT_EN, 160, 900)
t_img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ImageDraw.Draw(t_img).text((right_x, 300), "RESPECT", font=font_respect, fill=(255, 255, 255, 255), anchor="rm")
bg = Image.alpha_composite(bg, t_img.filter(ImageFilter.GaussianBlur(20)))
bg = Image.alpha_composite(bg, t_img)

# كلمة ريسبكت
font_arabic = load_font(FONT_AR, 90, 700)
ImageDraw.Draw(bg).text((right_x, 440), "ريسبكت", font=font_arabic, fill=(255, 255, 255, 255), anchor="rm")

# عنوان البث
font_title = load_font(FONT_AR, 60, 900)
ImageDraw.Draw(bg).text((right_x, 580), TITLE, font=font_title, fill=(212, 179, 255, 255), anchor="rm")

# وصف البث
font_sub = load_font(FONT_AR, 40, 500)
ImageDraw.Draw(bg).text((right_x, 660), SUBTITLE, font=font_sub, fill=(200, 200, 200, 200), anchor="rm")

# اسم الستريمر
font_streamer = load_font(FONT_EN, 100, 900)
ImageDraw.Draw(bg).text((right_x, 820), STREAMER, font=font_streamer, fill=(255, 120, 255, 255), anchor="rm")

# 4. الشعار (في المنتصف)
try:
    req = urllib.request.Request(LOGO_URL, headers={"User-Agent": "Mozilla/5.0"})
    logo = Image.open(io.BytesIO(urllib.request.urlopen(req, timeout=10).read())).convert("RGBA")
    # تصغير الشعار ليناسب التصميم
    logo = logo.resize((450, int(logo.height * (450 / logo.width))), Image.LANCZOS)
    
    # إضافة توهج بنفسجي خلف الشعار
    logo_glow = logo.filter(ImageFilter.GaussianBlur(40))
    bg.alpha_composite(logo_glow, ((W//2 - 225) + 10, (H//2 - 225) + 10))
    
    # وضع الشعار في المنتصف
    bg.alpha_composite(logo, ((W//2 - 225), (H//2 - 225)))
except Exception: pass

bg.convert("RGB").save(f"{WORKDIR}/bg.png")
PYEOF

    WORKDIR="$WORKDIR" STREAMER="$STREAMER" TITLE_AR="$TITLE_AR" SUBTITLE_AR="$SUBTITLE_AR" LOGO_URL="$LOGO_URL" python3 /tmp/make_ui.py
    ffmpeg -y -hide_banner -loglevel warning -loop 1 -framerate 60 -i "$WORKDIR/bg.png" \
        -f lavfi -i "anullsrc=r=44100:cl=stereo" -t 4 \
        -c:v libx264 -preset ultrafast -pix_fmt yuv420p -g 120 -r 60 \
        -c:a aac -b:a 128k -ar 44100 -ac 2 -shortest \
        -f mpegts "$WORKDIR/standby.ts"
fi

# ═══════════════════════════════════════════════════
#  منطق التسليم والتسلّم (Handoff)
# ═══════════════════════════════════════════════════
echo "🔍 البحث عن رنات قديمة شغالة..."
OLD_RUNS=$(gh run list --workflow="main.yml" --status=in_progress --json databaseId --jq '.[].databaseId' 2>/dev/null | awk -v m="$GITHUB_RUN_ID" '$1 != m')

if [ -n "$OLD_RUNS" ]; then
    echo "⚠️ يوجد رن قديم نشط: $OLD_RUNS"
    for R in $OLD_RUNS; do
        timeout 10 gh run cancel "$R" 2>/dev/null || true
    done
    echo "⏳ انتظار 3 ثوانٍ لتحرير اتصال Restream..."
    sleep 3
else
    echo "✅ لا يوجد رن قديم. بدء البث مباشرة."
fi

# ═══════════════════════════════════════════════════
#  دوال البث
# ═══════════════════════════════════════════════════
stream_live() {
    echo "🔴 بث مباشر: $STREAMER"

    local OVERLAY_FILTER
    OVERLAY_FILTER=$(build_overlay_filter)

    local v_args=(-c:v copy)

    if [ -n "$OVERLAY_FILTER" ]; then
        echo "🎨 النص العلوي مفعّل — إعادة ترميز للفيديو"
        v_args=(-vf "$OVERLAY_FILTER" -c:v libx264 -preset ultrafast -tune zerolatency \
                -crf 20 -maxrate 8000k -bufsize 16000k -pix_fmt yuv420p -g 60)
    else
        echo "⚡ النص معطّل — Zero-CPU (copy)"
    fi

    streamlink --http-header "User-Agent=$UA" "https://kick.com/$STREAMER" best --stdout 2>/dev/null | \
    ffmpeg -hide_banner -loglevel warning -nostdin \
        -thread_queue_size 512 \
        -fflags +genpts+discardcorrupt \
        -err_detect ignore_err \
        -i pipe:0 \
        "${v_args[@]}" \
        -af "volume=1.1,alimiter=limit=0.95" \
        -c:a aac -b:a 160k -ar 44100 -ac 2 \
        -max_muxing_queue_size 4096 -flvflags no_duration_filesize \
        -f flv "$RESTREAM_URL"
}

stream_standby() {
    local REMAINING=$1
    echo "⏳ إرسال شاشة الانتظار (الوقت المتبقي: $REMAINING ثانية)..."

    local OVERLAY_FILTER
    OVERLAY_FILTER=$(build_overlay_filter)

    local FULL_VF="drawtext=fontfile=$HOME/.fonts/Orbitron-var.ttf:text='%{eif\:floor(${REMAINING}-t)/60\:d\:2}\:%{eif\:mod(${REMAINING}-t\,60)\:d\:2}':x=w-tw-100:y=100:fontsize=70:fontcolor=red:box=1:boxcolor=black@0.5"

    if [ -n "$OVERLAY_FILTER" ]; then
        FULL_VF="$FULL_VF,$OVERLAY_FILTER"
    fi

    ffmpeg -hide_banner -loglevel warning -nostdin \
        -re -stream_loop -1 -i "$WORKDIR/standby.ts" \
        -vf "$FULL_VF" \
        -c:v libx264 -preset ultrafast -pix_fmt yuv420p -g 60 -r 30 -threads 1 \
        -c:a aac -b:a 128k -ar 44100 -ac 2 \
        -t "$REMAINING" -f flv "$RESTREAM_URL" >/tmp/standby.log 2>&1 &

    STANDBY_PID=$!
    echo "⏳ Standby PID: $STANDBY_PID"
}

# ═══════════════════════════════════════════════════
#  الحلقة الرئيسية
# ═══════════════════════════════════════════════════
echo "🚀 بدء المراقبة..."

OFFLINE_START=0
MAX_OFFLINE=1800
STANDBY_PID=""

while true; do
    URL=$(timeout 10 streamlink --http-header "User-Agent=$UA" "https://kick.com/$STREAMER" best --stream-url 2>/dev/null | grep -m1 "^http")

    if [ -n "$URL" ]; then
        if [ -n "$STANDBY_PID" ] && kill -0 "$STANDBY_PID" 2>/dev/null; then
            kill "$STANDBY_PID" 2>/dev/null
            wait "$STANDBY_PID" 2>/dev/null
            STANDBY_PID=""
        fi

        OFFLINE_START=0
        stream_live
        echo "⚠️ انقطع البث. إعادة الفحص بعد 5 ثواني..."
        sleep 5
    else
        if [ "$OFFLINE_START" -eq 0 ]; then
            OFFLINE_START=$(date +%s)
        fi

        NOW=$(date +%s)
        ELAPSED=$((NOW - OFFLINE_START))
        REMAINING=$((MAX_OFFLINE - ELAPSED))

        if [ "$REMAINING" -le 0 ]; then
            echo "🛑 الستريمر طافي منذ 30 دقيقة. إيقاف البث نهائياً."
            if [ -n "$STANDBY_PID" ]; then kill "$STANDBY_PID" 2>/dev/null; fi
            exit 0
        fi

        if [ -z "$STANDBY_PID" ] || ! kill -0 "$STANDBY_PID" 2>/dev/null; then
            stream_standby "$REMAINING"
        fi

        sleep 5
    fi
done
