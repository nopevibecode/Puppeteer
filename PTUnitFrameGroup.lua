PTUnitFrameGroup = {}
PTUtil.SetEnvironment(PTUnitFrameGroup)
PTUnitFrameGroup.__index = PTUnitFrameGroup
local _G = getfenv(0)
local PT = Puppeteer
local util = PTUtil

PTUnitFrameGroup.name = "???"

PTUnitFrameGroup.profile = nil

PTUnitFrameGroup.container = nil
PTUnitFrameGroup.borderFrame = nil
PTUnitFrameGroup.header = nil
PTUnitFrameGroup.label = nil
PTUnitFrameGroup.uis = nil
PTUnitFrameGroup.units = nil

PTUnitFrameGroup.petGroup = false
PTUnitFrameGroup.environment = "all" -- party, raid, or all
PTUnitFrameGroup.sortByRole = true

PTUnitFrameGroup.moveContainer = CreateFrame("Frame", "PTUnitFrameGroupBulkMoveContainer", UIParent)
PTUnitFrameGroup.moveContainer:EnableMouse(true)
PTUnitFrameGroup.moveContainer:SetMovable(true)

ContextMenu = PTGuiLib.Get("dropdown", UIParent)
ContextMenu:SetDynamicOptions(function(addOption, level, args)
    addOption("text", "Lock Position",
        "func", function(self, gui)
            PuppeteerSettings.SetFrameLocked(gui.FrameGroup.name, not self.checked)
        end,
        "initFunc", function(self, gui)
            self.checked = PuppeteerSettings.IsFrameLocked(gui.FrameGroup.name)
        end)

    addOption("notCheckable", true,
        "disabled", true)

    addOption("text", "Open Settings",
        "notCheckable", true,
        "func", function(self, gui)
            PTSettingsGui.TabFrame:Show()
        end)
end)

-- Distance sorting: units are split into range windows set per character (PTOptions.DistanceSortWindows,
-- e.g. "25, 45" gives 0-25, 25-45 and 45+). The last window also holds units with unknown distance.
-- Units keep their slot (ID) order inside a window, so frames only move when a unit crosses a limit.
local DEFAULT_DISTANCE_LIMITS = {25, 45}
local MAX_DISTANCE_LIMITS = 5
local MAX_DISTANCE_LIMIT = 60
local DISTANCE_BAND_MARGIN = 1 -- Yards past a limit before a unit changes window, prevents flickering
local DISTANCE_SORT_INTERVAL = 0.5

-- Timings tunable in Settings > Performance (saved per character)
local function Perf(key, default)
    local performance = PTOptions and PTOptions.Performance
    return performance and performance[key] or default
end

local parsedLimitsText
local parsedLimits = DEFAULT_DISTANCE_LIMITS

-- Turns text like "8, 25 45" into sorted, unique limits between 1 and 60 yds (at most 5)
function PTUnitFrameGroup.ParseDistanceLimits(text)
    local values = {}
    local seen = {}
    for number in string.gfind(text or "", "%d+%.?%d*") do
        local value = tonumber(number)
        if value and value > 0 and value <= MAX_DISTANCE_LIMIT and not seen[value] then
            seen[value] = true
            table.insert(values, value)
        end
    end
    table.sort(values)
    while table.getn(values) > MAX_DISTANCE_LIMITS do
        table.remove(values)
    end
    if table.getn(values) == 0 then
        return DEFAULT_DISTANCE_LIMITS
    end
    return values
end

function PTUnitFrameGroup.GetDistanceLimits()
    local text = PTOptions and PTOptions.DistanceSortWindows
    if text ~= parsedLimitsText then
        parsedLimitsText = text
        parsedLimits = PTUnitFrameGroup.ParseDistanceLimits(text)
    end
    return parsedLimits
end

-- The window past the last limit
function PTUnitFrameGroup.GetLastDistanceBand()
    return table.getn(PTUnitFrameGroup.GetDistanceLimits()) + 1
end

local function GetDistanceBand(distance, prevBand, limits)
    local lastBand = table.getn(limits) + 1
    local band = lastBand
    for i, limit in ipairs(limits) do
        if distance < limit then
            band = i
            break
        end
    end
    if prevBand and band ~= prevBand and prevBand <= lastBand then
        local lower = limits[prevBand - 1] or 0
        local upper = limits[prevBand] or 999999
        if distance >= lower - DISTANCE_BAND_MARGIN and distance < upper + DISTANCE_BAND_MARGIN then
            band = prevBand
        end
    end
    return band
end

-- Recomputes which distance list every shown unit belongs to. Returns true if any unit changed list.
function PTUnitFrameGroup:UpdateDistanceBands()
    local bands = self.distanceBands
    if not bands then
        bands = {}
        self.distanceBands = bands
        self.distanceBandGuids = {}
    end
    local guids = self.distanceBandGuids
    local changed = false
    local limits = PTUnitFrameGroup.GetDistanceLimits()
    if self.distanceLimits ~= limits then -- Windows were edited: start over
        self.distanceLimits = limits
        util.ClearTable(bands)
        util.ClearTable(guids)
        changed = true
    end
    for unit, ui in pairs(self.uis) do
        if ui:IsShown() and UnitExists(unit) then
            local guid = UnitGUID and UnitGUID(unit)
            local prevBand = bands[unit]
            if guid ~= guids[unit] then -- A different unit now occupies this slot
                prevBand = nil
                guids[unit] = guid
            end
            local distance = util.GetDistanceTo(unit) or 9999
            local band = GetDistanceBand(distance, prevBand, limits)
            if band ~= bands[unit] then
                bands[unit] = band
                changed = true
            end
        elseif bands[unit] then
            bands[unit] = nil
            guids[unit] = nil
            changed = true
        end
    end
    return changed
end

function PTUnitFrameGroup:New(name, environment, units, petGroup, profile, sortByRole)
    local obj = setmetatable({name = name, environment = environment, uis = {}, units = units, petGroup = petGroup, 
        profile = profile, sortByRole = sortByRole}, self)
    obj:Initialize()
    return obj
end

function PTUnitFrameGroup:EvaluateShown()
    if self:CanShowInEnvironment(Puppeteer.CurrentlyInRaid and "raid" or "party") and self:ShowCondition() then
        self:Show()
        self:UpdateUIPositions()
    else
        self:Hide()
    end
end

function PTUnitFrameGroup:ShowCondition()
    if PTOptions.Hidden or PuppeteerSettings.IsFrameHidden(self.name) then
        return false
    end

    if self.name == "Enemy" and PuppeteerSettings.IsExperimentEnabled("Enemy") 
            and PuppeteerSettings.IsExperimentEnabled("EnemyAlwaysShow") then
        return true -- Always shown, even when empty or solo
    end

    if PTOptions.HideWhileSolo and (GetNumPartyMembers() == 0 and GetNumRaidMembers() == 0) then
        return false
    end

    for _, ui in pairs(self.uis) do
        if ui:IsShown() then
            return true
        end
    end
    return false
 end

function PTUnitFrameGroup:AddUI(ui, noUpdate)
    self.uis[ui:GetUnit()] = ui
    ui:SetOwningGroup(self)
    if not noUpdate then
        self:UpdateUIPositions()
    end
end

function PTUnitFrameGroup:GetContainer()
    return self.container
end

function PTUnitFrameGroup:ResetFrameLevel()
    self.container:SetFrameLevel(0)
    self.borderFrame:SetFrameLevel(1)
end

function PTUnitFrameGroup:GetEnvironment()
    return self.environment
end

function PTUnitFrameGroup:CanShowInEnvironment(environment)
    return self.environment == "all" or self.environment == environment
end

function PTUnitFrameGroup:Show()
    self.container:Show()
    for _, ui in pairs(self.uis) do
        ui:UpdateAll()
    end
end

function PTUnitFrameGroup:Hide()
    self.container:Hide()
end

-- Used while moving frames to avoid the lag while moving over other toplevel frames
function PTUnitFrameGroup:RemoveToplevel()
    self.container:SetToplevel(false)
    self.container:SetFrameStrata("HIGH")
end

function PTUnitFrameGroup:ApplyToplevel()
    self.container:SetToplevel(true)
    self.container:SetFrameStrata("MEDIUM")
end

function PTUnitFrameGroup:UpdateHeaderColor()
    local opacity = PuppeteerSettings.IsFrameLocked(self.name) and 0.1 or 0.5
    self.header:SetBackdropColor(0, 0, 0, opacity)
end

function PTUnitFrameGroup:Initialize()
    local container = CreateFrame("Frame", "PTUnitFrameGroupContainer_"..self.name, UIParent)
    self.container = container
    container:EnableMouse(true)
    container:SetMovable(true)
    container:SetUserPlaced(false)
    self:ApplyToplevel()
    container:ClearAllPoints()
    local anchor, x, y = PuppeteerSettings.GetFramePosition(self.name)
    container:SetPoint(anchor or "TOPLEFT", UIParent, "TOPLEFT", x or 100, y or -100)
    container:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8"})
    container:SetBackdropColor(0, 0, 0, self:GetProfile().BackgroundOpacity / 100)

    container:SetScript("OnMouseDown", function()
        local button = arg1

        if button ~= "LeftButton" or container.isMoving then
            return
        end

        if PuppeteerSettings.IsFrameLocked(self.name) then
            return
        end

        container.isMoving = true

        if (util.GetKeyModifier() == PTOptions.FrameDrag.AltMoveKey) == PTOptions.FrameDrag.MoveAll then
            container:StartMoving()
            container:SetUserPlaced(false) -- StartMoving sets this and needs to be reverted
            self:RemoveToplevel()
            return
        end

        container.bulkMovement = true

        local moveContainer = PTUnitFrameGroup.moveContainer
        moveContainer:ClearAllPoints()
        moveContainer:SetPoint("TOPLEFT", 0, 0)
        -- If the container doesn't have a size, it doesn't move
        moveContainer:SetWidth(1)
        moveContainer:SetHeight(1)
        local movingGroups = {}
        for _, group in pairs(Puppeteer.UnitFrameGroups) do
            if not PuppeteerSettings.IsFrameLocked(group.name) and group:GetContainer():IsVisible() then
                group:RemoveToplevel()
                local gc = group:GetContainer()
                local xOffset = gc:GetLeft()
                local yOffset = gc:GetTop() - GetScreenHeight()
                gc:ClearAllPoints()
                gc:SetPoint("TOPLEFT", moveContainer, "TOPLEFT", xOffset, yOffset)
                table.insert(movingGroups, group)
            end
        end
        moveContainer.groups = movingGroups
        moveContainer:StartMoving()
    end)

    container:SetScript("OnMouseUp", function()
        local button = arg1

        if button == "RightButton" and MouseIsOver(self.header) and self.header:IsVisible() then
            ContextMenu.FrameGroup = self
            ContextMenu:SetToggleState(false)
            ContextMenu:SetToggleState(true, container, container:GetWidth(), container:GetHeight())
            PlaySound("igMainMenuOpen")
            return
        end

        if (button ~= "LeftButton" or not container.isMoving) then
            return
        end

        container.isMoving = false

        if not container.bulkMovement then
            container:StopMovingOrSizing()
            self:ApplyToplevel()
            util.ConvertAnchor(container, PuppeteerSettings.GetFramePosition(self.name))
            return
        end

        container.bulkMovement = false

        local moveContainer = PTUnitFrameGroup.moveContainer
        moveContainer:StopMovingOrSizing()
        for _, group in pairs(moveContainer.groups) do
            group:ApplyToplevel()
            local gc = group:GetContainer()
            util.ConvertAnchor(gc, PuppeteerSettings.GetFramePosition(group.name))
        end
        -- Prevent container from potentially blocking mouse by setting it back to 0 size
        moveContainer:SetWidth(0)
        moveContainer:SetHeight(0)
    end)

    container:SetScript("OnHide", function()
        if not container.isMoving then
            return
        end
        local prevArg = arg1
        arg1 = "LeftButton"
        container:GetScript("OnMouseUp")()
        arg1 = prevArg
    end)

    local header = CreateFrame("Frame", "$parentHeader", container)
    self.header = header
    header:SetPoint("TOPLEFT", container, 0, 0)
    header:SetBackdrop({bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background"})
    self:UpdateHeaderColor()

    local label = header:CreateFontString(header, "OVERLAY", "GameFontNormal")
    self.label = label
    label:SetPoint("CENTER", header, "CENTER", 0, 0)
    label:SetText(self.name)

    local borderFrame = CreateFrame("Frame", "$parentBorder", container)
    self.borderFrame = borderFrame
    borderFrame:SetPoint("CENTER", container, 0, 0)

    self:ApplyProfile()
end

function PTUnitFrameGroup:ApplyProfile()
    local profile = self:GetProfile()
    
    local borderFrame = self.borderFrame
    if profile.BorderStyle == "Tooltip" then
        borderFrame:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 17, 
            tile = true, tileSize = 17})
    elseif profile.BorderStyle == "Dialog Box" then
        borderFrame:SetBackdrop({edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 24, 
            tile = true, tileSize = 24})
    else
        borderFrame:SetBackdrop({})
    end
end

function PTUnitFrameGroup:UpdateUIPositions()
    local profile = self:GetProfile()
    local profileWidth = profile.Width
    local profileHeight = profile:GetHeight()
    local maxUnitsInAxis = profile.MaxUnitsInAxis
    local orientation = profile.Orientation
    local headerEnabled = not PuppeteerSettings.IsTitleHidden(self.name)
    local headerHeight = headerEnabled and 20 or 0

    local sortedUIs = self:GetSortedUIs()
    local splitSortedUIs = {}
    -- With separate range windows, each window keeps its own column/row even when empty
    local keepEmptyGroups = profile.SortUnitsBy == "Distance" and PTOptions.DistanceSortLayout ~= "Single"
    for _, group in ipairs(sortedUIs) do
        local currentTable = {}
        local unitsUntilShift = maxUnitsInAxis
        for _, ui in ipairs(group) do
            if unitsUntilShift == 0 then
                table.insert(splitSortedUIs, currentTable)
                currentTable = {}
                unitsUntilShift = maxUnitsInAxis
            end
            table.insert(currentTable, ui)
            unitsUntilShift = unitsUntilShift - 1
        end
        if table.getn(currentTable) > 0 or keepEmptyGroups then
            table.insert(splitSortedUIs, currentTable)
        end
    end
    if keepEmptyGroups then -- Drop trailing empty lists so the frame doesn't reserve space for them
        while table.getn(splitSortedUIs) > 0 and table.getn(splitSortedUIs[table.getn(splitSortedUIs)]) == 0 do
            table.remove(splitSortedUIs)
        end
    end

    -- IMPORTANT: "Column" does not necessarily mean vertical!
    local largestColumn = orientation == "Vertical" and profile.MinUnitsY or profile.MinUnitsX
    for _, column in ipairs(splitSortedUIs) do
        largestColumn = math.max(largestColumn, table.getn(column))
    end

    local xSpacing = profile.HorizontalSpacing
    local ySpacing = profile.VerticalSpacing
    for columnIndex, column in ipairs(splitSortedUIs) do
        for i, ui in ipairs(column) do -- Column is guaranteed to be less than max units
            local container = ui:GetRootContainer()
            local x = orientation == "Vertical" and ((profileWidth + xSpacing) * (columnIndex - 1)) or ((profileWidth + xSpacing) * (i - 1))
            local y = orientation == "Vertical" and ((profileHeight + ySpacing) * (i - 1)) or ((profileHeight + ySpacing) * (columnIndex - 1))
            container:SetPoint("TOPLEFT", self.container, "TOPLEFT", x, -y - headerHeight)
        end
    end

    local largestRow = math.max(table.getn(splitSortedUIs), orientation == "Vertical" and profile.MinUnitsX or profile.MinUnitsY)

    
    --largestRow = math.max(largestRow, 1)
    --largestColumn = math.max(largestColumn, 1)

    local width = orientation == "Vertical" and (profileWidth * largestRow + (xSpacing * (largestRow - 1))) or (profileWidth * largestColumn + (xSpacing * (largestColumn - 1)))
    width = math.max(width, profileWidth) -- Prevent width from being 0
    local height = orientation == "Vertical" and (profileHeight * largestColumn + (ySpacing * (largestColumn - 1))) or (profileHeight * largestRow + (ySpacing * (largestRow - 1)))
    height = math.max(height, 0) + headerHeight -- An empty group can compute a negative height
    self.container:SetWidth(width)
    self.container:SetHeight(height)

    local header = self.header
    if headerEnabled then
        header:Show()
        header:SetWidth(width)
        header:SetHeight(headerHeight)
    else
        header:Hide()
    end

    local borderPadding = 0
    if profile.BorderStyle == "Tooltip" then
        borderPadding = 10
    elseif profile.BorderStyle == "Dialog Box" then
        borderPadding = 18
    end
    self.borderFrame:SetWidth(width + borderPadding)
    self.borderFrame:SetHeight(height + borderPadding)

    local label = self.label
    label:SetPoint("CENTER", header, "CENTER", 0, 0)
end

-- Returns an array with the index being the group number, and the value being an array of units
function PTUnitFrameGroup:GetSortedUIs()
    local profile = self:GetProfile()
    local uis = self.uis
    local groups = {}
    
    if self.environment == "raid" and profile.SplitRaidIntoGroups and not self.petGroup then
        for i = 1, 8 do
            groups[i] = {}
        end
        local raidUnits = PTUtil.RaidUnits
        local numRaidMembers = GetNumRaidMembers()
        for i = 1, numRaidMembers do
            local _, _, subgroup = GetRaidRosterInfo(i)
            local group = groups[subgroup]
            table.insert(group, uis[raidUnits[i]])
        end
        -- If testing, fill empty slots with fake players
        if Puppeteer.TestUI then
            for groupNumber = 1, 8 do
                local group = groups[groupNumber]
                for frameNumber = 1, 5 do
                    if not group[frameNumber] then
                        numRaidMembers = numRaidMembers + 1
                        table.insert(group, uis[raidUnits[numRaidMembers]])
                    end
                end
            end
        end
    else
        groups[1] = {}
        local group = groups[1]
        for _, ui in pairs(uis) do
            if ui:IsShown() then
                table.insert(group, ui)
            end
        end
    end

    local sortedGroups = {}
    if profile.SortUnitsBy == "ID" then
        for groupNumber, group in ipairs(groups) do
            if table.getn(group) > 0 then
                local groupSet = {} -- Convert group UI array to a set with the key as the Unit ID
                for _, ui in ipairs(group) do
                    groupSet[ui:GetUnit()] = ui
                end
                if self.environment == "raid" then
                    if not self.petGroup then -- Should already be sorted if we're not dealing with the pets
                        table.insert(sortedGroups, group)
                    else -- Pets need to be sorted manually
                        local sortedGroup = {}
                        for _, unit in ipairs(self.units) do -- Iterate through all unit IDs this UI group can handle, in order
                            if groupSet[unit] then
                                table.insert(sortedGroup, groupSet[unit])
                            end
                        end
                        table.insert(sortedGroups, sortedGroup)
                    end
                else
                    local sortedGroup = {}
                    for _, unit in ipairs(self.units) do -- Iterate through all unit IDs this UI group can handle, in order
                        if groupSet[unit] then
                            table.insert(sortedGroup, groupSet[unit])
                        end
                    end
                    table.insert(sortedGroups, sortedGroup)
                end
            end
        end
    elseif profile.SortUnitsBy == "Name" then
        for groupNumber, group in ipairs(groups) do
            if table.getn(group) > 0 then
                table.sort(group, function(a, b)
                    local aName = UnitName(a:GetUnit()) or a.fakeStats.name or a:GetUnit()
                    local bName = UnitName(b:GetUnit()) or b.fakeStats.name or b:GetUnit()
                    return aName < bName
                end)
                table.insert(sortedGroups, group)
            end
        end
    elseif profile.SortUnitsBy == "Distance" then
        self:UpdateDistanceBands()
        local bands = self.distanceBands
        local unitOrder = {}
        for i, unit in ipairs(self.units) do
            unitOrder[unit] = i
        end
        local lastBand = PTUnitFrameGroup.GetLastDistanceBand()
        local lists = {}
        for i = 1, lastBand do
            lists[i] = {}
        end
        for _, group in ipairs(groups) do
            for _, ui in ipairs(group) do
                local band = bands[ui:GetUnit()] or lastBand
                table.insert(lists[math.min(band, lastBand)], ui)
            end
        end
        local byUnitOrder = function(a, b)
            return (unitOrder[a:GetUnit()] or 9999) < (unitOrder[b:GetUnit()] or 9999)
        end
        local single = PTOptions.DistanceSortLayout == "Single"
        local singleList = {}
        for _, list in ipairs(lists) do
            table.sort(list, byUnitOrder)
            if single then
                for _, ui in ipairs(list) do
                    table.insert(singleList, ui)
                end
            else
                table.insert(sortedGroups, list)
            end
        end
        if single then
            table.insert(sortedGroups, singleList)
        end
    elseif profile.SortUnitsBy == "Class Name" then
        for groupNumber, group in ipairs(groups) do
            if table.getn(group) > 0 then
                table.sort(group, function(a, b)
                    local aName = util.GetClass(a:GetUnit()) or a.fakeStats.class
                    local bName = util.GetClass(b:GetUnit()) or b.fakeStats.class
                    return aName < bName
                end)
                table.insert(sortedGroups, group)
            end
        end
    end
    local sortByRole = self.sortByRole
    for _, group in ipairs(sortedGroups) do
        if sortByRole then
            local rolePriority = {
                ["Tank"] = 1,
                ["Healer"] = 2,
                ["Damage"] = 3
            }
            local groupCopy = util.CloneTable(group)
            local roleSorter = function(a, b)
                if not a or not b then
                    return false
                end
                local aRank = ((rolePriority[a:GetRole()] or 4) * 1000) + util.IndexOf(groupCopy, a) + 
                    (UnitIsUnit("player", a:GetUnit()) and 0 or 100) + (UnitIsUnit("pet", a:GetUnit()) and 0 or 99)
                local bRank = ((rolePriority[b:GetRole()] or 4) * 1000) + util.IndexOf(groupCopy, b) + 
                    (UnitIsUnit("player", b:GetUnit()) and 0 or 100) + (UnitIsUnit("pet", b:GetUnit()) and 0 or 99)
                return aRank < bRank
            end
            table.sort(group, roleSorter)
        end
        for _, ui in ipairs(group) do
            ui:UpdateRole()
        end
    end
    return sortedGroups
end

function PTUnitFrameGroup:GetProfile()
    return self.profile
end

-- Moves units between the distance lists as they cross the range limits
local distanceSortUpdater = CreateFrame("Frame", "PTDistanceSortUpdater")
local nextDistanceSort = 0
distanceSortUpdater:SetScript("OnUpdate", function()
    local time = GetTime()
    if time < nextDistanceSort then
        return
    end
    nextDistanceSort = time + Perf("DistanceSortInterval", DISTANCE_SORT_INTERVAL)
    local groups = Puppeteer.UnitFrameGroups
    if not groups then
        return
    end
    for _, group in pairs(groups) do
        local profile = group:GetProfile()
        if profile and profile.SortUnitsBy == "Distance" and group.container and group.container:IsShown()
                and group:UpdateDistanceBands() then
            group:UpdateUIPositions()
        end
    end
end)

-- /ptranges [limits] [separate|single]: shows or sets the range windows of the Distance sort for this character
getfenv(0).SLASH_PTRANGES1 = "/ptranges"
getfenv(0).SlashCmdList["PTRANGES"] = function(msg)
    local function out(text)
        DEFAULT_CHAT_FRAME:AddMessage("|cff88ccff[Puppeteer]|r "..text)
    end
    msg = string.lower(msg or "")
    local changed = false
    if string.find(msg, "single") then
        PTOptions.DistanceSortLayout = "Single"
        changed = true
    elseif string.find(msg, "separate") then
        PTOptions.DistanceSortLayout = "Separate"
        changed = true
    end
    if string.find(msg, "%d") then
        PTOptions.DistanceSortWindows = table.concat(PTUnitFrameGroup.ParseDistanceLimits(msg), ", ")
        changed = true
    end
    if changed then
        Puppeteer.UpdateUnitFrameGroups()
    end
    out("Range windows: "..(PTOptions.DistanceSortWindows or "25, 45").."  Layout: "..(PTOptions.DistanceSortLayout or "Separate")
        .."  Hide info in last window: "..tostring(PTOptions.HideInfoInLastWindow ~= false))
    if not changed then
        out("Usage: /ptranges 8 25 45   |   /ptranges single   |   /ptranges separate")
    end
end
