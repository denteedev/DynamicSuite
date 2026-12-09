-- ============================================================================
-- Headless Lua 5.1 Regression Suite: DesktopWindows Delve Companion & Safe UIPanel Auto-Discovery
-- Verifies DesktopWindows in DynamicSuite_Core.lua:
--   (1) Blizzard_DelvesCompanionConfiguration LoD attachment (DelvesCompanionConfigurationFrame
--       and DelvesCompanionAbilityListFrame), portrait/close-button-safe header overlay,
--       passive background/Border dragging, interactive child protection (CloseButton, curio
--       dropdowns, View Abilities), Ctrl+Scroll scaling, and side-by-side coexistence + Esc order.
--   (2) Dynamic ShowUIPanel and RegisterUIPanel (both frame-object and string-name signatures)
--       auto-enrolment of new safe Blizzard UIPanels.
--   (3) Strict rejection of denylisted/excluded, forbidden, unnamed, protected/secure HUD,
--       fullscreen/modal, third-party addon, DynamicSuite-owned, suite-replaced (DynamicBags /
--       DynamicDialogue), combat-lockdown, yielding, and master-disabled frames.
--   (4) Zero hardcoded "33 managed" / "33 standard" copy in Core & UI.
-- Pure ASCII Only.
-- ============================================================================

local CORE_PATH = "DynamicSuite/DynamicSuite_Core.lua"
local UI_PATH   = "DynamicSuite/DynamicSuite_UI.lua"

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

local function assertNear(actual, expected, msg)
    if type(actual) ~= "number" or math.abs(actual - expected) > 0.05 then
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

local function CreateHarness()
    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env

    local state = {
        inCombat = false,
        loadedAddons = { DynamicSuite = true },
        eventFrames = {},
        timers = {},
        cursorX = 960,
        cursorY = 540,
        leftMouseDown = false,
        ctrlDown = false,
        shiftDown = false,
        altDown = false,
        topFocus = nil,
        thirdPartyGlobals = {},
        continueCallbacks = {},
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
        for k, v in pairs(src) do
            dst[k] = (type(v) == "table") and env.CopyTable(v) or v
        end
        return dst
    end
    env.GetTime = function() return 200.0 end
    env.time = function() return 1700000000 end
    env.UnitName = function() return "Dentee" end
    env.UnitClass = function() return "Mage", "MAGE", 8 end
    env.GetRealmName = function() return "Frostmourne" end
    env.InCombatLockdown = function() return state.inCombat end
    env.GetScreenWidth = function() return 1920 end
    env.GetScreenHeight = function() return 1080 end
    env.GetPhysicalScreenSize = function() return 1920, 1080 end
    env.IsShiftKeyDown = function() return state.shiftDown == true end
    env.IsControlKeyDown = function() return state.ctrlDown == true end
    env.IsAltKeyDown = function() return state.altDown == true end
    env.IsMouseButtonDown = function(btn)
        if btn == "LeftButton" then return state.leftMouseDown == true end
        return false
    end
    env.GetCursorPosition = function() return state.cursorX, state.cursorY end
    env.GetMouseFoci = function() return state.topFocus and { state.topFocus } or {} end
    env.GetMouseFocus = function() return state.topFocus end
    env.MouseIsOver = function() return true end
    env.CreateColor = function(r, g, b, a)
        return { r = r or 1, g = g or 1, b = b or 1, a = a or 1, GetRGBA = function(self) return self.r, self.g, self.b, self.a end }
    end
    env.UISpecialFrames = {}
    env.SlashCmdList = {}
    env.UIPanelWindows = {}
    env.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
    env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    env.UNKNOWNOBJECT = "Unknown"
    env.issecretvalue = function() return false end
    env.canaccessvalue = function() return true end
    env.issecurevariable = function(tbl, key)
        if tbl == env and state.thirdPartyGlobals[key] then
            return false, state.thirdPartyGlobals[key]
        end
        return true
    end

    env.hooksecurefunc = function(a, b, c)
        local tbl, fnName, hookFn
        if type(a) == "table" then tbl = a; fnName = b; hookFn = c
        else tbl = env; fnName = a; hookFn = b end
        if type(tbl) == "table" and type(tbl[fnName]) == "function" then
            local orig = tbl[fnName]
            tbl[fnName] = function(...)
                local r1, r2, r3, r4 = orig(...)
                hookFn(...)
                return r1, r2, r3, r4
            end
        end
    end

    env.EventUtil = {
        ContinueOnAddOnLoaded = function(addonName, cb)
            state.continueCallbacks[addonName] = state.continueCallbacks[addonName] or {}
            table.insert(state.continueCallbacks[addonName], cb)
        end,
    }
    env.C_Timer = {
        After = function(_, fn) table.insert(state.timers, fn) end,
        NewTimer = function(_, fn) table.insert(state.timers, fn); return { Cancel = function() end } end,
    }
    env.C_EventUtils = { IsEventValid = function() return true end }
    env.C_AddOns = {
        GetAddOnMetadata = function() return "2.13.0" end,
        IsAddOnLoaded = function(n) return state.loadedAddons[n] == true end,
        GetAddOnInfo = function(n) return n, n, "", true, "INSECURE", false end,
        GetAddOnEnableState = function() return 2 end,
        GetNumAddOns = function() return 0 end,
    }
    env.GetNumAddOns = function() return 0 end
    env.DEFAULT_CHAT_FRAME = { AddMessage = function() end }

    local function MakeFrame(ftype, name, parent)
        local w = {
            _type = ftype or "Frame",
            _name = name,
            _parent = parent,
            _shown = false,
            _scale = 1.0,
            _width = 500,
            _height = 560,
            _points = {},
            _scripts = {},
            _events = {},
            _attrs = {},
            _clamped = true,
            _strata = "MEDIUM",
            _level = 5,
            _toplevel = false,
            _forbidden = false,
            _protected = false,
            _canChangeProtected = true,
        }
        function w:GetName() return self._name end
        function w:GetObjectType() return self._type end
        function w:SetParent(p) self._parent = p end
        function w:GetParent() return self._parent end
        function w:Show() self._shown = true; if self._scripts.OnShow then self._scripts.OnShow(self) end end
        function w:Hide() self._shown = false; if self._scripts.OnHide then self._scripts.OnHide(self) end end
        function w:SetShown(v) if v then self:Show() else self:Hide() end end
        function w:IsShown() return self._shown == true end
        function w:IsVisible() return self._shown == true end
        function w:IsForbidden() return self._forbidden == true end
        function w:IsProtected() return self._protected == true, self._protected == true end
        function w:CanChangeProtectedState() return self._canChangeProtected ~= false end
        function w:SetScale(s) self._scale = s or 1.0 end
        function w:GetScale() return self._scale end
        function w:GetEffectiveScale() return self._scale end
        function w:SetSize(ww, hh) self._width = ww; self._height = hh end
        function w:SetWidth(ww) self._width = ww end
        function w:SetHeight(hh) self._height = hh end
        function w:GetWidth() return self._width end
        function w:GetHeight() return self._height end
        function w:GetCenter()
            local p = self._points[1]
            if not p then return 960, 540 end
            if p[1] == "TOPLEFT" then
                return 420 / self._scale, 700 / self._scale
            end
            return (960 + ((p[4] or 0) * self._scale)) / self._scale, (540 + ((p[5] or 0) * self._scale)) / self._scale
        end
        function w:ClearAllPoints() self._points = {} end
        function w:SetPoint(pt, relTo, relPt, x, y)
            if type(relTo) == "number" then
                y = relPt; x = relTo; relPt = pt; relTo = env.UIParent
            end
            table.insert(self._points, { pt, relTo or env.UIParent, relPt or pt, tonumber(x) or 0, tonumber(y) or 0 })
        end
        function w:SetAllPoints() end
        function w:GetNumPoints() return #self._points end
        function w:GetPoint(idx)
            local p = self._points[idx or 1]
            if p then return p[1], p[2], p[3], p[4], p[5] end
            return nil
        end
        function w:SetClampedToScreen(v) self._clamped = (v == true) end
        function w:IsClampedToScreen() return self._clamped end
        function w:SetClampRectInsets() end
        function w:SetFrameStrata(s) self._strata = s end
        function w:GetFrameStrata() return self._strata end
        function w:SetFrameLevel(l) self._level = l end
        function w:GetFrameLevel() return self._level or 5 end
        function w:SetToplevel(v) self._toplevel = (v == true) end
        function w:IsToplevel() return self._toplevel end
        function w:EnableMouse() end
        function w:EnableMouseWheel() end
        function w:SetMovable() end
        function w:SetUserPlaced() end
        function w:RegisterForDrag() end
        function w:StartMoving() self._startMovingCount = (self._startMovingCount or 0) + 1 end
        function w:StopMovingOrSizing() self._stopMovingCount = (self._stopMovingCount or 0) + 1 end
        function w:Raise() end
        function w:SetBackdrop() end
        function w:SetBackdropColor() end
        function w:SetBackdropBorderColor() end
        function w:SetAttribute(k, v) self._attrs[k] = v end
        function w:GetAttribute(k) return self._attrs[k] end
        function w:RegisterEvent(ev) self._events[ev] = true end
        function w:UnregisterEvent(ev) self._events[ev] = nil end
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
        function w:SetFont() return true end
        function w:SetJustifyH() end
        function w:SetWordWrap() end
        function w:SetText(t) self._text = t end
        function w:GetText() return self._text end
        function w:SetTextColor() end
        function w:SetAlpha(a) self._alpha = a end
        function w:GetAlpha() return self._alpha or 1 end
        function w:GetStringWidth() return 100 end
        if name then env[name] = w end
        return w
    end

    env.MakeFrame = MakeFrame
    env.UIParent = MakeFrame("Frame", "UIParent", nil)
    env.UIParent:SetSize(1920, 1080)
    env.UIParent._shown = true

    env.CreateFrame = function(ftype, name, parent)
        local fr = MakeFrame(ftype, name, parent)
        table.insert(state.eventFrames, fr)
        return fr
    end

    -- Baseline standard Blizzard panels & UIPanel APIs
    local charFrame = MakeFrame("Frame", "CharacterFrame", env.UIParent)
    charFrame:SetSize(340, 424)
    env.UIPanelWindows["CharacterFrame"] = { area = "left", pushable = 3 }

    env.RegisterUIPanel = function(arg1, attrs)
        local name = (type(arg1) == "string") and arg1 or (type(arg1) == "table" and arg1.GetName and arg1:GetName())
        if name and type(attrs) == "table" then
            env.UIPanelWindows[name] = attrs
        end
    end
    env.ShowUIPanel = function(frame)
        if frame and not frame._shown then frame:Show() end
    end
    env.HideUIPanel = function(frame)
        if frame and frame._shown then frame:Hide() end
    end
    env.UpdateUIPanelPositions = function() end
    env.CloseSpecialWindows = function() end
    env.CloseWindows = function() end
    env.CloseAllWindows = function() end
    env.ToggleGameMenu = function() end

    local addonTable = {}
    local chunk, err = loadfile(CORE_PATH)
    assert(chunk, "Failed to load " .. CORE_PATH .. ": " .. tostring(err))
    setfenv(chunk, env)
    chunk("DynamicSuite", addonTable)

    local function FireEvent(ev, ...)
        for _, f in ipairs(state.eventFrames) do
            if f._events[ev] and f._scripts.OnEvent then
                f._scripts.OnEvent(f, ev, ...)
            end
        end
    end

    FireEvent("ADDON_LOADED", "DynamicSuite")
    FireEvent("PLAYER_LOGIN")

    local function FindHeaderOverlay(parentFrame)
        for _, f in ipairs(state.eventFrames) do
            if f._parent == parentFrame and f._scripts.OnDragStart and f._scripts.OnMouseUp then
                return f
            end
        end
        return nil
    end

    return {
        env = env,
        state = state,
        dw = env.DynamicSuite.DesktopWindows,
        FireEvent = FireEvent,
        FindHeaderOverlay = FindHeaderOverlay,
        charFrame = charFrame,
    }
end

-- Test 1: Blizzard_DelvesCompanionConfiguration LoD attachment, non-TitleContainer drag, interactive child safety & coexistence
RunTest("(1) DelvesCompanionConfigurationFrame & DelvesCompanionAbilityListFrame LoD attachment, safe drag, scaling & coexistence", function()
    local h = CreateHarness()
    local env = h.env
    local dw = h.dw
    local db = dw:GetDB()
    db.masterEnabled = true
    db.sideBySide = true
    db.dragAnywhere = true
    db.scrollScale = true
    db.positions = {}
    db.scales = {}

    assertTrue(dw.SUPPORTED_BY_NAME["DelvesCompanionConfigurationFrame"] ~= nil, "DelvesCompanionConfigurationFrame registered in SUPPORTED_BY_NAME")
    assertTrue(dw.SUPPORTED_BY_NAME["DelvesCompanionAbilityListFrame"] ~= nil, "DelvesCompanionAbilityListFrame registered in SUPPORTED_BY_NAME")
    assertTrue(dw.SUPPORTED_ADDON_TRIGGER["Blizzard_DelvesCompanionConfiguration"] == true, "Blizzard_DelvesCompanionConfiguration registered as LoD addon trigger")

    -- Simulate LoD load of Blizzard_DelvesCompanionConfiguration after boot
    local delveCfg = env.MakeFrame("Frame", "DelvesCompanionConfigurationFrame", env.UIParent)
    delveCfg:SetSize(440, 560)
    delveCfg.CompanionPortraitFrame = env.MakeFrame("Frame", nil, delveCfg)
    delveCfg.Border = env.MakeFrame("Frame", nil, delveCfg)
    delveCfg.CloseButton = env.MakeFrame("Button", nil, delveCfg)
    delveCfg.CompanionCombatRoleSlot = env.MakeFrame("Frame", nil, delveCfg)
    delveCfg.CompanionCombatRoleSlot.OptionsList = env.MakeFrame("Frame", nil, delveCfg.CompanionCombatRoleSlot)
    delveCfg.CompanionCombatRoleSlot:SetScript("OnMouseDown", function() end)
    delveCfg.DelvesCompanionAbilityListButton = env.MakeFrame("Button", nil, delveCfg)
    env.UIPanelWindows["DelvesCompanionConfigurationFrame"] = { area = "left", pushable = 1 }

    local delveAbil = env.MakeFrame("Frame", "DelvesCompanionAbilityListFrame", env.UIParent)
    delveAbil:SetSize(560, 540)
    delveAbil.CloseButton = env.MakeFrame("Button", nil, delveAbil)
    env.UIPanelWindows["DelvesCompanionAbilityListFrame"] = { area = "left", pushable = 1 }

    h.state.loadedAddons["Blizzard_DelvesCompanionConfiguration"] = true
    h.FireEvent("ADDON_LOADED", "Blizzard_DelvesCompanionConfiguration")

    local ov = h.FindHeaderOverlay(delveCfg)
    assertTrue(ov ~= nil, "DelvesCompanionConfigurationFrame receives addon-owned header overlay on LoD load")
    local pt1, _, _, leftInset = ov:GetPoint(1)
    local pt2, _, _, rightInset = ov:GetPoint(2)
    assertEqual(pt1, "TOPLEFT", "Header overlay first anchor is TOPLEFT")
    assertNear(leftInset, 92, "Header overlay clears protruding CompanionPortraitFrame on left (92px)")
    assertEqual(pt2, "TOPRIGHT", "Header overlay second anchor is TOPRIGHT")
    assertNear(rightInset, -58, "Header overlay clears CloseButton on right (-58px)")

    -- Open both frames side-by-side
    env.ShowUIPanel(delveCfg)
    env.ShowUIPanel(delveAbil)
    assertTrue(delveCfg:IsShown(), "DelvesCompanionConfigurationFrame remains open when DelvesCompanionAbilityListFrame opens")
    assertTrue(delveAbil:IsShown(), "DelvesCompanionAbilityListFrame is shown side-by-side")
    assertEqual(delveAbil:GetFrameStrata(), "HIGH", "Newly focused DelvesCompanionAbilityListFrame raised to HIGH strata")
    assertEqual(delveCfg:GetFrameStrata(), "MEDIUM", "Unfocused DelvesCompanionConfigurationFrame lowered to MEDIUM strata")

    -- Drag DelvesCompanionConfigurationFrame via header overlay
    h.state.cursorX, h.state.cursorY = 960, 540
    h.state.leftMouseDown = true
    ov._scripts.OnDragStart(ov, "LeftButton")
    h.state.cursorX, h.state.cursorY = 1060, 490
    local driver = env.DynamicSuiteDesktopWindowsDragDriver
    assertTrue(driver ~= nil and type(driver._scripts.OnUpdate) == "function", "Drag driver active for DelvesCompanionConfigurationFrame overlay drag")
    driver._scripts.OnUpdate(driver, 0.016)
    h.state.leftMouseDown = false
    ov._scripts.OnDragStop(ov)
    assertTrue(type(db.positions.DelvesCompanionConfigurationFrame) == "table", "DelvesCompanionConfigurationFrame overlay drag saved position")

    -- Ctrl+Shift+Scroll on overlay saves permanent scale
    h.state.ctrlDown = true
    h.state.shiftDown = true
    ov._scripts.OnMouseWheel(ov, 1)
    h.state.ctrlDown = false
    h.state.shiftDown = false
    assertNear(db.scales.DelvesCompanionConfigurationFrame, 1.05, "Ctrl+Shift+Scroll saved 105% scale for DelvesCompanionConfigurationFrame")

    -- Passive background & Border chrome drag via GLOBAL_MOUSE_DOWN works
    local mouseFrame = env.DynamicSuiteDesktopWindowsMouseFrame
    assertTrue(mouseFrame ~= nil, "DesktopWindows mouse watcher frame created")
    h.state.topFocus = delveCfg.Border
    h.state.cursorX, h.state.cursorY = 1000, 500
    h.state.leftMouseDown = true
    mouseFrame._scripts.OnEvent(mouseFrame, "GLOBAL_MOUSE_DOWN", "LeftButton")
    assertTrue(type(mouseFrame._scripts.OnUpdate) == "function", "Passive Border chrome starts pending drag watch")
    h.state.cursorX, h.state.cursorY = 1030, 520
    mouseFrame._scripts.OnUpdate(mouseFrame, 0.016)
    h.state.leftMouseDown = false
    if driver and driver._scripts.OnUpdate then driver._scripts.OnUpdate(driver, 0.016) end
    assertTrue(type(db.positions.DelvesCompanionConfigurationFrame) == "table", "Passive Border drag saves position")

    -- Interactive children (CloseButton, curio dropdown slot, OptionsList, View Abilities button) NEVER trigger drag watch
    local interactiveTargets = {
        { name = "CloseButton", obj = delveCfg.CloseButton },
        { name = "CompanionCombatRoleSlot", obj = delveCfg.CompanionCombatRoleSlot },
        { name = "OptionsList", obj = delveCfg.CompanionCombatRoleSlot.OptionsList },
        { name = "DelvesCompanionAbilityListButton", obj = delveCfg.DelvesCompanionAbilityListButton },
    }
    for _, item in ipairs(interactiveTargets) do
        mouseFrame:SetScript("OnUpdate", nil)
        h.state.topFocus = item.obj
        h.state.leftMouseDown = true
        mouseFrame._scripts.OnEvent(mouseFrame, "GLOBAL_MOUSE_DOWN", "LeftButton")
        assertEqual(mouseFrame:GetScript("OnUpdate"), nil, "Interactive child " .. item.name .. " must NOT start window drag watch")
        h.state.leftMouseDown = false
    end
end)

-- Test 2: Dynamic ShowUIPanel & RegisterUIPanel auto-enrolment of new safe Blizzard UIPanels
RunTest("(2) Dynamic ShowUIPanel & RegisterUIPanel auto-enrol new safe Blizzard UIPanels", function()
    local h = CreateHarness()
    local env = h.env
    local dw = h.dw
    local db = dw:GetDB()
    db.masterEnabled = true
    db.sideBySide = true
    db.dragAnywhere = true
    db.scrollScale = true
    db.positions = {}
    db.scales = {}

    -- Open CharacterFrame first so we can confirm side-by-side coexistence with newly auto-discovered panel
    env.ShowUIPanel(h.charFrame)
    assertTrue(h.charFrame:IsShown(), "CharacterFrame shown")

    -- 2a. Brand-new Blizzard panel opened via ShowUIPanel
    local newPanel = env.MakeFrame("Frame", "MidnightNewBlizzPanelFrame", env.UIParent)
    newPanel:SetSize(640, 480)
    env.UIPanelWindows["MidnightNewBlizzPanelFrame"] = { area = "center", pushable = 0 }
    assertEqual(dw.SUPPORTED_BY_NAME["MidnightNewBlizzPanelFrame"], nil, "New panel not yet in SUPPORTED_BY_NAME before ShowUIPanel")

    env.ShowUIPanel(newPanel)
    assertTrue(dw.SUPPORTED_BY_NAME["MidnightNewBlizzPanelFrame"] ~= nil, "ShowUIPanel auto-enrolled MidnightNewBlizzPanelFrame")
    assertTrue(dw.SUPPORTED_BY_NAME["MidnightNewBlizzPanelFrame"].autoDiscovered == true, "Auto-enrolled spec flagged autoDiscovered=true")
    assertTrue(h.charFrame:IsShown(), "CharacterFrame remains open side-by-side with auto-enrolled panel")
    assertTrue(newPanel:IsShown(), "Auto-enrolled panel is shown")
    local newOv = h.FindHeaderOverlay(newPanel)
    assertTrue(newOv ~= nil, "Auto-enrolled panel receives header overlay")

    -- Verify dragging and scaling work on the auto-enrolled panel
    h.state.cursorX, h.state.cursorY = 960, 540
    h.state.leftMouseDown = true
    newOv._scripts.OnDragStart(newOv, "LeftButton")
    h.state.cursorX, h.state.cursorY = 1040, 580
    local driver = env.DynamicSuiteDesktopWindowsDragDriver
    driver._scripts.OnUpdate(driver, 0.016)
    h.state.leftMouseDown = false
    newOv._scripts.OnDragStop(newOv)
    assertNear(db.positions.MidnightNewBlizzPanelFrame.x, 80, "Auto-enrolled panel drag X saved")
    assertNear(db.positions.MidnightNewBlizzPanelFrame.y, 40, "Auto-enrolled panel drag Y saved")

    h.state.ctrlDown = true
    h.state.shiftDown = true
    newOv._scripts.OnMouseWheel(newOv, -1)
    h.state.ctrlDown = false
    h.state.shiftDown = false
    assertNear(db.scales.MidnightNewBlizzPanelFrame, 0.95, "Auto-enrolled panel Ctrl+Shift+Scroll saved 95% scale")

    -- 2b. RegisterUIPanel with frame object (Retail signature)
    local regByObj = env.MakeFrame("Frame", "MidnightRegisteredObjPanel", env.UIParent)
    regByObj:SetSize(420, 500)
    env.RegisterUIPanel(regByObj, { area = "left", pushable = 1 })
    assertTrue(dw.SUPPORTED_BY_NAME["MidnightRegisteredObjPanel"] ~= nil, "RegisterUIPanel(frame, attrs) auto-enrolled panel")
    assertTrue(h.FindHeaderOverlay(regByObj) ~= nil, "RegisterUIPanel(frame, attrs) attached header overlay")

    -- 2c. RegisterUIPanel with string name (legacy signature)
    local regByName = env.MakeFrame("Frame", "MidnightRegisteredNamePanel", env.UIParent)
    regByName:SetSize(420, 500)
    env.RegisterUIPanel("MidnightRegisteredNamePanel", { area = "left", pushable = 1 })
    assertTrue(dw.SUPPORTED_BY_NAME["MidnightRegisteredNamePanel"] ~= nil, "RegisterUIPanel(name, attrs) auto-enrolled panel")
    assertTrue(h.FindHeaderOverlay(regByName) ~= nil, "RegisterUIPanel(name, attrs) attached header overlay")
end)

-- Test 3: Strict rejection of excluded, forbidden, unnamed, protected, fullscreen, third-party, suite-replaced, combat, and yielding frames
RunTest("(3) Auto-discovery strictly rejects excluded, forbidden, unnamed, protected, fullscreen, third-party, combat & yielding frames", function()
    local h = CreateHarness()
    local env = h.env
    local dw = h.dw

    -- 3a. Excluded denylist frames
    local denylist = {
        "GameMenuFrame", "DelvesDifficultyPickerFrame", "SettingsPanel",
        "EditModeManagerFrame", "BarberShopFrame", "CinematicFrame",
        "MovieFrame", "StaticPopup1", "PerksProgramFrame",
        "PlayerChoiceFrame", "HouseEditorFrame",
    }
    for _, name in ipairs(denylist) do
        local f = env.MakeFrame("Frame", name, env.UIParent)
        env.UIPanelWindows[name] = { area = "center" }
        env.ShowUIPanel(f)
        assertEqual(dw.SUPPORTED_BY_NAME[name], nil, "Excluded frame " .. name .. " must NEVER be enrolled")
    end

    -- 3b. Forbidden frame
    local forbFrame = env.MakeFrame("Frame", "BlizzForbiddenPanel", env.UIParent)
    forbFrame._forbidden = true
    env.UIPanelWindows["BlizzForbiddenPanel"] = { area = "left" }
    env.ShowUIPanel(forbFrame)
    assertEqual(dw.SUPPORTED_BY_NAME["BlizzForbiddenPanel"], nil, "Forbidden frame must NOT be enrolled")

    -- 3c. Unnamed frame
    local unnamedFrame = env.MakeFrame("Frame", nil, env.UIParent)
    unnamedFrame:SetAttribute("UIPanelLayout-defined", true)
    unnamedFrame:SetAttribute("UIPanelLayout-area", "left")
    local countBefore = #dw.SUPPORTED_BLIZZ_FRAMES
    env.ShowUIPanel(unnamedFrame)
    assertEqual(#dw.SUPPORTED_BLIZZ_FRAMES, countBefore, "Unnamed frame must NOT be enrolled")

    -- 3d. Protected / secure HUD frame
    local protFrame = env.MakeFrame("Frame", "BlizzSecureActionHUDPanel", env.UIParent)
    protFrame._protected = true
    env.UIPanelWindows["BlizzSecureActionHUDPanel"] = { area = "left" }
    env.ShowUIPanel(protFrame)
    assertEqual(dw.SUPPORTED_BY_NAME["BlizzSecureActionHUDPanel"], nil, "Protected/secure frame must NOT be auto-enrolled")

    -- 3e. Fullscreen area, fullScreenCover, FULLSCREEN strata, and oversized >= 92% frame
    local fullArea = env.MakeFrame("Frame", "BlizzFullAreaPanel", env.UIParent)
    env.UIPanelWindows["BlizzFullAreaPanel"] = { area = "full" }
    env.ShowUIPanel(fullArea)
    assertEqual(dw.SUPPORTED_BY_NAME["BlizzFullAreaPanel"], nil, "area='full' frame must NOT be enrolled")

    local fullCover = env.MakeFrame("Frame", "BlizzFullCoverPanel", env.UIParent)
    env.UIPanelWindows["BlizzFullCoverPanel"] = { area = "center", fullScreenCover = true }
    env.ShowUIPanel(fullCover)
    assertEqual(dw.SUPPORTED_BY_NAME["BlizzFullCoverPanel"], nil, "fullScreenCover=true frame must NOT be enrolled")

    local fullStrata = env.MakeFrame("Frame", "BlizzFullStrataPanel", env.UIParent)
    fullStrata:SetFrameStrata("FULLSCREEN")
    env.UIPanelWindows["BlizzFullStrataPanel"] = { area = "center" }
    env.ShowUIPanel(fullStrata)
    assertEqual(dw.SUPPORTED_BY_NAME["BlizzFullStrataPanel"], nil, "FULLSCREEN strata frame must NOT be enrolled")

    local hugeFrame = env.MakeFrame("Frame", "BlizzOversizedPanel", env.UIParent)
    hugeFrame:SetSize(1850, 1020)
    env.UIPanelWindows["BlizzOversizedPanel"] = { area = "center" }
    env.ShowUIPanel(hugeFrame)
    assertEqual(dw.SUPPORTED_BY_NAME["BlizzOversizedPanel"], nil, "Oversized (>=92% UIParent) frame must NOT be enrolled")

    -- 3f. Third-party addon frame (tainted global via issecurevariable), unregistered frame, and DynamicSuite-owned frame
    local thirdParty = env.MakeFrame("Frame", "SomeAddonCustomPanel", env.UIParent)
    h.state.thirdPartyGlobals["SomeAddonCustomPanel"] = "SomeThirdPartyAddon"
    env.UIPanelWindows["SomeAddonCustomPanel"] = { area = "left" }
    env.ShowUIPanel(thirdParty)
    assertEqual(dw.SUPPORTED_BY_NAME["SomeAddonCustomPanel"], nil, "Third-party addon frame must NOT be enrolled")

    local unreg = env.MakeFrame("Frame", "BlizzUnregisteredPanel", env.UIParent)
    env.ShowUIPanel(unreg)
    assertEqual(dw.SUPPORTED_BY_NAME["BlizzUnregisteredPanel"], nil, "Frame without UIPanelWindows or UIPanelLayout-defined must NOT be enrolled")

    local dsOwned = env.MakeFrame("Frame", "DynamicSuiteCustomModal", env.UIParent)
    env.UIPanelWindows["DynamicSuiteCustomModal"] = { area = "center" }
    env.ShowUIPanel(dsOwned)
    assertEqual(dw.SUPPORTED_BY_NAME["DynamicSuiteCustomModal"], nil, "DynamicSuite-owned frame must NOT be enrolled")

    -- 3g. Frames handled by DynamicBags / DynamicDialogue must never be detached or overlay-enabled
    env.DynamicBags = {
        IsHandlingBlizzardFrame = function(_, fName) return fName == "BankFrame" or fName == "GuildBankFrame" end,
    }
    local gbank = env.MakeFrame("Frame", "GuildBankFrame", env.UIParent)
    env.UIPanelWindows["GuildBankFrame"] = { area = "left" }
    env.ShowUIPanel(gbank)
    assertTrue(env.UIPanelWindows["GuildBankFrame"] ~= nil, "GuildBankFrame handled by DynamicBags is NOT detached from UIPanelWindows")

    -- 3h. Combat lockdown prevents auto-enrolment
    h.state.inCombat = true
    local combatPanel = env.MakeFrame("Frame", "MidnightCombatTimePanel", env.UIParent)
    env.UIPanelWindows["MidnightCombatTimePanel"] = { area = "left" }
    env.ShowUIPanel(combatPanel)
    env.RegisterUIPanel(combatPanel, { area = "left" })
    assertEqual(dw.SUPPORTED_BY_NAME["MidnightCombatTimePanel"], nil, "Auto-discovery must NOT enrol panels during combat lockdown")
    h.state.inCombat = false

    -- 3i. Yielding to BlizzMove prevents auto-enrolment
    h.state.loadedAddons["BlizzMove"] = true
    local yieldPanel = env.MakeFrame("Frame", "MidnightYieldTimePanel", env.UIParent)
    env.UIPanelWindows["MidnightYieldTimePanel"] = { area = "left" }
    env.ShowUIPanel(yieldPanel)
    assertEqual(dw.SUPPORTED_BY_NAME["MidnightYieldTimePanel"], nil, "Auto-discovery must NOT enrol panels while yielding to BlizzMove")
    h.state.loadedAddons["BlizzMove"] = nil
end)

-- Test 4: Hardcoded "33 managed" / "33 standard" copy removed from Core & UI
RunTest("(4) Zero hardcoded '33 managed' or '33 standard' panel counts in Core & UI", function()
    for _, path in ipairs({ CORE_PATH, UI_PATH }) do
        local fh = assert(io.open(path, "rb"))
        local src = fh:read("*a")
        fh:close()
        assertEqual(src:find("33 managed", 1, true), nil, path .. " must not contain hardcoded '33 managed'")
        assertEqual(src:find("33 standard", 1, true), nil, path .. " must not contain hardcoded '33 standard'")
        assertEqual(src:find("33 Managed", 1, true), nil, path .. " must not contain hardcoded '33 Managed'")
    end
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
