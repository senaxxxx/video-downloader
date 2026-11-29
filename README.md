# video-downloader

One-click **`save-mp4`** and **`save-gif`** browser bookmarks to download videos and GIFs from any site without copy-pasting URLs (powered by `yt-dlp` + `ffmpeg`, for Windows & macOS).

## Setup (2 Steps)

### 1. Run the Installer
* **Windows:** Double-click **`install-windows.bat`**
* **macOS:** Run `chmod +x install-mac.sh && ./install-mac.sh`

*(Automatically installs `yt-dlp` & `ffmpeg` if missing and registers the local download handler.)*

### 2. Add the Bookmarks (`save-mp4` & `save-gif`)
1. Open your browser's **Bookmark Manager** (**Windows:** `Ctrl + Shift + O`, **macOS:** `Cmd + Option + B`).
2. Click the top-right `⋮` menu → **Import bookmarks** → select **`bookmarks.html`**.
3. Drag **`save-mp4`** and **`save-gif`** onto your Bookmarks Bar.

---

## Usage
Open any video page and click **`save-mp4`** or **`save-gif`** on your Bookmarks Bar.
* Videos download at native quality (capped at **1080p** for 2K/4K sources) via a small non-intrusive corner progress card.
* Default folder: `%USERPROFILE%\Videos\video-downloader` (Windows) or `~/Movies/video-downloader` (macOS).
* Settings: `%USERPROFILE%\.video-downloader\config.txt` (Windows) or `~/.video-downloader/config.txt` (macOS).

## Project Structure
```text
video-downloader/
├── install-windows.bat   # Windows installer
├── install-mac.sh        # macOS installer
├── bookmarks.html        # Custom-icon save-mp4 & save-gif bookmarks
└── src/                  # Internal scripts, default config & uninstallers
```

## Uninstall
* **Windows:** Run `src\uninstall-windows.bat`
* **macOS:** Run `./src/uninstall-mac.sh`
