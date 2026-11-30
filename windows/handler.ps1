param(
    [string]$RawUri = "",
    [switch]$PrecompileOnly
)

$ErrorActionPreference = "Stop"

# --- Fast cached C# UI/process helper DLL (avoids running csc.exe on every click) ---
$installDir = Join-Path $env:LOCALAPPDATA "video-downloader"
if (-not (Test-Path -LiteralPath $installDir)) {
    New-Item -ItemType Directory -Path $installDir -Force | Out-Null
}
$uiDllPath = Join-Path $installDir "VideoDownloaderUi.v1.dll"

if (-not (Test-Path -LiteralPath $uiDllPath)) {
    $csharpSrc = @"
using System;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.Drawing;
using System.Text;
using System.Windows.Forms;

namespace VideoDownloaderUi
{
    public class NoActivateForm : Form
    {
        protected override bool ShowWithoutActivation
        {
            get { return true; }
        }

        protected override CreateParams CreateParams
        {
            get
            {
                CreateParams cp = base.CreateParams;
                cp.ExStyle |= 0x08000000; // WS_EX_NOACTIVATE
                cp.ExStyle |= 0x00000080; // WS_EX_TOOLWINDOW
                return cp;
            }
        }
    }

    public class AsyncProcessRunner
    {
        private Process _proc;
        public ConcurrentQueue<string> OutQueue = new ConcurrentQueue<string>();
        public ConcurrentQueue<string> ErrQueue = new ConcurrentQueue<string>();
        public volatile bool HasExited = false;
        public volatile bool OutDone = false;
        public volatile bool ErrDone = false;
        public volatile int ExitCode = -1;
        public bool IsFinished { get { return HasExited && OutDone && ErrDone; } }

        public void Start(string fileName, string arguments)
        {
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = fileName;
            psi.Arguments = arguments;
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.RedirectStandardOutput = true;
            psi.RedirectStandardError = true;
            psi.StandardOutputEncoding = Encoding.UTF8;
            psi.StandardErrorEncoding = Encoding.UTF8;
            psi.EnvironmentVariables["PYTHONUTF8"] = "1";
            psi.EnvironmentVariables["PYTHONIOENCODING"] = "utf-8";

            _proc = new Process();
            _proc.StartInfo = psi;
            _proc.EnableRaisingEvents = true;
            _proc.OutputDataReceived += (s, e) => { if (e.Data != null) OutQueue.Enqueue(e.Data); else OutDone = true; };
            _proc.ErrorDataReceived += (s, e) => { if (e.Data != null) ErrQueue.Enqueue(e.Data); else ErrDone = true; };
            _proc.Exited += (s, e) => {
                try { ExitCode = _proc.ExitCode; } catch { ExitCode = -1; }
                HasExited = true;
            };
            _proc.Start();
            _proc.BeginOutputReadLine();
            _proc.BeginErrorReadLine();
        }

        public void Kill()
        {
            try
            {
                if (_proc != null && !_proc.HasExited)
                {
                    _proc.Kill();
                }
            }
            catch { }
        }
    }
}
"@
    $tmpDll = Join-Path $installDir ("VideoDownloaderUi." + [Guid]::NewGuid().ToString("N") + ".dll")
    try {
        Add-Type -ReferencedAssemblies @("System.Windows.Forms", "System.Drawing") -TypeDefinition $csharpSrc -OutputAssembly $tmpDll -OutputType Library
        Move-Item -LiteralPath $tmpDll -Destination $uiDllPath -Force -ErrorAction SilentlyContinue
    } catch {
        Remove-Item -LiteralPath $tmpDll -Force -ErrorAction SilentlyContinue
    }
}

if (Test-Path -LiteralPath $uiDllPath) {
    Add-Type -Path $uiDllPath
} else {
    Add-Type -ReferencedAssemblies @("System.Windows.Forms", "System.Drawing") -TypeDefinition $csharpSrc
}

# --- Fast cached tool path lookup (avoids recursive disk scans on every click) ---
$toolCacheFile = Join-Path $installDir "tools.cache"
$cachedTools = @{}
if (Test-Path -LiteralPath $toolCacheFile) {
    foreach ($line in [System.IO.File]::ReadAllLines($toolCacheFile, [System.Text.Encoding]::UTF8)) {
        $eq = $line.IndexOf("=")
        if ($eq -gt 0) {
            $tk = $line.Substring(0, $eq).Trim()
            $tv = $line.Substring($eq + 1).Trim()
            if (-not [string]::IsNullOrWhiteSpace($tv) -and (Test-Path -LiteralPath $tv)) {
                $cachedTools[$tk] = $tv
            }
        }
    }
}

$script:pathRefreshed = $false
function Ensure-FullPath {
    if ($script:pathRefreshed) { return }
    $script:pathRefreshed = $true
    $machinePath = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $userPath    = [Environment]::GetEnvironmentVariable("Path", "User")
    $combinedPath = @($env:Path, $userPath, $machinePath) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    $env:Path = ($combinedPath -join ";")

    foreach ($p in @(
        (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links"),
        (Join-Path $env:USERPROFILE "scoop\shims")
    )) {
        if ((Test-Path -LiteralPath $p) -and ($env:Path -notlike "*$p*")) {
            $env:Path = "$p;$env:Path"
        }
    }
}

$script:cacheDirty = $false
function Find-ToolPath([string]$exeName) {
    if ($cachedTools.ContainsKey($exeName) -and (Test-Path -LiteralPath $cachedTools[$exeName])) {
        return $cachedTools[$exeName]
    }

    Ensure-FullPath
    $cmd = Get-Command $exeName -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) {
        $cachedTools[$exeName] = $cmd.Source
        $script:cacheDirty = $true
        return $cmd.Source
    }

    $wingetPkgs = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
    if (Test-Path -LiteralPath $wingetPkgs) {
        $found = Get-ChildItem -Path $wingetPkgs -Filter "$exeName.exe" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) {
            $dir = $found.DirectoryName
            if ($env:Path -notlike "*$dir*") { $env:Path = "$dir;$env:Path" }
            $cachedTools[$exeName] = $found.FullName
            $script:cacheDirty = $true
            return $found.FullName
        }
    }
    return $null
}

$ytdlpExe   = Find-ToolPath "yt-dlp"
$ffmpegExe  = Find-ToolPath "ffmpeg"
$ffprobeExe = Find-ToolPath "ffprobe"
$curlExe    = Find-ToolPath "curl"

if ($script:cacheDirty) {
    $cacheLines = $cachedTools.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }
    [System.IO.File]::WriteAllLines($toolCacheFile, $cacheLines, [System.Text.Encoding]::UTF8)
}

if ($PrecompileOnly) {
    exit 0
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

# --- Load / initialize config ---
$configDir = Join-Path $env:USERPROFILE ".video-downloader"
$configFile = Join-Path $configDir "config.txt"
$logFile = Join-Path $configDir "last-error.log"

if (-not (Test-Path -LiteralPath $configDir)) {
    New-Item -ItemType Directory -Path $configDir -Force | Out-Null
}

if (-not (Test-Path -LiteralPath $configFile)) {
    $defaultConfig = @(
        "# video-downloader Settings"
        "# Edit and save this file to change your download preferences."
        ""
        "# Folder where videos and GIFs are saved (leave empty for default: %USERPROFILE%\Downloads)"
        "DOWNLOAD_DIR="
        ""
        "# Maximum long-edge resolution (1920 = 1920x1080 / 1080x1920 / 1280x1280 full size, 4K capped to 1080p)"
        "MAX_SIDE=1920"
        ""
        "# Download only the current video when clicking on a playlist/mix URL (true / false)"
        "NO_PLAYLIST=true"
        ""
        "# GIF conversion settings (used when a GIF or silent short clip is detected)"
        "GIF_FPS=15"
        "GIF_MAX_WIDTH=640"
    ) -join "`r`n"
    [System.IO.File]::WriteAllText($configFile, $defaultConfig, [System.Text.Encoding]::UTF8)
}

$cfg = @{
    DOWNLOAD_DIR  = ""
    MAX_SIDE      = "1920"
    NO_PLAYLIST   = "true"
    GIF_FPS       = "15"
    GIF_MAX_WIDTH = "640"
}

foreach ($line in [System.IO.File]::ReadAllLines($configFile, [System.Text.Encoding]::UTF8)) {
    $trimmed = $line.Trim()
    if ($trimmed.Length -eq 0 -or $trimmed.StartsWith("#")) { continue }
    $idx = $trimmed.IndexOf("=")
    if ($idx -gt 0) {
        $k = $trimmed.Substring(0, $idx).Trim().ToUpperInvariant()
        $v = $trimmed.Substring($idx + 1).Trim()
        if ($cfg.ContainsKey($k)) { $cfg[$k] = $v }
    }
}

$downloadDir = [Environment]::ExpandEnvironmentVariables($cfg["DOWNLOAD_DIR"]).Trim()
if ([string]::IsNullOrWhiteSpace($downloadDir)) {
    $downloadDir = Join-Path $env:USERPROFILE "Downloads"
}
if (-not (Test-Path -LiteralPath $downloadDir)) {
    New-Item -ItemType Directory -Path $downloadDir -Force | Out-Null
}

$maxSide = 1920
if (-not [int]::TryParse($cfg["MAX_SIDE"], [ref]$maxSide) -or $maxSide -lt 240) { $maxSide = 1920 }

$noPlaylist = ($cfg["NO_PLAYLIST"].ToLowerInvariant() -ne "false")

$gifFps = 15
if (-not [int]::TryParse($cfg["GIF_FPS"], [ref]$gifFps) -or $gifFps -lt 5 -or $gifFps -gt 30) { $gifFps = 15 }

$gifWidth = 640
if (-not [int]::TryParse($cfg["GIF_MAX_WIDTH"], [ref]$gifWidth) -or $gifWidth -lt 160 -or $gifWidth -gt 1280) { $gifWidth = 640 }

# --- Parse ytdlp:// URI ---
$mode = "auto"
$targetUrl = ""

if ($RawUri -match '^ytdlp://') {
    $qIndex = $RawUri.IndexOf("?")
    if ($qIndex -ge 0) {
        $query = $RawUri.Substring($qIndex + 1).TrimEnd("/")
        foreach ($pair in ($query -split "&")) {
            $eq = $pair.IndexOf("=")
            if ($eq -gt 0) {
                $pk = $pair.Substring(0, $eq).ToLowerInvariant()
                $pv = [System.Uri]::UnescapeDataString($pair.Substring($eq + 1))
                if ($pk -eq "url")  { $targetUrl = $pv.Trim() }
                if ($pk -eq "mode") { $mode = $pv.Trim().ToLowerInvariant() }
            }
        }
    } else {
        $rawPart = $RawUri.Substring(8).TrimEnd("/")
        $targetUrl = [System.Uri]::UnescapeDataString($rawPart).Trim()
    }
} elseif ($RawUri -match '^https?://') {
    $targetUrl = $RawUri.Trim()
}

if ($mode -notin @("auto", "mp4", "gif")) { $mode = "auto" }

$isDirectGifUrl = ($targetUrl -match '\.gif(\?.*|#.*)?$')
$isKnownGifSite = ($targetUrl -match '^https?://([^/]+\.)?(tenor\.com|giphy\.com|gfycat\.com)/' -or $targetUrl -match '\.gifv(\?.*|#.*)?$')

# --- Slot allocation so multiple downloads stack neatly in bottom-right ---
$slotDir = Join-Path $env:TEMP "video-downloader-slots"
if (-not (Test-Path -LiteralPath $slotDir)) { New-Item -ItemType Directory -Path $slotDir -Force | Out-Null }

$mySlot = 0
$mySlotFile = ""
for ($s = 0; $s -lt 5; $s++) {
    $sf = Join-Path $slotDir ("slot-" + $s + ".pid")
    $occupied = $false
    if (Test-Path -LiteralPath $sf) {
        $oldPidStr = (Get-Content -LiteralPath $sf -ErrorAction SilentlyContinue | Select-Object -First 1)
        $oldPid = 0
        if ([int]::TryParse($oldPidStr, [ref]$oldPid)) {
            if (Get-Process -Id $oldPid -ErrorAction SilentlyContinue) {
                $occupied = $true
            }
        }
    }
    if (-not $occupied) {
        $mySlot = $s
        $mySlotFile = $sf
        Set-Content -LiteralPath $sf -Value $PID -Force
        break
    }
}

# --- Build sleek compact corner widget ---
$formWidth = 368
$formHeight = 104

$form = New-Object VideoDownloaderUi.NoActivateForm
$form.Text = "video-downloader"
$form.Size = New-Object System.Drawing.Size($formWidth, $formHeight)
$form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
$form.TopMost = $true
$form.ShowInTaskbar = $false
$form.BackColor = [System.Drawing.Color]::FromArgb(22, 25, 34)
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual

$workArea = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$posX = $workArea.Right - $formWidth - 14
$posY = $workArea.Bottom - $formHeight - 14 - ($mySlot * ($formHeight + 10))
if ($posY -lt $workArea.Top + 14) { $posY = $workArea.Top + 14 }
$form.Location = New-Object System.Drawing.Point($posX, $posY)

$form.Add_Paint({
    param($sender, $e)
    $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(52, 60, 80), 1)
    $e.Graphics.DrawRectangle($pen, 0, 0, $sender.Width - 1, $sender.Height - 1)
    $pen.Dispose()
})

$blueAccent   = [System.Drawing.Color]::FromArgb(59, 130, 246)
$purpleAccent = [System.Drawing.Color]::FromArgb(139, 92, 246)
$initialGif   = ($mode -eq "gif" -or $isDirectGifUrl -or $isKnownGifSite)
$accentColor  = if ($initialGif) { $purpleAccent } else { $blueAccent }

$lblBadge = New-Object System.Windows.Forms.Label
$lblBadge.Text = if ($initialGif) { "GIF" } else { "DL" }
$lblBadge.Font = New-Object System.Drawing.Font("Segoe UI", 7.5, [System.Drawing.FontStyle]::Bold)
$lblBadge.ForeColor = [System.Drawing.Color]::White
$lblBadge.BackColor = $accentColor
$lblBadge.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$lblBadge.Location = New-Object System.Drawing.Point(12, 12)
$lblBadge.Size = New-Object System.Drawing.Size(36, 18)
$form.Controls.Add($lblBadge)

$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.Text = "Connecting..."
$lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
$lblTitle.ForeColor = [System.Drawing.Color]::FromArgb(236, 240, 248)
$lblTitle.AutoEllipsis = $true
$lblTitle.Location = New-Object System.Drawing.Point(56, 12)
$lblTitle.Size = New-Object System.Drawing.Size(274, 20)
$form.Controls.Add($lblTitle)

$btnClose = New-Object System.Windows.Forms.Label
$btnClose.Text = "×"
$btnClose.Font = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Bold)
$btnClose.ForeColor = [System.Drawing.Color]::FromArgb(148, 163, 184)
$btnClose.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$btnClose.Location = New-Object System.Drawing.Point(336, 8)
$btnClose.Size = New-Object System.Drawing.Size(24, 24)
$btnClose.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnClose.Add_MouseEnter({ $btnClose.ForeColor = [System.Drawing.Color]::White })
$btnClose.Add_MouseLeave({ $btnClose.ForeColor = [System.Drawing.Color]::FromArgb(148, 163, 184) })
$form.Controls.Add($btnClose)

$progTrack = New-Object System.Windows.Forms.Panel
$progTrack.BackColor = [System.Drawing.Color]::FromArgb(38, 44, 60)
$progTrack.Location = New-Object System.Drawing.Point(12, 44)
$progTrack.Size = New-Object System.Drawing.Size(344, 8)
$form.Controls.Add($progTrack)

$progFill = New-Object System.Windows.Forms.Panel
$progFill.BackColor = $accentColor
$progFill.Location = New-Object System.Drawing.Point(0, 0)
$progFill.Size = New-Object System.Drawing.Size(70, 8)
$progTrack.Controls.Add($progFill)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Text = "Fetching media info..."
$lblStatus.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
$lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(156, 167, 188)
$lblStatus.AutoEllipsis = $true
$lblStatus.Location = New-Object System.Drawing.Point(12, 66)
$lblStatus.Size = New-Object System.Drawing.Size(218, 22)
$form.Controls.Add($lblStatus)

$btnFolder = New-Object System.Windows.Forms.Button
$btnFolder.Text = "Folder"
$btnFolder.Font = New-Object System.Drawing.Font("Segoe UI", 8)
$btnFolder.ForeColor = [System.Drawing.Color]::FromArgb(220, 226, 238)
$btnFolder.BackColor = [System.Drawing.Color]::FromArgb(38, 44, 60)
$btnFolder.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnFolder.FlatAppearance.BorderSize = 0
$btnFolder.Location = New-Object System.Drawing.Point(236, 64)
$btnFolder.Size = New-Object System.Drawing.Size(54, 24)
$btnFolder.Cursor = [System.Windows.Forms.Cursors]::Hand
$form.Controls.Add($btnFolder)

$btnSettings = New-Object System.Windows.Forms.Button
$btnSettings.Text = "Settings"
$btnSettings.Font = New-Object System.Drawing.Font("Segoe UI", 8)
$btnSettings.ForeColor = [System.Drawing.Color]::FromArgb(220, 226, 238)
$btnSettings.BackColor = [System.Drawing.Color]::FromArgb(38, 44, 60)
$btnSettings.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnSettings.FlatAppearance.BorderSize = 0
$btnSettings.Location = New-Object System.Drawing.Point(296, 64)
$btnSettings.Size = New-Object System.Drawing.Size(60, 24)
$btnSettings.Cursor = [System.Windows.Forms.Cursors]::Hand
$form.Controls.Add($btnSettings)

# --- State variables ---
$script:stage = "init" # init | direct_gif | download | gif | done | error
$script:indeterminate = $true
$script:animPos = 0
$script:downloadedFile = ""
$script:finalFile = ""
$script:deleteAfterGif = ""
$script:metaFile = ""
$script:downloadStartTime = [DateTime]::Now
$script:runner = $null
$script:errLines = New-Object System.Collections.Generic.List[string]
$script:doneTicks = 0
$script:userHovered = $false

$form.Add_MouseEnter({ $script:userHovered = $true })
$form.Add_MouseLeave({ $script:userHovered = $false })

$btnFolder.Add_Click({
    if (-not [string]::IsNullOrWhiteSpace($script:finalFile) -and (Test-Path -LiteralPath $script:finalFile)) {
        Start-Process "explorer.exe" -ArgumentList "/select,`"$($script:finalFile)`""
    } else {
        Start-Process "explorer.exe" -ArgumentList "`"$downloadDir`""
    }
})

$btnSettings.Add_Click({
    Start-Process "notepad.exe" -ArgumentList "`"$configFile`""
})

function Cleanup-TempFiles {
    if (-not [string]::IsNullOrWhiteSpace($script:metaFile) -and (Test-Path -LiteralPath $script:metaFile)) {
        Remove-Item -LiteralPath $script:metaFile -Force -ErrorAction SilentlyContinue
    }
    if (-not [string]::IsNullOrWhiteSpace($mySlotFile) -and (Test-Path -LiteralPath $mySlotFile)) {
        Remove-Item -LiteralPath $mySlotFile -Force -ErrorAction SilentlyContinue
    }
}

$cleanupAndClose = {
    if ($script:runner -ne $null) { $script:runner.Kill() }
    Cleanup-TempFiles
    $form.Close()
}

$btnClose.Add_Click($cleanupAndClose)
$form.Add_FormClosed({
    if ($script:runner -ne $null) { $script:runner.Kill() }
    Cleanup-TempFiles
})

function Set-Badge([string]$label, [System.Drawing.Color]$color) {
    $lblBadge.Text = $label
    $lblBadge.BackColor = $color
    if ($script:stage -ne "done" -and $script:stage -ne "error") {
        $progFill.BackColor = $color
    }
}

function Set-ErrorState([string]$msg) {
    $script:stage = "error"
    $script:indeterminate = $false
    $progFill.Left = 0
    $progFill.Width = $progTrack.Width
    $progFill.BackColor = [System.Drawing.Color]::FromArgb(239, 68, 68)
    $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(248, 113, 113)
    $lblStatus.Text = $msg
    if ($script:errLines.Count -gt 0) {
        $content = "URL: $targetUrl`r`nMode: $mode`r`n" + ($script:errLines -join "`r`n")
        [System.IO.File]::WriteAllText($logFile, $content, [System.Text.Encoding]::UTF8)
    }
}

function Set-DoneState([string]$filePath, [string]$badgeText, [System.Drawing.Color]$badgeColor) {
    $script:stage = "done"
    $script:finalFile = $filePath
    $script:indeterminate = $false
    $lblBadge.Text = $badgeText
    $lblBadge.BackColor = $badgeColor
    $progFill.Left = 0
    $progFill.Width = $progTrack.Width
    $progFill.BackColor = [System.Drawing.Color]::FromArgb(34, 197, 94)
    $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(74, 222, 128)
    $lblStatus.Text = "Done!"
    $script:doneTicks = 0
}

function Get-UniqueFilePath([string]$dir, [string]$baseName, [string]$ext) {
    $safe = ($baseName -replace '[\\/:*?"<>|]', '_').Trim()
    if ([string]::IsNullOrWhiteSpace($safe)) { $safe = "download" }
    $candidate = Join-Path $dir ($safe + $ext)
    $i = 2
    while (Test-Path -LiteralPath $candidate) {
        $candidate = Join-Path $dir ($safe + " (" + $i + ")" + $ext)
        $i++
    }
    return $candidate
}

function Test-IsSilentShortClip([string]$filePath, [string]$ffprobePath) {
    if ([string]::IsNullOrWhiteSpace($ffprobePath) -or -not (Test-Path -LiteralPath $filePath)) { return $false }
    try {
        $psiA = New-Object System.Diagnostics.ProcessStartInfo
        $psiA.FileName = $ffprobePath
        $psiA.Arguments = "-v error -select_streams a -show_entries stream=codec_type -of csv=p=0 `"$filePath`""
        $psiA.UseShellExecute = $false
        $psiA.CreateNoWindow = $true
        $psiA.RedirectStandardOutput = $true
        $pA = [System.Diagnostics.Process]::Start($psiA)
        $audioOut = $pA.StandardOutput.ReadToEnd().Trim()
        $pA.WaitForExit(5000) | Out-Null
        if (-not [string]::IsNullOrWhiteSpace($audioOut)) { return $false }

        $psiD = New-Object System.Diagnostics.ProcessStartInfo
        $psiD.FileName = $ffprobePath
        $psiD.Arguments = "-v error -show_entries format=duration -of csv=p=0 `"$filePath`""
        $psiD.UseShellExecute = $false
        $psiD.CreateNoWindow = $true
        $psiD.RedirectStandardOutput = $true
        $pD = [System.Diagnostics.Process]::Start($psiD)
        $durStr = $pD.StandardOutput.ReadToEnd().Trim()
        $pD.WaitForExit(5000) | Out-Null

        $dur = 0.0
        if ([double]::TryParse($durStr, [System.Globalization.NumberStyles]::Any, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$dur)) {
            return ($dur -gt 0.0 -and $dur -le 30.0)
        }
    } catch { }
    return $false
}

function Resolve-DownloadedFile {
    # 1. Preferred: UTF-8 path written by yt-dlp --print-to-file
    if (-not [string]::IsNullOrWhiteSpace($script:metaFile) -and (Test-Path -LiteralPath $script:metaFile)) {
        $lines = @([System.IO.File]::ReadAllLines($script:metaFile, [System.Text.Encoding]::UTF8) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        for ($i = $lines.Count - 1; $i -ge 0; $i--) {
            $cand = ([string]$lines[$i]).Trim()
            if (Test-Path -LiteralPath $cand) { return $cand }
        }
    }
    # 2. Stdout fallback
    if (-not [string]::IsNullOrWhiteSpace($script:downloadedFile) -and (Test-Path -LiteralPath $script:downloadedFile)) {
        return $script:downloadedFile
    }
    # 3. Newest media file in downloadDir created/modified during this download
    $cutoff = $script:downloadStartTime.AddSeconds(-3)
    $newest = Get-ChildItem -LiteralPath $downloadDir -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -ge $cutoff -and $_.Extension -match '^\.(mp4|gif|webm|mkv|mov)$' } |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
    if ($newest) { return $newest.FullName }
    return ""
}

# --- Start download immediately ---
if ([string]::IsNullOrWhiteSpace($targetUrl) -or ($targetUrl -notmatch '^https?://[^\s"''`]+$')) {
    $lblTitle.Text = "Invalid link"
    Set-ErrorState "No supported media URL found."
} elseif ($isDirectGifUrl -and -not [string]::IsNullOrWhiteSpace($curlExe)) {
    $uriObj = [System.Uri]$targetUrl
    $rawName = [System.IO.Path]::GetFileNameWithoutExtension([System.Uri]::UnescapeDataString($uriObj.AbsolutePath))
    $script:finalFile = Get-UniqueFilePath $downloadDir $rawName ".gif"
    $lblTitle.Text = [System.IO.Path]::GetFileName($script:finalFile)
    $lblStatus.Text = "Downloading GIF..."
    $script:stage = "direct_gif"
    $script:runner = New-Object VideoDownloaderUi.AsyncProcessRunner
    $script:runner.Start($curlExe, "-fL -sS -o `"$($script:finalFile)`" `"$targetUrl`"")
} elseif ([string]::IsNullOrWhiteSpace($ytdlpExe)) {
    $lblTitle.Text = "yt-dlp not found"
    Set-ErrorState "yt-dlp is not installed or not in PATH."
} else {
    $script:stage = "download"
    $script:downloadStartTime = [DateTime]::Now
    $script:metaFile = Join-Path $env:TEMP ("video-downloader-path-" + [Guid]::NewGuid().ToString("N") + ".txt")

    $argsList = New-Object System.Collections.Generic.List[string]
    $argsList.Add("-f")
    $argsList.Add("`"bv*[width<=?$maxSide][height<=?$maxSide]+ba/b[width<=?$maxSide][height<=?$maxSide]/b`"")
    $argsList.Add("-S")
    $argsList.Add("`"res,fps,ext:mp4:m4a,vcodec:h264`"")
    $argsList.Add("--merge-output-format")
    $argsList.Add("mp4")
    $argsList.Add("--remux-video")
    $argsList.Add("`"webm>mp4/mkv>mp4/mov>mp4/flv>mp4`"")
    $argsList.Add("-N")
    $argsList.Add("4")
    $argsList.Add("--no-warnings")
    $argsList.Add("--socket-timeout")
    $argsList.Add("15")
    $argsList.Add("-o")
    $argsList.Add("`"$downloadDir\%(title).120s.%(ext)s`"")

    if (-not [string]::IsNullOrWhiteSpace($ffmpegExe)) {
        $argsList.Add("--ffmpeg-location")
        $argsList.Add("`"$([System.IO.Path]::GetDirectoryName($ffmpegExe))`"")
    }

    if ($noPlaylist) {
        $argsList.Add("--no-playlist")
    }

    $argsList.Add("--newline")
    $argsList.Add("--no-simulate")
    $argsList.Add("--print")
    $argsList.Add("`"before_dl:YTDLP_TITLE|%(title)s`"")
    $argsList.Add("--print-to-file")
    $argsList.Add("`"after_move:%(filepath)s`"")
    $argsList.Add("`"$($script:metaFile)`"")
    $argsList.Add("--progress-template")
    $argsList.Add("`"download:YTDLP_PROG|%(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s`"")
    $argsList.Add("--")
    $argsList.Add("`"$targetUrl`"")

    $script:runner = New-Object VideoDownloaderUi.AsyncProcessRunner
    $script:runner.Start($ytdlpExe, ($argsList -join " "))
}

# --- Timer to drain process output and update UI smoothly ---
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 90
$timer.Add_Tick({
    if ($script:indeterminate) {
        $script:animPos = ($script:animPos + 14) % ($progTrack.Width + 70)
        $progFill.Width = 70
        $progFill.Left = $script:animPos - 70
    }

    if ($script:stage -eq "done") {
        if (-not $script:userHovered) {
            $script:doneTicks++
            if ($script:doneTicks -ge 45) {
                $timer.Stop()
                & $cleanupAndClose
            }
        }
        return
    }

    if ($script:runner -eq $null) { return }

    $errLine = ""
    while ($script:runner.ErrQueue.TryDequeue([ref]$errLine)) {
        if (-not [string]::IsNullOrWhiteSpace($errLine)) {
            $script:errLines.Add($errLine)
        }
    }

    $outLine = ""
    while ($script:runner.OutQueue.TryDequeue([ref]$outLine)) {
        if ($outLine.StartsWith("YTDLP_TITLE|")) {
            $t = $outLine.Substring(12).Trim()
            if ($t.Length -gt 0) { $lblTitle.Text = $t }
        }
        elseif ($outLine.StartsWith("YTDLP_PROG|")) {
            $parts = $outLine.Split("|")
            if ($parts.Length -ge 4) {
                $pctStr = $parts[1].Trim()
                $spdStr = $parts[2].Trim()
                $etaStr = $parts[3].Trim()
                $numStr = ($pctStr -replace '[^0-9\.]', '')
                $pct = 0.0
                if ([double]::TryParse($numStr, [System.Globalization.NumberStyles]::Any, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$pct)) {
                    $script:indeterminate = $false
                    $progFill.Left = 0
                    $w = [int][Math]::Round(($pct / 100.0) * $progTrack.Width)
                    if ($w -lt 2) { $w = 2 }
                    if ($w -gt $progTrack.Width) { $w = $progTrack.Width }
                    $progFill.Width = $w
                }
                $info = $pctStr
                if ($spdStr -and $spdStr -ne "NA" -and $spdStr -ne "Unknown B/s") { $info += "  •  $spdStr" }
                if ($etaStr -and $etaStr -ne "NA" -and $etaStr -ne "Unknown") { $info += "  •  $etaStr" }
                $lblStatus.Text = $info
            }
        }
        elseif ($outLine -match '^\[Merger\]|^\[Fixup') {
            $script:indeterminate = $true
            $lblStatus.Text = "Merging MP4..."
        }
    }

    if ($script:runner.IsFinished -and $script:runner.OutQueue.IsEmpty -and $script:runner.ErrQueue.IsEmpty) {
        $code = $script:runner.ExitCode
        $script:runner = $null

        if ($script:stage -eq "direct_gif") {
            if ($code -eq 0 -and (Test-Path -LiteralPath $script:finalFile)) {
                Set-DoneState $script:finalFile "GIF" $purpleAccent
            } else {
                Remove-Item -LiteralPath $script:finalFile -Force -ErrorAction SilentlyContinue
                Set-ErrorState "GIF download failed (code: $code)"
            }
        }
        elseif ($script:stage -eq "download") {
            if ($code -ne 0) {
                $shortErr = "Download failed (code: $code)"
                for ($i = $script:errLines.Count - 1; $i -ge 0; $i--) {
                    if ($script:errLines[$i] -match 'ERROR:\s*(.+)') {
                        $shortErr = $Matches[1].Trim()
                        break
                    }
                }
                Set-ErrorState $shortErr
                return
            }

            $srcFile = Resolve-DownloadedFile
            $ext = if (-not [string]::IsNullOrWhiteSpace($srcFile)) { [System.IO.Path]::GetExtension($srcFile).ToLowerInvariant() } else { "" }

            if ($ext -eq ".gif") {
                Set-DoneState $srcFile "GIF" $purpleAccent
                return
            }

            # Auto-detect whether this media is actually a GIF (GIF site or silent short clip <= 30s)
            $shouldConvertGif = $false
            if ($mode -eq "gif") {
                $shouldConvertGif = $true
            } elseif ($mode -eq "auto" -and -not [string]::IsNullOrWhiteSpace($srcFile) -and (Test-Path -LiteralPath $srcFile)) {
                if ($isKnownGifSite -or (Test-IsSilentShortClip $srcFile $ffprobeExe)) {
                    $shouldConvertGif = $true
                }
            }

            if ($shouldConvertGif -and -not [string]::IsNullOrWhiteSpace($ffmpegExe) -and (Test-Path -LiteralPath $srcFile)) {
                $baseName = [System.IO.Path]::GetFileNameWithoutExtension($srcFile)
                $script:finalFile = Get-UniqueFilePath $downloadDir $baseName ".gif"
                $script:deleteAfterGif = $srcFile
                $script:stage = "gif"
                $script:indeterminate = $true
                Set-Badge "GIF" $purpleAccent
                $lblStatus.Text = "Converting to GIF..."

                $vf = "fps=$gifFps,scale='min($gifWidth,iw)':-1:flags=lanczos,split[s0][s1];[s0]palettegen=stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=5"
                $ffArgs = "-y -i `"$srcFile`" -vf `"$vf`" -loop 0 `"$($script:finalFile)`""

                $script:runner = New-Object VideoDownloaderUi.AsyncProcessRunner
                $script:runner.Start($ffmpegExe, $ffArgs)
            } else {
                Set-DoneState $srcFile "MP4" $blueAccent
            }
        }
        elseif ($script:stage -eq "gif") {
            if ($code -eq 0 -and (Test-Path -LiteralPath $script:finalFile)) {
                if (-not [string]::IsNullOrWhiteSpace($script:deleteAfterGif) -and (Test-Path -LiteralPath $script:deleteAfterGif)) {
                    Remove-Item -LiteralPath $script:deleteAfterGif -Force -ErrorAction SilentlyContinue
                }
                Set-DoneState $script:finalFile "GIF" $purpleAccent
            } else {
                Set-ErrorState "GIF conversion failed (code: $code)"
            }
        }
    }
})
$timer.Start()

[System.Windows.Forms.Application]::Run($form)
