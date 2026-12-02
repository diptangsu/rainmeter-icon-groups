# IconUtils.ps1 - Shortcut target validation, icon extraction, missing-badge rendering, and shortcut file helpers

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

function Save-ScaledBitmapPng([Drawing.Bitmap]$SourceBmp, [string]$DestinationPath, [int]$MaxSide = 128) {
    if ($null -eq $SourceBmp) { return }
    if ($SourceBmp.Width -le $MaxSide -and $SourceBmp.Height -le $MaxSide) {
        $SourceBmp.Save($DestinationPath, [Drawing.Imaging.ImageFormat]::Png)
        return
    }
    $targetW = $MaxSide
    $targetH = $MaxSide
    if ($SourceBmp.Width -ne $SourceBmp.Height) {
        $scale = [Math]::Min(($MaxSide / [double]$SourceBmp.Width), ($MaxSide / [double]$SourceBmp.Height))
        $targetW = [Math]::Max(1, [int][Math]::Round($SourceBmp.Width * $scale))
        $targetH = [Math]::Max(1, [int][Math]::Round($SourceBmp.Height * $scale))
    }
    $scaled = New-Object Drawing.Bitmap($targetW, $targetH, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($scaled)
    try {
        $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::HighQuality
        $g.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.Clear([Drawing.Color]::Transparent)
        $g.DrawImage($SourceBmp, 0, 0, $targetW, $targetH)
        $scaled.Save($DestinationPath, [Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $g.Dispose()
        $scaled.Dispose()
    }
}

function Test-IsJumboTopLeftPadded([Drawing.Bitmap]$Bmp) {
    if ($null -eq $Bmp -or $Bmp.Width -lt 128 -or $Bmp.Height -lt 128) { return $false }
    $cutX = [int][Math]::Floor($Bmp.Width * 0.30)
    $cutY = [int][Math]::Floor($Bmp.Height * 0.30)
    $stepX = [Math]::Max(8, [int][Math]::Floor($Bmp.Width / 16))
    $stepY = [Math]::Max(8, [int][Math]::Floor($Bmp.Height / 16))
    for ($y = 4; $y -lt $Bmp.Height; $y += $stepY) {
        for ($x = 4; $x -lt $Bmp.Width; $x += $stepX) {
            if ($x -lt $cutX -and $y -lt $cutY) { continue }
            if ($Bmp.GetPixel($x, $y).A -gt 10) {
                return $false
            }
        }
    }
    return $true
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
        $candExt = if ($isCandidateDir) { "" } else { [IO.Path]::GetExtension($candidate).ToLowerInvariant() }
        $isIconContainer = (!$isCandidateDir -and ($iconIndex -ne 0 -or $candExt -in @(".exe", ".dll", ".ico", ".cpl", ".icl")))

        # 1. For .exe/.dll/.ico or explicit IconIndex, pull native high-res icon via PrivateExtractIcons (256 -> 64 -> 48)
        if ($isIconContainer -and (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            foreach ($reqPx in @(256, 64, 48)) {
                $hSized = [IconExtractor]::ExtractSizedIconHandle($candidate, $iconIndex, $reqPx)
                if ($hSized -eq [IntPtr]::Zero -and $iconIndex -ne 0) {
                    $hSized = [IconExtractor]::ExtractSizedIconHandle($candidate, 0, $reqPx)
                }
                if ($hSized -ne [IntPtr]::Zero) {
                    try {
                        $ico = [Drawing.Icon]::FromHandle($hSized)
                        try {
                            $bmp = $ico.ToBitmap()
                            try {
                                if (!(Test-IsJumboTopLeftPadded $bmp)) {
                                    Save-ScaledBitmapPng $bmp $Destination 128
                                    return
                                }
                            } finally {
                                $bmp.Dispose()
                            }
                        } finally {
                            $ico.Dispose()
                        }
                    } finally {
                        [void][IconExtractor]::DestroyIcon($hSized)
                    }
                }
            }
        }

        # 2. Pull high-resolution Windows Shell icon via SHGetImageList (SHIL_JUMBO 256px -> SHIL_EXTRALARGE 48px)
        foreach ($shilId in @(4, 2)) {
            $hShil = [IconExtractor]::GetShellImageListIconHandle($candidate, $isCandidateDir, $shilId)
            if ($hShil -ne [IntPtr]::Zero) {
                try {
                    $ico = [Drawing.Icon]::FromHandle($hShil)
                    try {
                        $bmp = $ico.ToBitmap()
                        try {
                            if ($shilId -eq 4 -and (Test-IsJumboTopLeftPadded $bmp)) {
                                continue
                            }
                            Save-ScaledBitmapPng $bmp $Destination 128
                            return
                        } finally {
                            $bmp.Dispose()
                        }
                    } finally {
                        $ico.Dispose()
                    }
                } finally {
                    [void][IconExtractor]::DestroyIcon($hShil)
                }
            }
        }

        # 3. Fallback: ExtractIconEx (32x32) for files
        if (!$isCandidateDir) {
            $large = New-Object IntPtr[] 1
            $small = New-Object IntPtr[] 1
            try {
                $extracted = [IconExtractor]::ExtractIconEx($candidate, $iconIndex, $large, $small, 1)
                if (($extracted -eq 0 -or $large[0] -eq [IntPtr]::Zero) -and $iconIndex -ne 0) {
                    $extracted = [IconExtractor]::ExtractIconEx($candidate, 0, $large, $small, 1)
                }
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

        # 4. Fallback: SHGetFileInfo (32x32)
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
