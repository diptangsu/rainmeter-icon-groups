-- FolderIcon.lua - Lightweight desktop folder icon controller
-- Never resizes, moves, or redraws the desktop icon when opening/closing the companion Popup skin.

local HOVER_IN_DURATION = 0.09
local HOVER_OUT_DURATION = 0.13
local ICON_CENTER_X = 56
local ICON_CENTER_Y = 48
local MAX_MONITORS = 16

local floor = math.floor
local min = math.min
local max = math.max
local abs = math.abs
local clock = os.clock
local concat = table.concat

local FOLDER_STYLE_METERS = {
    Squircle    = { 'FolderIconGlow', 'FolderIcon' },
    StackedDeck = { 'FolderStackDeck', 'FolderIconGlow', 'FolderIcon' },
    Circle      = { 'FolderIconGlowCircle', 'FolderIconCircle' },
    Star        = { 'FolderIconGlowStar', 'FolderIconStar' },
    Heart       = { 'FolderIconGlowHeart', 'FolderIconHeart' },
    Hexagon     = { 'FolderIconGlowHexagon', 'FolderIconHexagon' },
    Shield      = { 'FolderIconGlowShield', 'FolderIconShield' }
}

local function BangNoReenter(bangStr)
    inSyncBang = true
    SKIN:Bang(bangStr)
    inSyncBang = false
end

local function GetFolderLabelMode()
    local m = (SKIN:GetVariable('FolderLabelMode') or 'Always'):gsub('%s+', '')
    if m ~= 'Hover' and m ~= 'Hidden' then return 'Always' end
    return m
end

local function GetPopupConfig()
    local cfg = SKIN:GetVariable('PopupConfig')
    if cfg and cfg ~= '' then return cfg end
    return ''
end

local function LoadMonitorMetrics()
    local resPath = SKIN:GetVariable('@')
    if not resPath or resPath == '' then return nil end
    local ok, metrics = pcall(dofile, resPath .. 'MonitorMetrics.lua')
    if ok and type(metrics) == 'table' and type(metrics.monitors) == 'table' then
        return metrics
    end
    return nil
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
    local labelH = max(24, floor(32 * fs + 0.5))
    local centerY = iconY + floor((sq + labelH) * 0.375 + 0.5)
    return {
        fs = fs,
        sq = sq,
        iconX = iconX,
        iconY = iconY,
        iconCenterY = iconCenterY,
        centerX = centerX,
        centerY = centerY
    }
end

local function BuildActiveFolderMetersUpdateBang()
    local fStyle = (SKIN:GetVariable('FolderStyle') or 'Squircle'):gsub('%s+', '')
    local meters = FOLDER_STYLE_METERS[fStyle] or FOLDER_STYLE_METERS.Squircle
    local parts = {}
    for i = 1, #meters do
        parts[#parts + 1] = '[!UpdateMeter ' .. meters[i] .. ']'
    end
    if GetFolderLabelMode() ~= 'Hidden' then
        parts[#parts + 1] = '[!UpdateMeter FolderLabel]'
    end
    if cachedHasCustomOverlay then
        parts[#parts + 1] = '[!UpdateMeter FolderCustomIconOverlay]'
    elseif cachedPreviewCount and cachedPreviewCount > 0 then
        for p = 0, cachedPreviewCount - 1 do
            parts[#parts + 1] = '[!UpdateMeter FolderPreview_' .. p .. ']'
        end
    end
    return concat(parts)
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
        if not sw or not sh or sw <= 0 or sh <= 0 then break end
        local sx = tonumber(SKIN:ReplaceVariables('#SCREENAREAX@' .. i .. '#')) or 0
        local sy = tonumber(SKIN:ReplaceVariables('#SCREENAREAY@' .. i .. '#')) or 0
        local wx = tonumber(SKIN:ReplaceVariables('#WORKAREAX@' .. i .. '#')) or sx
        local wy = tonumber(SKIN:ReplaceVariables('#WORKAREAY@' .. i .. '#')) or sy
        local ww = tonumber(SKIN:ReplaceVariables('#WORKAREAWIDTH@' .. i .. '#')) or sw
        local wh = tonumber(SKIN:ReplaceVariables('#WORKAREAHEIGHT@' .. i .. '#')) or sh
        local isPrimary = (sx == primSX and sy == primSY and sw == primSW and sh == primSH)
        local mon = {
            idx = i, sx = sx, sy = sy, sw = sw, sh = sh,
            wx = wx, wy = wy, ww = ww, wh = wh,
            isPrimary = isPrimary, dpi = 96, effScaleX = 1.0, effScaleY = 1.0
        }
        list[#list + 1] = mon
        if isPrimary then primaryRm = mon end
    end

    if #list == 0 then
        local fb = {
            idx = 1, sx = primSX, sy = primSY, sw = primSW, sh = primSH,
            wx = primWX, wy = primWY, ww = primWW, wh = primWH,
            isPrimary = true, dpi = 96, effScaleX = 1.0, effScaleY = 1.0
        }
        list[1] = fb
        primaryRm = fb
    elseif not primaryRm then
        primaryRm = list[1]
        primaryRm.isPrimary = true
    end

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
            if primaryPhys.sw and primaryPhys.sw > 0 then
                local pRatio = primaryRm.sw / primaryPhys.sw
                awareness = (primaryDpi > 96 and abs(pRatio - (96 / primaryDpi)) <= 0.04) and 0 or 1
            else
                awareness = 1
            end
        end

        local usedPhys, matched = {}, {}
        for pIdx, pm in ipairs(physMons) do
            if pm == primaryPhys then
                usedPhys[pIdx] = true
                matched[primaryRm.idx] = pm
                break
            end
        end

        for _, rm in ipairs(list) do
            if not matched[rm.idx] then
                local bestIdx, bestScore = nil, 1e18
                local rmAspect = rm.sw / rm.sh
                local rmDirX = Sign(rm.sx - primaryRm.sx)
                local rmDirY = Sign(rm.sy - primaryRm.sy)
                for pIdx, pm in ipairs(physMons) do
                    if not usedPhys[pIdx] and pm.sw and pm.sh and pm.sw > 0 and pm.sh > 0 then
                        local score = 0
                        if rm.sx == pm.sx and rm.sy == pm.sy and rm.sw == pm.sw and rm.sh == pm.sh then
                            score = -1000
                        else
                            score = abs(rmAspect - (pm.sw / pm.sh)) * 100
                            if Sign(pm.sx - primaryPhys.sx) ~= rmDirX then score = score + 50 end
                            if Sign(pm.sy - primaryPhys.sy) ~= rmDirY then score = score + 50 end
                            local rmRelX = (rm.sx - primaryRm.sx) / max(1, primaryRm.sw)
                            local pmRelX = (pm.sx - primaryPhys.sx) / max(1, primaryPhys.sw)
                            local rmRelY = (rm.sy - primaryRm.sy) / max(1, primaryRm.sh)
                            local pmRelY = (pm.sy - primaryPhys.sy) / max(1, primaryPhys.sh)
                            score = score + (abs(rmRelX - pmRelX) + abs(rmRelY - pmRelY)) * 10
                            local wRatio = rm.sw / pm.sw
                            local minRatioErr = min(
                                abs(wRatio - 1.0),
                                abs(wRatio - (96 / (pm.dpi or 96))),
                                abs(wRatio - (primaryDpi / (pm.dpi or 96)))
                            )
                            score = score + minRatioErr * 40
                        end
                        if score < bestScore then bestScore = score; bestIdx = pIdx end
                    end
                end
                if bestIdx then usedPhys[bestIdx] = true; matched[rm.idx] = physMons[bestIdx] end
            end
        end

        for _, rm in ipairs(list) do
            local pm = matched[rm.idx]
            if pm and pm.sw and pm.sh and pm.sw > 0 and pm.sh > 0 then
                local monDpi = (pm.dpi and pm.dpi > 0) and pm.dpi or 96
                rm.dpi = monDpi
                local dwmScale = (awareness == 0) and (monDpi / 96.0) or ((awareness == 1) and (monDpi / primaryDpi) or 1.0)
                rm.effScaleX = SnapScale(dwmScale * (rm.sw / pm.sw))
                rm.effScaleY = SnapScale(dwmScale * (rm.sh / pm.sh))
            end
        end
    end
    return list
end

local function ResolveMonitorForFolder(origX, origY, monitors, fm)
    if origX == nil or origY == nil then return monitors[1] end
    local iconCX = (fm and fm.centerX) or ICON_CENTER_X
    local iconCY = (fm and fm.centerY) or ICON_CENTER_Y
    for _, m in ipairs(monitors) do
        local ax = origX + (iconCX * m.effScaleX)
        local ay = origY + (iconCY * m.effScaleY)
        if ax >= m.wx and ax < (m.wx + m.ww) and ay >= m.wy and ay < (m.wy + m.wh) then return m end
    end
    for _, m in ipairs(monitors) do
        local ax = origX + (iconCX * m.effScaleX)
        local ay = origY + (iconCY * m.effScaleY)
        if ax >= m.sx and ax < (m.sx + m.sw) and ay >= m.sy and ay < (m.sy + m.sh) then return m end
    end
    local best, bestDistSq = monitors[1], 1e30
    for _, m in ipairs(monitors) do
        local ax = origX + (iconCX * m.effScaleX)
        local ay = origY + (iconCY * m.effScaleY)
        local cx = min(max(ax, m.sx), m.sx + m.sw)
        local cy = min(max(ay, m.sy), m.sy + m.sh)
        local dx, dy = ax - cx, ay - cy
        local dSq = (dx * dx) + (dy * dy)
        if dSq < bestDistSq then bestDistSq = dSq; best = m end
    end
    return best
end

function Initialize()
    inSyncBang = false
    popupOpen = false
    popupRequested = false
    folderHoverActive = false
    folderLeaveDeadline = 0
    sizeAnchorCX = nil
    sizeAnchorCY = nil
    lastAnchoredSkinX = nil
    lastAnchoredSkinY = nil
    cachedMonitors = nil
    monitorMetrics = LoadMonitorMetrics()

    cachedHasCustomOverlay = (SKIN:GetMeter('FolderCustomIconOverlay') ~= nil)
    cachedPreviewCount = 0
    if not cachedHasCustomOverlay then
        for p = 0, 3 do
            if SKIN:GetMeter('FolderPreview_' .. p) ~= nil then
                cachedPreviewCount = cachedPreviewCount + 1
            else
                break
            end
        end
    end

    local initBangs = ''
    local fsVar = SKIN:GetVariable('FolderSizeScale')
    if not fsVar or fsVar == '' then
        initBangs = initBangs .. '[!SetVariable FolderSizeScale 1]'
    end
    local rectVar = SKIN:GetVariable('ShowShapeRect')
    if not rectVar or rectVar == '' then
        initBangs = initBangs ..
            '[!SetVariable ShowShapeRect 1][!SetVariable ShowShapeCircle 0]' ..
            '[!SetVariable ShowShapeStar 0][!SetVariable ShowShapeHeart 0]' ..
            '[!SetVariable ShowShapeHexagon 0][!SetVariable ShowShapeShield 0]' ..
            '[!SetVariable PreviewOffX 6][!SetVariable PreviewOffY 6][!SetVariable PreviewStep 20][!SetVariable PreviewSize 16]' ..
            '[!SetVariable CustomIconSize 32][!SetVariable CustomIconOffY 0]'
    end

    local mode = GetFolderLabelMode()
    if mode == 'Always' then
        labelAlpha = 1; labelTarget = 1; lastLabelAlpha = 255
        initBangs = initBangs ..
            '[!SetVariable FolderLabelMode "Always"][!SetVariable FolderLabelHidden 0][!SetVariable FolderLabelAlpha 255]' ..
            '[!SetOption FolderLabel MouseActionCursorName "HAND"][!ShowMeter FolderLabel]'
    elseif mode == 'Hover' then
        labelAlpha = 0; labelTarget = 0; lastLabelAlpha = 0
        initBangs = initBangs ..
            '[!SetVariable FolderLabelMode "Hover"][!SetVariable FolderLabelHidden 0][!SetVariable FolderLabelAlpha 0]' ..
            '[!SetOption FolderLabel MouseActionCursorName "DEFAULT"][!ShowMeter FolderLabel]'
    else
        labelAlpha = 0; labelTarget = 0; lastLabelAlpha = 0
        initBangs = initBangs ..
            '[!SetVariable FolderLabelMode "Hidden"][!SetVariable FolderLabelHidden 1][!SetVariable FolderLabelAlpha 0]' ..
            '[!SetOption FolderLabel MouseActionCursorName "DEFAULT"][!HideMeter FolderLabel]'
    end
    labelStartTime = 0
    labelStartAlpha = labelAlpha

    BangNoReenter(
        '[!KeepOnScreen 0][!Draggable 1][!SetOption MeasureToggle UpdateDivider -1][!UpdateMeasure MeasureToggle]' ..
        initBangs .. '[!UpdateMeter *][!Redraw]'
    )
end

function ApplyLabelMode(mode)
    mode = tostring(mode or 'Always'):gsub('%s+', '')
    if mode ~= 'Hover' and mode ~= 'Hidden' then mode = 'Always' end
    folderHoverActive = false
    folderLeaveDeadline = 0

    local curX = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGX#'))
    local curY = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGY#'))
    local pinBang = (curX ~= nil and curY ~= nil) and ('[!KeepOnScreen 0][!Move ' .. curX .. ' ' .. curY .. ']') or ''

    if mode == 'Always' then
        labelAlpha = 1; labelTarget = 1; lastLabelAlpha = 255
        SKIN:Bang(
            '[!SetVariable FolderLabelMode "Always"][!SetVariable FolderLabelHidden 0][!SetVariable FolderLabelAlpha 255]' ..
            '[!SetOption FolderLabel MouseActionCursorName "HAND"][!ShowMeter FolderLabel][!UpdateMeter FolderLabel]' ..
            pinBang .. '[!Redraw]'
        )
    elseif mode == 'Hover' then
        local aVal = popupOpen and 1 or 0
        local a255 = popupOpen and 255 or 0
        labelAlpha = aVal; labelTarget = aVal; lastLabelAlpha = a255
        SKIN:Bang(
            '[!SetVariable FolderLabelMode "Hover"][!SetVariable FolderLabelHidden 0][!SetVariable FolderLabelAlpha ' .. a255 .. ']' ..
            '[!SetOption FolderLabel MouseActionCursorName "DEFAULT"][!ShowMeter FolderLabel][!UpdateMeter FolderLabel]' ..
            pinBang .. '[!Redraw]'
        )
    else
        labelAlpha = 0; labelTarget = 0; lastLabelAlpha = 0
        SKIN:Bang(
            '[!SetVariable FolderLabelMode "Hidden"][!SetVariable FolderLabelHidden 1][!SetVariable FolderLabelAlpha 0]' ..
            '[!SetOption FolderLabel MouseActionCursorName "DEFAULT"][!HideMeter FolderLabel][!UpdateMeter FolderLabel]' ..
            pinBang .. '[!Redraw]'
        )
    end
end

function FolderMouseOver()
    folderHoverActive = true
    folderLeaveDeadline = 0
    if popupOpen then return end
    if GetFolderLabelMode() ~= 'Hover' then return end
    if labelTarget == 1 and labelAlpha == 1 then return end
    labelTarget = 1
    labelStartAlpha = labelAlpha or 0
    labelStartTime = clock()
    BangNoReenter('[!SetOption MeasureToggle UpdateDivider 1][!UpdateMeasure MeasureToggle]')
end

function FolderMouseLeave()
    if GetFolderLabelMode() ~= 'Hover' then
        folderHoverActive = false
        folderLeaveDeadline = 0
        return
    end
    folderLeaveDeadline = clock() + 0.05
    BangNoReenter('[!SetOption MeasureToggle UpdateDivider 1][!UpdateMeasure MeasureToggle]')
end

function SkinMouseLeave()
    folderHoverActive = false
    folderLeaveDeadline = 0
    if GetFolderLabelMode() ~= 'Hover' then return end
    if popupOpen then return end
    if labelTarget == 0 and labelAlpha == 0 then return end
    labelTarget = 0
    labelStartAlpha = labelAlpha or 0
    labelStartTime = clock()
    BangNoReenter('[!SetOption MeasureToggle UpdateDivider 1][!UpdateMeasure MeasureToggle]')
end

-- Zero-redraw click handler: forwards directly to the companion Popup skin
function TogglePanel()
    folderHoverActive = true
    folderLeaveDeadline = 0
    local popupCfg = GetPopupConfig()
    if popupCfg == '' then return end

    local sx = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGX#')) or 0
    local sy = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGY#')) or 0
    local fs = tonumber(SKIN:GetVariable('FolderSizeScale')) or 1.0
    local lblMode = GetFolderLabelMode()
    local showDeck = (tonumber(SKIN:GetVariable('ShowStackDeck')) == 1) and 1 or 0

    popupRequested = true
    SKIN:Bang(
        '[!CommandMeasure MeasureToggle "ToggleFromFolder(' ..
        sx .. ',' .. sy .. ',' .. fs .. ',\'' .. lblMode .. '\',' .. showDeck ..
        ')" "' .. popupCfg .. '"]'
    )
end

function OnFolderUnfocus()
    if not popupRequested then return end
    local popupCfg = GetPopupConfig()
    if popupCfg == '' then return end
    SKIN:Bang('[!CommandMeasure MeasureToggle "OnParentFolderUnfocus()" "' .. popupCfg .. '"]')
end

function OnPopupOpened()
    popupOpen = true
    popupRequested = true
    if GetFolderLabelMode() == 'Hover' and lastLabelAlpha ~= 255 then
        folderLeaveDeadline = 0
        labelAlpha = 1; labelTarget = 1; lastLabelAlpha = 255
        SKIN:Bang('[!SetVariable FolderLabelAlpha 255][!UpdateMeter FolderLabel][!Redraw]')
    end
end

function OnPopupClosed()
    popupOpen = false
    popupRequested = false
    if GetFolderLabelMode() == 'Hover' and not folderHoverActive and (labelAlpha ~= 0 or labelTarget ~= 0) then
        folderLeaveDeadline = 0
        labelTarget = 0
        labelStartAlpha = labelAlpha or 0
        labelStartTime = clock()
        BangNoReenter('[!SetOption MeasureToggle UpdateDivider 1][!UpdateMeasure MeasureToggle]')
    end
end

function ClosePanelInstant()
    popupOpen = false
    popupRequested = false
    local popupCfg = GetPopupConfig()
    if popupCfg ~= '' then
        SKIN:Bang('[!CommandMeasure MeasureToggle "ClosePanelInstant()" "' .. popupCfg .. '"]')
    end
end

function SetFolderSizeScale(newScale)
    local nextFs = tonumber(newScale)
    if not nextFs then return end
    if nextFs < 0.5 then nextFs = 0.5 elseif nextFs > 2.0 then nextFs = 2.0 end
    nextFs = floor(nextFs * 100 + 0.5) / 100

    local oldFs = tonumber(SKIN:GetVariable('FolderSizeScale')) or 1.0
    if oldFs < 0.5 then oldFs = 0.5 elseif oldFs > 2.0 then oldFs = 2.0 end

    if popupOpen or popupRequested then
        ClosePanelInstant()
    end

    local curX = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGX#'))
    local curY = tonumber(SKIN:ReplaceVariables('#CURRENTCONFIGY#'))

    folderHoverActive = false
    folderLeaveDeadline = 0
    local lblBang = ''
    local mode = GetFolderLabelMode()
    if mode == 'Hover' then
        labelAlpha = 0; labelTarget = 0; lastLabelAlpha = 0
        lblBang = '[!SetVariable FolderLabelAlpha 0]'
    elseif mode == 'Hidden' then
        labelAlpha = 0; labelTarget = 0; lastLabelAlpha = 0
        lblBang = '[!SetVariable FolderLabelHidden 1][!SetVariable FolderLabelAlpha 0][!HideMeter FolderLabel]'
    end

    local moveBang = ''
    if curX ~= nil and curY ~= nil then
        local oldFm = GetFolderMetrics(oldFs)
        local newFm = GetFolderMetrics(nextFs)
        local monitors = cachedMonitors
        if not monitors then
            monitors = EnumerateRainmeterMonitors()
            cachedMonitors = monitors
        end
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
            local minX = floor(activeMon.wx + 4 - (newFm.iconX * effScaleX) + 0.5)
            local maxX = floor(activeMon.wx + activeMon.ww - 4 - ((newFm.iconX + newFm.sq) * effScaleX))
            local minY = floor(activeMon.wy + 4 - (newFm.iconY * effScaleY) + 0.5)
            local maxY = floor(activeMon.wy + activeMon.wh - 4 - ((newFm.iconY + newFm.sq) * effScaleY))
            if maxX >= minX then
                if targetX < minX then targetX = minX elseif targetX > maxX then targetX = maxX end
            end
            if maxY >= minY then
                if targetY < minY then targetY = minY elseif targetY > maxY then targetY = maxY end
            end
        end

        lastAnchoredSkinX = targetX
        lastAnchoredSkinY = targetY
        moveBang = '[!KeepOnScreen 0][!Move ' .. targetX .. ' ' .. targetY .. ']'
    end

    local hideMove = (moveBang ~= '' and curX ~= nil and (lastAnchoredSkinX ~= curX or lastAnchoredSkinY ~= curY))
    local folderUpdate = BuildActiveFolderMetersUpdateBang()
    SKIN:Bang(
        (hideMove and '[!SetTransparency 0]' or '') ..
        '[!KeepOnScreen 0][!SetVariable FolderSizeScale ' .. nextFs .. ']' ..
        lblBang .. folderUpdate .. '[!Redraw]' .. moveBang ..
        (hideMove and '[!SetTransparency 255]' or '')
    )
end

function Update()
    if inSyncBang then return end

    if folderLeaveDeadline and folderLeaveDeadline > 0 then
        if GetFolderLabelMode() ~= 'Hover' then
            folderLeaveDeadline = 0
            folderHoverActive = false
        elseif clock() >= folderLeaveDeadline then
            folderLeaveDeadline = 0
            folderHoverActive = false
            if not popupOpen and (labelTarget ~= 0 or labelAlpha ~= 0) then
                labelTarget = 0
                labelStartAlpha = labelAlpha or 0
                labelStartTime = clock()
            end
        end
    end

    local labelBusy = (not popupOpen and labelAlpha ~= labelTarget and GetFolderLabelMode() == 'Hover')
    local leavePending = (folderLeaveDeadline ~= nil and folderLeaveDeadline > 0)

    if labelBusy or leavePending then
        local bangs = {}
        local needRedraw = false

        if labelBusy then
            local elapsed = clock() - labelStartTime
            local lNext = labelTarget
            if labelTarget > labelStartAlpha then
                local t = min(1, elapsed / HOVER_IN_DURATION)
                local inv = 1 - t
                lNext = labelStartAlpha + (1 - labelStartAlpha) * (1 - inv * inv)
            else
                local t = min(1, elapsed / HOVER_OUT_DURATION)
                lNext = labelStartAlpha * (1 - t)
            end
            labelAlpha = floor(lNext * 1000 + 0.5) / 1000
            if abs(labelAlpha - labelTarget) < 0.01 then labelAlpha = labelTarget end

            local a255 = floor(255 * labelAlpha + 0.5)
            if a255 ~= lastLabelAlpha then
                lastLabelAlpha = a255
                bangs[#bangs + 1] = '[!SetVariable FolderLabelAlpha ' .. a255 .. '][!UpdateMeter FolderLabel]'
                needRedraw = true
            end
        end

        local stopTimer = (popupOpen or labelAlpha == labelTarget or GetFolderLabelMode() ~= 'Hover') and (not folderLeaveDeadline or folderLeaveDeadline <= 0)
        if stopTimer then
            bangs[#bangs + 1] = '[!SetOption MeasureToggle UpdateDivider -1][!UpdateMeasure MeasureToggle]'
        end
        if needRedraw then
            bangs[#bangs + 1] = '[!Redraw]'
        end
        if #bangs > 0 then
            BangNoReenter(concat(bangs))
        end
    else
        BangNoReenter('[!SetOption MeasureToggle UpdateDivider -1][!UpdateMeasure MeasureToggle]')
    end
end
