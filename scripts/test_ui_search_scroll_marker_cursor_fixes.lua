-- ============================================================================
-- Headless Lua 5.1 Regression Suite: Five Post-481f0b5 UI & Coexistence Fixes
-- Verifies:
--   T01. Context-aware search bar scope & empty-focus behaviour
--   T02. Uniform 4px scrollbar hover highlight & smooth non-snapping thumb drag
--   T03. DynamicMarker 2-row "Auto-Hide Focus Icons by Zone" layout (800x520 & 980x680)
--   T04. DynamicCursor single ring instance & EllesmereUI Cursor Circle coexistence
-- Pure ASCII Only.
-- ============================================================================

local CORE_PATH     = "DynamicSuite/DynamicSuite_Core.lua"
local UI_PATH       = "DynamicSuite/DynamicSuite_UI.lua"
local MARKER_PATH   = "DynamicSuite/Modules/DynamicMarker.lua"
local CURSOR_PATH   = "DynamicSuite/Modules/DynamicCursor.lua"
local VAULT_PATH    = "DynamicSuite/Modules/DynamicVault.lua"
local DIALOGUE_PATH = "DynamicSuite/Modules/DynamicDialogue.lua"
local LOAD_PATH     = "DynamicSuite/Modules/DynamicLoad.lua"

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
    if math.abs((tonumber(actual) or 0) - (tonumber(expected) or 0)) > (tol or 1.0) then
        error(string.format("ASSERTION FAILED: %s (expected=%.2f +/- %.2f, actual=%.2f)",
            tostring(msg), tonumber(expected) or 0, tonumber(tol) or 1.0, tonumber(actual) or 0), 2)
    end
end

local function BuildMockEnv(opts)
    opts = opts or {}
    local loadedAddons = opts.loadedAddons or { DynamicSuite = true, DynamicLoad = true }
    local cursorX, cursorY = 400, 300
    local leftMouseDown = true
    local nowTime = 100.0
    local ringCreateCount = 0
    local allFrames = {}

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
        function w:GetEffectiveScale() return self._effScaleOverride or self._scale end
        function w:SetSize(ww, hh)
            local changed = (self._width ~= ww or self._height ~= hh)
            self._width = ww
            self._height = hh
            self._bottom = self._top - (hh or 0)
            if changed and not self._inSizeChanged and self._scripts.OnSizeChanged then
                self._inSizeChanged = true
                self._scripts.OnSizeChanged(self, ww, hh)
                self._inSizeChanged = false
            end
        end
        function w:SetWidth(ww)
            local changed = (self._width ~= ww)
            self._width = ww
            if changed and not self._inSizeChanged and self._scripts.OnSizeChanged then
                self._inSizeChanged = true
                self._scripts.OnSizeChanged(self, ww, self._height)
                self._inSizeChanged = false
            end
        end
        function w:SetHeight(hh)
            local changed = (self._height ~= hh)
            self._height = hh
            self._bottom = self._top - (hh or 0)
            if changed and not self._inSizeChanged and self._scripts.OnSizeChanged then
                self._inSizeChanged = true
                self._scripts.OnSizeChanged(self, self._width, hh)
                self._inSizeChanged = false
            end
        end
        function w:GetWidth() return self._width end
        function w:GetHeight() return self._height end
        function w:GetTop() return self._top end
        function w:GetBottom() return self._bottomOverride ~= nil and self._bottomOverride or (self._top - (self._height or 0)) end
        function w:GetLeft() return self._leftOverride ~= nil and self._leftOverride or 100 end
        function w:GetRight() return (self._leftOverride ~= nil and self._leftOverride or 100) + (self._width or 0) end
        function w:GetCenter() return 500, 300 end
        function w:SetFrameStrata(s) self._strata = s end
        function w:GetFrameStrata() return self._strata end
        function w:SetFrameLevel(l) self._level = l end
        function w:GetFrameLevel() return self._level end
        function w:SetPoint(...) self._points[#self._points + 1] = { ... } end
        function w:SetAllPoints() end
        function w:ClearAllPoints() self._points = {} end
        function w:GetNumPoints() return #self._points end
        function w:GetPoint(i) local p = self._points[i or 1]; if p then return unpack(p) end end
        function w:SetParent(p) self._parent = p end
        function w:GetParent() return self._parent end
        function w:GetName() return self._name end
        function w:SetClipsChildren() end
        function w:SetClampedToScreen() end
        function w:SetClampRectInsets() end
        function w:SetMovable() end
        function w:SetResizable() end
        function w:SetResizeBounds() end
        function w:SetMinResize() end
        function w:SetMaxResize() end
        function w:EnableMouse() end
        function w:EnableMouseWheel() end
        function w:EnableKeyboard() end
        function w:SetPropagateKeyboardInput() end
        function w:RegisterForClicks() end
        function w:RegisterForDrag() end
        function w:SetToplevel() end
        function w:SetIgnoreParentAlpha() end
        function w:SetHitRectInsets() end
        function w:SetBackdrop(bd) self._backdrop = bd end
        function w:GetBackdrop() return self._backdrop end
        function w:SetBackdropColor(r, g, b, a) self._backdropColor = { r, g, b, a } end
        function w:SetBackdropBorderColor() end
        function w:SetEnabled(e) self._enabled = (e == true) end
        function w:Enable() self._enabled = true end
        function w:Disable() self._enabled = false end
        function w:IsEnabled() return self._enabled end
        function w:Raise() end
        function w:Lower() end
        function w:StartMoving() end
        function w:StartSizing() end
        function w:StopMovingOrSizing() end
        function w:SetChecked(c) self._checked = (c == true) end
        function w:GetChecked() return self._checked == true end
        function w:SetShadowColor() end
        function w:SetShadowOffset() end
        function w:SetTextInsets() end
        function w:SetFontObject(fo) if fo ~= nil and fo ~= "" then self._hasFont = true end end
        function w:UpdateScrollChildRect() end
        function w:IsMouseOver() return self._mouseOver == true end
        function w:SetScript(ev, fn) self._scripts[ev] = fn end
        function w:GetScript(ev) return self._scripts[ev] end
        function w:HasScript(ev) return ev == "OnShow" or ev == "OnHide" or ev == "OnUpdate" or ev == "OnCooldownDone" end
        function w:HookScript(ev, fn)
            local prev = self._scripts[ev]
            self._scripts[ev] = function(...)
                if prev then prev(...) end
                return fn(...)
            end
        end
        function w:RegisterEvent() end
        function w:UnregisterEvent() end
        function w:UnregisterAllEvents() end
        function w:SetAutoFocus() end
        function w:SetMultiLine() end
        function w:SetMaxLetters() end
        function w:SetNumeric() end
        function w:SetText(t)
            if self._type == "FontString" and not self._hasFont then
                error("FontString:SetText(): Font not set", 2)
            end
            self._text = tostring(t or "")
        end
        function w:GetText() return self._text end
        function w:SetFont() self._hasFont = true; return true end
        function w:GetFont() return "Fonts\\FRIZQT__.TTF", 11, "" end
        function w:SetTextColor() end
        function w:SetJustifyH() end
        function w:SetJustifyV() end
        function w:SetWordWrap() end
        function w:SetMaxLines() end
        function w:SetSpacing() end
        function w:SetNonSpaceWrap() end
        function w:SetIndentedWordWrap() end
        function w:GetStringWidth() return #(self._text or "") * 6.5 end
        function w:GetUnboundedStringWidth() return #(self._text or "") * 6.5 end
        function w:GetStringHeight() return 14 end
        function w:SetFocus()
            self._focused = true
            if self._scripts.OnEditFocusGained then self._scripts.OnEditFocusGained(self) end
        end
        function w:ClearFocus()
            self._focused = false
            if self._scripts.OnEditFocusLost then self._scripts.OnEditFocusLost(self) end
        end
        function w:HasFocus() return self._focused == true end
        function w:HighlightText() end
        function w:SetCursorPosition() end
        function w:SetTexture(tex) self._texture = tex end
        function w:GetTexture() return self._texture end
        function w:SetAtlas(a) self._texture = a end
        function w:SetTexCoord() end
        function w:SetVertexColor(r, g, b, a) self._color = { r, g, b, a } end
        function w:SetColorTexture(r, g, b, a) self._color = { r, g, b, a } end
        function w:SetBlendMode() end
        function w:SetDesaturated() end
        function w:SetSnapToPixelGrid(v) self._snapToPixelGrid = v end
        function w:SetTexelSnappingBias(v) self._texelSnappingBias = v end
        function w:SetRotation() end
        function w:SetOrientation() end
        function w:SetMinMaxValues(mn, mx) self._minVal, self._maxVal = mn, mx end
        function w:SetValue(v) self._val = v end
        function w:GetValue() return self._val or 0 end
        function w:SetValueStep() end
        function w:SetObeyStepOnDrag() end
        function w:SetThumbTexture() end
        function w:SetStatusBarTexture() end
        function w:SetStatusBarColor() end
        function w:SetDrawEdge() end
        function w:SetDrawBling() end
        function w:SetDrawSwipe() end
        function w:SetReverse() end
        function w:SetHideCountdownNumbers() end
        function w:SetSwipeTexture() end
        function w:SetSwipeColor() end
        function w:SetCooldown() end
        function w:SetScrollChild(ch) self._scrollChild = ch end
        function w:GetScrollChild() return self._scrollChild end
        function w:SetVerticalScroll(v)
            local nextV = tonumber(v) or 0
            local changed = (nextV ~= self._vScroll)
            self._vScroll = nextV
            if changed and not self._inVScroll and self._scripts.OnVerticalScroll then
                self._inVScroll = true
                self._scripts.OnVerticalScroll(self, self._vScroll)
                self._inVScroll = false
            end
        end
        function w:GetVerticalScroll() return self._vScroll or 0 end
        function w:GetVerticalScrollRange()
            local ch = self._scrollChild and (self._scrollChild:GetHeight() or 0) or 0
            local vh = self:GetHeight() or 0
            return math.max(0, ch - vh)
        end
        function w:CreateTexture(tName)
            local t = MakeWidget("Texture", tName, self)
            self._regions[#self._regions + 1] = t
            return t
        end
        function w:CreateFontString(fName, _, inherits)
            local fs = MakeWidget("FontString", fName, self, inherits)
            self._regions[#self._regions + 1] = fs
            return fs
        end
        function w:CreateAnimationGroup()
            return {
                CreateAnimation = function()
                    return { SetOrder = function() end, SetDuration = function() end, SetFromAlpha = function() end, SetToAlpha = function() end }
                end,
                SetScript = function() end,
                Stop = function() end,
                Play = function() end,
            }
        end
        function w:GetChildren() return unpack(self._children) end
        function w:GetRegions() return unpack(self._regions) end
        function w:SetAttribute() end
        function w:GetAttribute() return nil end
        function w:IsForbidden() return false end
        if parent and parent._children then
            parent._children[#parent._children + 1] = w
        end
        allFrames[#allFrames + 1] = w
        return w
    end

    local env = setmetatable({}, { __index = _G })
    env._G = env
    env.UIParent = MakeWidget("Frame", "UIParent", nil)
    env.UIParent:SetSize(1920, 1080)
    env.WorldFrame = MakeWidget("Frame", "WorldFrame", nil)
    env.GameTooltip = MakeWidget("GameTooltip", "GameTooltip", env.UIParent)
    env.GameTooltip.SetOwner = function() end
    env.GameTooltip.AddLine = function() end
    env.GameTooltip.AddDoubleLine = function() end
    env.UISpecialFrames = {}
    env.SlashCmdList = {}
    env.SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 856, IG_MAINMENU_OPTION = 852 }
    env.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
    env.PlaySound = function() end
    env.GetTime = function() return nowTime end
    env.GetCursorPosition = function() return cursorX, cursorY end
    env.IsMouseButtonDown = function(btn) return (btn == "LeftButton") and leftMouseDown or false end
    env.GetScreenWidth = function() return 1920 end
    env.GetScreenHeight = function() return 1080 end
    env.GetPhysicalScreenSize = function() return 1920, 1080 end
    env.GetFramerate = function() return 60 end
    env.UpdateAddOnMemoryUsage = function() end
    env.GetAddOnMemoryUsage = function() return 0 end
    env.UnitName = function() return "Testplayer" end
    env.GetRealmName = function() return "Frostmourne" end
    env.UnitClass = function() return "Mage", "MAGE", 8 end
    env.UnitLevel = function() return 90 end
    env.UnitFactionGroup = function() return "Alliance" end
    env.InCombatLockdown = function() return false end
    env.IsInInstance = function() return false, "none" end
    env.GetInstanceInfo = function() return "Stormwind", "none", 0 end
    env.GetSpecialization = function() return 1 end
    env.GetSpecializationInfo = function() return 62, "Arcane" end
    env.GetCVar = function() return "0" end
    env.SetCVar = function() end
    env.IsShiftKeyDown = function() return false end
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.SpellIsTargeting = function() return false end
    env.hooksecurefunc = function() end
    env.CreateFrame = function(ft, nm, par, tmpl)
        if nm == "DynamicCursorRingFrame" then ringCreateCount = ringCreateCount + 1 end
        local fr = MakeWidget(ft, nm, par, tmpl)
        if type(nm) == "string" and nm ~= "" then env[nm] = fr end
        return fr
    end
    env.C_Timer = {
        After = function() end,
        NewTimer = function() return { Cancel = function() end } end,
        NewTicker = function() return { Cancel = function() end } end,
    }
    env.C_EventUtils = { IsEventValid = function() return true end }
    env.C_AddOns = {
        GetAddOnMetadata = function() return "2.12.0" end,
        GetAddOnInfo = function(n) if loadedAddons[n] then return n, n, "", true, "INSECURE", false end return nil end,
        IsAddOnLoaded = function(n) return loadedAddons[n] == true end,
        GetAddOnEnableState = function(n) return loadedAddons[n] and 2 or 0 end,
        EnableAddOn = function(n) loadedAddons[n] = true end,
        DisableAddOn = function(n) loadedAddons[n] = false end,
        GetNumAddOns = function() return 0 end,
    }
    env.GetAddOnMetadata = env.C_AddOns.GetAddOnMetadata
    env.IsAddOnLoaded = env.C_AddOns.IsAddOnLoaded
    env.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
    env.ChatFrame1 = env.DEFAULT_CHAT_FRAME
    env.print = function() end
    env.issecretvalue = function() return false end
    env.canaccessvalue = function() return true end
    env.strtrim = function(s) return tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "") end
    env.wipe = function(t) if type(t) == "table" then for k in pairs(t) do t[k] = nil end end return t end
    env.tinsert = table.insert
    env.tremove = table.remove
    env.GetLocale = function() return "enUS" end
    env.CopyTable = function(src, seen)
        if type(src) ~= "table" then return src end
        seen = seen or {}
        if seen[src] then return seen[src] end
        local dst = {}
        seen[src] = dst
        for k, v in pairs(src) do
            dst[env.CopyTable(k, seen)] = env.CopyTable(v, seen)
        end
        return dst
    end
    if not string.trim then
        string.trim = function(s) return tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "") end
    end
    env.string = string
    env.DynamicSuiteDB = {
        global = {
            accentKey = "CYAN",
            surfaceTheme = "MIDNIGHT_BLACK",
            disabledModules = {},
            granularModes = {},
            acknowledgedConflicts = {},
        },
    }
    env.DynamicLoadDB = {}
    env.DynamicMarkerDB = {}
    env.DynamicCursorDB = {}
    env.DynamicVaultDB = {}
    env.DynamicDialogueDB = {}

    local function loadChunk(path, addonFolder, addonTable)
        local fn, err = loadfile(path)
        assertTrue(fn ~= nil, "loadfile failed for " .. path .. ": " .. tostring(err))
        setfenv(fn, env)
        fn(addonFolder, addonTable)
    end

    local state = {
        setCursor = function(x, y) cursorX, cursorY = x, y end,
        setLeftMouse = function(down) leftMouseDown = down end,
        setTime = function(t) nowTime = t end,
        getRingCreateCount = function() return ringCreateCount end,
        loadedAddons = loadedAddons,
        loadChunk = loadChunk,
        makeWidget = MakeWidget,
    }
    return env, state
end

local function IsAccentColor(col, ar, ag, ab)
    if type(col) ~= "table" then return false end
    return math.abs((col[1] or 0) - ar) < 0.08
        and math.abs((col[2] or 0) - ag) < 0.08
        and math.abs((col[3] or 0) - ab) < 0.08
end

local function VerifyScrollbarHoverAndSmoothDrag(label, sf, thumb, state, accentRGB, getThumbColor)
    assertTrue(sf ~= nil and thumb ~= nil, label .. ": scrollFrame and thumb exist")
    local ar, ag, ab = accentRGB[1], accentRGB[2], accentRGB[3]

    -- 1. Idle color is muted slate (NOT Live Suite Accent)
    local idleCol = getThumbColor(thumb)
    assertTrue(not IsAccentColor(idleCol, ar, ag, ab), label .. ": initial idle thumb is muted slate, not accent")

    -- 2. OnEnter lights up in Live Suite Accent
    local onEnter = thumb:GetScript("OnEnter")
    assertTrue(type(onEnter) == "function", label .. ": thumb has OnEnter")
    thumb._mouseOver = true
    onEnter(thumb)
    local hoverCol = getThumbColor(thumb)
    assertTrue(IsAccentColor(hoverCol, ar, ag, ab), label .. ": thumb highlights in Live Suite Accent on OnEnter")

    -- 3. OnLeave returns to muted slate EVEN IF IsMouseOver() still returns true (WoW OnLeave quirk)
    local onLeave = thumb:GetScript("OnLeave")
    assertTrue(type(onLeave) == "function", label .. ": thumb has OnLeave")
    thumb._mouseOver = true
    onLeave(thumb)
    local leaveCol = getThumbColor(thumb)
    assertTrue(not IsAccentColor(leaveCol, ar, ag, ab), label .. ": thumb returns to muted slate on OnLeave")
    thumb._mouseOver = false

    -- 4. Left-click on thumb at an off-center cursor Y must NOT snap scroll position
    sf:SetVerticalScroll(120)
    local startScroll = sf:GetVerticalScroll()
    assertNear(startScroll, 120, 0.5, label .. ": starting scroll set to 120")

    state.setLeftMouse(true)
    state.setCursor(500, 480) -- intentionally far from thumb center
    local onMouseDown = thumb:GetScript("OnMouseDown")
    assertTrue(type(onMouseDown) == "function", label .. ": thumb has OnMouseDown")
    onMouseDown(thumb, "LeftButton")

    local afterDownScroll = sf:GetVerticalScroll()
    assertNear(afterDownScroll, 120, 0.5, label .. ": thumb OnMouseDown causes ZERO initial snap")
    local dragCol = getThumbColor(thumb)
    assertTrue(IsAccentColor(dragCol, ar, ag, ab), label .. ": thumb stays highlighted in Live Suite Accent while dragging")

    -- 5. Moving cursor down by 40px and ticking OnUpdate drags smoothly by relative delta
    local onUpdate = thumb:GetScript("OnUpdate")
    assertTrue(type(onUpdate) == "function", label .. ": thumb attaches OnUpdate during drag")
    state.setCursor(500, 440)
    onUpdate(thumb, 0.016)
    local draggedScroll = sf:GetVerticalScroll()
    assertTrue(draggedScroll > 120, label .. ": dragging thumb down advances scroll smoothly (got " .. tostring(draggedScroll) .. ")")

    -- 6. MouseUp stops dragging and clears OnUpdate
    local onMouseUp = thumb:GetScript("OnMouseUp")
    assertTrue(type(onMouseUp) == "function", label .. ": thumb has OnMouseUp")
    state.setLeftMouse(false)
    onMouseUp(thumb, "LeftButton")
    assertEqual(thumb:GetScript("OnUpdate"), nil, label .. ": OnMouseUp clears OnUpdate")
    local afterUpCol = getThumbColor(thumb)
    assertTrue(not IsAccentColor(afterUpCol, ar, ag, ab), label .. ": thumb returns to muted slate after drag ends")
end

-- ============================================================================
-- T01: Context-Aware Search Bar Scope & Empty Focus
-- ============================================================================
local function T01_ContextAwareSearchScopeAndEmptyFocus()
    local env, st = BuildMockEnv()
    local addonTable = {}
    st.loadChunk(CORE_PATH, "DynamicSuite", addonTable)
    st.loadChunk(UI_PATH, "DynamicSuite", addonTable)

    -- Register lightweight embedded peer modules for Prep and Marker
    local function RegisterStub(key, addonName)
        env.DynamicSuite.modules = env.DynamicSuite.modules or {}
        local mod = {
            key = key,
            addonName = addonName,
            title = addonName,
            version = "2.12.0",
            RenderEmbedded = function(parent)
                local card = env.CreateFrame("Frame", nil, parent)
                card:SetSize(400, 56)
                card.bg = card:CreateTexture(nil, "BACKGROUND")
                local fs = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                fs:SetText("Buff Reminder Toggle")
                return card
            end,
        }
        env.DynamicSuite.modules[key] = mod
        env.DynamicSuite.modules[addonName] = mod
    end
    RegisterStub("prep", "DynamicPrep")
    RegisterStub("marker", "DynamicMarker")
    RegisterStub("cursor", "DynamicCursor")

    local f = addonTable.CreateMainConfigUI()
    f:Show()

    -- 1. Switching to DynamicPrep immediately updates scope button to "Prep Only"
    addonTable.OpenPeerModule("DynamicPrep")
    assertEqual(addonTable.GetActiveWorkspaceView(), "PEER_HOST", "OpenPeerModule(DynamicPrep) enters PEER_HOST")
    assertEqual(f.workspaceScopeBtn:IsShown(), true, "Scope button shown on DynamicPrep")
    assertEqual(f.workspaceScopeBtn.label:GetText(), "Prep Only", "Scope button label updates to 'Prep Only'")
    assertEqual(f.workspaceScopeModuleKey, "DynamicPrep", "Active scope key updates to 'DynamicPrep'")

    -- 2. Switching to DynamicMarker immediately updates scope button to "Marker Only"
    addonTable.OpenPeerModule("DynamicMarker")
    assertEqual(f.workspaceScopeBtn:IsShown(), true, "Scope button shown on DynamicMarker")
    assertEqual(f.workspaceScopeBtn.label:GetText(), "Marker Only", "Scope button label updates to 'Marker Only'")
    assertEqual(f.workspaceScopeModuleKey, "DynamicMarker", "Active scope key updates to 'DynamicMarker'")

    -- 3. Switching to DynamicLoad shows "Load Only"
    addonTable.OpenWorkspaceView("DYNAMICLOAD")
    assertEqual(f.workspaceScopeBtn:IsShown(), true, "Scope button shown on DynamicLoad")
    assertEqual(f.workspaceScopeBtn.label:GetText(), "Load Only", "Scope button label updates to 'Load Only'")
    assertEqual(f.workspaceScopeModuleKey, "DynamicLoad", "Active scope key updates to 'DynamicLoad'")

    -- 4. Non-module views (Suite Studio & Guided Setup) hide <Module> Only cleanly
    addonTable.OpenWorkspaceView("THEME_STUDIO")
    assertEqual(f.workspaceScopeBtn:IsShown(), false, "Scope button hidden on Suite Studio")
    assertEqual(f.workspaceScopeModuleKey, nil, "Active scope key cleared on Suite Studio")

    addonTable.OpenWorkspaceView("GUIDED_SETUP")
    assertEqual(f.workspaceScopeBtn:IsShown(), false, "Scope button hidden on Guided Setup")

    -- 5. Focusing an empty search box on DynamicPrep must NEVER jump to SEARCH_VIEW or hide Prep Only
    addonTable.OpenPeerModule("DynamicPrep")
    f.workspaceSearchScope = "ALL"
    f.workspaceSearchBox:SetText("")
    f.workspaceSearchBox:SetFocus()
    assertEqual(addonTable.GetActiveWorkspaceView(), "PEER_HOST", "Empty focus must NOT jump to SEARCH_VIEW")
    assertEqual(f.searchView:IsShown(), false, "Global Feature Finder stays hidden on empty focus")
    assertEqual(f.workspaceScopeBtn:IsShown(), true, "Prep Only stays visible on empty focus")
    assertEqual(f.workspaceScopeBtn.label:GetText(), "Prep Only", "Prep Only label intact on empty focus")

    -- 6. Typing a non-empty query in ALL scope enters SEARCH_VIEW while keeping Prep Only visible
    f.workspaceSearchBox:SetText("buff")
    f.workspaceSearchBox:GetScript("OnTextChanged")(f.workspaceSearchBox, true)
    assertEqual(addonTable.GetActiveWorkspaceView(), "SEARCH_VIEW", "Typing non-empty query in ALL scope opens SEARCH_VIEW")
    assertEqual(f.workspaceScopeBtn:IsShown(), true, "Prep Only remains visible while viewing search results")
    assertEqual(f.workspaceScopeBtn.label:GetText(), "Prep Only", "Prep Only label remains intact in SEARCH_VIEW")

    -- 7. Clicking Prep Only from SEARCH_VIEW toggles back to DynamicPrep with MODULE scope
    f.workspaceScopeBtn:GetScript("OnClick")(f.workspaceScopeBtn, "LeftButton")
    assertEqual(addonTable.GetActiveWorkspaceView(), "PEER_HOST", "Clicking Prep Only returns to DynamicPrep")
    assertEqual(f.workspaceSearchScope, "MODULE", "Scope switched to MODULE")
    assertEqual(f.workspaceScopeBtn:IsShown(), true, "Prep Only remains visible in MODULE scope")
end

-- ============================================================================
-- T02: Uniform Scrollbar Hover Highlight & Non-Snapping Thumb Drag
-- ============================================================================
local function T02_UniformScrollbarHoverAndSmoothDrag()
    local env, st = BuildMockEnv()
    local addonTable = {}
    st.loadChunk(CORE_PATH, "DynamicSuite", addonTable)
    st.loadChunk(UI_PATH, "DynamicSuite", addonTable)
    st.loadChunk(LOAD_PATH, "DynamicSuite", addonTable)
    st.loadChunk(MARKER_PATH, "DynamicSuite", addonTable)
    st.loadChunk(CURSOR_PATH, "DynamicSuite", addonTable)
    st.loadChunk(VAULT_PATH, "DynamicSuite", addonTable)
    st.loadChunk(DIALOGUE_PATH, "DynamicSuite", addonTable)

    local f = addonTable.CreateMainConfigUI()
    f:Show()
    local ar, ag, ab = env.DynamicSuite.UI.GetActiveAccentColor()
    local acc = { ar, ag, ab }

    -- 1. Shared UI.CreateObsidianScrollArea
    local host = env.CreateFrame("Frame", nil, env.UIParent)
    host:SetSize(560, 300)
    local area = env.DynamicSuite.UI.CreateObsidianScrollArea(host, { contentHeight = 900 })
    area.scrollFrame:SetSize(540, 300)
    area.content:SetSize(540, 900)
    area.track:SetSize(4, 296)
    area.UpdateScrollbar()
    VerifyScrollbarHoverAndSmoothDrag("UI.CreateObsidianScrollArea", area.scrollFrame, area.thumb, st, acc, function(th) return th.tex._color end)

    -- 2. Hub Suite Studio (tvThumb)
    addonTable.OpenWorkspaceView("THEME_STUDIO")
    f.tvScroll:SetSize(540, 260)
    f.tvScroll:GetScrollChild():SetHeight(900)
    VerifyScrollbarHoverAndSmoothDrag("DynamicSuite_UI tvThumb", f.tvScroll, f.tvThumb, st, acc, function(th) return th.tex._color end)

    -- 3. Hub Global Feature Finder (resultsThumb)
    f.resultsScroll:SetSize(540, 260)
    f.resultsScroll:GetScrollChild():SetHeight(900)
    VerifyScrollbarHoverAndSmoothDrag("DynamicSuite_UI resultsThumb", f.resultsScroll, f.resultsThumb, st, acc, function(th) return th.tex._color end)

    -- 4. Hub Guided Setup Step 1 (qsStyleThumb) & Step 3 (modGridThumb)
    f.qsStyleScroll:SetSize(540, 180)
    f.qsStyleScroll:GetScrollChild():SetHeight(500)
    VerifyScrollbarHoverAndSmoothDrag("DynamicSuite_UI qsStyleThumb", f.qsStyleScroll, f.qsStyleThumb, st, acc, function(th) return th.tex._color end)

    f.modGridScroll:SetSize(540, 180)
    f.modGridScroll:GetScrollChild():SetHeight(500)
    VerifyScrollbarHoverAndSmoothDrag("DynamicSuite_UI modGridThumb", f.modGridScroll, f.modGridThumb, st, acc, function(th) return th.tex._color end)

    -- 5. DynamicMarker settings page scrollbar + standalone Profiles modal scrollbar
    local dmHost = env.CreateFrame("Frame", nil, env.UIParent)
    dmHost:SetSize(640, 420)
    if env.DynamicMarker.InitDB then env.DynamicMarker:InitDB() end
    local dmMod = env.DynamicSuite.modules and (env.DynamicSuite.modules.marker or env.DynamicSuite.modules.DynamicMarker)
    local dmWs = dmMod.RenderEmbedded(dmHost)
    local dmPage = dmWs and dmWs.subTabPages and dmWs.subTabPages[1]
    assertTrue(dmPage and dmPage.scrollFrame and dmPage.scrollThumb, "DynamicMarker page scrollFrame & scrollThumb exist")
    dmPage:SetSize(620, 320)
    dmPage.scrollFrame:SetSize(600, 320)
    dmPage:SetContentHeight(920)
    VerifyScrollbarHoverAndSmoothDrag("DynamicMarker page thumb", dmPage.scrollFrame, dmPage.scrollThumb, st, acc, function(th) return th.bg._color end)

    -- Standalone DynamicMarker Profiles modal scrollbar (true standalone mode)
    local stEnv, stState = BuildMockEnv({ loadedAddons = { DynamicMarker = true } })
    stEnv.DynamicSuite = nil
    stState.loadChunk(MARKER_PATH, "DynamicMarker", {})
    if stEnv.DynamicMarker.InitDB then stEnv.DynamicMarker:InitDB() end
    stEnv.DynamicMarker:ShowStudioModal("PROFILES")
    local dmModal = stEnv.DynamicMarker.modalFrame
    assertTrue(dmModal and dmModal.Body and dmModal.Body._profilesScroll and dmModal.Body._profilesThumb, "DynamicMarker standalone Profiles modal scrollbar exists")
    dmModal.Body._profilesScroll:SetSize(512, 300)
    local saR, saG, saB = stEnv.DynamicMarker:GetAccentColor()
    VerifyScrollbarHoverAndSmoothDrag("DynamicMarker standalone Profiles thumb", dmModal.Body._profilesScroll, dmModal.Body._profilesThumb, stState, { saR, saG, saB }, function(th) return th.bg._color end)

    -- 6. DynamicDialogue Quest/Gossip Reader scrollbar
    env.DynamicDialogueDB.enabled = true
    env.DynamicDialogueDB.replaceGossip = true
    env.Enum = env.Enum or { PlayerInteractionType = { Gossip = 3, QuestGiver = 4 } }
    env.C_PlayerInteractionManager = { IsInteractingNpcOfType = function() return true end }
    env.GossipFrame = st.makeWidget("Frame", "GossipFrame", env.UIParent)
    env.GossipFrame:Show()
    env.UnitExists = function() return true end
    env.UnitName = function(u) return (u == "npc") and "Guard" or "Testplayer" end
    env.C_GossipInfo = {
        GetText = function() return "Welcome, adventurer." end,
        GetOptions = function() return { { name = "Option 1", gossipOptionID = 1 } } end,
        GetAvailableQuests = function() return {} end,
        GetActiveQuests = function() return {} end,
        GetFriendshipReputation = function() return nil end,
    }
    env.DynamicDialogue:ShowGossip()
    local rf = env.DynamicDialogueReaderFrame
    assertTrue(rf and rf.scrollFrame and rf.scrollThumb, "DynamicDialogue Reader scrollbar exists")
    rf.scrollFrame:SetSize(510, 220)
    rf.scrollFrame:GetScrollChild():SetHeight(760)
    rf.scrollTrack:SetSize(4, 220)
    rf.UpdateScrollBar()
    VerifyScrollbarHoverAndSmoothDrag("DynamicDialogue Reader thumb", rf.scrollFrame, rf.scrollThumb, st, acc, function(th) return th.tex._color end)
end

-- ============================================================================
-- T03: DynamicMarker 2-Row "Auto-Hide Focus Icons by Zone" Layout
-- ============================================================================
local function T03_DynamicMarkerZoneRowTwoRowLayout()
    local env, st = BuildMockEnv()
    local addonTable = {}
    st.loadChunk(CORE_PATH, "DynamicSuite", addonTable)
    st.loadChunk(MARKER_PATH, "DynamicSuite", addonTable)

    env.DynamicMarkerDB.targetBarVisibility = "ALWAYS"
    env.DynamicMarkerDB.tuneTargetBarExpanded = true

    local host = env.CreateFrame("Frame", nil, env.UIParent)
    host:SetSize(740, 520)
    if env.DynamicMarker.InitDB then env.DynamicMarker:InitDB() end
    local dmMod = env.DynamicSuite.modules and (env.DynamicSuite.modules.marker or env.DynamicSuite.modules.DynamicMarker)
    if dmMod and dmMod.RenderEmbedded then dmMod.RenderEmbedded(host) else env.DynamicMarker:BuildConfigWorkspace(host) end
    env.DynamicMarker:RefreshAll()

    local r4SubZones = env.DynamicMarker.r4SubZones
    assertTrue(r4SubZones ~= nil, "DynamicMarker exposes r4SubZones")
    assertTrue((r4SubZones:GetHeight() or 0) >= 88, "r4SubZones height upgraded for 2-row layout (got " .. tostring(r4SubZones:GetHeight()) .. ")")
    assertEqual(r4SubZones.boundCtrl, nil, "r4SubZones does NOT call BindControl (Title/Desc span full top row)")

    -- Verify Title and Desc right-anchor spans full row (-14), NOT squeezed to -358
    local titleRightPt, titleRightRel, _, titleRightX = r4SubZones.Title:GetPoint(2)
    assertEqual(titleRightPt, "RIGHT", "r4SubZones.Title right-anchored")
    assertEqual(titleRightRel, r4SubZones, "r4SubZones.Title right-anchored to r4SubZones")
    assertEqual(titleRightX, -14, "r4SubZones.Title spans full width (-14)")

    local descRightPt, descRightRel, _, descRightX = r4SubZones.Desc:GetPoint(2)
    assertEqual(descRightPt, "RIGHT", "r4SubZones.Desc right-anchored")
    assertEqual(descRightRel, r4SubZones, "r4SubZones.Desc right-anchored to r4SubZones")
    assertEqual(descRightX, -14, "r4SubZones.Desc spans full width (-14)")

    -- Verify all 5 zones in natural order on bottom row with non-overlapping bounds & untruncated width at BOTH 800x520 (rowW~530) and 980x680 (rowW~710)
    local expectedLabels = { "Open World", "Dungeons", "Raids", "PvP", "Delves" }
    assertEqual(#r4SubZones.zoneChecks, 5, "All 5 zone checkbox pills exist")

    for _, testW in ipairs({ 530, 710 }) do
        r4SubZones:SetWidth(testW)
        r4SubZones.ReflowZoneChecks()
        local prevRight = -1
        for i, zb in ipairs(r4SubZones.zoneChecks) do
            assertEqual(zb.lbl:GetText(), expectedLabels[i], "Zone " .. i .. " label matches " .. expectedLabels[i])
            local pt, rel, relPt, ox, oy = zb:GetPoint(1)
            assertEqual(pt, "BOTTOMLEFT", "Zone " .. i .. " anchored on bottom row (BOTTOMLEFT)")
            assertEqual(rel, r4SubZones, "Zone " .. i .. " anchored to r4SubZones")
            assertEqual(relPt, "BOTTOMLEFT", "Zone " .. i .. " relative point BOTTOMLEFT")
            assertEqual(oy, 10, "Zone " .. i .. " bottom padding is 10px (below Title/Desc)")
            assertTrue(ox > prevRight, string.format("Zone %d (x=%d) does not overlap previous pill (prevRight=%d) at width %d", i, ox, prevRight, testW))
            local bw = zb:GetWidth() or 0
            local minNeeded = (zb.lbl:GetStringWidth() or 20) + 24
            assertTrue(bw >= minNeeded, string.format("Zone '%s' width (%d) fits full untruncated label + checkbox (>= %.1f) at width %d", expectedLabels[i], bw, minNeeded, testW))
            prevRight = ox + bw
        end
        assertTrue(prevRight <= testW - 12, string.format("Rightmost zone pill (%d) stays inside row width (%d)", prevRight, testW))
    end

    -- Parent r4 and p1Sec2 heights updated cleanly to accommodate 92px r4SubZones
    assertTrue((env.DynamicMarker.r4FocusBarRow:GetHeight() or 0) >= 410, "r4 height expanded cleanly (>=410, got " .. tostring(env.DynamicMarker.r4FocusBarRow:GetHeight()) .. ")")
end

-- ============================================================================
-- T04: DynamicCursor Single Ring Instance & EllesmereUI Cursor Circle Coexistence
-- ============================================================================
local function T04_DynamicCursorSingletonAndEllesmereUICoexistence()
    local env, st = BuildMockEnv({
        loadedAddons = { DynamicSuite = true, DynamicLoad = true, DynamicCursor = true },
    })
    local addonTable = {}
    st.loadChunk(CORE_PATH, "DynamicSuite", addonTable)
    st.loadChunk(UI_PATH, "DynamicSuite", addonTable)
    st.loadChunk(CURSOR_PATH, "DynamicSuite", addonTable)

    -- 1. Enable ring -> exactly ONE DynamicCursorRingFrame instantiated
    env.DynamicCursorDB.ringEnabled = true
    env.DynamicCursorDB.ringExtraContrast = true
    env.DynamicCursor.SyncAllEngines()
    assertEqual(st.getRingCreateCount(), 1, "Exactly 1 DynamicCursorRingFrame created")
    local ring1 = env.DynamicCursor.GetRingFrame()
    assertTrue(ring1 ~= nil and ring1 == env.DynamicCursorRingFrame, "GetRingFrame returns singleton DynamicCursorRingFrame")

    -- Simulate reload / re-execution of DynamicCursor.lua -> singleton frame reused, zero duplicate creation
    env.DynamicCursor._loadedFromSuite = nil
    st.loadChunk(CURSOR_PATH, "DynamicSuite", addonTable)
    env.DynamicCursorDB.ringEnabled = true
    env.DynamicCursor.SyncAllEngines()
    assertEqual(st.getRingCreateCount(), 1, "Reload/re-init reuses singleton DynamicCursorRingFrame (creation count stays 1)")
    assertEqual(env.DynamicCursor.GetRingFrame(), ring1, "Singleton frame identity preserved across re-init")

    -- 2. Disabling ring hides ringRoot and all child textures; combat regen never resurfaces them
    env.DynamicCursorDB.ringEnabled = false
    env.DynamicCursor.SyncAllEngines()
    assertEqual(ring1:IsShown(), false, "ringRoot hidden when ringEnabled=false")
    assertEqual(ring1._ringTex:IsShown(), false, "ringTex hidden when ringEnabled=false")
    assertEqual(ring1._ghostTex:IsShown(), false, "ghostTex hidden when ringEnabled=false")
    assertEqual(ring1.contrastOuter:IsShown(), false, "contrastOuter hidden when ringEnabled=false")
    env.DynamicCursor._evFrame:GetScript("OnEvent")(env.DynamicCursor._evFrame, "PLAYER_REGEN_DISABLED")
    assertEqual(ring1:IsShown(), false, "PLAYER_REGEN_DISABLED does not resurface disabled ring")
    assertEqual(ring1.contrastOuter:IsShown(), false, "PLAYER_REGEN_DISABLED does not resurface disabled contrastOuter")

    -- 3. Active EllesmereUIQoL Cursor Circle (with nil EllesmereUIDB + table-shaped cursorCircle = { enabled = true })
    env.DynamicCursorDB.ringEnabled = true
    st.loadedAddons["EllesmereUIQoL"] = true
    env.EllesmereUIDB = nil
    env.EllesmereUIQoLDB = { profile = { cursorCircle = { enabled = true } } }
    env.DynamicSuite.InvalidateConflictCache()

    local activeQ, tierQ, featQ = addonTable.InspectSmartSubModuleConflict("DynamicCursor", "EllesmereUIQoL")
    assertEqual(activeQ, true, "InspectSmartSubModuleConflict detects EllesmereUIQoL table-shaped cursorCircle even when EllesmereUIDB is nil")
    assertEqual(tierQ, "SOFT", "EllesmereUIQoL cursorCircle reported as SOFT/granular conflict")
    assertTrue(tostring(featQ):find("Cursor Circle", 1, true) ~= nil, "Feature description names Cursor Circle")

    env.DynamicCursor.SyncAllEngines()
    assertEqual(env.DynamicCursor:IsYielding(), true, "DynamicCursor auto-yields when EllesmereUIQoL Cursor Circle is active")
    assertEqual(ring1:IsShown(), false, "DynamicCursor ring stays hidden while auto-yielding to EUI")
    assertEqual(env.DynamicSuite:GetModuleRailYieldInfo("cursor"), true, "Left Suite Rail shows YIELD badge for DynamicCursor")

    -- Open DynamicCursor in Hub -> unified conflict banner displays EUI Cursor Circle overlap + Open EllesmereUI shortcut
    local f = addonTable.CreateMainConfigUI()
    f:Show()
    addonTable.OpenPeerModule("DynamicCursor")
    assertTrue(f.moduleConflictBanner and f.moduleConflictBanner:IsShown(), "Unified conflict banner shown for DynamicCursor EUI overlap")
    assertTrue(f.moduleConflictBanner.title:GetText():find("EllesmereUI", 1, true) ~= nil, "Conflict banner names EllesmereUI")
    assertTrue(f.moduleConflictBanner.title:GetText():find("Cursor Circle", 1, true) ~= nil, "Conflict banner names Cursor Circle")
    assertTrue(f.moduleConflictBanner.sub:GetText():find("/eui", 1, true) ~= nil, "Auto-yield banner subtext mentions /eui for turning off Cursor Circle")
    assertTrue(f.moduleConflictBanner.btnTertiary and f.moduleConflictBanner.btnTertiary:IsShown(), "Open EllesmereUI shortcut button shown alongside Keep/Use buttons")

    -- Click "Use DynamicCursor" -> prioritises DynamicCursor WITHOUT mutating EllesmereUIQoLDB and surfaces honest /eui guidance
    f.moduleConflictBanner.btnPrimary:GetScript("OnClick")(f.moduleConflictBanner.btnPrimary, "LeftButton")
    assertEqual(env.DynamicCursor:IsYielding(), false, "Prioritising DynamicCursor clears auto-yield")
    assertEqual(env.EllesmereUIQoLDB.profile.cursorCircle.enabled, true, "DynamicSuite never mutates EllesmereUIQoLDB (Invariant #3 & #6)")
    assertEqual(f.moduleConflictBanner:IsShown(), true, "Honest guidance banner stays visible while EllesmereUI Cursor Circle is still enabled")
    assertTrue(f.moduleConflictBanner.sub:GetText():find("/eui", 1, true) ~= nil, "Guidance banner explains turning off Cursor Circle in /eui")
    assertEqual(f.moduleConflictBanner.btnPrimary.label:GetText(), "Open EllesmereUI", "Primary button on guidance banner is Open EllesmereUI")

    -- Clicking Open EllesmereUI invokes public EUI opener safely via pcall
    local euiOpened = 0
    env.EllesmereUI = { ToggleOptions = function() euiOpened = euiOpened + 1 end }
    f.moduleConflictBanner.btnPrimary:GetScript("OnClick")(f.moduleConflictBanner.btnPrimary, "LeftButton")
    assertEqual(euiOpened, 1, "Open EllesmereUI shortcut safely invokes EllesmereUI.ToggleOptions")

    -- Tick OnCursorUpdate -> ring shows cleanly now that DynamicCursor is prioritised
    env.DynamicCursor._activeUpdateFrame:GetScript("OnUpdate")(env.DynamicCursor._activeUpdateFrame, 0.016)
    assertEqual(ring1:IsShown(), true, "DynamicCursor ring renders once prioritised")

    -- Yield back to EllesmereUI via Keep EllesmereUI -> ring hides immediately without reload and persists across zone change
    f.moduleConflictBanner.btnSecondary:GetScript("OnClick")(f.moduleConflictBanner.btnSecondary, "LeftButton")
    assertEqual(env.DynamicCursor:IsYielding(), true, "YIELD_TO_EXTERNAL restores DynamicCursor auto-yield")
    assertEqual(ring1:IsShown(), false, "Ring hides immediately on Keep EllesmereUI without reload")
    assertEqual(env.DynamicCursorDB.ringEnabled, true, "DynamicCursorDB.ringEnabled preserved non-destructively (Invariant #3)")
    env.DynamicCursor._evFrame:GetScript("OnEvent")(env.DynamicCursor._evFrame, "ZONE_CHANGED_NEW_AREA")
    assertEqual(env.DynamicCursor:IsYielding(), true, "DynamicCursor stays yielded to EllesmereUI after zone change")
    assertEqual(ring1:IsShown(), false, "Ring stays hidden after zone change while yielded")

    -- Once user disables Cursor Circle in EUI -> banner hides completely
    env.DynamicSuite.ResolveConflict("DynamicCursor", "EllesmereUIQoL", "PRIORITISE_DYNAMIC")
    env.EllesmereUIQoLDB.profile.cursorCircle.enabled = false
    env.DynamicSuite.InvalidateConflictCache()
    f.UpdateModuleConflictBanner("DynamicCursor")
    assertEqual(f.moduleConflictBanner:IsShown(), false, "Guidance banner hides once EllesmereUI Cursor Circle is turned off")

    -- Standalone EllesmereUICursor disabled cleanly via C_AddOns.DisableAddOn on PRIORITISE_DYNAMIC
    st.loadedAddons["EllesmereUICursor"] = true
    env.DynamicSuite.InvalidateConflictCache()
    env.DynamicSuite.ResolveConflict("DynamicCursor", "EllesmereUICursor", "PRIORITISE_DYNAMIC")
    assertEqual(st.loadedAddons["EllesmereUICursor"], false, "PRIORITISE_DYNAMIC disables standalone EllesmereUICursor via C_AddOns.DisableAddOn")

    -- 4. Core EllesmereUI (without EllesmereUIQoL) with EllesmereUIDB.profiles.Default.cursorCircle = true
    st.loadedAddons["EllesmereUIQoL"] = false
    st.loadedAddons["EllesmereUI"] = true
    env.EllesmereUIQoLDB = nil
    env.EllesmereUIDB = { activeProfile = "Default", profiles = { Default = { cursorCircle = true } } }
    env.DynamicSuite.InvalidateConflictCache()
    local activeCore, _, featCore = addonTable.InspectSmartSubModuleConflict("DynamicCursor", "EllesmereUI")
    assertEqual(activeCore, true, "InspectSmartSubModuleConflict detects core EllesmereUI cursorCircle")
    assertTrue(tostring(featCore):find("Cursor Circle", 1, true) ~= nil, "Core EllesmereUI cursorCircle reports Cursor Circle")
end

-- ============================================================================
-- T05: DynamicCursor World-Peek Scoping & Exact Ring Centring Under UI Scale / Offsets
-- ============================================================================
local function T05_DynamicCursorWorldPeekAndCentring()
    local env, st = BuildMockEnv({
        loadedAddons = { DynamicSuite = true, DynamicLoad = true, DynamicCursor = true },
    })
    local addonTable = {}
    st.loadChunk(CORE_PATH, "DynamicSuite", addonTable)
    st.loadChunk(UI_PATH, "DynamicSuite", addonTable)
    st.loadChunk(CURSOR_PATH, "DynamicSuite", addonTable)

    local f = addonTable.CreateMainConfigUI()
    f:Show()
    addonTable.OpenPeerModule("DynamicCursor")

    -- Spy on UI.BeginWorldPeek
    local peekCalls = {}
    local origBegin = env.DynamicSuite.UI.BeginWorldPeek
    env.DynamicSuite.UI.BeginWorldPeek = function(lbl)
        peekCalls[#peekCalls + 1] = lbl
        if origBegin then return origBegin(lbl) end
    end

    local sliders = env.DynamicCursor._workspaceSliders or {}
    assertTrue(#sliders >= 20, "DynamicCursor workspace sliders registered (" .. tostring(#sliders) .. ")")

    local ringRadiusSlider, cursorDotSlider, crosshairSpanSlider = nil, nil, nil
    for _, s in ipairs(sliders) do
        if s._sliderTitle == "Ring Radius" then
            ringRadiusSlider = s
        elseif s._sliderTitle == "Centre Dot Size" and not s._isCrosshairSlider then
            cursorDotSlider = s
        elseif s._sliderTitle == "Crosshair / Bracket Span" and s._isCrosshairSlider then
            crosshairSpanSlider = s
        end
    end
    assertTrue(ringRadiusSlider ~= nil, "Ring Radius slider found")
    assertTrue(cursorDotSlider ~= nil, "Cursor Ring Centre Dot Size slider found")
    assertTrue(crosshairSpanSlider ~= nil, "Character Crosshair / Bracket Span slider found")

    -- Dragging cursor-attached sliders MUST NOT trigger BeginWorldPeek
    assertEqual(ringRadiusSlider.worldPeekLabel, nil, "Ring Radius has no worldPeekLabel")
    assertEqual(cursorDotSlider.worldPeekLabel, nil, "Cursor Centre Dot Size has no worldPeekLabel")
    ringRadiusSlider._hit:GetScript("OnMouseDown")(ringRadiusSlider._hit, "LeftButton")
    ringRadiusSlider._hit:GetScript("OnMouseUp")(ringRadiusSlider._hit, "LeftButton")
    cursorDotSlider._hit:GetScript("OnMouseDown")(cursorDotSlider._hit, "LeftButton")
    cursorDotSlider._hit:GetScript("OnMouseUp")(cursorDotSlider._hit, "LeftButton")
    assertEqual(#peekCalls, 0, "Dragging Ring Radius and Centre Dot Size triggers zero BeginWorldPeek calls")

    -- Dragging a Character Crosshair slider MUST trigger BeginWorldPeek
    assertEqual(crosshairSpanSlider.worldPeekLabel, "Crosshair / Bracket Span", "Character Crosshair slider retains worldPeekLabel")
    crosshairSpanSlider._hit:GetScript("OnMouseDown")(crosshairSpanSlider._hit, "LeftButton")
    crosshairSpanSlider._hit:GetScript("OnMouseUp")(crosshairSpanSlider._hit, "LeftButton")
    assertEqual(#peekCalls, 1, "Dragging Character Crosshair slider invokes BeginWorldPeek once")
    assertEqual(peekCalls[1], "Crosshair / Bracket Span", "BeginWorldPeek received crosshair slider label")

    -- Verify ring centring, scale=1, pixel-snap disabled, non-1.0 effScale, non-zero UIParent offset, and UI_SCALE_CHANGED reset
    env.DynamicCursorDB.ringEnabled = true
    env.DynamicCursorDB.ringOffsetX = 0
    env.DynamicCursorDB.ringOffsetY = 0
    env.DynamicCursor.SyncAllEngines()

    local ring = env.DynamicCursor.GetRingFrame()
    assertTrue(ring ~= nil, "DynamicCursor ring frame created")
    assertEqual(ring:GetScale(), 1, "ringRoot scale enforced to 1")
    assertEqual(ring._ringTex._snapToPixelGrid, false, "ringTex pixel-grid snapping disabled")
    assertEqual(ring._ringTex._texelSnappingBias, 0, "ringTex texel snapping bias set to 0")
    assertEqual(ring._ringDotTex._snapToPixelGrid, false, "ringDotTex pixel-grid snapping disabled")

    -- Simulate ultrawide / non-1.0 UI scale (0.75) and non-zero UIParent offset (left=120, bottom=40)
    env.UIParent._leftOverride = 120
    env.UIParent._bottomOverride = 40
    ring._effScaleOverride = 0.75
    st.setCursor(750, 450) -- raw/0.75 = (1000, 600); minus UIParent (120, 40) = (880, 560)
    env.DynamicCursor._activeUpdateFrame:GetScript("OnUpdate")(env.DynamicCursor._activeUpdateFrame, 0.016)
    local pt, rel, relPt, ox, oy = ring:GetPoint(1)
    assertEqual(pt, "CENTER", "ringRoot anchored at CENTER")
    assertEqual(rel, env.UIParent, "ringRoot anchored to UIParent")
    assertEqual(relPt, "BOTTOMLEFT", "ringRoot anchored relative to BOTTOMLEFT")
    assertNear(ox, 880, 0.01, "ringRoot X centres accurately under 0.75 scale and UIParent left=120")
    assertNear(oy, 560, 0.01, "ringRoot Y centres accurately under 0.75 scale and UIParent bottom=40")

    -- Trigger UI_SCALE_CHANGED with new scale 0.80 at the SAME raw cursor coords -> must recalculate and reposition immediately
    ring._effScaleOverride = 0.80 -- raw/0.80 = (937.5, 562.5); minus (120, 40) = (817.5, 522.5)
    env.DynamicCursor._evFrame:GetScript("OnEvent")(env.DynamicCursor._evFrame, "UI_SCALE_CHANGED")
    env.DynamicCursor._activeUpdateFrame:GetScript("OnUpdate")(env.DynamicCursor._activeUpdateFrame, 0.016)
    local _, _, _, ox2, oy2 = ring:GetPoint(1)
    assertNear(ox2, 817.5, 0.01, "UI_SCALE_CHANGED invalidates cache and re-centres X immediately")
    assertNear(oy2, 522.5, 0.01, "UI_SCALE_CHANGED invalidates cache and re-centres Y immediately")
end

-- ============================================================================
-- T06: Zero Phantom Scrollbars on Non-Overflowing Dropdowns & Scroll Panels
-- ============================================================================
local function T06_NoPhantomScrollbarsOnDropdownsAndPanels()
    local env, st = BuildMockEnv()
    local addonTable = {}
    st.loadChunk(CORE_PATH, "DynamicSuite", addonTable)
    st.loadChunk(UI_PATH, "DynamicSuite", addonTable)
    st.loadChunk(LOAD_PATH, "DynamicSuite", addonTable)
    st.loadChunk(MARKER_PATH, "DynamicSuite", addonTable)

    local f = addonTable.CreateMainConfigUI()
    f:Show()

    -- 1. Hub UI.CreateDropdown: 21-item long dropdown (Suite Font Family) -> 5-item short dropdown (Window Surface Theme)
    local longOpts = {}
    for i = 1, 21 do
        longOpts[i] = { value = "FONT_" .. i, label = "Font Option " .. i }
    end
    local shortOpts = {
        { value = "MIDNIGHT_BLACK", label = "Midnight Black" },
        { value = "OBSIDIAN_DARK",  label = "Obsidian Dark" },
        { value = "SLATE_STEEL",    label = "Slate Steel" },
        { value = "SMOKED_GLASS",   label = "Smoked Glass" },
        { value = "PITCH_OLED",     label = "Pitch OLED" },
    }

    local host = env.CreateFrame("Frame", nil, env.UIParent)
    host:SetSize(400, 200)
    local curFont, curSurf = "FONT_1", "MIDNIGHT_BLACK"
    local longDD = env.DynamicSuite.UI.CreateDropdown(host, 240, longOpts, function() return curFont end, function(v) curFont = v end)
    local shortDD = env.DynamicSuite.UI.CreateDropdown(host, 240, shortOpts, function() return curSurf end, function(v) curSurf = v end)

    -- Open long dropdown -> scrollbar must show and scroll cleanly
    longDD:GetScript("OnClick")(longDD, "LeftButton")
    local pop = env.DynamicSuiteDropdownPopup
    assertTrue(pop ~= nil and pop:IsShown(), "Hub dropdown popup opened for 21-item list")
    assertEqual(pop.sbTrack:IsShown(), true, "21-item dropdown shows sbTrack")
    assertEqual(pop.sbThumb:IsShown(), true, "21-item dropdown shows sbThumb")
    pop.scrollFrame:GetScript("OnMouseWheel")(pop.scrollFrame, -2)
    assertTrue((pop.scrollFrame:GetVerticalScroll() or 0) > 0, "21-item dropdown scrolls on mousewheel")

    -- Simulate frame-1 unresolved ScrollFrame height (0) and open 5-item dropdown right after 21-item dropdown
    pop.scrollFrame:SetHeight(0)
    shortDD:GetScript("OnClick")(shortDD, "LeftButton")
    assertTrue(pop:IsShown(), "Hub dropdown popup opened for 5-item Window Surface Theme")
    assertEqual(pop.sbTrack:IsShown(), false, "5-item dropdown hides sbTrack immediately even when scrollFrame:GetHeight()==0")
    assertEqual(pop.sbThumb:IsShown(), false, "5-item dropdown hides sbThumb immediately even when scrollFrame:GetHeight()==0")
    assertEqual(pop.scrollFrame:GetVerticalScroll() or 0, 0, "5-item dropdown resets vertical scroll to 0")

    -- Simulate stale ScrollFrame height (60px) from a smaller layout -> deterministic hasScroll=false still keeps scrollbar hidden
    pop.scrollFrame:SetHeight(60)
    pop.UpdateDropdownScrollbar()
    assertEqual(pop.sbTrack:IsShown(), false, "5-item dropdown keeps sbTrack hidden despite stale ScrollFrame height")
    assertEqual(pop.sbThumb:IsShown(), false, "5-item dropdown keeps sbThumb hidden despite stale ScrollFrame height")

    -- Re-open 21-item dropdown -> scrollbar shows again and scrolls
    longDD:GetScript("OnClick")(longDD, "LeftButton")
    assertEqual(pop.sbTrack:IsShown(), true, "Re-opening 21-item dropdown shows sbTrack again")
    assertEqual(pop.sbThumb:IsShown(), true, "Re-opening 21-item dropdown shows sbThumb again")

    -- 2. Standalone DynamicMarker DM:CreateDropdown lockstep parity
    local dmHost = env.CreateFrame("Frame", nil, env.UIParent)
    dmHost:SetSize(400, 200)
    local dmLongVal, dmShortVal = "FONT_1", "MIDNIGHT_BLACK"
    local dmLongDD = env.DynamicMarker:CreateDropdown(dmHost, 220, longOpts, function() return dmLongVal end, function(v) dmLongVal = v end)
    local dmShortDD = env.DynamicMarker:CreateDropdown(dmHost, 220, shortOpts, function() return dmShortVal end, function(v) dmShortVal = v end)

    dmLongDD:GetScript("OnClick")(dmLongDD, "LeftButton")
    local dmPop = env.DynamicMarkerDropdownPopover
    assertTrue(dmPop ~= nil and dmPop:IsShown(), "DynamicMarker dropdown opened for 21-item list")
    assertEqual(dmPop.sbTrack:IsShown(), true, "DynamicMarker 21-item dropdown shows sbTrack")
    assertEqual(dmPop.sbThumb:IsShown(), true, "DynamicMarker 21-item dropdown shows sbThumb")

    dmPop.scrollFrame:SetHeight(0)
    dmShortDD:GetScript("OnClick")(dmShortDD, "LeftButton")
    assertTrue(dmPop:IsShown(), "DynamicMarker dropdown opened for 5-item list")
    assertEqual(dmPop.sbTrack:IsShown(), false, "DynamicMarker 5-item dropdown hides sbTrack when scrollFrame:GetHeight()==0")
    assertEqual(dmPop.sbThumb:IsShown(), false, "DynamicMarker 5-item dropdown hides sbThumb when scrollFrame:GetHeight()==0")
    assertEqual(dmPop.scrollFrame:GetVerticalScroll() or 0, 0, "DynamicMarker 5-item dropdown resets vertical scroll to 0")

    -- 3. UI.CreateObsidianScrollArea: zero viewH, 1.5px float drift, and genuine overflow
    local pHost = env.CreateFrame("Frame", nil, env.UIParent)
    pHost:SetSize(560, 300)
    local area = env.DynamicSuite.UI.CreateObsidianScrollArea(pHost, { contentHeight = 400 })
    assertEqual(area.track:IsShown(), false, "CreateObsidianScrollArea starts with track hidden")
    assertEqual(area.thumb:IsShown(), false, "CreateObsidianScrollArea starts with thumb hidden")

    -- Unresolved layout (viewH == 0) must keep track & thumb hidden (never phantom scrollbar)
    area.scrollFrame:SetSize(540, 0)
    area.content:SetSize(540, 400)
    area.UpdateScrollbar()
    assertEqual(area.track:IsShown(), false, "ScrollArea hides track when viewH == 0")
    assertEqual(area.thumb:IsShown(), false, "ScrollArea hides thumb when viewH == 0")

    -- Sub-pixel / float drift (totalH = viewH + 1.5 <= viewH + 2) must NOT show scrollbar
    area.scrollFrame:SetSize(540, 300)
    area.track:SetSize(4, 296)
    area.content:SetSize(540, 301.5)
    area.scrollFrame:SetVerticalScroll(10)
    area.UpdateScrollbar()
    assertEqual(area.track:IsShown(), false, "ScrollArea hides track under 1.5px float drift")
    assertEqual(area.thumb:IsShown(), false, "ScrollArea hides thumb under 1.5px float drift")
    assertEqual(area.scrollFrame:GetVerticalScroll() or 0, 0, "ScrollArea resets vertical scroll to 0 under 1.5px drift")

    -- Genuine overflow (totalH = viewH + 200) must show track & thumb and scroll cleanly
    area.content:SetSize(540, 500)
    area.UpdateScrollbar()
    assertEqual(area.track:IsShown(), true, "ScrollArea shows track on genuine overflow")
    assertEqual(area.thumb:IsShown(), true, "ScrollArea shows thumb on genuine overflow")
    area.scrollFrame:GetScript("OnMouseWheel")(area.scrollFrame, -1)
    assertTrue((area.scrollFrame:GetVerticalScroll() or 0) > 0, "ScrollArea scrolls cleanly on genuine overflow")
end

local tests = {
    { name = "T01_ContextAwareSearchScopeAndEmptyFocus", fn = T01_ContextAwareSearchScopeAndEmptyFocus },
    { name = "T02_UniformScrollbarHoverAndSmoothDrag", fn = T02_UniformScrollbarHoverAndSmoothDrag },
    { name = "T03_DynamicMarkerZoneRowTwoRowLayout", fn = T03_DynamicMarkerZoneRowTwoRowLayout },
    { name = "T04_DynamicCursorSingletonAndEllesmereUICoexistence", fn = T04_DynamicCursorSingletonAndEllesmereUICoexistence },
    { name = "T05_DynamicCursorWorldPeekAndCentring", fn = T05_DynamicCursorWorldPeekAndCentring },
    { name = "T06_NoPhantomScrollbarsOnDropdownsAndPanels", fn = T06_NoPhantomScrollbarsOnDropdownsAndPanels },
}

for _, t in ipairs(tests) do
    local ok, err = pcall(t.fn)
    if ok then
        passed = passed + 1
        print("[PASS] " .. t.name)
    else
        failed = failed + 1
        print("[FAIL] " .. t.name .. ": " .. tostring(err))
    end
end

print(string.format("Summary: %d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
