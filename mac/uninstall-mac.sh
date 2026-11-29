#!/bin/bash
set -euo pipefail

rm -rf "$HOME/Applications/VideoDownloader.app"
rm -f "$HOME/.video-downloader/launch.sh" "$HOME/.video-downloader/run-download.sh"

echo "[OK] Uninstalled. (Your settings file ~/.video-downloader/config.txt was kept.)"
