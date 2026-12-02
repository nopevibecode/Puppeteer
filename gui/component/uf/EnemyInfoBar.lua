-- Enemy info bar: a strip under the health bar of a unit frame.
-- Right side: the unit's current target (class colored, "YOU" in red when it's you).
-- Caster classes also get a cast bar in that strip, filled from SuperWoW's UNIT_CASTEVENT.
-- Instant casts are not shown. Units in the last range window show neither, unless that option is off.
-- Enabled per style with InfoBarHeight > 0; needs SuperWoW (GUID unit tokens and UNIT_CASTEVENT).

PTEnemyInfoBar = {}
-- Resolve Unit* functions through Puppeteer's proxies so custom units like "enemy1" work
PTUtil.SetEnvironment(PTEnemyInfoBar)
local util = PTUtil

local CASTER_CLASSES = util.ToSet({"MAGE", "WARLOCK", "PRIEST", "DRUID", "SHAMAN", "PALADIN", "HUNTER"})
local CAST_UPDATE_INTERVAL = 0.03
local TARGET_UPDATE_INTERVAL = 0.2
local FAIL_DISPLAY_TIME = 0.6
local CAST_GRACE_TIME = 0.2 -- Keep a finished cast shown briefly in case its CAST event arrives late
local FONT = "Fonts\\FRIZQT__.TTF"

-- Timings tunable in Settings > Performance (saved per character)
local function Perf(key, default)
    local performance = PTOptions and PTOptions.Performance
    return performance and performance[key] or default
end

local activeCasts = {} -- Key: caster GUID | Value: {spellID, name, icon, startTime, endTime, channel, targetGUID, failedAt}
local infoBars = {} -- Every attached bar
local activeBars = {} -- Bars with a height, the only ones updated
local activeBarsDirty = true
local classByGuid = {} -- Classes don't change, so they're looked up once per GUID
local autoShotName

local function IsInIncomingList(ui)
    if PTOptions.HideInfoInLastWindow == false then
        return false
    end
    local group = ui.owningGroup
    if not group or not group.distanceBands then
        return false
    end
    local profile = group:GetProfile()
    return profile and profile.SortUnitsBy == "Distance" 
        and group.distanceBands[ui:GetUnit()] == PTUnitFrameGroup.GetLastDistanceBand()
end

function PTEnemyInfoBar.Attach(ui)
    local container = ui.container
    local frame = CreateFrame("Frame", nil, container)
    frame:SetFrameLevel(container:GetFrameLevel() + 1)

    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(frame)

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local bar = CreateFrame("StatusBar", nil, frame)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)

    local textFrame = CreateFrame("Frame", nil, frame)
    textFrame:SetAllPoints(frame)
    textFrame:SetFrameLevel(bar:GetFrameLevel() + 1)
    local spellText = textFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    spellText:SetJustifyH("LEFT")
    spellText:SetTextColor(1, 1, 1)
    local targetText = textFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    targetText:SetJustifyH("RIGHT")

    icon:Hide()
    bar:Hide()
    background:Hide()

    -- Red border around the whole frame when this unit targets you
    local targetsYouBorder = CreateFrame("Frame", nil, ui.overlayContainer)
    targetsYouBorder:SetFrameLevel(ui.overlayContainer:GetFrameLevel() + 6)
    targetsYouBorder:SetPoint("TOPLEFT", ui.rootContainer, "TOPLEFT", -2, 2)
    targetsYouBorder:SetPoint("BOTTOMRIGHT", ui.rootContainer, "BOTTOMRIGHT", 2, -2)
    targetsYouBorder:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
    targetsYouBorder:SetBackdropBorderColor(1, 0, 0, 1)
    targetsYouBorder:Hide()

    local info = {ui = ui, frame = frame, background = background, icon = icon, bar = bar,
        spellText = spellText, targetText = targetText, targetsYouBorder = targetsYouBorder, height = 0, 
        backgroundState = 0}
    ui.enemyInfoBar = info
    table.insert(infoBars, info)
    return info
end

-- Called from PTUnitFrame:SizeElements
function PTEnemyInfoBar.Layout(ui)
    local info = ui.enemyInfoBar
    if not info then
        return
    end
    local profile = ui:GetProfile()
    local height = profile.InfoBarHeight or 0
    local frame = info.frame
    info.height = height
    activeBarsDirty = true
    if height <= 0 or not util.IsSuperWowPresent() then
        info.height = 0
        frame:Hide()
        return
    end
    local width = profile.Width

    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", ui.healthBar, "BOTTOMLEFT", 0, -profile.PowerBarHeight)
    frame:SetWidth(width)
    frame:SetHeight(height)

    local icon = info.icon
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    icon:SetWidth(height)
    icon:SetHeight(height)

    local bar = info.bar
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", icon, "TOPRIGHT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)

    local fontSize = math.min(11, math.max(6, height - 3))
    local spellText = info.spellText
    spellText:ClearAllPoints()
    spellText:SetPoint("LEFT", bar, "LEFT", 2, 0)
    spellText:SetFont(FONT, fontSize, "OUTLINE")
    spellText:SetShadowOffset(0, 0)
    spellText:SetWidth(math.floor(width * 0.55) - height)
    spellText:SetHeight(fontSize * 1.25)

    local targetText = info.targetText
    targetText:ClearAllPoints()
    targetText:SetPoint("RIGHT", frame, "RIGHT", -2, 0)
    targetText:SetFont(FONT, fontSize, "OUTLINE")
    targetText:SetShadowOffset(0, 0)
    targetText:SetWidth(math.floor(width * 0.45) - 2)
    targetText:SetHeight(fontSize * 1.25)

    frame:Show()
    info.lastTargetKey = nil
end

function PTEnemyInfoBar.GetHeight(ui)
    local info = ui.enemyInfoBar
    return info and info.height or 0
end

local function HideCast(info)
    info.icon:Hide()
    info.bar:Hide()
    info.spellText:SetText("")
    info.castShown = false
end

local function UpdateCast(info, guid, time)
    local cast = guid and activeCasts[guid]
    if cast then
        if cast.failedAt then
            if time > cast.failedAt + FAIL_DISPLAY_TIME then
                activeCasts[guid] = nil
                cast = nil
            end
        elseif time > cast.endTime + CAST_GRACE_TIME then
            activeCasts[guid] = nil
            cast = nil
        end
    end
    if not cast then
        if info.castShown then
            HideCast(info)
        end
        return
    end

    local bar = info.bar
    local progress
    if cast.failedAt then
        progress = 1
        bar:SetStatusBarColor(0.8, 0.1, 0.1)
    else
        local duration = cast.endTime - cast.startTime
        progress = duration > 0 and math.min(1, (time - cast.startTime) / duration) or 1
        if cast.channel then
            progress = 1 - progress
        end
        if cast.targetGUID and cast.targetGUID == UnitGUID("player") then
            bar:SetStatusBarColor(1, 0.25, 0.25) -- Aimed at you
        elseif cast.channel then
            bar:SetStatusBarColor(0.3, 0.75, 1)
        else
            bar:SetStatusBarColor(1, 0.7, 0)
        end
    end
    bar:SetValue(progress)
    if not info.castShown or info.shownCast ~= cast or info.shownCastFailed ~= cast.failedAt then
        info.icon:SetTexture(cast.icon)
        info.icon:Show()
        bar:Show()
        info.spellText:SetText(cast.name or "")
        info.castShown = true
        info.shownCast = cast
        info.shownCastFailed = cast.failedAt
    end
end

local function UpdateTarget(info, unit)
    local targetUnit = info.ui:GetResolvedUnit().."target"
    local text, r, g, b = "", 1, 1, 1
    local targetsYou = false
    if UnitExists(targetUnit) then
        if UnitIsUnit(targetUnit, "player") then
            text, r, g, b = "YOU", 1, 0.15, 0.15
            targetsYou = true
        else
            text = "> "..(UnitName(targetUnit) or "?")
            if UnitIsPlayer(targetUnit) then
                r, g, b = util.GetClassColor(util.GetClass(targetUnit))
            else
                r, g, b = 1, 0.82, 0
            end
        end
    end
    local key = text..r..g..b
    if key ~= info.lastTargetKey then
        info.lastTargetKey = key
        info.targetText:SetText(text)
        info.targetText:SetTextColor(r, g, b)
    end
    info.targetsYou = targetsYou
end

local function GetCachedClass(guid)
    local class = classByGuid[guid]
    if not class then
        class = util.GetClass(guid)
        classByGuid[guid] = class
    end
    return class
end

-- The cast bar is animated every tick but only while a cast is shown or active.
-- Everything else (visibility, class, target, background, border) refreshes on the slow tick.
local function UpdateInfoBar(info, time, slowUpdate)
    local ui = info.ui
    if not ui:IsShown() then
        return
    end

    if slowUpdate then
        local profile = ui:GetProfile()
        local unit = ui:GetResolvedUnit() -- The GUID for custom units like "enemy1"
        local visible = unit and UnitExists(unit) and not IsInIncomingList(ui)
        local guid = visible and UnitGUID(unit) or nil
        info.guid = guid
        info.isCaster = (guid and profile.ShowEnemyCasts ~= false and CASTER_CLASSES[GetCachedClass(guid)]) and true or false

        if visible and profile.ShowEnemyTarget ~= false then
            UpdateTarget(info, unit)
        else
            if info.lastTargetKey ~= "" then
                info.lastTargetKey = ""
                info.targetText:SetText("")
            end
            info.targetsYou = false
        end

        -- The strip's background marks the cast bar space for casters
        local backgroundState = info.isCaster and 1 or 0
        if backgroundState ~= info.backgroundState then
            info.backgroundState = backgroundState
            if backgroundState == 1 then
                info.background:SetTexture(0, 0, 0, 0.55)
                info.background:Show()
            else
                info.background:Hide()
            end
        end

        -- Red border around the frame when the unit targets you
        if info.targetsYou ~= info.borderShown then
            info.borderShown = info.targetsYou
            if info.targetsYou then
                info.targetsYouBorder:Show()
            else
                info.targetsYouBorder:Hide()
            end
        end
    end

    if info.isCaster then
        if info.castShown or (info.guid and activeCasts[info.guid]) then
            UpdateCast(info, info.guid, time)
        end
    elseif info.castShown then
        HideCast(info)
    end
end

if not util.IsSuperWowPresent() then
    return
end

local castEventFrame = CreateFrame("Frame", "PTEnemyInfoBarCasts")
castEventFrame:RegisterEvent("UNIT_CASTEVENT")
castEventFrame:SetScript("OnEvent", function()
    local caster, target, castEvent, spellID, duration = arg1, arg2, arg3, arg4, arg5
    if castEvent == "START" or castEvent == "CHANNEL" then
        if not duration or duration <= 0 then -- Instant casts are not shown
            return
        end
        local name, _, texture = SpellInfo(spellID)
        if not autoShotName then
            autoShotName = PTLocale and PTLocale.Translate("Auto Shot") or "Auto Shot"
        end
        if name == autoShotName then
            return
        end
        local cast = activeCasts[caster] or {}
        local time = GetTime()
        cast.spellID = spellID
        cast.name = name
        cast.icon = texture
        cast.startTime = time
        cast.endTime = time + duration / 1000
        cast.channel = castEvent == "CHANNEL"
        cast.targetGUID = (target and target ~= "") and target or nil
        cast.failedAt = nil
        activeCasts[caster] = cast
    elseif castEvent == "CAST" then
        local cast = activeCasts[caster]
        if cast and not cast.channel and not cast.failedAt and cast.spellID == spellID then
            activeCasts[caster] = nil
        end
    elseif castEvent == "FAIL" then
        local cast = activeCasts[caster]
        if cast and not cast.failedAt then
            cast.failedAt = GetTime()
        end
    end
end)

local updater = CreateFrame("Frame", "PTEnemyInfoBarUpdater")
local nextCastUpdate = 0
local nextTargetUpdate = 0
updater:SetScript("OnUpdate", function()
    local time = GetTime()
    if time < nextCastUpdate then
        return
    end
    nextCastUpdate = time + Perf("InfoBarCastInterval", CAST_UPDATE_INTERVAL)
    local updateTargets = time >= nextTargetUpdate
    if updateTargets then
        nextTargetUpdate = time + Perf("InfoBarTargetInterval", TARGET_UPDATE_INTERVAL)
    end
    if activeBarsDirty then
        activeBarsDirty = false
        util.ClearTable(activeBars)
        for _, info in ipairs(infoBars) do
            if info.height > 0 then
                table.insert(activeBars, info)
            end
        end
    end
    for _, info in ipairs(activeBars) do
        UpdateInfoBar(info, time, updateTargets)
    end
end)

-- /ptinfobar: prints what the info bar sees, to diagnose why it isn't showing
-- This file runs in its own environment, so slash command globals must be set on the real global table
getfenv(0).SLASH_PTINFOBAR1 = "/ptinfobar"
getfenv(0).SlashCmdList["PTINFOBAR"] = function()
    local function out(msg)
        DEFAULT_CHAT_FRAME:AddMessage("|cff88ccff[InfoBar]|r "..msg)
    end
    local settings = PuppeteerSettings
    out("SuperWoW: "..tostring(util.IsSuperWowPresent()).."  UnitXP: "..tostring(util.IsUnitXPSP3Present and util.IsUnitXPSP3Present())
        .."  bars attached: "..table.getn(infoBars))
    out("Experiments: Enemy="..tostring(settings.IsExperimentEnabled("Enemy"))
        .." PvP="..tostring(settings.IsExperimentEnabled("EnemyPvP"))
        .." AlwaysShow="..tostring(settings.IsExperimentEnabled("EnemyAlwaysShow")))
    local group = Puppeteer.UnitFrameGroups["Enemy"]
    if not group then
        out("No Enemy frame group")
        return
    end
    local profile = group:GetProfile()
    out("Enemy style: "..tostring(settings.GetSelectedProfileName and settings.GetSelectedProfileName("Enemy"))
        .."  InfoBarHeight="..tostring(profile.InfoBarHeight).."  Sort="..tostring(profile.SortUnitsBy)
        .."  group shown="..tostring(group.container:IsShown()))
    local shownCount = 0
    for unit, ui in pairs(group.uis) do
        if ui:IsShown() then
            shownCount = shownCount + 1
            local info = ui.enemyInfoBar
            local resolved = ui:GetResolvedUnit()
            out(unit.." -> "..tostring(resolved).." name="..tostring(resolved and UnitName(resolved))
                .." exists="..tostring(resolved and UnitExists(resolved) and true)
                .." class="..tostring(resolved and util.GetClass(resolved))
                .." band="..tostring(group.distanceBands and group.distanceBands[unit])
                .." bar="..tostring(info ~= nil).." h="..tostring(info and info.height)
                .." visible="..tostring(info and info.frame:IsVisible())
                .." target='"..tostring(info and info.targetText:GetText()).."'"
                .." casting="..tostring(resolved and UnitGUID(resolved) and activeCasts[UnitGUID(resolved)] ~= nil))
        end
    end
    out("Enemy frames shown: "..shownCount)
end

-- /ptbuffs: lists the target's buffs and whether Puppeteer considers them dispellable
getfenv(0).SLASH_PTBUFFS1 = "/ptbuffs"
getfenv(0).SlashCmdList["PTBUFFS"] = function()
    local function out(msg)
        DEFAULT_CHAT_FRAME:AddMessage("|cff88ccff[Buffs]|r "..msg)
    end
    if not UnitExists("target") then
        out("No target")
        return
    end
    out("Target: "..tostring(UnitName("target")).."  Nampower GetSpellRecField: "..tostring(GetSpellRecField ~= nil))
    -- Compare the game's UnitBuff with the copy Puppeteer uses, to see where buffs get lost
    local globalUnitBuff = getfenv(0).UnitBuff
    local proxyUnitBuff = PTUnitProxy and PTUnitProxy.UnitBuff
    local function describe(func, unit)
        if not func then
            return "missing"
        end
        local ok, texture, stacks, id = pcall(func, unit, 1)
        if not ok then
            return "error: "..tostring(texture)
        end
        return tostring(texture).." / "..tostring(stacks).." / "..tostring(id)
    end
    out("Game UnitBuff(target, 1): "..describe(globalUnitBuff, "target"))
    out("Puppeteer UnitBuff(target, 1): "..describe(proxyUnitBuff, "target"))
    out("Game UnitBuff(player, 1): "..describe(globalUnitBuff, "player"))
    local count = 0
    for index = 1, 32 do
        local texture, stacks, id = UnitBuff("target", index)
        if not texture then
            break
        end
        count = count + 1
        local name, tooltipType = util.GetAuraInfo("target", index, "Buff", id)
        local dispelType = PTUnitFrame.GetSpellDispelType(id)
        local dispellable = PTUnitFrame.IsDispellableBuff({id = id, type = tooltipType})
        out(index..". "..tostring(name).."  id="..tostring(id).."  dispel="..tostring(dispelType)
            .."  tooltip type='"..tostring(tooltipType).."'  -> "..(dispellable and "|cff66ff66dispellable|r" or "not dispellable"))
    end
    if count == 0 then
        out(tostring(UnitName("target")).." has no buffs")
    end
end
