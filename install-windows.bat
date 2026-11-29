@echo off
chcp 65001 >nul
setlocal

set "ROOT_DIR=%~dp0"
set "SRC_DIR=%ROOT_DIR%src\"
set "INSTALL_DIR=%LOCALAPPDATA%\video-downloader"
set "CONFIG_DIR=%USERPROFILE%\.video-downloader"

echo.
echo ============================================
echo   video-downloader - Windows Setup
echo ============================================
echo.

:: Check and auto-install missing dependencies via winget
set "PATH=%LOCALAPPDATA%\Microsoft\WinGet\Links;%PATH%"

where yt-dlp >nul 2>&1
if errorlevel 1 (
    echo [..] Installing yt-dlp...
    winget install --id yt-dlp.yt-dlp -e --accept-source-agreements --accept-package-agreements
)

where ffmpeg >nul 2>&1
if errorlevel 1 (
    echo [..] Installing ffmpeg...
    winget install --id Gyan.FFmpeg -e --accept-source-agreements --accept-package-agreements
)

if not exist "%INSTALL_DIR%" mkdir "%INSTALL_DIR%"
copy /Y "%SRC_DIR%handler.ps1" "%INSTALL_DIR%\handler.ps1" >nul
copy /Y "%SRC_DIR%launcher.vbs" "%INSTALL_DIR%\launcher.vbs" >nul

if not exist "%CONFIG_DIR%" mkdir "%CONFIG_DIR%"
if not exist "%CONFIG_DIR%\config.txt" (
    if exist "%SRC_DIR%config.default.txt" (
        copy /Y "%SRC_DIR%config.default.txt" "%CONFIG_DIR%\config.txt" >nul
    )
)

set "LAUNCHER=%INSTALL_DIR%\launcher.vbs"

reg add "HKCU\Software\Classes\ytdlp" /ve /d "URL:video-downloader" /f >nul
reg add "HKCU\Software\Classes\ytdlp" /v "URL Protocol" /d "" /f >nul
reg add "HKCU\Software\Classes\ytdlp\shell\open\command" /ve /d "wscript.exe //B //Nologo \"%LAUNCHER%\" \"%%1\"" /f >nul

echo [OK] Setup complete!
echo [OK] Downloads folder: %USERPROFILE%\Videos\video-downloader
echo [OK] Config file:      %CONFIG_DIR%\config.txt
echo.
echo Last step — add the bookmarks with custom icons:
echo   1. Open your browser's Bookmark Manager (Ctrl + Shift + O)
echo   2. Menu (top-right) ^> Import bookmarks ^> select "bookmarks.html"
echo   3. Move "save-mp4" and "save-gif" to your Bookmarks Bar
echo.

if exist "%ROOT_DIR%bookmarks.html" (
    explorer.exe /select,"%ROOT_DIR%bookmarks.html"
)

pause
