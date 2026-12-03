# SettingsUi.ps1 - WinForms Settings dashboard for Icon Groups

function Show-FolderManager([ref]$Data) {
    Register-ModernUiControls
    Write-MonitorMetrics
    $initSync = Write-Launcher $Data.Value
    if ($initSync.Changed.Length -gt 0 -or $initSync.Created.Length -gt 0 -or $initSync.Removed.Length -gt 0 -or $initSync.ChangedPopups.Length -gt 0 -or $initSync.CreatedPopups.Length -gt 0) {
        Refresh-Skin $Data.Value -TargetFolders $initSync.Changed -RemovedFolders $initSync.Removed -CreatedFolders $initSync.Created -CreatedPositions $initSync.CreatedPositions -TargetPopups $initSync.ChangedPopups -CreatedPopups $initSync.CreatedPopups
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
    $folderCard.Height = 132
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

    $folderShapeLabel = New-Object Windows.Forms.Label
    $folderShapeLabel.Text = "Icon Shape"
    $folderShapeLabel.Location = New-Object Drawing.Point(14, 96)
    $folderShapeLabel.Size = New-Object Drawing.Size(64, 20)
    $folderShapeLabel.Font = $fontCaption

    $folderShapeDefs = @(
        @{ Id = "";            Name = "Global";   W = 54; Tip = "Use Global Appearance folder icon style" },
        @{ Id = "Squircle";    Name = "Squircle"; W = 62; Tip = "Classic frosted glass tile" },
        @{ Id = "StackedDeck"; Name = "Deck";     W = 48; Tip = "Stacked Glass Deck" },
        @{ Id = "Circle";      Name = "Circle";   W = 50; Tip = "Smooth circular glass badge" },
        @{ Id = "Star";        Name = "Star";     W = 44; Tip = "Five-pointed glass star" },
        @{ Id = "Heart";       Name = "Heart";    W = 50; Tip = "Soft rounded glass heart" },
        @{ Id = "Hexagon";     Name = "Hex";      W = 44; Tip = "Crisp geometric hexagon" },
        @{ Id = "Shield";      Name = "Shield";   W = 52; Tip = "Pointed crest glass shield" }
    )
    $folderShapeButtons = New-Object System.Collections.Generic.List[ModernButton]
    $shapeBtnX = 80
    foreach ($fsDef in $folderShapeDefs) {
        $fsb = New-Object ModernButton
        $fsb.Text = $fsDef.Name
        $fsb.Tag = [string]$fsDef.Id
        $fsb.Location = New-Object Drawing.Point($shapeBtnX, 92)
        $fsb.Size = New-Object Drawing.Size($fsDef.W, 26)
        $fsb.CornerRadius = 6
        $fsb.Font = $fontCaption
        $uiToolTip.SetToolTip($fsb, $fsDef.Tip)
        [void]$folderShapeButtons.Add($fsb)
        $shapeBtnX += $fsDef.W + 5
    }

    $folderCard.Controls.AddRange(@(
        $renameLabel, $renameWrap, $renameButton, $folderCardDiv,
        $customFolderIconBtn, $restoreFolderIconBtn,
        $tintLabel, $customTintBtn, $clearTintBtn, $tintHexLabel,
        $folderShapeLabel
    ))
    foreach ($sw in $tintPresetButtons) { $folderCard.Controls.Add($sw) }
    foreach ($fsb in $folderShapeButtons) { $folderCard.Controls.Add($fsb) }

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
    $styleCard.Size = New-Object Drawing.Size(680, 194)
    $styleCard.CornerRadius = 10

    $styleCardTitle = New-Object Windows.Forms.Label
    $styleCardTitle.Text = "Folder Icon Style (Default)"
    $styleCardTitle.Location = New-Object Drawing.Point(16, 13)
    $styleCardTitle.Size = New-Object Drawing.Size(260, 20)
    $styleCardTitle.Font = $fontSection

    $styleDefs = @(
        @{ Id = "Squircle";    Name = "Squircle";           Sub = "Classic frosted glass tile" },
        @{ Id = "StackedDeck"; Name = "Stacked Glass Deck"; Sub = "Layered translucent cards" },
        @{ Id = "Circle";      Name = "Circle";             Sub = "Smooth circular glass badge" },
        @{ Id = "Star";        Name = "Star";               Sub = "Five-pointed glass star" },
        @{ Id = "Heart";       Name = "Heart";              Sub = "Soft rounded glass heart" },
        @{ Id = "Hexagon";     Name = "Hexagon";            Sub = "Crisp geometric hexagon" },
        @{ Id = "Shield";      Name = "Shield";             Sub = "Pointed crest glass shield" }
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

    # --- Card 1b: Desktop Folder Labels ---
    $labelVisCard = New-Object ModernCard
    $labelVisCard.Location = New-Object Drawing.Point(0, 264)
    $labelVisCard.Size = New-Object Drawing.Size(680, 96)
    $labelVisCard.CornerRadius = 10

    $labelVisCardTitle = New-Object Windows.Forms.Label
    $labelVisCardTitle.Text = "Desktop Folder Labels"
    $labelVisCardTitle.Location = New-Object Drawing.Point(16, 13)
    $labelVisCardTitle.Size = New-Object Drawing.Size(260, 20)
    $labelVisCardTitle.Font = $fontSection

    $labelModeDefs = @(
        @{ Id = "Always"; Name = "Always Shown";  Sub = "Labels visible under folders" },
        @{ Id = "Hover";  Name = "Show on Hover"; Sub = "Fade in label when hovered" },
        @{ Id = "Hidden"; Name = "Icon Only";     Sub = "Hide desktop folder labels" }
    )
    $labelModeButtons = New-Object System.Collections.Generic.List[ModernButton]
    foreach ($lmDef in $labelModeDefs) {
        $lmb = New-Object ModernButton
        $lmb.Text = $lmDef.Name
        $lmb.Subtitle = $lmDef.Sub
        $lmb.Tag = $lmDef.Id
        $lmb.CornerRadius = 7
        $lmb.Font = $fontBtn
        [void]$labelModeButtons.Add($lmb)
        $labelVisCard.Controls.Add($lmb)
    }
    $labelVisCard.Controls.Add($labelVisCardTitle)

    # --- Card 2: Shortcut Hover Feedback ---
    $hoverCard = New-Object ModernCard
    $hoverCard.Location = New-Object Drawing.Point(0, 372)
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
    $selCard.Location = New-Object Drawing.Point(0, 532)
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
    $animCard.Location = New-Object Drawing.Point(0, 692)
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
    $layoutCard.Location = New-Object Drawing.Point(0, 892)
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
    $sizeCard.Location = New-Object Drawing.Point(0, 1052)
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
    $opacityCard.Location = New-Object Drawing.Point(0, 1202)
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

    $appearanceView.Controls.AddRange(@($appHeaderTitle, $appHeaderSub, $styleCard, $labelVisCard, $hoverCard, $selCard, $animCard, $layoutCard, $sizeCard, $opacityCard))

    function script:Layout-AppearanceCards {
        $availW = [Math]::Max(580, $appearanceView.ClientSize.Width - 6)
        $styleCard.Width = $availW
        $labelVisCard.Width = $availW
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
        for ($mIdx = 0; $mIdx -lt $layoutModeButtons.Count; $mIdx++) {
            $layoutModeButtons[$mIdx].Location = New-Object Drawing.Point(($padX + ($mIdx * ($styleTileW + $gapX))), 42)
            $layoutModeButtons[$mIdx].Size = New-Object Drawing.Size($styleTileW, 42)
        }

        $tileW = [Math]::Floor(($availW - ($padX * 2) - ($gapX * 2)) / 3)
        $tileH = 42
        for ($sIdx = 0; $sIdx -lt $styleButtons.Count; $sIdx++) {
            $sc = $sIdx % 3
            $sr = [Math]::Floor($sIdx / 3)
            $styleButtons[$sIdx].Location = New-Object Drawing.Point(($padX + ($sc * ($tileW + $gapX))), (42 + ($sr * ($tileH + $gapY))))
            $styleButtons[$sIdx].Size = New-Object Drawing.Size($tileW, $tileH)
        }
        for ($lIdx = 0; $lIdx -lt $labelModeButtons.Count; $lIdx++) {
            $labelModeButtons[$lIdx].Location = New-Object Drawing.Point(($padX + ($lIdx * ($tileW + $gapX))), 42)
            $labelModeButtons[$lIdx].Size = New-Object Drawing.Size($tileW, $tileH)
        }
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
        $renameLabel.BackColor = $t.Card;      $renameLabel.ForeColor = $t.TextMuted
        $tintLabel.BackColor = $t.Card;        $tintLabel.ForeColor = $t.TextMuted
        $tintHexLabel.BackColor = $t.Card;     $tintHexLabel.ForeColor = $t.TextMuted
        $folderShapeLabel.BackColor = $t.Card; $folderShapeLabel.ForeColor = $t.TextMuted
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
        foreach ($fsb in $folderShapeButtons) { Style-Btn $fsb $t "Segment" $t.Card }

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

        foreach ($card in @($styleCard, $labelVisCard, $hoverCard, $selCard, $animCard, $layoutCard, $sizeCard, $opacityCard)) {
            $card.OuterBackColor = $t.Canvas
            $card.CardBackColor = $t.Card
            $card.BorderColor = $t.Border
            $card.BackColor = $t.Card
            $card.Invalidate()
        }

        $styleCardTitle.BackColor = $t.Card;    $styleCardTitle.ForeColor = $t.TextPrimary
        $labelVisCardTitle.BackColor = $t.Card; $labelVisCardTitle.ForeColor = $t.TextPrimary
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
        foreach ($lmb in $labelModeButtons) { Style-Btn $lmb $t "Segment" $t.Card }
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
        $popupTargets = New-Object System.Collections.Generic.List[string]
        if ($null -ne $sync.ChangedPopups) {
            foreach ($name in $sync.ChangedPopups) {
                if (![string]::IsNullOrEmpty($name) -and !$popupTargets.Contains($name)) { [void]$popupTargets.Add($name) }
            }
        }
        $createdArr = if ($null -ne $sync.Created) { [string[]]$sync.Created } else { [string[]]@() }
        $createdPopArr = if ($null -ne $sync.CreatedPopups) { [string[]]$sync.CreatedPopups } else { [string[]]@() }
        $removedArr = if ($null -ne $sync.Removed) { [string[]]$sync.Removed } else { [string[]]@() }
        $createdPos = if ($null -ne $sync.CreatedPositions) { $sync.CreatedPositions } else { @{} }
        Refresh-Skin $Data.Value -TargetFolders $targets.ToArray() -RemovedFolders $removedArr -CreatedFolders $createdArr -CreatedPositions $createdPos -TargetPopups $popupTargets.ToArray() -CreatedPopups $createdPopArr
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

            $activeShape = ""
            if ($target.PSObject.Properties['folderStyle'] -and ![string]::IsNullOrWhiteSpace([string]$target.folderStyle)) {
                $activeShape = [string]$target.folderStyle
            }
            foreach ($fsb in $folderShapeButtons) {
                $fsb.Enabled = $true
                $fsb.IsActive = ([string]$fsb.Tag -eq $activeShape)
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
            foreach ($fsb in $folderShapeButtons) {
                $fsb.Enabled = $false
                $fsb.IsActive = $false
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

        $curLabelMode = if ($Data.Value.PSObject.Properties['folderLabelMode'] -and $Data.Value.folderLabelMode) { [string]$Data.Value.folderLabelMode } else { "Always" }
        if ($curLabelMode -notin @("Always", "Hover", "Hidden")) { $curLabelMode = "Always" }
        foreach ($lmb in $labelModeButtons) {
            $lmb.IsActive = ([string]$lmb.Tag -eq $curLabelMode)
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
        $popupIniPath = if ($folderDirName) { Join-Path $PopupRoot "$folderDirName\Popup.ini" } else { "" }
        $hasLiveTintVars = $false
        if ($iniPath -and (Test-Path $iniPath) -and $popupIniPath -and (Test-Path $popupIniPath)) {
            $existingIni = Read-IniText $iniPath
            $existingPopupIni = Read-IniText $popupIniPath
            if ($existingIni -match '(?m)^FolderFillRGB=' -and $existingPopupIni -match '(?m)^PopupGlowRGB=' -and $existingPopupIni -match '(?m)^SelPillTopRGB=') {
                $hasLiveTintVars = $true
            }
        }

        Save-Data $Data.Value
        $sync = Write-Launcher $Data.Value

        if ($hasLiveTintVars -and $folderDirName) {
            $skinName = Get-RootConfigName
            $cfg = "$skinName\Folders\$folderDirName"
            $pCfg = "$skinName\Popups\$folderDirName"
            $palette = Get-FolderTintPalette $norm
            $bangs = New-Object System.Collections.Generic.List[string]
            foreach ($key in $palette.Keys) {
                $val = [string]$palette[$key]
                $bangs.Add("[!SetVariable $key `"$val`" `"$cfg`"]")
                $bangs.Add("[!SetVariable $key `"$val`" `"$pCfg`"]")
            }
            $bangs.Add("[!UpdateMeter * `"$cfg`"][!Redraw `"$cfg`"]")
            $bangs.Add("[!UpdateMeter * `"$pCfg`"][!Redraw `"$pCfg`"]")
            Invoke-RainmeterBangs $bangs.ToArray()
        } else {
            $changedArr = if ($null -ne $sync.Changed) { [string[]]$sync.Changed } else { [string[]]@() }
            $changedPopArr = if ($null -ne $sync.ChangedPopups) { [string[]]$sync.ChangedPopups } else { [string[]]@() }
            $createdArr = if ($null -ne $sync.Created) { [string[]]$sync.Created } else { [string[]]@() }
            $createdPopArr = if ($null -ne $sync.CreatedPopups) { [string[]]$sync.CreatedPopups } else { [string[]]@() }
            $removedArr = if ($null -ne $sync.Removed) { [string[]]$sync.Removed } else { [string[]]@() }
            $createdPos = if ($null -ne $sync.CreatedPositions) { $sync.CreatedPositions } else { @{} }
            Refresh-Skin $Data.Value -TargetFolders $changedArr -RemovedFolders $removedArr -CreatedFolders $createdArr -CreatedPositions $createdPos -TargetPopups $changedPopArr -CreatedPopups $createdPopArr
        }

        $folderList.Invalidate()
        Update-FolderCard
        if ([string]::IsNullOrEmpty($norm)) {
            $statusLabel.Text = "Reset glass tint to neutral glass for '$($folder.name)'."
        } else {
            $statusLabel.Text = "Applied $norm glass tint & expanded glow to '$($folder.name)'."
        }
    }

    function script:Add-FolderShapeBangs($BangList, [string]$Cfg, [string]$StyleName) {
        $sm = Get-FolderShapeMetrics $StyleName
        foreach ($k in @("FolderStyle","ShowStackDeck","ShowShapeRect","ShowShapeCircle","ShowShapeStar","ShowShapeHeart","ShowShapeHexagon","ShowShapeShield","PreviewOffX","PreviewOffY","PreviewStep","PreviewSize","CustomIconSize","CustomIconOffY")) {
            $BangList.Add("[!SetVariable $k `"$($sm[$k])`" `"$Cfg`"]")
        }
        $deckAct = if ($sm.ShowStackDeck -eq "1") { "!ShowMeter" } else { "!HideMeter" }
        $BangList.Add("[$deckAct FolderStackDeck `"$Cfg`"]")
        $shapePairs = @(
            @{ Flag = $sm.ShowShapeRect;    Glow = "FolderIconGlow";        Front = "FolderIcon" },
            @{ Flag = $sm.ShowShapeCircle;  Glow = "FolderIconGlowCircle";  Front = "FolderIconCircle" },
            @{ Flag = $sm.ShowShapeStar;    Glow = "FolderIconGlowStar";    Front = "FolderIconStar" },
            @{ Flag = $sm.ShowShapeHeart;   Glow = "FolderIconGlowHeart";   Front = "FolderIconHeart" },
            @{ Flag = $sm.ShowShapeHexagon; Glow = "FolderIconGlowHexagon"; Front = "FolderIconHexagon" },
            @{ Flag = $sm.ShowShapeShield;  Glow = "FolderIconGlowShield";  Front = "FolderIconShield" }
        )
        foreach ($sp in $shapePairs) {
            $act = if ($sp.Flag -eq "1") { "!ShowMeter" } else { "!HideMeter" }
            $BangList.Add("[$act $($sp.Glow) `"$Cfg`"][$act $($sp.Front) `"$Cfg`"]")
        }
        $BangList.Add("[!UpdateMeter * `"$Cfg`"][!Redraw `"$Cfg`"]")
    }

    function script:Apply-FolderShape([string]$ShapeOverride) {
        $folder = Get-TargetFolder
        if (!$folder) { return }
        $validStyles = @("Squircle", "StackedDeck", "Circle", "Star", "Heart", "Hexagon", "Shield")
        $norm = if ($ShapeOverride -in $validStyles) { $ShapeOverride } else { "" }

        if ([string]::IsNullOrEmpty($norm)) {
            if ($folder.PSObject.Properties['folderStyle']) { $folder.PSObject.Properties.Remove('folderStyle') }
        } else {
            if ($folder.PSObject.Properties['folderStyle']) { $folder.folderStyle = $norm }
            else { $folder | Add-Member -NotePropertyName "folderStyle" -NotePropertyValue $norm -Force }
        }

        $globalStyle = if ($Data.Value.PSObject.Properties['folderStyle'] -and $Data.Value.folderStyle) { [string]$Data.Value.folderStyle } else { "Squircle" }
        $effStyle = if ([string]::IsNullOrEmpty($norm)) { $globalStyle } else { $norm }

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
        $hasLiveShapeVars = $false
        if ($iniPath -and (Test-Path $iniPath)) {
            $existingIni = Read-IniText $iniPath
            if ($existingIni -match '(?m)^ShowShapeCircle=' -and $existingIni -match '(?m)^PreviewOffX=') {
                $hasLiveShapeVars = $true
            }
        }

        Save-Data $Data.Value
        $sync = Write-Launcher $Data.Value

        if ($hasLiveShapeVars -and $folderDirName) {
            $skinName = Get-RootConfigName
            $cfg = "$skinName\Folders\$folderDirName"
            $bangs = New-Object System.Collections.Generic.List[string]
            Add-FolderShapeBangs $bangs $cfg $effStyle
            Invoke-RainmeterBangs $bangs.ToArray()
        } else {
            $changedArr = if ($null -ne $sync.Changed) { [string[]]$sync.Changed } else { [string[]]@() }
            $createdArr = if ($null -ne $sync.Created) { [string[]]$sync.Created } else { [string[]]@() }
            $removedArr = if ($null -ne $sync.Removed) { [string[]]$sync.Removed } else { [string[]]@() }
            $createdPos = if ($null -ne $sync.CreatedPositions) { $sync.CreatedPositions } else { @{} }
            Refresh-Skin $Data.Value -TargetFolders $changedArr -RemovedFolders $removedArr -CreatedFolders $createdArr -CreatedPositions $createdPos
        }

        Update-FolderCard
        if ([string]::IsNullOrEmpty($norm)) {
            $statusLabel.Text = "Reset '$($folder.name)' to follow Global Icon Shape ($globalStyle)."
        } else {
            $statusLabel.Text = "Applied '$norm' icon shape to '$($folder.name)'."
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

    foreach ($fsb in $folderShapeButtons) {
        $fsb.Add_Click({
            param($sender, $e)
            Apply-FolderShape ([string]$sender.Tag)
        })
    }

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

            $skinName = Get-RootConfigName
            $foldersArr = @($Data.Value.folders)
            $folderNames = [string[]](Get-FolderDirectoryNames $foldersArr)

            $allHaveLiveVar = ($folderNames.Length -gt 0)
            foreach ($folderName in $folderNames) {
                $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
                if (!(Test-Path $iniPath)) { $allHaveLiveVar = $false; break }
                $rawCheck = Read-IniText $iniPath
                if ($rawCheck -notmatch '(?m)^ShowShapeCircle=' -or $rawCheck -notmatch '(?m)^PreviewOffX=') { $allHaveLiveVar = $false; break }
            }

            $customCount = 0
            if ($allHaveLiveVar) {
                Save-Data $Data.Value
                [void](Write-Launcher $Data.Value)
                $bangList = New-Object System.Collections.Generic.List[string]
                for ($fi = 0; $fi -lt $folderNames.Length; $fi++) {
                    $fObj = $foldersArr[$fi]
                    $hasOverride = ($fObj.PSObject.Properties['folderStyle'] -and ![string]::IsNullOrWhiteSpace([string]$fObj.folderStyle))
                    if ($hasOverride) {
                        $customCount++
                        continue
                    }
                    $cfg = "$skinName\Folders\$($folderNames[$fi])"
                    Add-FolderShapeBangs $bangList $cfg $chosenStyle
                }
                if ($bangList.Count -gt 0) {
                    Invoke-RainmeterBangs $bangList.ToArray()
                }
            } else {
                Commit-ManagerChanges
                foreach ($fObj in $foldersArr) {
                    if ($fObj.PSObject.Properties['folderStyle'] -and ![string]::IsNullOrWhiteSpace([string]$fObj.folderStyle)) { $customCount++ }
                }
            }

            Sync-AppearanceSelections
            $styleLabel = [string]$sender.Text
            if ($customCount -gt 0) {
                $statusLabel.Text = "Set default folder icon style to '$styleLabel' ($customCount folder(s) keep custom shapes)."
            } else {
                $statusLabel.Text = "Applied '$styleLabel' folder icon style to all folders."
            }
        })
    }

    foreach ($lmb in $labelModeButtons) {
        $lmb.Add_Click({
            param($sender, $e)
            $chosenMode = [string]$sender.Tag
            if ($chosenMode -notin @("Always", "Hover", "Hidden")) { return }
            $curMode = if ($Data.Value.PSObject.Properties['folderLabelMode'] -and $Data.Value.folderLabelMode) { [string]$Data.Value.folderLabelMode } else { "Always" }
            if ($curMode -eq $chosenMode) { return }

            if ($Data.Value.PSObject.Properties['folderLabelMode']) { $Data.Value.folderLabelMode = $chosenMode }
            else { $Data.Value | Add-Member -NotePropertyName "folderLabelMode" -NotePropertyValue $chosenMode -Force }

            $skinName = Get-RootConfigName
            $folderNames = [string[]](Get-FolderDirectoryNames $Data.Value.folders)

            $allHaveLabelVars = ($folderNames.Length -gt 0)
            foreach ($folderName in $folderNames) {
                $iniPath = Join-Path $FolderRoot "$folderName\Folder.ini"
                if (!(Test-Path $iniPath)) { $allHaveLabelVars = $false; break }
                $rawCheck = Read-IniText $iniPath
                if ($rawCheck -notmatch '(?m)^FolderLabelMode=' -or $rawCheck -notmatch '(?m)^FolderLabelHidden=' -or $rawCheck -notmatch '(?m)^FolderLabelAlpha=') { $allHaveLabelVars = $false; break }
            }

            if ($allHaveLabelVars) {
                Save-Data $Data.Value
                [void](Write-Launcher $Data.Value)
                $bangList = New-Object System.Collections.Generic.List[string]
                foreach ($folderName in $folderNames) {
                    $cfg = "$skinName\Folders\$folderName"
                    $bangList.Add("[!CommandMeasure MeasureToggle `"ApplyLabelMode('$chosenMode')`" `"$cfg`"]")
                }
                Invoke-RainmeterBangs $bangList.ToArray()
            } else {
                Commit-ManagerChanges
            }

            Sync-AppearanceSelections
            $statusLabel.Text = "Applied '$($sender.Text)' desktop folder label setting."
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
                $iniPath = Join-Path $PopupRoot "$folderName\Popup.ini"
                if (!(Test-Path $iniPath)) { $allHaveHoverVar = $false; break }
                $rawCheck = Read-IniText $iniPath
                if ($rawCheck -notmatch '(?m)^HoverStyle=') { $allHaveHoverVar = $false; break }
            }

            if ($allHaveHoverVar) {
                Save-Data $Data.Value
                $bangList = New-Object System.Collections.Generic.List[string]
                foreach ($folderName in $folderNames) {
                    $iniPath = Join-Path $PopupRoot "$folderName\Popup.ini"
                    $raw = Read-IniText $iniPath
                    $updated = [Regex]::Replace($raw, '(?m)^HoverStyle=.*$', "HoverStyle=$chosenHover")
                    if ($updated -ne $raw -or !(Test-IsUtf16LeBom $iniPath)) {
                        Write-IniText $iniPath $updated
                    }
                    $cfg = "$skinName\Popups\$folderName"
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
                $iniPath = Join-Path $PopupRoot "$folderName\Popup.ini"
                if (!(Test-Path $iniPath)) { $allHaveSelVar = $false; break }
                $rawCheck = Read-IniText $iniPath
                if ($rawCheck -notmatch '(?m)^SelectionStyle=' -or $rawCheck -notmatch '(?m)^SelPillTopRGB=') { $allHaveSelVar = $false; break }
            }

            if ($allHaveSelVar) {
                Save-Data $Data.Value
                $bangList = New-Object System.Collections.Generic.List[string]
                foreach ($folderName in $folderNames) {
                    $iniPath = Join-Path $PopupRoot "$folderName\Popup.ini"
                    $raw = Read-IniText $iniPath
                    $updated = [Regex]::Replace($raw, '(?m)^SelectionStyle=.*$', "SelectionStyle=$chosenSel")
                    if ($updated -ne $raw -or !(Test-IsUtf16LeBom $iniPath)) {
                        Write-IniText $iniPath $updated
                    }
                    $cfg = "$skinName\Popups\$folderName"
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
                $iniPath = Join-Path $PopupRoot "$folderName\Popup.ini"
                if (Test-Path $iniPath) {
                    $raw = Read-IniText $iniPath
                    $updated = [Regex]::Replace($raw, '(?m)^AnimStyle=.*$', "AnimStyle=$chosenAnim")
                    if ($updated -ne $raw -or !(Test-IsUtf16LeBom $iniPath)) {
                        Write-IniText $iniPath $updated
                    }
                }
                $bangList.Add("[!SetVariable AnimStyle `"$chosenAnim`" `"$skinName\Popups\$folderName`"]")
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
            $pIniPath = Join-Path $PopupRoot "$folderName\Popup.ini"
            if (!(Test-Path $iniPath) -or !(Test-Path $pIniPath)) { return $false }
            $rawCheck = Read-IniText $iniPath
            $rawPopCheck = Read-IniText $pIniPath
            if ($rawCheck -notmatch '(?m)^FolderSizeScale=' -or $rawPopCheck -notmatch '(?m)^PopupSizeScale=') {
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
            $bangList.Add("[!CommandMeasure MeasureToggle `"SetFolderSizeScale($fScaleStr)`" `"$cfg`"]")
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
                    $updated = [Regex]::Replace($updated, '(?m)^PreviewAlpha=.*$', "PreviewAlpha=$prevAlpha")
                    if ($updated -ne $raw -or !(Test-IsUtf16LeBom $iniPath)) {
                        Write-IniText $iniPath $updated
                    }
                }
                $pIniPath = Join-Path $PopupRoot "$folderName\Popup.ini"
                if (Test-Path $pIniPath) {
                    $pRaw = Read-IniText $pIniPath
                    $pUpdated = [Regex]::Replace($pRaw, '(?m)^PopupAlphaScale=.*$', "PopupAlphaScale=$popupScale")
                    if ($pUpdated -ne $pRaw -or !(Test-IsUtf16LeBom $pIniPath)) {
                        Write-IniText $pIniPath $pUpdated
                    }
                }
            }
        }

        foreach ($folderName in $folderNames) {
            $cfg = "$skinName\Folders\$folderName"
            $pCfg = "$skinName\Popups\$folderName"
            $bangList.Add("[!SetVariable FolderAlphaScale `"$folderScale`" `"$cfg`"]")
            $bangList.Add("[!SetVariable PreviewAlpha `"$prevAlpha`" `"$cfg`"]")
            $bangList.Add("[!UpdateMeter * `"$cfg`"][!Redraw `"$cfg`"]")
            $bangList.Add("[!SetVariable PopupAlphaScale `"$popupScale`" `"$pCfg`"]")
            $bangList.Add("[!UpdateMeter * `"$pCfg`"][!Redraw `"$pCfg`"]")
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
