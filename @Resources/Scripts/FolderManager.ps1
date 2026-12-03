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
    [ValidateSet("Squircle","StackedDeck","Circle","Star","Heart","Hexagon","Shield")]
    [string]$FolderStyle = "Squircle",
    [ValidateSet("Default","TintedSheen","RadialSpotlight","IconLift","CornerBrackets")]
    [string]$HoverStyle = "Default",
    [ValidateSet("Default","ElevatedTile","FocusedFrame","FocusDim","DoubleNeon","FinderPill")]
    [string]$SelectionStyle = "Default",
    [string]$LauncherConfig = ""
)

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Load Win32 P/Invoke helpers first (needed to hide console window)
. (Join-Path $PSScriptRoot "NativeHelpers.ps1")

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
$PopupRoot = Join-Path $Root "Popups"
$FolderTemplate = Join-Path $Resource "FolderTemplate.inc"
$PopupTemplate = Join-Path $Resource "PopupTemplate.inc"
$RainmeterExe = Join-Path $env:ProgramFiles "Rainmeter\Rainmeter.exe"
if (!(Test-Path $RainmeterExe)) {
    $RainmeterExe = Join-Path ${env:ProgramFiles(x86)} "Rainmeter\Rainmeter.exe"
}
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$Utf16LeBom = New-Object System.Text.UnicodeEncoding($false, $true)
$MonitorMetricsFile = Join-Path $Resource "MonitorMetrics.lua"

# Load core modules (UiControls.ps1 and SettingsUi.ps1 are lazy-loaded only for interactive actions)
. (Join-Path $PSScriptRoot "IconUtils.ps1")
. (Join-Path $PSScriptRoot "RainmeterSync.ps1")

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
        . (Join-Path $PSScriptRoot "UiControls.ps1")
        . (Join-Path $PSScriptRoot "SettingsUi.ps1")
        $data = Load-Data
        Show-FolderManager ([ref]$data)
    } finally {
        if ($hasLock) { try { $mutex.ReleaseMutex() } catch {} }
        $mutex.Dispose()
    }
    exit 0
}

if ($Action -in @("AddFolder","RenameFolder","DeleteFolder","AddShortcut","RemoveShortcut","SetCustomIcon","ReorderShortcut")) {
    . (Join-Path $PSScriptRoot "UiControls.ps1")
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
                if ($sync.Changed.Length -gt 0 -or $sync.ChangedPopups.Length -gt 0 -or $sync.CreatedPopups.Length -gt 0) {
                    Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed -CreatedFolders $sync.Created -CreatedPositions $sync.CreatedPositions -TargetPopups $sync.ChangedPopups -CreatedPopups $sync.CreatedPopups
                }
            }
            exit 0
        }

        $isDark = if ($data.PSObject.Properties['darkMode'] -and $null -ne $data.darkMode) { [bool]$data.darkMode } else { $true }
        . (Join-Path $PSScriptRoot "UiControls.ps1")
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
        if ($sync.Changed.Length -gt 0 -or $sync.Created.Length -gt 0 -or $sync.Removed.Length -gt 0 -or $sync.ChangedPopups.Length -gt 0 -or $sync.CreatedPopups.Length -gt 0) {
            Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed -CreatedFolders $sync.Created -CreatedPositions $sync.CreatedPositions -TargetPopups $sync.ChangedPopups -CreatedPopups $sync.CreatedPopups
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
        Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed -TargetPopups $sync.ChangedPopups -CreatedPopups $sync.CreatedPopups
        exit 0
    }
    "SetFolderStyle" {
        if ($data.PSObject.Properties['folderStyle']) { $data.folderStyle = $FolderStyle }
        else { $data | Add-Member -NotePropertyName "folderStyle" -NotePropertyValue $FolderStyle -Force }
        Save-Data $data
        $sync = Write-Launcher $data
        Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed -TargetPopups $sync.ChangedPopups -CreatedPopups $sync.CreatedPopups
        exit 0
    }
    "SetHoverStyle" {
        if ($data.PSObject.Properties['hoverStyle']) { $data.hoverStyle = $HoverStyle }
        else { $data | Add-Member -NotePropertyName "hoverStyle" -NotePropertyValue $HoverStyle -Force }
        Save-Data $data
        $sync = Write-Launcher $data
        Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed -TargetPopups $sync.ChangedPopups -CreatedPopups $sync.CreatedPopups
        exit 0
    }
    "SetSelectionStyle" {
        if ($data.PSObject.Properties['selectionStyle']) { $data.selectionStyle = $SelectionStyle }
        else { $data | Add-Member -NotePropertyName "selectionStyle" -NotePropertyValue $SelectionStyle -Force }
        Save-Data $data
        $sync = Write-Launcher $data
        Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed -TargetPopups $sync.ChangedPopups -CreatedPopups $sync.CreatedPopups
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
                Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed -CreatedFolders $sync.Created -CreatedPositions $sync.CreatedPositions -TargetPopups $sync.ChangedPopups -CreatedPopups $sync.CreatedPopups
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

        $isHidden = ($data.PSObject.Properties['foldersHidden'] -and [bool]$data.foldersHidden)
        $skinName = Get-RootConfigName
        if (!$isHidden -and $allNames.Length -gt 0) {
            $hideBangs = New-Object System.Collections.Generic.List[string]
            foreach ($fn in $allNames) {
                $hideBangs.Add("[!Hide `"$skinName\Folders\$fn`"]")
                $hideBangs.Add("[!Hide `"$skinName\Popups\$fn`"]")
            }
            Invoke-RainmeterBangs $hideBangs.ToArray() -Wait
        }

        Refresh-Skin $data -RemovedFolders $sync.Removed -CreatedFolders $sync.Created -CreatedPositions $gridPositions -CreatedPopups $sync.CreatedPopups

        if (!$isHidden -and $allNames.Length -gt 0) {
            $moveBangs = New-Object System.Collections.Generic.List[string]
            foreach ($fn in $allNames) {
                $pos = $gridPositions[$fn]
                $cfg = "$skinName\Folders\$fn"
                $moveBangs.Add("[!KeepOnScreen 0 `"$cfg`"][!Move $($pos.X) $($pos.Y) `"$cfg`"][!Draggable 1 `"$cfg`"][!Show `"$cfg`"]")
            }
            Start-Sleep -Milliseconds 80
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
    Refresh-Skin $data -RemovedFolders $sync.Removed -CreatedFolders $sync.Created -CreatedPositions $sync.CreatedPositions -CreatedPopups $sync.CreatedPopups
} else {
    Refresh-Skin $data -TargetFolders $sync.Changed -RemovedFolders $sync.Removed -CreatedFolders $sync.Created -CreatedPositions $sync.CreatedPositions -TargetPopups $sync.ChangedPopups -CreatedPopups $sync.CreatedPopups
}
