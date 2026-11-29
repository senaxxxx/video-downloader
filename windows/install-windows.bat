@echo off
chcp 65001 >nul
setlocal

set "SCRIPT_DIR=%~dp0"
set "INSTALL_DIR=%LOCALAPPDATA%\ytdlp-quick"
set "CONFIG_DIR=%USERPROFILE%\.ytdlp-quick"

echo.
echo ============================================
echo   yt-dlp Hizli Indirici - Windows Kurulumu
echo ============================================
echo.

if not exist "%INSTALL_DIR%" mkdir "%INSTALL_DIR%"
copy /Y "%SCRIPT_DIR%ytdlp-handler.ps1" "%INSTALL_DIR%\ytdlp-handler.ps1" >nul
copy /Y "%SCRIPT_DIR%launcher.vbs" "%INSTALL_DIR%\launcher.vbs" >nul

if not exist "%CONFIG_DIR%" mkdir "%CONFIG_DIR%"
if not exist "%CONFIG_DIR%\config.txt" (
    if exist "%SCRIPT_DIR%..\config.default.txt" (
        copy /Y "%SCRIPT_DIR%..\config.default.txt" "%CONFIG_DIR%\config.txt" >nul
    )
)

set "LAUNCHER=%INSTALL_DIR%\launcher.vbs"

reg add "HKCU\Software\Classes\ytdlp" /ve /d "URL:yt-dlp Hizli Indirici" /f >nul
reg add "HKCU\Software\Classes\ytdlp" /v "URL Protocol" /d "" /f >nul
reg add "HKCU\Software\Classes\ytdlp\shell\open\command" /ve /d "wscript.exe //B //Nologo \"%LAUNCHER%\" \"%%1\"" /f >nul

echo [OK] ytdlp:// protokolu Windows'a kaydedildi.
echo [OK] Ayar dosyasi: %CONFIG_DIR%\config.txt
echo [OK] Varsayilan indirme klasoru: %USERPROFILE%\Videos\yt-dlp
echo.
echo Simdi tarayici butonunu eklemek icin tarayici-butonu.html aciliyor...
if exist "%SCRIPT_DIR%..\tarayici-butonu.html" (
    start "" "%SCRIPT_DIR%..\tarayici-butonu.html"
)
echo.
echo Kurulum tamamlandi!
pause
