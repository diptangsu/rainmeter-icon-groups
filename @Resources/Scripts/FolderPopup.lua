local OPEN_DURATION = 0.16
local CLOSE_DURATION = 0.12
local HOVER_IN_DURATION = 0.09
local HOVER_OUT_DURATION = 0.13

-- Visible closed-folder geometry inside FolderTemplate.inc (skin-local pixels)
local ICON_CENTER_X = 56
local ICON_CENTER_Y = 48
local ICON_RIGHT_EDGE = 86
local ICON_TOP_GAP_Y = 8
local DEFAULT_PANEL_X = 18
local DEFAULT_PANEL_Y = 104
local GLOW_PAD_L = 12
local GLOW_PAD_R = 15
local GLOW_PAD_T = 12
local GLOW_PAD_B = 16
local MAX_MONITORS = 16

local HOVER_METERS = {
    Default         = 'HoverHighlight',
    TintedSheen     = 'HoverSheen',
    RadialSpotlight = 'HoverSpotlight',
    IconLift        = 'HoverLift',
    CornerBrackets  = 'HoverBrackets'
}

local function GetHoverStyle()
    local s = SKIN:GetVariable('HoverStyle')
    if not s or s == '' then return 'Default' end
    s = s:gsub('%s+', '')
    if HOVER_METERS[s] then return s end
    return 'Default'
end

local function GetActiveHoverMeter(style)
    return HOVER_METERS[style or GetHoverStyle()] or 'HoverHighlight'
end

local SELECTION_METERS = {
    Default      = 'SelectionHighlight',
    ElevatedTile = 'SelElevated',
    FocusedFrame = 'SelIconFrame',
    FocusDim     = 'SelFocusGlow',
    DoubleNeon   = 'SelDoubleNeon',
    FinderPill   = 'SelFinderPill'
}

local function GetSelectionStyle()
    local s = SKIN:GetVariable('SelectionStyle')
    if not s or s == '' then return 'Default' end
    s = s:gsub('%s+', '')
    if SELECTION_METERS[s] then return s end
    return 'Default'
end

local function GetActiveSelectionMeter(style)
    return SELECTION_METERS[style or GetSelectionStyle()] or 'SelectionHighlight'
end

local floor = math.floor
local ceil = math.ceil
local min = math.min
local max = math.max
local abs = math.abs
local clock = os.clock
local concat = table.concat

local function LoadMonitorMetrics()
    local resPath = SKIN:GetVariable('@')
    if not resPath or resPath == '' then return nil end
    local ok, metrics = pcall(dofile, resPath .. 'MonitorMetrics.lua')
    if ok and type(metrics) == 'table' and type(metrics.monitors) == 'table' then
        return metrics
    end
    return nil
end

local function GetShiftGuardPath()
    local resPath = SKIN:GetVariable('@')
    local fid = (SKIN:GetVariable('FolderID') or ''):gsub('[^%w_%-]', '')
    if not resPath or resPath == '' or fid == '' then return nil end
    return resPath .. 'ShiftGuard_' .. fid .. '.tmp'
end

local function WriteShiftGuard(x, y)
    local p = GetShiftGuardPath()
    if not p or x == nil or y == nil then return end
    local f = io.open(p, 'w')
    if f then
        f:write(tostring(x) .. ',' .. tostring(y))
        f:close()
    end
end

local function ClearShiftGuard()
    local p = GetShiftGuardPath()
    if p then pcall(os.remove, p) end
end

local function ConsumeShiftGuard()
    local p = GetShiftGuardPath()
    if not p then return nil, nil end
    local f = io.open(p, 'r')
    if not f then return nil, nil end
    local raw = f:read('*a') or ''
    f:close()
    pcall(os.remove, p)
    local gx, gy = raw:match('^%s*(-?%d+)%s*,%s*(-?%d+)%s*$')
    if gx and gy then
        return tonumber(gx), tonumber(gy)
    end
    return nil, nil
end

local function GetFolderMetrics(fsOverride)
    local fs = tonumber(fsOverride) or tonumber(SKIN:GetVariable('FolderSizeScale')) or 1.0
    if fs < 0.5 then fs = 0.5 elseif fs > 2.0 then fs = 2.0 end
    local centerX = max(42, floor(56 * fs + 0.5))
    local sq = floor(48 * fs + 0.5)
    local halfSq = floor(24 * fs + 0.5)
    local iconX = centerX - halfSq
    local iconY = max(14, floor(18 * fs + 0.5))
    local iconCenterY = iconY + halfSq
    local labelGap = max(5, floor(6 * fs + 0.5))
    local labelH = max(24, floor(32 * fs + 0.5))
    local labelBottom = iconY + sq + labelGap + labelH
    local centerY = iconY + floor((sq + labelH) * 0.375 + 0.5)
    local rightEdge = iconX + sq + floor(6 * fs + 0.5)
    local topGapY = max(4, iconY - floor(10 * fs + 0.5))
    local lblMode = (SKIN:GetVariable('FolderLabelMode') or 'Always'):gsub('%s+', '')
    local defaultPanelX = max(18, iconX - floor(14 * fs + 0.5))
    local defaultPanelY = (lblMode == 'Hidden') and (iconY + sq + max(6, floor(8 * fs + 0.5))) or (labelBottom + 4)
    return {
        fs = fs,
        sq = sq,
        iconX = iconX,
        iconY = iconY,
        iconCenterY = iconCenterY,
        centerX = centerX,
        centerY = centerY,
        rightEdge = rightEdge,
        topGapY = topGapY,
        defaultPanelX = defaultPanelX,
        defaultPanelY = defaultPanelY
    }
end

function Initialize()
    isOpen = false
    animState = "idle"
    animStartTime = 0
    animStartProgress = 0
    animProgress = 0
    openLeft = false
    openUp = false
    selectedIdx = -1
    focusDimmed = false

    hoveredIdx = -1
    liftedIdx = -1
    lastLiftPx = 0
    activeHoverMeter = GetActiveHoverMeter()
    hoverAlpha = 0
    hoverTarget = 0
    hoverStartTime = 0
    hoverStartAlpha = 0
    lastHoverAlpha = -1

    savedOrigX = nil
    savedOrigY = nil
    didMove = false
    pendingRestore = false

    -- Ensure size scale variables exist even on skins refreshed before Folder.ini is regenerated
    local initSizeBangs = ''
    local fsVar = SKIN:GetVariable('FolderSizeScale')
    local psVar = SKIN:GetVariable('PopupSizeScale')
    if not fsVar or fsVar == '' then
        initSizeBangs = initSizeBangs .. '[!SetVariable FolderSizeScale 1]'
    end
    if not psVar or psVar == '' then
        initSizeBangs = initSizeBangs .. '[!SetVariable PopupSizeScale 1]'
    end
    local rectVar = SKIN:GetVariable('ShowShapeRect')
    if not rectVar or rectVar == '' then
        initSizeBangs = initSizeBangs ..
            '[!SetVariable ShowShapeRect 1]' ..
            '[!SetVariable ShowShapeCircle 0]' ..
            '[!SetVariable ShowShapeStar 0]' ..
            '[!SetVariable ShowShapeHeart 0]' ..
            '[!SetVariable ShowShapeHexagon 0]' ..
            '[!SetVariable ShowShapeShield 0]' ..
            '[!SetVariable PreviewOffX 6][!SetVariable PreviewOffY 6][!SetVariable PreviewStep 20][!SetVariable PreviewSize 16]' ..
            '[!SetVariable CustomIconSize 32][!SetVariable CustomIconOffY 0]'
    end

    cachedPopupScale = tonumber(psVar) or 1.0
    if cachedPopupScale < 0.5 then cachedPopupScale = 0.5 elseif cachedPopupScale > 2.0 then cachedPopupScale = 2.0 end

    local fm = GetFolderMetrics()
    cachedStyle = (SKIN:GetVariable('AnimStyle') or 'ExpandCollapse'):gsub('%s+', '')
    cachedPanelW = tonumber(SKIN:GetVariable('PanelWidth')) or 448
    basePanelH = tonumber(SKIN:GetVariable('PanelHeight')) or 146
    cachedPanelH = basePanelH
    cachedPanelX = fm.defaultPanelX
    cachedPanelY = fm.defaultPanelY

    currentPage = 0
    totalPages = 1
    rowsPerPage = 999
    itemsPerPage = 9999
    isPaginated = false

    -- Precomputed skin-local monitor clamp bounds for the active popup animation
    cachedMinLocalX = GLOW_PAD_L
    cachedMaxLocalRight = 99999
    cachedMinLocalY = GLOW_PAD_T
    cachedMaxLocalBottom = 99999

    -- Cache static grid layout metrics once per skin load/refresh
    cachedCols = tonumber(SKIN:GetVariable('GridCols')) or 4
    local gridPagVar = tonumber(SKIN:GetVariable('GridPagination'))
    cachedPaginationEnabled = (gridPagVar == nil) or (gridPagVar ~= 0)
    local gridRowsVar = tonumber(SKIN:GetVariable('GridRows'))
    if gridRowsVar ~= nil and gridRowsVar > 0 then
        cachedMaxRows = gridRowsVar
    else
        cachedMaxRows = cachedCols
    end
    cachedCellW = tonumber(SKIN:GetVariable('CellW')) or 104
    cachedCellH = tonumber(SKIN:GetVariable('CellH')) or 98
    cachedPadX = tonumber(SKIN:GetVariable('PadX')) or 16
    cachedPadY = tonumber(SKIN:GetVariable('PadY')) or 48
    local isCompactVar = tonumber(SKIN:GetVariable('IsCompact'))
    if isCompactVar ~= nil then
        cachedIsCompact = (isCompactVar == 1)
    else
        cachedIsCompact = (cachedCellW <= 90)
    end
    cachedBottomPad = tonumber(SKIN:GetVariable('BottomPad')) or floor((cachedIsCompact and 12 or 16) * cachedPopupScale + 0.5)
    cachedIconSize = tonumber(SKIN:GetVariable('IconSize')) or max(18, floor((cachedIsCompact and 34 or 40) * cachedPopupScale + 0.5))
    cachedLabelOffset = tonumber(SKIN:GetVariable('LabelOffset')) or floor((cachedIsCompact and 40 or 47) * cachedPopupScale + 0.5)
    cachedAppCount = tonumber(SKIN:GetVariable('AppCount'))
    if not cachedAppCount then
        local c = 0
        while SKIN:GetMeter('AppIcon_' .. c) ~= nil do
            c = c + 1
        end
        cachedAppCount = c
    end

    local badgeSize = max(13, floor(15 * cachedPopupScale + 0.5))
    cachedBadgeOffX = cachedIconSize - floor(badgeSize * 0.65 + 0.5)
    cachedBadgeOffY = floor(badgeSize * 0.25 + 0.5)
    cachedAppMissing = {}
    cachedAppIds = {}
    for k = 0, cachedAppCount - 1 do
        cachedAppMissing[k] = (tonumber(SKIN:GetVariable('AppMissing_' .. k)) == 1)
        cachedAppIds[k] = SKIN:GetVariable('AppId_' .. k) or ''
    end

    -- Load Windows per-monitor DPI metadata snapshot (if generated by FolderManager.ps1)
    monitorMetrics = LoadMonitorMetrics()

    lastScale = -1
    lastAlpha = -1
    lastShiftX = -9999
    lastShiftY = -9999
    lastMatrix = ""

    sizeAnchorCX = nil
    sizeAnchorCY = nil
    lastAnchoredSkinX = nil
    lastAnchoredSkinY = nil
    folderHoverActive = false
    folderLeaveDeadline = 0

    local initLblMode = (SKIN:GetVariable('FolderLabelMode') or 'Always'):gsub('%s+', '')
    if initLblMode ~= 'Hover' and initLblMode ~= 'Hidden' then initLblMode = 'Always' end
    if initLblMode == 'Always' then
        labelAlpha = 1
        labelTarget = 1
        lastLabelAlpha = 255
        initSizeBangs = initSizeBangs ..
            '[!SetVariable FolderLabelMode "Always"]' ..
            '[!SetVariable FolderLabelHidden 0]' ..
            '[!SetVariable FolderLabelAlpha 255]' ..
            '[!SetOption FolderLabel MouseActionCursorName "HAND"]' ..
            '[!ShowMeter FolderLabel]'
    elseif initLblMode == 'Hover' then
        labelAlpha = 0
        labelTarget = 0
        lastLabelAlpha = 0
        -- Keep Hidden=0 with 0 alpha in Hover mode so skin width never shifts on hover (even on right edge)
        initSizeBangs = initSizeBangs ..
            '[!SetVariable FolderLabelMode "Hover"]' ..
            '[!SetVariable FolderLabelHidden 0]' ..
            '[!SetVariable FolderLabelAlpha 0]' ..
            '[!SetOption FolderLabel MouseActionCursorName "DEFAULT"]' ..
            '[!ShowMeter FolderLabel]'
    else
        labelAlpha = 0
        labelTarget = 0
        lastLabelAlpha = 0
        initSizeBangs = initSizeBangs ..
            '[!SetVariable FolderLabelMode "Hidden"]' ..
            '[!SetVariable FolderLabelHidden 1]' ..
            '[!SetVariable FolderLabelAlpha 0]' ..
            '[!SetOption FolderLabel MouseActionCursorName "DEFAULT"]' ..
            '[!HideMeter FolderLabel]'
    end
    labelStartTime = 0
    labelStartAlpha = labelAlpha

    local guardX, guardY = ConsumeShiftGuard()
    local guardPre = ''
    local guardMove = ''
    if guardX ~= nil and guardY ~= nil then
        savedOrigX = guardX
        savedOrigY = guardY
        guardPre = '[!SetTransparency 0]'
        guardMove = '[!KeepOnScreen 0][!Move ' .. guardX .. ' ' .. guardY .. ']'
    end

    local initTail = ''
    if initSizeBangs ~= '' then
        initTail = initSizeBangs .. '[!UpdateMeter *][!Redraw]'
    elseif guardMove ~= '' then
        initTail = '[!UpdateMeter *][!Redraw]'
    end

    SKIN:Bang(
        guardPre ..
        '[!KeepOnScreen 0][!Draggable 1][!SetOption MeasureToggle UpdateDivider -1][!UpdateMeasure MeasureToggle]' ..
        initTail ..
        guardMove ..
        '[!SetTransparency 255]'
    )
end

local function GetFolderLabelMode()
    local m = (SKIN:GetVariable('FolderLabelMode') or 'Always'):gsub('%s+', '')
    if m ~= 'Hover' and m ~= 'Hidden' then return 'Always' end
    return m
end

function ApplyLabelMode(mode)
    mode = tostring(mode or 'Always'):gsub('%s+', '')
    if mode ~= 'Hover' and mode ~= 'Hidden' then mode = 'Always' end
    folderHoverActive = false
    folderLeaveDeadline = 0

    local curX = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGX#'))
    local curY = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGY#'))
    local pinBang = (not isOpen and curX ~= nil and curY ~= nil) and ('[!KeepOnScreen 0][!Move ' .. curX .. ' ' .. curY .. ']') or ''

    if mode == 'Always' then
        labelAlpha = 1
        labelTarget = 1
        lastLabelAlpha = 255
        SKIN:Bang(
            '[!SetVariable FolderLabelMode "Always"]' ..
            '[!SetVariable FolderLabelHidden 0]' ..
            '[!SetVariable FolderLabelAlpha 255]' ..
            '[!SetOption FolderLabel MouseActionCursorName "HAND"]' ..
            '[!ShowMeter FolderLabel][!UpdateMeter FolderLabel]' ..
            pinBang .. '[!Redraw]'
        )
    elseif mode == 'Hover' then
        local aVal = isOpen and 1 or 0
        local a255 = isOpen and 255 or 0
        labelAlpha = aVal
        labelTarget = aVal
        lastLabelAlpha = a255
        SKIN:Bang(
            '[!SetVariable FolderLabelMode "Hover"]' ..
            '[!SetVariable FolderLabelHidden 0]' ..
            '[!SetVariable FolderLabelAlpha ' .. a255 .. ']' ..
            '[!SetOption FolderLabel MouseActionCursorName "DEFAULT"]' ..
            '[!ShowMeter FolderLabel][!UpdateMeter FolderLabel]' ..
            pinBang .. '[!Redraw]'
        )
    else
        labelAlpha = 0
        labelTarget = 0
        lastLabelAlpha = 0
        SKIN:Bang(
            '[!SetVariable FolderLabelMode "Hidden"]' ..
            '[!SetVariable FolderLabelHidden 1]' ..
            '[!SetVariable FolderLabelAlpha 0]' ..
            '[!SetOption FolderLabel MouseActionCursorName "DEFAULT"]' ..
            '[!HideMeter FolderLabel][!UpdateMeter FolderLabel]' ..
            pinBang .. '[!Redraw]'
        )
    end
end

function FolderMouseOver()
    folderHoverActive = true
    folderLeaveDeadline = 0
    if isOpen or animState ~= "idle" then return end
    if GetFolderLabelMode() ~= 'Hover' then return end
    if labelTarget == 1 and labelAlpha == 1 then return end
    labelTarget = 1
    labelStartAlpha = labelAlpha or 0
    labelStartTime = clock()
    SKIN:Bang('[!SetOption MeasureToggle UpdateDivider 1][!UpdateMeasure MeasureToggle]')
end

function FolderMouseLeave()
    if GetFolderLabelMode() ~= 'Hover' then
        folderHoverActive = false
        folderLeaveDeadline = 0
        return
    end
    -- Short debounce bridges MouseLeave->MouseOver when moving between FolderIcon and 2x2 FolderPreview meters
    folderLeaveDeadline = clock() + 0.05
    SKIN:Bang('[!SetOption MeasureToggle UpdateDivider 1][!UpdateMeasure MeasureToggle]')
end

function SkinMouseLeave()
    folderHoverActive = false
    folderLeaveDeadline = 0
    if GetFolderLabelMode() ~= 'Hover' then return end
    if isOpen then
        return
    end
    if labelTarget == 0 and labelAlpha == 0 then return end
    labelTarget = 0
    labelStartAlpha = labelAlpha or 0
    labelStartTime = clock()
    SKIN:Bang('[!SetOption MeasureToggle UpdateDivider 1][!UpdateMeasure MeasureToggle]')
end

function TogglePanel()
    folderHoverActive = true
    folderLeaveDeadline = 0
    if isOpen and animState ~= "closing" then
        ClosePanel(true)
    else
        OpenPanel()
    end
end

local function RunVerifyShortcut(idx, launchIfValid)
    idx = tonumber(idx) or -1
    if idx < 0 then return end
    local resPath = SKIN:GetVariable('@')
    local folderId = SKIN:GetVariable('FolderID') or ''
    local appId = (cachedAppIds and cachedAppIds[idx]) or SKIN:GetVariable('AppId_' .. idx) or ''
    if not resPath or resPath == '' or folderId == '' or appId == '' then return end
    local scriptPath = resPath .. 'Scripts\\FolderManager.ps1'
    local extra = launchIfValid and ' "-LaunchIfValid"' or ''
    SKIN:Bang('["powershell.exe" "-NoProfile" "-ExecutionPolicy" "Bypass" "-WindowStyle" "Hidden" "-File" "' .. scriptPath .. '" "-Action" "VerifyShortcut" "-FolderId" "' .. folderId .. '" "-ShortcutId" "' .. appId .. '"' .. extra .. ']')
end

function OnAppLaunched(idx)
    ClosePanel()
end

function LaunchMissingApp(idx)
    ClosePanel()
    RunVerifyShortcut(idx, true)
end

local function GetTileBoxSize(idx)
    local ps = cachedPopupScale or 1.0
    local boxPadX = max(2, floor(3 * ps + 0.5))
    local boxW = cachedCellW - (2 * boxPadX)
    local hitbox = SKIN:GetMeter('AppHitbox_' .. idx)
    if hitbox then
        local h = hitbox:GetH()
        if h and h > 0 then
            return boxW, h
        end
    end

    local baseH = cachedIsCompact and 72 or 88
    local labelMeter = SKIN:GetMeter('AppLabel_' .. idx)
    if labelMeter and not cachedIsCompact then
        local textLen = #(labelMeter:GetOption('Text') or '')
        if textLen <= 13 then
            baseH = 74
        elseif textLen <= 26 then
            baseH = 88
        else
            baseH = 96
        end
    end
    return boxW, floor(baseH * ps + 0.5)
end

local function IsIdxOnCurrentPage(idx)
    if idx == nil or idx < 0 or idx >= (cachedAppCount or 0) then return false end
    if totalPages <= 1 then return true end
    local startIdx = currentPage * itemsPerPage
    return (idx >= startIdx) and (idx < startIdx + itemsPerPage)
end

local function GetLocalCell(idx)
    local localIdx = (totalPages > 1) and (idx - (currentPage * itemsPerPage)) or idx
    if localIdx < 0 then localIdx = 0 end
    return localIdx % cachedCols, floor(localIdx / cachedCols)
end

local function BuildPageLayoutBang(showHitboxes)
    if not cachedAppCount or cachedAppCount <= 0 then
        return '[!HideMeterGroup PagerMeters]'
    end
    local ps = cachedPopupScale or 1.0
    local boxPadX = max(2, floor(3 * ps + 0.5))
    local boxPadTop = max(3, floor(6 * ps + 0.5))
    local startIdx = (totalPages > 1) and (currentPage * itemsPerPage) or 0
    local endIdx = (totalPages > 1) and min(cachedAppCount - 1, startIdx + itemsPerPage - 1) or (cachedAppCount - 1)

    local parts = {}
    for k = 0, cachedAppCount - 1 do
        local iName = 'AppIcon_' .. k
        local lName = 'AppLabel_' .. k
        local hName = 'AppHitbox_' .. k
        local isMiss = (cachedAppMissing and cachedAppMissing[k])
        local bName = isMiss and ('AppMissingBadge_' .. k) or nil

        if k >= startIdx and k <= endIdx then
            local localIdx = k - startIdx
            local col = localIdx % cachedCols
            local row = floor(localIdx / cachedCols)
            local relCenterX = cachedPadX + (col * cachedCellW) + floor(cachedCellW / 2)
            local relIconX = relCenterX - floor(cachedIconSize / 2)
            local relIconY = cachedPadY + (row * cachedCellH)
            local relLabelY = relIconY + cachedLabelOffset
            local relBoxX = cachedPadX + (col * cachedCellW) + boxPadX
            local relBoxY = relIconY - boxPadTop

            local badgePart = ''
            if isMiss then
                local relBadgeX = relIconX + cachedBadgeOffX
                local relBadgeY = relIconY - cachedBadgeOffY
                badgePart =
                    '[!SetOption ' .. bName .. ' X "(#*PanelX*# + ' .. relBadgeX .. ')"]' ..
                    '[!SetOption ' .. bName .. ' Y "(#*PanelY*# + ' .. relBadgeY .. ')"]' ..
                    '[!ShowMeter ' .. bName .. ']'
            end

            parts[#parts + 1] =
                '[!SetOption ' .. iName .. ' X "(#*PanelX*# + ' .. relIconX .. ')"]' ..
                '[!SetOption ' .. iName .. ' Y "(#*PanelY*# + ' .. relIconY .. ')"]' ..
                '[!SetOption ' .. iName .. ' W "' .. cachedIconSize .. '"]' ..
                '[!SetOption ' .. iName .. ' H "' .. cachedIconSize .. '"]' ..
                '[!SetOption ' .. lName .. ' X "(#*PanelX*# + ' .. relCenterX .. ')"]' ..
                '[!SetOption ' .. lName .. ' Y "(#*PanelY*# + ' .. relLabelY .. ')"]' ..
                '[!SetOption ' .. hName .. ' X "(#*PanelX*# + ' .. relBoxX .. ')"]' ..
                '[!SetOption ' .. hName .. ' Y "(#*PanelY*# + ' .. relBoxY .. ')"]' ..
                badgePart ..
                '[!ShowMeter ' .. iName .. '][!ShowMeter ' .. lName .. ']' ..
                (showHitboxes and ('[!ShowMeter ' .. hName .. ']') or ('[!HideMeter ' .. hName .. ']'))
        else
            local hideBadge = isMiss and ('[!HideMeter ' .. bName .. ']') or ''
            parts[#parts + 1] = '[!HideMeter ' .. iName .. '][!HideMeter ' .. lName .. '][!HideMeter ' .. hName .. ']' .. hideBadge
        end
    end

    if totalPages > 1 then
        local prevA = (currentPage > 0) and 235 or 85
        local nextA = (currentPage < (totalPages - 1)) and 235 or 85
        parts[#parts + 1] =
            '[!SetVariable PageText "' .. (currentPage + 1) .. ' / ' .. totalPages .. '"]' ..
            '[!SetVariable PagerPrevAlpha ' .. prevA .. ']' ..
            '[!SetVariable PagerNextAlpha ' .. nextA .. ']' ..
            '[!ShowMeterGroup PagerMeters]'
    else
        parts[#parts + 1] = '[!HideMeterGroup PagerMeters]'
    end

    return concat(parts)
end

local function BuildShowCurrentHitboxesBang()
    if totalPages <= 1 then
        return '[!ShowMeterGroup PanelHitboxes]'
    end
    local startIdx = currentPage * itemsPerPage
    local endIdx = min((cachedAppCount or 0) - 1, startIdx + itemsPerPage - 1)
    local parts = {}
    for k = 0, (cachedAppCount or 0) - 1 do
        local hName = 'AppHitbox_' .. k
        if k >= startIdx and k <= endIdx then
            parts[#parts + 1] = '[!ShowMeter ' .. hName .. ']'
        else
            parts[#parts + 1] = '[!HideMeter ' .. hName .. ']'
        end
    end
    return concat(parts)
end

function RestoreIcon(idx)
    if idx == nil or idx < 0 then return end
    local col, row = GetLocalCell(idx)

    local relIconX = cachedPadX + (col * cachedCellW) + floor(cachedCellW / 2) - floor(cachedIconSize / 2)
    local relIconY = cachedPadY + (row * cachedCellH)
    local relLabelY = relIconY + cachedLabelOffset

    local iconName = 'AppIcon_' .. idx
    local labelName = 'AppLabel_' .. idx

    local badgeBang = ''
    if cachedAppMissing and cachedAppMissing[idx] then
        local bName = 'AppMissingBadge_' .. idx
        badgeBang =
            '[!SetOption ' .. bName .. ' X "(#*PanelX*# + ' .. (relIconX + cachedBadgeOffX) .. ')"]' ..
            '[!SetOption ' .. bName .. ' Y "(#*PanelY*# + ' .. (relIconY - cachedBadgeOffY) .. ')"]' ..
            '[!UpdateMeter ' .. bName .. ']'
    end

    -- Use #*Var*# so Rainmeter keeps literal #PanelX#/#PanelY# while TransformationMatrix handles scaling
    SKIN:Bang(
        '[!SetOption ' .. iconName .. ' X "(#*PanelX*# + ' .. relIconX .. ')"]' ..
        '[!SetOption ' .. iconName .. ' Y "(#*PanelY*# + ' .. relIconY .. ')"]' ..
        '[!SetOption ' .. iconName .. ' W "' .. cachedIconSize .. '"]' ..
        '[!SetOption ' .. iconName .. ' H "' .. cachedIconSize .. '"]' ..
        '[!SetOption ' .. labelName .. ' Y "(#*PanelY*# + ' .. relLabelY .. ')"]' ..
        '[!SetOption ' .. labelName .. ' FontWeight "400"]' ..
        '[!SetOption ' .. labelName .. ' FontColor "' .. ((cachedAppMissing and cachedAppMissing[idx]) and '255,152,152,#*AnimAlpha*#' or '240,244,252,#*AnimAlpha*#') .. '"]' ..
        badgeBang ..
        '[!UpdateMeter ' .. iconName .. '][!UpdateMeter ' .. labelName .. ']'
    )
end

local function BuildIconLiftBang(idx, liftPx)
    if idx == nil or idx < 0 or idx == selectedIdx then return '' end
    local col, row = GetLocalCell(idx)
    local baseIconY = cachedPadY + (row * cachedCellH)
    local iconName = 'AppIcon_' .. idx
    local badgeBang = ''
    if cachedAppMissing and cachedAppMissing[idx] then
        local bName = 'AppMissingBadge_' .. idx
        badgeBang = '[!SetOption ' .. bName .. ' Y "(#*PanelY*# + ' .. (baseIconY - cachedBadgeOffY - liftPx) .. ')"][!UpdateMeter ' .. bName .. ']'
    end
    return '[!SetOption ' .. iconName .. ' Y "(#*PanelY*# + ' .. (baseIconY - liftPx) .. ')"][!UpdateMeter ' .. iconName .. ']' .. badgeBang
end

local function ClearLiftedIcon()
    if liftedIdx ~= nil and liftedIdx >= 0 then
        if liftedIdx ~= selectedIdx then
            RestoreIcon(liftedIdx)
        end
        liftedIdx = -1
        lastLiftPx = 0
    end
end

function ResetHover()
    ClearLiftedIcon()
    hoveredIdx = -1
    hoverAlpha = 0
    hoverTarget = 0
    lastHoverAlpha = 0
    SKIN:Bang('[!SetVariable HoverAlpha 0][!HideMeterGroup HoverMeters][!UpdateMeterGroup HoverMeters]')
end

function HoverApp(idx)
    if not isOpen or animState ~= "idle" then return end
    idx = tonumber(idx) or -1
    if idx < 0 or idx == selectedIdx or not IsIdxOnCurrentPage(idx) then
        if hoveredIdx >= 0 then UnhoverApp(hoveredIdx) end
        return
    end

    local style = GetHoverStyle()
    local meterName = GetActiveHoverMeter(style)

    local col, row = GetLocalCell(idx)
    local ps = cachedPopupScale or 1.0
    local boxPadX = max(2, floor(3 * ps + 0.5))
    local boxPadTop = max(3, floor(6 * ps + 0.5))
    local baseIconY = cachedPadY + (row * cachedCellH)
    local relCenterX = cachedPadX + (col * cachedCellW) + floor(cachedCellW / 2)
    local hoverW, hoverH = GetTileBoxSize(idx)
    local relBoxX = cachedPadX + (col * cachedCellW) + boxPadX
    local relBoxY = baseIconY - boxPadTop
    local spotR = floor((cachedIsCompact and 30 or 36) * ps + 0.5)
    local spotX = relCenterX - spotR
    local spotY = (baseIconY + floor(cachedIconSize / 2)) - spotR
    local liftW = cachedIconSize + max(4, floor(8 * ps + 0.5))
    local liftX = relCenterX - floor(liftW / 2)
    local liftY = baseIconY + cachedIconSize - max(3, floor(5 * ps + 0.5))

    local bangs = {}
    if hoveredIdx ~= idx or activeHoverMeter ~= meterName then
        if liftedIdx >= 0 and (liftedIdx ~= idx or style ~= 'IconLift') then
            ClearLiftedIcon()
        end
        if style == 'IconLift' and hoveredIdx ~= idx then
            hoverAlpha = 0.2
            lastHoverAlpha = -1
            liftedIdx = idx
            lastLiftPx = 0
        elseif style == 'IconLift' then
            liftedIdx = idx
        end
        hoveredIdx = idx
        activeHoverMeter = meterName
        bangs[#bangs + 1] =
            '[!HideMeterGroup HoverMeters]' ..
            '[!SetVariable HoverX ' .. relBoxX .. ']' ..
            '[!SetVariable HoverY ' .. relBoxY .. ']' ..
            '[!SetVariable HoverW ' .. hoverW .. ']' ..
            '[!SetVariable HoverH ' .. hoverH .. ']' ..
            '[!SetVariable HoverSpotX ' .. spotX .. ']' ..
            '[!SetVariable HoverSpotY ' .. spotY .. ']' ..
            '[!SetVariable HoverSpotR ' .. spotR .. ']' ..
            '[!SetVariable HoverLiftX ' .. liftX .. ']' ..
            '[!SetVariable HoverLiftY ' .. liftY .. ']' ..
            '[!SetVariable HoverLiftW ' .. liftW .. ']' ..
            '[!ShowMeter ' .. meterName .. '][!UpdateMeter ' .. meterName .. '][!Redraw]'
    end

    hoverTarget = 1
    hoverStartAlpha = hoverAlpha
    hoverStartTime = clock()
    bangs[#bangs + 1] = '[!SetOption MeasureToggle UpdateDivider 1][!UpdateMeasure MeasureToggle]'
    SKIN:Bang(concat(bangs))
end

function UnhoverApp(idx)
    idx = tonumber(idx) or -1
    if hoveredIdx ~= idx then return end

    hoverTarget = 0
    hoverStartAlpha = hoverAlpha
    hoverStartTime = clock()
    SKIN:Bang('[!SetOption MeasureToggle UpdateDivider 1][!UpdateMeasure MeasureToggle]')
end

local function BuildRestoreFocusDimBang()
    if not focusDimmed then return '' end
    focusDimmed = false
    if not cachedAppCount or cachedAppCount <= 0 then return '' end
    local parts = {}
    for k = 0, cachedAppCount - 1 do
        local iName = 'AppIcon_' .. k
        local lName = 'AppLabel_' .. k
        local isMiss = (cachedAppMissing and cachedAppMissing[k])
        local imgA = isMiss and '(Round(110 * #*AnimAlpha*# / 255))' or '#*AnimAlpha*#'
        local lblCol = isMiss and '255,152,152,#*AnimAlpha*#' or '240,244,252,#*AnimAlpha*#'
        parts[#parts + 1] =
            '[!SetOption ' .. iName .. ' ImageAlpha "' .. imgA .. '"]' ..
            '[!SetOption ' .. lName .. ' FontColor "' .. lblCol .. '"]' ..
            '[!SetOption ' .. lName .. ' FontEffectColor "0,0,0,(Round(115 * #*AnimAlpha*# / 255))"]' ..
            '[!UpdateMeter ' .. iName .. '][!UpdateMeter ' .. lName .. ']'
    end
    return concat(parts)
end

local function SwitchPage(targetPage)
    if not isOpen or animState ~= "idle" or totalPages <= 1 then return end
    if targetPage < 0 or targetPage >= totalPages or targetPage == currentPage then return end

    if selectedIdx >= 0 then
        RestoreIcon(selectedIdx)
        selectedIdx = -1
    end
    local restoreDim = BuildRestoreFocusDimBang()
    ClearLiftedIcon()
    hoveredIdx = -1
    hoverAlpha = 0
    hoverTarget = 0
    lastHoverAlpha = 0

    currentPage = targetPage
    local layoutBang = BuildPageLayoutBang(true)
    SKIN:Bang(
        restoreDim ..
        '[!SetVariable HoverAlpha 0][!HideMeterGroup SelectionMeters][!HideMeterGroup HoverMeters]' ..
        layoutBang ..
        '[!UpdateMeterGroup PanelContent][!UpdateMeterGroup PanelHitboxes][!UpdateMeterGroup PagerMeters][!Redraw]'
    )
end

function NextPage()
    SwitchPage(currentPage + 1)
end

function PrevPage()
    SwitchPage(currentPage - 1)
end

function SelectApp(idx)
    if not isOpen or animState ~= "idle" then return end
    idx = tonumber(idx) or -1
    if idx < 0 or not IsIdxOnCurrentPage(idx) then
        ClearSelection()
        return
    end

    if selectedIdx >= 0 and selectedIdx ~= idx then
        RestoreIcon(selectedIdx)
    end
    if liftedIdx >= 0 and liftedIdx ~= idx then
        ClearLiftedIcon()
    end

    selectedIdx = idx
    local selStyle = GetSelectionStyle()
    local selMeter = GetActiveSelectionMeter(selStyle)

    local col, row = GetLocalCell(idx)

    local ps = cachedPopupScale or 1.0
    local boxPadX = max(2, floor(3 * ps + 0.5))
    local boxPadTop = max(3, floor(6 * ps + 0.5))
    local relCenterX = cachedPadX + (col * cachedCellW) + floor(cachedCellW / 2)
    local baseIconX = relCenterX - floor(cachedIconSize / 2)
    local baseIconY = cachedPadY + (row * cachedCellH)
    local iconName = 'AppIcon_' .. idx
    local labelName = 'AppLabel_' .. idx
    local selW, selH = GetTileBoxSize(idx)
    local relBoxX = cachedPadX + (col * cachedCellW) + boxPadX
    local relBoxY = baseIconY - boxPadTop

    local grow3 = max(1, floor(3 * ps + 0.5))
    local grow2 = max(1, floor(2 * ps + 0.5))
    local grow1 = max(1, floor(1 * ps + 0.5))

    local expIconX = baseIconX - grow3
    local expIconY = baseIconY - grow3
    local expIconSize = cachedIconSize + (2 * grow3)
    local expLabelY = baseIconY + cachedLabelOffset + grow3

    if selStyle == 'ElevatedTile' then
        expIconX = baseIconX - grow2
        expIconY = baseIconY - max(2, floor(4 * ps + 0.5))
        expIconSize = cachedIconSize + (2 * grow2)
        expLabelY = baseIconY + cachedLabelOffset + grow1
    elseif selStyle == 'FocusedFrame' then
        expIconX = baseIconX - grow1
        expIconY = baseIconY - grow1
        expIconSize = cachedIconSize + (2 * grow1)
        expLabelY = baseIconY + cachedLabelOffset + grow1
    elseif selStyle == 'DoubleNeon' then
        expIconX = baseIconX - grow2
        expIconY = baseIconY - grow2
        expIconSize = cachedIconSize + (2 * grow2)
        expLabelY = baseIconY + cachedLabelOffset + grow2
    elseif selStyle == 'FinderPill' then
        expIconX = baseIconX - grow1
        expIconY = baseIconY - grow1
        expIconSize = cachedIconSize + (2 * grow1)
        expLabelY = baseIconY + cachedLabelOffset
    end

    local frameS = floor((cachedIsCompact and 46 or 52) * ps + 0.5)
    local frameX = relCenterX - floor(frameS / 2)
    local frameY = (baseIconY + floor(cachedIconSize / 2)) - floor(frameS / 2)

    local spotR = floor((cachedIsCompact and 32 or 38) * ps + 0.5)
    local spotX = relCenterX - spotR
    local spotY = (baseIconY + floor(cachedIconSize / 2)) - spotR

    local haloCY = boxPadTop + floor(cachedIconSize / 2)
    local haloR = floor((cachedIsCompact and 22 or 26) * ps + 0.5)
    local labelMeter = SKIN:GetMeter(labelName)
    local textLen = labelMeter and #(labelMeter:GetOption('Text') or '') or 12
    local maxPillW = cachedCellW - max(4, floor(8 * ps + 0.5))
    local pillW = maxPillW
    local pillH = floor(22 * ps + 0.5)
    if cachedIsCompact then
        if textLen <= 11 then
            pillW = min(maxPillW, max(floor(44 * ps + 0.5), floor((textLen * 7 + 16) * ps + 0.5)))
            pillH = floor(20 * ps + 0.5)
        else
            pillH = floor(34 * ps + 0.5)
        end
    else
        if textLen <= 13 then
            pillW = min(maxPillW, max(floor(48 * ps + 0.5), floor((textLen * 7 + 18) * ps + 0.5)))
            pillH = floor(21 * ps + 0.5)
        elseif textLen <= 26 then
            pillH = floor(35 * ps + 0.5)
        else
            pillH = floor(44 * ps + 0.5)
        end
    end
    local pillY = cachedLabelOffset + max(2, floor(4 * ps + 0.5))

    local bangs = {}
    if hoveredIdx == idx or liftedIdx == idx then
        hoveredIdx = -1
        liftedIdx = -1
        lastLiftPx = 0
        hoverAlpha = 0
        hoverTarget = 0
        lastHoverAlpha = 0
        bangs[#bangs + 1] = '[!SetVariable HoverAlpha 0][!HideMeterGroup HoverMeters][!UpdateMeterGroup HoverMeters]'
    end

    if selStyle == 'FocusDim' and cachedAppCount and cachedAppCount > 0 then
        focusDimmed = true
        for k = 0, cachedAppCount - 1 do
            local iN = 'AppIcon_' .. k
            local lN = 'AppLabel_' .. k
            local isMiss = (cachedAppMissing and cachedAppMissing[k])
            if k == idx then
                local selImgA = isMiss and '145' or '255'
                local selLblCol = isMiss and '255,168,168,255' or '255,255,255,255'
                bangs[#bangs + 1] =
                    '[!SetOption ' .. iN .. ' ImageAlpha "' .. selImgA .. '"]' ..
                    '[!SetOption ' .. lN .. ' FontColor "' .. selLblCol .. '"]' ..
                    '[!SetOption ' .. lN .. ' FontEffectColor "0,0,0,130"]'
            else
                local dimImgA = isMiss and '65' or '105'
                local dimLblCol = isMiss and '255,135,135,115' or '240,244,252,115'
                bangs[#bangs + 1] =
                    '[!SetOption ' .. iN .. ' ImageAlpha "' .. dimImgA .. '"]' ..
                    '[!SetOption ' .. lN .. ' FontColor "' .. dimLblCol .. '"]' ..
                    '[!SetOption ' .. lN .. ' FontEffectColor "0,0,0,65"]' ..
                    '[!UpdateMeter ' .. iN .. '][!UpdateMeter ' .. lN .. ']'
            end
        end
    elseif focusDimmed then
        bangs[#bangs + 1] = BuildRestoreFocusDimBang()
    end

    local selBadgeBang = ''
    if cachedAppMissing and cachedAppMissing[idx] then
        local bName = 'AppMissingBadge_' .. idx
        local selBadgeX = expIconX + max(0, cachedBadgeOffX + (expIconSize - cachedIconSize))
        local selBadgeY = expIconY - cachedBadgeOffY
        selBadgeBang =
            '[!SetOption ' .. bName .. ' X "(#*PanelX*# + ' .. selBadgeX .. ')"]' ..
            '[!SetOption ' .. bName .. ' Y "(#*PanelY*# + ' .. selBadgeY .. ')"]' ..
            '[!UpdateMeter ' .. bName .. ']'
    end

    bangs[#bangs + 1] =
        '[!HideMeterGroup SelectionMeters]' ..
        '[!SetOption ' .. iconName .. ' X "(#*PanelX*# + ' .. expIconX .. ')"]' ..
        '[!SetOption ' .. iconName .. ' Y "(#*PanelY*# + ' .. expIconY .. ')"]' ..
        '[!SetOption ' .. iconName .. ' W "' .. expIconSize .. '"]' ..
        '[!SetOption ' .. iconName .. ' H "' .. expIconSize .. '"]' ..
        '[!SetOption ' .. labelName .. ' Y "(#*PanelY*# + ' .. expLabelY .. ')"]' ..
        '[!SetOption ' .. labelName .. ' FontWeight "600"]' ..
        '[!SetOption ' .. labelName .. ' FontColor "' .. ((cachedAppMissing and cachedAppMissing[idx]) and '255,168,168,255' or '255,255,255,255') .. '"]' ..
        selBadgeBang ..
        '[!SetVariable SelX ' .. relBoxX .. ']' ..
        '[!SetVariable SelY ' .. relBoxY .. ']' ..
        '[!SetVariable SelW ' .. selW .. ']' ..
        '[!SetVariable SelH ' .. selH .. ']' ..
        '[!SetVariable SelFrameX ' .. frameX .. ']' ..
        '[!SetVariable SelFrameY ' .. frameY .. ']' ..
        '[!SetVariable SelFrameS ' .. frameS .. ']' ..
        '[!SetVariable SelSpotX ' .. spotX .. ']' ..
        '[!SetVariable SelSpotY ' .. spotY .. ']' ..
        '[!SetVariable SelSpotR ' .. spotR .. ']' ..
        '[!SetVariable SelHaloCY ' .. haloCY .. ']' ..
        '[!SetVariable SelHaloR ' .. haloR .. ']' ..
        '[!SetVariable SelPillW ' .. pillW .. ']' ..
        '[!SetVariable SelPillY ' .. pillY .. ']' ..
        '[!SetVariable SelPillH ' .. pillH .. ']' ..
        '[!ShowMeter ' .. selMeter .. ']' ..
        '[!UpdateMeter ' .. iconName .. '][!UpdateMeter ' .. labelName .. '][!UpdateMeter ' .. selMeter .. '][!Redraw]'

    SKIN:Bang(concat(bangs))
end

function ClearSelection()
    if selectedIdx >= 0 then
        RestoreIcon(selectedIdx)
        selectedIdx = -1
    end
    local restoreDim = BuildRestoreFocusDimBang()
    SKIN:Bang(restoreDim .. '[!HideMeterGroup SelectionMeters][!UpdateMeterGroup SelectionMeters][!Redraw]')
end

function ApplyAnimFrame(p, skipRedraw)
    local style = cachedStyle
    local inv = 1 - p
    local ease = 1 - (inv * inv * inv)

    local scale = 1
    local alpha = floor(255 * ease + 0.5)
    local shiftX = 0
    local shiftY = 0

    if style == 'ExpandCollapse' then
        scale = 0.20 + (0.80 * ease)
        shiftX = openLeft and floor((1 - scale) * (cachedPanelW - 38)) or floor((1 - scale) * 20)
        shiftY = openUp and floor((1 - scale) * cachedPanelH) or floor(-(1 - scale) * 28)
    elseif style == 'ElasticBounce' then
        local pm1 = p - 1
        local backEase = 1 + 2.4 * (pm1 * pm1 * pm1) + 1.4 * (pm1 * pm1)
        scale = 0.20 + (0.80 * backEase)
        if scale < 0.15 then scale = 0.15 end
        local a = p * 1.8
        alpha = (a >= 1) and 255 or floor(255 * a + 0.5)
        shiftX = openLeft and floor((1 - scale) * (cachedPanelW - 38)) or floor((1 - scale) * 20)
        shiftY = openUp and floor((1 - scale) * cachedPanelH) or floor(-(1 - scale) * 28)
    elseif style == 'SubtlePop' then
        scale = 0.88 + (0.12 * ease)
        local a = p * 1.5
        alpha = (a >= 1) and 255 or floor(255 * a + 0.5)
        shiftX = floor((1 - scale) * cachedPanelW * 0.5)
        shiftY = floor((1 - scale) * cachedPanelH * 0.5)
    elseif style == 'Settle' then
        scale = 1.06 - (0.06 * ease)
        shiftX = floor((1 - scale) * cachedPanelW * 0.5)
        shiftY = floor((1 - scale) * cachedPanelH * 0.5)
    elseif style == 'VerticalBounce' then
        local pm1 = p - 1
        local backEase = 1 + 2.7 * (pm1 * pm1 * pm1) + 1.7 * (pm1 * pm1)
        local dist = floor((1 - backEase) * 42)
        local a = p * 1.8
        alpha = (a >= 1) and 255 or floor(255 * a + 0.5)
        shiftY = openUp and dist or -dist
    elseif style == 'Snap' then
        local a = p * 2.0
        alpha = (a >= 1) and 255 or floor(255 * a + 0.5)
        local nudge = floor((1 - ease) * 10)
        shiftY = openUp and nudge or -nudge
    elseif style == 'Slide' then
        local dist = floor((1 - ease) * 75)
        shiftX = openLeft and dist or -floor(dist * 0.35)
        shiftY = openUp and dist or -dist
    elseif style == 'Fade' then
        alpha = floor(255 * p + 0.5)
    else -- 'None'
        alpha = (p >= 0.5) and 255 or 0
    end

    -- Clamp alpha and round scale to 3 decimals to avoid micro-updates
    if alpha < 0 then alpha = 0 elseif alpha > 255 then alpha = 255 end
    scale = floor(scale * 1000 + 0.5) / 1000

    -- Clamp every animation frame strictly inside both skin origin (>= 2) and active monitor work-area
    local curW = cachedPanelW * scale
    local curH = cachedPanelH * scale
    local leftX = cachedPanelX + shiftX
    local topY = cachedPanelY + shiftY

    if (leftX + curW) > cachedMaxLocalRight then
        leftX = floor(cachedMaxLocalRight - curW)
    end
    if leftX < cachedMinLocalX then
        leftX = cachedMinLocalX
    end
    shiftX = floor(leftX - cachedPanelX)

    if (topY + curH) > cachedMaxLocalBottom then
        topY = floor(cachedMaxLocalBottom - curH)
    end
    if topY < cachedMinLocalY then
        topY = cachedMinLocalY
    end
    shiftY = floor(topY - cachedPanelY)

    -- Shared 2D affine matrix around (cachedPanelX, cachedPanelY) for icons & text meters
    local tx = floor((cachedPanelX * (1 - scale) + shiftX) * 100 + 0.5) / 100
    local ty = floor((cachedPanelY * (1 - scale) + shiftY) * 100 + 0.5) / 100
    if abs(tx) < 0.005 then tx = 0 end
    if abs(ty) < 0.005 then ty = 0 end
    local matrix = scale .. ';0;0;' .. scale .. ';' .. tx .. ';' .. ty

    local bangs = {}
    if scale ~= lastScale then
        lastScale = scale
        bangs[#bangs + 1] = '[!SetVariable AnimScale ' .. scale .. ']'
    end
    if alpha ~= lastAlpha then
        lastAlpha = alpha
        bangs[#bangs + 1] = '[!SetVariable AnimAlpha ' .. alpha .. ']'
    end
    if shiftX ~= lastShiftX then
        lastShiftX = shiftX
        bangs[#bangs + 1] = '[!SetVariable AnimShiftX ' .. shiftX .. ']'
    end
    if shiftY ~= lastShiftY then
        lastShiftY = shiftY
        bangs[#bangs + 1] = '[!SetVariable AnimShiftY ' .. shiftY .. ']'
    end
    if matrix ~= lastMatrix then
        lastMatrix = matrix
        bangs[#bangs + 1] = '[!SetVariable PanelMatrix "' .. matrix .. '"]'
    end

    if #bangs > 0 then
        if skipRedraw then
            return concat(bangs)
        end
        if totalPages > 1 then
            bangs[#bangs + 1] = '[!UpdateMeterGroup PanelContent][!UpdateMeterGroup PagerMeters][!Redraw]'
        else
            bangs[#bangs + 1] = '[!UpdateMeterGroup PanelContent][!Redraw]'
        end
        SKIN:Bang(concat(bangs))
    end
    return ''
end

function Update()
    -- Debounced leave check for desktop folder hover state (stays accurate while open or animating)
    if folderLeaveDeadline and folderLeaveDeadline > 0 then
        if GetFolderLabelMode() ~= 'Hover' then
            folderLeaveDeadline = 0
            folderHoverActive = false
        elseif clock() >= folderLeaveDeadline then
            folderLeaveDeadline = 0
            folderHoverActive = false
            if not isOpen and animState == "idle" and (labelTarget ~= 0 or labelAlpha ~= 0) then
                labelTarget = 0
                labelStartAlpha = labelAlpha or 0
                labelStartTime = clock()
            end
        end
    end

    if animState ~= "idle" then
        local elapsed = clock() - animStartTime
        if animState == "opening" then
            local p = animStartProgress + (elapsed / OPEN_DURATION)
            if p >= 1 then
                animProgress = 1
                animState = "idle"
                local finalAnimBang = ApplyAnimFrame(1, true) or ''
                local hitBang = BuildShowCurrentHitboxesBang()
                local pagerUpdate = (totalPages > 1) and '[!UpdateMeterGroup PagerMeters]' or ''
                local nextDiv = (folderLeaveDeadline and folderLeaveDeadline > 0) and 1 or -1
                SKIN:Bang(
                    finalAnimBang ..
                    hitBang ..
                    '[!UpdateMeterGroup PanelContent][!UpdateMeterGroup PanelHitboxes]' .. pagerUpdate ..
                    '[!SetOption MeasureToggle UpdateDivider ' .. nextDiv .. '][!UpdateMeasure MeasureToggle][!Redraw]'
                )
                return
            end
            animProgress = p
            ApplyAnimFrame(p, false)
        elseif animState == "closing" then
            local p = animStartProgress - (elapsed / CLOSE_DURATION)
            if p <= 0 then
                animProgress = 0
                animState = "idle"
                FinishClose()
                return
            end
            animProgress = p
            ApplyAnimFrame(p, false)
        end
        return
    end

    -- Smooth hover fades when panel is idle (shortcut hover + desktop folder hover label)
    local hoverBusy = (hoverAlpha ~= hoverTarget)
    local labelBusy = (not isOpen and labelAlpha ~= labelTarget and GetFolderLabelMode() == 'Hover')
    local leavePending = (folderLeaveDeadline ~= nil and folderLeaveDeadline > 0)

    if hoverBusy or labelBusy or leavePending then
        local bangs = {}
        local needRedraw = false

        if hoverBusy then
            local elapsed = clock() - hoverStartTime
            local nextAlpha = hoverTarget
            if hoverTarget > hoverStartAlpha then
                local t = min(1, elapsed / HOVER_IN_DURATION)
                local inv = 1 - t
                nextAlpha = hoverStartAlpha + (1 - hoverStartAlpha) * (1 - inv * inv)
            else
                local t = min(1, elapsed / HOVER_OUT_DURATION)
                nextAlpha = hoverStartAlpha * (1 - t)
            end

            hoverAlpha = floor(nextAlpha * 1000 + 0.5) / 1000
            if abs(hoverAlpha - hoverTarget) < 0.01 then
                hoverAlpha = hoverTarget
            end

            local style = GetHoverStyle()
            local meterName = GetActiveHoverMeter(style)
            activeHoverMeter = meterName

            if hoverAlpha ~= lastHoverAlpha then
                lastHoverAlpha = hoverAlpha
                bangs[#bangs + 1] = '[!SetVariable HoverAlpha ' .. hoverAlpha .. ']'
                if style == 'IconLift' and liftedIdx >= 0 and liftedIdx ~= selectedIdx then
                    local liftPx = floor(4 * (cachedPopupScale or 1.0) * hoverAlpha + 0.5)
                    if liftPx ~= lastLiftPx then
                        lastLiftPx = liftPx
                        bangs[#bangs + 1] = BuildIconLiftBang(liftedIdx, liftPx)
                    end
                end
                bangs[#bangs + 1] = '[!UpdateMeter ' .. meterName .. ']'
                needRedraw = true
            end

            if hoverAlpha == hoverTarget and hoverTarget == 0 then
                if liftedIdx >= 0 and liftedIdx ~= selectedIdx then
                    bangs[#bangs + 1] = BuildIconLiftBang(liftedIdx, 0)
                end
                liftedIdx = -1
                lastLiftPx = 0
                hoveredIdx = -1
                bangs[#bangs + 1] = '[!HideMeterGroup HoverMeters][!UpdateMeter ' .. meterName .. ']'
                needRedraw = true
            end
        end

        if labelBusy then
            local lElapsed = clock() - labelStartTime
            local lNext = labelTarget
            if labelTarget > labelStartAlpha then
                local t = min(1, lElapsed / HOVER_IN_DURATION)
                local inv = 1 - t
                lNext = labelStartAlpha + (1 - labelStartAlpha) * (1 - inv * inv)
            else
                local t = min(1, lElapsed / HOVER_OUT_DURATION)
                lNext = labelStartAlpha * (1 - t)
            end

            labelAlpha = floor(lNext * 1000 + 0.5) / 1000
            if abs(labelAlpha - labelTarget) < 0.01 then
                labelAlpha = labelTarget
            end

            local a255 = floor(255 * labelAlpha + 0.5)
            if a255 ~= lastLabelAlpha then
                lastLabelAlpha = a255
                bangs[#bangs + 1] = '[!SetVariable FolderLabelAlpha ' .. a255 .. '][!UpdateMeter FolderLabel]'
                needRedraw = true
            end
        end

        if hoverAlpha == hoverTarget and (isOpen or labelAlpha == labelTarget or GetFolderLabelMode() ~= 'Hover') and (not folderLeaveDeadline or folderLeaveDeadline <= 0) then
            bangs[#bangs + 1] = '[!SetOption MeasureToggle UpdateDivider -1][!UpdateMeasure MeasureToggle]'
        end

        if needRedraw then
            bangs[#bangs + 1] = '[!Redraw]'
        end

        if #bangs > 0 then
            SKIN:Bang(concat(bangs))
        end
    else
        SKIN:Bang('[!SetOption MeasureToggle UpdateDivider -1][!UpdateMeasure MeasureToggle]')
    end
end

local function Sign(v)
    if v > 4 then return 1 elseif v < -4 then return -1 else return 0 end
end

local function SnapScale(s)
    if s < 0.4 or s > 2.6 then return 1.0 end
    if abs(s - 1.0) <= 0.03 then return 1.0 end
    return s
end

local function EnumerateRainmeterMonitors()
    local primSX = tonumber(SKIN:ReplaceVariables('#SCREENAREAX#')) or 0
    local primSY = tonumber(SKIN:ReplaceVariables('#SCREENAREAY#')) or 0
    local primSW = tonumber(SKIN:ReplaceVariables('#SCREENAREAWIDTH#')) or 1920
    local primSH = tonumber(SKIN:ReplaceVariables('#SCREENAREAHEIGHT#')) or 1080
    local primWX = tonumber(SKIN:ReplaceVariables('#WORKAREAX#')) or primSX
    local primWY = tonumber(SKIN:ReplaceVariables('#WORKAREAY#')) or primSY
    local primWW = tonumber(SKIN:ReplaceVariables('#WORKAREAWIDTH#')) or primSW
    local primWH = tonumber(SKIN:ReplaceVariables('#WORKAREAHEIGHT#')) or primSH

    local list = {}
    local primaryRm = nil

    for i = 1, MAX_MONITORS do
        local sw = tonumber(SKIN:ReplaceVariables('#SCREENAREAWIDTH@' .. i .. '#'))
        local sh = tonumber(SKIN:ReplaceVariables('#SCREENAREAHEIGHT@' .. i .. '#'))
        if not sw or not sh or sw <= 0 or sh <= 0 then
            break
        end
        local sx = tonumber(SKIN:ReplaceVariables('#SCREENAREAX@' .. i .. '#')) or 0
        local sy = tonumber(SKIN:ReplaceVariables('#SCREENAREAY@' .. i .. '#')) or 0
        local wx = tonumber(SKIN:ReplaceVariables('#WORKAREAX@' .. i .. '#')) or sx
        local wy = tonumber(SKIN:ReplaceVariables('#WORKAREAY@' .. i .. '#')) or sy
        local ww = tonumber(SKIN:ReplaceVariables('#WORKAREAWIDTH@' .. i .. '#')) or sw
        local wh = tonumber(SKIN:ReplaceVariables('#WORKAREAHEIGHT@' .. i .. '#')) or sh

        local isPrimary = (sx == primSX and sy == primSY and sw == primSW and sh == primSH)
        local mon = {
            idx = i,
            sx = sx, sy = sy, sw = sw, sh = sh,
            wx = wx, wy = wy, ww = ww, wh = wh,
            isPrimary = isPrimary,
            dpi = 96,
            effScaleX = 1.0,
            effScaleY = 1.0
        }
        list[#list + 1] = mon
        if isPrimary then primaryRm = mon end
    end

    if #list == 0 then
        local fallback = {
            idx = 1,
            sx = primSX, sy = primSY, sw = primSW, sh = primSH,
            wx = primWX, wy = primWY, ww = primWW, wh = primWH,
            isPrimary = true,
            dpi = 96,
            effScaleX = 1.0,
            effScaleY = 1.0
        }
        list[1] = fallback
        primaryRm = fallback
    elseif not primaryRm then
        primaryRm = list[1]
        primaryRm.isPrimary = true
    end

    -- Enrich each live Rainmeter monitor with true per-monitor DPI scaling from MonitorMetrics.lua
    local mm = monitorMetrics
    if mm and type(mm.monitors) == 'table' and #mm.monitors == #list then
        local physMons = mm.monitors
        local primaryPhys = nil
        for _, pm in ipairs(physMons) do
            if pm.isPrimary then primaryPhys = pm; break end
        end
        if not primaryPhys then primaryPhys = physMons[1] end

        local primaryDpi = (mm.primaryDpi and mm.primaryDpi > 0) and mm.primaryDpi or (primaryPhys.dpi or 96)
        local awareness = mm.rainmeterDpiAwareness
        if awareness == nil or awareness < 0 then
            -- Infer Rainmeter's active DPI awareness from primary monitor ratio
            if primaryPhys.sw and primaryPhys.sw > 0 then
                local pRatio = primaryRm.sw / primaryPhys.sw
                if primaryDpi > 96 and abs(pRatio - (96 / primaryDpi)) <= 0.04 then
                    awareness = 0 -- DPI unaware
                else
                    awareness = 1 -- System DPI aware
                end
            else
                awareness = 1
            end
        end

        local usedPhys = {}
        local matched = {}

        -- Match primary monitor first
        for pIdx, pm in ipairs(physMons) do
            if pm == primaryPhys then
                usedPhys[pIdx] = true
                matched[primaryRm.idx] = pm
                break
            end
        end

        -- Match remaining monitors by exact geometry, aspect ratio, and relative screen quadrant
        for _, rm in ipairs(list) do
            if not matched[rm.idx] then
                local bestIdx = nil
                local bestScore = 1e18
                local rmAspect = rm.sw / rm.sh
                local rmDirX = Sign(rm.sx - primaryRm.sx)
                local rmDirY = Sign(rm.sy - primaryRm.sy)

                for pIdx, pm in ipairs(physMons) do
                    if not usedPhys[pIdx] and pm.sw and pm.sh and pm.sw > 0 and pm.sh > 0 then
                        local score = 0
                        if rm.sx == pm.sx and rm.sy == pm.sy and rm.sw == pm.sw and rm.sh == pm.sh then
                            score = -1000
                        else
                            local pmAspect = pm.sw / pm.sh
                            score = abs(rmAspect - pmAspect) * 100
                            if Sign(pm.sx - primaryPhys.sx) ~= rmDirX then score = score + 50 end
                            if Sign(pm.sy - primaryPhys.sy) ~= rmDirY then score = score + 50 end
                            local rmRelX = (rm.sx - primaryRm.sx) / max(1, primaryRm.sw)
                            local pmRelX = (pm.sx - primaryPhys.sx) / max(1, primaryPhys.sw)
                            local rmRelY = (rm.sy - primaryRm.sy) / max(1, primaryRm.sh)
                            local pmRelY = (pm.sy - primaryPhys.sy) / max(1, primaryPhys.sh)
                            score = score + (abs(rmRelX - pmRelX) + abs(rmRelY - pmRelY)) * 10
                            -- Prefer monitors whose width ratio matches a valid DPI scale ratio
                            local wRatio = rm.sw / pm.sw
                            local minRatioErr = min(
                                abs(wRatio - 1.0),
                                abs(wRatio - (96 / (pm.dpi or 96))),
                                abs(wRatio - (primaryDpi / (pm.dpi or 96)))
                            )
                            score = score + minRatioErr * 40
                        end
                        if score < bestScore then
                            bestScore = score
                            bestIdx = pIdx
                        end
                    end
                end

                if bestIdx then
                    usedPhys[bestIdx] = true
                    matched[rm.idx] = physMons[bestIdx]
                end
            end
        end

        -- Compute exact skin-pixel to Rainmeter-work-area coordinate scale per monitor:
        --   effScale = dwmWindowScale * (rmScreenSize / physScreenSize)
        for _, rm in ipairs(list) do
            local pm = matched[rm.idx]
            if pm and pm.sw and pm.sh and pm.sw > 0 and pm.sh > 0 then
                local monDpi = (pm.dpi and pm.dpi > 0) and pm.dpi or 96
                rm.dpi = monDpi
                local dwmScale = 1.0
                if awareness == 0 then
                    dwmScale = monDpi / 96.0
                elseif awareness == 1 then
                    dwmScale = monDpi / primaryDpi
                else
                    dwmScale = 1.0 -- Per-monitor DPI aware: no DWM bitmap scaling
                end
                rm.effScaleX = SnapScale(dwmScale * (rm.sw / pm.sw))
                rm.effScaleY = SnapScale(dwmScale * (rm.sh / pm.sh))
            end
        end
    end

    return list
end

local function ResolveMonitorForFolder(origX, origY, monitors, fm)
    if origX == nil or origY == nil then
        return monitors[1]
    end
    local iconCX = (fm and fm.centerX) or ICON_CENTER_X
    local iconCY = (fm and fm.centerY) or ICON_CENTER_Y

    -- Pass 1: Strict half-open work-area containment of visible folder icon center
    for _, m in ipairs(monitors) do
        local ax = origX + (iconCX * m.effScaleX)
        local ay = origY + (iconCY * m.effScaleY)
        if ax >= m.wx and ax < (m.wx + m.ww) and ay >= m.wy and ay < (m.wy + m.wh) then
            return m
        end
    end

    -- Pass 2: Strict half-open full screen-area containment (catches folders near/over taskbar)
    for _, m in ipairs(monitors) do
        local ax = origX + (iconCX * m.effScaleX)
        local ay = origY + (iconCY * m.effScaleY)
        if ax >= m.sx and ax < (m.sx + m.sw) and ay >= m.sy and ay < (m.sy + m.sh) then
            return m
        end
    end

    -- Pass 3: Nearest monitor by squared Euclidean distance (never snaps to primary by accident)
    local best = monitors[1]
    local bestDistSq = 1e30
    for _, m in ipairs(monitors) do
        local ax = origX + (iconCX * m.effScaleX)
        local ay = origY + (iconCY * m.effScaleY)
        local cx = min(max(ax, m.sx), m.sx + m.sw)
        local cy = min(max(ay, m.sy), m.sy + m.sh)
        local dx = ax - cx
        local dy = ay - cy
        local distSq = (dx * dx) + (dy * dy)
        if distSq < bestDistSq then
            bestDistSq = distSq
            best = m
        end
    end
    return best
end

local function GetSharedSeams(activeMon, monitors)
    local seamL, seamR, seamT, seamB = false, false, false, false
    local aL, aR = activeMon.sx, activeMon.sx + activeMon.sw
    local aT, aB = activeMon.sy, activeMon.sy + activeMon.sh

    for _, other in ipairs(monitors) do
        if other ~= activeMon then
            local oL, oR = other.sx, other.sx + other.sw
            local oT, oB = other.sy, other.sy + other.sh
            local overlapY = (min(aB, oB) - max(aT, oT)) > 0
            local overlapX = (min(aR, oR) - max(aL, oL)) > 0

            if overlapY and abs(oR - aL) <= 10 then seamL = true end
            if overlapY and abs(oL - aR) <= 10 then seamR = true end
            if overlapX and abs(oB - aT) <= 10 then seamT = true end
            if overlapX and abs(oT - aB) <= 10 then seamB = true end
        end
    end
    return seamL, seamR, seamT, seamB
end

local function GetAnimationOverhang(style, panelW, panelH, isOpenLeft)
    -- Base headroom for [PanelGlow] outer drop-shadow halo + [PanelBackground] Padding=2,2,2,2
    local overL, overR, overT, overB = GLOW_PAD_L, GLOW_PAD_R, GLOW_PAD_T, GLOW_PAD_B
    if style == 'ElasticBounce' then
        -- Peak scale ~1.057x; expands rightward when openLeft=false, leftward when openLeft=true
        local extraW = ceil(panelW * 0.058)
        local extraH = ceil(panelH * 0.058)
        if isOpenLeft then
            overL = overL + extraW
            overR = overR + 4
        else
            overL = overL + 3
            overR = overR + extraW
        end
        overT = overT + extraH
        overB = overB + extraH
    elseif style == 'Settle' then
        -- Starts at 1.06x centered -> 3% per side
        local extraW = ceil(panelW * 0.032)
        local extraH = ceil(panelH * 0.032)
        overL = overL + extraW
        overR = overR + extraW
        overT = overT + extraH
        overB = overB + extraH
    elseif style == 'VerticalBounce' then
        -- Peak vertical bounce overshoot ~4.2px + margin
        overT = overT + 8
        overB = overB + 8
    end
    return overL, overR, overT, overB
end

function SetFolderSizeScale(newScale)
    local nextFs = tonumber(newScale)
    if not nextFs then return end
    if nextFs < 0.5 then nextFs = 0.5 elseif nextFs > 2.0 then nextFs = 2.0 end
    nextFs = floor(nextFs * 100 + 0.5) / 100

    local oldFs = tonumber(SKIN:GetVariable('FolderSizeScale')) or 1.0
    if oldFs < 0.5 then oldFs = 0.5 elseif oldFs > 2.0 then oldFs = 2.0 end

    -- Capture the true closed coordinate BEFORE closing an open/shifted popup
    local curX, curY = nil, nil
    if (isOpen or pendingRestore or didMove) and savedOrigX ~= nil and savedOrigY ~= nil then
        curX, curY = savedOrigX, savedOrigY
        sizeAnchorCX = nil
        sizeAnchorCY = nil
        lastAnchoredSkinX = nil
        lastAnchoredSkinY = nil
        ClosePanelInstant()
    else
        if isOpen or pendingRestore then
            ClosePanelInstant()
        end
        curX = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGX#'))
        curY = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGY#'))
    end

    folderHoverActive = false
    folderLeaveDeadline = 0
    local lblBang = ''
    if GetFolderLabelMode() == 'Hover' then
        labelAlpha = 0
        labelTarget = 0
        lastLabelAlpha = 0
        lblBang = '[!SetVariable FolderLabelAlpha 0]'
    elseif GetFolderLabelMode() == 'Hidden' then
        labelAlpha = 0
        labelTarget = 0
        lastLabelAlpha = 0
        lblBang = '[!SetVariable FolderLabelHidden 1][!SetVariable FolderLabelAlpha 0][!HideMeter FolderLabel]'
    end

    local moveBang = ''
    if curX ~= nil and curY ~= nil then
        local oldFm = GetFolderMetrics(oldFs)
        local newFm = GetFolderMetrics(nextFs)
        local monitors = EnumerateRainmeterMonitors()
        local activeMon = ResolveMonitorForFolder(curX, curY, monitors, oldFm)
        local effScaleX = (activeMon and activeMon.effScaleX) or 1.0
        local effScaleY = (activeMon and activeMon.effScaleY) or 1.0

        if sizeAnchorCX == nil or lastAnchoredSkinX == nil or abs(curX - lastAnchoredSkinX) > 2 or abs(curY - lastAnchoredSkinY) > 2 then
            sizeAnchorCX = curX + (oldFm.centerX * effScaleX)
            sizeAnchorCY = curY + (oldFm.iconCenterY * effScaleY)
        end

        local targetX = floor(sizeAnchorCX - (newFm.centerX * effScaleX) + 0.5)
        local targetY = floor(sizeAnchorCY - (newFm.iconCenterY * effScaleY) + 0.5)

        if activeMon then
            local iconLeft_s = newFm.iconX * effScaleX
            local iconRight_s = (newFm.iconX + newFm.sq) * effScaleX
            local iconTop_s = newFm.iconY * effScaleY
            local iconBottom_s = (newFm.iconY + newFm.sq) * effScaleY
            local minX = floor(activeMon.wx + 4 - iconLeft_s + 0.5)
            local maxX = floor(activeMon.wx + activeMon.ww - 4 - iconRight_s)
            local minY = floor(activeMon.wy + 4 - iconTop_s + 0.5)
            local maxY = floor(activeMon.wy + activeMon.wh - 4 - iconBottom_s)
            if maxX >= minX then
                if targetX < minX then targetX = minX elseif targetX > maxX then targetX = maxX end
            end
            if maxY >= minY then
                if targetY < minY then targetY = minY elseif targetY > maxY then targetY = maxY end
            end
        end

        lastAnchoredSkinX = targetX
        lastAnchoredSkinY = targetY
        savedOrigX = targetX
        savedOrigY = targetY
        ClearShiftGuard()
        moveBang = '[!KeepOnScreen 0][!Move ' .. targetX .. ' ' .. targetY .. ']'
    end

    local hideMove = (moveBang ~= '' and curX ~= nil and (lastAnchoredSkinX ~= curX or lastAnchoredSkinY ~= curY))
    SKIN:Bang(
        (hideMove and '[!SetTransparency 0]' or '') ..
        '[!KeepOnScreen 0]' ..
        '[!SetVariable FolderSizeScale ' .. nextFs .. ']' ..
        lblBang ..
        '[!UpdateMeter *][!Redraw]' ..
        moveBang ..
        (hideMove and '[!SetTransparency 255]' or '')
    )
end

function OpenPanel()
    if isOpen and animState ~= "closing" then return end
    if selectedIdx >= 0 then
        RestoreIcon(selectedIdx)
        selectedIdx = -1
    end
    if focusDimmed then
        SKIN:Bang(BuildRestoreFocusDimBang())
    end
    ClearLiftedIcon()

    cachedStyle = (SKIN:GetVariable('AnimStyle') or 'ExpandCollapse'):gsub('%s+', '')

    local skinX = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGX#'))
    local skinY = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGY#'))

    if pendingRestore then
        pendingRestore = false
        skinX = savedOrigX or skinX
        skinY = savedOrigY or skinY
    end

    if not isOpen then
        savedOrigX = skinX
        savedOrigY = skinY
        didMove = false
    end

    local fm = GetFolderMetrics()
    local defPanelX = fm.defaultPanelX
    local defPanelY = fm.defaultPanelY

    local monitors = EnumerateRainmeterMonitors()
    local activeMon = ResolveMonitorForFolder(savedOrigX, savedOrigY, monitors, fm)
    local workX, workY = activeMon.wx, activeMon.wy
    local rightEdge = workX + activeMon.ww
    local bottomEdge = workY + activeMon.wh
    local effScaleX = activeMon.effScaleX
    local effScaleY = activeMon.effScaleY
    local dpiScale = (activeMon.dpi or 96) / 96.0

    local seamL, seamR, seamT, seamB = GetSharedSeams(activeMon, monitors)
    local baseMargin = max(6, floor(6 * dpiScale + 0.5))
    local seamGuard = ceil(dpiScale * 2)
    local marginL = baseMargin + (seamL and seamGuard or 0)
    local marginR = baseMargin + (seamR and seamGuard or 0)
    local marginT = baseMargin + (seamT and seamGuard or 0)
    local marginB = baseMargin + (seamB and seamGuard or 0)

    -- Resolve layout mode: Paginated Grid (3x3 / 4x4 / 5x5 + monitor height cap) vs Free Layout (show all shortcuts)
    local gridPagVar = tonumber(SKIN:GetVariable('GridPagination'))
    local paginationEnabled = (gridPagVar ~= nil) and (gridPagVar ~= 0) or (gridPagVar == nil and cachedPaginationEnabled)

    local ps = cachedPopupScale or 1.0
    local pagerBarW = max(96, floor(116 * ps + 0.5))
    local pagerBarH = max(20, floor(24 * ps + 0.5))
    local pagerBarR = floor(pagerBarH / 2 + 0.5)
    local pagerH = pagerBarH + max(6, floor(8 * ps + 0.5))
    local totalRows = max(1, ceil(max(1, cachedAppCount) / cachedCols))
    local fullPanelH = cachedPadY + (totalRows * cachedCellH) + cachedBottomPad
    local pagerY = 0

    if not paginationEnabled then
        -- Free Layout: display every shortcut without pagination or pager bar
        rowsPerPage = totalRows
        itemsPerPage = max(1, cachedAppCount)
        totalPages = 1
        currentPage = 0
        cachedPanelH = fullPanelH
        isPaginated = false
    else
        local frameMaxRows = max(1, cachedMaxRows or cachedCols)
        local frameRows = min(totalRows, frameMaxRows)
        local framePanelH = cachedPadY + (frameRows * cachedCellH) + cachedBottomPad
        local baseOverL, baseOverR, baseOverT, baseOverB = GetAnimationOverhang(cachedStyle, cachedPanelW, framePanelH)
        local availLocalH = floor((activeMon.wh - marginT - marginB) / effScaleY) - baseOverT - baseOverB - 4

        local exceedsFrame = (cachedAppCount > (cachedCols * frameMaxRows))
        local exceedsMonitor = (framePanelH > availLocalH and cachedAppCount > cachedCols)

        if exceedsFrame or exceedsMonitor then
            local monitorMaxRows = max(1, floor((availLocalH - cachedPadY - cachedBottomPad - pagerH) / cachedCellH))
            local pageRows = min(frameMaxRows, monitorMaxRows)
            if pageRows < totalRows then
                rowsPerPage = pageRows
                itemsPerPage = rowsPerPage * cachedCols
                totalPages = max(1, ceil(cachedAppCount / itemsPerPage))
                currentPage = 0
                local bottomGap = max(8, floor(cachedBottomPad * 0.6))
                cachedPanelH = cachedPadY + (rowsPerPage * cachedCellH) + pagerH + bottomGap
                pagerY = cachedPadY + (rowsPerPage * cachedCellH) + floor(pagerH * 0.5)
                isPaginated = true
            else
                rowsPerPage = totalRows
                itemsPerPage = max(1, cachedAppCount)
                totalPages = 1
                currentPage = 0
                cachedPanelH = framePanelH
                isPaginated = false
            end
        else
            rowsPerPage = totalRows
            itemsPerPage = max(1, cachedAppCount)
            totalPages = 1
            currentPage = 0
            cachedPanelH = framePanelH
            isPaginated = false
        end
    end

    local overL, overR, overT, overB = GetAnimationOverhang(cachedStyle, cachedPanelW, cachedPanelH)

    isOpen = true
    local newSkinX = savedOrigX
    local newSkinY = savedOrigY
    local iconOffsetX = 0
    local iconOffsetY = 0
    local panelX = defPanelX
    local panelY = defPanelY

    openLeft = false
    openUp = false

    if savedOrigX ~= nil and savedOrigY ~= nil then
        -- Footprint of popup and animation overhang in Rainmeter's monitor coordinate space
        local popupW_s = cachedPanelW * effScaleX
        local popupH_s = cachedPanelH * effScaleY
        local overL_s = overL * effScaleX
        local overR_s = overR * effScaleX
        local overT_s = overT * effScaleY
        local overB_s = overB * effScaleY

        local minPopupX_s = workX + marginL + overL_s
        local maxPopupX_s = rightEdge - marginR - popupW_s - overR_s
        if maxPopupX_s < minPopupX_s then maxPopupX_s = minPopupX_s end

        local minPopupY_s = workY + marginT + overT_s
        local maxPopupY_s = bottomEdge - marginB - popupH_s - overB_s
        if maxPopupY_s < minPopupY_s then maxPopupY_s = minPopupY_s end

        -- Horizontal edge resolution (both right and left monitor boundaries)
        local defaultPopupX_s = savedOrigX + (defPanelX * effScaleX)
        local desiredPopupX_s = defaultPopupX_s
        if defaultPopupX_s > maxPopupX_s then
            openLeft = true
            desiredPopupX_s = savedOrigX + ((fm.rightEdge - cachedPanelW) * effScaleX)
            desiredPopupX_s = max(minPopupX_s, min(desiredPopupX_s, maxPopupX_s))
        elseif defaultPopupX_s < minPopupX_s then
            desiredPopupX_s = minPopupX_s
        end

        -- Vertical edge resolution (both bottom/taskbar and top monitor boundaries)
        local showStackDeck = (tonumber(SKIN:GetVariable('ShowStackDeck')) == 1)
        local topGapY = showStackDeck and 0 or fm.topGapY
        local defaultPopupY_s = savedOrigY + (defPanelY * effScaleY)
        local desiredPopupY_s = defaultPopupY_s
        if defaultPopupY_s > maxPopupY_s then
            openUp = true
            desiredPopupY_s = savedOrigY + ((topGapY - cachedPanelH) * effScaleY)
            desiredPopupY_s = max(minPopupY_s, min(desiredPopupY_s, maxPopupY_s))
        elseif defaultPopupY_s < minPopupY_s then
            desiredPopupY_s = minPopupY_s
        end

        -- Recompute directional overhang once openLeft is known so normal folders stay at iconOffsetX = 0
        overL, overR, overT, overB = GetAnimationOverhang(cachedStyle, cachedPanelW, cachedPanelH, openLeft)

        -- Solve (newSkinX, iconOffsetX, panelX) keeping iconOffsetX >= 0 and icon pixel-locked
        local minLocalPanelX = max(defPanelX, overL + 2)
        local candSkinX = floor(desiredPopupX_s - (minLocalPanelX * effScaleX) + 0.5)
        if candSkinX < savedOrigX then
            iconOffsetX = ceil((savedOrigX - candSkinX) / effScaleX)
            newSkinX = floor(savedOrigX - (iconOffsetX * effScaleX) + 0.5)
            panelX = max(minLocalPanelX, floor((desiredPopupX_s - newSkinX) / effScaleX + 0.5))
        else
            newSkinX = savedOrigX
            iconOffsetX = 0
            panelX = max(minLocalPanelX, floor((desiredPopupX_s - newSkinX) / effScaleX + 0.5))
        end

        -- Solve (newSkinY, iconOffsetY, panelY) keeping iconOffsetY >= 0 and icon pixel-locked
        local minLocalPanelY = max(GLOW_PAD_T + 2, overT + 2)
        if openUp then
            local candSkinY = floor(desiredPopupY_s - (minLocalPanelY * effScaleY) + 0.5)
            if candSkinY < savedOrigY then
                iconOffsetY = ceil((savedOrigY - candSkinY) / effScaleY)
                newSkinY = floor(savedOrigY - (iconOffsetY * effScaleY) + 0.5)
                panelY = max(minLocalPanelY, floor((desiredPopupY_s - newSkinY) / effScaleY + 0.5))
            else
                newSkinY = savedOrigY
                iconOffsetY = 0
                panelY = max(minLocalPanelY, floor((desiredPopupY_s - newSkinY) / effScaleY + 0.5))
            end
        else
            newSkinY = savedOrigY
            iconOffsetY = 0
            panelY = max(defPanelY, floor((desiredPopupY_s - newSkinY) / effScaleY + 0.5))
        end

        -- Precompute skin-local monitor clamp limits including [PanelGlow] outer halo headroom
        cachedMinLocalX = max(GLOW_PAD_L, ceil((workX + marginL - newSkinX) / effScaleX + GLOW_PAD_L))
        cachedMaxLocalRight = floor((rightEdge - marginR - newSkinX) / effScaleX - GLOW_PAD_R)
        cachedMinLocalY = max(GLOW_PAD_T, ceil((workY + marginT - newSkinY) / effScaleY + GLOW_PAD_T))
        cachedMaxLocalBottom = floor((bottomEdge - marginB - newSkinY) / effScaleY - GLOW_PAD_B)
    else
        cachedMinLocalX = GLOW_PAD_L
        cachedMaxLocalRight = 99999
        cachedMinLocalY = GLOW_PAD_T
        cachedMaxLocalBottom = 99999
    end

    cachedPanelX = panelX
    cachedPanelY = panelY

    local labelOpenBang = ''
    if GetFolderLabelMode() == 'Hover' then
        folderLeaveDeadline = 0
        labelAlpha = 1
        labelTarget = 1
        lastLabelAlpha = 255
        labelOpenBang = '[!SetVariable FolderLabelAlpha 255][!UpdateMeter FolderLabel]'
    end

    local setupBang =
        labelOpenBang ..
        '[!SetVariable IsOpen 1]' ..
        '[!KeepOnScreen 0][!Draggable 0]' ..
        '[!SetVariable PanelHeight ' .. cachedPanelH .. ']' ..
        '[!SetVariable PagerY ' .. pagerY .. ']' ..
        '[!SetVariable PagerBarW ' .. pagerBarW .. ']' ..
        '[!SetVariable PagerBarH ' .. pagerBarH .. ']' ..
        '[!SetVariable PagerBarR ' .. pagerBarR .. ']' ..
        '[!SetVariable IconOffsetX ' .. iconOffsetX .. ']' ..
        '[!SetVariable IconOffsetY ' .. iconOffsetY .. ']' ..
        '[!SetVariable PanelX ' .. panelX .. ']' ..
        '[!SetVariable PanelY ' .. panelY .. ']' ..
        '[!ShowMeterGroup PanelContent][!HideMeterGroup SelectionMeters][!HideMeterGroup HoverMeters]'

    local moveBang = ''
    if newSkinX ~= nil and newSkinY ~= nil and (newSkinX ~= skinX or newSkinY ~= skinY) then
        didMove = true
        WriteShiftGuard(savedOrigX, savedOrigY)
        moveBang = '[!Move ' .. newSkinX .. ' ' .. newSkinY .. ']'
    else
        ClearShiftGuard()
    end

    sizeAnchorCX, sizeAnchorCY, lastAnchoredSkinX, lastAnchoredSkinY = nil, nil, nil, nil
    lastScale, lastAlpha, lastShiftX, lastShiftY, lastMatrix = -1, -1, -9999, -9999, ''

    local maskPre = (moveBang ~= '') and '[!SetTransparency 0]' or ''
    local maskPost = (moveBang ~= '') and '[!SetTransparency 255]' or ''

    if cachedStyle == 'None' then
        animState = "idle"
        animProgress = 1
        local pageBang = (totalPages > 1) and BuildPageLayoutBang(true) or '[!HideMeterGroup PagerMeters][!ShowMeterGroup PanelHitboxes]'
        local animBang = ApplyAnimFrame(1, true) or ''
        SKIN:Bang(
            maskPre ..
            setupBang ..
            pageBang ..
            animBang ..
            '[!SetOption MeasureToggle UpdateDivider -1][!UpdateMeasure MeasureToggle]' ..
            '[!UpdateMeter *][!Redraw]' ..
            moveBang ..
            maskPost
        )
    else
        animState = "opening"
        animStartProgress = (animProgress > 0 and animProgress < 1) and animProgress or 0.12
        animProgress = animStartProgress
        animStartTime = clock()
        local pageBang = (totalPages > 1) and BuildPageLayoutBang(false) or '[!HideMeterGroup PagerMeters][!HideMeterGroup PanelHitboxes]'
        local animBang = ApplyAnimFrame(animProgress, true) or ''
        SKIN:Bang(
            maskPre ..
            setupBang ..
            pageBang ..
            animBang ..
            '[!SetOption MeasureToggle UpdateDivider 1][!UpdateMeasure MeasureToggle]' ..
            '[!UpdateMeter *][!Redraw]' ..
            moveBang ..
            maskPost
        )
    end
end

function ClosePanel(fromFolderClick)
    if not isOpen or animState == "closing" then return end
    if fromFolderClick then
        folderHoverActive = true
        folderLeaveDeadline = 0
    else
        folderHoverActive = false
        folderLeaveDeadline = 0
    end
    if selectedIdx >= 0 then
        RestoreIcon(selectedIdx)
        selectedIdx = -1
    end
    local restoreDim = BuildRestoreFocusDimBang()
    ClearLiftedIcon()

    cachedStyle = (SKIN:GetVariable('AnimStyle') or 'ExpandCollapse'):gsub('%s+', '')

    if cachedStyle == 'None' then
        if restoreDim ~= '' then SKIN:Bang(restoreDim) end
        FinishClose()
    else
        hoveredIdx = -1
        hoverAlpha = 0
        hoverTarget = 0
        lastHoverAlpha = 0
        animState = "closing"
        animStartProgress = (animProgress > 0) and animProgress or 1
        animStartTime = clock()
        SKIN:Bang(
            restoreDim ..
            '[!HideMeterGroup PanelHitboxes][!HideMeterGroup SelectionMeters][!HideMeterGroup HoverMeters]' ..
            '[!SetVariable HoverAlpha 0][!UpdateMeterGroup HoverMeters]' ..
            '[!SetOption MeasureToggle UpdateDivider 1][!UpdateMeasure MeasureToggle]'
        )
    end
end

function FinishClose(immediate)
    local restoreDim = BuildRestoreFocusDimBang()
    ClearLiftedIcon()
    isOpen = false
    animState = "idle"
    animProgress = 0
    hoveredIdx = -1
    hoverAlpha = 0
    hoverTarget = 0
    lastHoverAlpha = 0
    local fm = GetFolderMetrics()
    cachedPanelX = fm.defaultPanelX
    cachedPanelY = fm.defaultPanelY
    cachedMinLocalX = GLOW_PAD_L
    cachedMaxLocalRight = 99999
    cachedMinLocalY = GLOW_PAD_T
    cachedMaxLocalBottom = 99999
    lastScale, lastAlpha, lastShiftX, lastShiftY, lastMatrix = 1, 0, 0, 0, '1;0;0;1;0;0'

    local curX = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGX#'))
    local curY = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGY#'))
    local needsMove = (savedOrigX ~= nil and savedOrigY ~= nil) and (didMove or curX ~= savedOrigX or curY ~= savedOrigY)

    local wasPaginated = isPaginated
    currentPage = 0
    totalPages = 1
    isPaginated = false
    cachedPanelH = basePanelH

    local labelCloseBang = ''
    local keepDividerForLeave = false
    if GetFolderLabelMode() == 'Hover' then
        if immediate then
            folderHoverActive = false
            folderLeaveDeadline = 0
            labelAlpha = 0
            labelTarget = 0
            lastLabelAlpha = 0
            labelCloseBang = '[!SetVariable FolderLabelAlpha 0]'
        elseif folderHoverActive then
            labelAlpha = 1
            labelTarget = 1
            lastLabelAlpha = 255
            labelCloseBang = '[!SetVariable FolderLabelAlpha 255]'
            if folderLeaveDeadline and folderLeaveDeadline > 0 then
                keepDividerForLeave = true
            end
        else
            folderLeaveDeadline = 0
            labelAlpha = 0
            labelTarget = 0
            lastLabelAlpha = 0
            labelCloseBang = '[!SetVariable FolderLabelAlpha 0]'
        end
    end

    local restoreGridBang = wasPaginated and BuildPageLayoutBang(false) or ''
    local restoreMove = needsMove and ('[!KeepOnScreen 0][!Move ' .. savedOrigX .. ' ' .. savedOrigY .. ']') or ''
    local maskPre = needsMove and '[!SetTransparency 0]' or ''
    local maskPost = needsMove and '[!SetTransparency 255]' or ''
    local finalDivider = keepDividerForLeave and 1 or -1

    if not immediate or not needsMove then
        ClearShiftGuard()
    end

    pendingRestore = false
    didMove = false
    sizeAnchorCX, sizeAnchorCY, lastAnchoredSkinX, lastAnchoredSkinY = nil, nil, nil, nil

    SKIN:Bang(
        maskPre ..
        restoreDim ..
        restoreGridBang ..
        labelCloseBang ..
        '[!HideMeterGroup PanelContent][!HideMeterGroup PanelHitboxes][!HideMeterGroup SelectionMeters][!HideMeterGroup HoverMeters][!HideMeterGroup PagerMeters]' ..
        '[!SetVariable IsOpen 0][!SetVariable HoverAlpha 0]' ..
        '[!SetVariable PanelHeight ' .. basePanelH .. ']' ..
        '[!SetVariable AnimScale 1][!SetVariable AnimAlpha 0]' ..
        '[!SetVariable AnimShiftX 0][!SetVariable AnimShiftY 0]' ..
        '[!SetVariable PanelMatrix "1;0;0;1;0;0"]' ..
        '[!SetVariable IconOffsetX 0][!SetVariable IconOffsetY 0]' ..
        '[!SetVariable PanelX ' .. fm.defaultPanelX .. '][!SetVariable PanelY ' .. fm.defaultPanelY .. ']' ..
        '[!SetOption MeasureToggle UpdateDivider ' .. finalDivider .. '][!UpdateMeasure MeasureToggle]' ..
        '[!KeepOnScreen 0][!UpdateMeter *][!Redraw]' ..
        restoreMove ..
        '[!Draggable 1]' ..
        maskPost
    )
end

function ClosePanelInstant()
    if selectedIdx >= 0 then
        RestoreIcon(selectedIdx)
        selectedIdx = -1
    end
    if focusDimmed then
        SKIN:Bang(BuildRestoreFocusDimBang())
    end
    ClearLiftedIcon()
    if isOpen then
        FinishClose(true)
    else
        local restoreX, restoreY = nil, nil
        if (pendingRestore or didMove) and savedOrigX ~= nil and savedOrigY ~= nil then
            restoreX, restoreY = savedOrigX, savedOrigY
        else
            local gx, gy = ConsumeShiftGuard()
            if gx ~= nil and gy ~= nil then
                restoreX, restoreY = gx, gy
                savedOrigX, savedOrigY = gx, gy
            else
                restoreX = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGX#'))
                restoreY = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGY#'))
            end
        end
        pendingRestore = false
        didMove = false
        hoveredIdx = -1
        hoverAlpha = 0
        hoverTarget = 0
        lastHoverAlpha = 0
        folderHoverActive = false
        folderLeaveDeadline = 0
        local lblReset = ''
        if GetFolderLabelMode() == 'Hover' then
            labelAlpha = 0
            labelTarget = 0
            lastLabelAlpha = 0
            lblReset = '[!SetVariable FolderLabelAlpha 0][!UpdateMeter FolderLabel]'
        end
        if restoreX ~= nil and restoreY ~= nil then
            SKIN:Bang(lblReset .. '[!KeepOnScreen 0][!Move ' .. restoreX .. ' ' .. restoreY .. '][!Draggable 1][!Redraw]')
        else
            SKIN:Bang(lblReset .. '[!Draggable 1][!KeepOnScreen 0]')
        end
    end
end
