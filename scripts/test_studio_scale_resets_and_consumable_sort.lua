-- ============================================================================
-- Headless Lua 5.1 Regression Suite:
--   Hub Window Scale Drag Deferral, Safe Resets & Uninstall Cleanup,
--   Suite Studio Section Parity & Silent Tab Clicks,
--   Unified Consumable Rank Sorting (DynamicBags & DynamicPrep) & DynamicHeal.
-- Pure ASCII Only.
-- ============================================================================

local CORE_PATH   = "DynamicSuite/DynamicSuite_Core.lua"
local UI_PATH     = "DynamicSuite/DynamicSuite_UI.lua"
local MARKER_PATH = "DynamicSuite/Modules/DynamicMarker.lua"
local BAGS_PATH   = "DynamicSuite/Modules/DynamicBags.lua"
local PREP_PATH   = "DynamicSuite/Modules/DynamicPrep.lua"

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

local function assertNear(actual, expected, tol, msg)
    if math.abs((tonumber(actual) or 0) - (tonumber(expected) or 0)) > (tol or 0.005) then
        error(string.format("ASSERTION FAILED: %s (expected=%.4f +/- %.4f, actual=%.4f)",
            tostring(msg), tonumber(expected) or 0, tonumber(tol) or 0.005, tonumber(actual) or 0), 2)
    end
end

local function BuildMockEnv(opts)
    opts = opts or {}
    local loadedAddons = opts.loadedAddons or { DynamicSuite = true, DynamicLoad = true }
    local cursorX, cursorY = 200, 300
    local leftMouseDown = true
    local playSoundCount = 0
    local reloadCount = 0
    local setCVarCalls = {}
    local cvarDefaults = opts.cvarDefaults or {}
    local bagItems = opts.bagItems or {}
    local itemCounts = opts.itemCounts or {}
    local itemNames = opts.itemNames or {}
    local itemInstant = opts.itemInstant or {}
    local itemCraftQ = opts.itemCraftQ or {}
    local itemTooltips = opts.itemTooltips or {}
    local macros = {}

    local function MakeWidget(frameType, name, parent, inheritsTemplate)
        local w = {
            _type = frameType or "Frame",
            _name = name,
            _parent = parent,
            _hasFont = (frameType ~= "FontString") or (type(inheritsTemplate) == "string" and inheritsTemplate ~= ""),
            _shown = true,
            _alpha = 1.0,
            _scale = 1.0,
            _scaleSetCalls = 0,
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
            _focused = false,
            _enabled = true,
            _mouseOver = false,
            _vScroll = 0,
            _scrollChild = nil,
            _color = nil,
            _backdropColor = nil,
            _texture = nil,
            _sliderMin = 0,
            _sliderMax = 1,
            _sliderVal = 0,
            _sliderStep = 0.05,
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
        function w:SetScale(s)
            self._scale = s
            self._scaleSetCalls = (self._scaleSetCalls or 0) + 1
        end
        function w:GetScale() return self._scale end
        function w:GetEffectiveScale() return self._scale end
        function w:SetSize(ww, hh)
            self._width = ww
            self._height = hh
            self._bottom = self._top - (hh or 0)
        end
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
        function w:SetBackdrop() end
        function w:SetBackdropColor(r, g, b, a) self._backdropColor = { r, g, b, a } end
        function w:SetBackdropBorderColor() end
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
        function w:ClearFocus()
            if self._focused then
                self._focused = false
                if self._scripts.OnEditFocusLost then self._scripts.OnEditFocusLost(self) end
            end
        end
        function w:SetFocus()
            self._focused = true
            if self._scripts.OnEditFocusGained then self._scripts.OnEditFocusGained(self) end
        end
        function w:HasFocus() return self._focused == true end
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
        function w:SetMinMaxValues(mn, mx) self._sliderMin = mn; self._sliderMax = mx end
        function w:GetMinMaxValues() return self._sliderMin, self._sliderMax end
        function w:SetValueStep(s) self._sliderStep = s end
        function w:SetObeyStepOnDrag() end
        function w:SetThumbTexture(t) self._thumbTex = t end
        function w:SetValue(v)
            self._sliderVal = v
            if self._scripts.OnValueChanged then self._scripts.OnValueChanged(self, v) end
        end
        function w:GetValue() return self._sliderVal end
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
        function w:RegisterEvent() end
        function w:UnregisterEvent() end
        function w:UnregisterAllEvents() end
        function w:CreateTexture(texName, layer, inherits, subLevel)
            local t = MakeWidget("Texture", texName, self, inherits)
            table.insert(self._regions, t)
            return t
        end
        function w:CreateFontString(fsName, layer, inherits)
            local fs = MakeWidget("FontString", fsName, self, inherits)
            table.insert(self._regions, fs)
            return fs
        end
        function w:CreateMaskTexture()
            local mt = MakeWidget("MaskTexture", nil, self)
            return mt
        end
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
        if parent and parent._children then table.insert(parent._children, w) end
        return w
    end

    local UIParent = MakeWidget("Frame", "UIParent", nil)
    UIParent:SetSize(1920, 1080)
    local GameTooltip = MakeWidget("GameTooltip", "GameTooltip", UIParent)
    GameTooltip.SetOwner = function() end
    GameTooltip.ClearLines = function() end
    GameTooltip.AddLine = function() end
    GameTooltip.AddDoubleLine = function() end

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
        GetCursorPosition = function() return cursorX, cursorY end,
        IsMouseButtonDown = function(btn)
            if btn == "LeftButton" then return leftMouseDown end
            return false
        end,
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
        GetBuildInfo = function() return "12.1.7", "60000", "Dec 8 2026", 120107 end,
        RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } },
        SOUNDKIT = {
            IG_MAINMENU_OPTION_CHECKBOX_ON = 856,
            IG_CHARACTER_INFO_TAB = 841,
            IG_MAINMENU_OPEN = 850,
            IG_MAINMENU_CLOSE = 851,
        },
        PlaySound = function() playSoundCount = playSoundCount + 1 end,
        PlaySoundFile = function() playSoundCount = playSoundCount + 1 end,
        ReloadUI = function() reloadCount = reloadCount + 1 end,
        FCF_ResetChatWindows = function() end,
        UIParent = UIParent,
        GameTooltip = GameTooltip,
        UISpecialFrames = {},
        SlashCmdList = {},
        ChatFrame1 = MakeWidget("Frame", "ChatFrame1", UIParent),
        DEFAULT_CHAT_FRAME = MakeWidget("Frame", "ChatFrame1", UIParent),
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
            GetCVar = function(k) return setCVarCalls[k] or cvarDefaults[k] or "0" end,
            GetCVarDefault = function(k) return cvarDefaults[k] or "default_" .. tostring(k) end,
            SetCVar = function(k, v) setCVarCalls[k] = tostring(v) end,
        },
        C_Container = {
            GetContainerNumSlots = function(bag)
                local b = bagItems[bag]
                return b and #b or 0
            end,
            GetContainerItemInfo = function(bag, slot)
                local b = bagItems[bag]
                return b and b[slot] or nil
            end,
        },
        C_Item = {
            GetItemCount = function(id) return itemCounts[id] or 0 end,
            GetItemNameByID = function(id) return itemNames[id] end,
            GetItemIconByID = function() return 134400 end,
            GetItemQualityByID = function() return 2 end,
            GetItemInfoInstant = function(idOrLink)
                local id = tonumber(idOrLink) or tonumber(tostring(idOrLink or ""):match("item:(%d+)"))
                local meta = id and itemInstant[id] or nil
                if meta then
                    return id, meta.itemType or "Consumable", meta.itemSubType or "", meta.invType or "", 134400, meta.classID or 0, meta.subClassID or 0
                end
                return id, "Consumable", "", "", 134400, 0, 0
            end,
            GetItemInfo = function(idOrLink)
                local id = tonumber(idOrLink) or tonumber(tostring(idOrLink or ""):match("item:(%d+)"))
                return itemNames[id] or ("Item " .. tostring(id)), nil, 2, 1, 1, "Consumable", "", 20, "", 134400, 0, 0, 0, 0, 11
            end,
            IsEquippableItem = function() return false end,
            GetItemCooldown = function() return 0, 0, 1 end,
        },
        C_TradeSkillUI = {
            GetItemReagentQualityByItemInfo = function(idOrLink)
                local id = tonumber(idOrLink) or tonumber(tostring(idOrLink or ""):match("item:(%d+)"))
                return id and itemCraftQ[id] or nil
            end,
            GetItemCraftedQualityByItemInfo = function(idOrLink)
                local id = tonumber(idOrLink) or tonumber(tostring(idOrLink or ""):match("item:(%d+)"))
                return id and itemCraftQ[id] or nil
            end,
        },
        C_TooltipInfo = {
            GetBagItem = function(bag, slot)
                return itemTooltips[tostring(bag) .. ":" .. tostring(slot)]
            end,
        },
        C_EncodingUtil = {
            SerializeCBOR = function(tbl)
                -- Lightweight deterministic serializer for backup tests
                return "MOCK_CBOR_" .. tostring(tbl)
            end,
            DeserializeCBOR = function() return { v = 1, modules = {} } end,
            CompressString = function(s) return s end,
            DecompressString = function(s) return s end,
            EncodeBase64 = function(s) return s end,
            DecodeBase64 = function(s) return s end,
        },
        Enum = {
            CompressionMethod = { Deflate = 0 },
            CompressionLevel = { Default = 1 },
            ItemClass = { Consumable = 0, Weapon = 2, Armor = 4, Reagent = 5, Tradegoods = 7, Miscellaneous = 15, Profession = 19 },
        },
        GetMacroIndexByName = function(nm)
            for i, m in ipairs(macros) do
                if m.name == nm then return i end
            end
            return 0
        end,
        GetMacroInfo = function(idx)
            local m = macros[idx]
            if not m then return nil end
            return m.name, m.icon, m.body
        end,
        CreateMacro = function(nm, icon, body)
            macros[#macros + 1] = { name = nm, icon = icon, body = body }
            return #macros
        end,
        EditMacro = function(idx, nm, icon, body)
            if macros[idx] then
                macros[idx].name = nm or macros[idx].name
                macros[idx].icon = icon or macros[idx].icon
                macros[idx].body = body
            end
            return idx
        end,
        GetNumMacros = function() return #macros, 0 end,
        PickupMacro = function() end,
        Settings = {
            RegisterCanvasLayoutCategory = function() return { GetID = function() return 1 end } end,
            RegisterAddOnCategory = function() end,
        },
    }
    env._G = env

    local ctrl = {
        env = env,
        setCursor = function(x, y) cursorX, cursorY = x, y end,
        setMouseDown = function(down) leftMouseDown = down end,
        getPlaySoundCount = function() return playSoundCount end,
        resetPlaySoundCount = function() playSoundCount = 0 end,
        getReloadCount = function() return reloadCount end,
        getSetCVarCalls = function() return setCVarCalls end,
        getMacros = function() return macros end,
        setBags = function(b, counts, names, instant, craftQ, tooltips)
            bagItems = b or {}
            itemCounts = counts or {}
            itemNames = names or {}
            itemInstant = instant or {}
            itemCraftQ = craftQ or {}
            itemTooltips = tooltips or {}
        end,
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
-- T01. Hub Window Scale Slider: Deferred Scale Commit on MouseUp (Suite + Standalone DynamicMarker)
-- ============================================================================
RunTest("T01: Hub Window Scale drag updates readout without calling SetScale until OnMouseUp (Suite + Standalone)", function()
    local env, ctrl = BuildMockEnv()
    local addonTable = {}
    LoadLua(env, CORE_PATH, "DynamicSuite", addonTable)
    LoadLua(env, UI_PATH, "DynamicSuite", addonTable)

    local f = addonTable.CreateMainConfigUI()
    assertTrue(f ~= nil, "Main config frame created")
    local sl = f._studioWindowScaleSlider
    assertTrue(sl ~= nil, "Hub Window Scale slider exposed")
    assertTrue(sl.commitOnRelease == true, "Hub Window Scale slider has commitOnRelease=true")

    -- Prepare track geometry: left=100, width=200
    sl.track._left = 100
    sl.track._width = 200
    f._scale = 1.0
    f._scaleSetCalls = 0

    -- Begin drag at 75% of track (scale = 0.80 + 0.75 * 0.40 = 1.10 -> 110%)
    ctrl.setMouseDown(true)
    ctrl.setCursor(250, 300)
    sl:Fire("OnMouseDown", "LeftButton")
    assertEqual(sl.valText:GetText(), "110%", "Readout updates smoothly during mouse-down")
    assertEqual(f._scaleSetCalls, 0, "mainFrame:SetScale NOT called on initial drag mouse-down")

    -- Continue dragging to 100% of track (scale = 1.20 -> 120%)
    ctrl.setCursor(300, 300)
    sl:Fire("OnUpdate", 0.016)
    assertEqual(sl.valText:GetText(), "120%", "Readout updates smoothly during drag OnUpdate")
    assertEqual(f._scaleSetCalls, 0, "mainFrame:SetScale NOT called while dragging")
    assertNear(f:GetScale(), 1.0, 0.001, "mainFrame scale remains unchanged during drag")

    -- Release mouse -> commits scale cleanly
    ctrl.setMouseDown(false)
    sl:Fire("OnMouseUp", "LeftButton")
    assertTrue(f._scaleSetCalls >= 1, "mainFrame:SetScale called once on OnMouseUp")
    assertNear(f:GetScale(), 1.20, 0.001, "mainFrame scale committed to 1.20 on OnMouseUp")

    -- Mousewheel stepping still commits immediately
    local prevCalls = f._scaleSetCalls
    sl:Fire("OnMouseWheel", -1)
    assertTrue(f._scaleSetCalls > prevCalls, "Mousewheel stepping applies SetScale immediately")
    assertNear(f:GetScale(), 1.15, 0.001, "Mousewheel step down applied 1.15 immediately")

    -- Lockstep check: Standalone DynamicMarker Hub Window Scale slider
    local envM, ctrlM = BuildMockEnv({ loadedAddons = { DynamicMarker = true } })
    local markerNS = {}
    LoadLua(envM, MARKER_PATH, "DynamicMarker", markerNS)
    local DM = envM.DynamicMarker
    assertTrue(DM ~= nil, "Standalone DynamicMarker loaded")
    if DM.InitializeDB then DM:InitializeDB() end
    DM.db = DM.db or {}
    DM.db.window = DM.db.window or { width = 980, height = 680 }
    DM.suiteGlobal = DM.suiteGlobal or {}
    DM.suiteGlobal.window = DM.suiteGlobal.window or { width = 980, height = 680 }
    DM.db.standaloneWindowScale = 1.00
    DM:EnsureStandaloneShell()
    DM:ShowStudioModal("THEME")
    local modal = envM.DynamicMarkerStudioModal
    assertTrue(modal and modal._standaloneWindowScaleSlider ~= nil, "Standalone DynamicMarker window scale slider created")
    local mSl = modal._standaloneWindowScaleSlider
    assertTrue(mSl.commitOnRelease == true, "Standalone DynamicMarker window scale slider has commitOnRelease=true")
    local sliderObj = mSl.slider
    if not sliderObj and mSl._children then
        for _, ch in ipairs(mSl._children) do
            if ch._type == "Slider" then sliderObj = ch; break end
        end
    end
    assertTrue(sliderObj ~= nil, "Standalone slider child exists")
    sliderObj._left = 100
    sliderObj._width = 200
    DM.shellFrame._scale = 1.00
    DM.shellFrame._scaleSetCalls = 0

    ctrlM.setMouseDown(true)
    ctrlM.setCursor(250, 300)
    sliderObj:Fire("OnMouseDown", "LeftButton")
    assertEqual(DM.shellFrame._scaleSetCalls, 0, "Standalone shellFrame:SetScale NOT called during drag")
    ctrlM.setCursor(300, 300)
    sliderObj:Fire("OnUpdate", 0.016)
    assertEqual(DM.shellFrame._scaleSetCalls, 0, "Standalone shellFrame:SetScale NOT called on drag OnUpdate")
    ctrlM.setMouseDown(false)
    sliderObj:Fire("OnMouseUp", "LeftButton")
    assertTrue(DM.shellFrame._scaleSetCalls >= 1, "Standalone shellFrame:SetScale called on OnMouseUp")
    assertNear(DM.shellFrame:GetScale(), 1.20, 0.001, "Standalone shellFrame scale committed to 1.20 on OnMouseUp")

    local prevMCalls = DM.shellFrame._scaleSetCalls
    sliderObj:Fire("OnMouseWheel", -1)
    assertTrue(DM.shellFrame._scaleSetCalls > prevMCalls, "Standalone mousewheel stepping applies SetScale immediately")
    assertNear(DM.shellFrame:GetScale(), 1.15, 0.001, "Standalone mousewheel step down applied 1.15 immediately")
end)

-- ============================================================================
-- T02. Safe Resets & Uninstall Cleanup Controls + Global Search Indexing
-- ============================================================================
RunTest("T02: Reset Individual Module, Reset Entire Suite (with Pre-Reset Backup), Restore Blizzard Defaults & Search Index", function()
    local env, ctrl = BuildMockEnv({
        cvarDefaults = {
            projectedTextures = "1",
            cameraDistanceMaxZoomFactor = "1.9",
            autoLootDefault = "0",
            combinedBags = "1",
            cursorSizePreferred = "-1",
            chatClassColorOverride = "0",
        }
    })
    local addonTable = {}
    LoadLua(env, CORE_PATH, "DynamicSuite", addonTable)
    LoadLua(env, UI_PATH, "DynamicSuite", addonTable)

    -- Register a mock module to verify ResetModuleDefaults is called
    env.DynamicPrepDB = { raidBuffsEnabled = true, healMacroOrder = "STONE_FIRST" }
    local prepResetCalls = 0
    env.DynamicSuite.modules["DynamicPrep"] = {
        ResetModuleDefaults = function()
            prepResetCalls = prepResetCalls + 1
        end
    }
    local desktopResetCalls = 0
    addonTable.DesktopWindows = addonTable.DesktopWindows or {}
    addonTable.DesktopWindows.ResetAllWindows = function()
        desktopResetCalls = desktopResetCalls + 1
    end

    local f = addonTable.CreateMainConfigUI()
    assertTrue(f._studioResetModDropdown ~= nil, "Reset Individual Module dropdown exists")
    assertTrue(f._studioResetModBtn ~= nil, "Reset Individual Module button exists")
    assertTrue(f._studioResetSuiteBtn ~= nil, "Reset Entire Suite button exists")
    assertTrue(f._studioRestoreBlizzBtn ~= nil, "Restore Blizzard Defaults button exists")

    -- 1. Reset Individual Module (select DynamicPrep, 2-step click)
    f._SetStudioResetModuleKey("DynamicPrep")
    local backupsBeforeMod = #(env.DynamicSuite.GetProfileBackups and env.DynamicSuite.GetProfileBackups() or {})
    f._studioResetModBtn:Fire("OnClick") -- Step 1: Arm
    assertEqual(prepResetCalls, 0, "First click on Reset Module only arms confirmation")
    f._studioResetModBtn:Fire("OnClick") -- Step 2: Execute
    assertEqual(prepResetCalls, 1, "Second click on Reset Module invokes ResetModuleDefaults")
    local backupsAfterMod = #(env.DynamicSuite.GetProfileBackups and env.DynamicSuite.GetProfileBackups() or {})
    assertTrue(backupsAfterMod > backupsBeforeMod, "Reset Individual Module captured a Pre-Reset Automatic Profile Backup")

    -- 2. Reset Entire Suite (2-step click, captures Pre-Reset backup and preserves _profileBackups)
    env.DynamicSuiteDB.global.accentKey = "CRIMSON_RUBY"
    f._studioResetSuiteBtn:Fire("OnClick") -- Step 1: Arm
    assertEqual(env.DynamicSuiteDB.global.accentKey, "CRIMSON_RUBY", "First click on Reset Entire Suite only arms confirmation")
    f._studioResetSuiteBtn:Fire("OnClick") -- Step 2: Execute
    assertTrue(env.DynamicSuiteDB.global.accentKey ~= "CRIMSON_RUBY", "Reset Entire Suite restored Hub settings to default")
    assertTrue(type(env.DynamicSuiteDB.global._profileBackups) == "table" and #env.DynamicSuiteDB.global._profileBackups >= 2,
        "Reset Entire Suite captured Pre-Reset backup and preserved _profileBackups")
    assertTrue(prepResetCalls >= 2, "Reset Entire Suite invoked module ResetModuleDefaults")

    -- 3. Restore Blizzard Defaults (Uninstall Prep)
    local okRestore, restoredCnt = addonTable.RestoreBlizzardDefaults(false, true)
    assertTrue(okRestore == true, "RestoreBlizzardDefaults returned true")
    assertTrue((restoredCnt or 0) >= 20, "RestoreBlizzardDefaults restored Suite CVars")
    local cvars = ctrl.getSetCVarCalls()
    assertEqual(cvars["projectedTextures"], "1", "DynamicFPS CVar restored")
    assertEqual(cvars["cameraDistanceMaxZoomFactor"], "1.9", "DynamicZoom CVar restored")
    assertEqual(cvars["autoLootDefault"], "0", "DynamicBags autoLootDefault restored")
    assertEqual(cvars["combinedBags"], "1", "DynamicBags combinedBags restored")
    assertEqual(cvars["cursorSizePreferred"], "-1", "DynamicCursor CVar restored")
    assertEqual(cvars["chatClassColorOverride"], "0", "DynamicChat CVar restored")
    assertTrue(desktopResetCalls >= 1, "Hub Desktop Windows reset during Restore Blizzard Defaults")

    -- 4. Global Setting Search indexes all three controls
    local foundMod, foundSuite, foundBlizz = false, false, false
    for _, entry in ipairs(addonTable.SEARCH_INDEX_DATA or {}) do
        if entry.title == "Reset Individual Module (Safe Reset)" then foundMod = true end
        if entry.title == "Reset Entire Suite (Factory Defaults)" then foundSuite = true end
        if entry.title == "Restore Blizzard Defaults (Uninstall Prep)" then foundBlizz = true end
    end
    assertTrue(foundMod, "Search index contains Reset Individual Module")
    assertTrue(foundSuite, "Search index contains Reset Entire Suite")
    assertTrue(foundBlizz, "Search index contains Restore Blizzard Defaults (Uninstall Prep)")
end)

-- ============================================================================
-- T03. Suite Studio Section Background Parity & Silent Tab Clicks
-- ============================================================================
RunTest("T03: Suite Studio section backgrounds match across SLATE_STEEL and PITCH_OLED, and Studio tabs emit zero PlaySound", function()
    local env, ctrl = BuildMockEnv()
    local addonTable = {}
    LoadLua(env, CORE_PATH, "DynamicSuite", addonTable)
    LoadLua(env, UI_PATH, "DynamicSuite", addonTable)

    local f = addonTable.CreateMainConfigUI()
    local UI = addonTable.UI
    local cards = f._studioSectionCards
    assertTrue(cards and cards.swatch and cards.surface and cards.readability and cards.toast, "All four Studio Tab 1 section cards exposed")

    local function AssertThemeParity(themeKey)
        local gTbl = addonTable.GetSuiteGlobal()
        gTbl.surfaceTheme = themeKey
        UI.RefreshPaletteCache()
        addonTable.ApplySuiteThemeAndGeometry()
        local expected = UI.GetActiveSurfaceColors().card
        for k, card in pairs(cards) do
            local col = card.bg and card.bg._color
            assertTrue(col ~= nil, themeKey .. " section '" .. k .. "' has bg color")
            assertNear(col.r, expected.r, 0.001, themeKey .. " section '" .. k .. "' R matches active surface")
            assertNear(col.g, expected.g, 0.001, themeKey .. " section '" .. k .. "' G matches active surface")
            assertNear(col.b, expected.b, 0.001, themeKey .. " section '" .. k .. "' B matches active surface")
            assertNear(col.a, expected.a, 0.001, themeKey .. " section '" .. k .. "' A matches active surface")
        end
    end

    AssertThemeParity("SLATE_STEEL")
    AssertThemeParity("PITCH_OLED")

    -- Click all 3 Suite Studio sub-tabs and verify zero PlaySound calls
    local tabs = f._studioTabBtns
    assertTrue(tabs and #tabs >= 3, "Studio sub-tab buttons exposed")
    ctrl.resetPlaySoundCount()
    for i = 1, #tabs do
        tabs[i]:Fire("OnClick")
    end
    assertEqual(ctrl.getPlaySoundCount(), 0, "Clicking Suite Studio sub-tabs emits zero PlaySound calls")
end)

-- ============================================================================
-- T04. DynamicBags Consumable Sorting + DynamicPrep Raid Buffs & DynamicHeal
-- ============================================================================
RunTest("T04: DynamicBags, DynamicPrep Raid Buffs, and DynamicHeal order Fleeting -> Rank 2 -> Rank 1 and Healthstone -> Best Pot", function()
    -- 4A. DynamicBags SortObj
    local envB = BuildMockEnv({ loadedAddons = { DynamicBags = true } })
    local bagsNS = {}
    LoadLua(envB, BAGS_PATH, "DynamicBags", bagsNS)
    local DBags = envB.DynamicBags
    assertTrue(DBags and type(DBags._SortObj) == "function", "DynamicBags._SortObj exposed")

    local flasks = {
        { itemID = 1001, name = "Flask of Blood Knights",          classID = 0, subClassID = 3, quality = 2, craftQuality = 1, isFleeting = false, key = "0:1" },
        { itemID = 1002, name = "Flask of Alchemical Chaos",       classID = 0, subClassID = 3, quality = 2, craftQuality = 2, isFleeting = false, key = "0:2" },
        { itemID = 1003, name = "Fleeting Flask of Blood Knights", classID = 0, subClassID = 3, quality = 2, craftQuality = 1, isFleeting = true,  key = "0:3" },
        { itemID = 1004, name = "Fleeting Flask of Blood Knights", classID = 0, subClassID = 3, quality = 2, craftQuality = 2, isFleeting = true,  key = "0:4" },
        { itemID = 1005, name = "Flask of Blood Knights",          classID = 0, subClassID = 3, quality = 2, craftQuality = 2, isFleeting = false, key = "0:5" },
    }
    table.sort(flasks, DBags._SortObj)
    assertEqual(flasks[1].itemID, 1004, "Bags 1st: Fleeting Rank 2")
    assertEqual(flasks[2].itemID, 1003, "Bags 2nd: Fleeting Rank 1")
    assertEqual(flasks[3].itemID, 1002, "Bags 3rd: Rank 2 Alchemical Chaos (alphabetical)")
    assertEqual(flasks[4].itemID, 1005, "Bags 4th: Rank 2 Blood Knights (alphabetical)")
    assertEqual(flasks[5].itemID, 1001, "Bags 5th: Rank 1 Blood Knights")

    -- Mixed gear + potions + flasks strict-weak-ordering stress check
    local mixed = {
        { itemID = 2001, name = "Zebra Potion", classID = 0, subClassID = 1, quality = 2, craftQuality = 1, isFleeting = false, key = "0:10" },
        { itemID = 2002, name = "Epic Helm",    classID = 4, subClassID = 4, quality = 4, ilvl = 639,       key = "0:11" },
        { itemID = 2003, name = "Fleeting Potion", classID = 0, subClassID = 1, quality = 1, craftQuality = 2, isFleeting = true, key = "0:12" },
        { itemID = 2004, name = "Green Belt",   classID = 4, subClassID = 4, quality = 2, ilvl = 590,       key = "0:13" },
        { itemID = 2005, name = "Alpha Flask",  classID = 0, subClassID = 3, quality = 2, craftQuality = 2, isFleeting = false, key = "0:14" },
    }
    table.sort(mixed, DBags._SortObj)
    assertEqual(mixed[1].itemID, 2002, "Mixed sort keeps Epic gear first")
    assertEqual(mixed[2].itemID, 2004, "Mixed sort keeps Green gear ahead of consumables")
    assertEqual(mixed[3].itemID, 2003, "Mixed sort puts Fleeting Potion first among potions")

    -- 4B & 4C. DynamicPrep Raid Buffs & DynamicHeal
    local envP, ctrlP = BuildMockEnv({ loadedAddons = { DynamicPrep = true } })
    local prepNS = {}
    LoadLua(envP, PREP_PATH, "DynamicPrep", prepNS)
    local DPrep = envP.DynamicPrep
    assertTrue(DPrep ~= nil, "DynamicPrep loaded")
    DPrep.db = DPrep.db or {}
    DPrep.db.autoHealMacroEnabled = true
    DPrep.db.healMacroOrder = "STONE_FIRST"

    -- Seed mock bags with:
    --   Flasks: Rank 1 (3001), Rank 2 (3002), Fleeting Rank 1 (3003), Fleeting Rank 2 (3004)
    --   Weapon Oils: Rank 1 (3101), Rank 2 (3102), Fleeting Rank 1 (3103)
    --   Augment Runes: Rank 1 qty 20 (3201), Rank 2 qty 2 (3202), Fleeting qty 1 (3203)
    --   Healthstone (5512) + Healing Potions: Rank 1 (241303), Rank 2 (241305), Fleeting Rank 2 (241399)
    local mockBags = {
        [0] = {
            { itemID = 3001, stackCount = 5,  quality = 2, hyperlink = "|cff1eff00|Hitem:3001|h[Flask of Chaos |A:Professions-ChatIcon-Quality-12-Tier1:17:15|a]|h|r" },
            { itemID = 3002, stackCount = 5,  quality = 2, hyperlink = "|cff1eff00|Hitem:3002|h[Flask of Chaos |A:Professions-ChatIcon-Quality-12-Tier2:17:15|a]|h|r" },
            { itemID = 3003, stackCount = 2,  quality = 2, hyperlink = "|cff1eff00|Hitem:3003|h[Fleeting Flask of Chaos |A:Professions-ChatIcon-Quality-12-Tier1:17:15|a]|h|r" },
            { itemID = 3004, stackCount = 1,  quality = 2, hyperlink = "|cff1eff00|Hitem:3004|h[Fleeting Flask of Chaos |A:Professions-ChatIcon-Quality-12-Tier2:17:15|a]|h|r" },
            { itemID = 3101, stackCount = 10, quality = 2, hyperlink = "|cff1eff00|Hitem:3101|h[Algari Mana Oil]|h|r" },
            { itemID = 3102, stackCount = 2,  quality = 2, hyperlink = "|cff1eff00|Hitem:3102|h[Algari Mana Oil]|h|r" },
            { itemID = 3103, stackCount = 1,  quality = 2, hyperlink = "|cff1eff00|Hitem:3103|h[Fleeting Algari Mana Oil]|h|r" },
            { itemID = 3201, stackCount = 20, quality = 2, hyperlink = "|cff1eff00|Hitem:3201|h[Crystallized Augment Rune]|h|r" },
            { itemID = 3202, stackCount = 2,  quality = 2, hyperlink = "|cff1eff00|Hitem:3202|h[Crystallized Augment Rune]|h|r" },
            { itemID = 3203, stackCount = 1,  quality = 2, hyperlink = "|cff1eff00|Hitem:3203|h[Fleeting Augment Rune]|h|r" },
            { itemID = 241303, stackCount = 10, quality = 2, hyperlink = "|cff1eff00|Hitem:241303|h[Silvermoon Health Potion]|h|r" },
            { itemID = 241305, stackCount = 5,  quality = 2, hyperlink = "|cff1eff00|Hitem:241305|h[Silvermoon Health Potion]|h|r" },
            { itemID = 241399, stackCount = 2,  quality = 2, hyperlink = "|cff1eff00|Hitem:241399|h[Fleeting Silvermoon Health Potion]|h|r" },
        }
    }
    local mockCounts = {
        [3001] = 5, [3002] = 5, [3003] = 2, [3004] = 1,
        [3101] = 10, [3102] = 2, [3103] = 1,
        [3201] = 20, [3202] = 2, [3203] = 1,
        [5512] = 3, [241303] = 10, [241305] = 5, [241399] = 2,
    }
    local mockNames = {
        [3001] = "Flask of Chaos", [3002] = "Flask of Chaos",
        [3003] = "Fleeting Flask of Chaos", [3004] = "Fleeting Flask of Chaos",
        [3101] = "Algari Mana Oil", [3102] = "Algari Mana Oil", [3103] = "Fleeting Algari Mana Oil",
        [3201] = "Crystallized Augment Rune", [3202] = "Crystallized Augment Rune", [3203] = "Fleeting Augment Rune",
        [5512] = "Healthstone",
        [241303] = "Silvermoon Health Potion",
        [241305] = "Silvermoon Health Potion",
        [241399] = "Fleeting Silvermoon Health Potion",
    }
    local mockInstant = {
        [3001] = { classID = 0, subClassID = 3, itemSubType = "Flask" },
        [3002] = { classID = 0, subClassID = 3, itemSubType = "Flask" },
        [3003] = { classID = 0, subClassID = 3, itemSubType = "Flask" },
        [3004] = { classID = 0, subClassID = 3, itemSubType = "Flask" },
        [3101] = { classID = 19, subClassID = 0 },
        [3102] = { classID = 19, subClassID = 0 },
        [3103] = { classID = 19, subClassID = 0 },
        [3201] = { classID = 0, subClassID = 8 },
        [3202] = { classID = 0, subClassID = 8 },
        [3203] = { classID = 0, subClassID = 8 },
        [241303] = { classID = 0, subClassID = 1 },
        [241305] = { classID = 0, subClassID = 1 },
        [241399] = { classID = 0, subClassID = 1 },
    }
    local mockCraftQ = {
        [3001] = 1, [3002] = 2, [3003] = 1, [3004] = 2,
        [3101] = 1, [3102] = 2, [3103] = 1,
        [3201] = 1, [3202] = 2, [3203] = 1,
        [241303] = 1, [241305] = 2, [241399] = 2,
    }
    ctrlP.setBags(mockBags, mockCounts, mockNames, mockInstant, mockCraftQ, {})

    -- Raid Buffs: Flasks
    DPrep._ResetBagConsumablesCache()
    local ownedFlasks = DPrep._ScanOwnedFlasks()
    assertEqual(#ownedFlasks, 4, "All 4 flask ranks discovered")
    assertEqual(ownedFlasks[1].itemID, 3004, "Raid Buffs Flask 1st: Fleeting Rank 2")
    assertEqual(ownedFlasks[2].itemID, 3003, "Raid Buffs Flask 2nd: Fleeting Rank 1")
    assertEqual(ownedFlasks[3].itemID, 3002, "Raid Buffs Flask 3rd: Rank 2")
    assertEqual(ownedFlasks[4].itemID, 3001, "Raid Buffs Flask 4th: Rank 1")

    -- Raid Buffs: Weapon Oil (Fleeting wins over Rank 2)
    local oilID = DPrep._ScanOwnedWeaponOil()
    assertEqual(oilID, 3103, "Raid Buffs Oil picks Fleeting oil first")

    -- Raid Buffs: Augment Rune (Fleeting wins over Rank 2 / higher stack Rank 1)
    local runeID = DPrep._ScanOwnedAugmentRune()
    assertEqual(runeID, 3203, "Raid Buffs Rune picks Fleeting rune first")

    -- Without Fleeting oil/rune, Rank 2 beats Rank 1 even when Rank 1 has larger stack
    mockBags[0][7] = nil  -- remove Fleeting Oil
    mockBags[0][10] = nil -- remove Fleeting Rune
    DPrep._ResetBagConsumablesCache()
    assertEqual(DPrep._ScanOwnedWeaponOil(), 3102, "Raid Buffs Oil picks Rank 2 over larger stack Rank 1")
    assertEqual(DPrep._ScanOwnedAugmentRune(), 3202, "Raid Buffs Rune picks Rank 2 over larger stack Rank 1")

    -- DynamicHeal: default STONE_FIRST -> Healthstone (5512) -> Fleeting Healing Potion (241399)
    local stoneID, _, bestPotID = DPrep:ScanHealingConsumables()
    assertEqual(stoneID, 5512, "DynamicHeal detects Healthstone")
    assertEqual(bestPotID, 241399, "DynamicHeal picks Fleeting Healing Potion over non-Fleeting")
    DPrep:UpdateHealMacro(false, true)
    local mList = ctrlP.getMacros()
    assertEqual(#mList, 1, "DynamicHeal macro created")
    assertTrue(mList[1].body:find("item:5512, item:241399", 1, true) ~= nil,
        "Default DynamicHeal macro uses Healthstone -> Fleeting Healing Potion (got: " .. tostring(mList[1].body) .. ")")

    -- Without Fleeting Healing Potion, Rank 2 (241305) beats Rank 1 (241303)
    mockBags[0][13] = nil
    mockCounts[241399] = 0
    local _, _, bestPot2 = DPrep:ScanHealingConsumables()
    assertEqual(bestPot2, 241305, "DynamicHeal picks Rank 2 Healing Potion over Rank 1")

    -- Custom priority override: POT_FIRST puts potion before Healthstone
    DPrep.db.healMacroOrder = "POT_FIRST"
    DPrep:UpdateHealMacro(false, true)
    assertTrue(mList[1].body:find("item:241305, item:5512", 1, true) ~= nil,
        "POT_FIRST override puts Healing Potion before Healthstone")

    -- Custom item priority list override: healMacroCustomItems honoured first
    DPrep.db.healMacroOrder = "STONE_FIRST"
    DPrep.db.healMacroCustomItems = { 241303 }
    DPrep:UpdateHealMacro(false, true)
    assertTrue(mList[1].body:find("item:241303, item:5512, item:241305", 1, true) ~= nil,
        "Custom healMacroCustomItems list honoured first (got: " .. tostring(mList[1].body) .. ")")
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
os.exit(0)
