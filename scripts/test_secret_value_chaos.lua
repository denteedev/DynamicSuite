-- ============================================================================
-- Headless Lua 5.1 Chaos Fuzz Harness: Secret Values & Combat Lockdown
-- Patch 12.1.7 Pre-Launch Stress Test across DynamicSuite (all 15 Lua files)
-- and standalone DynamicMarker.
--
-- Pillars:
--   1. Hostile Secret-Value Proxies (newproxy userdata + wrapped type/string/
--      math/table/tostring/tonumber/pairs/ipairs/next) where issecretvalue() ==
--      true, canaccessvalue() == false, and any unguarded op throws immediately.
--   2. Event Fuzzing (OOC + In Combat / Encounter / M+ Active) across every
--      registered OnEvent handler with:
--        (a) all-nil args
--        (b) hostile secret-value proxies in every argument slot
--        (c) Patch 12.1.7 obfuscated GUIDs + secret UnitGUID returns
--   3. Hook & Tooltip Fuzzing across every hooksecurefunc, EventRegistry,
--      and TooltipDataProcessor.AddTooltipPostCall callback with hostile
--      secret args, nil targets, and forbidden tooltips (OOC + In Combat).
--   4. Combat-Lockdown Violation Trap catching protected mutators on
--      Blizzard-owned or SecureActionButtonTemplate/SecureHandler frames
--      (even when wrapped inside pcall).
--
-- Pure ASCII Only. Read-only against addon source files.
-- ============================================================================

local SUITE_FILES = {
    "DynamicSuite/DynamicSuite_Core.lua",
    "DynamicSuite/DynamicSuite_UI.lua",
    "DynamicSuite/Modules/DynamicLoad.lua",
    "DynamicSuite/Modules/DynamicTalent.lua",
    "DynamicSuite/Modules/DynamicPrep.lua",
    "DynamicSuite/Modules/DynamicMarker.lua",
    "DynamicSuite/Modules/DynamicCursor.lua",
    "DynamicSuite/Modules/DynamicZoom.lua",
    "DynamicSuite/Modules/DynamicFPS.lua",
    "DynamicSuite/Modules/DynamicGroup.lua",
    "DynamicSuite/Modules/DynamicBags.lua",
    "DynamicSuite/Modules/DynamicChat.lua",
    "DynamicSuite/Modules/DynamicMail.lua",
    "DynamicSuite/Modules/DynamicVault.lua",
    "DynamicSuite/Modules/DynamicDialogue.lua",
}

local STANDALONE_MARKER_FILES = {
    "DynamicSuite/Modules/DynamicMarker.lua",
}

local OBFUSCATED_GUIDS = {
    "Creature-0-0-0-0-215012-0000000000",
    "Vehicle-0-0-0-0-98765-0000000000",
    "Pet-0-0-0-0-54321-0000000000",
    "GameObject-0-0-0-0-77777-0000000000",
    "Creature-0-????-????-????-123456-0000XXXXXX",
}

-- Capture pristine host Lua functions before creating sandbox wrappers
-- Match WoW Retail Lua 5.1 string.trim extension so s:trim() works as in-game
if not string.trim then
    string.trim = function(s)
        if s == nil then return "" end
        return (tostring(s):gsub("^%s+", ""):gsub("%s+$", ""))
    end
end

local RAW_TYPE     = type
local RAW_TOSTRING = tostring
local RAW_TONUMBER = tonumber
local RAW_PAIRS    = pairs
local RAW_IPAIRS   = ipairs
local RAW_NEXT     = next
local RAW_STRING   = string
local RAW_TABLE    = table
local RAW_MATH     = math
local RAW_SELECT   = select
local RAW_UNPACK   = unpack
local RAW_PCALL    = pcall
local RAW_XPCALL   = xpcall
local RAW_ERROR    = error
local RAW_GETINFO  = debug and debug.getinfo
local RAW_TRACE    = debug and debug.traceback

-- Global secret proxy registry (weak keys)
local SECRET_META = setmetatable({}, { __mode = "k" })

local function IsHostileSecret(v)
    return v ~= nil and SECRET_META[v] ~= nil
end

local function MakeHostileSecret(kind, tag)
    local k = kind or "string"
    local t = tag or ("secret_" .. k)
    local p = newproxy(true)
    local mt = getmetatable(p)
    local function bomb(op)
        return function()
            RAW_ERROR("HOSTILE_SECRET_ERROR: unguarded " .. op .. " on secret " .. k .. " (" .. t .. ")", 2)
        end
    end
    mt.__tostring = bomb("tostring")
    mt.__concat   = bomb("concat(..)")
    mt.__len      = bomb("len(#)")
    mt.__lt       = bomb("compare(<)")
    mt.__le       = bomb("compare(<=)")
    mt.__add      = bomb("arith(+)")
    mt.__sub      = bomb("arith(-)")
    mt.__mul      = bomb("arith(*)")
    mt.__div      = bomb("arith(/)")
    mt.__mod      = bomb("arith(%)")
    mt.__pow      = bomb("arith(^)")
    mt.__unm      = bomb("arith(unm)")
    mt.__index    = bomb("index")
    mt.__newindex = bomb("newindex")
    mt.__call     = bomb("call")
    SECRET_META[p] = { kind = k, tag = t }
    return p
end

local function SafeDescribe(v)
    if v == nil then return "nil" end
    if IsHostileSecret(v) then
        local m = SECRET_META[v]
        return "<SECRET:" .. m.kind .. ":" .. m.tag .. ">"
    end
    local ok, s = RAW_PCALL(RAW_TOSTRING, v)
    return ok and s or ("<" .. RAW_TYPE(v) .. ">")
end

local function FnOrigin(fn)
    if RAW_TYPE(fn) ~= "function" or not RAW_GETINFO then
        return "unknown:0"
    end
    local info = RAW_GETINFO(fn, "Sl")
    if not info then return "unknown:0" end
    local src = info.short_src or info.source or "unknown"
    src = src:gsub("^@", ""):gsub("\\", "/")
    return src .. ":" .. RAW_TOSTRING(info.linedefined or 0)
end

local function CheckArgsForSecret(fnName, ...)
    local n = RAW_SELECT("#", ...)
    for i = 1, n do
        local v = RAW_SELECT(i, ...)
        if IsHostileSecret(v) then
            local m = SECRET_META[v]
            RAW_ERROR("HOSTILE_SECRET_ERROR: unguarded " .. fnName .. "() arg#" .. i .. " on secret " .. m.kind .. " (" .. m.tag .. ")", 3)
        end
    end
end

local function BuildChaosEnv(modeLabel, isStandaloneMarker)
    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env

    local state = {
        mode = modeLabel,
        now = 600.0,
        epoch = 1796112000, -- 01/12/2026
        inCombat = false,
        inEncounter = false,
        inChallenge = false,
        inRaid = true,
        inGroup = true,
        inInstance = true,
        instType = "raid",
        diffID = 16,
        hostileApiReturns = false,
        trapCombatLockdown = false,
        currentTrigger = "init",
        frames = {},
        eventFrames = {},
        hooks = {},
        registryCallbacks = {},
        tooltipPostCalls = {},
        timers = {},
        errors = {},
        combatViolations = {},
        secretUiErrors = {},
    }

    local S_STR  = MakeHostileSecret("string",  "arg_str")
    local S_NUM  = MakeHostileSecret("number",  "arg_num")
    local S_BOOL = MakeHostileSecret("boolean", "arg_bool")
    local S_TBL  = MakeHostileSecret("table",   "arg_tbl")
    local S_GUID = MakeHostileSecret("string",  "secret_guid")
    state.secrets = { str = S_STR, num = S_NUM, bool = S_BOOL, tbl = S_TBL, guid = S_GUID }

    -- Hostile Lua standard library wrappers inside the addon environment
    env.issecretvalue = function(v)
        return IsHostileSecret(v)
    end
    env.canaccessvalue = function(v)
        return not IsHostileSecret(v)
    end
    env.type = function(v)
        if IsHostileSecret(v) then
            return SECRET_META[v].kind
        end
        return RAW_TYPE(v)
    end
    env.tostring = function(v)
        if IsHostileSecret(v) then
            local m = SECRET_META[v]
            RAW_ERROR("HOSTILE_SECRET_ERROR: unguarded tostring() on secret " .. m.kind .. " (" .. m.tag .. ")", 2)
        end
        return RAW_TOSTRING(v)
    end
    env.tonumber = function(v, base)
        if IsHostileSecret(v) or IsHostileSecret(base) then
            RAW_ERROR("HOSTILE_SECRET_ERROR: unguarded tonumber() on secret value", 2)
        end
        return RAW_TONUMBER(v, base)
    end
    env.pairs = function(t)
        if IsHostileSecret(t) then
            RAW_ERROR("HOSTILE_SECRET_ERROR: unguarded pairs() on secret value", 2)
        end
        return RAW_PAIRS(t)
    end
    env.ipairs = function(t)
        if IsHostileSecret(t) then
            RAW_ERROR("HOSTILE_SECRET_ERROR: unguarded ipairs() on secret value", 2)
        end
        return RAW_IPAIRS(t)
    end
    env.next = function(t, k)
        if IsHostileSecret(t) or IsHostileSecret(k) then
            RAW_ERROR("HOSTILE_SECRET_ERROR: unguarded next() on secret value", 2)
        end
        return RAW_NEXT(t, k)
    end

    -- Wrapped string library
    local wstring = {}
    for k, v in RAW_PAIRS(RAW_STRING) do
        if RAW_TYPE(v) == "function" then
            wstring[k] = function(...)
                CheckArgsForSecret("string." .. k, ...)
                return v(...)
            end
        else
            wstring[k] = v
        end
    end
    env.string = wstring

    -- Wrapped math library
    local wmath = {}
    for k, v in RAW_PAIRS(RAW_MATH) do
        if RAW_TYPE(v) == "function" then
            wmath[k] = function(...)
                CheckArgsForSecret("math." .. k, ...)
                return v(...)
            end
        else
            wmath[k] = v
        end
    end
    env.math = wmath

    -- Wrapped table library
    local wtable = {}
    for k, v in RAW_PAIRS(RAW_TABLE) do
        if RAW_TYPE(v) == "function" then
            wtable[k] = function(...)
                if k == "concat" or k == "sort" or k == "maxn" then
                    CheckArgsForSecret("table." .. k, ...)
                else
                    local first = RAW_SELECT(1, ...)
                    if IsHostileSecret(first) then
                        RAW_ERROR("HOSTILE_SECRET_ERROR: unguarded table." .. k .. "() on secret table", 2)
                    end
                end
                return v(...)
            end
        else
            wtable[k] = v
        end
    end
    env.table = wtable

    -- WoW string/table helpers
    env.strtrim = function(s)
        CheckArgsForSecret("strtrim", s)
        return (RAW_TOSTRING(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
    end
    env.strsplit = function(sep, str)
        CheckArgsForSecret("strsplit", sep, str)
        local out = {}
        for part in RAW_STRING.gmatch(RAW_TOSTRING(str or ""), "([^" .. RAW_TOSTRING(sep) .. "]+)") do
            out[#out + 1] = part
        end
        return RAW_UNPACK(out)
    end
    env.strlower = function(s) CheckArgsForSecret("strlower", s); return RAW_STRING.lower(s) end
    env.strupper = function(s) CheckArgsForSecret("strupper", s); return RAW_STRING.upper(s) end
    env.strlen   = function(s) CheckArgsForSecret("strlen", s);   return RAW_STRING.len(s) end
    env.strsub   = function(...) CheckArgsForSecret("strsub", ...); return RAW_STRING.sub(...) end
    env.strfind  = function(...) CheckArgsForSecret("strfind", ...); return RAW_STRING.find(...) end
    env.strmatch = function(...) CheckArgsForSecret("strmatch", ...); return RAW_STRING.match(...) end
    env.gsub     = function(...) CheckArgsForSecret("gsub", ...); return RAW_STRING.gsub(...) end
    env.format   = function(...) CheckArgsForSecret("format", ...); return RAW_STRING.format(...) end
    env.wipe = function(t)
        if IsHostileSecret(t) then
            RAW_ERROR("HOSTILE_SECRET_ERROR: unguarded wipe() on secret value", 2)
        end
        if RAW_TYPE(t) == "table" then
            for k in RAW_PAIRS(t) do t[k] = nil end
        end
        return t
    end
    env.tinsert = wtable.insert
    env.tremove = wtable.remove
    env.tContains = function(tbl, item)
        if IsHostileSecret(tbl) or RAW_TYPE(tbl) ~= "table" then return false end
        for _, v in RAW_IPAIRS(tbl) do
            if v == item then return true end
        end
        return false
    end
    env.CopyTable = function(src)
        if IsHostileSecret(src) then
            RAW_ERROR("HOSTILE_SECRET_ERROR: unguarded CopyTable() on secret value", 2)
        end
        if RAW_TYPE(src) ~= "table" then return src end
        local dst = {}
        for k, v in RAW_PAIRS(src) do dst[k] = env.CopyTable(v) end
        return dst
    end
    env.Mixin = function(object, ...)
        for i = 1, RAW_SELECT("#", ...) do
            local mixin = RAW_SELECT(i, ...)
            if RAW_TYPE(mixin) == "table" then
                for k, v in RAW_PAIRS(mixin) do object[k] = v end
            end
        end
        return object
    end
    env.bit = {
        band = function(a, b)
            CheckArgsForSecret("bit.band", a, b)
            local res, bitval = 0, 1
            a, b = RAW_TONUMBER(a) or 0, RAW_TONUMBER(b) or 0
            while a > 0 and b > 0 do
                if (a % 2 == 1) and (b % 2 == 1) then res = res + bitval end
                a = RAW_MATH.floor(a / 2); b = RAW_MATH.floor(b / 2); bitval = bitval * 2
            end
            return res
        end,
        bor = function(a, b)
            CheckArgsForSecret("bit.bor", a, b)
            local res, bitval = 0, 1
            a, b = RAW_TONUMBER(a) or 0, RAW_TONUMBER(b) or 0
            while a > 0 or b > 0 do
                if (a % 2 == 1) or (b % 2 == 1) then res = res + bitval end
                a = RAW_MATH.floor(a / 2); b = RAW_MATH.floor(b / 2); bitval = bitval * 2
            end
            return res
        end,
    }

    -- Combat-lockdown violation recorder
    local function RecordCombatViolation(frameName, ownerKind, methodName)
        if not (state.inCombat and state.trapCombatLockdown) then return end
        local tb = RAW_TRACE and RAW_TRACE("", 3) or ""
        local culprit = "unknown"
        for line in tb:gmatch("[^\r\n]+") do
            local file, ln = line:match("(DynamicSuite[^:]*%.lua):(%d+)")
            if file and ln then
                culprit = file .. ":" .. ln
                break
            end
        end
        RAW_TABLE.insert(state.combatViolations, {
            trigger   = state.currentTrigger,
            frame     = frameName or "<unnamed>",
            ownerKind = ownerKind,
            method    = methodName,
            culprit   = culprit,
            trace     = tb,
        })
    end

    -- Frame factory with protected-frame combat trap
    local function MakeWidget(wType, name, parent, template, isBlizzOwned)
        local isSecure = (RAW_TYPE(template) == "string") and (
            template:find("SecureActionButtonTemplate", 1, true) ~= nil or
            template:find("SecureHandler", 1, true) ~= nil
        )
        local isProtected = (isBlizzOwned == true) or (isSecure == true)
        local ownerKind = isSecure and "SecureTemplate" or (isBlizzOwned and "BlizzardFrame" or "AddonFrame")
        if isBlizzOwned and (name == "GameTooltip" or name == "ItemRefTooltip") then
            ownerKind = "BlizzardTooltip"
        end

        local w = {
            _type = wType or "Frame",
            _name = name,
            _parent = parent,
            _template = template,
            _isBlizzOwned = isBlizzOwned == true,
            _isSecure = isSecure == true,
            _isProtected = isProtected,
            _ownerKind = ownerKind,
            _shown = (name == "UIParent" or name == "ChatFrame1" or name == "ChatFrame1Tab" or name == "ChatFrame1EditBox"),
            _alpha = 1.0,
            _scale = 1.0,
            _width = (name == "UIParent" and 1920) or 420,
            _height = (name == "UIParent" and 1080) or 220,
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
            _id = 0,
            _clamped = false,
            _minVal = 0,
            _maxVal = 100,
            _val = 0,
            _checked = false,
            _enabled = true,
            _scroll = 0,
            _scrollRange = 0,
            _messages = {},
            isLocked = false,
            isDocked = (name == "ChatFrame1") and 1 or nil,
            messageTypeList = { "SAY", "YELL", "PARTY", "RAID", "GUILD", "WHISPER" },
        }

        if RAW_TYPE(name) == "string" and name ~= "" then
            env[name] = w
        end
        if RAW_TYPE(parent) == "table" and RAW_TYPE(parent._children) == "table" then
            RAW_TABLE.insert(parent._children, w)
        end
        RAW_TABLE.insert(state.frames, w)

        local function GuardMutator(selfRef, methodName)
            if selfRef._isProtected and selfRef._ownerKind ~= "BlizzardTooltip" then
                RecordCombatViolation(selfRef._name or selfRef._type, selfRef._ownerKind, methodName)
            end
        end

        function w:GetName() return self._name end
        function w:GetObjectType() return self._type end
        function w:IsObjectType(t) return self._type == t or t == "Frame" or t == "Region" end
        function w:GetID() return self._id or 0 end
        function w:SetID(id) self._id = id or 0 end
        function w:SetParent(p) GuardMutator(self, "SetParent"); self._parent = p end
        function w:GetParent() return self._parent or env.UIParent end
        function w:GetChildren() return RAW_UNPACK(self._children) end
        function w:GetRegions() return RAW_UNPACK(self._regions) end
        function w:GetNumChildren() return #self._children end
        function w:GetNumRegions() return #self._regions end
        function w:Show()
            GuardMutator(self, "Show")
            self._shown = true
            if RAW_TYPE(self._scripts.OnShow) == "function" then
                RAW_PCALL(self._scripts.OnShow, self)
            end
        end
        function w:Hide()
            GuardMutator(self, "Hide")
            self._shown = false
            if RAW_TYPE(self._scripts.OnHide) == "function" then
                RAW_PCALL(self._scripts.OnHide, self)
            end
        end
        function w:SetShown(b)
            GuardMutator(self, "SetShown")
            if b then self:Show() else self:Hide() end
        end
        function w:IsShown() return self._shown == true end
        function w:IsVisible()
            if not self._shown then return false end
            local p = self._parent
            local guard = 0
            while p and p ~= self and guard < 16 do
                guard = guard + 1
                if p._shown == false then return false end
                p = p._parent
            end
            return true
        end
        function w:IsForbidden() return self._forbidden == true end
        function w:IsProtected() return self._isProtected == true, self._isProtected == true end
        function w:SetAlpha(a) self._alpha = a or 1.0 end
        function w:GetAlpha() return self._alpha end
        function w:GetEffectiveAlpha() return self._alpha end
        function w:SetScale(s) GuardMutator(self, "SetScale"); self._scale = s or 1.0 end
        function w:GetScale() return self._scale end
        function w:GetEffectiveScale() return self._scale end
        function w:SetSize(ww, hh) GuardMutator(self, "SetSize"); self._width = ww; self._height = hh end
        function w:SetWidth(ww) GuardMutator(self, "SetWidth"); self._width = ww end
        function w:SetHeight(hh) GuardMutator(self, "SetHeight"); self._height = hh end
        function w:GetWidth() return self._width end
        function w:GetHeight() return self._height end
        function w:GetSize() return self._width, self._height end
        function w:GetLeft() return 50 end
        function w:GetBottom() return 50 end
        function w:GetRight() return 50 + (self._width or 100) end
        function w:GetTop() return 50 + (self._height or 30) end
        function w:GetCenter() return 50 + (self._width or 100) * 0.5, 50 + (self._height or 30) * 0.5 end
        function w:GetRect() return 50, 50, self._width or 100, self._height or 30 end
        function w:SetFrameStrata(s) self._strata = s end
        function w:GetFrameStrata() return self._strata end
        function w:SetFrameLevel(l) self._level = l end
        function w:GetFrameLevel() return self._level end
        function w:ClearAllPoints() GuardMutator(self, "ClearAllPoints"); self._points = {} end
        function w:SetPoint(pt, relTo, relPt, x, y)
            GuardMutator(self, "SetPoint")
            if RAW_TYPE(relTo) == "number" then y = relPt; x = relTo; relPt = pt; relTo = env.UIParent end
            RAW_TABLE.insert(self._points, { pt, relTo or env.UIParent, relPt or pt, RAW_TONUMBER(x) or 0, RAW_TONUMBER(y) or 0 })
        end
        function w:SetAllPoints(p) GuardMutator(self, "SetAllPoints"); self._points = { { "ALL", p, "ALL", 0, 0 } } end
        function w:GetNumPoints() return #self._points end
        function w:GetPoint(i) local p = self._points[i or 1]; if not p then return nil end; return p[1], p[2], p[3], p[4], p[5] end
        function w:SetClampedToScreen(v) self._clamped = v and true or false end
        function w:IsClampedToScreen() return self._clamped end
        function w:SetClampRectInsets() end
        function w:SetClipsChildren() end
        function w:SetToplevel() end
        function w:SetMovable() end
        function w:IsMovable() return true end
        function w:SetResizable() end
        function w:SetResizeBounds() end
        function w:SetMinResize() end
        function w:SetMaxResize() end
        function w:SetUserPlaced() end
        function w:IsUserPlaced() return true end
        function w:SetIgnoreParentAlpha() end
        function w:SetIgnoreParentScale() end
        function w:EnableMouse() end
        function w:IsMouseEnabled() return true end
        function w:EnableMouseWheel() end
        function w:EnableKeyboard() end
        function w:SetMouseClickEnabled() end
        function w:SetMouseMotionEnabled() end
        function w:SetPassThroughButtons() end
        function w:RegisterForDrag() end
        function w:RegisterForClicks() end
        function w:SetHitRectInsets() end
        function w:SetPropagateKeyboardInput() end
        function w:StartMoving() end
        function w:StartSizing() end
        function w:StopMovingOrSizing() end
        function w:Raise() end
        function w:Lower() end
        function w:IsMouseOver() return false end
        function w:SetBackdrop() end
        function w:SetBackdropColor() end
        function w:SetBackdropBorderColor() end
        function w:GetBackdropColor() return 0, 0, 0, 1 end
        function w:GetBackdropBorderColor() return 1, 1, 1, 1 end
        function w:SetAttribute(k, v) GuardMutator(self, "SetAttribute"); self._attrs[k] = v end
        function w:GetAttribute(k) return self._attrs[k] end
        function w:SetFrameRef() end
        function w:Execute() end
        function w:WrapScript() end
        function w:UnwrapScript() end
        function w:SetFocus() self._hasFocus = true end
        function w:ClearFocus() self._hasFocus = false end
        function w:HasFocus() return self._hasFocus == true end
        function w:SetAutoFocus() end
        function w:SetMultiLine() end
        function w:SetMaxLetters() end
        function w:SetNumeric() end
        function w:SetTextInsets() end
        function w:SetCursorPosition() end
        function w:GetCursorPosition() return 0 end
        function w:HighlightText() end
        function w:SetAltArrowKeyMode() end
        function w:GetAltArrowKeyMode() return true end
        function w:SetText(t)
            if IsHostileSecret(t) then self._text = t; return end
            self._text = RAW_TOSTRING(t or "")
        end
        function w:GetText() return self._text end
        function w:SetFormattedText(fmt, ...)
            CheckArgsForSecret("SetFormattedText", fmt, ...)
            self._text = RAW_STRING.format(fmt, ...)
        end
        function w:SetFont() return true end
        function w:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
        function w:SetFontObject() end
        function w:GetFontObject() return nil end
        function w:SetShadowColor() end
        function w:SetShadowOffset() end
        function w:SetTextColor() end
        function w:GetTextColor() return 1, 1, 1, 1 end
        function w:SetJustifyH() end
        function w:SetJustifyV() end
        function w:SetWordWrap() end
        function w:SetNonSpaceWrap() end
        function w:SetMaxLines() end
        function w:GetMaxLines() return 128 end
        function w:SetSpacing() end
        function w:GetSpacing() return 0 end
        function w:SetFading() end
        function w:GetFading() return true end
        function w:SetTimeVisible() end
        function w:GetTimeVisible() return 120 end
        function w:SetFadeDuration() end
        function w:SetInsertMode() end
        function w:SetHyperlinksEnabled() end
        function w:SetIndentedWordWrap() end
        function w:SetDrawEdge() end
        function w:SetDrawBling() end
        function w:SetDrawSwipe() end
        function w:SetHideCountdownNumbers() end
        function w:SetSwipeTexture() end
        function w:SetSwipeColor() end
        function w:SetReverse() end
        function w:SetCooldown() end
        function w:Clear() end
        function w:SetScrollChild(c) self._scrollChild = c end
        function w:GetScrollChild() return self._scrollChild end
        function w:SetVerticalScroll(v) self._scroll = v or 0 end
        function w:GetVerticalScroll() return self._scroll or 0 end
        function w:GetVerticalScrollRange() return self._scrollRange or 0 end
        function w:UpdateScrollChildRect() end
        function w:ScrollUp() end
        function w:ScrollDown() end
        function w:ScrollToBottom() end
        function w:ScrollToTop() end
        function w:PageUp() end
        function w:PageDown() end
        function w:AtBottom() return true end
        function w:GetScrollOffset() return 0 end
        function w:SetScrollOffset() end
        function w:GetNumMessages() return #self._messages end
        function w:GetMessageInfo(idx)
            local m = self._messages[idx]
            if not m then return nil end
            return m.text, m.r, m.g, m.b
        end
        function w:AddMessage(msg, r, g, b)
            if self._name == "UIErrorsFrame" and IsHostileSecret(msg) then
                RAW_TABLE.insert(state.secretUiErrors, {
                    trigger = state.currentTrigger,
                    trace = RAW_TRACE and RAW_TRACE("", 2) or "",
                })
                RAW_ERROR("HOSTILE_SECRET_ERROR: secret value passed to UIErrorsFrame:AddMessage", 2)
            end
            RAW_TABLE.insert(self._messages, { text = msg, r = r or 1, g = g or 1, b = b or 1 })
        end
        function w:SetMinMaxValues(mn, mx) self._minVal = mn or 0; self._maxVal = mx or 100 end
        function w:GetMinMaxValues() return self._minVal, self._maxVal end
        function w:SetValue(v) self._val = v or 0 end
        function w:GetValue() return self._val end
        function w:SetValueStep() end
        function w:SetObeyStepOnDrag() end
        function w:SetOrientation() end
        function w:SetStatusBarTexture() end
        function w:SetStatusBarColor() end
        function w:SetThumbTexture() end
        function w:SetChecked(b) self._checked = b and true or false end
        function w:GetChecked() return self._checked end
        function w:Enable() self._enabled = true end
        function w:Disable() self._enabled = false end
        function w:SetEnabled(b) self._enabled = b and true or false end
        function w:IsEnabled() return self._enabled end
        function w:Click() end
        function w:SetNormalFontObject() end
        function w:SetHighlightFontObject() end
        function w:SetDisabledFontObject() end
        function w:SetHighlightTexture() end
        function w:SetNormalTexture() end
        function w:SetPushedTexture() end
        function w:SetDisabledTexture() end
        function w:SetCheckedTexture() end
        function w:GetNormalTexture() return nil end
        function w:GetHighlightTexture() return nil end
        function w:GetPushedTexture() return nil end
        function w:GetFontString() return nil end
        function w:GetStringWidth() return RAW_TYPE(self._text) == "string" and (#self._text * 6) or 0 end
        function w:GetUnboundedStringWidth() return self:GetStringWidth() end
        function w:GetStringHeight() return 14 end
        function w:SetTexture() end
        function w:GetTexture() return 134400 end
        function w:SetColorTexture() end
        function w:SetAtlas() end
        function w:GetAtlas() return nil end
        function w:SetTexCoord() end
        function w:SetVertexColor() end
        function w:SetBlendMode() end
        function w:SetDesaturated() end
        function w:SetRotation() end
        function w:SetGradient() end
        function w:SetDrawLayer() end
        function w:SetSubLevel() end
        function w:SetMask() end
        function w:AddMaskTexture() end
        function w:SetStartPoint() end
        function w:SetEndPoint() end
        function w:SetThickness() end
        function w:SetOwner(owner, anchor)
            GuardMutator(self, "SetOwner")
            self._owner = owner
            self._anchor = anchor
        end
        function w:GetOwner() return self._owner end
        function w:IsOwned(o) return self._owner == o end
        function w:SetHyperlink() end
        function w:SetBagItem() end
        function w:SetInventoryItem() end
        function w:SetSpellByID() end
        function w:SetItemByID() end
        function w:AddLine() end
        function w:AddDoubleLine() end
        function w:ClearLines() end
        function w:NumLines() return 0 end

        function w:CreateTexture(tName, layer)
            local tex = MakeWidget("Texture", tName, self, nil, false)
            RAW_TABLE.insert(self._regions, tex)
            return tex
        end
        function w:CreateMaskTexture(tName, layer)
            local tex = MakeWidget("MaskTexture", tName, self, nil, false)
            RAW_TABLE.insert(self._regions, tex)
            return tex
        end
        function w:CreateLine(lName, layer)
            local ln = MakeWidget("Line", lName, self, nil, false)
            RAW_TABLE.insert(self._regions, ln)
            return ln
        end
        function w:CreateFontString(fsName, layer, inherits)
            local fs = MakeWidget("FontString", fsName, self, nil, false)
            RAW_TABLE.insert(self._regions, fs)
            return fs
        end
        function w:CreateAnimationGroup()
            local ag = { _playing = false, _paused = false, _scripts = {} }
            function ag:CreateAnimation()
                local a = {}
                function a:SetDuration() end
                function a:SetOrder() end
                function a:SetFromAlpha() end
                function a:SetToAlpha() end
                function a:SetSmoothing() end
                function a:SetStartDelay() end
                function a:SetEndDelay() end
                function a:SetOffset() end
                function a:SetDegrees() end
                return a
            end
            function ag:SetScript(ev, fn) self._scripts[ev] = fn end
            function ag:Play() self._playing = true; self._paused = false end
            function ag:Pause() self._paused = true end
            function ag:Stop() self._playing = false; self._paused = false end
            function ag:IsPlaying() return self._playing end
            function ag:SetLooping() end
            return ag
        end

        function w:SetScript(ev, fn)
            self._scripts[ev] = fn
            if ev == "OnEvent" and RAW_TYPE(fn) == "function" then
                self._onEventOrigin = FnOrigin(fn)
                if not self._trackedEventFrame then
                    self._trackedEventFrame = true
                    RAW_TABLE.insert(state.eventFrames, self)
                end
            end
        end
        function w:GetScript(ev) return self._scripts[ev] end
        function w:HasScript(ev) return ev ~= "OnCooldownDone" end
        function w:HookScript(ev, fn)
            local prev = self._scripts[ev]
            local origin = FnOrigin(fn)
            self._scripts[ev] = function(...)
                if prev then prev(...) end
                fn(...)
            end
            if ev == "OnEvent" and RAW_TYPE(fn) == "function" then
                self._onEventOrigin = origin
                if not self._trackedEventFrame then
                    self._trackedEventFrame = true
                    RAW_TABLE.insert(state.eventFrames, self)
                end
            end
        end
        function w:RegisterEvent(ev)
            if RAW_TYPE(ev) == "string" then
                self._events[ev] = true
            end
        end
        function w:RegisterUnitEvent(ev)
            if RAW_TYPE(ev) == "string" then
                self._events[ev] = true
            end
        end
        function w:RegisterAllEvents()
            self._allEvents = true
        end
        function w:UnregisterEvent(ev)
            if RAW_TYPE(ev) == "string" then
                self._events[ev] = nil
            end
        end
        function w:UnregisterAllEvents()
            self._events = {}
            self._allEvents = false
        end
        function w:IsEventRegistered(ev)
            return self._events[ev] == true or self._allEvents == true
        end

        return w
    end

    env.CreateFrame = function(fType, name, parent, template)
        return MakeWidget(fType, name, parent, template, false)
    end
    env.CreateFont = function(name)
        return MakeWidget("Font", name, nil, nil, false)
    end

    -- Core Blizzard-owned frames (marked protected)
    env.UIParent = MakeWidget("Frame", "UIParent", nil, nil, true)
    env.WorldFrame = MakeWidget("Frame", "WorldFrame", nil, nil, true)
    env.GameTooltip = MakeWidget("GameTooltip", "GameTooltip", env.UIParent, nil, true)
    env.ItemRefTooltip = MakeWidget("GameTooltip", "ItemRefTooltip", env.UIParent, nil, true)
    env.UIErrorsFrame = MakeWidget("MessageFrame", "UIErrorsFrame", env.UIParent, nil, true)
    env.BossBanner = MakeWidget("Frame", "BossBanner", env.UIParent, nil, true)
    env.SettingsPanel = MakeWidget("Frame", "SettingsPanel", env.UIParent, nil, true)
    env.GameMenuFrame = MakeWidget("Frame", "GameMenuFrame", env.UIParent, nil, true)
    env.BankFrame = MakeWidget("Frame", "BankFrame", env.UIParent, nil, true)
    env.GuildBankFrame = MakeWidget("Frame", "GuildBankFrame", env.UIParent, nil, true)
    env.ContainerFrameCombinedBags = MakeWidget("Frame", "ContainerFrameCombinedBags", env.UIParent, nil, true)
    for i = 1, 6 do
        MakeWidget("Frame", "ContainerFrame" .. i, env.UIParent, nil, true)
    end
    env.MailFrame = MakeWidget("Frame", "MailFrame", env.UIParent, nil, true)
    env.SendMailFrame = MakeWidget("Frame", "SendMailFrame", env.MailFrame, nil, true)
    env.InboxFrame = MakeWidget("Frame", "InboxFrame", env.MailFrame, nil, true)
    env.OpenMailFrame = MakeWidget("Frame", "OpenMailFrame", env.MailFrame, nil, true)
    env.QuestFrame = MakeWidget("Frame", "QuestFrame", env.UIParent, nil, true)
    env.QuestFrameDetailPanel = MakeWidget("Frame", "QuestFrameDetailPanel", env.QuestFrame, nil, true)
    env.GossipFrame = MakeWidget("Frame", "GossipFrame", env.UIParent, nil, true)
    env.MerchantFrame = MakeWidget("Frame", "MerchantFrame", env.UIParent, nil, true)
    env.PVEFrame = MakeWidget("Frame", "PVEFrame", env.UIParent, nil, true)
    env.PVEFrame.TitleContainer = MakeWidget("Frame", "PVEFrameTitleContainer", env.PVEFrame, nil, true)
    env.LFGListFrame = MakeWidget("Frame", "LFGListFrame", env.PVEFrame, nil, true)
    env.LFGListFrame.SearchPanel = MakeWidget("Frame", "LFGListSearchPanel", env.LFGListFrame, nil, true)
    env.LFGListFrame.SearchPanel.SignUpButton = MakeWidget("Button", "LFGListSignUpBtn", env.LFGListFrame.SearchPanel, nil, true)
    env.LFGListFrame.SearchPanel.SearchBox = MakeWidget("EditBox", "LFGListSearchBox", env.LFGListFrame.SearchPanel, nil, true)
    env.LFGListFrame.SearchPanel.ScrollBox = MakeWidget("Frame", "LFGListSearchScrollBox", env.LFGListFrame.SearchPanel, nil, true)
    env.LFGListFrame.SearchPanel.DoSearch = function() end
    env.LFGListFrame.SearchPanel.Clear = function() end
    env.LFGListFrame.ApplicationViewer = MakeWidget("Frame", "LFGListAppViewer", env.LFGListFrame, nil, true)
    env.LFGListFrame.EntryCreation = MakeWidget("Frame", "LFGListEntryCreation", env.LFGListFrame, nil, true)
    env.LFGListApplicationDialog = MakeWidget("Frame", "LFGListApplicationDialog", env.UIParent, nil, true)
    env.LFGListApplicationDialog.SignUpButton = MakeWidget("Button", "LFGListAppSignUpBtn", env.LFGListApplicationDialog, nil, true)
    env.LFGListApplicationDialog.TankButton = MakeWidget("CheckButton", nil, env.LFGListApplicationDialog, nil, true)
    env.LFGListApplicationDialog.HealerButton = MakeWidget("CheckButton", nil, env.LFGListApplicationDialog, nil, true)
    env.LFGListApplicationDialog.DamagerButton = MakeWidget("CheckButton", nil, env.LFGListApplicationDialog, nil, true)
    env.CommunitiesFrame = MakeWidget("Frame", "CommunitiesFrame", env.UIParent, nil, true)
    env.CommunitiesFrame.TitleContainer = MakeWidget("Frame", "CommunitiesTitleContainer", env.CommunitiesFrame, nil, true)
    env.PlayerSpellsFrame = MakeWidget("Frame", "PlayerSpellsFrame", env.UIParent, nil, true)
    env.PlayerSpellsFrame.TalentsFrame = MakeWidget("Frame", "PlayerSpellsTalentsFrame", env.PlayerSpellsFrame, nil, true)
    env.WorldMapFrame = MakeWidget("Frame", "WorldMapFrame", env.UIParent, nil, true)
    env.WorldMapFrame.IsMaximized = function() return false end
    env.CharacterFrame = MakeWidget("Frame", "CharacterFrame", env.UIParent, nil, true)
    env.EncounterJournal = MakeWidget("Frame", "EncounterJournal", env.UIParent, nil, true)
    env.WeeklyRewardsFrame = MakeWidget("Frame", "WeeklyRewardsFrame", env.UIParent, nil, true)
    env.GeneralDockManager = MakeWidget("Frame", "GeneralDockManager", env.UIParent, nil, true)
    env.GeneralDockManager.DOCKED_CHAT_FRAMES = {}
    env.ChatFrameMenuButton = MakeWidget("Button", "ChatFrameMenuButton", env.UIParent, nil, true)
    env.ChatFrameChannelButton = MakeWidget("Button", "ChatFrameChannelButton", env.UIParent, nil, true)
    env.QuickJoinToastButton = MakeWidget("Button", "QuickJoinToastButton", env.UIParent, nil, true)
    env.EditModeManagerFrame = MakeWidget("Frame", "EditModeManagerFrame", env.UIParent, nil, true)
    env.EditModeManagerFrame.IsEditModeActive = function() return false end
    env.EditModeManagerFrame.UpdateSystemAnchorInfo = function() end
    env.EditModeManagerFrame.UpdateSystems = function() end
    env.EditModeManagerFrame.UpdateBottomActionBarPositions = function() end
    env.EditModeManagerFrame.RestoreLayouts = function() end
    env.EditModeManagerFrame.OnEditModeExit = function() end
    env.EditModeManagerFrame.ExitEditMode = function() end
    env.EditModeChatFrameSystemMixin = {
        ApplySystemAnchor = function() end,
        UpdateSystem = function() end,
        UpdateSystemSettingWidth = function() end,
        UpdateSystemSettingHeight = function() end,
        UpdateSystemSetting = function() end,
    }
    env.LFGListSearchEntryMixin = {
        OnEnter = function() end,
        OnClick = function() end,
    }
    env.StaticPopupMixin = {
        OnShow = function() end,
        OnHide = function() end,
        OnUpdate = function() end,
    }

    for i = 1, 10 do
        local cf = MakeWidget("ScrollingMessageFrame", "ChatFrame" .. i, env.UIParent, nil, true)
        local eb = MakeWidget("EditBox", "ChatFrame" .. i .. "EditBox", cf, nil, true)
        eb.header = MakeWidget("FontString", "ChatFrame" .. i .. "EditBoxHeader", eb, nil, true)
        eb.prompt = MakeWidget("FontString", "ChatFrame" .. i .. "EditBoxPrompt", eb, nil, true)
        cf.editBox = eb
        local tab = MakeWidget("Button", "ChatFrame" .. i .. "Tab", env.UIParent, nil, true)
        tab.Text = MakeWidget("FontString", "ChatFrame" .. i .. "TabText", tab, nil, true)
        tab.Text:SetText(i == 1 and "General" or ("Tab" .. i))
        cf.tab = tab
        if i == 1 then
            env.DEFAULT_CHAT_FRAME = cf
            RAW_TABLE.insert(env.GeneralDockManager.DOCKED_CHAT_FRAMES, cf)
        end
    end

    for i = 1, 4 do
        local sp = MakeWidget("Frame", "StaticPopup" .. i, env.UIParent, nil, true)
        sp.button1 = MakeWidget("Button", "StaticPopup" .. i .. "Button1", sp, nil, true)
        sp.button2 = MakeWidget("Button", "StaticPopup" .. i .. "Button2", sp, nil, true)
        sp.text = MakeWidget("FontString", "StaticPopup" .. i .. "Text", sp, nil, true)
        sp.which = nil
    end
    env.StaticPopupDialogs = {
        DEATH = { text = "Release Spirit" },
        CONFIRM_BUY_BANK_SLOT = { text = "Buy slot" },
    }
    env.StaticPopup_Show = function() end
    env.StaticPopup_Hide = function() end
    env.StaticPopup_OnShow = function() end
    env.StaticPopup_OnHide = function() end
    env.StaticPopup_OnUpdate = function() end
    env.StaticPopup_Visible = function() return nil end
    env.StaticPopup_FindVisible = function() return nil end
    env.StaticPopup_ForEachShownDialog = function() end
    env.UIPanelWindows = {}
    env.UISpecialFrames = {}
    env.SlashCmdList = {}
    env.UpdateUIPanelPositions = function() end
    env.ShowUIPanel = function() end
    env.HideUIPanel = function() end
    env.GetUIPanel = function() return nil end
    env.UIParent_ManageFramePositions = function() end
    env.FCF_RestorePositionAndDimensions = function() end
    env.FCF_SavePositionAndDimensions = function() end
    env.FCF_PositionChatFrame = function() end
    env.FCF_DockUpdate = function() end
    env.FCF_Tab_OnClick = function() end
    env.FCF_Close = function() end
    env.FCF_OpenNewWindow = function() return env.ChatFrame3 end
    env.FCF_SelectDockFrame = function() end
    env.FloatingChatFrame_UpdateBackgroundAnchors = function() end
    env.ChatEdit_UpdateHeader = function() end
    env.ChatEdit_ActivateChat = function() end
    env.ChatEdit_DeactivateChat = function() end
    env.ChatEdit_OnSpacePressed = function() end
    env.ChatEdit_ParseText = function() end
    env.ChatEdit_SendText = function() end
    env.SetItemRef = function() end
    env.SendChatMessage = function() end
    env.GameTooltip_SetDefaultAnchor = function() end
    env.LFGListUtil_SetSearchEntryTooltip = function() end
    env.LFGListSearchEntry_OnEnter = function() end
    env.LFGListSearchEntry_OnClick = function() end
    env.LFGListSearchEntry_Update = function() end
    env.LFGListSearchPanel_UpdateResults = function() end
    env.ToggleAllBags = function() end
    env.OpenAllBags = function() end
    env.CloseAllBags = function() end
    env.ToggleBackpack = function() end
    env.ToggleBag = function() end
    env.OpenBackpack = function() end
    env.CloseBackpack = function() end
    env.UIFrameFadeIn = function() end
    env.UIFrameFadeOut = function() end
    env.UIFrameIsFading = function() return false end
    env.SecureActionButton_OnClick = function() end
    env.SecureHandlerWrapScript = function() end

    -- State drivers & override bindings (STRICT combat lockdown trap!)
    env.RegisterStateDriver = function(frame, stateName, cond)
        RecordCombatViolation(frame and frame._name or "<frame>", "StateDriver", "RegisterStateDriver")
    end
    env.UnregisterStateDriver = function(frame, stateName)
        RecordCombatViolation(frame and frame._name or "<frame>", "StateDriver", "UnregisterStateDriver")
    end
    env.SetOverrideBindingClick = function(owner)
        RecordCombatViolation(owner and owner._name or "<binding>", "OverrideBinding", "SetOverrideBindingClick")
    end
    env.ClearOverrideBindings = function(owner)
        RecordCombatViolation(owner and owner._name or "<binding>", "OverrideBinding", "ClearOverrideBindings")
    end

    -- Capture hooksecurefunc, EventRegistry, TooltipDataProcessor
    env.hooksecurefunc = function(a, b, c)
        if RAW_TYPE(a) == "string" and RAW_TYPE(b) == "function" then
            RAW_TABLE.insert(state.hooks, {
                target = a,
                fn = b,
                origin = FnOrigin(b),
                kind = "global",
            })
            local orig = env[a]
            if RAW_TYPE(orig) == "function" then
                env[a] = function(...)
                    local r1, r2, r3, r4 = orig(...)
                    b(...)
                    return r1, r2, r3, r4
                end
            end
        elseif RAW_TYPE(a) == "table" and RAW_TYPE(b) == "string" and RAW_TYPE(c) == "function" then
            local tName = a._name or "<table/mixin>"
            RAW_TABLE.insert(state.hooks, {
                target = tName .. "." .. b,
                fn = c,
                owner = a,
                origin = FnOrigin(c),
                kind = "method",
            })
            local orig = a[b]
            a[b] = function(...)
                local r1, r2, r3, r4
                if RAW_TYPE(orig) == "function" then
                    r1, r2, r3, r4 = orig(...)
                end
                c(...)
                return r1, r2, r3, r4
            end
        end
    end

    env.EventRegistry = {
        RegisterCallback = function(_, ev, fn, owner)
            RAW_TABLE.insert(state.registryCallbacks, {
                event = RAW_TOSTRING(ev),
                fn = fn,
                owner = owner,
                origin = FnOrigin(fn),
            })
        end,
        UnregisterCallback = function() end,
        TriggerEvent = function() end,
    }

    env.TooltipDataProcessor = {
        AddTooltipPostCall = function(dataType, fn)
            RAW_TABLE.insert(state.tooltipPostCalls, {
                dataType = dataType,
                fn = fn,
                origin = FnOrigin(fn),
            })
        end,
    }

    -- WoW global state & C_* APIs (with optional hostile secret returns!)
    env.GetTime = function() return state.now end
    env.time = function() return state.epoch end
    env.date = os.date
    env.GetLocale = function() return "enUS" end
    env.GetScreenWidth = function() return 1920 end
    env.GetScreenHeight = function() return 1080 end
    env.GetPhysicalScreenSize = function() return 1920, 1080 end
    env.GetCursorPosition = function() return 800, 500 end
    env.InCombatLockdown = function() return state.inCombat end
    env.IsEncounterInProgress = function() return state.inEncounter end
    env.UnitAffectingCombat = function()
        if state.hostileApiReturns then return S_BOOL end
        return state.inCombat
    end
    env.IsResting = function() return false end
    env.IsShiftKeyDown = function() return false end
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.IsMouseButtonDown = function() return false end
    env.SpellIsTargeting = function() return false end
    env.PlaySound = function() end
    env.PlaySoundFile = function() end
    env.ReloadUI = function() end
    env.print = function() end
    env.GetCursorInfo = function() return nil end
    env.GetMoney = function() return 123456 end
    env.GetGuildBankMoney = function() return 0 end
    env.GetGuildBankWithdrawMoney = function() return 0 end
    env.CanWithdrawGuildBankMoney = function() return false end
    env.IsInGuild = function() return true end
    env.GetGuildInfo = function() return "TestGuild" end
    env.IsGuildMember = function() return false end
    env.GetMouseFoci = function() return {} end
    env.GetRealmName = function() return "Frostmourne" end
    env.GetFramerate = function() return 120 end
    env.GetNetStats = function() return 0, 0, 20, 25 end
    env.GetInventoryItemDurability = function() return 100, 100 end
    env.GetInventoryItemLink = function() return state.hostileApiReturns and S_STR or nil end
    env.GetInventoryItemID = function() return state.hostileApiReturns and S_NUM or nil end
    env.GetInventoryItemQuality = function() return state.hostileApiReturns and S_NUM or 4 end
    env.GetAddOnMemoryUsage = function() return 100 end
    env.UpdateAddOnMemoryUsage = function() end
    env.GetCVar = function() return "1" end
    env.GetCVarBool = function() return false end
    env.SetCVar = function() end
    env.GetGameMessageInfo = function() return 1, 1, 1, 1, 0.1, 0.1 end
    env.GetSpecialization = function() return 1 end
    env.GetSpecializationInfo = function() return 64, "Frost", "", 135846, "DAMAGER" end
    env.GetLootSpecialization = function() return 0 end
    env.GetNumSpecializations = function() return 3 end
    env.IsSpellKnown = function() return true end
    env.GetSpellInfo = function() return "Arcane Intellect", nil, 135932 end
    env.GetItemCount = function() return 0 end
    env.GetNumGroupMembers = function() return state.inRaid and 20 or (state.inGroup and 5 or 0) end
    env.GetNumSubgroupMembers = function() return state.inGroup and 4 or 0 end
    env.IsInRaid = function() return state.inRaid end
    env.IsInGroup = function() return state.inGroup or state.inRaid end
    env.IsInInstance = function() return state.inInstance, state.instType end
    env.GetInstanceInfo = function()
        if state.hostileApiReturns then return S_STR, S_STR, S_NUM end
        return "Test Raid", state.instType, state.diffID
    end
    env.UnitExists = function(u)
        if state.hostileApiReturns then return S_BOOL end
        return u == "player" or u == "target" or u == "focus" or u == "raid1" or u == "party1"
    end
    env.UnitName = function(u)
        if state.hostileApiReturns and u ~= "player" then return S_STR, S_STR end
        if u == "player" then return "Dentee", "Frostmourne" end
        return "BossTarget", "Frostmourne"
    end
    env.GetUnitName = function(u)
        if state.hostileApiReturns and u ~= "player" then return S_STR end
        return "Dentee-Frostmourne"
    end
    env.UnitClass = function(u)
        if state.hostileApiReturns and u ~= "player" then return S_STR, S_STR, S_NUM end
        return "Mage", "MAGE", 8
    end
    env.UnitFactionGroup = function(u)
        if state.hostileApiReturns and u ~= "player" then return S_STR, S_STR end
        return "Alliance", "Alliance"
    end
    env.GetMaxLevelForPlayerExpansion = function() return 90 end
    env.UnitLevel = function(u)
        if state.hostileApiReturns and u ~= "player" then return S_NUM end
        return 80
    end
    env.UnitGUID = function(u)
        if state.hostileApiReturns then
            if u == "player" then return "Player-3725-00000001" end
            return S_GUID
        end
        if u == "player" then return "Player-3725-00000001" end
        return OBFUSCATED_GUIDS[1]
    end
    env.UnitIsPlayer = function() return state.hostileApiReturns and S_BOOL or false end
    env.UnitIsUnit = function() return state.hostileApiReturns and S_BOOL or false end
    env.UnitIsDeadOrGhost = function() return state.hostileApiReturns and S_BOOL or false end
    env.UnitIsGhost = function() return state.hostileApiReturns and S_BOOL or false end
    env.UnitIsConnected = function() return state.hostileApiReturns and S_BOOL or true end
    env.UnitInVehicle = function() return false end
    env.UnitGroupRolesAssigned = function() return state.hostileApiReturns and S_STR or "DAMAGER" end
    env.UnitIsGroupLeader = function() return state.hostileApiReturns and S_BOOL or false end
    env.UnitIsGroupAssistant = function() return state.hostileApiReturns and S_BOOL or false end
    env.UnitHealth = function() return state.hostileApiReturns and S_NUM or 100 end
    env.UnitHealthMax = function() return state.hostileApiReturns and S_NUM or 100 end
    env.UnitChannelInfo = function() return nil end
    env.UnitCastingInfo = function() return nil end
    env.GetRaidTargetIndex = function() return state.hostileApiReturns and S_NUM or nil end
    env.SetRaidTarget = function() end
    env.CanBeRaidTarget = function() return true end
    env.GetNumQuestLogEntries = function() return 0, 0 end
    env.GetNumAvailableQuests = function() return 0 end
    env.GetNumActiveQuests = function() return 0 end
    env.GetAvailableTitle = function() return state.hostileApiReturns and S_STR or nil end
    env.GetActiveTitle = function() return state.hostileApiReturns and S_STR or nil end
    env.GetQuestID = function() return state.hostileApiReturns and S_NUM or 0 end
    env.GetTitleText = function() return state.hostileApiReturns and S_STR or "" end
    env.GetQuestText = function() return state.hostileApiReturns and S_STR or "" end
    env.GetProgressText = function() return state.hostileApiReturns and S_STR or "" end
    env.GetRewardText = function() return state.hostileApiReturns and S_STR or "" end
    env.GetInboxNumItems = function() return 0, 0 end
    env.GetInboxHeaderInfo = function() return nil end
    env.GetBindingKey = function() return nil end
    env.SetBinding = function() end
    env.SaveBindings = function() end
    env.GetCurrentBindingSet = function() return 1 end
    env.GetNumMacros = function() return 0, 0 end
    env.GetMacroInfo = function() return nil end
    env.GetMacroIndexByName = function() return 0 end
    env.GetActionInfo = function() return nil end
    env.GetNumAddOns = function() return 2 end
    env.AcceptQuest = function() end
    env.CompleteQuest = function() end
    env.GetQuestReward = function() end
    env.CloseQuest = function() end
    env.ConfirmAcceptQuest = function() end
    env.AcceptResurrect = function() end
    env.ResurrectHasSickness = function() return false end
    env.RepopMe = function() end
    env.GetCorpseRecoveryDelay = function() return 0 end
    env.HasSoulstone = function() return nil end
    env.PromoteToAssistant = function() end

    env.CreateColor = function(r, g, b, a)
        return {
            r = r or 1, g = g or 1, b = b or 1, a = a or 1,
            GetRGBA = function(self) return self.r, self.g, self.b, self.a end,
            GetRGB = function(self) return self.r, self.g, self.b end,
        }
    end
    env.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92, colorStr = "ff3fc7eb" } }
    env.SOUNDKIT = {
        UI_BNET_TOAST = 18019,
        IG_CHARACTER_INFO_TAB = 841,
        IG_MAINMENU_OPTION_CHECKBOX_ON = 856,
        READY_CHECK = 8960,
        IG_PLAYER_INVITE = 880,
    }
    env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    env.UNKNOWNOBJECT = "Unknown"
    env.NUM_CHAT_WINDOWS = 10
    env.MAX_WOW_CHAT_CHANNELS = 10
    env.ITEM_SOULBOUND = "Soulbound"
    env.ITEM_BIND_ON_PICKUP = "Binds when picked up"
    env.ITEM_BIND_ON_EQUIP = "Binds when equipped"
    env.ITEM_ACCOUNTBOUND_UNTIL_EQUIP = "Warbound until equipped"
    env.ITEM_BNETACCOUNTBOUND = "Warband Bound"
    env.ITEM_BIND_TO_BNETACCOUNT = "Account Bound"
    env.ITEM_QUALITY_COLORS = {
        [0] = { r = 0.6, g = 0.6, b = 0.6 },
        [1] = { r = 1, g = 1, b = 1 },
        [2] = { r = 0.1, g = 1, b = 0 },
        [3] = { r = 0, g = 0.4, b = 0.9 },
        [4] = { r = 0.6, g = 0.2, b = 0.9 },
        [5] = { r = 1, g = 0.5, b = 0 },
    }
    env.Enum = {
        TooltipDataType = { Item = 0, Spell = 1, Unit = 2 },
        BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5, Bank = -1, CharacterBankTab_1 = 6, AccountBankTab_1 = 13 },
        BankType = { Character = 0, Guild = 1, Account = 2 },
        ItemClass = { Weapon = 2, Armor = 4, Consumable = 0 },
        WeeklyRewardChestThresholdType = { Activities = 1, Raid = 3, World = 6 },
        PlayerInteractionType = { Gossip = 3, QuestGiver = 4, Merchant = 5, Bank = 8, GuildBank = 10, MailInfo = 17, AccountBanker = 68 },
    }

    env.C_Timer = {
        After = function(delay, fn)
            if RAW_TYPE(fn) == "function" then
                RAW_TABLE.insert(state.timers, { delay = delay, fn = fn, origin = FnOrigin(fn) })
            end
        end,
        NewTimer = function(delay, fn)
            local e = { delay = delay, fn = fn, origin = FnOrigin(fn) }
            if RAW_TYPE(fn) == "function" then RAW_TABLE.insert(state.timers, e) end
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
        GetAddOnMetadata = function() return "2.11.6" end,
        IsAddOnLoaded = function(n)
            if isStandaloneMarker then return n == "DynamicMarker" end
            return n == "DynamicSuite"
        end,
        GetAddOnInfo = function(n)
            local resolved = n
            if RAW_TYPE(n) == "number" then
                resolved = (n == 1) and (isStandaloneMarker and "DynamicMarker" or "DynamicSuite") or "Blizzard_CombatLog"
            end
            local loaded = isStandaloneMarker and (resolved == "DynamicMarker") or (resolved == "DynamicSuite")
            return resolved, resolved, "", loaded, loaded and "INSECURE" or "MISSING", false
        end,
        GetAddOnEnableState = function(n)
            local resolved = n
            if RAW_TYPE(n) == "number" then
                resolved = (n == 1) and (isStandaloneMarker and "DynamicMarker" or "DynamicSuite") or "Blizzard_CombatLog"
            end
            if isStandaloneMarker then return (resolved == "DynamicMarker") and 2 or 0 end
            return (resolved == "DynamicSuite") and 2 or 0
        end,
        GetNumAddOns = function() return 2 end,
        DisableAddOn = function() end,
        EnableAddOn = function() end,
        DoesAddOnExist = function() return false end,
    }
    env.C_SpecializationInfo = {
        GetSpecialization = env.GetSpecialization,
        GetSpecializationInfo = env.GetSpecializationInfo,
    }
    env.C_Map = {
        GetMapInfo = function() return state.hostileApiReturns and S_TBL or { name = "Dornogal" } end,
        GetBestMapForUnit = function() return state.hostileApiReturns and S_NUM or 2339 end,
    }
    env.C_PetBattles = { IsInBattle = function() return false end }
    env.C_ChallengeMode = {
        IsChallengeModeActive = function() return state.inChallenge end,
        GetActiveChallengeMapID = function() return state.inChallenge and 501 or nil end,
        GetActiveKeystoneInfo = function() return state.inChallenge and 12 or 0 end,
        GetMapUIInfo = function() return state.hostileApiReturns and S_STR or "Ara-Kara" end,
    }
    env.C_MythicPlus = {
        GetOwnedKeystoneChallengeMapID = function() return state.hostileApiReturns and S_NUM or 501 end,
        GetOwnedKeystoneLevel = function() return state.hostileApiReturns and S_NUM or 12 end,
        GetOwnedKeystoneLink = function() return state.hostileApiReturns and S_STR or nil end,
        GetCurrentSeason = function() return 15 end,
        GetSeasonBestAffixScoreInfoForMap = function() return nil end,
    }
    env.C_LFGList = {
        HasActiveEntryInfo = function() return state.hostileApiReturns and S_BOOL or false end,
        GetActiveEntryInfo = function()
            if state.hostileApiReturns then return { name = S_STR, activityIDs = { S_NUM }, comment = S_STR } end
            return nil
        end,
        GetSearchResultInfo = function()
            if state.hostileApiReturns then
                return {
                    searchResultID = S_NUM,
                    name = S_STR,
                    comment = S_STR,
                    leaderName = S_STR,
                    activityIDs = { S_NUM },
                    numMembers = S_NUM,
                    isDelisted = S_BOOL,
                }
            end
            return nil
        end,
        GetSearchResultMemberCounts = function() return state.hostileApiReturns and S_TBL or {} end,
        GetSearchResultMemberInfo = function() return nil end,
        GetActivityInfoTable = function() return state.hostileApiReturns and S_TBL or nil end,
        GetApplicationInfo = function() return nil end,
        GetApplications = function() return {} end,
        ApplyToGroup = function() end,
    }
    env.C_UnitAuras = {
        GetAuraDataByIndex = function()
            if state.hostileApiReturns then
                return { name = S_STR, spellId = S_NUM, expirationTime = S_NUM, auraInstanceID = S_NUM, points = S_TBL }
            end
            return nil
        end,
        GetPlayerAuraBySpellID = function() return nil end,
    }
    env.C_TooltipInfo = {
        GetBagItem = function()
            if state.hostileApiReturns then return { lines = { { leftText = S_STR, rightText = S_STR } } } end
            return { lines = {} }
        end,
        GetHyperlink = function()
            if state.hostileApiReturns then return { lines = { { leftText = S_STR } } } end
            return { lines = {} }
        end,
        GetItemByID = function()
            if state.hostileApiReturns then return { lines = { { leftText = S_STR } } } end
            return { lines = {} }
        end,
        GetSpellByID = function()
            if state.hostileApiReturns then return { lines = { { leftText = S_STR } } } end
            return { lines = {} }
        end,
        GetInventoryItem = function()
            if state.hostileApiReturns then return { lines = { { leftText = S_STR } } } end
            return { lines = {} }
        end,
        GetUnitBuffByAuraInstanceID = function()
            if state.hostileApiReturns then return { lines = { { leftText = S_STR } } } end
            return { lines = {} }
        end,
    }
    env.C_Container = {
        GetContainerNumSlots = function() return 0 end,
        GetContainerNumFreeSlots = function() return 0, 0 end,
        GetContainerItemInfo = function() return nil end,
        GetContainerItemID = function() return nil end,
        GetContainerItemLink = function() return nil end,
    }
    env.C_Item = {
        GetItemInfo = function() return nil end,
        GetItemInfoInstant = function() return nil end,
        GetItemCount = function() return 0 end,
        GetItemSpell = function() return nil end,
        IsItemDataCachedByID = function() return true end,
    }
    env.C_Spell = {
        GetSpellName = function() return state.hostileApiReturns and S_STR or "Arcane Intellect" end,
        GetSpellCooldown = function() return { startTime = 0, duration = 0 } end,
        GetSpellTexture = function() return 134400 end,
        IsSpellUsable = function() return true, false end,
    }
    env.C_SpellBook = {
        IsSpellKnown = function() return true end,
        IsSpellInSpellBook = function() return true end,
    }
    env.C_Texture = { GetAtlasInfo = function() return nil end }
    env.C_CurrencyInfo = {
        GetBackpackCurrencyInfo = function() return nil end,
        GetCurrencyListSize = function() return 0 end,
        GetCurrencyInfo = function() return nil end,
    }
    env.C_Bank = {
        FetchDepositedMoney = function() return 0 end,
        CanUseBank = function() return false end,
        FetchPurchasedBankTabData = function() return {} end,
    }
    env.C_ChatInfo = {
        SendChatMessage = function() end,
        InChatMessagingLockdown = function() return state.inCombat end,
        IsChatLineCensored = function() return false end,
    }
    env.C_BattleNet = {
        GetAccountInfoByGUID = function() return nil end,
        GetGameAccountInfoByGUID = function() return nil end,
    }
    env.C_FriendList = {
        IsFriend = function() return false end,
        GetNumFriends = function() return 0 end,
    }
    env.C_GossipInfo = {
        GetOptions = function() return {} end,
        GetAvailableQuests = function() return {} end,
        GetActiveQuests = function() return {} end,
        GetText = function() return state.hostileApiReturns and S_STR or "" end,
        CloseGossip = function() end,
        SelectOption = function() end,
        ForceGossip = function() return false end,
    }
    env.C_QuestLog = {
        IsQuestFlaggedCompleted = function() return false end,
        GetTitleForQuestID = function() return state.hostileApiReturns and S_STR or "" end,
        GetNumQuestLogEntries = function() return 0, 0 end,
    }
    env.C_WeeklyRewards = {
        GetActivities = function() return {} end,
        HasAvailableRewards = function() return false end,
        HasGeneratedRewards = function() return false end,
        CanClaimRewards = function() return false end,
        GetNumCompletedDungeonRuns = function() return 0, 0, 0 end,
    }
    env.C_ClassTalents = {
        GetActiveConfigID = function() return state.hostileApiReturns and S_NUM or 1 end,
        GetConfigIDsBySpecID = function() return {} end,
        GetLastSelectedSavedConfigID = function() return nil end,
        GetActiveHeroTalentSpec = function() return nil end,
    }
    env.C_Traits = {
        GetConfigInfo = function() return nil end,
        GetTreeNodes = function() return {} end,
        GetNodeInfo = function() return nil end,
        GetEntryInfo = function() return nil end,
        GetDefinitionInfo = function() return nil end,
        GenerateImportString = function() return "" end,
    }
    env.C_PlayerInteractionManager = {
        IsInteractingWithNpcOfType = function() return false end,
        ClearInteraction = function() end,
    }
    env.C_DeathInfo = {
        GetSelfResurrectOptions = function() return {} end,
    }
    env.C_EncounterJournal = {
        GetDungeonForRandomSlot = function() return nil end,
    }
    env.C_DateAndTime = {
        GetCurrentCalendarTime = function() return { year = 2026, month = 12, monthDay = 1, weekday = 3, hour = 20, minute = 0 } end,
    }
    env.C_Club = {
        GetSubscribedClubs = function() return {} end,
    }
    env.C_Sound = {
        PlayItemSound = function() end,
    }
    env.C_Reputation = {}
    env.C_EquipmentSet = { GetEquipmentSetIDs = function() return {} end }

    -- Helper to run a chunk inside env
    local function LoadAddonFile(path, addonName, sharedTable)
        local chunk, loadErr = loadfile(path)
        if not chunk then
            RAW_ERROR("Failed to load " .. path .. ": " .. RAW_TOSTRING(loadErr))
        end
        setfenv(chunk, env)
        local ok, runErr = RAW_XPCALL(function()
            return chunk(addonName, sharedTable)
        end, function(e)
            return RAW_TOSTRING(e) .. "\n" .. (RAW_TRACE and RAW_TRACE("", 2) or "")
        end)
        if not ok then
            RAW_ERROR("Init error in " .. path .. ":\n" .. RAW_TOSTRING(runErr))
        end
    end

    local function FireEventOnAll(evName, ...)
        local args = { ... }
        local nArgs = RAW_SELECT("#", ...)
        for _, f in RAW_IPAIRS(state.eventFrames) do
            if (f._events[evName] or f._allEvents) and RAW_TYPE(f._scripts.OnEvent) == "function" then
                local fn = f._scripts.OnEvent
                local ok, err = RAW_XPCALL(function()
                    fn(f, evName, RAW_UNPACK(args, 1, nArgs))
                end, function(e)
                    return RAW_TOSTRING(e) .. "\n" .. (RAW_TRACE and RAW_TRACE("", 2) or "")
                end)
                if not ok then
                    RAW_TABLE.insert(state.errors, {
                        kind = "EVENT",
                        trigger = state.currentTrigger,
                        origin = f._onEventOrigin or FnOrigin(fn),
                        frame = f._name or f._type,
                        error = err,
                    })
                end
            end
        end
    end

    local function DrainTimers(maxCount)
        local ran = 0
        local limit = maxCount or 200
        while #state.timers > 0 and ran < limit do
            local t = RAW_TABLE.remove(state.timers, 1)
            if t and not t.cancelled and RAW_TYPE(t.fn) == "function" then
                ran = ran + 1
                local ok, err = RAW_XPCALL(t.fn, function(e)
                    return RAW_TOSTRING(e) .. "\n" .. (RAW_TRACE and RAW_TRACE("", 2) or "")
                end)
                if not ok then
                    RAW_TABLE.insert(state.errors, {
                        kind = "TIMER",
                        trigger = state.currentTrigger .. " -> timer(" .. RAW_TOSTRING(t.origin) .. ")",
                        origin = t.origin or "unknown",
                        frame = "C_Timer",
                        error = err,
                    })
                end
            end
        end
    end

    return env, state, LoadAddonFile, FireEventOnAll, DrainTimers, MakeWidget
end

local function RunChaosPass(modeLabel, fileList, addonName, isStandaloneMarker)
    local env, state, LoadAddonFile, FireEventOnAll, DrainTimers, MakeWidget =
        BuildChaosEnv(modeLabel, isStandaloneMarker)

    local sharedTable = {}
    for _, path in RAW_IPAIRS(fileList) do
        LoadAddonFile(path, addonName, sharedTable)
    end

    -- Clean boot sequence (out of combat, normal APIs) so all runtime events & hooks register
    state.trapCombatLockdown = false
    state.inCombat = false
    state.inEncounter = false
    state.inChallenge = false
    state.hostileApiReturns = false
    state.currentTrigger = modeLabel .. ":BOOT"

    FireEventOnAll("ADDON_LOADED", addonName)
    if not isStandaloneMarker then
        FireEventOnAll("ADDON_LOADED", "Blizzard_EncounterJournal")
        FireEventOnAll("ADDON_LOADED", "Blizzard_PlayerSpells")
        FireEventOnAll("ADDON_LOADED", "Blizzard_Communities")
        FireEventOnAll("ADDON_LOADED", "Blizzard_WeeklyRewards")
    end
    FireEventOnAll("VARIABLES_LOADED")
    FireEventOnAll("PLAYER_LOGIN")
    FireEventOnAll("PLAYER_ENTERING_WORLD", true, false)
    DrainTimers(300)

    -- Activate opt-in / configured user paths in-memory (strictly inside sandbox DBs)
    -- so deep handlers (EditMode hooks, error filter, boss binds, Smart Tooltips, LFG panel) are all fuzzed!
    if not isStandaloneMarker then
        if RAW_TYPE(env.DynamicPrepDB) == "table" then
            env.DynamicPrepDB.errorFilterEnabled = true
            env.DynamicPrepDB.errorFilterHideCombatSpam = true
            env.DynamicPrepDB.errorFilterHideMovement = true
            if env.DynamicPrep and RAW_TYPE(env.DynamicPrep.SyncErrorFilterState) == "function" then
                RAW_PCALL(env.DynamicPrep.SyncErrorFilterState, env.DynamicPrep, false)
            end
        end
        if RAW_TYPE(env.DynamicTalentDB) == "table" then
            env.DynamicTalentDB.talentBossMap = {
                [64] = { ["BossTarget"] = { loadoutName = "RaidST" } },
            }
        end
        if RAW_TYPE(env.DynamicCursorDB) == "table" then
            env.DynamicCursorDB.tooltipEnabled = true
            env.DynamicCursorDB.ringEnabled = true
            env.DynamicCursorDB.castArcEnabled = true
            if env.DynamicCursor and RAW_TYPE(env.DynamicCursor.Refresh) == "function" then
                RAW_PCALL(env.DynamicCursor.Refresh, env.DynamicCursor)
            end
        end
        if RAW_TYPE(env.DynamicChatDB) == "table" then
            env.DynamicChatDB.chatFramePos = { point = "BOTTOMLEFT", x = 32, y = 32, w = 440, h = 240 }
            if env.DynamicChat and RAW_TYPE(env.DynamicChat.ApplySavedChatFramePosition) == "function" then
                RAW_PCALL(env.DynamicChat.ApplySavedChatFramePosition, env.DynamicChat)
            end
        end
        if RAW_TYPE(env.DynamicGroupDB) == "table" then
            env.DynamicGroupDB.oneClickSignUp = true
            env.DynamicGroupDB.doubleClickSignUp = true
        end
        if RAW_TYPE(env.DynamicBagsDB) == "table" then
            env.DynamicBagsDB.tooltipCounts = true
            env.DynamicBagsDB.autoRestockEnabled = true
        end
        if RAW_TYPE(env.DynamicFPSDB) == "table" then
            env.DynamicFPSDB.declutterAudioMode = "MUTE_ALL"
            if env.DynamicFPS and RAW_TYPE(env.DynamicFPS.ApplyDeclutterAudioSetting) == "function" then
                RAW_PCALL(env.DynamicFPS.ApplyDeclutterAudioSetting)
            end
        end
        if env.LFGListFrame and env.LFGListFrame.SearchPanel then
            env.LFGListFrame.SearchPanel._shown = true
        end
        DrainTimers(100)
    end

    -- Discard any boot-phase noise count? No, keep track separately!
    local bootErrors = #state.errors

    -- Collect unique registered events across all captured eventFrames
    local eventSet = {}
    local eventList = {}
    for _, f in RAW_IPAIRS(state.eventFrames) do
        for evName in RAW_PAIRS(f._events) do
            if not eventSet[evName] then
                eventSet[evName] = true
                RAW_TABLE.insert(eventList, evName)
            end
        end
    end
    RAW_TABLE.sort(eventList)

    -- Forbidden tooltips for Pillar 3
    local forbiddenTooltip = MakeWidget("GameTooltip", "ChaosForbiddenTooltip", env.UIParent, nil, true)
    forbiddenTooltip._forbidden = true

    local secretForbiddenTooltip = MakeWidget("GameTooltip", "ChaosSecretForbiddenTooltip", env.UIParent, nil, true)
    secretForbiddenTooltip.IsForbidden = function() return state.secrets.bool end

    local normalTooltip = env.GameTooltip
    local S = state.secrets

    local stats = {
        filesLoaded = #fileList,
        eventFrames = #state.eventFrames,
        uniqueEvents = #eventList,
        eventDispatches = 0,
        hooksCaptured = #state.hooks,
        hookDispatches = 0,
        registryCaptured = #state.registryCallbacks,
        registryDispatches = 0,
        tooltipPostCallsCaptured = #state.tooltipPostCalls,
        tooltipDispatches = 0,
        bootErrors = bootErrors,
    }

    local function ExecutePhase(phaseName, combatOn)
        state.inCombat = combatOn
        state.inEncounter = combatOn
        state.inChallenge = combatOn
        state.trapCombatLockdown = combatOn

        -- PILLAR 2: Event Fuzzing
        for _, evName in RAW_IPAIRS(eventList) do
            -- (a) all-nil args
            state.hostileApiReturns = false
            state.currentTrigger = modeLabel .. "|" .. phaseName .. "|EVENT:" .. evName .. "|all_nil"
            stats.eventDispatches = stats.eventDispatches + 1
            FireEventOnAll(evName, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil)

            -- (b) hostile secret-value proxies in every argument slot (all secret strings)
            state.hostileApiReturns = true
            state.currentTrigger = modeLabel .. "|" .. phaseName .. "|EVENT:" .. evName .. "|secret_strings"
            stats.eventDispatches = stats.eventDispatches + 1
            FireEventOnAll(evName, S.str, S.str, S.str, S.str, S.str, S.str, S.str, S.str, S.str, S.str, S.str, S.guid)

            -- (b2) mixed secret types (str, num, bool, tbl, guid)
            state.currentTrigger = modeLabel .. "|" .. phaseName .. "|EVENT:" .. evName .. "|secret_mixed"
            stats.eventDispatches = stats.eventDispatches + 1
            FireEventOnAll(evName, S.num, S.str, S.bool, S.tbl, S.str, S.num, S.bool, S.str, S.tbl, S.num, S.str, S.guid)

            -- (c) Patch 12.1.7 obfuscated GUIDs + secret GUID
            state.hostileApiReturns = false
            for gIdx, guid in RAW_IPAIRS(OBFUSCATED_GUIDS) do
                state.currentTrigger = modeLabel .. "|" .. phaseName .. "|EVENT:" .. evName .. "|obf_guid#" .. gIdx
                stats.eventDispatches = stats.eventDispatches + 1
                FireEventOnAll(evName, "target", "ObfuscatedUnit", guid, guid, guid, guid, guid, guid, guid, guid, guid, guid)
            end
            state.hostileApiReturns = true
            state.currentTrigger = modeLabel .. "|" .. phaseName .. "|EVENT:" .. evName .. "|secret_guid"
            stats.eventDispatches = stats.eventDispatches + 1
            FireEventOnAll(evName, "target", S.str, S.guid, S.guid, S.guid, S.guid, S.guid, S.guid, S.guid, S.guid, S.guid, S.guid)

            DrainTimers(25)
        end

        -- Realistic Blizzard frames with hostile secret fields for global hook fuzzing
        local secretChatFrame = MakeWidget("ScrollingMessageFrame", "ChaosSecretChatFrame", env.UIParent, nil, true)
        secretChatFrame.chatTarget = S.str
        secretChatFrame.isLocked = S.bool
        secretChatFrame.isDocked = S.bool
        secretChatFrame.messageTypeList = S.tbl
        secretChatFrame.GetNumMessages = function() return S.num end

        local secretLfgEntry = MakeWidget("Button", "ChaosSecretLfgEntry", env.LFGListFrame.SearchPanel, nil, true)
        secretLfgEntry.resultID = S.num

        local secretSearchPanel = MakeWidget("Frame", "ChaosSecretSearchPanel", env.LFGListFrame, nil, true)
        secretSearchPanel.results = S.tbl
        secretSearchPanel.selectedResult = S.num
        secretSearchPanel.ScrollBox = { ForEachFrame = function(_, cb) if cb then cb(secretLfgEntry) end end }

        local secretStaticPopup = MakeWidget("Frame", "ChaosSecretPopup", env.UIParent, nil, true)
        secretStaticPopup.which = S.str
        secretStaticPopup.button1 = MakeWidget("Button", nil, secretStaticPopup, nil, true)

        -- PILLAR 3A: hooksecurefunc callbacks
        local globalHookPayloads = {
            { name = "nil_args",          args = { nil, nil, nil, nil },                  hostileApi = false },
            { name = "forbidden_tooltip", args = { forbiddenTooltip, S.str, S.num },      hostileApi = true  },
            { name = "secret_forb_tt",    args = { secretForbiddenTooltip, S.tbl, S.str },hostileApi = true  },
            { name = "secret_chatframe",  args = { secretChatFrame, S.str, S.num },       hostileApi = true  },
            { name = "secret_lfg_entry",  args = { secretLfgEntry, S.str, S.num },        hostileApi = true  },
            { name = "secret_lfg_panel",  args = { secretSearchPanel, S.str, S.num },     hostileApi = true  },
            { name = "blizz_editbox",     args = { env.ChatFrame1EditBox, S.str, S.bool },hostileApi = true  },
            { name = "secret_staticpopup",args = { secretStaticPopup, S.str, S.num },     hostileApi = true  },
        }
        -- Global hooks that take plain string/number arguments (not a Blizzard frame object as arg1)
        local NON_FRAME_GLOBAL_HOOKS = {
            StaticPopup_Show = true,
            StaticPopup_Hide = true,
            SetItemRef = true,
            SendChatMessage = true,
            ShowUIPanel = true,
            HideUIPanel = true,
            UpdateUIPanelPositions = true,
            UIParent_ManageFramePositions = true,
            FCF_DockUpdate = true,
            ToggleAllBags = true,
            OpenAllBags = true,
            CloseAllBags = true,
            ToggleBackpack = true,
            ToggleBag = true,
            OpenBackpack = true,
            CloseBackpack = true,
        }
        local methodHookPayloads = {
            { name = "self_plus_nil",     args = { nil, nil, nil },                       hostileApi = false },
            { name = "self_plus_secrets", args = { S.str, S.num, S.bool },                hostileApi = true  },
            { name = "self_plus_forb_tt", args = { forbiddenTooltip, S.str, S.num },      hostileApi = true  },
        }
        for _, h in RAW_IPAIRS(state.hooks) do
            if h.kind == "method" and h.owner ~= nil then
                for _, p in RAW_IPAIRS(methodHookPayloads) do
                    state.hostileApiReturns = p.hostileApi
                    state.currentTrigger = modeLabel .. "|" .. phaseName .. "|HOOK:" .. h.target .. "|" .. p.name
                    stats.hookDispatches = stats.hookDispatches + 1
                    local ok, err = RAW_XPCALL(function()
                        h.fn(h.owner, RAW_UNPACK(p.args, 1, 3))
                    end, function(e)
                        return RAW_TOSTRING(e) .. "\n" .. (RAW_TRACE and RAW_TRACE("", 2) or "")
                    end)
                    if not ok then
                        RAW_TABLE.insert(state.errors, {
                            kind = "HOOK",
                            trigger = state.currentTrigger,
                            origin = h.origin,
                            frame = h.target,
                            error = err,
                        })
                    end
                end
            else
                local listToRun = globalHookPayloads
                if NON_FRAME_GLOBAL_HOOKS[h.target] then
                    listToRun = {
                        { name = "nil_args",    args = { nil, nil, nil, nil },          hostileApi = false },
                        { name = "secret_args", args = { S.str, S.str, S.num, S.bool }, hostileApi = true  },
                    }
                end
                for _, p in RAW_IPAIRS(listToRun) do
                    state.hostileApiReturns = p.hostileApi
                    state.currentTrigger = modeLabel .. "|" .. phaseName .. "|HOOK:" .. h.target .. "|" .. p.name
                    stats.hookDispatches = stats.hookDispatches + 1
                    local ok, err = RAW_XPCALL(function()
                        h.fn(RAW_UNPACK(p.args, 1, 4))
                    end, function(e)
                        return RAW_TOSTRING(e) .. "\n" .. (RAW_TRACE and RAW_TRACE("", 2) or "")
                    end)
                    if not ok then
                        RAW_TABLE.insert(state.errors, {
                            kind = "HOOK",
                            trigger = state.currentTrigger,
                            origin = h.origin,
                            frame = h.target,
                            error = err,
                        })
                    end
                end
            end
            DrainTimers(10)
        end

        -- PILLAR 3B: EventRegistry callbacks
        local regPayloads = {
            { name = "nil_args",          args = { nil, nil, nil },                  hostileApi = false },
            { name = "secret_args",       args = { S.str, S.num, S.bool },           hostileApi = true  },
            { name = "blizz_editbox",     args = { env.ChatFrame1EditBox, S.str },   hostileApi = true  },
            { name = "forbidden_tooltip", args = { forbiddenTooltip, S.str },        hostileApi = true  },
        }
        for _, r in RAW_IPAIRS(state.registryCallbacks) do
            for _, p in RAW_IPAIRS(regPayloads) do
                state.hostileApiReturns = p.hostileApi
                state.currentTrigger = modeLabel .. "|" .. phaseName .. "|REGISTRY:" .. r.event .. "|" .. p.name
                stats.registryDispatches = stats.registryDispatches + 1
                local ok, err = RAW_XPCALL(function()
                    if r.owner ~= nil then
                        r.fn(r.owner, RAW_UNPACK(p.args, 1, 3))
                    else
                        r.fn(RAW_UNPACK(p.args, 1, 3))
                    end
                end, function(e)
                    return RAW_TOSTRING(e) .. "\n" .. (RAW_TRACE and RAW_TRACE("", 2) or "")
                end)
                if not ok then
                    RAW_TABLE.insert(state.errors, {
                        kind = "EVENT_REGISTRY",
                        trigger = state.currentTrigger,
                        origin = r.origin,
                        frame = r.event,
                        error = err,
                    })
                end
            end
            DrainTimers(10)
        end

        -- PILLAR 3C: TooltipDataProcessor.AddTooltipPostCall handlers
        local ttPayloads = {
            { name = "nil_tt_nil_data",      tt = nil,                    data = nil,                             hostileApi = false },
            { name = "secret_tt_secret_data",tt = S.tbl,                  data = S.tbl,                           hostileApi = true  },
            { name = "forbidden_tt",         tt = forbiddenTooltip,       data = { id = 12345, lines = {} },      hostileApi = true  },
            { name = "secret_forb_tt",       tt = secretForbiddenTooltip, data = { id = S.num, lines = S.tbl },   hostileApi = true  },
            { name = "normal_tt_secret_data",tt = normalTooltip,          data = { id = S.num, lines = S.tbl },   hostileApi = true  },
            { name = "normal_tt_secret_own", tt = normalTooltip,          data = { id = 12345 },                  hostileApi = true, setSecretOwner = true },
        }
        for _, tp in RAW_IPAIRS(state.tooltipPostCalls) do
            for _, p in RAW_IPAIRS(ttPayloads) do
                state.hostileApiReturns = p.hostileApi
                if p.setSecretOwner then
                    normalTooltip._owner = S.tbl
                else
                    normalTooltip._owner = forbiddenTooltip
                end
                state.currentTrigger = modeLabel .. "|" .. phaseName .. "|TOOLTIP_POST:" .. RAW_TOSTRING(tp.dataType) .. "|" .. p.name
                stats.tooltipDispatches = stats.tooltipDispatches + 1
                local ok, err = RAW_XPCALL(function()
                    tp.fn(p.tt, p.data)
                end, function(e)
                    return RAW_TOSTRING(e) .. "\n" .. (RAW_TRACE and RAW_TRACE("", 2) or "")
                end)
                if not ok then
                    RAW_TABLE.insert(state.errors, {
                        kind = "TOOLTIP_POST",
                        trigger = state.currentTrigger,
                        origin = tp.origin,
                        frame = "TooltipDataType." .. RAW_TOSTRING(tp.dataType),
                        error = err,
                    })
                end
            end
            normalTooltip._owner = nil
            DrainTimers(10)
        end
    end

    ExecutePhase("OOC", false)
    ExecutePhase("COMBAT", true)

    return stats, state
end

-- ============================================================================
-- RUN BOTH SUITE (15 FILES) AND STANDALONE DYNAMICMARKER
-- ============================================================================
local function ExtractFirstErrorLine(errText)
    local s = RAW_TOSTRING(errText or "")
    local first = s:match("^([^\r\n]+)") or s
    return first
end

local function DedupeErrors(errList)
    local seen = {}
    local out = {}
    for _, e in RAW_IPAIRS(errList) do
        local first = ExtractFirstErrorLine(e.error)
        local key = (e.kind or "") .. "|" .. (e.origin or "") .. "|" .. first
        if not seen[key] then
            seen[key] = { count = 1, sample = e, firstLine = first }
            RAW_TABLE.insert(out, seen[key])
        else
            seen[key].count = seen[key].count + 1
        end
    end
    return out
end

local function DedupeViolations(vList)
    local seen = {}
    local out = {}
    for _, v in RAW_IPAIRS(vList) do
        local key = (v.ownerKind or "") .. "|" .. (v.frame or "") .. "|" .. (v.method or "") .. "|" .. (v.culprit or "")
        if not seen[key] then
            seen[key] = { count = 1, sample = v }
            RAW_TABLE.insert(out, seen[key])
        else
            seen[key].count = seen[key].count + 1
        end
    end
    return out
end

local function PrintPassReport(label, stats, state)
    print(RAW_STRING.format("=== CHAOS PASS: %s ===", label))
    print(RAW_STRING.format(
        "Loaded: %d file(s) | EventFrames: %d | UniqueEvents: %d | EventDispatches: %d",
        stats.filesLoaded, stats.eventFrames, stats.uniqueEvents, stats.eventDispatches))
    print(RAW_STRING.format(
        "Hooks: %d (%d calls) | EventRegistry: %d (%d calls) | TooltipPostCalls: %d (%d calls)",
        stats.hooksCaptured, stats.hookDispatches,
        stats.registryCaptured, stats.registryDispatches,
        stats.tooltipPostCallsCaptured, stats.tooltipDispatches))
    print(RAW_STRING.format(
        "RawErrors: %d (boot=%d) | CombatViolations: %d | SecretUIErrors: %d",
        #state.errors, stats.bootErrors, #state.combatViolations, #state.secretUiErrors))

    local dErrs = DedupeErrors(state.errors)
    if #dErrs > 0 then
        print(RAW_STRING.format("--- Unique Uncaught Errors (%d) ---", #dErrs))
        for i, item in RAW_IPAIRS(dErrs) do
            print(RAW_STRING.format("  [ERR #%d x%d] [%s] origin=%s | trigger=%s",
                i, item.count, item.sample.kind, item.sample.origin, item.sample.trigger))
            print("    msg: " .. item.firstLine)
        end
    end

    local dViols = DedupeViolations(state.combatViolations)
    if #dViols > 0 then
        print(RAW_STRING.format("--- Unique Combat-Lockdown Violations (%d) ---", #dViols))
        for i, item in RAW_IPAIRS(dViols) do
            local v = item.sample
            print(RAW_STRING.format("  [COMBAT #%d x%d] %s(%s):%s() at %s | trigger=%s",
                i, item.count, v.frame, v.ownerKind, v.method, v.culprit, v.trigger))
        end
    end
end

local suiteStats, suiteState = RunChaosPass("DynamicSuite", SUITE_FILES, "DynamicSuite", false)
PrintPassReport("DynamicSuite (Core + UI + 13 Modules)", suiteStats, suiteState)
print("")
local dmStats, dmState = RunChaosPass("StandaloneDynamicMarker", STANDALONE_MARKER_FILES, "DynamicMarker", true)
PrintPassReport("Standalone DynamicMarker", dmStats, dmState)

local totalErrs = #suiteState.errors + #dmState.errors
local totalCombat = #suiteState.combatViolations + #dmState.combatViolations
local totalSecretUI = #suiteState.secretUiErrors + #dmState.secretUiErrors
print("")
print(RAW_STRING.format(
    "OVERALL SUMMARY: UniqueEvents=%d+%d | Hooks=%d+%d | Registry=%d+%d | TooltipPost=%d+%d | Errors=%d | CombatViolations=%d | SecretUIErrors=%d",
    suiteStats.uniqueEvents, dmStats.uniqueEvents,
    suiteStats.hooksCaptured, dmStats.hooksCaptured,
    suiteStats.registryCaptured, dmStats.registryCaptured,
    suiteStats.tooltipPostCallsCaptured, dmStats.tooltipPostCallsCaptured,
    totalErrs, totalCombat, totalSecretUI))

if totalErrs > 0 or totalCombat > 0 or totalSecretUI > 0 then
    os.exit(1)
end
os.exit(0)
