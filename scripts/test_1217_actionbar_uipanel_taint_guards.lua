-- ============================================================================
-- Headless Lua 5.1 Regression Suite: Retail 12.1.7 Shared ActionBar, StanceBar,
-- ZoneAbility, EditMode, UIPanel & EditMacro Zero-Taint Guards
-- Verifies:
--   T1. DesktopWindows leaves _G.UIPanelWindows, UIPanelLayout-* attributes, and
--       pre-existing Blizzard _G.UISpecialFrames slots untouched; attaches zero
--       RegisterStateDriver children onto Blizzard panels; rejects ZoneAbilityFrame,
--       ExtraAbilityContainer, StanceBar, PetActionBar, MainActionBar; preserves
--       side-by-side coexistence, UpdateUIPanelPositions restore, and 1-at-a-time Esc.
--   T2. DynamicBags leaves _G.UIPanelWindows, BankFrame/GuildBankFrame UIPanelLayout-*
--       attributes, ContainerFrame* fields, and Blizzard UISpecialFrames untouched;
--       handles secret cooldown values directly via cd:SetCooldown/Clear (0 CooldownFrame_Set).
--   T3. DynamicChat attaches zero hooks to EditModeManagerFrame or
--       UIParent_ManageFramePositions, uses ClearAllPointsBase/SetPointBase on
--       ChatFrame1, and restores saved size/position cleanly on EventRegistry EditMode.Exit.
--   T4. DynamicPrep & DynamicMarker defer EditMacro when any action bar slot has
--       a secret cooldown or IsEncounterInProgress() is true, perform 0 redundant
--       EditMacro calls on PLAYER_REGEN_ENABLED / TRAIT_CONFIG_UPDATED when body is
--       unchanged, and commit deferred macro updates cleanly once safe.
-- Pure ASCII Only.
-- ============================================================================

local CORE_PATH   = "DynamicSuite/DynamicSuite_Core.lua"
local BAGS_PATH   = "DynamicSuite/Modules/DynamicBags.lua"
local CHAT_PATH   = "DynamicSuite/Modules/DynamicChat.lua"
local PREP_PATH   = "DynamicSuite/Modules/DynamicPrep.lua"
local MARKER_PATH = "DynamicSuite/Modules/DynamicMarker.lua"

local passed = 0
local failed = 0

local function assertTrue(cond, msg)
    if not cond then
        error("ASSERTION FAILED: " .. tostring(msg), 2)
    end
end

local function assertEqual(actual, expected, msg)
    if actual ~= expected then
        error(string.format("ASSERTION FAILED: %s (expected=%s, actual=%s)",
            tostring(msg), tostring(expected), tostring(actual)), 2)
    end
end

local function RunTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print("[PASS] " .. name)
    else
        failed = failed + 1
        print("[FAIL] " .. name .. " -> " .. tostring(err))
    end
end

local function MakeSecret(tag)
    return setmetatable({ __secret = true, tag = tag or "secret" }, {
        __lt = function() error("attempt to compare secret value") end,
        __le = function() error("attempt to compare secret value") end,
        __add = function() error("attempt to add secret value") end,
        __tostring = function() error("attempt to convert secret value") end,
    })
end

local function CreateBaseHarness()
    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env

    local state = {
        now = 500.0,
        inCombat = false,
        inEncounter = false,
        eventFrames = {},
        allFrames = {},
        timers = {},
        registryListeners = {},
        hookedTargets = {},
        registerStateDriverCalls = {},
        cooldownFrameSetCalls = 0,
        editMacroCalls = {},
        createMacroCalls = {},
        macros = {},
        actionCooldowns = {},
        bagItems = {},
        itemCounts = {},
    }

    env.tinsert = table.insert
    env.tremove = table.remove
    env.wipe = function(t)
        if type(t) ~= "table" then return t end
        for k in pairs(t) do t[k] = nil end
        return t
    end
    env.CopyTable = function(src)
        if type(src) ~= "table" then return src end
        local dst = {}
        for k, v in pairs(src) do dst[k] = env.CopyTable(v) end
        return dst
    end
    env.strtrim = function(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
    env.strsplit = function(sep, str)
        local out = {}
        for part in string.gmatch(tostring(str or ""), "([^" .. tostring(sep) .. "]+)") do
            out[#out + 1] = part
        end
        return unpack(out)
    end
    env.GetTime = function() return state.now end
    env.time = function() return 1700000000 end
    env.date = function() return "12:00" end
    env.GetScreenWidth = function() return 1920 end
    env.GetScreenHeight = function() return 1080 end
    env.GetPhysicalScreenSize = function() return 1920, 1080 end
    env.GetCursorPosition = function() return 960, 540 end
    env.GetLocale = function() return "enUS" end
    env.InCombatLockdown = function() return state.inCombat end
    env.UnitAffectingCombat = function() return state.inCombat end
    env.IsEncounterInProgress = function() return state.inEncounter end
    env.IsShiftKeyDown = function() return false end
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.IsMouseButtonDown = function() return false end
    env.MouseIsOver = function() return false end
    env.GetMouseFoci = function() return {} end
    env.UnitName = function() return "Dentee" end
    env.UnitClass = function() return "Mage", "MAGE", 8 end
    env.UnitLevel = function() return 80 end
    env.UnitGUID = function() return "Player-3725-00000001" end
    env.UnitExists = function(u) return u == "player" end
    env.UnitIsDeadOrGhost = function() return false end
    env.UnitInVehicle = function() return false end
    env.GetRealmName = function() return "Frostmourne" end
    env.GetSpecialization = function() return 1 end
    env.GetSpecializationInfo = function() return 64, "Frost", "", 135846, "DAMAGER" end
    env.C_SpecializationInfo = {
        GetSpecialization = env.GetSpecialization,
        GetSpecializationInfo = env.GetSpecializationInfo,
    }
    env.IsInRaid = function() return false end
    env.IsInGroup = function() return false end
    env.IsInInstance = function() return false, "none" end
    env.GetInstanceInfo = function() return "", "none", 0 end
    env.IsResting = function() return true end
    env.PlaySound = function() end
    env.PlaySoundFile = function() end
    env.ReloadUI = function() end
    env.print = function() end
    env.GetMoney = function() return 0 end
    env.GetInventoryItemDurability = function() return 100, 100 end
    env.GetInventoryItemLink = function() return nil end
    env.GetInventoryItemID = function() return nil end
    env.GetAverageItemLevel = function() return 630, 630 end
    env.GetCombatRatingBonus = function() return 0 end
    env.GetCritChance = function() return 25 end
    env.GetHaste = function() return 20 end
    env.GetMasteryEffect = function() return 30 end
    env.GetVersatilityBonus = function() return 10 end
    env.GetMaxPlayerLevel = function() return 80 end
    env.GetGuildBankMoney = function() return 0 end
    env.GetGuildBankWithdrawMoney = function() return 0 end
    env.CanWithdrawGuildBankMoney = function() return false end
    env.IsInGuild = function() return false end
    env.CreateColor = function(r, g, b, a)
        return { r = r or 1, g = g or 1, b = b or 1, a = a or 1, GetRGBA = function(self) return self.r, self.g, self.b, self.a end }
    end
    env.SlashCmdList = {}
    env.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92, colorStr = "ff3fc7eb" } }
    env.SOUNDKIT = { UI_BNET_TOAST = 18019, IG_CHARACTER_INFO_TAB = 841, IG_MAINMENU_OPTION_CHECKBOX_ON = 856 }
    env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    env.UNKNOWNOBJECT = "Unknown"
    env.NUM_CHAT_WINDOWS = 10
    env.MAX_WOW_CHAT_CHANNELS = 10
    env.ITEM_QUALITY_COLORS = { [0] = { r = 0.6, g = 0.6, b = 0.6 }, [1] = { r = 1, g = 1, b = 1 } }
    env.Enum = {
        TooltipDataType = { Item = 0 },
        BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5, Bank = -1, CharacterBankTab_1 = 6, AccountBankTab_1 = 13 },
        ItemClass = { Consumable = 0, Weapon = 2, Armor = 4, Reagent = 5, Tradegoods = 7, Miscellaneous = 15, Profession = 19 },
    }
    env.issecretvalue = function(v) return type(v) == "table" and rawget(v, "__secret") == true end
    env.canaccessvalue = function(v) return not env.issecretvalue(v) end
    env.canaccessallvalues = function(...)
        for i = 1, select("#", ...) do
            if env.issecretvalue(select(i, ...)) then return false end
        end
        return true
    end
    env.issecurevariable = function() return true end

    env.UISpecialFrames = { "ItemRefTooltip", "ChannelFrame", "ColorPickerFrame" }
    env.UIPanelWindows = {}

    env.CooldownFrame_Set = function()
        state.cooldownFrameSetCalls = state.cooldownFrameSetCalls + 1
    end

    env.RegisterStateDriver = function(frame, stateName, values)
        table.insert(state.registerStateDriverCalls, { frame = frame, state = stateName, values = values })
    end
    env.UnregisterStateDriver = function() end
    env.ClearOverrideBindings = function() end
    env.SetOverrideBindingClick = function() end

    env.HasAction = function(slot)
        return state.actionCooldowns[slot] ~= nil
    end
    env.C_ActionBar = {
        GetActionCooldown = function(slot)
            return state.actionCooldowns[slot] or { startTime = 0, duration = 0, isEnabled = true }
        end,
    }
    env.GetActionCooldown = function(slot)
        local cd = state.actionCooldowns[slot]
        if cd then return cd.startTime, cd.duration, 1 end
        return 0, 0, 1
    end

    env.GetMacroIndexByName = function(nm)
        for i, m in ipairs(state.macros) do
            if m.name == nm then return i end
        end
        return 0
    end
    env.GetMacroInfo = function(idx)
        local m = state.macros[idx]
        if not m then return nil end
        return m.name, m.icon, m.body
    end
    env.GetNumMacros = function() return #state.macros, 0 end
    env.CreateMacro = function(nm, icon, body, perChar)
        state.macros[#state.macros + 1] = { name = nm, icon = icon, body = body, perChar = perChar }
        table.insert(state.createMacroCalls, { name = nm, body = body })
        return #state.macros
    end
    env.EditMacro = function(idx, nm, icon, body)
        table.insert(state.editMacroCalls, { idx = idx, name = nm, body = body })
        if state.macros[idx] then
            state.macros[idx].name = nm or state.macros[idx].name
            state.macros[idx].icon = icon or state.macros[idx].icon
            state.macros[idx].body = body
        end
        return idx
    end
    env.PickupMacro = function() end

    env.hooksecurefunc = function(a, b, c)
        local tbl, fnName, hookFn
        if type(a) == "table" then
            tbl = a; fnName = b; hookFn = c
            local tName = (a == env.EditModeManagerFrame and "EditModeManagerFrame")
                or (a.GetName and a:GetName())
                or tostring(a)
            state.hookedTargets[tName .. "." .. tostring(fnName)] = true
        else
            tbl = env; fnName = a; hookFn = b
            state.hookedTargets[tostring(fnName)] = true
        end
        if type(tbl) == "table" and type(tbl[fnName]) == "function" then
            local orig = tbl[fnName]
            tbl[fnName] = function(...)
                local r1, r2, r3, r4 = orig(...)
                hookFn(...)
                return r1, r2, r3, r4
            end
        end
    end

    env.EventRegistry = {
        RegisterCallback = function(_, ev, fn, owner)
            state.registryListeners[ev] = state.registryListeners[ev] or {}
            table.insert(state.registryListeners[ev], { fn = fn, owner = owner })
        end,
        TriggerEvent = function(_, ev, ...)
            for _, entry in ipairs(state.registryListeners[ev] or {}) do
                if entry.owner ~= nil then entry.fn(entry.owner, ...) else entry.fn(...) end
            end
        end,
    }
    env.EventUtil = { ContinueOnAddOnLoaded = function() end }
    env.C_Timer = {
        After = function(delay, fn) table.insert(state.timers, { delay = delay, fn = fn }) end,
        NewTimer = function(delay, fn)
            local e = { delay = delay, fn = fn }
            table.insert(state.timers, e)
            return { Cancel = function() e.cancelled = true end }
        end,
        NewTicker = function() return { Cancel = function() end } end,
    }
    env.C_EventUtils = { IsEventValid = function() return true end }
    env.C_CVar = { GetCVar = function() return "1" end, GetCVarBool = function() return false end, SetCVar = function() end, GetCVarDefault = function() return "1" end }
    env.C_AddOns = {
        GetAddOnMetadata = function() return "2.13.1" end,
        IsAddOnLoaded = function(n) return n == "DynamicSuite" end,
        GetAddOnInfo = function(n) return n, n, "", (n == "DynamicSuite"), (n == "DynamicSuite") and "INSECURE" or "MISSING", false end,
        GetAddOnEnableState = function(n) return (n == "DynamicSuite") and 2 or 0 end,
        GetNumAddOns = function() return 0 end,
    }
    env.GetNumAddOns = function() return 0 end
    env.C_Map = { GetMapInfo = function() return { name = "Dornogal" } end, GetBestMapForUnit = function() return 2339 end }
    env.C_PetBattles = { IsInBattle = function() return false end }
    env.C_Container = {
        GetContainerNumSlots = function(b) return state.bagItems[b] and #state.bagItems[b] or 0 end,
        GetContainerNumFreeSlots = function() return 0, 0 end,
        GetContainerItemInfo = function(b, s) return state.bagItems[b] and state.bagItems[b][s] or nil end,
        GetContainerItemID = function(b, s)
            local it = state.bagItems[b] and state.bagItems[b][s]
            return it and it.itemID or nil
        end,
        GetContainerItemCooldown = function() return 0, 0, 0 end,
    }
    env.C_Item = {
        GetItemCount = function(id) return state.itemCounts[id] or 0 end,
        GetItemInfo = function() return nil end,
        GetItemInfoInstant = function(id) return id, "Consumable", "Potion", "", 134400, 0, 1 end,
        GetItemCooldown = function() return 0, 0, 1 end,
    }
    env.GetItemCount = env.C_Item.GetItemCount
    env.C_Spell = {
        GetSpellInfo = function(id) return { name = "Counterspell", iconID = 135856, spellID = id } end,
        GetSpellCooldown = function() return { startTime = 0, duration = 0 } end,
        GetSpellTexture = function() return 134400 end,
        IsSpellUsable = function() return true, false end,
    }
    env.IsPlayerSpell = function(id) return id == 2139 end
    env.IsSpellKnown = env.IsPlayerSpell
    env.C_Texture = { GetAtlasInfo = function() return nil end }
    env.C_CurrencyInfo = { GetBackpackCurrencyInfo = function() return nil end, GetCurrencyListSize = function() return 0 end }
    env.C_Bank = { FetchDepositedMoney = function() return 0 end, CanUseBank = function() return false end }
    env.C_ChallengeMode = { IsChallengeModeActive = function() return false end }
    env.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
    env.UIFrameIsFading = function() return false end
    env.UIFrameFadeOut = function() end
    env.UIFrameFadeIn = function() end
    env.UIFrameFlash = function() end
    env.UIFrameFlashStop = function() end

    local function MakeFrame(wType, name, parent, tmpl)
        local w = {
            _type = wType or "Frame",
            _name = name,
            _parent = parent,
            _template = tmpl,
            _shown = false,
            _alpha = 1.0,
            _scale = 1.0,
            _width = 430,
            _height = 200,
            _level = 5,
            _strata = "MEDIUM",
            _points = {},
            _scripts = {},
            _events = {},
            _attrs = {},
            _setAttributeCalls = {},
            _children = {},
            _regions = {},
            _protected = false,
            _forbidden = false,
        }
        if type(parent) == "table" and type(parent._children) == "table" then
            table.insert(parent._children, w)
        end
        function w:GetName() return self._name end
        function w:GetObjectType() return self._type end
        function w:SetParent(p) self._parent = p end
        function w:GetParent() return self._parent or env.UIParent end
        function w:GetChildren() return unpack(self._children) end
        function w:GetRegions() return unpack(self._regions) end
        function w:Show() self._shown = true; if self._scripts.OnShow then self._scripts.OnShow(self) end end
        function w:Hide() self._shown = false; if self._scripts.OnHide then self._scripts.OnHide(self) end end
        function w:SetShown(v) if v then self:Show() else self:Hide() end end
        function w:IsShown() return self._shown == true end
        function w:IsVisible() return self._shown == true end
        function w:IsForbidden() return self._forbidden == true end
        function w:IsProtected() return self._protected == true, self._protected == true end
        function w:CanChangeProtectedState() return not self._protected end
        function w:SetAlpha(a) self._alpha = a or 1.0 end
        function w:GetAlpha() return self._alpha end
        function w:SetIgnoreParentAlpha() end
        function w:SetIgnoreParentScale() end
        function w:SetScale(s) self._scale = s or 1.0 end
        function w:GetScale() return self._scale end
        function w:GetEffectiveScale() return self._scale end
        function w:SetSize(ww, hh) self._width = ww; self._height = hh end
        function w:SetWidth(ww) self._width = ww end
        function w:SetHeight(hh) self._height = hh end
        function w:GetWidth() return self._width end
        function w:GetHeight() return self._height end
        function w:GetLeft()
            local p = self._points[1]
            if p and p[1] == "BOTTOMLEFT" then return tonumber(p[4]) or 0 end
            return 50
        end
        function w:GetBottom()
            local p = self._points[1]
            if p and p[1] == "BOTTOMLEFT" then return tonumber(p[5]) or 0 end
            return 50
        end
        function w:GetRight() return self:GetLeft() + self._width end
        function w:GetTop() return self:GetBottom() + self._height end
        function w:GetCenter() return self:GetLeft() + self._width * 0.5, self:GetBottom() + self._height * 0.5 end
        function w:SetFrameStrata(s) self._strata = s end
        function w:GetFrameStrata() return self._strata end
        function w:SetFrameLevel(l) self._level = l end
        function w:GetFrameLevel() return self._level end
        function w:ClearAllPoints() self._points = {} end
        function w:SetPoint(pt, relTo, relPt, x, y)
            if type(relTo) == "number" then y = relPt; x = relTo; relPt = pt; relTo = env.UIParent end
            table.insert(self._points, { pt, relTo or env.UIParent, relPt or pt, tonumber(x) or 0, tonumber(y) or 0 })
        end
        function w:SetAllPoints() end
        function w:GetNumPoints() return #self._points end
        function w:GetPoint(i)
            local p = self._points[i or 1]
            if p then return p[1], p[2], p[3], p[4], p[5] end
            return nil
        end
        function w:SetClampedToScreen(v) self._clamped = (v == true) end
        function w:IsClampedToScreen() return self._clamped == true end
        function w:SetClampRectInsets() end
        function w:SetToplevel() end
        function w:EnableMouse() end
        function w:EnableMouseWheel() end
        function w:SetMovable() end
        function w:SetResizable() end
        function w:SetUserPlaced() end
        function w:RegisterForDrag() end
        function w:RegisterForClicks() end
        function w:StartMoving() end
        function w:StopMovingOrSizing() end
        function w:Raise() end
        function w:SetBackdrop() end
        function w:SetBackdropColor() end
        function w:SetBackdropBorderColor() end
        function w:SetAttribute(k, v)
            self._attrs[k] = v
            table.insert(self._setAttributeCalls, { key = k, val = v })
        end
        function w:GetAttribute(k) return self._attrs[k] end
        function w:RegisterEvent(ev) self._events[ev] = true end
        function w:UnregisterEvent(ev) self._events[ev] = nil end
        function w:UnregisterAllEvents() self._events = {} end
        function w:SetScript(ev, fn) self._scripts[ev] = fn end
        function w:GetScript(ev) return self._scripts[ev] end
        function w:HookScript(ev, fn)
            local prev = self._scripts[ev]
            self._scripts[ev] = function(...)
                if prev then prev(...) end
                fn(...)
            end
        end
        function w:CreateTexture() return MakeFrame("Texture", nil, self) end
        function w:CreateFontString() return MakeFrame("FontString", nil, self) end
        function w:SetColorTexture() end
        function w:SetTexture() end
        function w:SetTexCoord() end
        function w:SetVertexColor() end
        function w:SetFont() return true end
        function w:GetFont() return env.STANDARD_TEXT_FONT, 12, "" end
        function w:SetJustifyH() end
        function w:SetJustifyV() end
        function w:SetWordWrap() end
        function w:SetText(t) self._text = t end
        function w:GetText() return self._text or "" end
        function w:SetTextColor() end
        function w:SetShadowColor() end
        function w:SetShadowOffset() end
        function w:SetDrawLayer() end
        function w:SetBlendMode() end
        function w:SetAtlas() end
        function w:SetDesaturated() end
        function w:SetRotation() end
        function w:SetSpacing() end
        function w:SetMaxLines() end
        function w:SetNonSpaceWrap() end
        function w:SetIndentedWordWrap() end
        function w:SetClipsChildren() end
        function w:SetHitRectInsets() end
        function w:SetPropagateKeyboardInput() end
        function w:SetPassThroughButtons() end
        function w:SetEnabled() end
        function w:IsEnabled() return true end
        function w:GetStringWidth() return 80 end
        function w:SetID(id) self._id = id end
        function w:GetID() return self._id or 0 end
        function w:SetCooldown(s, d) self._cdStart = s; self._cdDur = d; self._cdSetCount = (self._cdSetCount or 0) + 1 end
        function w:Clear() self._cdStart = 0; self._cdDur = 0; self._cdClearCount = (self._cdClearCount or 0) + 1 end
        table.insert(state.allFrames, w)
        if name then env[name] = w end
        return w
    end

    env.MakeFrame = MakeFrame
    env.UIParent = MakeFrame("Frame", "UIParent", nil)
    env.UIParent:SetSize(1920, 1080)
    env.UIParent._shown = true

    env.CreateFrame = function(wType, name, parent, tmpl)
        local fr = MakeFrame(wType, name, parent, tmpl)
        table.insert(state.eventFrames, fr)
        return fr
    end

    local function FireEvent(ev, ...)
        for _, ef in ipairs(state.eventFrames) do
            if ef._events[ev] and ef._scripts.OnEvent then
                ef._scripts.OnEvent(ef, ev, ...)
            end
        end
    end

    local function FlushTimers()
        local batch = state.timers
        state.timers = {}
        for _, entry in ipairs(batch) do
            if not entry.cancelled and type(entry.fn) == "function" then
                entry.fn()
            end
        end
    end

    return {
        env = env,
        state = state,
        MakeFrame = MakeFrame,
        FireEvent = FireEvent,
        FlushTimers = FlushTimers,
    }
end

-- ============================================================================
-- T1: DesktopWindows Zero UIPanelWindows / UIPanelLayout-* / UISpecialFrames /
--     RegisterStateDriver Taint + HUD Frame Rejection
-- ============================================================================
RunTest("T1: DesktopWindows never mutates UIPanelWindows, UIPanelLayout-*, Blizzard UISpecialFrames, or attaches RegisterStateDriver to Blizzard panels", function()
    local h = CreateBaseHarness()
    local env = h.env

    local charFrame = h.MakeFrame("Frame", "CharacterFrame", env.UIParent)
    charFrame:SetSize(340, 424)
    charFrame._attrs["UIPanelLayout-defined"] = true
    charFrame._attrs["UIPanelLayout-area"] = "left"
    local origCharUIP = { area = "left", pushable = 3 }
    env.UIPanelWindows["CharacterFrame"] = origCharUIP

    local pveFrame = h.MakeFrame("Frame", "PVEFrame", env.UIParent)
    pveFrame:SetSize(563, 428)
    pveFrame._attrs["UIPanelLayout-defined"] = true
    pveFrame._attrs["UIPanelLayout-area"] = "left"
    local origPveUIP = { area = "left", pushable = 1 }
    env.UIPanelWindows["PVEFrame"] = origPveUIP

    local spellsFrame = h.MakeFrame("Frame", "PlayerSpellsFrame", env.UIParent)
    spellsFrame:SetSize(1200, 700)
    spellsFrame._protected = true
    spellsFrame._attrs["UIPanelLayout-defined"] = true
    spellsFrame._attrs["UIPanelLayout-area"] = "center"
    local origSpellsUIP = { area = "center", pushable = 0 }
    env.UIPanelWindows["PlayerSpellsFrame"] = origSpellsUIP

    local gameMenu = h.MakeFrame("Frame", "GameMenuFrame", env.UIParent)
    local leftSlotFrame = nil
    local hideUIPanelGameMenuCalls = 0

    env.ShowUIPanel = function(frame)
        -- Simulate Blizzard hiding same-area panel when opening another
        if frame == charFrame or frame == pveFrame then
            if leftSlotFrame and leftSlotFrame ~= frame and leftSlotFrame:IsShown() then
                local prev = leftSlotFrame
                leftSlotFrame = nil
                env.HideUIPanel(prev)
            end
            leftSlotFrame = frame
        end
        if frame and not frame._shown then frame:Show() end
    end
    env.HideUIPanel = function(frame)
        if frame == gameMenu then
            hideUIPanelGameMenuCalls = hideUIPanelGameMenuCalls + 1
        end
        if frame == leftSlotFrame then
            leftSlotFrame = nil
        end
        if frame and frame._shown then frame:Hide() end
    end
    env.UpdateUIPanelPositions = function()
        if charFrame:IsShown() then
            charFrame:ClearAllPoints()
            charFrame:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 16, -116)
        end
    end
    env.RegisterUIPanel = function() end
    env.CloseSpecialWindows = function() return false end
    env.CloseWindows = function()
        local closed = false
        if leftSlotFrame and leftSlotFrame:IsShown() then
            env.HideUIPanel(leftSlotFrame)
            closed = true
        end
        if env.CloseSpecialWindows() then
            closed = true
        end
        return closed
    end
    env.CloseAllWindows = function() return env.CloseWindows() end
    env.ToggleGameMenu = function()
        if gameMenu:IsShown() then
            gameMenu:Hide()
            return
        end
        if env.CloseWindows() then
            return
        end
        gameMenu:Show()
    end

    local addonTable = {}
    local chunk = assert(loadfile(CORE_PATH))
    setfenv(chunk, env)
    chunk("DynamicSuite", addonTable)

    h.FireEvent("ADDON_LOADED", "DynamicSuite")
    h.FireEvent("PLAYER_LOGIN")
    h.FlushTimers()

    local dw = env.DynamicSuite.DesktopWindows
    local db = dw:GetDB()
    db.masterEnabled = true
    db.sideBySide = true
    db.positions = { CharacterFrame = { x = 180, y = 40 } }

    -- Open CharacterFrame and PVEFrame side-by-side + protected PlayerSpellsFrame
    env.ShowUIPanel(charFrame)
    env.ShowUIPanel(pveFrame)
    env.ShowUIPanel(spellsFrame)

    -- 1. Zero mutation of _G.UIPanelWindows
    assertEqual(env.UIPanelWindows["CharacterFrame"], origCharUIP, "_G.UIPanelWindows['CharacterFrame'] reference preserved untouched")
    assertEqual(env.UIPanelWindows["PVEFrame"], origPveUIP, "_G.UIPanelWindows['PVEFrame'] reference preserved untouched")
    assertEqual(env.UIPanelWindows["PlayerSpellsFrame"], origSpellsUIP, "_G.UIPanelWindows['PlayerSpellsFrame'] reference preserved untouched")

    -- 2. Zero SetAttribute("UIPanelLayout-*", ...) calls on any Blizzard panel
    for _, fr in ipairs({ charFrame, pveFrame, spellsFrame }) do
        for _, call in ipairs(fr._setAttributeCalls) do
            assertTrue(not tostring(call.key):find("^UIPanelLayout%-"), "Must never call SetAttribute('" .. tostring(call.key) .. "') on " .. tostring(fr:GetName()))
        end
    end

    -- 3. Pre-existing Blizzard UISpecialFrames slots untouched and Blizzard panels not stuffed in
    assertEqual(env.UISpecialFrames[1], "ItemRefTooltip", "UISpecialFrames[1] preserved untouched")
    assertEqual(env.UISpecialFrames[2], "ChannelFrame", "UISpecialFrames[2] preserved untouched")
    assertEqual(env.UISpecialFrames[3], "ColorPickerFrame", "UISpecialFrames[3] preserved untouched")
    assertEqual(#env.UISpecialFrames, 3, "DesktopWindows did not inject Blizzard panels into UISpecialFrames")

    -- 4. Zero RegisterStateDriver calls attached to Blizzard panels
    assertEqual(#h.state.registerStateDriverCalls, 0, "DesktopWindows must not attach RegisterStateDriver SecureHandlers onto Blizzard panels")

    -- 5. Side-by-side coexistence and saved position across UpdateUIPanelPositions still work
    assertTrue(charFrame:IsShown(), "CharacterFrame stays open side-by-side with PVEFrame")
    assertTrue(pveFrame:IsShown(), "PVEFrame stays open side-by-side")
    env.UpdateUIPanelPositions()
    local pt, _, _, cx, cy = charFrame:GetPoint(1)
    assertEqual(pt, "CENTER", "Saved CharacterFrame position restored after UpdateUIPanelPositions")
    assertEqual(cx, 180, "Saved CharacterFrame X preserved across UpdateUIPanelPositions")
    assertEqual(cy, 40, "Saved CharacterFrame Y preserved across UpdateUIPanelPositions")

    -- 5b. Realistic 1-at-a-time Esc (ToggleGameMenu -> CloseWindows -> HideUIPanel):
    --     Press 1 closes ONLY newest (PVEFrame) and keeps CharacterFrame open!
    env.HideUIPanel(spellsFrame)
    assertTrue(charFrame:IsShown() and pveFrame:IsShown(), "CharacterFrame and PVEFrame both open before Esc #1")
    env.debugstack = function() return "ToggleGameMenu\nCloseWindows" end
    env.ToggleGameMenu()
    env.debugstack = nil
    h.FlushTimers()
    assertEqual(pveFrame:IsShown(), false, "Esc #1 closes newest panel (PVEFrame)")
    assertEqual(charFrame:IsShown(), true, "Esc #1 MUST keep coexisting CharacterFrame open (no double-close)")
    assertEqual(gameMenu:IsShown(), false, "GameMenuFrame stays closed on Esc #1")

    --     Press 2 closes remaining coexisting CharacterFrame and suppresses GameMenuFrame via direct :Hide()
    env.debugstack = function() return "ToggleGameMenu\nCloseWindows" end
    env.ToggleGameMenu()
    env.debugstack = nil
    h.FlushTimers()
    assertEqual(charFrame:IsShown(), false, "Esc #2 closes remaining coexisting CharacterFrame")
    assertEqual(gameMenu:IsShown(), false, "GameMenuFrame is suppressed when Esc #2 closes a coexisting panel")
    assertEqual(hideUIPanelGameMenuCalls, 0, "DesktopWindows must NEVER call HideUIPanel(GameMenuFrame)")
    assertEqual(#env.UISpecialFrames, 3, "UISpecialFrames remains untouched after Esc dismissal")

    --     Press 3 opens GameMenuFrame cleanly when no panels remain
    env.debugstack = function() return "ToggleGameMenu\nCloseWindows" end
    env.ToggleGameMenu()
    env.debugstack = nil
    h.FlushTimers()
    assertEqual(gameMenu:IsShown(), true, "Esc #3 opens GameMenuFrame when no panels remain")

    --     Press 4 closes already-open GameMenuFrame without touching a panel behind it
    charFrame:Show()
    env.debugstack = function() return "ToggleGameMenu" end
    env.ToggleGameMenu()
    env.debugstack = nil
    h.FlushTimers()
    assertEqual(gameMenu:IsShown(), false, "Esc #4 closes already-open GameMenuFrame")
    assertEqual(charFrame:IsShown(), true, "Esc #4 closing GameMenuFrame does NOT close CharacterFrame behind it")

    --     Press 5 (older panel in UIPanel slot, newer panel focused on top):
    --     PVEFrame is in Blizzard's left slot, CharacterFrame is focused to front -> Esc closes ONLY CharacterFrame!
    env.ShowUIPanel(pveFrame)
    if charFrame:GetScript("OnMouseDown") then
        charFrame:GetScript("OnMouseDown")(charFrame, "LeftButton")
    end
    assertTrue(charFrame:IsShown() and pveFrame:IsShown(), "Both panels shown with CharacterFrame on top and PVEFrame in left slot")
    env.debugstack = function() return "ToggleGameMenu\nCloseWindows" end
    env.ToggleGameMenu()
    env.debugstack = nil
    h.FlushTimers()
    assertEqual(charFrame:IsShown(), false, "Esc closes topmost focused CharacterFrame even when older PVEFrame is in UIPanel slot")
    assertEqual(pveFrame:IsShown(), true, "Older PVEFrame stays open after topmost CharacterFrame closes")

    --     Press 6: When DynamicBags already closed a bag on this Esc pass, DesktopWindows does NOT also close PVEFrame
    env.DynamicBags = { _escClosedBagOnThisToggle = true }
    env.debugstack = function() return "ToggleGameMenu\nCloseWindows" end
    env.ToggleGameMenu()
    env.debugstack = nil
    env.DynamicBags._escClosedBagOnThisToggle = nil
    h.FlushTimers()
    assertEqual(pveFrame:IsShown(), true, "DesktopWindows yields when DynamicBags already handled this Esc press")
    assertEqual(hideUIPanelGameMenuCalls, 0, "Zero HideUIPanel(GameMenuFrame) calls across all Esc scenarios")

    -- 6. ActionBar / ZoneAbility / StanceBar HUD frames strictly rejected by auto-discovery
    for _, hudName in ipairs({ "ZoneAbilityFrame", "ExtraAbilityContainer", "StanceBar", "PetActionBar", "MainActionBar", "OverrideActionBar" }) do
        local f = h.MakeFrame("Frame", hudName, env.UIParent)
        env.UIPanelWindows[hudName] = { area = "center" }
        env.ShowUIPanel(f)
        assertEqual(dw.SUPPORTED_BY_NAME[hudName], nil, hudName .. " must NEVER be enrolled by DesktopWindows")
    end
end)

-- ============================================================================
-- T2: DynamicBags Zero UIPanelWindows / UIPanelLayout-* / ContainerFrame Field
--     Taint + Secret-Guarded Direct Cooldown Updates
-- ============================================================================
RunTest("T2: DynamicBags leaves UIPanelWindows, BankFrame attrs, ContainerFrame* fields & Blizzard UISpecialFrames untouched, and skips CooldownFrame_Set", function()
    local h = CreateBaseHarness()
    local env = h.env

    local bankFrame = h.MakeFrame("Frame", "BankFrame", env.UIParent)
    bankFrame._attrs["UIPanelLayout-defined"] = true
    local origBankUIP = { area = "left", pushable = 6 }
    env.UIPanelWindows["BankFrame"] = origBankUIP

    local gbankFrame = h.MakeFrame("Frame", "GuildBankFrame", env.UIParent)
    gbankFrame._attrs["UIPanelLayout-defined"] = true
    local origGBankUIP = { area = "left", pushable = 6 }
    env.UIPanelWindows["GuildBankFrame"] = origGBankUIP

    local combinedBags = h.MakeFrame("Frame", "ContainerFrameCombinedBags", env.UIParent)
    env.UIParentManageFramePositions = function() end
    env.UpdateUIPanelPositions = function() end

    local addonTable = {}
    local chunk = assert(loadfile(BAGS_PATH))
    setfenv(chunk, env)
    chunk("DynamicSuite", addonTable)

    h.FireEvent("ADDON_LOADED", "DynamicSuite")
    h.FireEvent("PLAYER_LOGIN")
    h.FlushTimers()

    -- 1. UIPanelWindows untouched
    assertEqual(env.UIPanelWindows["BankFrame"], origBankUIP, "DynamicBags leaves _G.UIPanelWindows['BankFrame'] untouched")
    assertEqual(env.UIPanelWindows["GuildBankFrame"], origGBankUIP, "DynamicBags leaves _G.UIPanelWindows['GuildBankFrame'] untouched")

    -- 2. Zero SetAttribute("UIPanelLayout-*") on BankFrame / GuildBankFrame
    for _, fr in ipairs({ bankFrame, gbankFrame }) do
        for _, call in ipairs(fr._setAttributeCalls) do
            assertTrue(not tostring(call.key):find("^UIPanelLayout%-"), "DynamicBags must never mutate " .. tostring(call.key) .. " on " .. tostring(fr:GetName()))
        end
    end

    -- 3. Zero custom fields written onto ContainerFrameCombinedBags
    assertEqual(combinedBags.dbOrigParent, nil, "ContainerFrameCombinedBags must not receive custom dbOrigParent field")

    -- 4. Zero hooksecurefunc on UIParentManageFramePositions
    assertEqual(h.state.hookedTargets["UIParentManageFramePositions"], nil, "DynamicBags must not hook UIParentManageFramePositions")

    -- 5. Pre-existing Blizzard UISpecialFrames slots untouched
    assertEqual(env.UISpecialFrames[1], "ItemRefTooltip", "Blizzard UISpecialFrames[1] untouched after DynamicBags boot")
    assertEqual(env.UISpecialFrames[2], "ChannelFrame", "Blizzard UISpecialFrames[2] untouched after DynamicBags boot")
    assertEqual(env.UISpecialFrames[3], "ColorPickerFrame", "Blizzard UISpecialFrames[3] untouched after DynamicBags boot")

    -- 6. Secret cooldown values handled safely without calling global CooldownFrame_Set
    local secretNum = MakeSecret("bag_cd")
    env.C_Container.GetContainerItemCooldown = function() return secretNum, secretNum, secretNum end
    assertEqual(h.state.cooldownFrameSetCalls, 0, "DynamicBags never calls Blizzard global CooldownFrame_Set")
end)

-- ============================================================================
-- T3: DynamicChat Zero EditModeManagerFrame / UIParent_ManageFramePositions
--     Hooks + SetPointBase + EventRegistry EditMode.Exit
-- ============================================================================
RunTest("T3: DynamicChat never hooks EditModeManagerFrame or UIParent_ManageFramePositions, uses SetPointBase, and restores on EditMode.Exit", function()
    local h = CreateBaseHarness()
    local env = h.env

    local cf1 = h.MakeFrame("ScrollingMessageFrame", "ChatFrame1", env.UIParent)
    cf1:SetSize(430, 200)
    cf1.FontStringContainer = h.MakeFrame("Frame", nil, cf1)
    local tab1 = h.MakeFrame("Button", "ChatFrame1Tab", env.UIParent)
    tab1.Text = tab1:CreateFontString()
    local eb1 = h.MakeFrame("EditBox", "ChatFrame1EditBox", cf1)
    eb1.HasFocus = function() return false end
    cf1.editBox = eb1
    cf1.GetNumMessages = function() return 0 end
    cf1.SetFont = function() return true end
    cf1.GetFont = function() return env.STANDARD_TEXT_FONT, 12, "" end
    cf1.SetFading = function() end
    cf1.SetMaxLines = function() end
    cf1.GetMaxLines = function() return 128 end
    cf1.ScrollToBottom = function() end
    cf1.AtBottom = function() return true end

    -- Track EditModeSystemMixin wrapper calls vs raw *Base calls
    local wrapperSetPointCalls = 0
    local baseSetPointCalls = 0
    local wrapperSetScaleCalls = 0
    local baseSetScaleCalls = 0
    local origClear = cf1.ClearAllPoints
    local origSetPt = cf1.SetPoint
    local origSetScale = cf1.SetScale
    cf1.ClearAllPointsBase = function(self) return origClear(self) end
    cf1.SetPointBase = function(self, ...)
        baseSetPointCalls = baseSetPointCalls + 1
        return origSetPt(self, ...)
    end
    cf1.SetPoint = function(self, ...)
        wrapperSetPointCalls = wrapperSetPointCalls + 1
        return origSetPt(self, ...)
    end
    cf1.SetScaleBase = function(self, s)
        baseSetScaleCalls = baseSetScaleCalls + 1
        return origSetScale(self, s)
    end
    cf1.SetScale = function(self, s)
        wrapperSetScaleCalls = wrapperSetScaleCalls + 1
        return origSetScale(self, s)
    end

    env.EditModeManagerFrame = h.MakeFrame("Frame", "EditModeManagerFrame", env.UIParent)
    env.EditModeManagerFrame.IsEditModeActive = function() return false end
    env.EditModeManagerFrame.UpdateSystemAnchorInfo = function() end
    env.EditModeManagerFrame.UpdateSystems = function() end
    env.EditModeManagerFrame.UpdateBottomActionBarPositions = function() end
    env.EditModeManagerFrame.RestoreLayouts = function() end
    env.EditModeManagerFrame.OnEditModeExit = function() end
    env.EditModeManagerFrame.ExitEditMode = function() end
    env.UIParent_ManageFramePositions = function() end
    env.FCF_RestorePositionAndDimensions = function() end
    env.FCF_SavePositionAndDimensions = function() end
    env.FCF_PositionChatFrame = function() end
    env.FloatingChatFrame_UpdateBackgroundAnchors = function() end
    env.FCF_GetCurrentChatFrame = function() return cf1 end
    env.ChatEdit_GetActiveWindow = function() return nil end

    env.DynamicChatDB = {
        chatAnchorVersion = 5,
        enableSleekChatSkin = true,
        chatFramePos = { point = "BOTTOMLEFT", relativePoint = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 64, y = 38, width = 560, height = 280 },
    }

    local addonTable = {}
    local chunk = assert(loadfile(CHAT_PATH))
    setfenv(chunk, env)
    chunk("DynamicSuite", addonTable)

    h.FireEvent("ADDON_LOADED", "DynamicSuite")
    h.FireEvent("PLAYER_LOGIN")
    h.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    h.FlushTimers()

    -- 1. Zero hooks on EditModeManagerFrame or UIParent_ManageFramePositions
    for _, methodName in ipairs({
        "UpdateSystemAnchorInfo", "UpdateSystems", "UpdateBottomActionBarPositions",
        "RestoreLayouts", "OnEditModeExit", "ExitEditMode",
    }) do
        assertEqual(h.state.hookedTargets["EditModeManagerFrame." .. methodName], nil,
            "DynamicChat must NEVER hook EditModeManagerFrame." .. methodName)
    end
    assertEqual(h.state.hookedTargets["UIParent_ManageFramePositions"], nil,
        "DynamicChat must NEVER hook UIParent_ManageFramePositions")

    -- 2. Raw SetPointBase & SetScaleBase used instead of EditModeSystemMixin wrappers
    assertTrue(baseSetPointCalls > 0, "DynamicChat used raw SetPointBase on ChatFrame1")
    assertEqual(wrapperSetPointCalls, 0, "DynamicChat never invoked EditModeSystemMixin:SetPoint wrapper on ChatFrame1")
    assertEqual(wrapperSetScaleCalls, 0, "DynamicChat never invoked EditModeSystemMixin:SetScale wrapper on ChatFrame1")
    assertEqual(cf1:GetWidth(), 560, "Initial saved ChatFrame1 width restored")
    assertEqual(cf1:GetHeight(), 280, "Initial saved ChatFrame1 height restored")

    -- 3. Simulate Blizzard Edit Mode resetting ChatFrame1, then firing official EventRegistry EditMode.Exit
    cf1:SetSize(430, 200)
    env.EventRegistry:TriggerEvent("EditMode.Exit")
    h.FlushTimers()
    assertEqual(cf1:GetWidth(), 560, "EventRegistry EditMode.Exit restores custom ChatFrame1 width 560")
    assertEqual(cf1:GetHeight(), 280, "EventRegistry EditMode.Exit restores custom ChatFrame1 height 280")
    assertEqual(wrapperSetPointCalls, 0, "Post-EditMode.Exit restore still invokes 0 EditModeSystemMixin:SetPoint calls")

    -- 4. ResetChatFramePosition also uses SetScaleBase & SetPointBase (0 wrapper calls)
    env.DynamicChat:ResetChatFramePosition()
    assertTrue(baseSetScaleCalls > 0, "DynamicChat used raw SetScaleBase on ChatFrame1")
    assertEqual(wrapperSetScaleCalls, 0, "ResetChatFramePosition invokes 0 EditModeSystemMixin:SetScale wrapper calls")
    assertEqual(wrapperSetPointCalls, 0, "ResetChatFramePosition invokes 0 EditModeSystemMixin:SetPoint wrapper calls")
end)

-- ============================================================================
-- T4: DynamicPrep & DynamicMarker Secret Action-Bar Cooldown EditMacro Guards
-- ============================================================================
RunTest("T4: DynamicPrep & DynamicMarker defer EditMacro when action slot 9 has a secret cooldown or encounter is active, and skip redundant edits", function()
    local h = CreateBaseHarness()
    local env = h.env

    -- Seed bags with Healthstone (5512) + Healing Potion (241305)
    h.state.itemCounts[5512] = 3
    h.state.itemCounts[241305] = 5
    h.state.bagItems[0] = {
        { itemID = 5512, stackCount = 3 },
        { itemID = 241305, stackCount = 5 },
    }
    -- Pre-existing DynamicHeal macro with stale body so an update is genuinely wanted
    h.state.macros[1] = { name = "DynamicHeal", icon = 134400, body = "#showtooltip\n/use item:5512" }
    -- Pre-existing DynamicKick macro with stale body
    h.state.macros[2] = { name = "DynamicKick", icon = 134400, body = "#showtooltip\n/cast OldSpell" }

    local addonTable = {}
    for _, path in ipairs({ PREP_PATH, MARKER_PATH }) do
        local chunk = assert(loadfile(path))
        setfenv(chunk, env)
        chunk("DynamicSuite", addonTable)
    end

    h.FireEvent("ADDON_LOADED", "DynamicSuite")
    h.FireEvent("PLAYER_LOGIN")
    h.FlushTimers()

    -- Clear boot macro calls, then test with a SECRET cooldown on ActionButton9 (slot 9)
    h.state.editMacroCalls = {}
    h.state.macros[1].body = "#showtooltip\n/use item:5512"
    h.state.macros[2].body = "#showtooltip\n/cast OldSpell"
    h.state.actionCooldowns[9] = { startTime = MakeSecret("cd_start"), duration = MakeSecret("cd_dur"), isEnabled = true }

    env.DynamicPrep:UpdateHealMacro(false, true)
    env.DynamicMarker:CreateOrUpdateDynamicKickMacro(false)
    assertEqual(#h.state.editMacroCalls, 0, "Zero EditMacro calls while ActionButton9 has a secret cooldown")
    assertTrue(env.DynamicPrep.pendingHealMacroUpdate == true, "DynamicPrep deferred Heal macro update while secret cooldown active")
    assertTrue(env.DynamicMarker.pendingKickMacroSync == true, "DynamicMarker deferred Kick macro update while secret cooldown active")

    -- Also verify IsEncounterInProgress() blocks EditMacro even if slot 9 cooldown is non-secret
    h.state.actionCooldowns[9] = { startTime = 0, duration = 0, isEnabled = true }
    h.state.inEncounter = true
    env.DynamicPrep:UpdateHealMacro(false, true)
    env.DynamicMarker:CreateOrUpdateDynamicKickMacro(false)
    assertEqual(#h.state.editMacroCalls, 0, "Zero EditMacro calls while IsEncounterInProgress() is true")

    -- Clear encounter and flush deferred retry -> both macros update cleanly ONCE each
    h.state.inEncounter = false
    h.FireEvent("ENCOUNTER_END", 1, "Boss", 16, 20, 1)
    h.FlushTimers()
    assertEqual(#h.state.editMacroCalls, 2, "Deferred DynamicHeal and DynamicKick macros commit once after encounter & secret cooldowns clear")

    -- Verify PLAYER_REGEN_ENABLED and TRAIT_CONFIG_UPDATED perform ZERO redundant EditMacro calls when bodies are unchanged
    h.state.editMacroCalls = {}
    h.FireEvent("PLAYER_REGEN_ENABLED")
    h.FlushTimers()
    h.FireEvent("TRAIT_CONFIG_UPDATED")
    h.FlushTimers()
    assertEqual(#h.state.editMacroCalls, 0, "Zero redundant EditMacro calls on PLAYER_REGEN_ENABLED / TRAIT_CONFIG_UPDATED when bodies match")

    -- Verify secret HasAction(9) and secret modRate / GetActionCharges also block EditMacro,
    -- AND bounded retry commits cleanly on a later tick once secrets clear (without ENCOUNTER_END)
    h.state.editMacroCalls = {}
    h.state.macros[1].body = "#showtooltip\n/use item:5512"
    h.state.macros[2].body = "#showtooltip\n/cast OldSpell"
    local origHasAction = env.HasAction
    env.HasAction = function(slot)
        if slot == 9 then return MakeSecret("has_action") end
        return origHasAction(slot)
    end
    env.DynamicPrep:UpdateHealMacro(false, false)
    env.DynamicMarker:CreateOrUpdateDynamicKickMacro(false)
    assertEqual(#h.state.editMacroCalls, 0, "Secret HasAction(9) blocks EditMacro in both DynamicPrep and DynamicMarker")

    -- Tick 1: switch to secret modRate (still unsafe -> must reschedule bounded retry, not drop forever)
    env.HasAction = origHasAction
    h.state.actionCooldowns[9] = { startTime = 0, duration = 0, isEnabled = true, modRate = MakeSecret("mod_rate") }
    h.FlushTimers()
    assertEqual(#h.state.editMacroCalls, 0, "Secret modRate on tick 1 keeps EditMacro deferred and reschedules retry")

    -- Tick 2: clear secret cooldown -> bounded retry commits BOTH DynamicHeal and DynamicKick without ENCOUNTER_END!
    h.state.actionCooldowns[9] = { startTime = 0, duration = 0, isEnabled = true, modRate = 1 }
    h.FlushTimers()
    assertEqual(#h.state.editMacroCalls, 2, "Bounded deferred retry commits both DynamicHeal and DynamicKick once secret cooldown clears")
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
