# video-downloader

Tarayıcıda video izlerken **kopyala-yapıştır yapmadan**, yer imi çubuğundaki tek tıkla çalışan **`save-mp4`** ve **`save-gif`** butonlarıyla video/GIF indirmeyi sağlayan hafif bir `yt-dlp` + `ffmpeg` aracı (Windows & macOS).

## Özellikler
- **Tek tıkla MP4 ve GIF indirme:** Yer imi çubuğunda özel ikonlu `save-mp4` ve `save-gif` kısayolları.
- **Akıllı çözünürlük sınırı:** Videonun doğal çözünürlüğü korunur; 2K/4K gibi büyük videolar otomatik olarak en fazla **1080p (1K)** olacak şekilde indirilir.
- **Odak çalmayan mini ilerleme penceresi:** Windows'ta sağ alt köşede küçük bir ilerleme kartı açılır ve bitince otomatik kapanır; macOS'ta sağ altta kompakt bir Terminal penceresi çalışıp bildirim göndererek kapanır.
- **Tek dosyadan kolay ayar:** İndirme klasörü, çözünürlük sınırı ve GIF ayarları `config.txt` üzerinden değiştirilebilir.

---

## Kurulum

### 1. Gereksinimler & Protokol Kurulumu

**Windows**
1. `yt-dlp` ve `ffmpeg` kurulu olsun:
   ```powershell
   winget install yt-dlp.yt-dlp Gyan.FFmpeg
   ```
2. `windows\install-windows.bat` dosyasına çift tıkla.

**macOS**
1. `yt-dlp` ve `ffmpeg` kurulu değilse Terminal'de çalıştır:
   ```bash
   brew install yt-dlp ffmpeg
   ```
2. Kurulum script'ini çalıştır:
   ```bash
   chmod +x mac/install-mac.sh && ./mac/install-mac.sh
   ```

### 2. Tarayıcı Yer İmlerini Ekleme (`save-mp4` & `save-gif`)

**İkonlu Ekleme (Önerilen):**
Tarayıcılar sürükle-bırak edilen `javascript:` yer imlerinde ikon yerine boş küre gösterir. Özel mavi/mor ikonların görünmesi için hazır **`bookmarks.html`** dosyasını içe aktar:
1. Tarayıcıda Yer İmleri Yöneticisi'ni aç (**Windows:** `Ctrl + Shift + O`, **Mac:** `Cmd + Option + B`).
2. Sağ üstteki `⋮` menüsünden **Yer işaretlerini içe aktar (Import bookmarks)** seçeneğine tıkla ve repo içindeki `bookmarks.html` dosyasını seç.
3. İçe aktarılan **`save-mp4`** ve **`save-gif`** kısayollarını Yer İmleri Çubuğu'na taşı.

> Alternatif olarak `tarayici-butonu.html` dosyasını açıp `bookmarks.html` indirebilir veya butonları doğrudan sürükleyip bırakabilirsin.

---

## Ayarları Değiştirme

* **Windows:** `C:\Users\<kullanıcı>\.ytdlp-quick\config.txt` (veya sağ alttaki mini penceredeki **Ayar** butonuna tıkla)
* **macOS:** `~/.ytdlp-quick/config.txt`

Örnek `config.txt`:
```ini
DOWNLOAD_DIR=D:\Videolarim
MAX_SIDE=1920
NO_PLAYLIST=true
GIF_FPS=15
GIF_MAX_WIDTH=640
```
