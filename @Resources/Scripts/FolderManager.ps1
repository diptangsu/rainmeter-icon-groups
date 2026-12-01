param(
    [ValidateSet("Initialize","LoadFolders","Manage","ToggleFolders","ShowFolders","HideFolders","AddFolder","RenameFolder","DeleteFolder","AddShortcut","RemoveShortcut","SetCustomIcon","ReorderShortcut","SetAnimation","SetFolderStyle","SetHoverStyle","SetSelectionStyle","ResetLayout","SyncMonitors","VerifyShortcut")]
    [string]$Action = "Initialize",
    [string]$FolderId = "",
    [string]$ShortcutId = "",
    [switch]$LaunchIfValid,
    [int]$FromIndex = -1,
    [int]$ToIndex = -1,
    [ValidateSet("ExpandCollapse","ElasticBounce","SubtlePop","Settle","VerticalBounce","Snap","Slide","Fade","None")]
    [string]$AnimStyle = "ExpandCollapse",
    [ValidateSet("Squircle","StackedDeck")]
    [string]$FolderStyle = "Squircle",
    [ValidateSet("Default","TintedSheen","RadialSpotlight","IconLift","CornerBrackets")]
    [string]$HoverStyle = "Default",
    [ValidateSet("Default","ElevatedTile","FocusedFrame","FocusDim","DoubleNeon","FinderPill")]
    [string]$SelectionStyle = "Default",
    [string]$LauncherConfig = ""
)

function Test-ShortcutTarget([string]$Path, $ShellCom = $null) {
    if ([string]::IsNullOrWhiteSpace($Path)) {
        return [pscustomobject]@{ IsValid = $false; Reason = "Shortcut path is empty."; MissingPath = "" }
    }
    if (!(Test-Path -LiteralPath $Path)) {
        return [pscustomobject]@{ IsValid = $false; Reason = "The file or folder no longer exists at this location."; MissingPath = $Path }
    }
    if (Test-Path -LiteralPath $Path -PathType Container) {
        return [pscustomobject]@{ IsValid = $true; Reason = ""; MissingPath = "" }
    }

    $ext = [IO.Path]::GetExtension($Path).ToLowerInvariant()
    if ($ext -eq ".lnk") {
        $ownShell = $null
        $lnk = $null
        try {
            $shellToUse = $ShellCom
            if ($null -eq $shellToUse) {
                $ownShell = New-Object -ComObject WScript.Shell
                $shellToUse = $ownShell
            }
            $lnk = $shellToUse.CreateShortcut($Path)
            $target = if ($null -ne $lnk.TargetPath) { $lnk.TargetPath.Trim('"').Trim() } else { "" }
            if (![string]::IsNullOrWhiteSpace($target) -and ($target -match '^[A-Za-z]:\\' -or $target -match '^\\\\')) {
                $expanded = [Environment]::ExpandEnvironmentVariables($target)
                if (!(Test-Path -LiteralPath $expanded)) {
                    $altFound = $false
                    if ($expanded -match '(?i)^([A-Za-z]:\\Program Files) \(x86\)(.*)$') {
                        $altPath = $matches[1] + $matches[2]
                        if (Test-Path -LiteralPath $altPath) { $altFound = $true }
                    } elseif ($expanded -match '(?i)^([A-Za-z]:\\Program Files)(\\.*)$') {
                        $altPath = $matches[1] + " (x86)" + $matches[2]
                        if (Test-Path -LiteralPath $altPath) { $altFound = $true }
                    }
                    if (!$altFound) {
                        return [pscustomobject]@{ IsValid = $false; Reason = "Shortcut target was moved or uninstalled."; MissingPath = $expanded }
                    }
                }
            }
        } catch {
            # If COM lookup fails on an existing .lnk, do not false-positive
        } finally {
            if ($null -ne $lnk) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($lnk) }
            if ($null -ne $ownShell) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($ownShell) }
        }
    } elseif ($ext -eq ".url") {
        try {
            foreach ($line in (Get-Content -LiteralPath $Path -ErrorAction SilentlyContinue)) {
                if ($line -match '^URL=(.+)$') {
                    $urlVal = $matches[1].Trim()
                    if ($urlVal -match '(?i)^file:///(.+)$') {
                        $localPath = [Uri]::UnescapeDataString($matches[1]).Replace('/', '\')
                        if (![string]::IsNullOrWhiteSpace($localPath) -and !(Test-Path -LiteralPath $localPath)) {
                            return [pscustomobject]@{ IsValid = $false; Reason = "Linked file was moved or deleted."; MissingPath = $localPath }
                        }
                    }
                    break
                }
            }
        } catch {}
    }

    return [pscustomobject]@{ IsValid = $true; Reason = ""; MissingPath = "" }
}

# Zero-overhead fast path for valid shortcut launches: skip C# Add-Type compilation completely
if ($Action -eq "VerifyShortcut" -and !$LaunchIfValid -and ![string]::IsNullOrWhiteSpace($FolderId) -and ![string]::IsNullOrWhiteSpace($ShortcutId)) {
    try {
        $fastRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
        $fastDataFile = Join-Path $fastRoot "@Resources\Data.json"
        if (Test-Path -LiteralPath $fastDataFile) {
            $fastData = Get-Content -LiteralPath $fastDataFile -Raw -Encoding UTF8 | ConvertFrom-Json
            $fastFolder = @($fastData.folders | Where-Object { [string]$_.id -eq $FolderId })[0]
            if ($fastFolder) {
                $fastApp = @($fastFolder.shortcuts | Where-Object { [string]$_.id -eq $ShortcutId })[0]
                if ($fastApp) {
                    $fastCheck = Test-ShortcutTarget ([string]$fastApp.path)
                    if ($fastCheck.IsValid) { exit 0 }
                } else {
                    exit 0
                }
            } else {
                exit 0
            }
        }
    } catch {
        exit 0
    }
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
if (-not ([System.Management.Automation.PSTypeName]'IconExtractor').Type) {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class IconExtractor {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct SHFILEINFO {
        public IntPtr hIcon;
        public int iIcon;
        public uint dwAttributes;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)]
        public string szDisplayName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 80)]
        public string szTypeName;
    }

    [DllImport("shell32.dll", CharSet = CharSet.Auto)]
    public static extern uint ExtractIconEx(string szFileName, int nIconIndex, IntPtr[] phiconLarge, IntPtr[] phiconSmall, uint nIcons);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr SHGetFileInfo(string pszPath, uint dwFileAttributes, ref SHFILEINFO psfi, uint cbFileInfo, uint uFlags);
    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool DestroyIcon(IntPtr hIcon);
    [DllImport("kernel32.dll")]
    public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr FindWindow(string lpClassName, string lpWindowName);
    [DllImport("user32.dll")]
    public static extern bool IsIconic(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern bool BringWindowToTop(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);
    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

    public static void SetDarkTitleBar(IntPtr hwnd, bool enabled) {
        if (hwnd == IntPtr.Zero) return;
        try {
            int val = enabled ? 1 : 0;
            if (DwmSetWindowAttribute(hwnd, 20, ref val, sizeof(int)) != 0) {
                DwmSetWindowAttribute(hwnd, 19, ref val, sizeof(int));
            }
            SetWindowPos(hwnd, IntPtr.Zero, 0, 0, 0, 0, 0x0037u);
        } catch { }
    }

    public static bool FocusWindowByTitle(string title) {
        if (string.IsNullOrEmpty(title)) return false;
        IntPtr hWnd = FindWindow(null, title);
        if (hWnd == IntPtr.Zero) return false;
        if (IsIconic(hWnd)) {
            ShowWindow(hWnd, 9); // SW_RESTORE
        } else {
            ShowWindow(hWnd, 5); // SW_SHOW
        }
        const uint SWP_NOMOVE = 0x0002u;
        const uint SWP_NOSIZE = 0x0001u;
        const uint SWP_SHOWWINDOW = 0x0040u;
        SetWindowPos(hWnd, new IntPtr(-1), 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_SHOWWINDOW);
        SetWindowPos(hWnd, new IntPtr(-2), 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_SHOWWINDOW);
        BringWindowToTop(hWnd);
        SetForegroundWindow(hWnd);
        return true;
    }

    public static IntPtr GetShellIconHandle(string path, bool isDirectory) {
        const uint SHGFI_ICON = 0x000000100u;
        const uint SHGFI_LARGEICON = 0x000000000u;
        const uint SHGFI_USEFILEATTRIBUTES = 0x000000010u;
        const uint FILE_ATTRIBUTE_DIRECTORY = 0x00000010u;
        const uint FILE_ATTRIBUTE_NORMAL = 0x00000080u;

        SHFILEINFO shfi = new SHFILEINFO();
        uint cbSize = (uint)Marshal.SizeOf(typeof(SHFILEINFO));

        if (!string.IsNullOrEmpty(path)) {
            SHGetFileInfo(path, 0u, ref shfi, cbSize, SHGFI_ICON | SHGFI_LARGEICON);
            if (shfi.hIcon != IntPtr.Zero) {
                return shfi.hIcon;
            }
        }

        shfi = new SHFILEINFO();
        uint attrs = isDirectory ? FILE_ATTRIBUTE_DIRECTORY : FILE_ATTRIBUTE_NORMAL;
        string fallbackName = isDirectory ? "folder" : (string.IsNullOrEmpty(path) ? "file" : path);
        SHGetFileInfo(fallbackName, attrs, ref shfi, cbSize, SHGFI_ICON | SHGFI_LARGEICON | SHGFI_USEFILEATTRIBUTES);
        return shfi.hIcon;
    }
}
"@ -ErrorAction SilentlyContinue
}

if (-not ([System.Management.Automation.PSTypeName]'MonitorMetricsHelper').Type) {
    Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;

public class MonitorMetricsInfo {
    public string Device;
    public bool IsPrimary;
    public int Dpi;
    public int ScreenX;
    public int ScreenY;
    public int ScreenW;
    public int ScreenH;
    public int WorkX;
    public int WorkY;
    public int WorkW;
    public int WorkH;
}

public class MonitorMetricsHelper {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct MONITORINFOEX {
        public int cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public uint dwFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string szDevice;
    }

    private delegate bool MonitorEnumDelegate(IntPtr hMonitor, IntPtr hdcMonitor, ref RECT lprcMonitor, IntPtr dwData);

    [DllImport("user32.dll")]
    private static extern bool EnumDisplayMonitors(IntPtr hdc, IntPtr lprcClip, MonitorEnumDelegate lpfnEnum, IntPtr dwData);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFOEX lpmi);

    [DllImport("user32.dll")]
    private static extern IntPtr SetThreadDpiAwarenessContext(IntPtr dpiContext);

    [DllImport("shcore.dll")]
    private static extern int GetDpiForMonitor(IntPtr hmonitor, int dpiType, out uint dpiX, out uint dpiY);

    [DllImport("shcore.dll")]
    private static extern int GetProcessDpiAwareness(IntPtr hprocess, out int awareness);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr OpenProcess(uint dwDesiredAccess, bool bInheritHandle, int dwProcessId);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool CloseHandle(IntPtr hObject);

    public static MonitorMetricsInfo[] GetMonitors() {
        var result = new List<MonitorMetricsInfo>();
        IntPtr prevCtx = IntPtr.Zero;
        try {
            // Switch only this thread temporarily to Per-Monitor-V2 to read true physical bounds & per-monitor DPI
            prevCtx = SetThreadDpiAwarenessContext(new IntPtr(-4));
        } catch { }

        try {
            EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, delegate(IntPtr hMon, IntPtr hdc, ref RECT rc, IntPtr data) {
                var mi = new MONITORINFOEX();
                mi.cbSize = Marshal.SizeOf(typeof(MONITORINFOEX));
                if (GetMonitorInfo(hMon, ref mi)) {
                    uint dpiX = 96, dpiY = 96;
                    try {
                        if (GetDpiForMonitor(hMon, 0, out dpiX, out dpiY) != 0 || dpiX == 0) {
                            dpiX = 96;
                        }
                    } catch {
                        dpiX = 96;
                    }
                    result.Add(new MonitorMetricsInfo {
                        Device = mi.szDevice ?? "",
                        IsPrimary = (mi.dwFlags & 1u) != 0,
                        Dpi = (int)dpiX,
                        ScreenX = mi.rcMonitor.Left,
                        ScreenY = mi.rcMonitor.Top,
                        ScreenW = mi.rcMonitor.Right - mi.rcMonitor.Left,
                        ScreenH = mi.rcMonitor.Bottom - mi.rcMonitor.Top,
                        WorkX = mi.rcWork.Left,
                        WorkY = mi.rcWork.Top,
                        WorkW = mi.rcWork.Right - mi.rcWork.Left,
                        WorkH = mi.rcWork.Bottom - mi.rcWork.Top
                    });
                }
                return true;
            }, IntPtr.Zero);
        } finally {
            if (prevCtx != IntPtr.Zero) {
                try { SetThreadDpiAwarenessContext(prevCtx); } catch { }
            }
        }
        return result.ToArray();
    }

    public static int GetRainmeterDpiAwareness() {
        Process[] procs = null;
        try {
            procs = Process.GetProcessesByName("Rainmeter");
            if (procs == null || procs.Length == 0) return -1;
            IntPtr hProc = OpenProcess(0x1000u, false, procs[0].Id);
            if (hProc == IntPtr.Zero) return -1;
            try {
                int awareness = -1;
                if (GetProcessDpiAwareness(hProc, out awareness) == 0) {
                    return awareness;
                }
            } finally {
                CloseHandle(hProc);
            }
        } catch { } finally {
            if (procs != null) {
                foreach (var p in procs) {
                    try { p.Dispose(); } catch { }
                }
            }
        }
        return -1;
    }
}
"@
}

# Hide the black console window while allowing Windows Forms GUI windows to display normally
$consoleHwnd = [IconExtractor]::GetConsoleWindow()
if ($consoleHwnd -ne [IntPtr]::Zero) {
    [void][IconExtractor]::ShowWindow($consoleHwnd, 0)
}
[System.Windows.Forms.Application]::EnableVisualStyles()

$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Resource = Join-Path $Root "@Resources"
$DataFile = Join-Path $Resource "Data.json"
$IconDir = Join-Path $Root "Icons"
if (!(Test-Path $IconDir)) {
    New-Item -ItemType Directory -Path $IconDir -Force | Out-Null
}
$DefaultAppIcon = Join-Path $IconDir "app_default.png"
if (!(Test-Path $DefaultAppIcon)) {
    try {
        $defBmp = [Drawing.SystemIcons]::Application.ToBitmap()
        try { $defBmp.Save($DefaultAppIcon, [Drawing.Imaging.ImageFormat]::Png) } finally { $defBmp.Dispose() }
    } catch {}
}
$FolderRoot = Join-Path $Root "Folders"
$FolderTemplate = Join-Path $Resource "FolderTemplate.inc"
$RainmeterExe = Join-Path $env:ProgramFiles "Rainmeter\Rainmeter.exe"
if (!(Test-Path $RainmeterExe)) {
    $RainmeterExe = Join-Path ${env:ProgramFiles(x86)} "Rainmeter\Rainmeter.exe"
}
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$Utf16LeBom = New-Object System.Text.UnicodeEncoding($false, $true)

function Test-IsUtf16LeBom([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path) -or !(Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    try {
        $fs = [IO.File]::OpenRead($Path)
        try {
            if ($fs.Length -lt 2) { return $false }
            $b0 = $fs.ReadByte()
            $b1 = $fs.ReadByte()
            return ($b0 -eq 0xFF -and $b1 -eq 0xFE)
        } finally {
            $fs.Dispose()
        }
    } catch {
        return $false
    }
}

function Read-IniText([string]$Path) {
    return [IO.File]::ReadAllText($Path)
}

function Write-IniText([string]$Path, [string]$Content) {
    [IO.File]::WriteAllText($Path, $Content, $Utf16LeBom)
}

function Get-RainmeterIniPath {
    $appDataIni = Join-Path $env:APPDATA "Rainmeter\Rainmeter.ini"
    if (Test-Path -LiteralPath $appDataIni) { return $appDataIni }
    if (![string]::IsNullOrWhiteSpace($RainmeterExe)) {
        $portableIni = Join-Path (Split-Path -Parent $RainmeterExe) "Rainmeter.ini"
        if (Test-Path -LiteralPath $portableIni) { return $portableIni }
    }
    try {
        $rmProcs = [Diagnostics.Process]::GetProcessesByName("Rainmeter")
        try {
            if ($rmProcs -and $rmProcs.Length -gt 0) {
                $exeDir = Split-Path -Parent $rmProcs[0].MainModule.FileName
                $procIni = Join-Path $exeDir "Rainmeter.ini"
                if (Test-Path -LiteralPath $procIni) { return $procIni }
            }
        } finally {
            if ($rmProcs) { foreach ($p in $rmProcs) { try { $p.Dispose() } catch {} } }
        }
    } catch {}
    return ""
}

function Get-RainmeterSkinPosition([string]$ConfigPath) {
    if ([string]::IsNullOrWhiteSpace($ConfigPath)) { return $null }
    $rmIni = Get-RainmeterIniPath
    if ([string]::IsNullOrWhiteSpace($rmIni)) { return $null }
    try {
        $text = Read-IniText $rmIni
        $escapedSec = [Regex]::Escape($ConfigPath)
        $m = [Regex]::Match($text, "(?ims)^\[$escapedSec\]\s*\r?\n(.*?)(?=^\[|\z)")
        if (!$m.Success) { return $null }
        $body = $m.Groups[1].Value
        $wx = $null; $wy = $null
        if ($body -match '(?m)^WindowX=([^\r\n]+)') {
            $rawX = $matches[1].Trim()
            if ($rawX -match '^-?\d+(?:\.\d+)?[RrBb%]?$') { $wx = $rawX }
        }
        if ($body -match '(?m)^WindowY=([^\r\n]+)') {
            $rawY = $matches[1].Trim()
            if ($rawY -match '^-?\d+(?:\.\d+)?[RrBb%]?$') { $wy = $rawY }
        }
        if ($null -ne $wx -and $null -ne $wy) {
            return @{ X = $wx; Y = $wy }
        }
    } catch {}
    return $null
}

function Get-PrimaryWorkOrigin {
    $originX = 0
    $originY = 0
    try {
        $mons = [MonitorMetricsHelper]::GetMonitors()
        if ($null -ne $mons) {
            foreach ($m in $mons) {
                if ($m.IsPrimary) {
                    $originX = [int]$m.WorkX
                    $originY = [int]$m.WorkY
                    break
                }
            }
        }
    } catch {}
    return @{ X = $originX; Y = $originY }
}

function Get-DefaultFolderGridPosition([int]$Index, [double]$FolderSizeNum = 1.0, $Origin = $null) {
    $ox = if ($null -ne $Origin) { [int]$Origin.X } else { 0 }
    $oy = if ($null -ne $Origin) { [int]$Origin.Y } else { 0 }
    $gridScale = [Math]::Max(1.0, $FolderSizeNum)
    $gx = $ox + 36 + (($Index % 5) * [int][Math]::Round(124 * $gridScale))
    $gy = $oy + 18 + ([Math]::Floor($Index / 5) * [int][Math]::Round(100 * $gridScale))
    return @{ X = [int]$gx; Y = [int]$gy }
}

function Test-FolderNameExists($Folders, [string]$CandidateName, [string]$ExcludeId = "") {
    if ($null -eq $Folders -or [string]::IsNullOrWhiteSpace($CandidateName)) { return $false }
    $candTrim = $CandidateName.Trim()
    $candDir = Get-FolderDirectoryName $candTrim
    foreach ($f in $Folders) {
        if ($null -eq $f) { continue }
        if (![string]::IsNullOrEmpty($ExcludeId) -and [string]$f.id -eq $ExcludeId) { continue }
        $fName = [string]$f.name
        if ($fName.Equals($candTrim, [StringComparison]::OrdinalIgnoreCase)) { return $true }
        if ((Get-FolderDirectoryName $fName).Equals($candDir, [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}
$MonitorMetricsFile = Join-Path $Resource "MonitorMetrics.lua"

function Normalize-HexColor([string]$HexColor) {
    if ([string]::IsNullOrWhiteSpace($HexColor)) { return "" }
    $clean = $HexColor.Trim().TrimStart('#')
    if ($clean -match '^[0-9A-Fa-f]{6}$') {
        return "#" + $clean.ToUpperInvariant()
    }
    return ""
}

function Blend-Rgb([int[]]$ColorA, [int[]]$ColorB, [double]$Weight) {
    $outR = [int][Math]::Round($ColorA[0] + (($ColorB[0] - $ColorA[0]) * $Weight))
    $outG = [int][Math]::Round($ColorA[1] + (($ColorB[1] - $ColorA[1]) * $Weight))
    $outB = [int][Math]::Round($ColorA[2] + (($ColorB[2] - $ColorA[2]) * $Weight))
    $outR = [Math]::Max(0, [Math]::Min(255, $outR))
    $outG = [Math]::Max(0, [Math]::Min(255, $outG))
    $outB = [Math]::Max(0, [Math]::Min(255, $outB))
    return "$outR,$outG,$outB"
}

function Get-FolderTintPalette([string]$AccentHex) {
    $norm = Normalize-HexColor $AccentHex
    if ([string]::IsNullOrEmpty($norm)) {
        return [ordered]@{
            FolderAccent        = ""
            FolderFillTopRGB    = "38,43,56"
            FolderFillRGB       = "30,34,44"
            FolderFillBotRGB    = "23,26,35"
            FolderBorderRGB     = "255,255,255"
            FolderBorderAlpha   = 65
            FolderGlowRGB       = "255,255,255"
            FolderGlowAlpha     = 65
            FolderOuterGlowA1   = 26
            FolderOuterGlowA2   = 10
            PopupFillTopRGB     = "28,32,43"
            PopupFillRGB        = "22,25,34"
            PopupFillBotRGB     = "17,20,28"
            PopupBorderRGB      = "255,255,255"
            PopupBorderAlpha    = 55
            PopupInnerGlowRGB   = "255,255,255"
            PopupInnerGlowAlpha = 65
            PopupGlowRGB        = "0,0,0"
            PopupGlowA1         = 34
            PopupGlowA2         = 21
            PopupGlowA3         = 11
            PopupGlowA4         = 5
            SelFillRGB          = "130,175,255"
            SelBorderRGB        = "140,190,255"
            SelPillTopRGB       = "48,114,232"
            SelPillBotRGB       = "34,92,206"
        }
    }

    $r = [Convert]::ToInt32($norm.Substring(1, 2), 16)
    $g = [Convert]::ToInt32($norm.Substring(3, 2), 16)
    $b = [Convert]::ToInt32($norm.Substring(5, 2), 16)
    $raw = @($r, $g, $b)
    $white = @(255, 255, 255)

    # Luminance-aware balancing keeps bright tints deep/legible and dark tints visibly rimmed
    $lum = ((0.299 * $r) + (0.587 * $g) + (0.114 * $b)) / 255.0
    $fillScale = if ($lum -gt 0.75) { 0.72 } elseif ($lum -gt 0.55) { 0.88 } else { 1.0 }
    $fillAccent = @(
        [int][Math]::Round($r * $fillScale),
        [int][Math]::Round($g * $fillScale),
        [int][Math]::Round($b * $fillScale)
    )

    $rimLift = if ($lum -lt 0.25) { 0.35 } else { 0.18 }
    $glowLift = if ($lum -lt 0.25) { 0.22 } else { 0.08 }
    $rimAccent = @(
        [int][Math]::Round($r + ((255 - $r) * $rimLift)),
        [int][Math]::Round($g + ((255 - $g) * $rimLift)),
        [int][Math]::Round($b + ((255 - $b) * $rimLift))
    )

    return [ordered]@{
        FolderAccent        = $norm
        FolderFillTopRGB    = (Blend-Rgb @(38, 43, 56) $fillAccent 0.34)
        FolderFillRGB       = (Blend-Rgb @(30, 34, 44) $fillAccent 0.27)
        FolderFillBotRGB    = (Blend-Rgb @(22, 25, 34) $fillAccent 0.20)
        FolderBorderRGB     = (Blend-Rgb $white $rimAccent 0.72)
        FolderBorderAlpha   = 125
        FolderGlowRGB       = (Blend-Rgb $white $rimAccent 0.42)
        FolderGlowAlpha     = 95
        FolderOuterGlowA1   = 38
        FolderOuterGlowA2   = 16
        PopupFillTopRGB     = (Blend-Rgb @(28, 32, 43) $fillAccent 0.18)
        PopupFillRGB        = (Blend-Rgb @(22, 25, 34) $fillAccent 0.13)
        PopupFillBotRGB     = (Blend-Rgb @(17, 20, 28) $fillAccent 0.09)
        PopupBorderRGB      = (Blend-Rgb $white $rimAccent 0.75)
        PopupBorderAlpha    = 115
        PopupInnerGlowRGB   = (Blend-Rgb $white $rimAccent 0.50)
        PopupInnerGlowAlpha = 90
        PopupGlowRGB        = (Blend-Rgb $raw $white $glowLift)
        PopupGlowA1         = 46
        PopupGlowA2         = 28
        PopupGlowA3         = 15
        PopupGlowA4         = 7
        SelFillRGB          = (Blend-Rgb $white $rimAccent 0.78)
        SelBorderRGB        = (Blend-Rgb $white $rimAccent 0.85)
        SelPillTopRGB       = (Blend-Rgb @(18, 22, 34) $fillAccent 0.82)
        SelPillBotRGB       = (Blend-Rgb @(12, 16, 26) $fillAccent 0.68)
    }
}

function Write-MonitorMetrics {
    try {
        $mons = [MonitorMetricsHelper]::GetMonitors()
        if ($null -eq $mons -or $mons.Length -eq 0) { return }
        $awareness = [MonitorMetricsHelper]::GetRainmeterDpiAwareness()
        $primaryDpi = 96
        foreach ($m in $mons) {
            if ($m.IsPrimary -and $m.Dpi -gt 0) {
                $primaryDpi = [int]$m.Dpi
                break
            }
        }

        $lines = New-Object System.Collections.Generic.List[string]
        $lines.Add("-- Auto-generated by FolderManager.ps1 (Per-Monitor-V2 DPI & physical display metrics)")
        $lines.Add("return {")
        $lines.Add("    primaryDpi = $primaryDpi,")
        $lines.Add("    rainmeterDpiAwareness = $awareness,")
        $lines.Add("    monitors = {")
        foreach ($m in $mons) {
            $primStr = if ($m.IsPrimary) { "true" } else { "false" }
            $lines.Add("        { isPrimary = $primStr, dpi = $($m.Dpi), sx = $($m.ScreenX), sy = $($m.ScreenY), sw = $($m.ScreenW), sh = $($m.ScreenH), wx = $($m.WorkX), wy = $($m.WorkY), ww = $($m.WorkW), wh = $($m.WorkH) },")
        }
        $lines.Add("    }")
        $lines.Add("}")

        $newContent = ($lines -join "`r`n") + "`r`n"
        if (Test-Path $MonitorMetricsFile) {
            $oldContent = [IO.File]::ReadAllText($MonitorMetricsFile, $Utf8NoBom)
            if ($oldContent -eq $newContent) { return }
        }
        [IO.File]::WriteAllText($MonitorMetricsFile, $newContent, $Utf8NoBom)
    } catch {
        # Non-fatal: FolderPopup.lua falls back cleanly to live Rainmeter monitor variables
    }
}

function Invoke-RainmeterBangs([string[]]$Bangs, [switch]$Wait) {
    if (!(Test-Path $RainmeterExe) -or $null -eq $Bangs -or $Bangs.Length -eq 0) { return }
    $sb = New-Object System.Text.StringBuilder
    foreach ($bang in $Bangs) {
        if ([string]::IsNullOrEmpty($bang)) { continue }
        if ($sb.Length -gt 0 -and ($sb.Length + $bang.Length) -gt 6000) {
            $p = Start-Process -FilePath $RainmeterExe -ArgumentList $sb.ToString() -WindowStyle Hidden -PassThru
            if ($Wait -and $null -ne $p) { try { [void]$p.WaitForExit(1500) } catch {} }
            [void]$sb.Clear()
        }
        [void]$sb.Append($bang)
    }
    if ($sb.Length -gt 0) {
        $p = Start-Process -FilePath $RainmeterExe -ArgumentList $sb.ToString() -WindowStyle Hidden -PassThru
        if ($Wait -and $null -ne $p) { try { [void]$p.WaitForExit(1500) } catch {} }
    }
}

function Load-UnlockedImage([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $ms = New-Object IO.MemoryStream(,$bytes)
    try {
        $tmp = [Drawing.Image]::FromStream($ms)
        try {
            return New-Object Drawing.Bitmap($tmp)
        } finally {
            $tmp.Dispose()
        }
    } finally {
        $ms.Dispose()
    }
}

function Save-IconAsPng([string]$SourcePath, [string]$DestinationPath) {
    $bmp = Load-UnlockedImage $SourcePath
    try {
        $bmp.Save($DestinationPath, [Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $bmp.Dispose()
    }
}

function New-MissingBadgeBitmap([Drawing.Bitmap]$SourceBmp) {
    $size = 48
    $out = New-Object Drawing.Bitmap($size, $size, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($out)
    try {
        $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.Clear([Drawing.Color]::Transparent)

        # Draw dimmed source icon (~52% opacity)
        $cm = New-Object Drawing.Imaging.ColorMatrix
        $cm.Matrix33 = 0.52
        $ia = New-Object Drawing.Imaging.ImageAttributes
        try {
            $ia.SetColorMatrix($cm, [Drawing.Imaging.ColorMatrixFlag]::Default, [Drawing.Imaging.ColorAdjustType]::Bitmap)
            $destRect = New-Object Drawing.Rectangle(2, 2, ($size - 4), ($size - 4))
            $g.DrawImage($SourceBmp, $destRect, 0, 0, $SourceBmp.Width, $SourceBmp.Height, [Drawing.GraphicsUnit]::Pixel, $ia)
        } finally {
            $ia.Dispose()
        }

        # Crisp red circular '!' warning badge in top-right corner
        $badgeD = 18
        $bx = $size - $badgeD - 1
        $by = 1
        $bgBrush = New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(245, 220, 38, 38))
        $rimPen = New-Object Drawing.Pen([Drawing.Color]::FromArgb(230, 18, 20, 28), 1.5)
        $whiteBrush = New-Object Drawing.SolidBrush([Drawing.Color]::White)
        $whitePen = New-Object Drawing.Pen([Drawing.Color]::White, 2.2)
        $whitePen.StartCap = [Drawing.Drawing2D.LineCap]::Round
        $whitePen.EndCap = [Drawing.Drawing2D.LineCap]::Round
        try {
            $g.FillEllipse($bgBrush, $bx, $by, $badgeD, $badgeD)
            $g.DrawEllipse($rimPen, $bx, $by, $badgeD, $badgeD)
            $cx = $bx + ($badgeD / 2.0)
            $g.DrawLine($whitePen, [float]$cx, [float]($by + 4.5), [float]$cx, [float]($by + 10.0))
            $g.FillEllipse($whiteBrush, [float]($cx - 1.3), [float]($by + 12.2), [float]2.6, [float]2.6)
        } finally {
            $bgBrush.Dispose(); $rimPen.Dispose(); $whiteBrush.Dispose(); $whitePen.Dispose()
        }
    } finally {
        $g.Dispose()
    }
    return $out
}

function Invoke-RelocateShortcut($App) {
    if ($null -eq $App) { return $false }
    $dlg = New-Object Windows.Forms.OpenFileDialog
    try {
        $dlg.Title = "Locate New Target for '$($App.name)'"
        $dlg.Filter = "All files (*.*)|*.*"
        $dlg.DereferenceLinks = $false
        $dlg.Multiselect = $false
        $dlg.CheckFileExists = $true
        $curPath = [string]$App.path
        if (![string]::IsNullOrWhiteSpace($curPath)) {
            try {
                $parentDir = Split-Path -Parent $curPath
                if (![string]::IsNullOrWhiteSpace($parentDir) -and (Test-Path -LiteralPath $parentDir -PathType Container)) {
                    $dlg.InitialDirectory = $parentDir
                }
            } catch {}
        }
        if ($dlg.ShowDialog() -ne "OK") { return $false }
        $newPath = $dlg.FileName
        if ([string]::IsNullOrWhiteSpace($newPath) -or !(Test-Path -LiteralPath $newPath)) { return $false }

        $App.path = $newPath
        $curIcon = if ($App.PSObject.Properties['icon']) { [string]$App.icon } else { "" }
        if ([string]::IsNullOrWhiteSpace($curIcon) -or $curIcon -like "app_*") {
            $newIconFile = "app_" + [Guid]::NewGuid().ToString("N") + ".png"
            Extract-Icon $newPath (Join-Path $IconDir $newIconFile)
            if ($App.PSObject.Properties['icon']) { $App.icon = $newIconFile }
            else { $App | Add-Member -NotePropertyName "icon" -NotePropertyValue $newIconFile -Force }
        }
        return $true
    } finally {
        $dlg.Dispose()
    }
}

function Show-BrokenShortcutDialog([string]$AppName, [string]$TargetPath, [string]$Reason = "", [bool]$DarkMode = $true) {
    $dlg = New-Object Windows.Forms.Form
    $fTitle = New-Object Drawing.Font("Segoe UI Semibold", 11)
    $fBody  = New-Object Drawing.Font("Segoe UI", 9.25)
    $fMono  = New-Object Drawing.Font("Consolas", 8.75)
    $fBtn   = New-Object Drawing.Font("Segoe UI Semibold", 9)
    try {
        $bg      = if ($DarkMode) { [Drawing.Color]::FromArgb(20, 24, 34) } else { [Drawing.Color]::FromArgb(248, 250, 252) }
        $fg      = if ($DarkMode) { [Drawing.Color]::FromArgb(241, 245, 249) } else { [Drawing.Color]::FromArgb(15, 23, 42) }
        $muted   = if ($DarkMode) { [Drawing.Color]::FromArgb(148, 163, 184) } else { [Drawing.Color]::FromArgb(100, 116, 139) }
        $boxBg   = if ($DarkMode) { [Drawing.Color]::FromArgb(14, 17, 25) } else { [Drawing.Color]::White }
        $danger  = if ($DarkMode) { [Drawing.Color]::FromArgb(248, 113, 113) } else { [Drawing.Color]::FromArgb(220, 38, 38) }
        $btnBg   = if ($DarkMode) { [Drawing.Color]::FromArgb(35, 42, 59) } else { [Drawing.Color]::FromArgb(226, 232, 240) }
        $btnBdr  = if ($DarkMode) { [Drawing.Color]::FromArgb(54, 64, 88) } else { [Drawing.Color]::FromArgb(198, 208, 223) }
        $accBg   = [Drawing.Color]::FromArgb(37, 99, 235)
        $delBg   = if ($DarkMode) { [Drawing.Color]::FromArgb(52, 24, 32) } else { [Drawing.Color]::FromArgb(254, 226, 226) }
        $delBdr  = if ($DarkMode) { [Drawing.Color]::FromArgb(120, 46, 62) } else { [Drawing.Color]::FromArgb(248, 113, 113) }

        $dlg.Text = "Broken Shortcut"
        $dlg.ClientSize = New-Object Drawing.Size(468, 204)
        $dlg.StartPosition = "CenterScreen"
        $dlg.FormBorderStyle = "FixedDialog"
        $dlg.MaximizeBox = $false
        $dlg.MinimizeBox = $false
        $dlg.TopMost = $true
        $dlg.BackColor = $bg
        $dlg.ForeColor = $fg

        $lblHead = New-Object Windows.Forms.Label
        $lblHead.Text = "Target not found: $AppName"
        $lblHead.Location = New-Object Drawing.Point(18, 16)
        $lblHead.Size = New-Object Drawing.Size(432, 24)
        $lblHead.Font = $fTitle
        $lblHead.ForeColor = $danger
        $lblHead.UseMnemonic = $false

        $lblDesc = New-Object Windows.Forms.Label
        $lblDesc.Text = if (![string]::IsNullOrWhiteSpace($Reason)) { $Reason } else { "The target file or folder may have been moved or uninstalled." }
        $lblDesc.Location = New-Object Drawing.Point(18, 44)
        $lblDesc.Size = New-Object Drawing.Size(432, 34)
        $lblDesc.Font = $fBody
        $lblDesc.ForeColor = $muted
        $lblDesc.UseMnemonic = $false

        $txtPath = New-Object Windows.Forms.TextBox
        $txtPath.Text = if ([string]::IsNullOrWhiteSpace($TargetPath)) { "(empty path)" } else { $TargetPath }
        $txtPath.Location = New-Object Drawing.Point(18, 86)
        $txtPath.Size = New-Object Drawing.Size(432, 46)
        $txtPath.Multiline = $true
        $txtPath.ReadOnly = $true
        $txtPath.BorderStyle = "FixedSingle"
        $txtPath.Font = $fMono
        $txtPath.BackColor = $boxBg
        $txtPath.ForeColor = $fg

        $btnRelocate = New-Object Windows.Forms.Button
        $btnRelocate.Text = "Relocate..."
        $btnRelocate.Location = New-Object Drawing.Point(18, 150)
        $btnRelocate.Size = New-Object Drawing.Size(112, 34)
        $btnRelocate.Font = $fBtn
        $btnRelocate.FlatStyle = "Flat"
        $btnRelocate.BackColor = $accBg
        $btnRelocate.ForeColor = [Drawing.Color]::White
        $btnRelocate.FlatAppearance.BorderColor = $accBg
        $btnRelocate.DialogResult = [Windows.Forms.DialogResult]::Yes

        $btnRemove = New-Object Windows.Forms.Button
        $btnRemove.Text = "Remove Shortcut"
        $btnRemove.Location = New-Object Drawing.Point(140, 150)
        $btnRemove.Size = New-Object Drawing.Size(134, 34)
        $btnRemove.Font = $fBtn
        $btnRemove.FlatStyle = "Flat"
        $btnRemove.BackColor = $delBg
        $btnRemove.ForeColor = $danger
        $btnRemove.FlatAppearance.BorderColor = $delBdr
        $btnRemove.DialogResult = [Windows.Forms.DialogResult]::No

        $btnClose = New-Object Windows.Forms.Button
        $btnClose.Text = "Close"
        $btnClose.Location = New-Object Drawing.Point(364, 150)
        $btnClose.Size = New-Object Drawing.Size(86, 34)
        $btnClose.Font = $fBtn
        $btnClose.FlatStyle = "Flat"
        $btnClose.BackColor = $btnBg
        $btnClose.ForeColor = $fg
        $btnClose.FlatAppearance.BorderColor = $btnBdr
        $btnClose.DialogResult = [Windows.Forms.DialogResult]::Cancel

        $dlg.Controls.AddRange(@($lblHead, $lblDesc, $txtPath, $btnRelocate, $btnRemove, $btnClose))
        $dlg.AcceptButton = $btnRelocate
        $dlg.CancelButton = $btnClose
        $dlg.Add_Shown({
            [IconExtractor]::SetDarkTitleBar($dlg.Handle, $DarkMode)
            $dlg.Activate()
        })

        $res = $dlg.ShowDialog()
        if ($res -eq [Windows.Forms.DialogResult]::Yes) { return "Relocate" }
        if ($res -eq [Windows.Forms.DialogResult]::No) { return "Remove" }
        return "Cancel"
    } finally {
        $fTitle.Dispose(); $fBody.Dispose(); $fMono.Dispose(); $fBtn.Dispose()
        $dlg.Dispose()
    }
}

function Add-ShortcutsToFolder($Folder, [string[]]$Paths) {
    if (!$Folder -or $null -eq $Paths -or $Paths.Length -eq 0) { return 0 }
    $list = New-Object System.Collections.Generic.List[object]
    if ($null -ne $Folder.shortcuts) {
        foreach ($existing in $Folder.shortcuts) {
            if ($null -ne $existing) { [void]$list.Add($existing) }
        }
    }

    $shell = $null
    $added = 0
    try {
        foreach ($path in $Paths) {
            if ([string]::IsNullOrWhiteSpace($path) -or !(Test-Path -LiteralPath $path)) { continue }
            $isDir = Test-Path -LiteralPath $path -PathType Container
            if (!$isDir -and $null -eq $shell -and [IO.Path]::GetExtension($path).Equals(".lnk", [StringComparison]::OrdinalIgnoreCase)) {
                $shell = New-Object -ComObject WScript.Shell
            }
            if ($isDir) {
                $trimmedPath = $path.TrimEnd('\', '/')
                $defaultName = [IO.Path]::GetFileName($trimmedPath)
                if ([string]::IsNullOrWhiteSpace($defaultName)) { $defaultName = $trimmedPath }
            } else {
                $defaultName = [IO.Path]::GetFileNameWithoutExtension($path)
            }
            $iconFile = "app_" + [Guid]::NewGuid().ToString("N") + ".png"
            Extract-Icon $path (Join-Path $IconDir $iconFile) $shell
            $newApp = [pscustomobject]@{
                id   = [Guid]::NewGuid().ToString("N")
                name = $defaultName
                path = $path
                icon = $iconFile
            }
            [void]$list.Add($newApp)
            $added++
        }
    } finally {
        if ($null -ne $shell) {
            [void][Runtime.InteropServices.Marshal]::ReleaseComObject($shell)
        }
    }

    if ($added -gt 0) {
        $Folder.shortcuts = $list.ToArray()
    }
    return $added
}

function Remove-OrphanedIcons($Data, [string[]]$ExistingIconPaths = $null) {
    if (!(Test-Path $IconDir)) { return }
    $referenced = New-Object "System.Collections.Generic.HashSet[string]" ([StringComparer]::OrdinalIgnoreCase)
    foreach ($f in @($Data.folders)) {
        if ($f.PSObject.Properties['icon'] -and ![string]::IsNullOrWhiteSpace([string]$f.icon)) {
            [void]$referenced.Add([string]$f.icon)
        }
        foreach ($s in @($f.shortcuts)) {
            if ($s.PSObject.Properties['icon'] -and ![string]::IsNullOrWhiteSpace([string]$s.icon)) {
                [void]$referenced.Add([string]$s.icon)
            }
        }
    }

    $files = if ($null -ne $ExistingIconPaths) { $ExistingIconPaths } else { [IO.Directory]::GetFiles($IconDir) }
    foreach ($filePath in $files) {
        $fileName = [IO.Path]::GetFileName($filePath)
        if ($fileName -match '^(app|custom|folder)_.+\.png$' -and !$referenced.Contains($fileName)) {
            Remove-Item -LiteralPath $filePath -Force -ErrorAction SilentlyContinue
        }
    }
}


if (-not ([System.Management.Automation.PSTypeName]'ModernSlider').Type) {
    Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public static class ModernWin32 {
    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, string lParam);

    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    public static void SetDarkTitleBar(IntPtr hwnd, bool enabled) {
        if (hwnd == IntPtr.Zero) return;
        try {
            int val = enabled ? 1 : 0;
            if (DwmSetWindowAttribute(hwnd, 20, ref val, sizeof(int)) != 0) {
                DwmSetWindowAttribute(hwnd, 19, ref val, sizeof(int));
            }
            // Force immediate non-client titlebar repaint (SWP_NOSIZE|SWP_NOMOVE|SWP_NOZORDER|SWP_NOACTIVATE|SWP_FRAMECHANGED)
            SetWindowPos(hwnd, IntPtr.Zero, 0, 0, 0, 0, 0x0037u);
        } catch { }
    }

    public static void SetCueBanner(IntPtr hwnd, string text) {
        if (hwnd == IntPtr.Zero) return;
        try {
            SendMessage(hwnd, 0x1501, new IntPtr(1), text ?? "");
        } catch { }
    }

    public static GraphicsPath CreateRoundRect(RectangleF rect, float radius) {
        GraphicsPath path = new GraphicsPath();
        if (radius <= 0.5f || rect.Width <= 1f || rect.Height <= 1f) {
            path.AddRectangle(rect);
            return path;
        }
        float d = Math.Min(radius * 2f, Math.Min(rect.Width, rect.Height));
        path.AddArc(rect.X, rect.Y, d, d, 180f, 90f);
        path.AddArc(rect.Right - d, rect.Y, d, d, 270f, 90f);
        path.AddArc(rect.Right - d, rect.Bottom - d, d, d, 0f, 90f);
        path.AddArc(rect.X, rect.Bottom - d, d, d, 90f, 90f);
        path.CloseFigure();
        return path;
    }
}

public class ListViewDropTarget {
    public bool IsValid { get; set; }
    public bool IsNoOp { get; set; }
    public int InsertSlot { get; set; }
    public int FinalIndex { get; set; }
    public int TargetItemIndex { get; set; }
    public bool InsertAfter { get; set; }
    public Rectangle BarRect { get; set; }
}

public class ModernListView : ListView {
    [DllImport("user32.dll")]
    private static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, IntPtr lParam);

    private const int WM_PAINT = 0x000F;
    private const int WM_HSCROLL = 0x0114;
    private const int WM_VSCROLL = 0x0115;
    private const int WM_MOUSEWHEEL = 0x020A;
    private const int SB_LINEUP = 0;
    private const int SB_LINEDOWN = 1;

    private int _dropInsertSlot = -1;
    private int _dragSourceIndex = -1;
    private Rectangle _dropBarRect = Rectangle.Empty;
    private long _lastAutoScrollTick = 0;

    public Color DropIndicatorColor { get; set; }

    public ModernListView() {
        this.DoubleBuffered = true;
        this.SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.EnableNotifyMessage, true);
        this.DropIndicatorColor = Color.FromArgb(59, 130, 246);
    }

    public ListViewDropTarget ComputeDropTarget(Point clientPt, int sourceIndex) {
        ListViewDropTarget res = new ListViewDropTarget();
        res.IsValid = false;
        res.IsNoOp = false;
        res.InsertSlot = -1;
        res.FinalIndex = -1;
        res.TargetItemIndex = -1;
        res.InsertAfter = false;
        res.BarRect = Rectangle.Empty;

        int count = this.Items.Count;
        if (count <= 0) return res;

        // Partition items into visual rows (items in LargeIcon/AutoArrange flow left-to-right, top-to-bottom)
        List<int> rowStarts = new List<int>();
        List<int> rowEnds = new List<int>();
        List<int> rowTops = new List<int>();
        List<int> rowBottoms = new List<int>();

        int curStart = 0;
        Rectangle firstB = this.Items[0].Bounds;
        int curTop = firstB.Top;
        int curBottom = firstB.Bottom;

        for (int i = 1; i < count; i++) {
            Rectangle b = this.Items[i].Bounds;
            int rowH = Math.Max(24, curBottom - curTop);
            if (Math.Abs(b.Top - curTop) > rowH / 2) {
                rowStarts.Add(curStart);
                rowEnds.Add(i - 1);
                rowTops.Add(curTop);
                rowBottoms.Add(curBottom);
                curStart = i;
                curTop = b.Top;
                curBottom = b.Bottom;
            } else {
                if (b.Top < curTop) curTop = b.Top;
                if (b.Bottom > curBottom) curBottom = b.Bottom;
            }
        }
        rowStarts.Add(curStart);
        rowEnds.Add(count - 1);
        rowTops.Add(curTop);
        rowBottoms.Add(curBottom);

        int rowCount = rowStarts.Count;
        int insertSlot = count;
        int targetItemIndex = count - 1;
        bool insertAfter = true;
        Rectangle barRect = Rectangle.Empty;

        // Dropping well below the last row always appends to the end
        if (clientPt.Y > rowBottoms[rowCount - 1] + 18) {
            Rectangle lastB = this.Items[count - 1].Bounds;
            Rectangle lastIcon = this.Items[count - 1].GetBounds(ItemBoundsPortion.Icon);
            int barX = Math.Min(Math.Max(4, this.ClientSize.Width - 6), lastB.Right + 4);
            int top = (lastIcon.Height > 0 ? lastIcon.Top : lastB.Top) - 2;
            int h = Math.Max(44, Math.Min(Math.Max(44, lastB.Height - 4), 68));
            barRect = new Rectangle(barX - 2, Math.Max(2, top), 4, h);
        } else {
            // Find the visual row containing or nearest vertically to clientPt.Y
            int chosenRow = rowCount - 1;
            if (clientPt.Y <= rowTops[0]) {
                chosenRow = 0;
            } else if (clientPt.Y >= rowBottoms[rowCount - 1]) {
                chosenRow = rowCount - 1;
            } else {
                int bestDist = int.MaxValue;
                for (int r = 0; r < rowCount; r++) {
                    if (clientPt.Y >= rowTops[r] && clientPt.Y <= rowBottoms[r]) {
                        chosenRow = r;
                        break;
                    }
                    int midY = (rowTops[r] + rowBottoms[r]) / 2;
                    int dist = Math.Abs(clientPt.Y - midY);
                    if (dist < bestDist) {
                        bestDist = dist;
                        chosenRow = r;
                    }
                }
            }

            int rStart = rowStarts[chosenRow];
            int rEnd = rowEnds[chosenRow];
            bool placed = false;

            for (int k = rStart; k <= rEnd; k++) {
                Rectangle b = this.Items[k].Bounds;
                Rectangle iconB = this.Items[k].GetBounds(ItemBoundsPortion.Icon);
                int midX = (iconB.Width > 0) ? (iconB.Left + iconB.Width / 2) : (b.Left + b.Width / 2);
                if (clientPt.X < midX) {
                    insertSlot = k;
                    targetItemIndex = k;
                    insertAfter = false;
                    int barX;
                    if (k == rStart) {
                        barX = Math.Max(4, b.Left - 4);
                    } else {
                        Rectangle prevB = this.Items[k - 1].Bounds;
                        barX = (prevB.Right + b.Left) / 2;
                    }
                    int top = (iconB.Height > 0 ? iconB.Top : b.Top) - 2;
                    int h = Math.Max(44, Math.Min(Math.Max(44, b.Height - 4), 68));
                    barRect = new Rectangle(barX - 2, Math.Max(2, top), 4, h);
                    placed = true;
                    break;
                }
            }

            if (!placed) {
                insertSlot = rEnd + 1;
                targetItemIndex = rEnd;
                insertAfter = true;
                Rectangle lastB = this.Items[rEnd].Bounds;
                Rectangle lastIcon = this.Items[rEnd].GetBounds(ItemBoundsPortion.Icon);
                int barX = Math.Min(Math.Max(4, this.ClientSize.Width - 6), lastB.Right + 4);
                int top = (lastIcon.Height > 0 ? lastIcon.Top : lastB.Top) - 2;
                int h = Math.Max(44, Math.Min(Math.Max(44, lastB.Height - 4), 68));
                barRect = new Rectangle(barX - 2, Math.Max(2, top), 4, h);
            }
        }

        int finalIdx = insertSlot;
        if (sourceIndex >= 0 && insertSlot > sourceIndex) {
            finalIdx = insertSlot - 1;
        }
        if (finalIdx < 0) finalIdx = 0;
        if (finalIdx >= count) finalIdx = count - 1;

        bool isNoOp = (sourceIndex >= 0 && (insertSlot == sourceIndex || insertSlot == sourceIndex + 1));

        res.IsValid = true;
        res.IsNoOp = isNoOp;
        res.InsertSlot = insertSlot;
        res.FinalIndex = finalIdx;
        res.TargetItemIndex = targetItemIndex;
        res.InsertAfter = insertAfter;
        res.BarRect = barRect;
        return res;
    }

    public void SetDragSource(int sourceIndex) {
        if (!this.IsHandleCreated || this.IsDisposed) {
            _dragSourceIndex = sourceIndex;
            return;
        }
        if (_dragSourceIndex == sourceIndex) return;
        int oldSource = _dragSourceIndex;
        _dragSourceIndex = sourceIndex;
        if (oldSource >= 0 && oldSource < this.Items.Count) {
            this.Invalidate(Rectangle.Inflate(this.Items[oldSource].Bounds, 4, 4));
        }
        if (_dragSourceIndex >= 0 && _dragSourceIndex < this.Items.Count) {
            this.Invalidate(Rectangle.Inflate(this.Items[_dragSourceIndex].Bounds, 4, 4));
        }
        this.Update();
    }

    public void SetDropIndicator(int insertSlot, Rectangle barRect, int sourceIndex) {
        if (!this.IsHandleCreated || this.IsDisposed) return;
        bool sameBar = (_dropInsertSlot == insertSlot && _dropBarRect == barRect);
        bool sameSrc = (_dragSourceIndex == sourceIndex);
        if (sameBar && sameSrc) return;

        Rectangle oldBar = _dropBarRect;
        int oldSrc = _dragSourceIndex;
        _dropInsertSlot = insertSlot;
        _dropBarRect = barRect;
        _dragSourceIndex = sourceIndex;

        if (!oldBar.IsEmpty) {
            this.Invalidate(Rectangle.Inflate(oldBar, 10, 10));
        }
        if (!_dropBarRect.IsEmpty) {
            this.Invalidate(Rectangle.Inflate(_dropBarRect, 10, 10));
        }
        if (!sameSrc) {
            if (oldSrc >= 0 && oldSrc < this.Items.Count) {
                this.Invalidate(Rectangle.Inflate(this.Items[oldSrc].Bounds, 4, 4));
            }
            if (_dragSourceIndex >= 0 && _dragSourceIndex < this.Items.Count) {
                this.Invalidate(Rectangle.Inflate(this.Items[_dragSourceIndex].Bounds, 4, 4));
            }
        }
        this.Update();
    }

    public void ClearDropIndicator() {
        if (_dropInsertSlot == -1 && _dropBarRect.IsEmpty) return;
        Rectangle oldBar = _dropBarRect;
        _dropInsertSlot = -1;
        _dropBarRect = Rectangle.Empty;
        if (this.IsHandleCreated && !this.IsDisposed && !oldBar.IsEmpty) {
            this.Invalidate(Rectangle.Inflate(oldBar, 10, 10));
            this.Update();
        }
    }

    public void ClearDragState() {
        Rectangle oldBar = _dropBarRect;
        int oldSrc = _dragSourceIndex;
        bool hadAny = (_dropInsertSlot != -1 || !_dropBarRect.IsEmpty || _dragSourceIndex != -1);
        _dropInsertSlot = -1;
        _dragSourceIndex = -1;
        _dropBarRect = Rectangle.Empty;
        if (hadAny && this.IsHandleCreated && !this.IsDisposed) {
            if (!oldBar.IsEmpty) {
                this.Invalidate(Rectangle.Inflate(oldBar, 10, 10));
            }
            if (oldSrc >= 0 && oldSrc < this.Items.Count) {
                this.Invalidate(Rectangle.Inflate(this.Items[oldSrc].Bounds, 4, 4));
            }
            this.Update();
        }
    }

    public void AutoScrollForDrag(Point clientPt) {
        if (!this.IsHandleCreated || this.IsDisposed) return;
        int edgeZone = 30;
        int dir = 0;
        if (clientPt.Y < edgeZone) dir = -1;
        else if (clientPt.Y > this.ClientSize.Height - edgeZone) dir = 1;
        if (dir == 0) return;

        long now = Environment.TickCount;
        if (Math.Abs(now - _lastAutoScrollTick) < 85) return;
        _lastAutoScrollTick = now;

        SendMessage(this.Handle, WM_VSCROLL, new IntPtr(dir < 0 ? SB_LINEUP : SB_LINEDOWN), IntPtr.Zero);
    }

    protected override void WndProc(ref Message m) {
        base.WndProc(ref m);
        if ((m.Msg == WM_VSCROLL || m.Msg == WM_HSCROLL || m.Msg == WM_MOUSEWHEEL) &&
            (_dropInsertSlot >= 0 || _dragSourceIndex >= 0)) {
            _dropBarRect = Rectangle.Empty;
            if (this.IsHandleCreated && !this.IsDisposed) {
                this.Invalidate();
            }
            return;
        }
        if (m.Msg == WM_PAINT && (_dragSourceIndex >= 0 || (_dropInsertSlot >= 0 && !_dropBarRect.IsEmpty))) {
            if (!this.IsHandleCreated || this.IsDisposed) return;
            try {
                using (Graphics g = Graphics.FromHwnd(this.Handle)) {
                    g.SmoothingMode = SmoothingMode.AntiAlias;

                    if (_dragSourceIndex >= 0 && _dragSourceIndex < this.Items.Count) {
                        Rectangle sb = this.Items[_dragSourceIndex].Bounds;
                        if (sb.Width > 2 && sb.Height > 2 && sb.IntersectsWith(this.ClientRectangle)) {
                            RectangleF rf = new RectangleF(sb.X + 1.5f, sb.Y + 1.5f, sb.Width - 3f, sb.Height - 3f);
                            using (GraphicsPath sp = ModernWin32.CreateRoundRect(rf, 8))
                            using (SolidBrush dim = new SolidBrush(Color.FromArgb(64, this.BackColor)))
                            using (Pen dashPen = new Pen(Color.FromArgb(150, this.DropIndicatorColor), 1.3f)) {
                                dashPen.DashStyle = DashStyle.Dash;
                                g.FillPath(dim, sp);
                                g.DrawPath(dashPen, sp);
                            }
                        }
                    }

                    if (_dropInsertSlot >= 0 && !_dropBarRect.IsEmpty) {
                        Rectangle r = _dropBarRect;
                        int cx = r.X + (r.Width / 2);
                        int y1 = r.Top + 4;
                        int y2 = r.Bottom - 4;
                        if (y2 > y1) {
                            using (Pen glowPen = new Pen(Color.FromArgb(72, this.DropIndicatorColor), 7f)) {
                                glowPen.StartCap = LineCap.Round;
                                glowPen.EndCap = LineCap.Round;
                                g.DrawLine(glowPen, cx, y1, cx, y2);
                            }
                            using (Pen corePen = new Pen(this.DropIndicatorColor, 3f)) {
                                corePen.StartCap = LineCap.Round;
                                corePen.EndCap = LineCap.Round;
                                g.DrawLine(corePen, cx, y1, cx, y2);
                            }
                            using (SolidBrush capBrush = new SolidBrush(this.DropIndicatorColor)) {
                                g.FillEllipse(capBrush, cx - 3.5f, y1 - 3.5f, 7f, 7f);
                                g.FillEllipse(capBrush, cx - 3.5f, y2 - 3.5f, 7f, 7f);
                            }
                        }
                    }
                }
            } catch { }
        }
    }
}

public class ModernCard : Panel {
    public int CornerRadius { get; set; }
    public Color OuterBackColor { get; set; }
    public Color CardBackColor { get; set; }
    public Color BorderColor { get; set; }
    public bool DrawBorder { get; set; }
    public bool DrawRightDivider { get; set; }

    public ModernCard() {
        this.DoubleBuffered = true;
        this.ResizeRedraw = true;
        this.CornerRadius = 10;
        this.DrawBorder = true;
        this.DrawRightDivider = false;
        this.OuterBackColor = Color.FromArgb(15, 18, 25);
        this.CardBackColor = Color.FromArgb(26, 31, 44);
        this.BorderColor = Color.FromArgb(41, 49, 69);
    }

    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        if (this.DrawRightDivider) {
            using (SolidBrush bg = new SolidBrush(this.CardBackColor)) {
                g.FillRectangle(bg, this.ClientRectangle);
            }
            using (Pen pen = new Pen(this.BorderColor, 1f)) {
                g.DrawLine(pen, this.Width - 1, 0, this.Width - 1, this.Height);
            }
            return;
        }

        using (SolidBrush outer = new SolidBrush(this.OuterBackColor)) {
            g.FillRectangle(outer, this.ClientRectangle);
        }

        RectangleF rect = new RectangleF(0.5f, 0.5f, Math.Max(1f, this.Width - 1.5f), Math.Max(1f, this.Height - 1.5f));
        using (GraphicsPath path = ModernWin32.CreateRoundRect(rect, this.CornerRadius)) {
            using (SolidBrush fill = new SolidBrush(this.CardBackColor)) {
                g.FillPath(fill, path);
            }
            if (this.DrawBorder) {
                using (Pen pen = new Pen(this.BorderColor, 1f)) {
                    g.DrawPath(pen, path);
                }
            }
        }
    }
}

public class ModernButton : Control {
    private bool _hover = false;
    private bool _pressed = false;
    private bool _isActive = false;
    private string _subtitle = "";

    public int CornerRadius { get; set; }
    public Color OuterBackColor { get; set; }
    public Color FillColor { get; set; }
    public Color HoverColor { get; set; }
    public Color PressColor { get; set; }
    public Color BorderColor { get; set; }
    public Color ActiveFillColor { get; set; }
    public Color ActiveBorderColor { get; set; }
    public Color ActiveTextColor { get; set; }
    public Color DisabledFillColor { get; set; }
    public Color DisabledTextColor { get; set; }
    public Color SubtitleColor { get; set; }
    public bool AlignLeft { get; set; }
    public bool ShowActiveBar { get; set; }
    public Color ActiveBarColor { get; set; }
    public int TextPaddingLeft { get; set; }

    public bool IsActive {
        get { return _isActive; }
        set {
            if (_isActive != value) {
                _isActive = value;
                this.Invalidate();
            }
        }
    }

    public string Subtitle {
        get { return _subtitle; }
        set {
            string v = value ?? "";
            if (_subtitle != v) {
                _subtitle = v;
                this.Invalidate();
            }
        }
    }

    public ModernButton() {
        this.SetStyle(
            ControlStyles.AllPaintingInWmPaint |
            ControlStyles.UserPaint |
            ControlStyles.OptimizedDoubleBuffer |
            ControlStyles.ResizeRedraw |
            ControlStyles.Selectable,
            true
        );
        // Disable built-in Control Click so OnMouseUp does not fire Click twice
        this.SetStyle(ControlStyles.StandardClick | ControlStyles.StandardDoubleClick, false);
        this.CornerRadius = 7;
        this.TextPaddingLeft = 12;
        this.OuterBackColor = Color.FromArgb(15, 18, 25);
        this.FillColor = Color.FromArgb(35, 42, 59);
        this.HoverColor = Color.FromArgb(46, 55, 76);
        this.PressColor = Color.FromArgb(29, 35, 49);
        this.BorderColor = Color.FromArgb(54, 64, 88);
        this.ActiveFillColor = Color.FromArgb(37, 99, 235);
        this.ActiveBorderColor = Color.FromArgb(59, 130, 246);
        this.ActiveTextColor = Color.White;
        this.DisabledFillColor = Color.FromArgb(22, 26, 37);
        this.DisabledTextColor = Color.FromArgb(86, 97, 118);
        this.SubtitleColor = Color.FromArgb(148, 163, 184);
        this.ActiveBarColor = Color.FromArgb(59, 130, 246);
        this.ForeColor = Color.FromArgb(241, 245, 249);
        this.Cursor = Cursors.Hand;
    }

    public void PerformClick() {
        if (this.Enabled) {
            this.OnClick(EventArgs.Empty);
        }
    }

    protected override void OnEnabledChanged(EventArgs e) {
        base.OnEnabledChanged(e);
        this.Cursor = this.Enabled ? Cursors.Hand : Cursors.Default;
        if (!this.Enabled) {
            _hover = false;
            _pressed = false;
        }
        this.Invalidate();
    }

    protected override void OnTextChanged(EventArgs e) {
        base.OnTextChanged(e);
        this.Invalidate();
    }

    protected override void OnMouseEnter(EventArgs e) {
        base.OnMouseEnter(e);
        if (this.Enabled) { _hover = true; this.Invalidate(); }
    }

    protected override void OnMouseLeave(EventArgs e) {
        base.OnMouseLeave(e);
        _hover = false;
        _pressed = false;
        this.Invalidate();
    }

    protected override void OnMouseDown(MouseEventArgs e) {
        base.OnMouseDown(e);
        if (this.Enabled && e.Button == MouseButtons.Left) {
            _pressed = true;
            this.Focus();
            this.Invalidate();
        }
    }

    protected override void OnMouseUp(MouseEventArgs e) {
        base.OnMouseUp(e);
        if (_pressed) {
            _pressed = false;
            this.Invalidate();
            if (this.Enabled && e.Button == MouseButtons.Left && this.ClientRectangle.Contains(e.Location)) {
                this.OnClick(EventArgs.Empty);
            }
        }
    }

    protected override void OnKeyDown(KeyEventArgs e) {
        base.OnKeyDown(e);
        if (this.Enabled && (e.KeyCode == Keys.Space || e.KeyCode == Keys.Enter)) {
            this.OnClick(EventArgs.Empty);
            e.Handled = true;
        }
    }

    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;

        using (SolidBrush outer = new SolidBrush(this.OuterBackColor)) {
            g.FillRectangle(outer, this.ClientRectangle);
        }

        Color fill = this.FillColor;
        Color border = this.BorderColor;
        Color textCol = this.ForeColor;

        if (!this.Enabled) {
            fill = this.DisabledFillColor;
            border = (this.BorderColor.A > 0) ? Color.FromArgb(90, this.BorderColor) : Color.Transparent;
            textCol = this.DisabledTextColor;
        } else if (_isActive) {
            fill = _pressed ? this.PressColor : this.ActiveFillColor;
            border = this.ActiveBorderColor;
            textCol = this.ActiveTextColor;
        } else if (_pressed) {
            fill = this.PressColor;
        } else if (_hover) {
            fill = this.HoverColor;
        }

        RectangleF rect = new RectangleF(0.5f, 0.5f, Math.Max(1f, this.Width - 1.5f), Math.Max(1f, this.Height - 1.5f));
        using (GraphicsPath path = ModernWin32.CreateRoundRect(rect, this.CornerRadius)) {
            using (SolidBrush b = new SolidBrush(fill)) {
                g.FillPath(b, path);
            }
            if (border.A > 0) {
                using (Pen p = new Pen(border, _isActive ? 1.25f : 1f)) {
                    g.DrawPath(p, path);
                }
            }
        }

        if (_isActive && this.ShowActiveBar) {
            RectangleF barRect = new RectangleF(3f, 7f, 3.5f, Math.Max(6f, this.Height - 14f));
            using (GraphicsPath barPath = ModernWin32.CreateRoundRect(barRect, 2f)) {
                using (SolidBrush barBrush = new SolidBrush(this.ActiveBarColor)) {
                    g.FillPath(barBrush, barPath);
                }
            }
        }

        if (!string.IsNullOrEmpty(_subtitle)) {
            Rectangle titleRect = new Rectangle(10, 5, Math.Max(1, this.Width - 20), 18);
            Rectangle subRect = new Rectangle(10, 22, Math.Max(1, this.Width - 20), 16);
            TextFormatFlags tf = TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix;
            using (Font subFont = new Font(this.Font.FontFamily, 8f, FontStyle.Regular)) {
                TextRenderer.DrawText(g, this.Text, this.Font, titleRect, textCol, tf);
                Color sc = _isActive ? Color.FromArgb(215, textCol) : (this.Enabled ? this.SubtitleColor : this.DisabledTextColor);
                TextRenderer.DrawText(g, _subtitle, subFont, subRect, sc, tf);
            }
        } else {
            TextFormatFlags tf = TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix;
            Rectangle textRect;
            if (this.AlignLeft) {
                tf |= TextFormatFlags.Left;
                int padL = this.TextPaddingLeft;
                textRect = new Rectangle(padL, 0, Math.Max(1, this.Width - padL - 8), this.Height);
            } else {
                tf |= TextFormatFlags.HorizontalCenter;
                textRect = new Rectangle(4, 0, Math.Max(1, this.Width - 8), this.Height);
            }
            TextRenderer.DrawText(g, this.Text, this.Font, textRect, textCol, tf);
        }
    }
}

public class ModernSwatch : Control {
    private bool _hover = false;
    private bool _pressed = false;
    private bool _selected = false;

    public Color OuterBackColor { get; set; }
    public Color SwatchColor { get; set; }
    public Color RingColor { get; set; }
    public Color HoverRingColor { get; set; }
    public bool IsNeutralDefault { get; set; }

    public bool IsSelected {
        get { return _selected; }
        set {
            if (_selected != value) {
                _selected = value;
                this.Invalidate();
            }
        }
    }

    public ModernSwatch() {
        this.SetStyle(
            ControlStyles.AllPaintingInWmPaint |
            ControlStyles.UserPaint |
            ControlStyles.OptimizedDoubleBuffer |
            ControlStyles.ResizeRedraw,
            true
        );
        this.SetStyle(ControlStyles.StandardClick | ControlStyles.StandardDoubleClick, false);
        this.Size = new Size(24, 24);
        this.OuterBackColor = Color.FromArgb(26, 31, 44);
        this.SwatchColor = Color.FromArgb(59, 130, 246);
        this.RingColor = Color.White;
        this.HoverRingColor = Color.FromArgb(148, 163, 184);
        this.Cursor = Cursors.Hand;
    }

    protected override void OnEnabledChanged(EventArgs e) {
        base.OnEnabledChanged(e);
        this.Cursor = this.Enabled ? Cursors.Hand : Cursors.Default;
        this.Invalidate();
    }

    protected override void OnMouseEnter(EventArgs e) {
        base.OnMouseEnter(e);
        if (this.Enabled) { _hover = true; this.Invalidate(); }
    }

    protected override void OnMouseLeave(EventArgs e) {
        base.OnMouseLeave(e);
        _hover = false;
        _pressed = false;
        this.Invalidate();
    }

    protected override void OnMouseDown(MouseEventArgs e) {
        base.OnMouseDown(e);
        if (this.Enabled && e.Button == MouseButtons.Left) {
            _pressed = true;
            this.Invalidate();
        }
    }

    protected override void OnMouseUp(MouseEventArgs e) {
        base.OnMouseUp(e);
        if (_pressed) {
            _pressed = false;
            this.Invalidate();
            if (this.Enabled && e.Button == MouseButtons.Left && this.ClientRectangle.Contains(e.Location)) {
                this.OnClick(EventArgs.Empty);
            }
        }
    }

    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;

        using (SolidBrush outer = new SolidBrush(this.OuterBackColor)) {
            g.FillRectangle(outer, this.ClientRectangle);
        }

        float size = Math.Min(this.Width, this.Height) - 2f;
        float pad = 1f;

        if (_selected) {
            using (Pen ring = new Pen(this.RingColor, 2f)) {
                g.DrawEllipse(ring, pad + 0.5f, pad + 0.5f, size - 1f, size - 1f);
            }
        } else if (_hover && this.Enabled) {
            using (Pen ring = new Pen(this.HoverRingColor, 1.5f)) {
                g.DrawEllipse(ring, pad + 0.5f, pad + 0.5f, size - 1f, size - 1f);
            }
        }

        float inset = _selected ? 4f : 3f;
        RectangleF circle = new RectangleF(inset, inset, Math.Max(4f, this.Width - inset * 2f), Math.Max(4f, this.Height - inset * 2f));
        Color fillCol = this.Enabled ? this.SwatchColor : Color.FromArgb(110, this.SwatchColor);

        if (this.IsNeutralDefault) {
            Color topCol = Color.FromArgb(fillCol.A, Math.Min(255, fillCol.R + 40), Math.Min(255, fillCol.G + 44), Math.Min(255, fillCol.B + 54));
            using (LinearGradientBrush gb = new LinearGradientBrush(circle, topCol, fillCol, 135f)) {
                g.FillEllipse(gb, circle);
            }
        } else {
            using (SolidBrush sb = new SolidBrush(fillCol)) {
                g.FillEllipse(sb, circle);
            }
        }

        using (Pen edge = new Pen(Color.FromArgb(80, 0, 0, 0), 1f)) {
            g.DrawEllipse(edge, circle);
        }
    }
}

public class ModernSlider : Control {
    private int _min = 0;
    private int _max = 100;
    private int _val = 100;
    private bool _hover = false;
    private bool _dragging = false;

    public Color OuterBackColor { get; set; }
    public Color TrackColor { get; set; }
    public Color FillColor { get; set; }
    public Color ThumbColor { get; set; }
    public Color ThumbBorderColor { get; set; }

    public event EventHandler ValueChanged;
    public event EventHandler ValueCommitted;

    public int Minimum {
        get { return _min; }
        set { _min = value; if (_val < _min) _val = _min; this.Invalidate(); }
    }

    public int Maximum {
        get { return _max; }
        set { _max = value; if (_val > _max) _val = _max; this.Invalidate(); }
    }

    public int Value {
        get { return _val; }
        set {
            int clamped = Math.Max(_min, Math.Min(_max, value));
            if (_val != clamped) {
                _val = clamped;
                this.Invalidate();
            }
        }
    }

    public ModernSlider() {
        this.SetStyle(
            ControlStyles.AllPaintingInWmPaint |
            ControlStyles.UserPaint |
            ControlStyles.OptimizedDoubleBuffer |
            ControlStyles.ResizeRedraw |
            ControlStyles.Selectable,
            true
        );
        this.Height = 26;
        this.OuterBackColor = Color.FromArgb(26, 31, 44);
        this.TrackColor = Color.FromArgb(48, 57, 78);
        this.FillColor = Color.FromArgb(59, 130, 246);
        this.ThumbColor = Color.White;
        this.ThumbBorderColor = Color.FromArgb(59, 130, 246);
        this.Cursor = Cursors.Hand;
    }

    private void SetFromX(int mouseX) {
        int pad = 9;
        int trackW = Math.Max(1, this.Width - (pad * 2));
        double ratio = (double)(mouseX - pad) / (double)trackW;
        if (ratio < 0.0) ratio = 0.0;
        if (ratio > 1.0) ratio = 1.0;
        int nextVal = _min + (int)Math.Round(ratio * (_max - _min));
        if (nextVal != _val) {
            _val = nextVal;
            this.Invalidate();
            EventHandler h = ValueChanged;
            if (h != null) h(this, EventArgs.Empty);
        }
    }

    protected override void OnMouseEnter(EventArgs e) {
        base.OnMouseEnter(e);
        _hover = true;
        this.Invalidate();
    }

    protected override void OnMouseLeave(EventArgs e) {
        base.OnMouseLeave(e);
        _hover = false;
        this.Invalidate();
    }

    protected override void OnMouseDown(MouseEventArgs e) {
        base.OnMouseDown(e);
        if (e.Button == MouseButtons.Left) {
            _dragging = true;
            this.Focus();
            SetFromX(e.X);
            this.Invalidate();
        }
    }

    protected override void OnMouseMove(MouseEventArgs e) {
        base.OnMouseMove(e);
        if (_dragging) {
            SetFromX(e.X);
        }
    }

    protected override void OnMouseUp(MouseEventArgs e) {
        base.OnMouseUp(e);
        if (_dragging) {
            _dragging = false;
            SetFromX(e.X);
            this.Invalidate();
            EventHandler h = ValueCommitted;
            if (h != null) h(this, EventArgs.Empty);
        }
    }

    protected override bool IsInputKey(Keys keyData) {
        if (keyData == Keys.Left || keyData == Keys.Right) return true;
        return base.IsInputKey(keyData);
    }

    protected override void OnKeyDown(KeyEventArgs e) {
        base.OnKeyDown(e);
        int delta = 0;
        if (e.KeyCode == Keys.Left) delta = -2;
        else if (e.KeyCode == Keys.Right) delta = 2;
        if (delta != 0) {
            int nextVal = Math.Max(_min, Math.Min(_max, _val + delta));
            if (nextVal != _val) {
                _val = nextVal;
                this.Invalidate();
                EventHandler h1 = ValueChanged;
                if (h1 != null) h1(this, EventArgs.Empty);
                EventHandler h2 = ValueCommitted;
                if (h2 != null) h2(this, EventArgs.Empty);
            }
            e.Handled = true;
        }
    }

    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;

        using (SolidBrush outer = new SolidBrush(this.OuterBackColor)) {
            g.FillRectangle(outer, this.ClientRectangle);
        }

        int pad = 9;
        float trackW = Math.Max(4f, this.Width - (pad * 2f));
        float trackH = 5f;
        float trackY = (this.Height - trackH) / 2f;

        RectangleF trackRect = new RectangleF(pad, trackY, trackW, trackH);
        using (GraphicsPath tp = ModernWin32.CreateRoundRect(trackRect, 2.5f)) {
            using (SolidBrush tb = new SolidBrush(this.TrackColor)) {
                g.FillPath(tb, tp);
            }
        }

        float ratio = (_max > _min) ? (float)(_val - _min) / (float)(_max - _min) : 0f;
        float thumbX = pad + (ratio * trackW);
        float fillW = Math.Max(0f, thumbX - pad);

        if (fillW > 1f) {
            RectangleF fillRect = new RectangleF(pad, trackY, fillW, trackH);
            using (GraphicsPath fp = ModernWin32.CreateRoundRect(fillRect, 2.5f)) {
                using (SolidBrush fb = new SolidBrush(this.FillColor)) {
                    g.FillPath(fb, fp);
                }
            }
        }

        float thumbR = (_dragging || _hover) ? 7.5f : 6.5f;
        if (_hover || _dragging) {
            float haloR = thumbR + 3.5f;
            using (SolidBrush hb = new SolidBrush(Color.FromArgb(45, this.FillColor))) {
                g.FillEllipse(hb, thumbX - haloR, (this.Height / 2f) - haloR, haloR * 2f, haloR * 2f);
            }
        }

        RectangleF thumbRect = new RectangleF(thumbX - thumbR, (this.Height / 2f) - thumbR, thumbR * 2f, thumbR * 2f);
        using (SolidBrush thb = new SolidBrush(this.ThumbColor)) {
            g.FillEllipse(thb, thumbRect);
        }
        using (Pen thp = new Pen(this.ThumbBorderColor, 2f)) {
            g.DrawEllipse(thp, thumbRect);
        }
    }
}
"@
}

function Show-TextPrompt([string]$Title, [string]$Prompt, [string]$Default = "") {
    $form = New-Object Windows.Forms.Form
    $form.Text = $Title; $form.Width = 420; $form.Height = 155
    $form.TopMost = $true
    $form.StartPosition = "CenterScreen"; $form.FormBorderStyle = "FixedDialog"
    $form.MaximizeBox = $false; $form.MinimizeBox = $false
    $label = New-Object Windows.Forms.Label
    $label.Text = $Prompt; $label.Left = 12; $label.Top = 12; $label.Width = 380; $label.Height = 22
    $box = New-Object Windows.Forms.TextBox
    $box.Left = 12; $box.Top = 40; $box.Width = 380; $box.Text = $Default
    $ok = New-Object Windows.Forms.Button
    $ok.Text = "OK"; $ok.Left = 226; $ok.Top = 76; $ok.Width = 78; $ok.DialogResult = "OK"
    $cancel = New-Object Windows.Forms.Button
    $cancel.Text = "Cancel"; $cancel.Left = 314; $cancel.Top = 76; $cancel.Width = 78; $cancel.DialogResult = "Cancel"
    $form.Controls.AddRange(@($label,$box,$ok,$cancel))
    $form.AcceptButton = $ok; $form.CancelButton = $cancel
    $result = $form.ShowDialog()
    $value = if ($result -eq "OK") { $box.Text.Trim() } else { $null }
    $form.Dispose()
    return $value
}

function Select-Item([string]$Title, [string[]]$Items) {
    if (!$Items -or $Items.Count -eq 0) { [Windows.Forms.MessageBox]::Show("Nothing to select yet.","Icon Groups Launcher") | Out-Null; return $null }
    $form = New-Object Windows.Forms.Form
    $form.Text = $Title; $form.Width = 430; $form.Height = 155
    $form.TopMost = $true
    $form.StartPosition = "CenterScreen"; $form.FormBorderStyle = "FixedDialog"
    $label = New-Object Windows.Forms.Label
    $label.Text = "Choose an item:"; $label.Left = 12; $label.Top = 12; $label.Width = 390
    $combo = New-Object Windows.Forms.ComboBox
    $combo.Left = 12; $combo.Top = 38; $combo.Width = 390
    $combo.DropDownStyle = "DropDownList"
    [void]$combo.Items.AddRange([object[]]$Items)
    $combo.SelectedIndex = 0
    $ok = New-Object Windows.Forms.Button
    $ok.Text = "OK"; $ok.Left = 236; $ok.Top = 76; $ok.Width = 78; $ok.DialogResult = "OK"
    $cancel = New-Object Windows.Forms.Button
    $cancel.Text = "Cancel"; $cancel.Left = 324; $cancel.Top = 76; $cancel.Width = 78; $cancel.DialogResult = "Cancel"
    $form.Controls.AddRange(@($label,$combo,$ok,$cancel))
    $form.AcceptButton = $ok; $form.CancelButton = $cancel
    $result = $form.ShowDialog()
    $value = if ($result -eq "OK") { [string]$combo.SelectedItem } else { $null }
    $form.Dispose()
    return $value
}

function Show-FolderManager([ref]$Data) {
    Write-MonitorMetrics
    $initSync = Write-Launcher $Data.Value
    if ($initSync.Changed.Length -gt 0 -or $initSync.Created.Length -gt 0 -or $initSync.Removed.Length -gt 0) {
        Refresh-Skin $Data.Value -TargetFolders $initSync.Changed -RemovedFolders $initSync.Removed -CreatedFolders $initSync.Created -CreatedPositions $initSync.CreatedPositions
    }

    $script:isDarkMode = $true
    if ($Data.Value.PSObject.Properties['darkMode'] -and $null -ne $Data.Value.darkMode) {
        $script:isDarkMode = [bool]$Data.Value.darkMode
    }
    $script:activePage = "Folders" # "Folders" or "Appearance"
    $script:selectedFolderId = $null
    $script:suppressListEvent = $false
    $script:dragHoverFolderIdx = -1
    $script:searchQuery = ""
    $script:suppressSearchEvent = $false
    $script:searchMatchCounts = @{}
    $script:brokenAppMap = @{}
    $script:brokenFolderCounts = @{}

    # --- FONTS (Disposed cleanly on exit) ---
    $fontBase      = New-Object Drawing.Font("Segoe UI", 9.5)
    $fontTitle     = New-Object Drawing.Font("Segoe UI Semibold", 13.5)
    $fontBrand     = New-Object Drawing.Font("Segoe UI Semibold", 11.5)
    $fontSection   = New-Object Drawing.Font("Segoe UI Semibold", 10)
    $fontCaption   = New-Object Drawing.Font("Segoe UI", 8.5)
    $fontSmallBold = New-Object Drawing.Font("Segoe UI", 8, [Drawing.FontStyle]::Bold)
    $fontNav       = New-Object Drawing.Font("Segoe UI Semibold", 9.5)
    $fontBtn       = New-Object Drawing.Font("Segoe UI Semibold", 9)
    $fontPlus      = New-Object Drawing.Font("Segoe UI", 12, [Drawing.FontStyle]::Bold)
    $fontList      = New-Object Drawing.Font("Segoe UI", 9.5)
    $fontListBold  = New-Object Drawing.Font("Segoe UI Semibold", 9.5)
    $fontBadge     = New-Object Drawing.Font("Segoe UI", 8)

    # --- THEME PALETTE HELPER ---
    function script:Get-Theme([bool]$Dark) {
        if ($Dark) {
            return @{
                Canvas         = [Drawing.Color]::FromArgb(15, 18, 25)
                Sidebar        = [Drawing.Color]::FromArgb(21, 25, 35)
                Card           = [Drawing.Color]::FromArgb(26, 31, 44)
                Border         = [Drawing.Color]::FromArgb(41, 49, 69)
                Divider        = [Drawing.Color]::FromArgb(38, 46, 65)
                InputBg        = [Drawing.Color]::FromArgb(17, 21, 31)
                InputBorder    = [Drawing.Color]::FromArgb(52, 62, 86)
                BtnFill        = [Drawing.Color]::FromArgb(35, 42, 59)
                BtnHover       = [Drawing.Color]::FromArgb(46, 55, 76)
                BtnPress       = [Drawing.Color]::FromArgb(29, 35, 49)
                BtnBorder      = [Drawing.Color]::FromArgb(54, 64, 88)
                BtnDisFill     = [Drawing.Color]::FromArgb(22, 26, 37)
                BtnDisText     = [Drawing.Color]::FromArgb(86, 97, 118)
                Accent         = [Drawing.Color]::FromArgb(59, 130, 246)
                AccentHover    = [Drawing.Color]::FromArgb(37, 99, 235)
                AccentPress    = [Drawing.Color]::FromArgb(29, 78, 216)
                AccentSoft     = [Drawing.Color]::FromArgb(30, 46, 78)
                AccentSoftText = [Drawing.Color]::FromArgb(147, 197, 253)
                DangerFill     = [Drawing.Color]::FromArgb(44, 24, 32)
                DangerHover    = [Drawing.Color]::FromArgb(62, 30, 40)
                DangerPress    = [Drawing.Color]::FromArgb(36, 19, 26)
                DangerBorder   = [Drawing.Color]::FromArgb(98, 42, 56)
                DangerText     = [Drawing.Color]::FromArgb(248, 113, 113)
                TextPrimary    = [Drawing.Color]::FromArgb(241, 245, 249)
                TextMuted      = [Drawing.Color]::FromArgb(148, 163, 184)
                BadgeBg        = [Drawing.Color]::FromArgb(36, 44, 62)
                DragHoverBg    = [Drawing.Color]::FromArgb(34, 58, 102)
                DragHoverText  = [Drawing.Color]::FromArgb(191, 219, 254)
                SliderTrack    = [Drawing.Color]::FromArgb(48, 57, 78)
                SliderThumb    = [Drawing.Color]::FromArgb(248, 250, 252)
                SwatchRing     = [Drawing.Color]::FromArgb(241, 245, 249)
            }
        } else {
            return @{
                Canvas         = [Drawing.Color]::FromArgb(244, 246, 250)
                Sidebar        = [Drawing.Color]::FromArgb(236, 240, 247)
                Card           = [Drawing.Color]::FromArgb(255, 255, 255)
                Border         = [Drawing.Color]::FromArgb(218, 225, 236)
                Divider        = [Drawing.Color]::FromArgb(214, 221, 233)
                InputBg        = [Drawing.Color]::FromArgb(248, 250, 252)
                InputBorder    = [Drawing.Color]::FromArgb(198, 208, 223)
                BtnFill        = [Drawing.Color]::FromArgb(241, 245, 249)
                BtnHover       = [Drawing.Color]::FromArgb(226, 232, 240)
                BtnPress       = [Drawing.Color]::FromArgb(203, 213, 225)
                BtnBorder      = [Drawing.Color]::FromArgb(203, 213, 225)
                BtnDisFill     = [Drawing.Color]::FromArgb(246, 248, 251)
                BtnDisText     = [Drawing.Color]::FromArgb(156, 166, 182)
                Accent         = [Drawing.Color]::FromArgb(37, 99, 235)
                AccentHover    = [Drawing.Color]::FromArgb(29, 78, 216)
                AccentPress    = [Drawing.Color]::FromArgb(30, 64, 175)
                AccentSoft     = [Drawing.Color]::FromArgb(219, 234, 254)
                AccentSoftText = [Drawing.Color]::FromArgb(29, 78, 216)
                DangerFill     = [Drawing.Color]::FromArgb(254, 242, 242)
                DangerHover    = [Drawing.Color]::FromArgb(254, 226, 226)
                DangerPress    = [Drawing.Color]::FromArgb(252, 202, 202)
                DangerBorder   = [Drawing.Color]::FromArgb(252, 165, 165)
                DangerText     = [Drawing.Color]::FromArgb(220, 38, 38)
                TextPrimary    = [Drawing.Color]::FromArgb(15, 23, 42)
                TextMuted      = [Drawing.Color]::FromArgb(100, 116, 139)
                BadgeBg        = [Drawing.Color]::FromArgb(226, 232, 240)
                DragHoverBg    = [Drawing.Color]::FromArgb(219, 234, 254)
                DragHoverText  = [Drawing.Color]::FromArgb(30, 64, 175)
                SliderTrack    = [Drawing.Color]::FromArgb(214, 221, 233)
                SliderThumb    = [Drawing.Color]::FromArgb(255, 255, 255)
                SwatchRing     = [Drawing.Color]::FromArgb(30, 41, 59)
            }
        }
    }

    function script:Style-Btn($Btn, $Theme, [string]$Variant = "Secondary", $OuterColor = $null) {
        $outer = if ($null -ne $OuterColor) { $OuterColor } else { $Theme.Card }
        $Btn.OuterBackColor = $outer
        $Btn.DisabledFillColor = $Theme.BtnDisFill
        $Btn.DisabledTextColor = $Theme.BtnDisText
        $Btn.SubtitleColor = $Theme.TextMuted
        $Btn.ActiveBarColor = $Theme.Accent

        if ($Variant -eq "Primary") {
            $Btn.FillColor = $Theme.Accent
            $Btn.HoverColor = $Theme.AccentHover
            $Btn.PressColor = $Theme.AccentPress
            $Btn.BorderColor = $Theme.Accent
            $Btn.ForeColor = [Drawing.Color]::White
            $Btn.ActiveFillColor = $Theme.Accent
            $Btn.ActiveBorderColor = $Theme.Accent
            $Btn.ActiveTextColor = [Drawing.Color]::White
        } elseif ($Variant -eq "Danger") {
            $Btn.FillColor = $Theme.DangerFill
            $Btn.HoverColor = $Theme.DangerHover
            $Btn.PressColor = $Theme.DangerPress
            $Btn.BorderColor = $Theme.DangerBorder
            $Btn.ForeColor = $Theme.DangerText
            $Btn.ActiveFillColor = $Theme.DangerHover
            $Btn.ActiveBorderColor = $Theme.DangerBorder
            $Btn.ActiveTextColor = $Theme.DangerText
        } elseif ($Variant -eq "Nav") {
            $Btn.FillColor = $Theme.Sidebar
            $Btn.HoverColor = $Theme.BtnHover
            $Btn.PressColor = $Theme.BtnPress
            $Btn.BorderColor = [Drawing.Color]::Transparent
            $Btn.ForeColor = $Theme.TextPrimary
            $Btn.ActiveFillColor = $Theme.AccentSoft
            $Btn.ActiveBorderColor = [Drawing.Color]::Transparent
            $Btn.ActiveTextColor = $Theme.AccentSoftText
        } elseif ($Variant -eq "Segment") {
            $Btn.FillColor = $Theme.BtnFill
            $Btn.HoverColor = $Theme.BtnHover
            $Btn.PressColor = $Theme.BtnPress
            $Btn.BorderColor = $Theme.BtnBorder
            $Btn.ForeColor = $Theme.TextPrimary
            $Btn.ActiveFillColor = $Theme.AccentSoft
            $Btn.ActiveBorderColor = $Theme.Accent
            $Btn.ActiveTextColor = $Theme.AccentSoftText
        } else {
            $Btn.FillColor = $Theme.BtnFill
            $Btn.HoverColor = $Theme.BtnHover
            $Btn.PressColor = $Theme.BtnPress
            $Btn.BorderColor = $Theme.BtnBorder
            $Btn.ForeColor = $Theme.TextPrimary
            $Btn.ActiveFillColor = $Theme.AccentSoft
            $Btn.ActiveBorderColor = $Theme.Accent
            $Btn.ActiveTextColor = $Theme.AccentSoftText
        }
        $Btn.Invalidate()
    }

    function script:New-InputWrap([int]$X, [int]$Y, [int]$W, [int]$H) {
        $wrap = New-Object ModernCard
        $wrap.Location = New-Object Drawing.Point($X, $Y)
        $wrap.Size = New-Object Drawing.Size($W, $H)
        $wrap.CornerRadius = 6
        $wrap.Padding = New-Object Windows.Forms.Padding(8, 6, 8, 4)
        $wrap.Cursor = [Windows.Forms.Cursors]::IBeam

        $tb = New-Object Windows.Forms.TextBox
        $tb.BorderStyle = "None"
        $tb.Dock = "Top"
        $tb.Font = $fontBase
        $wrap.Tag = $tb
        $wrap.Add_Click({ param($s, $e) if ($null -ne $s.Tag -and $s.Tag.Enabled) { $s.Tag.Focus() } })
        $wrap.Controls.Add($tb)
        return @{ Wrap = $wrap; Box = $tb }
    }

    # --- MAIN FORM ---
    $form = New-Object Windows.Forms.Form
    $form.Size = New-Object Drawing.Size(1020, 680)
    $form.MinimumSize = New-Object Drawing.Size(900, 600)
    $form.Text = "Icon Groups - Settings"
    $form.AutoScaleMode = "Dpi"
    $form.StartPosition = "CenterScreen"
    $form.TopMost = $false
    $form.KeyPreview = $true
    $form.Font = $fontBase

    $uiToolTip = New-Object Windows.Forms.ToolTip

    # =========================================================================
    # LEFT SIDEBAR
    # =========================================================================
    $sidebar = New-Object ModernCard
    $sidebar.Dock = "Left"
    $sidebar.Width = 248
    $sidebar.Padding = New-Object Windows.Forms.Padding(16, 16, 17, 14)
    $sidebar.DrawRightDivider = $true

    $sidebarTop = New-Object Windows.Forms.Panel
    $sidebarTop.Dock = "Top"
    $sidebarTop.Height = 240

    $brandLabel = New-Object Windows.Forms.Label
    $brandLabel.Text = "Icon Folders"
    $brandLabel.Location = New-Object Drawing.Point(2, 2)
    $brandLabel.Size = New-Object Drawing.Size(142, 26)
    $brandLabel.Font = $fontBrand

    $themeToggleBtn = New-Object ModernButton
    $themeToggleBtn.Text = "Light"
    $themeToggleBtn.Location = New-Object Drawing.Point(150, 2)
    $themeToggleBtn.Size = New-Object Drawing.Size(64, 26)
    $themeToggleBtn.CornerRadius = 13
    $themeToggleBtn.Font = $fontCaption
    $uiToolTip.SetToolTip($themeToggleBtn, "Switch between Dark and Light mode")

    $searchInput = New-InputWrap 0 38 178 30
    $searchWrap = $searchInput.Wrap
    $searchBox = $searchInput.Box

    $searchClearBtn = New-Object ModernButton
    $searchClearBtn.Text = "x"
    $searchClearBtn.Location = New-Object Drawing.Point(184, 38)
    $searchClearBtn.Size = New-Object Drawing.Size(30, 30)
    $searchClearBtn.CornerRadius = 6
    $searchClearBtn.Font = $fontBtn
    $searchClearBtn.Enabled = $false
    $uiToolTip.SetToolTip($searchClearBtn, "Clear search (Esc)")

    $navOverviewBtn = New-Object ModernButton
    $navOverviewBtn.Text = "All Folders"
    $navOverviewBtn.Location = New-Object Drawing.Point(0, 78)
    $navOverviewBtn.Size = New-Object Drawing.Size(214, 34)
    $navOverviewBtn.CornerRadius = 7
    $navOverviewBtn.Font = $fontNav
    $navOverviewBtn.AlignLeft = $true
    $navOverviewBtn.ShowActiveBar = $true
    $navOverviewBtn.TextPaddingLeft = 14

    $navAppearanceBtn = New-Object ModernButton
    $navAppearanceBtn.Text = "Global Appearance"
    $navAppearanceBtn.Location = New-Object Drawing.Point(0, 116)
    $navAppearanceBtn.Size = New-Object Drawing.Size(214, 34)
    $navAppearanceBtn.CornerRadius = 7
    $navAppearanceBtn.Font = $fontNav
    $navAppearanceBtn.AlignLeft = $true
    $navAppearanceBtn.ShowActiveBar = $true
    $navAppearanceBtn.TextPaddingLeft = 14

    $sideDivider = New-Object Windows.Forms.Panel
    $sideDivider.Location = New-Object Drawing.Point(2, 162)
    $sideDivider.Size = New-Object Drawing.Size(210, 1)

    $sidebarTitle = New-Object Windows.Forms.Label
    $sidebarTitle.Text = "FOLDERS"
    $sidebarTitle.Location = New-Object Drawing.Point(4, 172)
    $sidebarTitle.Size = New-Object Drawing.Size(130, 16)
    $sidebarTitle.Font = $fontSmallBold

    $folderCountLabel = New-Object Windows.Forms.Label
    $folderCountLabel.Text = "0"
    $folderCountLabel.Location = New-Object Drawing.Point(150, 172)
    $folderCountLabel.Size = New-Object Drawing.Size(60, 16)
    $folderCountLabel.Font = $fontSmallBold
    $folderCountLabel.TextAlign = "MiddleRight"

    $newFolderInput = New-InputWrap 0 196 172 30
    $newFolderWrap = $newFolderInput.Wrap
    $newFolderName = $newFolderInput.Box

    $newFolderButton = New-Object ModernButton
    $newFolderButton.Text = "+"
    $newFolderButton.Location = New-Object Drawing.Point(178, 196)
    $newFolderButton.Size = New-Object Drawing.Size(36, 30)
    $newFolderButton.CornerRadius = 6
    $newFolderButton.Font = $fontPlus
    $uiToolTip.SetToolTip($newFolderButton, "Create new folder")

    $sidebarTop.Controls.AddRange(@(
        $brandLabel, $themeToggleBtn,
        $searchWrap, $searchClearBtn,
        $navOverviewBtn, $navAppearanceBtn,
        $sideDivider, $sidebarTitle, $folderCountLabel,
        $newFolderWrap, $newFolderButton
    ))

    $sidebarBottom = New-Object Windows.Forms.Label
    $sidebarBottom.Dock = "Bottom"
    $sidebarBottom.Height = 22
    $sidebarBottom.Font = $fontCaption
    $sidebarBottom.TextAlign = "BottomLeft"
    $sidebarBottom.Text = "Drag shortcuts onto folders to move"

    $folderList = New-Object Windows.Forms.ListBox
    $folderList.Dock = "Fill"
    $folderList.IntegralHeight = $false
    $folderList.BorderStyle = "None"
    $folderList.Font = $fontList
    $folderList.Cursor = [Windows.Forms.Cursors]::Hand
    $folderList.DrawMode = [Windows.Forms.DrawMode]::OwnerDrawFixed
    $folderList.ItemHeight = [Math]::Max(34, [Windows.Forms.TextRenderer]::MeasureText("Ag", $fontList).Height + 14)

    $folderTextFlags = [Windows.Forms.TextFormatFlags]::Left -bor [Windows.Forms.TextFormatFlags]::VerticalCenter -bor [Windows.Forms.TextFormatFlags]::EndEllipsis -bor [Windows.Forms.TextFormatFlags]::NoPrefix
    $folderBadgeFlags = [Windows.Forms.TextFormatFlags]::HorizontalCenter -bor [Windows.Forms.TextFormatFlags]::VerticalCenter -bor [Windows.Forms.TextFormatFlags]::NoPrefix

    $folderList.Add_DrawItem({
        param($sender, $e)
        if ($e.Index -lt 0 -or $e.Index -ge $folderList.Items.Count) { return }
        $t = $script:currentTheme
        $g = $e.Graphics
        $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias

        $isDragTarget = ($e.Index -eq $script:dragHoverFolderIdx)
        $isSelected = (($script:activePage -eq "Folders") -and (($e.State -band [Windows.Forms.DrawItemState]::Selected) -ne 0))

        $bgBrush = New-Object Drawing.SolidBrush($t.Sidebar)
        try { $g.FillRectangle($bgBrush, $e.Bounds) } finally { $bgBrush.Dispose() }

        $pillRect = New-Object Drawing.RectangleF(($e.Bounds.X + 1), ($e.Bounds.Y + 2), [Math]::Max(4, $e.Bounds.Width - 3), [Math]::Max(4, $e.Bounds.Height - 4))
        $fg = $t.TextPrimary
        $rowFont = $fontList

        if ($isDragTarget) {
            $path = [ModernWin32]::CreateRoundRect($pillRect, 7)
            $hb = New-Object Drawing.SolidBrush($t.DragHoverBg)
            $hp = New-Object Drawing.Pen($t.Accent, 1.4)
            try {
                $g.FillPath($hb, $path)
                $g.DrawPath($hp, $path)
            } finally { $hb.Dispose(); $hp.Dispose(); $path.Dispose() }
            $fg = $t.DragHoverText
            $rowFont = $fontListBold
        } elseif ($isSelected) {
            $path = [ModernWin32]::CreateRoundRect($pillRect, 7)
            $sb = New-Object Drawing.SolidBrush($t.AccentSoft)
            $barRect = New-Object Drawing.RectangleF(($e.Bounds.X + 3), ($e.Bounds.Y + 8), 3.5, [Math]::Max(6, $e.Bounds.Height - 16))
            $barPath = [ModernWin32]::CreateRoundRect($barRect, 2)
            $barB = New-Object Drawing.SolidBrush($t.Accent)
            try {
                $g.FillPath($sb, $path)
                $g.FillPath($barB, $barPath)
            } finally { $sb.Dispose(); $path.Dispose(); $barB.Dispose(); $barPath.Dispose() }
            $fg = $t.AccentSoftText
            $rowFont = $fontListBold
        }

        $foldersArr = @($Data.Value.folders)
        $hex = ""
        $itemCount = 0
        if ($e.Index -lt $foldersArr.Count) {
            $fItem = $foldersArr[$e.Index]
            if ($fItem) {
                if ($fItem.PSObject.Properties['accentColor']) { $hex = Normalize-HexColor ([string]$fItem.accentColor) }
                $itemCount = @($fItem.shortcuts).Count
            }
        }

        $dotColor = if (![string]::IsNullOrEmpty($hex)) {
            try { [Drawing.ColorTranslator]::FromHtml($hex) } catch { $t.TextMuted }
        } else {
            [Drawing.Color]::FromArgb(130, 145, 168)
        }
        $dotY = $e.Bounds.Y + [Math]::Floor(($e.Bounds.Height - 10) / 2)
        $db = New-Object Drawing.SolidBrush($dotColor)
        $dp = New-Object Drawing.Pen([Drawing.Color]::FromArgb(90, 0, 0, 0), 1)
        try {
            $g.FillEllipse($db, ($e.Bounds.X + 13), $dotY, 10, 10)
            $g.DrawEllipse($dp, ($e.Bounds.X + 13), $dotY, 10, 10)
        } finally { $db.Dispose(); $dp.Dispose() }

        $isSearchDraw = ![string]::IsNullOrWhiteSpace($script:searchQuery)
        $badgeVal = $itemCount
        $badgeBgCol = $t.BadgeBg
        $badgeFgCol = $t.TextMuted
        if ($isSearchDraw -and $e.Index -lt $foldersArr.Count -and $foldersArr[$e.Index]) {
            $fidKey = [string]$foldersArr[$e.Index].id
            $mCnt = if ($script:searchMatchCounts.ContainsKey($fidKey)) { [int]$script:searchMatchCounts[$fidKey] } else { 0 }
            $badgeVal = $mCnt
            if ($mCnt -gt 0) {
                $badgeBgCol = $t.AccentSoft
                $badgeFgCol = $t.AccentSoftText
            }
        }

        $hasBrokenInFolder = $false
        if (!$isSearchDraw -and $e.Index -lt $foldersArr.Count -and $foldersArr[$e.Index]) {
            $fidBKey = [string]$foldersArr[$e.Index].id
            if ($script:brokenFolderCounts.ContainsKey($fidBKey) -and [int]$script:brokenFolderCounts[$fidBKey] -gt 0) {
                $hasBrokenInFolder = $true
            }
        }

        $badgeW = 26
        $badgeH = 18
        $badgeX = $e.Bounds.Right - $badgeW - 8
        $badgeY = $e.Bounds.Y + [Math]::Floor(($e.Bounds.Height - $badgeH) / 2)
        $badgeRectF = New-Object Drawing.RectangleF($badgeX, $badgeY, $badgeW, $badgeH)
        $badgeRect = New-Object Drawing.Rectangle($badgeX, $badgeY, $badgeW, $badgeH)
        $bp = [ModernWin32]::CreateRoundRect($badgeRectF, 9)
        $bb = New-Object Drawing.SolidBrush($badgeBgCol)
        try {
            $g.FillPath($bb, $bp)
        } finally { $bb.Dispose(); $bp.Dispose() }
        [Windows.Forms.TextRenderer]::DrawText($g, [string]$badgeVal, $fontBadge, $badgeRect, $badgeFgCol, $folderBadgeFlags)

        $textRightEdge = $badgeX - 4
        if ($hasBrokenInFolder) {
            $warnDotX = $badgeX - 13
            $warnDotY = $e.Bounds.Y + [Math]::Floor(($e.Bounds.Height - 7) / 2)
            $wb = New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(239, 68, 68))
            try { $g.FillEllipse($wb, $warnDotX, $warnDotY, 7, 7) } finally { $wb.Dispose() }
            $textRightEdge = $warnDotX - 4
        }

        $textRect = New-Object Drawing.Rectangle(($e.Bounds.X + 30), $e.Bounds.Y, [Math]::Max(1, $textRightEdge - ($e.Bounds.X + 30)), $e.Bounds.Height)
        [Windows.Forms.TextRenderer]::DrawText($g, [string]$folderList.Items[$e.Index], $rowFont, $textRect, $fg, $folderTextFlags)
    })

    $sidebar.Controls.Add($folderList)
    $sidebar.Controls.Add($sidebarBottom)
    $sidebar.Controls.Add($sidebarTop)

    # =========================================================================
    # RIGHT MAIN HOST
    # =========================================================================
    $mainHost = New-Object Windows.Forms.Panel
    $mainHost.Dock = "Fill"
    $mainHost.Padding = New-Object Windows.Forms.Padding(24, 18, 24, 12)

    $statusBar = New-Object Windows.Forms.Panel
    $statusBar.Dock = "Bottom"
    $statusBar.Height = 26

    $statusLabel = New-Object Windows.Forms.Label
    $statusLabel.Dock = "Fill"
    $statusLabel.Font = $fontCaption
    $statusLabel.TextAlign = "BottomLeft"
    $statusLabel.UseMnemonic = $false
    $statusLabel.Text = "Ready. Select a folder, search shortcuts (Ctrl+F), or open Global Appearance."
    $statusBar.Controls.Add($statusLabel)

    $contentHost = New-Object Windows.Forms.Panel
    $contentHost.Dock = "Fill"

    # =========================================================================
    # VIEW 1: FOLDERS & SHORTCUTS WORKSPACE
    # =========================================================================
    $foldersView = New-Object Windows.Forms.Panel
    $foldersView.Dock = "Fill"

    $folderHeader = New-Object Windows.Forms.Panel
    $folderHeader.Dock = "Top"
    $folderHeader.Height = 46

    $backButton = New-Object ModernButton
    $backButton.Text = "< Back"
    $backButton.Location = New-Object Drawing.Point(0, 6)
    $backButton.Size = New-Object Drawing.Size(70, 30)
    $backButton.CornerRadius = 7
    $backButton.Font = $fontBtn
    $backButton.Visible = $false

    $breadcrumb = New-Object Windows.Forms.Label
    $breadcrumb.Location = New-Object Drawing.Point(0, 6)
    $breadcrumb.Size = New-Object Drawing.Size(360, 30)
    $breadcrumb.Font = $fontTitle
    $breadcrumb.TextAlign = "MiddleLeft"
    $breadcrumb.UseMnemonic = $false
    $breadcrumb.Text = "All Folders"

    $addShortcutButton = New-Object ModernButton
    $addShortcutButton.Text = "+ Add Shortcuts"
    $addShortcutButton.Size = New-Object Drawing.Size(130, 32)
    $addShortcutButton.CornerRadius = 7
    $addShortcutButton.Font = $fontBtn
    $addShortcutButton.Visible = $false

    $deleteFolderButton = New-Object ModernButton
    $deleteFolderButton.Text = "Delete Folder"
    $deleteFolderButton.Size = New-Object Drawing.Size(106, 32)
    $deleteFolderButton.CornerRadius = 7
    $deleteFolderButton.Font = $fontBtn
    $deleteFolderButton.Enabled = $false

    $folderHeader.Controls.AddRange(@($backButton, $breadcrumb, $addShortcutButton, $deleteFolderButton))

    function script:Layout-FolderHeader {
        $w = $folderHeader.ClientSize.Width
        $rightX = $w
        if ($deleteFolderButton.Visible) {
            $rightX -= $deleteFolderButton.Width
            $deleteFolderButton.Location = New-Object Drawing.Point($rightX, 5)
            $rightX -= 8
        }
        if ($addShortcutButton.Visible) {
            $rightX -= $addShortcutButton.Width
            $addShortcutButton.Location = New-Object Drawing.Point($rightX, 5)
            $rightX -= 10
        }
        $leftX = if ($backButton.Visible) { 80 } else { 0 }
        $breadcrumb.Location = New-Object Drawing.Point($leftX, 5)
        $breadcrumb.Size = New-Object Drawing.Size([Math]::Max(120, $rightX - $leftX), 32)
    }
    $folderHeader.Add_Resize({ Layout-FolderHeader })

    # --- Per-Folder Settings Card (Always visible to prevent layout shift; disabled until a folder is selected) ---
    $folderCard = New-Object ModernCard
    $folderCard.Dock = "Top"
    $folderCard.Height = 96
    $folderCard.CornerRadius = 10

    $renameLabel = New-Object Windows.Forms.Label
    $renameLabel.Text = "Folder"
    $renameLabel.Location = New-Object Drawing.Point(14, 17)
    $renameLabel.Size = New-Object Drawing.Size(54, 20)
    $renameLabel.Font = $fontCaption

    $renameInput = New-InputWrap 72 12 206 30
    $renameWrap = $renameInput.Wrap
    $renameBox = $renameInput.Box

    $renameButton = New-Object ModernButton
    $renameButton.Text = "Save"
    $renameButton.Location = New-Object Drawing.Point(284, 12)
    $renameButton.Size = New-Object Drawing.Size(60, 30)
    $renameButton.CornerRadius = 6
    $renameButton.Font = $fontBtn

    $folderCardDiv = New-Object Windows.Forms.Panel
    $folderCardDiv.Location = New-Object Drawing.Point(356, 15)
    $folderCardDiv.Size = New-Object Drawing.Size(1, 24)

    $customFolderIconBtn = New-Object ModernButton
    $customFolderIconBtn.Text = "Folder Icon..."
    $customFolderIconBtn.Location = New-Object Drawing.Point(369, 12)
    $customFolderIconBtn.Size = New-Object Drawing.Size(104, 30)
    $customFolderIconBtn.CornerRadius = 6
    $customFolderIconBtn.Font = $fontBtn

    $restoreFolderIconBtn = New-Object ModernButton
    $restoreFolderIconBtn.Text = "Reset Icon"
    $restoreFolderIconBtn.Location = New-Object Drawing.Point(479, 12)
    $restoreFolderIconBtn.Size = New-Object Drawing.Size(86, 30)
    $restoreFolderIconBtn.CornerRadius = 6
    $restoreFolderIconBtn.Font = $fontBtn

    $tintLabel = New-Object Windows.Forms.Label
    $tintLabel.Text = "Glass Tint"
    $tintLabel.Location = New-Object Drawing.Point(14, 58)
    $tintLabel.Size = New-Object Drawing.Size(62, 20)
    $tintLabel.Font = $fontCaption

    $tintPresets = @(
        @{ Name = "Default Neutral Glass"; Hex = "";        Rgb = @(52, 60, 78);   Neutral = $true },
        @{ Name = "Crimson Glass";         Hex = "#E11D48"; Rgb = @(225, 29, 72);  Neutral = $false },
        @{ Name = "Amber Glass";           Hex = "#D97706"; Rgb = @(217, 119, 6);  Neutral = $false },
        @{ Name = "Emerald Glass";         Hex = "#10B981"; Rgb = @(16, 185, 129); Neutral = $false },
        @{ Name = "Cyan Glass";            Hex = "#06B6D4"; Rgb = @(6, 182, 212);  Neutral = $false },
        @{ Name = "Sapphire Glass";        Hex = "#3B82F6"; Rgb = @(59, 130, 246); Neutral = $false },
        @{ Name = "Violet Glass";          Hex = "#8B5CF6"; Rgb = @(139, 92, 246); Neutral = $false },
        @{ Name = "Rose Glass";            Hex = "#EC4899"; Rgb = @(236, 72, 153); Neutral = $false }
    )
    $tintPresetButtons = New-Object System.Collections.Generic.List[ModernSwatch]
    $swatchX = 80
    foreach ($preset in $tintPresets) {
        $sw = New-Object ModernSwatch
        $sw.Location = New-Object Drawing.Point($swatchX, 55)
        $sw.Size = New-Object Drawing.Size(24, 24)
        $sw.SwatchColor = [Drawing.Color]::FromArgb($preset.Rgb[0], $preset.Rgb[1], $preset.Rgb[2])
        $sw.IsNeutralDefault = [bool]$preset.Neutral
        $sw.Tag = [string]$preset.Hex
        $uiToolTip.SetToolTip($sw, $preset.Name)
        [void]$tintPresetButtons.Add($sw)
        $swatchX += 28
    }

    $customTintBtn = New-Object ModernButton
    $customTintBtn.Text = "Custom..."
    $customTintBtn.Location = New-Object Drawing.Point(($swatchX + 8), 53)
    $customTintBtn.Size = New-Object Drawing.Size(80, 28)
    $customTintBtn.CornerRadius = 6
    $customTintBtn.Font = $fontBtn

    $clearTintBtn = New-Object ModernButton
    $clearTintBtn.Text = "Reset"
    $clearTintBtn.Location = New-Object Drawing.Point(($swatchX + 94), 53)
    $clearTintBtn.Size = New-Object Drawing.Size(60, 28)
    $clearTintBtn.CornerRadius = 6
    $clearTintBtn.Font = $fontBtn

    $tintHexLabel = New-Object Windows.Forms.Label
    $tintHexLabel.Text = "Neutral"
    $tintHexLabel.Location = New-Object Drawing.Point(($swatchX + 162), 58)
    $tintHexLabel.Size = New-Object Drawing.Size(88, 20)
    $tintHexLabel.Font = $fontCaption

    $folderCard.Controls.AddRange(@(
        $renameLabel, $renameWrap, $renameButton, $folderCardDiv,
        $customFolderIconBtn, $restoreFolderIconBtn,
        $tintLabel, $customTintBtn, $clearTintBtn, $tintHexLabel
    ))
    foreach ($sw in $tintPresetButtons) { $folderCard.Controls.Add($sw) }

    $folderCardSpacer = New-Object Windows.Forms.Panel
    $folderCardSpacer.Dock = "Top"
    $folderCardSpacer.Height = 12

    # --- Shortcuts / Overview Grid Card ---
    $gridCard = New-Object ModernCard
    $gridCard.Dock = "Fill"
    $gridCard.CornerRadius = 10
    $gridCard.Padding = New-Object Windows.Forms.Padding(12, 10, 12, 12)

    $shortcutBar = New-Object Windows.Forms.Panel
    $shortcutBar.Dock = "Top"
    $shortcutBar.Height = 36

    $gridHintLabel = New-Object Windows.Forms.Label
    $gridHintLabel.Dock = "Fill"
    $gridHintLabel.Font = $fontCaption
    $gridHintLabel.TextAlign = "MiddleLeft"
    $gridHintLabel.UseMnemonic = $false
    $gridHintLabel.Text = "Double-click a folder to open it, or click once to customize its tint and icon."

    $shortcutActionsPanel = New-Object Windows.Forms.Panel
    $shortcutActionsPanel.Dock = "Fill"
    $shortcutActionsPanel.Visible = $false

    $shortcutLbl = New-Object Windows.Forms.Label
    $shortcutLbl.Text = "Shortcut"
    $shortcutLbl.Location = New-Object Drawing.Point(0, 7)
    $shortcutLbl.Size = New-Object Drawing.Size(50, 20)
    $shortcutLbl.Font = $fontCaption

    $shortcutRenameInput = New-InputWrap 52 2 142 28
    $shortcutRenameWrap = $shortcutRenameInput.Wrap
    $shortcutRenameBox = $shortcutRenameInput.Box

    $shortcutRenameBtn = New-Object ModernButton
    $shortcutRenameBtn.Text = "Save"
    $shortcutRenameBtn.Location = New-Object Drawing.Point(199, 2)
    $shortcutRenameBtn.Size = New-Object Drawing.Size(48, 28)
    $shortcutRenameBtn.CornerRadius = 6
    $shortcutRenameBtn.Font = $fontBtn

    $relocateButton = New-Object ModernButton
    $relocateButton.Text = "Relocate..."
    $relocateButton.Location = New-Object Drawing.Point(252, 2)
    $relocateButton.Size = New-Object Drawing.Size(76, 28)
    $relocateButton.CornerRadius = 6
    $relocateButton.Font = $fontBtn
    $uiToolTip.SetToolTip($relocateButton, "Point this shortcut to a moved or new target file")

    $customIconButton = New-Object ModernButton
    $customIconButton.Text = "Change Icon"
    $customIconButton.Location = New-Object Drawing.Point(333, 2)
    $customIconButton.Size = New-Object Drawing.Size(86, 28)
    $customIconButton.CornerRadius = 6
    $customIconButton.Font = $fontBtn

    $removeButton = New-Object ModernButton
    $removeButton.Text = "Remove"
    $removeButton.Location = New-Object Drawing.Point(424, 2)
    $removeButton.Size = New-Object Drawing.Size(66, 28)
    $removeButton.CornerRadius = 6
    $removeButton.Font = $fontBtn

    $jumpToFolderBtn = New-Object ModernButton
    $jumpToFolderBtn.Text = "Open Folder"
    $jumpToFolderBtn.Location = New-Object Drawing.Point(495, 2)
    $jumpToFolderBtn.Size = New-Object Drawing.Size(84, 28)
    $jumpToFolderBtn.CornerRadius = 6
    $jumpToFolderBtn.Font = $fontBtn
    $jumpToFolderBtn.Visible = $false

    $shortcutActionsPanel.Controls.AddRange(@(
        $shortcutLbl, $shortcutRenameWrap, $shortcutRenameBtn, $relocateButton, $customIconButton, $removeButton, $jumpToFolderBtn
    ))

    $shortcutBar.Controls.Add($shortcutActionsPanel)
    $shortcutBar.Controls.Add($gridHintLabel)

    $gridBarDivider = New-Object Windows.Forms.Panel
    $gridBarDivider.Dock = "Top"
    $gridBarDivider.Height = 1

    $gridPadWrap = New-Object Windows.Forms.Panel
    $gridPadWrap.Dock = "Fill"
    $gridPadWrap.Padding = New-Object Windows.Forms.Padding(0, 8, 0, 0)

    $grid = New-Object ModernListView
    $grid.Dock = "Fill"
    $grid.View = "LargeIcon"
    $grid.LargeImageList = New-Object Windows.Forms.ImageList
    $grid.LargeImageList.ImageSize = New-Object Drawing.Size(48, 48)
    $grid.LargeImageList.ColorDepth = "Depth32Bit"
    # Materialize native HIMAGELIST handle before Refresh-UI adds & disposes Bitmaps
    [void]$grid.LargeImageList.Handle
    $grid.BorderStyle = "None"
    $grid.MultiSelect = $false
    $grid.HideSelection = $false
    $grid.AutoArrange = $true
    $grid.Alignment = [Windows.Forms.ListViewAlignment]::Top
    $grid.AllowDrop = $true
    $grid.ShowItemToolTips = $true
    $grid.Font = $fontBase
    $gridPadWrap.Controls.Add($grid)

    $gridCard.Controls.Add($gridPadWrap)
    $gridCard.Controls.Add($gridBarDivider)
    $gridCard.Controls.Add($shortcutBar)

    $foldersView.Controls.Add($gridCard)
    $foldersView.Controls.Add($folderCardSpacer)
    $foldersView.Controls.Add($folderCard)
    $foldersView.Controls.Add($folderHeader)

    # =========================================================================
    # VIEW 2: GLOBAL APPEARANCE PAGE (Clean Card Layout)
    # =========================================================================
    $appearanceView = New-Object Windows.Forms.Panel
    $appearanceView.Dock = "Fill"
    $appearanceView.AutoScroll = $true
    $appearanceView.AutoScrollMargin = New-Object Drawing.Size(0, 16)
    $appearanceView.Visible = $false

    $appHeaderTitle = New-Object Windows.Forms.Label
    $appHeaderTitle.Text = "Global Appearance"
    $appHeaderTitle.Location = New-Object Drawing.Point(0, 2)
    $appHeaderTitle.Size = New-Object Drawing.Size(400, 26)
    $appHeaderTitle.Font = $fontTitle

    $appHeaderSub = New-Object Windows.Forms.Label
    $appHeaderSub.Text = "Applies across all desktop folders. Style, opacity, and animations update live."
    $appHeaderSub.Location = New-Object Drawing.Point(1, 30)
    $appHeaderSub.Size = New-Object Drawing.Size(520, 18)
    $appHeaderSub.Font = $fontCaption

    # --- Card 1: Folder Icon Style ---
    $styleCard = New-Object ModernCard
    $styleCard.Location = New-Object Drawing.Point(0, 58)
    $styleCard.Size = New-Object Drawing.Size(680, 96)
    $styleCard.CornerRadius = 10

    $styleCardTitle = New-Object Windows.Forms.Label
    $styleCardTitle.Text = "Folder Icon Style"
    $styleCardTitle.Location = New-Object Drawing.Point(16, 13)
    $styleCardTitle.Size = New-Object Drawing.Size(260, 20)
    $styleCardTitle.Font = $fontSection

    $styleDefs = @(
        @{ Id = "Squircle";    Name = "Squircle";           Sub = "Classic frosted glass tile" },
        @{ Id = "StackedDeck"; Name = "Stacked Glass Deck"; Sub = "Layered translucent cards" }
    )
    $styleButtons = New-Object System.Collections.Generic.List[ModernButton]
    foreach ($sDef in $styleDefs) {
        $sb = New-Object ModernButton
        $sb.Text = $sDef.Name
        $sb.Subtitle = $sDef.Sub
        $sb.Tag = $sDef.Id
        $sb.CornerRadius = 7
        $sb.Font = $fontBtn
        [void]$styleButtons.Add($sb)
        $styleCard.Controls.Add($sb)
    }
    $styleCard.Controls.Add($styleCardTitle)

    # --- Card 2: Shortcut Hover Feedback ---
    $hoverCard = New-Object ModernCard
    $hoverCard.Location = New-Object Drawing.Point(0, 166)
    $hoverCard.Size = New-Object Drawing.Size(680, 148)
    $hoverCard.CornerRadius = 10

    $hoverCardTitle = New-Object Windows.Forms.Label
    $hoverCardTitle.Text = "Shortcut Hover Feedback"
    $hoverCardTitle.Location = New-Object Drawing.Point(16, 13)
    $hoverCardTitle.Size = New-Object Drawing.Size(260, 20)
    $hoverCardTitle.Font = $fontSection

    $hoverDefs = @(
        @{ Id = "Default";         Name = "Glass Tile";             Sub = "Default frosted highlight" },
        @{ Id = "TintedSheen";     Name = "Tinted Glass Sheen";     Sub = "Diagonal tinted bevel" },
        @{ Id = "RadialSpotlight"; Name = "Radial Icon Spotlight";  Sub = "Soft halo behind icon" },
        @{ Id = "IconLift";        Name = "Icon Lift";              Sub = "Dock lift + soft shadow" },
        @{ Id = "CornerBrackets";  Name = "Corner Bracket Reticle"; Sub = "Crisp corner reticle ticks" }
    )
    $hoverButtons = New-Object System.Collections.Generic.List[ModernButton]
    foreach ($hDef in $hoverDefs) {
        $hb = New-Object ModernButton
        $hb.Text = $hDef.Name
        $hb.Subtitle = $hDef.Sub
        $hb.Tag = $hDef.Id
        $hb.CornerRadius = 7
        $hb.Font = $fontBtn
        [void]$hoverButtons.Add($hb)
        $hoverCard.Controls.Add($hb)
    }
    $hoverCard.Controls.Add($hoverCardTitle)

    # --- Card 3: Single-Click Selection Style ---
    $selCard = New-Object ModernCard
    $selCard.Location = New-Object Drawing.Point(0, 326)
    $selCard.Size = New-Object Drawing.Size(680, 148)
    $selCard.CornerRadius = 10

    $selCardTitle = New-Object Windows.Forms.Label
    $selCardTitle.Text = "Single-Click Selection Style"
    $selCardTitle.Location = New-Object Drawing.Point(16, 13)
    $selCardTitle.Size = New-Object Drawing.Size(280, 20)
    $selCardTitle.Font = $fontSection

    $selDefs = @(
        @{ Id = "Default";      Name = "Accent Tile";           Sub = "Default tinted selection" },
        @{ Id = "ElevatedTile"; Name = "Elevated Glass Tile";   Sub = "Raised card + drop shadow" },
        @{ Id = "FocusedFrame"; Name = "Focused Icon Frame";    Sub = "Glass well around icon" },
        @{ Id = "FocusDim";     Name = "Focus Dim";             Sub = "Spotlight active, dim rest" },
        @{ Id = "DoubleNeon";   Name = "Double-Ring Neon Glow"; Sub = "Dual glowing outer rings" },
        @{ Id = "FinderPill";   Name = "Finder Label Pill";     Sub = "Solid accent pill on label" }
    )
    $selButtons = New-Object System.Collections.Generic.List[ModernButton]
    foreach ($selDef in $selDefs) {
        $slb = New-Object ModernButton
        $slb.Text = $selDef.Name
        $slb.Subtitle = $selDef.Sub
        $slb.Tag = $selDef.Id
        $slb.CornerRadius = 7
        $slb.Font = $fontBtn
        [void]$selButtons.Add($slb)
        $selCard.Controls.Add($slb)
    }
    $selCard.Controls.Add($selCardTitle)

    # --- Card 4: Popup Animation ---
    $animCard = New-Object ModernCard
    $animCard.Location = New-Object Drawing.Point(0, 486)
    $animCard.Size = New-Object Drawing.Size(680, 188)
    $animCard.CornerRadius = 10

    $animCardTitle = New-Object Windows.Forms.Label
    $animCardTitle.Text = "Open & Close Animation"
    $animCardTitle.Location = New-Object Drawing.Point(16, 13)
    $animCardTitle.Size = New-Object Drawing.Size(260, 20)
    $animCardTitle.Font = $fontSection
    $animCardTitle.UseMnemonic = $false

    $animDefs = @(
        @{ Id = "ExpandCollapse"; Sub = "Smooth corner zoom" },
        @{ Id = "ElasticBounce";  Sub = "Spring overshoot" },
        @{ Id = "SubtlePop";      Sub = "Gentle center pop" },
        @{ Id = "Settle";         Sub = "Oversized land-in" },
        @{ Id = "VerticalBounce"; Sub = "Gravity drop" },
        @{ Id = "Snap";           Sub = "Fast fade + nudge" },
        @{ Id = "Slide";          Sub = "Directional glide" },
        @{ Id = "Fade";           Sub = "Pure crossfade" },
        @{ Id = "None";           Sub = "Instant open" }
    )
    $animButtons = New-Object System.Collections.Generic.List[ModernButton]
    foreach ($def in $animDefs) {
        $ab = New-Object ModernButton
        $ab.Text = $def.Id
        $ab.Subtitle = $def.Sub
        $ab.Tag = $def.Id
        $ab.CornerRadius = 7
        $ab.Font = $fontBtn
        [void]$animButtons.Add($ab)
        $animCard.Controls.Add($ab)
    }
    $animCard.Controls.Add($animCardTitle)

    # --- Card 5: Grid Layout & Density ---
    $layoutCard = New-Object ModernCard
    $layoutCard.Location = New-Object Drawing.Point(0, 686)
    $layoutCard.Size = New-Object Drawing.Size(680, 148)
    $layoutCard.CornerRadius = 10

    $layoutCardTitle = New-Object Windows.Forms.Label
    $layoutCardTitle.Text = "Popup Grid Layout"
    $layoutCardTitle.Location = New-Object Drawing.Point(16, 13)
    $layoutCardTitle.Size = New-Object Drawing.Size(260, 20)
    $layoutCardTitle.Font = $fontSection

    $layoutModeDefs = @(
        @{ Id = "Paginated"; Name = "Paginated Grid"; Sub = "Fixed 3x3 / 4x4 / 5x5 pages" },
        @{ Id = "Free";      Name = "Free Layout";    Sub = "Display all shortcuts at once" }
    )
    $layoutModeButtons = New-Object System.Collections.Generic.List[ModernButton]
    foreach ($lmDef in $layoutModeDefs) {
        $mb = New-Object ModernButton
        $mb.Text = $lmDef.Name
        $mb.Subtitle = $lmDef.Sub
        $mb.Tag = $lmDef.Id
        $mb.CornerRadius = 7
        $mb.Font = $fontBtn
        [void]$layoutModeButtons.Add($mb)
        $layoutCard.Controls.Add($mb)
    }

    $colsLabel = New-Object Windows.Forms.Label
    $colsLabel.Text = "Grid"
    $colsLabel.Location = New-Object Drawing.Point(16, 102)
    $colsLabel.Size = New-Object Drawing.Size(60, 22)
    $colsLabel.Font = $fontCaption
    $colsLabel.TextAlign = "MiddleLeft"

    $colButtons = New-Object System.Collections.Generic.List[ModernButton]
    $cx = 80
    foreach ($cVal in @(3, 4, 5)) {
        $cb = New-Object ModernButton
        $cb.Text = "${cVal}x${cVal}"
        $cb.Tag = $cVal
        $cb.Location = New-Object Drawing.Point($cx, 98)
        $cb.Size = New-Object Drawing.Size(72, 32)
        $cb.CornerRadius = 7
        $cb.Font = $fontBtn
        $uiToolTip.SetToolTip($cb, "${cVal}x${cVal} grid (paginates beyond $($cVal * $cVal) shortcuts)")
        [void]$colButtons.Add($cb)
        $layoutCard.Controls.Add($cb)
        $cx += 78
    }

    $layoutDivider = New-Object Windows.Forms.Panel
    $layoutDivider.Location = New-Object Drawing.Point(326, 100)
    $layoutDivider.Size = New-Object Drawing.Size(1, 28)

    $densityLabel = New-Object Windows.Forms.Label
    $densityLabel.Text = "Spacing"
    $densityLabel.Location = New-Object Drawing.Point(344, 102)
    $densityLabel.Size = New-Object Drawing.Size(56, 22)
    $densityLabel.Font = $fontCaption
    $densityLabel.TextAlign = "MiddleLeft"

    $densityButtons = New-Object System.Collections.Generic.List[ModernButton]
    $dx = 404
    foreach ($dVal in @("Standard", "Compact")) {
        $db = New-Object ModernButton
        $db.Text = $dVal
        $db.Tag = $dVal
        $db.Location = New-Object Drawing.Point($dx, 98)
        $db.Size = New-Object Drawing.Size(92, 32)
        $db.CornerRadius = 7
        $db.Font = $fontBtn
        [void]$densityButtons.Add($db)
        $layoutCard.Controls.Add($db)
        $dx += 98
    }

    $layoutCard.Controls.AddRange(@($layoutCardTitle, $colsLabel, $layoutDivider, $densityLabel))

    # --- Card 6: Icon & Popup Size ---
    $sizeCard = New-Object ModernCard
    $sizeCard.Location = New-Object Drawing.Point(0, 846)
    $sizeCard.Size = New-Object Drawing.Size(680, 138)
    $sizeCard.CornerRadius = 10

    $sizeCardTitle = New-Object Windows.Forms.Label
    $sizeCardTitle.Text = "Icon & Popup Size"
    $sizeCardTitle.Location = New-Object Drawing.Point(16, 14)
    $sizeCardTitle.Size = New-Object Drawing.Size(260, 20)
    $sizeCardTitle.Font = $fontSection
    $sizeCardTitle.UseMnemonic = $false

    $resetSizeBtn = New-Object ModernButton
    $resetSizeBtn.Text = "Reset Defaults"
    $resetSizeBtn.Size = New-Object Drawing.Size(106, 26)
    $resetSizeBtn.CornerRadius = 6
    $resetSizeBtn.Font = $fontCaption

    $initFSize   = if ($Data.Value.PSObject.Properties['folderSize'] -and $null -ne $Data.Value.folderSize) { [int]$Data.Value.folderSize } else { 100 }
    $initPopSize = if ($Data.Value.PSObject.Properties['popupSize']  -and $null -ne $Data.Value.popupSize)  { [int]$Data.Value.popupSize }  else { 100 }

    $folderSizeLabel = New-Object Windows.Forms.Label
    $folderSizeLabel.Text = "Folder Icon Size"
    $folderSizeLabel.Location = New-Object Drawing.Point(16, 54)
    $folderSizeLabel.Size = New-Object Drawing.Size(130, 22)
    $folderSizeLabel.Font = $fontBase
    $folderSizeLabel.TextAlign = "MiddleLeft"

    $folderSizeSlider = New-Object ModernSlider
    $folderSizeSlider.Minimum = 60; $folderSizeSlider.Maximum = 150
    $folderSizeSlider.Value = [Math]::Max(60, [Math]::Min(150, $initFSize))

    $folderSizeVal = New-Object Windows.Forms.Label
    $folderSizeVal.Text = "$($folderSizeSlider.Value)%"
    $folderSizeVal.Size = New-Object Drawing.Size(44, 22)
    $folderSizeVal.Font = $fontBtn
    $folderSizeVal.TextAlign = "MiddleRight"

    $popupSizeLabel = New-Object Windows.Forms.Label
    $popupSizeLabel.Text = "Popup Size"
    $popupSizeLabel.Location = New-Object Drawing.Point(16, 94)
    $popupSizeLabel.Size = New-Object Drawing.Size(130, 22)
    $popupSizeLabel.Font = $fontBase
    $popupSizeLabel.TextAlign = "MiddleLeft"

    $popupSizeSlider = New-Object ModernSlider
    $popupSizeSlider.Minimum = 60; $popupSizeSlider.Maximum = 150
    $popupSizeSlider.Value = [Math]::Max(60, [Math]::Min(150, $initPopSize))

    $popupSizeVal = New-Object Windows.Forms.Label
    $popupSizeVal.Text = "$($popupSizeSlider.Value)%"
    $popupSizeVal.Size = New-Object Drawing.Size(44, 22)
    $popupSizeVal.Font = $fontBtn
    $popupSizeVal.TextAlign = "MiddleRight"

    $sizeCard.Controls.AddRange(@(
        $sizeCardTitle, $resetSizeBtn,
        $folderSizeLabel, $folderSizeSlider, $folderSizeVal,
        $popupSizeLabel,  $popupSizeSlider,  $popupSizeVal
    ))

    # --- Card 7: Liquid Glass Opacity ---
    $opacityCard = New-Object ModernCard
    $opacityCard.Location = New-Object Drawing.Point(0, 996)
    $opacityCard.Size = New-Object Drawing.Size(680, 178)
    $opacityCard.CornerRadius = 10

    $opacityCardTitle = New-Object Windows.Forms.Label
    $opacityCardTitle.Text = "Liquid Glass Opacity"
    $opacityCardTitle.Location = New-Object Drawing.Point(16, 14)
    $opacityCardTitle.Size = New-Object Drawing.Size(260, 20)
    $opacityCardTitle.Font = $fontSection

    $resetOpacityBtn = New-Object ModernButton
    $resetOpacityBtn.Text = "Reset Defaults"
    $resetOpacityBtn.Size = New-Object Drawing.Size(106, 26)
    $resetOpacityBtn.CornerRadius = 6
    $resetOpacityBtn.Font = $fontCaption

    $initFOp   = if ($Data.Value.PSObject.Properties['folderOpacity']  -and $null -ne $Data.Value.folderOpacity)  { [int]$Data.Value.folderOpacity }  else { 100 }
    $initPopOp = if ($Data.Value.PSObject.Properties['popupOpacity']   -and $null -ne $Data.Value.popupOpacity)   { [int]$Data.Value.popupOpacity }   else { 100 }
    $initPOp   = if ($Data.Value.PSObject.Properties['previewOpacity'] -and $null -ne $Data.Value.previewOpacity) { [int]$Data.Value.previewOpacity } else { 92 }

    $folderOpLabel = New-Object Windows.Forms.Label
    $folderOpLabel.Text = "Folder Icon"
    $folderOpLabel.Location = New-Object Drawing.Point(16, 54)
    $folderOpLabel.Size = New-Object Drawing.Size(130, 22)
    $folderOpLabel.Font = $fontBase
    $folderOpLabel.TextAlign = "MiddleLeft"

    $folderOpSlider = New-Object ModernSlider
    $folderOpSlider.Minimum = 10; $folderOpSlider.Maximum = 100
    $folderOpSlider.Value = [Math]::Max(10, [Math]::Min(100, $initFOp))

    $folderOpVal = New-Object Windows.Forms.Label
    $folderOpVal.Text = "$($folderOpSlider.Value)%"
    $folderOpVal.Size = New-Object Drawing.Size(44, 22)
    $folderOpVal.Font = $fontBtn
    $folderOpVal.TextAlign = "MiddleRight"

    $popupOpLabel = New-Object Windows.Forms.Label
    $popupOpLabel.Text = "Expanded Popup"
    $popupOpLabel.Location = New-Object Drawing.Point(16, 94)
    $popupOpLabel.Size = New-Object Drawing.Size(130, 22)
    $popupOpLabel.Font = $fontBase
    $popupOpLabel.TextAlign = "MiddleLeft"

    $popupOpSlider = New-Object ModernSlider
    $popupOpSlider.Minimum = 10; $popupOpSlider.Maximum = 100
    $popupOpSlider.Value = [Math]::Max(10, [Math]::Min(100, $initPopOp))

    $popupOpVal = New-Object Windows.Forms.Label
    $popupOpVal.Text = "$($popupOpSlider.Value)%"
    $popupOpVal.Size = New-Object Drawing.Size(44, 22)
    $popupOpVal.Font = $fontBtn
    $popupOpVal.TextAlign = "MiddleRight"

    $prevOpLabel = New-Object Windows.Forms.Label
    $prevOpLabel.Text = "Preview Icons"
    $prevOpLabel.Location = New-Object Drawing.Point(16, 134)
    $prevOpLabel.Size = New-Object Drawing.Size(130, 22)
    $prevOpLabel.Font = $fontBase
    $prevOpLabel.TextAlign = "MiddleLeft"

    $prevOpSlider = New-Object ModernSlider
    $prevOpSlider.Minimum = 0; $prevOpSlider.Maximum = 100
    $prevOpSlider.Value = [Math]::Max(0, [Math]::Min(100, $initPOp))

    $prevOpVal = New-Object Windows.Forms.Label
    $prevOpVal.Text = "$($prevOpSlider.Value)%"
    $prevOpVal.Size = New-Object Drawing.Size(44, 22)
    $prevOpVal.Font = $fontBtn
    $prevOpVal.TextAlign = "MiddleRight"

    $opacityCard.Controls.AddRange(@(
        $opacityCardTitle, $resetOpacityBtn,
        $folderOpLabel, $folderOpSlider, $folderOpVal,
        $popupOpLabel,  $popupOpSlider,  $popupOpVal,
        $prevOpLabel,   $prevOpSlider,   $prevOpVal
    ))

    $appearanceView.Controls.AddRange(@($appHeaderTitle, $appHeaderSub, $styleCard, $hoverCard, $selCard, $animCard, $layoutCard, $sizeCard, $opacityCard))

    function script:Layout-AppearanceCards {
        $availW = [Math]::Max(580, $appearanceView.ClientSize.Width - 6)
        $styleCard.Width = $availW
        $hoverCard.Width = $availW
        $selCard.Width = $availW
        $animCard.Width = $availW
        $layoutCard.Width = $availW
        $sizeCard.Width = $availW
        $opacityCard.Width = $availW

        $padX = 16
        $gapX = 10
        $gapY = 8

        $styleTileW = [Math]::Floor(($availW - ($padX * 2) - $gapX) / 2)
        for ($sIdx = 0; $sIdx -lt $styleButtons.Count; $sIdx++) {
            $styleButtons[$sIdx].Location = New-Object Drawing.Point(($padX + ($sIdx * ($styleTileW + $gapX))), 42)
            $styleButtons[$sIdx].Size = New-Object Drawing.Size($styleTileW, 42)
        }
        for ($mIdx = 0; $mIdx -lt $layoutModeButtons.Count; $mIdx++) {
            $layoutModeButtons[$mIdx].Location = New-Object Drawing.Point(($padX + ($mIdx * ($styleTileW + $gapX))), 42)
            $layoutModeButtons[$mIdx].Size = New-Object Drawing.Size($styleTileW, 42)
        }

        $tileW = [Math]::Floor(($availW - ($padX * 2) - ($gapX * 2)) / 3)
        $tileH = 42
        for ($hIdx = 0; $hIdx -lt $hoverButtons.Count; $hIdx++) {
            $hc = $hIdx % 3
            $hr = [Math]::Floor($hIdx / 3)
            $hoverButtons[$hIdx].Location = New-Object Drawing.Point(($padX + ($hc * ($tileW + $gapX))), (42 + ($hr * ($tileH + $gapY))))
            $hoverButtons[$hIdx].Size = New-Object Drawing.Size($tileW, $tileH)
        }
        for ($slIdx = 0; $slIdx -lt $selButtons.Count; $slIdx++) {
            $sc = $slIdx % 3
            $sr = [Math]::Floor($slIdx / 3)
            $selButtons[$slIdx].Location = New-Object Drawing.Point(($padX + ($sc * ($tileW + $gapX))), (42 + ($sr * ($tileH + $gapY))))
            $selButtons[$slIdx].Size = New-Object Drawing.Size($tileW, $tileH)
        }
        for ($idx = 0; $idx -lt $animButtons.Count; $idx++) {
            $c = $idx % 3
            $r = [Math]::Floor($idx / 3)
            $animButtons[$idx].Location = New-Object Drawing.Point(($padX + ($c * ($tileW + $gapX))), (42 + ($r * ($tileH + $gapY))))
            $animButtons[$idx].Size = New-Object Drawing.Size($tileW, $tileH)
        }

        $resetSizeBtn.Location = New-Object Drawing.Point(($availW - $resetSizeBtn.Width - 16), 11)
        $resetOpacityBtn.Location = New-Object Drawing.Point(($availW - $resetOpacityBtn.Width - 16), 11)
        $sliderX = 152
        $valX = $availW - 60
        $sliderW = [Math]::Max(180, $valX - $sliderX - 10)

        $folderSizeSlider.Location = New-Object Drawing.Point($sliderX, 52)
        $folderSizeSlider.Size = New-Object Drawing.Size($sliderW, 26)
        $folderSizeVal.Location = New-Object Drawing.Point($valX, 54)

        $popupSizeSlider.Location = New-Object Drawing.Point($sliderX, 92)
        $popupSizeSlider.Size = New-Object Drawing.Size($sliderW, 26)
        $popupSizeVal.Location = New-Object Drawing.Point($valX, 94)

        $folderOpSlider.Location = New-Object Drawing.Point($sliderX, 52)
        $folderOpSlider.Size = New-Object Drawing.Size($sliderW, 26)
        $folderOpVal.Location = New-Object Drawing.Point($valX, 54)

        $popupOpSlider.Location = New-Object Drawing.Point($sliderX, 92)
        $popupOpSlider.Size = New-Object Drawing.Size($sliderW, 26)
        $popupOpVal.Location = New-Object Drawing.Point($valX, 94)

        $prevOpSlider.Location = New-Object Drawing.Point($sliderX, 132)
        $prevOpSlider.Size = New-Object Drawing.Size($sliderW, 26)
        $prevOpVal.Location = New-Object Drawing.Point($valX, 134)
    }
    $appearanceView.Add_Resize({ Layout-AppearanceCards })

    # Assemble view hierarchy
    $contentHost.Controls.Add($foldersView)
    $contentHost.Controls.Add($appearanceView)

    $mainHost.Controls.Add($contentHost)
    $mainHost.Controls.Add($statusBar)

    $form.Controls.Add($mainHost)
    $form.Controls.Add($sidebar)

    # =========================================================================
    # THEME APPLICATION
    # =========================================================================
    function script:Apply-Theme([bool]$Dark) {
        $script:isDarkMode = $Dark
        $t = Get-Theme $Dark
        $script:currentTheme = $t

        if ($form.IsHandleCreated) {
            [ModernWin32]::SetDarkTitleBar($form.Handle, $Dark)
        }

        $form.BackColor = $t.Canvas
        $form.ForeColor = $t.TextPrimary
        $mainHost.BackColor = $t.Canvas
        $contentHost.BackColor = $t.Canvas
        $foldersView.BackColor = $t.Canvas
        $appearanceView.BackColor = $t.Canvas
        $folderHeader.BackColor = $t.Canvas
        $folderCardSpacer.BackColor = $t.Canvas
        $statusBar.BackColor = $t.Canvas

        # Sidebar
        $sidebar.CardBackColor = $t.Sidebar
        $sidebar.BorderColor = $t.Border
        $sidebar.BackColor = $t.Sidebar
        $sidebarTop.BackColor = $t.Sidebar
        $sidebarBottom.BackColor = $t.Sidebar
        $sidebarBottom.ForeColor = $t.TextMuted
        $brandLabel.BackColor = $t.Sidebar
        $brandLabel.ForeColor = $t.TextPrimary
        $sideDivider.BackColor = $t.Divider
        $sidebarTitle.BackColor = $t.Sidebar
        $sidebarTitle.ForeColor = $t.TextMuted
        $folderCountLabel.BackColor = $t.Sidebar
        $folderCountLabel.ForeColor = $t.TextMuted
        $folderList.BackColor = $t.Sidebar
        $folderList.ForeColor = $t.TextPrimary

        $themeToggleBtn.Text = if ($Dark) { "Light" } else { "Dark" }
        Style-Btn $themeToggleBtn $t "Secondary" $t.Sidebar
        Style-Btn $navOverviewBtn $t "Nav" $t.Sidebar
        Style-Btn $navAppearanceBtn $t "Nav" $t.Sidebar
        Style-Btn $newFolderButton $t "Primary" $t.Sidebar

        $searchWrap.OuterBackColor = $t.Sidebar
        $searchWrap.CardBackColor = $t.InputBg
        $searchWrap.BorderColor = $t.InputBorder
        $searchWrap.BackColor = $t.InputBg
        $searchBox.BackColor = $t.InputBg
        $searchBox.ForeColor = $t.TextPrimary
        Style-Btn $searchClearBtn $t "Secondary" $t.Sidebar

        $newFolderWrap.OuterBackColor = $t.Sidebar
        $newFolderWrap.CardBackColor = $t.InputBg
        $newFolderWrap.BorderColor = $t.InputBorder
        $newFolderWrap.BackColor = $t.InputBg
        $newFolderName.BackColor = $t.InputBg
        $newFolderName.ForeColor = $t.TextPrimary

        # Folder Workspace
        $breadcrumb.BackColor = $t.Canvas
        $breadcrumb.ForeColor = $t.TextPrimary
        Style-Btn $backButton $t "Secondary" $t.Canvas
        Style-Btn $addShortcutButton $t "Primary" $t.Canvas
        Style-Btn $deleteFolderButton $t "Danger" $t.Canvas

        $folderCard.OuterBackColor = $t.Canvas
        $folderCard.CardBackColor = $t.Card
        $folderCard.BorderColor = $t.Border
        $folderCard.BackColor = $t.Card
        $renameLabel.BackColor = $t.Card; $renameLabel.ForeColor = $t.TextMuted
        $tintLabel.BackColor = $t.Card;   $tintLabel.ForeColor = $t.TextMuted
        $tintHexLabel.BackColor = $t.Card; $tintHexLabel.ForeColor = $t.TextMuted
        $folderCardDiv.BackColor = $t.Divider

        $renameWrap.OuterBackColor = $t.Card
        $renameWrap.CardBackColor = $t.InputBg
        $renameWrap.BorderColor = $t.InputBorder
        $renameWrap.BackColor = $t.InputBg
        $renameBox.BackColor = $t.InputBg
        $renameBox.ForeColor = $t.TextPrimary

        Style-Btn $renameButton $t "Secondary" $t.Card
        Style-Btn $customFolderIconBtn $t "Secondary" $t.Card
        Style-Btn $restoreFolderIconBtn $t "Secondary" $t.Card
        Style-Btn $customTintBtn $t "Secondary" $t.Card
        Style-Btn $clearTintBtn $t "Secondary" $t.Card

        foreach ($sw in $tintPresetButtons) {
            $sw.OuterBackColor = $t.Card
            $sw.RingColor = $t.SwatchRing
            $sw.HoverRingColor = $t.TextMuted
            $sw.Invalidate()
        }

        # Grid Card
        $gridCard.OuterBackColor = $t.Canvas
        $gridCard.CardBackColor = $t.Card
        $gridCard.BorderColor = $t.Border
        $gridCard.BackColor = $t.Card
        $shortcutBar.BackColor = $t.Card
        $shortcutActionsPanel.BackColor = $t.Card
        $gridHintLabel.BackColor = $t.Card; $gridHintLabel.ForeColor = $t.TextMuted
        $shortcutLbl.BackColor = $t.Card;   $shortcutLbl.ForeColor = $t.TextMuted
        $gridBarDivider.BackColor = $t.Divider
        $gridPadWrap.BackColor = $t.Card
        $grid.BackColor = $t.Card
        $grid.ForeColor = $t.TextPrimary
        $grid.DropIndicatorColor = $t.Accent

        $shortcutRenameWrap.OuterBackColor = $t.Card
        $shortcutRenameWrap.CardBackColor = $t.InputBg
        $shortcutRenameWrap.BorderColor = $t.InputBorder
        $shortcutRenameWrap.BackColor = $t.InputBg
        $shortcutRenameBox.BackColor = $t.InputBg
        $shortcutRenameBox.ForeColor = $t.TextPrimary

        Style-Btn $shortcutRenameBtn $t "Secondary" $t.Card
        Style-Btn $relocateButton $t "Secondary" $t.Card
        Style-Btn $customIconButton $t "Secondary" $t.Card
        Style-Btn $removeButton $t "Danger" $t.Card
        Style-Btn $jumpToFolderBtn $t "Secondary" $t.Card

        # Appearance Page
        $appHeaderTitle.BackColor = $t.Canvas; $appHeaderTitle.ForeColor = $t.TextPrimary
        $appHeaderSub.BackColor = $t.Canvas;   $appHeaderSub.ForeColor = $t.TextMuted

        foreach ($card in @($styleCard, $hoverCard, $selCard, $animCard, $layoutCard, $sizeCard, $opacityCard)) {
            $card.OuterBackColor = $t.Canvas
            $card.CardBackColor = $t.Card
            $card.BorderColor = $t.Border
            $card.BackColor = $t.Card
            $card.Invalidate()
        }

        $styleCardTitle.BackColor = $t.Card;   $styleCardTitle.ForeColor = $t.TextPrimary
        $hoverCardTitle.BackColor = $t.Card;   $hoverCardTitle.ForeColor = $t.TextPrimary
        $selCardTitle.BackColor = $t.Card;     $selCardTitle.ForeColor = $t.TextPrimary
        $animCardTitle.BackColor = $t.Card;    $animCardTitle.ForeColor = $t.TextPrimary
        $layoutCardTitle.BackColor = $t.Card;  $layoutCardTitle.ForeColor = $t.TextPrimary
        $sizeCardTitle.BackColor = $t.Card;    $sizeCardTitle.ForeColor = $t.TextPrimary
        $opacityCardTitle.BackColor = $t.Card; $opacityCardTitle.ForeColor = $t.TextPrimary
        $colsLabel.BackColor = $t.Card;        $colsLabel.ForeColor = $t.TextMuted
        $densityLabel.BackColor = $t.Card;     $densityLabel.ForeColor = $t.TextMuted
        $layoutDivider.BackColor = $t.Divider

        foreach ($sb in $styleButtons) { Style-Btn $sb $t "Segment" $t.Card }
        foreach ($hb in $hoverButtons) { Style-Btn $hb $t "Segment" $t.Card }
        foreach ($slb in $selButtons) { Style-Btn $slb $t "Segment" $t.Card }
        foreach ($ab in $animButtons) { Style-Btn $ab $t "Segment" $t.Card }
        foreach ($mb in $layoutModeButtons) { Style-Btn $mb $t "Segment" $t.Card }
        foreach ($cb in $colButtons) { Style-Btn $cb $t "Segment" $t.Card }
        foreach ($db in $densityButtons) { Style-Btn $db $t "Segment" $t.Card }
        Style-Btn $resetSizeBtn $t "Secondary" $t.Card
        Style-Btn $resetOpacityBtn $t "Secondary" $t.Card

        foreach ($lbl in @($folderSizeLabel, $popupSizeLabel, $folderOpLabel, $popupOpLabel, $prevOpLabel)) {
            $lbl.BackColor = $t.Card; $lbl.ForeColor = $t.TextPrimary
        }
        foreach ($valLbl in @($folderSizeVal, $popupSizeVal, $folderOpVal, $popupOpVal, $prevOpVal)) {
            $valLbl.BackColor = $t.Card; $valLbl.ForeColor = $t.AccentSoftText
        }
        foreach ($sl in @($folderSizeSlider, $popupSizeSlider, $folderOpSlider, $popupOpSlider, $prevOpSlider)) {
            $sl.OuterBackColor = $t.Card
            $sl.TrackColor = $t.SliderTrack
            $sl.FillColor = $t.Accent
            $sl.ThumbColor = $t.SliderThumb
            $sl.ThumbBorderColor = $t.Accent
            $sl.Invalidate()
        }

        $statusLabel.BackColor = $t.Canvas
        $statusLabel.ForeColor = $t.TextMuted

        Update-FolderCard
        $searchWrap.Invalidate()
        $newFolderWrap.Invalidate()
        $shortcutRenameWrap.Invalidate()
        $sidebar.Invalidate()
        $folderList.Invalidate()
        $folderCard.Invalidate()
        $gridCard.Invalidate()
        $grid.Invalidate()
        $form.Invalidate($true)
    }

    # =========================================================================
    # STATE & BUSINESS LOGIC HELPERS
    # =========================================================================
    $script:reorderCommitPending = $false
    $reorderSyncTimer = New-Object Windows.Forms.Timer
    $reorderSyncTimer.Interval = 220
    $reorderSyncTimer.Add_Tick({
        $reorderSyncTimer.Stop()
        if ($script:reorderCommitPending) {
            $script:reorderCommitPending = $false
            script:Commit-ManagerChanges
        }
    })

    function script:Schedule-ReorderCommit {
        $script:reorderCommitPending = $true
        $reorderSyncTimer.Stop()
        $reorderSyncTimer.Start()
    }

    function script:Flush-ReorderCommit {
        $reorderSyncTimer.Stop()
        if ($script:reorderCommitPending) {
            $script:reorderCommitPending = $false
            script:Commit-ManagerChanges
        }
    }

    function script:Commit-ManagerChanges([string]$ForceFolderId = "") {
        $reorderSyncTimer.Stop()
        $script:reorderCommitPending = $false
        Save-Data $Data.Value
        $sync = Write-Launcher $Data.Value
        $targets = New-Object System.Collections.Generic.List[string]
        if ($null -ne $sync.Changed) {
            foreach ($name in $sync.Changed) {
                if (![string]::IsNullOrEmpty($name) -and !$targets.Contains($name)) { [void]$targets.Add($name) }
            }
        }
        if (![string]::IsNullOrEmpty($ForceFolderId)) {
            $foldersArr = @($Data.Value.folders)
            $dirNames = [string[]](Get-FolderDirectoryNames $foldersArr)
            for ($i = 0; $i -lt $foldersArr.Count; $i++) {
                if ([string]$foldersArr[$i].id -eq $ForceFolderId) {
                    if (!$targets.Contains($dirNames[$i])) { [void]$targets.Add($dirNames[$i]) }
                    break
                }
            }
        }
        $createdArr = if ($null -ne $sync.Created) { [string[]]$sync.Created } else { [string[]]@() }
        $removedArr = if ($null -ne $sync.Removed) { [string[]]$sync.Removed } else { [string[]]@() }
        $createdPos = if ($null -ne $sync.CreatedPositions) { $sync.CreatedPositions } else { @{} }
        Refresh-Skin $Data.Value -TargetFolders $targets.ToArray() -RemovedFolders $removedArr -CreatedFolders $createdArr -CreatedPositions $createdPos
    }

    function script:Clear-Search([bool]$RefreshAfter = $false) {
        if ([string]::IsNullOrEmpty($script:searchQuery) -and [string]::IsNullOrEmpty($searchBox.Text)) {
            $script:searchMatchCounts = @{}
            $searchClearBtn.Enabled = $false
            return
        }
        $script:suppressSearchEvent = $true
        $searchBox.Text = ""
        $script:searchQuery = ""
        $script:searchMatchCounts = @{}
        $searchClearBtn.Enabled = $false
        $script:suppressSearchEvent = $false
        if ($RefreshAfter) { Refresh-UI }
    }

    function script:Get-SelectedShortcutContext {
        if ($grid.SelectedItems.Count -eq 0) { return $null }
        $tag = $grid.SelectedItems[0].Tag
        if ($null -ne $tag -and $tag.PSObject.Properties['IsSearchResult'] -and [bool]$tag.IsSearchResult) {
            $f = @($Data.Value.folders | Where-Object { [string]$_.id -eq [string]$tag.FolderId })[0]
            if (!$f) { return $null }
            $a = @($f.shortcuts | Where-Object { [string]$_.id -eq [string]$tag.AppId })[0]
            if (!$a) { return $null }
            return @{ Folder = $f; App = $a; IsSearchResult = $true }
        }
        if (![string]::IsNullOrEmpty($script:selectedFolderId)) {
            $f = @($Data.Value.folders | Where-Object { [string]$_.id -eq $script:selectedFolderId })[0]
            if (!$f) { return $null }
            $a = @($f.shortcuts | Where-Object { [string]$_.id -eq [string]$tag })[0]
            if (!$a) { return $null }
            return @{ Folder = $f; App = $a; IsSearchResult = $false }
        }
        return $null
    }

    function script:Get-TargetFolder {
        if (![string]::IsNullOrWhiteSpace($script:searchQuery)) {
            if ($grid.SelectedItems.Count -gt 0) {
                $tag = $grid.SelectedItems[0].Tag
                if ($null -ne $tag -and $tag.PSObject.Properties['FolderId']) {
                    return @($Data.Value.folders | Where-Object { [string]$_.id -eq [string]$tag.FolderId })[0]
                }
            }
            return $null
        }
        $targetId = $script:selectedFolderId
        if ([string]::IsNullOrEmpty($targetId) -and $grid.SelectedItems.Count -gt 0) {
            $tag = $grid.SelectedItems[0].Tag
            if ($tag -is [string]) {
                $targetId = $tag
            } elseif ($null -ne $tag -and $tag.PSObject.Properties['id']) {
                $targetId = [string]$tag.id
            }
        }
        if ([string]::IsNullOrEmpty($targetId)) { return $null }
        return @($Data.Value.folders | Where-Object { [string]$_.id -eq $targetId })[0]
    }

    function script:Update-FolderCard {
        $isSearching = ![string]::IsNullOrWhiteSpace($script:searchQuery)
        $target = Get-TargetFolder
        $hasTarget = ($null -ne $target)
        $isInsideFolder = (!$isSearching -and ![string]::IsNullOrEmpty($script:selectedFolderId))

        $backButton.Text = if ($isSearching) { "< Clear" } else { "< Back" }
        $backButton.Visible = ($isInsideFolder -or $isSearching)
        $addShortcutButton.Visible = $isInsideFolder
        $deleteFolderButton.Enabled = $hasTarget
        Layout-FolderHeader

        $t = $script:currentTheme
        if ($hasTarget) {
            $renameBox.Text = [string]$target.name
            $renameBox.Enabled = $true
            $renameWrap.Cursor = [Windows.Forms.Cursors]::IBeam
            if ($null -ne $t) {
                $renameWrap.CardBackColor = $t.InputBg
                $renameWrap.BorderColor = $t.InputBorder
                $renameWrap.BackColor = $t.InputBg
                $renameBox.BackColor = $t.InputBg
                $renameBox.ForeColor = $t.TextPrimary
                $renameWrap.Invalidate()
            }
            $renameButton.Enabled = $true
            $customFolderIconBtn.Enabled = $true

            $hasCustomIcon = ($target.PSObject.Properties['icon'] -and ![string]::IsNullOrWhiteSpace([string]$target.icon))
            $restoreFolderIconBtn.Enabled = $hasCustomIcon

            $activeHex = ""
            if ($target.PSObject.Properties['accentColor']) {
                $activeHex = Normalize-HexColor ([string]$target.accentColor)
            }
            $customTintBtn.Enabled = $true
            $clearTintBtn.Enabled = ![string]::IsNullOrEmpty($activeHex)
            $tintHexLabel.Text = if ([string]::IsNullOrEmpty($activeHex)) { "Neutral Glass" } else { $activeHex }

            foreach ($sw in $tintPresetButtons) {
                $sw.Enabled = $true
                $sw.IsSelected = ([string]$sw.Tag -eq $activeHex)
            }
        } else {
            $renameBox.Text = ""
            $renameBox.Enabled = $false
            $renameWrap.Cursor = [Windows.Forms.Cursors]::Default
            if ($null -ne $t) {
                $renameWrap.CardBackColor = $t.BtnDisFill
                $renameWrap.BorderColor = $t.Border
                $renameWrap.BackColor = $t.BtnDisFill
                $renameBox.BackColor = $t.BtnDisFill
                $renameBox.ForeColor = $t.BtnDisText
                $renameWrap.Invalidate()
            }
            $renameButton.Enabled = $false
            $customFolderIconBtn.Enabled = $false
            $restoreFolderIconBtn.Enabled = $false
            $customTintBtn.Enabled = $false
            $clearTintBtn.Enabled = $false
            $tintHexLabel.Text = "No selection"

            foreach ($sw in $tintPresetButtons) {
                $sw.Enabled = $false
                $sw.IsSelected = $false
            }
        }

        if ($isSearching) {
            $selCtx = Get-SelectedShortcutContext
            $hasAppSel = ($null -ne $selCtx -and $null -ne $selCtx.App)
            $shortcutActionsPanel.Visible = $hasAppSel
            $jumpToFolderBtn.Visible = $hasAppSel
            $gridHintLabel.Visible = !$hasAppSel
            if ($hasAppSel) {
                $shortcutRenameBox.Text = [string]$selCtx.App.name
                $isBrokenSel = $script:brokenAppMap.ContainsKey([string]$selCtx.App.id)
                if ($null -ne $t) { Style-Btn $relocateButton $t $(if ($isBrokenSel) { "Primary" } else { "Secondary" }) $t.Card }
                if ($isBrokenSel) {
                    $bInfo = $script:brokenAppMap[[string]$selCtx.App.id]
                    $statusLabel.Text = "Missing target in '$($selCtx.Folder.name)': $($bInfo.MissingPath) - click 'Relocate...' to fix or 'Remove'."
                } else {
                    $statusLabel.Text = "In '$($selCtx.Folder.name)' - double-click to launch, click 'Open Folder', or drag to a sidebar folder to move."
                }
            } else {
                if ($grid.Items.Count -eq 0) {
                    $gridHintLabel.Text = "No shortcuts matched '$($script:searchQuery)'."
                } else {
                    $gridHintLabel.Text = "Showing $($grid.Items.Count) match(es) across all folders. Select to edit, double-click to launch, or drag to a sidebar folder."
                }
            }
        } elseif ($isInsideFolder) {
            $selCtx = Get-SelectedShortcutContext
            $hasAppSel = ($null -ne $selCtx -and $null -ne $selCtx.App)
            $shortcutActionsPanel.Visible = $hasAppSel
            $jumpToFolderBtn.Visible = $false
            $gridHintLabel.Visible = !$hasAppSel
            if ($hasAppSel) {
                $shortcutRenameBox.Text = [string]$selCtx.App.name
                $isBrokenSel = $script:brokenAppMap.ContainsKey([string]$selCtx.App.id)
                if ($null -ne $t) { Style-Btn $relocateButton $t $(if ($isBrokenSel) { "Primary" } else { "Secondary" }) $t.Card }
                if ($isBrokenSel) {
                    $bInfo = $script:brokenAppMap[[string]$selCtx.App.id]
                    $statusLabel.Text = "Missing target: $($bInfo.MissingPath) - click 'Relocate...' to fix or 'Remove'."
                }
            } else {
                $bCnt = if ($script:brokenFolderCounts.ContainsKey($script:selectedFolderId)) { [int]$script:brokenFolderCounts[$script:selectedFolderId] } else { 0 }
                if ($bCnt -gt 0) {
                    $gridHintLabel.Text = "$bCnt missing shortcut target(s) in this folder. Click one to Relocate or Remove, or double-click to resolve."
                } else {
                    $gridHintLabel.Text = "Drag shortcuts to reorder, drag to sidebar to move, or drop files from Explorer."
                }
            }
        } else {
            $shortcutActionsPanel.Visible = $false
            $jumpToFolderBtn.Visible = $false
            $gridHintLabel.Visible = $true
            $gridHintLabel.Text = "Double-click a folder to open it, drag folders to reorder, or click once to customize its tint and icon."
        }
    }

    function script:Sync-AppearanceSelections {
        $curStyle = if ($Data.Value.PSObject.Properties['folderStyle'] -and $Data.Value.folderStyle) { [string]$Data.Value.folderStyle } else { "Squircle" }
        foreach ($sb in $styleButtons) {
            $sb.IsActive = ([string]$sb.Tag -eq $curStyle)
        }

        $curHover = if ($Data.Value.PSObject.Properties['hoverStyle'] -and $Data.Value.hoverStyle) { [string]$Data.Value.hoverStyle } else { "Default" }
        foreach ($hb in $hoverButtons) {
            $hb.IsActive = ([string]$hb.Tag -eq $curHover)
        }

        $curSel = if ($Data.Value.PSObject.Properties['selectionStyle'] -and $Data.Value.selectionStyle) { [string]$Data.Value.selectionStyle } else { "Default" }
        foreach ($slb in $selButtons) {
            $slb.IsActive = ([string]$slb.Tag -eq $curSel)
        }

        $curAnim = if ($Data.Value.animation) { [string]$Data.Value.animation } else { "ExpandCollapse" }
        foreach ($ab in $animButtons) {
            $ab.IsActive = ([string]$ab.Tag -eq $curAnim)
        }

        $curLayoutMode = if ($Data.Value.PSObject.Properties['gridLayoutMode'] -and $Data.Value.gridLayoutMode) { [string]$Data.Value.gridLayoutMode } else { "Paginated" }
        if ($curLayoutMode -notin @("Paginated", "Free")) { $curLayoutMode = "Paginated" }
        foreach ($mb in $layoutModeButtons) {
            $mb.IsActive = ([string]$mb.Tag -eq $curLayoutMode)
        }

        $isFreeLayout = ($curLayoutMode -eq "Free")
        $colsLabel.Text = if ($isFreeLayout) { "Columns" } else { "Grid" }

        $curCols = if ($Data.Value.PSObject.Properties['gridColumns'] -and $null -ne $Data.Value.gridColumns) { [int]$Data.Value.gridColumns } else { 4 }
        foreach ($cb in $colButtons) {
            $cNum = [int]$cb.Tag
            $nextTxt = if ($isFreeLayout) { "$cNum Cols" } else { "${cNum}x${cNum}" }
            if ($cb.Text -ne $nextTxt) {
                $cb.Text = $nextTxt
                $cb.Invalidate()
            }
            $tipTxt = if ($isFreeLayout) {
                "$cNum columns (shows all shortcuts in free layout)"
            } else {
                "${cNum}x${cNum} grid (paginates beyond $($cNum * $cNum) shortcuts)"
            }
            $uiToolTip.SetToolTip($cb, $tipTxt)
            $cb.IsActive = ($cNum -eq $curCols)
        }

        $curDensity = if ($Data.Value.PSObject.Properties['gridDensity'] -and $Data.Value.gridDensity) { [string]$Data.Value.gridDensity } else { "Standard" }
        foreach ($db in $densityButtons) {
            $db.IsActive = ([string]$db.Tag -eq $curDensity)
        }

        $curFSize = if ($Data.Value.PSObject.Properties['folderSize'] -and $null -ne $Data.Value.folderSize) { [int]$Data.Value.folderSize } else { 100 }
        $curFSize = [Math]::Max(60, [Math]::Min(150, $curFSize))
        $folderSizeSlider.Value = $curFSize
        $folderSizeVal.Text = "$curFSize%"

        $curPopSize = if ($Data.Value.PSObject.Properties['popupSize'] -and $null -ne $Data.Value.popupSize) { [int]$Data.Value.popupSize } else { 100 }
        $curPopSize = [Math]::Max(60, [Math]::Min(150, $curPopSize))
        $popupSizeSlider.Value = $curPopSize
        $popupSizeVal.Text = "$curPopSize%"
    }

    function script:Switch-Page([string]$PageName) {
        $script:activePage = $PageName
        $isApp = ($PageName -eq "Appearance")
        $foldersView.Visible = !$isApp
        $appearanceView.Visible = $isApp

        $navAppearanceBtn.IsActive = $isApp
        $navOverviewBtn.IsActive = (!$isApp -and [string]::IsNullOrEmpty($script:selectedFolderId))

        if ($isApp) {
            Sync-AppearanceSelections
            Layout-AppearanceCards
        } else {
            Layout-FolderHeader
        }
        $folderList.Invalidate()
    }

    function script:Apply-FolderTint([string]$AccentHex) {
        $folder = Get-TargetFolder
        if (!$folder) { return }
        $norm = Normalize-HexColor $AccentHex

        if ($folder.PSObject.Properties['accentColor']) { $folder.accentColor = $norm }
        else { $folder | Add-Member -NotePropertyName "accentColor" -NotePropertyValue $norm -Force }

        $foldersArr = @($Data.Value.folders)
        $dirNames = [string[]](Get-FolderDirectoryNames $foldersArr)
        $folderDirName = ""
        for ($i = 0; $i -lt $foldersArr.Count; $i++) {
            if ([string]$foldersArr[$i].id -eq [string]$folder.id) {
                $folderDirName = $dirNames[$i]
                break
            }
        }

        $iniPath = if ($folderDirName) { Join-Path $FolderRoot "$folderDirName\Folder.ini" } else { "" }
        $hasLiveTintVars = $false
        if ($iniPath -and (Test-Path $iniPath)) {
            $existingIni = Read-IniText $iniPath
            if ($existingIni -match '(?m)^FolderFillRGB=' -and $existingIni -match '(?m)^PopupGlowRGB=' -and $existingIni -match '(?m)^SelPillTopRGB=') {
                $hasLiveTintVars = $true
            }
        }

        Save-Data $Data.Value
        $sync = Write-Launcher $Data.Value

        if ($hasLiveTintVars -and $folderDirName) {
            $skinName = Get-RootConfigName
            $cfg = "$skinName\Folders\$folderDirName"
            $palette = Get-FolderTintPalette $norm
            $bangs = New-Object System.Collections.Generic.List[string]
            foreach ($key in $palette.Keys) {
                $val = [string]$palette[$key]
                $bangs.Add("[!SetVariable $key `"$val`" `"$cfg`"]")
            }
            $bangs.Add("[!UpdateMeter * `"$cfg`"][!Redraw `"$cfg`"]")
            Invoke-RainmeterBangs $bangs.ToArray()
        } else {
            $changedArr = if ($null -ne $sync.Changed) { [string[]]$sync.Changed } else { [string[]]@() }
            $createdArr = if ($null -ne $sync.Created) { [string[]]$sync.Created } else { [string[]]@() }
            $removedArr = if ($null -ne $sync.Removed) { [string[]]$sync.Removed } else { [string[]]@() }
            $createdPos = if ($null -ne $sync.CreatedPositions) { $sync.CreatedPositions } else { @{} }
            Refresh-Skin $Data.Value -TargetFolders $changedArr -RemovedFolders $removedArr -CreatedFolders $createdArr -CreatedPositions $createdPos
        }

        $folderList.Invalidate()
        Update-FolderCard
        if ([string]::IsNullOrEmpty($norm)) {
            $statusLabel.Text = "Reset glass tint to neutral glass for '$($folder.name)'."
        } else {
            $statusLabel.Text = "Applied $norm glass tint & expanded glow to '$($folder.name)'."
        }
    }

    function script:Refresh-UI {
        $script:suppressListEvent = $true
        $isSearching = ![string]::IsNullOrWhiteSpace($script:searchQuery)
        $foldersArr = @($Data.Value.folders)
        $folderCountLabel.Text = "$($foldersArr.Count)"
        $script:searchMatchCounts = @{}
        $script:brokenAppMap = @{}
        $script:brokenFolderCounts = @{}

        $scanShell = $null
        try {
            foreach ($f in $foldersArr) {
                $fidScan = [string]$f.id
                $bCnt = 0
                foreach ($s in @($f.shortcuts)) {
                    $sp = [string]$s.path
                    if ($null -eq $scanShell -and ![string]::IsNullOrWhiteSpace($sp) -and $sp.EndsWith(".lnk", [StringComparison]::OrdinalIgnoreCase)) {
                        $scanShell = New-Object -ComObject WScript.Shell
                    }
                    $chk = Test-ShortcutTarget $sp $scanShell
                    if (!$chk.IsValid) {
                        $script:brokenAppMap[[string]$s.id] = $chk
                        $bCnt++
                    }
                }
                if ($bCnt -gt 0) { $script:brokenFolderCounts[$fidScan] = $bCnt }
            }
        } finally {
            if ($null -ne $scanShell) {
                [void][Runtime.InteropServices.Marshal]::ReleaseComObject($scanShell)
            }
        }

        $folderList.BeginUpdate()
        $folderList.Items.Clear()
        $selIdx = -1
        for ($i = 0; $i -lt $foldersArr.Count; $i++) {
            [void]$folderList.Items.Add([string]$foldersArr[$i].name)
            if (!$isSearching -and [string]$foldersArr[$i].id -eq $script:selectedFolderId) { $selIdx = $i }
        }
        if ($selIdx -ge 0) { $folderList.SelectedIndex = $selIdx }
        else { $folderList.ClearSelected() }
        $folderList.EndUpdate()

        $grid.BeginUpdate()
        $grid.Items.Clear()
        $grid.LargeImageList.Images.Clear()
        if (!$grid.LargeImageList.HandleCreated) {
            [void]$grid.LargeImageList.Handle
        }

        $folderIconPath = Join-Path $IconDir "folder.png"
        if (!(Test-Path $folderIconPath)) { $folderIconPath = Join-Path $IconDir "app_default.png" }
        if (Test-Path $folderIconPath) {
            $fImg = Load-UnlockedImage $folderIconPath
            try {
                $grid.LargeImageList.Images.Add("folder", $fImg)
            } finally {
                $fImg.Dispose()
            }
        }

        if ($isSearching) {
            $q = $script:searchQuery
            $matchCount = 0
            foreach ($f in $foldersArr) {
                $fid = [string]$f.id
                $fname = [string]$f.name
                $fHits = 0
                foreach ($s in @($f.shortcuts)) {
                    $sname = [string]$s.name
                    $spath = [string]$s.path
                    $sfile = if (![string]::IsNullOrEmpty($spath)) { [IO.Path]::GetFileName($spath) } else { "" }
                    $isMatch = (
                        ($sname.IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -ge 0) -or
                        ($fname.IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -ge 0) -or
                        ($sfile.IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -ge 0)
                    )
                    if ($isMatch) {
                        $fHits++
                        $matchCount++
                        $iconName = [string]$s.icon
                        $iconPath = Join-Path $IconDir $iconName
                        if (!$iconName -or !(Test-Path $iconPath)) { $iconPath = Join-Path $IconDir "app_default.png" }
                        $isMissing = $script:brokenAppMap.ContainsKey([string]$s.id)
                        $imgKey = if ($isMissing) { "app_miss_" + [string]$s.id } else { "app_" + [string]$s.id }
                        if ((Test-Path $iconPath) -and !$grid.LargeImageList.Images.ContainsKey($imgKey)) {
                            try {
                                $sImg = Load-UnlockedImage $iconPath
                                try {
                                    if ($isMissing) {
                                        $badged = New-MissingBadgeBitmap $sImg
                                        try { $grid.LargeImageList.Images.Add($imgKey, $badged) } finally { $badged.Dispose() }
                                    } else {
                                        $grid.LargeImageList.Images.Add($imgKey, $sImg)
                                    }
                                } finally {
                                    $sImg.Dispose()
                                }
                            } catch {}
                        }
                        $displayLabel = if ($isMissing) { "$sname ($fname) [Missing]" } else { "$sname ($fname)" }
                        $item = New-Object Windows.Forms.ListViewItem($displayLabel)
                        if ($isMissing) {
                            $bInfo = $script:brokenAppMap[[string]$s.id]
                            $item.ToolTipText = "TARGET MISSING - $($bInfo.Reason)`r`nFolder: $fname`r`nPath: $spath"
                            if ($null -ne $script:currentTheme) { $item.ForeColor = $script:currentTheme.DangerText }
                        } else {
                            $item.ToolTipText = "Folder: $fname`r`nPath: $spath"
                        }
                        $item.Tag = [pscustomobject]@{
                            IsSearchResult = $true
                            FolderId       = $fid
                            AppId          = [string]$s.id
                            AppName        = $sname
                            FolderName     = $fname
                        }
                        $item.ImageKey = $imgKey
                        [void]$grid.Items.Add($item)
                    }
                }
                $script:searchMatchCounts[$fid] = $fHits
            }
            $breadcrumb.Text = "Search: `"$q`"  ($matchCount)"
        } elseif ([string]::IsNullOrEmpty($script:selectedFolderId)) {
            $breadcrumb.Text = "All Folders  ($($foldersArr.Count))"
            foreach ($f in $foldersArr) {
                $imgKey = "folder"
                if ($f.PSObject.Properties['icon'] -and ![string]::IsNullOrWhiteSpace([string]$f.icon)) {
                    $customFolderPath = Join-Path $IconDir ([string]$f.icon)
                    if (Test-Path $customFolderPath) {
                        $cKey = "ficon_" + [string]$f.id
                        if (!$grid.LargeImageList.Images.ContainsKey($cKey)) {
                            try {
                                $cfImg = Load-UnlockedImage $customFolderPath
                                try { $grid.LargeImageList.Images.Add($cKey, $cfImg) } finally { $cfImg.Dispose() }
                            } catch {}
                        }
                        if ($grid.LargeImageList.Images.ContainsKey($cKey)) { $imgKey = $cKey }
                    }
                }
                $item = New-Object Windows.Forms.ListViewItem([string]$f.name)
                $fBroken = if ($script:brokenFolderCounts.ContainsKey([string]$f.id)) { [int]$script:brokenFolderCounts[[string]$f.id] } else { 0 }
                $item.ToolTipText = if ($fBroken -gt 0) { "$(@($f.shortcuts).Count) shortcut(s) - $fBroken missing target(s)" } else { "$(@($f.shortcuts).Count) shortcut(s)" }
                $item.Tag = [string]$f.id
                $item.ImageKey = $imgKey
                [void]$grid.Items.Add($item)
            }
        } else {
            $folder = @($foldersArr | Where-Object { [string]$_.id -eq $script:selectedFolderId })[0]
            if ($null -eq $folder) {
                $script:selectedFolderId = $null
                $grid.EndUpdate()
                Refresh-UI
                return
            }
            $appsCount = @($folder.shortcuts).Count
            $breadcrumb.Text = [string]$folder.name + "  ($appsCount)"

            foreach ($s in @($folder.shortcuts)) {
                $iconName = [string]$s.icon
                $iconPath = Join-Path $IconDir $iconName
                if (!$iconName -or !(Test-Path $iconPath)) { $iconPath = Join-Path $IconDir "app_default.png" }
                $isMissing = $script:brokenAppMap.ContainsKey([string]$s.id)
                $imgKey = if ($isMissing) { "app_miss_" + [string]$s.id } else { "app_" + [string]$s.id }
                if ((Test-Path $iconPath) -and !$grid.LargeImageList.Images.ContainsKey($imgKey)) {
                    try {
                        $sImg = Load-UnlockedImage $iconPath
                        try {
                            if ($isMissing) {
                                $badged = New-MissingBadgeBitmap $sImg
                                try { $grid.LargeImageList.Images.Add($imgKey, $badged) } finally { $badged.Dispose() }
                            } else {
                                $grid.LargeImageList.Images.Add($imgKey, $sImg)
                            }
                        } finally {
                            $sImg.Dispose()
                        }
                    } catch {}
                }
                $displayLabel = if ($isMissing) { "$([string]$s.name) [Missing]" } else { [string]$s.name }
                $item = New-Object Windows.Forms.ListViewItem($displayLabel)
                if ($isMissing) {
                    $bInfo = $script:brokenAppMap[[string]$s.id]
                    $item.ToolTipText = "TARGET MISSING - $($bInfo.Reason)`r`n$([string]$s.path)"
                    if ($null -ne $script:currentTheme) { $item.ForeColor = $script:currentTheme.DangerText }
                } else {
                    $item.ToolTipText = [string]$s.path
                }
                $item.Tag = [string]$s.id
                $item.ImageKey = $imgKey
                [void]$grid.Items.Add($item)
            }
        }
        $grid.EndUpdate()

        $navOverviewBtn.IsActive = ($script:activePage -eq "Folders" -and !$isSearching -and [string]::IsNullOrEmpty($script:selectedFolderId))
        $navAppearanceBtn.IsActive = ($script:activePage -eq "Appearance")

        Sync-AppearanceSelections
        Update-FolderCard
        $grid.Invalidate()
        $folderList.Invalidate()
        $script:suppressListEvent = $false
    }

    # =========================================================================
    # NAVIGATION & THEME EVENTS
    # =========================================================================
    $themeToggleBtn.Add_Click({
        $nextDark = !$script:isDarkMode
        if ($Data.Value.PSObject.Properties['darkMode']) { $Data.Value.darkMode = $nextDark }
        else { $Data.Value | Add-Member -NotePropertyName "darkMode" -NotePropertyValue $nextDark -Force }
        Save-Data $Data.Value
        Apply-Theme $nextDark
        $modeText = if ($nextDark) { "Dark" } else { "Light" }
        $statusLabel.Text = "Switched settings dashboard to $modeText mode."
    })

    $searchBox.Add_TextChanged({
        if ($script:suppressSearchEvent) { return }
        $script:searchQuery = $searchBox.Text.Trim()
        $searchClearBtn.Enabled = ![string]::IsNullOrEmpty($script:searchQuery)
        if (![string]::IsNullOrEmpty($script:searchQuery) -and $script:activePage -ne "Folders") {
            Switch-Page "Folders"
        }
        Refresh-UI
    })

    $searchBox.Add_KeyDown({
        if ($_.KeyCode -eq "Escape") {
            Clear-Search $true
            $_.SuppressKeyPress = $true
        }
    })

    $searchClearBtn.Add_Click({
        Clear-Search $true
        $searchBox.Focus()
    })

    $form.Add_KeyDown({
        if ($_.Control -and $_.KeyCode -eq "F") {
            $searchBox.Focus()
            $searchBox.SelectAll()
            $_.SuppressKeyPress = $true
        } elseif ($_.KeyCode -eq "Escape" -and ![string]::IsNullOrWhiteSpace($script:searchQuery)) {
            if (!$renameBox.Focused -and !$shortcutRenameBox.Focused -and !$newFolderName.Focused) {
                Clear-Search $true
                $_.SuppressKeyPress = $true
            }
        }
    })

    $navOverviewBtn.Add_Click({
        Clear-Search $false
        $script:selectedFolderId = $null
        $folderList.ClearSelected()
        Switch-Page "Folders"
        Refresh-UI
    })

    $navAppearanceBtn.Add_Click({
        Clear-Search $false
        Switch-Page "Appearance"
    })

    $backButton.Add_Click({
        if (![string]::IsNullOrWhiteSpace($script:searchQuery)) {
            Clear-Search $true
            return
        }
        $script:selectedFolderId = $null
        $folderList.ClearSelected()
        Switch-Page "Folders"
        Refresh-UI
    })

    $folderList.Add_SelectedIndexChanged({
        if ($script:suppressListEvent -or $folderList.SelectedIndex -lt 0) { return }
        $foldersArr = @($Data.Value.folders)
        if ($folderList.SelectedIndex -lt $foldersArr.Count) {
            Clear-Search $false
            $script:selectedFolderId = [string]$foldersArr[$folderList.SelectedIndex].id
            Switch-Page "Folders"
            Refresh-UI
        }
    })

    $folderList.Add_Click({
        if (($script:activePage -ne "Folders" -or ![string]::IsNullOrWhiteSpace($script:searchQuery)) -and $folderList.SelectedIndex -ge 0) {
            $foldersArr = @($Data.Value.folders)
            if ($folderList.SelectedIndex -lt $foldersArr.Count) {
                Clear-Search $false
                $script:selectedFolderId = [string]$foldersArr[$folderList.SelectedIndex].id
                Switch-Page "Folders"
                Refresh-UI
            }
        }
    })

    $grid.Add_SelectedIndexChanged({
        Update-FolderCard
    })

    function script:Launch-OrResolveShortcut($FolderObj, $ShortcutObj) {
        if (!$FolderObj -or !$ShortcutObj) { return }
        $chk = Test-ShortcutTarget ([string]$ShortcutObj.path)
        if ($chk.IsValid) {
            Start-Process ([string]$ShortcutObj.path)
            return
        }
        $choice = Show-BrokenShortcutDialog ([string]$ShortcutObj.name) ([string]$ShortcutObj.path) $chk.Reason $script:isDarkMode
        if ($choice -eq "Relocate") {
            if (Invoke-RelocateShortcut $ShortcutObj) {
                Commit-ManagerChanges
                Refresh-UI
                $statusLabel.Text = "Relocated '$($ShortcutObj.name)' to '$($ShortcutObj.path)'."
            }
        } elseif ($choice -eq "Remove") {
            $rmId = [string]$ShortcutObj.id
            $FolderObj.shortcuts = @($FolderObj.shortcuts | Where-Object { [string]$_.id -ne $rmId })
            Commit-ManagerChanges
            Refresh-UI
            $statusLabel.Text = "Removed broken shortcut '$($ShortcutObj.name)' from '$($FolderObj.name)'."
        } else {
            $statusLabel.Text = "Missing target: $($chk.MissingPath)"
        }
    }

    $grid.Add_DoubleClick({
        if ($grid.SelectedItems.Count -eq 0) { return }
        if (![string]::IsNullOrWhiteSpace($script:searchQuery)) {
            $selCtx = Get-SelectedShortcutContext
            if ($selCtx -and $selCtx.Folder -and $selCtx.App) {
                Launch-OrResolveShortcut $selCtx.Folder $selCtx.App
            }
        } elseif ([string]::IsNullOrEmpty($script:selectedFolderId)) {
            $script:selectedFolderId = [string]$grid.SelectedItems[0].Tag
            Switch-Page "Folders"
            Refresh-UI
        } else {
            $folder = @($Data.Value.folders | Where-Object { [string]$_.id -eq $script:selectedFolderId })[0]
            $shortcut = @($folder.shortcuts | Where-Object { [string]$_.id -eq [string]$grid.SelectedItems[0].Tag })[0]
            if ($folder -and $shortcut) {
                Launch-OrResolveShortcut $folder $shortcut
            }
        }
    })

    $jumpToFolderBtn.Add_Click({
        $selCtx = Get-SelectedShortcutContext
        if (!$selCtx -or !$selCtx.Folder -or !$selCtx.App) { return }
        $targetFolderId = [string]$selCtx.Folder.id
        $targetAppId = [string]$selCtx.App.id
        $targetFolderName = [string]$selCtx.Folder.name
        Clear-Search $false
        $script:selectedFolderId = $targetFolderId
        Switch-Page "Folders"
        Refresh-UI
        foreach ($lvItem in $grid.Items) {
            if ([string]$lvItem.Tag -eq $targetAppId) {
                $lvItem.Selected = $true
                $lvItem.Focused = $true
                $lvItem.EnsureVisible()
                break
            }
        }
        $grid.Focus()
        $statusLabel.Text = "Opened folder '$targetFolderName'."
    })

    # =========================================================================
    # FOLDER & SHORTCUT CRUD EVENTS
    # =========================================================================
    $newFolderButton.Add_Click({
        $name = $newFolderName.Text.Trim()
        if (!$name) { $statusLabel.Text = "Type a new folder name in the sidebar input first."; $newFolderName.Focus(); return }
        if (Test-FolderNameExists $Data.Value.folders $name) {
            $statusLabel.Text = "A folder named '$name' already exists."; return
        }
        $newId = "f_" + [Guid]::NewGuid().ToString("N").Substring(0,8)
        $newObj = [pscustomobject]@{ id = $newId; name = $name; shortcuts = @(); icon = ""; accentColor = "" }
        $Data.Value.folders = @($Data.Value.folders) + @($newObj)
        $newFolderName.Text = ""
        Clear-Search $false
        $script:selectedFolderId = $newId
        Switch-Page "Folders"
        Commit-ManagerChanges
        Refresh-UI
        $statusLabel.Text = "Created folder '$name'."
    })

    $newFolderName.Add_KeyDown({
        if ($_.KeyCode -eq "Enter") {
            $newFolderButton.PerformClick()
            $_.SuppressKeyPress = $true
        }
    })

    $addShortcutButton.Add_Click({
        if ([string]::IsNullOrEmpty($script:selectedFolderId)) { return }
        $folder = @($Data.Value.folders | Where-Object { [string]$_.id -eq $script:selectedFolderId })[0]
        if (!$folder) { return }
        $dialog = New-Object Windows.Forms.OpenFileDialog
        try {
            $dialog.Title = "Select Application(s), Shortcut(s), or File(s)"
            $dialog.Filter = "All files (*.*)|*.*"
            $dialog.DereferenceLinks = $false
            $dialog.Multiselect = $true
            if ($dialog.ShowDialog() -ne "OK") { return }
            $selectedPaths = [string[]]$dialog.FileNames
            $added = Add-ShortcutsToFolder $folder $selectedPaths
            if ($added -gt 0) {
                Commit-ManagerChanges
                Refresh-UI
                $statusLabel.Text = "Added $added shortcut(s) to '$($folder.name)'."
            }
        } finally {
            $dialog.Dispose()
        }
    })

    $renameButton.Add_Click({
        $newName = $renameBox.Text.Trim()
        if (!$newName) { return }
        $folder = Get-TargetFolder
        if (!$folder) { return }
        if ([string]$folder.name -ceq $newName) { return }
        if (Test-FolderNameExists $Data.Value.folders $newName ([string]$folder.id)) {
            $statusLabel.Text = "A folder named '$newName' already exists."
            $renameBox.Text = [string]$folder.name
            return
        }
        $folder.name = $newName
        Commit-ManagerChanges
        Refresh-UI
        $statusLabel.Text = "Renamed folder to '$newName'."
    })

    $renameBox.Add_KeyDown({
        if ($_.KeyCode -eq "Enter") {
            $renameButton.PerformClick()
            $_.SuppressKeyPress = $true
        }
    })

    $shortcutRenameBtn.Add_Click({
        $newName = $shortcutRenameBox.Text.Trim()
        $selCtx = Get-SelectedShortcutContext
        if (!$newName -or !$selCtx -or !$selCtx.App) { return }
        if ([string]$selCtx.App.name -ne $newName) {
            $selCtx.App.name = $newName
            Commit-ManagerChanges
            Refresh-UI
            $statusLabel.Text = "Renamed shortcut to '$newName'."
        }
    })

    $shortcutRenameBox.Add_KeyDown({
        if ($_.KeyCode -eq "Enter") {
            $shortcutRenameBtn.PerformClick()
            $_.SuppressKeyPress = $true
        }
    })

    $customFolderIconBtn.Add_Click({
        $folder = Get-TargetFolder
        if (!$folder) { return }
        $dlg = New-Object Windows.Forms.OpenFileDialog
        try {
            $dlg.Title = "Choose Custom Folder Icon"
            $dlg.Filter = "Images (*.png;*.ico;*.jpg;*.bmp)|*.png;*.ico;*.jpg;*.bmp"
            if ($dlg.ShowDialog() -eq "OK") {
                $customName = "folder_" + $folder.id + ".png"
                Save-IconAsPng $dlg.FileName (Join-Path $IconDir $customName)

                if ($folder.PSObject.Properties['icon']) { $folder.icon = $customName }
                else { $folder | Add-Member -NotePropertyName "icon" -NotePropertyValue $customName -Force }

                Commit-ManagerChanges -ForceFolderId ([string]$folder.id)
                Refresh-UI
                $statusLabel.Text = "Applied custom folder icon to '$($folder.name)'."
            }
        } finally {
            $dlg.Dispose()
        }
    })

    $restoreFolderIconBtn.Add_Click({
        $folder = Get-TargetFolder
        if (!$folder) { return }
        if ($folder.PSObject.Properties['icon']) { $folder.icon = "" }
        $customName = "folder_" + $folder.id + ".png"
        $filePath = Join-Path $IconDir $customName
        if (Test-Path $filePath) { Remove-Item $filePath -Force -ErrorAction SilentlyContinue }

        Commit-ManagerChanges
        Refresh-UI
        $statusLabel.Text = "Restored default 2x2 icon preview for '$($folder.name)'."
    })

    foreach ($sw in $tintPresetButtons) {
        $sw.Add_Click({
            param($sender, $e)
            Apply-FolderTint ([string]$sender.Tag)
        })
    }

    $customTintBtn.Add_Click({
        $folder = Get-TargetFolder
        if (!$folder) { return }
        $cd = New-Object Windows.Forms.ColorDialog
        try {
            $cd.FullOpen = $true
            $cd.AnyColor = $true
            $curHex = if ($folder.PSObject.Properties['accentColor']) { Normalize-HexColor ([string]$folder.accentColor) } else { "" }
            if (![string]::IsNullOrEmpty($curHex)) {
                try { $cd.Color = [Drawing.ColorTranslator]::FromHtml($curHex) } catch {}
            }
            if ($cd.ShowDialog() -eq "OK") {
                $pickedHex = "#{0:X2}{1:X2}{2:X2}" -f $cd.Color.R, $cd.Color.G, $cd.Color.B
                Apply-FolderTint $pickedHex
            }
        } finally {
            $cd.Dispose()
        }
    })

    $clearTintBtn.Add_Click({
        Apply-FolderTint ""
    })

    $relocateButton.Add_Click({
        $selCtx = Get-SelectedShortcutContext
        if (!$selCtx -or !$selCtx.App) { return }
        if (Invoke-RelocateShortcut $selCtx.App) {
            Commit-ManagerChanges
            Refresh-UI
            $statusLabel.Text = "Updated target for '$($selCtx.App.name)' to '$($selCtx.App.path)'."
        }
    })

    $customIconButton.Add_Click({
        $selCtx = Get-SelectedShortcutContext
        if (!$selCtx -or !$selCtx.App) { return }
        $app = $selCtx.App
        $dlg = New-Object Windows.Forms.OpenFileDialog
        try {
            $dlg.Title = "Choose Custom Icon"
            $dlg.Filter = "Images (*.png;*.ico;*.jpg;*.bmp)|*.png;*.ico;*.jpg;*.bmp"
            if ($dlg.ShowDialog() -eq "OK") {
                $customName = "custom_" + [Guid]::NewGuid().ToString("N") + ".png"
                Save-IconAsPng $dlg.FileName (Join-Path $IconDir $customName)
                $app.icon = $customName
                Commit-ManagerChanges
                Refresh-UI
                $statusLabel.Text = "Updated icon for '$($app.name)'."
            }
        } finally {
            $dlg.Dispose()
        }
    })

    $removeButton.Add_Click({
        $selCtx = Get-SelectedShortcutContext
        if (!$selCtx -or !$selCtx.Folder -or !$selCtx.App) { return }
        $appId = [string]$selCtx.App.id
        $selCtx.Folder.shortcuts = @($selCtx.Folder.shortcuts | Where-Object { [string]$_.id -ne $appId })
        Commit-ManagerChanges
        Refresh-UI
        $statusLabel.Text = "Removed shortcut '$($selCtx.App.name)' from '$($selCtx.Folder.name)'."
    })

    $deleteFolderButton.Add_Click({
        $folder = Get-TargetFolder
        if (!$folder) { return }
        $confirm = [Windows.Forms.MessageBox]::Show(
            "Delete folder '$($folder.name)'? (Your original files and shortcuts on disk will not be deleted.)",
            "Delete Folder",
            [Windows.Forms.MessageBoxButtons]::YesNo,
            [Windows.Forms.MessageBoxIcon]::Warning
        )
        if ($confirm -ne [Windows.Forms.DialogResult]::Yes) { return }

        $Data.Value.folders = @($Data.Value.folders | Where-Object { [string]$_.id -ne [string]$folder.id })
        if ($script:selectedFolderId -eq [string]$folder.id) {
            $script:selectedFolderId = $null
        }

        Commit-ManagerChanges
        Refresh-UI
        $statusLabel.Text = "Deleted folder '$($folder.name)'."
    })

    # =========================================================================
    # GLOBAL APPEARANCE EVENTS
    # =========================================================================
    foreach ($sb in $styleButtons) {
        $sb.Add_Click({
            param($sender, $e)
            $chosenStyle = [string]$sender.Tag
            if (!$chosenStyle) { return }
            $currentStyle = if ($Data.Value.PSObject.Properties['folderStyle'] -and $Data.Value.folderStyle) { [string]$Data.Value.folderStyle } else { "Squircle" }
            if ($currentStyle -eq $chosenStyle) { return }

            if ($Data.Value.PSObject.Properties['folderStyle']) { $Data.Value.folderStyle = $chosenStyle }
            else { $Data.Value | Add-Member -NotePropertyName "folderStyle" -NotePropertyValue $chosenStyle -Force }

            $showDeckVal = if ($chosenStyle -eq "StackedDeck") { "1" } else { "0" }
            $skinName = Get-RootConfigName
            $folderNames = [string[]](Get-FolderDirectoryNames $Data.Value.folders)

            $allHaveLiveVar = ($folderNames.Count -gt 0)
            foreach ($folderName in $folderNames) {
                $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
                if (!(Test-Path $iniPath)) { $allHaveLiveVar = $false; break }
                $rawCheck = Read-IniText $iniPath
                if ($rawCheck -notmatch '(?m)^ShowStackDeck=') { $allHaveLiveVar = $false; break }
            }

            if ($allHaveLiveVar) {
                Save-Data $Data.Value
                $bangList = New-Object System.Collections.Generic.List[string]
                $meterBang = if ($chosenStyle -eq "StackedDeck") { "!ShowMeter" } else { "!HideMeter" }
                foreach ($folderName in $folderNames) {
                    $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
                    $raw = Read-IniText $iniPath
                    $updated = [Regex]::Replace($raw, '(?m)^FolderStyle=.*$', "FolderStyle=$chosenStyle")
                    $updated = [Regex]::Replace($updated, '(?m)^ShowStackDeck=.*$', "ShowStackDeck=$showDeckVal")
                    if ($updated -ne $raw -or !(Test-IsUtf16LeBom $iniPath)) {
                        Write-IniText $iniPath $updated
                    }
                    $cfg = "$skinName\Folders\$folderName"
                    $bangList.Add("[!SetVariable FolderStyle `"$chosenStyle`" `"$cfg`"]")
                    $bangList.Add("[!SetVariable ShowStackDeck `"$showDeckVal`" `"$cfg`"]")
                    $bangList.Add("[$meterBang FolderStackDeck `"$cfg`"]")
                    $bangList.Add("[!UpdateMeter * `"$cfg`"][!Redraw `"$cfg`"]")
                }
                Invoke-RainmeterBangs $bangList.ToArray()
            } else {
                Commit-ManagerChanges
            }

            Sync-AppearanceSelections
            $styleLabel = if ($chosenStyle -eq "StackedDeck") { "Stacked Glass Deck" } else { "Squircle" }
            $statusLabel.Text = "Applied '$styleLabel' folder icon style to all folders."
        })
    }

    foreach ($hb in $hoverButtons) {
        $hb.Add_Click({
            param($sender, $e)
            $chosenHover = [string]$sender.Tag
            if (!$chosenHover) { return }
            $currentHover = if ($Data.Value.PSObject.Properties['hoverStyle'] -and $Data.Value.hoverStyle) { [string]$Data.Value.hoverStyle } else { "Default" }
            if ($currentHover -eq $chosenHover) { return }

            if ($Data.Value.PSObject.Properties['hoverStyle']) { $Data.Value.hoverStyle = $chosenHover }
            else { $Data.Value | Add-Member -NotePropertyName "hoverStyle" -NotePropertyValue $chosenHover -Force }

            $skinName = Get-RootConfigName
            $folderNames = [string[]](Get-FolderDirectoryNames $Data.Value.folders)

            $allHaveHoverVar = ($folderNames.Count -gt 0)
            foreach ($folderName in $folderNames) {
                $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
                if (!(Test-Path $iniPath)) { $allHaveHoverVar = $false; break }
                $rawCheck = Read-IniText $iniPath
                if ($rawCheck -notmatch '(?m)^HoverStyle=') { $allHaveHoverVar = $false; break }
            }

            if ($allHaveHoverVar) {
                Save-Data $Data.Value
                $bangList = New-Object System.Collections.Generic.List[string]
                foreach ($folderName in $folderNames) {
                    $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
                    $raw = Read-IniText $iniPath
                    $updated = [Regex]::Replace($raw, '(?m)^HoverStyle=.*$', "HoverStyle=$chosenHover")
                    if ($updated -ne $raw -or !(Test-IsUtf16LeBom $iniPath)) {
                        Write-IniText $iniPath $updated
                    }
                    $cfg = "$skinName\Folders\$folderName"
                    $bangList.Add("[!SetVariable HoverStyle `"$chosenHover`" `"$cfg`"]")
                    $bangList.Add("[!HideMeterGroup HoverMeters `"$cfg`"][!Redraw `"$cfg`"]")
                }
                Invoke-RainmeterBangs $bangList.ToArray()
            } else {
                Commit-ManagerChanges
            }

            Sync-AppearanceSelections
            $statusLabel.Text = "Applied '$($sender.Text)' hover feedback style to all folders."
        })
    }

    foreach ($slb in $selButtons) {
        $slb.Add_Click({
            param($sender, $e)
            $chosenSel = [string]$sender.Tag
            if (!$chosenSel) { return }
            $currentSel = if ($Data.Value.PSObject.Properties['selectionStyle'] -and $Data.Value.selectionStyle) { [string]$Data.Value.selectionStyle } else { "Default" }
            if ($currentSel -eq $chosenSel) { return }

            if ($Data.Value.PSObject.Properties['selectionStyle']) { $Data.Value.selectionStyle = $chosenSel }
            else { $Data.Value | Add-Member -NotePropertyName "selectionStyle" -NotePropertyValue $chosenSel -Force }

            $skinName = Get-RootConfigName
            $folderNames = [string[]](Get-FolderDirectoryNames $Data.Value.folders)

            $allHaveSelVar = ($folderNames.Count -gt 0)
            foreach ($folderName in $folderNames) {
                $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
                if (!(Test-Path $iniPath)) { $allHaveSelVar = $false; break }
                $rawCheck = Read-IniText $iniPath
                if ($rawCheck -notmatch '(?m)^SelectionStyle=' -or $rawCheck -notmatch '(?m)^SelPillTopRGB=') { $allHaveSelVar = $false; break }
            }

            if ($allHaveSelVar) {
                Save-Data $Data.Value
                $bangList = New-Object System.Collections.Generic.List[string]
                foreach ($folderName in $folderNames) {
                    $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
                    $raw = Read-IniText $iniPath
                    $updated = [Regex]::Replace($raw, '(?m)^SelectionStyle=.*$', "SelectionStyle=$chosenSel")
                    if ($updated -ne $raw -or !(Test-IsUtf16LeBom $iniPath)) {
                        Write-IniText $iniPath $updated
                    }
                    $cfg = "$skinName\Folders\$folderName"
                    $bangList.Add("[!CommandMeasure MeasureToggle `"ClearSelection()`" `"$cfg`"]")
                    $bangList.Add("[!SetVariable SelectionStyle `"$chosenSel`" `"$cfg`"]")
                    $bangList.Add("[!Redraw `"$cfg`"]")
                }
                Invoke-RainmeterBangs $bangList.ToArray()
            } else {
                Commit-ManagerChanges
            }

            Sync-AppearanceSelections
            $statusLabel.Text = "Applied '$($sender.Text)' selection style to all folders."
        })
    }

    foreach ($ab in $animButtons) {
        $ab.Add_Click({
            param($sender, $e)
            $chosenAnim = [string]$sender.Tag
            if (!$chosenAnim) { return }
            $currentAnim = if ($Data.Value.PSObject.Properties['animation']) { [string]$Data.Value.animation } else { "" }
            if ($currentAnim -eq $chosenAnim) { return }

            if ($Data.Value.PSObject.Properties['animation']) { $Data.Value.animation = $chosenAnim }
            else { $Data.Value | Add-Member -NotePropertyName "animation" -NotePropertyValue $chosenAnim -Force }

            Save-Data $Data.Value

            $skinName = Get-RootConfigName
            $folderNames = [string[]](Get-FolderDirectoryNames $Data.Value.folders)
            $bangList = New-Object System.Collections.Generic.List[string]

            foreach ($folderName in $folderNames) {
                $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
                if (Test-Path $iniPath) {
                    $raw = Read-IniText $iniPath
                    $updated = [Regex]::Replace($raw, '(?m)^AnimStyle=.*$', "AnimStyle=$chosenAnim")
                    if ($updated -ne $raw -or !(Test-IsUtf16LeBom $iniPath)) {
                        Write-IniText $iniPath $updated
                    }
                }
                $bangList.Add("[!SetVariable AnimStyle `"$chosenAnim`" `"$skinName\Folders\$folderName`"]")
            }

            Invoke-RainmeterBangs $bangList.ToArray()
            Sync-AppearanceSelections
            $statusLabel.Text = "Applied '$chosenAnim' animation to all folders."
        })
    }

    foreach ($mb in $layoutModeButtons) {
        $mb.Add_Click({
            param($sender, $e)
            $chosenMode = [string]$sender.Tag
            if ($chosenMode -notin @("Paginated", "Free")) { return }
            $curMode = if ($Data.Value.PSObject.Properties['gridLayoutMode'] -and $Data.Value.gridLayoutMode) { [string]$Data.Value.gridLayoutMode } else { "Paginated" }
            if ($curMode -eq $chosenMode) { return }

            if ($Data.Value.PSObject.Properties['gridLayoutMode']) { $Data.Value.gridLayoutMode = $chosenMode }
            else { $Data.Value | Add-Member -NotePropertyName "gridLayoutMode" -NotePropertyValue $chosenMode -Force }

            Commit-ManagerChanges
            Sync-AppearanceSelections
            if ($chosenMode -eq "Free") {
                $statusLabel.Text = "Switched to Free Layout (all shortcuts displayed without pagination)."
            } else {
                $curCols = if ($Data.Value.PSObject.Properties['gridColumns'] -and $null -ne $Data.Value.gridColumns) { [int]$Data.Value.gridColumns } else { 4 }
                $statusLabel.Text = "Switched to Paginated Grid (${curCols}x${curCols}, $($curCols * $curCols) per page)."
            }
        })
    }

    foreach ($cb in $colButtons) {
        $cb.Add_Click({
            param($sender, $e)
            $chosenCols = [int]$sender.Tag
            if ([int]$Data.Value.gridColumns -eq $chosenCols) { return }

            if ($Data.Value.PSObject.Properties['gridColumns']) { $Data.Value.gridColumns = $chosenCols }
            else { $Data.Value | Add-Member -NotePropertyName "gridColumns" -NotePropertyValue $chosenCols -Force }

            Commit-ManagerChanges
            Sync-AppearanceSelections
            $curMode = if ($Data.Value.PSObject.Properties['gridLayoutMode'] -and $Data.Value.gridLayoutMode) { [string]$Data.Value.gridLayoutMode } else { "Paginated" }
            if ($curMode -eq "Free") {
                $statusLabel.Text = "Updated popup layout to $chosenCols columns (Free Layout)."
            } else {
                $statusLabel.Text = "Updated popup grid to ${chosenCols}x${chosenCols} ($($chosenCols * $chosenCols) per page)."
            }
        })
    }

    foreach ($db in $densityButtons) {
        $db.Add_Click({
            param($sender, $e)
            $chosenDensity = [string]$sender.Tag
            if ([string]$Data.Value.gridDensity -eq $chosenDensity) { return }

            if ($Data.Value.PSObject.Properties['gridDensity']) { $Data.Value.gridDensity = $chosenDensity }
            else { $Data.Value | Add-Member -NotePropertyName "gridDensity" -NotePropertyValue $chosenDensity -Force }

            Commit-ManagerChanges
            Sync-AppearanceSelections
            $statusLabel.Text = "Updated icon spacing to $chosenDensity."
        })
    }

    $script:lastSizePush = [DateTime]::MinValue

    function script:Test-AllFoldersHaveSizeVars {
        $folderNames = [string[]](Get-FolderDirectoryNames $Data.Value.folders)
        if ($folderNames.Count -eq 0) { return $false }
        foreach ($folderName in $folderNames) {
            $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
            if (!(Test-Path $iniPath)) { return $false }
            $rawCheck = Read-IniText $iniPath
            if ($rawCheck -notmatch '(?m)^FolderSizeScale=' -or $rawCheck -notmatch '(?m)^PopupSizeScale=') {
                return $false
            }
        }
        return $true
    }

    function script:Apply-FolderSizeLive([bool]$Persist) {
        $fSize = [Math]::Max(60, [Math]::Min(150, [int]$folderSizeSlider.Value))

        if (!$Persist) {
            $now = [DateTime]::UtcNow
            if (($now - $script:lastSizePush).TotalMilliseconds -lt 50) { return }
            $script:lastSizePush = $now
        }

        $hasLiveSizeVars = Test-AllFoldersHaveSizeVars
        if (!$hasLiveSizeVars) {
            if ($Persist) {
                if ($Data.Value.PSObject.Properties['folderSize']) { $Data.Value.folderSize = $fSize }
                else { $Data.Value | Add-Member -NotePropertyName "folderSize" -NotePropertyValue $fSize -Force }
                Commit-ManagerChanges
            }
            return
        }

        $fScaleStr = [Math]::Round($fSize / 100.0, 2).ToString([System.Globalization.CultureInfo]::InvariantCulture)
        $skinName = Get-RootConfigName
        $folderNames = [string[]](Get-FolderDirectoryNames $Data.Value.folders)
        $bangList = New-Object System.Collections.Generic.List[string]

        if ($Persist) {
            if ($Data.Value.PSObject.Properties['folderSize']) { $Data.Value.folderSize = $fSize }
            else { $Data.Value | Add-Member -NotePropertyName "folderSize" -NotePropertyValue $fSize -Force }
            Save-Data $Data.Value

            foreach ($folderName in $folderNames) {
                $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
                if (Test-Path $iniPath) {
                    $raw = Read-IniText $iniPath
                    $updated = [Regex]::Replace($raw, '(?m)^FolderSizeScale=.*$', "FolderSizeScale=$fScaleStr")
                    if ($updated -ne $raw -or !(Test-IsUtf16LeBom $iniPath)) {
                        Write-IniText $iniPath $updated
                    }
                }
            }
        }

        foreach ($folderName in $folderNames) {
            $cfg = "$skinName\Folders\$folderName"
            $bangList.Add("[!SetVariable FolderSizeScale `"$fScaleStr`" `"$cfg`"]")
            $bangList.Add("[!UpdateMeter * `"$cfg`"][!Redraw `"$cfg`"]")
        }

        Invoke-RainmeterBangs $bangList.ToArray()
    }

    $folderSizeSlider.Add_ValueChanged({
        $folderSizeVal.Text = "$($folderSizeSlider.Value)%"
        Apply-FolderSizeLive $false
    })
    $folderSizeSlider.Add_ValueCommitted({
        Apply-FolderSizeLive $true
        $statusLabel.Text = "Updated folder icon size to $($folderSizeSlider.Value)%."
    })

    $popupSizeSlider.Add_ValueChanged({
        $popupSizeVal.Text = "$($popupSizeSlider.Value)%"
    })
    $popupSizeSlider.Add_ValueCommitted({
        $popSize = [Math]::Max(60, [Math]::Min(150, [int]$popupSizeSlider.Value))
        $curPop = if ($Data.Value.PSObject.Properties['popupSize'] -and $null -ne $Data.Value.popupSize) { [int]$Data.Value.popupSize } else { 100 }
        if ($Data.Value.PSObject.Properties['popupSize']) { $Data.Value.popupSize = $popSize }
        else { $Data.Value | Add-Member -NotePropertyName "popupSize" -NotePropertyValue $popSize -Force }
        if ($curPop -ne $popSize -or !(Test-AllFoldersHaveSizeVars)) {
            Commit-ManagerChanges
        } else {
            Save-Data $Data.Value
        }
        $statusLabel.Text = "Updated popup size to $popSize%."
    })

    $resetSizeBtn.Add_Click({
        $prevPop = if ($Data.Value.PSObject.Properties['popupSize'] -and $null -ne $Data.Value.popupSize) { [int]$Data.Value.popupSize } else { 100 }
        $folderSizeSlider.Value = 100
        $popupSizeSlider.Value = 100
        $folderSizeVal.Text = "100%"
        $popupSizeVal.Text = "100%"

        if ($Data.Value.PSObject.Properties['folderSize']) { $Data.Value.folderSize = 100 }
        else { $Data.Value | Add-Member -NotePropertyName "folderSize" -NotePropertyValue 100 -Force }
        if ($Data.Value.PSObject.Properties['popupSize']) { $Data.Value.popupSize = 100 }
        else { $Data.Value | Add-Member -NotePropertyName "popupSize" -NotePropertyValue 100 -Force }

        if ($prevPop -ne 100 -or !(Test-AllFoldersHaveSizeVars)) {
            Commit-ManagerChanges
        } else {
            Apply-FolderSizeLive $true
        }
        $statusLabel.Text = "Reset sizes to defaults (Folder Icon 100%, Popup 100%)."
    })

    $script:lastOpacityPush = [DateTime]::MinValue

    function script:Apply-OpacityLive([bool]$Persist) {
        $fOp = [int]$folderOpSlider.Value
        $popOp = [int]$popupOpSlider.Value
        $pOp = [int]$prevOpSlider.Value

        if (!$Persist) {
            $now = [DateTime]::UtcNow
            if (($now - $script:lastOpacityPush).TotalMilliseconds -lt 50) { return }
            $script:lastOpacityPush = $now
        }

        $folderScale = [Math]::Round($fOp / 100.0, 2).ToString([System.Globalization.CultureInfo]::InvariantCulture)
        $popupScale = [Math]::Round($popOp / 100.0, 2).ToString([System.Globalization.CultureInfo]::InvariantCulture)
        $prevAlpha = [int][Math]::Round(255 * ($pOp / 100.0))

        $skinName = Get-RootConfigName
        $folderNames = [string[]](Get-FolderDirectoryNames $Data.Value.folders)
        $bangList = New-Object System.Collections.Generic.List[string]

        if ($Persist) {
            $Data.Value.folderOpacity = $fOp
            $Data.Value.popupOpacity = $popOp
            $Data.Value.previewOpacity = $pOp
            Save-Data $Data.Value

            foreach ($folderName in $folderNames) {
                $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
                if (Test-Path $iniPath) {
                    $raw = Read-IniText $iniPath
                    $updated = [Regex]::Replace($raw, '(?m)^FolderAlphaScale=.*$', "FolderAlphaScale=$folderScale")
                    if ($updated -match '(?m)^PopupAlphaScale=') {
                        $updated = [Regex]::Replace($updated, '(?m)^PopupAlphaScale=.*$', "PopupAlphaScale=$popupScale")
                    } else {
                        $updated = [Regex]::Replace($updated, '(?m)^(FolderAlphaScale=.*)$', "`$1`r`nPopupAlphaScale=$popupScale")
                    }
                    $updated = [Regex]::Replace($updated, '(?m)^PreviewAlpha=.*$', "PreviewAlpha=$prevAlpha")
                    if ($updated -ne $raw -or !(Test-IsUtf16LeBom $iniPath)) {
                        Write-IniText $iniPath $updated
                    }
                }
            }
        }

        foreach ($folderName in $folderNames) {
            $cfg = "$skinName\Folders\$folderName"
            $bangList.Add("[!SetVariable FolderAlphaScale `"$folderScale`" `"$cfg`"]")
            $bangList.Add("[!SetVariable PopupAlphaScale `"$popupScale`" `"$cfg`"]")
            $bangList.Add("[!SetVariable PreviewAlpha `"$prevAlpha`" `"$cfg`"]")
            $bangList.Add("[!UpdateMeter * `"$cfg`"][!Redraw `"$cfg`"]")
        }

        Invoke-RainmeterBangs $bangList.ToArray()
    }

    $folderOpSlider.Add_ValueChanged({
        $folderOpVal.Text = "$($folderOpSlider.Value)%"
        Apply-OpacityLive $false
    })
    $folderOpSlider.Add_ValueCommitted({
        Apply-OpacityLive $true
        $statusLabel.Text = "Updated folder icon opacity to $($folderOpSlider.Value)%."
    })

    $popupOpSlider.Add_ValueChanged({
        $popupOpVal.Text = "$($popupOpSlider.Value)%"
        Apply-OpacityLive $false
    })
    $popupOpSlider.Add_ValueCommitted({
        Apply-OpacityLive $true
        $statusLabel.Text = "Updated expanded popup opacity to $($popupOpSlider.Value)%."
    })

    $prevOpSlider.Add_ValueChanged({
        $prevOpVal.Text = "$($prevOpSlider.Value)%"
        Apply-OpacityLive $false
    })
    $prevOpSlider.Add_ValueCommitted({
        Apply-OpacityLive $true
        $statusLabel.Text = "Updated preview icons opacity to $($prevOpSlider.Value)%."
    })

    $resetOpacityBtn.Add_Click({
        $folderOpSlider.Value = 100
        $popupOpSlider.Value = 100
        $prevOpSlider.Value = 92
        $folderOpVal.Text = "100%"
        $popupOpVal.Text = "100%"
        $prevOpVal.Text = "92%"
        Apply-OpacityLive $true
        $statusLabel.Text = "Reset opacity to defaults (Folder 100%, Popup 100%, Preview 92%)."
    })

    # =========================================================================
    # UNIFIED DRAG & DROP (REORDER, MOVE BETWEEN FOLDERS, DROP FROM EXPLORER)
    # =========================================================================
    $form.AllowDrop = $true
    $grid.AllowDrop = $true
    $folderList.AllowDrop = $true

    function script:Move-ShortcutBetweenFolders($SourceFolder, $TargetFolder, [string]$AppId) {
        if (!$SourceFolder -or !$TargetFolder -or [string]::IsNullOrEmpty($AppId)) { return $null }
        if ([string]$SourceFolder.id -eq [string]$TargetFolder.id) { return $null }

        $srcList = New-Object System.Collections.Generic.List[object]
        $movedApp = $null
        foreach ($s in @($SourceFolder.shortcuts)) {
            if ($null -eq $movedApp -and [string]$s.id -eq $AppId) {
                $movedApp = $s
            } else {
                [void]$srcList.Add($s)
            }
        }
        if ($null -eq $movedApp) { return $null }

        $dstList = New-Object System.Collections.Generic.List[object]
        foreach ($s in @($TargetFolder.shortcuts)) {
            [void]$dstList.Add($s)
        }
        [void]$dstList.Add($movedApp)

        $SourceFolder.shortcuts = $srcList.ToArray()
        $TargetFolder.shortcuts = $dstList.ToArray()
        return $movedApp
    }

    $script:dragMode = ""
    $script:dragSourceIndex = -1
    $script:dragSourceName = ""
    $script:lastDropSlot = -1

    $grid.Add_ItemDrag({
        param($sender, $e)
        if ($null -eq $e.Item) { return }
        $isSearching = ![string]::IsNullOrWhiteSpace($script:searchQuery)
        if ($isSearching) {
            $script:dragMode = "SearchShortcut"
        } elseif (![string]::IsNullOrEmpty($script:selectedFolderId)) {
            $script:dragMode = "Shortcut"
        } else {
            $script:dragMode = "Folder"
        }

        $script:dragSourceIndex = $e.Item.Index
        $script:dragSourceName = ([string]$e.Item.Text) -replace ' \[Missing\]$', ''
        $script:lastDropSlot = -1

        $reorderSyncTimer.Stop()
        $e.Item.Selected = $true
        $e.Item.Focused = $true
        $grid.ShowItemToolTips = $false
        $grid.SetDragSource($script:dragSourceIndex)

        try {
            [void]$grid.DoDragDrop($e.Item, [Windows.Forms.DragDropEffects]::Move)
        } finally {
            $grid.ClearDragState()
            $grid.ShowItemToolTips = $true
            $script:dragMode = ""
            $script:dragSourceIndex = -1
            $script:dragSourceName = ""
            $script:lastDropSlot = -1
            if ($script:dragHoverFolderIdx -ne -1) {
                $script:dragHoverFolderIdx = -1
                $folderList.Invalidate()
            }
            if ($script:reorderCommitPending) {
                $reorderSyncTimer.Start()
            }
        }
    })

    $gridDragOverHandler = {
        param($sender, $e)
        $isSearching = ![string]::IsNullOrWhiteSpace($script:searchQuery)

        if ($e.Data.GetDataPresent([Windows.Forms.ListViewItem])) {
            if ($isSearching) {
                $grid.ClearDropIndicator()
                $e.Effect = [Windows.Forms.DragDropEffects]::None
                if ($script:lastDropSlot -ne -2) {
                    $script:lastDropSlot = -2
                    $statusLabel.Text = "Drag onto a folder in the left sidebar to move this shortcut."
                }
                return
            }

            $draggedItem = $e.Data.GetData([Windows.Forms.ListViewItem])
            $srcIdx = if ($script:dragSourceIndex -ge 0) { $script:dragSourceIndex } elseif ($null -ne $draggedItem) { $draggedItem.Index } else { -1 }
            $pt = $grid.PointToClient((New-Object Drawing.Point($e.X, $e.Y)))
            $grid.AutoScrollForDrag($pt)

            $drop = $grid.ComputeDropTarget($pt, $srcIdx)
            if ($drop.IsValid -and !$drop.IsNoOp) {
                $grid.SetDropIndicator($drop.InsertSlot, $drop.BarRect, $srcIdx)
                $e.Effect = [Windows.Forms.DragDropEffects]::Move
                if ($script:lastDropSlot -ne $drop.InsertSlot) {
                    $script:lastDropSlot = $drop.InsertSlot
                    if ($drop.TargetItemIndex -ge 0 -and $drop.TargetItemIndex -lt $grid.Items.Count) {
                        $tgtName = ([string]$grid.Items[$drop.TargetItemIndex].Text) -replace ' \[Missing\]$', ''
                        $posWord = if ($drop.InsertAfter) { "after" } else { "before" }
                        $statusLabel.Text = "Drop to place '$($script:dragSourceName)' $posWord '$tgtName'."
                    }
                }
            } else {
                $grid.ClearDropIndicator()
                $e.Effect = [Windows.Forms.DragDropEffects]::None
                if ($script:lastDropSlot -ne -1) {
                    $script:lastDropSlot = -1
                    if ($script:dragMode -eq "Shortcut") {
                        $statusLabel.Text = "Drag between icons to reorder, or onto a sidebar folder to move."
                    } else {
                        $statusLabel.Text = "Drag between folders to reorder."
                    }
                }
            }
            return
        }

        if ($e.Data.GetDataPresent([Windows.Forms.DataFormats]::FileDrop)) {
            $grid.ClearDropIndicator()
            if (!$isSearching -and ![string]::IsNullOrEmpty($script:selectedFolderId)) {
                $e.Effect = [Windows.Forms.DragDropEffects]::Copy
            } else {
                $e.Effect = [Windows.Forms.DragDropEffects]::None
            }
            return
        }

        $grid.ClearDropIndicator()
        $e.Effect = [Windows.Forms.DragDropEffects]::None
    }

    $grid.Add_DragLeave({
        $grid.ClearDropIndicator()
        $script:lastDropSlot = -1
    })

    $fileDragEnterHandler = {
        param($sender, $e)
        if ($e.Data.GetDataPresent([Windows.Forms.DataFormats]::FileDrop)) {
            $e.Effect = [Windows.Forms.DragDropEffects]::Copy
        } else {
            $e.Effect = [Windows.Forms.DragDropEffects]::None
        }
    }

    $folderListDragOverHandler = {
        param($sender, $e)
        $pt = $folderList.PointToClient((New-Object Drawing.Point($e.X, $e.Y)))
        $index = $folderList.IndexFromPoint($pt)
        $foldersArr = @($Data.Value.folders)
        $newHoverIdx = -1

        if ($e.Data.GetDataPresent([Windows.Forms.ListViewItem])) {
            if ($script:dragMode -eq "Folder") {
                $e.Effect = [Windows.Forms.DragDropEffects]::None
            } else {
                $draggedItem = $e.Data.GetData([Windows.Forms.ListViewItem])
                $srcFolderId = $script:selectedFolderId
                if ($null -ne $draggedItem -and $null -ne $draggedItem.Tag -and $draggedItem.Tag.PSObject.Properties['IsSearchResult'] -and [bool]$draggedItem.Tag.IsSearchResult) {
                    $srcFolderId = [string]$draggedItem.Tag.FolderId
                }
                if ($index -ge 0 -and $index -lt $foldersArr.Count -and ![string]::IsNullOrEmpty($srcFolderId)) {
                    $targetFolder = $foldersArr[$index]
                    if ($targetFolder -and [string]$targetFolder.id -ne $srcFolderId) {
                        $e.Effect = [Windows.Forms.DragDropEffects]::Move
                        $newHoverIdx = $index
                    } else {
                        $e.Effect = [Windows.Forms.DragDropEffects]::None
                    }
                } else {
                    $e.Effect = [Windows.Forms.DragDropEffects]::None
                }
            }
        } elseif ($e.Data.GetDataPresent([Windows.Forms.DataFormats]::FileDrop)) {
            if ($index -ge 0 -and $index -lt $foldersArr.Count) {
                $e.Effect = [Windows.Forms.DragDropEffects]::Copy
                $newHoverIdx = $index
            } else {
                $e.Effect = [Windows.Forms.DragDropEffects]::None
            }
        } else {
            $e.Effect = [Windows.Forms.DragDropEffects]::None
        }

        if ($script:dragHoverFolderIdx -ne $newHoverIdx) {
            $script:dragHoverFolderIdx = $newHoverIdx
            $folderList.Invalidate()
            if ($newHoverIdx -ge 0) {
                $hoverName = [string]$foldersArr[$newHoverIdx].name
                if ($e.Data.GetDataPresent([Windows.Forms.ListViewItem])) {
                    $statusLabel.Text = "Drop to move shortcut to '$hoverName'."
                } else {
                    $statusLabel.Text = "Drop to add file(s) to '$hoverName'."
                }
            }
        }
    }

    $folderList.Add_DragLeave({
        if ($script:dragHoverFolderIdx -ne -1) {
            $script:dragHoverFolderIdx = -1
            $folderList.Invalidate()
        }
    })

    $gridDragDropHandler = {
        param($sender, $e)
        $grid.ClearDragState()
        $script:lastDropSlot = -1

        if (![string]::IsNullOrWhiteSpace($script:searchQuery)) {
            $statusLabel.Text = "Drag a search result onto a folder in the left sidebar to move it."
            return
        }

        # Case 1: Reordering an existing item inside the grid (shortcut inside folder OR folder in All Folders)
        if ($e.Data.GetDataPresent([Windows.Forms.ListViewItem])) {
            $draggedItem = $e.Data.GetData([Windows.Forms.ListViewItem])
            if ($null -eq $draggedItem) { return }
            $pt = $grid.PointToClient((New-Object Drawing.Point($e.X, $e.Y)))

            # Subcase 1A: Reordering folders in All Folders overview
            if ([string]::IsNullOrEmpty($script:selectedFolderId)) {
                $fromId = [string]$draggedItem.Tag
                $foldersArr = @($Data.Value.folders)
                $fromIdx = -1
                for ($i = 0; $i -lt $foldersArr.Count; $i++) {
                    if ([string]$foldersArr[$i].id -eq $fromId) { $fromIdx = $i; break }
                }
                if ($fromIdx -lt 0) { return }

                $drop = $grid.ComputeDropTarget($pt, $fromIdx)
                if (!$drop.IsValid -or $drop.IsNoOp -or $drop.FinalIndex -eq $fromIdx) { return }
                $finalIdx = $drop.FinalIndex

                $fList = New-Object System.Collections.Generic.List[object]
                foreach ($f in $foldersArr) { [void]$fList.Add($f) }
                $movedFolder = $fList[$fromIdx]
                $fList.RemoveAt($fromIdx)
                $fList.Insert($finalIdx, $movedFolder)
                $Data.Value.folders = $fList.ToArray()

                # Instant in-place reorder in both grid and sidebar (zero disk icon reload)
                $grid.BeginUpdate()
                try {
                    if ($fromIdx -lt $grid.Items.Count) {
                        $movedLv = $grid.Items[$fromIdx]
                        $savedKey = $movedLv.ImageKey
                        $grid.Items.RemoveAt($fromIdx)
                        $grid.Items.Insert($finalIdx, $movedLv)
                        if (![string]::IsNullOrEmpty($savedKey)) { $movedLv.ImageKey = $savedKey }
                        $grid.ArrangeIcons([Windows.Forms.ListViewAlignment]::Top)
                        $movedLv.Selected = $true
                        $movedLv.Focused = $true
                        $movedLv.EnsureVisible()
                    }
                } finally {
                    $grid.EndUpdate()
                }
                $grid.Update()

                $script:suppressListEvent = $true
                $folderList.BeginUpdate()
                try {
                    if ($fromIdx -lt $folderList.Items.Count) {
                        $movedLbl = $folderList.Items[$fromIdx]
                        $folderList.Items.RemoveAt($fromIdx)
                        $folderList.Items.Insert($finalIdx, $movedLbl)
                    }
                } finally {
                    $folderList.EndUpdate()
                    $script:suppressListEvent = $false
                }
                $folderList.Invalidate()

                Save-Data $Data.Value
                try {
                    $stateFile = Join-Path $Resource "FolderState.txt"
                    $allCurrent = [string[]](Get-FolderDirectoryNames $Data.Value.folders)
                    [IO.File]::WriteAllLines($stateFile, $allCurrent, $Utf8NoBom)
                } catch {}

                $statusLabel.Text = "Moved folder '$($movedFolder.name)' to position $($finalIdx + 1)."
                return
            }

            # Subcase 1B: Reordering shortcuts inside an open folder
            $folder = @($Data.Value.folders | Where-Object { [string]$_.id -eq $script:selectedFolderId })[0]
            if (!$folder) { return }

            $fromId = [string]$draggedItem.Tag
            $shortcutsArr = @($folder.shortcuts)
            $fromIdx = -1
            for ($i = 0; $i -lt $shortcutsArr.Count; $i++) {
                if ([string]$shortcutsArr[$i].id -eq $fromId) { $fromIdx = $i; break }
            }
            if ($fromIdx -lt 0) { return }

            $drop = $grid.ComputeDropTarget($pt, $fromIdx)
            if (!$drop.IsValid -or $drop.IsNoOp -or $drop.FinalIndex -eq $fromIdx) { return }
            $finalIdx = $drop.FinalIndex

            $list = New-Object System.Collections.Generic.List[object]
            foreach ($s in $shortcutsArr) { [void]$list.Add($s) }
            $movedApp = $list[$fromIdx]
            $list.RemoveAt($fromIdx)
            $list.Insert($finalIdx, $movedApp)
            $folder.shortcuts = $list.ToArray()

            # Instant in-place ListView reorder (preserves icons, tooltips, scroll position, & selection)
            $grid.BeginUpdate()
            try {
                if ($fromIdx -lt $grid.Items.Count) {
                    $movedLv = $grid.Items[$fromIdx]
                    $savedKey = $movedLv.ImageKey
                    $grid.Items.RemoveAt($fromIdx)
                    $grid.Items.Insert($finalIdx, $movedLv)
                    if (![string]::IsNullOrEmpty($savedKey)) { $movedLv.ImageKey = $savedKey }
                    $grid.ArrangeIcons([Windows.Forms.ListViewAlignment]::Top)
                    $movedLv.Selected = $true
                    $movedLv.Focused = $true
                    $movedLv.EnsureVisible()
                }
            } finally {
                $grid.EndUpdate()
            }
            $grid.Update()

            # Persist Data.json immediately and debounce Rainmeter refresh so back-to-back drags stay instant
            Save-Data $Data.Value
            script:Schedule-ReorderCommit
            $statusLabel.Text = "Moved '$($movedApp.name)' to position $($finalIdx + 1) in '$($folder.name)'."
            return
        }

        # Case 2: Dropping external files/shortcuts from Windows Explorer
        if ([string]::IsNullOrEmpty($script:selectedFolderId)) {
            $statusLabel.Text = "Open a folder first, or drop files directly onto a folder in the left sidebar."
            return
        }
        $folder = @($Data.Value.folders | Where-Object { [string]$_.id -eq $script:selectedFolderId })[0]
        if (!$folder) { return }

        if ($e.Data.GetDataPresent([Windows.Forms.DataFormats]::FileDrop)) {
            $rawDrop = $e.Data.GetData([Windows.Forms.DataFormats]::FileDrop)
            $paths = if ($null -ne $rawDrop) { [string[]]$rawDrop } else { [string[]]@() }
            $added = Add-ShortcutsToFolder $folder $paths
            if ($added -gt 0) {
                script:Commit-ManagerChanges
                script:Refresh-UI
                $statusLabel.Text = "Added $added dropped shortcut(s) to '$($folder.name)'."
            }
        }
    }

    $folderListDragDropHandler = {
        param($sender, $e)
        if ($script:dragHoverFolderIdx -ne -1) {
            $script:dragHoverFolderIdx = -1
            $folderList.Invalidate()
        }

        $pt = $folderList.PointToClient((New-Object Drawing.Point($e.X, $e.Y)))
        $index = $folderList.IndexFromPoint($pt)
        $foldersArr = @($Data.Value.folders)
        if ($index -lt 0 -or $index -ge $foldersArr.Count) { return }
        $targetFolder = $foldersArr[$index]
        if (!$targetFolder) { return }

        # Case 1: Moving a shortcut dragged from the open folder or search results into another folder
        if ($e.Data.GetDataPresent([Windows.Forms.ListViewItem])) {
            if ($script:dragMode -eq "Folder") { return }
            $draggedItem = $e.Data.GetData([Windows.Forms.ListViewItem])
            if ($null -eq $draggedItem) { return }
            $srcFolderId = $script:selectedFolderId
            $movedAppId = [string]$draggedItem.Tag
            if ($null -ne $draggedItem.Tag -and $draggedItem.Tag.PSObject.Properties['IsSearchResult'] -and [bool]$draggedItem.Tag.IsSearchResult) {
                $srcFolderId = [string]$draggedItem.Tag.FolderId
                $movedAppId = [string]$draggedItem.Tag.AppId
            }
            if ([string]::IsNullOrEmpty($srcFolderId)) { return }
            $sourceFolder = @($foldersArr | Where-Object { [string]$_.id -eq $srcFolderId })[0]
            if (!$sourceFolder) { return }

            $movedApp = script:Move-ShortcutBetweenFolders $sourceFolder $targetFolder $movedAppId
            if ($movedApp) {
                script:Commit-ManagerChanges
                script:Refresh-UI
                $statusLabel.Text = "Moved '$($movedApp.name)' from '$($sourceFolder.name)' to '$($targetFolder.name)'."
            }
            return
        }

        # Case 2: Dropping external files/shortcuts from Windows Explorer onto a folder
        if ($e.Data.GetDataPresent([Windows.Forms.DataFormats]::FileDrop)) {
            $rawDrop = $e.Data.GetData([Windows.Forms.DataFormats]::FileDrop)
            $paths = if ($null -ne $rawDrop) { [string[]]$rawDrop } else { [string[]]@() }
            $added = Add-ShortcutsToFolder $targetFolder $paths
            if ($added -gt 0) {
                script:Commit-ManagerChanges
                script:Refresh-UI
                $statusLabel.Text = "Added $added dropped shortcut(s) to '$($targetFolder.name)'."
            }
        }
    }

    $form.Add_DragEnter($fileDragEnterHandler)
    $folderList.Add_DragEnter($folderListDragOverHandler)
    $folderList.Add_DragOver($folderListDragOverHandler)
    $grid.Add_DragEnter($gridDragOverHandler)
    $grid.Add_DragOver($gridDragOverHandler)
    $grid.Add_DragDrop($gridDragDropHandler)
    $folderList.Add_DragDrop($folderListDragDropHandler)

    # =========================================================================
    # INITIALIZE & SHOW
    # =========================================================================
    Apply-Theme $script:isDarkMode
    Switch-Page "Folders"
    Refresh-UI
    Layout-FolderHeader
    Layout-AppearanceCards

    $form.Add_Shown({
        [ModernWin32]::SetDarkTitleBar($form.Handle, $script:isDarkMode)
        [ModernWin32]::SetCueBanner($searchBox.Handle, "Search shortcuts...")
        [ModernWin32]::SetCueBanner($newFolderName.Handle, "New folder...")
        [ModernWin32]::SetCueBanner($renameBox.Handle, "Select a folder...")
        [ModernWin32]::SetCueBanner($shortcutRenameBox.Handle, "Shortcut name")
        Layout-FolderHeader
        Layout-AppearanceCards
        $form.Activate()
        $form.BringToFront()
    })

    $form.Add_FormClosing({
        script:Flush-ReorderCommit
    })

    try {
        [void]$form.ShowDialog()
    } finally {
        if ($null -ne $reorderSyncTimer) {
            $reorderSyncTimer.Stop()
            $reorderSyncTimer.Dispose()
        }
        if ($null -ne $grid.LargeImageList) { $grid.LargeImageList.Dispose() }
        if ($null -ne $uiToolTip) { $uiToolTip.Dispose() }
        foreach ($fnt in @($fontBase, $fontTitle, $fontBrand, $fontSection, $fontCaption, $fontSmallBold, $fontNav, $fontBtn, $fontPlus, $fontList, $fontListBold, $fontBadge)) {
            if ($null -ne $fnt) { $fnt.Dispose() }
        }
        $form.Dispose()
    }
}
function Load-Data {
    if (!(Test-Path $DataFile)) {
        $starter = @{
            animation = "ExpandCollapse"
            folders = @(
                @{ id="f_work"; name="Work"; shortcuts=@() },
                @{ id="f_games"; name="Games"; shortcuts=@() }
            )
        }
        $starter | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $DataFile -Encoding UTF8
    }
    $data = Get-Content -LiteralPath $DataFile -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($null -eq $data.folders) {
        $data = [pscustomobject]@{ animation = "ExpandCollapse"; folders = @() }
    }
    if ($data -is [hashtable]) {
        if (!$data.ContainsKey("animation") -or [string]::IsNullOrWhiteSpace($data["animation"])) {
            $data["animation"] = "ExpandCollapse"
        }
    } else {
        if (!$data.PSObject.Properties['animation'] -or [string]::IsNullOrWhiteSpace($data.animation)) {
            $data | Add-Member -NotePropertyName "animation" -NotePropertyValue "ExpandCollapse" -Force
        }
    }
    if (!$data.PSObject.Properties['folderOpacity'] -or $null -eq $data.folderOpacity) {
        $data | Add-Member -NotePropertyName "folderOpacity" -NotePropertyValue 100 -Force
    }
    if (!$data.PSObject.Properties['popupOpacity'] -or $null -eq $data.popupOpacity) {
        $data | Add-Member -NotePropertyName "popupOpacity" -NotePropertyValue 100 -Force
    }
    if (!$data.PSObject.Properties['previewOpacity'] -or $null -eq $data.previewOpacity) {
        $data | Add-Member -NotePropertyName "previewOpacity" -NotePropertyValue 92 -Force
    }
    if (!$data.PSObject.Properties['folderSize'] -or $null -eq $data.folderSize) {
        $data | Add-Member -NotePropertyName "folderSize" -NotePropertyValue 100 -Force
    }
    if (!$data.PSObject.Properties['popupSize'] -or $null -eq $data.popupSize) {
        $data | Add-Member -NotePropertyName "popupSize" -NotePropertyValue 100 -Force
    }
    if (!$data.PSObject.Properties['gridColumns'] -or $null -eq $data.gridColumns) {
        $data | Add-Member -NotePropertyName "gridColumns" -NotePropertyValue 4 -Force
    }
    if (!$data.PSObject.Properties['gridDensity'] -or [string]::IsNullOrWhiteSpace($data.gridDensity)) {
        $data | Add-Member -NotePropertyName "gridDensity" -NotePropertyValue "Standard" -Force
    }
    if (!$data.PSObject.Properties['gridLayoutMode'] -or [string]::IsNullOrWhiteSpace($data.gridLayoutMode)) {
        $data | Add-Member -NotePropertyName "gridLayoutMode" -NotePropertyValue "Paginated" -Force
    }
    if (!$data.PSObject.Properties['folderStyle'] -or [string]::IsNullOrWhiteSpace($data.folderStyle)) {
        $data | Add-Member -NotePropertyName "folderStyle" -NotePropertyValue "Squircle" -Force
    }
    if (!$data.PSObject.Properties['hoverStyle'] -or [string]::IsNullOrWhiteSpace($data.hoverStyle)) {
        $data | Add-Member -NotePropertyName "hoverStyle" -NotePropertyValue "Default" -Force
    }
    if (!$data.PSObject.Properties['selectionStyle'] -or [string]::IsNullOrWhiteSpace($data.selectionStyle)) {
        $data | Add-Member -NotePropertyName "selectionStyle" -NotePropertyValue "Default" -Force
    }
    if (!$data.PSObject.Properties['darkMode'] -or $null -eq $data.darkMode) {
        $data | Add-Member -NotePropertyName "darkMode" -NotePropertyValue $true -Force
    }
    if (!$data.PSObject.Properties['foldersHidden'] -or $null -eq $data.foldersHidden) {
        $data | Add-Member -NotePropertyName "foldersHidden" -NotePropertyValue $false -Force
    }
    return $data
}

function Save-Data($Data) {
    $json = $Data | ConvertTo-Json -Depth 20
    [IO.File]::WriteAllText($DataFile, $json, $Utf8NoBom)
}

function Extract-Icon([string]$Path, [string]$Destination, $ShellCom = $null) {
    $candidate = $Path
    $iconIndex = 0
    $ownShell = $null
    $shortcut = $null
    try {
        $isSourceDir = Test-Path -LiteralPath $Path -PathType Container
        $ext = if ($isSourceDir) { "" } else { [IO.Path]::GetExtension($Path).ToLowerInvariant() }

        if ($ext -eq ".lnk") {
            $shellToUse = $ShellCom
            if ($null -eq $shellToUse) {
                $ownShell = New-Object -ComObject WScript.Shell
                $shellToUse = $ownShell
            }
            $shortcut = $shellToUse.CreateShortcut($Path)
            $resolvedIcon = ""
            if ($shortcut.IconLocation) {
                $parts = $shortcut.IconLocation -split ','
                $rawIconPath = $parts[0].Trim('"').Trim()
                if (![string]::IsNullOrWhiteSpace($rawIconPath)) {
                    $expandedIcon = [Environment]::ExpandEnvironmentVariables($rawIconPath)
                    if (Test-Path -LiteralPath $expandedIcon -PathType Leaf) {
                        $resolvedIcon = $expandedIcon
                        if ($parts.Count -gt 1) { [void][int]::TryParse($parts[1].Trim(), [ref]$iconIndex) }
                    }
                }
            }
            if (![string]::IsNullOrWhiteSpace($resolvedIcon)) {
                $candidate = $resolvedIcon
            } elseif ($shortcut.TargetPath) {
                $expandedTarget = [Environment]::ExpandEnvironmentVariables($shortcut.TargetPath.Trim('"').Trim())
                if (![string]::IsNullOrWhiteSpace($expandedTarget) -and (Test-Path -LiteralPath $expandedTarget)) {
                    $candidate = $expandedTarget
                    $iconIndex = 0
                }
            }
        } elseif ($ext -eq ".url") {
            foreach ($line in (Get-Content -LiteralPath $Path -ErrorAction SilentlyContinue)) {
                if ($line -match '^IconFile=(.+)$') {
                    $rawIconPath = $matches[1].Trim('"').Trim()
                    if (![string]::IsNullOrWhiteSpace($rawIconPath)) {
                        $expandedIcon = [Environment]::ExpandEnvironmentVariables($rawIconPath)
                        if (Test-Path -LiteralPath $expandedIcon -PathType Leaf) {
                            $candidate = $expandedIcon
                        }
                    }
                } elseif ($line -match '^IconIndex=(-?\d+)$') {
                    $iconIndex = [int]$matches[1]
                }
            }
        }

        $isCandidateDir = Test-Path -LiteralPath $candidate -PathType Container

        # 1. For files (exe/dll/ico or explicit IconLocation/IconFile), try ExtractIconEx first
        if (!$isCandidateDir) {
            $large = New-Object IntPtr[] 1
            $small = New-Object IntPtr[] 1
            try {
                $extracted = [IconExtractor]::ExtractIconEx($candidate, $iconIndex, $large, $small, 1)
                if ($extracted -gt 0 -and $large[0] -ne [IntPtr]::Zero) {
                    $ico = [Drawing.Icon]::FromHandle($large[0])
                    try {
                        $bmp = $ico.ToBitmap()
                        try {
                            $bmp.Save($Destination, [Drawing.Imaging.ImageFormat]::Png)
                        } finally {
                            $bmp.Dispose()
                        }
                    } finally {
                        $ico.Dispose()
                    }
                    return
                }
            } finally {
                if ($large[0] -ne [IntPtr]::Zero) { [void][IconExtractor]::DestroyIcon($large[0]) }
                if ($small[0] -ne [IntPtr]::Zero) { [void][IconExtractor]::DestroyIcon($small[0]) }
            }
        }

        # 2. Use Windows Shell (SHGetFileInfo) - handles folders, custom desktop.ini folders, special folders, and all file types
        $hShellIcon = [IconExtractor]::GetShellIconHandle($candidate, $isCandidateDir)
        if ($hShellIcon -ne [IntPtr]::Zero) {
            try {
                $ico = [Drawing.Icon]::FromHandle($hShellIcon)
                try {
                    $bmp = $ico.ToBitmap()
                    try {
                        $bmp.Save($Destination, [Drawing.Imaging.ImageFormat]::Png)
                    } finally {
                        $bmp.Dispose()
                    }
                } finally {
                    $ico.Dispose()
                }
                return
            } finally {
                [void][IconExtractor]::DestroyIcon($hShellIcon)
            }
        }

        # 3. Secondary fallback for non-directory files via ExtractAssociatedIcon
        $ico = $null
        $isSystemFallback = $false
        if (!$isCandidateDir -and (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            $ico = [Drawing.Icon]::ExtractAssociatedIcon($candidate)
        }
        if (!$ico) {
            $ico = [Drawing.SystemIcons]::Application
            $isSystemFallback = $true
        }
        try {
            $bmp = $ico.ToBitmap()
            try {
                $bmp.Save($Destination, [Drawing.Imaging.ImageFormat]::Png)
            } finally {
                $bmp.Dispose()
            }
        } finally {
            if (!$isSystemFallback) { $ico.Dispose() }
        }
    } catch {
        $bmp = [Drawing.SystemIcons]::Application.ToBitmap()
        try {
            $bmp.Save($Destination, [Drawing.Imaging.ImageFormat]::Png)
        } finally {
            $bmp.Dispose()
        }
    } finally {
        if ($null -ne $shortcut) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($shortcut) }
        if ($null -ne $ownShell) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($ownShell) }
    }
}

function Escape-Ini([string]$Value) {
    if ($null -eq $Value) { return "" }
    return $Value.Replace("#","##").Replace("`r"," ").Replace("`n"," ")
}

function Get-FolderDirectoryName([string]$Name) {
    $safe = $Name.Trim() -replace '[<>:"/\\|?*\x00-\x1F]', '_'
    $safe = $safe.TrimEnd(' ', '.')
    if ([string]::IsNullOrWhiteSpace($safe)) { $safe = "Folder" }
    return $safe
}

function Get-FolderDirectoryNames($Folders) {
    $used = @{}
    $names = New-Object System.Collections.Generic.List[string]
    if ($null -ne $Folders) {
        foreach ($folder in $Folders) {
            if ($null -eq $folder) { continue }
            $base = Get-FolderDirectoryName ([string]$folder.name)
        $name = $base
        $suffix = 2
        while ($used.ContainsKey($name)) {
            $name = "${base}_${suffix}"
            $suffix++
        }
            $used[$name] = $true
            [void]$names.Add($name)
        }
    }
    return ,$names.ToArray()
}

function Write-Launcher($Data) {
    Write-MonitorMetrics
    $folders = @($Data.folders)
    if (!(Test-Path $FolderTemplate)) {
        throw "Missing shared folder template: $FolderTemplate"
    }
    if (!(Test-Path $FolderRoot)) {
        New-Item -ItemType Directory -Path $FolderRoot -Force | Out-Null
    }

    # Cache existing icon filenames once for O(1) lookups during generation
    $existingIconPaths = [IO.Directory]::GetFiles($IconDir)
    $iconSet = New-Object "System.Collections.Generic.HashSet[string]" ([StringComparer]::OrdinalIgnoreCase)
    foreach ($p in $existingIconPaths) {
        [void]$iconSet.Add([IO.Path]::GetFileName($p))
    }

    # Map existing FolderID -> directory name before removing old directories so renames preserve Rainmeter.ini positions
    $existingDirById = @{}
    $existingDirSet = New-Object "System.Collections.Generic.HashSet[string]" ([StringComparer]::OrdinalIgnoreCase)
    $existingDirs = @(Get-ChildItem -LiteralPath $FolderRoot -Directory -ErrorAction SilentlyContinue)
    foreach ($dir in $existingDirs) {
        $iniFile = Join-Path $dir.FullName "Folder.ini"
        if (Test-Path $iniFile) {
            [void]$existingDirSet.Add($dir.Name)
            try {
                $rawIni = Read-IniText $iniFile
                if ($rawIni -match '(?m)^FolderID=([^\r\n]+)') {
                    $oldFid = $matches[1].Trim()
                    if (![string]::IsNullOrEmpty($oldFid)) {
                        $existingDirById[$oldFid] = $dir.Name
                    }
                }
            } catch {}
        }
    }

    $animMode = if ($Data.PSObject.Properties['animation'] -and $Data.animation) { [string]$Data.animation } else { "ExpandCollapse" }
    $folderStyleMode = if ($Data.PSObject.Properties['folderStyle'] -and $Data.folderStyle) { [string]$Data.folderStyle } else { "Squircle" }
    if ($folderStyleMode -notin @("Squircle", "StackedDeck")) { $folderStyleMode = "Squircle" }
    $showStackDeck = if ($folderStyleMode -eq "StackedDeck") { 1 } else { 0 }
    $hoverStyleMode = if ($Data.PSObject.Properties['hoverStyle'] -and $Data.hoverStyle) { [string]$Data.hoverStyle } else { "Default" }
    if ($hoverStyleMode -notin @("Default", "TintedSheen", "RadialSpotlight", "IconLift", "CornerBrackets")) { $hoverStyleMode = "Default" }
    $selectionStyleMode = if ($Data.PSObject.Properties['selectionStyle'] -and $Data.selectionStyle) { [string]$Data.selectionStyle } else { "Default" }
    if ($selectionStyleMode -notin @("Default", "ElevatedTile", "FocusedFrame", "FocusDim", "DoubleNeon", "FinderPill")) { $selectionStyleMode = "Default" }
    $validNames = [string[]](Get-FolderDirectoryNames $folders)

    $fOp = if ($Data.PSObject.Properties['folderOpacity'] -and $null -ne $Data.folderOpacity) { [int]$Data.folderOpacity } else { 100 }
    $popOp = if ($Data.PSObject.Properties['popupOpacity'] -and $null -ne $Data.popupOpacity) { [int]$Data.popupOpacity } else { 100 }
    $pOp = if ($Data.PSObject.Properties['previewOpacity'] -and $null -ne $Data.previewOpacity) { [int]$Data.previewOpacity } else { 92 }
    $folderAlphaScale = [Math]::Round($fOp / 100.0, 2).ToString([System.Globalization.CultureInfo]::InvariantCulture)
    $popupAlphaScale = [Math]::Round($popOp / 100.0, 2).ToString([System.Globalization.CultureInfo]::InvariantCulture)
    $previewAlpha = [int][Math]::Round(255 * ($pOp / 100.0))

    $fSize = if ($Data.PSObject.Properties['folderSize'] -and $null -ne $Data.folderSize) { [int]$Data.folderSize } else { 100 }
    $fSize = [Math]::Max(60, [Math]::Min(150, $fSize))
    $popSize = if ($Data.PSObject.Properties['popupSize'] -and $null -ne $Data.popupSize) { [int]$Data.popupSize } else { 100 }
    $popSize = [Math]::Max(60, [Math]::Min(150, $popSize))
    $folderSizeNum = [Math]::Round($fSize / 100.0, 2)
    $popupSizeNum = [Math]::Round($popSize / 100.0, 2)
    $folderSizeScale = $folderSizeNum.ToString([System.Globalization.CultureInfo]::InvariantCulture)
    $popupSizeScale = $popupSizeNum.ToString([System.Globalization.CultureInfo]::InvariantCulture)

    $appCols = if ($Data.PSObject.Properties['gridColumns'] -and $null -ne $Data.gridColumns) { [int]$Data.gridColumns } else { 4 }
    if ($appCols -notin @(3, 4, 5)) { $appCols = 4 }

    $gridLayoutMode = if ($Data.PSObject.Properties['gridLayoutMode'] -and $Data.gridLayoutMode) { [string]$Data.gridLayoutMode } else { "Paginated" }
    if ($gridLayoutMode -notin @("Paginated", "Free")) { $gridLayoutMode = "Paginated" }
    $gridPagination = if ($gridLayoutMode -eq "Free") { 0 } else { 1 }

    $density = if ($Data.PSObject.Properties['gridDensity'] -and $Data.gridDensity) { [string]$Data.gridDensity } else { "Standard" }
    $isCompact = ($density -eq "Compact")
    if ($isCompact) {
        $baseCellW = 84; $baseCellH = 82; $basePadX = 12; $basePadY = 42
        $baseIconSize = 34; $baseLabelOffset = 38; $baseLabelH = 36; $baseBottomPad = 12
    } else {
        $baseCellW = 104; $baseCellH = 98; $basePadX = 16; $basePadY = 48
        $baseIconSize = 40; $baseLabelOffset = 45; $baseLabelH = 44; $baseBottomPad = 16
    }
    $cellW         = [int][Math]::Round($baseCellW * $popupSizeNum)
    $cellH         = [int][Math]::Round($baseCellH * $popupSizeNum)
    $padX          = [int][Math]::Round($basePadX * $popupSizeNum)
    $padY          = [int][Math]::Round($basePadY * $popupSizeNum)
    $iconSize      = [Math]::Max(18, [int][Math]::Round($baseIconSize * $popupSizeNum))
    $labelOffset   = [int][Math]::Round($baseLabelOffset * $popupSizeNum)
    $labelH        = [Math]::Max(20, [int][Math]::Round($baseLabelH * $popupSizeNum))
    $bottomPad     = [int][Math]::Round($baseBottomPad * $popupSizeNum)
    $appFontSize   = [Math]::Max(7, [int][Math]::Round(9 * $popupSizeNum))
    $emptyFontSize = [Math]::Max(8, [int][Math]::Round(10 * $popupSizeNum))
    $boxPadX       = [Math]::Max(2, [int][Math]::Round(3 * $popupSizeNum))
    $boxPadTop     = [Math]::Max(3, [int][Math]::Round(6 * $popupSizeNum))
    $labelPadW     = [Math]::Max(6, [int][Math]::Round(10 * $popupSizeNum))

    # Only delete directories for folders that were removed from Data.json
    $removedFolders = New-Object System.Collections.Generic.List[string]
    foreach ($dir in $existingDirs) {
        if ($dir.Name -notin $validNames) {
            [void]$removedFolders.Add($dir.Name)
            Remove-Item -LiteralPath $dir.FullName -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    $changedFolders = New-Object System.Collections.Generic.List[string]
    $createdFolders = New-Object System.Collections.Generic.List[string]
    $createdPositions = @{}
    $primaryOrigin = $null
    $invCulture = [System.Globalization.CultureInfo]::InvariantCulture
    $targetCheckShell = $null
    try {
    for ($i = 0; $i -lt $folders.Count; $i++) {
        $folder = $folders[$i]
        $folderId = [string]$folder.id
        $folderName = $validNames[$i]
        $isNewlyCreated = !$existingDirSet.Contains($folderName)
        $folderDir = Join-Path $FolderRoot $folderName
        if (!(Test-Path $folderDir)) {
            New-Item -ItemType Directory -Path $folderDir -Force | Out-Null
        }

        if ($isNewlyCreated) {
            [void]$createdFolders.Add($folderName)
            $spawnPos = $null
            if ($existingDirById.ContainsKey($folderId)) {
                $oldDirName = [string]$existingDirById[$folderId]
                if (![string]::IsNullOrEmpty($oldDirName)) {
                    $rootCfgName = Get-RootConfigName
                    $spawnPos = Get-RainmeterSkinPosition "$rootCfgName\Folders\$oldDirName"
                }
            }
            if ($null -eq $spawnPos -and $folder.PSObject.Properties['pendingX'] -and $folder.PSObject.Properties['pendingY'] -and $null -ne $folder.pendingX -and $null -ne $folder.pendingY) {
                $spawnPos = @{ X = $folder.pendingX; Y = $folder.pendingY }
            }
            if ($null -eq $spawnPos) {
                if ($null -eq $primaryOrigin) { $primaryOrigin = Get-PrimaryWorkOrigin }
                $spawnPos = Get-DefaultFolderGridPosition $i $folderSizeNum $primaryOrigin
            }
            $createdPositions[$folderName] = $spawnPos
        }

        $folderLines = New-Object System.Collections.Generic.List[string]
        $folderLines.Add("[Rainmeter]")
        $folderLines.Add("Update=16")
        $folderLines.Add("DefaultUpdateDivider=-1")
        $folderLines.Add("AccurateText=1")
        $folderLines.Add("DynamicWindowSize=1")
        $folderLines.Add("Draggable=1")
        $folderLines.Add("KeepPosition=1")
        $folderLines.Add("KeepOnScreen=0")
        $folderLines.Add("SolidColor=0,0,0,1")
        $folderLines.Add("")
        $folderLines.Add("[Metadata]")
        $folderLines.Add("Name=$(Escape-Ini ([string]$folder.name)) Folder")
        $folderLines.Add("Author=Custom")
        $folderLines.Add("Version=3.0")
        $folderLines.Add("")
        $folderLines.Add("[Variables]")
        $folderLines.Add("FolderID=$folderId")
        $folderLines.Add("FolderName=$(Escape-Ini ([string]$folder.name))")
        $folderLines.Add("AnimStyle=$animMode")
        $folderLines.Add("FolderStyle=$folderStyleMode")
        $folderLines.Add("ShowStackDeck=$showStackDeck")
        $folderLines.Add("HoverStyle=$hoverStyleMode")
        $folderLines.Add("SelectionStyle=$selectionStyleMode")
        $folderLines.Add("FolderAlphaScale=$folderAlphaScale")
        $folderLines.Add("PopupAlphaScale=$popupAlphaScale")
        $folderLines.Add("PreviewAlpha=$previewAlpha")
        $folderLines.Add("FolderSizeScale=$folderSizeScale")
        $folderLines.Add("PopupSizeScale=$popupSizeScale")

        $folderAccent = if ($folder.PSObject.Properties['accentColor']) { [string]$folder.accentColor } else { "" }
        $tintPalette = Get-FolderTintPalette $folderAccent
        foreach ($tKey in $tintPalette.Keys) {
            $folderLines.Add("$tKey=$($tintPalette[$tKey])")
        }

        $apps = @($folder.shortcuts)
        $totalRows = [Math]::Max(1, [Math]::Ceiling([Math]::Max(1, $apps.Count) / $appCols))
        if ($gridPagination -eq 1) {
            $appMaxRows = $appCols
            $rows = [Math]::Min($appMaxRows, $totalRows)
        } else {
            $appMaxRows = 0
            $rows = $totalRows
        }
        $panelW = (2 * $padX) + ($appCols * $cellW)
        $panelH = $padY + ($rows * $cellH) + $bottomPad

        $appTargetChecks = New-Object object[] $apps.Count
        for ($j = 0; $j -lt $apps.Count; $j++) {
            $sp = [string]$apps[$j].path
            if ($null -eq $targetCheckShell -and ![string]::IsNullOrWhiteSpace($sp) -and $sp.EndsWith(".lnk", [StringComparison]::OrdinalIgnoreCase)) {
                $targetCheckShell = New-Object -ComObject WScript.Shell
            }
            $appTargetChecks[$j] = Test-ShortcutTarget $sp $targetCheckShell
        }

        $folderLines.Add("AppCount=$($apps.Count)")
        $folderLines.Add("PanelWidth=$panelW")
        $folderLines.Add("PanelHeight=$panelH")
        $folderLines.Add("GridCols=$appCols")
        $folderLines.Add("GridRows=$appMaxRows")
        $folderLines.Add("GridPagination=$gridPagination")
        $folderLines.Add("CellW=$cellW")
        $folderLines.Add("CellH=$cellH")
        $folderLines.Add("PadX=$padX")
        $folderLines.Add("PadY=$padY")
        $folderLines.Add("BottomPad=$bottomPad")
        $folderLines.Add("IsCompact=$(if ($isCompact) { 1 } else { 0 })")
        $folderLines.Add("IconSize=$iconSize")
        $folderLines.Add("LabelOffset=$labelOffset")
        $folderLines.Add("FolderPath=#CURRENTCONFIGDIR#")
        for ($j = 0; $j -lt $apps.Count; $j++) {
            $mFlag = if ($appTargetChecks[$j].IsValid) { 0 } else { 1 }
            $folderLines.Add("AppMissing_${j}=$mFlag")
            $folderLines.Add("AppId_${j}=$([string]$apps[$j].id)")
        }
        $folderLines.Add("")
        $folderLines.Add("@Include=#@#FolderTemplate.inc")
        $folderLines.Add("")

        # Check if this folder has a custom closed overlay icon
        $folderIcon = ""
        if ($folder.PSObject.Properties['icon'] -and !([string]::IsNullOrEmpty($folder.icon))) {
            $folderIcon = [string]$folder.icon
        }

        if (![string]::IsNullOrEmpty($folderIcon) -and $iconSet.Contains($folderIcon)) {
            $folderLines.Add("[FolderCustomIconOverlay]")
            $folderLines.Add("Meter=Image")
            $folderLines.Add("ImageName=#ROOTCONFIGPATH#Icons\$folderIcon")
            $folderLines.Add("X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(24 * #FolderSizeScale#) + Floor((Round(48 * #FolderSizeScale#) - Round(32 * #FolderSizeScale#)) / 2)) + #IconOffsetX#)")
            $folderLines.Add("Y=((Max(14, Round(18 * #FolderSizeScale#)) + Floor((Round(48 * #FolderSizeScale#) - Round(32 * #FolderSizeScale#)) / 2)) + #IconOffsetY#)")
            $folderLines.Add("W=(Round(32 * #FolderSizeScale#))")
            $folderLines.Add("H=(Round(32 * #FolderSizeScale#))")
            $folderLines.Add("ImageAlpha=#PreviewAlpha#")
            $folderLines.Add("PreserveAspectRatio=1")
            $folderLines.Add("DynamicVariables=1")
            $folderLines.Add("MouseActionCursorName=HAND")
            $folderLines.Add('LeftMouseUpAction=[!CommandMeasure MeasureToggle "TogglePanel()"]')
            $folderLines.Add("")
        } else {
            $previewCount = [Math]::Min(4, $apps.Count)
            for ($p = 0; $p -lt $previewCount; $p++) {
                $pApp = $apps[$p]
                $pCol = $p % 2
                $pRow = [Math]::Floor($p / 2)
                $pOffX = 6 + ($pCol * 20)
                $pOffY = 6 + ($pRow * 20)
                $pIcon = [string]$pApp.icon
                if (!$pIcon -or !$iconSet.Contains($pIcon)) { $pIcon = "app_default.png" }

                $folderLines.Add("[FolderPreview_${p}]")
                $folderLines.Add("Meter=Image")
                $folderLines.Add("ImageName=#ROOTCONFIGPATH#Icons\$pIcon")
                $folderLines.Add("X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(24 * #FolderSizeScale#) + Round($pOffX * #FolderSizeScale#)) + #IconOffsetX#)")
                $folderLines.Add("Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round($pOffY * #FolderSizeScale#)) + #IconOffsetY#)")
                $folderLines.Add("W=(Round(16 * #FolderSizeScale#))")
                $folderLines.Add("H=(Round(16 * #FolderSizeScale#))")
                $folderLines.Add("ImageAlpha=#PreviewAlpha#")
                $folderLines.Add("PreserveAspectRatio=1")
                $folderLines.Add("DynamicVariables=1")
                $folderLines.Add("MouseActionCursorName=HAND")
                $folderLines.Add('LeftMouseUpAction=[!CommandMeasure MeasureToggle "TogglePanel()"]')
                $folderLines.Add("")
            }
        }

        if ($apps.Count -eq 0) {
            $emptyX = [int][Math]::Round(16 * $popupSizeNum)
            $emptyY = [int][Math]::Round(50 * $popupSizeNum)
            $emptyH = [Math]::Max(18, [int][Math]::Round(24 * $popupSizeNum))
            $folderLines.Add("[PanelEmpty]")
            $folderLines.Add("Meter=String")
            $folderLines.Add("Group=PanelContent")
            $folderLines.Add("X=(#PanelX# + $emptyX)")
            $folderLines.Add("Y=(#PanelY# + $emptyY)")
            $folderLines.Add("W=$($panelW - (2 * $emptyX))")
            $folderLines.Add("H=$emptyH")
            $folderLines.Add("Text=No shortcuts yet.")
            $folderLines.Add("FontFace=Segoe UI")
            $folderLines.Add("FontSize=$emptyFontSize")
            $folderLines.Add("FontColor=175,185,205,#AnimAlpha#")
            $folderLines.Add("AntiAlias=1")
            $folderLines.Add("DynamicVariables=1")
            $folderLines.Add("Hidden=1")
            $folderLines.Add("TransformationMatrix=#PanelMatrix#")
            $folderLines.Add("")
        }

        for ($j = 0; $j -lt $apps.Count; $j++) {
            $app = $apps[$j]
            $col = $j % $appCols
            $row = [Math]::Floor($j / $appCols)

            $relIconX = $padX + ($col * $cellW) + [Math]::Floor($cellW / 2) - [Math]::Floor($iconSize / 2)
            $relCenterX = $padX + ($col * $cellW) + [Math]::Floor($cellW / 2)
            $relIconY = $padY + ($row * $cellH)
            $relLabelY = $relIconY + $labelOffset

            # Full-tile hitbox dimensions (read directly by FolderPopup.lua via GetH())
            $relBoxX = $padX + ($col * $cellW) + $boxPadX
            $relBoxY = $relIconY - $boxPadTop
            $boxW = $cellW - (2 * $boxPadX)
            if ($isCompact) {
                $boxH = [int][Math]::Round(72 * $popupSizeNum)
            } else {
                $nameLen = ([string]$app.name).Length
                if ($nameLen -le 13) { $boxH = [int][Math]::Round(74 * $popupSizeNum) }
                elseif ($nameLen -le 26) { $boxH = [int][Math]::Round(88 * $popupSizeNum) }
                else { $boxH = [int][Math]::Round(96 * $popupSizeNum) }
            }

            $appName = Escape-Ini ([string]$app.name)
            $iconName = [string]$app.icon
            if (!$iconName -or !$iconSet.Contains($iconName)) { $iconName = "app_default.png" }
            $path = Escape-Ini ([string]$app.path)
            $tChk = $appTargetChecks[$j]
            $isAppMissing = !$tChk.IsValid

            $folderLines.Add("[AppIcon_${j}]")
            $folderLines.Add("Meter=Image")
            $folderLines.Add("Group=PanelContent")
            $folderLines.Add("ImageName=#ROOTCONFIGPATH#Icons\$iconName")
            $folderLines.Add("X=(#PanelX# + $relIconX)")
            $folderLines.Add("Y=(#PanelY# + $relIconY)")
            $folderLines.Add("W=$iconSize")
            $folderLines.Add("H=$iconSize")
            if ($isAppMissing) {
                $folderLines.Add("ImageAlpha=(Round(110 * #AnimAlpha# / 255))")
            } else {
                $folderLines.Add("ImageAlpha=#AnimAlpha#")
            }
            $folderLines.Add("PreserveAspectRatio=1")
            $folderLines.Add("DynamicVariables=1")
            $folderLines.Add("Hidden=1")
            $folderLines.Add("TransformationMatrix=#PanelMatrix#")
            $folderLines.Add("")

            if ($isAppMissing) {
                $badgeSize = [Math]::Max(13, [int][Math]::Round(15 * $popupSizeNum))
                $relBadgeX = $relIconX + $iconSize - [int][Math]::Round($badgeSize * 0.65)
                $relBadgeY = $relIconY - [int][Math]::Round($badgeSize * 0.25)
                $bR     = ([Math]::Round($badgeSize / 2.0, 2)).ToString($invCulture)
                $barTop = ([Math]::Round($badgeSize * 0.24, 2)).ToString($invCulture)
                $barBot = ([Math]::Round($badgeSize * 0.56, 2)).ToString($invCulture)
                $barW   = ([Math]::Round([Math]::Max(1.5, $badgeSize * 0.125), 2)).ToString($invCulture)
                $dotY   = ([Math]::Round($badgeSize * 0.76, 2)).ToString($invCulture)
                $dotR   = ([Math]::Round([Math]::Max(0.95, $badgeSize * 0.072), 2)).ToString($invCulture)

                $folderLines.Add("[AppMissingBadge_${j}]")
                $folderLines.Add("Meter=Shape")
                $folderLines.Add("Group=PanelContent")
                $folderLines.Add("X=(#PanelX# + $relBadgeX)")
                $folderLines.Add("Y=(#PanelY# + $relBadgeY)")
                $folderLines.Add("Shape=Ellipse $bR,$bR,$bR,$bR | Fill Color 220,38,38,#AnimAlpha# | StrokeWidth 1.2 | Stroke Color 20,22,30,(Round(230 * #AnimAlpha# / 255))")
                $folderLines.Add("Shape2=Line $bR,$barTop,$bR,$barBot | StrokeWidth $barW | StrokeStartCap Round | StrokeEndCap Round | Stroke Color 255,255,255,#AnimAlpha#")
                $folderLines.Add("Shape3=Ellipse $bR,$dotY,$dotR,$dotR | Fill Color 255,255,255,#AnimAlpha# | StrokeWidth 0")
                $folderLines.Add("DynamicVariables=1")
                $folderLines.Add("Hidden=1")
                $folderLines.Add("TransformationMatrix=#PanelMatrix#")
                $folderLines.Add("")
            }

            $folderLines.Add("[AppLabel_${j}]")
            $folderLines.Add("Meter=String")
            $folderLines.Add("Group=PanelContent")
            $folderLines.Add("X=(#PanelX# + $relCenterX)")
            $folderLines.Add("Y=(#PanelY# + $relLabelY)")
            $folderLines.Add("W=$($cellW - $labelPadW)")
            $folderLines.Add("H=$labelH")
            $folderLines.Add("Text=$appName")
            $folderLines.Add("FontFace=Segoe UI")
            $folderLines.Add("FontSize=$appFontSize")
            $folderLines.Add("FontWeight=400")
            if ($isAppMissing) {
                $folderLines.Add("FontColor=255,152,152,#AnimAlpha#")
            } else {
                $folderLines.Add("FontColor=255,255,255,#AnimAlpha#")
            }
            $folderLines.Add("StringAlign=Center")
            $folderLines.Add("StringEffect=Border")
            $folderLines.Add("FontEffectColor=0,0,0,(Round(220 * #AnimAlpha# / 255))")
            $folderLines.Add("ClipString=2")
            $folderLines.Add("AntiAlias=1")
            $folderLines.Add("DynamicVariables=1")
            $folderLines.Add("Hidden=1")
            $folderLines.Add("TransformationMatrix=#PanelMatrix#")
            $folderLines.Add("")

            # Full-tile invisible hitbox in its own group (shown only when idle to skip animation updates)
            $folderLines.Add("[AppHitbox_${j}]")
            $folderLines.Add("Meter=Image")
            $folderLines.Add("Group=PanelHitboxes")
            $folderLines.Add("SolidColor=0,0,0,1")
            $folderLines.Add("X=(#PanelX# + $relBoxX)")
            $folderLines.Add("Y=(#PanelY# + $relBoxY)")
            $folderLines.Add("W=$boxW")
            $folderLines.Add("H=$boxH")
            $folderLines.Add("DynamicVariables=1")
            $folderLines.Add("Hidden=1")
            $folderLines.Add("MouseActionCursorName=HAND")
            if ($isAppMissing) {
                $missTip = Escape-Ini ("Target not found: " + $tChk.MissingPath + " (Double-click to relocate or remove)")
                $folderLines.Add("ToolTipTitle=Broken Shortcut")
                $folderLines.Add("ToolTipIcon=Warning")
                $folderLines.Add("ToolTipText=$missTip")
            }
            $folderLines.Add('MouseOverAction=[!CommandMeasure MeasureToggle "HoverApp(' + $j + ')"]')
            $folderLines.Add('MouseLeaveAction=[!CommandMeasure MeasureToggle "UnhoverApp(' + $j + ')"]')
            $folderLines.Add('LeftMouseUpAction=[!CommandMeasure MeasureToggle "SelectApp(' + $j + ')"]')
            if ($isAppMissing) {
                $folderLines.Add('LeftMouseDoubleClickAction=[!CommandMeasure MeasureToggle "LaunchMissingApp(' + $j + ')"]')
            } else {
                $folderLines.Add('LeftMouseDoubleClickAction=["' + $path + '"][!CommandMeasure MeasureToggle "OnAppLaunched(' + $j + ')"]')
            }
            if ($gridPagination -eq 1) {
                $folderLines.Add('MouseScrollUpAction=[!CommandMeasure MeasureToggle "PrevPage()"]')
                $folderLines.Add('MouseScrollDownAction=[!CommandMeasure MeasureToggle "NextPage()"]')
            }
            $folderLines.Add("")
        }

        $iniTarget = Join-Path $folderDir "Folder.ini"
        $newContent = ($folderLines -join "`r`n") + "`r`n"
        $needsWrite = $true
        if ((Test-Path $iniTarget) -and (Test-IsUtf16LeBom $iniTarget)) {
            $oldContent = Read-IniText $iniTarget
            if ($oldContent -eq $newContent) {
                $needsWrite = $false
            }
        }
        if ($needsWrite) {
            Write-IniText $iniTarget $newContent
            [void]$changedFolders.Add($folderName)
        }
    }
    } finally {
        if ($null -ne $targetCheckShell) {
            [void][Runtime.InteropServices.Marshal]::ReleaseComObject($targetCheckShell)
        }
    }

    Remove-OrphanedIcons $Data $existingIconPaths

    return [pscustomobject]@{
        Changed          = $changedFolders.ToArray()
        Created          = $createdFolders.ToArray()
        CreatedPositions = $createdPositions
        Removed          = $removedFolders.ToArray()
        All              = [string[]]$validNames
    }
}

function Refresh-Skin {
    param(
        $Data = $null,
        [string[]]$TargetFolders,
        [string[]]$RemovedFolders = @(),
        [string[]]$CreatedFolders = @(),
        [hashtable]$CreatedPositions = @{}
    )
    if (!(Test-Path $RainmeterExe)) { return }
    if ($null -eq $Data) { $Data = Load-Data }

    $skinName = Get-RootConfigName

    $createdSet = New-Object "System.Collections.Generic.HashSet[string]" ([StringComparer]::OrdinalIgnoreCase)
    $createdList = New-Object System.Collections.Generic.List[string]
    if ($null -ne $CreatedFolders) {
        foreach ($cf in $CreatedFolders) {
            if (![string]::IsNullOrEmpty($cf) -and $createdSet.Add($cf)) { [void]$createdList.Add($cf) }
        }
    }
    $created = $createdList.ToArray()

    $targetList = New-Object System.Collections.Generic.List[string]
    if ($PSBoundParameters.ContainsKey('TargetFolders')) {
        if ($null -ne $TargetFolders) {
            foreach ($tf in $TargetFolders) {
                if (![string]::IsNullOrEmpty($tf) -and !$targetList.Contains($tf)) { [void]$targetList.Add($tf) }
            }
        }
    } else {
        $allNames = Get-FolderDirectoryNames $Data.folders
        if ($null -ne $allNames) {
            foreach ($tf in $allNames) {
                if (![string]::IsNullOrEmpty($tf) -and !$targetList.Contains($tf)) { [void]$targetList.Add($tf) }
            }
        }
    }
    foreach ($cf in $created) {
        if (!$targetList.Contains($cf)) { [void]$targetList.Add($cf) }
    }
    $targets = $targetList.ToArray()

    $removedList = New-Object System.Collections.Generic.List[string]
    if ($null -ne $RemovedFolders) {
        foreach ($rf in $RemovedFolders) {
            if (![string]::IsNullOrEmpty($rf)) { [void]$removedList.Add($rf) }
        }
    }
    $removed = $removedList.ToArray()

    # Keep FolderState.txt in sync so Sync-FolderSkins tracks newly created/removed folders
    try {
        $stateFile = Join-Path $Resource "FolderState.txt"
        $allCurrent = [string[]](Get-FolderDirectoryNames $Data.folders)
        [IO.File]::WriteAllLines($stateFile, $allCurrent, $Utf8NoBom)
    } catch {}

    # 1. Batch deactivate removed skins and instantly close any open popups on existing target skins
    $preBangs = New-Object System.Collections.Generic.List[string]
    foreach ($rem in $removed) {
        $preBangs.Add("[!DeactivateConfig `"$skinName\Folders\$rem`"]")
    }
    foreach ($folderName in $targets) {
        if (!$createdSet.Contains($folderName)) {
            $cfg = "$skinName\Folders\$folderName"
            $preBangs.Add("[!CommandMeasure MeasureToggle `"ClosePanelInstant()`" `"$cfg`"]")
        }
    }
    if ($preBangs.Count -gt 0) {
        Invoke-RainmeterBangs $preBangs.ToArray() -Wait
    }

    # 2. Rainmeter caches its skin directory index on startup; trigger !RefreshApp whenever
    #    a brand-new folder directory was created so !ActivateConfig recognizes it immediately.
    $hasNewFolders = ($created.Length -gt 0)
    if ($hasNewFolders) {
        Invoke-RainmeterBangs ([string[]]@("!RefreshApp")) -Wait
        Start-Sleep -Milliseconds 600
    }

    if ($Data.PSObject.Properties['foldersHidden'] -and [bool]$Data.foldersHidden) {
        if ($null -ne $CreatedPositions -and $CreatedPositions.Count -gt 0) {
            $foldersArr = @($Data.folders)
            $dirNames = [string[]](Get-FolderDirectoryNames $foldersArr)
            $savedPending = $false
            for ($i = 0; $i -lt $foldersArr.Count; $i++) {
                $fn = $dirNames[$i]
                if ($CreatedPositions.ContainsKey($fn)) {
                    $pos = $CreatedPositions[$fn]
                    $foldersArr[$i] | Add-Member -NotePropertyName "pendingX" -NotePropertyValue $pos.X -Force
                    $foldersArr[$i] | Add-Member -NotePropertyName "pendingY" -NotePropertyValue $pos.Y -Force
                    $savedPending = $true
                }
            }
            if ($savedPending) { Save-Data $Data }
        }
        return
    }
    if ($targets.Length -eq 0) { return }
    if (!$hasNewFolders) {
        Start-Sleep -Milliseconds 60
    }

    # 3. Activate and position/refresh target skins from updated Folder.ini
    $activateBangs = New-Object System.Collections.Generic.List[string]
    $postBangs = New-Object System.Collections.Generic.List[string]
    $createdActivateBangs = New-Object System.Collections.Generic.List[string]
    $createdPostBangs = New-Object System.Collections.Generic.List[string]
    foreach ($folderName in $targets) {
        $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
        if (Test-Path $iniPath) {
            $cfg = "$skinName\Folders\$folderName"
            $activateBangs.Add("[!ActivateConfig `"$cfg`" `"Folder.ini`"]")
            if ($createdSet.Contains($folderName)) {
                $createdActivateBangs.Add("[!ActivateConfig `"$cfg`" `"Folder.ini`"]")
                if ($null -ne $CreatedPositions -and $CreatedPositions.ContainsKey($folderName)) {
                    $pos = $CreatedPositions[$folderName]
                    $moveBang = "[!KeepOnScreen 0 `"$cfg`"][!Move $($pos.X) $($pos.Y) `"$cfg`"][!Draggable 1 `"$cfg`"]"
                } else {
                    $moveBang = "[!Draggable 1 `"$cfg`"][!KeepOnScreen 0 `"$cfg`"]"
                }
                $postBangs.Add($moveBang)
                $createdPostBangs.Add($moveBang)
            } else {
                $postBangs.Add("[!Refresh `"$cfg`"][!Draggable 1 `"$cfg`"]")
            }
        }
    }

    if ($activateBangs.Count -gt 0) {
        Invoke-RainmeterBangs $activateBangs.ToArray() -Wait
        Start-Sleep -Milliseconds $(if ($hasNewFolders) { 180 } else { 40 })
        Invoke-RainmeterBangs $postBangs.ToArray() -Wait
    }

    # Safety retry for newly created folders in case Rainmeter took slightly longer to finish !RefreshApp
    if ($hasNewFolders -and $createdActivateBangs.Count -gt 0) {
        Start-Sleep -Milliseconds 350
        Invoke-RainmeterBangs $createdActivateBangs.ToArray() -Wait
        Start-Sleep -Milliseconds 120
        Invoke-RainmeterBangs $createdPostBangs.ToArray()
    }
}

$script:cachedRootConfigName = $null

function Get-RootConfigName {
    if (![string]::IsNullOrWhiteSpace($script:cachedRootConfigName)) {
        return $script:cachedRootConfigName
    }
    $resolved = ""
    if (![string]::IsNullOrWhiteSpace($LauncherConfig)) {
        $resolved = $LauncherConfig.Trim().TrimEnd('\', '/')
    }
    if ([string]::IsNullOrWhiteSpace($resolved)) {
        try {
            $rmIni = Get-RainmeterIniPath
            if (![string]::IsNullOrWhiteSpace($rmIni)) {
                $rmText = Read-IniText $rmIni
                if ($rmText -match '(?m)^SkinPath=([^\r\n]+)') {
                    $skinRoot = $matches[1].Trim().TrimEnd('\', '/')
                    if (![string]::IsNullOrWhiteSpace($skinRoot) -and $Root.StartsWith($skinRoot + "\", [StringComparison]::OrdinalIgnoreCase)) {
                        $rel = $Root.Substring($skinRoot.Length + 1).Trim('\', '/')
                        if (![string]::IsNullOrWhiteSpace($rel)) { $resolved = $rel }
                    }
                }
            }
            if ([string]::IsNullOrWhiteSpace($resolved)) {
                $skinsMarker = "\Skins\"
                $idx = $Root.LastIndexOf($skinsMarker, [StringComparison]::OrdinalIgnoreCase)
                if ($idx -ge 0) {
                    $rel = $Root.Substring($idx + $skinsMarker.Length).Trim('\', '/')
                    if (![string]::IsNullOrWhiteSpace($rel)) { $resolved = $rel }
                }
            }
        } catch {}
    }
    if ([string]::IsNullOrWhiteSpace($resolved)) {
        $resolved = Split-Path -Leaf $Root
    }
    $script:cachedRootConfigName = $resolved
    return $resolved
}

function Get-LauncherToggleBangs([bool]$IsHidden, [string]$ConfigName = "") {
    $launcherIni = Join-Path $Root "Launcher.ini"
    $hiddenInt = if ($IsHidden) { "1" } else { "0" }
    $toggleLabel = if ($IsHidden) { "Show all folders" } else { "Hide all folders" }
    $toggleFill = if ($IsHidden) { "59,130,246,75" } else { "255,255,255,22" }
    $toggleStroke = if ($IsHidden) { "147,197,253,165" } else { "255,255,255,65" }

    if (Test-Path $launcherIni) {
        $raw = [IO.File]::ReadAllText($launcherIni, $Utf8NoBom)
        $updated = $raw
        if ($updated -match '(?m)^FoldersHidden=') {
            $updated = [Regex]::Replace($updated, '(?m)^FoldersHidden=.*$', "FoldersHidden=$hiddenInt")
        }
        if ($updated -match '(?m)^ToggleLabel=') {
            $updated = [Regex]::Replace($updated, '(?m)^ToggleLabel=.*$', "ToggleLabel=$toggleLabel")
        }
        if ($updated -match '(?m)^ToggleFill=') {
            $updated = [Regex]::Replace($updated, '(?m)^ToggleFill=.*$', "ToggleFill=$toggleFill")
        }
        if ($updated -match '(?m)^ToggleStroke=') {
            $updated = [Regex]::Replace($updated, '(?m)^ToggleStroke=.*$', "ToggleStroke=$toggleStroke")
        }
        if ($updated -ne $raw) {
            [IO.File]::WriteAllText($launcherIni, $updated, $Utf8NoBom)
        }
    }

    $cfgName = if (![string]::IsNullOrWhiteSpace($ConfigName)) { $ConfigName } else { Get-RootConfigName }
    return @(
        "[!SetVariable FoldersHidden `"$hiddenInt`" `"$cfgName`"]",
        "[!SetVariable ToggleLabel `"$toggleLabel`" `"$cfgName`"]",
        "[!SetVariable ToggleFill `"$toggleFill`" `"$cfgName`"]",
        "[!SetVariable ToggleStroke `"$toggleStroke`" `"$cfgName`"]",
        "[!UpdateMeter * `"$cfgName`"][!Redraw `"$cfgName`"]"
    )
}

function Sync-LauncherToggleState([bool]$IsHidden) {
    $bangs = Get-LauncherToggleBangs $IsHidden
    Invoke-RainmeterBangs $bangs
}

function Set-FoldersVisibility($Data, [bool]$Hide) {
    if ($Data.PSObject.Properties['foldersHidden']) { $Data.foldersHidden = $Hide }
    else { $Data | Add-Member -NotePropertyName "foldersHidden" -NotePropertyValue $Hide -Force }
    Save-Data $Data

    $rootCfg = Get-RootConfigName
    $folderNames = [string[]](Get-FolderDirectoryNames $Data.folders)

    if ($Hide) {
        $allDirs = New-Object System.Collections.Generic.List[string]
        foreach ($fn in $folderNames) {
            if (![string]::IsNullOrEmpty($fn) -and !$allDirs.Contains($fn)) { [void]$allDirs.Add($fn) }
        }
        if (Test-Path $FolderRoot) {
            foreach ($dir in @(Get-ChildItem -LiteralPath $FolderRoot -Directory -ErrorAction SilentlyContinue)) {
                if (!$allDirs.Contains($dir.Name)) { [void]$allDirs.Add($dir.Name) }
            }
        }

        $closeBangs = New-Object System.Collections.Generic.List[string]
        foreach ($folderName in $allDirs) {
            $cfg = "$rootCfg\Folders\$folderName"
            $closeBangs.Add("[!CommandMeasure MeasureToggle `"ClosePanelInstant()`" `"$cfg`"]")
        }
        if ($closeBangs.Count -gt 0) {
            Invoke-RainmeterBangs $closeBangs.ToArray()
            Start-Sleep -Milliseconds 60
        }

        $hideBangs = New-Object System.Collections.Generic.List[string]
        foreach ($folderName in $allDirs) {
            $hideBangs.Add("[!DeactivateConfig `"$rootCfg\Folders\$folderName`"]")
        }
        foreach ($tb in (Get-LauncherToggleBangs $true $rootCfg)) {
            $hideBangs.Add($tb)
        }
        Invoke-RainmeterBangs $hideBangs.ToArray()
    } else {
        $missingIni = $false
        foreach ($folderName in $folderNames) {
            if (!(Test-Path (Join-Path $FolderRoot "$folderName\Folder.ini"))) {
                $missingIni = $true
                break
            }
        }
        if ($missingIni) {
            [void](Write-Launcher $Data)
        }

        $showBangs = New-Object System.Collections.Generic.List[string]
        $moveBangs = New-Object System.Collections.Generic.List[string]
        $foldersArr = @($Data.folders)
        $fSizeVal = if ($Data.PSObject.Properties['folderSize'] -and $null -ne $Data.folderSize) { [int]$Data.folderSize } else { 100 }
        $fSizeNum = [Math]::Round([Math]::Max(60, [Math]::Min(150, $fSizeVal)) / 100.0, 2)
        $primaryOrigin = $null
        $clearedPending = $false

        for ($i = 0; $i -lt $folderNames.Length; $i++) {
            $folderName = $folderNames[$i]
            $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
            if (Test-Path $iniPath) {
                $cfg = "$rootCfg\Folders\$folderName"
                $showBangs.Add("[!ActivateConfig `"$cfg`" `"Folder.ini`"]")
                $fObj = if ($i -lt $foldersArr.Count) { $foldersArr[$i] } else { $null }
                if ($null -ne $fObj -and $fObj.PSObject.Properties['pendingX'] -and $fObj.PSObject.Properties['pendingY'] -and $null -ne $fObj.pendingX -and $null -ne $fObj.pendingY) {
                    $moveBangs.Add("[!KeepOnScreen 0 `"$cfg`"][!Move $($fObj.pendingX) $($fObj.pendingY) `"$cfg`"][!Draggable 1 `"$cfg`"]")
                    $fObj.PSObject.Properties.Remove('pendingX')
                    $fObj.PSObject.Properties.Remove('pendingY')
                    $clearedPending = $true
                } elseif ($null -eq (Get-RainmeterSkinPosition $cfg)) {
                    if ($null -eq $primaryOrigin) { $primaryOrigin = Get-PrimaryWorkOrigin }
                    $defPos = Get-DefaultFolderGridPosition $i $fSizeNum $primaryOrigin
                    $moveBangs.Add("[!KeepOnScreen 0 `"$cfg`"][!Move $($defPos.X) $($defPos.Y) `"$cfg`"][!Draggable 1 `"$cfg`"]")
                }
            }
        }
        if ($clearedPending) { Save-Data $Data }
        foreach ($tb in (Get-LauncherToggleBangs $false $rootCfg)) {
            $showBangs.Add($tb)
        }
        Invoke-RainmeterBangs $showBangs.ToArray() -Wait
        if ($moveBangs.Count -gt 0) {
            Start-Sleep -Milliseconds 120
            Invoke-RainmeterBangs $moveBangs.ToArray()
        }
    }
}

function Sync-FolderSkins($Data = $null) {
    Write-MonitorMetrics
    if (!(Test-Path $RainmeterExe)) { return }
    if ($null -eq $Data) { $Data = Load-Data }

    $isHidden = ($Data.PSObject.Properties['foldersHidden'] -and [bool]$Data.foldersHidden)
    $stateFile = Join-Path $Resource "FolderState.txt"
    $previous = @()
    if (Test-Path $stateFile) {
        $previous = @(Get-Content -LiteralPath $stateFile -Encoding UTF8 | Where-Object { $_ })
    }
    $skinName = Get-RootConfigName
    $current = [string[]](Get-FolderDirectoryNames $Data.folders)

    $needsIniUpgrade = $false
    foreach ($folderName in $current) {
        $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
        if (!(Test-Path $iniPath) -or !(Test-IsUtf16LeBom $iniPath)) {
            $needsIniUpgrade = $true
            break
        }
    }
    if ($needsIniUpgrade) {
        [void](Write-Launcher $Data)
    }

    $bangs = New-Object System.Collections.Generic.List[string]
    foreach ($folderName in ($previous | Where-Object { $_ -notin $current })) {
        $bangs.Add("[!DeactivateConfig `"$skinName\Folders\$folderName`"]")
    }
    if (!$isHidden) {
        foreach ($folderName in $current) {
            $bangs.Add("[!ActivateConfig `"$skinName\Folders\$folderName`" `"Folder.ini`"]")
        }
    }
    Invoke-RainmeterBangs $bangs.ToArray() -Wait
    if ($needsIniUpgrade -and !$isHidden -and $current.Length -gt 0) {
        Start-Sleep -Milliseconds 80
        $refreshBangs = New-Object System.Collections.Generic.List[string]
        foreach ($folderName in $current) {
            $refreshBangs.Add("[!Refresh `"$skinName\Folders\$folderName`"]")
        }
        Invoke-RainmeterBangs $refreshBangs.ToArray()
    }
    [IO.File]::WriteAllLines($stateFile, $current, $Utf8NoBom)
    Sync-LauncherToggleState $isHidden
}

function Get-Folder($Data) {
    $labels = @($Data.folders | ForEach-Object { [string]$_.name })
    $chosen = Select-Item "Choose folder" $labels
    if ($null -eq $chosen) { return $null }
    return @($Data.folders | Where-Object { $_.name -eq $chosen })[0]
}

if ($Action -eq "Manage") {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $hashBytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Root.ToLowerInvariant()))
        $hashHex = ([BitConverter]::ToString($hashBytes) -replace '-', '').Substring(0, 16)
    } finally {
        $sha.Dispose()
    }
    $mutexName = "Local\IconGroups_Settings_$hashHex"
    $createdNew = $false
    $mutex = New-Object System.Threading.Mutex($false, $mutexName, [ref]$createdNew)
    $hasLock = $false
    try {
        try {
            $hasLock = $mutex.WaitOne(0, $false)
        } catch [System.Threading.AbandonedMutexException] {
            $hasLock = $true
        }
        if (!$hasLock) {
            [void][IconExtractor]::FocusWindowByTitle("Icon Groups - Settings")
            exit 0
        }
        $data = Load-Data
        Show-FolderManager ([ref]$data)
    } finally {
        if ($hasLock) { try { $mutex.ReleaseMutex() } catch {} }
        $mutex.Dispose()
    }
    exit 0
}

$data = Load-Data
switch ($Action) {
    "VerifyShortcut" {
        if ([string]::IsNullOrWhiteSpace($FolderId) -or [string]::IsNullOrWhiteSpace($ShortcutId)) { exit 0 }
        $folder = @($data.folders | Where-Object { [string]$_.id -eq $FolderId })[0]
        if (!$folder) { exit 0 }
        $app = @($folder.shortcuts | Where-Object { [string]$_.id -eq $ShortcutId })[0]
        if (!$app) { exit 0 }

        $chk = Test-ShortcutTarget ([string]$app.path)
        if ($chk.IsValid) {
            if ($LaunchIfValid) {
                try { Start-Process -FilePath ([string]$app.path) } catch {}
                $sync = Write-Launcher $data
                if ($sync.Changed.Length -gt 0) {
                    Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed -CreatedFolders $sync.Created -CreatedPositions $sync.CreatedPositions
                }
            }
            exit 0
        }

        $isDark = if ($data.PSObject.Properties['darkMode'] -and $null -ne $data.darkMode) { [bool]$data.darkMode } else { $true }
        $choice = Show-BrokenShortcutDialog ([string]$app.name) ([string]$app.path) $chk.Reason $isDark
        if ($choice -eq "Relocate") {
            if (Invoke-RelocateShortcut $app) {
                Save-Data $data
            }
        } elseif ($choice -eq "Remove") {
            $folder.shortcuts = @($folder.shortcuts | Where-Object { [string]$_.id -ne $ShortcutId })
            Save-Data $data
        }

        # Always sync Folder.ini so newly broken shortcuts immediately show the red missing badge on desktop
        $sync = Write-Launcher $data
        if ($sync.Changed.Length -gt 0 -or $sync.Created.Length -gt 0 -or $sync.Removed.Length -gt 0) {
            Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed -CreatedFolders $sync.Created -CreatedPositions $sync.CreatedPositions
        }
        exit 0
    }
    "LoadFolders" { Sync-FolderSkins $data; exit 0 }
    "ToggleFolders" {
        $curHidden = ($data.PSObject.Properties['foldersHidden'] -and [bool]$data.foldersHidden)
        Set-FoldersVisibility $data (!$curHidden)
        exit 0
    }
    "HideFolders" { Set-FoldersVisibility $data $true; exit 0 }
    "ShowFolders" { Set-FoldersVisibility $data $false; exit 0 }
    "AddFolder" {
        $name = Show-TextPrompt "Create folder" "Enter a folder name:"
        if ($name) {
            if (Test-FolderNameExists $data.folders $name) {
                [Windows.Forms.MessageBox]::Show("A folder with that name already exists.") | Out-Null
                exit 0
            } else {
                $id = "f_" + [Guid]::NewGuid().ToString("N").Substring(0,8)
                $data.folders = @($data.folders) + @([pscustomobject]@{ id = $id; name = $name; shortcuts = @(); icon = ""; accentColor = "" })
            }
        } else {
            exit 0
        }
    }
    "RenameFolder" {
        $folder = Get-Folder $data
        if ($folder) {
            $name = Show-TextPrompt "Rename folder" "New folder name:" ([string]$folder.name)
            if ($name -and $name -cne [string]$folder.name) {
                if (Test-FolderNameExists $data.folders $name ([string]$folder.id)) {
                    [Windows.Forms.MessageBox]::Show("A folder with that name already exists.") | Out-Null
                    exit 0
                }
                $folder.name = $name
            } else {
                exit 0
            }
        } else {
            exit 0
        }
    }
    "DeleteFolder" {
        $folder = Get-Folder $data
        if ($folder -and [Windows.Forms.MessageBox]::Show("Delete '$($folder.name)' and its shortcuts?","Confirm delete","YesNo","Warning") -eq "Yes") {
            $data.folders = @($data.folders | Where-Object { $_.id -ne $folder.id })
        }
    }
    "AddShortcut" {
        if (@($data.folders).Count -eq 0) {
            [Windows.Forms.MessageBox]::Show("Create a folder first.") | Out-Null
        } else {
            $folder = Get-Folder $data
            if ($folder) {
                $dialog = New-Object Windows.Forms.OpenFileDialog
                try {
                    $dialog.Title = "Choose an application, shortcut, or file"
                    $dialog.Filter = "All files (*.*)|*.*"
                    $dialog.CheckFileExists = $true
                    $dialog.Multiselect = $false
                    if ($dialog.ShowDialog() -eq "OK") {
                        $path = $dialog.FileName
                        $defaultName = [IO.Path]::GetFileNameWithoutExtension($path)
                        $name = Show-TextPrompt "Shortcut name" "Display name:" $defaultName
                        if (!$name) { $name = $defaultName }
                        $iconFile = "app_" + [Guid]::NewGuid().ToString("N") + ".png"
                        Extract-Icon $path (Join-Path $IconDir $iconFile)
                        $entry = [pscustomobject]@{ id = [Guid]::NewGuid().ToString("N"); name = $name; path = $path; icon = $iconFile }
                        $folder.shortcuts = @($folder.shortcuts) + @($entry)
                        if ([Windows.Forms.MessageBox]::Show("Use a custom PNG/ICO icon instead?","Custom icon","YesNo","Question") -eq "Yes") {
                            $iconDialog = New-Object Windows.Forms.OpenFileDialog
                            try {
                                $iconDialog.Title = "Choose a custom icon"
                                $iconDialog.Filter = "Icon files (*.png;*.ico;*.jpg;*.bmp)|*.png;*.ico;*.jpg;*.bmp|All files (*.*)|*.*"
                                if ($iconDialog.ShowDialog() -eq "OK") {
                                    $customName = "custom_" + [Guid]::NewGuid().ToString("N") + ".png"
                                    Save-IconAsPng $iconDialog.FileName (Join-Path $IconDir $customName)
                                    $entry.icon = $customName
                                }
                            } finally {
                                $iconDialog.Dispose()
                            }
                        }
                    }
                } finally {
                    $dialog.Dispose()
                }
            }
        }
    }
    "RemoveShortcut" {
        $folder = Get-Folder $data
        if ($folder) {
            $apps = @($folder.shortcuts)
            $labels = @($apps | ForEach-Object { [string]$_.name })
            $chosen = Select-Item "Remove shortcut from $($folder.name)" $labels
            if ($chosen) { $folder.shortcuts = @($apps | Where-Object { $_.name -ne $chosen }) }
        }
    }
    "SetCustomIcon" {
        $folder = Get-Folder $data
        if ($folder) {
            $apps = @($folder.shortcuts)
            $labels = @($apps | ForEach-Object { [string]$_.name })
            $chosen = Select-Item "Choose shortcut" $labels
            if ($chosen) {
                $app = @($apps | Where-Object { $_.name -eq $chosen })[0]
                $dialog = New-Object Windows.Forms.OpenFileDialog
                try {
                    $dialog.Title = "Choose a custom icon"
                    $dialog.Filter = "Image/icon files (*.png;*.ico;*.jpg;*.bmp)|*.png;*.ico;*.jpg;*.bmp|All files (*.*)|*.*"
                    if ($dialog.ShowDialog() -eq "OK") {
                        $customName = "custom_" + [Guid]::NewGuid().ToString("N") + ".png"
                        Save-IconAsPng $dialog.FileName (Join-Path $IconDir $customName)
                        $app.icon = $customName
                    }
                } finally {
                    $dialog.Dispose()
                }
            }
        }
    }
    "SetAnimation" {
        $data.animation = $AnimStyle
        Save-Data $data
        $sync = Write-Launcher $data
        Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed
        exit 0
    }
    "SetFolderStyle" {
        if ($data.PSObject.Properties['folderStyle']) { $data.folderStyle = $FolderStyle }
        else { $data | Add-Member -NotePropertyName "folderStyle" -NotePropertyValue $FolderStyle -Force }
        Save-Data $data
        $sync = Write-Launcher $data
        Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed
        exit 0
    }
    "SetHoverStyle" {
        if ($data.PSObject.Properties['hoverStyle']) { $data.hoverStyle = $HoverStyle }
        else { $data | Add-Member -NotePropertyName "hoverStyle" -NotePropertyValue $HoverStyle -Force }
        Save-Data $data
        $sync = Write-Launcher $data
        Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed
        exit 0
    }
    "SetSelectionStyle" {
        if ($data.PSObject.Properties['selectionStyle']) { $data.selectionStyle = $SelectionStyle }
        else { $data | Add-Member -NotePropertyName "selectionStyle" -NotePropertyValue $SelectionStyle -Force }
        Save-Data $data
        $sync = Write-Launcher $data
        Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed
        exit 0
    }
    "ReorderShortcut" {
        $folder = $null
        if (![string]::IsNullOrWhiteSpace($FolderId)) {
            $folder = @($data.folders | Where-Object { [string]$_.id -eq $FolderId })[0]
            if (!$folder) {
                $folder = @($data.folders | Where-Object { ([string]$_.name).Equals($FolderId, [StringComparison]::OrdinalIgnoreCase) })[0]
            }
        } else {
            $folder = Get-Folder $data
        }
        if ($folder) {
            $list = New-Object System.Collections.Generic.List[object]
            if ($null -ne $folder.shortcuts) {
                foreach ($s in $folder.shortcuts) {
                    if ($null -ne $s) { [void]$list.Add($s) }
                }
            }
            if ($FromIndex -ge 0 -and $ToIndex -ge 0 -and $FromIndex -lt $list.Count -and $ToIndex -lt $list.Count -and $FromIndex -ne $ToIndex) {
                $item = $list[$FromIndex]
                $list.RemoveAt($FromIndex)
                $list.Insert($ToIndex, $item)
                $folder.shortcuts = $list.ToArray()
                Save-Data $data
                $sync = Write-Launcher $data
                Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed -CreatedFolders $sync.Created -CreatedPositions $sync.CreatedPositions
            }
        }
        exit 0
    }
    "SyncMonitors" { Write-MonitorMetrics; Refresh-Skin $data; exit 0 }
    "ResetLayout" {
        Save-Data $data
        $sync = Write-Launcher $data

        $primaryOrigin = Get-PrimaryWorkOrigin
        $fSize = if ($data.PSObject.Properties['folderSize'] -and $null -ne $data.folderSize) { [int]$data.folderSize } else { 100 }
        $fSizeNum = [Math]::Round([Math]::Max(60, [Math]::Min(150, $fSize)) / 100.0, 2)
        $allNames = [string[]](Get-FolderDirectoryNames $data.folders)
        $gridPositions = @{}

        for ($i = 0; $i -lt $allNames.Length; $i++) {
            $gridPositions[$allNames[$i]] = Get-DefaultFolderGridPosition $i $fSizeNum $primaryOrigin
        }

        Refresh-Skin $data -RemovedFolders $sync.Removed -CreatedFolders $sync.Created -CreatedPositions $gridPositions

        if (!($data.PSObject.Properties['foldersHidden'] -and [bool]$data.foldersHidden) -and $allNames.Length -gt 0) {
            $skinName = Get-RootConfigName
            $moveBangs = New-Object System.Collections.Generic.List[string]
            foreach ($fn in $allNames) {
                $pos = $gridPositions[$fn]
                $cfg = "$skinName\Folders\$fn"
                $moveBangs.Add("[!KeepOnScreen 0 `"$cfg`"][!Move $($pos.X) $($pos.Y) `"$cfg`"][!Draggable 1 `"$cfg`"]")
            }
            Start-Sleep -Milliseconds 120
            Invoke-RainmeterBangs $moveBangs.ToArray() -Wait
        }
        exit 0
    }
    "Initialize" {
        $shell = $null
        try {
            foreach ($f in @($data.folders)) {
                foreach ($s in @($f.shortcuts)) {
                    if ($s.icon -like "app_*" -and (Test-Path -LiteralPath $s.path)) {
                        if ($null -eq $shell -and !(Test-Path -LiteralPath $s.path -PathType Container) -and [IO.Path]::GetExtension($s.path).Equals(".lnk", [StringComparison]::OrdinalIgnoreCase)) {
                            $shell = New-Object -ComObject WScript.Shell
                        }
                        Extract-Icon $s.path (Join-Path $IconDir $s.icon) $shell
                    }
                }
            }
        } finally {
            if ($null -ne $shell) {
                [void][Runtime.InteropServices.Marshal]::ReleaseComObject($shell)
            }
        }
    }
}

Save-Data $data
$sync = Write-Launcher $data
if ($Action -eq "Initialize") {
    Refresh-Skin $data -RemovedFolders $sync.Removed -CreatedFolders $sync.Created -CreatedPositions $sync.CreatedPositions
} else {
    Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed -CreatedFolders $sync.Created -CreatedPositions $sync.CreatedPositions
}
