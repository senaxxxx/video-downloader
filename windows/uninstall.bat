@echo off
chcp 65001 >nul
setlocal

echo Removing ytdlp:// protocol...
reg delete "HKCU\Software\Classes\ytdlp" /f >nul 2>&1

if exist "%LOCALAPPDATA%\video-downloader" (
    rmdir /S /Q "%LOCALAPPDATA%\video-downloader"
)

echo [OK] Uninstalled. (Your settings file %USERPROFILE%\.video-downloader\config.txt was kept.)
pause
