@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion

set "SCRIPT_DIR=%~dp0"
set "INSTALL_DIR=%LOCALAPPDATA%\video-downloader"
set "CONFIG_DIR=%USERPROFILE%\.video-downloader"

echo.
echo ============================================
echo   video-downloader - Windows Setup
echo ============================================
echo.

:: Check yt-dlp (PATH + WinGet Links + WinGet Packages + Scoop)
set "YTDLP_FOUND=0"
where yt-dlp >nul 2>&1 && set "YTDLP_FOUND=1"
if "!YTDLP_FOUND!"=="0" if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links\yt-dlp.exe" set "YTDLP_FOUND=1"
if "!YTDLP_FOUND!"=="0" if exist "%USERPROFILE%\scoop\shims\yt-dlp.exe" set "YTDLP_FOUND=1"
if "!YTDLP_FOUND!"=="0" (
    for /f "delims=" %%F in ('dir /s /b "%LOCALAPPDATA%\Microsoft\WinGet\Packages\yt-dlp.exe" 2^>nul') do (
        set "YTDLP_FOUND=1"
    )
)

:: Check ffmpeg (PATH + WinGet Links + WinGet Packages + Scoop)
set "FFMPEG_FOUND=0"
where ffmpeg >nul 2>&1 && set "FFMPEG_FOUND=1"
if "!FFMPEG_FOUND!"=="0" if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links\ffmpeg.exe" set "FFMPEG_FOUND=1"
if "!FFMPEG_FOUND!"=="0" if exist "%USERPROFILE%\scoop\shims\ffmpeg.exe" set "FFMPEG_FOUND=1"
if "!FFMPEG_FOUND!"=="0" (
    for /f "delims=" %%F in ('dir /s /b "%LOCALAPPDATA%\Microsoft\WinGet\Packages\ffmpeg.exe" 2^>nul') do (
        set "FFMPEG_FOUND=1"
    )
)

if "!YTDLP_FOUND!"=="1" (
    echo [OK] yt-dlp is already installed.
) else (
    echo [!] yt-dlp not found.
    set /p "DO_YTDLP=Install yt-dlp via winget now? (Y/N): "
    if /I "!DO_YTDLP!"=="Y" (
        winget install --id yt-dlp.yt-dlp -e --accept-source-agreements --accept-package-agreements
    )
)

if "!FFMPEG_FOUND!"=="1" (
    echo [OK] ffmpeg is already installed.
) else (
    echo [!] ffmpeg not found.
    set /p "DO_FFMPEG=Install ffmpeg via winget now? (Y/N): "
    if /I "!DO_FFMPEG!"=="Y" (
        winget install --id Gyan.FFmpeg -e --accept-source-agreements --accept-package-agreements
    )
)

if not exist "%INSTALL_DIR%" mkdir "%INSTALL_DIR%"
copy /Y "%SCRIPT_DIR%handler.ps1" "%INSTALL_DIR%\handler.ps1" >nul
copy /Y "%SCRIPT_DIR%launcher.vbs" "%INSTALL_DIR%\launcher.vbs" >nul

if not exist "%CONFIG_DIR%" mkdir "%CONFIG_DIR%"
if not exist "%CONFIG_DIR%\config.txt" (
    if exist "%SCRIPT_DIR%config.default.txt" (
        copy /Y "%SCRIPT_DIR%config.default.txt" "%CONFIG_DIR%\config.txt" >nul
    )
)

set "LAUNCHER=%INSTALL_DIR%\launcher.vbs"

reg add "HKCU\Software\Classes\ytdlp" /ve /d "URL:video-downloader" /f >nul
reg add "HKCU\Software\Classes\ytdlp" /v "URL Protocol" /d "" /f >nul
reg add "HKCU\Software\Classes\ytdlp\shell\open\command" /ve /d "wscript.exe //B //Nologo \"%LAUNCHER%\" \"%%1\"" /f >nul

:: Pre-compile helper DLL once so downloads start instantly
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%INSTALL_DIR%\handler.ps1" -PrecompileOnly >nul 2>&1

echo.
echo [OK] ytdlp:// protocol registered.
echo [OK] Downloads folder: %USERPROFILE%\Downloads
echo [OK] Config file:      %CONFIG_DIR%\config.txt
echo.
echo Last step - load the browser extension:
echo   1. Open chrome://extensions (or edge://extensions / brave://extensions)
echo   2. Enable "Developer mode" (top-right)
echo   3. Click "Load unpacked" and select the "extension" folder
echo   4. Pin "video-downloader" to your toolbar
echo.
pause
