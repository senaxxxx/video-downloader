#!/bin/bash
set -euo pipefail

rm -rf "$HOME/Applications/YTDLPQuick.app"
rm -f "$HOME/.ytdlp-quick/launch.sh" "$HOME/.ytdlp-quick/run-download.sh"

echo "[OK] Kaldirildi. (Ayar dosyaniz ~/.ytdlp-quick/config.txt korundu.)"
