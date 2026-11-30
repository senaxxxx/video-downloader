#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIG_DIR="$HOME/.video-downloader"
CONFIG_FILE="$CONFIG_DIR/config.txt"
APP_DIR="$HOME/Applications"
APP_PATH="$APP_DIR/VideoDownloader.app"

echo ""
echo "============================================"
echo "   video-downloader - macOS Setup"
echo "============================================"
echo ""

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

MISSING=()
if command -v yt-dlp >/dev/null 2>&1; then
  echo "[OK] yt-dlp is already installed."
else
  MISSING+=(yt-dlp)
fi

if command -v ffmpeg >/dev/null 2>&1; then
  echo "[OK] ffmpeg is already installed."
else
  MISSING+=(ffmpeg)
fi

if [ "${#MISSING[@]}" -gt 0 ]; then
  echo "[!] Missing: ${MISSING[*]}"
  if command -v brew >/dev/null 2>&1; then
    read -r -p "Install via Homebrew now? (y/N): " ANS
    if [[ "$ANS" =~ ^[Yy]$ ]]; then
      brew install "${MISSING[@]}"
    fi
  else
    echo "    Install Homebrew (https://brew.sh) and run: brew install ${MISSING[*]}"
  fi
fi

mkdir -p "$CONFIG_DIR" "$APP_DIR"

if [ ! -f "$CONFIG_FILE" ]; then
  if [ -f "$SCRIPT_DIR/config.default.txt" ]; then
    cp "$SCRIPT_DIR/config.default.txt" "$CONFIG_FILE"
  else
    cat > "$CONFIG_FILE" <<'EOF'
# video-downloader Settings
DOWNLOAD_DIR=
MAX_SIDE=1920
NO_PLAYLIST=true
GIF_FPS=15
GIF_MAX_WIDTH=640
EOF
  fi
fi

# --- Worker script that runs inside a compact Terminal window ---
cat > "$CONFIG_DIR/run-download.sh" <<'EOF'
#!/bin/bash
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

RAW_URI="${1:-}"
CONFIG_FILE="$HOME/.video-downloader/config.txt"

DOWNLOAD_DIR=""
MAX_SIDE="1920"
NO_PLAYLIST="true"
GIF_FPS="15"
GIF_MAX_WIDTH="640"

if [ -f "$CONFIG_FILE" ]; then
  while IFS='=' read -r k v; do
    k="$(echo "$k" | xargs 2>/dev/null || true)"
    [ -z "$k" ] && continue
    case "$k" in \#*) continue ;; esac
    v="$(echo "$v" | xargs 2>/dev/null || true)"
    case "$k" in
      DOWNLOAD_DIR) DOWNLOAD_DIR="$v" ;;
      MAX_SIDE) [ -n "$v" ] && MAX_SIDE="$v" ;;
      NO_PLAYLIST) [ -n "$v" ] && NO_PLAYLIST="$v" ;;
      GIF_FPS) [ -n "$v" ] && GIF_FPS="$v" ;;
      GIF_MAX_WIDTH) [ -n "$v" ] && GIF_MAX_WIDTH="$v" ;;
    esac
  done < "$CONFIG_FILE"
fi

if [ -z "$DOWNLOAD_DIR" ]; then
  DOWNLOAD_DIR="$HOME/Downloads"
else
  DOWNLOAD_DIR="${DOWNLOAD_DIR/#\~/$HOME}"
fi
mkdir -p "$DOWNLOAD_DIR"

PARSED="$(python3 - "$RAW_URI" <<'PYEOF'
import sys, urllib.parse
raw = sys.argv[1] if len(sys.argv) > 1 else ""
mode = "auto"
url = ""
if raw.startswith("ytdlp://"):
    if "?" in raw:
        qs = urllib.parse.parse_qs(raw.split("?", 1)[1].rstrip("/"))
        mode = (qs.get("mode", ["auto"])[0]).strip().lower()
        url = (qs.get("url", [""])[0]).strip()
    else:
        url = urllib.parse.unquote(raw[8:].rstrip("/")).strip()
elif raw.startswith("http://") or raw.startswith("https://"):
    url = raw.strip()
if mode not in ("auto", "mp4", "gif"):
    mode = "auto"
print(mode)
print(url)
PYEOF
)"

MODE="$(echo "$PARSED" | sed -n '1p')"
TARGET_URL="$(echo "$PARSED" | sed -n '2p')"

if ! echo "$TARGET_URL" | grep -Eq '^https?://[^[:space:]"'"'"'`]+$'; then
  echo "Error: Invalid media URL."
  read -r -p "Press Enter to close..."
  exit 1
fi

clear
echo "Downloading..."
echo "Folder: $DOWNLOAD_DIR"
echo ""

# Direct .gif URL -> save directly without re-encoding
if echo "$TARGET_URL" | grep -Eiq '\.gif(\?.*|#.*)?$'; then
  RAW_NAME="$(python3 -c 'import sys, os, urllib.parse; p=urllib.parse.unquote(urllib.parse.urlparse(sys.argv[1]).path); b=os.path.splitext(os.path.basename(p))[0] or "download"; print(b)' "$TARGET_URL")"
  OUT_GIF="$DOWNLOAD_DIR/${RAW_NAME}.gif"
  N=2
  while [ -e "$OUT_GIF" ]; do
    OUT_GIF="$DOWNLOAD_DIR/${RAW_NAME} (${N}).gif"
    N=$((N + 1))
  done

  if curl -fL -o "$OUT_GIF" "$TARGET_URL"; then
    osascript -e "display notification \"$(basename "$OUT_GIF")\" with title \"GIF Saved\"" >/dev/null 2>&1 || true
    echo "Done: $(basename "$OUT_GIF")"
    sleep 2
    exit 0
  else
    rm -f "$OUT_GIF"
    echo "GIF download failed."
    read -r -p "Press Enter to close..."
    exit 1
  fi
fi

if ! command -v yt-dlp >/dev/null 2>&1; then
  echo "Error: yt-dlp is not installed. (brew install yt-dlp ffmpeg)"
  read -r -p "Press Enter to close..."
  exit 1
fi

EXTRA_ARGS=()
if [ "$NO_PLAYLIST" != "false" ]; then
  EXTRA_ARGS+=(--no-playlist)
fi

META_FILE="$(mktemp /tmp/video-downloader-path.XXXXXX)"
trap 'rm -f "$META_FILE"' EXIT

yt-dlp \
  -f "bv*[width<=?${MAX_SIDE}][height<=?${MAX_SIDE}]+ba/b[width<=?${MAX_SIDE}][height<=?${MAX_SIDE}]/b" \
  -S "res,fps,ext:mp4:m4a,vcodec:h264" \
  --merge-output-format mp4 \
  --remux-video "webm>mp4/mkv>mp4/mov>mp4/flv>mp4" \
  -N 4 \
  --no-warnings \
  --socket-timeout 15 \
  --no-simulate \
  --print-to-file "after_move:%(filepath)s" "$META_FILE" \
  "${EXTRA_ARGS[@]}" \
  -o "$DOWNLOAD_DIR/%(title).120s.%(ext)s" \
  -- "$TARGET_URL"
STATUS=$?

if [ "$STATUS" -ne 0 ]; then
  echo ""
  echo "Download failed (exit code: $STATUS)."
  read -r -p "Press Enter to close..."
  exit "$STATUS"
fi

SRC_FILE="$(tail -n 1 "$META_FILE" 2>/dev/null || true)"
EXT_LOWER="$(echo "${SRC_FILE##*.}" | tr '[:upper:]' '[:lower:]')"

if [ "$EXT_LOWER" = "gif" ]; then
  osascript -e "display notification \"$(basename "$SRC_FILE")\" with title \"GIF Saved\"" >/dev/null 2>&1 || true
  echo "Done: $(basename "$SRC_FILE")"
  sleep 2
  exit 0
fi

# Auto-detect whether this media should be converted to GIF (GIF site or silent short clip <= 30s)
CONVERT_GIF=0
if [ "$MODE" = "gif" ]; then
  CONVERT_GIF=1
elif [ "$MODE" = "auto" ] && [ -n "$SRC_FILE" ] && [ -f "$SRC_FILE" ]; then
  if echo "$TARGET_URL" | grep -Eiq '(^https?://([^/]+\.)?(tenor\.com|giphy\.com|gfycat\.com)/)|(\.gifv(\?|#|$))'; then
    CONVERT_GIF=1
  elif command -v ffprobe >/dev/null 2>&1; then
    AUDIO_STREAMS="$(ffprobe -v error -select_streams a -show_entries stream=codec_type -of csv=p=0 "$SRC_FILE" 2>/dev/null || true)"
    DUR="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$SRC_FILE" 2>/dev/null || true)"
    if [ -z "$AUDIO_STREAMS" ] && [ -n "$DUR" ]; then
      IS_SHORT="$(python3 -c 'import sys; d=float(sys.argv[1]); print("1" if 0 < d <= 30.0 else "0")' "$DUR" 2>/dev/null || echo 0)"
      [ "$IS_SHORT" = "1" ] && CONVERT_GIF=1
    fi
  fi
fi

if [ "$CONVERT_GIF" -eq 1 ] && command -v ffmpeg >/dev/null 2>&1 && [ -f "$SRC_FILE" ]; then
  BASE_NAME="$(basename "${SRC_FILE%.*}")"
  OUT_GIF="$DOWNLOAD_DIR/${BASE_NAME}.gif"
  N=2
  while [ -e "$OUT_GIF" ]; do
    OUT_GIF="$DOWNLOAD_DIR/${BASE_NAME} (${N}).gif"
    N=$((N + 1))
  done

  echo ""
  echo "Converting to GIF..."
  if ffmpeg -y -v error -stats -i "$SRC_FILE" \
    -vf "fps=${GIF_FPS},scale='min(${GIF_MAX_WIDTH},iw)':-1:flags=lanczos,split[s0][s1];[s0]palettegen=stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=5" \
    -loop 0 "$OUT_GIF"; then
    rm -f "$SRC_FILE"
    osascript -e "display notification \"$(basename "$OUT_GIF")\" with title \"GIF Saved\"" >/dev/null 2>&1 || true
    echo "Done: $(basename "$OUT_GIF")"
    sleep 2
    exit 0
  else
    echo "GIF conversion failed (original MP4 kept)."
    read -r -p "Press Enter to close..."
    exit 1
  fi
fi

osascript -e "display notification \"$(basename "$SRC_FILE")\" with title \"MP4 Saved\"" >/dev/null 2>&1 || true
echo ""
echo "Done!"
sleep 2
exit 0
EOF
chmod +x "$CONFIG_DIR/run-download.sh"

# --- Launcher script that opens a compact corner Terminal window ---
cat > "$CONFIG_DIR/launch.sh" <<'EOF'
#!/bin/bash
RAW_URI="${1:-}"
osascript - "$RAW_URI" <<'APPLESCRIPT'
on run argv
  set theUri to item 1 of argv
  set cmd to "/bin/bash \"$HOME/.video-downloader/run-download.sh\" " & quoted form of theUri & " && exit"
  tell application "Finder"
    set screenBounds to bounds of window of desktop
    set sw to item 3 of screenBounds
    set sh to item 4 of screenBounds
  end tell
  set winW to 460
  set winH to 170
  set leftX to sw - winW - 16
  set topY to sh - winH - 60
  tell application "Terminal"
    set newTab to do script cmd
    set targetWin to first window whose tabs contains newTab
    set bounds of targetWin to {leftX, topY, leftX + winW, topY + winH}
  end tell
end run
APPLESCRIPT
EOF
chmod +x "$CONFIG_DIR/launch.sh"

# --- Build native macOS URL handler .app bundle ---
rm -rf "$APP_PATH"
TMP_AS="$(mktemp /tmp/video-downloader.XXXXXX.applescript)"
cat > "$TMP_AS" <<'EOF'
on open location this_URL
    do shell script "/bin/bash \"$HOME/.video-downloader/launch.sh\" " & quoted form of this_URL
end open location
EOF

osacompile -o "$APP_PATH" "$TMP_AS"
rm -f "$TMP_AS"

PLIST="$APP_PATH/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleIdentifier string com.local.videodownloader" "$PLIST" 2>/dev/null || \
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier com.local.videodownloader" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :LSUIElement bool true" "$PLIST" 2>/dev/null || \
  /usr/libexec/PlistBuddy -c "Set :LSUIElement true" "$PLIST"
/usr/libexec/PlistBuddy -c "Delete :CFBundleURLTypes" "$PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes array" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:0 dict" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:0:CFBundleURLName string video-downloader" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes array" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes:0 string ytdlp" "$PLIST"

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [ -x "$LSREGISTER" ]; then
  "$LSREGISTER" -f "$APP_PATH"
fi

echo ""
echo "[OK] ytdlp:// protocol registered ($APP_PATH)."
echo "[OK] Downloads folder: $HOME/Downloads"
echo "[OK] Config file:      $CONFIG_FILE"
echo ""
echo "Last step - load the browser extension:"
echo "  1. Open chrome://extensions (or edge://extensions / brave://extensions)"
echo "  2. Enable \"Developer mode\" (top-right)"
echo "  3. Click \"Load unpacked\" and select the \"extension\" folder"
echo "  4. Pin \"video-downloader\" to your toolbar"
echo ""
