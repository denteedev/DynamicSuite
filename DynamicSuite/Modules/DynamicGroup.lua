-- ============================================================================
-- DynamicGroup
-- Premade LFG Region & Composition Filter, 1-Click Sign-Up & Guild/Friend Auto-Invite Engine
-- Retail 12.1.5 / 12.1.7 (Interface 120105, 120107) | Strict ASCII (NonASCII: 0, HasBOM: False)
-- ============================================================================

local addonName = ...
local ADDON_FOLDER = (type(addonName) == "string" and addonName ~= "") and addonName or "DynamicSuite"

local function ResolveAddonVersion(folderName, fallback)
    local fb = fallback or "2.12.0"
    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
    if type(getMeta) == "function" then
        local ok, ver = pcall(getMeta, folderName or ADDON_FOLDER, "Version")
        if ok and type(ver) == "string" and ver ~= "" and not ver:find("@") then
            return ver:gsub("^[vV]", "")
        end
        if folderName ~= "DynamicSuite" then
            local ok2, ver2 = pcall(getMeta, "DynamicSuite", "Version")
            if ok2 and type(ver2) == "string" and ver2 ~= "" and not ver2:find("@") then
                return ver2:gsub("^[vV]", "")
            end
        end
    end
    return fb
end

local function CompareSemVer(vA, vB)
    local a1, a2, a3 = tostring(vA or "0.0.0"):gsub("^[vV]", ""):match("^(%d+)%.?(%d*)%.?(%d*)")
    local b1, b2, b3 = tostring(vB or "0.0.0"):gsub("^[vV]", ""):match("^(%d+)%.?(%d*)%.?(%d*)")
    local nA1, nA2, nA3 = tonumber(a1) or 0, tonumber(a2) or 0, tonumber(a3) or 0
    local nB1, nB2, nB3 = tonumber(b1) or 0, tonumber(b2) or 0, tonumber(b3) or 0
    if nA1 ~= nB1 then return (nA1 > nB1) and 1 or -1 end
    if nA2 ~= nB2 then return (nA2 > nB2) and 1 or -1 end
    if nA3 ~= nB3 then return (nA3 > nB3) and 1 or -1 end
    return 0
end

local function ShouldYieldToOtherInstall(addonFolder, standaloneName, thisVersion, globalTbl)
    local isAddOnLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
    local getAddOnEnableState = (C_AddOns and C_AddOns.GetAddOnEnableState) or _G.GetAddOnEnableState
    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
    local function isOtherEnabled(name)
        if type(isAddOnLoaded) == "function" and isAddOnLoaded(name) then
            return true
        end
        if type(getAddOnEnableState) == "function" then
            local pName = type(_G.UnitName) == "function" and _G.UnitName("player") or nil
            if type(pName) == "string" and pName ~= "" and pName ~= "Unknown" and pName ~= _G.UNKNOWNOBJECT then
                local ok, st = pcall(getAddOnEnableState, name, pName)
                if ok and type(st) == "number" and st > 0 then return true end
            end
            local ok2, st2 = pcall(getAddOnEnableState, name)
            if ok2 and type(st2) == "number" and st2 > 0 then return true end
        end
        return false
    end
    if addonFolder ~= "DynamicSuite" then
        if type(globalTbl) == "table" and globalTbl._loadedBySuite then
            local suiteVer = globalTbl._loadedVersion or globalTbl.version or globalTbl.VERSION or (_G.DynamicSuite and _G.DynamicSuite.version) or "2.12.0"
            if CompareSemVer(thisVersion, suiteVer) <= 0 then
                return true
            end
        end
        if isOtherEnabled("DynamicSuite") and type(getMeta) == "function" then
            local okS, sVer = pcall(getMeta, "DynamicSuite", "Version")
            if okS and type(sVer) == "string" and sVer ~= "" and not sVer:find("@") then
                if CompareSemVer(thisVersion, sVer) <= 0 then
                    return true
                end
            end
        end
    else
        if type(globalTbl) == "table" and globalTbl._loadedBySuite == false then
            local stLoadedVer = globalTbl._loadedVersion or globalTbl.version or globalTbl.VERSION or "0.0.0"
            if CompareSemVer(stLoadedVer, thisVersion) >= 0 then
                return true
            end
        end
        if isOtherEnabled(standaloneName) and type(getMeta) == "function" then
            local okV, stVer = pcall(getMeta, standaloneName, "Version")
            if okV and type(stVer) == "string" and stVer ~= "" and not stVer:find("@") then
                if CompareSemVer(stVer, thisVersion) > 0 then
                    return true
                end
            end
        end
    end
    return false
end

local VERSION = ResolveAddonVersion(ADDON_FOLDER, "2.12.0")
if ShouldYieldToOtherInstall(ADDON_FOLDER, "DynamicGroup", VERSION, _G.DynamicGroup) then
    return
end
local DG_NS = {}
local isInitialized = false

local function IsModuleDisabledInSuite(modName)
    local key = modName or "DynamicGroup"
    local shortK = key:gsub("^Dynamic", ""):lower()
    local db = _G.DynamicSuiteDB
    if type(db) == "table" then
        if type(db.disabledModules) == "table" and (db.disabledModules[key] or db.disabledModules[shortK]) then
            return true
        end
        if type(db.global) == "table" and type(db.global.disabledModules) == "table" and (db.global.disabledModules[key] or db.global.disabledModules[shortK]) then
            return true
        end
    end
    return false
end

local DynamicGroup = _G.DynamicGroup or CreateFrame("Frame", "DynamicGroupEngineFrame")
_G.DynamicGroup = DynamicGroup
DG_NS.DynamicGroup = DynamicGroup
DynamicGroup._loadedBySuite = (ADDON_FOLDER == "DynamicSuite")
DynamicGroup._loadedVersion = VERSION
DynamicGroup.version = VERSION

local ICON_CHECK        = "Interface\\AddOns\\" .. ADDON_FOLDER .. "\\Media\\Icons\\icon_check.tga"
local ICON_CHEVRON_DOWN = "Interface\\AddOns\\" .. ADDON_FOLDER .. "\\Media\\Icons\\icon_chevron_down.tga"
local ICON_CHEVRON_UP   = "Interface\\AddOns\\" .. ADDON_FOLDER .. "\\Media\\Icons\\icon_chevron_up.tga"
local ICON_COG          = "Interface\\AddOns\\" .. ADDON_FOLDER .. "\\Media\\Icons\\icon_cog.tga"

local function IsSecretValue(val)
    if val == nil then return false end
    if type(_G.canaccessvalue) == "function" then
        local ok, can = pcall(_G.canaccessvalue, val)
        if ok and can == false then return true end
    end
    if type(_G.issecretvalue) == "function" then
        local ok, sec = pcall(_G.issecretvalue, val)
        if ok and sec == true then return true end
    end
    return false
end

local function SafeReadableString(val)
    if val == nil or IsSecretValue(val) or type(val) ~= "string" then
        return nil
    end
    return val
end

local function IsPlayerInCombat()
    return type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown() == true
end

local function IsChatMessagingLocked()
    if C_ChatInfo and type(C_ChatInfo.InChatMessagingLockdown) == "function" then
        local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if ok and not IsSecretValue(locked) and locked == true then
            return true
        end
    end
    return false
end

local function IsEncounterActive()
    if type(_G.IsEncounterInProgress) == "function" then
        local ok, active = pcall(_G.IsEncounterInProgress)
        if ok and not IsSecretValue(active) and active == true then
            return true
        end
    end
    if _G.C_InstanceEncounter and type(_G.C_InstanceEncounter.IsEncounterInProgress) == "function" then
        local okIE, activeIE = pcall(_G.C_InstanceEncounter.IsEncounterInProgress)
        if okIE and not IsSecretValue(activeIE) and activeIE == true then
            return true
        end
    end
    return false
end

local function IsKeystoneActive()
    if C_ChallengeMode and type(C_ChallengeMode.IsChallengeModeActive) == "function" then
        local ok, active = pcall(C_ChallengeMode.IsChallengeModeActive)
        if ok and not IsSecretValue(active) and active == true then
            return true
        end
    end
    return false
end

local function SafeIsInGroup()
    if type(_G.IsInGroup) ~= "function" then return false end
    local ok, res = pcall(_G.IsInGroup)
    return ok and not IsSecretValue(res) and res == true
end

local function SafeIsInRaid()
    if type(_G.IsInRaid) ~= "function" then return false end
    local ok, res = pcall(_G.IsInRaid)
    return ok and not IsSecretValue(res) and res == true
end

local function SafeUnitIsGroupLeader(unit)
    if not unit or IsSecretValue(unit) or type(_G.UnitIsGroupLeader) ~= "function" then return false end
    local ok, res = pcall(_G.UnitIsGroupLeader, unit)
    return ok and not IsSecretValue(res) and res == true
end

local function SafeUnitIsGroupAssistant(unit)
    if not unit or IsSecretValue(unit) or type(_G.UnitIsGroupAssistant) ~= "function" then return false end
    local ok, res = pcall(_G.UnitIsGroupAssistant, unit)
    return ok and not IsSecretValue(res) and res == true
end

local function SafeGetNumGroupMembers()
    if type(_G.GetNumGroupMembers) ~= "function" then return 0 end
    local ok, n = pcall(_G.GetNumGroupMembers)
    if ok and not IsSecretValue(n) and type(n) == "number" then
        return n
    end
    return 0
end

local function SafeIsInGuild()
    if type(_G.IsInGuild) ~= "function" then return false end
    local ok, res = pcall(_G.IsInGuild)
    return ok and not IsSecretValue(res) and res == true
end

local function SafeGetActionButtonUseKeyDown()
    if _G.C_CVar and type(_G.C_CVar.GetCVarBool) == "function" then
        local ok, val = pcall(_G.C_CVar.GetCVarBool, "ActionButtonUseKeyDown")
        if ok and not IsSecretValue(val) then
            return val == true
        end
    end
    if type(_G.GetCVarBool) == "function" then
        local ok, val = pcall(_G.GetCVarBool, "ActionButtonUseKeyDown")
        if ok and not IsSecretValue(val) then
            return val == true
        end
    end
    return false
end

-- ============================================================================
-- 1. DEFAULTS, CONFLICT REGISTRY & REALM-TO-REGION LOOKUP TABLE
-- ============================================================================

DynamicGroup.CONFLICT_REGISTRY = {
    { addon = "PremadeGroupsFilter", label = "Premade Groups Filter", mode = "REPLACE", reason = "Overlaps with DynamicGroup Premade LFG Region & Composition Filter." },
    { addon = "PremadeRegionFilter", label = "Premade Region Filter", mode = "REPLACE", reason = "Overlaps with DynamicGroup Premade LFG Region Filter." },
    { addon = "EllesmereUIGroupFinder", label = "EllesmereUI Group Finder", mode = "YIELD", reason = "Lets EllesmereUI Group Finder handle overlapping list enhancements while keeping DynamicGroup's filters active." },
}

DynamicGroup.SUITE_CONFLICT_REGISTRY = {
    conflicts = { "PremadeGroupsFilter", "PremadeRegionFilter" },
    hardConflicts = { "PremadeGroupsFilter", "PremadeRegionFilter" },
    partialConflicts = { "EllesmereUIGroupFinder", "LFGListFilter", "WorldQuestTab", "EnhanceQoL", "Leatrix_Plus" },
    softConflicts = { "EllesmereUIGroupFinder", "LFGListFilter", "WorldQuestTab", "EnhanceQoL", "Leatrix_Plus" },
    yieldFeature = "overlapping Group Finder features",
    category = "LFG Filtering & Group Automation",
}

local DEFAULTS = {
    -- Tab 1: LFG Premade Filter & Regions
    lfgFilterEnabled = true,
    showPortalBar = true,
    enabledRegions = {
        OCE = true,
        USW = true,
        USC = true,
        USE = true,
        LATAM = true,
        BR = true,
    },
    overlayMode = "COMPACT",         -- Legacy synced key: "COMPACT" | "OFF"
    showEntryOverlay = true,
    minLeaderScore = 0,              -- 0 | 1500 | 2000 | 2500 | 2800 | 3000
    partyFitFilter = "ALL",          -- Legacy summary: "ALL" | "NEEDS_LUST" | "NEEDS_CR" | "NEEDS_BOTH"
    needsTank = false,
    needsHealer = false,
    needsDamage = false,
    noDuplicateClass = false,
    hasTank = false,
    hasHealer = false,
    hasLust = false,
    hasCR = false,
    filteredDungeons = {},           -- [dungeonCode] = true
    sortMode = "SMART_HIDE_FULL",    -- "SMART_HIDE_FULL" | "SCORE_DESC" | "OPEN_SLOTS" | "BLIZZARD"
    hideFullGroups = true,
    smartSort = true,
    rememberSearchText = true,
    lastSearchText = "",
    doubleClickSignUp = true,

    -- Tab 2: Whisper Auto-Invite & Ready Check
    enableWhisperInvite = true,
    whisperInviteScope = "GUILD_AND_FRIENDS", -- "ANYONE" | "GUILD_AND_FRIENDS"
    whisperInviteMode = "FRIENDS_AND_GUILD",  -- Legacy synced key
    whisperKeywords = "inv, invite, 123",
    autoConvertToRaid = true,
    autoPromoteFriendsTanks = false,
    autoAcceptRoleCheck = false,

    -- Tab 3: Party & Keystone Automation
    incomingInviteMode = nil,        -- Migrated on login or defaults to "FRIENDS_AND_GUILD"
    protectActiveQueues = true,
    announceInvites = true,
    autoInsertKeystone = true,
    autoRespondKeys = true,
    autoRespondKeysGuild = true,
    showGroupTeleportToast = true,
    oneClickSignUp = true,
    autoSelectRole = true,
    autoFillNote = true,
    persistentNote = "",
    appendIlvlToNote = true,
    autoRefreshInterval = 0,         -- 0 | 10 | 15 | 30

    -- UI State
    activeSubTab = 1,
    whisperDrawerExpanded = false,
    noteDrawerExpanded = false,
}

local REGION_ORDER = { "OCE", "USW", "USC", "USE", "LATAM", "BR" }

local REGION_COLORS = {
    OCE     = { r = 0.133, g = 0.827, b = 0.933, hex = "FF22D3EE" }, -- Cyan #22D3EE
    USW     = { r = 0.984, g = 0.573, b = 0.235, hex = "FFFB923C" }, -- Orange #FB923C
    ["US-W"]= { r = 0.984, g = 0.573, b = 0.235, hex = "FFFB923C" },
    USC     = { r = 0.980, g = 0.800, b = 0.082, hex = "FFFACC15" }, -- Gold #FACC15
    ["US-C"]= { r = 0.980, g = 0.800, b = 0.082, hex = "FFFACC15" },
    USE     = { r = 0.957, g = 0.447, b = 0.714, hex = "FFF472B6" }, -- Rose #F472B6
    ["US-E"]= { r = 0.957, g = 0.447, b = 0.714, hex = "FFF472B6" },
    BR      = { r = 0.204, g = 0.827, b = 0.600, hex = "FF34D399" }, -- Emerald #34D399
    LATAM   = { r = 0.753, g = 0.518, b = 0.988, hex = "FFC084FC" }, -- Violet #C084FC
    LA      = { r = 0.753, g = 0.518, b = 0.988, hex = "FFC084FC" }, -- Violet #C084FC
    EU      = { r = 0.376, g = 0.647, b = 0.980, hex = "FF60A5FA" }, -- Blue #60A5FA
    KR      = { r = 0.176, g = 0.831, b = 0.749, hex = "FF2DD4BF" }, -- Teal #2DD4BF
    TW      = { r = 0.176, g = 0.831, b = 0.749, hex = "FF2DD4BF" },
    CN      = { r = 0.176, g = 0.831, b = 0.749, hex = "FF2DD4BF" },
    OTHER   = { r = 0.176, g = 0.831, b = 0.749, hex = "FF2DD4BF" },
    UNKNOWN = { r = 0.580, g = 0.639, b = 0.722, hex = "FF94A3B8" }, -- Slate #94A3B8
}
DynamicGroup.REGION_COLORS = REGION_COLORS

local function GetRegionColor(regionKey)
    if regionKey and REGION_COLORS[regionKey] then
        return REGION_COLORS[regionKey]
    end
    return REGION_COLORS.UNKNOWN
end

function DynamicGroup:GetRegionColor(regionKey)
    return GetRegionColor(regionKey)
end

local REGION_META

local function FormatRegionTag(regionKey, customText)
    local safeKey = SafeReadableString(regionKey)
    local safeCustom = SafeReadableString(customText)
    local rc = GetRegionColor(safeKey)
    local meta = (safeKey and REGION_META and REGION_META[safeKey]) or nil
    local label = safeCustom or (meta and meta.badge) or ("[" .. (safeKey or "UNK") .. "]")
    return "|c" .. rc.hex .. label .. "|r"
end

REGION_META = {
    OCE     = { code = "OCE",   badge = "OCE",   pillLabel = "OCE",           title = "OCE - Oceanic (Sydney)" },
    USW     = { code = "USW",   badge = "USW",   pillLabel = "US-West",       title = "USW - West (Phoenix/Vegas)" },
    USC     = { code = "USC",   badge = "USC",   pillLabel = "US-Central",    title = "USC - Central (Chicago)" },
    USE     = { code = "USE",   badge = "USE",   pillLabel = "US-East",       title = "USE - East (Virginia/NY)" },
    LATAM   = { code = "LA",    badge = "LA",    pillLabel = "Latin America", title = "LA - Latin America" },
    BR      = { code = "BR",    badge = "BR",    pillLabel = "Brazil",        title = "BR - Brazil" },
    EU      = { code = "EU",    badge = "EU",    pillLabel = "Europe",        title = "EU - Europe" },
    KR      = { code = "KR",    badge = "KR",    pillLabel = "Korea",         title = "KR - Korea" },
    TW      = { code = "TW",    badge = "TW",    pillLabel = "Taiwan",        title = "TW - Taiwan" },
    CN      = { code = "CN",    badge = "CN",    pillLabel = "China",         title = "CN - China" },
    OTHER   = { code = "OTHER", badge = "OTHER", pillLabel = "Other",         title = "Other Region" },
    UNKNOWN = { code = "UNK",   badge = "UNK",   pillLabel = "Unknown",       title = "Unknown Region" },
}

local RAW_REALMS_BY_REGION = {
    OCE = {
        "Frostmourne", "Barthilas", "Thaurissan", "Jubei'Thos", "Gundrak",
        "Dreadmaul", "Nagrand", "Caelestrasz", "Saurfang", "Aman'Thul",
        "Khaz'goroth", "Dath'Remar", "Remulos", "Arugal", "Yojamba",
    },
    USW = {
        "Tichondrius", "Proudmoore", "Hyjal", "Kil'jaeden", "Blackrock",
        "Frostwolf", "Ner'zhul", "Silver Hand", "Cenarius", "Lightbringer",
        "Bonechewer", "Daggerspine", "Gurubashi", "Hakkar", "Aegwynn",
        "Akama", "Antonidas", "Borean Tundra", "Cairne", "Drak'Tharon",
        "Drenden", "Echo Isles", "Farstriders", "Fenris", "Garrosh",
        "Hydraxis", "Korialstrasz", "Misha", "Mok'Nathal", "Moonrunner",
        "Nazgrel", "Nesingwary", "Nordrassil", "Quel'dorei", "Rivendare",
        "Shandris", "Shu'halo", "Sisters of Elune", "Suramar", "Tortheldrin",
        "Uldum", "Vashj", "Warcraft", "Windrunner", "Winterhoof", "Wyrmrest Accord",
    },
    USC = {
        "Illidan", "Mal'Ganis", "Bleeding Hollow", "Emerald Dream", "Sargeras",
        "Kel'Thuzad", "Stormreaver", "Whisperwind", "Azgalor", "Azshara",
        "Baelgun", "Blackhand", "Blackwater Raiders", "Blade's Edge", "Blood Furnace",
        "Burning Blade", "Cho'gall", "Coilfang", "Darkspear", "Deathwing",
        "Demon Soul", "Destromath", "Dethecus", "Detheroc", "Doomhammer",
        "Draenor", "Dragonblight", "Eitrigg", "Agamaggan", "Aggramar",
        "Alexstrasza", "Alleria", "Archimonde", "Burning Legion", "Garona",
        "Ghostlands", "Greymane", "Gul'dan", "Hellscream", "Kael'thas",
        "Kalecgos", "Kirin Tor", "Laughing Skull", "Lightning's Blade", "Madoran",
        "Maelstrom", "Mannoroth", "Medivh", "Nazjatar",
        "Perenolde", "Ravencrest", "Shattered Halls", "Shattered Hand", "Skullcrusher",
        "Spinebreaker", "Spirestone", "Staghelm", "The Underbog", "Thunderhorn",
        "Thunderlord", "Twisting Nether", "Ursin", "Vek'nilash", "Wildhammer",
        "Zangarmarsh",
    },
    USE = {
        "Area 52", "Stormrage", "Zul'jin", "Thrall", "Dalaran",
        "Moon Guard", "Turalyon", "Gilneas", "Arthas",
        "Aerie Peak", "Altar of Storms", "Alterac Mountains", "Andorhal", "Anetheron",
        "Anub'arak", "Anvilmar", "Argent Dawn", "Arygos", "Auchindoun",
        "Balnazzar", "Black Dragonflight", "Bladefist", "Bloodhoof", "Bloodscalp",
        "Bolvar", "Bronzebeard", "Connected Area 52", "Darrowmere", "Duskwood",
        "Earthen Ring", "Eldre'Thalas", "Elune", "Eonar", "Eredar",
        "Exodar", "Executus", "Feathermoon", "Firetree", "Frostmane",
        "Galakrond", "Gnomeregan", "Gorefiend", "Grizzly Hills", "Haomarush",
        "Jaedenar", "Kargath", "Khadgar", "Kilrogg", "Korgath",
        "Kul Tiras", "Lethon", "Light's Hope", "Llane", "Lothar",
        "Magtheridon", "Malfurion", "Malorne", "Malygos", "Muradin",
        "Nathrezim", "Norgannon", "Onyxia", "Runetotem",
        "Scilla", "Sen'jin", "Sentinels", "Shadowmoon", "Shadow Council",
        "Silvermoon", "Skywall", "Smolderthorn", "Steamwheedle Cartel", "Stonemaul",
        "Tanaris", "Terenas", "Terokkar", "The Forgotten Coast", "The Scryers",
        "The Venture Co", "Trollbane", "Uldaman", "Undermine", "Uther",
        "Velen", "Warsong", "Ysera", "Ysondre", "Zuluhed",
    },
    LATAM = {
        "Ragnaros", "Quel'Thalas", "QuelThalas", "Drakkari",
    },
    BR = {
        "Azralon", "Nemesis", "Goldrinn", "Tol Barad", "TolBarad", "Gallywix",
    },
}

local REALM_TO_REGION = {}

local function NormalizeRealmKey(realm)
    if not realm or IsSecretValue(realm) or type(realm) ~= "string" then return "" end
    local ok, res = pcall(function()
        return (realm:lower():gsub("[%s'%-%._]", ""))
    end)
    return (ok and res) or ""
end

for _, regionKey in ipairs(REGION_ORDER) do
    local list = RAW_REALMS_BY_REGION[regionKey]
    if list then
        for _, realmName in ipairs(list) do
            REALM_TO_REGION[realmName] = regionKey
            REALM_TO_REGION[realmName:lower()] = regionKey
            REALM_TO_REGION[NormalizeRealmKey(realmName)] = regionKey
        end
    end
end

-- ============================================================================
-- 2. UTILITY, FONT & 90/8/2 SUITE ACCENT PALETTE HELPERS
-- ============================================================================

local function GetFontPath()
    if _G.DynamicSuite and _G.DynamicSuite.UI and type(_G.DynamicSuite.UI.GetFont) == "function" then local okF, pF = pcall(_G.DynamicSuite.UI.GetFont); if okF and type(pF) == "string" and pF ~= "" then return pF end end
    if _G.DynamicSuite and type(_G.DynamicSuite.GetFontPath) == "function" then
        local ok, p = pcall(_G.DynamicSuite.GetFontPath, _G.DynamicSuite)
        if ok and type(p) == "string" and p ~= "" then return p end
    end
    if _G.DynamicLoadUI and type(_G.DynamicLoadUI.GetActiveFontPath) == "function" then
        local ok, p = pcall(_G.DynamicLoadUI.GetActiveFontPath)
        if ok and type(p) == "string" and p ~= "" then return p end
    end
    return "Fonts\\FRIZQT__.TTF"
end

local function GetSuiteSurface()
    if _G.DynamicSuite and _G.DynamicSuite.UI and type(_G.DynamicSuite.UI.GetActiveSurfaceColors) == "function" then
        local okS, sf = pcall(_G.DynamicSuite.UI.GetActiveSurfaceColors)
        if okS and type(sf) == "table" then
            return sf
        end
    end
    return nil
end

local function SetSafeFont(fs, size, flags)
    if not fs or not fs.SetFont then return end
    if _G.DynamicSuite and _G.DynamicSuite.UI and type(_G.DynamicSuite.UI.SetFont) == "function" then
        pcall(_G.DynamicSuite.UI.SetFont, fs, size or 12, flags or "")
        return
    end
    local ok = fs:SetFont(GetFontPath(), size or 12, flags or "")
    if not ok then
        fs:SetFont("Fonts\\FRIZQT__.TTF", size or 12, flags or "")
    end
end

local function DisableTexPixelSnap(tex)
    if not tex then return end
    if tex.SetSnapToPixelGrid then tex:SetSnapToPixelGrid(false) end
    if tex.SetTexelSnappingBias then tex:SetTexelSnappingBias(0) end
end

local function FormatColorHex(r, g, b)
    local ri = math.max(0, math.min(255, math.floor((tonumber(r) or 0.22) * 255 + 0.5)))
    local gi = math.max(0, math.min(255, math.floor((tonumber(g) or 0.74) * 255 + 0.5)))
    local bi = math.max(0, math.min(255, math.floor((tonumber(b) or 0.97) * 255 + 0.5)))
    return string.format("FF%02X%02X%02X", ri, gi, bi)
end

local function GetSuiteAccent()
    if _G.DynamicSuite and type(_G.DynamicSuite.GetSuiteAccent) == "function" then
        local ok, a, b, c, d = pcall(_G.DynamicSuite.GetSuiteAccent, _G.DynamicSuite)
        if ok then
            if type(a) == "table" then
                local r = tonumber(a.r or a[1]) or 0.22
                local g = tonumber(a.g or a[2]) or 0.74
                local bl = tonumber(a.b or a[3]) or 0.97
                local hx = a.hex or FormatColorHex(r, g, bl)
                if #hx == 6 then hx = "FF" .. hx end
                return r, g, bl, hx
            elseif type(a) == "number" and type(b) == "number" and type(c) == "number" then
                local hx = (type(d) == "string" and d ~= "") and d or FormatColorHex(a, b, c)
                if #hx == 6 then hx = "FF" .. hx end
                return a, b, c, hx
            end
        end
    end
    if _G.DynamicSuite and _G.DynamicSuite.UI and type(_G.DynamicSuite.UI.GetActiveAccentColor) == "function" then
        local ok, r, g, b, hx = pcall(_G.DynamicSuite.UI.GetActiveAccentColor)
        if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
            local hex = (type(hx) == "string" and hx ~= "") and hx or FormatColorHex(r, g, b)
            if #hex == 6 then hex = "FF" .. hex end
            return r, g, b, hex
        end
    end
    if _G.DynamicLoadUI and type(_G.DynamicLoadUI.GetActiveThemeColors) == "function" then
        local ok, cols = pcall(_G.DynamicLoadUI.GetActiveThemeColors)
        if ok and type(cols) == "table" and type(cols.accent) == "table" then
            local r = tonumber(cols.accent[1] or cols.accent.r) or 0.22
            local g = tonumber(cols.accent[2] or cols.accent.g) or 0.74
            local bl = tonumber(cols.accent[3] or cols.accent.b) or 0.97
            return r, g, bl, FormatColorHex(r, g, bl)
        end
    end
    return 0.22, 0.74, 0.97, "FF38BDF8"
end

local function ColorWithAccent(text)
    local _, _, _, hex = GetSuiteAccent()
    local safeText = (text ~= nil and not IsSecretValue(text)) and tostring(text) or ""
    return "|c" .. hex .. safeText .. "|r"
end

local function PrintMsg(msg)
    if IsSecretValue(msg) then return end
    DEFAULT_CHAT_FRAME:AddMessage(ColorWithAccent("Dynamic") .. "|cFFFFFFFFGroup|r: " .. tostring(msg or ""))
end

local function CopyDefaults(src, dst)
    if type(dst) ~= "table" then dst = {} end
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

local function SyncLegacyPartyFitFromFlags(db)
    if type(db) ~= "table" then return end
    if db.hasLust and db.hasCR then
        db.partyFitFilter = "NEEDS_BOTH"
    elseif db.hasLust then
        db.partyFitFilter = "NEEDS_LUST"
    elseif db.hasCR then
        db.partyFitFilter = "NEEDS_CR"
    else
        db.partyFitFilter = "ALL"
    end
end

local function SyncWhisperInviteSettings(db)
    if not db.enableWhisperInvite then
        db.whisperInviteMode = "OFF"
    else
        if db.whisperInviteScope == "ANYONE" then
            db.whisperInviteMode = "ANYONE"
        else
            db.whisperInviteMode = "FRIENDS_AND_GUILD"
        end
    end
end

local function EnsureDB()
    if type(_G.DynamicGroupDB) ~= "table" then
        _G.DynamicGroupDB = {}
    end
    if _G.DynamicGroupDB.incomingInviteMode == nil then
        if type(_G.DynamicPrepDB) == "table" and _G.DynamicPrepDB.autoAcceptInvites ~= nil then
            local legacy = _G.DynamicPrepDB.autoAcceptInvites
            if legacy == true or legacy == "FRIENDS_AND_GUILD" or legacy == "ALL" then
                _G.DynamicGroupDB.incomingInviteMode = "FRIENDS_AND_GUILD"
            elseif legacy == "FRIENDS_ONLY" or legacy == "FRIENDS" then
                _G.DynamicGroupDB.incomingInviteMode = "FRIENDS_ONLY"
            elseif legacy == "GUILD_ONLY" or legacy == "GUILD" then
                _G.DynamicGroupDB.incomingInviteMode = "GUILD_ONLY"
            elseif legacy == false or legacy == "OFF" or legacy == "DISABLED" then
                _G.DynamicGroupDB.incomingInviteMode = "OFF"
            else
                _G.DynamicGroupDB.incomingInviteMode = "FRIENDS_AND_GUILD"
            end
        else
            _G.DynamicGroupDB.incomingInviteMode = "FRIENDS_AND_GUILD"
        end
    end

    if _G.DynamicGroupDB.autoInsertKeystone == nil and type(_G.DynamicPrepDB) == "table" and _G.DynamicPrepDB.autoSlotKeystone ~= nil then
        _G.DynamicGroupDB.autoInsertKeystone = (_G.DynamicPrepDB.autoSlotKeystone and true or false)
        _G.DynamicGroupDB._migratedKeystoneFromPrep = true
    end

    -- Migrate legacy partyFitFilter lust/CR selections into multi-toggle flags before CopyDefaults
    if _G.DynamicGroupDB.hasLust == nil and (_G.DynamicGroupDB.partyFitFilter == "NEEDS_LUST" or _G.DynamicGroupDB.partyFitFilter == "NEEDS_BOTH") then
        _G.DynamicGroupDB.hasLust = true
    end
    if _G.DynamicGroupDB.hasCR == nil and (_G.DynamicGroupDB.partyFitFilter == "NEEDS_CR" or _G.DynamicGroupDB.partyFitFilter == "NEEDS_BOTH") then
        _G.DynamicGroupDB.hasCR = true
    end

    CopyDefaults(DEFAULTS, _G.DynamicGroupDB)
    if _G.DynamicGroupDB._migratedKeystoneFromPrep ~= true and type(_G.DynamicPrepDB) == "table" and _G.DynamicPrepDB.autoSlotKeystone ~= nil then
        if _G.DynamicPrepDB.autoSlotKeystone == false then
            _G.DynamicGroupDB.autoInsertKeystone = false
        end
        _G.DynamicGroupDB._migratedKeystoneFromPrep = true
    end
    if type(_G.DynamicGroupDB.enabledRegions) ~= "table" then
        _G.DynamicGroupDB.enabledRegions = CopyDefaults(DEFAULTS.enabledRegions, {})
    end
    if type(_G.DynamicGroupDB.filteredDungeons) ~= "table" then
        _G.DynamicGroupDB.filteredDungeons = {}
    end

    -- Migrate legacy partyFitFilter values to Party Utility Filter
    if _G.DynamicGroupDB.partyFitFilter == "NEEDS_MY_ROLE" or _G.DynamicGroupDB.partyFitFilter == "HAS_TANK_OR_HEAL" then
        _G.DynamicGroupDB.partyFitFilter = "ALL"
    end
    SyncLegacyPartyFitFromFlags(_G.DynamicGroupDB)

    if not _G.DynamicGroupDB.v121_cleanOverlay then
        _G.DynamicGroupDB.v121_cleanOverlay = true
        if _G.DynamicGroupDB.overlayMode == "FULL" then
            _G.DynamicGroupDB.overlayMode = "COMPACT"
        end
    end
    if not _G.DynamicGroupDB.v200_sleekOverlay then
        _G.DynamicGroupDB.v200_sleekOverlay = true
        if _G.DynamicGroupDB.overlayMode == "FULL" then
            _G.DynamicGroupDB.overlayMode = "COMPACT"
        end
    end
    if _G.DynamicGroupDB.showEntryOverlay == nil then
        _G.DynamicGroupDB.showEntryOverlay = (_G.DynamicGroupDB.overlayMode ~= "OFF")
    end
    if _G.DynamicGroupDB.showEntryOverlay then
        _G.DynamicGroupDB.overlayMode = "COMPACT"
    else
        _G.DynamicGroupDB.overlayMode = "OFF"
    end
    _G.DynamicGroupDB.mythicPlusOnly = nil
    _G.DynamicGroupDB.fitMyRole = nil

    -- Migrate legacy whisperInviteMode if needed
    if _G.DynamicGroupDB.whisperInviteMode == "OFF" and _G.DynamicGroupDB.enableWhisperInvite == nil then
        _G.DynamicGroupDB.enableWhisperInvite = false
    elseif _G.DynamicGroupDB.whisperInviteMode == "ANYONE" and _G.DynamicGroupDB.whisperInviteScope == nil then
        _G.DynamicGroupDB.whisperInviteScope = "ANYONE"
    end
    SyncWhisperInviteSettings(_G.DynamicGroupDB)

    -- Clean up stale or legacy yieldHooks flags so unloaded addons never block LFG sign-up
    if _G.DynamicGroupDB.yieldHooks == true then
        _G.DynamicGroupDB.yieldHooks = {}
    elseif type(_G.DynamicGroupDB.yieldHooks) == "table" then
        local isLoadedFn = (_G.C_AddOns and _G.C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
        for addonKey, flag in pairs(_G.DynamicGroupDB.yieldHooks) do
            local loaded = false
            if flag == true and type(addonKey) == "string" and addonKey ~= "" and type(isLoadedFn) == "function" then
                local okL, resL = pcall(isLoadedFn, addonKey)
                loaded = (okL and not IsSecretValue(resL) and resL == true) and true or false
            end
            if not loaded then
                _G.DynamicGroupDB.yieldHooks[addonKey] = nil
            end
        end
    end

    return _G.DynamicGroupDB
end

-- Loaded-state per yield-hook addon key. IsAddOnLoaded only changes on ADDON_LOADED, so hover hooks
-- read this table instead of calling the C API on every hover (DynamicGroup._yieldLoaded is reset to nil by the ADDON_LOADED branch).
DynamicGroup._yieldLoaded = nil

local function IsYieldingSharedHooks()
    local db = _G.DynamicGroupDB
    if type(db) ~= "table" then return false end
    if type(db.yieldHooks) ~= "table" then return false end
    local isLoadedFn = (_G.C_AddOns and _G.C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
    for addonKey, flag in pairs(db.yieldHooks) do
        if flag == true and type(addonKey) == "string" and addonKey ~= "" then
            local loaded = DynamicGroup._yieldLoaded and DynamicGroup._yieldLoaded[addonKey]
            if loaded == nil and type(isLoadedFn) == "function" then
                local okL, resL = pcall(isLoadedFn, addonKey)
                loaded = (okL and not IsSecretValue(resL) and resL == true) and true or false
                DynamicGroup._yieldLoaded = DynamicGroup._yieldLoaded or {}
                DynamicGroup._yieldLoaded[addonKey] = loaded
            end
            if loaded == true then
                return true
            end
        end
    end
    return false
end

function DynamicGroup:IsYieldingSharedHooks()
    return IsYieldingSharedHooks()
end

function DynamicGroup:GetActiveRegionCount()
    local db = EnsureDB()
    local count = 0
    for _, key in ipairs(REGION_ORDER) do
        if db.enabledRegions[key] ~= false then
            count = count + 1
        end
    end
    return count, #REGION_ORDER
end

function DynamicGroup:ResolveLeaderRegion(leaderName)
    if not leaderName or IsSecretValue(leaderName) or type(leaderName) ~= "string" or leaderName == "" then
        return "PENDING", ""
    end
    local ok, region, realm = pcall(function()
        local r = leaderName:match("^[^%-]+%-(.+)$") or leaderName:match("%-(.+)$")
        if not r or r == "" then
            local okR, rawR = pcall(function() return GetRealmName and GetRealmName() or "" end)
            r = (okR and type(rawR) == "string" and not IsSecretValue(rawR)) and rawR or ""
        end
        if not r or r == "" then
            return "PENDING", ""
        end
        r = r:gsub("%s*%b()%s*$", ""):match("^%s*(.-)%s*$") or r
        local norm = NormalizeRealmKey(r)
        local reg = REALM_TO_REGION[r]
            or REALM_TO_REGION[r:lower()]
            or REALM_TO_REGION[norm]
        if not reg and r:find("%-") then
            for part in r:gmatch("[^%-]+") do
                reg = REALM_TO_REGION[part] or REALM_TO_REGION[part:lower()] or REALM_TO_REGION[NormalizeRealmKey(part)]
                if reg then break end
            end
        end
        return reg or "USE", r
    end)
    if ok and region then
        return region, realm or ""
    end
    return "PENDING", ""
end

-- ============================================================================
-- 3. ENGINE 1: TWO-WAY GUILD & FRIEND AUTO-INVITE, ROLE CHECK & KEYSTONE
-- ============================================================================

local function IsPlayerInActiveQueue()
    if type(GetLFGMode) == "function" then
        local categories = {
            _G.LE_LFG_CATEGORY_LFD or 1,
            _G.LE_LFG_CATEGORY_RF or 3,
            _G.LE_LFG_CATEGORY_SCENARIO or 4,
            _G.LE_LFG_CATEGORY_LFR or 2,
        }
        for _, cat in ipairs(categories) do
            local ok, mode = pcall(GetLFGMode, cat)
            if ok and mode and not IsSecretValue(mode) and mode ~= "abandonedInDungeon" then
                return true, "LFG Queue"
            end
        end
    end

    if C_LFGList and type(C_LFGList.GetApplications) == "function" then
        local ok, apps = pcall(C_LFGList.GetApplications)
        if ok and type(apps) == "table" then
            for _, resultID in ipairs(apps) do
                if type(C_LFGList.GetApplicationInfo) == "function" then
                    local okApp, _, appStatus = pcall(C_LFGList.GetApplicationInfo, resultID)
                    if okApp and not IsSecretValue(appStatus) and (appStatus == "applied" or appStatus == "invited") then
                        return true, "Premade LFG Application"
                    end
                end
            end
        end
    end

    if type(GetMaxBattlefieldID) == "function" and type(GetBattlefieldStatus) == "function" then
        local okMax, maxBG = pcall(GetMaxBattlefieldID)
        maxBG = (okMax and type(maxBG) == "number" and not IsSecretValue(maxBG)) and maxBG or 0
        for i = 1, maxBG do
            local okSt, status = pcall(GetBattlefieldStatus, i)
            if okSt and not IsSecretValue(status) and (status == "queued" or status == "confirm") then
                return true, "PvP Queue"
            end
        end
    end

    return false, nil
end

local function NormalizeQualifiedName(name)
    if not name or IsSecretValue(name) or type(name) ~= "string" then return "" end
    local ok, res = pcall(function()
        local cleaned = name:gsub("%s+", "")
        if not cleaned:find("%-") then
            local myRealm = ""
            if type(GetNormalizedRealmName) == "function" then
                local okNR, nr = pcall(GetNormalizedRealmName)
                if okNR and type(nr) == "string" and not IsSecretValue(nr) and nr ~= "" then
                    myRealm = nr
                end
            end
            if myRealm == "" and type(GetRealmName) == "function" then
                local okRR, rr = pcall(GetRealmName)
                if okRR and type(rr) == "string" and not IsSecretValue(rr) and rr ~= "" then
                    myRealm = rr:gsub("%s+", "")
                end
            end
            if myRealm ~= "" then
                cleaned = cleaned .. "-" .. myRealm
            end
        end
        return cleaned:lower()
    end)
    return (ok and res) or ""
end

local _trustedGuildCache = {}
local _trustedFriendCache = {}
local _lastTrustedCacheTime = 0

local function RebuildTrustedContactCaches()
    local now = (GetTime and GetTime()) or 0
    if (now - _lastTrustedCacheTime) < 3.0 then return end
    _lastTrustedCacheTime = now
    wipe(_trustedGuildCache)
    wipe(_trustedFriendCache)

    if C_FriendList and type(C_FriendList.GetNumFriends) == "function" and type(C_FriendList.GetFriendInfoByIndex) == "function" then
        local okNF, numFriends = pcall(C_FriendList.GetNumFriends)
        numFriends = (okNF and type(numFriends) == "number" and not IsSecretValue(numFriends)) and numFriends or 0
        for i = 1, numFriends do
            local okInfo, info = pcall(C_FriendList.GetFriendInfoByIndex, i)
            if okInfo and type(info) == "table" and not IsSecretValue(info) and info.name and not IsSecretValue(info.name) then
                local q = NormalizeQualifiedName(info.name)
                if q ~= "" then _trustedFriendCache[q] = true end
            end
        end
    end

    if type(BNGetNumFriends) == "function" and C_BattleNet and type(C_BattleNet.GetFriendAccountInfo) == "function" then
        local okBN, numBNet = pcall(BNGetNumFriends)
        numBNet = (okBN and type(numBNet) == "number" and not IsSecretValue(numBNet)) and numBNet or 0
        local reqClient = BNET_CLIENT_WOW or "WoW"
        local reqProj = WOW_PROJECT_MAINLINE or 1
        for i = 1, numBNet do
            local okAcct, acct = pcall(C_BattleNet.GetFriendAccountInfo, i)
            local gameInfo = okAcct and type(acct) == "table" and not IsSecretValue(acct) and acct.gameAccountInfo
            if type(gameInfo) == "table" and not IsSecretValue(gameInfo) and gameInfo.characterName and not IsSecretValue(gameInfo.characterName) and type(gameInfo.characterName) == "string" then
                local clientOk = (gameInfo.clientProgram == nil) or (not IsSecretValue(gameInfo.clientProgram) and gameInfo.clientProgram == reqClient)
                local projOk = (gameInfo.wowProjectID == nil) or (not IsSecretValue(gameInfo.wowProjectID) and gameInfo.wowProjectID == reqProj)
                if clientOk and projOk then
                    local full = gameInfo.characterName
                    if gameInfo.realmName and not IsSecretValue(gameInfo.realmName) and type(gameInfo.realmName) == "string" and gameInfo.realmName ~= "" then
                        local okGsub, realmClean = pcall(string.gsub, gameInfo.realmName, "%s+", "")
                        if okGsub and realmClean and realmClean ~= "" then
                            full = full .. "-" .. realmClean
                        end
                    end
                    local q = NormalizeQualifiedName(full)
                    if q ~= "" then _trustedFriendCache[q] = true end
                end
            end
        end
    end

    local inGuild = false
    if type(IsInGuild) == "function" then
        local okG, resG = pcall(IsInGuild)
        inGuild = (okG and not IsSecretValue(resG) and resG == true)
    end
    if inGuild and type(GetNumGuildMembers) == "function" and type(GetGuildRosterInfo) == "function" then
        local okNG, numGuild = pcall(GetNumGuildMembers)
        numGuild = (okNG and type(numGuild) == "number" and not IsSecretValue(numGuild)) and numGuild or 0
        for i = 1, numGuild do
            local okName, name = pcall(GetGuildRosterInfo, i)
            if okName and name and not IsSecretValue(name) then
                local q = NormalizeQualifiedName(name)
                if q ~= "" then _trustedGuildCache[q] = true end
            end
        end
    end
end

local function IsSenderFriendOrBNet(senderName, senderGUID)
    if IsSecretValue(senderName) then senderName = nil end
    if IsSecretValue(senderGUID) then senderGUID = nil end
    if senderGUID and senderGUID ~= "" then
        if C_BattleNet and type(C_BattleNet.GetAccountInfoByGUID) == "function" then
            local ok, acct = pcall(C_BattleNet.GetAccountInfoByGUID, senderGUID)
            if ok and acct and not IsSecretValue(acct) then return true, "Battle.net" end
        end
        if C_FriendList and type(C_FriendList.IsFriend) == "function" then
            local ok, isFr = pcall(C_FriendList.IsFriend, senderGUID)
            if ok and not IsSecretValue(isFr) and isFr == true then return true, "Friend" end
        end
    end

    local qualSender = NormalizeQualifiedName(senderName)
    if qualSender == "" then return false, nil end
    RebuildTrustedContactCaches()
    if _trustedFriendCache[qualSender] then
        return true, "Friend"
    end
    return false, nil
end

local function IsSenderGuildMember(senderName, senderGUID)
    if not SafeIsInGuild() then return false end
    if IsSecretValue(senderName) then senderName = nil end
    if IsSecretValue(senderGUID) then senderGUID = nil end
    if senderGUID and senderGUID ~= "" and type(IsGuildMember) == "function" then
        local ok, isGM = pcall(IsGuildMember, senderGUID)
        if ok and not IsSecretValue(isGM) and isGM == true then return true end
    end
    if senderName and type(UnitIsInMyGuild) == "function" then
        local ok, inGuild = pcall(UnitIsInMyGuild, senderName)
        if ok and not IsSecretValue(inGuild) and inGuild == true then return true end
    end
    local qualSender = NormalizeQualifiedName(senderName)
    if qualSender ~= "" then
        RebuildTrustedContactCaches()
        if _trustedGuildCache[qualSender] then
            return true
        end
    end
    return false
end

local function ShouldAllowContact(mode, senderName, senderGUID, forceBNet)
    if mode == "OFF" then return false, nil end
    if mode == "ANYONE" then return true, "Open Keyword" end

    if forceBNet and (mode == "FRIENDS_AND_GUILD" or mode == "FRIENDS_ONLY" or mode == "GUILD_AND_FRIENDS") then
        return true, "Battle.net"
    end

    if mode == "FRIENDS_AND_GUILD" or mode == "FRIENDS_ONLY" or mode == "GUILD_AND_FRIENDS" then
        local isFr, label = IsSenderFriendOrBNet(senderName, senderGUID)
        if isFr then return true, label or "Friend" end
    end

    if mode == "FRIENDS_AND_GUILD" or mode == "GUILD_ONLY" or mode == "GUILD_AND_FRIENDS" then
        if IsSenderGuildMember(senderName, senderGUID) then
            return true, "Guild"
        end
    end

    return false, nil
end

local function HandlePartyInviteRequest(senderName, isTank, isHealer, isDamage, isNativeRealm, allowMultipleRoles, inviterGUID)
    if IsPlayerInCombat() or IsEncounterActive() or IsKeystoneActive() then return end
    if IsSecretValue(senderName) then senderName = nil end
    if IsSecretValue(inviterGUID) then inviterGUID = nil end
    local db = EnsureDB()
    local mode = db.incomingInviteMode or "FRIENDS_AND_GUILD"
    if mode == "OFF" then return end
    if SafeIsInGroup() then return end

    if db.protectActiveQueues then
        local inQueue, queueType = IsPlayerInActiveQueue()
        if inQueue then
            if db.announceInvites then
                PrintMsg("Queue Shield protected your active " .. tostring(queueType) .. " (held invite from " .. tostring(senderName or "Unknown") .. ").")
            end
            return
        end
    end

    local allowed, sourceLabel = ShouldAllowContact(mode, senderName, inviterGUID, false)
    if not allowed then return end

    if type(AcceptGroup) == "function" then
        local okAcc = pcall(AcceptGroup)
        if not okAcc then return end
        C_Timer.After(0.05, function()
            if IsPlayerInCombat() or IsEncounterActive() or IsKeystoneActive() then return end
            if type(StaticPopup_Hide) == "function" then
                pcall(StaticPopup_Hide, "PARTY_INVITE")
                pcall(StaticPopup_Hide, "PARTY_INVITE_XREALM")
            end
            if _G.LFGInvitePopup and _G.LFGInvitePopup.Hide then
                pcall(_G.LFGInvitePopup.Hide, _G.LFGInvitePopup)
            end
        end)
        if db.announceInvites then
            PrintMsg("Auto-accepted group invite from " .. tostring(senderName or "Friend") .. " (" .. tostring(sourceLabel or "Trusted") .. ").")
        end
    end
end

local function MatchesWhisperKeyword(text, keywordCsv)
    if not text or IsSecretValue(text) or type(text) ~= "string" then return false end
    local ok, cleanMsg = pcall(function()
        return text:lower():match("^%s*(.-)%s*$")
    end)
    if not ok or not cleanMsg or cleanMsg == "" then return false end

    local rawKeywords = (keywordCsv and not IsSecretValue(keywordCsv) and keywordCsv ~= "") and keywordCsv or "inv, invite, 123"
    for token in rawKeywords:gmatch("[^,]+") do
        local kw = token:lower():match("^%s*(.-)%s*$")
        if kw and kw ~= "" and cleanMsg == kw then
            return true
        end
    end
    return false
end

local _pendingRaidConversionInvites = {}

local function FlushPendingRaidConversionInvites()
    if #_pendingRaidConversionInvites == 0 then return end
    if IsChatMessagingLocked() or IsEncounterActive() or IsKeystoneActive() or IsPlayerInCombat() then return end
    if not SafeIsInRaid() then return end
    local db = EnsureDB()
    for i = 1, #_pendingRaidConversionInvites do
        local req = _pendingRaidConversionInvites[i]
        if req.bnetGameAccountID and type(BNInviteFriend) == "function" then
            local okBN = pcall(BNInviteFriend, req.bnetGameAccountID)
            if okBN and db.announceInvites then
                PrintMsg("Auto-invited Battle.net friend " .. tostring(req.display or "BNet") .. " after Raid conversion.")
            end
        elseif req.target and C_PartyInfo and type(C_PartyInfo.InviteUnit) == "function" then
            local okInv = pcall(C_PartyInfo.InviteUnit, req.target)
            if okInv and db.announceInvites then
                PrintMsg("Auto-invited " .. tostring(req.target) .. " after Raid conversion (" .. tostring(req.sourceLabel or "Whisper") .. ").")
            end
        end
    end
    wipe(_pendingRaidConversionInvites)
end

local function PrepareGroupForOutgoingInvite(pendingReq)
    if IsChatMessagingLocked() or IsEncounterActive() or IsKeystoneActive() or IsPlayerInCombat() then
        return false, false
    end
    local db = EnsureDB()
    local inGroupNow = SafeIsInGroup()
    if inGroupNow and not SafeUnitIsGroupLeader("player") and not SafeUnitIsGroupAssistant("player") then
        return false, false
    end
    if db.autoConvertToRaid and inGroupNow and not SafeIsInRaid() then
        local count = SafeGetNumGroupMembers()
        if count >= 5 and SafeUnitIsGroupLeader("player") then
            if pendingReq then
                _pendingRaidConversionInvites[#_pendingRaidConversionInvites + 1] = pendingReq
            end
            if C_PartyInfo and type(C_PartyInfo.ConvertToRaid) == "function" then
                local okConv = pcall(C_PartyInfo.ConvertToRaid)
                if okConv and db.announceInvites then
                    PrintMsg("Auto-converted party to Raid; queued 6th+ member invite until conversion completes.")
                end
            end
            return true, true
        end
    end
    return true, false
end

local function HandleWhisperAutoInvite(text, senderName, senderGUID)
    if IsChatMessagingLocked() or IsEncounterActive() or IsKeystoneActive() or IsPlayerInCombat() then return end
    if IsSecretValue(text) or IsSecretValue(senderName) then return end
    if IsSecretValue(senderGUID) then senderGUID = nil end
    local db = EnsureDB()
    if not db.enableWhisperInvite then return end
    local scope = (db.whisperInviteScope == "ANYONE") and "ANYONE" or "FRIENDS_AND_GUILD"
    if not MatchesWhisperKeyword(text, db.whisperKeywords) then return end

    local allowed, sourceLabel = ShouldAllowContact(scope, senderName, senderGUID, false)
    if not allowed then return end
    local canInvite, queuedForRaid = PrepareGroupForOutgoingInvite({ target = senderName, sourceLabel = sourceLabel })
    if not canInvite or queuedForRaid then return end

    if C_PartyInfo and type(C_PartyInfo.InviteUnit) == "function" then
        local okInv = pcall(C_PartyInfo.InviteUnit, senderName)
        if okInv and db.announceInvites then
            PrintMsg("Auto-invited " .. tostring(senderName) .. " via keyword (" .. tostring(sourceLabel or "Whisper") .. ").")
        end
    end
end

local function HandleBNetWhisperAutoInvite(text, senderDisplayName, bnetIDAccount)
    if IsChatMessagingLocked() or IsEncounterActive() or IsKeystoneActive() or IsPlayerInCombat() then return end
    if IsSecretValue(text) or IsSecretValue(senderDisplayName) or IsSecretValue(bnetIDAccount) then return end
    local db = EnsureDB()
    if not db.enableWhisperInvite then return end
    if not MatchesWhisperKeyword(text, db.whisperKeywords) then return end

    if C_BattleNet and type(C_BattleNet.GetAccountInfoByID) == "function" and bnetIDAccount then
        local ok, acct = pcall(C_BattleNet.GetAccountInfoByID, bnetIDAccount)
        if ok and type(acct) == "table" and not IsSecretValue(acct) and type(acct.gameAccountInfo) == "table" and not IsSecretValue(acct.gameAccountInfo) then
            local gameInfo = acct.gameAccountInfo
            local reqClient = BNET_CLIENT_WOW or "WoW"
            local reqProj = WOW_PROJECT_MAINLINE or 1
            local clientMismatch = gameInfo.clientProgram ~= nil and (IsSecretValue(gameInfo.clientProgram) or gameInfo.clientProgram ~= reqClient)
            local projMismatch = gameInfo.wowProjectID ~= nil and (IsSecretValue(gameInfo.wowProjectID) or gameInfo.wowProjectID ~= reqProj)
            if clientMismatch or projMismatch then
                return
            end
            if gameInfo.gameAccountID and not IsSecretValue(gameInfo.gameAccountID) and type(BNInviteFriend) == "function" then
                local disp = (not IsSecretValue(gameInfo.characterName) and gameInfo.characterName) or senderDisplayName or "BNet"
                local canInvite, queuedForRaid = PrepareGroupForOutgoingInvite({ bnetGameAccountID = gameInfo.gameAccountID, display = disp })
                if not canInvite or queuedForRaid then return end
                local okBN = pcall(BNInviteFriend, gameInfo.gameAccountID)
                if okBN and db.announceInvites then
                    PrintMsg("Auto-invited Battle.net friend " .. tostring(disp) .. " via keyword.")
                end
                return
            elseif gameInfo.characterName and not IsSecretValue(gameInfo.characterName) and type(gameInfo.characterName) == "string" and gameInfo.characterName ~= "" then
                local target = gameInfo.characterName
                if gameInfo.realmName and not IsSecretValue(gameInfo.realmName) and type(gameInfo.realmName) == "string" and gameInfo.realmName ~= "" then
                    local okGsub, realmClean = pcall(string.gsub, gameInfo.realmName, "%s+", "")
                    if okGsub and realmClean and realmClean ~= "" then
                        target = target .. "-" .. realmClean
                    end
                end
                local canInvite, queuedForRaid = PrepareGroupForOutgoingInvite({ target = target, sourceLabel = "Battle.net" })
                if not canInvite or queuedForRaid then return end
                if C_PartyInfo and type(C_PartyInfo.InviteUnit) == "function" then
                    local okInv = pcall(C_PartyInfo.InviteUnit, target)
                    if okInv and db.announceInvites then
                        PrintMsg("Auto-invited Battle.net friend " .. tostring(target) .. " via keyword.")
                    end
                end
            end
        end
    end
end

local _autoPromotePending = false

local function HandleAutoPromoteRosterImmediate()
    local db = EnsureDB()
    if not db.autoPromoteFriendsTanks then return end
    if IsPlayerInCombat() or IsEncounterActive() then return end
    if not SafeIsInRaid() or not SafeUnitIsGroupLeader("player") then return end

    RebuildTrustedContactCaches()
    local num = SafeGetNumGroupMembers()
    for i = 1, num do
        local unit = "raid" .. i
        local okEx, ex = pcall(UnitExists, unit)
        if okEx and not IsSecretValue(ex) and ex then
            local okSelf, isSelf = pcall(UnitIsUnit, unit, "player")
            local okAsst, isAsst = pcall(UnitIsGroupAssistant, unit)
            local okLead, isLead = pcall(UnitIsGroupLeader, unit)
            if (not okSelf or IsSecretValue(isSelf) or not isSelf)
                and (not okAsst or IsSecretValue(isAsst) or not isAsst)
                and (not okLead or IsSecretValue(isLead) or not isLead) then
                local role = "NONE"
                if UnitGroupRolesAssigned then
                    local okR, r = pcall(UnitGroupRolesAssigned, unit)
                    if okR and not IsSecretValue(r) and type(r) == "string" then
                        role = r
                    end
                end
                local guid = nil
                if UnitGUID then
                    local okG, g = pcall(UnitGUID, unit)
                    if okG and not IsSecretValue(g) and type(g) == "string" and g ~= "" then
                        guid = g
                    end
                end
                local name = nil
                if GetUnitName then
                    local okN, n = pcall(GetUnitName, unit, true)
                    if okN and not IsSecretValue(n) and type(n) == "string" and n ~= "" then
                        name = n
                    end
                end
                local isTrusted = (role == "TANK") or IsSenderFriendOrBNet(name, guid) or IsSenderGuildMember(name, guid)
                if isTrusted and type(PromoteToAssistant) == "function" then
                    pcall(PromoteToAssistant, unit)
                end
            end
        end
    end
end

local function HandleAutoPromoteRoster()
    FlushPendingRaidConversionInvites()
    if _autoPromotePending then return end
    _autoPromotePending = true
    C_Timer.After(0.5, function()
        _autoPromotePending = false
        HandleAutoPromoteRosterImmediate()
    end)
end

local _keystoneSlotLock = false

local function TryAutoInsertKeystone()
    if _keystoneSlotLock then return end
    local db = EnsureDB()
    if not db.autoInsertKeystone then return end
    if IsPlayerInCombat() or IsEncounterActive() or IsKeystoneActive() then return end
    if not C_ChallengeMode or type(C_ChallengeMode.HasSlottedKeystone) ~= "function" then return end
    local okSlotted, hasSlotted = pcall(C_ChallengeMode.HasSlottedKeystone)
    if okSlotted and not IsSecretValue(hasSlotted) and hasSlotted then return end
    if not C_Container or type(C_Container.GetContainerNumSlots) ~= "function" then return end

    _keystoneSlotLock = true
    C_Timer.After(0.25, function() _keystoneSlotLock = false end)

    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local okSlots, slots = pcall(C_Container.GetContainerNumSlots, bag)
        slots = (okSlots and type(slots) == "number" and not IsSecretValue(slots)) and slots or 0
        for slot = 1, slots do
            local okID, itemID = (type(C_Container.GetContainerItemID) == "function") and pcall(C_Container.GetContainerItemID, bag, slot) or false, nil
            if okID and itemID and not IsSecretValue(itemID) then
                local isKey = false
                if C_Item and type(C_Item.IsItemKeystoneByID) == "function" then
                    local ok, res = pcall(C_Item.IsItemKeystoneByID, itemID)
                    if ok and not IsSecretValue(res) and res then isKey = true end
                end
                if not isKey and type(C_Container.GetContainerItemInfo) == "function" then
                    local okInf, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
                    if okInf and type(info) == "table" and not IsSecretValue(info) and info.hyperlink and not IsSecretValue(info.hyperlink) and type(info.hyperlink) == "string" and info.hyperlink:find("|Hkeystone:") then
                        isKey = true
                    end
                end
                if isKey and type(C_Container.PickupContainerItem) == "function" then
                    local okPick = pcall(C_Container.PickupContainerItem, bag, slot)
                    if okPick and CursorHasItem and CursorHasItem() and type(C_ChallengeMode.SlotKeystone) == "function" then
                        local okSlot = pcall(C_ChallengeMode.SlotKeystone)
                        local okAfter, nowSlotted = pcall(C_ChallengeMode.HasSlottedKeystone)
                        if okSlot and okAfter and not IsSecretValue(nowSlotted) and nowSlotted then
                            PrintMsg("Auto-slotted Mythic+ Keystone.")
                        elseif ClearCursor then
                            pcall(ClearCursor)
                        end
                        return
                    elseif ClearCursor then
                        pcall(ClearCursor)
                    end
                end
            end
        end
    end
end

-- ============================================================================
-- 4. ENGINE 2: PREMADE LFG REGION TAGGING, COMPOSITION PILLS & FILTER ENGINE
-- ============================================================================

local LUST_CLASSES = {
    MAGE = true,
    SHAMAN = true,
    EVOKER = true,
    HUNTER = true,
}

local CR_CLASSES = {
    DRUID = true,
    DEATHKNIGHT = true,
    WARLOCK = true,
    PALADIN = true,
}

local CLASS_COLORS_HEX = {
    DEATHKNIGHT = "FFC41E3A",
    DEMONHUNTER = "FFA330C9",
    DRUID       = "FFFF7C0A",
    EVOKER      = "FF33937F",
    HUNTER      = "FFAAD372",
    MAGE        = "FF3FC7EB",
    MONK        = "FF00FF98",
    PALADIN     = "FFF48CBA",
    PRIEST      = "FFFFFFFF",
    ROGUE       = "FFFFF468",
    SHAMAN      = "FF0070DD",
    WARLOCK     = "FF8788EE",
    WARRIOR     = "FFC69B6D",
}

local ROLE_SHORT = {
    TANK = "T",
    HEALER = "H",
    DAMAGER = "D",
}

local function GetScoreColorHex(score)
    score = tonumber(score) or 0
    if C_ChallengeMode and type(C_ChallengeMode.GetDungeonScoreRarityColor) == "function" and score > 0 then
        local ok, col = pcall(C_ChallengeMode.GetDungeonScoreRarityColor, score)
        if ok and col and type(col.GenerateHexColor) == "function" then
            return col:GenerateHexColor()
        end
    end
    if score >= 3000 then return "FFFF8000"
    elseif score >= 2500 then return "FFA335EE"
    elseif score >= 2000 then return "FF0070DD"
    elseif score >= 1500 then return "FF1EFF00"
    else return "FF94A3B8" end
end

-- Per-search-cycle hover cache. Filled lazily by InspectSearchResult / IsValidSearchResultID /
-- the tooltip hook and emptied by DynamicGroup:InvalidateSearchResultCache() on
-- LFG_LIST_SEARCH_RESULT_UPDATED (single ID), LFG_LIST_SEARCH_RESULTS_RECEIVED,
-- LFGListSearchPanel_DoSearch / _Clear / _SetCategory (everything). Hover handlers must only
-- ever read this cache -- never re-query C_LFGList or rebuild tables per hover.
local searchCache = {
    meta = {},   -- [resultID] = InspectSearchResult() table (also carries lazily built meta.tip strings)
    valid = {},  -- [resultID] = true once GetSearchResultInfo has confirmed the ID is live
    best = {},   -- [mapID]    = { level, score, timed } from GetPlayerBestForDungeon
    stats = { builds = 0, invalidations = 0 },
}

local function IsValidSearchResultID(resultID)
    if type(resultID) ~= "number" or IsSecretValue(resultID) then
        return false
    end
    if searchCache.valid[resultID] then
        return true
    end
    if not C_LFGList or type(C_LFGList.GetSearchResultInfo) ~= "function" then
        return false
    end
    if type(C_LFGList.HasSearchResultInfo) == "function" then
        local okH, hasInfo = pcall(C_LFGList.HasSearchResultInfo, resultID)
        if okH and not IsSecretValue(hasInfo) and not hasInfo then
            return false
        end
    end
    local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
    if not ok or type(info) ~= "table" or IsSecretValue(info) then
        return false
    end
    searchCache.valid[resultID] = true
    return true
end

function DynamicGroup:InvalidateSearchResultCache(resultID)
    searchCache.stats.invalidations = searchCache.stats.invalidations + 1
    if type(resultID) == "number" and not IsSecretValue(resultID) then
        searchCache.meta[resultID] = nil
        searchCache.valid[resultID] = nil
        return
    end
    wipe(searchCache.meta)
    wipe(searchCache.valid)
    wipe(searchCache.best)
end

-- Read-only counters (builds = real C_LFGList rebuilds, invalidations = cache clears) used by the hover-budget regression test.
function DynamicGroup:GetSearchResultCacheStats()
    return searchCache.stats.builds, searchCache.stats.invalidations
end

-- Hover-safe settings accessor. EnsureDB() re-runs every migration, CopyDefaults over the whole DEFAULTS
-- table and the yield-hook IsAddOnLoaded sweep on EVERY call, which is far too heavy for a hover hook.
-- Hover paths use this instead: one full EnsureDB() per SavedVariables table, then a plain table read.
function DynamicGroup:GetHoverDB()
    local db = _G.DynamicGroupDB
    if type(db) == "table" and self._hoverDBRef == db then
        return db
    end
    db = EnsureDB()
    self._hoverDBRef = db
    return db
end

local MIDNIGHT_S2_FALLBACK_SLOTS = {
    { code = "AOF", name = "Altar of Fangs",       mapID = 543, spellID = 1286812, icon = 4511692, pathName = "Path of Venomous Evolution", patterns = { "altar", "fangs", "venomous evolution" }, spellCandidates = { 1286812 } },
    { code = "MR",  name = "Murder Row",           mapID = 541, spellID = 1286809, icon = 135764,  pathName = "Path of the Devious Smuggler", patterns = { "murder", "murder row", "devious smuggler" }, spellCandidates = { 1286809 } },
    { code = "DON", name = "Den of Nalorakk",      mapID = 540, spellID = 1286807, icon = 136095,  pathName = "Path of the Worthy Aspirant",  patterns = { "nalorakk", "worthy aspirant" },          spellCandidates = { 1286807 } },
    { code = "TBV", name = "The Blinding Vale",    mapID = 544, spellID = 1286801, icon = 4511694, pathName = "Path of the Blooming Verdure", patterns = { "blinding", "vale", "blooming verdure" }, spellCandidates = { 1286801 } },
    { code = "VSA", name = "Voidscar Arena",       mapID = 542, spellID = 1286804, icon = 136051,  pathName = "Path of the Brutal Combatant", patterns = { "voidscar", "voidscar arena", "brutal combatant" }, spellCandidates = { 1286804 } },
    { code = "KR",  name = "Kings' Rest",          mapID = 249, spellID = 1286830, icon = 2065599, pathName = "Path of the Slumbering Conqueror", patterns = { "kings", "slumbering conqueror" },    spellCandidates = { 1286830 } },
    { code = "TOS", name = "Temple of Sethraliss", mapID = 250, spellID = 1286828, icon = 2065604, pathName = "Path of the Sacred Temple",    patterns = { "sethraliss", "sacred temple" },          spellCandidates = { 1286828 } },
    { code = "RLP", name = "Ruby Life Pools",      mapID = 399, spellID = 393256,  icon = 4511698, pathName = "Path of the Clutch Defender",  patterns = { "ruby life", "clutch defender" },         spellCandidates = { 393256 } },
}

local KNOWN_DUNGEON_BY_MAP_ID = {
    [2]   = { code = "TOS", name = "Temple of the Jade Serpent", spellID = 131204,  spellCandidates = { 131204 } },
    [165] = { code = "SBG", name = "Shadowmoon Burial Grounds",  spellID = 159899,  spellCandidates = { 159899 } },
    [166] = { code = "GD",  name = "Grimrail Depot",             spellID = 159900,  spellCandidates = { 159900 } },
    [168] = { code = "EB",  name = "The Everbloom",              spellID = 159901,  spellCandidates = { 159901 } },
    [169] = { code = "ID",  name = "Iron Docks",                 spellID = 159896,  spellCandidates = { 159896 } },
    [198] = { code = "DHT", name = "Darkheart Thicket",          spellID = 424163,  spellCandidates = { 424163 } },
    [199] = { code = "BRH", name = "Black Rook Hold",            spellID = 424153,  spellCandidates = { 424153 } },
    [200] = { code = "HOV", name = "Halls of Valor",             spellID = 393764,  spellCandidates = { 393764 } },
    [206] = { code = "NL",  name = "Neltharion's Lair",          spellID = 410078,  spellCandidates = { 410078 } },
    [210] = { code = "COS", name = "Court of Stars",             spellID = 393766,  spellCandidates = { 393766 } },
    [227] = { code = "LOWR",name = "Return to Karazhan: Lower",  spellID = 373262,  spellCandidates = { 373262 } },
    [234] = { code = "UPPR",name = "Return to Karazhan: Upper",  spellID = 373262,  spellCandidates = { 373262 } },
    [244] = { code = "AD",  name = "Atal'Dazar",                 spellID = 424187,  spellCandidates = { 424187 } },
    [245] = { code = "FH",  name = "Freehold",                   spellID = 410071,  spellCandidates = { 410071 } },
    [247] = { code = "ML",  name = "The MOTHERLODE!!",           spellID = 467553,  spellCandidates = { 467553, 467555 } },
    [248] = { code = "WCM", name = "Waycrest Manor",             spellID = 424167,  spellCandidates = { 424167 } },
    [249] = { code = "KR",  name = "Kings' Rest",                spellID = 1286830, pathName = "Path of the Slumbering Conqueror", spellCandidates = { 1286830 } },
    [250] = { code = "TOS", name = "Temple of Sethraliss",       spellID = 1286828, pathName = "Path of the Sacred Temple",        spellCandidates = { 1286828 } },
    [251] = { code = "UNDR",name = "The Underrot",               spellID = 410074,  spellCandidates = { 410074 } },
    [253] = { code = "SOB", name = "Siege of Boralus",           spellID = 445418,  spellCandidates = { 445418, 464256 } },
    [353] = { code = "SOB", name = "Siege of Boralus",           spellID = 445418,  spellCandidates = { 445418, 464256 } },
    [369] = { code = "YARD",name = "Mechagon: Junkyard",         spellID = 373274,  spellCandidates = { 373274 } },
    [370] = { code = "WORK",name = "Mechagon: Workshop",         spellID = 373274,  spellCandidates = { 373274 } },
    [375] = { code = "MISTS",name = "Mists of Tirna Scithe",     spellID = 354464,  spellCandidates = { 354464 } },
    [376] = { code = "NW",  name = "The Necrotic Wake",          spellID = 354462,  spellCandidates = { 354462 } },
    [378] = { code = "HOA", name = "Halls of Atonement",         spellID = 354465,  spellCandidates = { 354465 } },
    [382] = { code = "TOP", name = "Theater of Pain",            spellID = 354467,  spellCandidates = { 354467 } },
    [391] = { code = "STRT",name = "Tazavesh: Streets",          spellID = 367416,  spellCandidates = { 367416 } },
    [392] = { code = "GMBT",name = "Tazavesh: Gambit",           spellID = 367416,  spellCandidates = { 367416 } },
    [399] = { code = "RLP", name = "Ruby Life Pools",            spellID = 393256,  pathName = "Path of the Clutch Defender",      spellCandidates = { 393256 } },
    [400] = { code = "NO",  name = "The Nokhud Offensive",       spellID = 393262,  spellCandidates = { 393262 } },
    [401] = { code = "BV",  name = "The Azure Vault",            spellID = 393279,  spellCandidates = { 393279 } },
    [402] = { code = "AOF", name = "Altar of Fangs",             spellID = 393273,  spellCandidates = { 393273 } },
    [403] = { code = "ULD", name = "Uldaman: Legacy of Tyr",     spellID = 393222,  spellCandidates = { 393222 } },
    [404] = { code = "NELT",name = "Neltharus",                  spellID = 393276,  spellCandidates = { 393276 } },
    [405] = { code = "BH",  name = "Brackenhide Hollow",         spellID = 393267,  spellCandidates = { 393267 } },
    [406] = { code = "HOI", name = "Halls of Infusion",          spellID = 393283,  spellCandidates = { 393283 } },
    [438] = { code = "VP",  name = "The Vortex Pinnacle",        spellID = 410080,  spellCandidates = { 410080 } },
    [456] = { code = "TOS", name = "Throne of the Tides",        spellID = 424142,  spellCandidates = { 424142 } },
    [463] = { code = "FALL",name = "Dawn of the Infinite: Fall", spellID = 424197,  spellCandidates = { 424197 } },
    [464] = { code = "RISE",name = "Dawn of the Infinite: Rise", spellID = 424197,  spellCandidates = { 424197 } },
    [499] = { code = "PSF", name = "Priory of the Sacred Flame", spellID = 445444,  spellCandidates = { 445444 } },
    [500] = { code = "ROOK",name = "The Rookery",                spellID = 445443,  spellCandidates = { 445443 } },
    [501] = { code = "SV",  name = "The Stonevault",             spellID = 445416,  spellCandidates = { 445416 } },
    [502] = { code = "COT", name = "City of Threads",            spellID = 445417,  spellCandidates = { 445417 } },
    [503] = { code = "AK",  name = "Ara-Kara, City of Echoes",   spellID = 445417,  spellCandidates = { 445417 } },
    [504] = { code = "DFC", name = "Darkflame Cleft",            spellID = 445441,  spellCandidates = { 445441 } },
    [505] = { code = "DB",  name = "The Dawnbreaker",            spellID = 445414,  spellCandidates = { 445414 } },
    [506] = { code = "BREW",name = "Cinderbrew Meadery",         spellID = 445440,  spellCandidates = { 445440 } },
    [507] = { code = "GB",  name = "Grim Batol",                 spellID = 445424,  spellCandidates = { 445424 } },
    [525] = { code = "FG",  name = "Operation: Floodgate",       spellID = 1216786, spellCandidates = { 1216786 } },
    [540] = { code = "DON", name = "Den of Nalorakk",            spellID = 1286807, pathName = "Path of the Worthy Aspirant",      spellCandidates = { 1286807 } },
    [541] = { code = "MR",  name = "Murder Row",                 spellID = 1286809, pathName = "Path of the Devious Smuggler",     spellCandidates = { 1286809 } },
    [542] = { code = "VSA", name = "Voidscar Arena",             spellID = 1286804, pathName = "Path of the Brutal Combatant",     spellCandidates = { 1286804 } },
    [543] = { code = "AOF", name = "Altar of Fangs",             spellID = 1286812, pathName = "Path of Venomous Evolution",       spellCandidates = { 1286812 } },
    [544] = { code = "TBV", name = "The Blinding Vale",          spellID = 1286801, pathName = "Path of the Blooming Verdure",     spellCandidates = { 1286801 } },
}

local activityInfoCache = {}
local seasonGroupToSlot = {}
local seasonSlotsCache = nil
local requestedMythicMapInfo = false

local function NormalizeDungeonMatchName(raw)
    if type(raw) ~= "string" then return "" end
    local clean = raw:gsub("%b()", " "):lower()
    clean = clean:gsub("[:,'\"%-]", " ")
    clean = clean:gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
    return clean
end

local function BuildDungeonShortCode(dungeonName, mapID)
    local known = mapID and KNOWN_DUNGEON_BY_MAP_ID[mapID] or nil
    if known and known.code then
        return known.code
    end
    local norm = NormalizeDungeonMatchName(dungeonName)
    if norm ~= "" then
        for _, fb in ipairs(MIDNIGHT_S2_FALLBACK_SLOTS) do
            if fb.patterns then
                for _, pat in ipairs(fb.patterns) do
                    if norm:find(pat, 1, true) then
                        return fb.code
                    end
                end
            end
        end
        local stopWords = { the = true, of = true, ["and"] = true, ["in"] = true, at = true, to = true, a = true }
        local letters = {}
        for word in norm:gmatch("%a+") do
            if not stopWords[word] then
                letters[#letters + 1] = word:sub(1, 1):upper()
            end
        end
        if #letters >= 2 and #letters <= 4 then
            return table.concat(letters)
        elseif #letters > 4 then
            return table.concat(letters, "", 1, 4)
        elseif #norm >= 2 then
            return norm:gsub("%s+", ""):sub(1, 3):upper()
        end
    end
    return mapID and ("M" .. tostring(mapID)) or "M+"
end

local function IsTeleportSpellKnown(spellID)
    if type(spellID) ~= "number" or spellID <= 0 then return false end
    if C_SpellBook and type(C_SpellBook.IsSpellInSpellBook) == "function" then
        local ok, known = pcall(C_SpellBook.IsSpellInSpellBook, spellID)
        if ok and known then return true end
    end
    if C_SpellBook and type(C_SpellBook.IsSpellKnown) == "function" then
        local ok, known = pcall(C_SpellBook.IsSpellKnown, spellID)
        if ok and known then return true end
    end
    if type(_G.IsSpellKnown) == "function" then
        local ok, known = pcall(_G.IsSpellKnown, spellID)
        if ok and known then return true end
    end
    if type(_G.IsPlayerSpell) == "function" then
        local ok, known = pcall(_G.IsPlayerSpell, spellID)
        if ok and known then return true end
    end
    return false
end

local function SafeGetSpellName(spellID)
    if IsSecretValue(spellID) or type(spellID) ~= "number" or spellID <= 0 then return nil end
    if C_Spell and type(C_Spell.GetSpellName) == "function" then
        local ok, name = pcall(C_Spell.GetSpellName, spellID)
        if ok and not IsSecretValue(name) and type(name) == "string" and name ~= "" then
            return name
        end
    end
    if type(_G.GetSpellInfo) == "function" then
        local ok, name = pcall(_G.GetSpellInfo, spellID)
        if ok and not IsSecretValue(name) and type(name) == "string" and name ~= "" then
            return name
        end
    end
    return nil
end

local function SafeGetSpellCooldown(spellID)
    if type(spellID) ~= "number" or spellID <= 0 then return 0, 0, false end
    if C_Spell and type(C_Spell.GetSpellCooldown) == "function" then
        local ok, info = pcall(C_Spell.GetSpellCooldown, spellID)
        if ok and type(info) == "table" and not IsSecretValue(info) and not IsSecretValue(info.startTime) and not IsSecretValue(info.duration) then
            local isEn = (not IsSecretValue(info.isEnabled)) and (info.isEnabled ~= false) or false
            return tonumber(info.startTime) or 0, tonumber(info.duration) or 0, isEn
        end
    end
    if type(_G.GetSpellCooldown) == "function" then
        local ok, st, dur, enabled = pcall(_G.GetSpellCooldown, spellID)
        if ok and not IsSecretValue(st) and not IsSecretValue(dur) then
            local isEn = (not IsSecretValue(enabled)) and (enabled ~= 0 and enabled ~= false) or false
            return tonumber(st) or 0, tonumber(dur) or 0, isEn
        end
    end
    return 0, 0, false
end

local function SafeGetSpellDescription(spellID)
    if type(spellID) ~= "number" or spellID <= 0 then return "" end
    if C_Spell and type(C_Spell.GetSpellDescription) == "function" then
        local ok, desc = pcall(C_Spell.GetSpellDescription, spellID)
        if ok and type(desc) == "string" and not IsSecretValue(desc) then
            return desc
        end
    end
    if type(_G.GetSpellDescription) == "function" then
        local ok, desc = pcall(_G.GetSpellDescription, spellID)
        if ok and type(desc) == "string" and not IsSecretValue(desc) then
            return desc
        end
    end
    return ""
end

local challengesMapToSpellCache = {}
local spellbookTeleportCache = nil

local function RefreshChallengesFrameTeleportCache()
    local cf = _G.ChallengesFrame
    if not cf or type(cf.DungeonIcons) ~= "table" then return end
    for _, icon in ipairs(cf.DungeonIcons) do
        local mID = icon and icon.mapID
        local sID = icon and icon.spellID
        if type(mID) == "number" and mID > 0 and type(sID) == "number" and sID > 0 and IsTeleportSpellKnown(sID) then
            challengesMapToSpellCache[mID] = sID
        end
    end
end

local function GetSpellbookTeleportEntries()
    if spellbookTeleportCache then
        return spellbookTeleportCache
    end
    local entries = {}
    local seenSpells = {}

    local function RecordTeleportSpell(spellID, fallbackName)
        if type(spellID) ~= "number" or spellID <= 0 or seenSpells[spellID] then return end
        if not IsTeleportSpellKnown(spellID) then return end
        local sName = SafeGetSpellName(spellID) or fallbackName
        if IsSecretValue(sName) or type(sName) ~= "string" or sName == "" then return end
        local lowerName = sName:lower()
        local isTeleportName = (lowerName:find("^path of") ~= nil) or (lowerName:find("teleport", 1, true) ~= nil)
        if not isTeleportName then return end
        seenSpells[spellID] = true
        local desc = SafeGetSpellDescription(spellID)
        entries[#entries + 1] = {
            spellID = spellID,
            name = sName,
            normName = NormalizeDungeonMatchName(sName),
            haystack = NormalizeDungeonMatchName(sName .. " " .. desc),
        }
    end

    local playerBank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if C_SpellBook and type(C_SpellBook.GetNumSpellBookSkillLines) == "function"
        and type(C_SpellBook.GetSpellBookItemInfo) == "function"
        and type(C_SpellBook.GetSpellBookSkillLineInfo) == "function"
        and playerBank
    then
        local okLines, numLines = pcall(C_SpellBook.GetNumSpellBookSkillLines)
        if okLines and type(numLines) == "number" then
            for line = 1, numLines do
                local okL, lineInfo = pcall(C_SpellBook.GetSpellBookSkillLineInfo, line)
                if okL and type(lineInfo) == "table" and not lineInfo.offSpecID then
                    local offset = tonumber(lineInfo.itemIndexOffset) or 0
                    local count = tonumber(lineInfo.numSpellBookItems) or 0
                    for slotIdx = offset + 1, offset + count do
                        local okI, itemInfo = pcall(C_SpellBook.GetSpellBookItemInfo, slotIdx, playerBank)
                        if okI and type(itemInfo) == "table" and not itemInfo.isOffSpec then
                            if Enum.SpellBookItemType and itemInfo.itemType == Enum.SpellBookItemType.Flyout and itemInfo.actionID then
                                if type(_G.GetFlyoutInfo) == "function" and type(_G.GetFlyoutSlotInfo) == "function" then
                                    local okF, _, _, numSlots = pcall(_G.GetFlyoutInfo, itemInfo.actionID)
                                    if okF and type(numSlots) == "number" then
                                        for fSlot = 1, numSlots do
                                            local okFS, fSpellID, _, fKnown = pcall(_G.GetFlyoutSlotInfo, itemInfo.actionID, fSlot)
                                            if okFS and fKnown and type(fSpellID) == "number" then
                                                RecordTeleportSpell(fSpellID)
                                            end
                                        end
                                    end
                                end
                            elseif itemInfo.spellID then
                                RecordTeleportSpell(itemInfo.spellID, itemInfo.name)
                            end
                        end
                    end
                end
            end
        end
    end

    spellbookTeleportCache = entries
    return entries
end

local STOP_WORDS_DUNGEON = {
    the = true, of = true, ["and"] = true, ["for"] = true, ["in"] = true, at = true, to = true,
    path = true, teleport = true, dungeon = true,
}

local function ResolveTeleportSpellForDungeon(mapID, code, dungeonName, fallbackSpellID)
    RefreshChallengesFrameTeleportCache()
    if mapID and challengesMapToSpellCache[mapID] and IsTeleportSpellKnown(challengesMapToSpellCache[mapID]) then
        return challengesMapToSpellCache[mapID], true
    end

    local candidates = {}
    local seen = {}
    local matchKeywords = {}
    local seenKw = {}
    local function AddCand(id)
        if type(id) == "number" and id > 0 and not seen[id] then
            seen[id] = true
            candidates[#candidates + 1] = id
        end
    end
    local function AddKeyword(kw)
        if type(kw) == "string" then
            local nkw = NormalizeDungeonMatchName(kw)
            if #nkw >= 3 and not STOP_WORDS_DUNGEON[nkw] and not seenKw[nkw] then
                seenKw[nkw] = true
                matchKeywords[#matchKeywords + 1] = nkw
            end
        end
    end

    AddCand(fallbackSpellID)
    local known = mapID and KNOWN_DUNGEON_BY_MAP_ID[mapID] or nil
    if known then
        AddCand(known.spellID)
        if known.spellCandidates then
            for _, cid in ipairs(known.spellCandidates) do AddCand(cid) end
        end
        if known.patterns then
            for _, pat in ipairs(known.patterns) do AddKeyword(pat) end
        end
    end
    local norm = NormalizeDungeonMatchName(dungeonName)
    if norm ~= "" then
        for word in norm:gmatch("%S+") do
            AddKeyword(word)
        end
    end
    local targetPathName = nil
    if known and known.pathName then targetPathName = known.pathName:lower() end
    for _, fb in ipairs(MIDNIGHT_S2_FALLBACK_SLOTS) do
        local matchFB = (code and fb.code == code)
        if not matchFB and norm ~= "" and fb.patterns then
            for _, pat in ipairs(fb.patterns) do
                if norm:find(pat, 1, true) then matchFB = true; break end
            end
        end
        if matchFB then
            if not targetPathName and fb.pathName then targetPathName = fb.pathName:lower() end
            AddCand(fb.spellID)
            if fb.spellCandidates then
                for _, cid in ipairs(fb.spellCandidates) do AddCand(cid) end
            end
            if fb.patterns then
                for _, pat in ipairs(fb.patterns) do AddKeyword(pat) end
            end
        end
    end

    -- Source A: Live Spellbook scan for exact "Path of ..." name match or keyword match first
    local sbEntries = GetSpellbookTeleportEntries()
    if targetPathName then
        for _, sb in ipairs(sbEntries) do
            if sb.haystack:find(targetPathName, 1, true) then
                if mapID then
                    challengesMapToSpellCache[mapID] = sb.spellID
                end
                return sb.spellID, true
            end
        end
    end
    if #matchKeywords > 0 then
        local bestSpellID = nil
        local bestScore = 0
        for _, sb in ipairs(sbEntries) do
            local score = 0
            for _, kw in ipairs(matchKeywords) do
                if sb.haystack:find(kw, 1, true) then
                    score = score + ((#kw >= 5) and 2 or 1)
                end
            end
            if score > bestScore then
                bestScore = score
                bestSpellID = sb.spellID
            end
        end
        if bestSpellID and bestScore >= 1 then
            if mapID then
                challengesMapToSpellCache[mapID] = bestSpellID
            end
            return bestSpellID, true
        end
    end

    -- Source B: Known fallback spell IDs
    for _, cid in ipairs(candidates) do
        if IsTeleportSpellKnown(cid) then
            return cid, true
        end
    end

    local primary = candidates[1] or 0
    return primary, IsTeleportSpellKnown(primary)
end

local function PopulateSeasonActivityGroups(slots)
    if not C_LFGList or type(C_LFGList.GetAvailableActivityGroups) ~= "function" or type(C_LFGList.GetActivityGroupInfo) ~= "function" then
        return
    end
    local okG, groupIDs = pcall(C_LFGList.GetAvailableActivityGroups, 2)
    if not okG or IsSecretValue(groupIDs) or type(groupIDs) ~= "table" then return end

    for _, gid in ipairs(groupIDs) do
        if not IsSecretValue(gid) then
            local okN, gName = pcall(C_LFGList.GetActivityGroupInfo, gid)
            local safeGName = okN and SafeReadableString(gName) or nil
            if safeGName and safeGName ~= "" then
                local normG = NormalizeDungeonMatchName(safeGName)
                for _, slot in ipairs(slots) do
                    local normS = NormalizeDungeonMatchName(slot.name)
                    if normS ~= "" and (normG == normS or normG:find(normS, 1, true) or normS:find(normG, 1, true)) then
                        slot.activityGroupID = gid
                        seasonGroupToSlot[gid] = slot
                        break
                    elseif slot.patterns then
                        local hit = false
                        for _, pat in ipairs(slot.patterns) do
                            if normG:find(pat, 1, true) then hit = true; break end
                        end
                        if hit then
                            slot.activityGroupID = gid
                            seasonGroupToSlot[gid] = slot
                            break
                        end
                    end
                end
            end
        end
    end
end

local function GetSeasonDungeonSlots(forceRefresh)
    if seasonSlotsCache and not forceRefresh then
        return seasonSlotsCache
    end
    if not requestedMythicMapInfo and C_MythicPlus and type(C_MythicPlus.RequestMapInfo) == "function" then
        requestedMythicMapInfo = true
        pcall(C_MythicPlus.RequestMapInfo)
    end

    local mapTable = nil
    if C_MythicPlus and type(C_MythicPlus.GetMapTable) == "function" then
        local okM, tbl = pcall(C_MythicPlus.GetMapTable)
        if okM and type(tbl) == "table" and #tbl > 0 then
            mapTable = tbl
        end
    end
    if (not mapTable or #mapTable == 0) and C_ChallengeMode and type(C_ChallengeMode.GetMapTable) == "function" then
        local okC, tbl = pcall(C_ChallengeMode.GetMapTable)
        if okC and type(tbl) == "table" and #tbl > 0 then
            mapTable = tbl
        end
    end

    local slots = {}
    if mapTable and #mapTable > 0 then
        for i = 1, math.min(8, #mapTable) do
            local mapID = tonumber(mapTable[i])
            if mapID then
                local fallbackMeta = KNOWN_DUNGEON_BY_MAP_ID[mapID]
                local dName = fallbackMeta and fallbackMeta.name or ("Dungeon #" .. tostring(mapID))
                local texture = nil
                if C_ChallengeMode and type(C_ChallengeMode.GetMapUIInfo) == "function" then
                    local okU, uiName, _, _, uiTex = pcall(C_ChallengeMode.GetMapUIInfo, mapID)
                    if okU and not IsSecretValue(uiName) and type(uiName) == "string" and uiName ~= "" then
                        dName = uiName
                    end
                    if okU and uiTex and not IsSecretValue(uiTex) then
                        texture = uiTex
                    end
                end
                local code = BuildDungeonShortCode(dName, mapID)
                local patterns = fallbackMeta and fallbackMeta.patterns or nil
                if not patterns then
                    for _, fb in ipairs(MIDNIGHT_S2_FALLBACK_SLOTS) do
                        if fb.code == code then
                            patterns = fb.patterns
                            if not texture then texture = fb.icon end
                            break
                        end
                    end
                end
                local spellID, spellKnown = ResolveTeleportSpellForDungeon(mapID, code, dName, fallbackMeta and fallbackMeta.spellID)
                slots[#slots + 1] = {
                    mapID = mapID,
                    code = code,
                    name = dName,
                    icon = texture or 136095,
                    spellID = spellID,
                    spellKnown = spellKnown,
                    patterns = patterns,
                }
            end
        end
    end

    if #slots == 0 then
        for _, fb in ipairs(MIDNIGHT_S2_FALLBACK_SLOTS) do
            local spellID, spellKnown = ResolveTeleportSpellForDungeon(fb.mapID, fb.code, fb.name, fb.spellID)
            local tex = fb.icon
            if C_ChallengeMode and type(C_ChallengeMode.GetMapUIInfo) == "function" then
                local okU, uiName, _, _, uiTex = pcall(C_ChallengeMode.GetMapUIInfo, fb.mapID)
                if okU and not IsSecretValue(uiName) and type(uiName) == "string" and uiName ~= "" then
                    fb.name = uiName
                end
                if okU and uiTex and not IsSecretValue(uiTex) then
                    tex = uiTex
                end
            end
            slots[#slots + 1] = {
                mapID = fb.mapID,
                code = fb.code,
                name = fb.name,
                icon = tex,
                spellID = spellID,
                spellKnown = spellKnown,
                patterns = fb.patterns,
            }
        end
    end

    PopulateSeasonActivityGroups(slots)
    seasonSlotsCache = slots
    return slots
end

local function MatchTextToDungeonSlot(text, slots)
    local norm = NormalizeDungeonMatchName(text)
    if norm == "" then return nil end
    local paddedNorm = " " .. norm .. " "
    for _, slot in ipairs(slots) do
        local normS = NormalizeDungeonMatchName(slot.name)
        if normS ~= "" then
            if norm == normS or paddedNorm:find(" " .. normS .. " ", 1, true) then
                return slot
            end
            if #norm >= 5 and not STOP_WORDS_DUNGEON[norm] and (" " .. normS .. " "):find(" " .. norm .. " ", 1, true) then
                return slot
            end
        end
        if slot.patterns then
            for _, pat in ipairs(slot.patterns) do
                if paddedNorm:find(" " .. pat .. " ", 1, true) then
                    return slot
                end
            end
        end
    end
    return nil
end

local function GetCachedActivityInfo(activityID)
    if IsSecretValue(activityID) or type(activityID) ~= "number" or activityID <= 0 then
        return nil
    end
    if activityInfoCache[activityID] then
        return activityInfoCache[activityID]
    end
    if not C_LFGList or type(C_LFGList.GetActivityInfoTable) ~= "function" then
        return nil
    end
    local ok, info = pcall(C_LFGList.GetActivityInfoTable, activityID)
    if not ok or IsSecretValue(info) or type(info) ~= "table" then
        return nil
    end

    local categoryID = (not IsSecretValue(info.categoryID) and tonumber(info.categoryID)) or 0
    local groupID = (not IsSecretValue(info.groupFinderActivityGroupID) and tonumber(info.groupFinderActivityGroupID)) or nil
    local rawMapID = (not IsSecretValue(info.mapChallengeModeID) and tonumber(info.mapChallengeModeID)) or nil
    local fullName = SafeReadableString(info.fullName) or ""
    local shortName = SafeReadableString(info.shortName) or ""
    local isMPlus = (not IsSecretValue(info.isMythicPlusActivity) and info.isMythicPlusActivity == true) or false
    local isDungeon = (categoryID == 2) or isMPlus or (not IsSecretValue(info.isMythicActivity) and info.isMythicActivity == true and categoryID == 2)

    local slots = GetSeasonDungeonSlots(false)
    local matchedSlot = nil
    if groupID and seasonGroupToSlot[groupID] then
        matchedSlot = seasonGroupToSlot[groupID]
    end
    if not matchedSlot and rawMapID then
        for _, slot in ipairs(slots) do
            if slot.mapID == rawMapID then matchedSlot = slot; break end
        end
    end
    if not matchedSlot and fullName ~= "" then
        matchedSlot = MatchTextToDungeonSlot(fullName, slots)
    end
    if not matchedSlot and groupID and C_LFGList and type(C_LFGList.GetActivityGroupInfo) == "function" then
        local okG, gName = pcall(C_LFGList.GetActivityGroupInfo, groupID)
        local safeGName = okG and SafeReadableString(gName) or nil
        if safeGName then
            matchedSlot = MatchTextToDungeonSlot(safeGName, slots)
            if matchedSlot then
                seasonGroupToSlot[groupID] = matchedSlot
            end
        end
    end

    local resolvedMapID = (matchedSlot and matchedSlot.mapID) or rawMapID
    local resolvedCode = (matchedSlot and matchedSlot.code) or BuildDungeonShortCode(fullName ~= "" and fullName or shortName, resolvedMapID)

    local entry = {
        activityID = activityID,
        categoryID = categoryID,
        groupID = groupID,
        mapID = resolvedMapID,
        code = resolvedCode,
        fullName = fullName,
        shortName = shortName,
        isMythicPlusActivity = isMPlus,
        isDungeonActivity = isDungeon,
    }
    activityInfoCache[activityID] = entry
    return entry
end

local function GetPlayerBestForDungeon(mapID)
    if type(mapID) ~= "number" or mapID <= 0 then
        return 0, 0, false
    end
    local bestLevel = 0
    local bestScore = 0
    local isTimed = false

    if C_MythicPlus and type(C_MythicPlus.GetSeasonBestAffixScoreInfoForMap) == "function" then
        local okA, affixScores, overallScore = pcall(C_MythicPlus.GetSeasonBestAffixScoreInfoForMap, mapID)
        if okA then
            if type(overallScore) == "number" and not IsSecretValue(overallScore) then
                bestScore = math.floor(overallScore + 0.5)
            end
            if type(affixScores) == "table" then
                for _, entry in ipairs(affixScores) do
                    if type(entry) == "table" then
                        local lvl = (not IsSecretValue(entry.level) and tonumber(entry.level)) or 0
                        if lvl > bestLevel then
                            bestLevel = lvl
                            if not IsSecretValue(entry.overTime) then
                                isTimed = (entry.overTime == false)
                            end
                        end
                    end
                end
            end
        end
    end

    if C_MythicPlus and type(C_MythicPlus.GetSeasonBestForMap) == "function" then
        local okS, intimeInfo, overtimeInfo = pcall(C_MythicPlus.GetSeasonBestForMap, mapID)
        if okS then
            if type(intimeInfo) == "table" then
                local lvl = (not IsSecretValue(intimeInfo.level) and tonumber(intimeInfo.level)) or 0
                if lvl >= bestLevel and lvl > 0 then
                    bestLevel = lvl
                    isTimed = true
                end
                local sc = (not IsSecretValue(intimeInfo.dungeonScore) and tonumber(intimeInfo.dungeonScore)) or 0
                if sc > bestScore then bestScore = math.floor(sc + 0.5) end
            end
            if bestLevel == 0 and type(overtimeInfo) == "table" then
                local lvl = (not IsSecretValue(overtimeInfo.level) and tonumber(overtimeInfo.level)) or 0
                if lvl > 0 then
                    bestLevel = lvl
                    isTimed = false
                end
                local sc = (not IsSecretValue(overtimeInfo.dungeonScore) and tonumber(overtimeInfo.dungeonScore)) or 0
                if sc > bestScore then bestScore = math.floor(sc + 0.5) end
            end
        end
    end

    return bestLevel, bestScore, isTimed
end

local function GetOwnedKeystoneInfo()
    local mapID, level = nil, 0
    if C_MythicPlus then
        if type(C_MythicPlus.GetOwnedKeystoneChallengeMapID) == "function" then
            local okM, id = pcall(C_MythicPlus.GetOwnedKeystoneChallengeMapID)
            if okM and not IsSecretValue(id) and tonumber(id) then
                mapID = tonumber(id)
            end
        end
        if type(C_MythicPlus.GetOwnedKeystoneLevel) == "function" then
            local okL, lvl = pcall(C_MythicPlus.GetOwnedKeystoneLevel)
            if okL and not IsSecretValue(lvl) and tonumber(lvl) then
                level = tonumber(lvl)
            end
        end
    end
    if not mapID or level <= 0 then
        return nil, 0, nil, nil
    end
    local slots = GetSeasonDungeonSlots(false)
    for _, slot in ipairs(slots) do
        if slot.mapID == mapID then
            return mapID, level, slot.code, slot.name
        end
    end
    local dName = "Keystone Dungeon"
    if C_ChallengeMode and type(C_ChallengeMode.GetMapUIInfo) == "function" then
        local okU, uiName = pcall(C_ChallengeMode.GetMapUIInfo, mapID)
        if okU and not IsSecretValue(uiName) and type(uiName) == "string" and uiName ~= "" then
            dName = uiName
        end
    end
    return mapID, level, BuildDungeonShortCode(dName, mapID), dName
end

local function HasActiveDungeonFilters(db)
    if type(db) ~= "table" or type(db.filteredDungeons) ~= "table" then return false end
    for _, v in pairs(db.filteredDungeons) do
        if v then return true end
    end
    return false
end

local function CountActiveUtilityFilters(db)
    if type(db) ~= "table" then return 0 end
    local count = 0
    if db.needsTank then count = count + 1 end
    if db.needsHealer then count = count + 1 end
    if db.needsDamage then count = count + 1 end
    if db.noDuplicateClass then count = count + 1 end
    if db.hasTank then count = count + 1 end
    if db.hasHealer then count = count + 1 end
    if db.hasLust or db.partyFitFilter == "NEEDS_LUST" or db.partyFitFilter == "NEEDS_BOTH" then count = count + 1 end
    if db.hasCR or db.partyFitFilter == "NEEDS_CR" or db.partyFitFilter == "NEEDS_BOTH" then count = count + 1 end
    return count
end

local recentSearchResultCache = {}
local recentSearchResultCount = 0
local recentPendingInviteMeta = nil
local declinedResultIDs = {}
local lastSearchTimestamp = nil

local function ExtractActivityAndNameFromInfo(info)
    if IsSecretValue(info) or type(info) ~= "table" then
        return nil, nil
    end
    local activityID = nil
    if not IsSecretValue(info.activityID) then
        local a = tonumber(info.activityID)
        if a and a > 0 then activityID = a end
    end
    if not activityID and not IsSecretValue(info.activityIDs) and type(info.activityIDs) == "table" then
        local firstAct = info.activityIDs[1]
        if not IsSecretValue(firstAct) then
            local a = tonumber(firstAct)
            if a and a > 0 then activityID = a end
        end
    end
    local safeName = SafeReadableString(info.name)
    local listingName = (safeName and safeName ~= "") and safeName or nil
    return activityID, listingName
end

local function CacheSearchResultDungeonMeta(resultID, searchInfoOverride, fallbackListingName, markPendingInvite, fallbackActivityText)
    if IsSecretValue(resultID) or type(resultID) ~= "number" or resultID <= 0 then
        return nil
    end
    local now = (type(_G.GetTime) == "function" and _G.GetTime()) or 0
    local existing = recentSearchResultCache[resultID]
    local activityID, listingName = ExtractActivityAndNameFromInfo(searchInfoOverride)
    if (not activityID or not listingName) and C_LFGList and type(C_LFGList.GetSearchResultInfo) == "function" then
        local okR, rInfo = pcall(C_LFGList.GetSearchResultInfo, resultID)
        if okR and type(rInfo) == "table" and not IsSecretValue(rInfo) then
            local liveAct, liveName = ExtractActivityAndNameFromInfo(rInfo)
            if not activityID and liveAct then activityID = liveAct end
            if not listingName and liveName then listingName = liveName end
        end
    end
    if (not listingName or listingName == "") and type(fallbackListingName) == "string" and not IsSecretValue(fallbackListingName) and fallbackListingName ~= "" then
        listingName = fallbackListingName
    end
    if existing then
        if not activityID and existing.activityID then activityID = existing.activityID end
        if (not listingName or listingName == "") and (existing.listingName or existing.name) then
            listingName = existing.listingName or existing.name
        end
    end

    local safeActivityText = (type(fallbackActivityText) == "string" and not IsSecretValue(fallbackActivityText) and fallbackActivityText ~= "") and fallbackActivityText or nil
    local actMeta = activityID and GetCachedActivityInfo(activityID) or nil
    local isKnownNonDungeon = (actMeta ~= nil and not actMeta.isDungeonActivity)
        or (not activityID and existing and existing.isNonDungeon == true)

    local resolvedFromActivityText = false
    local meta = nil
    if not isKnownNonDungeon then
        if activityID then
            meta = DynamicGroup:ResolveDungeonTeleportMetadata(activityID, listingName, false)
            if not meta and safeActivityText and not actMeta then
                meta = DynamicGroup:ResolveDungeonTeleportMetadata(nil, safeActivityText, false)
                resolvedFromActivityText = (meta ~= nil)
            end
        else
            if safeActivityText then
                meta = DynamicGroup:ResolveDungeonTeleportMetadata(nil, safeActivityText, false)
                resolvedFromActivityText = (meta ~= nil)
            end
            if not meta and not (existing and existing.dungeonName) and listingName and listingName ~= "" then
                meta = DynamicGroup:ResolveDungeonTeleportMetadata(nil, listingName, false)
                resolvedFromActivityText = false
            end
        end
    end
    local stored = nil
    if isKnownNonDungeon then
        stored = {
            resultID = resultID,
            activityID = activityID or (existing and existing.activityID) or nil,
            isNonDungeon = true,
            name = listingName,
            listingName = listingName,
            timestamp = now,
        }
    elseif meta then
        local effectiveListingName = (listingName and listingName ~= "") and listingName
            or (not resolvedFromActivityText and meta.listingName)
            or meta.dungeonName
        stored = {
            resultID = resultID,
            activityID = meta.activityID or activityID,
            mapID = meta.mapID,
            code = meta.code,
            dungeonName = meta.dungeonName,
            listingName = effectiveListingName,
            name = effectiveListingName,
            icon = meta.icon,
            spellID = meta.spellID,
            spellKnown = meta.spellKnown and true or false,
            timestamp = now,
        }
    elseif existing and existing.dungeonName then
        existing.timestamp = now
        if activityID and not existing.activityID then existing.activityID = activityID end
        if listingName and listingName ~= "" and (not existing.listingName or existing.listingName == existing.dungeonName) then
            existing.listingName = listingName
            existing.name = listingName
        end
        stored = existing
    elseif activityID or listingName then
        -- Preserve a fresh resolved pending invite (e.g. from LFGListInviteDialog_Show ActivityName)
        -- instead of clobbering it with an unresolved bare stub when GetSearchResultInfo is nil
        local pending = recentPendingInviteMeta
        if markPendingInvite and not activityID and not safeActivityText
            and pending and pending.dungeonName and pending.isNonDungeon ~= true
            and (pending.resultID == nil or pending.resultID == resultID)
            and ((now == 0) or not pending.timestamp or ((now - pending.timestamp) <= 30)) then
            pending.resultID = resultID
            pending.timestamp = now
            if listingName and listingName ~= "" and (not pending.listingName or pending.listingName == pending.dungeonName) then
                pending.listingName = listingName
                pending.name = listingName
            end
            stored = pending
        else
            stored = {
                resultID = resultID,
                activityID = activityID,
                name = listingName,
                listingName = listingName,
                timestamp = now,
            }
        end
    end

    if stored then
        if not recentSearchResultCache[resultID] then
            recentSearchResultCount = recentSearchResultCount + 1
            if recentSearchResultCount > 250 and now > 0 then
                local kept = 0
                for k, v in pairs(recentSearchResultCache) do
                    if type(v) == "table" and v.timestamp and (now - v.timestamp) > 1800 then
                        recentSearchResultCache[k] = nil
                    else
                        kept = kept + 1
                    end
                end
                recentSearchResultCount = kept
            end
        end
        recentSearchResultCache[resultID] = stored
        if markPendingInvite then
            if stored.isNonDungeon or (safeActivityText and not stored.dungeonName) then
                recentPendingInviteMeta = nil
            else
                recentPendingInviteMeta = stored
            end
        end
    elseif markPendingInvite and safeActivityText then
        recentPendingInviteMeta = nil
    end
    return stored
end

local function AddSearchFreshnessTooltipLine(tooltip)
    if not tooltip or not lastSearchTimestamp or type(_G.GetTime) ~= "function" then return end
    local elapsed = math.max(0, math.floor((_G.GetTime() or 0) - lastSearchTimestamp + 0.5))
    tooltip:AddLine(string.format("Last Refreshed: %ds ago", elapsed), 0.58, 0.64, 0.72)
end

local InspectSearchResult
do
local function BuildSearchResultMeta(resultID)
    if not IsValidSearchResultID(resultID) then
        return nil
    end
    local ok, searchInfo = pcall(C_LFGList.GetSearchResultInfo, resultID)
    if not ok or type(searchInfo) ~= "table" or IsSecretValue(searchInfo) then
        return nil
    end

    local safeLeader = SafeReadableString(searchInfo.leaderName)
    local hasLeader = (safeLeader ~= nil and safeLeader ~= "")
    local leaderName = hasLeader and safeLeader or ""
    local leaderScore = (not IsSecretValue(searchInfo.leaderOverallDungeonScore) and tonumber(searchInfo.leaderOverallDungeonScore)) or 0
    local numMembers = (not IsSecretValue(searchInfo.numMembers) and tonumber(searchInfo.numMembers)) or 0
    local maxMembers = (not IsSecretValue(searchInfo.maxMembers) and tonumber(searchInfo.maxMembers)) or 5
    if maxMembers <= 0 then maxMembers = 5 end

    local okCls, _, playerClassFile = pcall(UnitClass, "player")
    if not okCls or IsSecretValue(playerClassFile) then playerClassFile = nil end
    local tanks, healers, dps = 0, 0, 0
    local tankClass, healerClass = nil, nil
    local dpsClasses = {}
    local hasLust, hasCR, hasPlayerClass = false, false, false
    local memberDots = {}

    if numMembers > 0 then
        local hasPlayerInfoAPI = (type(C_LFGList.GetSearchResultPlayerInfo) == "function")
        local hasMemberInfoAPI = (type(C_LFGList.GetSearchResultMemberInfo) == "function")
        for i = 1, math.min(numMembers, 5) do
            local role, classFile = nil, nil
            if hasPlayerInfoAPI then
                local pOk, pInfo = pcall(C_LFGList.GetSearchResultPlayerInfo, resultID, i)
                if pOk and not IsSecretValue(pInfo) and type(pInfo) == "table" then
                    role = SafeReadableString(pInfo.assignedRole)
                    classFile = SafeReadableString(pInfo.classFilename)
                    local pName = SafeReadableString(pInfo.name)
                    if not hasLeader and not IsSecretValue(pInfo.isLeader) and pInfo.isLeader and pName and pName ~= "" then
                        leaderName = pName
                        hasLeader = true
                    end
                end
            elseif hasMemberInfoAPI then
                local mOk, r, c = pcall(C_LFGList.GetSearchResultMemberInfo, resultID, i)
                if mOk then
                    role = SafeReadableString(r)
                    classFile = SafeReadableString(c)
                end
            end

            if role then
                if role == "TANK" then
                    tanks = tanks + 1
                    if not tankClass and classFile then tankClass = classFile end
                elseif role == "HEALER" then
                    healers = healers + 1
                    if not healerClass and classFile then healerClass = classFile end
                else
                    dps = dps + 1
                    dpsClasses[#dpsClasses + 1] = classFile or false
                end

                if classFile then
                    if LUST_CLASSES[classFile] then hasLust = true end
                    if CR_CLASSES[classFile] then hasCR = true end
                    if playerClassFile and classFile == playerClassFile then hasPlayerClass = true end
                end

                local hex = (classFile and CLASS_COLORS_HEX[classFile]) or "FF94A3B8"
                local rTag = ROLE_SHORT[role] or "D"
                memberDots[#memberDots + 1] = "|c" .. hex .. rTag .. "|r"
            end
        end
    end

    local activityID = (not IsSecretValue(searchInfo.activityID) and tonumber(searchInfo.activityID)) or nil
    if not activityID and not IsSecretValue(searchInfo.activityIDs) and type(searchInfo.activityIDs) == "table" then
        local firstAct = searchInfo.activityIDs[1]
        if not IsSecretValue(firstAct) and tonumber(firstAct) then
            activityID = tonumber(firstAct)
        end
    end
    local actMeta = activityID and GetCachedActivityInfo(activityID) or nil
    local rawListingName = SafeReadableString(searchInfo.name)
    if resultID then
        CacheSearchResultDungeonMeta(resultID, searchInfo, rawListingName, false)
    end

    local regionKey, realmName = "PENDING", ""
    if hasLeader then
        regionKey, realmName = DynamicGroup:ResolveLeaderRegion(leaderName)
    end

    local isDelisted = (not IsSecretValue(searchInfo.isDelisted) and searchInfo.isDelisted) and true or false
    local hasLeaver = false
    if not IsSecretValue(searchInfo.hasLeaver) and searchInfo.hasLeaver then
        hasLeaver = true
    elseif not IsSecretValue(searchInfo.isLeaver) and searchInfo.isLeaver then
        hasLeaver = true
    end
    if not hasLeaver and numMembers > 0 and type(C_LFGList.GetSearchResultPlayerInfo) == "function" then
        for i = 1, math.min(numMembers, 5) do
            local pOk, pInfo = pcall(C_LFGList.GetSearchResultPlayerInfo, resultID, i)
            if pOk and type(pInfo) == "table" and not IsSecretValue(pInfo) then
                if (not IsSecretValue(pInfo.isLeaver) and pInfo.isLeaver) or (not IsSecretValue(pInfo.isDeserter) and pInfo.isDeserter) then
                    hasLeaver = true
                    break
                end
            end
        end
    end

    return {
        resultID = resultID,
        searchInfo = searchInfo,
        leaderName = leaderName,
        realmName = realmName,
        regionKey = regionKey,
        leaderScore = leaderScore,
        numMembers = numMembers,
        maxMembers = maxMembers,
        openSlots = math.max(0, maxMembers - numMembers),
        isDelisted = isDelisted,
        hasLeaver = hasLeaver,
        isFull = (numMembers >= maxMembers),
        tanks = tanks,
        healers = healers,
        dps = dps,
        tankClass = tankClass,
        healerClass = healerClass,
        dpsClasses = dpsClasses,
        hasLust = hasLust,
        hasCR = hasCR,
        hasPlayerClass = hasPlayerClass,
        activityID = activityID,
        challengeMapID = actMeta and actMeta.mapID or nil,
        dungeonCode = actMeta and actMeta.code or nil,
        isMythicPlusActivity = actMeta and actMeta.isMythicPlusActivity or false,
        isDungeonActivity = actMeta and actMeta.isDungeonActivity or false,
        memberDots = memberDots,
    }
end

-- Cached front door. A resultID is only ever rebuilt once per search cycle (or after its own
-- LFG_LIST_SEARCH_RESULT_UPDATED); nil results are never cached so a late-arriving ID still resolves.
InspectSearchResult = function(resultID)
    if type(resultID) ~= "number" or IsSecretValue(resultID) then
        return nil
    end
    local cached = searchCache.meta[resultID]
    if cached then
        return cached
    end
    local meta = BuildSearchResultMeta(resultID)
    if meta then
        searchCache.stats.builds = searchCache.stats.builds + 1
        searchCache.meta[resultID] = meta
    end
    return meta
end
end -- do (BuildSearchResultMeta stays block-local to spare main-chunk locals)

local function SafeGetSpecialization()
    if C_SpecializationInfo and type(C_SpecializationInfo.GetSpecialization) == "function" then
        return C_SpecializationInfo.GetSpecialization()
    end
    if type(GetSpecialization) == "function" then
        return GetSpecialization()
    end
    return nil
end

local function SafeGetSpecializationRole(specIndex)
    if C_SpecializationInfo and type(C_SpecializationInfo.GetSpecializationRole) == "function" then
        return C_SpecializationInfo.GetSpecializationRole(specIndex)
    end
    if type(GetSpecializationRole) == "function" then
        return GetSpecializationRole(specIndex)
    end
    return nil
end

local function SafeGetSpecializationInfo(specIndex)
    if C_SpecializationInfo and type(C_SpecializationInfo.GetSpecializationInfo) == "function" then
        return C_SpecializationInfo.GetSpecializationInfo(specIndex)
    end
    if type(GetSpecializationInfo) == "function" then
        return GetSpecializationInfo(specIndex)
    end
    return nil
end

local function GetPlayerActiveRoleAndLust()
    local role = "DAMAGER"
    local okSp, spec = pcall(SafeGetSpecialization)
    if okSp and spec and not IsSecretValue(spec) then
        local okR, r = pcall(SafeGetSpecializationRole, spec)
        if okR and type(r) == "string" and not IsSecretValue(r) and r ~= "" then
            role = r
        end
    end
    local okCls, _, classFile = pcall(UnitClass, "player")
    if not okCls or IsSecretValue(classFile) then classFile = nil end
    local playerHasLust = (classFile and LUST_CLASSES[classFile]) and true or false
    return role, playerHasLust
end

local function GroupNeedsRole(meta, role)
    if not meta then return true end
    if meta.maxMembers > 5 then return not meta.isFull end
    if role == "TANK" then return meta.tanks < 1
    elseif role == "HEALER" then return meta.healers < 1
    else return meta.dps < 3 end
end

local isSyncingAdvancedFilter = false

local function HealBlizzardMythicPlusDifficultyFlag(adv, db)
    if type(adv) ~= "table" or type(db) ~= "table" then return false end
    local allDiffFalse = (adv.difficultyNormal == false and adv.difficultyHeroic == false and adv.difficultyMythic == false and adv.difficultyMythicPlus == false)
    if allDiffFalse or (db._fixedMPlusDifficultyReset ~= true and adv.difficultyMythicPlus == false) then
        adv.difficultyMythicPlus = true
        db._fixedMPlusDifficultyReset = true
        return true
    end
    if db._fixedMPlusDifficultyReset ~= true then
        db._fixedMPlusDifficultyReset = true
    end
    return false
end

local function PushFiltersToBlizzardAdvancedFilter(syncDungeons)
    if isSyncingAdvancedFilter then return end
    if not C_LFGList or type(C_LFGList.GetAdvancedFilter) ~= "function" or type(C_LFGList.SaveAdvancedFilter) ~= "function" then
        return
    end
    isSyncingAdvancedFilter = true
    pcall(function()
        local okG, adv = pcall(C_LFGList.GetAdvancedFilter)
        if not okG or type(adv) ~= "table" then return end
        local db = EnsureDB()

        adv.needsTank = (db.needsTank == true)
        adv.needsHealer = (db.needsHealer == true)
        adv.needsDamage = (db.needsDamage == true)
        adv.needsMyClass = (db.noDuplicateClass == true)
        adv.hasTank = (db.hasTank == true)
        adv.hasHealer = (db.hasHealer == true)
        HealBlizzardMythicPlusDifficultyFlag(adv, db)

        if syncDungeons then
            local slots = GetSeasonDungeonSlots(false)
            local seasonGroupLookup = {}
            local allSeasonGroupIDs = {}
            local selectedGroupIDs = {}
            for _, slot in ipairs(slots) do
                if slot.activityGroupID then
                    seasonGroupLookup[slot.activityGroupID] = true
                    allSeasonGroupIDs[#allSeasonGroupIDs + 1] = slot.activityGroupID
                    if db.filteredDungeons[slot.code] or db.filteredDungeons[slot.mapID] then
                        selectedGroupIDs[#selectedGroupIDs + 1] = slot.activityGroupID
                    end
                end
            end
            if #allSeasonGroupIDs > 0 then
                local nextActs = {}
                if type(adv.activities) == "table" then
                    for _, gid in ipairs(adv.activities) do
                        if not seasonGroupLookup[gid] then
                            nextActs[#nextActs + 1] = gid
                        end
                    end
                end
                local toAdd = HasActiveDungeonFilters(db) and selectedGroupIDs or allSeasonGroupIDs
                for _, gid in ipairs(toAdd) do
                    nextActs[#nextActs + 1] = gid
                end
                adv.activities = nextActs
            end
        end

        pcall(C_LFGList.SaveAdvancedFilter, adv)
    end)
    isSyncingAdvancedFilter = false
end

local function PullFiltersFromBlizzardAdvancedFilter()
    if isSyncingAdvancedFilter then return end
    if not C_LFGList or type(C_LFGList.GetAdvancedFilter) ~= "function" then
        return
    end
    isSyncingAdvancedFilter = true
    pcall(function()
        local okG, adv = pcall(C_LFGList.GetAdvancedFilter)
        if not okG or type(adv) ~= "table" then return end
        local db = EnsureDB()

        if HealBlizzardMythicPlusDifficultyFlag(adv, db) and type(C_LFGList.SaveAdvancedFilter) == "function" then
            pcall(C_LFGList.SaveAdvancedFilter, adv)
        end

        if adv.needsTank ~= nil then
            db.needsTank = (adv.needsTank == true)
        end
        if adv.needsHealer ~= nil then
            db.needsHealer = (adv.needsHealer == true)
        end
        if adv.needsDamage ~= nil then
            db.needsDamage = (adv.needsDamage == true)
        end
        if adv.needsMyClass ~= nil then
            db.noDuplicateClass = (adv.needsMyClass == true)
        end
        if adv.hasTank ~= nil then
            db.hasTank = (adv.hasTank == true)
        end
        if adv.hasHealer ~= nil then
            db.hasHealer = (adv.hasHealer == true)
        end
        SyncLegacyPartyFitFromFlags(db)
    end)
    isSyncingAdvancedFilter = false
end

local function DoesMetaPassAllFilters(meta, db, myRole)
    if not meta then return false end
    if meta.regionKey ~= "PENDING" and db.enabledRegions[meta.regionKey] == false then
        return false
    end

    local minScore = tonumber(db.minLeaderScore) or 0
    if minScore > 0 and meta.leaderScore < minScore then
        return false
    end

    if db.hideFullGroups and (meta.isFull or meta.isDelisted) then
        return false
    end

    local rawSpCat = _G.LFGListFrame and _G.LFGListFrame.SearchPanel and _G.LFGListFrame.SearchPanel.categoryID
    local spCat = (not IsSecretValue(rawSpCat) and type(rawSpCat) == "number") and rawSpCat or nil
    local inDungeonContext = meta.isDungeonActivity or (spCat == 2)
    if inDungeonContext and HasActiveDungeonFilters(db) then
        local matched = (meta.dungeonCode and db.filteredDungeons[meta.dungeonCode])
            or (meta.challengeMapID and db.filteredDungeons[meta.challengeMapID])
        if not matched and (meta.activityID or meta.dungeonCode or meta.challengeMapID) then
            return false
        end
    end

    if db.needsTank then
        if meta.maxMembers <= 5 then
            if (tonumber(meta.tanks) or 0) >= 1 then return false end
        elseif meta.isFull then
            return false
        end
    end
    if db.needsHealer then
        if meta.maxMembers <= 5 then
            if (tonumber(meta.healers) or 0) >= 1 then return false end
        elseif meta.isFull then
            return false
        end
    end
    if db.needsDamage then
        if meta.maxMembers <= 5 then
            if (tonumber(meta.dps) or 0) >= 3 then return false end
        elseif meta.isFull then
            return false
        end
    end

    if db.noDuplicateClass and meta.hasPlayerClass then
        return false
    end

    if db.hasTank and (tonumber(meta.tanks) or 0) < 1 then
        return false
    end

    if db.hasHealer and (tonumber(meta.healers) or 0) < 1 then
        return false
    end

    local fitFilter = db.partyFitFilter or "ALL"
    if (db.hasLust or fitFilter == "NEEDS_LUST" or fitFilter == "NEEDS_BOTH") and not meta.hasLust then
        return false
    end
    if (db.hasCR or fitFilter == "NEEDS_CR" or fitFilter == "NEEDS_BOTH") and not meta.hasCR then
        return false
    end

    return true
end

local function ResolveLiveResultID(entry)
    if not entry then return nil end
    if type(entry.GetElementData) == "function" then
        local okEd, elementData = pcall(entry.GetElementData, entry)
        if okEd and elementData and not IsSecretValue(elementData) then
            if type(elementData) == "table" then
                local rID = elementData.resultID or elementData.id or elementData.searchResultID
                if rID and not IsSecretValue(rID) and type(rID) == "number" then return rID end
            elseif type(elementData) == "number" then
                return elementData
            end
        end
    end
    if entry.resultID and not IsSecretValue(entry.resultID) and type(entry.resultID) == "number" then
        return entry.resultID
    end
    return nil
end

local function HasExternalLFGConflict()
    if IsYieldingSharedHooks() then
        return true, "Suite Conflict Resolution (AUTO_YIELD)"
    end
    -- Check WindTools QuickJoin
    if _G.WindTools and _G.WindTools.GetModule then
        local ok, mod = pcall(_G.WindTools.GetModule, _G.WindTools, "QuickJoin")
        if ok and mod and mod.db and mod.db.enable then
            return true, "WindTools QuickJoin"
        end
    end
    if _G.ElvUI and _G.ElvUI[1] then
        local E = _G.ElvUI[1]
        if E.db and E.db.windtools and E.db.windtools.more and E.db.windtools.more.quickJoin and E.db.windtools.more.quickJoin.enable then
            return true, "WindTools QuickJoin"
        end
        if E.private and E.private.wt and E.private.wt.quickJoin then
            return true, "WindTools QuickJoin"
        end
    end
    -- Check EUI LFG Quick Join
    if _G.EUI and _G.EUI.db and _G.EUI.db.lfg and _G.EUI.db.lfg.enable then
        return true, "EUI LFG"
    end
    -- Check Premade Groups Filter quick signup if active
    if _G.PremadeGroupsFilter and _G.PremadeGroupsFilter.QuickSignUpActive then
        return true, "PremadeGroupsFilter QuickSignUp"
    end
    return false, nil
end

local lastSignUpResultID = nil
local lastSignUpTime = 0
local isPerformingAutoSignUp = false
local _dgDialogState = setmetatable({}, { __mode = "k" })
local OnLFGListApplicationDialogUpdateRoles
local SnapDialogSignUpUnderCursor

local function IsAnySignUpModifierDown()
    if type(_G.IsModifierKeyDown) == "function" then
        local ok, down = pcall(_G.IsModifierKeyDown)
        if ok and not IsSecretValue(down) and down == true then return true end
    end
    if type(_G.IsShiftKeyDown) == "function" then
        local ok, down = pcall(_G.IsShiftKeyDown)
        if ok and not IsSecretValue(down) and down == true then return true end
    end
    if type(_G.IsAltKeyDown) == "function" then
        local ok, down = pcall(_G.IsAltKeyDown)
        if ok and not IsSecretValue(down) and down == true then return true end
    end
    if type(_G.IsControlKeyDown) == "function" then
        local ok, down = pcall(_G.IsControlKeyDown)
        if ok and not IsSecretValue(down) and down == true then return true end
    end
    return false
end

local function PerformLFGSignUp(entry, isDoubleClick, explicitResultID)
    if InCombatLockdown and InCombatLockdown() then return end
    if HasExternalLFGConflict() then return end

    local liveResultID = (not IsSecretValue(explicitResultID) and type(explicitResultID) == "number" and explicitResultID)
        or (entry and not IsSecretValue(entry.resultID) and type(entry.resultID) == "number" and entry.resultID)
        or ResolveLiveResultID(entry)
    if not liveResultID then return end

    -- Verify search result info is valid and not delisted before opening the Sign-Up dialog
    if not C_LFGList or type(C_LFGList.GetSearchResultInfo) ~= "function" then
        return
    end
    if type(C_LFGList.HasSearchResultInfo) == "function" then
        local okHas, hasInfo = pcall(C_LFGList.HasSearchResultInfo, liveResultID)
        if okHas and not IsSecretValue(hasInfo) and hasInfo == false then
            return
        end
    end

    local okInfo, searchInfo = pcall(C_LFGList.GetSearchResultInfo, liveResultID)
    if not okInfo or IsSecretValue(searchInfo) or type(searchInfo) ~= "table" then
        return
    end
    if (not IsSecretValue(searchInfo.isDelisted) and searchInfo.isDelisted == true)
        or (not IsSecretValue(searchInfo.hasSearchResult) and searchInfo.hasSearchResult == false) then
        return
    end

    -- Eagerly cache resolved dungeon metadata before signing up (survives instant 5/5 server auto-delist)
    CacheSearchResultDungeonMeta(liveResultID, searchInfo, nil, false)

    -- Skip reopening the Sign-Up dialog if the player already has an active application or invite for this listing
    if type(C_LFGList.GetApplicationInfo) == "function" then
        local okApp, _, appStatus = pcall(C_LFGList.GetApplicationInfo, liveResultID)
        if okApp and not IsSecretValue(appStatus) and (appStatus == "applied" or appStatus == "invited") then
            return
        end
    end

    local now = (GetTime and GetTime()) or 0
    if (now - lastSignUpTime) < 0.40 and lastSignUpResultID == liveResultID then
        -- Debounce rapid duplicate trigger within 400ms on same group (global + mixin click hooks)
        return
    end

    local sp = _G.LFGListFrame and _G.LFGListFrame.SearchPanel
    if not sp then return end

    -- Never write sp.selectedResult or call LFGListSearchPanel_UpdateButtonStatus directly
    -- on Blizzard's SearchPanel; Blizzard's secure click handler already sets selectedResult,
    -- and mutating SearchPanel fields taints LFGListSearchEntry_Update on Midnight secret strings.
    local spAlreadySelected = (not IsSecretValue(sp.selectedResult) and sp.selectedResult == liveResultID)

    lastSignUpResultID = liveResultID
    lastSignUpTime = now

    local function GetDialog()
        return _G.LFGListApplicationDialog
    end
    local function IsDialogShownNow()
        local dlg = GetDialog()
        if not dlg or type(dlg.IsShown) ~= "function" then return false end
        local okS, shown = pcall(dlg.IsShown, dlg)
        return (okS and not IsSecretValue(shown) and shown == true) or false
    end

    local db = EnsureDB()
    local wantQuickSnap = (db.oneClickSignUp == true) and (not IsPlayerInCombat()) and (not IsAnySignUpModifierDown())

    -- Prefer Blizzard's own SearchPanel SignUpButton when Blizzard already selected liveResultID;
    -- fall back cleanly to LFGListApplicationDialog_Show and a non-mutating SearchPanel proxy
    -- for LFGListSearchPanel_SignUp without ever writing to sp.selectedResult.
    isPerformingAutoSignUp = wantQuickSnap
    local function TryClickSearchPanelSignUpBtn()
        if not sp.SignUpButton or type(sp.SignUpButton.Click) ~= "function" then return end
        local spCanClick = true
        if type(sp.SignUpButton.IsEnabled) == "function" then
            local okSE, isSE = pcall(sp.SignUpButton.IsEnabled, sp.SignUpButton)
            spCanClick = (okSE and not IsSecretValue(isSE) and isSE == true)
        end
        if spCanClick then
            pcall(sp.SignUpButton.Click, sp.SignUpButton)
        end
    end

    if spAlreadySelected and not IsDialogShownNow() then
        TryClickSearchPanelSignUpBtn()
    end
    local dialog = GetDialog()
    if not IsDialogShownNow() and dialog and type(_G.LFGListApplicationDialog_Show) == "function" then
        pcall(_G.LFGListApplicationDialog_Show, dialog, liveResultID)
    end
    if not IsDialogShownNow() and type(_G.LFGListSearchPanel_SignUp) == "function" then
        local signUpTarget = spAlreadySelected and sp or setmetatable({ selectedResult = liveResultID }, { __index = sp })
        pcall(_G.LFGListSearchPanel_SignUp, signUpTarget)
    end
    if spAlreadySelected and not IsDialogShownNow() then
        TryClickSearchPanelSignUpBtn()
    end
    isPerformingAutoSignUp = false

    dialog = GetDialog()
    -- Zero-Taint Quick Sign-Up (Retail 12.1.5 / 12.1.7): never invoke dialog.SignUpButton:Click()
    -- programmatically (C_LFGList.ApplyToGroup blocks addon-initiated submit clicks). Instead,
    -- pre-fill role/note safely and snap Blizzard's Sign Up button right under the user's cursor
    -- so the player's own untainted hardware click submits cleanly.
    if wantQuickSnap and dialog and not IsPlayerInCombat() and not IsAnySignUpModifierDown() and IsDialogShownNow() then
        if OnLFGListApplicationDialogUpdateRoles then
            OnLFGListApplicationDialogUpdateRoles(dialog)
        end
        if SnapDialogSignUpUnderCursor then
            SnapDialogSignUpUnderCursor(dialog)
            C_Timer.After(0, function()
                local curDlg = GetDialog()
                if curDlg and _dgDialogState[curDlg] and IsDialogShownNow() and not IsPlayerInCombat() and not IsAnySignUpModifierDown() then
                    SnapDialogSignUpUnderCursor(curDlg)
                end
            end)
        end
    elseif not wantQuickSnap and dialog and _dgDialogState[dialog] and not IsPlayerInCombat() then
        -- Guarantee standard centred position even when opening via fallback paths or when already shown
        pcall(dialog.ClearAllPoints, dialog)
        pcall(dialog.SetPoint, dialog, "CENTER", UIParent, "CENTER", 0, 100)
        _dgDialogState[dialog] = nil
    end
end

local ScheduleAsyncResultRefilter
local _dgEntryState = setmetatable({}, { __mode = "k" })
local _dgPanelState = setmetatable({}, { __mode = "k" })
local _dgWeak = {
    cancelBtn = setmetatable({}, { __mode = "k" }),
    owned = setmetatable({}, { __mode = "k" }),
    enumPoints = setmetatable({}, { __mode = "k" }),
    iconPoint = setmetatable({}, { __mode = "k" }),
    hookedOwner = setmetatable({}, { __mode = "k" }),
}

local function GetEntryState(entry)
    local st = _dgEntryState[entry]
    if not st then
        st = {}
        _dgEntryState[entry] = st
    end
    return st
end

local function GetPanelState(panel)
    local st = _dgPanelState[panel]
    if not st then
        st = {}
        _dgPanelState[panel] = st
    end
    return st
end

local function StyleEntryCancelButton(btn, entry)
    if not btn or not entry then return end
    if IsPlayerInCombat() then return end

    btn:SetSize(16, 16)
    btn:ClearAllPoints()
    btn:SetPoint("TOPRIGHT", entry, "TOPRIGHT", -6, -3)

    local function HideBlizzTex(tex)
        if not tex then return end
        if tex.SetAlpha then tex:SetAlpha(0) end
        if tex.Hide then tex:Hide() end
    end
    if btn.GetNormalTexture then HideBlizzTex(btn:GetNormalTexture()) end
    if btn.GetPushedTexture then HideBlizzTex(btn:GetPushedTexture()) end
    if btn.GetHighlightTexture then HideBlizzTex(btn:GetHighlightTexture()) end
    if btn.GetDisabledTexture then HideBlizzTex(btn:GetDisabledTexture()) end
    HideBlizzTex(btn.NormalTexture)
    HideBlizzTex(btn.PushedTexture)
    HideBlizzTex(btn.HighlightTexture)
    HideBlizzTex(btn.DisabledTexture)
    HideBlizzTex(btn.Icon)
    if btn.GetRegions then
        for _, reg in ipairs({ btn:GetRegions() }) do
            if reg and not _dgWeak.owned[reg] then
                HideBlizzTex(reg)
            end
        end
    end

    local cState = _dgWeak.cancelBtn[btn]
    if cState and cState.reskinned then return end
    cState = { reskinned = true }
    _dgWeak.cancelBtn[btn] = cState

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    _dgWeak.owned[bg] = true
    bg:SetAllPoints(btn)
    bg:SetColorTexture(0.043, 0.051, 0.071, 0.92) -- #0B0D12 Dark Obsidian
    cState.bg = bg

    local borders = {}
    local edgeSpecs = {
        { "TOPLEFT", "TOPRIGHT", 1, true },
        { "BOTTOMLEFT", "BOTTOMRIGHT", 1, true },
        { "TOPLEFT", "BOTTOMLEFT", 1, false },
        { "TOPRIGHT", "BOTTOMRIGHT", 1, false },
    }
    for _, spec in ipairs(edgeSpecs) do
        local edge = btn:CreateTexture(nil, "BORDER")
        _dgWeak.owned[edge] = true
        edge:SetPoint(spec[1], btn, spec[1], 0, 0)
        edge:SetPoint(spec[2], btn, spec[2], 0, 0)
        if spec[4] then
            edge:SetHeight(spec[3])
        else
            edge:SetWidth(spec[3])
        end
        edge:SetColorTexture(0.973, 0.443, 0.443, 0.85) -- #F87171 Crimson
        borders[#borders + 1] = edge
    end
    cState.borders = borders

    local label = btn:CreateFontString(nil, "OVERLAY")
    _dgWeak.owned[label] = true
    SetSafeFont(label, 11, "OUTLINE")
    label:SetPoint("CENTER", btn, "CENTER", 0, 1)
    label:SetJustifyH("CENTER")
    label:SetText("|cFFF87171x|r")
    cState.label = label

    if btn.HookScript then
        btn:HookScript("OnEnter", function(selfBtn)
            if IsPlayerInCombat() then return end
            local st = _dgWeak.cancelBtn[selfBtn]
            if not st then return end
            if st.bg then
                st.bg:SetColorTexture(0.140, 0.055, 0.065, 0.96)
            end
            if st.borders then
                for _, edge in ipairs(st.borders) do
                    edge:SetColorTexture(0.973, 0.443, 0.443, 1.0)
                end
            end
            if st.label then
                st.label:SetText("|cFFFFFFFFx|r")
            end
        end)
        btn:HookScript("OnLeave", function(selfBtn)
            if IsPlayerInCombat() then return end
            local st = _dgWeak.cancelBtn[selfBtn]
            if not st then return end
            if st.bg then
                st.bg:SetColorTexture(0.043, 0.051, 0.071, 0.92)
            end
            if st.borders then
                for _, edge in ipairs(st.borders) do
                    edge:SetColorTexture(0.973, 0.443, 0.443, 0.85)
                end
            end
            if st.label then
                st.label:SetText("|cFFF87171x|r")
            end
        end)
    end
end

local function ReadAndSuppressEntryStatus(entry, resultID, isSimPending, isSimCanceled)
    if IsPlayerInCombat() then return nil, nil end
    local pendingTimer = nil
    local terminalStatus = nil

    local function CollectAndSuppress(lbl, isPending)
        if not lbl then return end
        local shown = lbl.IsShown and lbl:IsShown() or false
        if shown and lbl.GetText then
            local okTxt, rawTxt = pcall(lbl.GetText, lbl)
            local txt = okTxt and SafeReadableString(rawTxt) or nil
            if txt and txt ~= "" then
                if isPending then
                    local tMatch = txt:match("(%d+:%d%d)")
                    pendingTimer = tMatch or "Pending"
                else
                    local lower = txt:lower()
                    if lower:find("declin") then
                        terminalStatus = "Declined"
                        if resultID then
                            declinedResultIDs[resultID] = true
                        end
                    elseif lower:find("cancel") then
                        terminalStatus = "Cancelled"
                    elseif lower:find("expir") then
                        terminalStatus = "Expired"
                    elseif lower:find("time") then
                        terminalStatus = "Timed Out"
                    end
                end
            end
        end
        if lbl.SetAlpha then lbl:SetAlpha(0) end
        if lbl.Hide then lbl:Hide() end
    end

    local dd = entry.DataDisplay
    local enum = dd and dd.Enumerate
    CollectAndSuppress(entry.PendingLabel, true)
    CollectAndSuppress(dd and dd.PendingLabel, true)
    CollectAndSuppress(enum and enum.PendingLabel, true)
    CollectAndSuppress(entry.ResultLabel, false)
    CollectAndSuppress(dd and dd.ResultLabel, false)
    CollectAndSuppress(enum and enum.ResultLabel, false)

    if resultID and C_LFGList and type(C_LFGList.GetApplicationInfo) == "function" then
        local okApp, _, appStatus, _, appDuration = pcall(C_LFGList.GetApplicationInfo, resultID)
        if okApp and not IsSecretValue(appStatus) then
            if appStatus == "declined" or appStatus == "invitedeclined" then
                declinedResultIDs[resultID] = true
                terminalStatus = terminalStatus or "Declined"
            elseif appStatus == "cancelled" or appStatus == "canceled" then
                terminalStatus = terminalStatus or "Cancelled"
            elseif appStatus == "timedout" then
                terminalStatus = terminalStatus or "Timed Out"
            elseif (appStatus == "applied" or appStatus == "invited") and not terminalStatus and not pendingTimer then
                if type(appDuration) == "number" and not IsSecretValue(appDuration) and appDuration > 0 then
                    pendingTimer = string.format("%d:%02d", math.floor(appDuration / 60), math.floor(appDuration % 60))
                else
                    pendingTimer = "Pending"
                end
            end
        end
    end

    if resultID and declinedResultIDs[resultID] == true then
        terminalStatus = terminalStatus or "Declined"
    end

    if isSimPending then
        pendingTimer = "4:59"
        terminalStatus = nil
    elseif isSimCanceled then
        terminalStatus = "Cancelled"
        pendingTimer = nil
    end

    if terminalStatus then
        pendingTimer = nil
    end

    return pendingTimer, terminalStatus
end

local function RestoreEnumerateIcons(entry, enumSlots)
    local enumFrame = entry and entry.DataDisplay and entry.DataDisplay.Enumerate
    if enumFrame then
        for i = 1, 5 do
            local ic = enumFrame["Icon" .. i]
            if ic then
                if ic.IsObjectType and ic:IsObjectType("Texture") and ic.SetAlpha then
                    ic:SetAlpha(1)
                elseif ic.GetRegions then
                    for _, reg in ipairs({ ic:GetRegions() }) do
                        if reg and reg.IsObjectType and reg:IsObjectType("Texture") and reg.SetAlpha then
                            reg:SetAlpha(1)
                        end
                    end
                end
            end
        end
        if type(enumFrame.Icons) == "table" then
            for _, ic in ipairs(enumFrame.Icons) do
                if ic then
                    if ic.IsObjectType and ic:IsObjectType("Texture") and ic.SetAlpha then
                        ic:SetAlpha(1)
                    elseif ic.GetRegions then
                        for _, reg in ipairs({ ic:GetRegions() }) do
                            if reg and reg.IsObjectType and reg:IsObjectType("Texture") and reg.SetAlpha then
                                reg:SetAlpha(1)
                            end
                        end
                    end
                end
            end
        end
    end
    if enumSlots then
        for idx = 1, 5 do
            if enumSlots[idx] then
                enumSlots[idx]:Hide()
            end
        end
    end
end

local function OnLFGListSearchEntryUpdate(entry)
    if not entry or IsPlayerInCombat() then return end
    local db = EnsureDB()
    local eState = GetEntryState(entry)
    if IsYieldingSharedHooks() then
        if eState.dimmedByDG and not IsPlayerInCombat() and entry.SetAlpha then
            eState.dimmedByDG = nil
            entry:SetAlpha(1.0)
        end
        if eState.overlay then
            RestoreEnumerateIcons(entry, eState.overlay.enumRoleSlots)
            eState.overlay:Hide()
        else
            RestoreEnumerateIcons(entry, nil)
        end
        return
    end

    -- Hover guard is attached globally via hooksecurefunc(LFGListSearchEntry_OnEnter / Mixin.OnEnter);
    -- only attach OnDoubleClick on demand out of combat when doubleClickSignUp is enabled.
    if db.doubleClickSignUp and not eState.doubleClickHooked and entry.HookScript and not IsPlayerInCombat() then
        eState.doubleClickHooked = true
        entry:HookScript("OnDoubleClick", function(selfEntry, button)
            if IsPlayerInCombat() then return end
            if button ~= nil and (IsSecretValue(button) or button ~= "LeftButton") then return end
            if not EnsureDB().doubleClickSignUp then return end
            PerformLFGSignUp(selfEntry, true, nil)
        end)
    end

    if not eState.overlay then
        local ov = CreateFrame("Frame", nil, entry)
        ov:SetAllPoints(entry)
        ov:EnableMouse(false)
        if ov.SetIgnoreParentAlpha then
            ov:SetIgnoreParentAlpha(true)
        end

        -- Single sleek borderless micro-pill at TOPRIGHT (e.g. "OCE / 3458")
        local topPill = CreateFrame("Frame", nil, ov)
        topPill:SetHeight(14)
        topPill:SetPoint("TOPRIGHT", entry, "TOPRIGHT", -6, -3)
        topPill:EnableMouse(false)

        topPill.bg = topPill:CreateTexture(nil, "BACKGROUND")
        topPill.bg:SetAllPoints(topPill)
        topPill.bg:SetColorTexture(0.043, 0.051, 0.071, 0.65) -- #0B0D12 at 65% alpha

        topPill.text = topPill:CreateFontString(nil, "OVERLAY")
        SetSafeFont(topPill.text, 10, "OUTLINE")
        topPill.text:SetPoint("CENTER", topPill, "CENTER", 0, 0)
        topPill.text:SetJustifyH("CENTER")

        ov.topPill = topPill
        ov.topTag = topPill.text

        -- 5-Player Open Role-Slot Overlays (centered over Blizzard's empty Enumerate grey dots)
        ov.enumRoleSlots = {}
        for idx = 1, 5 do
            local slotOv = CreateFrame("Frame", nil, ov)
            slotOv:SetSize(18, 18)
            slotOv:EnableMouse(false)

            slotOv.tex = slotOv:CreateTexture(nil, "ARTWORK")
            slotOv.tex:SetAllPoints(slotOv)
            slotOv.tex:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
            DisableTexPixelSnap(slotOv.tex)
            slotOv:Hide()

            ov.enumRoleSlots[idx] = slotOv
        end

        eState.overlay = ov
    end

    local ov = eState.overlay
    local sp = _G.LFGListFrame and _G.LFGListFrame.SearchPanel
    local sbAlpha = 1
    if sp and sp.ScrollBox and type(sp.ScrollBox.GetAlpha) == "function" then
        local okA, rawA = pcall(sp.ScrollBox.GetAlpha, sp.ScrollBox)
        if okA and not IsSecretValue(rawA) and type(rawA) == "number" then sbAlpha = rawA end
    end
    local pFrame = entry.GetParent and entry:GetParent()
    local pAlpha = 1
    if pFrame and type(pFrame.GetAlpha) == "function" then
        local okPA, rawPA = pcall(pFrame.GetAlpha, pFrame)
        if okPA and not IsSecretValue(rawPA) and type(rawPA) == "number" then pAlpha = rawPA end
    end
    if ov.SetIgnoreParentAlpha then
        if sbAlpha <= 0.01 or pAlpha <= 0.01 then
            ov:SetIgnoreParentAlpha(false)
        else
            ov:SetIgnoreParentAlpha(true)
        end
    end

    local resultID = (not IsSecretValue(entry.resultID) and type(entry.resultID) == "number" and entry.resultID) or ResolveLiveResultID(entry)
    local meta = InspectSearchResult(resultID)
    if not meta then
        if eState.dimmedByDG and not (InCombatLockdown and InCombatLockdown()) and entry.SetAlpha then
            eState.dimmedByDG = nil
            entry:SetAlpha(1.0)
        end
        RestoreEnumerateIcons(entry, ov.enumRoleSlots)
        ov:Hide()
        if _G.GameTooltip and (not _G.GameTooltip.IsForbidden or not _G.GameTooltip:IsForbidden()) and _G.GameTooltip.IsOwned and _G.GameTooltip:IsOwned(entry) then
            _G.GameTooltip:Hide()
        end
        if resultID and ScheduleAsyncResultRefilter then
            ScheduleAsyncResultRefilter()
        end
        return
    end

    local myRole = GetPlayerActiveRoleAndLust()
    local isFilteredOut = (db.lfgFilterEnabled == true) and (not DoesMetaPassAllFilters(meta, db, myRole))

    local isSimPending = (DynamicGroup._testApplyActive == true and DynamicGroup._testApplyMode == "PENDING" and resultID ~= nil and DynamicGroup._testApplyResultID == resultID)
    local isSimCanceled = (DynamicGroup._testApplyActive == true and DynamicGroup._testApplyMode == "CANCELED" and resultID ~= nil and DynamicGroup._testApplyResultID == resultID)
    local isSimPreview = isSimPending or isSimCanceled

    local pendingTimer, terminalStatus = ReadAndSuppressEntryStatus(entry, resultID, isSimPending, isSimCanceled)
    local isTerminalDim = (terminalStatus ~= nil)

    if not (InCombatLockdown and InCombatLockdown()) and entry.SetAlpha then
        if isTerminalDim then
            eState.dimmedByDG = true
            entry:SetAlpha(0.35)
        elseif isFilteredOut then
            eState.dimmedByDG = true
            entry:SetAlpha(0.28)
        elseif eState.dimmedByDG then
            eState.dimmedByDG = nil
            if not meta.isDelisted then
                entry:SetAlpha(1.0)
            end
        end
    end

    if not db.lfgFilterEnabled or db.showEntryOverlay == false or db.overlayMode == "OFF" or sbAlpha <= 0.01 or pAlpha <= 0.01 then
        RestoreEnumerateIcons(entry, ov.enumRoleSlots)
        ov:Hide()
        return
    end

    -- Keep region, score & status tags legible (>= 78% alpha even on dimmed/delisted or filtered rows)
    local parentAlpha = 1.0
    if type(entry.GetAlpha) == "function" then
        local okEA, rawEA = pcall(entry.GetAlpha, entry)
        if okEA and not IsSecretValue(rawEA) and type(rawEA) == "number" then parentAlpha = rawEA end
    end
    ov:SetAlpha((meta.isDelisted or isTerminalDim or isFilteredOut or parentAlpha < 0.75) and 0.78 or 0.96)

    if not (InCombatLockdown and InCombatLockdown()) and entry.CancelButton then
        if isSimPending then
            if eState.wasCancelShown == nil then
                eState.wasCancelShown = entry.CancelButton:IsShown() and true or false
            end
            entry.CancelButton:Show()
        elseif eState.wasCancelShown ~= nil then
            if not eState.wasCancelShown then
                entry.CancelButton:Hide()
            end
            eState.wasCancelShown = nil
        end
    end

    local cancelShown = (entry.CancelButton and entry.CancelButton.IsShown and entry.CancelButton:IsShown()) or isSimPending
    if cancelShown and entry.CancelButton and not (InCombatLockdown and InCombatLockdown()) then
        StyleEntryCancelButton(entry.CancelButton, entry)
    end

    local showRegion = (meta.regionKey and meta.regionKey ~= "PENDING")
    local hasScore = (meta.leaderScore and meta.leaderScore > 0) or (meta.isMythicPlusActivity == true)
    local topPill = ov.topPill
    if showRegion or hasScore or pendingTimer or terminalStatus or meta.hasLeaver or isFilteredOut then
        local parts = {}
        if showRegion then
            local regMeta = REGION_META[meta.regionKey] or REGION_META.UNKNOWN
            local rc = GetRegionColor(meta.regionKey)
            local cleanReg = (regMeta.badge or "UNK"):gsub("%[", ""):gsub("%]", "")
            parts[#parts + 1] = "|c" .. rc.hex .. cleanReg .. "|r"
        end
        if hasScore then
            local scoreVal = tonumber(meta.leaderScore) or 0
            local sHex = (scoreVal > 0) and GetScoreColorHex(scoreVal) or "FF64748B"
            parts[#parts + 1] = "|c" .. sHex .. tostring(scoreVal) .. "|r"
        end
        if meta.hasLeaver then
            parts[#parts + 1] = "|cFFF87171Deserter|r"
        end
        if terminalStatus then
            parts[#parts + 1] = "|cFFF87171" .. terminalStatus .. "|r"
        elseif pendingTimer then
            parts[#parts + 1] = "|cFFFBBF24" .. pendingTimer .. "|r"
        elseif isFilteredOut then
            parts[#parts + 1] = "|cFF94A3B8Filtered|r"
        end
        SetSafeFont(topPill.text, 10, "OUTLINE")
        topPill.text:SetText(table.concat(parts, " |cFF64748B/|r "))
        local pillW = math.ceil((topPill.text:GetStringWidth() or 24) + 10)
        topPill:SetSize(math.max(26, pillW), 14)
        topPill:ClearAllPoints()
        if cancelShown and entry.CancelButton then
            topPill:SetPoint("RIGHT", entry.CancelButton, "LEFT", -4, 0)
        else
            topPill:SetPoint("TOPRIGHT", entry, "TOPRIGHT", -6, -3)
        end
        topPill:Show()
    else
        topPill.text:SetText("")
        topPill:Hide()
    end

    -- Overlay Desaturated Tank / Healer / DPS Icons Directly on Empty Grey Dots in Enumerate
    local enumSlots = ov.enumRoleSlots
    if enumSlots then
        local enumFrame = entry.DataDisplay and entry.DataDisplay.Enumerate
        if isSimPreview and not (InCombatLockdown and InCombatLockdown()) then
            if entry.DataDisplay and entry.DataDisplay.Show then entry.DataDisplay:Show() end
            if enumFrame and enumFrame.Show then enumFrame:Show() end
        end
        if meta.maxMembers == 5 and enumFrame and enumFrame.IsShown and enumFrame:IsShown() then
            local slotAnchors = {}
            for i = 1, 5 do
                local ic = enumFrame["Icon" .. i]
                if ic then
                    slotAnchors[#slotAnchors + 1] = ic
                end
            end
            if #slotAnchors < 5 and type(enumFrame.Icons) == "table" then
                slotAnchors = {}
                for _, ic in ipairs(enumFrame.Icons) do
                    slotAnchors[#slotAnchors + 1] = ic
                end
            end
            if #slotAnchors < 5 and enumFrame.GetChildren then
                local filteredChildren = {}
                for _, ch in ipairs({ enumFrame:GetChildren() }) do
                    if ch and ch ~= enumFrame.LeaverIcon and ch ~= enumFrame.DeserterIcon then
                        filteredChildren[#filteredChildren + 1] = ch
                    end
                end
                if #filteredChildren > 0 then
                    slotAnchors = filteredChildren
                end
            end
            local iconGap = 3

            -- Preserve Blizzard's dual-anchor Enumerate layout (never call ClearAllPoints on enumFrame)
            local enumOrigPoints = _dgWeak.enumPoints[enumFrame]
            if not enumOrigPoints and type(enumFrame.GetNumPoints) == "function" and type(enumFrame.GetPoint) == "function" then
                local okNP, numPts = pcall(enumFrame.GetNumPoints, enumFrame)
                if okNP and not IsSecretValue(numPts) and type(numPts) == "number" and numPts > 0 then
                    enumOrigPoints = {}
                    for pIdx = 1, numPts do
                        local okEP, pt, relTo, relPt, x, y = pcall(enumFrame.GetPoint, enumFrame, pIdx)
                        if okEP and not IsSecretValue(pt) and type(pt) == "string"
                            and not IsSecretValue(relTo) and not IsSecretValue(relPt)
                            and not IsSecretValue(x) and not IsSecretValue(y) then
                            enumOrigPoints[#enumOrigPoints + 1] = { pt, relTo, relPt, tonumber(x) or 0, tonumber(y) or 0 }
                        end
                    end
                    _dgWeak.enumPoints[enumFrame] = enumOrigPoints
                end
            end
            if not IsPlayerInCombat() and enumOrigPoints and enumFrame.SetPoint then
                for _, p in ipairs(enumOrigPoints) do
                    enumFrame:SetPoint(p[1], p[2], p[3], p[4], p[5] - 4)
                end
            end

            -- Idempotent horizontal gap between sibling Enumerate icons in Blizzard's native chain
            for _, ic in ipairs(slotAnchors) do
                if ic and not _dgWeak.iconPoint[ic] and ic.GetPoint then
                    local okPt, pt, relTo, relPt, x, y = pcall(ic.GetPoint, ic, 1)
                    if okPt and type(pt) == "string" and not IsSecretValue(pt)
                        and not IsSecretValue(relTo) and not IsSecretValue(relPt)
                        and not IsSecretValue(x) and not IsSecretValue(y) then
                        _dgWeak.iconPoint[ic] = { pt, relTo, relPt, tonumber(x) or 0, tonumber(y) or 0 }
                    end
                end
                local op = ic and _dgWeak.iconPoint[ic]
                if not IsPlayerInCombat() and op and ic.SetPoint then
                    if op[2] and op[2] ~= enumFrame then
                        local nx = (op[1]:find("LEFT") and (op[4] + iconGap) or (op[4] - iconGap))
                        ic:SetPoint(op[1], op[2], op[3], nx, op[5])
                    end
                end
            end

            table.sort(slotAnchors, function(a, b)
                local la, lb = 0, 0
                if a and type(a.GetLeft) == "function" then
                    local okA, va = pcall(a.GetLeft, a)
                    if okA and not IsSecretValue(va) and type(va) == "number" then la = va end
                end
                if b and type(b.GetLeft) == "function" then
                    local okB, vb = pcall(b.GetLeft, b)
                    if okB and not IsSecretValue(vb) and type(vb) == "number" then lb = vb end
                end
                return la < lb
            end)

            local openRoles = {}
            local openTanks = math.max(0, 1 - (meta.tanks or 0))
            local openHealers = math.max(0, 1 - (meta.healers or 0))
            local openDPS = math.max(0, 3 - (meta.dps or 0))
            for _ = 1, openTanks do openRoles[#openRoles + 1] = "TANK" end
            for _ = 1, openHealers do openRoles[#openRoles + 1] = "HEALER" end
            for _ = 1, openDPS do openRoles[#openRoles + 1] = "DAMAGER" end

            local filledCount = math.max(0, math.min(5, meta.numMembers or ((meta.tanks or 0) + (meta.healers or 0) + (meta.dps or 0))))
            local enumLevel = 1
            if type(enumFrame.GetFrameLevel) == "function" then
                local okEL, rawEL = pcall(enumFrame.GetFrameLevel, enumFrame)
                if okEL and not IsSecretValue(rawEL) and type(rawEL) == "number" then enumLevel = rawEL end
            elseif type(ov.GetFrameLevel) == "function" then
                local okOL, rawOL = pcall(ov.GetFrameLevel, ov)
                if okOL and not IsSecretValue(rawOL) and type(rawOL) == "number" then enumLevel = rawOL end
            end

            local function SetAnchorGreyDotVisible(anchorObj, showDot)
                if not anchorObj then return end
                local alphaVal = showDot and 1 or 0
                if anchorObj.IsObjectType and anchorObj:IsObjectType("Texture") then
                    if anchorObj.SetAlpha then
                        anchorObj:SetAlpha(alphaVal)
                    end
                elseif anchorObj.GetRegions then
                    local regions = { anchorObj:GetRegions() }
                    for _, reg in ipairs(regions) do
                        if reg and reg.IsObjectType and reg:IsObjectType("Texture") and reg.SetAlpha then
                            reg:SetAlpha(alphaVal)
                        end
                    end
                end
            end

            local function SafeRegionDim(obj, methodName)
                if not obj or type(obj[methodName]) ~= "function" then return nil end
                local okD, val = pcall(obj[methodName], obj)
                if okD and not IsSecretValue(val) and type(val) == "number" then return val end
                return nil
            end
            local sibW, sibH = nil, nil
            if slotAnchors[1] then
                sibW = SafeRegionDim(slotAnchors[1], "GetWidth")
                sibH = SafeRegionDim(slotAnchors[1], "GetHeight")
            end

            for idx = 1, 5 do
                local slotOv = enumSlots[idx]
                local anchor = slotAnchors[idx]
                if slotOv then
                    if idx > filledCount and anchor and (not anchor.IsShown or anchor:IsShown()) then
                        local roleKey = openRoles[idx - filledCount]
                        if roleKey then
                            SetAnchorGreyDotVisible(anchor, false)
                            local aw = SafeRegionDim(anchor, "GetWidth") or sibW or 16
                            local ah = SafeRegionDim(anchor, "GetHeight") or sibH or 16
                            if aw <= 0 then aw = (sibW and sibW > 0) and sibW or 16 end
                            if ah <= 0 then ah = (sibH and sibH > 0) and sibH or 16 end
                            slotOv:SetSize(aw, ah)
                            slotOv:ClearAllPoints()
                            slotOv:SetPoint("CENTER", anchor, "CENTER", 0, 0)
                            if slotOv.SetFrameLevel then
                                slotOv:SetFrameLevel(enumLevel + 2)
                            end
                            if slotOv.tex.SetDesaturated then
                                slotOv.tex:SetDesaturated(true)
                            end
                            if roleKey == "TANK" then
                                slotOv.tex:SetTexCoord(0 / 64, 19 / 64, 22 / 64, 41 / 64)
                            elseif roleKey == "HEALER" then
                                slotOv.tex:SetTexCoord(20 / 64, 39 / 64, 1 / 64, 20 / 64)
                            else
                                slotOv.tex:SetTexCoord(20 / 64, 39 / 64, 22 / 64, 41 / 64)
                            end
                            slotOv.tex:SetVertexColor(0.56, 0.60, 0.66, 0.72)
                            slotOv:Show()
                        else
                            SetAnchorGreyDotVisible(anchor, true)
                            slotOv:Hide()
                        end
                    else
                        SetAnchorGreyDotVisible(anchor, true)
                        slotOv:Hide()
                    end
                end
            end
        else
            RestoreEnumerateIcons(entry, enumSlots)
        end
    end

    ov:Show()
end

function DynamicGroup:DoesResultPassFilters(resultID)
    if not IsValidSearchResultID(resultID) then
        return false
    end
    if IsYieldingSharedHooks() then
        return true
    end
    local db = EnsureDB()
    if not db.lfgFilterEnabled then return true end
    local meta = InspectSearchResult(resultID)
    if not meta then return false end
    local myRole = GetPlayerActiveRoleAndLust()
    return DoesMetaPassAllFilters(meta, db, myRole)
end

local function SuppressEUIGroupFinderIfNeeded()
    if IsPlayerInCombat() then return end
    -- Do not silently mutate external addon SavedVariables (_G.EllesmereUIDB); conflicts are handled via Suite Conflict Detection.
    local sp = _G.LFGListFrame and _G.LFGListFrame.SearchPanel
    if sp then
        local function RestoreIfHidden(obj)
            if not obj or type(obj.SetAlpha) ~= "function" or type(obj.GetAlpha) ~= "function" then return end
            local okA, rawA = pcall(obj.GetAlpha, obj)
            if okA and not IsSecretValue(rawA) and type(rawA) == "number" and rawA < 0.05 then
                pcall(obj.SetAlpha, obj, 1)
            end
        end
        RestoreIfHidden(sp.ScrollBox)
        RestoreIfHidden(sp.ScrollBar)
        RestoreIfHidden(sp.SignUpButton)
    end
end
DynamicGroup.SuppressEUIGroupFinderIfNeeded = SuppressEUIGroupFinderIfNeeded

local pendingResultUpdateTimer = nil

local function SyncScrollBoxToFilteredResults(panel)
    if not panel then return end
    if InCombatLockdown and InCombatLockdown() then return end

    -- Never mutate panel.results, panel.totalResults, or panel.selectedResult on Blizzard's
    -- SearchPanel; doing so taints LFGListSearchEntry_Update on Midnight secret strings.
    if panel.ScrollBox and type(panel.ScrollBox.ForEachFrame) == "function" then
        pcall(panel.ScrollBox.ForEachFrame, panel.ScrollBox, OnLFGListSearchEntryUpdate)
    end
end

local function RemoveFilteredResultsInPlace(panel)
    if not panel or IsSecretValue(panel.results) or type(panel.results) ~= "table" then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local db = EnsureDB()
    if not db.lfgFilterEnabled or IsYieldingSharedHooks() then return end

    -- Only defer while the left mouse button is actively held down
    if IsMouseButtonDown and IsMouseButtonDown("LeftButton") then
        return
    end

    local pState = GetPanelState(panel)
    local passesMap = {}
    local newResults = {}
    for _, resultID in ipairs(panel.results) do
        if not IsSecretValue(resultID) and DynamicGroup:DoesResultPassFilters(resultID) then
            passesMap[resultID] = true
            newResults[#newResults + 1] = resultID
        end
    end

    pState.passesMap = passesMap
    pState.orderedResults = newResults
    SyncScrollBoxToFilteredResults(panel)
    if DynamicGroup.UpdateLFGMiniBar then
        DynamicGroup:UpdateLFGMiniBar()
    end
end

ScheduleAsyncResultRefilter = function()
    if pendingResultUpdateTimer then return end
    local db = EnsureDB()
    if not db.lfgFilterEnabled or IsYieldingSharedHooks() then return end
    pendingResultUpdateTimer = C_Timer.NewTimer(0.03, function()
        pendingResultUpdateTimer = nil
        if InCombatLockdown and InCombatLockdown() then return end
        local sp = _G.LFGListFrame and _G.LFGListFrame.SearchPanel
        if sp and sp:IsShown() then
            if IsMouseButtonDown and IsMouseButtonDown("LeftButton") then
                ScheduleAsyncResultRefilter()
                return
            end
            RemoveFilteredResultsInPlace(sp)
        end
    end)
end

local function FilterAndSortSearchPanelResults(panel, allowSort)
    if not panel then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local pState = GetPanelState(panel)

    -- Always fetch authoritative unfiltered results directly from Blizzard's C++ API when available
    local sourceList = nil
    if C_LFGList and type(C_LFGList.GetSearchResults) == "function" then
        local ok, _, apiResults = pcall(C_LFGList.GetSearchResults)
        if ok and type(apiResults) == "table" and not IsSecretValue(apiResults) then
            sourceList = apiResults
            pState.rawResults = apiResults
        end
    end
    if not sourceList then
        sourceList = pState.rawResults or panel.results
    end
    if type(sourceList) ~= "table" then return end

    local db = EnsureDB()
    if not db.lfgFilterEnabled or IsYieldingSharedHooks() then
        if DynamicGroup.UpdateLFGMiniBar then DynamicGroup:UpdateLFGMiniBar() end
        return
    end

    local myRole, playerHasLust = GetPlayerActiveRoleAndLust()
    local sortMode = db.sortMode or "SMART_HIDE_FULL"

    local passesMap = {}
    local metaCache = {}

    for _, resultID in ipairs(sourceList) do
        local meta = InspectSearchResult(resultID)
        if meta then
            metaCache[resultID] = meta
            if DoesMetaPassAllFilters(meta, db, myRole) then
                passesMap[resultID] = true
            end
        end
    end

    local filtered = {}
    if allowSort == false and type(pState.orderedResults) == "table" and #pState.orderedResults > 0 then
        -- Preserve existing row order on live background updates so rows never jump under the cursor
        local seen = {}
        for _, resultID in ipairs(pState.orderedResults) do
            if passesMap[resultID] and not seen[resultID] then
                seen[resultID] = true
                filtered[#filtered + 1] = resultID
            end
        end
        for _, resultID in ipairs(sourceList) do
            if passesMap[resultID] and not seen[resultID] then
                seen[resultID] = true
                filtered[#filtered + 1] = resultID
            end
        end
    else
        for _, resultID in ipairs(sourceList) do
            if passesMap[resultID] then
                filtered[#filtered + 1] = resultID
            end
        end

        if sortMode ~= "BLIZZARD" and #filtered > 1 then
            table.sort(filtered, function(a, b)
                local ma = metaCache[a]
                local mb = metaCache[b]
                if not ma or not mb then return (tonumber(a) or 0) < (tonumber(b) or 0) end

                if ma.isDelisted ~= mb.isDelisted then
                    return not ma.isDelisted
                end

                if sortMode == "SCORE_DESC" then
                    if ma.leaderScore ~= mb.leaderScore then
                        return ma.leaderScore > mb.leaderScore
                    end
                elseif sortMode == "OPEN_SLOTS" then
                    if ma.openSlots ~= mb.openSlots then
                        return ma.openSlots > mb.openSlots
                    end
                    if ma.leaderScore ~= mb.leaderScore then
                        return ma.leaderScore > mb.leaderScore
                    end
                else
                    local aNeedsRole = GroupNeedsRole(ma, myRole)
                    local bNeedsRole = GroupNeedsRole(mb, myRole)
                    if aNeedsRole ~= bNeedsRole then
                        return aNeedsRole
                    end

                    if playerHasLust then
                        local aNeedsLust = not ma.hasLust
                        local bNeedsLust = not mb.hasLust
                        if aNeedsLust ~= bNeedsLust then
                            return aNeedsLust
                        end
                    else
                        if ma.hasLust ~= mb.hasLust then
                            return ma.hasLust
                        end
                    end

                    if ma.leaderScore ~= mb.leaderScore then
                        return ma.leaderScore > mb.leaderScore
                    end
                end

                return (tonumber(a) or 0) < (tonumber(b) or 0)
            end)
        end

        if #filtered > 0 then
            pState.needsInitialSort = false
        end
    end

    local orderedCopy = {}
    for i = 1, #filtered do
        orderedCopy[i] = filtered[i]
    end
    pState.passesMap = passesMap
    pState.orderedResults = orderedCopy

    -- Never overwrite panel.results, panel.totalResults, or panel.selectedResult on Blizzard's
    -- SearchPanel; filtering state lives in private weak-table pState and renders via overlays.
    if DynamicGroup.UpdateLFGMiniBar then
        DynamicGroup:UpdateLFGMiniBar()
    end
end

local function OnLFGListSearchPanelUpdateResultList(panel)
    if not panel or IsPlayerInCombat() or IsSecretValue(panel.results) or type(panel.results) ~= "table" then return end

    SuppressEUIGroupFinderIfNeeded()
    local pState = GetPanelState(panel)
    pState.inUpdateResultList = true

    if C_LFGList and type(C_LFGList.GetSearchResults) == "function" then
        local ok, _, apiResults = pcall(C_LFGList.GetSearchResults)
        if ok and type(apiResults) == "table" and not IsSecretValue(apiResults) then
            pState.rawResults = apiResults
        end
    end
    if not pState.rawResults then
        local rawCopy = {}
        for i = 1, #panel.results do
            rawCopy[i] = panel.results[i]
        end
        pState.rawResults = rawCopy
    end

    local shouldSort = (pState.needsInitialSort ~= false)
        or (type(pState.orderedResults) ~= "table")
        or (#pState.orderedResults == 0)

    FilterAndSortSearchPanelResults(panel, shouldSort)
    pState.inUpdateResultList = false
end

local activeDropdownMenu = nil
local activeRegionPopover = nil
local activeFilterPopover = nil
local dropdownClickCatcher = nil

local function EnsureDropdownClickCatcher()
    if not dropdownClickCatcher then
        dropdownClickCatcher = CreateFrame("Button", "DynamicGroupDropdownCatcher", UIParent)
        dropdownClickCatcher:SetFrameStrata("FULLSCREEN_DIALOG")
        dropdownClickCatcher:SetFrameLevel(90)
        dropdownClickCatcher:SetAllPoints(UIParent)
        dropdownClickCatcher:EnableMouse(true)
        dropdownClickCatcher:Hide()
    end
    return dropdownClickCatcher
end

local function CloseActiveDropdown()
    if activeDropdownMenu then
        if activeDropdownMenu.anchorBtn and activeDropdownMenu.anchorBtn.SetChevronOpen then
            activeDropdownMenu.anchorBtn:SetChevronOpen(false)
        end
        activeDropdownMenu.anchorBtn = nil
        if activeDropdownMenu:IsShown() then
            activeDropdownMenu:Hide()
        end
    end
    if activeRegionPopover then
        if activeRegionPopover.anchorBtn and activeRegionPopover.anchorBtn.SetChevronOpen then
            activeRegionPopover.anchorBtn:SetChevronOpen(false)
        end
        activeRegionPopover.anchorBtn = nil
        if activeRegionPopover:IsShown() then
            activeRegionPopover:Hide()
        end
    end
    if activeFilterPopover then
        if activeFilterPopover.anchorBtn and activeFilterPopover.anchorBtn.SetChevronOpen then
            activeFilterPopover.anchorBtn:SetChevronOpen(false)
        end
        activeFilterPopover.anchorBtn = nil
        if activeFilterPopover:IsShown() then
            activeFilterPopover:Hide()
        end
    end
    if dropdownClickCatcher and dropdownClickCatcher:IsShown() then
        dropdownClickCatcher:Hide()
    end
end

local function RegisterGroupPopupCloser()
    if _G.DynamicSuite and _G.DynamicSuite.UI and type(_G.DynamicSuite.UI.RegisterPopupCloser) == "function" then
        pcall(_G.DynamicSuite.UI.RegisterPopupCloser, "DynamicGroup", CloseActiveDropdown)
    end
end
RegisterGroupPopupCloser()

local function EnsureUISpecialFrameRegistered(frameName)
    if type(UISpecialFrames) ~= "table" or not frameName then return end
    for i = 1, #UISpecialFrames do
        if UISpecialFrames[i] == frameName then
            return
        end
    end
    table.insert(UISpecialFrames, frameName)
end

local function HookOwnerButtonOnHide(anchorBtn)
    if not anchorBtn or not anchorBtn.HookScript or _dgWeak.hookedOwner[anchorBtn] then return end
    _dgWeak.hookedOwner[anchorBtn] = true
    anchorBtn:HookScript("OnHide", function(self)
        if (activeDropdownMenu and activeDropdownMenu.anchorBtn == self)
            or (activeRegionPopover and activeRegionPopover.anchorBtn == self)
            or (activeFilterPopover and activeFilterPopover.anchorBtn == self) then
            CloseActiveDropdown()
        end
    end)
end

local function HideCatcherIfNoPopoverShown()
    local anyShown = (activeDropdownMenu and activeDropdownMenu:IsShown())
        or (activeRegionPopover and activeRegionPopover:IsShown())
        or (activeFilterPopover and activeFilterPopover:IsShown())
    if not anyShown and dropdownClickCatcher and dropdownClickCatcher:IsShown() then
        dropdownClickCatcher:Hide()
    end
end

EnsureDropdownClickCatcher():SetScript("OnClick", function()
    CloseActiveDropdown()
end)

local function ShowObsidianDropdown(anchorBtn, options, currentValue, onSelect, alignMode)
    RegisterGroupPopupCloser()
    EnsureDropdownClickCatcher()
    HookOwnerButtonOnHide(anchorBtn)

    if not activeDropdownMenu then
        activeDropdownMenu = CreateFrame("Frame", "DynamicGroupDropdownMenu", UIParent, "BackdropTemplate")
        activeDropdownMenu:SetFrameStrata("TOOLTIP")
        activeDropdownMenu:SetFrameLevel(220)
        activeDropdownMenu:SetToplevel(true)
        activeDropdownMenu:SetClampedToScreen(true)
        activeDropdownMenu:EnableMouse(true)
        activeDropdownMenu:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        activeDropdownMenu.measureFs = activeDropdownMenu:CreateFontString(nil, "OVERLAY")
        SetSafeFont(activeDropdownMenu.measureFs, 11, "")
        activeDropdownMenu.measureFs:Hide()
        activeDropdownMenu.rows = {}
        activeDropdownMenu:SetScript("OnHide", function(self)
            if self.anchorBtn and self.anchorBtn.SetChevronOpen then
                self.anchorBtn:SetChevronOpen(false)
            end
            self.anchorBtn = nil
            HideCatcherIfNoPopoverShown()
        end)
        EnsureUISpecialFrameRegistered("DynamicGroupDropdownMenu")
    end

    if activeDropdownMenu:IsShown() and activeDropdownMenu.anchorBtn == anchorBtn then
        CloseActiveDropdown()
        return
    end

    CloseActiveDropdown()

    local ar, ag, ab = GetSuiteAccent()
    activeDropdownMenu:SetBackdropColor(0.043, 0.051, 0.071, 0.99)
    activeDropdownMenu:SetBackdropBorderColor(ar, ag, ab, 0.90)
    activeDropdownMenu.anchorBtn = anchorBtn
    if anchorBtn.SetChevronOpen then
        anchorBtn:SetChevronOpen(true)
    end

    SetSafeFont(activeDropdownMenu.measureFs, 11, "")
    local maxTextWidth = 0
    for _, opt in ipairs(options) do
        activeDropdownMenu.measureFs:SetText(opt.label or "")
        local w = activeDropdownMenu.measureFs:GetStringWidth() or 0
        if w > maxTextWidth then maxTextWidth = w end
    end

    local minMenuW = (alignMode == "TOPLEFT") and 190 or 240
    local width = math.max(anchorBtn:GetWidth() or minMenuW, math.ceil(maxTextWidth) + 54, minMenuW)
    local rowHeight = 26
    local pad = 5

    for _, r in ipairs(activeDropdownMenu.rows) do
        r:Hide()
    end

    for i, opt in ipairs(options) do
        local row = activeDropdownMenu.rows[i]
        if not row then
            row = CreateFrame("Button", nil, activeDropdownMenu)
            row:SetHeight(rowHeight)

            row.bg = row:CreateTexture(nil, "BACKGROUND")
            row.bg:SetAllPoints()
            row.bg:SetColorTexture(1, 1, 1, 0)

            row.check = row:CreateTexture(nil, "ARTWORK")
            row.check:SetSize(6, 6)
            row.check:SetPoint("LEFT", row, "LEFT", 12, 0)
            row.check:SetColorTexture(1, 1, 1, 1)
            DisableTexPixelSnap(row.check)

            row.text = row:CreateFontString(nil, "OVERLAY")
            SetSafeFont(row.text, 11, "")
            row.text:SetPoint("LEFT", row, "LEFT", 28, 0)
            row.text:SetPoint("RIGHT", row, "RIGHT", -10, 0)
            row.text:SetJustifyH("LEFT")
            row.text:SetWordWrap(false)

            row:SetScript("OnEnter", function(s)
                local r, g, b = GetSuiteAccent()
                s.bg:SetColorTexture(r, g, b, 0.16)
            end)
            row:SetScript("OnLeave", function(s)
                s.bg:SetColorTexture(1, 1, 1, 0)
            end)
            activeDropdownMenu.rows[i] = row
        end

        row:SetPoint("TOPLEFT", activeDropdownMenu, "TOPLEFT", pad, -pad - ((i - 1) * rowHeight))
        row:SetPoint("TOPRIGHT", activeDropdownMenu, "TOPRIGHT", -pad, -pad - ((i - 1) * rowHeight))
        SetSafeFont(row.text, 11, "")

        local isSelected = (opt.value == currentValue)
        if isSelected then
            row.check:SetVertexColor(ar, ag, ab, 1)
            row.check:Show()
            row.text:SetTextColor(ar, ag, ab, 1)
        else
            row.check:Hide()
            row.text:SetTextColor(0.90, 0.93, 0.97, 1)
        end
        row.text:SetText(opt.label or "")

        row:SetScript("OnClick", function()
            CloseActiveDropdown()
            if onSelect then onSelect(opt.value, opt.label) end
        end)
        row:Show()
    end

    activeDropdownMenu:SetSize(width, (#options * rowHeight) + (pad * 2))
    activeDropdownMenu:ClearAllPoints()
    if alignMode == "TOPLEFT" then
        activeDropdownMenu:SetPoint("TOPLEFT", anchorBtn, "BOTTOMLEFT", 0, -2)
    else
        activeDropdownMenu:SetPoint("TOPRIGHT", anchorBtn, "BOTTOMRIGHT", 0, -3)
    end
    dropdownClickCatcher:Show()
    activeDropdownMenu:Show()
end

local function ShowRegionPopover(anchorBtn)
    RegisterGroupPopupCloser()
    EnsureDropdownClickCatcher()
    HookOwnerButtonOnHide(anchorBtn)

    if not activeRegionPopover then
        local pop = CreateFrame("Frame", "DynamicGroupRegionPopover", UIParent, "BackdropTemplate")
        pop:SetFrameStrata("TOOLTIP")
        pop:SetFrameLevel(220)
        pop:SetToplevel(true)
        pop:SetClampedToScreen(true)
        pop:EnableMouse(true)
        pop:SetWidth(242)
        pop:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        pop:SetScript("OnHide", function(self)
            if self.anchorBtn and self.anchorBtn.SetChevronOpen then
                self.anchorBtn:SetChevronOpen(false)
            end
            self.anchorBtn = nil
            HideCatcherIfNoPopoverShown()
        end)
        EnsureUISpecialFrameRegistered("DynamicGroupRegionPopover")

        pop.headerLabel = pop:CreateFontString(nil, "OVERLAY")
        SetSafeFont(pop.headerLabel, 11, "")
        pop.headerLabel:SetPoint("TOPLEFT", pop, "TOPLEFT", 10, -9)
        pop.headerLabel:SetText("Datacentre Regions")
        pop.headerLabel:SetTextColor(0.96, 0.98, 1.00, 1)

        local function CreateQuickHeaderBtn(textLabel, rightOffset, onClickFn)
            local qBtn = CreateFrame("Button", nil, pop, "BackdropTemplate")
            qBtn:SetSize(44, 18)
            qBtn:SetPoint("TOPRIGHT", pop, "TOPRIGHT", rightOffset, -6)
            qBtn:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8x8",
                edgeFile = "Interface\\Buttons\\WHITE8x8",
                edgeSize = 1,
            })
            qBtn:SetBackdropColor(0.10, 0.12, 0.16, 0.95)
            qBtn:SetBackdropBorderColor(0.20, 0.24, 0.32, 0.95)
            qBtn.txt = qBtn:CreateFontString(nil, "OVERLAY")
            SetSafeFont(qBtn.txt, 10, "")
            qBtn.txt:SetPoint("CENTER", 0, 0)
            qBtn.txt:SetText(textLabel)
            qBtn.txt:SetTextColor(0.84, 0.89, 0.95, 1)
            qBtn:SetScript("OnEnter", function(s)
                local r, g, b = GetSuiteAccent()
                s:SetBackdropBorderColor(r, g, b, 1)
                s.txt:SetTextColor(1, 1, 1, 1)
            end)
            qBtn:SetScript("OnLeave", function(s)
                s:SetBackdropBorderColor(0.20, 0.24, 0.32, 0.95)
                s.txt:SetTextColor(0.84, 0.89, 0.95, 1)
            end)
            qBtn:SetScript("OnClick", onClickFn)
            return qBtn
        end

        pop.noneBtn = CreateQuickHeaderBtn("None", -8, function()
            local db = EnsureDB()
            for _, rk in ipairs(REGION_ORDER) do
                db.enabledRegions[rk] = false
            end
            pop:RefreshRows()
            DynamicGroup:RefreshLFGResults()
            DynamicGroup:RefreshConfigUI()
            if _G.DynamicSuite and type(_G.DynamicSuite.RefreshHeaderStatus) == "function" then
                pcall(_G.DynamicSuite.RefreshHeaderStatus)
            end
        end)

        pop.allBtn = CreateQuickHeaderBtn("All", -56, function()
            local db = EnsureDB()
            for _, rk in ipairs(REGION_ORDER) do
                db.enabledRegions[rk] = true
            end
            pop:RefreshRows()
            DynamicGroup:RefreshLFGResults()
            DynamicGroup:RefreshConfigUI()
            if _G.DynamicSuite and type(_G.DynamicSuite.RefreshHeaderStatus) == "function" then
                pcall(_G.DynamicSuite.RefreshHeaderStatus)
            end
        end)

        pop.divider = pop:CreateTexture(nil, "ARTWORK")
        pop.divider:SetHeight(1)
        pop.divider:SetPoint("TOPLEFT", pop, "TOPLEFT", 6, -28)
        pop.divider:SetPoint("TOPRIGHT", pop, "TOPRIGHT", -6, -28)
        pop.divider:SetColorTexture(0.16, 0.19, 0.25, 0.90)

        pop.rows = {}
        local rowH = 26
        for i, rKey in ipairs(REGION_ORDER) do
            local meta = REGION_META[rKey]
            local row = CreateFrame("Button", nil, pop)
            row:SetHeight(rowH)
            row:SetPoint("TOPLEFT", pop, "TOPLEFT", 5, -32 - ((i - 1) * rowH))
            row:SetPoint("TOPRIGHT", pop, "TOPRIGHT", -5, -32 - ((i - 1) * rowH))

            row.bg = row:CreateTexture(nil, "BACKGROUND")
            row.bg:SetAllPoints()
            row.bg:SetColorTexture(1, 1, 1, 0)

            row.check = row:CreateTexture(nil, "ARTWORK")
            row.check:SetSize(6, 6)
            row.check:SetPoint("LEFT", row, "LEFT", 10, 0)
            row.check:SetColorTexture(1, 1, 1, 1)
            DisableTexPixelSnap(row.check)

            row.dot = row:CreateTexture(nil, "ARTWORK")
            row.dot:SetSize(6, 6)
            row.dot:SetPoint("LEFT", row, "LEFT", 10, 0)
            row.dot:SetTexture("Interface\\Buttons\\WHITE8x8")
            DisableTexPixelSnap(row.dot)

            row.badgeText = row:CreateFontString(nil, "OVERLAY")
            SetSafeFont(row.badgeText, 10, "")
            row.badgeText:SetPoint("LEFT", row, "LEFT", 26, 0)
            row.badgeText:SetWidth(48)
            row.badgeText:SetJustifyH("LEFT")

            row.titleText = row:CreateFontString(nil, "OVERLAY")
            SetSafeFont(row.titleText, 11, "")
            row.titleText:SetPoint("LEFT", row.badgeText, "RIGHT", 6, 0)
            row.titleText:SetPoint("RIGHT", row, "RIGHT", -8, 0)
            row.titleText:SetJustifyH("LEFT")
            row.titleText:SetWordWrap(false)

            row:SetScript("OnEnter", function(s)
                local rc = GetRegionColor(rKey)
                s.bg:SetColorTexture(rc.r, rc.g, rc.b, 0.16)
            end)
            row:SetScript("OnLeave", function(s)
                local isOn = (EnsureDB().enabledRegions[rKey] ~= false)
                local rc = GetRegionColor(rKey)
                if isOn then
                    s.bg:SetColorTexture(rc.r, rc.g, rc.b, 0.07)
                else
                    s.bg:SetColorTexture(1, 1, 1, 0)
                end
            end)

            row:SetScript("OnClick", function()
                local db = EnsureDB()
                db.enabledRegions[rKey] = not (db.enabledRegions[rKey] ~= false)
                pop:RefreshRows()
                DynamicGroup:RefreshLFGResults()
                DynamicGroup:RefreshConfigUI()
                if _G.DynamicSuite and type(_G.DynamicSuite.RefreshHeaderStatus) == "function" then
                    pcall(_G.DynamicSuite.RefreshHeaderStatus)
                end
            end)

            pop.rows[i] = { frame = row, key = rKey, meta = meta }
        end

        pop:SetHeight(32 + (#REGION_ORDER * rowH) + 6)

        function pop:RefreshRows()
            local db = EnsureDB()
            local ar, ag, ab = GetSuiteAccent()
            self:SetBackdropColor(0.043, 0.051, 0.071, 0.99)
            self:SetBackdropBorderColor(ar, ag, ab, 0.90)
            SetSafeFont(self.headerLabel, 11, "")
            SetSafeFont(self.allBtn.txt, 10, "")
            SetSafeFont(self.noneBtn.txt, 10, "")

            for _, item in ipairs(self.rows) do
                local r = item.frame
                local rKey = item.key
                local m = item.meta
                local rc = GetRegionColor(rKey)
                local isOn = (db.enabledRegions[rKey] ~= false)

                SetSafeFont(r.badgeText, 10, "")
                SetSafeFont(r.titleText, 11, "")
                r.badgeText:SetText(FormatRegionTag(rKey, m.badge))
                r.titleText:SetText(m.pillLabel)

                if isOn then
                    r.check:SetVertexColor(rc.r, rc.g, rc.b, 1)
                    r.check:Show()
                    r.dot:Hide()
                    r.titleText:SetTextColor(0.96, 0.98, 1.00, 1)
                    r.bg:SetColorTexture(rc.r, rc.g, rc.b, 0.07)
                else
                    r.check:Hide()
                    r.dot:SetVertexColor(rc.r, rc.g, rc.b, 0.85)
                    r.dot:Show()
                    r.titleText:SetTextColor(0.54, 0.60, 0.68, 1)
                    r.bg:SetColorTexture(1, 1, 1, 0)
                end
            end
        end

        activeRegionPopover = pop
    end

    if activeRegionPopover:IsShown() and activeRegionPopover.anchorBtn == anchorBtn then
        CloseActiveDropdown()
        return
    end

    CloseActiveDropdown()

    activeRegionPopover.anchorBtn = anchorBtn
    if anchorBtn.SetChevronOpen then
        anchorBtn:SetChevronOpen(true)
    end
    activeRegionPopover:RefreshRows()
    activeRegionPopover:ClearAllPoints()
    activeRegionPopover:SetPoint("TOPLEFT", anchorBtn, "BOTTOMLEFT", 0, -2)
    dropdownClickCatcher:Show()
    activeRegionPopover:Show()
end

local ROLE_ICON_TANK   = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:12:12:0:0:64:64:0:19:22:41|t"
local ROLE_ICON_HEALER = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:12:12:0:0:64:64:20:39:1:20|t"
local ROLE_ICON_DPS    = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:12:12:0:0:64:64:20:39:22:41|t"

local FILTER_POPOVER_OPTIONS = {
    { key = "needsTank",        badge = "[Open]",  color = { r = 0.204, g = 0.827, b = 0.600, hex = "FF34D399" }, label = ROLE_ICON_TANK .. " Tank Role Available" },
    { key = "needsHealer",      badge = "[Open]",  color = { r = 0.204, g = 0.827, b = 0.600, hex = "FF34D399" }, label = ROLE_ICON_HEALER .. " Healer Role Available" },
    { key = "needsDamage",      badge = "[Open]",  color = { r = 0.204, g = 0.827, b = 0.600, hex = "FF34D399" }, label = ROLE_ICON_DPS .. " DPS Role Available" },
    { key = "noDuplicateClass", badge = "[Class]", color = { r = 0.220, g = 0.741, b = 0.973, hex = "FF38BDF8" }, labelFn = function() local cName = UnitClass("player") or "Class"; return "No Duplicate " .. cName end },
    { key = "hasTank",          badge = "[Has]",   color = { r = 0.376, g = 0.647, b = 0.980, hex = "FF60A5FA" }, label = ROLE_ICON_TANK .. " Has Tank in Group" },
    { key = "hasHealer",        badge = "[Has]",   color = { r = 0.176, g = 0.831, b = 0.749, hex = "FF2DD4BF" }, label = ROLE_ICON_HEALER .. " Has Healer in Group" },
    { key = "hasLust",          badge = "[Lust]",  color = { r = 0.984, g = 0.573, b = 0.235, hex = "FFFB923C" }, label = "Has Bloodlust / Heroism" },
    { key = "hasCR",            badge = "[CR]",    color = { r = 0.753, g = 0.518, b = 0.988, hex = "FFC084FC" }, label = "Has Battle Rez (CR)" },
}

local function GetUtilityFilterSummary(db, compact)
    local count = CountActiveUtilityFilters(db)
    if count == 0 then
        return compact and "Filter: All" or "All Groups (No Filter Active)", 0
    end
    if count == 1 then
        if db.needsTank then return compact and "Filter: Tank" or "Tank Role Available", 1 end
        if db.needsHealer then return compact and "Filter: Heal" or "Healer Role Available", 1 end
        if db.needsDamage then return compact and "Filter: DPS" or "DPS Role Available", 1 end
        if db.noDuplicateClass then
            local clsLoc = "Class"
            if type(UnitClass) == "function" then
                local okC, cLoc = pcall(UnitClass, "player")
                if okC and type(cLoc) == "string" and not IsSecretValue(cLoc) and cLoc ~= "" then
                    clsLoc = cLoc
                end
            end
            return compact and "Filter: NoDup" or ("No Duplicate " .. clsLoc), 1
        end
        if db.hasTank then return compact and "Filter: +Tank" or "Has Tank in Group", 1 end
        if db.hasHealer then return compact and "Filter: +Heal" or "Has Healer in Group", 1 end
        if db.hasLust or db.partyFitFilter == "NEEDS_LUST" then return compact and "Filter: Lust" or "Has Bloodlust / Heroism", 1 end
        if db.hasCR or db.partyFitFilter == "NEEDS_CR" then return compact and "Filter: CR" or "Has Battle Rez (CR)", 1 end
    end
    if compact then
        return string.format("Filter: %d", count), count
    end
    return string.format("%d Composition Filters Active", count), count
end

local function ShowFilterPopover(anchorBtn)
    RegisterGroupPopupCloser()
    EnsureDropdownClickCatcher()
    HookOwnerButtonOnHide(anchorBtn)

    if not activeFilterPopover then
        local pop = CreateFrame("Frame", "DynamicGroupFilterPopover", UIParent, "BackdropTemplate")
        pop:SetFrameStrata("TOOLTIP")
        pop:SetFrameLevel(220)
        pop:SetToplevel(true)
        pop:SetClampedToScreen(true)
        pop:EnableMouse(true)
        pop:SetWidth(268)
        pop:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        pop:SetScript("OnHide", function(self)
            if self.anchorBtn and self.anchorBtn.SetChevronOpen then
                self.anchorBtn:SetChevronOpen(false)
            end
            self.anchorBtn = nil
            HideCatcherIfNoPopoverShown()
        end)
        EnsureUISpecialFrameRegistered("DynamicGroupFilterPopover")

        pop.headerLabel = pop:CreateFontString(nil, "OVERLAY")
        SetSafeFont(pop.headerLabel, 11, "")
        pop.headerLabel:SetPoint("TOPLEFT", pop, "TOPLEFT", 10, -9)
        pop.headerLabel:SetText("Premade Group Filters")
        pop.headerLabel:SetTextColor(0.96, 0.98, 1.00, 1)

        local resetBtn = CreateFrame("Button", nil, pop, "BackdropTemplate")
        resetBtn:SetSize(48, 18)
        resetBtn:SetPoint("TOPRIGHT", pop, "TOPRIGHT", -8, -6)
        resetBtn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        resetBtn:SetBackdropColor(0.10, 0.12, 0.16, 0.95)
        resetBtn:SetBackdropBorderColor(0.20, 0.24, 0.32, 0.95)
        resetBtn.txt = resetBtn:CreateFontString(nil, "OVERLAY")
        SetSafeFont(resetBtn.txt, 10, "")
        resetBtn.txt:SetPoint("CENTER", 0, 0)
        resetBtn.txt:SetText("Reset")
        resetBtn.txt:SetTextColor(0.84, 0.89, 0.95, 1)
        resetBtn:SetScript("OnEnter", function(s)
            local r, g, b = GetSuiteAccent()
            s:SetBackdropBorderColor(r, g, b, 1)
            s.txt:SetTextColor(1, 1, 1, 1)
        end)
        resetBtn:SetScript("OnLeave", function(s)
            s:SetBackdropBorderColor(0.20, 0.24, 0.32, 0.95)
            s.txt:SetTextColor(0.84, 0.89, 0.95, 1)
        end)
        resetBtn:SetScript("OnClick", function()
            local db = EnsureDB()
            for _, opt in ipairs(FILTER_POPOVER_OPTIONS) do
                db[opt.key] = false
            end
            SyncLegacyPartyFitFromFlags(db)
            PushFiltersToBlizzardAdvancedFilter(false)
            pop:RefreshRows()
            DynamicGroup:RefreshLFGResults()
            DynamicGroup:RefreshConfigUI()
            if _G.DynamicSuite and type(_G.DynamicSuite.RefreshHeaderStatus) == "function" then
                pcall(_G.DynamicSuite.RefreshHeaderStatus)
            end
        end)
        pop.resetBtn = resetBtn

        pop.divider = pop:CreateTexture(nil, "ARTWORK")
        pop.divider:SetHeight(1)
        pop.divider:SetPoint("TOPLEFT", pop, "TOPLEFT", 6, -28)
        pop.divider:SetPoint("TOPRIGHT", pop, "TOPRIGHT", -6, -28)
        pop.divider:SetColorTexture(0.16, 0.19, 0.25, 0.90)

        pop.rows = {}
        local rowH = 26
        for i, opt in ipairs(FILTER_POPOVER_OPTIONS) do
            local row = CreateFrame("Button", nil, pop)
            row:SetHeight(rowH)
            row:SetPoint("TOPLEFT", pop, "TOPLEFT", 5, -32 - ((i - 1) * rowH))
            row:SetPoint("TOPRIGHT", pop, "TOPRIGHT", -5, -32 - ((i - 1) * rowH))

            row.bg = row:CreateTexture(nil, "BACKGROUND")
            row.bg:SetAllPoints()
            row.bg:SetColorTexture(1, 1, 1, 0)

            row.check = row:CreateTexture(nil, "ARTWORK")
            row.check:SetSize(6, 6)
            row.check:SetPoint("LEFT", row, "LEFT", 10, 0)
            row.check:SetColorTexture(1, 1, 1, 1)
            DisableTexPixelSnap(row.check)

            row.dot = row:CreateTexture(nil, "ARTWORK")
            row.dot:SetSize(6, 6)
            row.dot:SetPoint("LEFT", row, "LEFT", 10, 0)
            row.dot:SetTexture("Interface\\Buttons\\WHITE8x8")
            DisableTexPixelSnap(row.dot)

            row.badgeText = row:CreateFontString(nil, "OVERLAY")
            SetSafeFont(row.badgeText, 10, "")
            row.badgeText:SetPoint("LEFT", row, "LEFT", 26, 0)
            row.badgeText:SetWidth(48)
            row.badgeText:SetJustifyH("LEFT")

            row.titleText = row:CreateFontString(nil, "OVERLAY")
            SetSafeFont(row.titleText, 11, "")
            row.titleText:SetPoint("LEFT", row.badgeText, "RIGHT", 6, 0)
            row.titleText:SetPoint("RIGHT", row, "RIGHT", -8, 0)
            row.titleText:SetJustifyH("LEFT")
            row.titleText:SetWordWrap(false)

            row:SetScript("OnEnter", function(s)
                local col = opt.color
                s.bg:SetColorTexture(col.r, col.g, col.b, 0.16)
            end)
            row:SetScript("OnLeave", function(s)
                local isOn = (EnsureDB()[opt.key] == true)
                local col = opt.color
                if isOn then
                    s.bg:SetColorTexture(col.r, col.g, col.b, 0.07)
                else
                    s.bg:SetColorTexture(1, 1, 1, 0)
                end
            end)
            row:SetScript("OnClick", function()
                local db = EnsureDB()
                db[opt.key] = not (db[opt.key] == true)
                SyncLegacyPartyFitFromFlags(db)
                PushFiltersToBlizzardAdvancedFilter(false)
                pop:RefreshRows()
                DynamicGroup:RefreshLFGResults()
                DynamicGroup:RefreshConfigUI()
                if _G.DynamicSuite and type(_G.DynamicSuite.RefreshHeaderStatus) == "function" then
                    pcall(_G.DynamicSuite.RefreshHeaderStatus)
                end
            end)

            pop.rows[i] = { frame = row, opt = opt }
        end

        pop:SetHeight(32 + (#FILTER_POPOVER_OPTIONS * rowH) + 6)

        function pop:RefreshRows()
            local db = EnsureDB()
            local ar, ag, ab = GetSuiteAccent()
            self:SetBackdropColor(0.043, 0.051, 0.071, 0.99)
            self:SetBackdropBorderColor(ar, ag, ab, 0.90)
            SetSafeFont(self.headerLabel, 11, "")
            SetSafeFont(self.resetBtn.txt, 10, "")

            for _, item in ipairs(self.rows) do
                local r = item.frame
                local opt = item.opt
                local col = opt.color
                local isOn = (db[opt.key] == true)
                local lbl = opt.labelFn and opt.labelFn() or opt.label

                SetSafeFont(r.badgeText, 10, "")
                SetSafeFont(r.titleText, 11, "")
                r.badgeText:SetText("|c" .. col.hex .. opt.badge .. "|r")
                r.titleText:SetText(lbl or "")

                if isOn then
                    r.check:SetVertexColor(col.r, col.g, col.b, 1)
                    r.check:Show()
                    r.dot:Hide()
                    r.titleText:SetTextColor(0.96, 0.98, 1.00, 1)
                    r.bg:SetColorTexture(col.r, col.g, col.b, 0.07)
                else
                    r.check:Hide()
                    r.dot:SetVertexColor(col.r, col.g, col.b, 0.85)
                    r.dot:Show()
                    r.titleText:SetTextColor(0.62, 0.68, 0.76, 1)
                    r.bg:SetColorTexture(1, 1, 1, 0)
                end
            end
        end

        activeFilterPopover = pop
    end

    if activeFilterPopover:IsShown() and activeFilterPopover.anchorBtn == anchorBtn then
        CloseActiveDropdown()
        return
    end

    CloseActiveDropdown()

    activeFilterPopover.anchorBtn = anchorBtn
    if anchorBtn.SetChevronOpen then
        anchorBtn:SetChevronOpen(true)
    end
    activeFilterPopover:RefreshRows()
    activeFilterPopover:ClearAllPoints()
    local anchorBottom = anchorBtn.GetBottom and anchorBtn:GetBottom() or 400
    if anchorBottom < 245 then
        activeFilterPopover:SetPoint("BOTTOMLEFT", anchorBtn, "TOPLEFT", 0, 2)
    else
        activeFilterPopover:SetPoint("TOPLEFT", anchorBtn, "BOTTOMLEFT", 0, -2)
    end
    dropdownClickCatcher:Show()
    activeFilterPopover:Show()
end

function DynamicGroup:EnsureLFGMiniBar()
    if self.lfgMiniBar then return self.lfgMiniBar end
    if not _G.LFGListFrame or not _G.LFGListFrame.SearchPanel then return nil end

    local searchPanel = _G.LFGListFrame.SearchPanel
    local bar = CreateFrame("Frame", "DynamicGroupLFGMiniBar", searchPanel, "BackdropTemplate")
    bar:SetHeight(24)
    bar:SetPoint("BOTTOMLEFT", searchPanel, "TOPLEFT", 4, 2)
    bar:SetPoint("BOTTOMRIGHT", searchPanel, "TOPRIGHT", -4, 2)
    bar:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    bar:SetBackdropColor(0.06, 0.08, 0.12, 0.94)
    local ar, ag, ab = GetSuiteAccent()
    bar:SetBackdropBorderColor(ar, ag, ab, 0.45)

    bar:SetScript("OnHide", function()
        CloseActiveDropdown()
    end)

    local function CreateMiniPill(parent, width, point, rel, relPoint, xOff, hasChevron)
        local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
        btn:SetSize(width, 18)
        btn:SetPoint(point, rel, relPoint, xOff, 0)
        btn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        btn:SetBackdropColor(0.08, 0.09, 0.12, 0.95)
        btn:SetBackdropBorderColor(0.15, 0.17, 0.21, 0.95)
        btn.label = btn:CreateFontString(nil, "OVERLAY")
        SetSafeFont(btn.label, 10, "")
        if hasChevron then
            btn.label:SetPoint("LEFT", btn, "LEFT", 5, 0)
            btn.chevron = btn:CreateTexture(nil, "ARTWORK")
            btn.chevron:SetSize(8, 8)
            btn.chevron:SetPoint("RIGHT", btn, "RIGHT", -4, 0)
            btn.chevron:SetTexture(ICON_CHEVRON_DOWN)
            DisableTexPixelSnap(btn.chevron)
            btn.chevron:SetVertexColor(0.68, 0.74, 0.82, 1)
            function btn:SetChevronOpen(isOpen)
                self.isOpen = isOpen and true or false
                self.chevron:SetTexture(isOpen and ICON_CHEVRON_UP or ICON_CHEVRON_DOWN)
                DisableTexPixelSnap(self.chevron)
                local r, g, b = GetSuiteAccent()
                if isOpen then
                    self:SetBackdropBorderColor(r, g, b, 1)
                    self.chevron:SetVertexColor(r, g, b, 1)
                elseif self.RefreshFilterBtnStyle then
                    self:RefreshFilterBtnStyle()
                else
                    self:SetBackdropBorderColor(0.15, 0.17, 0.21, 0.95)
                    self.chevron:SetVertexColor(0.68, 0.74, 0.82, 1)
                end
            end
        else
            btn.label:SetPoint("CENTER", 0, 0)
        end
        btn:SetScript("OnEnter", function(s)
            local r, g, b = GetSuiteAccent()
            s:SetBackdropBorderColor(r, g, b, 1)
            if s.chevron then s.chevron:SetVertexColor(r, g, b, 1) end
        end)
        btn:SetScript("OnLeave", function(s)
            if _G.GameTooltip then _G.GameTooltip:Hide() end
            if s.isOpen then
                local r, g, b = GetSuiteAccent()
                s:SetBackdropBorderColor(r, g, b, 1)
                if s.chevron then s.chevron:SetVertexColor(r, g, b, 1) end
            elseif s.RefreshOneClickStyle then
                s:RefreshOneClickStyle()
            elseif s.RefreshFilterBtnStyle then
                s:RefreshFilterBtnStyle()
            else
                s:SetBackdropBorderColor(0.15, 0.17, 0.21, 0.95)
                if s.chevron then s.chevron:SetVertexColor(0.68, 0.74, 0.82, 1) end
            end
        end)
        return btn
    end

    -- 1. Region On-the-Fly Multi-Select Popover Button
    bar.regionBtn = CreateMiniPill(bar, 74, "LEFT", bar, "LEFT", 4, true)
    bar.regionBtn:HookScript("OnEnter", function(s)
        if _G.GameTooltip then
            _G.GameTooltip:SetOwner(s, "ANCHOR_TOP")
            _G.GameTooltip:ClearLines()
            _G.GameTooltip:AddLine("Premade LFG Datacentre Regions", 1, 1, 1)
            local db = EnsureDB()
            for _, rKey in ipairs(REGION_ORDER) do
                local m = REGION_META[rKey]
                local rc = GetRegionColor(rKey)
                local isOn = (db.enabledRegions[rKey] ~= false)
                local stateTxt = isOn and "|cFF34D399Active|r" or "|cFF64748BFiltered|r"
                _G.GameTooltip:AddDoubleLine(
                    "|c" .. rc.hex .. m.badge .. "|r " .. m.pillLabel,
                    stateTxt,
                    rc.r, rc.g, rc.b,
                    0.85, 0.90, 0.96
                )
            end
            _G.GameTooltip:AddLine(" ")
            _G.GameTooltip:AddLine("|cFF34D399Left-Click:|r |cFFE2E8F0Open datacentre region filter menu.|r", 0.886, 0.910, 0.941)
            AddSearchFreshnessTooltipLine(_G.GameTooltip)
            _G.GameTooltip:Show()
        end
    end)
    bar.regionBtn:SetScript("OnClick", function(s)
        if _G.GameTooltip then _G.GameTooltip:Hide() end
        ShowRegionPopover(s)
    end)

    -- 2. Minimum M+ Rating On-the-Fly Dropdown Button
    bar.scoreBtn = CreateMiniPill(bar, 64, "LEFT", bar.regionBtn, "RIGHT", 3, true)
    local scoreMenuOptions = {
        { value = 0,    label = "Any Rating (0+)" },
        { value = 1500, label = "1500+ M+ Rating" },
        { value = 2000, label = "2000+ M+ Rating" },
        { value = 2500, label = "2500+ M+ Rating" },
        { value = 2800, label = "2800+ M+ Rating" },
        { value = 3000, label = "3000+ M+ Rating" },
    }
    bar.scoreBtn:HookScript("OnEnter", function(s)
        if _G.GameTooltip then
            _G.GameTooltip:SetOwner(s, "ANCHOR_TOP")
            _G.GameTooltip:ClearLines()
            _G.GameTooltip:AddLine("Minimum Leader M+ Rating", 1, 1, 1)
            _G.GameTooltip:AddLine("|cFF34D399Left-Click:|r |cFFE2E8F0Select a minimum Mythic+ rating threshold.|r", 0.886, 0.910, 0.941, true)
            AddSearchFreshnessTooltipLine(_G.GameTooltip)
            _G.GameTooltip:Show()
        end
    end)
    bar.scoreBtn:SetScript("OnClick", function(s)
        if _G.GameTooltip then _G.GameTooltip:Hide() end
        local db = EnsureDB()
        ShowObsidianDropdown(s, scoreMenuOptions, tonumber(db.minLeaderScore) or 0, function(val)
            db.minLeaderScore = val
            DynamicGroup:RefreshLFGResults()
            DynamicGroup:RefreshConfigUI()
        end, "TOPLEFT")
    end)

    -- 3. Multi-Toggle Composition & Blizzard Filter Popover Button
    bar.roleBtn = CreateMiniPill(bar, 74, "LEFT", bar.scoreBtn, "RIGHT", 3, true)
    function bar.roleBtn:RefreshFilterBtnStyle()
        local db = EnsureDB()
        local labelTxt, activeFilters = GetUtilityFilterSummary(db, true)
        if self.label then self.label:SetText(labelTxt) end
        local r, g, b = GetSuiteAccent()
        if activeFilters > 0 then
            self:SetBackdropBorderColor(r, g, b, 0.80)
            if self.chevron then self.chevron:SetVertexColor(r, g, b, 1) end
        else
            self:SetBackdropBorderColor(0.15, 0.17, 0.21, 0.95)
            if self.chevron then self.chevron:SetVertexColor(0.68, 0.74, 0.82, 1) end
        end
    end
    bar.roleBtn:HookScript("OnEnter", function(s)
        if _G.GameTooltip then
            local db = EnsureDB()
            _G.GameTooltip:SetOwner(s, "ANCHOR_TOP")
            _G.GameTooltip:ClearLines()
            _G.GameTooltip:AddLine("Premade Group Filters", 1, 1, 1)
            local anyShown = false
            for _, opt in ipairs(FILTER_POPOVER_OPTIONS) do
                if db[opt.key] == true then
                    anyShown = true
                    local lbl = opt.labelFn and opt.labelFn() or opt.label
                    _G.GameTooltip:AddDoubleLine(lbl, "|cFF34D399Active|r", 0.886, 0.910, 0.941, 0.204, 0.827, 0.600)
                end
            end
            if not anyShown then
                _G.GameTooltip:AddLine("Showing all group compositions and difficulties.", 0.58, 0.64, 0.72)
            end
            _G.GameTooltip:AddLine(" ")
            _G.GameTooltip:AddLine("|cFF34D399Left-Click:|r |cFFE2E8F0Open multi-toggle group filter menu.|r", 0.886, 0.910, 0.941, true)
            AddSearchFreshnessTooltipLine(_G.GameTooltip)
            _G.GameTooltip:Show()
        end
    end)
    bar.roleBtn:SetScript("OnClick", function(s)
        if _G.GameTooltip then _G.GameTooltip:Hide() end
        ShowFilterPopover(s)
    end)

    -- 4. Dedicated Quick Sign-Up Toggle Pill ([ Quick: ON ] / [ Quick: OFF ])
    bar.oneClickBtn = CreateMiniPill(bar, 72, "LEFT", bar.roleBtn, "RIGHT", 3, false)
    function bar.oneClickBtn:RefreshOneClickStyle()
        local isOn = EnsureDB().oneClickSignUp and true or false
        if isOn then
            self:SetBackdropColor(0.06, 0.16, 0.12, 0.96)
            self:SetBackdropBorderColor(0.204, 0.827, 0.600, 0.85)
            self.label:SetText("|cFF34D399Quick: ON|r")
        else
            self:SetBackdropColor(0.08, 0.09, 0.12, 0.95)
            self:SetBackdropBorderColor(0.15, 0.17, 0.21, 0.95)
            self.label:SetText("|cFF64748BQuick: OFF|r")
        end
    end
    bar.oneClickBtn:HookScript("OnEnter", function(s)
        if _G.GameTooltip then
            local r, g, b = GetSuiteAccent()
            local accHex = string.format("%02X%02X%02X", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
            _G.GameTooltip:SetOwner(s, "ANCHOR_TOP")
            _G.GameTooltip:ClearLines()
            _G.GameTooltip:AddLine("Quick Sign-Up (Cursor Snap)", 1, 1, 1)
            _G.GameTooltip:AddLine("|cFF34D399Left-Click:|r |cFFE2E8F0Toggle Quick Sign-Up ON or OFF. Clicking a group fills your role and note and snaps the Sign Up button under your cursor for a quick confirm click.|r", 0.886, 0.910, 0.941, true)
            _G.GameTooltip:AddLine("|cFF" .. accHex .. "Hold Shift / Alt:|r |cFFE2E8F0Keep the Sign-Up box centred to edit your role and note manually.|r", 0.886, 0.910, 0.941, true)
            _G.GameTooltip:Show()
        end
    end)
    bar.oneClickBtn:SetScript("OnClick", function()
        CloseActiveDropdown()
        local db = EnsureDB()
        db.oneClickSignUp = not (db.oneClickSignUp and true or false)
        DynamicGroup:UpdateLFGMiniBar()
        DynamicGroup:RefreshConfigUI()
        if _G.DynamicSuite and type(_G.DynamicSuite.RefreshHeaderStatus) == "function" then
            pcall(_G.DynamicSuite.RefreshHeaderStatus)
        end
    end)

    -- 5. Compact 22x18 Settings Cog Button on Far Right
    local cogBtn = CreateFrame("Button", nil, bar, "BackdropTemplate")
    cogBtn:SetSize(22, 18)
    cogBtn:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    cogBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    cogBtn:SetBackdropColor(0.08, 0.09, 0.12, 0.95)
    cogBtn:SetBackdropBorderColor(0.15, 0.17, 0.21, 0.95)
    cogBtn.icon = cogBtn:CreateTexture(nil, "ARTWORK")
    cogBtn.icon:SetSize(12, 12)
    cogBtn.icon:SetPoint("CENTER", 0, 0)
    cogBtn.icon:SetTexture(ICON_COG)
    DisableTexPixelSnap(cogBtn.icon)
    cogBtn.icon:SetVertexColor(ar, ag, ab, 0.92)
    cogBtn:SetScript("OnEnter", function(s)
        local r, g, b = GetSuiteAccent()
        s:SetBackdropBorderColor(r, g, b, 1)
        s.icon:SetVertexColor(r, g, b, 1)
        if _G.GameTooltip then
            _G.GameTooltip:SetOwner(s, "ANCHOR_TOP")
            _G.GameTooltip:ClearLines()
            _G.GameTooltip:AddLine("DynamicGroup Settings (/dgroup)", 1, 1, 1)
            _G.GameTooltip:AddLine("|cFF34D399Left-Click:|r |cFFE2E8F0Open DynamicGroup settings.|r", 0.886, 0.910, 0.941, true)
            _G.GameTooltip:Show()
        end
    end)
    cogBtn:SetScript("OnLeave", function(s)
        if _G.GameTooltip then _G.GameTooltip:Hide() end
        local r, g, b = GetSuiteAccent()
        s:SetBackdropBorderColor(0.15, 0.17, 0.21, 0.95)
        s.icon:SetVertexColor(r, g, b, 0.92)
    end)
    cogBtn:SetScript("OnClick", function()
        CloseActiveDropdown()
        DynamicGroup:OpenWorkspace()
    end)
    bar.cogBtn = cogBtn
    bar.openBtn = cogBtn

    self.lfgMiniBar = bar
    self:EnsurePortalBar()
    self:UpdateLFGMiniBar()
    return bar
end

local function SetPortalTileActiveBorder(tile, isActive, ar, ag, ab)
    if not tile or not tile.activeEdges then return end
    for _, edge in ipairs(tile.activeEdges) do
        if isActive then
            if type(ar) ~= "number" then
                ar, ag, ab = GetSuiteAccent()
            end
            edge:SetColorTexture(ar, ag, ab, 1.0)
            edge:Show()
        else
            edge:Hide()
        end
    end
end

local function PopulateDungeonTileTooltip(tile)
    if not _G.GameTooltip or not tile or not tile.slotData then return end
    local slot = tile.slotData
    local db = EnsureDB()
    local isFiltered = (db.filteredDungeons[slot.code] == true) or (slot.mapID and db.filteredDungeons[slot.mapID] == true)
    local bestLevel, bestScore, isTimed = GetPlayerBestForDungeon(slot.mapID)
    local _, _, _, accHex = GetSuiteAccent()
    if type(accHex) ~= "string" or accHex == "" then
        accHex = "FF38BDF8"
    elseif #accHex == 6 then
        accHex = "FF" .. accHex
    end

    _G.GameTooltip:SetOwner(tile, "ANCHOR_TOP")
    _G.GameTooltip:ClearLines()
    _G.GameTooltip:AddDoubleLine(slot.name or "Season Dungeon", "[" .. tostring(slot.code or "M+") .. "]", 1, 1, 1, 0.58, 0.66, 0.78)

    if bestLevel > 0 then
        local timedSuffix = isTimed and " |cFF22C55E(Timed)|r" or " |cFFFACC15(Over Time)|r"
        local scorePart = (bestScore > 0) and ("  |cFF94A3B8Score: " .. tostring(bestScore) .. "|r") or ""
        _G.GameTooltip:AddLine("Season Best: |cFF34D399+" .. tostring(bestLevel) .. "|r" .. timedSuffix .. scorePart, 0.886, 0.910, 0.941)
    else
        _G.GameTooltip:AddLine("Season Best: |cFF94A3B8No timed key recorded yet|r", 0.886, 0.910, 0.941)
    end

    if slot.spellKnown then
        local st, dur, enabled = SafeGetSpellCooldown(slot.spellID)
        if enabled and st > 0 and dur > 1.5 and _G.GetTime then
            local rem = math.max(0, (st + dur) - _G.GetTime())
            local mins = math.floor(rem / 60)
            local secs = math.floor(rem % 60)
            _G.GameTooltip:AddLine(string.format("Dungeon Teleport: |cFFFACC15Cooldown (%dm %02ds)|r", mins, secs), 0.886, 0.910, 0.941)
        else
            _G.GameTooltip:AddLine("Dungeon Teleport: |cFF22C55EReady|r", 0.886, 0.910, 0.941)
        end
    else
        _G.GameTooltip:AddLine("Dungeon Teleport: |cFF94A3B8Not unlocked yet (complete +10 in time)|r", 0.886, 0.910, 0.941)
    end

    _G.GameTooltip:AddDoubleLine(
        "LFG Dungeon Filter:",
        isFiltered and ("|c" .. accHex .. "Filtered (Shown)|r") or "|cFF94A3B8Unfiltered|r",
        0.64, 0.70, 0.78,
        1, 1, 1
    )

    _G.GameTooltip:AddLine(" ")
    _G.GameTooltip:AddLine("|cFF22C55ELeft-Click:|r |cFFE2E8F0Toggle LFG filter for this dungeon.|r", 0.886, 0.910, 0.941)
    _G.GameTooltip:AddLine("|c" .. accHex .. "Shift + Left-Click:|r |cFFE2E8F0Filter exclusively to this dungeon.|r", 0.886, 0.910, 0.941)
    if slot.spellKnown then
        _G.GameTooltip:AddLine("|c" .. accHex .. "Right-Click:|r |cFFE2E8F0Cast Dungeon Teleport.|r", 0.886, 0.910, 0.941)
    else
        _G.GameTooltip:AddLine("|cFF64748BRight-Click:|r |cFF94A3B8Not unlocked yet (complete +10 in time).|r", 0.886, 0.910, 0.941)
    end
    _G.GameTooltip:Show()
end

function DynamicGroup:EnsurePortalBar()
    if self.portalBar then return self.portalBar end
    local bar = self.lfgMiniBar
    if not bar or not _G.LFGListFrame or not _G.LFGListFrame.SearchPanel then return nil end
    if InCombatLockdown and InCombatLockdown() then
        self.pendingPortalBarUpdate = true
        return nil
    end

    local searchPanel = _G.LFGListFrame.SearchPanel
    local pbar = CreateFrame("Frame", "DynamicGroupPortalBar", searchPanel, "BackdropTemplate")
    pbar:SetFrameStrata("HIGH")
    pbar:SetFrameLevel((bar:GetFrameLevel() or 20) + 2)
    pbar:SetHeight(32)
    pbar:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 2)
    pbar:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 2)
    pbar:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    pbar:SetBackdropColor(0.043, 0.051, 0.071, 0.96) -- Dark Obsidian #0B0D12
    local ar, ag, ab = GetSuiteAccent()
    pbar:SetBackdropBorderColor(ar, ag, ab, 0.45)

    -- Left Pill: Owned Keystone
    local function ResolveOwnedKeystoneTeleport(kMapID, kCode, kName)
        if not kMapID and not kCode then return nil, false end
        local slots = GetSeasonDungeonSlots(false)
        for _, slot in ipairs(slots or {}) do
            if (kMapID and slot.mapID == kMapID) or (kCode and slot.code == kCode) then
                return slot.spellID, slot.spellKnown and true or false
            end
        end
        return ResolveTeleportSpellForDungeon(kMapID, kCode, kName, nil)
    end

    local keyBtn = CreateFrame("Button", "DynamicGroupPortalKeyBtn", pbar, "SecureActionButtonTemplate,BackdropTemplate")
    keyBtn:SetSize(82, 24)
    keyBtn:SetPoint("LEFT", pbar, "LEFT", 4, 0)
    keyBtn:RegisterForClicks("AnyUp", "AnyDown")
    keyBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    keyBtn:SetBackdropColor(0.078, 0.090, 0.122, 0.96)
    keyBtn:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95)
    keyBtn.cooldown = CreateFrame("Cooldown", "DynamicGroupPortalKeyBtnCD", keyBtn, "CooldownFrameTemplate")
    keyBtn.cooldown:SetPoint("TOPLEFT", keyBtn, "TOPLEFT", 1, -1)
    keyBtn.cooldown:SetPoint("BOTTOMRIGHT", keyBtn, "BOTTOMRIGHT", -1, 1)
    if keyBtn.cooldown.SetDrawEdge then keyBtn.cooldown:SetDrawEdge(false) end
    keyBtn.label = keyBtn:CreateFontString(nil, "OVERLAY")
    SetSafeFont(keyBtn.label, 9, "")
    keyBtn.label:SetPoint("LEFT", keyBtn, "LEFT", 4, 0)
    keyBtn.label:SetPoint("RIGHT", keyBtn, "RIGHT", -4, 0)
    keyBtn.label:SetJustifyH("CENTER")
    keyBtn.label:SetWordWrap(false)
    keyBtn:SetScript("OnEnter", function(s)
        local r, g, b = GetSuiteAccent()
        s:SetBackdropBorderColor(r, g, b, 1)
        if _G.GameTooltip then
            local kMapID, kLvl, kCode, kName = GetOwnedKeystoneInfo()
            _G.GameTooltip:SetOwner(s, "ANCHOR_TOP")
            _G.GameTooltip:ClearLines()
            _G.GameTooltip:AddLine("Your Mythic+ Keystone", 1, 1, 1)
            if kMapID and kLvl > 0 and kName then
                _G.GameTooltip:AddLine(string.format("+%d %s [%s]", kLvl, kName, kCode or "M+"), r, g, b)
                local bestLevel, bestScore, isTimed = GetPlayerBestForDungeon(kMapID)
                if bestLevel > 0 then
                    local timedSuffix = isTimed and " |cFF22C55E(Timed)|r" or " |cFFFACC15(Over Time)|r"
                    local scorePart = (bestScore > 0) and ("  |cFF94A3B8Score: " .. tostring(bestScore) .. "|r") or ""
                    _G.GameTooltip:AddLine("Season Best: |cFF34D399+" .. tostring(bestLevel) .. "|r" .. timedSuffix .. scorePart, 0.886, 0.910, 0.941)
                else
                    _G.GameTooltip:AddLine("Season Best: |cFF94A3B8No timed key recorded yet|r", 0.886, 0.910, 0.941)
                end

                local kSpellID, kSpellKnown = ResolveOwnedKeystoneTeleport(kMapID, kCode, kName)
                if kSpellKnown and kSpellID then
                    local st, dur, enabled = SafeGetSpellCooldown(kSpellID)
                    if enabled and st > 0 and dur > 1.5 and _G.GetTime then
                        local rem = math.max(0, (st + dur) - _G.GetTime())
                        local mins = math.floor(rem / 60)
                        local secs = math.floor(rem % 60)
                        _G.GameTooltip:AddLine(string.format("Dungeon Teleport: |cFFFACC15Cooldown (%dm %02ds)|r", mins, secs), 0.886, 0.910, 0.941)
                    else
                        _G.GameTooltip:AddLine("Dungeon Teleport: |cFF22C55EReady|r", 0.886, 0.910, 0.941)
                    end
                else
                    _G.GameTooltip:AddLine("Dungeon Teleport: |cFF94A3B8Not unlocked yet (complete +10 in time)|r", 0.886, 0.910, 0.941)
                end

                _G.GameTooltip:AddLine(" ")
                _G.GameTooltip:AddLine("|cFF22C55ELeft-Click:|r |cFFE2E8F0Filter Premade Groups to your keystone dungeon.|r", 0.886, 0.910, 0.941, true)
                local _, _, _, accHex = GetSuiteAccent()
                if kSpellKnown and kSpellID then
                    _G.GameTooltip:AddLine("|c" .. accHex .. "Right-Click:|r |cFFE2E8F0Cast Dungeon Teleport.|r", 0.886, 0.910, 0.941, true)
                else
                    _G.GameTooltip:AddLine("|cFF64748BRight-Click:|r |cFF94A3B8Cast Dungeon Teleport (not unlocked yet).|r", 0.886, 0.910, 0.941, true)
                end
            else
                _G.GameTooltip:AddLine("No Mythic+ keystone found in your bags.", 0.58, 0.64, 0.72)
            end
            _G.GameTooltip:Show()
        end
    end)
    keyBtn:SetScript("OnLeave", function(s)
        if _G.GameTooltip then _G.GameTooltip:Hide() end
        if DynamicGroup.UpdatePortalBarVisuals then DynamicGroup:UpdatePortalBarVisuals() end
    end)
    keyBtn:SetScript("PostClick", function(_, button, down)
        local useKeyDown = SafeGetActionButtonUseKeyDown()
        if (down == true) ~= useKeyDown then return end
        if button ~= "LeftButton" then return end
        local kMapID, kLvl, kCode = GetOwnedKeystoneInfo()
        if not kCode then
            PrintMsg("No Mythic+ keystone found in your bags.")
            return
        end
        local db = EnsureDB()
        local onlyThis = (db.filteredDungeons[kCode] == true)
        if onlyThis then
            for k, v in pairs(db.filteredDungeons) do
                if v and k ~= kCode then
                    onlyThis = false
                    break
                end
            end
        end
        wipe(db.filteredDungeons)
        if not onlyThis then
            db.filteredDungeons[kCode] = true
        end
        PushFiltersToBlizzardAdvancedFilter(true)
        DynamicGroup:RefreshLFGResults()
    end)
    pbar.ResolveOwnedKeystoneTeleport = ResolveOwnedKeystoneTeleport
    pbar.keyBtn = keyBtn

    -- Right Quick "All" Clear Button
    local allBtn = CreateFrame("Button", nil, pbar, "BackdropTemplate")
    allBtn:SetSize(26, 24)
    allBtn:SetPoint("RIGHT", pbar, "RIGHT", -4, 0)
    allBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    allBtn:SetBackdropColor(0.078, 0.090, 0.122, 0.96)
    allBtn:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95)
    allBtn.label = allBtn:CreateFontString(nil, "OVERLAY")
    SetSafeFont(allBtn.label, 9, "")
    allBtn.label:SetPoint("CENTER", 0, 0)
    allBtn.label:SetText("All")
    allBtn:SetScript("OnEnter", function(s)
        local r, g, b = GetSuiteAccent()
        s:SetBackdropBorderColor(r, g, b, 1)
        if _G.GameTooltip then
            _G.GameTooltip:SetOwner(s, "ANCHOR_TOP")
            _G.GameTooltip:ClearLines()
            _G.GameTooltip:AddLine("All Season Dungeons", 1, 1, 1)
            _G.GameTooltip:AddLine("|cFF22C55ELeft-Click:|r |cFFE2E8F0Clear active dungeon filters and show all dungeons.|r", 0.886, 0.910, 0.941, true)
            _G.GameTooltip:Show()
        end
    end)
    allBtn:SetScript("OnLeave", function()
        if _G.GameTooltip then _G.GameTooltip:Hide() end
        if DynamicGroup.UpdatePortalBarVisuals then DynamicGroup:UpdatePortalBarVisuals() end
    end)
    allBtn:SetScript("OnClick", function()
        local db = EnsureDB()
        wipe(db.filteredDungeons)
        PushFiltersToBlizzardAdvancedFilter(true)
        DynamicGroup:RefreshLFGResults()
    end)
    pbar.allBtn = allBtn

    -- 8 SecureActionButtonTemplate Season Dungeon Tiles
    pbar.tiles = {}
    for i = 1, 8 do
        local tile = CreateFrame("Button", "DynamicGroupPortalTile" .. i, pbar, "SecureActionButtonTemplate,BackdropTemplate")
        tile:SetSize(23, 26)
        tile:RegisterForClicks("AnyUp", "AnyDown")
        tile:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        tile:SetBackdropColor(0.06, 0.07, 0.10, 0.96)
        tile:SetBackdropBorderColor(0.15, 0.18, 0.24, 0.95)

        tile.icon = tile:CreateTexture(nil, "ARTWORK")
        tile.icon:SetPoint("TOPLEFT", tile, "TOPLEFT", 2, -2)
        tile.icon:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -2, 2)
        tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        DisableTexPixelSnap(tile.icon)

        tile.shade = tile:CreateTexture(nil, "ARTWORK", nil, 1)
        tile.shade:SetAllPoints(tile.icon)
        tile.shade:SetColorTexture(0, 0, 0, 0.34)

        tile.cooldown = CreateFrame("Cooldown", "DynamicGroupPortalTileCD" .. i, tile, "CooldownFrameTemplate")
        tile.cooldown:SetAllPoints(tile.icon)
        if tile.cooldown.SetDrawEdge then tile.cooldown:SetDrawEdge(false) end

        tile.codeText = tile:CreateFontString(nil, "OVERLAY")
        SetSafeFont(tile.codeText, 8, "OUTLINE")
        tile.codeText:SetPoint("TOP", tile, "TOP", 0, -2)
        tile.codeText:SetTextColor(0.96, 0.98, 1.00, 1)

        tile.bestText = tile:CreateFontString(nil, "OVERLAY")
        SetSafeFont(tile.bestText, 8, "OUTLINE")
        tile.bestText:SetPoint("BOTTOM", tile, "BOTTOM", 0, 2)

        -- 2px Suite Accent Active Filter Border Edges
        local edges = {}
        local topE = tile:CreateTexture(nil, "OVERLAY")
        topE:SetHeight(2); topE:SetPoint("TOPLEFT", tile, "TOPLEFT", 0, 0); topE:SetPoint("TOPRIGHT", tile, "TOPRIGHT", 0, 0); topE:Hide()
        local botE = tile:CreateTexture(nil, "OVERLAY")
        botE:SetHeight(2); botE:SetPoint("BOTTOMLEFT", tile, "BOTTOMLEFT", 0, 0); botE:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", 0, 0); botE:Hide()
        local leftE = tile:CreateTexture(nil, "OVERLAY")
        leftE:SetWidth(2); leftE:SetPoint("TOPLEFT", tile, "TOPLEFT", 0, -2); leftE:SetPoint("BOTTOMLEFT", tile, "BOTTOMLEFT", 0, 2); leftE:Hide()
        local rightE = tile:CreateTexture(nil, "OVERLAY")
        rightE:SetWidth(2); rightE:SetPoint("TOPRIGHT", tile, "TOPRIGHT", 0, -2); rightE:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", 0, 2); rightE:Hide()
        edges[1], edges[2], edges[3], edges[4] = topE, botE, leftE, rightE
        tile.activeEdges = edges

        tile:SetScript("OnEnter", function(s)
            local r, g, b = GetSuiteAccent()
            s:SetBackdropBorderColor(r, g, b, 1)
            PopulateDungeonTileTooltip(s)
        end)
        tile:SetScript("OnLeave", function(s)
            if _G.GameTooltip then _G.GameTooltip:Hide() end
            s:SetBackdropBorderColor(0.15, 0.18, 0.24, 0.95)
        end)

        tile:SetScript("PostClick", function(selfTile, button, down)
            local useKeyDown = SafeGetActionButtonUseKeyDown()
            local isDown = (down == true)
            if isDown ~= useKeyDown then return end

            if button ~= "LeftButton" or not selfTile.dungeonCode then return end

            local db = EnsureDB()
            if IsShiftKeyDown and IsShiftKeyDown() then
                local alreadySolo = (db.filteredDungeons[selfTile.dungeonCode] == true)
                if alreadySolo then
                    for k, v in pairs(db.filteredDungeons) do
                        if v and k ~= selfTile.dungeonCode then alreadySolo = false; break end
                    end
                end
                wipe(db.filteredDungeons)
                if not alreadySolo then
                    db.filteredDungeons[selfTile.dungeonCode] = true
                end
            else
                if db.filteredDungeons[selfTile.dungeonCode] then
                    db.filteredDungeons[selfTile.dungeonCode] = nil
                else
                    db.filteredDungeons[selfTile.dungeonCode] = true
                end
            end

            PushFiltersToBlizzardAdvancedFilter(true)
            DynamicGroup:RefreshLFGResults()
            if _G.GameTooltip and _G.GameTooltip:IsOwned(selfTile) then
                PopulateDungeonTileTooltip(selfTile)
            end
        end)

        pbar.tiles[i] = tile
    end

    local function LayoutPortalTiles()
        if InCombatLockdown and InCombatLockdown() then
            DynamicGroup.pendingPortalBarUpdate = true
            return
        end
        local totalW = pbar:GetWidth() or 0
        if totalW < 150 then
            totalW = (bar:GetWidth() and bar:GetWidth() > 150) and bar:GetWidth() or 326
        end
        local keyW = keyBtn:GetWidth() or 82
        local allW = allBtn:GetWidth() or 26
        local availW = totalW - 4 - keyW - 4 - 4 - allW - 4
        local gap = 2
        local tileW = math.max(18, math.floor((availW - (gap * 7)) / 8))
        local rowW = (tileW * 8) + (gap * 7)
        local startOffset = math.max(4, math.floor((availW - rowW) * 0.5) + 4)

        for idx = 1, 8 do
            local tile = pbar.tiles[idx]
            tile:ClearAllPoints()
            tile:SetSize(tileW, 26)
            if idx == 1 then
                tile:SetPoint("LEFT", keyBtn, "RIGHT", startOffset, 0)
            else
                tile:SetPoint("LEFT", pbar.tiles[idx - 1], "RIGHT", gap, 0)
            end
        end
    end
    pbar.LayoutPortalTiles = LayoutPortalTiles
    pbar:SetScript("OnSizeChanged", LayoutPortalTiles)
    LayoutPortalTiles()

    self.portalBar = pbar
    self:UpdatePortalBar()
    return pbar
end

function DynamicGroup:UpdatePortalBarVisuals()
    local pbar = self.portalBar
    if not pbar then return end
    local db = EnsureDB()
    local ar, ag, ab, accHex = GetSuiteAccent()
    pbar:SetBackdropBorderColor(ar, ag, ab, 0.45)

    local slots = GetSeasonDungeonSlots(false)
    local hasAnyFilter = HasActiveDungeonFilters(db)

    if pbar.keyBtn and pbar.keyBtn.label then
        local kMapID, kLvl, kCode, kName = GetOwnedKeystoneInfo()
        if kMapID and kLvl > 0 and kCode then
            pbar.keyBtn.label:SetText("|c" .. accHex .. "Key:|r |cFFFFFFFF+" .. tostring(kLvl) .. " " .. tostring(kCode) .. "|r")
            local isKeyFiltered = (db.filteredDungeons[kCode] == true)
            if isKeyFiltered then
                pbar.keyBtn:SetBackdropBorderColor(ar, ag, ab, 1.0)
            else
                pbar.keyBtn:SetBackdropBorderColor(ar, ag, ab, 0.65)
            end
            local kSpellID, kSpellKnown = nil, false
            if pbar.ResolveOwnedKeystoneTeleport then
                kSpellID, kSpellKnown = pbar.ResolveOwnedKeystoneTeleport(kMapID, kCode, kName)
            end
            if pbar.keyBtn.cooldown and pbar.keyBtn.cooldown.SetCooldown then
                if kSpellKnown and kSpellID then
                    local st, dur, enabled = SafeGetSpellCooldown(kSpellID)
                    if enabled and st > 0 and dur > 1.5 then
                        pcall(pbar.keyBtn.cooldown.SetCooldown, pbar.keyBtn.cooldown, st, dur)
                    elseif pbar.keyBtn.cooldown.Clear then
                        pcall(pbar.keyBtn.cooldown.Clear, pbar.keyBtn.cooldown)
                    else
                        pcall(pbar.keyBtn.cooldown.SetCooldown, pbar.keyBtn.cooldown, 0, 0)
                    end
                elseif pbar.keyBtn.cooldown.Clear then
                    pcall(pbar.keyBtn.cooldown.Clear, pbar.keyBtn.cooldown)
                else
                    pcall(pbar.keyBtn.cooldown.SetCooldown, pbar.keyBtn.cooldown, 0, 0)
                end
            end
        else
            pbar.keyBtn.label:SetText("|cFF64748BKey: None|r")
            pbar.keyBtn:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95)
            if pbar.keyBtn.cooldown then
                if pbar.keyBtn.cooldown.Clear then
                    pcall(pbar.keyBtn.cooldown.Clear, pbar.keyBtn.cooldown)
                elseif pbar.keyBtn.cooldown.SetCooldown then
                    pcall(pbar.keyBtn.cooldown.SetCooldown, pbar.keyBtn.cooldown, 0, 0)
                end
            end
        end
    end

    if pbar.allBtn and pbar.allBtn.label then
        if hasAnyFilter then
            pbar.allBtn:SetBackdropColor(0.078, 0.090, 0.122, 0.96)
            pbar.allBtn:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95)
            pbar.allBtn.label:SetTextColor(0.68, 0.74, 0.82, 1)
        else
            pbar.allBtn:SetBackdropColor(ar * 0.18, ag * 0.18, ab * 0.18, 0.96)
            pbar.allBtn:SetBackdropBorderColor(ar, ag, ab, 0.85)
            pbar.allBtn.label:SetTextColor(1, 1, 1, 1)
        end
    end

    for idx = 1, 8 do
        local tile = pbar.tiles[idx]
        local slot = slots[idx]
        if tile and slot then
            tile.slotData = slot
            tile.dungeonCode = slot.code
            tile.spellKnown = slot.spellKnown and true or false

            if tile.icon then
                tile.icon:SetTexture(slot.icon or 136095)
                if tile.icon.SetDesaturated then
                    tile.icon:SetDesaturated(not slot.spellKnown)
                end
                tile.icon:SetVertexColor(slot.spellKnown and 1 or 0.72, slot.spellKnown and 1 or 0.72, slot.spellKnown and 1 or 0.72, 1)
            end

            if tile.codeText then
                SetSafeFont(tile.codeText, 8, "OUTLINE")
                tile.codeText:SetText(slot.code or "M+")
            end

            local bestLevel, _, isTimed = GetPlayerBestForDungeon(slot.mapID)
            if tile.bestText then
                SetSafeFont(tile.bestText, 8, "OUTLINE")
                if bestLevel > 0 then
                    tile.bestText:SetText("+" .. tostring(bestLevel))
                    if isTimed then
                        tile.bestText:SetTextColor(0.204, 0.827, 0.600, 1)
                    else
                        tile.bestText:SetTextColor(0.980, 0.800, 0.082, 1)
                    end
                else
                    tile.bestText:SetText("--")
                    tile.bestText:SetTextColor(0.62, 0.68, 0.76, 1)
                end
            end

            local st, dur, enabled = SafeGetSpellCooldown(slot.spellID)
            if tile.cooldown and tile.cooldown.SetCooldown then
                if slot.spellKnown and enabled and st > 0 and dur > 1.5 then
                    pcall(tile.cooldown.SetCooldown, tile.cooldown, st, dur)
                elseif tile.cooldown.Clear then
                    pcall(tile.cooldown.Clear, tile.cooldown)
                else
                    pcall(tile.cooldown.SetCooldown, tile.cooldown, 0, 0)
                end
            end

            local isFiltered = (db.filteredDungeons[slot.code] == true) or (slot.mapID and db.filteredDungeons[slot.mapID] == true)
            SetPortalTileActiveBorder(tile, isFiltered, ar, ag, ab)
        end
    end
end

function DynamicGroup:UpdatePortalBar(forceSeasonRefresh)
    if forceSeasonRefresh then
        seasonSlotsCache = GetSeasonDungeonSlots(true)
    end
    local db = EnsureDB()
    local shouldShow = (db.showPortalBar ~= false) and not IsYieldingSharedHooks() and (self.lfgMiniBar and self.lfgMiniBar:IsShown())

    if not self.portalBar then
        if shouldShow then
            if InCombatLockdown and InCombatLockdown() then
                self.pendingPortalBarUpdate = true
                return
            end
            self:EnsurePortalBar()
        end
        if not self.portalBar then return end
    end

    local pbar = self.portalBar
    self:UpdatePortalBarVisuals()

    if InCombatLockdown and InCombatLockdown() then
        self.pendingPortalBarUpdate = true
        return
    end

    if shouldShow then
        if not pbar:IsShown() then pbar:Show() end
        if pbar.keyBtn and pbar.keyBtn.GetAttribute then
            local kMapID, kLvl, kCode, kName = GetOwnedKeystoneInfo()
            local kSpellTarget = nil
            if kMapID and kLvl > 0 and pbar.ResolveOwnedKeystoneTeleport then
                local kSpellID, kSpellKnown = pbar.ResolveOwnedKeystoneTeleport(kMapID, kCode, kName)
                if kSpellKnown and kSpellID then
                    kSpellTarget = SafeGetSpellName(kSpellID) or kSpellID
                end
            end
            if pbar.keyBtn:GetAttribute("type1") ~= nil or pbar.keyBtn:GetAttribute("spell1") ~= nil then
                pbar.keyBtn:SetAttribute("type1", nil)
                pbar.keyBtn:SetAttribute("spell1", nil)
            end
            local desiredKeyType2 = kSpellTarget and "spell" or nil
            if pbar.keyBtn:GetAttribute("type2") ~= desiredKeyType2 or pbar.keyBtn:GetAttribute("spell2") ~= kSpellTarget then
                pbar.keyBtn:SetAttribute("type2", desiredKeyType2)
                pbar.keyBtn:SetAttribute("spell2", kSpellTarget)
            end
        end
        local slots = GetSeasonDungeonSlots(false)
        for idx = 1, 8 do
            local tile = pbar.tiles[idx]
            local slot = slots[idx]
            if tile and slot then
                local spellTarget = nil
                if slot.spellKnown then
                    spellTarget = SafeGetSpellName(slot.spellID) or slot.spellID
                end
                if tile.GetAttribute then
                    if tile:GetAttribute("type1") ~= nil or tile:GetAttribute("spell1") ~= nil then
                        tile:SetAttribute("type1", nil)
                        tile:SetAttribute("spell1", nil)
                    end
                    local desiredType2 = spellTarget and "spell" or nil
                    if tile:GetAttribute("type2") ~= desiredType2 or tile:GetAttribute("spell2") ~= spellTarget then
                        tile:SetAttribute("type2", desiredType2)
                        tile:SetAttribute("spell2", spellTarget)
                    end
                end
                if not tile:IsShown() then tile:Show() end
            elseif tile and tile:IsShown() then
                tile:Hide()
            end
        end
        if pbar.LayoutPortalTiles then pbar.LayoutPortalTiles() end
    else
        if pbar:IsShown() then pbar:Hide() end
    end
    self.pendingPortalBarUpdate = false
end

local function GetSharedAlertToastPosAndScale()
    local g = (_G.DynamicSuiteDB and type(_G.DynamicSuiteDB.global) == "table") and _G.DynamicSuiteDB.global or nil
    local dl = type(_G.DynamicLoadDB) == "table" and _G.DynamicLoadDB or nil
    local pos = (g and type(g.toastPos) == "table" and g.toastPos)
        or (dl and type(dl.toastPos) == "table" and dl.toastPos)
        or { point = "TOP", relPoint = "TOP", x = 0, y = -140 }
    local scale = tonumber((g and g.toastScale) or (dl and dl.toastScale)) or 1.0
    if scale < 0.5 then scale = 0.5 elseif scale > 2.0 then scale = 2.0 end
    return pos, scale
end

local function GetResolvedSharedToastStyle()
    if _G.DynamicSuite and type(_G.DynamicSuite.GetSharedToastStyle) == "function" then
        local ok, st = pcall(_G.DynamicSuite.GetSharedToastStyle, "ACTION")
        if ok and type(st) == "table" then return st end
    end
    local pos, scale = GetSharedAlertToastPosAndScale()
    local g = _G.DynamicSuiteDB and _G.DynamicSuiteDB.global
    local dl = type(_G.DynamicLoadDB) == "table" and _G.DynamicLoadDB or nil
    local ar, ag, ab = GetSuiteAccent()
    local dur = tonumber(g and g.toastActionDuration)
    if dur == nil and dl then dur = tonumber(dl.toastActionDuration) end
    if dur == nil then
        local leg = tonumber((g and g.toastDuration) or (dl and dl.toastDuration))
        if leg == 0 then
            dur = 0
        elseif leg ~= nil then
            dur = math.max(12, (leg <= 6 and 5 or (leg <= 10 and 8 or (leg <= 16 and 12 or 20))))
        else
            dur = 12
        end
    end
    return {
        scale          = scale,
        opacity        = (g and (g.toastOpacity or g.toastAlpha)) or (dl and (dl.toastOpacity or dl.toastAlpha)) or 0.96,
        borderStyle    = tostring((g and g.toastBorderStyle) or (dl and dl.toastBorderStyle) or "ACCENT"):upper(),
        duration       = dur,
        actionDuration = dur,
        toastKind      = "ACTION",
        pos            = pos,
        bgR = 0.035, bgG = 0.039, bgB = 0.051,
        ar = ar, ag = ag, ab = ab,
    }
end

function DynamicGroup:ApplyTeleportToastPosition()
    local toast = self.teleportToast
    if not toast then return end
    if InCombatLockdown and InCombatLockdown() then
        self.pendingTeleportToastUpdate = true
        return
    end
    local isFull = (self.activeTeleportToastData and ((self.activeTeleportToastData.numMembers or self.activeTeleportToastData.lastMemberCount or 0) >= 5)) and true or false
    local emeraldRGB = isFull and { 0.133, 0.773, 0.369, 0.95 } or nil

    if _G.DynamicSuite and type(_G.DynamicSuite.ApplySharedToastLayout) == "function" then
        local okLayout = pcall(_G.DynamicSuite.ApplySharedToastLayout, toast, {
            toastKind = "ACTION",
            borderOverrideRGB = emeraldRGB,
            iconBorderOverrideRGB = emeraldRGB,
            tintIcon = false,
            restack = true,
        })
        if okLayout then return end
    end

    local st = GetResolvedSharedToastStyle()
    toast:SetFrameStrata("TOOLTIP")
    toast:SetFrameLevel(20)
    toast:SetToplevel(false)
    if toast.SetScale then
        toast:SetScale(st.scale or 1.0)
    end
    toast:SetBackdropColor(st.bgR or 0.035, st.bgG or 0.039, st.bgB or 0.051, st.opacity or 0.96)
    local bStyle = tostring(st.borderStyle or "ACCENT"):upper()
    if bStyle == "NONE" or bStyle == "BORDERLESS" then
        toast:SetBackdropBorderColor(0, 0, 0, 0)
    elseif (bStyle == "SUBTLE" or bStyle == "DARK") and not isFull then
        toast:SetBackdropBorderColor(0.20, 0.24, 0.32, 0.95)
    elseif isFull then
        toast:SetBackdropBorderColor(0.133, 0.773, 0.369, 0.95)
    else
        toast:SetBackdropBorderColor(st.ar, st.ag, st.ab, 0.92)
    end
    if toast.iconBorder then
        if isFull then
            toast.iconBorder:SetBackdropBorderColor(0.133, 0.773, 0.369, 0.95)
        else
            toast.iconBorder:SetBackdropBorderColor(st.ar, st.ag, st.ab, 0.85)
        end
    end
    if _G.DynamicSuite and type(_G.DynamicSuite.RestackAllToasts) == "function" then
        pcall(_G.DynamicSuite.RestackAllToasts)
    else
        local pos = st.pos or { point = "TOP", relPoint = "TOP", x = 0, y = -140 }
        toast:ClearAllPoints()
        local dlToast = _G.DynamicLoadToastFrame
        if dlToast and dlToast:IsShown() then
            toast:SetPoint("TOP", dlToast, "BOTTOM", 0, -8)
        else
            toast:SetPoint(pos.point or "TOP", UIParent, pos.relPoint or pos.point or "TOP", tonumber(pos.x) or 0, tonumber(pos.y) or -140)
        end
    end
end

function DynamicGroup:OnAlertToastHidden()
    local toast = self.teleportToast
    if toast and toast:IsShown() and toast._dsStackedUnderLoad then
        toast._dsStackedUnderLoad = false
        self:ApplyTeleportToastPosition()
    end
end

function DynamicGroup:HideTeleportToast(markDismissed)
    if markDismissed == true and self.activeTeleportToastData and not self.activeTeleportToastData.isPreview then
        self.teleportToastDismissedForGroup = true
    end
    self.activeTeleportToastData = nil
    if self.teleportToast then
        if InCombatLockdown and InCombatLockdown() then
            self.pendingTeleportToastHide = true
        else
            if _G.DynamicSuite and type(_G.DynamicSuite.HideSharedToast) == "function" then
                pcall(_G.DynamicSuite.HideSharedToast, self.teleportToast)
            else
                self.teleportToast:Hide()
            end
            self.pendingTeleportToastHide = false
        end
    else
        self.pendingTeleportToastHide = false
    end
    self.pendingTeleportToastUpdate = false
    self.pendingTeleportToastFadeHide = false
end

function DynamicGroup:EnsureTeleportToast()
    if self.teleportToast then return self.teleportToast end
    if InCombatLockdown and InCombatLockdown() then
        self.pendingTeleportToastUpdate = true
        return nil
    end

    local toast = nil
    if _G.DynamicSuite and type(_G.DynamicSuite.EnsureSharedToastFrame) == "function" then
        local ok, sharedFrame = pcall(_G.DynamicSuite.EnsureSharedToastFrame, "DynamicGroupTeleportToast", {
            toastKind = "ACTION",
            clickButtons = { "RightButtonUp" },
            iconMode = "FULL",
            rightActionWidth = 76,
            rightActionGap = 8,
            autoFade = true,
            onRightClickDismiss = function()
                DynamicGroup:HideTeleportToast(true)
            end,
            onHide = function(selfToast)
                selfToast._dsStackedUnderLoad = false
            end,
        })
        if ok and sharedFrame then
            toast = sharedFrame
        end
    end

    if not toast then
        -- Standalone fallback when DynamicSuite_Core is not loaded
        toast = CreateFrame("Button", "DynamicGroupTeleportToast", UIParent, "BackdropTemplate")
        toast:SetSize(460, 74)
        toast:SetFrameStrata("TOOLTIP")
        toast:SetFrameLevel(20)
        toast:SetToplevel(false)
        toast:SetClampedToScreen(true)
        toast:RegisterForClicks("RightButtonUp")
        toast:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            tile = false, tileSize = 0, edgeSize = 1.5,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        toast:SetBackdropColor(0.043, 0.051, 0.071, 0.96) -- #0B0D12
        local ar, ag, ab = GetSuiteAccent()
        toast:SetBackdropBorderColor(ar, ag, ab, 0.85)

        local animGroup = toast:CreateAnimationGroup()
        local holdAnim = animGroup:CreateAnimation("Animation")
        holdAnim:SetDuration(12)
        holdAnim:SetOrder(1)
        local fadeAnim = animGroup:CreateAnimation("Alpha")
        fadeAnim:SetFromAlpha(1)
        fadeAnim:SetToAlpha(0)
        fadeAnim:SetDuration(1.2)
        fadeAnim:SetOrder(2)
        animGroup:SetScript("OnFinished", function()
            if not IsPlayerInCombat() then
                toast:Hide()
                toast:SetAlpha(1)
                DynamicGroup.pendingTeleportToastFadeHide = false
            else
                DynamicGroup.pendingTeleportToastFadeHide = true
            end
        end)
        toast.animGroup = animGroup
        toast.holdAnim = holdAnim

        toast:SetScript("OnClick", function(_, button)
            if button == "RightButton" then
                if toast.animGroup then toast.animGroup:Stop() end
                toast:SetAlpha(1)
                DynamicGroup:HideTeleportToast(true)
            end
        end)
        toast:SetScript("OnEnter", function(selfT)
            if selfT.animGroup then selfT.animGroup:Pause() end
            selfT:SetAlpha(1)
        end)
        toast:SetScript("OnLeave", function(selfT)
            if selfT.teleportBtn and selfT.teleportBtn.IsMouseOver and selfT.teleportBtn:IsMouseOver() then
                return
            end
            local stLeave = GetResolvedSharedToastStyle()
            local leaveDur = tonumber(stLeave.duration)
            if leaveDur == nil then leaveDur = 12 end
            if leaveDur > 0 and selfT.animGroup and selfT:IsShown() then
                selfT.animGroup:Play()
            end
        end)

        toast:HookScript("OnHide", function(selfToast)
            selfToast._dsStackedUnderLoad = false
            if _G.DynamicSuite and type(_G.DynamicSuite.RestackAllToasts) == "function" then
                pcall(_G.DynamicSuite.RestackAllToasts)
            else
                local dlToast = _G.DynamicLoadToastFrame
                if dlToast and dlToast:IsShown() and dlToast._dsStackedUnderGroup then
                    dlToast._dsStackedUnderGroup = false
                    if _G.DynamicSuite and type(_G.DynamicSuite.ApplyToastVisuals) == "function" then
                        pcall(_G.DynamicSuite.ApplyToastVisuals)
                    end
                end
            end
        end)

        local iconBorder = CreateFrame("Frame", nil, toast, "BackdropTemplate")
        iconBorder:SetSize(44, 44)
        iconBorder:SetPoint("LEFT", toast, "LEFT", 14, 0)
        iconBorder:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            tile = false, tileSize = 0, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        iconBorder:SetBackdropColor(0.04, 0.05, 0.07, 1)
        iconBorder:SetBackdropBorderColor(0.20, 0.24, 0.32, 0.95)
        toast.iconBorder = iconBorder

        toast.icon = iconBorder:CreateTexture(nil, "ARTWORK")
        toast.icon:SetSize(40, 40)
        toast.icon:SetPoint("CENTER", iconBorder, "CENTER", 0, 0)
        toast.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        DisableTexPixelSnap(toast.icon)
        toast.iconTex = toast.icon

        toast.title = toast:CreateFontString(nil, "OVERLAY")
        SetSafeFont(toast.title, 13, "")
        toast.title:SetPoint("TOPLEFT", toast, "TOPLEFT", 70, -11)
        toast.title:SetPoint("RIGHT", toast, "RIGHT", -96, 0)
        toast.title:SetJustifyH("LEFT")
        toast.title:SetWordWrap(false)
        toast.title:SetTextColor(0.96, 0.98, 1.00, 1)

        toast.badge = toast:CreateFontString(nil, "OVERLAY")
        SetSafeFont(toast.badge, 11, "")
        toast.badge:SetPoint("TOPLEFT", toast.title, "BOTTOMLEFT", 0, -5)
        toast.badge:SetPoint("RIGHT", toast, "RIGHT", -96, 0)
        toast.badge:SetJustifyH("LEFT")
        toast.badge:SetWordWrap(false)
        toast.badge:SetTextColor(0.886, 0.910, 0.941, 1)

        toast.subtext = toast:CreateFontString(nil, "OVERLAY")
        SetSafeFont(toast.subtext, 10, "")
        toast.subtext:SetPoint("TOPLEFT", toast.badge, "BOTTOMLEFT", 0, -5)
        toast.subtext:SetPoint("RIGHT", toast, "RIGHT", -96, 0)
        toast.subtext:SetJustifyH("LEFT")
        toast.subtext:SetWordWrap(false)
        toast.subtext:SetTextColor(0.58, 0.64, 0.72, 1)

        toast:Hide()
    end

    toast.titleText = toast.title
    toast.rosterText = toast.badge
    toast.statusText = toast.subtext

    -- Secure Teleport Action Button (combat-safe SecureActionButtonTemplate child)
    if not toast.teleportBtn then
        local tpBtn = _G.DynamicGroupTeleportToastBtn or CreateFrame("Button", "DynamicGroupTeleportToastBtn", toast, "SecureActionButtonTemplate,BackdropTemplate")
        if tpBtn:GetParent() ~= toast then tpBtn:SetParent(toast) end
        tpBtn:SetSize(76, 24)
        tpBtn:ClearAllPoints()
        tpBtn:SetPoint("RIGHT", toast, "RIGHT", -12, 0)
        tpBtn:RegisterForClicks("AnyUp", "AnyDown")
        tpBtn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            tile = false, tileSize = 0, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        tpBtn:SetBackdropColor(0.08, 0.10, 0.14, 0.96)
        tpBtn:SetBackdropBorderColor(0.24, 0.28, 0.36, 0.95)
        if not tpBtn.label then
            tpBtn.label = tpBtn:CreateFontString(nil, "OVERLAY")
            SetSafeFont(tpBtn.label, 11, "")
            tpBtn.label:SetPoint("CENTER", 0, 0)
        end
        tpBtn.label:SetText("Teleport")
        tpBtn:SetScript("OnEnter", function(s)
            if toast.animGroup then toast.animGroup:Pause() end
            toast:SetAlpha(1)
            if _G.GameTooltip then
                _G.GameTooltip:SetOwner(s, "ANCHOR_TOP")
                _G.GameTooltip:ClearLines()
                local data = DynamicGroup.activeTeleportToastData
                _G.GameTooltip:AddLine((data and data.dungeonName) or "Dungeon Teleport", 1, 1, 1)
                if data and data.spellKnown then
                    _G.GameTooltip:AddLine("|cFF22C55ELeft-Click:|r |cFFE2E8F0Cast dungeon teleport.|r", 0.886, 0.910, 0.941)
                else
                    _G.GameTooltip:AddLine("Dungeon teleport not unlocked yet (complete +10 in time).", 0.62, 0.68, 0.76, true)
                end
                _G.GameTooltip:Show()
            end
        end)
        tpBtn:SetScript("OnLeave", function()
            if _G.GameTooltip then _G.GameTooltip:Hide() end
            if not (toast.IsMouseOver and toast:IsMouseOver()) and toast.animGroup then
                local stLeave = GetResolvedSharedToastStyle()
                local leaveDur = tonumber(stLeave.duration)
                if leaveDur == nil then leaveDur = 12 end
                if leaveDur > 0 and toast:IsShown() then
                    toast.animGroup:Play()
                end
            end
        end)
        tpBtn:SetScript("PostClick", function(_, button, down)
            local useKeyDown = SafeGetActionButtonUseKeyDown()
            if (down == true) ~= useKeyDown then return end
            if button == "RightButton" then
                if _G.IsShiftKeyDown and _G.IsShiftKeyDown() then return end
                DynamicGroup:HideTeleportToast(true)
                return
            end
            if button ~= "LeftButton" then return end
            local data = DynamicGroup.activeTeleportToastData
            if data and data.spellKnown then
                DynamicGroup:HideTeleportToast(true)
            end
        end)
        tpBtn._dsIsSecureAction = true
        tpBtn._dsHasOwnTooltip = true
        toast.teleportBtn = tpBtn
    end

    if toast.teleportBtn then
        toast.teleportBtn._dsIsSecureAction = true
        toast.teleportBtn._dsHasOwnTooltip = true
    end
    if toast.SetRightTextAnchor then
        toast.SetRightTextAnchor(toast.teleportBtn, 8)
    elseif toast.titleText and toast.rosterText and toast.statusText then
        toast.titleText:ClearAllPoints()
        toast.titleText:SetPoint("TOPLEFT", toast, "TOPLEFT", 70, -11)
        toast.titleText:SetPoint("RIGHT", toast.teleportBtn, "LEFT", -8, 0)
        toast.rosterText:ClearAllPoints()
        toast.rosterText:SetPoint("TOPLEFT", toast.titleText, "BOTTOMLEFT", 0, -5)
        toast.rosterText:SetPoint("RIGHT", toast.teleportBtn, "LEFT", -8, 0)
        toast.statusText:ClearAllPoints()
        toast.statusText:SetPoint("TOPLEFT", toast.rosterText, "BOTTOMLEFT", 0, -5)
        toast.statusText:SetPoint("RIGHT", toast.teleportBtn, "LEFT", -8, 0)
    end

    self.teleportToast = toast
    self:ApplyTeleportToastPosition()
    return toast
end

local function FormatTeleportToastTitle(dungeonName, listingName)
    local safeDungeon = (type(dungeonName) == "string" and not IsSecretValue(dungeonName))
        and dungeonName:match("^%s*(.-)%s*$") or ""
    local safeListing = (type(listingName) == "string" and not IsSecretValue(listingName))
        and listingName:match("^%s*(.-)%s*$") or ""
    if safeDungeon == "" then
        safeDungeon = (safeListing ~= "" and safeListing) or "Mythic+ Dungeon"
    end
    if safeListing == "" then
        return safeDungeon
    end
    local lowerDungeon = safeDungeon:lower()
    local lowerListing = safeListing:lower()
    if lowerListing == lowerDungeon then
        return safeDungeon
    end
    if lowerListing:find(lowerDungeon, 1, true) then
        return safeListing
    end
    local normDungeon = NormalizeDungeonMatchName(safeDungeon)
    local normListing = NormalizeDungeonMatchName(safeListing)
    if normDungeon ~= "" and normListing == normDungeon then
        return safeDungeon
    end
    return safeDungeon .. " (" .. safeListing .. ")"
end

local function IsPlayerAlreadyInsideTargetDungeon(meta)
    if type(_G.IsInInstance) ~= "function" then return false end
    local okI, rIn, rType = pcall(_G.IsInInstance)
    if not okI or IsSecretValue(rIn) or rIn ~= true or IsSecretValue(rType) or type(rType) ~= "string" then
        return false
    end
    if rType ~= "party" and rType ~= "raid" and rType ~= "scenario" then
        return false
    end
    if type(meta) ~= "table" then
        return false
    end

    if C_ChallengeMode and type(C_ChallengeMode.GetActiveChallengeMapID) == "function" then
        local okCM, activeMapID = pcall(C_ChallengeMode.GetActiveChallengeMapID)
        if okCM and not IsSecretValue(activeMapID) and type(activeMapID) == "number" and activeMapID > 0 then
            if meta.mapID and activeMapID == meta.mapID then
                return true
            end
        end
    end

    local instName = nil
    if type(_G.GetInstanceInfo) == "function" then
        local okGI, rawName = pcall(_G.GetInstanceInfo)
        if okGI and not IsSecretValue(rawName) and type(rawName) == "string" and rawName ~= "" then
            instName = rawName
        end
    end
    if not instName and type(_G.GetRealZoneText) == "function" then
        local okZ, rawZ = pcall(_G.GetRealZoneText)
        if okZ and not IsSecretValue(rawZ) and type(rawZ) == "string" and rawZ ~= "" then
            instName = rawZ
        end
    end
    if not instName or instName == "" then
        return false
    end

    local normInst = NormalizeDungeonMatchName(instName)
    if normInst == "" then return false end

    if type(meta.dungeonName) == "string" and not IsSecretValue(meta.dungeonName) and meta.dungeonName ~= "" then
        local normTarget = NormalizeDungeonMatchName(meta.dungeonName)
        if normTarget ~= "" and (normInst == normTarget or normInst:find(normTarget, 1, true) or normTarget:find(normInst, 1, true)) then
            return true
        end
    end

    local slots = GetSeasonDungeonSlots(false)
    local instSlot = MatchTextToDungeonSlot(instName, slots)
    if instSlot then
        if meta.mapID and instSlot.mapID == meta.mapID then
            return true
        end
        if meta.code and instSlot.code == meta.code then
            return true
        end
    end

    return false
end

function DynamicGroup:UpdateTeleportToast(playAudioOnRosterIncrease, forceAudio)
    local db = EnsureDB()
    local data = self.activeTeleportToastData
    if not data or IsYieldingSharedHooks() or (not data.isPreview and db.showGroupTeleportToast == false) then
        self:HideTeleportToast()
        return
    end
    if not data.isPreview and _G.DynamicSuite and type(_G.DynamicSuite.IsModuleToastEnabled) == "function" then
        local okAllowed, allowed = pcall(_G.DynamicSuite.IsModuleToastEnabled, "DynamicGroup")
        if okAllowed and allowed == false then
            self:HideTeleportToast()
            return
        end
    end

    local inGroup = SafeIsInGroup()
    local numMembers
    if data.isPreview then
        numMembers = math.max(1, math.min(5, tonumber(data.previewCount) or 3))
    else
        if inGroup then
            data.hasSeenInGroup = true
        end
        numMembers = inGroup and math.max(1, SafeGetNumGroupMembers()) or 1
        numMembers = math.max(1, math.min(5, tonumber(numMembers) or 1))
    end

    local prevCount = data.lastMemberCount or 0
    local wantAudio = (forceAudio == true)
    if playAudioOnRosterIncrease and numMembers > prevCount then
        wantAudio = true
    end
    local isFullChime = (numMembers >= 5 and (prevCount < 5 or forceAudio == true))
    if wantAudio then
        local soundAllowed = true
        if not data.isPreview and _G.DynamicSuite and type(_G.DynamicSuite.IsModuleToastEnabled) == "function" then
            local okEn, en = pcall(_G.DynamicSuite.IsModuleToastEnabled, "DynamicGroup")
            if okEn and en == false then soundAllowed = false end
        end
        local stAudio = (_G.DynamicSuite and type(_G.DynamicSuite.GetSharedToastStyle) == "function") and _G.DynamicSuite.GetSharedToastStyle() or nil
        if stAudio and stAudio.soundEnabled == false then
            soundAllowed = false
        end
        if soundAllowed then
            local gModSounds = _G.DynamicSuiteDB and type(_G.DynamicSuiteDB.global) == "table" and _G.DynamicSuiteDB.global.toastModuleSounds
            local customKey = (type(gModSounds) == "table") and gModSounds["DynamicGroup"] or nil
            if type(customKey) == "string" and customKey ~= "" then
                if customKey ~= "NONE" and _G.DynamicSuite then
                    if type(_G.DynamicSuite.PlaySuiteSound) == "function" then
                        pcall(_G.DynamicSuite.PlaySuiteSound, customKey, "Master")
                    elseif type(_G.DynamicSuite.PreviewToastSound) == "function" then
                        pcall(_G.DynamicSuite.PreviewToastSound, customKey)
                    end
                end
            elseif type(_G.PlaySound) == "function" then
                if isFullChime then
                    pcall(_G.PlaySound, (_G.SOUNDKIT and _G.SOUNDKIT.READY_CHECK) or 8960, "Master")
                else
                    pcall(_G.PlaySound, (_G.SOUNDKIT and _G.SOUNDKIT.IG_PLAYER_INVITE) or 880, "Master")
                end
            end
        end
    end
    data.numMembers = numMembers
    data.lastMemberCount = numMembers

    local resolvedSpellID, spellKnown = ResolveTeleportSpellForDungeon(data.mapID, data.code, data.dungeonName, data.spellID)
    if resolvedSpellID and resolvedSpellID > 0 then
        data.spellID = resolvedSpellID
    end
    data.spellKnown = spellKnown and true or false

    if InCombatLockdown and InCombatLockdown() then
        self.pendingTeleportToastUpdate = true
        self.pendingTeleportToastFadeHide = false
        return
    end

    local toast = self:EnsureTeleportToast()
    if not toast then
        self.pendingTeleportToastUpdate = true
        self.pendingTeleportToastFadeHide = false
        return
    end
    self.pendingTeleportToastFadeHide = false

    local isFull = (numMembers >= 5)
    local emeraldRGB = isFull and { 0.133, 0.773, 0.369, 0.95 } or nil

    local titleDisplay = FormatTeleportToastTitle(data.dungeonName, data.listingName)

    local rosterLine = isFull
        and "|cFF22C55EGroup Full (5/5) - Ready to Teleport!|r"
        or string.format("Members: %d/5", numMembers)

    local tr, tg, tb, accHex = GetSuiteAccent()
    local statusLine = data.spellKnown
        and ("|cFF34D399Click Teleport|r |cFF94A3B8to cast|r  |cFF475569|||r  |c" .. accHex .. "Right-Click|r |cFF94A3B8to dismiss|r")
        or ("|cFF94A3B8No Portal Unlocked|r  |cFF475569|||r  |c" .. accHex .. "Right-Click|r |cFF94A3B8to dismiss|r")

    local tpBtn = toast.teleportBtn
    if tpBtn then
        local spellTarget = nil
        if data.spellKnown and data.spellID and data.spellID > 0 then
            spellTarget = SafeGetSpellName(data.spellID) or data.spellID
        end
        if tpBtn.SetAttribute then
            tpBtn:SetAttribute("type1", spellTarget and "spell" or nil)
            tpBtn:SetAttribute("spell1", spellTarget)
        end
        SetSafeFont(tpBtn.label, 11, "")
        if spellTarget then
            tpBtn.label:SetText("Teleport")
            if isFull then
                tpBtn:SetBackdropColor(0.08, 0.24, 0.14, 0.96)
                tpBtn:SetBackdropBorderColor(0.133, 0.773, 0.369, 0.95)
                tpBtn.label:SetTextColor(0.204, 0.827, 0.600, 1)
            else
                tpBtn:SetBackdropColor(tr * 0.28, tg * 0.28, tb * 0.28, 0.96)
                tpBtn:SetBackdropBorderColor(tr, tg, tb, 0.95)
                tpBtn.label:SetTextColor(1.0, 1.0, 1.0, 1)
            end
        else
            tpBtn.label:SetText("No Portal")
            tpBtn:SetBackdropColor(0.06, 0.07, 0.10, 0.92)
            tpBtn:SetBackdropBorderColor(0.16, 0.19, 0.25, 0.90)
            tpBtn.label:SetTextColor(0.50, 0.56, 0.64, 1)
        end
    end

    if self.pendingTeleportToastHide then
        self:HideTeleportToast(false)
        return
    end

    local shownViaCore = false
    if _G.DynamicSuite and type(_G.DynamicSuite.ShowSharedToast) == "function" then
        local okShown, resShown = pcall(_G.DynamicSuite.ShowSharedToast, toast, {
            toastKind = "ACTION",
            moduleKey = "DynamicGroup",
            title = titleDisplay,
            badge = rosterLine,
            subtext = statusLine,
            icon = data.icon or 136095,
            borderOverrideRGB = emeraldRGB,
            iconBorderOverrideRGB = emeraldRGB,
            tintIcon = false,
            autoFade = true,
            playSound = false,
        })
        if okShown and resShown then
            shownViaCore = true
        end
    end

    if not shownViaCore then
        if toast.icon then toast.icon:SetTexture(data.icon or 136095) end
        SetSafeFont(toast.titleText, 13, "")
        toast.titleText:SetText(titleDisplay)
        SetSafeFont(toast.rosterText, 11, "")
        toast.rosterText:SetText(rosterLine)
        SetSafeFont(toast.statusText, 10, "")
        toast.statusText:SetText(statusLine)
        if toast.animGroup then toast.animGroup:Stop() end
        toast:SetAlpha(1)
        self:ApplyTeleportToastPosition()
        if not toast:IsShown() then
            toast:Show()
        end
        self:ApplyTeleportToastPosition()
        local st = GetResolvedSharedToastStyle()
        local dur = tonumber(st.duration)
        if dur == nil then dur = 12 end
        if dur > 0 and toast.animGroup and toast.holdAnim then
            toast.holdAnim:SetDuration(dur)
            toast.animGroup:Play()
        end
    end

    self.pendingTeleportToastUpdate = false
    self.pendingTeleportToastFadeHide = false
end

function DynamicGroup:ResolveDungeonTeleportMetadata(activityID, listingName, requireDungeonActivity)
    if IsSecretValue(listingName) or type(listingName) ~= "string" then
        listingName = nil
    end
    local actMeta = (type(activityID) == "number" and not IsSecretValue(activityID) and activityID > 0) and GetCachedActivityInfo(activityID) or nil
    if actMeta and not actMeta.isDungeonActivity then
        return nil
    end
    local slots = GetSeasonDungeonSlots(false)
    local matchedSlot = nil
    if actMeta and actMeta.mapID then
        for _, slot in ipairs(slots) do
            if slot.mapID == actMeta.mapID then matchedSlot = slot; break end
        end
    end
    if not matchedSlot and actMeta and actMeta.code then
        for _, slot in ipairs(slots) do
            if slot.code == actMeta.code then matchedSlot = slot; break end
        end
    end
    if not matchedSlot and actMeta and actMeta.fullName and actMeta.fullName ~= "" then
        matchedSlot = MatchTextToDungeonSlot(actMeta.fullName, slots)
    end
    if requireDungeonActivity then
        if not (actMeta and actMeta.isDungeonActivity) then
            return nil
        end
        if not matchedSlot and listingName and listingName ~= "" then
            matchedSlot = MatchTextToDungeonSlot(listingName, slots)
        end
    else
        if not matchedSlot and listingName and listingName ~= "" then
            matchedSlot = MatchTextToDungeonSlot(listingName, slots)
            if not matchedSlot and not actMeta then
                local normL = NormalizeDungeonMatchName(listingName)
                if normL ~= "" then
                    local paddedL = " " .. normL .. " "
                    for knownMapID, knownInfo in pairs(KNOWN_DUNGEON_BY_MAP_ID) do
                        local normK = NormalizeDungeonMatchName(knownInfo.name)
                        if normK ~= "" and (normL == normK or paddedL:find(" " .. normK .. " ", 1, true)) then
                            matchedSlot = {
                                mapID = knownMapID,
                                code = knownInfo.code,
                                name = knownInfo.name,
                                spellID = knownInfo.spellID,
                            }
                            break
                        end
                    end
                end
            end
        end
        if not matchedSlot and not (actMeta and actMeta.isDungeonActivity) then
            return nil
        end
    end

    local dMapID = (matchedSlot and matchedSlot.mapID) or (actMeta and actMeta.mapID) or nil
    local knownByMap = dMapID and KNOWN_DUNGEON_BY_MAP_ID[dMapID] or nil
    local dCode = (matchedSlot and matchedSlot.code) or (knownByMap and knownByMap.code) or (actMeta and actMeta.code) or "M+"
    local dName = (matchedSlot and matchedSlot.name)
        or (knownByMap and knownByMap.name)
        or (actMeta and actMeta.fullName ~= "" and actMeta.fullName)
        or listingName
        or "Season Dungeon"
    local dIcon = (matchedSlot and matchedSlot.icon) or 136095
    local dSpellID, dSpellKnown = ResolveTeleportSpellForDungeon(dMapID, dCode, dName, (matchedSlot and matchedSlot.spellID) or (knownByMap and knownByMap.spellID))

    local hasExplicitListingName = (type(listingName) == "string" and listingName ~= "") and true or false
    return {
        activityID = activityID,
        mapID = dMapID,
        code = dCode,
        dungeonName = dName,
        listingName = hasExplicitListingName and listingName or dName,
        hasExplicitListingName = hasExplicitListingName,
        icon = dIcon,
        spellID = dSpellID,
        spellKnown = dSpellKnown and true or false,
    }
end

function DynamicGroup:CheckHostedListingTeleportToast(overrideMeta)
    if IsModuleDisabledInSuite("DynamicGroup") then return end
    local db = EnsureDB()
    if db.showGroupTeleportToast == false or IsYieldingSharedHooks() then return end
    if IsKeystoneActive() then return end

    local now = (type(_G.GetTime) == "function" and _G.GetTime()) or 0
    local inGroup = SafeIsInGroup()
    local numMembers = inGroup and math.max(1, SafeGetNumGroupMembers()) or 1
    numMembers = math.max(1, math.min(5, tonumber(numMembers) or 1))

    if overrideMeta then
        self.lastHostedDungeonMeta = overrideMeta
    else
        local hasActive = false
        local entryInfo = nil
        if C_LFGList and type(C_LFGList.HasActiveEntryInfo) == "function" and type(C_LFGList.GetActiveEntryInfo) == "function" then
            local okH, rawHas = pcall(C_LFGList.HasActiveEntryInfo)
            if okH and not IsSecretValue(rawHas) and rawHas == true then
                local okE, rawInfo = pcall(C_LFGList.GetActiveEntryInfo)
                if okE and type(rawInfo) == "table" and not IsSecretValue(rawInfo) then
                    hasActive = true
                    entryInfo = rawInfo
                end
            end
        end

        local activityID, listingName = nil, nil
        if hasActive and entryInfo then
            activityID, listingName = ExtractActivityAndNameFromInfo(entryInfo)
        end

        if hasActive then
            local prevMeta = self.lastHostedDungeonMeta
            -- Ignore stale pre-server-ack GetActiveEntryInfo immediately after UpdateListing switched dungeons
            local isStalePreUpdateAck = activityID
                and self._preUpdateListingActivityID
                and activityID == self._preUpdateListingActivityID
                and self._lastCreateListingTime
                and ((now - self._lastCreateListingTime) < 1.5)
                and (prevMeta ~= nil)
            if not isStalePreUpdateAck then
                self._preUpdateListingActivityID = nil
                local effectiveListingName = listingName
                if (not effectiveListingName or effectiveListingName == "") and prevMeta
                    and prevMeta.listingName and prevMeta.listingName ~= "" and prevMeta.listingName ~= prevMeta.dungeonName
                    and ((activityID and prevMeta.activityID and activityID == prevMeta.activityID) or (not activityID)) then
                    effectiveListingName = prevMeta.listingName
                end
                local nextMeta = nil
                if activityID then
                    nextMeta = self:ResolveDungeonTeleportMetadata(activityID, effectiveListingName, true)
                elseif effectiveListingName then
                    nextMeta = self:ResolveDungeonTeleportMetadata(nil, effectiveListingName, false) or prevMeta
                else
                    nextMeta = prevMeta
                end
                local isNewListing = (not self.wasHostingListing)
                    or (activityID and self.lastActiveListingActivityID and activityID ~= self.lastActiveListingActivityID)
                    or (nextMeta and prevMeta and nextMeta.mapID and prevMeta.mapID and nextMeta.mapID ~= prevMeta.mapID)
                    or (nextMeta and prevMeta and nextMeta.dungeonName and prevMeta.dungeonName and nextMeta.dungeonName ~= prevMeta.dungeonName)
                self.wasHostingListing = true
                if activityID then
                    self.lastActiveListingActivityID = activityID
                end
                if isNewListing then
                    self.teleportToastDismissedForGroup = false
                end
                self.lastHostedDungeonMeta = nextMeta
                if activityID and not nextMeta then
                    if self.activeTeleportToastData and not self.activeTeleportToastData.isPreview then
                        self:HideTeleportToast(false)
                    end
                    return
                end
            end
        else
            local withinCreateGrace = (self._lastCreateListingTime ~= nil)
                and ((now - self._lastCreateListingTime) < 5.0)
                and (self.lastHostedDungeonMeta ~= nil)
            if not withinCreateGrace or numMembers >= 5 then
                self.wasHostingListing = false
            end
            if not inGroup then
                if not withinCreateGrace then
                    self.lastActiveListingActivityID = nil
                    self.lastHostedDungeonMeta = nil
                    self._preUpdateListingActivityID = nil
                    self.teleportToastDismissedForGroup = false
                end
                local curToast = self.activeTeleportToastData
                local withinJoinGrace = curToast and not curToast.isPreview and not curToast.isHosted
                    and not curToast.hasSeenInGroup and curToast.joinedAt and ((now - curToast.joinedAt) < 3.0)
                if curToast and not curToast.isPreview and not withinJoinGrace then
                    self:HideTeleportToast(false)
                end
                return
            end
        end
    end

    if not inGroup or numMembers < 2 then
        return
    end
    if self.teleportToastDismissedForGroup then
        return
    end

    local meta = self.lastHostedDungeonMeta
    if not meta then
        return
    end
    if IsPlayerAlreadyInsideTargetDungeon(meta) then
        return
    end

    local cur = self.activeTeleportToastData
    if cur and not cur.isPreview then
        local sameTarget = (meta.activityID and cur.activityID and meta.activityID == cur.activityID)
            or (meta.mapID and cur.mapID and meta.mapID == cur.mapID)
            or (meta.dungeonName and cur.dungeonName and meta.dungeonName == cur.dungeonName)
        if sameTarget then
            cur.hasSeenInGroup = true
            local prevListingName = cur.listingName
            if meta.listingName and meta.listingName ~= ""
                and (meta.hasExplicitListingName == true or meta.listingName ~= meta.dungeonName or not cur.listingName or cur.listingName == "") then
                cur.listingName = meta.listingName
            end
            local titleChanged = (cur.listingName ~= prevListingName)
            local prevCount = cur.lastMemberCount or 0
            local countIncreased = (numMembers > prevCount)
            local countChanged = (numMembers ~= prevCount)
            local isShownNow = (self.teleportToast and self.teleportToast.IsShown and self.teleportToast:IsShown()) and true or false
            if countIncreased or titleChanged or self.pendingTeleportToastUpdate or (countChanged and isShownNow) then
                self:UpdateTeleportToast(countIncreased)
            elseif countChanged then
                cur.numMembers = numMembers
                cur.lastMemberCount = numMembers
            end
            return
        end
    end

    self.pendingTeleportToastHide = false
    self.activeTeleportToastData = {
        isHosted = true,
        activityID = meta.activityID,
        mapID = meta.mapID,
        code = meta.code,
        dungeonName = meta.dungeonName,
        listingName = meta.listingName or meta.dungeonName,
        icon = meta.icon,
        spellID = meta.spellID,
        spellKnown = meta.spellKnown,
        numMembers = numMembers,
        lastMemberCount = numMembers,
        joinedAt = now,
        hasSeenInGroup = true,
    }

    self:UpdateTeleportToast(false, true)
end

function DynamicGroup:TriggerJoinerTeleportToast(searchResultID, groupName, sourceTag)
    if IsModuleDisabledInSuite("DynamicGroup") then return end
    local db = EnsureDB()
    if db.showGroupTeleportToast == false or IsYieldingSharedHooks() then return end
    if IsKeystoneActive() then return end

    local safeResultID = (not IsSecretValue(searchResultID) and type(searchResultID) == "number" and searchResultID > 0) and searchResultID or nil
    local safeGroupName = (type(groupName) == "string" and not IsSecretValue(groupName) and groupName ~= "") and groupName or nil
    local now = (type(_G.GetTime) == "function" and _G.GetTime()) or 0

    -- Priority 1: Live GetSearchResultInfo
    local liveActivityID, liveListingName = nil, nil
    if safeResultID and C_LFGList and type(C_LFGList.GetSearchResultInfo) == "function" then
        local okR, rInfo = pcall(C_LFGList.GetSearchResultInfo, safeResultID)
        if okR and type(rInfo) == "table" and not IsSecretValue(rInfo) then
            liveActivityID, liveListingName = ExtractActivityAndNameFromInfo(rInfo)
        end
    end

    -- Priority 2: Pre-cached searchResultID entry (populated before server auto-delist)
    local cached = safeResultID and recentSearchResultCache[safeResultID] or nil
    if cached and cached.isNonDungeon == true and not liveActivityID then
        return
    end

    -- Priority 3: Recent pending-invite / accepted-invite fallback entry
    local pendingFallback = nil
    if recentPendingInviteMeta and recentPendingInviteMeta.isNonDungeon ~= true then
        local age = (now > 0 and recentPendingInviteMeta.timestamp and recentPendingInviteMeta.timestamp > 0)
            and (now - recentPendingInviteMeta.timestamp) or 0
        if age <= 180 then
            local pendingID = recentPendingInviteMeta.resultID
            if (not safeResultID) or (not pendingID) or (pendingID == safeResultID) then
                pendingFallback = recentPendingInviteMeta
            end
        end
    end

    local activityID = liveActivityID or (cached and cached.activityID) or (pendingFallback and pendingFallback.activityID)
    local listingName = liveListingName or safeGroupName
        or (cached and (cached.listingName or cached.name))
        or (pendingFallback and (pendingFallback.listingName or pendingFallback.name))

    local meta = nil
    if activityID then
        meta = self:ResolveDungeonTeleportMetadata(activityID, listingName, false)
    end
    if not meta then
        local knownNonDungeonAct = false
        if activityID then
            local actInfo = GetCachedActivityInfo(activityID)
            if actInfo and not actInfo.isDungeonActivity then
                knownNonDungeonAct = true
            end
        end
        if not knownNonDungeonAct then
            local pre = (cached and cached.dungeonName and cached)
                or (pendingFallback and pendingFallback.dungeonName and pendingFallback)
                or nil
            if pre then
                local dSpellID, dSpellKnown = ResolveTeleportSpellForDungeon(pre.mapID, pre.code, pre.dungeonName, pre.spellID)
                meta = {
                    activityID = pre.activityID or activityID,
                    mapID = pre.mapID,
                    code = pre.code or "M+",
                    dungeonName = pre.dungeonName,
                    listingName = (listingName and listingName ~= "") and listingName or pre.listingName or pre.dungeonName,
                    icon = pre.icon or 136095,
                    spellID = (dSpellID and dSpellID > 0) and dSpellID or pre.spellID,
                    spellKnown = dSpellKnown or pre.spellKnown or false,
                }
            elseif not activityID and listingName and listingName ~= "" then
                meta = self:ResolveDungeonTeleportMetadata(nil, listingName, false)
            end
        end
    end
    if not meta then return end

    if IsPlayerAlreadyInsideTargetDungeon(meta) then
        return
    end

    local inGroup = SafeIsInGroup()
    local curMembers = inGroup and math.max(1, SafeGetNumGroupMembers()) or 1
    curMembers = math.max(1, math.min(5, tonumber(curMembers) or 1))

    -- Dedupe back-to-back LFG_LIST_APPLICATION_STATUS_UPDATED ("inviteaccepted") & LFG_LIST_JOINED_GROUP
    local cur = self.activeTeleportToastData
    local resolvedResultID = safeResultID or (pendingFallback and pendingFallback.resultID) or nil
    local function MatchesJoinTarget(ref)
        if type(ref) ~= "table" then return false end
        if resolvedResultID and ref.resultID and resolvedResultID == ref.resultID then return true end
        if meta.mapID and ref.mapID and meta.mapID == ref.mapID then return true end
        if meta.activityID and ref.activityID and meta.activityID == ref.activityID then return true end
        if meta.dungeonName and ref.dungeonName and meta.dungeonName == ref.dungeonName then return true end
        return false
    end
    local isRecentSameJoin = (self._lastJoinToastTime ~= nil)
        and ((now - self._lastJoinToastTime) < 5.0)
        and (
            MatchesJoinTarget(self._lastJoinToastMeta)
            or (cur and not cur.isPreview and MatchesJoinTarget(cur))
        )
    if isRecentSameJoin then
        if cur and not cur.isPreview then
            if inGroup then
                cur.hasSeenInGroup = true
            end
            local titleUpgraded = false
            if meta.listingName and meta.listingName ~= ""
                and (meta.listingName ~= meta.dungeonName)
                and (not cur.listingName or cur.listingName == "" or cur.listingName == cur.dungeonName) then
                if cur.listingName ~= meta.listingName then
                    cur.listingName = meta.listingName
                    titleUpgraded = true
                end
            end
            if curMembers > (cur.lastMemberCount or 0) then
                self:UpdateTeleportToast(true)
            elseif titleUpgraded then
                self:UpdateTeleportToast(false)
            end
            return
        elseif self.teleportToastDismissedForGroup then
            return
        end
    end

    self._lastJoinToastTime = now
    self._lastJoinToastMeta = {
        resultID = resolvedResultID,
        mapID = meta.mapID,
        activityID = meta.activityID,
        dungeonName = meta.dungeonName,
    }
    self.teleportToastDismissedForGroup = false
    self.pendingTeleportToastHide = false
    self.activeTeleportToastData = {
        resultID = resolvedResultID,
        activityID = meta.activityID,
        mapID = meta.mapID,
        code = meta.code,
        dungeonName = meta.dungeonName,
        listingName = meta.listingName or meta.dungeonName,
        icon = meta.icon,
        spellID = meta.spellID,
        spellKnown = meta.spellKnown,
        numMembers = curMembers,
        lastMemberCount = curMembers,
        joinedAt = now,
        hasSeenInGroup = inGroup,
    }

    self:UpdateTeleportToast(false, true)
end

function DynamicGroup:HandleApplicationStatusUpdated(searchResultID, newStatus, oldStatus, groupName)
    if IsSecretValue(newStatus) or type(newStatus) ~= "string" then return end
    local safeResultID = (not IsSecretValue(searchResultID) and type(searchResultID) == "number" and searchResultID > 0) and searchResultID or nil

    if newStatus == "declined" or newStatus == "invitedeclined" then
        if safeResultID then
            declinedResultIDs[safeResultID] = true
            if recentPendingInviteMeta and recentPendingInviteMeta.resultID == safeResultID then
                recentPendingInviteMeta = nil
            end
            local sp = _G.LFGListFrame and _G.LFGListFrame.SearchPanel
            if sp and sp:IsShown() and sp.ScrollBox and type(sp.ScrollBox.ForEachFrame) == "function" and not (InCombatLockdown and InCombatLockdown()) then
                pcall(sp.ScrollBox.ForEachFrame, sp.ScrollBox, OnLFGListSearchEntryUpdate)
            end
        end
        return
    end
    if newStatus == "cancelled" or newStatus == "canceled" or newStatus == "timedout" or newStatus == "inviteexpired" or newStatus == "failed" then
        if safeResultID and recentPendingInviteMeta and recentPendingInviteMeta.resultID == safeResultID then
            recentPendingInviteMeta = nil
        end
        return
    end
    if newStatus == "applied" or newStatus == "invited" then
        if safeResultID then
            pcall(InspectSearchResult, safeResultID)
            CacheSearchResultDungeonMeta(safeResultID, nil, groupName, newStatus == "invited")
        end
        return
    end
    if newStatus ~= "inviteaccepted" then return end

    self:TriggerJoinerTeleportToast(safeResultID, groupName, "APPLICATION_STATUS")
end

function DynamicGroup:HandleJoinedLFGGroup(searchResultID, groupName)
    local safeResultID = (not IsSecretValue(searchResultID) and type(searchResultID) == "number" and searchResultID > 0) and searchResultID or nil
    self:TriggerJoinerTeleportToast(safeResultID, groupName, "JOINED_GROUP")
end

function DynamicGroup:TriggerTeleportToastPreview(mode)
    if IsYieldingSharedHooks() then
        PrintMsg("DynamicGroup is currently yielding to another LFG addon.")
        return
    end
    local slots = GetSeasonDungeonSlots(false)
    local chosenSlot = nil
    for _, slot in ipairs(slots) do
        if slot.spellKnown then
            chosenSlot = slot
            break
        end
    end
    if not chosenSlot then
        chosenSlot = slots[1]
    end

    local isFull = (mode == "FULL")
    local count = isFull and 5 or 3
    self.pendingTeleportToastHide = false
    self.activeTeleportToastData = {
        isPreview = true,
        previewCount = count,
        mapID = chosenSlot and chosenSlot.mapID or nil,
        code = chosenSlot and chosenSlot.code or "M+",
        dungeonName = chosenSlot and chosenSlot.name or "Midnight Season 2 Dungeon",
        listingName = "+12 Midnight Season 2 Dungeon",
        icon = chosenSlot and chosenSlot.icon or 136095,
        spellID = chosenSlot and chosenSlot.spellID or 0,
        spellKnown = (chosenSlot and chosenSlot.spellKnown) and true or false,
        lastMemberCount = count,
    }

    self:UpdateTeleportToast(false, true)
end

function DynamicGroup:CycleTeleportToastPreview()
    local cur = self.activeTeleportToastData
    local isShowingPreview = cur and cur.isPreview and self.teleportToast and self.teleportToast:IsShown()
    if not isShowingPreview then
        self:TriggerTeleportToastPreview("JOIN")
        PrintMsg("Showing teleport toast preview (3/5 joined).")
    elseif (cur.previewCount or 3) < 5 then
        self:TriggerTeleportToastPreview("FULL")
        PrintMsg("Advancing teleport toast preview to Group Full (5/5).")
    else
        self:HideTeleportToast()
        PrintMsg("Teleport toast preview dismissed.")
    end
end

function DynamicGroup:ToggleTestApplyPreview()
    if InCombatLockdown and InCombatLockdown() then
        PrintMsg("Cannot toggle /dg testapply preview during combat.")
        return
    end
    local sp = _G.LFGListFrame and _G.LFGListFrame.SearchPanel
    if not sp or not sp:IsShown() or not sp.ScrollBox or type(sp.ScrollBox.ForEachFrame) ~= "function" then
        self._testApplyActive = false
        self._testApplyMode = nil
        self._testApplyResultID = nil
        PrintMsg("Open Group Finder -> Premade Groups with at least one visible listing to use /dg testapply.")
        return
    end

    if not self._testApplyActive or not self._testApplyMode then
        local firstEntry = nil
        local firstResultID = nil
        pcall(sp.ScrollBox.ForEachFrame, sp.ScrollBox, function(entry)
            if not firstEntry and entry and entry:IsShown() then
                local rID = entry.resultID or ResolveLiveResultID(entry)
                if rID then
                    firstEntry = entry
                    firstResultID = rID
                end
            end
        end)
        if not firstEntry or not firstResultID then
            self._testApplyActive = false
            self._testApplyMode = nil
            self._testApplyResultID = nil
            PrintMsg("Open Group Finder -> Premade Groups with at least one visible listing to use /dg testapply.")
            return
        end
        self._testApplyActive = true
        self._testApplyMode = "PENDING"
        self._testApplyResultID = firstResultID
        pcall(sp.ScrollBox.ForEachFrame, sp.ScrollBox, OnLFGListSearchEntryUpdate)
        PrintMsg("Simulated Pending preview ON (close button + 4:59 badge) on the first visible group (/dg testapply again for Cancelled preview).")
    elseif self._testApplyMode == "PENDING" then
        self._testApplyActive = true
        self._testApplyMode = "CANCELED"
        pcall(sp.ScrollBox.ForEachFrame, sp.ScrollBox, OnLFGListSearchEntryUpdate)
        PrintMsg("Simulated Cancelled preview ON (Cancelled badge + dimmed row) on the first visible group (/dg testapply again to clear).")
    else
        self._testApplyActive = false
        self._testApplyMode = nil
        self._testApplyResultID = nil
        pcall(sp.ScrollBox.ForEachFrame, sp.ScrollBox, OnLFGListSearchEntryUpdate)
        PrintMsg("Simulated applied state cleared.")
    end
end

function DynamicGroup:UpdateLFGMiniBar()
    local bar = self.lfgMiniBar
    if not bar then return end
    if IsYieldingSharedHooks() then
        CloseActiveDropdown()
        if not IsPlayerInCombat() then
            bar:Hide()
            self.pendingMiniBarUpdate = false
        else
            self.pendingMiniBarUpdate = true
        end
        self:UpdatePortalBar()
        return
    elseif not bar:IsShown() then
        if not IsPlayerInCombat() then
            bar:Show()
            self.pendingMiniBarUpdate = false
        else
            self.pendingMiniBarUpdate = true
        end
    end
    local db = EnsureDB()
    local ar, ag, ab = GetSuiteAccent()
    bar:SetBackdropBorderColor(ar, ag, ab, 0.45)

    local activeCount, totalCount = self:GetActiveRegionCount()
    if bar.regionBtn and bar.regionBtn.label then
        bar.regionBtn.label:SetText(string.format("Reg (%d/%d)", activeCount, totalCount))
    end
    if bar.scoreBtn and bar.scoreBtn.label then
        bar.scoreBtn.label:SetText(string.format("IO: %d+", tonumber(db.minLeaderScore) or 0))
    end

    if bar.roleBtn and bar.roleBtn.RefreshFilterBtnStyle then
        bar.roleBtn:RefreshFilterBtnStyle()
    end
    if bar.oneClickBtn and bar.oneClickBtn.RefreshOneClickStyle then
        bar.oneClickBtn:RefreshOneClickStyle()
    end
    if bar.cogBtn and bar.cogBtn.icon then
        bar.cogBtn.icon:SetVertexColor(ar, ag, ab, 0.92)
    end
    if activeRegionPopover and activeRegionPopover:IsShown() and activeRegionPopover.RefreshRows then
        activeRegionPopover:RefreshRows()
    end
    if activeFilterPopover and activeFilterPopover:IsShown() and activeFilterPopover.RefreshRows then
        activeFilterPopover:RefreshRows()
    end
    self:UpdatePortalBar()
end

function DynamicGroup:RefreshLFGResults()
    SuppressEUIGroupFinderIfNeeded()
    self:UpdateLFGMiniBar()
    if _G.LFGListFrame and _G.LFGListFrame.SearchPanel and _G.LFGListFrame.SearchPanel:IsShown() then
        local sp = _G.LFGListFrame.SearchPanel
        local pState = GetPanelState(sp)
        pState.needsInitialSort = true
        FilterAndSortSearchPanelResults(sp, true)
        -- Never invoke LFGListSearchPanel_UpdateResults(sp) directly from addon code;
        -- refresh our own visual overlays/dimming via ScrollBox:ForEachFrame instead.
        SyncScrollBoxToFilteredResults(sp)
    end
end

-- ============================================================================
-- 5. ENGINE 3: SIGN-UP, AUTO-ROLE, REMEMBER SEARCH & SAFE AUTO-REFRESH TICKER
-- ============================================================================

local isUpdatingDialogValidState = false

OnLFGListApplicationDialogUpdateRoles = function(dialog)
    if not dialog or isUpdatingDialogValidState or IsYieldingSharedHooks() or IsPlayerInCombat() then return end
    local db = EnsureDB()
    if not db.autoSelectRole then return end
    local okSp, spec = pcall(SafeGetSpecialization)
    if not okSp or not spec or IsSecretValue(spec) then return end
    local okR, role = pcall(SafeGetSpecializationRole, spec)
    if not okR or type(role) ~= "string" or IsSecretValue(role) or role == "" then return end

    local roleBtn = (role == "TANK" and dialog.TankButton)
        or (role == "HEALER" and dialog.HealerButton)
        or (role == "DAMAGER" and dialog.DamagerButton)
        or nil
    if roleBtn and roleBtn.CheckButton then
        local okShown, shown = pcall(roleBtn.IsShown, roleBtn)
        if okShown and not IsSecretValue(shown) and shown then
            local alreadyChecked = false
            if type(roleBtn.CheckButton.GetChecked) == "function" then
                local okChk, rawChk = pcall(roleBtn.CheckButton.GetChecked, roleBtn.CheckButton)
                if okChk and not IsSecretValue(rawChk) and rawChk == true then
                    alreadyChecked = true
                end
            end
            if not alreadyChecked then
                pcall(roleBtn.CheckButton.SetChecked, roleBtn.CheckButton, true)
            end
            local needValidUpdate = (not alreadyChecked)
            if not needValidUpdate and dialog.SignUpButton and type(dialog.SignUpButton.IsEnabled) == "function" then
                local okEn, isEn = pcall(dialog.SignUpButton.IsEnabled, dialog.SignUpButton)
                if okEn and not IsSecretValue(isEn) and isEn == false then
                    needValidUpdate = true
                end
            end
            if needValidUpdate then
                if type(_G.LFGListApplicationDialog_UpdateValidState) == "function" then
                    isUpdatingDialogValidState = true
                    pcall(_G.LFGListApplicationDialog_UpdateValidState, dialog)
                    isUpdatingDialogValidState = false
                elseif type(dialog.UpdateValidState) == "function" then
                    isUpdatingDialogValidState = true
                    pcall(dialog.UpdateValidState, dialog)
                    isUpdatingDialogValidState = false
                end
            end
        end
    end
end

local function BuildSignUpNoteString()
    local db = EnsureDB()
    local parts = {}

    if db.appendIlvlToNote then
        local eqIlvl = 0
        if type(GetAverageItemLevel) == "function" then
            local okIlvl, _, equipped = pcall(GetAverageItemLevel)
            if okIlvl and not IsSecretValue(equipped) and tonumber(equipped) then
                eqIlvl = math.floor(tonumber(equipped) or 0)
            end
        end
        local specName = ""
        local okSp, spec = pcall(SafeGetSpecialization)
        if okSp and spec and not IsSecretValue(spec) then
            local okSI, _, sName = pcall(SafeGetSpecializationInfo, spec)
            if okSI and type(sName) == "string" and not IsSecretValue(sName) then
                specName = sName
            end
        end
        local classLoc = ""
        if type(UnitClass) == "function" then
            local okCls, cLoc = pcall(UnitClass, "player")
            if okCls and type(cLoc) == "string" and not IsSecretValue(cLoc) then
                classLoc = cLoc
            end
        end
        if eqIlvl > 0 then
            parts[#parts + 1] = string.format("[%d %s %s]", eqIlvl, specName, classLoc):gsub("%s+", " ")
        end
    end

    if type(db.persistentNote) == "string" and not IsSecretValue(db.persistentNote) and db.persistentNote ~= "" then
        parts[#parts + 1] = db.persistentNote
    end

    return table.concat(parts, " ")
end

local STRATA_RANK = {
    BACKGROUND = 1,
    LOW = 2,
    MEDIUM = 3,
    HIGH = 4,
    DIALOG = 5,
    FULLSCREEN = 6,
    FULLSCREEN_DIALOG = 7,
    TOOLTIP = 8,
}

local function EnsureDialogAbovePVEFrame(dialog)
    if not dialog or IsPlayerInCombat() then return end
    local targetStrata = "DIALOG"
    local pve = _G.PVEFrame
    local pveStrata = nil
    if pve and type(pve.GetFrameStrata) == "function" then
        local okPS, rawPS = pcall(pve.GetFrameStrata, pve)
        if okPS and not IsSecretValue(rawPS) and type(rawPS) == "string" and STRATA_RANK[rawPS] then
            pveStrata = rawPS
            if STRATA_RANK[pveStrata] > STRATA_RANK[targetStrata] then
                targetStrata = pveStrata
            end
        end
    end
    if type(dialog.SetFrameStrata) == "function" then
        local okS, curStrata = pcall(dialog.GetFrameStrata, dialog)
        if not okS or IsSecretValue(curStrata) or type(curStrata) ~= "string"
            or (STRATA_RANK[curStrata] or 0) < STRATA_RANK[targetStrata] then
            pcall(dialog.SetFrameStrata, dialog, targetStrata)
            curStrata = targetStrata
        else
            targetStrata = curStrata
        end
    end
    if pve and pveStrata == targetStrata
        and type(pve.GetFrameLevel) == "function"
        and type(dialog.GetFrameLevel) == "function" and type(dialog.SetFrameLevel) == "function" then
        local okPL, pveLvl = pcall(pve.GetFrameLevel, pve)
        local okDL, dlgLvl = pcall(dialog.GetFrameLevel, dialog)
        if okPL and not IsSecretValue(pveLvl) and type(pveLvl) == "number" then
            local curDL = (okDL and not IsSecretValue(dlgLvl) and type(dlgLvl) == "number") and dlgLvl or 0
            if curDL <= pveLvl then
                pcall(dialog.SetFrameLevel, dialog, pveLvl + 20)
            end
        end
    end
    if type(dialog.Raise) == "function" then
        pcall(dialog.Raise, dialog)
    end
end

SnapDialogSignUpUnderCursor = function(dialog)
    if not dialog or not dialog.SignUpButton or not UIParent then return end
    if InCombatLockdown and InCombatLockdown() then return end
    EnsureDialogAbovePVEFrame(dialog)

    local okDS, dScale = pcall(dialog.GetEffectiveScale, dialog)
    dScale = (okDS and not IsSecretValue(dScale) and type(dScale) == "number" and dScale > 0) and dScale or 1
    local btn = dialog.SignUpButton
    local okBS, bScale = pcall(btn.GetEffectiveScale, btn)
    bScale = (okBS and not IsSecretValue(bScale) and type(bScale) == "number" and bScale > 0) and bScale or dScale
    local okUS, uScale = pcall(UIParent.GetEffectiveScale, UIParent)
    uScale = (okUS and not IsSecretValue(uScale) and type(uScale) == "number" and uScale > 0) and uScale or 1

    local cxRaw, cyRaw = GetCursorPosition()
    if IsSecretValue(cxRaw) or IsSecretValue(cyRaw) or type(cxRaw) ~= "number" or type(cyRaw) ~= "number" then
        return
    end
    local cx, cy = cxRaw / dScale, cyRaw / dScale

    -- Position the dialog so its SignUpButton sits directly under the user's cursor while staying on-screen
    local okDC, dCenterX, dCenterY = pcall(dialog.GetCenter, dialog)
    local okBC, bCenterX, bCenterY = pcall(btn.GetCenter, btn)
    if okDC and okBC
        and not IsSecretValue(dCenterX) and not IsSecretValue(dCenterY)
        and not IsSecretValue(bCenterX) and not IsSecretValue(bCenterY)
        and type(dCenterX) == "number" and type(dCenterY) == "number"
        and type(bCenterX) == "number" and type(bCenterY) == "number" then
        local bX = (bCenterX * bScale) / dScale
        local bY = (bCenterY * bScale) / dScale
        local targetX = cx + (dCenterX - bX)
        local targetY = cy + (dCenterY - bY)

        local okUW, rawUW = pcall(UIParent.GetWidth, UIParent)
        local okUH, rawUH = pcall(UIParent.GetHeight, UIParent)
        if okUW and okUH and not IsSecretValue(rawUW) and not IsSecretValue(rawUH)
            and type(rawUW) == "number" and type(rawUH) == "number" and rawUW >= 640 and rawUH >= 480 then
            local uiW = (rawUW * uScale) / dScale
            local uiH = (rawUH * uScale) / dScale
            local okDW, dW = pcall(dialog.GetWidth, dialog)
            local okDH, dH = pcall(dialog.GetHeight, dialog)
            local halfW = ((okDW and not IsSecretValue(dW) and type(dW) == "number" and dW > 0) and dW or 306) * 0.5
            local halfH = ((okDH and not IsSecretValue(dH) and type(dH) == "number" and dH > 0) and dH or 210) * 0.5
            if uiW > (halfW * 2) then
                targetX = math.max(halfW, math.min(uiW - halfW, targetX))
            end
            if uiH > (halfH * 2) then
                targetY = math.max(halfH, math.min(uiH - halfH, targetY))
            end
        end

        pcall(dialog.ClearAllPoints, dialog)
        pcall(dialog.SetPoint, dialog, "CENTER", UIParent, "BOTTOMLEFT", targetX, targetY)
        _dgDialogState[dialog] = true
    end
end

local function OnLFGListApplicationDialogOnShow(dialog)
    if not dialog or IsYieldingSharedHooks() then return end
    local db = EnsureDB()

    EnsureDialogAbovePVEFrame(dialog)
    OnLFGListApplicationDialogUpdateRoles(dialog)

    if db.autoFillNote and not IsPlayerInCombat() and dialog.Description and not dialog.Description.securityDisableSetText then
        local editBox = dialog.Description.EditBox or (dialog.Description.GetEditBox and dialog.Description:GetEditBox()) or dialog.Description
        if editBox and editBox.SetText and not editBox.securityDisableSetText then
            local okText, curText = pcall(editBox.GetText, editBox)
            if okText and (not curText or (not IsSecretValue(curText) and curText == "")) then
                local note = BuildSignUpNoteString()
                if note and note ~= "" then
                    pcall(editBox.SetText, editBox, note)
                end
            end
        end
    end

    if not isPerformingAutoSignUp and _dgDialogState[dialog] then
        -- Restore standard center position for manual Sign Up clicks, modifier bypass, or when 1-Click is off
        if not InCombatLockdown or not InCombatLockdown() then
            pcall(dialog.ClearAllPoints, dialog)
            pcall(dialog.SetPoint, dialog, "CENTER", UIParent, "CENTER", 0, 100)
            _dgDialogState[dialog] = nil
        end
    end
end
function DynamicGroup:UpdateAutoRefreshTicker()
    if self.refreshTicker then
        self.refreshTicker:Cancel()
        self.refreshTicker = nil
    end

    if IsModuleDisabledInSuite("DynamicGroup") then return end

    local db = EnsureDB()
    local interval = tonumber(db.autoRefreshInterval) or 0
    if interval <= 0 then return end

    self.refreshTicker = C_Timer.NewTicker(interval, function()
        if InCombatLockdown and InCombatLockdown() then return end
        local sp = _G.LFGListFrame and _G.LFGListFrame.SearchPanel
        if not sp or not sp:IsShown() then return end
        if _G.LFGListApplicationDialog and _G.LFGListApplicationDialog:IsShown() then return end
        if sp.SearchBox and sp.SearchBox.HasFocus and sp.SearchBox:HasFocus() then return end
        if sp.RefreshButton and sp.RefreshButton:IsEnabled() and type(_G.LFGListSearchPanel_DoSearch) == "function" then
            pcall(_G.LFGListSearchPanel_DoSearch, sp)
        end
    end)
end

local function OnLFGSearchEntryClick(entry, button)
    if button ~= nil and (IsSecretValue(button) or button ~= "LeftButton") then return end
    local db = EnsureDB()
    if not db.oneClickSignUp then return end
    -- Holding Shift/Alt/Ctrl passes through to PerformLFGSignUp with wantQuickSnap=false
    -- so the Sign-Up dialog opens normally at its centred position for manual role/note editing.
    PerformLFGSignUp(entry, false, nil)
end

local function ExtractCreateOrUpdateListingArgs(a1, a2)
    local activityID, listingName = nil, nil
    if type(a1) == "table" and not IsSecretValue(a1) then
        activityID, listingName = ExtractActivityAndNameFromInfo(a1)
    elseif type(a1) == "number" and not IsSecretValue(a1) and a1 > 0 then
        activityID = a1
        if type(a2) == "string" and not IsSecretValue(a2) and a2 ~= "" then
            listingName = a2
        end
    end
    -- Prefer EntryCreation.Name before GetActiveEntryInfo because GetActiveEntryInfo still holds the prior listing pre-ack
    if not listingName and _G.LFGListFrame and _G.LFGListFrame.EntryCreation and _G.LFGListFrame.EntryCreation.Name then
        local nameBox = _G.LFGListFrame.EntryCreation.Name
        if type(nameBox.GetText) == "function" then
            local okN, rawN = pcall(nameBox.GetText, nameBox)
            if okN and type(rawN) == "string" and not IsSecretValue(rawN) and rawN ~= "" then
                listingName = rawN
            end
        end
    end
    if (not activityID or not listingName) and C_LFGList and type(C_LFGList.GetActiveEntryInfo) == "function" then
        local okE, eInfo = pcall(C_LFGList.GetActiveEntryInfo)
        if okE and type(eInfo) == "table" and not IsSecretValue(eInfo) then
            local eAct, eName = ExtractActivityAndNameFromInfo(eInfo)
            if not activityID and eAct then activityID = eAct end
            if not listingName and eName and (not activityID or not eAct or eAct == activityID) then
                listingName = eName
            end
        end
    end
    return activityID, listingName
end

local function OnLFGListCreateOrUpdateListing(a1, a2)
    if IsModuleDisabledInSuite("DynamicGroup") or IsYieldingSharedHooks() then return end
    local activityID, listingName = ExtractCreateOrUpdateListingArgs(a1, a2)
    if not activityID and not listingName then return end
    local now = (type(_G.GetTime) == "function" and _G.GetTime()) or 0
    local prevActiveActivityID = DynamicGroup.lastActiveListingActivityID
    local prevMeta = DynamicGroup.lastHostedDungeonMeta
    local requireDungeon = (activityID ~= nil)
    local meta = DynamicGroup:ResolveDungeonTeleportMetadata(activityID, listingName, requireDungeon)
    local isNewListing = (not DynamicGroup.wasHostingListing)
        or (activityID and prevActiveActivityID and activityID ~= prevActiveActivityID)
        or (meta and prevMeta and meta.mapID and prevMeta.mapID and meta.mapID ~= prevMeta.mapID)
        or (meta and prevMeta and meta.dungeonName and prevMeta.dungeonName and meta.dungeonName ~= prevMeta.dungeonName)
    if meta then
        DynamicGroup.wasHostingListing = true
        DynamicGroup._lastCreateListingTime = now
        if activityID and prevActiveActivityID and activityID ~= prevActiveActivityID then
            DynamicGroup._preUpdateListingActivityID = prevActiveActivityID
        else
            DynamicGroup._preUpdateListingActivityID = nil
        end
        if activityID then
            DynamicGroup.lastActiveListingActivityID = activityID
        end
        DynamicGroup.lastHostedDungeonMeta = meta
        if isNewListing then
            DynamicGroup.teleportToastDismissedForGroup = false
        end
        if SafeIsInGroup() then
            DynamicGroup:CheckHostedListingTeleportToast(meta)
        end
    elseif activityID then
        DynamicGroup.wasHostingListing = true
        DynamicGroup._lastCreateListingTime = now
        DynamicGroup._preUpdateListingActivityID = (prevActiveActivityID and activityID ~= prevActiveActivityID) and prevActiveActivityID or nil
        DynamicGroup.lastActiveListingActivityID = activityID
        DynamicGroup.lastHostedDungeonMeta = nil
        if DynamicGroup.activeTeleportToastData and not DynamicGroup.activeTeleportToastData.isPreview then
            DynamicGroup:HideTeleportToast(false)
        end
    end
end

function DynamicGroup:InstallLFGHooks()
    SuppressEUIGroupFinderIfNeeded()
    self._lfgHooks = self._lfgHooks or {}
    local hk = self._lfgHooks

    if not hk.entryUpdate and type(_G.LFGListSearchEntry_Update) == "function" then
        hk.entryUpdate = true
        hooksecurefunc("LFGListSearchEntry_Update", OnLFGListSearchEntryUpdate)
    end
    if not hk.panelUpdateList and type(_G.LFGListSearchPanel_UpdateResultList) == "function" then
        hk.panelUpdateList = true
        hooksecurefunc("LFGListSearchPanel_UpdateResultList", OnLFGListSearchPanelUpdateResultList)
    end
    if not hk.panelUpdateResults and type(_G.LFGListSearchPanel_UpdateResults) == "function" then
        hk.panelUpdateResults = true
        hooksecurefunc("LFGListSearchPanel_UpdateResults", function(panel)
            if not panel then return end
            if InCombatLockdown and InCombatLockdown() then return end
            SyncScrollBoxToFilteredResults(panel)
        end)
    end
    if not hk.doSearch and type(_G.LFGListSearchPanel_DoSearch) == "function" then
        hk.doSearch = true
        hooksecurefunc("LFGListSearchPanel_DoSearch", function(sp)
            lastSearchTimestamp = (type(_G.GetTime) == "function" and _G.GetTime()) or nil
            DynamicGroup:InvalidateSearchResultCache()
            wipe(declinedResultIDs)
            DynamicGroup._testApplyActive = false
            DynamicGroup._testApplyMode = nil
            DynamicGroup._testApplyResultID = nil
            if sp then
                local pState = GetPanelState(sp)
                pState.needsInitialSort = true
                pState.orderedResults = nil
                pState.rawResults = nil
                local db = EnsureDB()
                if db.rememberSearchText and sp.SearchBox and sp.SearchBox.GetText then
                    local okT, txt = pcall(sp.SearchBox.GetText, sp.SearchBox)
                    if okT and type(txt) == "string" and not IsSecretValue(txt) then
                        db.lastSearchText = txt
                    end
                end
            end
        end)
    end
    if not hk.setCategory and type(_G.LFGListSearchPanel_SetCategory) == "function" then
        hk.setCategory = true
        hooksecurefunc("LFGListSearchPanel_SetCategory", function(sp)
            DynamicGroup:InvalidateSearchResultCache()
            wipe(declinedResultIDs)
            if sp then
                local pState = GetPanelState(sp)
                pState.needsInitialSort = true
                pState.orderedResults = nil
                pState.rawResults = nil
                local db = EnsureDB()
                if db.rememberSearchText and db.lastSearchText and db.lastSearchText ~= "" and sp.SearchBox and sp.SearchBox.SetText and not sp.SearchBox.securityDisableSetText then
                    local okCur, cur = pcall(sp.SearchBox.GetText, sp.SearchBox)
                    if okCur and (not cur or (not IsSecretValue(cur) and cur == "")) then
                        pcall(sp.SearchBox.SetText, sp.SearchBox, db.lastSearchText)
                    end
                end
            end
        end)
    end
    if not hk.clearPanel and type(_G.LFGListSearchPanel_Clear) == "function" then
        hk.clearPanel = true
        hooksecurefunc("LFGListSearchPanel_Clear", function(sp)
            DynamicGroup:InvalidateSearchResultCache()
            wipe(declinedResultIDs)
            if sp then
                local pState = GetPanelState(sp)
                pState.needsInitialSort = true
                pState.orderedResults = nil
                pState.rawResults = nil
            end
        end)
    end
    local function OnLFGSearchEntryOnEnter(selfEntry)
        if not selfEntry then return end
        -- Zero work unless the Premade Group Finder search panel is actually open.
        local lfgFrame = _G.LFGListFrame
        local sp = lfgFrame and lfgFrame.SearchPanel
        if not sp or not sp:IsShown() then return end
        if IsPlayerInCombat() or IsYieldingSharedHooks() then return end
        local rID = (not IsSecretValue(selfEntry.resultID) and type(selfEntry.resultID) == "number" and selfEntry.resultID) or ResolveLiveResultID(selfEntry)
        -- Cache hit: this row was already confirmed live this search cycle, so no C_LFGList query.
        if type(rID) == "number" and (searchCache.valid[rID] or searchCache.meta[rID]) then return end
        if not IsValidSearchResultID(rID) then
            if _G.GameTooltip and (not _G.GameTooltip.IsForbidden or not _G.GameTooltip:IsForbidden()) and _G.GameTooltip.IsOwned and _G.GameTooltip:IsOwned(selfEntry) then
                _G.GameTooltip:Hide()
            end
            if ScheduleAsyncResultRefilter then
                ScheduleAsyncResultRefilter()
            end
        end
    end
    if not hk.entryEnterGlobal and type(_G.LFGListSearchEntry_OnEnter) == "function" then
        hk.entryEnterGlobal = true
        hooksecurefunc("LFGListSearchEntry_OnEnter", OnLFGSearchEntryOnEnter)
    end
    if not hk.entryEnterMixin and type(_G.LFGListSearchEntryMixin) == "table" and type(_G.LFGListSearchEntryMixin.OnEnter) == "function" then
        hk.entryEnterMixin = true
        hooksecurefunc(_G.LFGListSearchEntryMixin, "OnEnter", OnLFGSearchEntryOnEnter)
    end
    if not hk.entryClickGlobal and type(_G.LFGListSearchEntry_OnClick) == "function" then
        hk.entryClickGlobal = true
        hooksecurefunc("LFGListSearchEntry_OnClick", OnLFGSearchEntryClick)
    end
    if not hk.entryClickMixin and type(_G.LFGListSearchEntryMixin) == "table" and type(_G.LFGListSearchEntryMixin.OnClick) == "function" then
        hk.entryClickMixin = true
        hooksecurefunc(_G.LFGListSearchEntryMixin, "OnClick", OnLFGSearchEntryClick)
    end
    if not hk.tooltip and type(_G.LFGListUtil_SetSearchEntryTooltip) == "function" then
        hk.tooltip = true
        hooksecurefunc("LFGListUtil_SetSearchEntryTooltip", function(tooltip, resultID)
            if not tooltip or IsSecretValue(tooltip) or not resultID or IsSecretValue(resultID) then return end
            local db = DynamicGroup:GetHoverDB()
            if not db.lfgFilterEnabled then return end
            if IsYieldingSharedHooks() then return end
            if type(tooltip.IsForbidden) == "function" then
                local okF, isForb = pcall(tooltip.IsForbidden, tooltip)
                if not okF or IsSecretValue(isForb) or isForb == true then return end
            end
            -- Cached per search cycle: a repeat hover on the same row never touches C_LFGList again.
            local meta = InspectSearchResult(resultID)
            if not meta then return end

            local tip = meta.tip
            if not tip then
                tip = {}
                local safeRegionKey = SafeReadableString(meta.regionKey)
                if safeRegionKey and safeRegionKey ~= "PENDING" then
                    local regMeta = REGION_META[safeRegionKey] or REGION_META.UNKNOWN
                    local rc = GetRegionColor(safeRegionKey)
                    local safeRealm = SafeReadableString(meta.realmName)
                    local realmSuffix = (safeRealm and safeRealm ~= "") and (" (" .. safeRealm .. ")") or ""
                    tip.regionText = FormatRegionTag(safeRegionKey, regMeta.badge) .. " |c" .. rc.hex .. regMeta.pillLabel .. "|r" .. realmSuffix
                    tip.regionR, tip.regionG, tip.regionB = rc.r, rc.g, rc.b
                end

                local utilParts = {}
                if meta.hasLust then
                    utilParts[#utilParts + 1] = "|cFF38BDF8Bloodlust / Heroism|r"
                end
                if meta.hasCR then
                    utilParts[#utilParts + 1] = "|cFF34D399Battle Rez|r"
                end
                tip.utilText = (#utilParts > 0) and table.concat(utilParts, " + ") or "|cFF94A3B8None|r"

                if meta.challengeMapID then
                    local best = searchCache.best[meta.challengeMapID]
                    if not best then
                        local bestLevel, bestScore, isTimed = GetPlayerBestForDungeon(meta.challengeMapID)
                        best = { bestLevel, bestScore, isTimed }
                        searchCache.best[meta.challengeMapID] = best
                    end
                    if best[1] > 0 then
                        local timedLabel = best[3] and "Timed" or "Over Time"
                        local scoreSuffix = (best[2] > 0) and (" (Score: " .. tostring(best[2]) .. ")") or ""
                        tip.bestText = string.format("|cFF22C55E+%d (%s)|r%s", best[1], timedLabel, scoreSuffix)
                    else
                        tip.bestText = "|cFF94A3B8No timed key recorded|r"
                    end
                end

                if meta.numMembers and meta.numMembers > 0 then
                    local _, _, _, accHex = GetSuiteAccent()
                    tip.classText = meta.hasPlayerClass and ("|c" .. accHex .. "Yes|r") or "|cFF34D399No|r"
                end
                meta.tip = tip
            end

            if tip.regionText then
                tooltip:AddDoubleLine("Datacentre Region:", tip.regionText, 0.64, 0.70, 0.78, tip.regionR, tip.regionG, tip.regionB)
            end
            tooltip:AddDoubleLine("Party Utility:", tip.utilText, 0.64, 0.70, 0.78, 1, 1, 1)
            if tip.bestText then
                tooltip:AddDoubleLine("Your Dungeon Best:", tip.bestText, 0.64, 0.70, 0.78, 1, 1, 1)
            end
            if tip.classText then
                tooltip:AddDoubleLine("Your Class in Group:", tip.classText, 0.64, 0.70, 0.78, 1, 1, 1)
            end

            tooltip:Show()
        end)
    end
    if not hk.applyToGroup and C_LFGList and type(C_LFGList.ApplyToGroup) == "function" then
        local okH = pcall(hooksecurefunc, C_LFGList, "ApplyToGroup", function(searchResultID)
            if IsModuleDisabledInSuite("DynamicGroup") or IsYieldingSharedHooks() then return end
            if IsSecretValue(searchResultID) or type(searchResultID) ~= "number" or searchResultID <= 0 then return end
            CacheSearchResultDungeonMeta(searchResultID, nil, nil, false)
        end)
        if okH then hk.applyToGroup = true end
    end
    if not hk.inviteDialogShow and type(_G.LFGListInviteDialog_Show) == "function" then
        hk.inviteDialogShow = true
        hooksecurefunc("LFGListInviteDialog_Show", function(a1, a2)
            if IsModuleDisabledInSuite("DynamicGroup") or IsYieldingSharedHooks() then return end
            local dlg = (not IsSecretValue(a1) and type(a1) == "table") and a1 or _G.LFGListInviteDialog
            local rID = nil
            if not IsSecretValue(a2) and type(a2) == "number" and a2 > 0 then
                rID = a2
            elseif not IsSecretValue(a1) and type(a1) == "number" and a1 > 0 then
                rID = a1
            elseif not IsSecretValue(dlg) and type(dlg) == "table" and not IsSecretValue(dlg.resultID) and type(dlg.resultID) == "number" and dlg.resultID > 0 then
                rID = dlg.resultID
            end
            local groupNameText, activityNameText = nil, nil
            if not IsSecretValue(dlg) and type(dlg) == "table" then
                if dlg.GroupName and type(dlg.GroupName.GetText) == "function" then
                    local okG, gn = pcall(dlg.GroupName.GetText, dlg.GroupName)
                    local safeGN = okG and SafeReadableString(gn) or nil
                    if safeGN and safeGN ~= "" then
                        groupNameText = safeGN
                    end
                end
                if dlg.ActivityName and type(dlg.ActivityName.GetText) == "function" then
                    local okA, an = pcall(dlg.ActivityName.GetText, dlg.ActivityName)
                    local safeAN = okA and SafeReadableString(an) or nil
                    if safeAN and safeAN ~= "" then
                        activityNameText = safeAN
                    end
                end
            end
            if rID then
                CacheSearchResultDungeonMeta(rID, nil, groupNameText, true, activityNameText)
            elseif activityNameText or groupNameText then
                local resolvedFromAct = false
                local meta = activityNameText and DynamicGroup:ResolveDungeonTeleportMetadata(nil, activityNameText, false) or nil
                if meta then
                    resolvedFromAct = true
                elseif groupNameText then
                    meta = DynamicGroup:ResolveDungeonTeleportMetadata(nil, groupNameText, false)
                end
                if meta then
                    local now = (type(_G.GetTime) == "function" and _G.GetTime()) or 0
                    local effListing = (groupNameText and groupNameText ~= "") and groupNameText
                        or (not resolvedFromAct and meta.listingName)
                        or meta.dungeonName
                    recentPendingInviteMeta = {
                        activityID = meta.activityID,
                        mapID = meta.mapID,
                        code = meta.code,
                        dungeonName = meta.dungeonName,
                        listingName = effListing,
                        name = effListing,
                        icon = meta.icon,
                        spellID = meta.spellID,
                        spellKnown = meta.spellKnown and true or false,
                        timestamp = now,
                    }
                elseif activityNameText then
                    -- New invite dialog for a non-dungeon activity (e.g. Raid or PvP Arena) clears any stale dungeon pending invite
                    recentPendingInviteMeta = nil
                end
            end
        end)
    end
    if not hk.acceptInvite and C_LFGList and type(C_LFGList.AcceptInvite) == "function" then
        local okH = pcall(hooksecurefunc, C_LFGList, "AcceptInvite", function(resultID)
            if IsModuleDisabledInSuite("DynamicGroup") or IsYieldingSharedHooks() then return end
            if IsSecretValue(resultID) or type(resultID) ~= "number" or resultID <= 0 then return end
            local entry = CacheSearchResultDungeonMeta(resultID, nil, nil, true)
            if entry then
                entry.acceptedAt = (type(_G.GetTime) == "function" and _G.GetTime()) or 0
            end
        end)
        if okH then hk.acceptInvite = true end
    end
    if not hk.createListing and C_LFGList and type(C_LFGList.CreateListing) == "function" then
        local okH = pcall(hooksecurefunc, C_LFGList, "CreateListing", OnLFGListCreateOrUpdateListing)
        if okH then hk.createListing = true end
    end
    if not hk.updateListing and C_LFGList and type(C_LFGList.UpdateListing) == "function" then
        local okH = pcall(hooksecurefunc, C_LFGList, "UpdateListing", OnLFGListCreateOrUpdateListing)
        if okH then hk.updateListing = true end
    end
    if not hk.saveAdvFilter and C_LFGList and type(C_LFGList.SaveAdvancedFilter) == "function" then
        hk.saveAdvFilter = true
        pcall(hooksecurefunc, C_LFGList, "SaveAdvancedFilter", function()
            if isSyncingAdvancedFilter or IsYieldingSharedHooks() then return end
            PullFiltersFromBlizzardAdvancedFilter()
            if DynamicGroup.UpdateLFGMiniBar then
                DynamicGroup:UpdateLFGMiniBar()
            end
            if DynamicGroup.RefreshLFGResults then
                DynamicGroup:RefreshLFGResults()
            end
            if DynamicGroup.RefreshConfigUI then
                DynamicGroup:RefreshConfigUI()
            end
        end)
    end
    if not hk.dialogUpdateRoles and type(_G.LFGListApplicationDialog_UpdateRoles) == "function" then
        hk.dialogUpdateRoles = true
        hooksecurefunc("LFGListApplicationDialog_UpdateRoles", OnLFGListApplicationDialogUpdateRoles)
    end
    if not hk.dialogUpdateRolesMixin and type(_G.LFGListApplicationDialogMixin) == "table" and type(_G.LFGListApplicationDialogMixin.UpdateRoles) == "function" then
        hk.dialogUpdateRolesMixin = true
        hooksecurefunc(_G.LFGListApplicationDialogMixin, "UpdateRoles", OnLFGListApplicationDialogUpdateRoles)
    end
    if not hk.dialogShowFunc and type(_G.LFGListApplicationDialog_Show) == "function" then
        hk.dialogShowFunc = true
        hooksecurefunc("LFGListApplicationDialog_Show", function(dialog)
            OnLFGListApplicationDialogOnShow(dialog or _G.LFGListApplicationDialog)
        end)
    end
    if not hk.dialogOnShow and _G.LFGListApplicationDialog and type(_G.LFGListApplicationDialog.Show) == "function" then
        hk.dialogOnShow = true
        hooksecurefunc(_G.LFGListApplicationDialog, "Show", OnLFGListApplicationDialogOnShow)
        if type(_G.LFGListApplicationDialog.SetShown) == "function" then
            hooksecurefunc(_G.LFGListApplicationDialog, "SetShown", function(selfDlg, shown)
                if not IsSecretValue(shown) and shown == true then
                    OnLFGListApplicationDialogOnShow(selfDlg)
                end
            end)
        end
    end
    if not hk.pveToggleRetry and type(_G.PVEFrame_ToggleFrame) == "function" then
        hk.pveToggleRetry = true
        hooksecurefunc("PVEFrame_ToggleFrame", function()
            if not IsModuleDisabledInSuite("DynamicGroup") then
                DynamicGroup:InstallLFGHooks()
            end
        end)
    end
    local function OnSearchPanelShown()
        SuppressEUIGroupFinderIfNeeded()
        if not DynamicGroup.lfgHooksInstalled
            or not hk.entryClickGlobal
            or not hk.entryClickMixin
            or not hk.dialogUpdateRoles
            or not hk.dialogUpdateRolesMixin
            or not hk.dialogShowFunc
            or not hk.dialogOnShow
            or not hk.applyToGroup
            or not hk.inviteDialogShow
            or not hk.acceptInvite
            or not hk.createListing
            or not hk.updateListing then
            DynamicGroup:InstallLFGHooks()
        end
        PullFiltersFromBlizzardAdvancedFilter()
        if DynamicGroup.EnsureLFGMiniBar then
            DynamicGroup:EnsureLFGMiniBar()
        end
        if DynamicGroup.EnsurePortalBar then
            DynamicGroup:EnsurePortalBar()
        end
        if DynamicGroup.UpdateLFGMiniBar then
            DynamicGroup:UpdateLFGMiniBar()
        end
    end
    if not hk.searchPanelOnShow and _G.LFGListFrame and _G.LFGListFrame.SearchPanel and type(_G.LFGListFrame.SearchPanel.Show) == "function" then
        hk.searchPanelOnShow = true
        hooksecurefunc(_G.LFGListFrame.SearchPanel, "Show", OnSearchPanelShown)
        if type(_G.LFGListFrame.SearchPanel.SetShown) == "function" then
            hooksecurefunc(_G.LFGListFrame.SearchPanel, "SetShown", function(_, shown)
                if not IsSecretValue(shown) and shown == true then
                    OnSearchPanelShown()
                end
            end)
        end
    end
    if not hk.searchPanelOnShowFunc and type(_G.LFGListSearchPanel_OnShow) == "function" then
        hk.searchPanelOnShowFunc = true
        hooksecurefunc("LFGListSearchPanel_OnShow", OnSearchPanelShown)
    end
    if not hk.searchPanelOnShowMixin and type(_G.LFGListSearchPanelMixin) == "table" and type(_G.LFGListSearchPanelMixin.OnShow) == "function" then
        hk.searchPanelOnShowMixin = true
        hooksecurefunc(_G.LFGListSearchPanelMixin, "OnShow", OnSearchPanelShown)
    end
    if not hk.activePanelHook and type(_G.LFGListFrame_SetActivePanel) == "function" then
        hk.activePanelHook = true
        hooksecurefunc("LFGListFrame_SetActivePanel", function(_, panel)
            if _G.LFGListFrame and panel == _G.LFGListFrame.SearchPanel then
                OnSearchPanelShown()
            end
        end)
    end

    if hk.entryUpdate then
        self:EnsureLFGMiniBar()
        self:EnsurePortalBar()
    end
    local rolesHookSatisfied = (hk.dialogUpdateRoles or (type(_G.LFGListApplicationDialog_UpdateRoles) ~= "function"))
        and (hk.dialogUpdateRolesMixin or not (type(_G.LFGListApplicationDialogMixin) == "table" and type(_G.LFGListApplicationDialogMixin.UpdateRoles) == "function"))
    if hk.entryUpdate and (hk.entryClickGlobal or hk.entryClickMixin) and (hk.dialogOnShow or hk.dialogShowFunc) and rolesHookSatisfied then
        self.lfgHooksInstalled = true
    end
end

-- ============================================================================
-- 6. TELEMETRY & STATUS TEXT FOR DYNAMICSUITE HEADER BAR
-- ============================================================================

local function GetGroupStatusText()
    local db = EnsureDB()
    local activeReg, totalReg = DynamicGroup:GetActiveRegionCount()
    local activeKeys = {}
    for _, rk in ipairs(REGION_ORDER) do
        if type(db.enabledRegions) ~= "table" or db.enabledRegions[rk] ~= false then
            activeKeys[#activeKeys + 1] = rk
        end
    end
    local regStr
    if activeReg <= 0 then
        regStr = "|cFFEF4444None|r"
    elseif activeReg >= totalReg then
        regStr = string.format("|cFFFFFFFFAll %d|r", totalReg)
    elseif activeReg <= 3 then
        regStr = "|cFFFFFFFF" .. table.concat(activeKeys, "/") .. "|r"
    else
        regStr = string.format("|cFFFFFFFF%d/%d|r", activeReg, totalReg)
    end
    local quickStr = (db.oneClickSignUp ~= false) and "|cFF34D399On|r" or "|cFFEF4444Off|r"
    local toastStr = (db.showGroupTeleportToast ~= false) and "|cFF34D399On|r" or "|cFFEF4444Off|r"
    return string.format("|cFF94A3B8Regions:|r %s |cFF475569|||r |cFF94A3B8Quick Sign-Up:|r %s |cFF475569|||r |cFF94A3B8Teleport Toast:|r %s",
        regStr, quickStr, toastStr)
end

function DynamicGroup:GetStatusText()
    return GetGroupStatusText()
end

-- ============================================================================
-- 7. UNIFIED 3-TAB OBSIDIAN UI (DIRECTION A + HYBRID INLINE SUB-DRAWERS)
-- ============================================================================

-- Custom 4px Click-Draggable Obsidian ScrollContainer (Gold Standard Geometry)
local function CreateObsidianScrollArea(parent)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -52)
    holder:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -16, 10)

    local scrollFrame = CreateFrame("ScrollFrame", nil, holder)
    scrollFrame:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    scrollFrame:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, 0)

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(640, 480)
    scrollFrame:SetScrollChild(content)

    local track = CreateFrame("Frame", nil, holder, "BackdropTemplate")
    track:SetWidth(4)
    track:SetPoint("TOPRIGHT", scrollFrame, "TOPRIGHT", 10, -2)
    track:SetPoint("BOTTOMRIGHT", scrollFrame, "BOTTOMRIGHT", 10, 2)
    track:EnableMouse(true)
    track:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    track:SetBackdropColor(0.035, 0.039, 0.051, 0.90)

    local thumb = CreateFrame("Button", nil, track, "BackdropTemplate")
    thumb:SetWidth(4)
    thumb:SetHeight(48)
    thumb:SetPoint("TOP", track, "TOP", 0, 0)
    thumb:EnableMouse(true)
    thumb:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    thumb:SetBackdropColor(0.38, 0.45, 0.56, 0.85)

    local function RefreshThumbColor()
        if thumb.isDragging or thumb.isHovered then
            local ar, ag, ab = GetSuiteAccent()
            thumb:SetBackdropColor(ar, ag, ab, thumb.isDragging and 1.0 or 0.92)
        else
            thumb:SetBackdropColor(0.38, 0.45, 0.56, 0.85)
        end
    end

    local function UpdateThumb()
        if scrollFrame.UpdateScrollChildRect then pcall(scrollFrame.UpdateScrollChildRect, scrollFrame) end
        local viewH = scrollFrame:GetHeight() or 0
        local totalH = content:GetHeight() or 0
        local maxScroll = math.max(0, totalH - viewH)
        if viewH <= 1 or maxScroll <= 2 then
            track:Hide()
            thumb:Hide()
            scrollFrame:SetVerticalScroll(0)
            return
        end
        track:Show()
        thumb:Show()
        local rawTrackH = track:GetHeight() or 0
        local trackH = (rawTrackH > 1) and rawTrackH or math.max(20, viewH)
        local ratio = math.min(1, viewH / math.max(1, totalH))
        local thumbH = math.max(28, math.floor(trackH * ratio))
        thumb:SetHeight(thumbH)

        local cur = math.min(maxScroll, math.max(0, scrollFrame:GetVerticalScroll() or 0))
        local travel = math.max(1, trackH - thumbH)
        local yOff = -(cur / maxScroll) * travel
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", track, "TOP", 0, yOff)
        RefreshThumbColor()
    end

    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        CloseActiveDropdown()
        local maxScroll = math.max(0, (content:GetHeight() or 0) - (self:GetHeight() or 0))
        local nextScroll = math.min(maxScroll, math.max(0, (self:GetVerticalScroll() or 0) - (delta * 36)))
        self:SetVerticalScroll(nextScroll)
        UpdateThumb()
    end)

    track:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        CloseActiveDropdown()
        local maxScroll = math.max(0, (content:GetHeight() or 0) - (scrollFrame:GetHeight() or 0))
        if maxScroll <= 0 then return end
        local scale = self:GetEffectiveScale() or 1
        local _, cy = GetCursorPosition()
        cy = cy / scale
        local top = self:GetTop()
        local bottom = self:GetBottom()
        if top and bottom and top > bottom then
            local trackH = top - bottom
            local thumbH = thumb:GetHeight() or 28
            local travel = math.max(1, trackH - thumbH)
            local ratio = math.max(0, math.min(1, ((top - cy) - (thumbH * 0.5)) / travel))
            scrollFrame:SetVerticalScroll(ratio * maxScroll)
            UpdateThumb()
        end
    end)

    thumb:SetScript("OnEnter", function(self) self.isHovered = true; RefreshThumbColor() end)
    thumb:SetScript("OnLeave", function(self) self.isHovered = false; RefreshThumbColor() end)
    thumb:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        CloseActiveDropdown()
        self.isDragging = true
        RefreshThumbColor()
        local startY = select(2, GetCursorPosition()) / (self:GetEffectiveScale() or 1)
        local startScroll = scrollFrame:GetVerticalScroll() or 0
        self:SetScript("OnUpdate", function()
            if not IsMouseButtonDown("LeftButton") then
                self.isDragging = false
                self:SetScript("OnUpdate", nil)
                RefreshThumbColor()
                return
            end
            local curY = select(2, GetCursorPosition()) / (self:GetEffectiveScale() or 1)
            local dy = startY - curY
            local maxScroll = math.max(0, (content:GetHeight() or 0) - (scrollFrame:GetHeight() or 0))
            local trackH = math.max(20, track:GetHeight() or 200)
            local travel = math.max(1, trackH - (self:GetHeight() or 28))
            local nextScroll = math.min(maxScroll, math.max(0, startScroll + (dy / travel) * maxScroll))
            scrollFrame:SetVerticalScroll(nextScroll)
            UpdateThumb()
        end)
    end)
    thumb:SetScript("OnMouseUp", function(self)
        self.isDragging = false
        self:SetScript("OnUpdate", nil)
        RefreshThumbColor()
    end)
    thumb:SetScript("OnHide", function(self)
        self.isDragging = false
        self.isHovered = false
        self:SetScript("OnUpdate", nil)
        RefreshThumbColor()
    end)

    scrollFrame:SetScript("OnSizeChanged", function(self, w)
        if w and w > 40 then
            content:SetWidth(w)
        end
        UpdateThumb()
    end)

    holder.scrollFrame = scrollFrame
    holder.content = content
    holder.UpdateThumb = UpdateThumb
    holder.thumb = thumb
    return holder
end

local function CreateSectionHeader(parent, arg2, arg3, arg4, arg5)
    local text, yOffset, subtitleText, padOverride
    if type(arg2) == "number" then
        yOffset = arg2
        text = arg3
    else
        text = arg2
        yOffset = arg3
    end
    if type(arg4) == "number" then
        padOverride = arg4
        subtitleText = nil
    else
        subtitleText = arg4
        padOverride = arg5
    end

    local hasSub = (type(subtitleText) == "string" and subtitleText ~= "")
    local padX = padOverride or (parent and parent.innerPadX) or 0
    local hdr = CreateFrame("Frame", nil, parent)
    hdr:SetHeight(hasSub and 36 or 20)
    local y = yOffset or 0
    hdr:SetPoint("TOPLEFT", parent, "TOPLEFT", padX, y)
    hdr:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -padX, y)

    local ar, ag, ab = GetSuiteAccent()
    local leftBar = hdr:CreateTexture(nil, "ARTWORK")
    leftBar:SetSize(3, hasSub and 34 or 16)
    leftBar:SetPoint("TOPLEFT", hdr, "TOPLEFT", 0, -1)
    leftBar:SetColorTexture(ar, ag, ab, 1.0)
    hdr.leftBar = leftBar

    local botLine = hdr:CreateTexture(nil, "ARTWORK")
    botLine:SetHeight(1)
    botLine:SetPoint("TOPLEFT", leftBar, "BOTTOMLEFT", 0, 0)
    botLine:SetPoint("BOTTOMRIGHT", hdr, "BOTTOMRIGHT", 0, 0)
    botLine:SetColorTexture(ar, ag, ab, 0.35)
    hdr.botLine = botLine

    local title = hdr:CreateFontString(nil, "OVERLAY")
    SetSafeFont(title, 11, "")
    if hasSub then
        title:SetPoint("TOPLEFT", leftBar, "TOPRIGHT", 8, 0)
    else
        title:SetPoint("LEFT", leftBar, "RIGHT", 8, 0)
    end
    title:SetPoint("RIGHT", hdr, "RIGHT", -12, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    title:SetTextColor(ar, ag, ab, 1.0)
    title:SetText(string.upper(text or ""))
    hdr.title = title

    local subtitle = hdr:CreateFontString(nil, "OVERLAY")
    SetSafeFont(subtitle, 10, "")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    subtitle:SetPoint("RIGHT", hdr, "RIGHT", -12, 0)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetWordWrap(false)
    subtitle:SetTextColor(0.64, 0.70, 0.78, 1.0)
    subtitle:SetText(subtitleText or "")
    subtitle:SetShown(hasSub)
    hdr.subtitle = subtitle

    function hdr:SetText(newText, newSubtitle)
        if self.title then
            self.title:SetText(string.upper(newText or ""))
        end
        if newSubtitle ~= nil and self.subtitle then
            local subOk = (type(newSubtitle) == "string" and newSubtitle ~= "")
            self.subtitle:SetText(newSubtitle or "")
            self.subtitle:SetShown(subOk)
            self:SetHeight(subOk and 36 or 20)
            if self.leftBar then self.leftBar:SetSize(3, subOk and 34 or 16) end
        end
    end

    function hdr:RefreshAccent()
        local r, g, b = GetSuiteAccent()
        if self.leftBar then self.leftBar:SetColorTexture(r, g, b, 1.0) end
        if self.botLine then self.botLine:SetColorTexture(r, g, b, 0.35) end
        if self.title then
            SetSafeFont(self.title, 11, "")
            self.title:SetTextColor(r, g, b, 1.0)
        end
        if self.subtitle then
            SetSafeFont(self.subtitle, 10, "")
            self.subtitle:SetTextColor(0.64, 0.70, 0.78, 1.0)
        end
    end

    return hdr
end
DynamicGroup.CreateSectionHeader = CreateSectionHeader

local function CreateSectionBox(page, titleText, subtitleText, root)
    local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box.innerPadX = 14
    box:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    box:SetBackdropColor(0.055, 0.063, 0.082, 0.96) -- #0E1015
    box:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95) -- #252A36
    box.hdr = CreateSectionHeader(box, -10, titleText, subtitleText, 14)
    box.orderedCards = {}
    page.sections = page.sections or {}
    page.sections[#page.sections + 1] = box
    if root then
        root.sectionHeaders = root.sectionHeaders or {}
        root.sectionHeaders[#root.sectionHeaders + 1] = box.hdr
    end
    return box
end

local trackedCardRows = {}

local function CreateCardRow(parent, height, titleText, descText)
    local card = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    card:SetHeight(height or 62)
    card.baseHeight = height or 62
    card:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    -- #14171F surface with #252A36 border (90/8/2 palette)
    card:SetBackdropColor(0.078, 0.090, 0.122, 0.95)
    card:SetBackdropBorderColor(0.145, 0.165, 0.212, 1.00)

    card.title = card:CreateFontString(nil, "OVERLAY")
    SetSafeFont(card.title, 11, "")
    card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -10)
    card.title:SetPoint("RIGHT", card, "RIGHT", -16, 0)
    card.title:SetJustifyH("LEFT")
    card.title:SetWordWrap(false)
    local ar, ag, ab = GetSuiteAccent()
    card.title:SetTextColor(0.97, 0.98, 1.00, 1.00)
    card.title:SetText(titleText or "")

    card.desc = card:CreateFontString(nil, "OVERLAY")
    SetSafeFont(card.desc, 10, "")
    card.desc:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
    card.desc:SetPoint("RIGHT", card, "RIGHT", -16, 0)
    card.desc:SetJustifyH("LEFT")
    card.desc:SetWordWrap(true); if card.desc.SetMaxLines then card.desc:SetMaxLines(2) end
    card.desc:SetTextColor(0.58, 0.64, 0.72)
    card.desc:SetText(descText or "")

    table.insert(trackedCardRows, card)
    return card
end

local function AnchorCardTextToRightWidget(card, rightWidget)
    if not card or not rightWidget then return end
    if card.title then
        card.title:ClearAllPoints()
        card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -10)
        card.title:SetPoint("RIGHT", rightWidget, "LEFT", -12, 0)
    end
    if card.desc then
        card.desc:ClearAllPoints()
        card.desc:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
        card.desc:SetPoint("RIGHT", rightWidget, "LEFT", -12, 0)
    end
end

local function AttachDropdownToCard(card, width, options, getValue, onSelect)
    local btn = CreateFrame("Button", nil, card, "BackdropTemplate")
    btn:SetSize(width or 250, 26)
    btn:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -17)
    btn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    btn:SetBackdropColor(0.059, 0.071, 0.094, 0.98)
    btn:SetBackdropBorderColor(0.145, 0.165, 0.212, 1.00)

    AnchorCardTextToRightWidget(card, btn)

    btn.label = btn:CreateFontString(nil, "OVERLAY")
    SetSafeFont(btn.label, 11, "")
    btn.label:SetPoint("LEFT", 10, 0)
    btn.label:SetPoint("RIGHT", -24, 0)
    btn.label:SetJustifyH("LEFT")
    btn.label:SetWordWrap(false)
    btn.label:SetTextColor(0.92, 0.95, 0.99)

    btn.chevron = btn:CreateTexture(nil, "ARTWORK")
    btn.chevron:SetSize(12, 12)
    btn.chevron:SetPoint("RIGHT", btn, "RIGHT", -8, 0)
    btn.chevron:SetTexture(ICON_CHEVRON_DOWN)
    if btn.chevron.SetSnapToPixelGrid then btn.chevron:SetSnapToPixelGrid(false) end
    if btn.chevron.SetTexelSnappingBias then btn.chevron:SetTexelSnappingBias(0) end

    function btn:SetChevronOpen(isOpen)
        local ar, ag, ab = GetSuiteAccent()
        self.chevron:SetTexture(isOpen and ICON_CHEVRON_UP or ICON_CHEVRON_DOWN)
        self.chevron:SetVertexColor(ar, ag, ab, (isOpen or self:IsMouseOver()) and 1.0 or 0.90)
        if isOpen then
            self:SetBackdropBorderColor(ar, ag, ab, 0.95)
        else
            self:SetBackdropBorderColor(0.145, 0.165, 0.212, 1.00)
        end
    end

    function btn:RefreshValue()
        SetSafeFont(self.label, 11, "")
        local cur = getValue()
        for _, opt in ipairs(options) do
            if opt.value == cur then
                self.label:SetText(opt.label)
                break
            end
        end
        self:SetChevronOpen(activeDropdownMenu and activeDropdownMenu:IsShown() and activeDropdownMenu.anchorBtn == self)
    end

    btn:SetScript("OnEnter", function(self)
        local ar, ag, ab = GetSuiteAccent()
        self:SetBackdropBorderColor(ar, ag, ab, 0.85)
    end)
    btn:SetScript("OnLeave", function(self)
        if not (activeDropdownMenu and activeDropdownMenu:IsShown() and activeDropdownMenu.anchorBtn == self) then
            self:SetBackdropBorderColor(0.145, 0.165, 0.212, 1.00)
        end
    end)

    btn:SetScript("OnClick", function(self)
        ShowObsidianDropdown(self, options, getValue(), function(val, lbl)
            onSelect(val, lbl)
            self:RefreshValue()
            if _G.DynamicSuite and type(_G.DynamicSuite.RefreshHeaderStatus) == "function" then
                pcall(_G.DynamicSuite.RefreshHeaderStatus)
            end
        end)
    end)

    btn:SetScript("OnHide", function(self)
        if activeDropdownMenu and activeDropdownMenu.anchorBtn == self then
            CloseActiveDropdown()
        end
    end)

    btn:RefreshValue()
    card.dropdown = btn
    return btn
end

-- Direction A: 2-Pill Segmented Switch ([ Off | <check> Enabled ]) with auto-sized pill widths
local function AttachSegmentedSwitchToCard(card, getValue, onToggle, offText, onText)
    local wrap = CreateFrame("Frame", nil, card, "BackdropTemplate")
    wrap:SetSize(164, 26)
    wrap:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -17)
    wrap:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    wrap:SetBackdropColor(0.059, 0.071, 0.094, 0.98)
    wrap:SetBackdropBorderColor(0.145, 0.165, 0.212, 1.00)

    AnchorCardTextToRightWidget(card, wrap)

    local offBtn = CreateFrame("Button", nil, wrap, "BackdropTemplate")
    offBtn:SetHeight(24)
    offBtn:SetPoint("LEFT", wrap, "LEFT", 1, 0)
    offBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    offBtn.label = offBtn:CreateFontString(nil, "OVERLAY")
    SetSafeFont(offBtn.label, 11, "")
    offBtn.label:SetPoint("LEFT", offBtn, "LEFT", 6, 0); offBtn.label:SetPoint("RIGHT", offBtn, "RIGHT", -6, 0); offBtn.label:SetJustifyH("CENTER")
    offBtn.label:SetText(offText or "Off")

    local offBar = offBtn:CreateTexture(nil, "OVERLAY")
    offBar:SetHeight(1.5)
    offBar:SetPoint("BOTTOMLEFT", offBtn, "BOTTOMLEFT", 1, 1)
    offBar:SetPoint("BOTTOMRIGHT", offBtn, "BOTTOMRIGHT", -1, 1)
    offBar:SetColorTexture(0.973, 0.443, 0.443, 0.85)
    offBar:Hide()
    offBtn.OffBar = offBar

    local onBtn = CreateFrame("Button", nil, wrap, "BackdropTemplate")
    onBtn:SetHeight(24)
    onBtn:SetPoint("RIGHT", wrap, "RIGHT", -1, 0)
    onBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    onBtn.check = onBtn:CreateTexture(nil, "ARTWORK")
    onBtn.check:SetSize(6, 6)
    onBtn.check:SetColorTexture(1, 1, 1, 0.98)
    onBtn.check:SetPoint("LEFT", onBtn, "LEFT", 8, 0)

    onBtn.label = onBtn:CreateFontString(nil, "OVERLAY")
    SetSafeFont(onBtn.label, 11, "")
    onBtn.label:SetText(onText or "Enabled")
    onBtn.label:SetPoint("CENTER", onBtn, "CENTER", 0, 0)

    function wrap:RefreshValue()
        SetSafeFont(offBtn.label, 11, "")
        SetSafeFont(onBtn.label, 11, "")

        local rawOff = (offBtn.label.GetUnboundedStringWidth and offBtn.label:GetUnboundedStringWidth()) or offBtn.label:GetStringWidth() or 0; local offW = math.max(58, math.ceil(math.max(rawOff, 24) + 24))
        local rawOn = (onBtn.label.GetUnboundedStringWidth and onBtn.label:GetUnboundedStringWidth()) or onBtn.label:GetStringWidth() or 0; local onW = math.max(88, math.ceil(math.max(rawOn, 48) + 34))
        offBtn:SetWidth(offW)
        onBtn:SetWidth(onW)
        self:SetSize(offW + onW + 3, 26)

        local isEnabled = getValue() and true or false
        local ar, ag, ab = GetSuiteAccent()
        local fillAlpha = (_G.DynamicSuiteDB and _G.DynamicSuiteDB.global and _G.DynamicSuiteDB.global.pillFillAlpha) or 0.42
        if isEnabled then
            offBtn.OffBar:Hide()
            if offBtn._hover then
                offBtn:SetBackdropColor(0.085, 0.100, 0.135, 0.95)
                offBtn:SetBackdropBorderColor(ar, ag, ab, 0.65)
                offBtn.label:SetTextColor(0.88, 0.92, 0.98)
            else
                offBtn:SetBackdropColor(0.059, 0.071, 0.094, 0)
                offBtn:SetBackdropBorderColor(0, 0, 0, 0)
                offBtn.label:SetTextColor(0.55, 0.60, 0.68)
            end

            local onFill = onBtn._hover and math.min(0.62, fillAlpha + 0.10) or fillAlpha
            onBtn:SetBackdropColor(ar * onFill, ag * onFill, ab * onFill, 0.98)
            onBtn:SetBackdropBorderColor(ar, ag, ab, onBtn._hover and 1.0 or 0.95)
            onBtn.check:ClearAllPoints()
            onBtn.check:SetPoint("LEFT", onBtn, "LEFT", 8, 0)
            onBtn.check:SetColorTexture(1, 1, 1, 0.98)
            onBtn.check:Hide()
            onBtn.label:ClearAllPoints()
            onBtn.label:SetPoint("CENTER", onBtn, "CENTER", 0, 0)
            onBtn.label:SetTextColor(0.98, 0.99, 1.00)
        else
            offBtn.OffBar:Show()
            offBtn:SetBackdropColor(offBtn._hover and 0.145 or 0.118, offBtn._hover and 0.172 or 0.141, offBtn._hover and 0.228 or 0.188, 0.98)
            offBtn:SetBackdropBorderColor(offBtn._hover and ar or 0.392, offBtn._hover and ag or 0.455, offBtn._hover and ab or 0.545, 0.95)
            offBtn.label:SetTextColor(0.886, 0.910, 0.941)

            if onBtn._hover then
                onBtn:SetBackdropColor(0.085, 0.100, 0.135, 0.95)
                onBtn:SetBackdropBorderColor(ar, ag, ab, 0.65)
                onBtn.label:SetTextColor(0.88, 0.92, 0.98)
            else
                onBtn:SetBackdropColor(0.059, 0.071, 0.094, 0)
                onBtn:SetBackdropBorderColor(0, 0, 0, 0)
                onBtn.label:SetTextColor(0.55, 0.60, 0.68)
            end
            onBtn.check:Hide()
            onBtn.label:ClearAllPoints()
            onBtn.label:SetPoint("CENTER", onBtn, "CENTER", 0, 0)
        end
    end

    offBtn:SetScript("OnEnter", function(self) self._hover = true; wrap:RefreshValue() end)
    offBtn:SetScript("OnLeave", function(self) self._hover = false; wrap:RefreshValue() end)
    onBtn:SetScript("OnEnter", function(self) self._hover = true; wrap:RefreshValue() end)
    onBtn:SetScript("OnLeave", function(self) self._hover = false; wrap:RefreshValue() end)

    offBtn:SetScript("OnClick", function()
        CloseActiveDropdown()
        if getValue() then
            onToggle(false)
            wrap:RefreshValue()
            if _G.DynamicSuite and type(_G.DynamicSuite.RefreshHeaderStatus) == "function" then
                pcall(_G.DynamicSuite.RefreshHeaderStatus)
            end
        end
    end)

    onBtn:SetScript("OnClick", function()
        CloseActiveDropdown()
        if not getValue() then
            onToggle(true)
            wrap:RefreshValue()
            if _G.DynamicSuite and type(_G.DynamicSuite.RefreshHeaderStatus) == "function" then
                pcall(_G.DynamicSuite.RefreshHeaderStatus)
            end
        end
    end)

    wrap:RefreshValue()
    card.toggleBtn = wrap
    return wrap
end

-- ============================================================================
-- Collapsible Sub-Drawer Group & Full-Width Horizontal Chevron Toggle Bar (DESIGN_SYSTEM.md Section 2.6)
-- ============================================================================
local function CreateSubDrawerToggleBar(card, subCount, getExpanded, setExpanded, onToggleLayout)
    local bar = CreateFrame("Button", nil, card, "BackdropTemplate")
    bar:SetSize(400, 24)
    bar:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -58)
    bar:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -58)
    bar:EnableMouse(true)
    bar:RegisterForClicks("AnyUp")
    bar:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })

    local label = bar:CreateFontString(nil, "OVERLAY")
    SetSafeFont(label, 11, "")
    label:SetPoint("CENTER", bar, "CENTER", 8, 0)
    label:SetJustifyH("CENTER")
    label:SetWordWrap(false)
    label:SetText(string.format("Customise (%d)", subCount or 1))
    bar.label = label

    local chev = bar:CreateTexture(nil, "OVERLAY")
    chev:SetSize(11, 11)
    chev:SetPoint("RIGHT", label, "LEFT", -6, 0)
    chev:SetTexture(ICON_CHEVRON_DOWN)
    DisableTexPixelSnap(chev)
    bar.chevron = chev
    bar.chevronTex = chev
    bar.chevTex = chev
    bar.Chevron = chev

    function bar:RefreshValue()
        local isOpen = (getExpanded() ~= false)
        local ar, ag, ab = GetSuiteAccent()
        local fillAlpha = ((_G.DynamicSuiteDB and _G.DynamicSuiteDB.global and _G.DynamicSuiteDB.global.pillFillAlpha) or 0.42)
        SetSafeFont(label, 11, "")
        label:SetText(string.format("Customise (%d)", subCount or 1))
        if isOpen then
            self:SetBackdropColor(ar * (fillAlpha * 0.60), ag * (fillAlpha * 0.60), ab * (fillAlpha * 0.60), 0.96)
            self:SetBackdropBorderColor(ar, ag, ab, 0.95)
            self.chevron:SetTexture(ICON_CHEVRON_UP)
            DisableTexPixelSnap(self.chevron)
            self.chevron:SetVertexColor(1.0, 1.0, 1.0, 1.0)
            self.label:SetTextColor(1.0, 1.0, 1.0, 1.0)
        else
            self:SetBackdropColor(0.078, 0.090, 0.122, 0.96) -- CELL_BG #14171F
            self:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95) -- CELL_BORDER #252A36
            self.chevron:SetTexture(ICON_CHEVRON_DOWN)
            DisableTexPixelSnap(self.chevron)
            self.chevron:SetVertexColor(ar, ag, ab, 0.95)
            self.label:SetTextColor(0.84, 0.89, 0.96, 1.0)
        end
    end

    bar:SetScript("OnEnter", function(selfBar)
        local ar, ag, ab = GetSuiteAccent()
        local fillAlpha = ((_G.DynamicSuiteDB and _G.DynamicSuiteDB.global and _G.DynamicSuiteDB.global.pillFillAlpha) or 0.42)
        selfBar:SetBackdropColor(ar * (fillAlpha + 0.10), ag * (fillAlpha + 0.10), ab * (fillAlpha + 0.10), 0.98)
        selfBar:SetBackdropBorderColor(ar, ag, ab, 1.0)
        selfBar.label:SetTextColor(1.0, 1.0, 1.0, 1.0)
        selfBar.chevron:SetVertexColor(1.0, 1.0, 1.0, 1.0)
    end)
    bar:SetScript("OnLeave", function(selfBar)
        selfBar:RefreshValue()
    end)
    bar:SetScript("OnClick", function()
        CloseActiveDropdown()
        local nextExp = not (getExpanded() ~= false)
        setExpanded(nextExp)
        if onToggleLayout then
            onToggleLayout()
        end
    end)

    card.tuneBar = bar
    card.horizontalChevronBar = bar
    return bar
end
local CreateDrawerTuneButton = CreateSubDrawerToggleBar

-- Dynamic vertical stack layout helper for a page (handles bordered Section Boxes + collapsible sub-drawers)
local function LayoutPageCards(page)
    if not page then return end
    if page.sections and #page.sections > 0 then
        local pageY = 0
        for _, sec in ipairs(page.sections) do
            if sec:IsShown() then
                sec:ClearAllPoints()
                sec:SetPoint("TOPLEFT", page, "TOPLEFT", 0, pageY)
                sec:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, pageY)
                local cardY = -54
                for _, card in ipairs(sec.orderedCards or {}) do
                    if card:IsShown() then
                        card:ClearAllPoints()
                        card:SetPoint("TOPLEFT", sec, "TOPLEFT", 14, cardY)
                        card:SetPoint("TOPRIGHT", sec, "TOPRIGHT", -14, cardY)
                        cardY = cardY - (card:GetHeight() or 62) - 6
                    end
                end
                local secH = (math.abs(cardY) - 6) + 12
                sec:SetHeight(math.max(64, secH))
                pageY = pageY - sec:GetHeight() - 14
            end
        end
        local totalH = math.abs(pageY)
        if totalH > 14 then totalH = totalH - 14 + 12 end
        page:SetHeight(math.max(1, totalH))
        return
    end
    if not page.orderedCards then return end
    local y = 0
    for _, card in ipairs(page.orderedCards) do
        if card:IsShown() then
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", page, "TOPLEFT", 0, y)
            card:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, y)
            y = y - (card:GetHeight() or 58) - 8
        end
    end
    local totalH = math.abs(y)
    if totalH > 8 then totalH = totalH - 8 end
    page:SetHeight(math.max(1, totalH))
end

-- Build Embedded Workspace (Supports both RenderEmbedded(parent) and RenderEmbedded(self, parent))
local function RenderGroupEmbedded(arg1, arg2)
    local parent = (type(arg1) == "table" and type(arg1.GetObjectType) == "function") and arg1 or arg2
    if not parent or type(parent.GetObjectType) ~= "function" then return nil end

    EnsureDB()
    parent:Show()

    if parent.DynamicGroupContainer then
        local existing = parent.DynamicGroupContainer
        existing:ClearAllPoints()
        existing:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
        existing:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
        existing:Show()
        DynamicGroup.embeddedRoot = existing
        DynamicGroup:RefreshConfigUI()
        return existing
    end

    local root = CreateFrame("Frame", nil, parent)
    root:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    root:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    root:Show()
    root:SetScript("OnHide", function()
        CloseActiveDropdown()
    end)

    parent.DynamicGroupContainer = root
    DynamicGroup.embeddedRoot = root

    -- Top Segmented 3-Tab Strip (34px bevel at (14,-10)/(-16,-10), 26px inner buttons, 4px insets/gaps)
    local tabBar = CreateFrame("Frame", nil, root, "BackdropTemplate")
    tabBar:SetHeight(34)
    tabBar:SetPoint("TOPLEFT", root, "TOPLEFT", 14, -10)
    tabBar:SetPoint("TOPRIGHT", root, "TOPRIGHT", -16, -10)
    tabBar:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    tabBar:SetBackdropColor(0.043, 0.051, 0.071, 0.98)
    tabBar:SetBackdropBorderColor(1, 1, 1, 0.08)

    local tabDefs = {
        { id = 1, label = "LFG Filter & Regions" },
        { id = 2, label = "Auto-Invite & Roles" },
        { id = 3, label = "Party & Keystones" },
    }

    root.tabButtons = {}
    root.tabPages = {}
    root.allControls = {}
    root.actionButtons = {}

    local scrollHolder = CreateObsidianScrollArea(root)
    scrollHolder:ClearAllPoints()
    scrollHolder:SetPoint("TOPLEFT", tabBar, "BOTTOMLEFT", 0, -8)
    scrollHolder:SetPoint("TOPRIGHT", tabBar, "BOTTOMRIGHT", 0, -8)
    scrollHolder:SetPoint("BOTTOM", root, "BOTTOM", 0, 10)
    root.tabBar = tabBar
    root.scrollHolder = scrollHolder

    for idx, tDef in ipairs(tabDefs) do
        local tBtn = CreateFrame("Button", nil, tabBar, "BackdropTemplate")
        tBtn:SetHeight(26)
        if idx == 1 then
            tBtn:SetPoint("LEFT", tabBar, "LEFT", 4, 0)
        else
            tBtn:SetPoint("LEFT", root.tabButtons[idx - 1], "RIGHT", 4, 0)
        end
        tBtn:SetWidth(220)
        tBtn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        tBtn:SetBackdropColor(0.078, 0.090, 0.122, 0.96)
        tBtn:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95)
        tBtn.text = tBtn:CreateFontString(nil, "OVERLAY")
        SetSafeFont(tBtn.text, 11, "")
        tBtn.text:SetPoint("LEFT", tBtn, "LEFT", 6, 0)
        tBtn.text:SetPoint("RIGHT", tBtn, "RIGHT", -6, 0)
        tBtn.text:SetJustifyH("CENTER")
        tBtn.text:SetWordWrap(false)
        tBtn.text:SetText(tDef.label)

        local page = CreateFrame("Frame", nil, scrollHolder.content)
        page:SetPoint("TOPLEFT", scrollHolder.content, "TOPLEFT", 0, 0)
        page:SetPoint("TOPRIGHT", scrollHolder.content, "TOPRIGHT", 0, 0)
        page:SetHeight(480)
        page.orderedCards = {}
        page:Hide()
        root.tabPages[idx] = page

        tBtn:SetScript("OnClick", function()
            CloseActiveDropdown()
            EnsureDB().activeSubTab = idx
            DynamicGroup:RefreshConfigUI()
        end)

        root.tabButtons[idx] = tBtn
    end

    local function ReflowGroupTabBar()
        local w = tabBar:GetWidth()
        if not w or w < 100 then
            w = (root:GetWidth() and root:GetWidth() > 100) and (root:GetWidth() - 30) or 806
        end
        if scrollHolder and scrollHolder.content then
            local sfW = (scrollHolder.scrollFrame and scrollHolder.scrollFrame:GetWidth()) or w
            if sfW and sfW > 100 then
                scrollHolder.content:SetWidth(sfW)
            end
        end
        local eachW = math.floor((w - 16) / 3)
        for i, b in ipairs(root.tabButtons) do
            b:ClearAllPoints()
            b:SetHeight(26)
            if i == 1 then
                b:SetPoint("LEFT", tabBar, "LEFT", 4, 0)
                b:SetWidth(eachW)
            elseif i == 2 then
                b:SetPoint("LEFT", root.tabButtons[1], "RIGHT", 4, 0)
                b:SetWidth(eachW)
            else
                b:SetPoint("LEFT", root.tabButtons[2], "RIGHT", 4, 0)
                b:SetPoint("RIGHT", tabBar, "RIGHT", -4, 0)
            end
        end
    end
    tabBar:SetScript("OnSizeChanged", ReflowGroupTabBar)
    tabBar:HookScript("OnShow", function() C_Timer.After(0, ReflowGroupTabBar) end)
    root.ReflowGroupTabBar = ReflowGroupTabBar
    C_Timer.After(0, ReflowGroupTabBar)

    -- ========================================================================
    -- TAB 1: LFG Premade Filter & Regions
    -- ========================================================================
    local page1 = root.tabPages[1]
    local sec1a = CreateSectionBox(
        page1,
        "PREMADE REGION & GROUP FILTERING",
        "Filter Premade LFG groups by datacentre region, M+ rating, and party utility.",
        root
    )
    if _G.DynamicSuite and _G.DynamicSuite.UI and type(_G.DynamicSuite.UI.CreateSectionHelpBadge) == "function" then
        pcall(_G.DynamicSuite.UI.CreateSectionHelpBadge, sec1a, "group_finder")
    end
    local sec1b = CreateSectionBox(
        page1,
        "SEARCH SORTING, OVERLAYS & QUICK SIGN-UP",
        "Customise result sorting, entry badges, search memory, and double-click sign-up.",
        root
    )

    -- Card 1.1: Enable LFG Premade Filter (2-Pill Segmented Switch)
    local c1_enable = CreateCardRow(sec1a, 62,
        "Enable LFG Premade Filter",
        "Enables region filtering, M+ rating filtering, role-fit sorting, and party role badges."
    )
    AttachSegmentedSwitchToCard(c1_enable,
        function() return EnsureDB().lfgFilterEnabled end,
        function(val)
            EnsureDB().lfgFilterEnabled = val
            DynamicGroup:RefreshLFGResults()
        end
    )
    sec1a.orderedCards[#sec1a.orderedCards + 1] = c1_enable
    page1.orderedCards[#page1.orderedCards + 1] = c1_enable
    root.allControls[#root.allControls + 1] = c1_enable

    -- Card 1.1b: Season Dungeon Portals & Filter Bar
    local c1_portalBar = CreateCardRow(sec1a, 62,
        "Season Dungeon Portals & Filter Bar",
        "Shows the 8 season dungeon portals, your keystone, and 1-click dungeon filters above Group Finder."
    )
    AttachSegmentedSwitchToCard(c1_portalBar,
        function() return EnsureDB().showPortalBar ~= false end,
        function(val)
            EnsureDB().showPortalBar = val
            DynamicGroup:UpdatePortalBar()
        end
    )
    sec1a.orderedCards[#sec1a.orderedCards + 1] = c1_portalBar
    page1.orderedCards[#page1.orderedCards + 1] = c1_portalBar
    root.allControls[#root.allControls + 1] = c1_portalBar

    -- Card 1.2: Multi-Select Region Filter Pills ([check OCE] [check US-West] ...)
    local c1_regions = CreateCardRow(sec1a, 102,
        "Datacentre Region Filters",
        "Click to toggle datacentre regions shown in Premade LFG search results."
    )
    root.regionPills = {}
    local pillContainer = CreateFrame("Frame", nil, c1_regions)
    pillContainer:SetPoint("TOPLEFT", c1_regions, "TOPLEFT", 14, -48)
    pillContainer:SetPoint("BOTTOMRIGHT", c1_regions, "BOTTOMRIGHT", -14, 12)

    for i, rKey in ipairs(REGION_ORDER) do
        local meta = REGION_META[rKey]
        local pill = CreateFrame("Button", nil, pillContainer, "BackdropTemplate")
        pill:SetHeight(26)
        pill:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })

        pill.check = pill:CreateTexture(nil, "ARTWORK")
        pill.check:SetSize(6, 6)
        pill.check:SetPoint("LEFT", pill, "LEFT", 9, 0)
        pill.check:SetColorTexture(1, 1, 1, 0.98)
        DisableTexPixelSnap(pill.check)

        pill.dot = pill:CreateTexture(nil, "ARTWORK")
        pill.dot:SetSize(6, 6)
        pill.dot:SetPoint("LEFT", pill, "LEFT", 9, 0)
        pill.dot:SetTexture("Interface\\Buttons\\WHITE8x8")
        DisableTexPixelSnap(pill.dot)

        pill.label = pill:CreateFontString(nil, "OVERLAY")
        SetSafeFont(pill.label, 11, "")
        pill.label:SetJustifyH("LEFT")
        pill.label:SetWordWrap(false)
        pill.label:SetText(meta.pillLabel)

        function pill:RefreshPill()
            SetSafeFont(self.label, 11, "")
            local isOn = (EnsureDB().enabledRegions[rKey] ~= false)
            local rc = GetRegionColor(rKey)
            if isOn then
                self:SetBackdropColor(rc.r * 0.16, rc.g * 0.16, rc.b * 0.16, 0.96)
                self:SetBackdropBorderColor(rc.r, rc.g, rc.b, 0.92)
                self.dot:Hide()
                self.check:ClearAllPoints()
                self.check:SetPoint("LEFT", self, "LEFT", 8, 0)
                self.check:SetVertexColor(rc.r, rc.g, rc.b, 1)
                self.check:Show()
                self.label:ClearAllPoints()
                self.label:SetPoint("LEFT", self.check, "RIGHT", 6, 0)
                self.label:SetPoint("RIGHT", self, "RIGHT", -6, 0)
                self.label:SetTextColor(rc.r, rc.g, rc.b, 1.0)
            else
                self:SetBackdropColor(0.059, 0.071, 0.094, 0.92)
                self:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95)
                self.check:Hide()
                self.dot:ClearAllPoints()
                self.dot:SetPoint("LEFT", self, "LEFT", 9, 0)
                self.dot:SetVertexColor(rc.r, rc.g, rc.b, 0.95)
                self.dot:Show()
                self.label:ClearAllPoints()
                self.label:SetPoint("LEFT", self.dot, "RIGHT", 7, 0)
                self.label:SetPoint("RIGHT", self, "RIGHT", -6, 0)
                self.label:SetTextColor(0.62, 0.68, 0.76, 1.0)
            end
        end

        pill:SetScript("OnEnter", function(self)
            local rc = GetRegionColor(rKey)
            self:SetBackdropBorderColor(rc.r, rc.g, rc.b, 1.0)
            if _G.GameTooltip then
                _G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
                _G.GameTooltip:ClearLines()
                local isOn = (EnsureDB().enabledRegions[rKey] ~= false)
                _G.GameTooltip:AddLine(FormatRegionTag(rKey, meta.badge) .. " " .. meta.title, 1, 1, 1)
                _G.GameTooltip:AddLine(
                    isOn and "Status: |cFF34D399Active (Shown in LFG)|r" or "Status: |cFF94A3B8Filtered (Hidden from LFG)|r",
                    0.75, 0.82, 0.90
                )
                _G.GameTooltip:AddLine("|cFF34D399Left-Click:|r |cFFE2E8F0Toggle region in Premade LFG search results.|r", 0.886, 0.910, 0.941)
                _G.GameTooltip:Show()
            end
        end)
        pill:SetScript("OnLeave", function(self)
            if _G.GameTooltip then _G.GameTooltip:Hide() end
            self:RefreshPill()
        end)

        pill:SetScript("OnClick", function(self)
            CloseActiveDropdown()
            local d = EnsureDB()
            d.enabledRegions[rKey] = not (d.enabledRegions[rKey] ~= false)
            self:RefreshPill()
            DynamicGroup:RefreshLFGResults()
            if _G.DynamicSuite and type(_G.DynamicSuite.RefreshHeaderStatus) == "function" then
                pcall(_G.DynamicSuite.RefreshHeaderStatus)
            end
        end)

        root.regionPills[i] = pill
    end

    local function ReflowRegionPills()
        local w = pillContainer:GetWidth() or 0
        if w < 120 then return end
        local gap = 6
        local targetH
        if w < 540 then
            targetH = 130
            local colW = math.floor((w - (gap * 2)) / 3)
            local rowH = 26
            local gapY = 6
            for i, pill in ipairs(root.regionPills) do
                SetSafeFont(pill.label, 11, "")
                local col = (i - 1) % 3
                local row = math.floor((i - 1) / 3)
                pill:ClearAllPoints()
                pill:SetSize(colW, rowH)
                pill:SetPoint("TOPLEFT", pillContainer, "TOPLEFT", col * (colW + gap), -(row * (rowH + gapY)))
            end
        else
            targetH = 102
            local mins = {}
            local sumMin = 0
            for i, pill in ipairs(root.regionPills) do
                SetSafeFont(pill.label, 11, "")
                local mw = math.ceil((pill.label:GetStringWidth() or 40) + 30)
                mins[i] = mw
                sumMin = sumMin + mw
            end
            local avail = w - (gap * 5)
            local extraEach = math.max(0, math.floor((avail - sumMin) / 6))
            local xCursor = 0
            for i, pill in ipairs(root.regionPills) do
                local pillW = (sumMin <= avail) and (mins[i] + extraEach) or math.max(40, math.floor(avail * (mins[i] / sumMin)))
                pill:ClearAllPoints()
                pill:SetSize(pillW, 26)
                pill:SetPoint("LEFT", pillContainer, "LEFT", xCursor, 0)
                xCursor = xCursor + pillW + gap
            end
        end
        if math.abs((c1_regions:GetHeight() or 0) - targetH) > 0.5 then
            c1_regions.baseHeight = targetH
            c1_regions:SetHeight(targetH)
            LayoutPageCards(page1)
            if root.scrollHolder and root.scrollHolder.content then
                if (EnsureDB().activeSubTab or 1) == 1 then
                    root.scrollHolder.content:SetHeight(math.max(1, page1:GetHeight() or 1))
                end
                if root.scrollHolder.UpdateThumb then
                    root.scrollHolder.UpdateThumb()
                end
            end
        end
    end
    pillContainer:SetScript("OnSizeChanged", function(_, w)
        if w and w >= 120 then
            ReflowRegionPills()
        end
    end)
    pillContainer:HookScript("OnShow", function()
        C_Timer.After(0, ReflowRegionPills)
    end)

    sec1a.orderedCards[#sec1a.orderedCards + 1] = c1_regions
    page1.orderedCards[#page1.orderedCards + 1] = c1_regions
    root.allControls[#root.allControls + 1] = c1_regions

    -- Card 1.3: Hide Full 5/5 Groups (2-Pill Segmented Switch)
    local c1_hideFull = CreateCardRow(sec1a, 62,
        "Hide Full 5/5 Groups",
        "Automatically hides full 5/5 party listings and delisted groups from search results."
    )
    AttachSegmentedSwitchToCard(c1_hideFull,
        function() return EnsureDB().hideFullGroups end,
        function(val)
            EnsureDB().hideFullGroups = val
            DynamicGroup:RefreshLFGResults()
        end
    )
    sec1a.orderedCards[#sec1a.orderedCards + 1] = c1_hideFull
    page1.orderedCards[#page1.orderedCards + 1] = c1_hideFull
    root.allControls[#root.allControls + 1] = c1_hideFull

    -- Card 1.5: Minimum M+ Rating Filter (EUI-Style Dropdown)
    local c1_score = CreateCardRow(sec1a, 62,
        "Minimum M+ Rating Filter",
        "Hides groups whose leader is below your Mythic+ rating threshold."
    )
    AttachDropdownToCard(c1_score, 205, {
        { value = 0,    label = "No Minimum (0+)" },
        { value = 1500, label = "1500+ Mythic+ Rating" },
        { value = 2000, label = "2000+ Mythic+ Rating" },
        { value = 2500, label = "2500+ Mythic+ Rating" },
        { value = 2800, label = "2800+ Mythic+ Rating" },
        { value = 3000, label = "3000+ Mythic+ Rating" },
    }, function() return tonumber(EnsureDB().minLeaderScore) or 0 end, function(val)
        EnsureDB().minLeaderScore = val
        DynamicGroup:RefreshLFGResults()
    end)
    sec1a.orderedCards[#sec1a.orderedCards + 1] = c1_score
    page1.orderedCards[#page1.orderedCards + 1] = c1_score
    root.allControls[#root.allControls + 1] = c1_score

    -- Card 1.6: Premade Role & Utility Filters (Multi-Toggle Menu Button)
    local c1_roleFit = CreateCardRow(sec1a, 62,
        "Premade Role & Utility Filters",
        "Filter by open Tank/Healer/DPS slots, no duplicate class, or Lust/CR."
    )
    local roleFilterBtn = CreateFrame("Button", nil, c1_roleFit, "BackdropTemplate")
    roleFilterBtn:SetSize(210, 26)
    roleFilterBtn:SetPoint("TOPRIGHT", c1_roleFit, "TOPRIGHT", -14, -17)
    roleFilterBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    roleFilterBtn:SetBackdropColor(0.059, 0.071, 0.094, 0.98)
    roleFilterBtn:SetBackdropBorderColor(0.145, 0.165, 0.212, 1.00)
    AnchorCardTextToRightWidget(c1_roleFit, roleFilterBtn)

    roleFilterBtn.label = roleFilterBtn:CreateFontString(nil, "OVERLAY")
    SetSafeFont(roleFilterBtn.label, 11, "")
    roleFilterBtn.label:SetPoint("LEFT", 10, 0)
    roleFilterBtn.label:SetPoint("RIGHT", -24, 0)
    roleFilterBtn.label:SetJustifyH("LEFT")
    roleFilterBtn.label:SetWordWrap(false)
    roleFilterBtn.label:SetTextColor(0.92, 0.95, 0.99)

    roleFilterBtn.chevron = roleFilterBtn:CreateTexture(nil, "ARTWORK")
    roleFilterBtn.chevron:SetSize(12, 12)
    roleFilterBtn.chevron:SetPoint("RIGHT", roleFilterBtn, "RIGHT", -8, 0)
    roleFilterBtn.chevron:SetTexture(ICON_CHEVRON_DOWN)
    if roleFilterBtn.chevron.SetSnapToPixelGrid then roleFilterBtn.chevron:SetSnapToPixelGrid(false) end
    if roleFilterBtn.chevron.SetTexelSnappingBias then roleFilterBtn.chevron:SetTexelSnappingBias(0) end

    function roleFilterBtn:SetChevronOpen(isOpen)
        self.isOpen = isOpen and true or false
        local ar, ag, ab = GetSuiteAccent()
        self.chevron:SetTexture(isOpen and ICON_CHEVRON_UP or ICON_CHEVRON_DOWN)
        self.chevron:SetVertexColor(ar, ag, ab, (isOpen or self:IsMouseOver()) and 1.0 or 0.90)
        if isOpen then
            self:SetBackdropBorderColor(ar, ag, ab, 0.95)
        else
            self:SetBackdropBorderColor(0.145, 0.165, 0.212, 1.00)
        end
    end

    function roleFilterBtn:RefreshValue()
        SetSafeFont(self.label, 11, "")
        local summary = GetUtilityFilterSummary(EnsureDB(), false)
        self.label:SetText(summary)
        self:SetChevronOpen(activeFilterPopover and activeFilterPopover:IsShown() and activeFilterPopover.anchorBtn == self)
    end

    roleFilterBtn:SetScript("OnEnter", function(self)
        local ar, ag, ab = GetSuiteAccent()
        self:SetBackdropBorderColor(ar, ag, ab, 0.85)
    end)
    roleFilterBtn:SetScript("OnLeave", function(self)
        if not (activeFilterPopover and activeFilterPopover:IsShown() and activeFilterPopover.anchorBtn == self) then
            self:SetBackdropBorderColor(0.145, 0.165, 0.212, 1.00)
        end
    end)
    roleFilterBtn:SetScript("OnClick", function(self)
        ShowFilterPopover(self)
    end)
    roleFilterBtn:SetScript("OnHide", function(self)
        if activeFilterPopover and activeFilterPopover.anchorBtn == self then
            CloseActiveDropdown()
        end
    end)
    roleFilterBtn:RefreshValue()
    c1_roleFit.dropdown = roleFilterBtn

    sec1a.orderedCards[#sec1a.orderedCards + 1] = c1_roleFit
    page1.orderedCards[#page1.orderedCards + 1] = c1_roleFit
    root.allControls[#root.allControls + 1] = c1_roleFit

    -- Card 1.4: Sort LFG Results By (EUI-Style Dropdown)
    local c1_sort = CreateCardRow(sec1b, 62,
        "Sort LFG Results By",
        "Prioritise groups by role fit and utility, M+ rating, or open slots."
    )
    AttachDropdownToCard(c1_sort, 220, {
        { value = "SMART_HIDE_FULL", label = "Smart Sort (Role Fit > Lust/CR > M+ Rating)" },
        { value = "SCORE_DESC",      label = "Leader Mythic+ Rating (High to Low)" },
        { value = "OPEN_SLOTS",      label = "Group Size (Most Open Slots First)" },
        { value = "BLIZZARD",        label = "Standard Blizzard Order" },
    }, function() return EnsureDB().sortMode or "SMART_HIDE_FULL" end, function(val)
        local d = EnsureDB()
        d.sortMode = val
        d.smartSort = (val ~= "BLIZZARD")
        DynamicGroup:RefreshLFGResults()
    end)
    sec1b.orderedCards[#sec1b.orderedCards + 1] = c1_sort
    page1.orderedCards[#page1.orderedCards + 1] = c1_sort
    root.allControls[#root.allControls + 1] = c1_sort

    -- Card 1.7: Show Region & M+ Rating Badge (2-Pill Segmented Switch)
    local c1_badges = CreateCardRow(sec1b, 62,
        "Show Region & M+ Rating Badge",
        "Shows the leader's datacentre region and Mythic+ rating in the top-right corner of each listing."
    )
    AttachSegmentedSwitchToCard(c1_badges,
        function()
            local d = EnsureDB()
            return (d.showEntryOverlay ~= false) and (d.overlayMode ~= "OFF")
        end,
        function(val)
            local d = EnsureDB()
            d.showEntryOverlay = val and true or false
            d.overlayMode = val and "COMPACT" or "OFF"
            DynamicGroup:RefreshLFGResults()
        end
    )
    sec1b.orderedCards[#sec1b.orderedCards + 1] = c1_badges
    page1.orderedCards[#page1.orderedCards + 1] = c1_badges
    root.allControls[#root.allControls + 1] = c1_badges

    -- Card 1.8: Remember Last Search Text (2-Pill Segmented Switch)
    local c1_remember = CreateCardRow(sec1b, 62,
        "Remember Last Search Text",
        "Restores your last Premade LFG search filter text when reopening Group Finder."
    )
    AttachSegmentedSwitchToCard(c1_remember,
        function() return EnsureDB().rememberSearchText end,
        function(val) EnsureDB().rememberSearchText = val end
    )
    sec1b.orderedCards[#sec1b.orderedCards + 1] = c1_remember
    page1.orderedCards[#page1.orderedCards + 1] = c1_remember
    root.allControls[#root.allControls + 1] = c1_remember

    -- Card 1.9: One-Click Double-Click Sign Up (2-Pill Segmented Switch)
    local c1_dblClick = CreateCardRow(sec1b, 62,
        "One-Click Double-Click Sign Up",
        "Double-click any Premade LFG search result entry to open the Sign-Up window immediately."
    )
    AttachSegmentedSwitchToCard(c1_dblClick,
        function() return EnsureDB().doubleClickSignUp end,
        function(val) EnsureDB().doubleClickSignUp = val end
    )
    sec1b.orderedCards[#sec1b.orderedCards + 1] = c1_dblClick
    page1.orderedCards[#page1.orderedCards + 1] = c1_dblClick
    root.allControls[#root.allControls + 1] = c1_dblClick

    -- ========================================================================
    -- TAB 2: Whisper Auto-Invite & Roles
    -- ========================================================================
    local page2 = root.tabPages[2]
    local sec2a = CreateSectionBox(
        page2,
        "WHISPER KEYWORD AUTO-INVITE ENGINE",
        "Auto-invite whisper keywords and convert 5-player parties to raids.",
        root
    )
    local sec2b = CreateSectionBox(
        page2,
        "RAID & PARTY COORDINATION TOOLS",
        "Trusted raid assistant promotions and quick role check confirmations.",
        root
    )

    -- Card 2.1: Enable Whisper Auto-Invite + Hybrid Inline Sub-Drawer (Item #37)
    local c2_whisper = CreateCardRow(sec2a, 62,
        "Enable Whisper Auto-Invite",
        "Automatically sends a party/raid invite when a player whispers one of your trigger keywords."
    )

    local whisperSwitch = AttachSegmentedSwitchToCard(c2_whisper,
        function() return EnsureDB().enableWhisperInvite end,
        function(val)
            local db = EnsureDB()
            db.enableWhisperInvite = val
            if val then
                db.whisperDrawerExpanded = true
            end
            SyncWhisperInviteSettings(db)
            if root.UpdateWhisperDrawerLayout then root.UpdateWhisperDrawerLayout() end
            if root.scrollHolder and root.scrollHolder.UpdateThumb then
                root.scrollHolder.UpdateThumb()
            end
        end
    )
    AnchorCardTextToRightWidget(c2_whisper, whisperSwitch)

    local whisperBar = CreateSubDrawerToggleBar(
        c2_whisper,
        2,
        function() return EnsureDB().whisperDrawerExpanded ~= false end,
        function(exp) EnsureDB().whisperDrawerExpanded = exp end,
        function()
            if root.UpdateWhisperDrawerLayout then root.UpdateWhisperDrawerLayout() end
            if root.scrollHolder and root.scrollHolder.UpdateThumb then
                root.scrollHolder.UpdateThumb()
            end
        end
    )

    -- Recessed Sub-Drawer Container holding 2 Nested Sub-Setting Cards (PANEL_BG #090A0D, 1px CELL_BORDER, 2px Suite Accent left bar, 5x5 pip)
    local whisperDrawer = CreateFrame("Frame", nil, c2_whisper)
    whisperDrawer:SetPoint("TOPLEFT", c2_whisper, "TOPLEFT", 10, -88)
    whisperDrawer:SetPoint("TOPRIGHT", c2_whisper, "TOPRIGHT", -10, -88)
    whisperDrawer:SetHeight(88)

    local kwCard = CreateFrame("Frame", nil, whisperDrawer, "BackdropTemplate")
    kwCard:SetPoint("TOPLEFT", whisperDrawer, "TOPLEFT", 0, 0)
    kwCard:SetPoint("TOPRIGHT", whisperDrawer, "TOPRIGHT", 0, 0)
    kwCard:SetHeight(42)
    kwCard:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    kwCard:SetBackdropColor(0.035, 0.039, 0.051, 0.99) -- PANEL_BG #090A0D
    kwCard:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95) -- CELL_BORDER #252A36

    whisperDrawer.accentBar = kwCard:CreateTexture(nil, "OVERLAY")
    whisperDrawer.accentBar:SetWidth(2)
    whisperDrawer.accentBar:SetPoint("TOPLEFT", kwCard, "TOPLEFT", 0, 0)
    whisperDrawer.accentBar:SetPoint("BOTTOMLEFT", kwCard, "BOTTOMLEFT", 0, 0)

    local scopeCard = CreateFrame("Frame", nil, whisperDrawer, "BackdropTemplate")
    scopeCard:SetPoint("TOPLEFT", whisperDrawer, "TOPLEFT", 0, -46)
    scopeCard:SetPoint("TOPRIGHT", whisperDrawer, "TOPRIGHT", 0, -46)
    scopeCard:SetHeight(42)
    scopeCard:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    scopeCard:SetBackdropColor(0.035, 0.039, 0.051, 0.99) -- PANEL_BG #090A0D
    scopeCard:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95) -- CELL_BORDER #252A36

    whisperDrawer.accentBar2 = scopeCard:CreateTexture(nil, "OVERLAY")
    whisperDrawer.accentBar2:SetWidth(2)
    whisperDrawer.accentBar2:SetPoint("TOPLEFT", scopeCard, "TOPLEFT", 0, 0)
    whisperDrawer.accentBar2:SetPoint("BOTTOMLEFT", scopeCard, "BOTTOMLEFT", 0, 0)

    -- Sub-Row 1: 5x5 Suite Accent Pip + Trigger Keywords
    local kwPip = kwCard:CreateTexture(nil, "ARTWORK")
    kwPip:SetSize(5, 5)
    kwPip:SetPoint("LEFT", kwCard, "LEFT", 14, 0)
    whisperDrawer.kwPip = kwPip

    local kwBox = CreateFrame("EditBox", nil, kwCard, "BackdropTemplate")
    kwBox:SetSize(190, 24)
    kwBox:SetPoint("RIGHT", kwCard, "RIGHT", -78, 0)
    kwBox:SetAutoFocus(false)
    kwBox:SetMaxLetters(100)
    kwBox:SetTextInsets(8, 8, 0, 0)
    SetSafeFont(kwBox, 11, "")
    kwBox:SetTextColor(0.95, 0.97, 1.00)
    kwBox:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    kwBox:SetBackdropColor(0.04, 0.05, 0.08, 0.98)
    kwBox:SetBackdropBorderColor(0.18, 0.21, 0.28, 1.00)
    kwBox:SetText(EnsureDB().whisperKeywords or "inv, invite, 123")

    local kwLabel = kwCard:CreateFontString(nil, "OVERLAY")
    SetSafeFont(kwLabel, 11, "")
    kwLabel:SetPoint("LEFT", kwPip, "RIGHT", 8, 0)
    kwLabel:SetPoint("RIGHT", kwBox, "LEFT", -12, 0)
    kwLabel:SetJustifyH("LEFT")
    kwLabel:SetWordWrap(false)
    kwLabel:SetTextColor(0.84, 0.89, 0.95)
    kwLabel:SetText("Trigger Keywords")

    local saveKwBtn = CreateFrame("Button", nil, kwCard, "BackdropTemplate")
    saveKwBtn:SetSize(60, 24)
    saveKwBtn:SetPoint("RIGHT", kwCard, "RIGHT", -12, 0)
    saveKwBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    saveKwBtn.label = saveKwBtn:CreateFontString(nil, "OVERLAY")
    SetSafeFont(saveKwBtn.label, 11, "")
    saveKwBtn.label:SetPoint("CENTER", 0, 0)
    saveKwBtn.label:SetText("Save")

    local function CommitKeywords()
        local val = kwBox:GetText() or "inv, invite, 123"
        if val:match("^%s*$") then val = "inv, invite, 123" end
        EnsureDB().whisperKeywords = val
        kwBox:SetText(val)
        kwBox:ClearFocus()
        PrintMsg("Saved whisper auto-invite keywords: " .. val)
    end
    kwBox:SetScript("OnEnterPressed", CommitKeywords)
    kwBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    saveKwBtn:SetScript("OnClick", CommitKeywords)
    root.kwEditBox = kwBox
    root.saveKwBtn = saveKwBtn

    -- Sub-Row 2: 5x5 Suite Accent Pip + Accept Whispers From: [ Anyone | Guild & Friends Only ]
    local scopePip = scopeCard:CreateTexture(nil, "ARTWORK")
    scopePip:SetSize(5, 5)
    scopePip:SetPoint("LEFT", scopeCard, "LEFT", 14, 0)
    whisperDrawer.scopePip = scopePip

    local scopeWrap = CreateFrame("Frame", nil, scopeCard, "BackdropTemplate")
    scopeWrap:SetSize(272, 24)
    scopeWrap:SetPoint("RIGHT", scopeCard, "RIGHT", -12, 0)
    scopeWrap:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    scopeWrap:SetBackdropColor(0.04, 0.05, 0.08, 0.98)
    scopeWrap:SetBackdropBorderColor(0.18, 0.21, 0.28, 1.00)

    local scopeLabel = scopeCard:CreateFontString(nil, "OVERLAY")
    SetSafeFont(scopeLabel, 11, "")
    scopeLabel:SetPoint("LEFT", scopePip, "RIGHT", 8, 0)
    scopeLabel:SetPoint("RIGHT", scopeWrap, "LEFT", -12, 0)
    scopeLabel:SetJustifyH("LEFT")
    scopeLabel:SetWordWrap(false)
    scopeLabel:SetTextColor(0.84, 0.89, 0.95)
    scopeLabel:SetText("Accept Whispers From")

    local anyBtn = CreateFrame("Button", nil, scopeWrap, "BackdropTemplate")
    anyBtn:SetHeight(22)
    anyBtn:SetPoint("LEFT", scopeWrap, "LEFT", 1, 0)
    anyBtn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    anyBtn.check = anyBtn:CreateTexture(nil, "ARTWORK")
    anyBtn.check:SetSize(6, 6)
    anyBtn.check:SetColorTexture(1, 1, 1, 1)
    anyBtn.check:SetPoint("LEFT", anyBtn, "LEFT", 10, 0)
    anyBtn.label = anyBtn:CreateFontString(nil, "OVERLAY")
    SetSafeFont(anyBtn.label, 10, "")
    anyBtn.label:SetText("Anyone")

    local gfBtn = CreateFrame("Button", nil, scopeWrap, "BackdropTemplate")
    gfBtn:SetHeight(22)
    gfBtn:SetPoint("RIGHT", scopeWrap, "RIGHT", -1, 0)
    gfBtn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    gfBtn.check = gfBtn:CreateTexture(nil, "ARTWORK")
    gfBtn.check:SetSize(6, 6)
    gfBtn.check:SetColorTexture(1, 1, 1, 1)
    gfBtn.check:SetPoint("LEFT", gfBtn, "LEFT", 10, 0)
    gfBtn.label = gfBtn:CreateFontString(nil, "OVERLAY")
    SetSafeFont(gfBtn.label, 10, "")
    gfBtn.label:SetText("Guild & Friends Only")

    function scopeWrap:RefreshScope()
        SetSafeFont(anyBtn.label, 10, "")
        SetSafeFont(gfBtn.label, 10, "")

        local rawAny = (anyBtn.label.GetUnboundedStringWidth and anyBtn.label:GetUnboundedStringWidth()) or anyBtn.label:GetStringWidth() or 44
        local rawGf  = (gfBtn.label.GetUnboundedStringWidth and gfBtn.label:GetUnboundedStringWidth()) or gfBtn.label:GetStringWidth() or 116
        local anyW = math.max(88, math.ceil(rawAny + 34))
        local gfW  = math.max(158, math.ceil(rawGf + 34))
        local totalScopeW = anyW + gfW + 3
        anyBtn:SetWidth(anyW)
        gfBtn:SetWidth(gfW)
        self:SetSize(totalScopeW, 24)
        kwBox:ClearAllPoints()
        kwBox:SetPoint("RIGHT", kwCard, "RIGHT", -78, 0)
        kwBox:SetWidth(totalScopeW - 66)

        local db = EnsureDB()
        local isAnyone = (db.whisperInviteScope == "ANYONE")
        local ar, ag, ab = GetSuiteAccent()
        whisperDrawer.accentBar:SetColorTexture(ar, ag, ab, 1)
        if whisperDrawer.accentBar2 then whisperDrawer.accentBar2:SetColorTexture(ar, ag, ab, 1) end
        kwPip:SetColorTexture(ar, ag, ab, 0.90)
        scopePip:SetColorTexture(ar, ag, ab, 0.90)
        saveKwBtn:SetBackdropColor(ar * 0.20, ag * 0.20, ab * 0.20, 0.96)
        saveKwBtn:SetBackdropBorderColor(ar, ag, ab, 0.90)
        saveKwBtn.label:SetTextColor(ar, ag, ab, 1)

        if isAnyone then
            anyBtn:SetBackdropColor(ar * ((_G.DynamicSuiteDB and _G.DynamicSuiteDB.global and _G.DynamicSuiteDB.global.pillFillAlpha) or 0.42), ag * ((_G.DynamicSuiteDB and _G.DynamicSuiteDB.global and _G.DynamicSuiteDB.global.pillFillAlpha) or 0.42), ab * ((_G.DynamicSuiteDB and _G.DynamicSuiteDB.global and _G.DynamicSuiteDB.global.pillFillAlpha) or 0.42), 0.96)
            anyBtn:SetBackdropBorderColor(ar, ag, ab, 0.95)
            anyBtn.check:ClearAllPoints()
            anyBtn.check:SetPoint("LEFT", anyBtn, "LEFT", 8, 0)
            anyBtn.check:SetVertexColor(ar, ag, ab, 1)
            anyBtn.check:Hide()
            anyBtn.label:ClearAllPoints()
            anyBtn.label:SetPoint("CENTER", anyBtn, "CENTER", 0, 0)
            anyBtn.label:SetTextColor(0.98, 0.99, 1.00)

            gfBtn:SetBackdropColor(0, 0, 0, 0)
            gfBtn:SetBackdropBorderColor(0, 0, 0, 0)
            gfBtn.check:Hide()
            gfBtn.label:ClearAllPoints()
            gfBtn.label:SetPoint("CENTER", gfBtn, "CENTER", 0, 0)
            gfBtn.label:SetTextColor(0.55, 0.60, 0.68)
        else
            anyBtn:SetBackdropColor(0, 0, 0, 0)
            anyBtn:SetBackdropBorderColor(0, 0, 0, 0)
            anyBtn.check:Hide()
            anyBtn.label:ClearAllPoints()
            anyBtn.label:SetPoint("CENTER", anyBtn, "CENTER", 0, 0)
            anyBtn.label:SetTextColor(0.55, 0.60, 0.68)

            gfBtn:SetBackdropColor(ar * ((_G.DynamicSuiteDB and _G.DynamicSuiteDB.global and _G.DynamicSuiteDB.global.pillFillAlpha) or 0.42), ag * ((_G.DynamicSuiteDB and _G.DynamicSuiteDB.global and _G.DynamicSuiteDB.global.pillFillAlpha) or 0.42), ab * ((_G.DynamicSuiteDB and _G.DynamicSuiteDB.global and _G.DynamicSuiteDB.global.pillFillAlpha) or 0.42), 0.96)
            gfBtn:SetBackdropBorderColor(ar, ag, ab, 0.95)
            gfBtn.check:ClearAllPoints()
            gfBtn.check:SetPoint("LEFT", gfBtn, "LEFT", 8, 0)
            gfBtn.check:SetVertexColor(ar, ag, ab, 1)
            gfBtn.check:Hide()
            gfBtn.label:ClearAllPoints()
            gfBtn.label:SetPoint("CENTER", gfBtn, "CENTER", 0, 0)
            gfBtn.label:SetTextColor(0.98, 0.99, 1.00)
        end
    end

    anyBtn:SetScript("OnClick", function()
        local db = EnsureDB()
        db.whisperInviteScope = "ANYONE"
        SyncWhisperInviteSettings(db)
        scopeWrap:RefreshScope()
    end)
    gfBtn:SetScript("OnClick", function()
        local db = EnsureDB()
        db.whisperInviteScope = "GUILD_AND_FRIENDS"
        SyncWhisperInviteSettings(db)
        scopeWrap:RefreshScope()
    end)

    c2_whisper.whisperDrawer = whisperDrawer
    c2_whisper.scopeWrap = scopeWrap

    local function UpdateWhisperDrawerLayout()
        local db = EnsureDB()
        local isOn = db.enableWhisperInvite and true or false
        local isExp = (db.whisperDrawerExpanded ~= false)
        local ar, ag, ab = GetSuiteAccent()

        whisperDrawer.accentBar:SetColorTexture(ar, ag, ab, 1)
        if whisperDrawer.accentBar2 then whisperDrawer.accentBar2:SetColorTexture(ar, ag, ab, 1) end
        kwPip:SetColorTexture(ar, ag, ab, 0.90)
        scopePip:SetColorTexture(ar, ag, ab, 0.90)
        saveKwBtn:SetBackdropColor(ar * 0.20, ag * 0.20, ab * 0.20, 0.96)
        saveKwBtn:SetBackdropBorderColor(ar, ag, ab, 0.90)
        saveKwBtn.label:SetTextColor(ar, ag, ab, 1)

        AnchorCardTextToRightWidget(c2_whisper, whisperSwitch)
        if isOn then
            whisperBar:Show()
            whisperBar:RefreshValue()
            if isExp then
                whisperDrawer:Show()
                c2_whisper:SetHeight(184)
                c2_whisper:SetBackdropBorderColor(ar, ag, ab, 0.85)
            else
                whisperDrawer:Hide()
                c2_whisper:SetHeight(90)
                c2_whisper:SetBackdropBorderColor(0.145, 0.165, 0.212, 1.00)
            end
        else
            whisperBar:Hide()
            whisperDrawer:Hide()
            c2_whisper:SetHeight(62)
            c2_whisper:SetBackdropBorderColor(0.145, 0.165, 0.212, 1.00)
        end
        scopeWrap:RefreshScope()
        LayoutPageCards(page2)
    end
    root.UpdateWhisperDrawerLayout = UpdateWhisperDrawerLayout
    sec2a.orderedCards[#sec2a.orderedCards + 1] = c2_whisper
    page2.orderedCards[#page2.orderedCards + 1] = c2_whisper
    root.allControls[#root.allControls + 1] = c2_whisper

    -- Card 2.2: Auto-Convert Party to Raid Above 5 Players
    local c2_convert = CreateCardRow(sec2a, 62,
        "Auto-Convert Party to Raid Above 5 Players",
        "Converts your 5-player party into a raid when a 6th player whispers your invite keyword."
    )
    AttachSegmentedSwitchToCard(c2_convert,
        function() return EnsureDB().autoConvertToRaid end,
        function(val) EnsureDB().autoConvertToRaid = val end
    )
    sec2a.orderedCards[#sec2a.orderedCards + 1] = c2_convert
    page2.orderedCards[#page2.orderedCards + 1] = c2_convert
    root.allControls[#root.allControls + 1] = c2_convert

    -- Card 2.3: Auto-Promote Friends/Tanks
    local c2_promote = CreateCardRow(sec2b, 62,
        "Auto-Promote Friends/Tanks",
        "Grants Raid Assistant (A) to Battle.net Friends, Guildmates, and Tanks when you are Leader."
    )
    AttachSegmentedSwitchToCard(c2_promote,
        function() return EnsureDB().autoPromoteFriendsTanks end,
        function(val)
            EnsureDB().autoPromoteFriendsTanks = val
            if val then HandleAutoPromoteRoster() end
        end
    )
    sec2b.orderedCards[#sec2b.orderedCards + 1] = c2_promote
    page2.orderedCards[#page2.orderedCards + 1] = c2_promote
    root.allControls[#root.allControls + 1] = c2_promote

    -- Card 2.4: Auto-Accept Role Check
    local c2_roleCheck = CreateCardRow(sec2b, 62,
        "Auto-Accept Role Check",
        "Confirms your active specialisation role out of combat after a brief delay (hold Shift to skip)."
    )
    local rcSwitch = AttachSegmentedSwitchToCard(c2_roleCheck,
        function() return EnsureDB().autoAcceptRoleCheck == true end,
        function(val) EnsureDB().autoAcceptRoleCheck = (val == true) end
    )
    local rcYieldNote = c2_roleCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    SetSafeFont(rcYieldNote, 10, "")
    rcYieldNote:SetPoint("TOPLEFT", c2_roleCheck.desc, "BOTTOMLEFT", 0, -4)
    rcYieldNote:SetPoint("RIGHT", rcSwitch, "LEFT", -12, 0)
    rcYieldNote:SetJustifyH("LEFT")
    rcYieldNote:SetWordWrap(true)
    rcYieldNote:SetMaxLines(2)
    local yr, yg, yb = GetSuiteAccent()
    rcYieldNote:SetTextColor(yr, yg, yb, 1.0)
    rcYieldNote:Hide()
    c2_roleCheck.yieldNote = rcYieldNote
    function c2_roleCheck:RefreshValue()
        local yieldAddon, friendlyName = DynamicGroup:GetRoleCheckYieldAddon()
        if yieldAddon then
            local arR, arG, arB = GetSuiteAccent()
            self.yieldNote:SetTextColor(arR, arG, arB, 1.0)
            local hint = (_G.DynamicSuite and _G.DynamicSuite._isHubLoaded)
                and "Override in /ds conflicts."
                or ("Disable in " .. tostring(friendlyName) .. " to use DynamicGroup.")
            self.yieldNote:SetText("Auto-yielding to " .. tostring(friendlyName) .. " (handling Role Checks). " .. hint)
            self.yieldNote:Show()
            self.baseHeight = 94
            self:SetHeight(94)
        else
            self.yieldNote:Hide()
            self.baseHeight = 62
            self:SetHeight(62)
        end
    end
    sec2b.orderedCards[#sec2b.orderedCards + 1] = c2_roleCheck
    page2.orderedCards[#page2.orderedCards + 1] = c2_roleCheck
    root.allControls[#root.allControls + 1] = c2_roleCheck

    -- ========================================================================
    -- TAB 3: Party & Keystone Automation
    -- ========================================================================
    local page3 = root.tabPages[3]
    local sec3a = CreateSectionBox(
        page3,
        "INCOMING INVITES & KEYSTONE PEDESTAL",
        "Auto-accept trusted invites, protect active queues, and auto-slot M+ keystones.",
        root
    )
    local sec3b = CreateSectionBox(
        page3,
        "ONE-CLICK SIGN-UP, AUTO-ROLE & SEARCH REFRESH",
        "Streamline Premade LFG sign-ups with instant apply, auto-role, and note pre-fill.",
        root
    )

    -- Card 3.1: Auto-Accept Party & Raid Invites (EUI-Style Dropdown)
    local c3_incoming = CreateCardRow(sec3a, 62,
        "Auto-Accept Party & Raid Invites",
        "Auto-accept group invites from Friends, Battle.net, or Guildmates."
    )
    AttachDropdownToCard(c3_incoming, 220, {
        { value = "FRIENDS_AND_GUILD", label = "Friends, Battle.net & Guild (Recommended)" },
        { value = "FRIENDS_ONLY",      label = "Friends & Battle.net Only" },
        { value = "GUILD_ONLY",        label = "Guild Members Only" },
        { value = "OFF",               label = "Disabled (Manual Accept)" },
    }, function() return EnsureDB().incomingInviteMode or "FRIENDS_AND_GUILD" end, function(val)
        EnsureDB().incomingInviteMode = val
    end)
    sec3a.orderedCards[#sec3a.orderedCards + 1] = c3_incoming
    page3.orderedCards[#page3.orderedCards + 1] = c3_incoming
    root.allControls[#root.allControls + 1] = c3_incoming

    -- Card 3.2: Active LFG & Delve Queue Protection Shield
    local c3_shield = CreateCardRow(sec3a, 62,
        "Active LFG & Delve Queue Protection Shield",
        "Prevents auto-accepting party invites while queued in Dungeon Finder, Raid Finder, or PvP."
    )
    AttachSegmentedSwitchToCard(c3_shield,
        function() return EnsureDB().protectActiveQueues end,
        function(val) EnsureDB().protectActiveQueues = val end
    )
    sec3a.orderedCards[#sec3a.orderedCards + 1] = c3_shield
    page3.orderedCards[#page3.orderedCards + 1] = c3_shield
    root.allControls[#root.allControls + 1] = c3_shield

    -- Card 3.3: Auto-Insert Mythic+ Keystone
    local c3_keystone = CreateCardRow(sec3a, 62,
        "Auto-Insert Mythic+ Keystone",
        "Automatically slots your Mythic+ Keystone from your bags when opening the Font of Power."
    )
    AttachSegmentedSwitchToCard(c3_keystone,
        function() return EnsureDB().autoInsertKeystone end,
        function(val) EnsureDB().autoInsertKeystone = val end
    )
    sec3a.orderedCards[#sec3a.orderedCards + 1] = c3_keystone
    page3.orderedCards[#page3.orderedCards + 1] = c3_keystone
    root.allControls[#root.allControls + 1] = c3_keystone

    -- Card 3.3b: !keys Mythic+ Keystone Auto-Responder
    local c3_keysRespond = CreateCardRow(sec3a, 62,
        "Auto-Respond to '!keys' in Party & Raid",
        "Links your owned Mythic+ Keystone when someone types !keys in Party, Raid, or Instance chat."
    )
    AttachSegmentedSwitchToCard(c3_keysRespond,
        function() return EnsureDB().autoRespondKeys ~= false end,
        function(val) EnsureDB().autoRespondKeys = val end
    )
    sec3a.orderedCards[#sec3a.orderedCards + 1] = c3_keysRespond
    page3.orderedCards[#page3.orderedCards + 1] = c3_keysRespond
    root.allControls[#root.allControls + 1] = c3_keysRespond

    local c3_keysGuild = CreateCardRow(sec3a, 62,
        "Also Respond to '!keys' in Guild Chat",
        "Links your owned Mythic+ Keystone when a guildmate types !keys or !key in Guild chat."
    )
    AttachSegmentedSwitchToCard(c3_keysGuild,
        function() return EnsureDB().autoRespondKeysGuild ~= false end,
        function(val) EnsureDB().autoRespondKeysGuild = val end
    )
    sec3a.orderedCards[#sec3a.orderedCards + 1] = c3_keysGuild
    page3.orderedCards[#page3.orderedCards + 1] = c3_keysGuild
    root.allControls[#root.allControls + 1] = c3_keysGuild

    -- Card 3.3c: Dungeon Joined & Group Full Teleport Toast
    local c3_tpToast = CreateCardRow(sec3a, 106,
        "Dungeon Joined & Group Full Teleport Toast",
        "Shows a dungeon teleport alert when hosting or joining a Premade Group (follows Shared Alert Toast settings)."
    )
    local tpToastSwitch = AttachSegmentedSwitchToCard(c3_tpToast,
        function() return EnsureDB().showGroupTeleportToast ~= false end,
        function(val)
            EnsureDB().showGroupTeleportToast = val and true or false
            if not val then
                DynamicGroup:HideTeleportToast()
            end
            if _G.DynamicSuite and type(_G.DynamicSuite.RefreshHeaderStatus) == "function" then
                pcall(_G.DynamicSuite.RefreshHeaderStatus)
            end
        end
    )
    AnchorCardTextToRightWidget(c3_tpToast, tpToastSwitch)

    local function CreateToastPreviewBtn(btnLabel, anchorRel, offsetX, onClickFn, btnW)
        local btn = CreateFrame("Button", nil, c3_tpToast, "BackdropTemplate")
        btn:SetSize(btnW or 98, 22)
        if anchorRel then
            btn:SetPoint("LEFT", anchorRel, "RIGHT", offsetX or 8, 0)
        else
            btn:SetPoint("BOTTOMLEFT", c3_tpToast, "BOTTOMLEFT", 14, 10)
        end
        btn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        local ar0, ag0, ab0 = GetSuiteAccent()
        btn:SetBackdropColor(ar0 * 0.20, ag0 * 0.20, ab0 * 0.20, 0.96)
        btn:SetBackdropBorderColor(ar0, ag0, ab0, 0.90)
        btn.label = btn:CreateFontString(nil, "OVERLAY")
        SetSafeFont(btn.label, 11, "")
        btn.label:SetPoint("CENTER", 0, 0)
        btn.label:SetText(btnLabel)
        btn.label:SetTextColor(ar0, ag0, ab0, 1)
        btn:SetScript("OnEnter", function(s)
            local ar, ag, ab = GetSuiteAccent()
            s:SetBackdropColor(ar * 0.32, ag * 0.32, ab * 0.32, 0.98)
            s:SetBackdropBorderColor(ar, ag, ab, 1.0)
            if s.label then s.label:SetTextColor(1, 1, 1, 1) end
        end)
        btn:SetScript("OnLeave", function(s)
            local ar, ag, ab = GetSuiteAccent()
            s:SetBackdropColor(ar * 0.20, ag * 0.20, ab * 0.20, 0.96)
            s:SetBackdropBorderColor(ar, ag, ab, 0.90)
            if s.label then s.label:SetTextColor(ar, ag, ab, 1) end
        end)
        btn:SetScript("OnClick", onClickFn)
        return btn
    end

    local testJoinBtn = CreateToastPreviewBtn("Test Join (3/5)", nil, 0, function()
        DynamicGroup:TriggerTeleportToastPreview("JOIN")
    end, 104)
    local testFullBtn = CreateToastPreviewBtn("Test Full (5/5)", testJoinBtn, 8, function()
        DynamicGroup:TriggerTeleportToastPreview("FULL")
    end, 104)
    root.actionButtons[#root.actionButtons + 1] = testJoinBtn
    root.actionButtons[#root.actionButtons + 1] = testFullBtn

    sec3a.orderedCards[#sec3a.orderedCards + 1] = c3_tpToast
    page3.orderedCards[#page3.orderedCards + 1] = c3_tpToast
    root.allControls[#root.allControls + 1] = c3_tpToast

    -- Card 3.3b: Quick Sign-Up (Cursor Snap)
    local c3_oneClick = CreateCardRow(sec3b, 62,
        "Quick Sign-Up (Cursor Snap)",
        "Opens the Sign-Up box on click, pre-fills your role and note, and snaps Blizzard's Sign Up button right under your cursor for a clean confirm click (hold Shift or Alt to edit manually)."
    )
    AttachSegmentedSwitchToCard(c3_oneClick,
        function() return EnsureDB().oneClickSignUp end,
        function(val)
            EnsureDB().oneClickSignUp = val
            DynamicGroup:UpdateLFGMiniBar()
            if _G.DynamicSuite and type(_G.DynamicSuite.RefreshHeaderStatus) == "function" then
                pcall(_G.DynamicSuite.RefreshHeaderStatus)
            end
        end
    )
    sec3b.orderedCards[#sec3b.orderedCards + 1] = c3_oneClick
    page3.orderedCards[#page3.orderedCards + 1] = c3_oneClick
    root.allControls[#root.allControls + 1] = c3_oneClick

    -- Card 3.4: Auto-Select Active Role on Sign-Up
    local c3_autoRole = CreateCardRow(sec3b, 62,
        "Auto-Select Active Role on Sign-Up",
        "Automatically checks Tank, Healer, or Damager matching your active spec when signing up."
    )
    AttachSegmentedSwitchToCard(c3_autoRole,
        function() return EnsureDB().autoSelectRole end,
        function(val) EnsureDB().autoSelectRole = val end
    )
    sec3b.orderedCards[#sec3b.orderedCards + 1] = c3_autoRole
    page3.orderedCards[#page3.orderedCards + 1] = c3_autoRole
    root.allControls[#root.allControls + 1] = c3_autoRole

    -- Card 3.5: Persistent Sign-Up Note Pre-Fill + Hybrid Inline Sub-Drawer
    local c3_note = CreateCardRow(sec3b, 62,
        "Persistent Sign-Up Note Pre-Fill",
        "Pre-fills the LFG sign-up note box with your custom message and item level when applying."
    )

    local noteSwitch = AttachSegmentedSwitchToCard(c3_note,
        function() return EnsureDB().autoFillNote end,
        function(val)
            local db = EnsureDB()
            db.autoFillNote = val
            if val then
                db.noteDrawerExpanded = true
            end
            if root.UpdateNoteDrawerLayout then root.UpdateNoteDrawerLayout() end
            if root.scrollHolder and root.scrollHolder.UpdateThumb then
                root.scrollHolder.UpdateThumb()
            end
        end
    )
    AnchorCardTextToRightWidget(c3_note, noteSwitch)

    local noteBar = CreateSubDrawerToggleBar(
        c3_note,
        2,
        function() return EnsureDB().noteDrawerExpanded ~= false end,
        function(exp) EnsureDB().noteDrawerExpanded = exp end,
        function()
            if root.UpdateNoteDrawerLayout then root.UpdateNoteDrawerLayout() end
            if root.scrollHolder and root.scrollHolder.UpdateThumb then
                root.scrollHolder.UpdateThumb()
            end
        end
    )

    -- Recessed Sub-Drawer Container holding 2 Nested Sub-Setting Cards (PANEL_BG #090A0D, 1px CELL_BORDER, 2px Suite Accent left bar, 5x5 pip)
    local noteDrawer = CreateFrame("Frame", nil, c3_note)
    noteDrawer:SetPoint("TOPLEFT", c3_note, "TOPLEFT", 10, -88)
    noteDrawer:SetPoint("TOPRIGHT", c3_note, "TOPRIGHT", -10, -88)
    noteDrawer:SetHeight(88)

    local noteCard = CreateFrame("Frame", nil, noteDrawer, "BackdropTemplate")
    noteCard:SetPoint("TOPLEFT", noteDrawer, "TOPLEFT", 0, 0)
    noteCard:SetPoint("TOPRIGHT", noteDrawer, "TOPRIGHT", 0, 0)
    noteCard:SetHeight(42)
    noteCard:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    noteCard:SetBackdropColor(0.035, 0.039, 0.051, 0.99) -- PANEL_BG #090A0D
    noteCard:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95) -- CELL_BORDER #252A36

    noteDrawer.accentBar = noteCard:CreateTexture(nil, "OVERLAY")
    noteDrawer.accentBar:SetWidth(2)
    noteDrawer.accentBar:SetPoint("TOPLEFT", noteCard, "TOPLEFT", 0, 0)
    noteDrawer.accentBar:SetPoint("BOTTOMLEFT", noteCard, "BOTTOMLEFT", 0, 0)

    local ilvlCard = CreateFrame("Frame", nil, noteDrawer, "BackdropTemplate")
    ilvlCard:SetPoint("TOPLEFT", noteDrawer, "TOPLEFT", 0, -46)
    ilvlCard:SetPoint("TOPRIGHT", noteDrawer, "TOPRIGHT", 0, -46)
    ilvlCard:SetHeight(42)
    ilvlCard:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    ilvlCard:SetBackdropColor(0.035, 0.039, 0.051, 0.99) -- PANEL_BG #090A0D
    ilvlCard:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95) -- CELL_BORDER #252A36

    noteDrawer.accentBar2 = ilvlCard:CreateTexture(nil, "OVERLAY")
    noteDrawer.accentBar2:SetWidth(2)
    noteDrawer.accentBar2:SetPoint("TOPLEFT", ilvlCard, "TOPLEFT", 0, 0)
    noteDrawer.accentBar2:SetPoint("BOTTOMLEFT", ilvlCard, "BOTTOMLEFT", 0, 0)

    local notePip = noteCard:CreateTexture(nil, "ARTWORK")
    notePip:SetSize(5, 5)
    notePip:SetPoint("LEFT", noteCard, "LEFT", 14, 0)
    noteDrawer.notePip = notePip

    local noteBox = CreateFrame("EditBox", nil, noteCard, "BackdropTemplate")
    noteBox:SetSize(210, 24)
    noteBox:SetPoint("RIGHT", noteCard, "RIGHT", -78, 0)
    noteBox:SetAutoFocus(false)
    noteBox:SetMaxLetters(120)
    noteBox:SetTextInsets(8, 8, 0, 0)
    SetSafeFont(noteBox, 11, "")
    noteBox:SetTextColor(0.95, 0.97, 1.00)
    noteBox:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    noteBox:SetBackdropColor(0.04, 0.05, 0.08, 0.98)
    noteBox:SetBackdropBorderColor(0.18, 0.21, 0.28, 1.00)
    noteBox:SetText(EnsureDB().persistentNote or "")

    local noteSubLabel = noteCard:CreateFontString(nil, "OVERLAY")
    SetSafeFont(noteSubLabel, 11, "")
    noteSubLabel:SetPoint("LEFT", notePip, "RIGHT", 8, 0)
    noteSubLabel:SetPoint("RIGHT", noteBox, "LEFT", -12, 0)
    noteSubLabel:SetJustifyH("LEFT")
    noteSubLabel:SetWordWrap(false)
    noteSubLabel:SetTextColor(0.84, 0.89, 0.95)
    noteSubLabel:SetText("Custom Sign-Up Note")

    local saveNoteBtn = CreateFrame("Button", nil, noteCard, "BackdropTemplate")
    saveNoteBtn:SetSize(60, 24)
    saveNoteBtn:SetPoint("RIGHT", noteCard, "RIGHT", -12, 0)
    saveNoteBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    saveNoteBtn.label = saveNoteBtn:CreateFontString(nil, "OVERLAY")
    SetSafeFont(saveNoteBtn.label, 11, "")
    saveNoteBtn.label:SetPoint("CENTER", 0, 0)
    saveNoteBtn.label:SetText("Save")

    local function CommitNote()
        EnsureDB().persistentNote = noteBox:GetText() or ""
        noteBox:ClearFocus()
        PrintMsg("Saved persistent LFG sign-up note.")
    end
    noteBox:SetScript("OnEnterPressed", CommitNote)
    noteBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    saveNoteBtn:SetScript("OnClick", CommitNote)
    root.noteEditBox = noteBox
    root.saveNoteBtn = saveNoteBtn

    local ilvlPip = ilvlCard:CreateTexture(nil, "ARTWORK")
    ilvlPip:SetSize(5, 5)
    ilvlPip:SetPoint("LEFT", ilvlCard, "LEFT", 14, 0)
    noteDrawer.ilvlPip = ilvlPip

    local ilvlSwitch = AttachSegmentedSwitchToCard(ilvlCard,
        function() return EnsureDB().appendIlvlToNote end,
        function(val) EnsureDB().appendIlvlToNote = val end
    )
    ilvlSwitch:ClearAllPoints()
    ilvlSwitch:SetPoint("RIGHT", ilvlCard, "RIGHT", -12, 0)
    noteDrawer.toggleBtn = ilvlSwitch
    root.allControls[#root.allControls + 1] = noteDrawer

    local ilvlSubLabel = ilvlCard:CreateFontString(nil, "OVERLAY")
    SetSafeFont(ilvlSubLabel, 11, "")
    ilvlSubLabel:SetPoint("LEFT", ilvlPip, "RIGHT", 8, 0)
    ilvlSubLabel:SetPoint("RIGHT", ilvlSwitch, "LEFT", -12, 0)
    ilvlSubLabel:SetJustifyH("LEFT")
    ilvlSubLabel:SetWordWrap(false)
    ilvlSubLabel:SetTextColor(0.84, 0.89, 0.95)
    ilvlSubLabel:SetText("Include Active Spec & Item Level")

    local function UpdateNoteDrawerLayout()
        local db = EnsureDB()
        local isOn = db.autoFillNote and true or false
        local isExp = (db.noteDrawerExpanded ~= false)
        local ar, ag, ab = GetSuiteAccent()
        noteDrawer.accentBar:SetColorTexture(ar, ag, ab, 1)
        if noteDrawer.accentBar2 then noteDrawer.accentBar2:SetColorTexture(ar, ag, ab, 1) end
        notePip:SetColorTexture(ar, ag, ab, 0.90)
        ilvlPip:SetColorTexture(ar, ag, ab, 0.90)
        saveNoteBtn:SetBackdropColor(ar * 0.20, ag * 0.20, ab * 0.20, 0.96)
        saveNoteBtn:SetBackdropBorderColor(ar, ag, ab, 0.90)
        saveNoteBtn.label:SetTextColor(ar, ag, ab, 1)

        AnchorCardTextToRightWidget(c3_note, noteSwitch)
        if isOn then
            noteBar:Show()
            noteBar:RefreshValue()
            if isExp then
                noteDrawer:Show()
                c3_note:SetHeight(184)
                c3_note:SetBackdropBorderColor(ar, ag, ab, 0.85)
            else
                noteDrawer:Hide()
                c3_note:SetHeight(90)
                c3_note:SetBackdropBorderColor(0.145, 0.165, 0.212, 1.00)
            end
        else
            noteBar:Hide()
            noteDrawer:Hide()
            c3_note:SetHeight(62)
            c3_note:SetBackdropBorderColor(0.145, 0.165, 0.212, 1.00)
        end
        LayoutPageCards(page3)
    end
    root.UpdateNoteDrawerLayout = UpdateNoteDrawerLayout
    sec3b.orderedCards[#sec3b.orderedCards + 1] = c3_note
    page3.orderedCards[#page3.orderedCards + 1] = c3_note
    root.allControls[#root.allControls + 1] = c3_note

    -- Card 3.6: Auto-Refresh LFG Search (EUI-Style Dropdown)
    local c3_refresh = CreateCardRow(sec3b, 62,
        "Auto-Refresh LFG Search",
        "Refreshes open search results on a timer; pauses while typing."
    )
    AttachDropdownToCard(c3_refresh, 205, {
        { value = 0,  label = "Disabled (Manual Refresh)" },
        { value = 10, label = "Every 10 Seconds" },
        { value = 15, label = "Every 15 Seconds" },
        { value = 30, label = "Every 30 Seconds" },
    }, function() return tonumber(EnsureDB().autoRefreshInterval) or 0 end, function(val)
        EnsureDB().autoRefreshInterval = val
        DynamicGroup:UpdateAutoRefreshTicker()
    end)
    sec3b.orderedCards[#sec3b.orderedCards + 1] = c3_refresh
    page3.orderedCards[#page3.orderedCards + 1] = c3_refresh
    root.allControls[#root.allControls + 1] = c3_refresh

    LayoutPageCards(page1)
    UpdateWhisperDrawerLayout()
    UpdateNoteDrawerLayout()
    DynamicGroup:RefreshConfigUI()
    return root
end

function DynamicGroup:RefreshConfigUI()
    local root = self.embeddedRoot
    if not root then return end
    local db = EnsureDB()
    local activeTab = tonumber(db.activeSubTab) or 1
    if activeTab < 1 or activeTab > 3 then activeTab = 1 end

    local ar, ag, ab = GetSuiteAccent()
    local sf = GetSuiteSurface()
    local function UnpackRGBA(c, fb, alphaFallback)
        local dr = (type(fb) == "table" and (fb[1] or fb.r)) or 0.035
        local dg = (type(fb) == "table" and (fb[2] or fb.g)) or 0.039
        local db = (type(fb) == "table" and (fb[3] or fb.b)) or 0.051
        local da = alphaFallback or (type(fb) == "table" and (fb[4] or fb.a)) or 0.96
        if type(c) ~= "table" then return dr, dg, db, da end
        local r = (type(c[1]) == "number" and c[1]) or (type(c.r) == "number" and c.r) or dr
        local g = (type(c[2]) == "number" and c[2]) or (type(c.g) == "number" and c.g) or dg
        local b = (type(c[3]) == "number" and c[3]) or (type(c.b) == "number" and c.b) or db
        local a = (type(c[4]) == "number" and c[4]) or (type(c.a) == "number" and c.a) or da
        return r, g, b, a
    end
    local secR, secG, secB, secA = UnpackRGBA(sf and sf.panel, { 0.055, 0.063, 0.082, 0.96 }, 0.96)
    local cardR, cardG, cardB, cardA = UnpackRGBA(sf and sf.card, { 0.078, 0.090, 0.122, 0.95 }, 0.95)
    local barR, barG, barB, barA = UnpackRGBA(sf and sf.header, { 0.043, 0.051, 0.071, 0.98 }, 0.98)
    local edgR, edgG, edgB, edgA = UnpackRGBA(sf and sf.border, { 0.145, 0.165, 0.212, 0.95 }, 0.95)
    if root.tabBar then
        root.tabBar:SetBackdropColor(barR, barG, barB, barA)
        root.tabBar:SetBackdropBorderColor(edgR, edgG, edgB, edgA)
    end
    for _, pg in ipairs(root.tabPages or {}) do
        for _, sec in ipairs(pg.sections or {}) do
            sec:SetBackdropColor(secR, secG, secB, secA)
            sec:SetBackdropBorderColor(edgR, edgG, edgB, edgA)
        end
    end

    -- Top Segmented Tab Bar
    if root.ReflowGroupTabBar then root.ReflowGroupTabBar() end
    for idx, btn in ipairs(root.tabButtons or {}) do
        SetSafeFont(btn.text, 11, "")
        local isSel = (idx == activeTab)
        if isSel then
            btn:SetBackdropColor(ar * ((_G.DynamicSuiteDB and _G.DynamicSuiteDB.global and _G.DynamicSuiteDB.global.pillFillAlpha) or 0.42), ag * ((_G.DynamicSuiteDB and _G.DynamicSuiteDB.global and _G.DynamicSuiteDB.global.pillFillAlpha) or 0.42), ab * ((_G.DynamicSuiteDB and _G.DynamicSuiteDB.global and _G.DynamicSuiteDB.global.pillFillAlpha) or 0.42), 0.98)
            btn:SetBackdropBorderColor(ar, ag, ab, 0.95)
            btn.text:SetTextColor(1, 1, 1, 1)
        else
            btn:SetBackdropColor(cardR, cardG, cardB, cardA)
            btn:SetBackdropBorderColor(edgR, edgG, edgB, edgA)
            btn.text:SetTextColor(0.68, 0.74, 0.82, 1)
        end
    end

    for _, hdr in ipairs(root.sectionHeaders or {}) do
        if hdr.RefreshAccent then hdr:RefreshAccent() end
    end

    for _, c in ipairs(trackedCardRows) do
        if c.SetBackdropColor then c:SetBackdropColor(cardR, cardG, cardB, cardA) end
        if c.SetBackdropBorderColor then c:SetBackdropBorderColor(edgR, edgG, edgB, edgA) end
        if c.title then c.title:SetTextColor(0.97, 0.98, 1.0, 1.0) end
    end

    if root.UpdateWhisperDrawerLayout then root.UpdateWhisperDrawerLayout() end
    if root.UpdateNoteDrawerLayout then root.UpdateNoteDrawerLayout() end

    for _, ctrl in ipairs(root.allControls or {}) do
        if type(ctrl.RefreshValue) == "function" then
            ctrl:RefreshValue()
        end
    end

    for idx, page in ipairs(root.tabPages or {}) do
        LayoutPageCards(page)
        if idx == activeTab then
            page:Show()
            root.scrollHolder.content:SetHeight(math.max(1, page:GetHeight() or 1))
        else
            page:Hide()
        end
    end

    for _, pill in ipairs(root.regionPills or {}) do
        if pill.RefreshPill then pill:RefreshPill() end
    end

    for _, ctrl in ipairs(root.allControls or {}) do
        if ctrl.title then SetSafeFont(ctrl.title, 12, "") end
        if ctrl.desc then SetSafeFont(ctrl.desc, 10, "") end
        if ctrl.yieldNote then SetSafeFont(ctrl.yieldNote, 10, "") end
        if ctrl.dropdown and ctrl.dropdown.RefreshValue then ctrl.dropdown:RefreshValue() end
        if ctrl.toggleBtn and ctrl.toggleBtn.RefreshValue then ctrl.toggleBtn:RefreshValue() end
    end

    for _, actBtn in ipairs(root.actionButtons or {}) do
        actBtn:SetBackdropColor(ar * 0.20, ag * 0.20, ab * 0.20, 0.96)
        actBtn:SetBackdropBorderColor(ar, ag, ab, 0.90)
        if actBtn.label then
            SetSafeFont(actBtn.label, 11, "")
            actBtn.label:SetTextColor(ar, ag, ab, 1)
        end
    end

    if root.noteEditBox and not root.noteEditBox:HasFocus() then
        SetSafeFont(root.noteEditBox, 11, "")
        root.noteEditBox:SetText(db.persistentNote or "")
    end
    if root.kwEditBox and not root.kwEditBox:HasFocus() then
        SetSafeFont(root.kwEditBox, 11, "")
        root.kwEditBox:SetText(db.whisperKeywords or "inv, invite, 123")
    end

    if root.scrollHolder and root.scrollHolder.thumb then
        root.scrollHolder.thumb:SetBackdropColor(0.38, 0.45, 0.56, 0.85)
    end
    if root.scrollHolder and root.scrollHolder.UpdateThumb then
        root.scrollHolder.UpdateThumb()
    end
end

local function ApplyGroupThemeToUI()
    DynamicGroup:UpdateLFGMiniBar()
    if DynamicGroup.ApplyTeleportToastPosition then
        DynamicGroup:ApplyTeleportToastPosition()
    end
    local sf = DynamicGroup.standaloneFrame
    if sf then
        local ar, ag, ab = GetSuiteAccent()
        if sf.SetBackdropBorderColor then
            sf:SetBackdropBorderColor(ar, ag, ab, 0.90)
        end
        if sf.titleText then
            SetSafeFont(sf.titleText, 14, "")
            sf.titleText:SetText("|cFFCBD5E1Dynamic|r|cFFFFFFFFGroup|r " .. ColorWithAccent("v" .. DynamicGroup.version))
        end
        if sf.statusText then
            SetSafeFont(sf.statusText, 11, "")
            sf.statusText:SetTextColor(ar, ag, ab, 0.90)
            sf.statusText:SetText(GetGroupStatusText())
        end
    end
    DynamicGroup:RefreshConfigUI()
end

local function ResetGroupModuleDefaults()
    CloseActiveDropdown()
    local savedYield = type(_G.DynamicGroupDB) == "table" and _G.DynamicGroupDB.yieldHooks or nil
    _G.DynamicGroupDB = nil
    local db = EnsureDB()
    if savedYield ~= nil then
        db.yieldHooks = savedYield
    end
    db.incomingInviteMode = "FRIENDS_AND_GUILD"
    DynamicGroup:UpdateAutoRefreshTicker()
    DynamicGroup:RefreshLFGResults()
    DynamicGroup:RefreshConfigUI()
    PrintMsg("Reset all DynamicGroup settings to defaults.")
end

-- Standalone Shell Window (/dgroup & /dg fallback when DynamicSuite shell is not hosting)
local function EnsureStandaloneWindow()
    if DynamicGroup.standaloneFrame then return DynamicGroup.standaloneFrame end

    local f = CreateFrame("Frame", "DynamicGroupStandaloneFrame", UIParent, "BackdropTemplate")
    _G.DynamicGroupMainFrame = f
    f:SetSize(860, 600)
    if type(UISpecialFrames) == "table" then
        local foundSpecial = false
        for i = 1, #UISpecialFrames do
            if UISpecialFrames[i] == "DynamicGroupStandaloneFrame" then
                foundSpecial = true
                break
            end
        end
        if not foundSpecial then
            table.insert(UISpecialFrames, "DynamicGroupStandaloneFrame")
        end
    end
    f:SetPoint("CENTER")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(760, 480, 1280, 860)
    elseif f.SetMinResize then
        f:SetMinResize(760, 480)
        if f.SetMaxResize then
            f:SetMaxResize(1280, 860)
        end
    end
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:HookScript("OnHide", function() CloseActiveDropdown() end)
    f:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    f:SetBackdropColor(0.04, 0.05, 0.08, 0.98)
    local ar, ag, ab = GetSuiteAccent()
    f:SetBackdropBorderColor(ar, ag, ab, 0.90)

    local header = CreateFrame("Frame", nil, f, "BackdropTemplate")
    header:SetHeight(42)
    header:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    header:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    header:SetBackdropColor(0.06, 0.07, 0.11, 0.98)

    local logo = header:CreateTexture(nil, "ARTWORK")
    logo:SetSize(22, 22)
    logo:SetPoint("LEFT", header, "LEFT", 12, 0)
    logo:SetTexture("Interface\\AddOns\\" .. ADDON_FOLDER .. "\\Media\\Icons\\icon_mod_group.tga")

    local title = header:CreateFontString(nil, "OVERLAY")
    SetSafeFont(title, 14, "")
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText("|cFFCBD5E1Dynamic|r|cFFFFFFFFGroup|r " .. ColorWithAccent("v" .. DynamicGroup.version))
    f.titleText = title

    local closeBtn = CreateFrame("Button", nil, header, "BackdropTemplate")
    closeBtn:SetSize(26, 24)
    closeBtn:SetPoint("RIGHT", header, "RIGHT", -10, 0)
    closeBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    closeBtn:SetBackdropColor(0.08, 0.09, 0.12, 0.92)
    closeBtn:SetBackdropBorderColor(0.18, 0.21, 0.28, 0.95)
    closeBtn.txt = closeBtn:CreateFontString(nil, "OVERLAY")
    SetSafeFont(closeBtn.txt, 12, "")
    closeBtn.txt:SetPoint("CENTER", 0, 0)
    closeBtn.txt:SetText("X")
    closeBtn.txt:SetTextColor(0.84, 0.89, 0.95, 1)
    closeBtn:SetScript("OnEnter", function(s)
        local r, g, b = GetSuiteAccent()
        s:SetBackdropColor(r * 0.22, g * 0.22, b * 0.22, 0.98)
        s:SetBackdropBorderColor(r, g, b, 1.0)
        if s.txt then s.txt:SetTextColor(1, 1, 1, 1) end
    end)
    closeBtn:SetScript("OnLeave", function(s)
        s:SetBackdropColor(0.08, 0.09, 0.12, 0.92)
        s:SetBackdropBorderColor(0.18, 0.21, 0.28, 0.95)
        if s.txt then s.txt:SetTextColor(0.84, 0.89, 0.95, 1) end
    end)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    local status = header:CreateFontString(nil, "OVERLAY")
    SetSafeFont(status, 11, "")
    status:SetPoint("LEFT", title, "RIGHT", 12, 0)
    status:SetPoint("RIGHT", closeBtn, "LEFT", -12, 0)
    status:SetJustifyH("RIGHT")
    status:SetWordWrap(false)
    status:SetTextColor(ar, ag, ab, 0.90)
    f.statusText = status

    local footer = CreateFrame("Frame", nil, f, "BackdropTemplate")
    footer:SetHeight(36)
    footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    footer:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    footer:SetBackdropColor(0.055, 0.063, 0.082, 0.98)
    do
        local footDiv = footer:CreateTexture(nil, "ARTWORK")
        footDiv:SetHeight(1)
        footDiv:SetPoint("TOPLEFT", footer, "TOPLEFT", 0, 0)
        footDiv:SetPoint("TOPRIGHT", footer, "TOPRIGHT", 0, 0)
        footDiv:SetColorTexture(0.145, 0.165, 0.212, 0.90)

        local function StyleFooterBtn(btn, labelTxt)
            btn:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8x8",
                edgeFile = "Interface\\Buttons\\WHITE8x8",
                edgeSize = 1,
            })
            btn:SetBackdropColor(0.078, 0.090, 0.122, 0.96)
            btn:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95)
            btn.label = btn:CreateFontString(nil, "OVERLAY")
            SetSafeFont(btn.label, 11, "")
            btn.label:SetPoint("CENTER", 0, 0)
            btn.label:SetText(labelTxt)
            btn.label:SetTextColor(0.92, 0.95, 0.99, 1)
            btn:SetScript("OnEnter", function(s)
                local r, g, b = GetSuiteAccent()
                s:SetBackdropColor(r * 0.22, g * 0.22, b * 0.22, 0.98)
                s:SetBackdropBorderColor(r, g, b, 1.0)
                if s.label then s.label:SetTextColor(1, 1, 1, 1) end
            end)
            btn:SetScript("OnLeave", function(s)
                s:SetBackdropColor(0.078, 0.090, 0.122, 0.96)
                s:SetBackdropBorderColor(0.145, 0.165, 0.212, 0.95)
                if s.label then s.label:SetTextColor(0.92, 0.95, 0.99, 1) end
            end)
        end

        local resetBtn = CreateFrame("Button", nil, footer, "BackdropTemplate")
        resetBtn:SetSize(152, 24)
        resetBtn:SetPoint("LEFT", footer, "LEFT", 14, 0)
        StyleFooterBtn(resetBtn, "Reset DynamicGroup")
        resetBtn:SetScript("OnClick", function()
            ResetGroupModuleDefaults()
        end)

        local reloadBtn = CreateFrame("Button", nil, footer, "BackdropTemplate")
        reloadBtn:SetSize(92, 24)
        reloadBtn:SetPoint("RIGHT", footer, "RIGHT", -32, 0)
        StyleFooterBtn(reloadBtn, "Reload UI")
        reloadBtn:SetScript("OnClick", function()
            if type(_G.ReloadUI) == "function" then
                _G.ReloadUI()
            end
        end)

        local resizeGrip = CreateFrame("Button", nil, f)
        resizeGrip:SetSize(14, 14)
        resizeGrip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)
        resizeGrip:SetFrameLevel((footer:GetFrameLevel() or 1) + 4)
        resizeGrip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        resizeGrip:EnableMouse(true)
        local gripTex = resizeGrip:CreateTexture(nil, "ARTWORK")
        gripTex:SetAllPoints()
        gripTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        gripTex:SetDesaturated(true)
        gripTex:SetVertexColor(0.580, 0.639, 0.722, 0.85)
        resizeGrip.tex = gripTex
        resizeGrip:SetScript("OnEnter", function(s)
            local r, g, b = GetSuiteAccent()
            s.tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
            s.tex:SetDesaturated(false)
            s.tex:SetVertexColor(r, g, b, 1.0)
            if _G.GameTooltip then
                _G.GameTooltip:SetOwner(s, "ANCHOR_TOPLEFT")
                _G.GameTooltip:ClearLines()
                _G.GameTooltip:AddLine("Resize Window", 1, 1, 1)
                _G.GameTooltip:AddLine(string.format("|cFF%02X%02X%02XLeft-Drag:|r |cFFE2E8F0Resize DynamicGroup window.|r", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5)), 0.886, 0.910, 0.941)
                _G.GameTooltip:AddLine(string.format("|cFF%02X%02X%02XRight-Click:|r |cFFE2E8F0Reset size to 860x600.|r", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5)), 0.886, 0.910, 0.941)
                _G.GameTooltip:Show()
            end
        end)
        resizeGrip:SetScript("OnLeave", function(s)
            if _G.GameTooltip then _G.GameTooltip:Hide() end
            s.tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
            s.tex:SetDesaturated(true)
            s.tex:SetVertexColor(0.580, 0.639, 0.722, 0.85)
        end)
        resizeGrip:SetScript("OnMouseDown", function(_, button)
            if button == "LeftButton" then
                f:StartSizing("BOTTOMRIGHT")
            end
        end)
        resizeGrip:SetScript("OnMouseUp", function(_, button)
            if button == "LeftButton" then
                f:StopMovingOrSizing()
            elseif button == "RightButton" then
                f:SetSize(860, 600)
                f:ClearAllPoints()
                f:SetPoint("CENTER")
            end
        end)
        f.resizeGrip = resizeGrip
    end
    f.footer = footer

    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 10, -8)
    body:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", -9, 6)
    f.body = body

    RenderGroupEmbedded(body)
    f:Hide()
    DynamicGroup.standaloneFrame = f
    return f
end

local function OpenGroupWorkspace()
    if _G.DynamicSuite and type(_G.DynamicSuite.OpenModule) == "function" then
        local ok = pcall(_G.DynamicSuite.OpenModule, _G.DynamicSuite, "DynamicGroup")
        if ok then return end
    end
    if _G.DynamicLoadUI and type(_G.DynamicLoadUI.OpenToModule) == "function" then
        local ok = pcall(_G.DynamicLoadUI.OpenToModule, _G.DynamicLoadUI, "group")
        if ok then return end
    end
    local f = EnsureStandaloneWindow()
    local ar, ag, ab = GetSuiteAccent()
    f:SetBackdropBorderColor(ar, ag, ab, 0.90)
    if f.titleText then
        SetSafeFont(f.titleText, 14, "")
        f.titleText:SetText("|cFFCBD5E1Dynamic|r|cFFFFFFFFGroup|r " .. ColorWithAccent("v" .. DynamicGroup.version))
    end
    if f.statusText then
        SetSafeFont(f.statusText, 11, "")
        f.statusText:SetTextColor(ar, ag, ab, 0.90)
        f.statusText:SetText(GetGroupStatusText())
    end
    RenderGroupEmbedded(f.body)
    f:Show()
    DynamicGroup:RefreshConfigUI()
end

-- Public Entry Methods on DynamicGroup
function DynamicGroup:RenderEmbedded(arg1, arg2)
    return RenderGroupEmbedded(arg1, arg2)
end

function DynamicGroup:BuildEmbeddedPanel(arg1, arg2)
    return RenderGroupEmbedded(arg1, arg2)
end

function DynamicGroup:ApplyThemeToUI()
    return ApplyGroupThemeToUI()
end

function DynamicGroup:ResetModuleDefaults()
    return ResetGroupModuleDefaults()
end

function DynamicGroup:OpenWorkspace()
    return OpenGroupWorkspace()
end

-- ============================================================================
-- 8. _G.DYNAMICSUITE REGISTRATION & SLASH COMMANDS (/dgroup & /dg)
-- ============================================================================

local function RegisterWithDynamicSuite()
    _G.DynamicSuite = _G.DynamicSuite or {}
    _G.DynamicSuite.modules = _G.DynamicSuite.modules or {}

    local descriptor = {
        id = "group",
        key = "group",
        name = "DynamicGroup",
        title = "DynamicGroup",
        subtitle = "LFG Filter & Invites",
        desc = "Filters Premade Groups by datacentre region, M+ rating, and Lust/CR utility, with 1-click sign-up, auto-invite, and M+ keystone slotting.",
        version = DynamicGroup.version,
        order = 60,
        icon = "Interface\\AddOns\\" .. ADDON_FOLDER .. "\\Media\\Icons\\icon_mod_group.tga",
        fallbackIcon = "Interface\\AddOns\\" .. ADDON_FOLDER .. "\\Media\\Icons\\icon_mod_group.tga",
        iconWhite = "Interface\\AddOns\\" .. ADDON_FOLDER .. "\\Media\\Icons\\icon_white.tga",
        iconAccent = "Interface\\AddOns\\" .. ADDON_FOLDER .. "\\Media\\Icons\\icon_accent.tga",
        conflictRegistry = DynamicGroup.SUITE_CONFLICT_REGISTRY,
        RenderEmbedded = function(arg1, arg2) return RenderGroupEmbedded(arg1, arg2) end,
        BuildEmbeddedPanel = function(arg1, arg2) return RenderGroupEmbedded(arg1, arg2) end,
        ApplyThemeToUI = function() return ApplyGroupThemeToUI() end,
        Render = function(a1, a2) return RenderGroupEmbedded(a1, a2) end, ApplyTheme = ApplyGroupThemeToUI, ResetModuleDefaults = ResetGroupModuleDefaults, ResetDefaults = ResetGroupModuleDefaults, ResetModule = ResetGroupModuleDefaults, Reset = ResetGroupModuleDefaults,
        OpenWorkspace = function() return OpenGroupWorkspace() end,
        GetStatusText = function() return GetGroupStatusText() end,
        OnDisableInSuite = function()
            if DynamicGroup.refreshTicker then
                DynamicGroup.refreshTicker:Cancel()
                DynamicGroup.refreshTicker = nil
            end
            if DynamicGroup.lfgMiniBar then
                if not IsPlayerInCombat() then
                    DynamicGroup.lfgMiniBar:Hide()
                else
                    DynamicGroup.pendingMiniBarHide = true
                end
            end
            if DynamicGroup.portalBar and not IsPlayerInCombat() then
                DynamicGroup.portalBar:Hide()
            elseif DynamicGroup.portalBar then
                DynamicGroup.pendingPortalBarUpdate = true
            end
            DynamicGroup:HideTeleportToast()
            DynamicGroup:UnregisterAllEvents()
        end,
        SelectSubTab = function(a1, a2, a3)
            local idx = (type(a1) == "number") and a1 or a2 or 1
            local expandDrawers = (type(a1) == "number") and a2 or a3
            local db = EnsureDB()
            db.activeSubTab = idx
            if expandDrawers then
                db.whisperDrawerExpanded = true
                db.noteDrawerExpanded = true
            end
            if DynamicGroup.RefreshConfigUI then
                DynamicGroup:RefreshConfigUI()
            end
        end,
    }
    descriptor.SelectTab = descriptor.SelectSubTab
    DynamicGroup.SelectSubTab = descriptor.SelectSubTab
    DynamicGroup.SelectTab = descriptor.SelectSubTab

    _G.DynamicSuite.modules["group"] = descriptor
    _G.DynamicSuite.modules["DynamicGroup"] = descriptor

    DynamicGroup.CHANGELOG = {
        version = DynamicGroup.version or VERSION,
        date = "29/11/2026",
        entries = {
            { type = "FIX",     text = "Release v2.11.4 - Dungeon Teleport Toast Button Click & Tooltip Fix (29/11/2026): Fixed the Teleport button on the Dungeon Teleport Toast becoming unclickable by marking it as a secure action button with its own tooltip and preventing the shared Alert Toast hover/drag helper from wrapping SecureActionButton_OnClick, overwriting RegisterForClicks('AnyUp', 'AnyDown'), or replacing the dungeon portal tooltip." },
            { type = "PERF",    text = "Premade Group Finder Hover Speed-Up (28/11/2026): Hovering over Premade Group listings no longer re-reads each group's members or rebuilds its tooltip every time the mouse moves over a row. Group details are now remembered for the current search and only refreshed when that group updates or you search again, the hover check does nothing at all while the Group Finder is closed or you are in combat, and your settings and the yield-to-other-addon check are no longer re-run on every hover." },
            { type = "FIX",     text = "Premade Group Finder Protected Text & Taint Isolation Fix (28/11/2026): Stopped modifying Blizzard's Premade Group Finder list, count, or selected group fields and stopped calling Blizzard's list refresh directly, eliminating protected text conversion errors while browsing groups. Client-side filters now cleanly dim and label non-matching rows instead of altering Blizzard's list, 1-Click Sign-Up leaves Blizzard's selected group untouched, dialog and list hooks use safe post-hooks, and every listing field is checked before any text formatting." },
            { type = "FIX",     text = "True 1-Click Sign-Up & Dungeon Teleport Toast Reliability Fix (28/11/2026): Clicking a Premade Group row with 1-Click Sign-Up enabled now selects your active role, fills your note, and submits your application immediately in a single click (falling back to positioning the Sign Up button under your cursor only if the box stays open), while holding Shift or Alt or clicking Blizzard's Sign Up button manually keeps the box open and centred; fixed the Dungeon Teleport Toast so it reliably shows the full dungeon name for group leaders, all joining players (including the 5th player when a group automatically delists), and players joining a new dungeon from inside a finished dungeon, without double-triggering sounds or notifications." },
            { type = "FIX",     text = "1-Click Premade Group Sign-Up & Secret-String Protection Fix (28/11/2026): Hardened 1-Click Premade Group Sign-Up across both Blizzard click handlers with duplicate-click protection, late-load retries, stale-yield cleanup, already-applied skips, role validation (with mixin fallback), and Sign-Up box layering strictly above Group Finder; added secret-value guards across listing, realm, tooltip, and toast text, and left Blizzard's result list untouched when filtering is turned off." },
        },
    }
    _G.DynamicSuite.Changelogs = _G.DynamicSuite.Changelogs or {}
    _G.DynamicSuite.Changelogs["DynamicGroup"] = DynamicGroup.CHANGELOG
    _G.DynamicSuite.Changelogs["group"] = DynamicGroup.CHANGELOG

    if type(_G.DynamicSuite.RegisterModule) == "function" then
        pcall(_G.DynamicSuite.RegisterModule, _G.DynamicSuite, "group", descriptor)
    end
end

RegisterWithDynamicSuite()

SLASH_DYNAMICGROUP1 = "/dgroup"
SLASH_DYNAMICGROUP2 = "/dg"
SlashCmdList["DYNAMICGROUP"] = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "reset" then
        ResetGroupModuleDefaults()
    elseif cmd == "rc" or cmd == "ready" then
        if type(DoReadyCheck) == "function" then pcall(DoReadyCheck) end
    elseif cmd == "pull" then
        if C_PartyInfo and type(C_PartyInfo.DoCountdown) == "function" then pcall(C_PartyInfo.DoCountdown, 10) end
    elseif cmd == "testtoast" then
        DynamicGroup:CycleTeleportToastPreview()
    elseif cmd == "testapply" then
        DynamicGroup:ToggleTestApplyPreview()
    else
        OpenGroupWorkspace()
    end
end

-- ============================================================================
-- 9. EVENT DISPATCHER
-- ============================================================================

function DynamicGroup:GetRoleCheckYieldAddon()
    if _G.DynamicSuite and type(_G.DynamicSuite.GetFeatureAutoYield) == "function" then
        local ok, yielding, addonName, friendlyName = pcall(_G.DynamicSuite.GetFeatureAutoYield, _G.DynamicSuite, "DynamicGroup", "ROLE_CHECK")
        if ok and yielding == true then
            return addonName, friendlyName or addonName
        end
        return nil, nil
    end
    local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
    if type(isLoaded) ~= "function" then return nil, nil end
    local okE, loadedE = pcall(isLoaded, "EnhanceQoL")
    if okE and loadedE then
        local active = false
        pcall(function()
            local edb = _G.EnhanceQoLDB
            local prof = (type(edb) == "table" and type(edb.profile) == "table") and edb.profile or edb
            if type(prof) == "table" then
                if prof.autoAcceptRoleCheck == true or prof.autoRoleCheck == true or prof.acceptRoleCheck == true or prof.autoConfirmRole == true then
                    active = true
                elseif type(prof.group) == "table" and (prof.group.autoAcceptRoleCheck == true or prof.group.autoRoleCheck == true or prof.group.acceptRoleCheck == true) then
                    active = true
                end
            end
        end)
        if active then return "EnhanceQoL", "EnhanceQoL" end
    end
    local okL, loadedL = pcall(isLoaded, "Leatrix_Plus")
    if okL and loadedL then
        local active = false
        pcall(function()
            local ldb = _G.LeaPlusDB
            if type(ldb) == "table" and (ldb["AcceptRoleCheck"] == "On" or ldb["AutoAcceptRoleCheck"] == "On" or ldb["AutomateRoleCheck"] == "On" or ldb["AutoConfirmRole"] == "On") then
                active = true
            end
        end)
        if active then return "Leatrix_Plus", "Leatrix Plus" end
    end
    for _, euiAddon in ipairs({ "EllesmereUIQoL", "EllesmereUI_QoL", "EllesmereUIGroupFinder", "EllesmereUI_GroupFinder", "EllesmereUI" }) do
        local okQ, loadedQ = pcall(isLoaded, euiAddon)
        if okQ and loadedQ then
            local active = false
            pcall(function()
                local edb = _G.EllesmereUIDB
                if type(edb) == "table" and (edb.quickSignup == true or edb.autoAcceptRoleCheck == true) then
                    active = true
                end
            end)
            if active then
                return euiAddon, "EllesmereUI Quality of Life"
            end
        end
    end
    return nil, nil
end

function DynamicGroup:RefreshSettingsUI()
    if self.embeddedRoot and type(self.RefreshConfigUI) == "function" then
        self:RefreshConfigUI()
    end
end

local function HandleAutoAcceptRoleCheck()
    if IsModuleDisabledInSuite("DynamicGroup") then return end
    if not EnsureDB().autoAcceptRoleCheck then return end
    if IsPlayerInCombat() or IsEncounterActive() or IsKeystoneActive() then return end
    if IsShiftKeyDown and IsShiftKeyDown() then return end
    if DynamicGroup:GetRoleCheckYieldAddon() then return end
    if DynamicGroup._roleCheckPending then return end
    DynamicGroup._roleCheckPending = true

    C_Timer.After(0.45, function()
        DynamicGroup._roleCheckPending = false
        if IsModuleDisabledInSuite("DynamicGroup") then return end
        if not EnsureDB().autoAcceptRoleCheck then return end
        if IsPlayerInCombat() or IsEncounterActive() or IsKeystoneActive() then return end
        if IsShiftKeyDown and IsShiftKeyDown() then return end
        if DynamicGroup:GetRoleCheckYieldAddon() then return end
        if type(CompleteLFGRoleCheck) ~= "function" then return end

        if type(GetLFGRoleUpdate) == "function" then
            local okU, inProgress = pcall(GetLFGRoleUpdate)
            if okU and not IsSecretValue(inProgress) and inProgress == false then
                return
            end
        end

        local roleLabel = "Current Role"
        pcall(function()
            local spec = SafeGetSpecialization()
            if spec and not IsSecretValue(spec) then
                local role = SafeGetSpecializationRole(spec)
                if type(role) == "string" and not IsSecretValue(role) then
                    if role == "TANK" then roleLabel = "Tank"
                    elseif role == "HEALER" then roleLabel = "Healer"
                    elseif role == "DAMAGER" then roleLabel = "Damage"
                    end
                end
            end
        end)

        local okAccept = pcall(CompleteLFGRoleCheck, true)
        if okAccept then
            PrintMsg("Auto-accepted Role Check (" .. roleLabel .. "). Hold Shift to skip.")
        end
    end)
end

local function SafeRegisterEvent(frame, eventName)
    if not frame or not eventName then return end
    if _G.C_EventUtils and type(_G.C_EventUtils.IsEventValid) == "function" then
        if not _G.C_EventUtils.IsEventValid(eventName) then
            return
        end
    end
    frame:RegisterEvent(eventName)
end

SafeRegisterEvent(DynamicGroup, "ADDON_LOADED")
SafeRegisterEvent(DynamicGroup, "PLAYER_LOGIN")
SafeRegisterEvent(DynamicGroup, "PLAYER_REGEN_DISABLED")
SafeRegisterEvent(DynamicGroup, "PLAYER_REGEN_ENABLED")
SafeRegisterEvent(DynamicGroup, "BAG_UPDATE_DELAYED")
SafeRegisterEvent(DynamicGroup, "CHALLENGE_MODE_MAPS_UPDATE")
SafeRegisterEvent(DynamicGroup, "CHALLENGE_MODE_MEMBER_INFO_UPDATED")
SafeRegisterEvent(DynamicGroup, "MYTHIC_PLUS_CURRENT_AFFIX_UPDATE")
SafeRegisterEvent(DynamicGroup, "SPELLS_CHANGED")
SafeRegisterEvent(DynamicGroup, "PARTY_INVITE_REQUEST")
SafeRegisterEvent(DynamicGroup, "CHAT_MSG_WHISPER")
SafeRegisterEvent(DynamicGroup, "CHAT_MSG_BN_WHISPER")
SafeRegisterEvent(DynamicGroup, "CHAT_MSG_PARTY")
SafeRegisterEvent(DynamicGroup, "CHAT_MSG_PARTY_LEADER")
SafeRegisterEvent(DynamicGroup, "CHAT_MSG_RAID")
SafeRegisterEvent(DynamicGroup, "CHAT_MSG_RAID_LEADER")
SafeRegisterEvent(DynamicGroup, "CHAT_MSG_INSTANCE_CHAT")
SafeRegisterEvent(DynamicGroup, "CHAT_MSG_INSTANCE_CHAT_LEADER")
SafeRegisterEvent(DynamicGroup, "CHAT_MSG_GUILD")
SafeRegisterEvent(DynamicGroup, "LFG_ROLE_CHECK_SHOW")
SafeRegisterEvent(DynamicGroup, "GROUP_ROSTER_UPDATE")
SafeRegisterEvent(DynamicGroup, "CHALLENGE_MODE_KEYSTONE_RECEPTABLE_OPEN")
SafeRegisterEvent(DynamicGroup, "LFG_LIST_SEARCH_RESULT_UPDATED")
SafeRegisterEvent(DynamicGroup, "LFG_LIST_SEARCH_RESULTS_RECEIVED")
SafeRegisterEvent(DynamicGroup, "LFG_LIST_APPLICATION_STATUS_UPDATED")
SafeRegisterEvent(DynamicGroup, "LFG_LIST_JOINED_GROUP")
SafeRegisterEvent(DynamicGroup, "LFG_LIST_ACTIVE_ENTRY_UPDATE")
SafeRegisterEvent(DynamicGroup, "PLAYER_ENTERING_WORLD")

DynamicGroup:SetScript("OnEvent", function(self, event, ...)
    -- Hover-cache invalidation runs first so a combat / early-return branch below can never leave stale rows behind.
    if event == "LFG_LIST_SEARCH_RESULT_UPDATED" then
        DynamicGroup:InvalidateSearchResultCache((...))
    elseif event == "LFG_LIST_SEARCH_RESULTS_RECEIVED" then
        DynamicGroup:InvalidateSearchResultCache()
        return
    elseif event == "CHALLENGE_MODE_MAPS_UPDATE" or event == "CHALLENGE_MODE_MEMBER_INFO_UPDATED" then
        DynamicGroup:InvalidateSearchResultCache()
    end
    if event == "ADDON_LOADED" then
        DynamicGroup._yieldLoaded = nil
        local loadedName = ...
        if (loadedName == ADDON_FOLDER or loadedName == "DynamicGroup") and not isInitialized then
            isInitialized = true
            EnsureDB()
            RegisterWithDynamicSuite()
            if IsModuleDisabledInSuite("DynamicGroup") then
                if _G.DynamicSuite and _G.DynamicSuite.modules then
                    if _G.DynamicSuite.modules["group"] then _G.DynamicSuite.modules["group"]._disabledAtStartup = true end
                    if _G.DynamicSuite.modules["DynamicGroup"] then _G.DynamicSuite.modules["DynamicGroup"]._disabledAtStartup = true end
                end
                self:UnregisterAllEvents()
                return
            end
        elseif loadedName == "Blizzard_GroupFinder" or loadedName == "Blizzard_LookingForGroupUI" or loadedName == "Blizzard_PVEFrame" or loadedName == "Blizzard_LFGList" or loadedName == "EllesmereUIGroupFinder" then
            if not IsModuleDisabledInSuite("DynamicGroup") then
                SuppressEUIGroupFinderIfNeeded()
                self:InstallLFGHooks()
            end
        elseif loadedName == "Blizzard_ChallengesUI" then
            if not IsModuleDisabledInSuite("DynamicGroup") then
                if _G.ChallengesKeystoneFrame and type(_G.ChallengesKeystoneFrame.Show) == "function" and not self.keystoneHooked then
                    self.keystoneHooked = true
                    local function OnKeystoneFrameShown()
                        if not IsModuleDisabledInSuite("DynamicGroup") then
                            C_Timer.After(0.05, TryAutoInsertKeystone)
                        end
                    end
                    hooksecurefunc(_G.ChallengesKeystoneFrame, "Show", OnKeystoneFrameShown)
                    if type(_G.ChallengesKeystoneFrame.SetShown) == "function" then
                        hooksecurefunc(_G.ChallengesKeystoneFrame, "SetShown", function(_, shown)
                            if not IsSecretValue(shown) and shown == true then
                                OnKeystoneFrameShown()
                            end
                        end)
                    end
                end
                if _G.ChallengesFrame and type(_G.ChallengesFrame.Show) == "function" and not self.challengesFrameHooked then
                    self.challengesFrameHooked = true
                    local function OnChallengesFrameShown()
                        if not IsModuleDisabledInSuite("DynamicGroup") then
                            seasonSlotsCache = nil
                            spellbookTeleportCache = nil
                            if self.portalBar or (self.lfgMiniBar and self.lfgMiniBar:IsShown()) then
                                self:UpdatePortalBar(true)
                            end
                        end
                    end
                    hooksecurefunc(_G.ChallengesFrame, "Show", OnChallengesFrameShown)
                    if type(_G.ChallengesFrame.SetShown) == "function" then
                        hooksecurefunc(_G.ChallengesFrame, "SetShown", function(_, shown)
                            if not IsSecretValue(shown) and shown == true then
                                OnChallengesFrameShown()
                            end
                        end)
                    end
                end
                seasonSlotsCache = nil
                spellbookTeleportCache = nil
                if self.portalBar or (self.lfgMiniBar and self.lfgMiniBar:IsShown()) then
                    self:UpdatePortalBar(true)
                end
            end
        end
    elseif event == "PLAYER_LOGIN" then
        EnsureDB()
        RegisterWithDynamicSuite()
        if IsModuleDisabledInSuite("DynamicGroup") then
            if _G.DynamicSuite and _G.DynamicSuite.modules then
                if _G.DynamicSuite.modules["group"] then _G.DynamicSuite.modules["group"]._disabledAtStartup = true end
                if _G.DynamicSuite.modules["DynamicGroup"] then _G.DynamicSuite.modules["DynamicGroup"]._disabledAtStartup = true end
            end
            self:UnregisterAllEvents()
            return
        end
        SuppressEUIGroupFinderIfNeeded()
        self:InstallLFGHooks()
        self:UpdateAutoRefreshTicker()
        if _G.ChallengesKeystoneFrame and type(_G.ChallengesKeystoneFrame.Show) == "function" and not self.keystoneHooked then
            self.keystoneHooked = true
            local function OnKeystoneShownAtLogin()
                if not IsModuleDisabledInSuite("DynamicGroup") then
                    C_Timer.After(0.05, TryAutoInsertKeystone)
                end
            end
            hooksecurefunc(_G.ChallengesKeystoneFrame, "Show", OnKeystoneShownAtLogin)
            if type(_G.ChallengesKeystoneFrame.SetShown) == "function" then
                hooksecurefunc(_G.ChallengesKeystoneFrame, "SetShown", function(_, shown)
                    if not IsSecretValue(shown) and shown == true then
                        OnKeystoneShownAtLogin()
                    end
                end)
            end
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        CloseActiveDropdown()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if self.pendingMiniBarHide then
            if self.lfgMiniBar then self.lfgMiniBar:Hide() end
            self.pendingMiniBarHide = false
        elseif self.pendingMiniBarUpdate then
            self.pendingMiniBarUpdate = false
            self:UpdateLFGMiniBar()
        end
        if self.pendingPortalBarUpdate then
            self:UpdatePortalBar(false)
        end
        if self.pendingTeleportToastHide then
            self:HideTeleportToast()
        elseif self.pendingTeleportToastUpdate then
            self:UpdateTeleportToast(false)
        elseif self.pendingTeleportToastFadeHide then
            self.pendingTeleportToastFadeHide = false
            if self.teleportToast then
                self.teleportToast:Hide()
                self.teleportToast:SetAlpha(1)
            end
        end
    elseif event == "BAG_UPDATE_DELAYED" or event == "CHALLENGE_MODE_MEMBER_INFO_UPDATED" or event == "MYTHIC_PLUS_CURRENT_AFFIX_UPDATE" then
        if self.portalBar and self.UpdatePortalBarVisuals then
            self:UpdatePortalBarVisuals()
        end
    elseif event == "CHALLENGE_MODE_MAPS_UPDATE" or event == "SPELLS_CHANGED" then
        seasonSlotsCache = nil
        spellbookTeleportCache = nil
        if self.portalBar or (self.lfgMiniBar and self.lfgMiniBar:IsShown()) then
            self:UpdatePortalBar(true)
        end
    elseif event == "LFG_LIST_SEARCH_RESULT_UPDATED" then
        if IsPlayerInCombat() then return end
        local resultID = ...
        if not resultID or IsSecretValue(resultID) then return end
        local sp = _G.LFGListFrame and _G.LFGListFrame.SearchPanel
        if sp and sp:IsShown() then
            if not IsValidSearchResultID(resultID) then
                if _G.GameTooltip and _G.GameTooltip.GetOwner then
                    local owner = _G.GameTooltip:GetOwner()
                    if owner and not IsSecretValue(owner.resultID) and owner.resultID == resultID then
                        _G.GameTooltip:Hide()
                    end
                end
                ScheduleAsyncResultRefilter()
            else
                local db = EnsureDB()
                if db.lfgFilterEnabled and not self:DoesResultPassFilters(resultID) then
                    ScheduleAsyncResultRefilter()
                elseif sp.ScrollBox and sp.ScrollBox.ForEachFrame then
                    sp.ScrollBox:ForEachFrame(function(frame)
                        if frame and ((not IsSecretValue(frame.resultID) and frame.resultID == resultID) or ResolveLiveResultID(frame) == resultID) then
                            OnLFGListSearchEntryUpdate(frame)
                        end
                    end)
                end
            end
        end
    elseif event == "PARTY_INVITE_REQUEST" then
        HandlePartyInviteRequest(...)
    elseif event == "CHAT_MSG_WHISPER" then
        if IsChatMessagingLocked() or IsEncounterActive() or IsKeystoneActive() or IsPlayerInCombat() then return end
        local text, senderName, _, _, _, _, _, _, _, _, _, guid = ...
        if IsSecretValue(text) or IsSecretValue(senderName) then return end
        HandleWhisperAutoInvite(text, senderName, guid)
    elseif event == "CHAT_MSG_BN_WHISPER" then
        if IsChatMessagingLocked() or IsEncounterActive() or IsKeystoneActive() or IsPlayerInCombat() then return end
        local text, senderDisplayName, _, _, _, _, _, _, _, _, _, _, bnetIDAccount = ...
        if IsSecretValue(text) or IsSecretValue(senderDisplayName) then return end
        HandleBNetWhisperAutoInvite(text, senderDisplayName, bnetIDAccount)
    elseif event == "CHAT_MSG_PARTY" or event == "CHAT_MSG_PARTY_LEADER"
        or event == "CHAT_MSG_RAID" or event == "CHAT_MSG_RAID_LEADER"
        or event == "CHAT_MSG_INSTANCE_CHAT" or event == "CHAT_MSG_INSTANCE_CHAT_LEADER"
        or event == "CHAT_MSG_GUILD" then
        if IsChatMessagingLocked() or IsEncounterActive() or IsKeystoneActive() or IsPlayerInCombat() then return end
        local text = ...
        if IsSecretValue(text) or type(text) ~= "string" then return end
        local okTrim, trimmed = pcall(function()
            return text:match("^%s*(.-)%s*$"):lower()
        end)
        if not okTrim or type(trimmed) ~= "string" then return end
        if trimmed ~= "!keys" and trimmed ~= "!key" then return end
        local db = EnsureDB()
        local isGuild = (event == "CHAT_MSG_GUILD")
        if isGuild then
            if db.autoRespondKeysGuild == false then return end
        else
            if db.autoRespondKeys == false then return end
        end
        local chatType = isGuild and "GUILD"
            or ((event == "CHAT_MSG_RAID" or event == "CHAT_MSG_RAID_LEADER") and "RAID")
            or ((event == "CHAT_MSG_INSTANCE_CHAT" or event == "CHAT_MSG_INSTANCE_CHAT_LEADER") and "INSTANCE_CHAT")
            or "PARTY"
        self._lastKeyReplyAt = self._lastKeyReplyAt or {}
        local now = (type(GetTime) == "function" and GetTime()) or 0
        if self._lastKeyReplyAt[chatType] and (now - self._lastKeyReplyAt[chatType]) < 10 then return end
        local keyLink = nil
        if C_MythicPlus and type(C_MythicPlus.GetOwnedKeystoneLink) == "function" then
            local okLink, rawLink = pcall(C_MythicPlus.GetOwnedKeystoneLink)
            if okLink and type(rawLink) == "string" and not IsSecretValue(rawLink) and rawLink ~= "" then
                keyLink = rawLink
            end
        end
        if not keyLink and C_Container and type(C_Container.GetContainerNumSlots) == "function" and type(C_Container.GetContainerItemLink) == "function" then
            for bag = 0, 4 do
                local okSlots, slots = pcall(C_Container.GetContainerNumSlots, bag)
                slots = (okSlots and type(slots) == "number" and not IsSecretValue(slots)) and slots or 0
                for sl = 1, slots do
                    local okItem, lnk = pcall(C_Container.GetContainerItemLink, bag, sl)
                    if okItem and type(lnk) == "string" and not IsSecretValue(lnk) and lnk:find("keystone:", 1, true) then
                        keyLink = lnk
                        break
                    end
                end
                if keyLink then break end
            end
        end
        if type(keyLink) == "string" and not IsSecretValue(keyLink) and keyLink ~= "" and not IsChatMessagingLocked() then
            self._lastKeyReplyAt[chatType] = now
            local sendFn = (C_ChatInfo and type(C_ChatInfo.SendChatMessage) == "function" and C_ChatInfo.SendChatMessage) or _G.SendChatMessage
            if type(sendFn) == "function" then
                pcall(sendFn, keyLink, chatType)
            end
        end
    elseif event == "LFG_ROLE_CHECK_SHOW" then
        HandleAutoAcceptRoleCheck()
    elseif event == "LFG_LIST_APPLICATION_STATUS_UPDATED" then
        self:HandleApplicationStatusUpdated(...)
    elseif event == "LFG_LIST_JOINED_GROUP" then
        self:HandleJoinedLFGGroup(...)
    elseif event == "LFG_LIST_ACTIVE_ENTRY_UPDATE" then
        self:CheckHostedListingTeleportToast()
    elseif event == "GROUP_ROSTER_UPDATE" then
        HandleAutoPromoteRoster()
        local now = (type(_G.GetTime) == "function" and _G.GetTime()) or 0
        local inGroupNow = SafeIsInGroup()
        if not inGroupNow then
            local curToast = self.activeTeleportToastData
            local withinJoinGrace = curToast and not curToast.isPreview and not curToast.isHosted
                and not curToast.hasSeenInGroup and curToast.joinedAt and ((now - curToast.joinedAt) < 3.0)
            local hasActiveListing = false
            if C_LFGList and type(C_LFGList.HasActiveEntryInfo) == "function" then
                local okH, rawH = pcall(C_LFGList.HasActiveEntryInfo)
                hasActiveListing = (okH and not IsSecretValue(rawH) and rawH == true)
            end
            local withinCreateGrace = (self._lastCreateListingTime ~= nil)
                and ((now - self._lastCreateListingTime) < 5.0)
                and (self.lastHostedDungeonMeta ~= nil)
            if not withinCreateGrace and not hasActiveListing then
                self.lastHostedDungeonMeta = nil
                self.wasHostingListing = false
                self.lastActiveListingActivityID = nil
                self._preUpdateListingActivityID = nil
            end
            if not withinJoinGrace then
                self.teleportToastDismissedForGroup = false
                self._lastJoinToastMeta = nil
                self._lastJoinToastTime = nil
                if curToast and not curToast.isPreview then
                    self:HideTeleportToast(false)
                end
            end
        elseif self.activeTeleportToastData then
            if self.activeTeleportToastData.isPreview then
                self:HideTeleportToast(false)
                self:CheckHostedListingTeleportToast()
            else
                local cur = self.activeTeleportToastData
                cur.hasSeenInGroup = true
                local liveCount = math.max(1, math.min(5, SafeGetNumGroupMembers()))
                local prevCount = cur.lastMemberCount or 0
                local isShownNow = (self.teleportToast and self.teleportToast.IsShown and self.teleportToast:IsShown()) and true or false
                if liveCount > prevCount or self.pendingTeleportToastUpdate or (liveCount ~= prevCount and isShownNow) then
                    self:UpdateTeleportToast(true)
                elseif liveCount ~= prevCount then
                    cur.numMembers = liveCount
                    cur.lastMemberCount = liveCount
                end
            end
        else
            self:CheckHostedListingTeleportToast()
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        local inInst, instType = false, nil
        if type(_G.IsInInstance) == "function" then
            local okI, rInInst, rInstType = pcall(_G.IsInInstance)
            if okI then
                inInst = (not IsSecretValue(rInInst) and rInInst == true)
                instType = (not IsSecretValue(rInstType) and type(rInstType) == "string") and rInstType or nil
            end
        end
        if inInst and (instType == "party" or instType == "raid" or instType == "scenario") then
            if self.activeTeleportToastData and (IsKeystoneActive() or IsPlayerAlreadyInsideTargetDungeon(self.activeTeleportToastData)) then
                self:HideTeleportToast(true)
            elseif SafeIsInGroup() and not self.activeTeleportToastData and not IsKeystoneActive() then
                self:CheckHostedListingTeleportToast()
            end
        elseif SafeIsInGroup() and not self.activeTeleportToastData and not IsKeystoneActive() then
            self:CheckHostedListingTeleportToast()
        end
    elseif event == "CHALLENGE_MODE_KEYSTONE_RECEPTABLE_OPEN" then
        if not self.keystoneHooked then
            C_Timer.After(0.05, TryAutoInsertKeystone)
        end
    end
end)

function _G.DynamicGroup_OnAddonCompartmentClick()
    OpenGroupWorkspace()
end
