-- ============================================================================
-- Headless Lua 5.1 Regression Suite:
--   1:1 Live Previews (Raid Buffs valid RUNE texture, Top Info Bar capsules,
--   Focus Icons & World Flares previews, mutual exclusion & lifecycle hygiene),
--   Exact 6-HUD Edit HUD Targeting, and 2-Way Back to Suite / Back to Settings
--   Jump + Live Suite Accent Highlight Blink.
-- Pure ASCII Only.
-- ============================================================================

local CORE_PATH   = "DynamicSuite/DynamicSuite_Core.lua"
local UI_PATH     = "DynamicSuite/DynamicSuite_UI.lua"
local PREP_PATH   = "DynamicSuite/Modules/DynamicPrep.lua"
local MARKER_PATH = "DynamicSuite/Modules/DynamicMarker.lua"
local CHAT_PATH   = "DynamicSuite/Modules/DynamicChat.lua"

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

local function BuildMockEnv(opts)
    opts = opts or {}
    local loadedAddons = opts.loadedAddons or {
        DynamicSuite = true,
        DynamicLoad = true,
        DynamicPrep = true,
        DynamicMarker = true,
        DynamicChat = true,
    }
    local itemIcons = opts.itemIcons or {}
    local eventFrames = {}

    local function MakeWidget(frameType, name, parent, inheritsTemplate)
        local w = {
            _type = frameType or "Frame",
            _name = name,
            _parent = parent,
            _hasFont = (frameType ~= "FontString") or (type(inheritsTemplate) == "string" and inheritsTemplate ~= ""),
            _shown = true,
            _alpha = 1.0,
            _scale = 1.0,
            _width = 720,
            _height = 520,
            _left = 100,
            _top = 600,
            _bottom = 80,
            _level = 10,
            _strata = "MEDIUM",
            _text = "",
            _scripts = {},
            _points = {},
            _children = {},
            _regions = {},
            _events = {},
            _enabled = true,
            _mouseOver = false,
            _vScroll = 0,
            _scrollChild = nil,
            _color = nil,
            _backdrop = nil,
            _backdropColor = nil,
            _backdropBorderColor = nil,
            _texture = nil,
        }
        if frameType == "ScrollFrame" then
            w._height = 300
            w._width = 560
        end
        function w:GetObjectType() return self._type end
        function w:Show()
            local was = self._shown
            self._shown = true
            if not was and self._scripts.OnShow then self._scripts.OnShow(self) end
        end
        function w:Hide()
            local was = self._shown
            self._shown = false
            if was and self._scripts.OnHide then self._scripts.OnHide(self) end
        end
        function w:SetShown(v) if v then self:Show() else self:Hide() end end
        function w:IsShown() return self._shown == true end
        function w:IsVisible() return self._shown == true end
        function w:SetAlpha(a) self._alpha = a end
        function w:GetAlpha() return self._alpha end
        function w:SetScale(s) self._scale = s end
        function w:GetScale() return self._scale end
        function w:GetEffectiveScale() return self._scale end
        function w:SetSize(ww, hh) self._width = ww; self._height = hh; self._bottom = self._top - (hh or 0) end
        function w:SetWidth(ww) self._width = ww end
        function w:SetHeight(hh) self._height = hh; self._bottom = self._top - (hh or 0) end
        function w:GetWidth() return self._width end
        function w:GetHeight() return self._height end
        function w:GetLeft() return self._left end
        function w:GetRight() return self._left + (self._width or 0) end
        function w:GetTop() return self._top end
        function w:GetBottom() return self._bottom end
        function w:GetCenter() return self._left + (self._width or 0) / 2, self._bottom + (self._height or 0) / 2 end
        function w:GetRect() return self._left, self._bottom, self._width, self._height end
        function w:GetParent() return self._parent end
        function w:SetParent(p) self._parent = p end
        function w:SetPoint(...) table.insert(self._points, { ... }) end
        function w:ClearAllPoints() self._points = {} end
        function w:GetNumPoints() return #self._points end
        function w:GetPoint(idx)
            local pt = self._points[idx or 1]
            if not pt then return nil end
            return unpack(pt)
        end
        function w:SetAllPoints() end
        function w:SetFrameStrata(s) self._strata = s end
        function w:GetFrameStrata() return self._strata end
        function w:SetFrameLevel(l) self._level = l end
        function w:GetFrameLevel() return self._level end
        function w:Raise() end
        function w:SetToplevel() end
        function w:SetClampedToScreen() end
        function w:SetMovable() end
        function w:SetResizable() end
        function w:SetResizeBounds() end
        function w:RegisterForDrag() end
        function w:StartMoving() end
        function w:StopMovingOrSizing() end
        function w:StartSizing() end
        function w:EnableMouse() end
        function w:EnableMouseWheel() end
        function w:EnableKeyboard() end
        function w:SetPropagateKeyboardInput() end
        function w:SetClipsChildren() end
        function w:SetIgnoreParentAlpha() end
        function w:SetHitRectInsets() end
        function w:SetBackdrop(b) self._backdrop = b end
        function w:GetBackdrop() return self._backdrop end
        function w:SetBackdropColor(r, g, b, a) self._backdropColor = { r, g, b, a } end
        function w:SetBackdropBorderColor(r, g, b, a) self._backdropBorderColor = { r, g, b, a } end
        function w:SetColorTexture(r, g, b, a) self._color = { r = r, g = g, b = b, a = a } end
        function w:SetVertexColor(r, g, b, a) self._vertexColor = { r = r, g = g, b = b, a = a } end
        function w:SetTexture(t) self._texture = t end
        function w:GetTexture() return self._texture end
        function w:SetAtlas(a) self._atlas = a end
        function w:SetTexCoord() end
        function w:SetBlendMode() end
        function w:SetDesaturated() end
        function w:SetSnapToPixelGrid() end
        function w:SetTexelSnappingBias() end
        function w:SetRotation() end
        function w:SetFont(font, size, flags) self._font = { font, size, flags }; self._hasFont = true end
        function w:GetFont() return (self._font and self._font[1]) or "Fonts\\FRIZQT__.TTF", (self._font and self._font[2]) or 12, "" end
        function w:SetFontObject() self._hasFont = true end
        function w:SetText(t) self._text = tostring(t or "") end
        function w:GetText() return self._text or "" end
        function w:SetTextColor(r, g, b, a) self._textColor = { r, g, b, a } end
        function w:GetStringWidth() return (#(self._text or "")) * 6.5 end
        function w:GetUnboundedStringWidth() return (#(self._text or "")) * 6.5 end
        function w:GetStringHeight() return 14 end
        function w:SetJustifyH() end
        function w:SetJustifyV() end
        function w:SetWordWrap() end
        function w:SetMaxLines() end
        function w:SetShadowColor() end
        function w:SetShadowOffset() end
        function w:SetSpacing() end
        function w:SetNonSpaceWrap() end
        function w:SetAutoFocus() end
        function w:SetMultiLine() end
        function w:SetMaxLetters() end
        function w:SetTextInsets() end
        function w:SetCursorPosition() end
        function w:HighlightText() end
        function w:ClearFocus() end
        function w:SetFocus() end
        function w:HasFocus() return false end
        function w:IsMouseOver() return self._mouseOver == true end
        function w:SetEnabled(v) self._enabled = (v == true) end
        function w:Enable() self._enabled = true end
        function w:Disable() self._enabled = false end
        function w:IsEnabled() return self._enabled == true end
        function w:SetChecked(v) self._checked = (v == true) end
        function w:GetChecked() return self._checked == true end
        function w:SetNormalTexture() end
        function w:SetHighlightTexture() end
        function w:SetPushedTexture() end
        function w:SetDisabledTexture() end
        function w:SetNormalFontObject() end
        function w:SetHighlightFontObject() end
        function w:SetAttribute(k, v) self._attrs = self._attrs or {}; self._attrs[k] = v end
        function w:GetAttribute(k) return self._attrs and self._attrs[k] end
        function w:RegisterForClicks() end
        function w:SetScrollChild(c) self._scrollChild = c end
        function w:GetScrollChild() return self._scrollChild end
        function w:SetVerticalScroll(v) self._vScroll = v or 0 end
        function w:GetVerticalScroll() return self._vScroll or 0 end
        function w:GetVerticalScrollRange()
            local ch = self._scrollChild and self._scrollChild._height or 0
            local sh = self._height or 0
            return math.max(0, ch - sh)
        end
        function w:UpdateScrollChildRect() end
        function w:SetOrientation() end
        function w:SetMinMaxValues() end
        function w:SetValueStep() end
        function w:SetObeyStepOnDrag() end
        function w:SetThumbTexture() end
        function w:SetValue() end
        function w:GetValue() return 0 end
        function w:SetScript(ev, fn) self._scripts[ev] = fn end
        function w:GetScript(ev) return self._scripts[ev] end
        function w:HookScript(ev, fn)
            local prev = self._scripts[ev]
            if prev then
                self._scripts[ev] = function(...) prev(...); fn(...) end
            else
                self._scripts[ev] = fn
            end
        end
        function w:Fire(ev, ...)
            if self._scripts[ev] then return self._scripts[ev](self, ...) end
        end
        function w:RegisterEvent(ev)
            self._events[ev] = true
            eventFrames[self] = true
        end
        function w:UnregisterEvent(ev) self._events[ev] = nil end
        function w:UnregisterAllEvents() self._events = {} end
        function w:CreateTexture(texName, layer, inherits)
            local t = MakeWidget("Texture", texName, self, inherits)
            table.insert(self._regions, t)
            return t
        end
        function w:CreateFontString(fsName, layer, inherits)
            local fs = MakeWidget("FontString", fsName, self, inherits)
            table.insert(self._regions, fs)
            return fs
        end
        function w:CreateMaskTexture() return MakeWidget("MaskTexture", nil, self) end
        function w:AddMaskTexture() end
        function w:CreateAnimationGroup()
            return {
                CreateAnimation = function()
                    return {
                        SetFromAlpha = function() end, SetToAlpha = function() end,
                        SetDuration = function() end, SetSmoothing = function() end,
                        SetStartDelay = function() end, SetOrder = function() end,
                    }
                end,
                SetLooping = function() end, Play = function() end, Stop = function() end,
                IsPlaying = function() return false end, SetScript = function() end,
            }
        end
        function w:GetChildren() return unpack(self._children) end
        function w:GetRegions() return unpack(self._regions) end
        if parent and parent._children and frameType ~= "Texture" and frameType ~= "FontString" and frameType ~= "MaskTexture" then
            table.insert(parent._children, w)
        end
        return w
    end

    local UIParent = MakeWidget("Frame", "UIParent", nil)
    UIParent:SetSize(1920, 1080)
    local GameTooltip = MakeWidget("GameTooltip", "GameTooltip", UIParent)
    GameTooltip.SetOwner = function() end
    GameTooltip.ClearLines = function() end
    GameTooltip.SetText = function(self, txt) self._tipTitle = txt end
    GameTooltip.AddLine = function(self, txt) self._tipBody = txt end
    GameTooltip.AddDoubleLine = function() end
    GameTooltip.IsOwned = function() return true end

    local ChatFrame1 = MakeWidget("Frame", "ChatFrame1", UIParent)
    ChatFrame1:SetSize(420, 200)
    ChatFrame1.editBox = MakeWidget("EditBox", "ChatFrame1EditBox", ChatFrame1)

    local env
    env = {
        _G = nil,
        pairs = pairs, ipairs = ipairs, next = next, type = type,
        tostring = tostring, tonumber = tonumber, select = select,
        unpack = unpack, pcall = pcall, xpcall = xpcall, error = error,
        assert = assert, setmetatable = setmetatable, getmetatable = getmetatable,
        rawget = rawget, rawset = rawset,
        math = math, string = string, table = table, os = os,
        date = os.date, time = os.time,
        print = function() end,
        format = string.format,
        strtrim = function(s) return type(s) == "string" and (s:match("^%s*(.-)%s*$") or "") or "" end,
        strsplit = function(delim, str)
            local out = {}
            for part in tostring(str or ""):gmatch("[^" .. delim .. "]+") do out[#out + 1] = part end
            return unpack(out)
        end,
        wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        CopyTable = function(src)
            local function cp(x)
                if type(x) ~= "table" then return x end
                local r = {}
                for k, v in pairs(x) do r[k] = cp(v) end
                return r
            end
            return cp(src)
        end,
        Mixin = function(obj, ...)
            for i = 1, select("#", ...) do
                local m = select(i, ...)
                if type(m) == "table" then
                    for k, v in pairs(m) do obj[k] = v end
                end
            end
            return obj
        end,
        hooksecurefunc = function() end,
        issecretvalue = function() return false end,
        canaccessvalue = function() return true end,
        InCombatLockdown = function() return false end,
        GetTime = function() return 100.0 end,
        GetCursorPosition = function() return 400, 300 end,
        IsMouseButtonDown = function() return false end,
        IsShiftKeyDown = function() return false end,
        IsControlKeyDown = function() return false end,
        IsAltKeyDown = function() return false end,
        GetScreenWidth = function() return 1920 end,
        GetScreenHeight = function() return 1080 end,
        GetPhysicalScreenSize = function() return 1920, 1080 end,
        GetLocale = function() return "enUS" end,
        UnitName = function() return "Dentee" end,
        GetRealmName = function() return "Frostmourne" end,
        UnitClass = function() return "Warrior", "WARRIOR", 1 end,
        UnitFactionGroup = function() return "Alliance" end,
        UnitLevel = function() return 80 end,
        UnitGUID = function() return "Player-3725-00000001" end,
        GetInstanceInfo = function() return "Dornogal", "none", 0, "", 0, 0, false, 0 end,
        IsInInstance = function() return false, "none" end,
        GetSpecialization = function() return 1 end,
        GetSpecializationInfo = function() return 71, "Arms", "", 132355, "DAMAGER" end,
        GetInventoryItemDurability = function() return 100, 100 end,
        GetInventoryItemLink = function() return nil end,
        GetAverageItemLevel = function() return 630, 630 end,
        GetBuildInfo = function() return "12.1.7", "60000", "Dec 8 2026", 120107 end,
        RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43, colorStr = "ffc79c6e" } },
        SOUNDKIT = {
            IG_MAINMENU_OPTION_CHECKBOX_ON = 856,
            IG_CHARACTER_INFO_TAB = 841,
            IG_MAINMENU_OPEN = 850,
            IG_MAINMENU_CLOSE = 851,
        },
        PlaySound = function() end,
        PlaySoundFile = function() end,
        ReloadUI = function() end,
        RegisterStateDriver = function() end,
        UnregisterStateDriver = function() end,
        UIParent = UIParent,
        GameTooltip = GameTooltip,
        UISpecialFrames = {},
        SlashCmdList = {},
        ChatFrame1 = ChatFrame1,
        ChatFrame1EditBox = ChatFrame1.editBox,
        DEFAULT_CHAT_FRAME = ChatFrame1,
        NUM_CHAT_WINDOWS = 1,
        CreateFrame = function(frameType, name, parent, inherits)
            local f = MakeWidget(frameType, name, parent, inherits)
            if name and name ~= "" then env[name] = f end
            return f
        end,
        C_Timer = {
            After = function(delay, fn)
                if delay == 0 and type(fn) == "function" then pcall(fn) end
            end,
            NewTicker = function() return { Cancel = function() end } end,
        },
        C_AddOns = {
            GetAddOnMetadata = function(_, field)
                if field == "Version" then return "2.12.0" end
                if field == "Title" then return "DynamicSuite" end
                return nil
            end,
            IsAddOnLoaded = function(name) return loadedAddons[name] == true, loadedAddons[name] == true end,
            GetNumAddOns = function() return 1 end,
            GetAddOnInfo = function() return "DynamicSuite", "DynamicSuite", "", true, nil, nil, false end,
            GetAddOnEnableState = function(name) return loadedAddons[name] and 2 or 0 end,
            EnableAddOn = function() end,
            DisableAddOn = function() end,
        },
        C_CVar = {
            GetCVar = function() return "0" end,
            GetCVarDefault = function() return "0" end,
            SetCVar = function() end,
        },
        C_Item = {
            GetItemIconByID = function(id) return itemIcons[id] end,
            GetItemCount = function() return 0 end,
            GetItemNameByID = function() return nil end,
            IsEquippableItem = function() return false end,
        },
        C_Container = {
            GetContainerNumSlots = function() return 0 end,
            GetContainerItemInfo = function() return nil end,
        },
        Settings = {
            RegisterCanvasLayoutCategory = function() return { GetID = function() return 1 end } end,
            RegisterAddOnCategory = function() end,
        },
    }
    env._G = env

    local ctrl = {
        env = env,
        fireEvent = function(ev, ...)
            for fr in pairs(eventFrames) do
                if fr._events and fr._events[ev] and fr._scripts and fr._scripts.OnEvent then
                    pcall(fr._scripts.OnEvent, fr, ev, ...)
                end
            end
        end,
        setItemIcons = function(tbl) itemIcons = tbl or {} end,
    }
    return env, ctrl
end

local function LoadLua(env, path, ...)
    local chunk, err = loadfile(path)
    assertTrue(chunk ~= nil, "Failed to load " .. path .. ": " .. tostring(err))
    setfenv(chunk, env)
    return chunk(...)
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

-- ============================================================================
-- T01: Raid Buffs Preview (Valid RUNE texture, 1:1 settings, tab switch & combat hide)
-- ============================================================================
RunTest("T01: Raid Buffs preview resolves valid RUNE texture, respects settings, and hides on tab switch/combat", function()
    local env, ctrl = BuildMockEnv({
        itemIcons = { [259085] = 4549102 }
    })
    local addonTable = {}
    LoadLua(env, CORE_PATH, "DynamicSuite", addonTable)
    LoadLua(env, UI_PATH, "DynamicSuite", addonTable)
    LoadLua(env, PREP_PATH, "DynamicSuite", {})

    local f = addonTable.CreateMainConfigUI()
    local DPrep = env.DynamicPrep
    assertTrue(DPrep ~= nil, "DynamicPrep loaded")
    DPrep.db = DPrep.db or {}
    DPrep.db.raidBuffs = DPrep.db.raidBuffs or {
        enabled = true,
        trackClassBuffs = true,
        trackFlasks = true,
        trackOils = true,
        trackFood = true,
        trackRunes = true,
        iconSize = 44,
        iconSpacing = 10,
        orientation = "HORIZONTAL",
        hudScale = 1.0,
        hudOpacity = 0.95,
        hudBorderStyle = "ACCENT",
    }

    -- 1. Verify RUNE icon resolution with C_Item.GetItemIconByID AND fallback
    local resolvedLive = DPrep._ResolveValidPreviewItemIcon({ 259085, 224572 }, 134419)
    assertEqual(resolvedLive, 4549102, "RUNE icon uses C_Item.GetItemIconByID when available")
    ctrl.setItemIcons({})
    local resolvedFallback = DPrep._ResolveValidPreviewItemIcon({ 259085, 224572 }, 134419)
    assertEqual(resolvedFallback, 134419, "RUNE icon falls back to verified FileDataID 134419 (never 5764478 or nil)")

    -- 2. Open Raid Buffs Preview -> verify RUNE tile has valid texture and matches enabled trackers
    DPrep:ToggleRaidBuffsPreview()
    assertTrue(addonTable.UI.IsTopLivePreviewActive("DynamicPrepRaidBuffsPreview"), "Raid Buffs preview attached to top preview host")
    local host = DPrep._raidBuffsPreviewHost
    assertTrue(host and type(host._renderedTiles) == "table" and #host._renderedTiles == 5, "All 5 enabled Raid Buff tiles rendered")
    local runeTile = host._renderedTiles[5]
    assertTrue(runeTile and runeTile.icon ~= nil and runeTile.icon ~= 5764478 and runeTile.icon ~= 134400,
        "RUNE tile has valid non-broken FileDataID (got " .. tostring(runeTile and runeTile.icon) .. ")")

    -- 3. Disable Oils & Runes -> live refresh reflects only the 3 remaining trackers
    DPrep.db.raidBuffs.trackOils = false
    DPrep.db.raidBuffs.trackRunes = false
    DPrep.db.raidBuffs.orientation = "VERTICAL"
    DPrep:RefreshRaidBuffsTopPreview()
    assertEqual(#host._renderedTiles, 3, "Raid Buffs preview matches enabled tracker count (3)")
    assertEqual(host._orientation, "VERTICAL", "Raid Buffs preview reflects live VERTICAL orientation")

    -- 4. Opening Top Info Bar preview automatically hides Raid Buffs preview (mutual exclusion)
    DPrep:ToggleTopBarLivePreview()
    assertTrue(not addonTable.UI.IsTopLivePreviewActive("DynamicPrepRaidBuffsPreview"), "Opening Top Info Bar preview hides Raid Buffs preview")
    assertTrue(not DPrep.previewRaidBuffs, "previewRaidBuffs flag reset cleanly on mutual exclusion")
    assertTrue(addonTable.UI.IsTopLivePreviewActive("DynamicPrepBarPreview"), "Top Info Bar preview is now active")

    -- 5. Switching sub-tabs hides active preview
    DPrep:SelectSubTab(2, false)
    assertTrue(not addonTable.UI.IsTopLivePreviewActive(), "Switching sub-tabs hides active preview")

    -- 6. Entering combat hides active preview
    DPrep:ToggleRaidBuffsPreview()
    assertTrue(addonTable.UI.IsTopLivePreviewActive("DynamicPrepRaidBuffsPreview"), "Raid Buffs preview re-opened")
    ctrl.fireEvent("PLAYER_REGEN_DISABLED")
    assertTrue(not addonTable.UI.IsTopLivePreviewActive(), "Entering combat hides active preview")
end)

-- ============================================================================
-- T02: Top Info Bar 1:1 Live Preview (Framed Capsules, Order, Border, Colour Theme)
-- ============================================================================
RunTest("T02: Top Info Bar preview renders 1:1 capsules in exact order with live border and colour theme", function()
    local env = BuildMockEnv()
    local addonTable = {}
    LoadLua(env, CORE_PATH, "DynamicSuite", addonTable)
    LoadLua(env, UI_PATH, "DynamicSuite", addonTable)
    LoadLua(env, PREP_PATH, "DynamicSuite", {})

    addonTable.CreateMainConfigUI()
    local DPrep = env.DynamicPrep
    DPrep.db = DPrep.db or {}
    DPrep.db.segmentOrder = { "fps", "ping", "primary", "stats" }
    DPrep.db.segments = { fps = true, ping = true, primary = true, stats = false }
    DPrep.db.hudBorderStyle = "DARK"
    DPrep.db.barColorTheme = "MONOCHROME"
    DPrep.db.barScale = 1.10
    DPrep.db.barOpacity = 0.85

    DPrep:ToggleTopBarLivePreview()
    local host = DPrep._topBarPreviewHost
    assertTrue(host ~= nil and type(host._renderedCapsules) == "table", "Top Info Bar preview rendered capsules")
    assertEqual(#host._renderedCapsules, 3, "Only enabled capsules (3) rendered")
    assertEqual(host._renderedCapsules[1].key, "fps", "1st capsule matches segmentOrder[1]")
    assertEqual(host._renderedCapsules[2].key, "ping", "2nd capsule matches segmentOrder[2]")
    assertEqual(host._renderedCapsules[3].key, "primary", "3rd capsule matches segmentOrder[3]")
    assertTrue(not tostring(host._renderedCapsules[1].text):find("Active Items", 1, true), "Does NOT use legacy Active Items placeholder text")
    assertEqual(host._barBorderStyle, "DARK", "Preview reflects DARK border style")
    assertEqual(host._barColorTheme, "MONOCHROME", "Preview reflects MONOCHROME colour theme")

    -- Reorder & restyle -> live refresh updates capsules immediately
    DPrep.db.segmentOrder = { "primary", "fps", "ping", "stats" }
    DPrep.db.segments.stats = true
    DPrep.db.hudBorderStyle = "ACCENT"
    DPrep.db.barColorTheme = "PRIORITY_GLOW"
    DPrep:RefreshTopBarLivePreview()
    assertEqual(#host._renderedCapsules, 4, "Newly enabled capsule appears immediately")
    assertEqual(host._renderedCapsules[1].key, "primary", "Reordered capsule moves to position 1")
    assertEqual(host._barBorderStyle, "ACCENT", "Updated border style reflected")
    assertEqual(host._barColorTheme, "PRIORITY_GLOW", "Updated colour theme reflected")
end)

-- ============================================================================
-- T03: Focus Icons & World Flares 1:1 Previews (Orientation, Border, Order, Hygiene)
-- ============================================================================
RunTest("T03: Focus Icons & World Flares previews match live orientation, border, order, and hide on tab switch", function()
    local env = BuildMockEnv()
    local addonTable = {}
    LoadLua(env, CORE_PATH, "DynamicSuite", addonTable)
    LoadLua(env, UI_PATH, "DynamicSuite", addonTable)
    LoadLua(env, MARKER_PATH, "DynamicSuite", {})

    addonTable.CreateMainConfigUI()
    local DM = env.DynamicMarker
    assertTrue(DM ~= nil, "DynamicMarker loaded")
    DM.db = DM.db or {}
    DM.db.iconOrder = { 8, 7, 6, 5, 4, 3, 2, 1 }
    DM.db.targetBarOrientation = "VERTICAL"
    DM.db.targetBarBorderStyle = "NONE"
    DM.db.targetBarScale = 1.05
    DM.db.targetBarOpacity = 0.90

    DM:ShowTopBarPreview("TARGET", "DUNGEONS")
    local host = DM._lastPreviewHost
    assertTrue(host ~= nil, "DynamicMarker Focus Icons preview host rendered")
    assertEqual(host._orientation, "VERTICAL", "Focus Icons preview uses live VERTICAL orientation")
    assertEqual(host._borderStyle, "NONE", "Focus Icons preview uses live NONE border style")
    assertEqual(host._renderedOrder[1], 8, "Focus Icons preview respects custom iconOrder[1]=8")
    assertEqual(host.barHolder.cells[1].icon:GetTexture(), "Interface\\TargetingFrame\\UI-RaidTargetingIcons", "Valid RaidTargetingIcons texture")

    -- Switch to World Flares preview -> replaces Focus Icons preview cleanly
    DM.db.flareBarOrientation = "HORIZONTAL"
    DM.db.flareBarBorderStyle = "DARK"
    DM:ShowTopBarPreview("FLARE")
    assertEqual(host._barKind, "FLARE", "World Flares preview active")
    assertEqual(host._orientation, "HORIZONTAL", "World Flares preview uses live HORIZONTAL orientation")
    assertEqual(host._borderStyle, "DARK", "World Flares preview uses live DARK border style")

    -- Entering HUD Edit Mode hides active preview cleanly
    addonTable.EnterHudEditMode("FLARE")
    assertTrue(not addonTable.UI.IsTopLivePreviewActive(), "Entering HUD Edit Mode hides active top preview")
    addonTable.ExitHudEditMode(false)
end)

-- ============================================================================
-- T04: Exact Edit HUD Targeting Across All 6 Canonical HUDs
-- ============================================================================
RunTest("T04: Launching Edit HUD from each of the 6 HUD owner sections selects that exact HUD (never defaulting to Alert Toast)", function()
    local env = BuildMockEnv()
    local addonTable = {}
    LoadLua(env, CORE_PATH, "DynamicSuite", addonTable)
    LoadLua(env, UI_PATH, "DynamicSuite", addonTable)
    LoadLua(env, PREP_PATH, "DynamicSuite", {})
    LoadLua(env, MARKER_PATH, "DynamicSuite", {})
    LoadLua(env, CHAT_PATH, "DynamicSuite", {})

    local f = addonTable.CreateMainConfigUI()
    local cases = {
        { input = "TOAST",      expected = "TOAST",     label = "Alert Toast" },
        { input = "PREP",       expected = "PREP",      label = "Prep Bar" },
        { input = "prepBuffs",  expected = "prepBuffs", label = "Prep Raid Buffs" },
        { input = "RAID_BUFFS", expected = "prepBuffs", label = "Prep Raid Buffs" },
        { input = "TARGET",     expected = "TARGET",    label = "Focus Icons" },
        { input = "MARKER",     expected = "TARGET",    label = "Focus Icons" },
        { input = "FLARE",      expected = "FLARE",     label = "World Flare Bar" },
        { input = "CHAT",       expected = "CHAT",      label = "Chat Frame" },
    }
    for _, tc in ipairs(cases) do
        addonTable.EnterHudEditMode(tc.input)
        assertEqual(addonTable.selectedHudTarget, tc.expected, "EnterHudEditMode('" .. tc.input .. "') selects " .. tc.expected)
        local modal = addonTable.GetEditModeInspectorModal()
        assertTrue(modal and modal:IsShown(), "HUD Edit inspector modal shown for " .. tc.input)
        assertEqual(modal.hudSelectorBtn.label:GetText(), tc.label, "Inspector selector shows '" .. tc.label .. "' for " .. tc.input)
        addonTable.ExitHudEditMode(false)
    end

    -- Also verify DynamicMarker:ToggleHudEditMode("TargetBar") and ("FlareBar") route accurately
    env.DynamicMarker:ToggleHudEditMode("TargetBar")
    assertEqual(addonTable.selectedHudTarget, "TARGET", "DynamicMarker Focus Icons Edit HUD selects TARGET")
    addonTable.ExitHudEditMode(false)
    env.DynamicMarker:ToggleHudEditMode("FlareBar")
    assertEqual(addonTable.selectedHudTarget, "FLARE", "DynamicMarker World Flares Edit HUD selects FLARE")
    addonTable.ExitHudEditMode(false)
end)

-- ============================================================================
-- T05: 2-Way Back to Suite Jump + Highlight Blink (Suite 6 HUDs + Standalone DynamicMarker)
-- ============================================================================
RunTest("T05: Back to Suite jumps to exact owner module/sub-tab with highlight blink across all 6 HUDs + standalone DynamicMarker", function()
    local env = BuildMockEnv()
    local addonTable = {}
    LoadLua(env, CORE_PATH, "DynamicSuite", addonTable)
    LoadLua(env, UI_PATH, "DynamicSuite", addonTable)
    LoadLua(env, PREP_PATH, "DynamicSuite", {})
    LoadLua(env, MARKER_PATH, "DynamicSuite", {})
    LoadLua(env, CHAT_PATH, "DynamicSuite", {})

    local f = addonTable.CreateMainConfigUI()

    -- Verify every single one of the 6 HUD targets routes Back to Suite accurately
    local suiteTargets = {
        { key = "TOAST",     tip = "Return to Suite Studio Alert Toast settings" },
        { key = "PREP",      tip = "Return to Prep Top Info Bar settings",   mod = "DynamicPrep",   tab = 1 },
        { key = "prepBuffs", tip = "Return to Prep Raid Buffs settings",     mod = "DynamicPrep",   tab = 2 },
        { key = "TARGET",    tip = "Return to Marker Focus Icons settings",  mod = "DynamicMarker", tab = 1 },
        { key = "FLARE",     tip = "Return to Marker World Flares settings", mod = "DynamicMarker", tab = 2 },
        { key = "CHAT",      tip = "Return to Chat Window settings",         mod = "DynamicChat",   tab = 2 },
    }
    for _, st in ipairs(suiteTargets) do
        addonTable.EnterHudEditMode(st.key)
        local modal = addonTable.GetEditModeInspectorModal()
        assertEqual(modal.backBtn._targetLabel, st.tip, "Back to Suite tooltip matches " .. st.key)
        modal.backBtn:Fire("OnClick")
        assertTrue(not addonTable._isHudEditModeActive, "HUD Edit Mode exited cleanly from " .. st.key)
        assertTrue(f:IsShown(), "Main DynamicSuite frame reopened from " .. st.key)
        if st.key == "TOAST" then
            assertTrue(f.themeView:IsShown(), "TOAST returns to Suite Studio Theme View")
            local hl = addonTable.GetSearchHighlightFrame()
            assertTrue(hl and hl:IsShown(), "TOAST triggers highlight blink on Alert Toast section")
            assertEqual(addonTable.GetLastHighlightedCard(), f._studioSectionCards.toast, "TOAST highlights toastSectionCard")
        else
            local modObj = env[st.mod]
            if st.mod == "DynamicPrep" or st.mod == "DynamicMarker" then
                assertEqual(modObj.db and modObj.db.activeSubTab, st.tab, st.key .. " selects sub-tab " .. tostring(st.tab))
            end
            local hl = addonTable.GetSearchHighlightFrame()
            assertTrue(hl and hl:IsShown(), st.key .. " triggers Live Suite Accent highlight blink")
            assertTrue(addonTable.GetLastHighlightedCard() ~= nil, st.key .. " highlighted target section card")
        end
    end

    -- Standalone DynamicMarker Back to Settings parity (Focus Icons -> Tab 1, World Flares -> Tab 2)
    local envM = BuildMockEnv({ loadedAddons = { DynamicMarker = true } })
    LoadLua(envM, MARKER_PATH, "DynamicMarker", {})
    local DM = envM.DynamicMarker
    assertTrue(DM ~= nil, "Standalone DynamicMarker loaded")
    DM.db = DM.db or {}
    DM.suiteGlobal = DM.suiteGlobal or { window = { width = 980, height = 680 } }
    DM:EnsureStandaloneShell()
    DM:BuildWorkspace(DM.shellFrame.content)

    DM:SetEditMode(true, { selectedHUDKey = "TargetBar", explicitFromCard = true })
    assertEqual(DM.editInspector.backBtn.tooltipTitle, "Return to Focus Icons settings", "Standalone TargetBar tooltip")
    DM.editInspector.backBtn:Fire("OnClick")
    assertTrue(not DM.isEditMode, "Standalone HUD Edit exited cleanly for TargetBar")
    assertEqual(DM.db.activeSubTab, 1, "Standalone TargetBar Back to Settings opens Tab 1")
    assertEqual(DM._lastHighlightedCard, DM._p1HudSection, "Standalone TargetBar highlights Focus Icons HUD section")
    assertTrue(DM._highlightFrame and DM._highlightFrame:IsShown(), "Standalone highlight pulse is active for Tab 1")

    DM:SetEditMode(true, { selectedHUDKey = "FlareBar", explicitFromCard = true })
    assertEqual(DM.editInspector.backBtn.tooltipTitle, "Return to World Flares settings", "Standalone FlareBar tooltip")
    DM.editInspector.backBtn:Fire("OnClick")
    assertTrue(not DM.isEditMode, "Standalone HUD Edit exited cleanly for FlareBar")
    assertEqual(DM.db.activeSubTab, 2, "Standalone FlareBar Back to Settings opens Tab 2")
    assertEqual(DM._lastHighlightedCard, DM._p2HudSection, "Standalone FlareBar highlights World Flares HUD section")
    assertTrue(DM._highlightFrame and DM._highlightFrame:IsShown(), "Standalone highlight pulse is active for Tab 2")
end)

-- ============================================================================
-- T06: Live Preview Lifecycle Dismissal (Closer Registry, Tab/Rail/Studio Switch,
--      Standalone Marker Parity & Focus Icons Dungeons/PvP Zone Buttons)
-- ============================================================================
RunTest("T06: Live previews auto-dismiss on tab/rail/Studio switch & standalone hide, and Dungeons/PvP pills render cleanly", function()
    local env = BuildMockEnv()
    local addonTable = {}
    LoadLua(env, CORE_PATH, "DynamicSuite", addonTable)
    LoadLua(env, UI_PATH, "DynamicSuite", addonTable)
    LoadLua(env, MARKER_PATH, "DynamicSuite", {})
    LoadLua(env, PREP_PATH, "DynamicSuite", {})

    local f = addonTable.CreateMainConfigUI()
    f:Show()
    assertTrue(type(addonTable.UI.RegisterLivePreviewCloser) == "function", "UI.RegisterLivePreviewCloser exposed")
    assertTrue(type(addonTable.UI.CloseAllLivePreviews) == "function", "UI.CloseAllLivePreviews exposed")

    -- Open DynamicMarker embedded in Suite
    addonTable.OpenPeerModule("DynamicMarker")
    local DM = env.DynamicMarker
    assertTrue(DM._p1PrevBtn ~= nil and DM._p2PrevBtn ~= nil, "DynamicMarker preview toggle buttons created")

    -- (a) Open Focus Icons preview -> verify Dungeons width & PvP casing
    DM:SelectSubTab(1, false)
    DM:ToggleTopBarPreview("TARGET")
    assertTrue(addonTable.UI.IsTopLivePreviewActive("DynamicMarkerTopPreview"), "Focus Icons preview active in Suite")
    assertEqual(DM._p1PrevBtn.Text:GetText(), "Hide Bar Preview", "Focus Icons button shows Hide Bar Preview")
    local host = DM._lastPreviewHost
    assertTrue(host and type(host.simBtns) == "table" and #host.simBtns == 5, "All 5 zone simulation buttons exist")
    local foundDungeons, foundPvP = nil, nil
    for _, sb in ipairs(host.simBtns) do
        local txt = sb.Text and sb.Text:GetText() or ""
        assertTrue(txt ~= "Pvp", "Zone button never uses incorrect 'Pvp' casing")
        if txt == "Dungeons" then foundDungeons = sb end
        if txt == "PvP" then foundPvP = sb end
    end
    assertTrue(foundDungeons ~= nil, "Zone button shows full 'Dungeons' label")
    assertTrue((foundDungeons:GetWidth() or 0) >= ((foundDungeons.Text:GetStringWidth() or 52) + 16),
        "Dungeons pill width fits full untruncated label (width=" .. tostring(foundDungeons:GetWidth()) .. ")")
    assertTrue(foundPvP ~= nil, "Zone button shows exact 'PvP' casing")

    -- Switching from Tab 1 -> Tab 2 hides Focus Icons preview & resets button label
    DM:SelectSubTab(2, false)
    assertTrue(not addonTable.UI.IsTopLivePreviewActive(), "Switching Marker Tab 1 -> Tab 2 hides Focus Icons preview")
    assertEqual(DM._topPreviewKind, nil, "DM._topPreviewKind cleared on Tab 1 -> Tab 2")
    assertEqual(DM._p1PrevBtn.Text:GetText(), "Preview Bar Above Window", "Focus Icons button label reset")

    -- Open World Flares preview on Tab 2 -> switching to Tab 3 hides it & resets button label
    DM:ToggleTopBarPreview("FLARE")
    assertTrue(addonTable.UI.IsTopLivePreviewActive("DynamicMarkerTopPreview"), "World Flares preview active on Tab 2")
    assertEqual(DM._p2PrevBtn.Text:GetText(), "Hide Flares Preview", "World Flares button shows Hide Flares Preview")
    DM:SelectSubTab(3, false)
    assertTrue(not addonTable.UI.IsTopLivePreviewActive(), "Switching Marker Tab 2 -> Tab 3 hides World Flares preview")
    assertEqual(DM._p2PrevBtn.Text:GetText(), "Preview Flares Above Window", "World Flares button label reset")

    -- (b) Opening Focus Icons preview and switching to another Left Suite Rail module (Prep) or Suite Studio hides it
    DM:SelectSubTab(1, false)
    DM:ToggleTopBarPreview("TARGET")
    assertTrue(addonTable.UI.IsTopLivePreviewActive("DynamicMarkerTopPreview"), "Focus Icons preview re-opened")
    addonTable.OpenPeerModule("DynamicPrep")
    assertTrue(not addonTable.UI.IsTopLivePreviewActive(), "Switching to DynamicPrep hides Marker Focus Icons preview")
    assertEqual(DM._p1PrevBtn.Text:GetText(), "Preview Bar Above Window", "Marker button label reset after switching to Prep")

    -- Switching from Marker to Suite Studio also hides preview
    addonTable.OpenPeerModule("DynamicMarker")
    DM:SelectSubTab(1, false)
    DM:ToggleTopBarPreview("TARGET")
    assertTrue(addonTable.UI.IsTopLivePreviewActive("DynamicMarkerTopPreview"), "Focus Icons preview open before Studio switch")
    addonTable.OpenWorkspaceView("THEME_STUDIO")
    assertTrue(not addonTable.UI.IsTopLivePreviewActive(), "Opening Suite Studio hides Marker Focus Icons preview")

    -- (c) DynamicPrep Top Info Bar & Raid Buffs previews hide on tab switch and module switch with button label reset
    addonTable.OpenPeerModule("DynamicPrep")
    local DPrep = env.DynamicPrep
    DPrep:SelectSubTab(1, false)
    DPrep:ToggleTopBarLivePreview()
    assertTrue(addonTable.UI.IsTopLivePreviewActive("DynamicPrepBarPreview"), "Prep Top Info Bar preview active")
    assertEqual(DPrep.workspaceFrame.topBarPrevBtn.txt:GetText(), "Hide Preview", "Top Info Bar button shows Hide Preview")
    DPrep:SelectSubTab(2, false)
    assertTrue(not addonTable.UI.IsTopLivePreviewActive(), "Switching Prep Tab 1 -> Tab 2 hides Top Info Bar preview")
    assertEqual(DPrep.workspaceFrame.topBarPrevBtn.txt:GetText(), "Preview Above Window", "Top Info Bar button label reset")

    DPrep:ToggleRaidBuffsPreview()
    assertTrue(addonTable.UI.IsTopLivePreviewActive("DynamicPrepRaidBuffsPreview"), "Prep Raid Buffs preview active on Tab 2")
    assertEqual(DPrep.workspaceFrame.raidBuffsPreviewBtn.txt:GetText(), "Hide Buff Preview", "Raid Buffs button shows Hide Buff Preview")
    DPrep:SelectSubTab(3, false)
    assertTrue(not addonTable.UI.IsTopLivePreviewActive(), "Switching Prep Tab 2 -> Tab 3 hides Raid Buffs preview")
    assertEqual(DPrep.workspaceFrame.raidBuffsPreviewBtn.txt:GetText(), "Preview Raid Buffs", "Raid Buffs button label reset")

    -- Switching away from Prep to Suite Studio hides Raid Buffs preview too
    DPrep:SelectSubTab(2, false)
    DPrep:ToggleRaidBuffsPreview()
    assertTrue(addonTable.UI.IsTopLivePreviewActive("DynamicPrepRaidBuffsPreview"), "Raid Buffs preview re-opened")
    addonTable.OpenWorkspaceView("THEME_STUDIO")
    assertTrue(not addonTable.UI.IsTopLivePreviewActive(), "Switching from Prep to Suite Studio hides Raid Buffs preview")
    assertEqual(DPrep.workspaceFrame.raidBuffsPreviewBtn.txt:GetText(), "Preview Raid Buffs", "Raid Buffs button reset on module switch")

    -- Standalone DynamicMarker parity: tab switch & shell close hide preview and reset button label
    local envM = BuildMockEnv({ loadedAddons = { DynamicMarker = true } })
    LoadLua(envM, MARKER_PATH, "DynamicMarker", {})
    local sDM = envM.DynamicMarker
    sDM.db = sDM.db or {}
    sDM.suiteGlobal = sDM.suiteGlobal or { window = { width = 980, height = 680 } }
    sDM:EnsureStandaloneShell()
    sDM.shellFrame:Show()
    sDM:BuildWorkspace(sDM.shellFrame.content)
    sDM:SelectSubTab(1, false)
    sDM:ToggleTopBarPreview("TARGET")
    assertTrue(sDM._standalonePreviewFrame and sDM._standalonePreviewFrame:IsShown(), "Standalone Focus Icons preview shown")
    sDM:SelectSubTab(2, false)
    assertTrue(not sDM._standalonePreviewFrame:IsShown(), "Standalone Tab 1 -> Tab 2 hides Focus Icons preview")
    assertEqual(sDM._p1PrevBtn.Text:GetText(), "Preview Bar Above Window", "Standalone Focus Icons button label reset")
    sDM:ToggleTopBarPreview("FLARE")
    assertTrue(sDM._standalonePreviewFrame:IsShown(), "Standalone World Flares preview shown on Tab 2")
    sDM.shellFrame:Hide()
    assertTrue(not sDM._standalonePreviewFrame:IsShown(), "Hiding standalone DynamicMarker shell hides World Flares preview")
    assertEqual(sDM._p2PrevBtn.Text:GetText(), "Preview Flares Above Window", "Standalone World Flares button label reset")
    sDM.shellFrame:Show()
    sDM:ToggleTopBarPreview("FLARE")
    assertTrue(sDM._standalonePreviewFrame:IsShown(), "Standalone World Flares preview re-opened before Minimize")
    sDM.shellFrame:Minimize()
    assertTrue(not sDM._standalonePreviewFrame:IsShown(), "Minimising standalone DynamicMarker shell hides World Flares preview")
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
os.exit(0)
