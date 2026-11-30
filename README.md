# video-downloader

One-click browser extension & local downloader that automatically saves videos as **MP4** and GIFs as **GIF** directly to your **Downloads** folder—powered by `yt-dlp` and `ffmpeg` (Windows & macOS).

## Project Structure
```text
video-downloader/
├── windows/        # Windows installer, uninstaller, handler & default config
├── mac/            # macOS installer, uninstaller & default config
├── extension/      # Browser extension (Chrome, Edge, Brave, Arc, Opera)
└── README.md
```

## Setup (3 Steps)

### 1. Download
Download or clone this repository into a permanent folder you won't delete (e.g. `Documents\video-downloader`), since the browser loads the unpacked extension from the `extension/` folder.

### 2. Run the Installer
* **Windows:** Double-click `windows\install.bat`
* **macOS:** Run `chmod +x mac/install.sh && ./mac/install.sh`

*(Automatically detects existing `yt-dlp` & `ffmpeg` installations and prompts before installing anything missing.)*

### 3. Load the Browser Extension
1. Open **`chrome://extensions`** *(or `edge://extensions` / `brave://extensions`)*.
2. Enable **Developer mode** (top-right).
3. Click **Load unpacked** and select the **`extension`** folder.
4. Pin **video-downloader** to your toolbar.

---

## Usage
Open any video or GIF page and **click the toolbar icon once** *(or right-click → **Download video / GIF**, or press `Alt + Shift + D`)*:
* **Automatic format detection:** Regular videos save as **MP4** (native resolution up to **1080p**); direct `.gif` links, Tenor/Giphy pages, and short silent GIF clips (like X/Twitter & Reddit GIFs) automatically save as **GIF**.
* **Non-intrusive progress:** A small corner progress card shows status and auto-closes when finished.
* On first click, check **"Always allow"** when your browser asks permission to open `video-downloader`.

### Defaults & Settings
* **Downloads folder:** `%USERPROFILE%\Downloads` (Windows) or `~/Downloads` (macOS)
* **Config file:** `%USERPROFILE%\.video-downloader\config.txt` (Windows) or `~/.video-downloader/config.txt` (macOS)

## Uninstall
* **Windows:** Run `windows\uninstall.bat`
* **macOS:** Run `./mac/uninstall.sh`
* **Browser:** Remove **video-downloader** from `chrome://extensions`
