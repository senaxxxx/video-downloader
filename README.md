# video-downloader

One-click browser bookmarklets (**`save-mp4`** and **`save-gif`**) to download videos as MP4 or convert them to GIF directly from your bookmarks bar—no copy-pasting URLs—powered by `yt-dlp` and `ffmpeg` on **Windows** and **macOS**.

## Features
- **One-click MP4 & GIF downloads:** Custom-icon **`save-mp4`** and **`save-gif`** bookmarks right on your bookmarks bar.
- **Smart resolution cap:** Downloads videos at their native resolution up to **1080p** (automatically caps 2K/4K sources to 1080p).
- **Non-intrusive progress UI:** Opens a small, non-focus-stealing progress card in the bottom-right corner on Windows (and a compact corner Terminal window with macOS notification on Mac), then auto-closes when finished.
- **Simple configuration:** Customize your download folder, max resolution, playlist behavior, and GIF settings in a single `config.txt` file.

---

## Setup

### 1. Install Dependencies & Protocol Handler

**Windows**
1. Install `yt-dlp` and `ffmpeg`:
   ```powershell
   winget install yt-dlp.yt-dlp Gyan.FFmpeg
   ```
2. Double-click `windows\install-windows.bat`.

**macOS**
1. Install `yt-dlp` and `ffmpeg`:
   ```bash
   brew install yt-dlp ffmpeg
   ```
2. Run the setup script:
   ```bash
   chmod +x mac/install-mac.sh && ./mac/install-mac.sh
   ```

### 2. Add the Bookmarks (`save-mp4` & `save-gif` with Custom Icons)

Browsers display a blank globe icon for dragged `javascript:` links. Importing the included **`bookmarks.html`** gives both bookmarks their custom blue & purple icons automatically:

1. Open your browser's **Bookmark Manager** (**Windows:** `Ctrl + Shift + O`, **macOS:** `Cmd + Option + B`).
2. Click the top-right `⋮` menu → **Import bookmarks** and select **`bookmarks.html`** from this repository.
3. Drag **`save-mp4`** and **`save-gif`** out onto your Bookmarks Bar.
4. On first use, check **"Always allow"** when your browser prompts to open the protocol handler.

> You can also open `browser-buttons.html` for a guided setup page with a one-click `bookmarks.html` download button.

---

## Configuration

* **Windows:** `%USERPROFILE%\.video-downloader\config.txt` (or click **Settings** on the corner progress card)
* **macOS:** `~/.video-downloader/config.txt`

Example `config.txt`:
```ini
DOWNLOAD_DIR=D:\Videos
MAX_SIDE=1920
NO_PLAYLIST=true
GIF_FPS=15
GIF_MAX_WIDTH=640
```

## Uninstall
- **Windows:** Run `windows\uninstall-windows.bat`
- **macOS:** Run `./mac/uninstall-mac.sh`
