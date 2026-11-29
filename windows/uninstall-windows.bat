@echo off
chcp 65001 >nul
setlocal

echo ytdlp:// protokolu kaldiriliyor...
reg delete "HKCU\Software\Classes\ytdlp" /f >nul 2>&1

if exist "%LOCALAPPDATA%\ytdlp-quick" (
    rmdir /S /Q "%LOCALAPPDATA%\ytdlp-quick"
)

echo [OK] Kaldirildi. (Ayar dosyaniz %USERPROFILE%\.ytdlp-quick\config.txt korundu.)
pause
