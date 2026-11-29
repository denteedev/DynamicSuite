-- ============================================================================
-- Headless Lua 5.1 Regression Suite: Pre-12.1.7 Hardening Audit
-- Verifies every defect & guard tightened across:
--   T1. DynamicSuite_Core: fail-closed secret probes & forbidden GameTooltip guards
--   T2. DynamicCursor: zero per-frame Show/Hide churn when stationary, secret
--       UNIT_SPELLCAST_* unit tokens, and secret screen/forbidden tooltip safety
--   T3. DynamicBags: TooltipDataProcessor disabled/forbidden-owner/secret guards,
--       zero sync Show(), and C_TooltipInfo secret lines/quality guards
--   T4. DynamicTalent: AppendHeroSwapTooltipHint forbidden & owner-match guards,
--       secret OnMouseUp args, and O(1) empty-bind PLAYER_TARGET_CHANGED exit
--   T5. DynamicChat: secret GetNumMessages/messageTypeList/isLocked/isDocked,
--       idempotent EditBox chrome re-stripping, 2-point EditBox offset drift fix,
--       combat _pendingEditBoxSkinFlush on PLAYER_REGEN_ENABLED, OnEditBoxFocusLost
--       re-anchoring & EllesmereUI hide guard, BN_WHISPER Middle-Click protection,
--       and zero alteration of Blizzard clubFinder/clubTicket guild/community links
-- Pure ASCII Only.
-- ============================================================================

local CORE_PATH   = "DynamicSuite/DynamicSuite_Core.lua"
local CURSOR_PATH = "DynamicSuite/Modules/DynamicCursor.lua"
local BAGS_PATH   = "DynamicSuite/Modules/DynamicBags.lua"
local TALENT_PATH = "DynamicSuite/Modules/DynamicTalent.lua"
local CHAT_PATH   = "DynamicSuite/Modules/DynamicChat.lua"
local GROUP_PATH  = "DynamicSuite/Modules/DynamicGroup.lua"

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
    return setmetatable({ __testSecret = true, tag = tag or "secret" }, {
        __lt = function() error("Attempt to compare secret value") end,
        __le = function() error("Attempt to compare secret value") end,
        __add = function() error("Attempt to do arithmetic on secret value") end,
        __sub = function() error("Attempt to do arithmetic on secret value") end,
        __mul = function() error("Attempt to do arithmetic on secret value") end,
        __concat = function() error("Attempt to concat secret value") end,
        __len = function() error("Attempt to measure secret value") end,
        __index = function() error("Attempt to index secret value") end,
    })
end

local function CreateBaseEnv()
    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env

    local state = {
        now = 250.0,
        epoch = 1700000000,
        inCombat = false,
        inRaid = false,
        resting = false,
        throwSecretApi = false,
        eventFrames = {},
        allFrames = {},
        timers = {},
        hooks = {},
        registryListeners = {},
        tooltipPostCalls = {},
        calls = {
            unitExists = 0,
            unitIsPlayer = 0,
            getInstanceInfo = 0,
            fcfClose = 0,
            chatFilterRegs = 0,
            addMessage = 0,
        },
    }

    env.wipe = function(t)
        if type(t) ~= "table" then return t end
        for k in pairs(t) do t[k] = nil end
        return t
    end
    env.tinsert = table.insert
    env.tremove = table.remove
    env.strtrim = function(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
    env.strsplit = function(sep, str)
        local out = {}
        for part in string.gmatch(tostring(str or ""), "([^" .. tostring(sep) .. "]+)") do
            out[#out + 1] = part
        end
        return unpack(out)
    end
    env.CopyTable = function(src)
        if type(src) ~= "table" then return src end
        local dst = {}
        for k, v in pairs(src) do dst[k] = env.CopyTable(v) end
        return dst
    end
    env.GetTime = function() return state.now end
    env.time = function() return state.epoch end
    env.date = function() return "23:40" end
    env.GetScreenWidth = function() return 1920 end
    env.GetScreenHeight = function() return 1080 end
    env.GetPhysicalScreenSize = function() return 1920, 1080 end
    env.GetCursorPosition = function() return 600, 400 end
    env.GetLocale = function() return "enUS" end
    env.InCombatLockdown = function() return state.inCombat end
    env.UnitAffectingCombat = function() return state.inCombat end
    env.IsResting = function() return state.resting end
    env.IsShiftKeyDown = function() return false end
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.IsMouseButtonDown = function() return false end
    env.UnitName = function(u)
        if u == "player" then return "Dentee" end
        return "TargetMob"
    end
    env.UnitClass = function() return "Mage", "MAGE", 8 end
    env.UnitLevel = function() return 80 end
    env.UnitGUID = function() return "Player-3725-00000001" end
    env.UnitExists = function(u)
        state.calls.unitExists = state.calls.unitExists + 1
        return u == "player" or u == "target"
    end
    env.UnitIsPlayer = function()
        state.calls.unitIsPlayer = state.calls.unitIsPlayer + 1
        return false
    end
    env.UnitIsDeadOrGhost = function() return false end
    env.UnitInVehicle = function() return false end
    env.GetRealmName = function() return "Frostmourne" end
    env.GetSpecialization = function() return 1 end
    env.GetSpecializationInfo = function() return 64, "Frost", "", 135846, "DAMAGER" end
    env.C_SpecializationInfo = {
        GetSpecialization = env.GetSpecialization,
        GetSpecializationInfo = env.GetSpecializationInfo,
    }
    env.IsInRaid = function() return state.inRaid end
    env.IsInGroup = function() return state.inRaid end
    env.IsInInstance = function() return state.inRaid, state.inRaid and "raid" or "none" end
    env.GetInstanceInfo = function()
        state.calls.getInstanceInfo = state.calls.getInstanceInfo + 1
        return "", state.inRaid and "raid" or "none", state.inRaid and 16 or 0
    end
    env.SpellIsTargeting = function() return false end
    env.PlaySound = function() end
    env.PlaySoundFile = function() end
    env.ReloadUI = function() end
    env.print = function() end
    env.GetCursorInfo = function() return nil end
    env.GetMoney = function() return 0 end
    env.GetGuildBankMoney = function() return 0 end
    env.GetGuildBankWithdrawMoney = function() return 0 end
    env.CanWithdrawGuildBankMoney = function() return false end
    env.IsInGuild = function() return false end
    env.GetMouseFoci = function() return {} end
    env.CreateColor = function(r, g, b, a)
        return { r = r or 1, g = g or 1, b = b or 1, a = a or 1, GetRGBA = function(self) return self.r, self.g, self.b, self.a end }
    end
    env.UISpecialFrames = {}
    env.SlashCmdList = {}
    env.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92, colorStr = "ff3fc7eb" } }
    env.SOUNDKIT = { UI_BNET_TOAST = 18019, IG_CHARACTER_INFO_TAB = 841, IG_MAINMENU_OPTION_CHECKBOX_ON = 856 }
    env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    env.UNKNOWNOBJECT = "Unknown"
    env.NUM_CHAT_WINDOWS = 10
    env.MAX_WOW_CHAT_CHANNELS = 10
    env.ITEM_SOULBOUND = "Soulbound"
    env.ITEM_BIND_ON_PICKUP = "Binds when picked up"
    env.ITEM_BIND_ON_EQUIP = "Binds when equipped"
    env.ITEM_QUALITY_COLORS = {
        [0] = { r = 0.6, g = 0.6, b = 0.6 },
        [1] = { r = 1, g = 1, b = 1 },
        [2] = { r = 0.1, g = 1, b = 0 },
        [3] = { r = 0, g = 0.4, b = 0.9 },
        [4] = { r = 0.6, g = 0.2, b = 0.9 },
    }
    env.Enum = {
        TooltipDataType = { Item = 0 },
        BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5, Bank = -1, CharacterBankTab_1 = 6, AccountBankTab_1 = 13 },
    }

    env.issecretvalue = function(v)
        if state.throwSecretApi then error("issecretvalue failed") end
        return type(v) == "table" and rawget(v, "__testSecret") == true
    end
    env.canaccessvalue = function(v)
        if state.throwSecretApi then error("canaccessvalue failed") end
        return not (type(v) == "table" and rawget(v, "__testSecret") == true)
    end

    env.ChatFrame_AddMessageEventFilter = function()
        state.calls.chatFilterRegs = state.calls.chatFilterRegs + 1
    end

    env.TooltipDataProcessor = {
        AddTooltipPostCall = function(dataType, fn)
            state.tooltipPostCalls[dataType] = state.tooltipPostCalls[dataType] or {}
            table.insert(state.tooltipPostCalls[dataType], fn)
        end,
    }

    env.GameTooltip_SetDefaultAnchor = function(tooltip, parent)
        for _, fn in ipairs(state.hooks["GameTooltip_SetDefaultAnchor"] or {}) do
            fn(tooltip, parent)
        end
    end

    env.hooksecurefunc = function(a, b, c)
        if type(a) == "string" and type(b) == "function" then
            state.hooks[a] = state.hooks[a] or {}
            table.insert(state.hooks[a], b)
            if type(env[a]) == "function" and a ~= "GameTooltip_SetDefaultAnchor" then
                local orig = env[a]
                env[a] = function(...)
                    local r1, r2, r3, r4 = orig(...)
                    b(...)
                    return r1, r2, r3, r4
                end
            end
        elseif type(a) == "table" and type(b) == "string" and type(c) == "function" then
            local orig = a[b]
            a[b] = function(...)
                local r1, r2, r3, r4
                if type(orig) == "function" then r1, r2, r3, r4 = orig(...) end
                c(...)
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
    env.C_CVar = {
        GetCVar = function() return "1" end,
        GetCVarBool = function() return false end,
        SetCVar = function() end,
        GetCVarDefault = function() return "1" end,
    }
    env.C_AddOns = {
        GetAddOnMetadata = function() return "2.11.2" end,
        IsAddOnLoaded = function(n) return n == "DynamicSuite" end,
        GetAddOnInfo = function(n) return n, n, "", (n == "DynamicSuite"), (n == "DynamicSuite") and "INSECURE" or "MISSING", false end,
        GetAddOnEnableState = function(n) return (n == "DynamicSuite") and 2 or 0 end,
        GetNumAddOns = function() return 0 end,
    }
    env.GetNumAddOns = function() return 0 end
    env.C_Map = { GetMapInfo = function() return { name = "Dornogal" } end, GetBestMapForUnit = function() return 2339 end }
    env.C_PetBattles = { IsInBattle = function() return false end }
    env.C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerNumFreeSlots = function() return 0, 0 end, GetContainerItemInfo = function() return nil end }
    env.C_Item = { GetItemInfo = function() return nil end, GetItemInfoInstant = function() return nil end, GetItemCount = function() return 0 end }
    env.C_Spell = { GetSpellCooldown = function() return { startTime = 0, duration = 0 } end, GetSpellTexture = function() return 134400 end }
    env.C_Texture = { GetAtlasInfo = function() return nil end }
    env.C_CurrencyInfo = { GetBackpackCurrencyInfo = function() return nil end, GetCurrencyListSize = function() return 0 end }
    env.C_Bank = { FetchDepositedMoney = function() return 0 end, CanUseBank = function() return false end }
    env.C_ChallengeMode = { IsChallengeModeActive = function() return false end }
    env.DEFAULT_CHAT_FRAME = { AddMessage = function() state.calls.addMessage = state.calls.addMessage + 1 end }

    local function MakeWidget(wType, name, parent)
        local w = {
            _type = wType or "Frame",
            _name = name,
            _parent = parent,
            _shown = false,
            _alpha = 1.0,
            _scale = 1.0,
            _width = 430,
            _height = 200,
            _level = 5,
            _strata = "LOW",
            _points = {},
            _scripts = {},
            _events = {},
            _attrs = {},
            _children = {},
            _regions = {},
            _text = "",
            _forbidden = false,
            _hasFocus = false,
            _showCalls = 0,
            _hideCalls = 0,
            _setShownCalls = 0,
            _setAlphaCalls = 0,
            _setPointCalls = 0,
            _clearAllPointsCalls = 0,
            _clampedCalls = {},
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
        function w:Show() self._showCalls = self._showCalls + 1; self._shown = true; if self._scripts.OnShow then self._scripts.OnShow(self) end end
        function w:Hide() self._hideCalls = self._hideCalls + 1; self._shown = false; if self._scripts.OnHide then self._scripts.OnHide(self) end end
        function w:SetShown(b) self._setShownCalls = self._setShownCalls + 1; if b then self:Show() else self:Hide() end end
        function w:IsShown() return self._shown == true end
        function w:IsVisible() return self._shown == true end
        function w:IsForbidden() return self._forbidden == true end
        function w:SetAlpha(a) self._setAlphaCalls = self._setAlphaCalls + 1; self._alpha = a or 1.0 end
        function w:GetAlpha() return self._alpha end
        function w:SetScale(s) self._scale = s or 1.0 end
        function w:GetScale() return self._scale end
        function w:GetEffectiveScale() return self._scale end
        function w:SetSize(ww, hh) self._width = ww; self._height = hh end
        function w:SetWidth(ww) self._width = ww end
        function w:SetHeight(hh) self._height = hh end
        function w:GetWidth() return self._width end
        function w:GetHeight() return self._height end
        function w:GetLeft() return 50 end
        function w:GetBottom() return 50 end
        function w:GetRight() return 50 + (self._width or 100) end
        function w:GetTop() return 50 + (self._height or 30) end
        function w:GetCenter() return 50 + (self._width or 100) * 0.5, 50 + (self._height or 30) * 0.5 end
        function w:SetFrameStrata(s) self._strata = s end
        function w:GetFrameStrata() return self._strata end
        function w:SetFrameLevel(l) self._level = l end
        function w:GetFrameLevel() return self._level end
        function w:ClearAllPoints() self._clearAllPointsCalls = self._clearAllPointsCalls + 1; self._points = {} end
        function w:SetPoint(pt, relTo, relPt, x, y)
            self._setPointCalls = self._setPointCalls + 1
            if type(relTo) == "number" then y = relPt; x = relTo; relPt = pt; relTo = env.UIParent end
            table.insert(self._points, { pt, relTo or env.UIParent, relPt or pt, tonumber(x) or 0, tonumber(y) or 0 })
        end
        function w:SetAllPoints(p) self._points = { { "ALL", p, "ALL", 0, 0 } } end
        function w:GetNumPoints() return #self._points end
        function w:GetPoint(i) local p = self._points[i or 1]; if not p then return nil end; return p[1], p[2], p[3], p[4], p[5] end
        function w:SetClampedToScreen(v) table.insert(self._clampedCalls, v and true or false) end
        function w:SetClampRectInsets() end
        function w:SetClipsChildren() end
        function w:SetToplevel() end
        function w:SetMovable() end
        function w:SetResizable() end
        function w:SetResizeBounds() end
        function w:SetUserPlaced() end
        function w:SetIgnoreParentAlpha() end
        function w:EnableMouse() end
        function w:EnableMouseWheel() end
        function w:EnableKeyboard() end
        function w:RegisterForDrag() end
        function w:RegisterForClicks() end
        function w:SetHitRectInsets() end
        function w:SetPropagateKeyboardInput() end
        function w:StartMoving() end
        function w:StopMovingOrSizing() end
        function w:Raise() end
        function w:Lower() end
        function w:IsMouseOver() return false end
        function w:SetBackdrop() end
        function w:SetBackdropColor() end
        function w:SetBackdropBorderColor() end
        function w:GetBackdropColor() return 0, 0, 0, 1 end
        function w:GetBackdropBorderColor() return 1, 1, 1, 1 end
        function w:SetAttribute(k, v) self._attrs[k] = v end
        function w:GetAttribute(k) return self._attrs[k] end
        function w:SetFocus() self._hasFocus = true end
        function w:ClearFocus() self._hasFocus = false end
        function w:HasFocus() return self._hasFocus == true end
        function w:SetAutoFocus() end
        function w:SetMultiLine() end
        function w:SetMaxLetters() end
        function w:SetTextInsets() end
        function w:SetCursorPosition() end
        function w:HighlightText() end
        function w:SetAltArrowKeyMode() end
        function w:GetAltArrowKeyMode() return true end
        function w:SetText(t) self._text = tostring(t or "") end
        function w:GetText() return self._text end
        function w:SetFont() return true end
        function w:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
        function w:SetFontObject() end
        function w:SetShadowColor() end
        function w:SetShadowOffset() end
        function w:SetTextColor() end
        function w:SetJustifyH() end
        function w:SetJustifyV() end
        function w:SetWordWrap() end
        function w:SetSpacing() end
        function w:SetFading() end
        function w:GetFading() return true end
        function w:SetTimeVisible() end
        function w:SetDrawEdge() end
        function w:SetDrawBling() end
        function w:SetDrawSwipe() end
        function w:SetHideCountdownNumbers() end
        function w:SetSwipeTexture() end
        function w:SetSwipeColor() end
        function w:SetReverse() end
        function w:SetCooldown() end
        function w:SetScrollChild() end
        function w:SetVerticalScroll() end
        function w:GetVerticalScroll() return 0 end
        function w:GetVerticalScrollRange() return 0 end
        function w:UpdateScrollChildRect() end
        function w:SetNormalFontObject() end
        function w:SetHighlightTexture() end
        function w:SetNormalTexture() end
        function w:SetPushedTexture() end
        function w:GetFontString() return nil end
        function w:GetStringWidth() return #(self._text or "") * 6 end
        function w:GetUnboundedStringWidth() return #(self._text or "") * 6 end
        function w:GetStringHeight() return 14 end
        function w:SetScript(ev, fn) self._scripts[ev] = fn end
        function w:GetScript(ev) return self._scripts[ev] end
        function w:HasScript(ev) return ev ~= "OnCooldownDone" end
        function w:HookScript(ev, fn)
            local prev = self._scripts[ev]
            self._scripts[ev] = function(...)
                if prev then prev(...) end
                fn(...)
            end
        end
        function w:RegisterEvent(ev) self._events[ev] = true end
        function w:RegisterUnitEvent(ev) self._events[ev] = true end
        function w:UnregisterEvent(ev) self._events[ev] = nil end
        function w:UnregisterAllEvents() self._events = {} end
        function w:CreateAnimationGroup()
            return {
                CreateAnimation = function()
                    return { SetDuration = function() end, SetOrder = function() end, SetFromAlpha = function() end, SetToAlpha = function() end, SetOffset = function() end, SetSmoothing = function() end }
                end,
                SetScript = function() end,
                SetLooping = function() end,
                Play = function() end,
                Pause = function() end,
                Stop = function() end,
            }
        end
        function w:CreateTexture()
            local tex = MakeWidget("Texture", nil, self)
            function tex:SetColorTexture() end
            function tex:SetTexture(t) self._tex = t end
            function tex:GetTexture() return self._tex end
            function tex:SetVertexColor() end
            function tex:SetTexCoord() end
            function tex:SetBlendMode() end
            function tex:SetDesaturated() end
            function tex:SetAtlas() end
            function tex:GetAtlas() return nil end
            function tex:SetRotation() end
            function tex:SetSnapToPixelGrid() end
            function tex:SetTexelSnappingBias() end
            table.insert(self._regions, tex)
            return tex
        end
        function w:CreateFontString()
            local fs = MakeWidget("FontString", nil, self)
            table.insert(self._regions, fs)
            return fs
        end
        if name then env[name] = w end
        table.insert(state.allFrames, w)
        return w
    end

    env.UIParent = MakeWidget("Frame", "UIParent", nil)
    env.UIParent:SetSize(1920, 1080)
    env.UIParent:Show()

    local gt = MakeWidget("GameTooltip", "GameTooltip", env.UIParent)
    gt._lines = {}
    gt._owner = nil
    function gt:SetOwner(o) self._owner = o end
    function gt:GetOwner() return self._owner end
    function gt:IsOwned(o) return self._owner == o end
    function gt:ClearLines() self._lines = {} end
    function gt:SetText(t) self._lines = { tostring(t or "") } end
    function gt:AddLine(t) table.insert(self._lines, tostring(t or "")) end
    function gt:AddDoubleLine(l, r) table.insert(self._lines, tostring(l or "") .. " | " .. tostring(r or "")) end
    function gt:NumLines() return #self._lines end
    function gt:SetHyperlink() end
    function gt:SetBagItem() end
    env.GameTooltip = gt

    local irt = MakeWidget("GameTooltip", "ItemRefTooltip", env.UIParent)
    env.ItemRefTooltip = irt

    env.CreateFrame = function(ftype, name, parent)
        local fr = MakeWidget(ftype, name, parent)
        table.insert(state.eventFrames, fr)
        return fr
    end

    function state.FireEvent(ev, ...)
        for _, ef in ipairs(state.eventFrames) do
            if ef._events[ev] and type(ef._scripts.OnEvent) == "function" then
                ef._scripts.OnEvent(ef, ev, ...)
            end
        end
    end

    return env, state, MakeWidget
end

local function LoadChunk(path, env, addonName, sharedTbl)
    local chunk, err = loadfile(path)
    assertTrue(chunk ~= nil, "Failed to load " .. path .. ": " .. tostring(err))
    setfenv(chunk, env)
    return chunk(addonName, sharedTbl)
end

-- ============================================================================
-- T1. DynamicSuite_Core: Fail-closed secret probe & forbidden GameTooltip
-- ============================================================================
RunTest("T1: DynamicSuite_Core fail-closed secret probe and forbidden GameTooltip guards", function()
    local env, state = CreateBaseEnv()
    local shared = {}
    LoadChunk(CORE_PATH, env, "DynamicSuite", shared)
    state.FireEvent("ADDON_LOADED", "DynamicSuite")
    state.FireEvent("PLAYER_LOGIN")

    -- 1. DesktopWindows SafeIsSecretVal fails closed when issecretvalue throws
    local W = env.DynamicSuite and env.DynamicSuite.DesktopWindows and env.DynamicSuite.DesktopWindows._state
    if W and type(W.SafeIsSecretVal) == "function" then
        state.throwSecretApi = true
        assertEqual(W.SafeIsSecretVal("probe"), true, "SafeIsSecretVal must fail closed when issecretvalue throws")
        state.throwSecretApi = false
        assertEqual(W.SafeIsSecretVal("plain"), false, "SafeIsSecretVal returns false for normal strings")
    end

    -- 2. Forbidden GameTooltip never errors on OpenHudEditForTarget / Alert Toast hover / Combat Pill hover
    env.GameTooltip._forbidden = true
    env.GameTooltip.Hide = function() error("Forbidden GameTooltip:Hide called!") end
    env.GameTooltip.SetOwner = function() error("Forbidden GameTooltip:SetOwner called!") end
    env.GameTooltip.IsOwned = function() error("Forbidden GameTooltip:IsOwned called!") end

    local okOpen = pcall(env.DynamicSuite.OpenHudEditForTarget, "TOAST", nil, "DynamicSuite")
    assertTrue(okOpen, "OpenHudEditForTarget must not touch forbidden GameTooltip")

    if type(shared.EnsureCombatPausePill) == "function" then
        local pill = shared.EnsureCombatPausePill()
        assertTrue(pill ~= nil, "Combat pause pill created")
        local okEnter = pcall(pill:GetScript("OnEnter"), pill)
        local okLeave = pcall(pill:GetScript("OnLeave"), pill)
        assertTrue(okEnter and okLeave, "Combat pause pill OnEnter/OnLeave must skip forbidden GameTooltip")
    end
end)

-- ============================================================================
-- T2. DynamicCursor: Zero stationary Show/Hide churn, secret spellcast & tooltip
-- ============================================================================
RunTest("T2: DynamicCursor stationary OnUpdate churn, secret UNIT_SPELLCAST_*, and Smart Tooltip safety", function()
    local env, state = CreateBaseEnv()
    local shared = {}
    LoadChunk(CORE_PATH, env, "DynamicSuite", shared)
    LoadChunk(CURSOR_PATH, env, "DynamicSuite", shared)
    state.FireEvent("ADDON_LOADED", "DynamicSuite")
    state.FireEvent("PLAYER_LOGIN")

    env.DynamicCursorDB.ringEnabled = true
    env.DynamicCursorDB.tooltipEnabled = true
    env.DynamicCursor.SyncAllEngines()

    -- Find the active OnUpdate frame
    local updateFrame = nil
    for _, fr in ipairs(state.eventFrames) do
        if type(fr._scripts.OnUpdate) == "function" then
            updateFrame = fr
            break
        end
    end
    assertTrue(updateFrame ~= nil, "DynamicCursor OnUpdate frame active when ringEnabled=true")

    -- First tick establishes position & visible state
    updateFrame._scripts.OnUpdate(updateFrame, 0.016)

    local ringRoot = env.DynamicCursorRingFrame
    assertTrue(ringRoot ~= nil, "DynamicCursorRingFrame created")
    -- Reset Show/Hide/SetShown/SetPoint counters on ringRoot and its texture children
    local function ResetFrameCounters(f)
        f._showCalls = 0; f._hideCalls = 0; f._setShownCalls = 0; f._setPointCalls = 0
        for _, r in ipairs(f._regions or {}) do
            r._showCalls = 0; r._hideCalls = 0; r._setShownCalls = 0; r._setPointCalls = 0
        end
    end
    ResetFrameCounters(ringRoot)

    -- 60 stationary frames: 0 redundant Show/Hide/SetShown/SetPoint calls!
    for i = 1, 60 do
        state.now = state.now + 0.016
        updateFrame._scripts.OnUpdate(updateFrame, 0.016)
    end
    assertEqual(ringRoot._showCalls + ringRoot._hideCalls + ringRoot._setPointCalls, 0,
        "Stationary cursor makes 0 redundant ringRoot Show/Hide/SetPoint calls across 60 frames")
    local regionChurn = 0
    for _, r in ipairs(ringRoot._regions or {}) do
        regionChurn = regionChurn + r._showCalls + r._hideCalls + r._setShownCalls
    end
    assertEqual(regionChurn, 0, "Stationary cursor makes 0 redundant ring texture Show/Hide/SetShown calls across 60 frames")

    -- Secret UNIT_SPELLCAST_* unit token must not error
    local secretUnit = MakeSecret("unit-token")
    local okCast = pcall(state.FireEvent, "UNIT_SPELLCAST_START", secretUnit, nil, 12345)
    local okSucc = pcall(state.FireEvent, "UNIT_SPELLCAST_SUCCEEDED", secretUnit, nil, 12345)
    local okStop = pcall(state.FireEvent, "UNIT_SPELLCAST_STOP", secretUnit, nil, 12345)
    assertTrue(okCast and okSucc and okStop, "UNIT_SPELLCAST_* with secret arg1 must never error")

    -- GameTooltip_SetDefaultAnchor with secret screen dimensions must not error and never call Show()
    env.GetScreenWidth = function() return MakeSecret("sw") end
    env.GetScreenHeight = function() return MakeSecret("sh") end
    env.GameTooltip._showCalls = 0
    local okTip = pcall(env.GameTooltip_SetDefaultAnchor, env.GameTooltip, env.UIParent)
    assertTrue(okTip, "GameTooltip_SetDefaultAnchor handles secret screen width/height safely")
    assertEqual(env.GameTooltip._showCalls, 0, "GameTooltip_SetDefaultAnchor never calls tooltip:Show()")
end)

-- ============================================================================
-- T3. DynamicBags: TooltipDataProcessor & C_TooltipInfo 12.1.7 Secret Guards
-- ============================================================================
RunTest("T3: DynamicBags TooltipDataProcessor disabled/forbidden-owner/secret guards and C_TooltipInfo safety", function()
    local env, state, MakeWidget = CreateBaseEnv()
    local shared = {}
    LoadChunk(CORE_PATH, env, "DynamicSuite", shared)
    LoadChunk(BAGS_PATH, env, "DynamicSuite", shared)
    state.FireEvent("ADDON_LOADED", "DynamicSuite")
    state.FireEvent("PLAYER_LOGIN")

    local postCalls = state.tooltipPostCalls[env.Enum.TooltipDataType.Item]
    assertTrue(postCalls and #postCalls == 1, "DynamicBags registered 1 Item TooltipDataProcessor post-call")
    local cb = postCalls[1]

    -- 1. Forbidden owner must never be indexed for dbBag / GetName
    local forbiddenOwner = setmetatable({
        IsForbidden = function() return true end,
    }, {
        __index = function(_, k)
            error("Forbidden owner indexed for key: " .. tostring(k))
        end,
    })
    env.GameTooltip:SetOwner(forbiddenOwner)
    env.GameTooltip._showCalls = 0
    local okForbOwn = pcall(cb, env.GameTooltip, { id = 19019 })
    assertTrue(okForbOwn, "TooltipDataProcessor post-call must not index forbidden owner")
    assertEqual(env.GameTooltip._showCalls, 0, "TooltipDataProcessor post-call must never call tooltip:Show()")

    -- 2. Secret tooltip / secret data / secret itemID never error
    assertTrue(pcall(cb, MakeSecret("tt"), { id = 19019 }), "Secret tooltip safely skipped")
    assertTrue(pcall(cb, env.GameTooltip, MakeSecret("data")), "Secret tooltip data safely skipped")
    assertTrue(pcall(cb, env.GameTooltip, { id = MakeSecret("id") }), "Secret itemID safely skipped")

    -- 3. Soft-disabled DynamicBags skips TooltipDataProcessor post-call completely
    env.DynamicSuiteDB = env.DynamicSuiteDB or { global = { disabledModules = {} } }
    env.DynamicSuiteDB.global = env.DynamicSuiteDB.global or { disabledModules = {} }
    env.DynamicSuiteDB.global.disabledModules = env.DynamicSuiteDB.global.disabledModules or {}
    env.DynamicSuiteDB.global.disabledModules.DynamicBags = true
    local bagOwner = MakeWidget("Button", "BagSlot1", env.UIParent)
    bagOwner.dbBag = 0; bagOwner.dbSlot = 1; bagOwner.dbObj = { empty = false, itemID = 19019 }
    env.GameTooltip:SetOwner(bagOwner)
    env.GameTooltip:ClearLines()
    cb(env.GameTooltip, { id = 19019 })
    assertEqual(#env.GameTooltip._lines, 0, "Disabled DynamicBags adds 0 tooltip lines")
    env.DynamicSuiteDB.global.disabledModules.DynamicBags = nil

    -- 4. C_TooltipInfo & C_TradeSkillUI secret return values never crash DetectCraftQuality / ScanGearTooltip
    env.C_TradeSkillUI = {
        GetItemCraftedQualityByItemInfo = function() return MakeSecret("qual") end,
        GetItemReagentQualityByItemInfo = function() return MakeSecret("rqual") end,
    }
    env.C_TooltipInfo = {
        GetBagItem = function() return { lines = { MakeSecret("line"), { leftText = MakeSecret("txt"), leftColor = { r = MakeSecret("r"), g = 0, b = 0 } } } } end,
        GetHyperlink = function() return MakeSecret("tdata") end,
        GetItemByID = function() return { lines = MakeSecret("lines") } end,
    }
    local U = env.DynamicBags and env.DynamicBags.U
    if U and type(U.DetectCraftQuality) == "function" then
        local okDQ = pcall(U.DetectCraftQuality, "|Hitem:19019|h[Test]|h", 19019, 0, 1, 7, 10)
        assertTrue(okDQ, "DetectCraftQuality handles secret quality numbers and secret C_TooltipInfo data")
    end
    if U and type(U.ScanGearTooltip) == "function" then
        local okSG = pcall(U.ScanGearTooltip, { bag = 0, slot = 1, itemID = 19019, link = "|Hitem:19019|h[Test]|h", classID = 2, quality = 4 })
        assertTrue(okSG, "ScanGearTooltip handles secret C_TooltipInfo lines and colors")
    end
end)

-- ============================================================================
-- T4. DynamicTalent: Empty-bind PLAYER_TARGET_CHANGED & Hero Tooltip Guards
-- ============================================================================
RunTest("T4: DynamicTalent O(1) empty-bind PLAYER_TARGET_CHANGED exit & Hero medallion tooltip/click guards", function()
    local env, state, MakeWidget = CreateBaseEnv()
    local shared = {}
    LoadChunk(CORE_PATH, env, "DynamicSuite", shared)
    LoadChunk(TALENT_PATH, env, "DynamicSuite", shared)
    state.FireEvent("ADDON_LOADED", "DynamicSuite")
    state.FireEvent("PLAYER_LOGIN")

    -- Ensure talentBossMap is empty
    env.DynamicTalent.db.talentBossMap = {}
    state.calls.unitExists = 0
    state.calls.unitIsPlayer = 0
    state.calls.getInstanceInfo = 0
    for _ = 1, 50 do
        state.FireEvent("PLAYER_TARGET_CHANGED")
    end
    assertEqual(state.calls.unitExists, 0, "Empty talentBossMap: PLAYER_TARGET_CHANGED makes 0 UnitExists calls")
    assertEqual(state.calls.unitIsPlayer, 0, "Empty talentBossMap: PLAYER_TARGET_CHANGED makes 0 UnitIsPlayer calls")
    assertEqual(state.calls.getInstanceInfo, 0, "Empty talentBossMap: PLAYER_TARGET_CHANGED makes 0 GetInstanceInfo calls")

    -- Hero Medallion hooks: secret OnMouseUp & forbidden/unrelated GameTooltip
    local psf = MakeWidget("Frame", "PlayerSpellsFrame", env.UIParent)
    local tf = MakeWidget("Frame", nil, psf)
    local hc = MakeWidget("Frame", nil, tf)
    local heroBtn = MakeWidget("Button", nil, hc)
    hc.HeroSpecButton = heroBtn
    tf.HeroTalentsContainer = hc
    psf.TalentsFrame = tf
    env.DynamicTalent:EnsureHeroMedallionHooks()

    local okMouse = pcall(heroBtn:GetScript("OnMouseUp"), heroBtn, MakeSecret("btn"), MakeSecret("up"))
    assertTrue(okMouse, "Hero medallion OnMouseUp ignores secret button/upInside cleanly")

    -- Unrelated tooltip owner: AppendHeroSwapTooltipHint must not add lines
    local otherBtn = MakeWidget("Button", "OtherFrame", env.UIParent)
    env.GameTooltip:Show()
    env.GameTooltip:SetOwner(otherBtn)
    env.GameTooltip:ClearLines()
    env.GameTooltip:AddLine("Unrelated Tooltip")
    env.DynamicTalent.GetHeroSwapInfo = function() return { targetName = "Sunfury" } end
    heroBtn:GetScript("OnEnter")(heroBtn)
    assertEqual(#env.GameTooltip._lines, 1, "Hero medallion OnEnter does not append hint to unrelated tooltip owner")

    -- Forbidden GameTooltip: must not error
    env.GameTooltip._forbidden = true
    local okForb = pcall(heroBtn:GetScript("OnEnter"), heroBtn)
    assertTrue(okForb, "Hero medallion OnEnter skips forbidden GameTooltip cleanly")
end)

-- ============================================================================
-- T5. DynamicChat: 12.1.7 Hardening, EditBox Stability, Links & Invariant #1
-- ============================================================================
RunTest("T5: DynamicChat secret lists, EditBox chrome/anchor/combat-flush, BN_WHISPER middle-click, links & Invariant #1", function()
    local env, state, MakeWidget = CreateBaseEnv()
    local shared = {}

    -- Setup ChatFrame1 + EditBox + Tab + DockManager + Blizzard functions
    local gdm = MakeWidget("Frame", "GeneralDockManager", env.UIParent)
    gdm.DOCKED_CHAT_FRAMES = {}
    env.GeneralDockManager = gdm

    local cf1 = MakeWidget("ScrollingMessageFrame", "ChatFrame1", env.UIParent)
    cf1:Show()
    cf1.isDocked = true
    cf1.isLocked = true
    cf1.FontStringContainer = MakeWidget("Frame", nil, cf1)
    cf1.GetNumMessages = function() return 0 end
    cf1.GetMessageInfo = function() return nil end
    cf1.GetID = function() return 1 end
    table.insert(gdm.DOCKED_CHAT_FRAMES, cf1)
    env.SELECTED_DOCK_FRAME = cf1
    env.SELECTED_CHAT_FRAME = cf1

    local tab1 = MakeWidget("Button", "ChatFrame1Tab", gdm)
    tab1:Show()
    tab1.Text = tab1:CreateFontString()
    tab1.Text:SetText("General")

    local eb1 = MakeWidget("EditBox", "ChatFrame1EditBox", env.UIParent)
    eb1:Show()
    eb1.Left = eb1:CreateTexture()
    eb1.Mid = eb1:CreateTexture()
    eb1.Right = eb1:CreateTexture()
    eb1.NineSlice = MakeWidget("Frame", nil, eb1)
    eb1.header = eb1:CreateFontString()

    local eb2 = MakeWidget("EditBox", "ChatFrame3EditBox", env.UIParent)
    eb2:Show()

    env.FCF_Close = function() state.calls.fcfClose = state.calls.fcfClose + 1 end
    env.FCF_SetLocked = function(f, v) f.isLocked = v end
    env.FCF_SelectDockFrame = function(f) env.SELECTED_DOCK_FRAME = f end
    env.SetItemRef = function() end
    env.ChatEdit_UpdateHeader = function() end

    -- Saved custom chat position & dimensions
    env.DynamicChatDB = {
        enableSleekChatSkin = true,
        editBoxPosition = "BOTTOM",
        editBoxBackgroundMode = "ALWAYS",
        clickableURLs = true,
        chatFramePos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 24, y = 18, width = 520, height = 260 },
    }

    LoadChunk(CORE_PATH, env, "DynamicSuite", shared)
    LoadChunk(CHAT_PATH, env, "DynamicSuite", shared)
    state.FireEvent("ADDON_LOADED", "DynamicSuite")
    state.FireEvent("PLAYER_LOGIN")

    -- (a) Invariant #1: 0 SetClampedToScreen(true) calls on ChatFrame1; isLocked preserved
    for _, v in ipairs(cf1._clampedCalls) do
        assertEqual(v, false, "ChatFrame1 must NEVER receive SetClampedToScreen(true)")
    end
    assertEqual(cf1.isLocked, true, "cf1.isLocked must remain untouched (true)")
    assertEqual(cf1:GetWidth(), 520, "Saved custom chat width preserved")
    assertEqual(cf1:GetHeight(), 260, "Saved custom chat height preserved")

    -- (b) Idempotent EditBox chrome re-strip: simulate Blizzard Edit Mode resetting alpha to 1.0
    assertEqual(eb1.Left:GetAlpha(), 0, "Initial EditBox Left texture stripped to 0")
    assertEqual(eb1.NineSlice:GetAlpha(), 0, "Initial EditBox NineSlice stripped to 0")
    eb1.Left:SetAlpha(1.0)
    eb1.NineSlice:SetAlpha(1.0)
    env.DynamicChat:ApplySleekChatSkin()
    assertEqual(eb1.Left:GetAlpha(), 0, "Re-shown EditBox Left texture must be re-stripped (no duplicate chrome)")
    assertEqual(eb1.NineSlice:GetAlpha(), 0, "Re-shown EditBox NineSlice must be re-stripped (no duplicate chrome)")

    -- (c) 2-point EditBox offset drift detected & fixed on idle pass
    eb1:ClearAllPoints()
    eb1:SetPoint("BOTTOMLEFT", cf1, "BOTTOMLEFT", -8, -4)
    eb1:SetPoint("TOPRIGHT", cf1, "BOTTOMRIGHT", 8, 40)
    env.DynamicChat:ApplySleekChatSkin()
    local p1, r1, rp1, x1, y1 = eb1:GetPoint(1)
    assertEqual(p1, "BOTTOMLEFT", "Drifted EditBox re-anchored point 1")
    assertEqual(r1, cf1, "Drifted EditBox anchored to ChatFrame1")
    assertEqual(x1, 0, "Drifted EditBox X offset corrected to 0")
    assertEqual(y1, 0, "Drifted EditBox Y offset corrected to 0")

    -- (d) Combat EditBox deferral flushes cleanly on PLAYER_REGEN_ENABLED
    state.inCombat = true
    eb1.Left:SetAlpha(1.0)
    eb1:ClearAllPoints()
    eb1:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 10, -10)
    env.DynamicChat:ApplySleekChatSkin()
    assertEqual(eb1.Left:GetAlpha(), 1.0, "In combat: EditBox chrome not mutated")
    state.inCombat = false
    state.FireEvent("PLAYER_REGEN_ENABLED")
    assertEqual(eb1.Left:GetAlpha(), 0, "PLAYER_REGEN_ENABLED flushes deferred EditBox chrome strip")
    local fp1, fr1 = eb1:GetPoint(1)
    assertEqual(fp1, "BOTTOMLEFT", "PLAYER_REGEN_ENABLED flushes deferred EditBox anchor")
    assertEqual(fr1, cf1, "PLAYER_REGEN_ENABLED restores ChatFrame1 EditBox anchor")

    -- (e) OnEditBoxFocusGained on secondary EditBox -> OnEditBoxFocusLost re-anchors chatEditBoxSkin back to ChatFrame1
    env.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxFocusGained", eb2)
    env.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxFocusLost", eb2)
    -- Locate chatEditBoxSkin (frame with promptHint)
    local skinBar = nil
    for _, fr in ipairs(state.allFrames) do
        if fr.promptHint ~= nil and fr.leftBar ~= nil then
            skinBar = fr
            break
        end
    end
    assertTrue(skinBar ~= nil, "Found chatEditBoxSkin bar")
    local _, skinRel = skinBar:GetPoint(1)
    assertEqual(skinRel, cf1, "OnEditBoxFocusLost must re-anchor chatEditBoxSkin back to ChatFrame1 (no stranded bar)")

    -- (f) Secret GetNumMessages / secret messageTypeList / secret channelList in Copy Chat modal
    local secretCF = MakeWidget("ScrollingMessageFrame", "ChatFrame9", env.UIParent)
    secretCF.GetNumMessages = function() return MakeSecret("numMsgs") end
    secretCF.messageTypeList = MakeSecret("msgTypes")
    secretCF.channelList = MakeSecret("chanList")
    secretCF.GetID = function() return 9 end
    env.DynamicChat._sessionPlainLog = { { line = "Hello", msg = "Hello", author = "Pal", groupType = "SAY", msgType = "SAY" } }
    local okHist = pcall(env.DynamicChat.ShowFullChatHistoryModal, env.DynamicChat, secretCF)
    assertTrue(okHist, "ShowFullChatHistoryModal handles secret GetNumMessages & messageTypeList cleanly")

    -- (g) Middle-Click on temporary BN_WHISPER tab must NEVER call FCF_Close
    local cfBN = MakeWidget("ScrollingMessageFrame", "ChatFrame11", env.UIParent)
    cfBN:Show()
    cfBN.isTemporary = true
    cfBN.chatType = "BN_WHISPER"
    cfBN.chatTarget = MakeSecret("bnet-target")
    cfBN.isDocked = true
    table.insert(gdm.DOCKED_CHAT_FRAMES, cfBN)
    local tabBN = MakeWidget("Button", "ChatFrame11Tab", gdm)
    tabBN:Show()
    tabBN.Text = tabBN:CreateFontString()
    tabBN.Text:SetText(MakeSecret("bnet-label"))
    env.DynamicChat:ApplySleekChatSkin()
    state.calls.fcfClose = 0
    if type(tabBN:GetScript("OnClick")) == "function" then
        tabBN:GetScript("OnClick")(tabBN, "MiddleButton")
    end
    assertEqual(state.calls.fcfClose, 0, "Middle-Click on temporary BN_WHISPER tab must never call FCF_Close")

    -- (h) Blizzard Guild/Community Finder & Invite links are never filtered, altered, or intercepted
    assertEqual(state.calls.chatFilterRegs, 0, "DynamicChat registers 0 ChatFrame_AddMessageEventFilter hooks")
    local popupShown = false
    local origShowPopup = env.DynamicChat.ShowURLCopyPopup
    env.DynamicChat.ShowURLCopyPopup = function(...) popupShown = true; return origShowPopup(...) end
    env.SetItemRef("clubFinder:ClubFinder-1-987654", "|cffffd200|HclubFinder:ClubFinder-1-987654|h[Guild: Frostmourne Raiders]|h|r", "LeftButton")
    env.SetItemRef("clubTicket:AbCdEf123456", "|cffffd200|HclubTicket:AbCdEf123456|h[Join Community]|h|r", "LeftButton")
    assertEqual(popupShown, false, "SetItemRef hook never intercepts clubFinder or clubTicket links")

    -- Forbidden ItemRefTooltip on valid DynamicChat link must not error
    env.ItemRefTooltip._forbidden = true
    env.ItemRefTooltip.IsShown = function() error("Forbidden ItemRefTooltip:IsShown called!") end
    local okLink = pcall(env.SetItemRef, "addon:DynamicChat:https%3A//wago.io/test", "[https://wago.io/test]", "LeftButton")
    assertTrue(okLink, "HandleDynamicChatLinkClick skips forbidden ItemRefTooltip cleanly")
end)

-- ============================================================================
-- T6: DynamicChat Docked Sibling EditBoxes, FCF_OpenNewWindow & Strata Layering
-- ============================================================================
RunTest("T6: DynamicChat BACKGROUND EditBox skin strata, docked sibling anchoring & FCF_OpenNewWindow", function()
    local env, state, MakeWidget = CreateBaseEnv()
    local shared = {}

    local function FlushTimers()
        local guard = 0
        while #state.timers > 0 and guard < 20 do
            guard = guard + 1
            local batch = state.timers
            state.timers = {}
            for _, t in ipairs(batch) do
                if not t.cancelled and type(t.fn) == "function" then
                    t.fn()
                end
            end
        end
    end

    local gdm = MakeWidget("Frame", "GeneralDockManager", env.UIParent)
    gdm.DOCKED_CHAT_FRAMES = {}
    env.GeneralDockManager = gdm

    local cf1 = MakeWidget("ScrollingMessageFrame", "ChatFrame1", env.UIParent)
    cf1:Show()
    cf1.isDocked = true
    cf1.isLocked = true
    cf1.FontStringContainer = MakeWidget("Frame", nil, cf1)
    cf1.GetNumMessages = function() return 0 end
    cf1.GetMessageInfo = function() return nil end
    cf1.GetID = function() return 1 end
    table.insert(gdm.DOCKED_CHAT_FRAMES, cf1)
    env.SELECTED_DOCK_FRAME = cf1
    env.SELECTED_CHAT_FRAME = cf1

    local tab1 = MakeWidget("Button", "ChatFrame1Tab", gdm)
    tab1:Show()
    tab1.Text = tab1:CreateFontString()
    tab1.Text:SetText("General")

    local eb1 = MakeWidget("EditBox", "ChatFrame1EditBox", env.UIParent)
    eb1:Show()
    eb1:SetFrameStrata("LOW")
    eb1:SetFrameLevel(3)
    eb1.chatFrame = cf1
    eb1.Left = eb1:CreateTexture()
    eb1.Mid = eb1:CreateTexture()
    eb1.Right = eb1:CreateTexture()
    eb1.NineSlice = MakeWidget("Frame", nil, eb1)
    eb1.header = eb1:CreateFontString()

    -- Combat Log (ChatFrame2) must never be anchored into ChatFrame1's embedded slot
    local cf2 = MakeWidget("ScrollingMessageFrame", "ChatFrame2", env.UIParent)
    cf2:Show()
    cf2.isDocked = true
    cf2.GetID = function() return 2 end
    table.insert(gdm.DOCKED_CHAT_FRAMES, cf2)
    local tab2 = MakeWidget("Button", "ChatFrame2Tab", gdm)
    tab2:Show()
    tab2.Text = tab2:CreateFontString()
    tab2.Text:SetText("Combat Log")
    local eb2 = MakeWidget("EditBox", "ChatFrame2EditBox", env.UIParent)
    eb2:Show()
    eb2.chatFrame = cf2
    eb2:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 111, -222)

    -- Temporary BN_WHISPER frame + EditBox must stay completely untouched
    local cfBN = MakeWidget("ScrollingMessageFrame", "ChatFrame11", env.UIParent)
    cfBN:Show()
    cfBN.isTemporary = true
    cfBN.chatType = "BN_WHISPER"
    cfBN.chatTarget = MakeSecret("bnet-friend")
    cfBN.isDocked = true
    cfBN.GetID = function() return 11 end
    table.insert(gdm.DOCKED_CHAT_FRAMES, cfBN)
    local ebBN = MakeWidget("EditBox", "ChatFrame11EditBox", env.UIParent)
    ebBN:Show()
    ebBN.chatFrame = cfBN
    ebBN.Left = ebBN:CreateTexture()
    ebBN.NineSlice = MakeWidget("Frame", nil, ebBN)
    ebBN:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 333, -444)

    local nextNewIndex = 3
    env.FCF_OpenNewWindow = function(winName)
        local idx = nextNewIndex
        nextNewIndex = nextNewIndex + 1
        local cf = MakeWidget("ScrollingMessageFrame", "ChatFrame" .. idx, env.UIParent)
        cf:Show()
        cf.isDocked = true
        cf.isTemporary = false
        cf.FontStringContainer = MakeWidget("Frame", nil, cf)
        cf.GetNumMessages = function() return 0 end
        cf.GetMessageInfo = function() return nil end
        cf.GetID = function() return idx end
        table.insert(gdm.DOCKED_CHAT_FRAMES, cf)

        local tab = MakeWidget("Button", "ChatFrame" .. idx .. "Tab", gdm)
        tab:Show()
        tab.Text = tab:CreateFontString()
        tab.Text:SetText(winName or ("Window " .. idx))

        local eb = MakeWidget("EditBox", "ChatFrame" .. idx .. "EditBox", env.UIParent)
        eb:Show()
        eb:SetFrameStrata("LOW")
        eb:SetFrameLevel(3)
        eb.chatFrame = cf
        eb.Left = eb:CreateTexture()
        eb.Mid = eb:CreateTexture()
        eb.Right = eb:CreateTexture()
        eb.NineSlice = MakeWidget("Frame", nil, eb)
        eb.header = eb:CreateFontString()
        eb:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 75, -75)
        return cf
    end
    env.FCF_Close = function() state.calls.fcfClose = state.calls.fcfClose + 1 end
    env.FCF_SetLocked = function(f, v) f.isLocked = v end
    env.FCF_SelectDockFrame = function(f) env.SELECTED_DOCK_FRAME = f end
    env.SetItemRef = function() end
    env.ChatEdit_UpdateHeader = function() end

    env.DynamicChatDB = {
        enableSleekChatSkin = true,
        editBoxPosition = "BOTTOM",
        editBoxBackgroundMode = "ALWAYS",
        chatFramePos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 24, y = 18, width = 520, height = 260 },
    }

    LoadChunk(CORE_PATH, env, "DynamicSuite", shared)
    LoadChunk(CHAT_PATH, env, "DynamicSuite", shared)
    state.FireEvent("ADDON_LOADED", "DynamicSuite")
    state.FireEvent("PLAYER_LOGIN")
    FlushTimers()

    local skinBar = nil
    for _, fr in ipairs(state.allFrames) do
        if fr.promptHint ~= nil and fr.leftBar ~= nil then
            skinBar = fr
            break
        end
    end
    assertTrue(skinBar ~= nil, "Located external chatEditBoxSkin frame")

    -- (a) Focused chatEditBoxSkin MUST remain on BACKGROUND strata (Level 4), strictly below LOW-strata EditBoxes
    assertEqual(skinBar:GetFrameStrata(), "BACKGROUND", "Idle chatEditBoxSkin uses BACKGROUND strata")
    assertEqual(skinBar:GetFrameLevel(), 3, "Idle chatEditBoxSkin uses BACKGROUND level 3")
    env.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxFocusGained", eb1)
    assertEqual(skinBar:GetFrameStrata(), "BACKGROUND", "Focused chatEditBoxSkin must stay on BACKGROUND strata (never occlude LOW EditBox)")
    assertEqual(skinBar:GetFrameLevel(), 4, "Focused chatEditBoxSkin uses BACKGROUND level 4 (above panel level 1, below LOW)")
    env.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxFocusLost", eb1)
    assertEqual(skinBar:GetFrameStrata(), "BACKGROUND", "Unfocused chatEditBoxSkin stays on BACKGROUND strata")
    assertEqual(skinBar:GetFrameLevel(), 3, "Unfocused chatEditBoxSkin returns to BACKGROUND level 3")

    -- (b) FCF_OpenNewWindow('Party') immediately skins & anchors ChatFrame3EditBox into ChatFrame1's embedded slot
    local cf3 = env.FCF_OpenNewWindow("Party")
    FlushTimers()
    local eb3 = env.ChatFrame3EditBox
    assertTrue(cf3 ~= nil and eb3 ~= nil, "FCF_OpenNewWindow created ChatFrame3 and ChatFrame3EditBox")
    assertEqual(eb3.Left:GetAlpha(), 0, "Newly created ChatFrame3EditBox default Left chrome stripped without /reload")
    assertEqual(eb3.NineSlice:GetAlpha(), 0, "Newly created ChatFrame3EditBox NineSlice stripped without /reload")
    local p3a, rel3a, rp3a, x3a, y3a = eb3:GetPoint(1)
    local p3b, rel3b, rp3b, x3b = eb3:GetPoint(2)
    assertEqual(p3a, "BOTTOMLEFT", "ChatFrame3EditBox point 1 anchored to BOTTOMLEFT")
    assertEqual(rel3a, cf1, "ChatFrame3EditBox point 1 anchored to ChatFrame1 embedded slot")
    assertEqual(rp3a, "BOTTOMLEFT", "ChatFrame3EditBox point 1 relativePoint is BOTTOMLEFT")
    assertEqual(x3a, 0, "ChatFrame3EditBox X offset is 0")
    assertEqual(y3a, 0, "ChatFrame3EditBox Y offset is 0")
    assertEqual(p3b, "TOPRIGHT", "ChatFrame3EditBox point 2 anchored to TOPRIGHT")
    assertEqual(rel3b, cf1, "ChatFrame3EditBox point 2 anchored to ChatFrame1 embedded slot")
    assertEqual(rp3b, "BOTTOMRIGHT", "ChatFrame3EditBox point 2 relativePoint is BOTTOMRIGHT")
    assertEqual(x3b, 0, "ChatFrame3EditBox point 2 X offset is 0")
    for _, v in ipairs(cf1._clampedCalls) do
        assertEqual(v, false, "ChatFrame1 never receives SetClampedToScreen(true)")
    end
    for _, v in ipairs(cf3._clampedCalls) do
        assertEqual(v, false, "ChatFrame3 never receives SetClampedToScreen(true)")
    end
    for _, v in ipairs(eb3._clampedCalls) do
        assertEqual(v, false, "ChatFrame3EditBox never receives SetClampedToScreen(true)")
    end

    -- Focusing ChatFrame3EditBox keeps chatEditBoxSkin on BACKGROUND/4 anchored to ChatFrame1 without mutating eb3
    local preClear = eb3._clearAllPointsCalls
    local preSetPt = eb3._setPointCalls
    env.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxFocusGained", eb3)
    assertEqual(eb3._clearAllPointsCalls, preClear, "OnEditBoxFocusGained must never ClearAllPoints on ChatFrame3EditBox")
    assertEqual(eb3._setPointCalls, preSetPt, "OnEditBoxFocusGained must never SetPoint on ChatFrame3EditBox")
    assertEqual(skinBar:GetFrameStrata(), "BACKGROUND", "chatEditBoxSkin stays on BACKGROUND strata when ChatFrame3EditBox has focus")
    assertEqual(skinBar:GetFrameLevel(), 4, "chatEditBoxSkin stays at level 4 (below LOW ChatFrame3EditBox)")
    local skP1, skRel1 = skinBar:GetPoint(1)
    assertEqual(skP1, "BOTTOMLEFT", "chatEditBoxSkin anchors to BOTTOMLEFT slot when docked ChatFrame3EditBox gains focus")
    assertEqual(skRel1, cf1, "chatEditBoxSkin anchors to ChatFrame1 when docked ChatFrame3EditBox gains focus")
    env.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxFocusLost", eb3)

    -- Idle drift guard: Blizzard SetPoint drift on ChatFrame3EditBox snaps back cleanly
    eb3:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 12, -12)
    local drP1, drRel1 = eb3:GetPoint(1)
    assertEqual(drP1, "BOTTOMLEFT", "SetPoint drift guard restores ChatFrame3EditBox to BOTTOMLEFT")
    assertEqual(drRel1, cf1, "SetPoint drift guard restores ChatFrame3EditBox to ChatFrame1")

    -- (c) ChatFrame2EditBox and temporary BN_WHISPER EditBox remain untouched;
    --     reopened non-BNet character WHISPER tab (ChatFrame12) IS anchored into ChatFrame1's embedded slot
    local cfW = MakeWidget("ScrollingMessageFrame", "ChatFrame12", env.UIParent)
    cfW:Show()
    cfW.isTemporary = true
    cfW.chatType = "WHISPER"
    cfW.chatTarget = "Hhorizon"
    cfW.isDocked = 1
    cfW.GetID = function() return 12 end
    table.insert(gdm.DOCKED_CHAT_FRAMES, cfW)
    local ebW = MakeWidget("EditBox", "ChatFrame12EditBox", env.UIParent)
    ebW:Show()
    ebW.chatFrame = cfW
    ebW.Left = ebW:CreateTexture()
    ebW.NineSlice = MakeWidget("Frame", nil, ebW)
    ebW:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 200, -200)
    env.DynamicChat:ApplySleekChatSkin()
    local _, relW = ebW:GetPoint(1)
    assertEqual(relW, cf1, "Reopened non-BNet character WHISPER EditBox (ChatFrame12EditBox) must anchor into ChatFrame1's embedded slot")
    assertEqual(ebW.Left:GetAlpha(), 0, "Reopened non-BNet character WHISPER EditBox chrome stripped cleanly")

    local _, rel2 = eb2:GetPoint(1)
    assertEqual(rel2, env.UIParent, "ChatFrame2EditBox anchor must never be altered")
    local _, relBN = ebBN:GetPoint(1)
    assertEqual(relBN, env.UIParent, "Temporary BN_WHISPER EditBox anchor must never be altered")
    assertEqual(ebBN.Left:GetAlpha(), 1.0, "Temporary BN_WHISPER EditBox chrome must never be stripped")

    -- (d) Focused docked sibling EditBox is skipped until OnEditBoxFocusLost flushes it
    local cf4 = MakeWidget("ScrollingMessageFrame", "ChatFrame4", env.UIParent)
    cf4:Show()
    cf4.isDocked = true
    cf4.isTemporary = false
    cf4.GetID = function() return 4 end
    table.insert(gdm.DOCKED_CHAT_FRAMES, cf4)
    local eb4 = MakeWidget("EditBox", "ChatFrame4EditBox", env.UIParent)
    eb4:Show()
    eb4.chatFrame = cf4
    eb4.Left = eb4:CreateTexture()
    eb4.NineSlice = MakeWidget("Frame", nil, eb4)
    eb4:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 40, -40)
    eb4:SetFocus()
    env.DynamicChat:ApplySleekChatSkin()
    assertEqual(eb4.Left:GetAlpha(), 1.0, "Actively focused ChatFrame4EditBox chrome must not be mutated")
    local _, rel4Focused = eb4:GetPoint(1)
    assertEqual(rel4Focused, env.UIParent, "Actively focused ChatFrame4EditBox anchor must not be mutated")
    eb4:ClearFocus()
    env.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxFocusLost", eb4)
    assertEqual(eb4.Left:GetAlpha(), 0, "OnEditBoxFocusLost flushes deferred skinning on ChatFrame4EditBox")
    local _, rel4Flushed = eb4:GetPoint(1)
    assertEqual(rel4Flushed, cf1, "OnEditBoxFocusLost flushes deferred embedded anchor on ChatFrame4EditBox")

    -- (e) Combat FCF_OpenNewWindow defers cleanly until PLAYER_REGEN_ENABLED
    nextNewIndex = 5
    state.inCombat = true
    env.FCF_OpenNewWindow("Guild")
    FlushTimers()
    local eb5 = env.ChatFrame5EditBox
    assertTrue(eb5 ~= nil, "Combat FCF_OpenNewWindow created ChatFrame5EditBox")
    assertEqual(eb5.Left:GetAlpha(), 1.0, "In combat: ChatFrame5EditBox chrome is not mutated")
    local _, rel5Combat = eb5:GetPoint(1)
    assertEqual(rel5Combat, env.UIParent, "In combat: ChatFrame5EditBox anchor is not mutated")
    state.inCombat = false
    state.FireEvent("PLAYER_REGEN_ENABLED")
    FlushTimers()
    assertEqual(eb5.Left:GetAlpha(), 0, "PLAYER_REGEN_ENABLED flushes passive skinning on combat-created ChatFrame5EditBox")
    local _, rel5After = eb5:GetPoint(1)
    assertEqual(rel5After, cf1, "PLAYER_REGEN_ENABLED flushes embedded slot anchor on combat-created ChatFrame5EditBox")
end)

-- ============================================================================
-- T7: DynamicChat Numeric isDocked = 1, Active Scrollbar Visibility & Drag/Wheel
-- ============================================================================
RunTest("T7: DynamicChat SafeIsDocked (isDocked=1/true), scrollbar handoff on ChatFrame3 & drag/wheel/undock/redock", function()
    local env, state, MakeWidget = CreateBaseEnv()
    local shared = {}

    local mockCursorX, mockCursorY = 480, 300
    local mockLeftDown = false
    env.GetCursorPosition = function() return mockCursorX, mockCursorY end
    env.IsMouseButtonDown = function(btn) return btn == "LeftButton" and mockLeftDown end

    local function FlushTimers()
        local guard = 0
        while #state.timers > 0 and guard < 20 do
            guard = guard + 1
            local batch = state.timers
            state.timers = {}
            for _, t in ipairs(batch) do
                if not t.cancelled and type(t.fn) == "function" then
                    t.fn()
                end
            end
        end
    end

    local function AttachScrollableChatMethods(cf, numMsgs, visLines)
        cf._numMsgs = numMsgs or 80
        cf._visLines = visLines or 12
        cf._scrollOffset = 0
        cf._mouseWheelEnabled = false
        cf.EnableMouseWheel = function(self, v) self._mouseWheelEnabled = (v == true) end
        cf.GetNumMessages = function(self) return self._numMsgs end
        cf.GetNumVisibleLines = function(self) return self._visLines end
        cf.GetMaxScrollRange = function(self) return math.max(0, self._numMsgs - self._visLines) end
        cf.GetScrollOffset = function(self) return self._scrollOffset end
        cf.SetScrollOffset = function(self, off)
            local maxR = self:GetMaxScrollRange()
            self._scrollOffset = math.max(0, math.min(maxR, math.floor(tonumber(off) or 0)))
        end
        cf.ScrollUp = function(self) self:SetScrollOffset(self._scrollOffset + 3) end
        cf.ScrollDown = function(self) self:SetScrollOffset(self._scrollOffset - 3) end
        cf.ScrollToTop = function(self) self:SetScrollOffset(self:GetMaxScrollRange()) end
        cf.ScrollToBottom = function(self) self:SetScrollOffset(0) end
        cf.AddMessage = function(self) self._numMsgs = self._numMsgs + 1 end
        cf.GetMessageInfo = function() return nil end
    end

    local function FindCustomScrollbarFor(cf)
        for _, fr in ipairs(state.allFrames) do
            if fr.thumb ~= nil and fr.trackBg ~= nil and fr.UpdateState ~= nil then
                local _, rel = fr:GetPoint(1)
                if rel == cf then
                    return fr
                end
            end
        end
        return nil
    end

    local gdm = MakeWidget("Frame", "GeneralDockManager", env.UIParent)
    gdm.DOCKED_CHAT_FRAMES = {}
    env.GeneralDockManager = gdm

    -- Blizzard uses numeric isDocked = 1 (dock index), not boolean true!
    local cf1 = MakeWidget("ScrollingMessageFrame", "ChatFrame1", env.UIParent)
    cf1:Show()
    cf1.isDocked = 1
    cf1.isLocked = true
    cf1.FontStringContainer = MakeWidget("Frame", nil, cf1)
    cf1.GetID = function() return 1 end
    AttachScrollableChatMethods(cf1, 80, 12)
    table.insert(gdm.DOCKED_CHAT_FRAMES, cf1)
    env.SELECTED_DOCK_FRAME = cf1
    env.SELECTED_CHAT_FRAME = cf1

    local tab1 = MakeWidget("Button", "ChatFrame1Tab", gdm)
    tab1:Show()
    tab1.Text = tab1:CreateFontString()
    tab1.Text:SetText("General")

    local eb1 = MakeWidget("EditBox", "ChatFrame1EditBox", env.UIParent)
    eb1:Show()
    eb1.chatFrame = cf1

    -- Temporary BN_WHISPER frame must never get EnableMouseWheel mutated or a visible custom scrollbar
    local cfBN = MakeWidget("ScrollingMessageFrame", "ChatFrame11", env.UIParent)
    cfBN:Show()
    cfBN.isTemporary = true
    cfBN.chatType = "BN_WHISPER"
    cfBN.chatTarget = MakeSecret("bnet-friend")
    cfBN.isDocked = 1
    cfBN.GetID = function() return 11 end
    AttachScrollableChatMethods(cfBN, 40, 12)
    table.insert(gdm.DOCKED_CHAT_FRAMES, cfBN)

    env.FCF_SelectDockFrame = function(f)
        env.SELECTED_DOCK_FRAME = f
        env.SELECTED_CHAT_FRAME = f
        if f and f.Show then f:Show() end
    end
    env.FCF_OpenNewWindow = function(winName)
        local cf = MakeWidget("ScrollingMessageFrame", "ChatFrame3", env.UIParent)
        cf:Show()
        cf.isDocked = 1
        cf.isTemporary = false
        cf:SetFrameStrata("LOW")
        cf:SetFrameLevel(4)
        cf:SetSize(520, 260)
        cf.FontStringContainer = MakeWidget("Frame", nil, cf)
        cf.GetID = function() return 3 end
        AttachScrollableChatMethods(cf, 80, 12)
        table.insert(gdm.DOCKED_CHAT_FRAMES, cf)

        local tab = MakeWidget("Button", "ChatFrame3Tab", gdm)
        tab:Show()
        tab.Text = tab:CreateFontString()
        tab.Text:SetText(winName or "Party")

        local eb = MakeWidget("EditBox", "ChatFrame3EditBox", env.UIParent)
        eb:Show()
        eb.chatFrame = cf

        env.FCF_SelectDockFrame(cf)
        return cf
    end
    env.FCF_UnDockFrame = function(cf)
        cf.isDocked = nil
        for idx = #gdm.DOCKED_CHAT_FRAMES, 1, -1 do
            if gdm.DOCKED_CHAT_FRAMES[idx] == cf then
                table.remove(gdm.DOCKED_CHAT_FRAMES, idx)
            end
        end
        cf:Show()
        env.FCF_SelectDockFrame(cf1)
    end
    env.FCF_DockFrame = function(cf)
        cf.isDocked = 1
        local found = false
        for _, d in ipairs(gdm.DOCKED_CHAT_FRAMES) do
            if d == cf then found = true break end
        end
        if not found then table.insert(gdm.DOCKED_CHAT_FRAMES, cf) end
        env.FCF_SelectDockFrame(cf)
    end
    env.FCF_Close = function() state.calls.fcfClose = state.calls.fcfClose + 1 end
    env.FCF_SetLocked = function(f, v) f.isLocked = v end
    env.SetItemRef = function() end
    env.ChatEdit_UpdateHeader = function() end

    env.DynamicChatDB = {
        enableSleekChatSkin = true,
        editBoxPosition = "BOTTOM",
        editBoxBackgroundMode = "ALWAYS",
        chatFramePos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 24, y = 18, width = 520, height = 260 },
    }

    LoadChunk(CORE_PATH, env, "DynamicSuite", shared)
    LoadChunk(CHAT_PATH, env, "DynamicSuite", shared)
    state.FireEvent("ADDON_LOADED", "DynamicSuite")
    state.FireEvent("PLAYER_LOGIN")
    FlushTimers()

    -- (a) SafeIsDocked handles numeric isDocked = 1, boolean true, nil, false, 0, and secret values
    local csb1 = FindCustomScrollbarFor(cf1)
    assertTrue(csb1 ~= nil, "ChatFrame1 has a customScrollBar")
    assertEqual(csb1:IsShown(), true, "ChatFrame1 customScrollBar is shown while ChatFrame1 is active")
    assertEqual(cf1._mouseWheelEnabled, true, "ChatFrame1 received EnableMouseWheel(true)")
    assertEqual(cfBN._mouseWheelEnabled, false, "Temporary BN_WHISPER frame must never receive EnableMouseWheel(true)")
    assertTrue(FindCustomScrollbarFor(cfBN) == nil, "Temporary BN_WHISPER frame must never receive a customScrollBar")

    -- Verify boolean isDocked = true also behaves as docked (e.g. ChatFrame6 with isDocked = true)
    local cfBool = MakeWidget("ScrollingMessageFrame", "ChatFrame6", env.UIParent)
    cfBool:Show()
    cfBool.isDocked = true
    cfBool.GetID = function() return 6 end
    AttachScrollableChatMethods(cfBool, 80, 12)
    env.DynamicChat:ApplySleekChatSkin()
    local csbBool = FindCustomScrollbarFor(cfBool)
    assertTrue(csbBool ~= nil and not csbBool:IsShown(), "Inactive docked frame with boolean isDocked = true hides its customScrollBar")

    -- (b) Newly created docked ChatFrame3 (isDocked = 1) hides ChatFrame1's scrollbar and activates ChatFrame3's scrollbar
    local cf3 = env.FCF_OpenNewWindow("Party")
    FlushTimers()
    local csb3 = FindCustomScrollbarFor(cf3)
    assertTrue(csb3 ~= nil, "Newly created docked ChatFrame3 immediately receives a customScrollBar without /reload")
    assertEqual(csb1:IsShown(), false, "Switching to docked ChatFrame3 (isDocked = 1) MUST hide ChatFrame1's customScrollBar")
    assertEqual(csb3:IsShown(), true, "Active docked ChatFrame3's customScrollBar MUST be shown")
    assertEqual(cf3._mouseWheelEnabled, true, "Newly created ChatFrame3 receives EnableMouseWheel(true)")
    assertEqual(csb3:GetFrameStrata(), "LOW", "ChatFrame3 customScrollBar sits on LOW strata")
    assertTrue((csb3:GetFrameLevel() or 0) >= 15, "ChatFrame3 customScrollBar frame level sits cleanly above ChatFrame3")
    assertTrue(csb3:GetParent() ~= nil and csb3:GetParent():IsShown(), "Docked ChatFrame3 customScrollBar parent is a shown frame")
    local ptTop, relTop, rptTop, oxTop, oyTop = csb3:GetPoint(1)
    assertEqual(ptTop, "TOPRIGHT", "ChatFrame3 customScrollBar anchored to TOPRIGHT")
    assertEqual(relTop, cf3, "ChatFrame3 customScrollBar anchored to ChatFrame3")
    assertEqual(rptTop, "TOPRIGHT", "ChatFrame3 customScrollBar relativePoint is TOPRIGHT")
    assertEqual(oxTop, 6, "ChatFrame3 customScrollBar right-edge X offset is 6")
    assertEqual(oyTop, -2, "ChatFrame3 customScrollBar top Y offset is -2")
    for _, v in ipairs(cf3._clampedCalls) do
        assertEqual(v, false, "ChatFrame3 never receives SetClampedToScreen(true)")
    end

    -- (c) Track click, thumb drag, and mousewheel on ChatFrame3's customScrollBar update ChatFrame3's scroll offset
    -- Track top = GetBottom() (50) + GetHeight() (256) = 306; click near top -> scrolls to top (offset = 68)
    mockCursorY = csb3:GetTop()
    csb3:GetScript("OnMouseDown")(csb3, "LeftButton")
    assertEqual(cf3:GetScrollOffset(), 68, "Clicking top of ChatFrame3 customScrollBar track scrolls ChatFrame3 to top (offset 68)")

    -- Thumb drag downward halfway down the track -> reduces scroll offset smoothly toward middle
    mockLeftDown = true
    mockCursorY = csb3:GetTop()
    csb3.thumb:GetScript("OnMouseDown")(csb3.thumb, "LeftButton")
    mockCursorY = (csb3:GetTop() + csb3:GetBottom()) * 0.5
    local onUpdate = csb3:GetScript("OnUpdate")
    assertTrue(type(onUpdate) == "function", "Dragging thumb activates OnUpdate drag handler")
    onUpdate(csb3, 0.016)
    assertTrue(cf3:GetScrollOffset() > 0 and cf3:GetScrollOffset() < 68, "Dragging ChatFrame3 thumb updates ChatFrame3 scroll offset smoothly")
    mockLeftDown = false
    csb3.thumb:GetScript("OnMouseUp")(csb3.thumb, "LeftButton")

    -- Mousewheel on customScrollBar track and thumb updates ChatFrame3 scroll offset
    local beforeWheel = cf3:GetScrollOffset()
    csb3:GetScript("OnMouseWheel")(csb3, 1)
    assertEqual(cf3:GetScrollOffset(), math.min(68, beforeWheel + 3), "Mousewheel up on ChatFrame3 scrollbar scrolls ChatFrame3 up")
    csb3.thumb:GetScript("OnMouseWheel")(csb3.thumb, -1)
    assertEqual(cf3:GetScrollOffset(), beforeWheel, "Mousewheel down on ChatFrame3 thumb scrolls ChatFrame3 down")

    -- (d) Undocking ChatFrame3 via FCF_UnDockFrame keeps BOTH ChatFrame1 and undocked ChatFrame3 scrollbars working
    env.FCF_UnDockFrame(cf3)
    FlushTimers()
    assertEqual(csb1:IsShown(), true, "Undocking ChatFrame3 restores ChatFrame1's customScrollBar")
    assertEqual(csb3:IsShown(), true, "Undocked floating ChatFrame3's customScrollBar stays shown")
    assertTrue(csb3:GetParent() ~= nil and csb3:GetParent():IsShown(), "Undocked ChatFrame3 customScrollBar parent is shown")
    assertTrue(csb3:GetParent() ~= csb1:GetParent(), "Undocked ChatFrame3 customScrollBar reparents to ChatFrame3's own floating panel")
    mockCursorY = csb3:GetBottom()
    csb3:GetScript("OnMouseDown")(csb3, "LeftButton")
    assertEqual(cf3:GetScrollOffset(), 0, "Clicking bottom of undocked ChatFrame3 scrollbar track scrolls to bottom (offset 0)")

    -- (e) Re-docking ChatFrame3 via FCF_DockFrame reparents scrollbar back to ChatFrame1's shown panel & hides ChatFrame1's scrollbar
    local floatingPanel = csb3:GetParent()
    env.FCF_DockFrame(cf3)
    FlushTimers()
    assertEqual(floatingPanel:IsShown(), false, "Re-docked ChatFrame3 hides its old floating panel")
    assertEqual(csb3:GetParent(), csb1:GetParent(), "Re-docked ChatFrame3 customScrollBar reparents to ChatFrame1's shown panel (never trapped in hidden panel)")
    assertEqual(csb1:IsShown(), false, "Re-docking and selecting ChatFrame3 hides ChatFrame1's customScrollBar")
    assertEqual(csb3:IsShown(), true, "Re-docked active ChatFrame3 customScrollBar stays shown and usable")
    csb3:GetScript("OnMouseWheel")(csb3, 1)
    assertEqual(cf3:GetScrollOffset(), 3, "Scrolling re-docked ChatFrame3 scrollbar updates ChatFrame3 offset cleanly")
end)

-- ============================================================================
-- T8: Shared Toast BindHoverPauseButton SecureActionButtonTemplate Protection
-- ============================================================================
RunTest("T8: DynamicSuite_Core BindHoverPauseButton & DynamicGroup Teleport Toast preserve SecureActionButtonTemplate", function()
    local env, state, MakeWidget = CreateBaseEnv()
    local shared = {}

    local shiftDown = false
    env.IsShiftKeyDown = function() return shiftDown end
    env.SecureActionButton_OnClick = function() end

    -- Track RegisterForClicks calls and simulate SecureActionButtonTemplate on CreateFrame
    local origCreateFrame = env.CreateFrame
    env.CreateFrame = function(fType, name, parent, template)
        local fr = origCreateFrame(fType, name, parent, template)
        fr._registerForClicksCalls = {}
        fr.RegisterForClicks = function(self, ...)
            table.insert(self._registerForClicksCalls, { ... })
        end
        if type(template) == "string" and template:find("SecureActionButtonTemplate", 1, true) then
            fr._isProtected = true
            fr.IsProtected = function(self) return self._isProtected == true end
            fr:SetScript("OnClick", env.SecureActionButton_OnClick)
        end
        return fr
    end

    LoadChunk(CORE_PATH, env, "DynamicSuite", shared)
    state.FireEvent("ADDON_LOADED", "DynamicSuite")
    state.FireEvent("PLAYER_LOGIN")

    local toast = env.DynamicSuite.EnsureSharedToastFrame("DynamicSuiteSecureToastTest", {
        toastKind = "ACTION",
        autoFade = true,
    })
    assertTrue(toast ~= nil, "EnsureSharedToastFrame created shared toast")

    -- (a) Button detected strictly via OnClick == SecureActionButton_OnClick (no _dsIsSecureAction flag set)
    local secBtn = env.CreateFrame("Button", "TestSecureToastBtn", toast, "BackdropTemplate")
    secBtn:SetSize(76, 24)
    secBtn:SetScript("OnClick", env.SecureActionButton_OnClick)
    secBtn:RegisterForClicks("AnyUp", "AnyDown")
    secBtn:SetScript("OnEnter", function(s)
        env.GameTooltip:SetOwner(s, "ANCHOR_TOP")
        env.GameTooltip:ClearLines()
        env.GameTooltip:AddLine("Custom Portal Tooltip", 1, 1, 1)
        env.GameTooltip:Show()
    end)

    toast.SetRightTextAnchor(secBtn, 8)

    assertEqual(secBtn:GetScript("OnClick"), env.SecureActionButton_OnClick, "BindHoverPauseButton must NEVER replace SecureActionButton_OnClick")
    assertEqual(#secBtn._registerForClicksCalls, 1, "BindHoverPauseButton must NEVER call RegisterForClicks on a secure button")
    assertEqual(secBtn._registerForClicksCalls[1][1], "AnyUp", "Secure button keeps AnyUp click registration")
    assertEqual(secBtn._registerForClicksCalls[1][2], "AnyDown", "Secure button keeps AnyDown click registration")

    -- OnEnter must NOT overwrite the button's own GameTooltip (even without _dsHasOwnTooltip when GameTooltip is owned by secBtn)
    secBtn:GetScript("OnEnter")(secBtn)
    assertEqual(env.GameTooltip:GetOwner(), secBtn, "GameTooltip remains owned by secure button after BindHoverPauseButton OnEnter")
    assertEqual(env.GameTooltip._lines[1], "Custom Portal Tooltip", "Secure button's own tooltip is NOT overwritten by Alert Toast tooltip")

    -- PostClick hook opens HUD Edit Mode on Shift+Right-Click out of combat, and skips in combat
    local hudEditCalls = 0
    env.DynamicSuite.OpenHudEditForTarget = function() hudEditCalls = hudEditCalls + 1 end
    shiftDown = true
    state.inCombat = true
    secBtn:GetScript("PostClick")(secBtn, "RightButton", false)
    assertEqual(hudEditCalls, 0, "Secure button PostClick hook skips HUD Edit Mode during combat")
    state.inCombat = false
    secBtn:GetScript("PostClick")(secBtn, "RightButton", false)
    assertEqual(hudEditCalls, 1, "Secure button PostClick hook handles Shift+Right-Click HUD Edit Mode out of combat")
    shiftDown = false

    -- (b) Button detected via IsProtected() == true + _dsHasOwnTooltip = true
    local protBtn = env.CreateFrame("Button", "TestProtectedToastBtn", toast, "SecureActionButtonTemplate,BackdropTemplate")
    protBtn:RegisterForClicks("AnyUp", "AnyDown")
    protBtn._dsHasOwnTooltip = true
    toast.BindHoverPauseButton(protBtn)
    assertEqual(protBtn:GetScript("OnClick"), env.SecureActionButton_OnClick, "IsProtected() button keeps SecureActionButton_OnClick intact")
    assertEqual(#protBtn._registerForClicksCalls, 1, "IsProtected() button keeps original RegisterForClicks intact")

    -- (c) Non-secure regular button still gets RegisterForClicks and wrapped OnClick cleanly
    local regClicked = 0
    local origRegClick = function() regClicked = regClicked + 1 end
    local regBtn = env.CreateFrame("Button", "TestRegularToastBtn", toast, "BackdropTemplate")
    regBtn:SetScript("OnClick", origRegClick)
    toast.BindHoverPauseButton(regBtn)
    assertTrue(regBtn:GetScript("OnClick") ~= origRegClick, "Regular non-secure button still wraps OnClick for drag/Shift+Right-Click")
    assertEqual(#regBtn._registerForClicksCalls, 1, "Regular non-secure button receives RegisterForClicks")
    assertEqual(regBtn._registerForClicksCalls[1][1], "LeftButtonUp", "Regular non-secure button registers LeftButtonUp")
    regBtn:GetScript("OnClick")(regBtn, "LeftButton", false)
    assertEqual(regClicked, 1, "Regular non-secure button wrapped OnClick still invokes original handler")

    -- (d) End-to-end DynamicGroup:EnsureTeleportToast() with real DynamicSuite_Core.lua
    LoadChunk(GROUP_PATH, env, "DynamicSuite", shared)
    env.DynamicGroupDB = { showGroupTeleportToast = true }
    local dgToast = env.DynamicGroup:EnsureTeleportToast()
    assertTrue(dgToast ~= nil and dgToast.teleportBtn ~= nil, "DynamicGroup:EnsureTeleportToast created teleport toast and secure button")
    local tpBtn = dgToast.teleportBtn
    assertEqual(tpBtn._dsIsSecureAction, true, "DynamicGroupTeleportToastBtn sets _dsIsSecureAction = true")
    assertEqual(tpBtn._dsHasOwnTooltip, true, "DynamicGroupTeleportToastBtn sets _dsHasOwnTooltip = true")
    assertEqual(tpBtn:GetScript("OnClick"), env.SecureActionButton_OnClick, "DynamicGroupTeleportToastBtn keeps untainted SecureActionButton_OnClick")
    assertEqual(#tpBtn._registerForClicksCalls, 1, "DynamicGroupTeleportToastBtn RegisterForClicks is never overwritten by shared toast")
    assertEqual(tpBtn._registerForClicksCalls[1][1], "AnyUp", "DynamicGroupTeleportToastBtn preserves AnyUp")
    assertEqual(tpBtn._registerForClicksCalls[1][2], "AnyDown", "DynamicGroupTeleportToastBtn preserves AnyDown")

    env.DynamicGroup.activeTeleportToastData = { dungeonName = "Ruby Life Pools", spellKnown = true, spellID = 393256 }
    tpBtn:GetScript("OnEnter")(tpBtn)
    assertEqual(env.GameTooltip:GetOwner(), tpBtn, "DynamicGroupTeleportToastBtn retains GameTooltip ownership on hover")
    assertEqual(env.GameTooltip._lines[1], "Ruby Life Pools", "DynamicGroupTeleportToastBtn displays its dungeon tooltip instead of generic Alert Toast tooltip")
end)

-- ============================================================================
-- T9: DynamicChat Opt-In Inline Chat History Replay, De-Duplication & Safety
-- ============================================================================
RunTest("T9: DynamicChat opt-in inline history replay (default off, combat skip, once/session, divider strip & Copy Chat dedup)", function()
    local function BuildHistoryHarness(replayEnabled, savedEntries)
        local env, state, MakeWidget = CreateBaseEnv()
        local shared = {}

        local gdm = MakeWidget("Frame", "GeneralDockManager", env.UIParent)
        gdm.DOCKED_CHAT_FRAMES = {}
        env.GeneralDockManager = gdm

        local cf1 = MakeWidget("ScrollingMessageFrame", "ChatFrame1", env.UIParent)
        cf1:Show()
        cf1.isDocked = 1
        cf1.isLocked = true
        cf1.FontStringContainer = MakeWidget("Frame", nil, cf1)
        cf1.GetID = function() return 1 end
        cf1._messages = {}
        cf1._addCalls = 0
        cf1._setMaxLinesCalls = 0
        cf1._scrollToBottomCalls = 0
        cf1.AddMessage = function(self, text, r, g, b)
            self._addCalls = self._addCalls + 1
            table.insert(self._messages, { text = text, r = r or 1, g = g or 1, b = b or 1 })
        end
        cf1.GetNumMessages = function(self) return #self._messages end
        cf1.GetMessageInfo = function(self, idx)
            local m = self._messages[idx]
            if not m then return nil end
            return m.text, m.r, m.g, m.b
        end
        cf1.SetMaxLines = function(self) self._setMaxLinesCalls = self._setMaxLinesCalls + 1 end
        cf1.ScrollToBottom = function(self) self._scrollToBottomCalls = self._scrollToBottomCalls + 1 end
        table.insert(gdm.DOCKED_CHAT_FRAMES, cf1)
        env.SELECTED_DOCK_FRAME = cf1
        env.SELECTED_CHAT_FRAME = cf1

        local tab1 = MakeWidget("Button", "ChatFrame1Tab", gdm)
        tab1:Show()
        tab1.Text = tab1:CreateFontString()
        tab1.Text:SetText("General")

        local eb1 = MakeWidget("EditBox", "ChatFrame1EditBox", env.UIParent)
        eb1:Show()
        eb1.chatFrame = cf1

        -- Temporary BN_WHISPER frame must never be touched during inline replay
        local cfBN = MakeWidget("ScrollingMessageFrame", "ChatFrame11", env.UIParent)
        cfBN:Show()
        cfBN.isTemporary = true
        cfBN.chatType = "BN_WHISPER"
        cfBN.chatTarget = MakeSecret("bnet-user")
        cfBN._addCalls = 0
        cfBN.AddMessage = function(self) self._addCalls = self._addCalls + 1 end

        env.DynamicChatDB = {
            enableSleekChatSkin = true,
            preserveChatHistory = true,
            enableGPUBufferCap = true,
            replayChatHistoryInline = replayEnabled,
            maxChatLines = 250,
            savedChatHistory = savedEntries,
        }

        LoadChunk(CORE_PATH, env, "DynamicSuite", shared)
        LoadChunk(CHAT_PATH, env, "DynamicSuite", shared)
        state.FireEvent("ADDON_LOADED", "DynamicSuite")
        state.FireEvent("PLAYER_LOGIN")
        return env, state, cf1, cfBN
    end

    local sampleSaved = {
        { t = "[10:01] [Party] Tank: Ready check!", r = 0.67, g = 0.67, b = 1.0 },
        { t = "[10:02] [Guild] Healer: On my way!", r = 0.25, g = 1.0, b = 0.25 },
    }

    -- (1) Default (replayChatHistoryInline = false): NEVER calls ChatFrame1:AddMessage; Copy Chat prepends saved history
    do
        local env, _, cf1, cfBN = BuildHistoryHarness(false, {
            { t = sampleSaved[1].t, r = sampleSaved[1].r, g = sampleSaved[1].g, b = sampleSaved[1].b },
            { t = sampleSaved[2].t, r = sampleSaved[2].r, g = sampleSaved[2].g, b = sampleSaved[2].b },
        })
        env.DynamicChat:RestoreChatHistorySnapshot()
        assertEqual(cf1._addCalls, 0, "Default replayChatHistoryInline=false must NEVER call ChatFrame1:AddMessage")
        assertEqual(cfBN._addCalls, 0, "Temporary BN_WHISPER frame must NEVER receive AddMessage")
        assertEqual(env.DynamicChat._chatHistoryReplayedInline, false, "Default off keeps _chatHistoryReplayedInline false")

        env.DynamicChat:ShowFullChatHistoryModal(cf1)
        local modal = env.DynamicChatHistoryModal
        assertTrue(modal ~= nil and modal.editBox ~= nil, "Copy Chat modal opened")
        local txt = modal.editBox:GetText()
        assertTrue(txt:find("Ready check!", 1, true) ~= nil, "Default Copy Chat prepends saved history line 1")
        assertTrue(txt:find("--- Saved From Previous Session ---", 1, true) ~= nil, "Default Copy Chat includes saved-session divider")
    end

    -- (2) Legacy profile with replayChatHistoryInline=true & preserveWhisperTabs=true:
    --     EnsureDB migrates both to false non-destructively (savedChatHistory intact),
    --     RestoreChatHistorySnapshot NEVER calls ChatFrame1:AddMessage / SetMaxLines / ScrollToBottom,
    --     SaveChatHistorySnapshot strips dividers, and Copy Chat shows saved + live lines without duplication
    do
        local env, state, cf1, cfBN = BuildHistoryHarness(true, {
            { t = sampleSaved[1].t, r = sampleSaved[1].r, g = sampleSaved[1].g, b = sampleSaved[1].b },
            { t = sampleSaved[2].t, r = sampleSaved[2].r, g = sampleSaved[2].g, b = sampleSaved[2].b },
        })
        assertEqual(env.DynamicChatDB.replayChatHistoryInline, false, "Legacy replayChatHistoryInline=true migrated to false")
        assertEqual(env.DynamicChatDB.preserveWhisperTabs, false, "Legacy preserveWhisperTabs=true migrated to false")
        assertEqual(#env.DynamicChatDB.savedChatHistory, 2, "Saved history preserved non-destructively during migration")

        state.inCombat = true
        env.DynamicChat:RestoreChatHistorySnapshot()
        assertEqual(cf1._addCalls, 0, "In combat: RestoreChatHistorySnapshot must never call AddMessage")

        state.inCombat = false
        env.DynamicChat:RestoreChatHistorySnapshot()
        assertEqual(cf1._addCalls, 0, "Out of combat: RestoreChatHistorySnapshot must NEVER call ChatFrame1:AddMessage (zero-taint)")
        assertEqual(cf1._setMaxLinesCalls, 0, "Restore must NEVER call SetMaxLines()")
        assertEqual(cf1._scrollToBottomCalls, 0, "Restore must NEVER call ScrollToBottom()")
        assertEqual(cfBN._addCalls, 0, "Restore must NEVER touch temporary BN_WHISPER frame")
        assertEqual(env.DynamicChat._chatHistoryReplayedInline, false, "_chatHistoryReplayedInline remains false")

        -- (3) SaveChatHistorySnapshot strips '--- Previous Session ---' and 'Chat History Restored' dividers
        cf1:AddMessage("--- Previous Session ---", 0.5, 0.5, 0.5)
        cf1:AddMessage("Chat History Restored", 0.5, 0.5, 0.5)
        cf1:AddMessage("[10:05] [Party] DPS: Let's pull!", 0.67, 0.67, 1.0)
        env.DynamicChat:SaveChatHistorySnapshot()
        local saved = env.DynamicChatDB.savedChatHistory
        assertEqual(#saved, 1, "SaveChatHistorySnapshot saves 1 real message and strips both divider types")
        for _, entry in ipairs(saved) do
            assertTrue(entry.t:find("--- Previous Session ---", 1, true) == nil, "Saved history never retains '--- Previous Session ---' divider")
            assertTrue(entry.t:find("Chat History Restored", 1, true) == nil, "Saved history never retains 'Chat History Restored' divider")
        end

        -- (4) ShowFullChatHistoryModal displays saved history + live line cleanly
        env.DynamicChat:ShowFullChatHistoryModal(cf1)
        local modal = env.DynamicChatHistoryModal
        local modalText = modal.editBox:GetText()
        local _, countPull = modalText:gsub("Let's pull!", "")
        assertTrue(countPull >= 1, "Copy Chat includes live session line")
        assertTrue(modalText:find("--- Saved From Previous Session ---", 1, true) ~= nil, "Copy Chat shows saved-session header cleanly")
    end
end)

-- ============================================================================
-- T10: DynamicChat /ww Target Whisper (Retail 12.x Instance Mixin & Stale BNet)
-- ============================================================================
RunTest("T10: DynamicChat /ww works on pre-mixed EditBox instance methods, after stale BNet tellTarget, and via /ww Enter", function()
    local env, state, MakeWidget = CreateBaseEnv()
    local shared = {}

    local function FlushTimers()
        local guard = 0
        while #state.timers > 0 and guard < 20 do
            guard = guard + 1
            local batch = state.timers
            state.timers = {}
            for _, t in ipairs(batch) do
                if not t.cancelled and type(t.fn) == "function" then
                    t.fn()
                end
            end
        end
    end

    env.UnitExists = function(u) return u == "target" end
    env.UnitIsPlayer = function(u) return u == "target" end
    env.UnitIsFriend = function() return true end
    env.UnitIsUnit = function() return false end
    env.UnitInParty = function() return false end
    env.UnitInRaid = function() return false end
    env.GetUnitName = function(u) return (u == "target") and "Healer-Frostmourne" or "Player" end

    local gdm = MakeWidget("Frame", "GeneralDockManager", env.UIParent)
    gdm.DOCKED_CHAT_FRAMES = {}
    env.GeneralDockManager = gdm

    local cf1 = MakeWidget("ScrollingMessageFrame", "ChatFrame1", env.UIParent)
    cf1:Show()
    cf1.isDocked = 1
    cf1.isLocked = true
    cf1.GetID = function() return 1 end
    table.insert(gdm.DOCKED_CHAT_FRAMES, cf1)
    env.SELECTED_DOCK_FRAME = cf1
    env.SELECTED_CHAT_FRAME = cf1

    -- Simulate Retail 12.x pre-mixed ChatFrame1EditBox: Mixin() copied OnSpacePressed / OnTextChanged / ParseText
    -- onto the instance BEFORE addons load, and globals ChatEdit_OnSpacePressed / ChatEdit_OnTextChanged are NOT called.
    local eb1 = MakeWidget("EditBox", "ChatFrame1EditBox", env.UIParent)
    eb1:Show()
    eb1.chatFrame = cf1
    eb1.header = eb1:CreateFontString()
    eb1._hookScriptCalls = 0
    local origHookScript = eb1.HookScript
    eb1.HookScript = function(self, ev, fn)
        self._hookScriptCalls = self._hookScriptCalls + 1
        return origHookScript(self, ev, fn)
    end
    local origOnSpace = function() end
    local origOnText  = function() end
    local origParse   = function() end
    eb1.OnSpacePressed = origOnSpace
    eb1.OnTextChanged  = origOnText
    eb1.ParseText      = origParse
    local origGlobalParse = function() end
    env.ChatEdit_ParseText = origGlobalParse
    env.ChatEdit_ActivateChat = function(eb) eb:Show() end
    env.ChatEdit_ChooseBoxForSend = function() return eb1 end
    env.ChatEdit_UpdateHeader = function() end

    env.DynamicChatDB = {
        enableTargetWhisper = true,
        whisperTriggerMode = "WW",
        enableSleekChatSkin = true,
    }

    LoadChunk(CORE_PATH, env, "DynamicSuite", shared)
    LoadChunk(CHAT_PATH, env, "DynamicSuite", shared)
    state.FireEvent("ADDON_LOADED", "DynamicSuite")
    state.FireEvent("PLAYER_LOGIN")
    FlushTimers()

    -- (a) Zero direct HookScript AND zero instance hooksecurefunc mutations on ChatFrame1EditBox or ChatEdit_ParseText
    assertEqual(eb1._hookScriptCalls, 0, "DynamicChat must NEVER call HookScript on ChatFrame1EditBox")
    assertEqual(eb1.OnSpacePressed, origOnSpace, "DynamicChat must NEVER overwrite or instance-hook ChatFrame1EditBox.OnSpacePressed")
    assertEqual(eb1.OnTextChanged, origOnText, "DynamicChat must NEVER overwrite or instance-hook ChatFrame1EditBox.OnTextChanged")
    assertEqual(eb1.ParseText, origParse, "DynamicChat must NEVER overwrite or instance-hook ChatFrame1EditBox.ParseText")
    assertEqual(env.ChatEdit_ParseText, origGlobalParse, "DynamicChat must NEVER hook ChatEdit_ParseText")

    local function FindWatcherFrame()
        for _, fr in ipairs(state.allFrames) do
            if fr._targetEB ~= nil or (fr:GetScript("OnUpdate") ~= nil and fr.thumb == nil and fr.promptHint == nil) then
                return fr
            end
        end
        return nil
    end

    -- (b) Typing '/ww ' while focused converts via isolated external focus-only watcher (zero EditBox hooks!)
    eb1:SetAttribute("chatType", "SAY")
    eb1:SetAttribute("tellTarget", nil)
    eb1:SetText("/ww ")
    env.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxFocusGained", eb1)
    local wf = FindWatcherFrame()
    assertTrue(wf ~= nil and type(wf:GetScript("OnUpdate")) == "function", "External focus-only /ww watcher activates on OnEditBoxFocusGained")
    wf:GetScript("OnUpdate")(wf, 0.016)
    assertEqual(eb1:GetAttribute("chatType"), "WHISPER", "External /ww watcher converts '/ww ' to WHISPER")
    assertEqual(eb1:GetAttribute("tellTarget"), "Healer-Frostmourne", "External /ww watcher sets friendly target tellTarget")
    assertEqual(eb1:GetText(), "", "External /ww watcher clears '/ww ' prefix cleanly")

    -- (c) Stale secret tellTarget & stickyType='BN_WHISPER' left over in SAY mode must NOT break /ww
    eb1:SetAttribute("chatType", "SAY")
    eb1:SetAttribute("stickyType", "BN_WHISPER")
    eb1:SetAttribute("tellTarget", MakeSecret("stale-bnet-friend"))
    eb1:SetText("/ww hello there")
    wf:GetScript("OnUpdate")(wf, 0.016)
    assertEqual(eb1:GetAttribute("chatType"), "WHISPER", "Stale BNet tellTarget/stickyType in SAY mode must not block /ww")
    assertEqual(eb1:GetAttribute("tellTarget"), "Healer-Frostmourne", "/ww overwrites stale tellTarget with friendly target")
    assertEqual(eb1:GetText(), "hello there", "/ww preserves message remainder text")

    -- Focus lost immediately stops watcher (0 idle OnUpdate overhead)
    env.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxFocusLost", eb1)
    assertEqual(wf:GetScript("OnUpdate"), nil, "OnEditBoxFocusLost immediately disables /ww watcher OnUpdate")

    -- (d) Active BN_WHISPER mode MUST still block /ww cleanly and stop the watcher
    eb1:SetAttribute("chatType", "BN_WHISPER")
    eb1:SetAttribute("tellTarget", MakeSecret("active-bnet-friend"))
    eb1:SetText("/ww ")
    env.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxFocusGained", eb1)
    assertEqual(wf:GetScript("OnUpdate"), nil, "Active BN_WHISPER does not start /ww focus watcher")
    assertEqual(eb1:GetAttribute("chatType"), "BN_WHISPER", "Active BN_WHISPER must still block /ww conversion")
    env.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxFocusLost", eb1)

    -- (e) Submitting '/ww' with Enter via SlashCmdList defers opening whisper EditBox cleanly after DeactivateChat
    eb1:SetAttribute("chatType", "SAY")
    eb1:SetAttribute("tellTarget", nil)
    eb1:Hide() -- simulate Blizzard's ChatEdit_DeactivateChat right after SlashCmdList runs
    env.SlashCmdList["DYNAMICCHATWW"]("")
    FlushTimers()
    assertEqual(eb1:IsShown(), true, "Deferred /ww slash command re-activates EditBox after Enter")
    assertEqual(eb1:GetAttribute("chatType"), "WHISPER", "Deferred /ww slash command sets WHISPER mode")
    assertEqual(eb1:GetAttribute("tellTarget"), "Healer-Frostmourne", "Deferred /ww slash command sets friendly target")
end)

-- ============================================================================
-- T11: Raid UI_ERROR_MESSAGE Secret-String Isolation & Zero Double-Posting
-- ============================================================================
RunTest("T11: DynamicFPS and DynamicPrep never pass secret UI_ERROR_MESSAGE strings into UIErrorsFrame and never double-post", function()
    local env, state = CreateBaseEnv()
    local sharedTbl = {}
    local addedMessages = {}
    local onEventCalls = 0

    local uef = env.CreateFrame("MessageFrame", "UIErrorsFrame", env.UIParent)
    function uef:AddMessage(msg, r, g, b, a)
        if env.issecretvalue(msg) then
            error("attempt to perform string conversion on a secret string value (UIErrorsFrame:AddMessage)")
        end
        table.insert(addedMessages, tostring(msg))
    end
    function uef:OnEvent(...)
        onEventCalls = onEventCalls + 1
        error("UIErrorsFrame:OnEvent must never be invoked from tainted DynamicSuite code")
    end
    env.UIErrorsFrame = uef
    env.GetGameMessageInfo = function() return "ERR_GENERIC", 0, 0, 1.0, 0.1, 0.1 end
    env.C_EventUtils = { IsEventValid = function() return true end }
    env.GetInventoryItemDurability = function() return 100, 100 end
    env.GetInventoryItemLink = function() return nil end
    env.GetInventoryItemID = function() return nil end
    env.GetFramerate = function() return 120 end
    env.GetNetStats = function() return 0, 0, 20, 25 end
    env.GetAverageItemLevel = function() return 639, 639, 639 end
    env.GetLootSpecialization = function() return 0 end
    env.C_SpecializationInfo = { GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return 62, "Arcane", "", 135932, "DAMAGER" end }
    env.GetSpecialization = env.C_SpecializationInfo.GetSpecialization
    env.GetSpecializationInfo = env.C_SpecializationInfo.GetSpecializationInfo
    env.C_SpellBook = { IsSpellKnown = function() return true end, IsSpellInSpellBook = function() return true end }
    env.C_Spell = { GetSpellName = function() return "Arcane Intellect" end, IsSpellUsable = function() return true, false end }
    env.GetSpellInfo = function() return "Arcane Intellect", nil, 135932 end
    env.C_Item = { GetItemCount = function() return 0 end, GetItemInfo = function() return nil end }
    env.GetItemCount = function() return 0 end
    env.C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemID = function() return nil end }
    env.C_UnitAuras = { GetAuraDataByIndex = function() return nil end }
    env.C_PetBattles = { IsInBattle = function() return false end }
    env.C_Map = { GetMapInfo = function() return { name = "Dornogal" } end }
    env.RegisterStateDriver = function() end
    env.UnregisterStateDriver = function() end

    env.DynamicFPSDB = { enabled = true, declutterAudioMode = "MUTE_SPEECH_ONLY" }
    env.DynamicPrepDB = { errorFilterEnabled = true, errorFilterHideCombatSpam = true, errorFilterHideMovement = true }

    LoadChunk(CORE_PATH, env, "DynamicSuite", sharedTbl)
    LoadChunk("DynamicSuite/Modules/DynamicFPS.lua", env, "DynamicSuite", sharedTbl)
    LoadChunk("DynamicSuite/Modules/DynamicPrep.lua", env, "DynamicSuite", sharedTbl)

    state.FireEvent("ADDON_LOADED", "DynamicSuite")
    state.FireEvent("PLAYER_LOGIN")
    state.FireEvent("PLAYER_ENTERING_WORLD", true, false)

    -- (a) 200 raid secret UI_ERROR_MESSAGE payloads: 0 errors, 0 tainted AddMessage/OnEvent calls
    for i = 1, 200 do
        state.FireEvent("UI_ERROR_MESSAGE", 50, MakeSecret("raid-secret-error-" .. i))
        state.FireEvent("UI_ERROR_MESSAGE", MakeSecret("raid-secret-type-" .. i), "Normal text")
    end
    assertEqual(#addedMessages, 0, "Secret UI_ERROR_MESSAGE payloads are never forwarded through tainted UIErrorsFrame:AddMessage")
    assertEqual(onEventCalls, 0, "UIErrorsFrame:OnEvent is never called from tainted DynamicSuite code")

    -- (b) Known non-secret combat spam is suppressed cleanly
    state.FireEvent("UI_ERROR_MESSAGE", 50, "Ability is not ready yet.")
    state.FireEvent("UI_ERROR_MESSAGE", 50, "Out of range.")
    assertEqual(#addedMessages, 0, "Known non-secret combat spam messages stay suppressed")

    -- (c) Non-secret, non-spam error is forwarded exactly ONCE (no DynamicFPS + DynamicPrep double-posting)
    state.FireEvent("UI_ERROR_MESSAGE", 99, "Your bags are full.")
    assertEqual(#addedMessages, 1, "Non-spam error forwarded exactly once without DynamicFPS/DynamicPrep double-posting")
    assertEqual(addedMessages[1], "Your bags are full.", "Forwarded error text matches")

    -- (d) Disabling DynamicPrep's text filter hands UIErrorsFrame back to Blizzard; DynamicFPS leaves UIErrorsFrame untouched
    env.DynamicPrepDB.errorFilterEnabled = false
    env.DynamicPrep:SyncErrorFilterState(false)
    assertTrue(env.UIErrorsFrame._events["UI_ERROR_MESSAGE"] == true, "UIErrorsFrame re-registers UI_ERROR_MESSAGE when DynamicPrep filter is disabled")
    addedMessages = {}
    state.FireEvent("UI_ERROR_MESSAGE", 50, MakeSecret("raid-secret-fps-only"))
    assertEqual(#addedMessages, 0, "DynamicFPS never forwards secret UI_ERROR_MESSAGE strings into UIErrorsFrame:AddMessage")
    state.FireEvent("UI_ERROR_MESSAGE", 99, "Target is too far away.")
    assertEqual(#addedMessages, 0, "DynamicFPS MUTE_SPEECH_ONLY never proxies UIErrorsFrame:AddMessage")

    -- (e) Static guards: no un-pcalled UIErrorsFrame:AddMessage or tainted uef.OnEvent; no UpdateVisibleLines hook on ChatFrame
    local function ReadSrc(p)
        local fh = assert(io.open(p, "rb"))
        local d = fh:read("*a")
        fh:close()
        return d
    end
    local fpsSrc = ReadSrc("DynamicSuite/Modules/DynamicFPS.lua")
    local prepSrc = ReadSrc("DynamicSuite/Modules/DynamicPrep.lua")
    local chatSrc = ReadSrc("DynamicSuite/Modules/DynamicChat.lua")
    assertEqual(fpsSrc:find("UIErrorsFrame:AddMessage(", 1, true), nil, "DynamicFPS must not call UIErrorsFrame:AddMessage un-pcalled")
    assertEqual(prepSrc:find('uef.OnEvent, uef, "UI_ERROR_MESSAGE"', 1, true), nil, "DynamicPrep must not call tainted UIErrorsFrame:OnEvent")
    assertEqual(chatSrc:find('"UpdateVisibleLines"', 1, true), nil, "DynamicChat must not hook ScrollingMessageFrameMixin UpdateVisibleLines")
end)

-- ============================================================================
-- T12: Raid & Chat Zero-Taint Hardening (ChatFrame1, EditBox, StaticPopupDialogs, DynamicFPS)
-- ============================================================================
RunTest("T12: Zero instance keys on ChatFrame1/EditBox, default typography no-op, StaticPopupDialogs clean, FPS/BossBanner safe", function()
    local env, state, MakeWidget = CreateBaseEnv()
    local sharedTbl = {}

    local gdm = MakeWidget("Frame", "GeneralDockManager", env.UIParent)
    gdm.DOCKED_CHAT_FRAMES = {}
    env.GeneralDockManager = gdm

    local cf1 = MakeWidget("ScrollingMessageFrame", "ChatFrame1", env.UIParent)
    cf1:Show()
    cf1.isDocked = 1
    cf1.isLocked = true
    cf1.FontStringContainer = MakeWidget("Frame", nil, cf1)
    cf1.GetID = function() return 1 end
    local setFadingCalls, setTimeVisibleCalls, setSpacingCalls, setFontCalls = 0, 0, 0, 0
    cf1.GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "OUTLINE" end
    cf1.SetFont = function() setFontCalls = setFontCalls + 1 end
    cf1.GetFading = function() return true end
    cf1.SetFading = function() setFadingCalls = setFadingCalls + 1 end
    cf1.GetTimeVisible = function() return 120 end
    cf1.SetTimeVisible = function() setTimeVisibleCalls = setTimeVisibleCalls + 1 end
    cf1.GetSpacing = function() return 0 end
    cf1.SetSpacing = function() setSpacingCalls = setSpacingCalls + 1 end
    table.insert(gdm.DOCKED_CHAT_FRAMES, cf1)
    env.SELECTED_DOCK_FRAME = cf1
    env.SELECTED_CHAT_FRAME = cf1

    local tab1 = MakeWidget("Button", "ChatFrame1Tab", gdm)
    tab1:Show()
    tab1.Text = tab1:CreateFontString()
    tab1.Text:SetText("General")

    local eb1 = MakeWidget("EditBox", "ChatFrame1EditBox", env.UIParent)
    eb1:Show()
    eb1.chatFrame = cf1

    -- Snapshot initial keys on cf1 and eb1 before loading DynamicChat
    local initCF1Keys, initEB1Keys = {}, {}
    for k in pairs(cf1) do initCF1Keys[k] = true end
    for k in pairs(eb1) do initEB1Keys[k] = true end

    local origAddMessage = cf1.AddMessage
    local origSetPoint = cf1.SetPoint
    local origEBSetPoint = eb1.SetPoint

    local staticPopupOnShowHooks = 0
    env.StaticPopup_OnShow = function() end
    env.StaticPopupMixin = { OnShow = function() end }
    env.StaticPopupDialogs = {
        DELETE_GOOD_ITEM = { OnShow = function() end },
        NON_TRADEABLE_ITEM = { OnShow = function() end },
    }
    local origDeleteDlgOnShow = env.StaticPopupDialogs.DELETE_GOOD_ITEM.OnShow
    local origDecorDlgOnShow = env.StaticPopupDialogs.NON_TRADEABLE_ITEM.OnShow

    env.DELETE_ITEM_CONFIRM_STRING = "DELETE"
    local delPopup = MakeWidget("Frame", "StaticPopup1", env.UIParent)
    delPopup:Show()
    delPopup.which = "DELETE_GOOD_ITEM"
    delPopup.editBox = MakeWidget("EditBox", "StaticPopup1EditBox", delPopup)
    delPopup.button1 = MakeWidget("Button", "StaticPopup1Button1", delPopup)
    delPopup.button1.enabled = false
    delPopup.button1.Enable = function(self) self.enabled = true end

    local uefUnregCalls = 0
    env.UIErrorsFrame = MakeWidget("Frame", "UIErrorsFrame", env.UIParent)
    env.UIErrorsFrame.UnregisterEvent = function() uefUnregCalls = uefUnregCalls + 1 end
    env.UIErrorsFrame.RegisterEvent = function() end

    local bannerHides = 0
    env.BossBanner = MakeWidget("Frame", "BossBanner", env.UIParent)
    env.BossBanner:Show()
    env.BossBanner.Hide = function() bannerHides = bannerHides + 1 end

    env.DynamicChatDB = { enableSleekChatSkin = true, chatFontKey = "BLIZZ_FRIZQT", chatFontSize = 12, chatFontOutline = "OUTLINE" }
    env.DynamicFPSDB = { enabled = true, declutterAudioMode = "MUTE_ALL" }

    LoadChunk(CORE_PATH, env, "DynamicSuite", sharedTbl)
    LoadChunk(CHAT_PATH, env, "DynamicSuite", sharedTbl)
    LoadChunk("DynamicSuite/Modules/DynamicBags.lua", env, "DynamicSuite", sharedTbl)
    LoadChunk("DynamicSuite/Modules/DynamicFPS.lua", env, "DynamicSuite", sharedTbl)

    state.FireEvent("ADDON_LOADED", "DynamicSuite")
    state.FireEvent("PLAYER_LOGIN")
    state.FireEvent("PLAYER_ENTERING_WORLD", true, false)

    -- 1. Zero instance hooks or Lua keys written onto ChatFrame1 / ChatFrame1EditBox
    assertEqual(cf1.AddMessage, origAddMessage, "ChatFrame1.AddMessage must remain untouched")
    assertEqual(cf1.SetPoint, origSetPoint, "ChatFrame1.SetPoint must remain untouched")
    assertEqual(eb1.SetPoint, origEBSetPoint, "ChatFrame1EditBox.SetPoint must remain untouched")
    for k in pairs(cf1) do
        assertTrue(initCF1Keys[k] == true, "No new Lua key written onto ChatFrame1: " .. tostring(k))
    end
    for k in pairs(eb1) do
        assertTrue(initEB1Keys[k] == true, "No new Lua key written onto ChatFrame1EditBox: " .. tostring(k))
    end

    -- 2. Default typography skips SetFading, SetTimeVisible, SetSpacing, and matching SetFont
    assertEqual(setFadingCalls, 0, "Default ApplyChatFrameTypography skips SetFading on ChatFrame1")
    assertEqual(setTimeVisibleCalls, 0, "Default ApplyChatFrameTypography skips SetTimeVisible on ChatFrame1")
    assertEqual(setSpacingCalls, 0, "Default ApplyChatFrameTypography skips SetSpacing on ChatFrame1")
    assertEqual(setFontCalls, 0, "ApplyChatFrameTypography skips SetFont when font already matches")

    -- 3. DynamicBags does not mutate StaticPopupDialogs, and fills DELETE_GOOD_ITEM via StaticPopup_OnShow
    assertEqual(env.StaticPopupDialogs.DELETE_GOOD_ITEM.OnShow, origDeleteDlgOnShow, "StaticPopupDialogs.DELETE_GOOD_ITEM.OnShow untouched")
    assertEqual(env.StaticPopupDialogs.NON_TRADEABLE_ITEM.OnShow, origDecorDlgOnShow, "StaticPopupDialogs.NON_TRADEABLE_ITEM.OnShow untouched")
    env.StaticPopup_OnShow(delPopup)
    assertEqual(delPopup.editBox:GetText(), "DELETE", "StaticPopup_OnShow auto-fills DELETE_GOOD_ITEM")
    assertEqual(delPopup.button1.enabled, true, "StaticPopup_OnShow enables button1 for DELETE_GOOD_ITEM")

    -- 4. DynamicFPS leaves UIErrorsFrame untouched and BossBanner hook is combat-safe
    assertEqual(uefUnregCalls, 0, "DynamicFPS never calls UIErrorsFrame:UnregisterEvent")
    state.inCombat = true
    env.BossBanner:GetScript("OnShow")(env.BossBanner)
    assertEqual(bannerHides, 0, "BossBanner OnShow does not hide during InCombatLockdown")
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
