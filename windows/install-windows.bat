@echo off
chcp 65001 >nul
setlocal

set "SCRIPT_DIR=%~dp0"
set "INSTALL_DIR=%LOCALAPPDATA%\video-downloader"
set "CONFIG_DIR=%USERPROFILE%\.video-downloader"

echo.
echo ============================================
echo   video-downloader - Windows Setup
echo ============================================
echo.

if not exist "%INSTALL_DIR%" mkdir "%INSTALL_DIR%"
copy /Y "%SCRIPT_DIR%handler.ps1" "%INSTALL_DIR%\handler.ps1" >nul
copy /Y "%SCRIPT_DIR%launcher.vbs" "%INSTALL_DIR%\launcher.vbs" >nul

if not exist "%CONFIG_DIR%" mkdir "%CONFIG_DIR%"
if not exist "%CONFIG_DIR%\config.txt" (
    if exist "%SCRIPT_DIR%..\config.default.txt" (
        copy /Y "%SCRIPT_DIR%..\config.default.txt" "%CONFIG_DIR%\config.txt" >nul
    )
)

set "LAUNCHER=%INSTALL_DIR%\launcher.vbs"

reg add "HKCU\Software\Classes\ytdlp" /ve /d "URL:video-downloader" /f >nul
reg add "HKCU\Software\Classes\ytdlp" /v "URL Protocol" /d "" /f >nul
reg add "HKCU\Software\Classes\ytdlp\shell\open\command" /ve /d "wscript.exe //B //Nologo \"%LAUNCHER%\" \"%%1\"" /f >nul

echo [OK] Registered ytdlp:// protocol in Windows.
echo [OK] Config file: %CONFIG_DIR%\config.txt
echo [OK] Default download folder: %USERPROFILE%\Videos\video-downloader
echo.
echo Next step: Import "bookmarks.html" in your browser's Bookmark Manager
echo (Ctrl+Shift+O ^> Menu ^> Import bookmarks) to add save-mp4 and save-gif with custom icons.
echo.
echo Opening browser-buttons.html...
if exist "%SCRIPT_DIR%..\browser-buttons.html" (
    start "" "%SCRIPT_DIR%..\browser-buttons.html"
)
echo.
echo Setup complete!
pause
