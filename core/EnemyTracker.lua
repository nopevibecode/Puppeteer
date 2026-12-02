-- An experimental feature that tracks enemies

local util = PTUtil

if not util.IsSuperWowPresent() then
    return
end

util.SetEnvironment(Puppeteer)

local function isUnitRelevant(unit)
    return UnitCanAttack("player", unit) and UnitHealth(unit) > 0 and UnitIsConnected(unit) and UnitExists(unit) 
        and (UnitAffectingCombat(unit) or UnitIsUnit(unit, "target") or UnitIsUnit(unit, "pettarget"))
end

local isUnitNearby = util.CanClientGetPreciseDistance(true) and
function(unit)
    return util.GetDistanceTo(unit) < 60
end
or
function() return true end

-- PvP mode: track hostile players (no pets or NPCs) within 60 yds, in or out of combat.
-- Found through nameplates, their casts, the raw combat log (SuperWoW), target, mouseover and combat events.
-- Dropped when dead, past 62 yds, or not visible for 5 seconds.
local PVP_ADD_RANGE = 60
local PVP_DROP_RANGE = 62
local PVP_UNSEEN_TIMEOUT = 5
local PVP_UPDATE_INTERVAL = 0.5

-- Timings tunable in Settings > Performance (saved per character)
local function Perf(key, default)
    local performance = PTOptions and PTOptions.Performance
    return performance and performance[key] or default
end

local pvpLastSeen = {} -- Key: GUID | Value: Last time the enemy was seen in range
-- Combat log GUIDs that aren't hostile players (friends, NPCs, pets) are skipped for a while, since raids log constantly
local COMBATLOG_SKIP_TIME = 10
local combatLogSkipUntil = {} -- Key: GUID | Value: Time until which the GUID is skipped
local nextCombatLogSkipCleanup = 0
local notNameplates = {} -- WorldFrame children known not to be nameplates
local getPreciseDistance = util.CanClientGetPreciseDistance(true) and util.GetDistanceTo or nil

local function IsPvPMode()
    return PuppeteerSettings.IsExperimentEnabled("EnemyPvP")
end

local function GetEnemyDistance(guid)
    if getPreciseDistance then
        return getPreciseDistance(guid)
    end
    return 0 -- Unknown distance: treat as in range
end

local function IsPvPCandidate(guid)
    return guid and UnitExists(guid) and UnitIsPlayer(guid) and UnitCanAttack("player", guid)
        and not UnitIsDeadOrGhost(guid) and UnitIsVisible(guid)
end

-- Known enemy players: once an enemy player's GUID has been seen, it's checked directly on every update, so they're
-- found in range even without a nameplate or any combat. In battlegrounds the list follows the scoreboard.
local KNOWN_ENEMY_FORGET_TIME = 300 -- Outside battlegrounds, forget enemies not seen for 5 minutes
local knownEnemies = {} -- Key: GUID | Value: Name
local knownEnemyNames = {} -- Key: Name | Value: GUID
local knownEnemySeen = {} -- Key: GUID | Value: Last time the GUID existed
local f -- The tracker frame, created further down

local function RememberEnemy(guid)
    if knownEnemies[guid] then
        return
    end
    local name = UnitName(guid)
    if not name then
        return
    end
    knownEnemies[guid] = name
    knownEnemyNames[name] = guid
    knownEnemySeen[guid] = GetTime()
end

local function ForgetEnemy(guid)
    local name = knownEnemies[guid]
    if name and knownEnemyNames[name] == guid then
        knownEnemyNames[name] = nil
    end
    knownEnemies[guid] = nil
    knownEnemySeen[guid] = nil
end

local function ForgetAllEnemies()
    util.ClearTable(knownEnemies)
    util.ClearTable(knownEnemyNames)
    util.ClearTable(knownEnemySeen)
end

-- The combat log is only read where enemy players can be: never in raids and dungeons, and in battlegrounds only
-- while someone on the enemy scoreboard hasn't been seen yet (people join and leave during a match).
local SCOREBOARD_INTERVAL = 10
local zoneKind = "world" -- "world", "battleground" or "pve"
local needCombatLog = true
local listeningToCombatLog = false
local nextScoreboardRequest = 0
local scoreboardEnemyNames = {}

local function UpdateCombatLogListening()
    local listen = f.trackingEnabled and IsPvPMode() and zoneKind ~= "pve"
        and (zoneKind ~= "battleground" or needCombatLog)
    listen = listen and true or false
    if listen ~= listeningToCombatLog then
        listeningToCombatLog = listen
        if listen then
            f:RegisterEvent("RAW_COMBATLOG")
        else
            f:UnregisterEvent("RAW_COMBATLOG")
        end
    end
end

local function UpdateZoneKind()
    local kind = "world"
    local inInstance, instanceType = IsInInstance()
    for i = 1, (MAX_BATTLEFIELD_QUEUES or 3) do
        if GetBattlefieldStatus(i) == "active" then
            kind = "battleground"
            break
        end
    end
    if kind == "world" and inInstance then
        kind = instanceType == "pvp" and "battleground" or "pve"
    end
    if kind ~= zoneKind then
        zoneKind = kind
        ForgetAllEnemies() -- Different place, different people
        needCombatLog = true
        nextScoreboardRequest = 0
    end
    UpdateCombatLogListening()
end

local function OnScoreboardUpdate()
    if zoneKind ~= "battleground" then
        return
    end
    local myFaction = UnitFactionGroup("player") == "Alliance" and 1 or 0
    util.ClearTable(scoreboardEnemyNames)
    local enemyCount = 0
    for i = 1, GetNumBattlefieldScores() do
        local name, _, _, _, _, faction = GetBattlefieldScore(i)
        if name and faction ~= myFaction then
            scoreboardEnemyNames[name] = true
            enemyCount = enemyCount + 1
        end
    end
    if enemyCount == 0 then -- Empty or filtered to your own faction: don't trust it
        needCombatLog = true
        UpdateCombatLogListening()
        return
    end
    for guid, name in pairs(knownEnemies) do
        if not scoreboardEnemyNames[name] then -- Left the battleground
            ForgetEnemy(guid)
        end
    end
    local missing = false
    for name in pairs(scoreboardEnemyNames) do
        if not knownEnemyNames[name] then
            missing = true
            break
        end
    end
    needCombatLog = missing
    UpdateCombatLogListening()
end

local function TryAddPvPEnemy(guid)
    if not IsPvPCandidate(guid) or UnitIsCharmed("player") then
        return
    end
    RememberEnemy(guid)
    if GetEnemyDistance(guid) > PVP_ADD_RANGE then
        return
    end
    pvpLastSeen[guid] = GetTime()
    if not IsGuidUnitType(guid, "enemy") then
        SetGuidUnitType(guid, "enemy")
    end
end

-- SuperWoW returns the unit's GUID from GetName(1) on a nameplate
local function ScanNameplates()
    local children = {WorldFrame:GetChildren()}
    for _, frame in ipairs(children) do
        if not notNameplates[frame] then
            local name = frame:GetName(1)
            if name and string.sub(name, 1, 2) ~= "0x" then
                notNameplates[frame] = true
            elseif name and frame:IsVisible() then
                TryAddPvPEnemy(name)
            end
        end
    end
end

local function TryAddCombatLogGuid(guid, time)
    local skipUntil = combatLogSkipUntil[guid]
    if skipUntil and skipUntil > time then
        return
    end
    if UnitExists(guid) and (not UnitIsPlayer(guid) or not UnitCanAttack("player", guid)) then
        combatLogSkipUntil[guid] = time + Perf("CombatLogSkipTime", COMBATLOG_SKIP_TIME)
        return
    end
    TryAddPvPEnemy(guid)
end

local function PvP_OnEvent()
    if event == "RAW_COMBATLOG" then -- arg2: the combat log text with GUIDs instead of names
        local time = GetTime()
        if time > nextCombatLogSkipCleanup then
            nextCombatLogSkipCleanup = time + 60
            util.ClearTable(combatLogSkipUntil)
        end
        for guid in string.gfind(arg2 or "", "0x%x+") do
            TryAddCombatLogGuid(guid, time)
        end
        return
    end
    local guid
    if event == "PLAYER_TARGET_CHANGED" then
        guid = UnitGUID("target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        guid = UnitGUID("mouseover")
    elseif event == "UNIT_CASTEVENT" then
        guid = arg1
    elseif arg1 then
        guid = UnitGUID(arg1) or arg1
    end
    TryAddPvPEnemy(guid)
end

local nextPvPUpdate = 0
local function PvP_OnUpdate()
    local time = GetTime()
    if time < nextPvPUpdate then
        return
    end
    nextPvPUpdate = time + Perf("EnemyUpdateInterval", PVP_UPDATE_INTERVAL)

    local enemyUnits = CustomUnitsMap["enemy"]
    if not enemyUnits then
        return
    end
    for _, unit in ipairs(enemyUnits) do
        local guid = CustomUnitGUIDMap[unit]
        if guid then
            local remove = false
            if not UnitExists(guid) or not UnitIsVisible(guid) then
                remove = time - (pvpLastSeen[guid] or 0) > PVP_UNSEEN_TIMEOUT
            elseif UnitIsDeadOrGhost(guid) or not UnitCanAttack("player", guid) or not UnitIsPlayer(guid) then
                remove = true
            elseif GetEnemyDistance(guid) > PVP_DROP_RANGE then
                remove = true
            else
                pvpLastSeen[guid] = time
            end
            if remove then
                SetCustomUnitGuid(unit, nil)
                pvpLastSeen[guid] = nil
            end
        end
    end

    -- Known enemies are checked directly
    for guid in pairs(knownEnemies) do
        if UnitExists(guid) then
            knownEnemySeen[guid] = time
            if not IsGuidUnitType(guid, "enemy") then
                TryAddPvPEnemy(guid)
            end
        elseif zoneKind ~= "battleground" and time - (knownEnemySeen[guid] or 0) > KNOWN_ENEMY_FORGET_TIME then
            ForgetEnemy(guid)
        end
    end

    if zoneKind == "battleground" and time > nextScoreboardRequest then
        nextScoreboardRequest = time + Perf("ScoreboardInterval", SCOREBOARD_INTERVAL)
        RequestBattlefieldScoreData()
    end

    ScanNameplates()
end

f = CreateFrame("Frame", "PTEnemyUpdater")

f:SetScript("OnEvent", function()
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" or event == "UPDATE_BATTLEFIELD_STATUS" then
        UpdateZoneKind()
        return
    end
    if event == "UPDATE_BATTLEFIELD_SCORE" then
        OnScoreboardUpdate()
        return
    end
    if IsPvPMode() then
        PvP_OnEvent()
        return
    end
    if event == "UNIT_CASTEVENT" or event == "RAW_COMBATLOG" then
        return
    end
    local unit = arg1
    if event == "PLAYER_TARGET_CHANGED" then
        unit = "target"
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        unit = UnitGUID("mouseover")
    end

    if UnitCanAttack("player", unit) and not UnitIsCharmed("player") and (UnitAffectingCombat(unit) or (unit == "target" and UnitHealth(unit) > 0)) then
        if not CustomUnitsMap["enemy"] then
            return
        end

        local guid = UnitGUID(unit)
        if IsGuidUnitType(guid, "enemy") then -- Already enemy
            return
        end

        local enemyUnits = CustomUnitsMap["enemy"]
        if not enemyUnits then
            return
        end

        if not util.IsReallyInInstance() and (not UnitAffectingCombat("player") or not isUnitNearby(unit)) 
                and (unit ~= "target" or not UnitCanAttack("player", unit)) then
            return
        end

        for _, enemyUnit in ipairs(enemyUnits) do
            if CustomUnitGUIDMap[enemyUnit] then
                if not isUnitRelevant(enemyUnit) then
                    SetCustomUnitGuid(enemyUnit, nil)
                    SetCustomUnitGuid(enemyUnit, guid)
                    return
                end
            end
        end

        SetGuidUnitType(guid, "enemy")
    end
end)

local nextUpdate = GetTime() + 0.25
local EnemyTracker_OnUpdate = function()
    if IsPvPMode() then
        PvP_OnUpdate()
        return
    end
    if GetTime() > nextUpdate then
        nextUpdate = GetTime() + 0.25

        local enemyUnits = CustomUnitsMap["enemy"]
        if not enemyUnits then
            return
        end
        local maxEnemies = table.getn(enemyUnits)
        local lastIndex = 0
        for i, unit in ipairs(enemyUnits) do
            if CustomUnitGUIDMap[unit] then
                if isUnitRelevant(unit) then
                    lastIndex = i
                end
            end
        end

        for i = lastIndex + 1, maxEnemies do -- Remove the irrelevant enemies after the last relevant one
            local enemyUnit = enemyUnits[i]
            if CustomUnitGUIDMap[enemyUnit] then
                SetCustomUnitGuid(enemyUnit, nil)
            end
        end
    end
end

function SetEnemyTrackingEnabled(trackEnemies)
    if trackEnemies then
        f:RegisterEvent("UNIT_COMBAT")
        f:RegisterEvent("UNIT_FLAGS")
        f:RegisterEvent("PLAYER_TARGET_CHANGED")
        f:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
        f:RegisterEvent("UNIT_CASTEVENT")
        f:RegisterEvent("PLAYER_ENTERING_WORLD")
        f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        f:RegisterEvent("UPDATE_BATTLEFIELD_STATUS")
        f:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
        f:SetScript("OnUpdate", EnemyTracker_OnUpdate)
        f.trackingEnabled = true
        UpdateZoneKind() -- Also registers RAW_COMBATLOG when needed
    else
        f.trackingEnabled = false
        f:UnregisterAllEvents()
        listeningToCombatLog = false
        f:SetScript("OnUpdate", nil)
        for _, unit in ipairs(CustomUnitsMap["enemy"]) do
            SetCustomUnitGuid(unit, nil)
        end
        util.ClearTable(pvpLastSeen)
        ForgetAllEnemies()
    end
end

-- /ptenemies: shows what the PvP enemy tracking is doing
getfenv(0).SLASH_PTENEMIES1 = "/ptenemies"
getfenv(0).SlashCmdList["PTENEMIES"] = function()
    local known, inRange = 0, 0
    for guid in pairs(knownEnemies) do
        known = known + 1
        if IsGuidUnitType(guid, "enemy") then
            inRange = inRange + 1
        end
    end
    local scoreboard = 0
    for _ in pairs(scoreboardEnemyNames) do
        scoreboard = scoreboard + 1
    end
    DEFAULT_CHAT_FRAME:AddMessage("|cff88ccff[Puppeteer]|r Zone: "..zoneKind.."  PvP mode: "..tostring(IsPvPMode())
        .."  Reading combat log: "..tostring(listeningToCombatLog))
    DEFAULT_CHAT_FRAME:AddMessage("|cff88ccff[Puppeteer]|r Known enemy players: "..known.." ("..inRange.." listed)"
        ..(zoneKind == "battleground" and ("  On enemy scoreboard: "..scoreboard) or ""))
end

RegisterCustomUnits("enemy", 40)


-- Enemy buffs from the combat log. Some servers don't send enemy players' buffs to the client (UnitBuff returns
-- nothing), so Magic buffs cast during the fight are rebuilt from what the client does see:
-- - SuperWoW cast events: an enemy player casting a Magic buff on themselves or another enemy player (exact spell)
-- - "X gains Y." lines for enemy players, and "fades", "is removed" and "dies" lines to clear them
-- Buffs that were up before the enemy came near you can't be seen this way.
EnemyLogBuffs = {}
local LOG_BUFF_DEFAULT_DURATION = 30
local LOG_BUFF_UPDATE_INTERVAL = 0.5
local MISSING_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local logBuffs = {} -- Key: Unit name | Value: {Key: Buff name | Value: buff}
local magicSpellByName = {} -- Key: Spell name | Value: Spell ID, learned from cast events

-- Common purgeable buffs, used when a "gains" line names a buff whose cast wasn't seen
local KNOWN_MAGIC_BUFFS = {
    ["Power Word: Shield"] = {"Spell_Holy_PowerWordShield", 30},
    ["Renew"] = {"Spell_Holy_Renew", 15},
    ["Power Infusion"] = {"Spell_Holy_PowerInfusion", 15},
    ["Inner Fire"] = {"Spell_Holy_InnerFire", 600},
    ["Fear Ward"] = {"Spell_Holy_Excorcism", 600},
    ["Ice Barrier"] = {"Spell_Ice_Lament", 60},
    ["Mana Shield"] = {"Spell_Shadow_DetectLesserInvisibility", 60},
    ["Arcane Power"] = {"Spell_Nature_Lightning", 15},
    ["Presence of Mind"] = {"Spell_Nature_EnchantArmor", 30},
    ["Fire Ward"] = {"Spell_Fire_FireArmor", 30},
    ["Frost Ward"] = {"Spell_Frost_FrostWard", 30},
    ["Blessing of Freedom"] = {"Spell_Holy_SealOfValor", 16},
    ["Blessing of Protection"] = {"Spell_Holy_SealOfProtection", 10},
    ["Divine Favor"] = {"Spell_Holy_Heal", 30},
    ["Rejuvenation"] = {"Spell_Nature_Rejuvenation", 12},
    ["Regrowth"] = {"Spell_Nature_ResistNature", 21},
    ["Innervate"] = {"Spell_Nature_Lightning", 20},
    ["Nature's Swiftness"] = {"Spell_Nature_RavenForm", 30},
    ["Barkskin"] = {"Spell_Nature_StoneClawTotem", 15},
    ["Lightning Shield"] = {"Spell_Nature_LightningShield", 600}
}

local function ToPattern(format)
    if not format then
        return nil
    end
    local pattern = string.gsub(format, "([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    pattern = string.gsub(pattern, "%%%%s", "(.+)")
    pattern = string.gsub(pattern, "%%%%d", "(%%d+)")
    return "^"..pattern.."$"
end
local GAINS_PATTERN = ToPattern(AURAADDEDOTHERHELPFUL or "%s gains %s.")
local FADES_PATTERN = ToPattern(AURAREMOVEDOTHER or "%s fades from %s.")
local REMOVED_PATTERN = ToPattern(AURADISPELOTHER or "%s's %s is removed.")
local DIES_PATTERN = ToPattern(UNITDIESOTHER or "%s dies.")

-- SuperAPI can put GUIDs in combat log text instead of names
local function ToName(unit)
    if unit and string.sub(unit, 1, 2) == "0x" then
        return UnitName(unit)
    end
    return unit
end

local function GetMagicDispelType(spellID)
    if not spellID or not GetSpellRecField then
        return nil
    end
    local ok, dispel = pcall(GetSpellRecField, spellID, "dispel")
    return ok and tonumber(dispel) or nil
end

local function GetSpellDurationSeconds(spellID)
    if spellID and GetSpellDuration then
        local ok, duration = pcall(GetSpellDuration, spellID)
        duration = ok and tonumber(duration)
        if duration and duration > 0 then
            return duration > 1000 and duration / 1000 or duration -- Milliseconds or seconds, depending on version
        end
    end
    return nil
end

local function GetSpellTextureByID(spellID)
    if spellID and SpellInfo then
        local _, _, texture = SpellInfo(spellID)
        if texture then
            return texture
        end
    end
    return nil
end

local function RefreshFramesFor(unitName)
    for _, group in pairs(UnitFrameGroups) do
        for _, ui in pairs(group.uis) do
            if ui:IsShown() then
                local unit = ui:GetResolvedUnit()
                if unit and UnitExists(unit) and UnitName(unit) == unitName then
                    ui:UpdateAuras()
                end
            end
        end
    end
end

local function AddLogBuff(unitName, buffName, spellID, casterGUID)
    if not unitName or not buffName then
        return
    end
    local known = KNOWN_MAGIC_BUFFS[buffName]
    local duration = GetSpellDurationSeconds(spellID) or (known and known[2]) or LOG_BUFF_DEFAULT_DURATION
    local texture = GetSpellTextureByID(spellID) or (known and "Interface\\Icons\\"..known[1]) or MISSING_ICON
    local time = GetTime()
    local buffs = logBuffs[unitName]
    if not buffs then
        buffs = {}
        logBuffs[unitName] = buffs
    end
    local existing = buffs[buffName]
    if existing and existing.time.startTime > time - 1 then
        return -- Same buff seen twice (its cast, then its "gains" line)
    end
    buffs[buffName] = {name = buffName, id = spellID, texture = texture, stacks = 1, type = "Magic", fromCombatLog = true,
        time = {startTime = time, endTime = time + duration, duration = duration, owner = casterGUID or "none"}}
    RefreshFramesFor(unitName)
end

local function RemoveLogBuff(unitName, buffName)
    local buffs = unitName and logBuffs[unitName]
    if buffs and buffs[buffName] then
        buffs[buffName] = nil
        RefreshFramesFor(unitName)
    end
end

-- Buffs seen for an enemy player, as aura objects for the frames (nil when none)
function EnemyLogBuffs.GetBuffs(unitName)
    local buffs = unitName and logBuffs[unitName]
    if not buffs or not next(buffs) then
        return nil
    end
    return buffs
end

local logBuffFrame = CreateFrame("Frame", "PTEnemyLogBuffs")
logBuffFrame:RegisterEvent("UNIT_CASTEVENT")
logBuffFrame:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_HOSTILEPLAYER_BUFFS")
logBuffFrame:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_OTHER")
logBuffFrame:RegisterEvent("CHAT_MSG_SPELL_BREAK_AURA")
logBuffFrame:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH")
logBuffFrame:SetScript("OnEvent", function()
    if event == "UNIT_CASTEVENT" then
        if arg3 ~= "CAST" then
            return
        end
        local caster, target, spellID = arg1, arg2, arg4
        if not caster or not UnitIsPlayer(caster) or not UnitCanAttack("player", caster) then
            return
        end
        if not target or target == "" then
            target = caster
        end
        if not UnitIsPlayer(target) or not UnitCanAttack("player", target) then
            return -- Only enemies buffing enemies; casts on your side are debuffs
        end
        if GetMagicDispelType(spellID) ~= 1 then
            return
        end
        local spellName = SpellInfo and SpellInfo(spellID)
        if spellName then
            magicSpellByName[spellName] = spellID
            AddLogBuff(UnitName(target), spellName, spellID, caster)
        end
        return
    end

    local message = arg1
    if not message then
        return
    end
    if event == "CHAT_MSG_SPELL_PERIODIC_HOSTILEPLAYER_BUFFS" then
        local _, _, unit, buffName = string.find(message, GAINS_PATTERN)
        if not unit then
            return
        end
        local spellID = magicSpellByName[buffName]
        if spellID or KNOWN_MAGIC_BUFFS[buffName] then
            AddLogBuff(ToName(unit), buffName, spellID)
        end
    elseif event == "CHAT_MSG_SPELL_AURA_GONE_OTHER" then
        local _, _, buffName, unit = string.find(message, FADES_PATTERN)
        if unit then
            RemoveLogBuff(ToName(unit), buffName)
        end
    elseif event == "CHAT_MSG_SPELL_BREAK_AURA" then
        local _, _, unit, buffName = string.find(message, REMOVED_PATTERN)
        if unit then
            RemoveLogBuff(ToName(unit), buffName)
        end
    elseif event == "CHAT_MSG_COMBAT_HOSTILE_DEATH" then
        local _, _, unit = string.find(message, DIES_PATTERN)
        local unitName = ToName(unit)
        if unitName and logBuffs[unitName] then
            logBuffs[unitName] = nil
            RefreshFramesFor(unitName)
        end
    end
end)

-- Drops buffs whose duration ran out (their "fades" line can be missed when out of range)
local nextLogBuffUpdate = 0
logBuffFrame:SetScript("OnUpdate", function()
    local time = GetTime()
    if time < nextLogBuffUpdate then
        return
    end
    nextLogBuffUpdate = time + LOG_BUFF_UPDATE_INTERVAL
    for unitName, buffs in pairs(logBuffs) do
        local changed = false
        for buffName, buff in pairs(buffs) do
            if time > buff.time.endTime then
                buffs[buffName] = nil
                changed = true
            end
        end
        if not next(buffs) then
            logBuffs[unitName] = nil
        end
        if changed then
            RefreshFramesFor(unitName)
        end
    end
end)
