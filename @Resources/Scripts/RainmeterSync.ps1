# RainmeterSync.ps1 - Data.json persistence, UTF-16 INI I/O, tint palettes, MonitorMetrics, Folder.ini generation, and Rainmeter IPC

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
    if (!$data.PSObject.Properties['folderLabelMode'] -or [string]::IsNullOrWhiteSpace($data.folderLabelMode)) {
        $data | Add-Member -NotePropertyName "folderLabelMode" -NotePropertyValue "Always" -Force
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

function Get-FolderShapeMetrics([string]$StyleName) {
    $validStyles = @("Squircle", "StackedDeck", "Circle", "Star", "Heart", "Hexagon", "Shield")
    $s = if ($StyleName -in $validStyles) { $StyleName } else { "Squircle" }
    $previewOffX = "6"; $previewOffY = "6"; $previewStep = "20"; $previewSize = "16"
    $customSize = "32"; $customOffY = "0"
    switch ($s) {
        "Circle"  { $previewOffX = "8.5";  $previewOffY = "8.5";  $previewStep = "17"; $previewSize = "14"; $customSize = "30"; $customOffY = "0" }
        "Hexagon" { $previewOffX = "8.5";  $previewOffY = "8.5";  $previewStep = "17"; $previewSize = "14"; $customSize = "30"; $customOffY = "0" }
        "Star"    { $previewOffX = "12";   $previewOffY = "13.5"; $previewStep = "13"; $previewSize = "11"; $customSize = "22"; $customOffY = "1.5" }
        "Heart"   { $previewOffX = "10.5"; $previewOffY = "7.5";  $previewStep = "15"; $previewSize = "12"; $customSize = "25"; $customOffY = "-2.5" }
        "Shield"  { $previewOffX = "9.5";  $previewOffY = "6.5";  $previewStep = "16"; $previewSize = "13"; $customSize = "27"; $customOffY = "-2.5" }
    }
    return @{
        FolderStyle      = $s
        ShowStackDeck    = if ($s -eq "StackedDeck") { "1" } else { "0" }
        ShowShapeRect    = if ($s -in @("Squircle", "StackedDeck")) { "1" } else { "0" }
        ShowShapeCircle  = if ($s -eq "Circle")  { "1" } else { "0" }
        ShowShapeStar    = if ($s -eq "Star")    { "1" } else { "0" }
        ShowShapeHeart   = if ($s -eq "Heart")   { "1" } else { "0" }
        ShowShapeHexagon = if ($s -eq "Hexagon") { "1" } else { "0" }
        ShowShapeShield  = if ($s -eq "Shield")  { "1" } else { "0" }
        PreviewOffX      = $previewOffX
        PreviewOffY      = $previewOffY
        PreviewStep      = $previewStep
        PreviewSize      = $previewSize
        CustomIconSize   = $customSize
        CustomIconOffY   = $customOffY
    }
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
    $validFolderStyles = @("Squircle", "StackedDeck", "Circle", "Star", "Heart", "Hexagon", "Shield")
    $folderStyleMode = if ($Data.PSObject.Properties['folderStyle'] -and $Data.folderStyle) { [string]$Data.folderStyle } else { "Squircle" }
    if ($folderStyleMode -notin $validFolderStyles) { $folderStyleMode = "Squircle" }

    $folderLabelMode = if ($Data.PSObject.Properties['folderLabelMode'] -and $Data.folderLabelMode) { [string]$Data.folderLabelMode } else { "Always" }
    if ($folderLabelMode -notin @("Always", "Hover", "Hidden")) { $folderLabelMode = "Always" }
    $folderLabelHidden = if ($folderLabelMode -eq "Hidden") { 1 } else { 0 }
    $folderLabelAlpha = if ($folderLabelMode -eq "Always") { 255 } else { 0 }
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
        $baseIconSize = 34; $baseLabelOffset = 40; $baseLabelH = 36; $baseBottomPad = 12
    } else {
        $baseCellW = 104; $baseCellH = 98; $basePadX = 16; $basePadY = 48
        $baseIconSize = 40; $baseLabelOffset = 47; $baseLabelH = 44; $baseBottomPad = 16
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
        $effFolderStyle = $folderStyleMode
        if ($folder.PSObject.Properties['folderStyle'] -and ![string]::IsNullOrWhiteSpace([string]$folder.folderStyle)) {
            $perStyle = [string]$folder.folderStyle
            if ($perStyle -in $validFolderStyles) { $effFolderStyle = $perStyle }
        }
        $sm = Get-FolderShapeMetrics $effFolderStyle
        $folderLines.Add("FolderStyle=$($sm.FolderStyle)")
        $folderLines.Add("ShowStackDeck=$($sm.ShowStackDeck)")
        $folderLines.Add("ShowShapeRect=$($sm.ShowShapeRect)")
        $folderLines.Add("ShowShapeCircle=$($sm.ShowShapeCircle)")
        $folderLines.Add("ShowShapeStar=$($sm.ShowShapeStar)")
        $folderLines.Add("ShowShapeHeart=$($sm.ShowShapeHeart)")
        $folderLines.Add("ShowShapeHexagon=$($sm.ShowShapeHexagon)")
        $folderLines.Add("ShowShapeShield=$($sm.ShowShapeShield)")
        $folderLines.Add("PreviewOffX=$($sm.PreviewOffX)")
        $folderLines.Add("PreviewOffY=$($sm.PreviewOffY)")
        $folderLines.Add("PreviewStep=$($sm.PreviewStep)")
        $folderLines.Add("PreviewSize=$($sm.PreviewSize)")
        $folderLines.Add("CustomIconSize=$($sm.CustomIconSize)")
        $folderLines.Add("CustomIconOffY=$($sm.CustomIconOffY)")
        $folderLines.Add("FolderLabelMode=$folderLabelMode")
        $folderLines.Add("FolderLabelHidden=$folderLabelHidden")
        $folderLines.Add("FolderLabelAlpha=$folderLabelAlpha")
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
            $folderLines.Add("X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(24 * #FolderSizeScale#) + Floor((Round(48 * #FolderSizeScale#) - Round(#CustomIconSize# * #FolderSizeScale#)) / 2)) + #IconOffsetX#)")
            $folderLines.Add("Y=((Max(14, Round(18 * #FolderSizeScale#)) + Floor((Round(48 * #FolderSizeScale#) - Round(#CustomIconSize# * #FolderSizeScale#)) / 2) + Round(#CustomIconOffY# * #FolderSizeScale#)) + #IconOffsetY#)")
            $folderLines.Add("W=(Round(#CustomIconSize# * #FolderSizeScale#))")
            $folderLines.Add("H=(Round(#CustomIconSize# * #FolderSizeScale#))")
            $folderLines.Add("ImageAlpha=#PreviewAlpha#")
            $folderLines.Add("PreserveAspectRatio=1")
            $folderLines.Add("DynamicVariables=1")
            $folderLines.Add("MouseActionCursorName=HAND")
            $folderLines.Add('MouseOverAction=[!CommandMeasure MeasureToggle "FolderMouseOver()"]')
            $folderLines.Add('MouseLeaveAction=[!CommandMeasure MeasureToggle "FolderMouseLeave()"]')
            $folderLines.Add('LeftMouseUpAction=[!CommandMeasure MeasureToggle "TogglePanel()"]')
            $folderLines.Add("")
        } else {
            $previewCount = [Math]::Min(4, $apps.Count)
            for ($p = 0; $p -lt $previewCount; $p++) {
                $pApp = $apps[$p]
                $pCol = $p % 2
                $pRow = [Math]::Floor($p / 2)
                $pIcon = [string]$pApp.icon
                if (!$pIcon -or !$iconSet.Contains($pIcon)) { $pIcon = "app_default.png" }

                $folderLines.Add("[FolderPreview_${p}]")
                $folderLines.Add("Meter=Image")
                $folderLines.Add("ImageName=#ROOTCONFIGPATH#Icons\$pIcon")
                $folderLines.Add("X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(24 * #FolderSizeScale#) + Round((#PreviewOffX# + ($pCol * #PreviewStep#)) * #FolderSizeScale#)) + #IconOffsetX#)")
                $folderLines.Add("Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round((#PreviewOffY# + ($pRow * #PreviewStep#)) * #FolderSizeScale#)) + #IconOffsetY#)")
                $folderLines.Add("W=(Round(#PreviewSize# * #FolderSizeScale#))")
                $folderLines.Add("H=(Round(#PreviewSize# * #FolderSizeScale#))")
                $folderLines.Add("ImageAlpha=#PreviewAlpha#")
                $folderLines.Add("PreserveAspectRatio=1")
                $folderLines.Add("DynamicVariables=1")
                $folderLines.Add("MouseActionCursorName=HAND")
                $folderLines.Add('MouseOverAction=[!CommandMeasure MeasureToggle "FolderMouseOver()"]')
                $folderLines.Add('MouseLeaveAction=[!CommandMeasure MeasureToggle "FolderMouseLeave()"]')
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
            $folderLines.Add("FontFace=Segoe UI Variable Text")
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
            $folderLines.Add("FontFace=Segoe UI Variable Text")
            $folderLines.Add("FontSize=$appFontSize")
            $folderLines.Add("FontWeight=400")
            if ($isAppMissing) {
                $folderLines.Add("FontColor=255,152,152,#AnimAlpha#")
            } else {
                $folderLines.Add("FontColor=240,244,252,#AnimAlpha#")
            }
            $folderLines.Add("StringAlign=Center")
            $folderLines.Add("StringEffect=Shadow")
            $folderLines.Add("FontEffectColor=0,0,0,(Round(115 * #AnimAlpha# / 255))")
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
                $folderLines.Add('LeftMouseDoubleClickAction=["' + $path + '"][!CommandMeasure MeasureToggle "ClosePanel()"]')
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

    $isHidden = ($Data.PSObject.Properties['foldersHidden'] -and [bool]$Data.foldersHidden)
    $hasNewFolders = ($created.Length -gt 0)

    # 1. Deactivate removed skins (and close open popups before !RefreshApp or when folders are hidden)
    $preBangs = New-Object System.Collections.Generic.List[string]
    foreach ($rem in $removed) {
        $preBangs.Add("[!DeactivateConfig `"$skinName\Folders\$rem`"]")
    }
    if ($hasNewFolders -or $isHidden) {
        foreach ($folderName in $targets) {
            if (!$createdSet.Contains($folderName)) {
                $cfg = "$skinName\Folders\$folderName"
                $preBangs.Add("[!KeepOnScreen 0 `"$cfg`"][!CommandMeasure MeasureToggle `"ClosePanelInstant()`" `"$cfg`"]")
            }
        }
    }
    if ($preBangs.Count -gt 0) {
        Invoke-RainmeterBangs $preBangs.ToArray() -Wait
    }

    # 2. Rainmeter caches its skin directory index on startup; trigger !RefreshApp whenever
    #    a brand-new folder directory was created so !ActivateConfig recognizes it immediately.
    if ($hasNewFolders) {
        Invoke-RainmeterBangs ([string[]]@("!RefreshApp")) -Wait
        Start-Sleep -Milliseconds 600
    }

    if ($isHidden) {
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

    # 3. Refresh existing folders in one atomic pass (no 160ms gap for clicks to race),
    #    and hide-move-show newly created folders so they never flash at (0, 0).
    $existingRefreshBangs = New-Object System.Collections.Generic.List[string]
    $activateBangs = New-Object System.Collections.Generic.List[string]
    $postBangs = New-Object System.Collections.Generic.List[string]
    $createdActivateBangs = New-Object System.Collections.Generic.List[string]
    $createdPostBangs = New-Object System.Collections.Generic.List[string]
    foreach ($folderName in $targets) {
        $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
        if (Test-Path $iniPath) {
            $cfg = "$skinName\Folders\$folderName"
            if ($createdSet.Contains($folderName)) {
                $activateBangs.Add("[!ActivateConfig `"$cfg`" `"Folder.ini`"][!Hide `"$cfg`"]")
                $createdActivateBangs.Add("[!ActivateConfig `"$cfg`" `"Folder.ini`"]")
                if ($null -ne $CreatedPositions -and $CreatedPositions.ContainsKey($folderName)) {
                    $pos = $CreatedPositions[$folderName]
                    $moveBang = "[!KeepOnScreen 0 `"$cfg`"][!Move $($pos.X) $($pos.Y) `"$cfg`"][!Draggable 1 `"$cfg`"][!Show `"$cfg`"]"
                } else {
                    $moveBang = "[!Draggable 1 `"$cfg`"][!KeepOnScreen 0 `"$cfg`"][!Show `"$cfg`"]"
                }
                $postBangs.Add($moveBang)
                $createdPostBangs.Add($moveBang)
            } else {
                $existingRefreshBangs.Add("[!KeepOnScreen 0 `"$cfg`"][!CommandMeasure MeasureToggle `"ClosePanelInstant()`" `"$cfg`"][!ActivateConfig `"$cfg`" `"Folder.ini`"][!Refresh `"$cfg`"][!Draggable 1 `"$cfg`"]")
            }
        }
    }

    if ($existingRefreshBangs.Count -gt 0) {
        Invoke-RainmeterBangs $existingRefreshBangs.ToArray() -Wait
    }

    if ($activateBangs.Count -gt 0) {
        Invoke-RainmeterBangs $activateBangs.ToArray() -Wait
        Start-Sleep -Milliseconds 180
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
                $fObj = if ($i -lt $foldersArr.Count) { $foldersArr[$i] } else { $null }
                if ($null -ne $fObj -and $fObj.PSObject.Properties['pendingX'] -and $fObj.PSObject.Properties['pendingY'] -and $null -ne $fObj.pendingX -and $null -ne $fObj.pendingY) {
                    $showBangs.Add("[!ActivateConfig `"$cfg`" `"Folder.ini`"][!Hide `"$cfg`"]")
                    $moveBangs.Add("[!KeepOnScreen 0 `"$cfg`"][!Move $($fObj.pendingX) $($fObj.pendingY) `"$cfg`"][!Draggable 1 `"$cfg`"][!Show `"$cfg`"]")
                    $fObj.PSObject.Properties.Remove('pendingX')
                    $fObj.PSObject.Properties.Remove('pendingY')
                    $clearedPending = $true
                } elseif ($null -eq (Get-RainmeterSkinPosition $cfg)) {
                    if ($null -eq $primaryOrigin) { $primaryOrigin = Get-PrimaryWorkOrigin }
                    $defPos = Get-DefaultFolderGridPosition $i $fSizeNum $primaryOrigin
                    $showBangs.Add("[!ActivateConfig `"$cfg`" `"Folder.ini`"][!Hide `"$cfg`"]")
                    $moveBangs.Add("[!KeepOnScreen 0 `"$cfg`"][!Move $($defPos.X) $($defPos.Y) `"$cfg`"][!Draggable 1 `"$cfg`"][!Show `"$cfg`"]")
                } else {
                    $showBangs.Add("[!ActivateConfig `"$cfg`" `"Folder.ini`"][!Show `"$cfg`"]")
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
