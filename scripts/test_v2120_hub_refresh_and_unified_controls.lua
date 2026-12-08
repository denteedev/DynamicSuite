-- ============================================================================
-- Headless Lua 5.1 Regression Suite: v2.12.0 Hub Refresh & Unified Controls
-- Verifies:
--   1. Suite Studio & Standalone DynamicMarker lockstep (PITCH_OLED surface,
--      textComfort +1pt readability, worldPeekEnabled, showHelpBadges,
--      RAIL_W=180, DOCK_H=26 slim footer, inline search bar hiding rail box,
--      ? badges, and Contextual Tour trigger)
--   2. DynamicTalent 1-side left dock (220px Loadouts <-> 352px Edit & Binds
--      anchored left of PlayerSpellsFrame without touching Blizzard right side)
--   3. DynamicMarker zone-aware Focus Icons hiding (RAIDS=false, DUNGEONS=true)
--      & Top-Anchored 1:1 Preview Frame above window
--   4. DynamicPrep smart vertical tooltip anchor & collapsed Customise drawer
--   5. DynamicCursor zero idle OnUpdate scripts on sliders & collapsed drawers
--   6. Per-module toast gating, custom chimes, and DynamicGroup ticker cancel
-- Pure ASCII Only.
-- ============================================================================

local CORE_PATH   = "DynamicSuite/DynamicSuite_Core.lua"
local UI_PATH     = "DynamicSuite/DynamicSuite_UI.lua"
local MARKER_PATH = "DynamicSuite/Modules/DynamicMarker.lua"
local TALENT_PATH = "DynamicSuite/Modules/DynamicTalent.lua"
local PREP_PATH   = "DynamicSuite/Modules/DynamicPrep.lua"
local CURSOR_PATH = "DynamicSuite/Modules/DynamicCursor.lua"
local GROUP_PATH  = "DynamicSuite/Modules/DynamicGroup.lua"
local CHAT_PATH   = "DynamicSuite/Modules/DynamicChat.lua"
local LOAD_PATH   = "DynamicSuite/Modules/DynamicLoad.lua"
local DIALOGUE_PATH = "DynamicSuite/Modules/DynamicDialogue.lua"
local MAIL_PATH   = "DynamicSuite/Modules/DynamicMail.lua"
local BAGS_PATH   = "DynamicSuite/Modules/DynamicBags.lua"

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

local function MakeAnimGroup()
    local ag = { _anims = {}, _scripts = {}, _playing = false }
    function ag:CreateAnimation(kind)
        local a = { _kind = kind, _dur = 0, _order = 1 }
        function a:SetDuration(d) self._dur = d end
        function a:SetOrder(o) self._order = o end
        function a:SetFromAlpha(v) self._from = v end
        function a:SetToAlpha(v) self._to = v end
        function a:SetSmoothing() end
        self._anims[#self._anims + 1] = a
        return a
    end
    function ag:SetLooping() end
    function ag:SetScript(ev, fn) self._scripts[ev] = fn end
    function ag:Stop() self._playing = false end
    function ag:Pause() self._playing = false end
    function ag:Play() self._playing = true end
    return ag
end

local function MakeMockWidget(frameType, name, parent, allWidgets, inheritsTemplate)
    local w = {
        _type = frameType or "Frame",
        _name = name,
        _parent = parent,
        _hasFont = (frameType ~= "FontString") or (type(inheritsTemplate) == "string" and inheritsTemplate ~= ""),
        _shown = true,
        _alpha = 1.0,
        _scale = 1.0,
        _width = 860,
        _height = 560,
        _level = 10,
        _strata = "MEDIUM",
        _text = "",
        _fontSize = 11,
        _scripts = {},
        _points = {},
        _children = {},
        _focused = false,
        _enabled = true,
        _mouseOver = false,
        _value = 1,
        _min = 0,
        _max = 10,
    }
    if allWidgets then allWidgets[#allWidgets + 1] = w end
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
    function w:IsProtected() return false end
    function w:SetAlpha(a) self._alpha = a end
    function w:GetAlpha() return self._alpha end
    function w:SetScale(s) self._scale = s end
    function w:GetScale() return self._scale end
    function w:GetEffectiveScale() return self._scale end
    function w:SetSize(ww, hh) self._width = ww; self._height = hh end
    function w:SetWidth(ww) self._width = ww end
    function w:SetHeight(hh) self._height = hh end
    function w:GetWidth() return self._width end
    function w:GetHeight() return self._height end
    function w:GetTop() return self._mockTop or 600 end
    function w:GetBottom() return self._mockBottom or 40 end
    function w:GetLeft() return 100 end
    function w:GetRight() return 100 + self._width end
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
    function w:EnableMouse(v) self._mouse = (v ~= false) end
    function w:EnableMouseWheel() end
    function w:EnableKeyboard() end
    function w:SetPropagateKeyboardInput() end
    function w:RegisterForClicks() end
    function w:RegisterForDrag() end
    function w:SetToplevel() end
    function w:SetIgnoreParentAlpha() end
    function w:SetHitRectInsets() end
    function w:SetBackdrop() end
    function w:SetBackdropColor(...) self._bgColor = { ... } end
    function w:SetBackdropBorderColor(...) self._borderColor = { ... } end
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
    function w:SetFont(p, sz, fl) self._fontPath = p; self._fontSize = sz; self._fontFlags = fl; self._hasFont = true; return true end
    function w:GetFont() return self._fontPath or "Fonts\\FRIZQT__.TTF", self._fontSize or 11, self._fontFlags or "" end
    function w:SetTextColor() end
    function w:SetJustifyH(j) self._justifyH = j end
    function w:SetJustifyV() end
    function w:SetWordWrap() end
    function w:SetMaxLines() end
    function w:SetNonSpaceWrap() end
    function w:SetSpacing() end
    function w:GetStringWidth() return #self._text * 6 end
    function w:GetUnboundedStringWidth() return #self._text * 6 end
    function w:GetStringHeight() return 14 end
    function w:SetFocus() self._focused = true; if self._scripts.OnEditFocusGained then self._scripts.OnEditFocusGained(self) end end
    function w:ClearFocus() self._focused = false; if self._scripts.OnEditFocusLost then self._scripts.OnEditFocusLost(self) end end
    function w:HasFocus() return self._focused == true end
    function w:HighlightText() end
    function w:SetCursorPosition() end
    function w:SetTexture(t) self._texture = t end
    function w:GetTexture() return self._texture end
    function w:SetColorTexture(r, g, b, a) self._color = { r, g, b, a } end
    function w:SetVertexColor() end
    function w:SetDesaturated() end
    function w:SetRotation() end
    function w:SetDrawLayer() end
    function w:SetTexCoord() end
    function w:SetSnapToPixelGrid() end
    function w:SetTexelSnappingBias() end
    function w:SetAtlas() end
    function w:SetBlendMode() end
    function w:SetScrollChild(c) self._scrollChild = c end
    function w:GetVerticalScroll() return self._vScroll or 0 end
    function w:SetVerticalScroll(v) self._vScroll = v end
    function w:GetVerticalScrollRange() return 0 end
    function w:SetMinMaxValues(mn, mx) self._min = mn; self._max = mx end
    function w:GetMinMaxValues() return self._min, self._max end
    function w:SetValue(v)
        self._value = v
        if self._scripts.OnValueChanged then self._scripts.OnValueChanged(self, v) end
    end
    function w:GetValue() return self._value or 1 end
    function w:SetValueStep() end
    function w:SetStepsPerPage() end
    function w:SetObeyStepOnDrag() end
    function w:SetOrientation() end
    function w:SetThumbTexture() end
    function w:SetNormalTexture() end
    function w:SetPushedTexture() end
    function w:SetHighlightTexture() end
    function w:SetDisabledTexture() end
    function w:SetID(id) self._id = id end
    function w:GetID() return self._id or 0 end
    function w:SetAttribute() end
    function w:GetAttribute() return nil end
    function w:SetFormattedText(fmt, ...)
        if self._type == "FontString" and not self._hasFont then
            error("FontString:SetText(): Font not set", 2)
        end
        self._text = string.format(fmt, ...)
    end
    function w:CreateTexture() return MakeMockWidget("Texture", nil, self, allWidgets) end
    function w:CreateFontString(fsName, _, inheritsTemplate) return MakeMockWidget("FontString", fsName, self, allWidgets, inheritsTemplate) end
    function w:CreateAnimationGroup() return MakeAnimGroup() end
    function w:GetChildren() return unpack(self._children) end
    function w:GetRegions() return end
    if parent and parent._children then
        parent._children[#parent._children + 1] = w
    end
    return w
end

local function BuildEnv(opts)
    opts = opts or {}
    local loadedAddons = opts.loadedAddons or {}
    local allWidgets = {}
    local soundCalls = {}
    local soundFileCalls = {}
    local instanceInfo = opts.instanceInfo or { "World", "none", 0, "Open World", 0, 0, false, 0 }
    local mouseDown = false

    local env
    local registeredEvents = {}
    env = {
        pairs = pairs, ipairs = ipairs, next = next, type = type,
        tostring = tostring, tonumber = tonumber, pcall = pcall, xpcall = xpcall,
        error = error, assert = assert, select = select, unpack = unpack,
        setmetatable = setmetatable, getmetatable = getmetatable, rawget = rawget, rawset = rawset,
        math = math, string = string, table = table, bit = bit,
        print = function() end,
        time = function() return 1765000000 end,
        date = function(fmt) if fmt == "%d/%m/%Y %H:%M" then return "06/12/2026 14:30" end return "06/12/2026" end,
        wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        tinsert = table.insert,
        tremove = table.remove,
        strsplit = function(sep, str)
            local out = {}
            for part in tostring(str or ""):gmatch("([^" .. sep .. "]+)") do out[#out + 1] = part end
            return unpack(out)
        end,
        strtrim = function(s) return tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "") end,
        CopyTable = function(src)
            local function cp(v)
                if type(v) ~= "table" then return v end
                local r = {}
                for k, vv in pairs(v) do r[k] = cp(vv) end
                return r
            end
            return cp(src)
        end,
        CreateFrame = function(ft, nm, par)
            local fr = MakeMockWidget(ft, nm, par, allWidgets)
            function fr:RegisterEvent(ev)
                registeredEvents[ev] = registeredEvents[ev] or {}
                registeredEvents[ev][self] = true
            end
            function fr:UnregisterEvent(ev)
                if registeredEvents[ev] then registeredEvents[ev][self] = nil end
            end
            function fr:UnregisterAllEvents()
                for _, tbl in pairs(registeredEvents) do tbl[self] = nil end
            end
            if nm then env[nm] = fr end
            return fr
        end,
        UIParent = MakeMockWidget("Frame", "UIParent", nil, allWidgets),
        GameTooltip = MakeMockWidget("GameTooltip", "GameTooltip", nil, allWidgets),
        UISpecialFrames = {},
        SlashCmdList = {},
        RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92, colorStr = "ff3fc7eb" } },
        SOUNDKIT = {
            IG_MAINMENU_OPTION_CHECKBOX_ON = 856,
            IG_MAINMENU_OPEN = 850,
            IG_MAINMENU_CLOSE = 851,
            RAID_WARNING = 8959,
            READY_CHECK = 8960,
            IG_PLAYER_INVITE = 880,
        },
        GetTime = function() return 100 end,
        GetPhysicalScreenSize = function() return 1920, 1080 end,
        GetScreenWidth = function() return 1920 end,
        GetScreenHeight = function() return 1080 end,
        STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF",
        GetCursorPosition = function() return 400, 400 end,
        IsShiftKeyDown = function() return false end,
        IsControlKeyDown = function() return false end,
        IsAltKeyDown = function() return false end,
        IsMouseButtonDown = function() return mouseDown end,
        InCombatLockdown = function() return false end,
        GetInventoryItemDurability = function() return 100, 100 end,
        GetInventorySlotInfo = function() return 1 end,
        GetAverageItemLevel = function() return 639, 639, 639 end,
        UnitName = function() return "Dentee" end,
        GetRealmName = function() return "Frostmourne" end,
        UnitClass = function() return "Mage", "MAGE", 8 end,
        UnitFactionGroup = function() return "Alliance" end,
        UnitLevel = function() return 80 end,
        GetLocale = function() return "enUS" end,
        GetBuildInfo = function() return "12.1.7", "60000", "Dec 06 2026", 120107 end,
        GetInstanceInfo = function() return unpack(instanceInfo) end,
        GetSpecialization = function() return 1 end,
        GetSpecializationInfo = function() return 64, "Frost", "Frost Mage", 135846 end,
        GetNumSpecializations = function() return 3 end,
        PlaySound = function(id, ch) soundCalls[#soundCalls + 1] = { id = id, ch = ch } end,
        PlaySoundFile = function(p, ch) soundFileCalls[#soundFileCalls + 1] = { path = p, ch = ch } end,
        hooksecurefunc = function() end,
        issecretvalue = function() return false end,
        canaccessvalue = function() return true end,
        C_Timer = {
            After = function(_, fn) if fn then fn() end end,
            NewTimer = function(_, fn) return { Cancel = function() end, _fn = fn } end,
            NewTicker = function(_, fn)
                local t = { cancelled = false }
                function t:Cancel() self.cancelled = true end
                return t
            end,
        },
        C_AddOns = {
            GetAddOnMetadata = function(_, field)
                if field == "Version" then return "2.12.0" end
                return nil
            end,
            IsAddOnLoaded = function(name)
                if name == "DynamicSuite" and not opts.standaloneMarker then return true end
                if opts.standaloneMarker and name == "DynamicMarker" then return true end
                return loadedAddons[name] == true
            end,
            GetAddOnInfo = function(name)
                if opts.standaloneMarker and name == "DynamicSuite" then return nil end
                if tostring(name):match("^Dynamic") then return name, name, "", true end
                return nil
            end,
            GetAddOnEnableState = function(_, name)
                if opts.standaloneMarker and (name == "DynamicSuite" or _ == "DynamicSuite") then return 0 end
                return 2
            end,
            GetNumAddOns = function() return 0 end,
            EnableAddOn = function() end,
            LoadAddOn = function() return true end,
        },
        C_CVar = {
            GetCVar = function() return "1" end,
            SetCVar = function() end,
        },
        C_PetBattles = { IsInBattle = function() return false end },
        C_ClassTalents = {
            GetActiveConfigID = function() return 101 end,
            GetConfigIDsBySpecID = function() return { 101 } end,
            GetLastSelectedSavedConfigID = function() return 101 end,
        },
        C_Traits = {
            GetConfigInfo = function() return { ID = 101, name = "Frost Raid", treeIDs = { 700 } } end,
            GetTreeInfo = function() return { ID = 700, rootNodeID = 1 } end,
            GetTreeNodes = function() return {} end,
            GenerateImportString = function() return "C0QA_MOCK_IMPORT_STRING" end,
        },
        C_SpecializationInfo = {
            GetSpecialization = function() return 1 end,
            GetSpecializationInfo = function() return 64, "Frost", "Frost Mage", 135846 end,
        },
        DynamicSuiteDB = { global = {} },
    }
    env._G = env
    env.UIParent:SetSize(1920, 1080)
    env.GameTooltip.SetOwner = function(self, owner, anchor)
        self._owner = owner
        self._anchor = anchor
    end
    env.GameTooltip.AddLine = function() end
    env.GameTooltip.ClearLines = function() end
    env.GameTooltip.SetText = function() end

    local function loadLua(path, addonName, addonTable)
        local chunk, err = loadfile(path)
        assertTrue(chunk ~= nil, "Failed to load " .. path .. ": " .. tostring(err))
        setfenv(chunk, env)
        return chunk(addonName or "DynamicSuite", addonTable or {})
    end

    local function fireEvent(ev, ...)
        local list = {}
        for fr in pairs(registeredEvents[ev] or {}) do
            list[#list + 1] = fr
        end
        for _, fr in ipairs(list) do
            local fn = fr:GetScript("OnEvent")
            if type(fn) == "function" then
                fn(fr, ev, ...)
            end
        end
    end

    local function initAddon(addonName)
        fireEvent("ADDON_LOADED", addonName or "DynamicSuite")
        fireEvent("PLAYER_LOGIN")
        fireEvent("PLAYER_ENTERING_WORLD", true, false)
    end

    return env, {
        allWidgets = allWidgets,
        soundCalls = soundCalls,
        soundFileCalls = soundFileCalls,
        setInstanceInfo = function(t) instanceInfo = t end,
        setMouseDown = function(v) mouseDown = (v == true) end,
        loadLua = loadLua,
        fireEvent = fireEvent,
        initAddon = initAddon,
    }
end

local tests = {}

function tests.T01_SuiteStudioAndStandaloneMarkerLockstep()
    -- 1. Integrated Suite Hub & Studio
    local env, st = BuildEnv()
    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)
    st.loadLua(UI_PATH, "DynamicSuite", addonTable)

    local ui = addonTable.UI or env.DynamicSuite.UI
    assertTrue(ui ~= nil, "DynamicSuite UI loaded")
    assertTrue(ui.SURFACE_THEMES and ui.SURFACE_THEMES.PITCH_OLED ~= nil, "PITCH_OLED surface preset exists")
    assertEqual(ui.SURFACE_THEMES.PITCH_OLED.name, "Pitch OLED", "PITCH_OLED label matches")

    -- Readability +1pt
    local fs = MakeMockWidget("FontString", nil, nil)
    env.DynamicSuiteDB.global.textComfort = false
    ui.SetFont(fs, 11, "")
    assertEqual(fs._fontSize, 11, "Base font size is 11 when textComfort=false")
    env.DynamicSuiteDB.global.textComfort = true
    ui.SetFont(fs, 11, "")
    assertEqual(fs._fontSize, 12, "Comfort font size becomes 12 (+1pt) when textComfort=true")

    -- Hub Shell: inline search scope, hidden rail search wrapper, collapsible rail, tour + ? badge
    local f = addonTable.CreateMainConfigUI and addonTable.CreateMainConfigUI() or env.DynamicSuiteMainFrame
    assertTrue(f ~= nil, "Main Hub created")
    f:Show()
    assertTrue(f.railSearchWrap and not f.railSearchWrap:IsShown(), "Top left-rail search wrapper is hidden")
    assertTrue(f.workspaceFilterBar ~= nil and f.workspaceSearchBox ~= nil, "Inline workspace search bar exists")
    assertTrue(f.workspaceScopeBtn ~= nil, "Inline Module Only / Entire Suite toggle exists")
    assertTrue(f.railCollapseBtn ~= nil, "Slim rail collapse toggle exists")
    assertTrue(ui.StartContextualGuideTour ~= nil, "Contextual Suite Tour function exported")

    -- Verify strict FontString mock catches uninitialised SetText() like Retail WoW
    local rawUninitFS = f:CreateFontString(nil, "OVERLAY")
    local okUninit, errUninit = pcall(rawUninitFS.SetText, rawUninitFS, "should fail")
    assertEqual(okUninit, false, "Strict FontString mock rejects SetText() before font is set")
    assertTrue(tostring(errUninit):find("FontString:SetText(): Font not set", 1, true) ~= nil, "Strict FontString mock throws exact WoW error")

    -- Slim single-line rail rows (all 13 fit cleanly, no "Dynamic" prefix, no 2nd-line clutter, no Reset Sort or reorder arrows)
    assertEqual(f.resetSortBtn, nil, "Reset Sort button is permanently removed from Left Suite Rail")
    assertTrue(f.modSectionHdr ~= nil and f.modSectionHdr:GetText() == "MODULES", "MODULES header is cleanly shown")
    assertTrue(type(f.railCards) == "table" and #f.railCards >= 13, "All 13 rail module rows created")
    for _, rc in ipairs(f.railCards) do
        assertTrue((rc:GetHeight() or 99) <= 26, "Rail module row is compact single-line (<=26px)")
        local lbl = rc.mTitle and rc.mTitle:GetText() or ""
        assertTrue(lbl ~= "" and not lbl:match("^Dynamic"), "Rail row strips redundant Dynamic prefix: " .. tostring(lbl))
        assertTrue(rc.mSlash and rc.mSlash._hasFont == true, "Rail row hidden mSlash has valid font set")
        assertTrue(rc.mSub and rc.mSub._hasFont == true, "Rail row hidden mSub has valid font set")
        assertTrue(not (rc.mSub and rc.mSub:IsShown()), "Rail row 2nd-line subtitle is hidden")
        assertTrue(not (rc.mSlash and rc.mSlash:IsShown()), "Rail row 2nd-line slash text is hidden")
        assertEqual(rc.upBtn, nil, "Rail row has no upBtn reorder arrow")
        assertEqual(rc.downBtn, nil, "Rail row has no downBtn reorder arrow")
    end
    env.DynamicSuiteDB.global.moduleOrder = { "zoom", "fps", "load" }
    f.RefreshLeftRailLayout()
    assertEqual(f.railCards[1].modInfo.key, "prep", "Legacy saved moduleOrder is ignored; rail stays in 4/3/3/3 grouped order")
    assertEqual(f.railCategoryHeaders.COMBAT_RAID:IsShown(), true, "COMBAT & RAID header remains shown with legacy moduleOrder")
    assertTrue(f.railModuleChild and (f.railModuleChild:GetHeight() or 999) <= 452,
        "All 13 rail rows + 4 category headers fit within default 680px viewport (<=452px)")

    -- Minimal footer bar & zero-ellipsis bottom utility buttons
    local dockHintText = f.dockHint and f.dockHint:GetText() or ""
    assertTrue(dockHintText:find("Active Module:", 1, true) ~= nil, "Footer shows active module readout")
    assertTrue(dockHintText:find("Opacity, Scale & Resets", 1, true) == nil, "Footer omits verbose Suite Studio hint")
    local foundStudioLabels = {}
    for _, ch in ipairs(st.allWidgets) do
        if ch.viewKey and ch.label then
            foundStudioLabels[ch.viewKey] = ch.label:GetText()
        end
    end
    assertEqual(foundStudioLabels.EDIT_MODE, "HUD Edit", "HUD Edit button uses crisp short label")
    assertEqual(foundStudioLabels.THEME_STUDIO, "Suite Studio", "Suite Studio button label intact")
    assertEqual(foundStudioLabels.GUIDED_SETUP, "Guided Setup", "Guided Setup button label intact")

    -- Suite Studio overlap fixes
    assertTrue(f._studioResetRow and f._studioResetRow:GetHeight() >= 56, "Suite Studio Reset Defaults row has room for 2-line description")
    assertTrue(f._studioToastSecHdr and f._studioToastSecHdr:GetHeight() >= 48, "SHARED ALERT TOAST HUD header height accommodates wrapped subtitle")
    assertEqual(f._studioToastSecHdr.title and f._studioToastSecHdr.title._justifyH, "LEFT", "SHARED ALERT TOAST HUD title is strictly LEFT-justified")
    assertTrue(f._studioToastChimeRow and f._studioToastChimeRow:GetHeight() >= 54, "Toast Alert Chime row sized cleanly")
    assertTrue(f._studioToastModToggleRow and f._studioToastModToggleRow:GetHeight() >= 80, "Per-Module Alert Toggles uses dedicated 2-tier 80px row")
    assertTrue(type(f._studioToastModToggleBtns) == "table" and #f._studioToastModToggleBtns == 5, "All 5 per-module toast toggle pills exist")
    local firstPillPt = f._studioToastModToggleBtns[1]:GetPoint(1)
    assertEqual(firstPillPt, "BOTTOMLEFT", "Per-Module Alert Toggle pills sit on dedicated bottom tier")

    -- Standalone DynamicMarker lockstep
    local sEnv, sSt = BuildEnv({ standaloneMarker = true })
    sSt.loadLua(MARKER_PATH, "DynamicMarker", {})
    sSt.initAddon("DynamicMarker")
    local dm = sEnv.DynamicMarker
    assertTrue(dm ~= nil, "Standalone DynamicMarker loaded")
    local sf = dm:EnsureStandaloneShell()
    assertTrue(sf ~= nil, "Standalone DynamicMarker shell created")
    assertTrue(sf.StatusText ~= nil, "Standalone shell StatusText created")
    local sRail = sf.Rail or sf.rail
    assertTrue(sRail and sRail.utilBtns and #sRail.utilBtns == 2, "Standalone rail utility buttons created")
    assertEqual(sRail.utilBtns[1]:GetWidth(), 84, "Standalone Changelog rail button widened to 84px")
    assertEqual(sRail.utilBtns[2]:GetWidth(), 80, "Standalone Support rail button widened to 80px")
    dm.suiteGlobal = dm.suiteGlobal or {}
    dm.suiteGlobal.surfaceTheme = "PITCH_OLED"
    dm.suiteGlobal.textComfort = true
    local mFs = MakeMockWidget("FontString", nil, nil)
    dm:StyleFont(mFs, 11, "")
    assertEqual(mFs._fontSize, 12, "Standalone DynamicMarker StyleFont adds +1pt when textComfort=true")
end

function tests.T02_DynamicTalentSingleSideDockAndInlineEdit()
    local env, st = BuildEnv()
    env.PlayerSpellsFrame = MakeMockWidget("Frame", "PlayerSpellsFrame", env.UIParent, st.allWidgets)
    env.PlayerSpellsFrame:SetSize(1000, 680)
    env.PlayerSpellsFrame:Show()
    env.PlayerSpellsFrame.TalentsFrame = MakeMockWidget("Frame", nil, env.PlayerSpellsFrame, st.allWidgets)
    env.PlayerSpellsFrame.TalentsFrame:SetSize(1000, 680)
    env.PlayerSpellsFrame.TalentsFrame:Show()

    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)
    st.loadLua(UI_PATH, "DynamicSuite", addonTable)
    st.loadLua(TALENT_PATH, "DynamicSuite", addonTable)
    st.initAddon("DynamicSuite")

    local dt = env.DynamicTalent
    assertTrue(dt ~= nil, "DynamicTalent loaded")
    assertTrue(type(dt.BuildDockEditPane) == "function", "DynamicTalent:BuildDockEditPane defined")

    -- Open/refresh Loadout Dock
    if dt.RefreshTalentDock then dt:RefreshTalentDock() end
    local dock = dt.talentDock or env.DynamicTalentLoadoutsDock
    assertTrue(dock ~= nil, "Talent side dock created")
    local p1, relTo, relPoint = dock:GetPoint(1)
    assertEqual(relTo, env.PlayerSpellsFrame, "Dock anchored to PlayerSpellsFrame")
    assertEqual(p1, "TOPRIGHT", "Dock right edge anchored (single left side only)")
    assertEqual(relPoint, "TOPLEFT", "Dock sits strictly left of PlayerSpellsFrame")
    assertEqual(dock:GetWidth(), 220, "Dock starts at 220px Loadouts width")
    assertTrue(dock.btnQuickAdd ~= nil and dock.btnQuickAdd:IsShown(), "Compact header + button shown in LIST mode")
    assertTrue(not (dock.btnNewImport and dock.btnNewImport:IsShown()), "Redundant 2nd-row + New / Import button hidden in LIST mode")
    assertTrue(not (dock.btnBoss and dock.btnBoss:IsShown()), "Redundant 2nd-row Auto-Binds button hidden in LIST mode")
    local _, _, _, _, specY = dock.specBar:GetPoint(1)
    assertEqual(specY, -54, "Spec bar pulled up to y=-54")
    local _, _, _, _, scrollY = dock.scroll:GetPoint(1)
    assertEqual(scrollY, -85, "Loadout scroll list pulled up to y=-85")
    assertEqual(dock.content:GetWidth(), 204, "Loadout row width expanded to 204px")

    -- Switch dock to inline Edit & Binds mode
    dock.dockMode = "EDIT"
    dt:RefreshTalentDock()
    assertEqual(dock:GetWidth(), 352, "Dock widens to 352px in inline Edit & Binds mode")
    assertTrue(not (dock.btnQuickAdd and dock.btnQuickAdd:IsShown()), "Compact header + button hidden in EDIT mode")
    assertTrue(dock.editPane ~= nil and dock.editPane:IsShown(), "Inline BuildDockEditPane shown inside dock")
    assertTrue(env.PlayerSpellsFrame:IsShown(), "Blizzard PlayerSpellsFrame remains untouched and visible")

    -- Verify Top Info Bar Right-Click, legacy OpenTalentManagerModal, Popover footer, and /dt binds
    -- all route cleanly to the unified Edit & Binds dock and NEVER spawn the retired 880x580 modal
    local toggleSpellsCalls = 0
    env.PlayerSpellsUtil = {
        TogglePlayerSpellsFrame = function() toggleSpellsCalls = toggleSpellsCalls + 1 end,
    }
    env.ToggleTalentFrame = function() toggleSpellsCalls = toggleSpellsCalls + 1 end

    -- Case A: PlayerSpellsFrame already open -> Right-Clicking Top Info Bar switches docked panel to EDIT
    dock.dockMode = "LIST"
    dt:RefreshTalentDock()
    assertEqual(dock:GetWidth(), 220, "Dock reset to 220px LIST mode")
    dt:HandlePrepBarClick(env.UIParent, "RightButton")
    assertEqual(dock.dockMode, "EDIT", "Prep Bar Right-Click switches docked Talent panel straight to EDIT mode")
    assertEqual(dock:GetWidth(), 352, "Docked panel widens to 352px on Prep Bar Right-Click")
    assertEqual(dock.isFloatingMode, false, "Stays docked when PlayerSpellsFrame is open")
    assertEqual(dt._talentMgrModal, nil, "Retired legacy talentMgrModal is NEVER created")
    assertEqual(env.DynamicTalentManagerModal, nil, "Legacy DynamicTalentManagerModal global is NEVER created")
    assertEqual(toggleSpellsCalls, 0, "Zero calls to TogglePlayerSpellsFrame/ToggleTalentFrame (zero UIPanel taint)")

    -- Case B: PlayerSpellsFrame closed -> Right-Clicking Top Info Bar opens unified dock floating cleanly on UIParent
    env.PlayerSpellsFrame:Hide()
    env.PlayerSpellsFrame.TalentsFrame:Hide()
    dock:Hide()
    dt:HandlePrepBarClick(env.UIParent, "RightButton")
    assertEqual(dock:IsShown(), true, "Unified dock opens cleanly when PlayerSpellsFrame is closed")
    assertEqual(dock.isFloatingMode, true, "Opens in floating mode on UIParent without tainting PlayerSpellsFrame")
    assertEqual(dock:GetParent(), env.UIParent, "Floating dock parents to UIParent")
    assertEqual(dock.dockMode, "EDIT", "Floating dock opens directly in Edit & Binds mode")
    assertEqual(dock:GetWidth(), 352, "Floating Edit & Binds dock uses 352px width")
    assertTrue(dock.btnCloseFloat and dock.btnCloseFloat:IsShown(), "Floating dock displays crisp X close button")
    assertEqual(toggleSpellsCalls, 0, "Never calls TogglePlayerSpellsFrame/ToggleTalentFrame when closed (zero taint)")
    assertEqual(dt._talentMgrModal, nil, "Legacy talentMgrModal still NEVER created")

    -- Case C: Legacy OpenTalentManagerModal redirect, Popover footer button, and /dt binds all route to dock
    dock:Hide()
    dt:OpenTalentManagerModal(2)
    assertEqual(dock:IsShown(), true, "Legacy OpenTalentManagerModal redirects to unified Edit & Binds dock")
    assertEqual(dt._talentMgrModal, nil, "OpenTalentManagerModal never constructs legacy modal")

    dock:Hide()
    dt:ToggleTalentPopover(env.UIParent)
    local pop = env.DynamicTalentPopover
    assertTrue(pop and pop.footerBtn, "Talent Popover footer button exists")
    pop.footerBtn:GetScript("OnClick")(pop.footerBtn)
    assertEqual(dock:IsShown(), true, "Popover footer button opens unified Edit & Binds dock")
    assertEqual(dt._talentMgrModal, nil, "Popover footer never constructs legacy modal")

    -- Case D: Re-opening Blizzard's PlayerSpellsFrame seamlessly re-docks the floating dock left of PlayerSpellsFrame
    env.PlayerSpellsFrame:Show()
    env.PlayerSpellsFrame.TalentsFrame:Show()
    dt:RefreshTalentDock()
    assertEqual(dock.isFloatingMode, false, "Re-opening PlayerSpellsFrame switches dock out of floating mode")
    assertEqual(dock:GetParent(), env.PlayerSpellsFrame, "Dock automatically re-parents to PlayerSpellsFrame")
    assertTrue(not (dock.btnCloseFloat and dock.btnCloseFloat:IsShown()), "Floating X close button hides when re-docked")
    local rp1, rRel, rRelPt = dock:GetPoint(1)
    assertEqual(rRel, env.PlayerSpellsFrame, "Re-docked strictly to PlayerSpellsFrame")
    assertEqual(rp1, "TOPRIGHT", "Re-docked right edge anchored")
    assertEqual(rRelPt, "TOPLEFT", "Re-docked strictly left of PlayerSpellsFrame")

    -- Case E: Edit & Binds Build Selector Dropdown (replaces click-to-cycle) + Prep Bar Tooltip clarity
    local specID = dt:GetActiveSpecID() or 63
    dt.db.talentGroupOrder = { "M+", "Raid", "Delves", "PvP", "Custom" }
    dt.db.prioritiseCurrentZone = false
    dt.db.talentStringLibrary = dt.db.talentStringLibrary or {}
    local eRaid   = { id = "b_raid",   name = "Single Target Raid", group = "Raid",   heroAcronym = "SF", importString = "C8PAAA_RAID" }
    local eMPlus  = { id = "b_mplus",  name = "AoE Keys",           group = "M+",     heroAcronym = "FF", importString = "C8PAAA_MPLUS" }
    local eDelves = { id = "b_delves", name = "Solo Delve",         group = "Delves", heroAcronym = "SF", importString = "C8PAAA_DELVE" }
    local eCustom = { id = "b_custom", name = "World Questing",     group = "Custom", heroAcronym = "FF", importString = "C8PAAA_CUSTOM" }
    dt.db.talentStringLibrary[specID] = { eCustom, eRaid, eDelves, eMPlus }
    dt.db.talentDungeonMap = dt.db.talentDungeonMap or {}
    dt.db.talentDungeonMap[specID] = {
        ["all m+ dungeons|ANY"] = { isAllMPlus = true, dungeonName = "All M+ Dungeons", keyTier = "ANY", loadoutID = "b_mplus", loadoutName = "AoE Keys" },
    }
    dt.db.talentBossMap = dt.db.talentBossMap or {}
    dt.db.talentBossMap[specID] = {
        ["boss1|NHM"] = { bossName = "Boss 1", loadoutID = "b_raid", loadoutName = "Single Target Raid" },
    }
    dt.db.talentZoneMap = dt.db.talentZoneMap or {}
    dt.db.talentZoneMap[specID] = {
        ["outdoor"] = { zoneKey = "outdoor", loadoutID = "b_raid", loadoutName = "Single Target Raid" },
    }

    dock.dockMode = "EDIT"
    dock.dockEditEntry = eMPlus
    dt:RefreshTalentDock()
    local targetBtn = dock.editPane and dock.editPane.targetBtn
    assertTrue(targetBtn ~= nil and targetBtn.chev ~= nil, "Edit & Binds selector bar and downward chevron exist")

    -- Click selector -> opens Obsidian Core dropdown popover (not click-to-cycle)
    targetBtn:GetScript("OnClick")(targetBtn)
    local drop = env.DynamicTalentDockBuildDrop
    assertTrue(drop ~= nil and drop:IsShown(), "Clicking Edit & Binds build selector opens dropdown popover")
    assertEqual(targetBtn._dropOpen, true, "Selector marks _dropOpen=true while popover is open")
    assertEqual(dock.dockEditEntry, eMPlus, "Clicking selector must NOT cycle dockEditEntry")

    -- Verify all spec loadouts appear in exact GetSortedTalentProfiles order (M+, Raid, Delves, Custom)
    local expectedOrder = dt:GetSortedTalentProfiles(specID, true)
    assertEqual(#expectedOrder, 4, "4 saved loadouts sorted for spec")
    assertEqual(expectedOrder[1], eMPlus, "M+ sorts first per custom talentGroupOrder")
    assertEqual(expectedOrder[2], eRaid, "Raid sorts second per custom talentGroupOrder")
    assertEqual(expectedOrder[3], eDelves, "Delves sorts third per custom talentGroupOrder")
    assertEqual(expectedOrder[4], eCustom, "Custom sorts fourth per custom talentGroupOrder")

    -- Row 1 is "+ New Loadout / Import", rows 2..5 match expectedOrder 1:1 with bind tags
    assertTrue(drop.rows[1]._dtIsNew == true, "First dropdown row offers + New Loadout / Import")
    for idx, expEntry in ipairs(expectedOrder) do
        local rw = drop.rows[idx + 1]
        assertTrue(rw ~= nil and rw:IsShown(), "Dropdown row " .. tostring(idx + 1) .. " shown")
        assertEqual(rw._dtEntry, expEntry, "Dropdown row " .. tostring(idx + 1) .. " matches Loadouts tab order 1:1")
    end
    assertEqual(drop.rows[2]._dtBindTag, "(All M+)", "M+ row shows (All M+) bind summary tag")
    assertEqual(drop.rows[3]._dtBindTag, "(Various)", "Multi-scope Raid row shows (Various) bind summary tag")

    -- Click the 3rd saved build (Delves, row 4) directly -> selects immediately and closes popover
    local delveRow = drop.rows[4]
    delveRow:GetScript("OnClick")(delveRow)
    assertEqual(dock.dockEditEntry, eDelves, "Clicking dropdown row directly selects Delves build without cycling")
    assertTrue(not drop:IsShown(), "Dropdown closes immediately after selecting a build")
    assertTrue(tostring(targetBtn.txt:GetText() or ""):find("Solo Delve", 1, true) ~= nil, "Selector label updates to selected build")

    -- Verify compact search box appears when a spec has > 10 saved builds
    for i = 1, 8 do
        table.insert(dt.db.talentStringLibrary[specID], {
            id = "b_extra_" .. i, name = "Extra Build " .. i, group = "Custom", importString = "C8PAAA_EX_" .. i,
        })
    end
    targetBtn:GetScript("OnClick")(targetBtn)
    assertTrue(drop.searchWrap and drop.searchWrap:IsShown(), "Search filter box shows automatically when spec has > 10 builds")
    drop.searchBox:SetText("Solo Delve")
    drop.searchBox:GetScript("OnTextChanged")(drop.searchBox)
    assertEqual(drop.rows[1]._dtEntry, eDelves, "Search filter narrows dropdown rows to matching build")
    dt:CloseDockBuildDropdown()
    assertTrue(not drop:IsShown(), "CloseDockBuildDropdown hides popover cleanly")

    -- Verify Prep Bar talent tooltip clearly describes Left-Click Quick-Switcher & Right-Click Edit & Binds Dock (press N)
    local ttLines = {}
    local mockTooltip = {
        AddLine = function(_, text) table.insert(ttLines, tostring(text or "")) end,
        AddDoubleLine = function(_, l, r) table.insert(ttLines, tostring(l or "") .. " " .. tostring(r or "")) end,
    }
    dt:PopulatePrepBarTooltip(mockTooltip)
    local joinedTT = table.concat(ttLines, "\n")
    assertTrue(joinedTT:find("Quick-Switcher", 1, true) ~= nil, "Prep Bar tooltip mentions Talent Quick-Switcher for Left-Click")
    assertTrue(joinedTT:find("Edit & Binds Dock", 1, true) ~= nil, "Prep Bar tooltip mentions Edit & Binds Dock for Right-Click")
    assertTrue(joinedTT:find("press N", 1, true) ~= nil, "Prep Bar tooltip notes pressing N for Blizzard's Talent Tree")
    assertEqual(toggleSpellsCalls, 0, "Zero TogglePlayerSpellsFrame/ToggleTalentFrame calls throughout entire test")
end

function tests.T03_DynamicMarkerZoneHidingAndTopPreview()
    local env, st = BuildEnv()
    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)
    st.loadLua(UI_PATH, "DynamicSuite", addonTable)
    st.loadLua(MARKER_PATH, "DynamicSuite", addonTable)
    st.initAddon("DynamicSuite")

    local dm = env.DynamicMarker
    local db = env.DynamicMarkerDB
    assertTrue(type(db) == "table" and type(db.targetBarZones) == "table", "targetBarZones defaults initialized")
    assertEqual(db.targetBarZones.RAIDS, false, "RAIDS Focus Icons default to hidden (false)")
    assertEqual(db.targetBarZones.DUNGEONS, true, "DUNGEONS Focus Icons default to shown (true)")

    st.setInstanceInfo({ "Nerub-ar Palace", "raid", 14, "Heroic", 30, 0, false, 2657 })
    assertEqual(dm:GetCurrentZoneCategory(), "RAIDS", "Raid instance detected as RAIDS")
    assertEqual(dm:IsTargetBarZoneAllowed(), false, "Focus Icons disallowed in RAIDS when unchecked")

    st.setInstanceInfo({ "Ara-Kara", "party", 8, "Mythic Keystone", 5, 0, false, 2660 })
    assertEqual(dm:GetCurrentZoneCategory(), "DUNGEONS", "Party dungeon detected as DUNGEONS")
    assertEqual(dm:IsTargetBarZoneAllowed(), true, "Focus Icons allowed in DUNGEONS")

    -- Top-anchored 1:1 preview
    dm:ShowTopBarPreview("TARGET", "DUNGEONS")
    local pv = env.DynamicSuite and env.DynamicSuite.UI and env.DynamicSuite.UI.IsTopLivePreviewActive and env.DynamicSuite.UI.IsTopLivePreviewActive("DynamicMarkerTopPreview")
    assertTrue(pv == true, "Top live preview strip displays above window")
    env.DynamicSuite.UI.DetachTopLivePreview("DynamicMarkerTopPreview")
    assertEqual(env.DynamicSuite.UI.IsTopLivePreviewActive("DynamicMarkerTopPreview"), false, "Top live preview detaches cleanly")
end

function tests.T04_DynamicPrepSmartTooltipsAndCollapsedStyle()
    local env, st = BuildEnv()
    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)
    st.loadLua(UI_PATH, "DynamicSuite", addonTable)
    st.loadLua(PREP_PATH, "DynamicSuite", addonTable)
    st.initAddon("DynamicSuite")

    local dp = env.DynamicPrep
    assertTrue(dp ~= nil, "DynamicPrep loaded")
    if not dp._GetSmartVerticalTooltipAnchor and dp.BuildBar then dp:BuildBar() end
    assertTrue(type(dp._GetSmartVerticalTooltipAnchor) == "function", "Smart vertical tooltip anchor exposed")

    local topBarWidget = MakeMockWidget("Frame", nil, env.UIParent, st.allWidgets)
    function topBarWidget:GetCenter() return 960, 1020 end
    assertEqual(dp._GetSmartVerticalTooltipAnchor(topBarWidget), "ANCHOR_BOTTOM", "Top-edge info bar anchors tooltip downward")

    local midWidget = MakeMockWidget("Frame", nil, env.UIParent, st.allWidgets)
    function midWidget:GetCenter() return 960, 220 end
    assertEqual(dp._GetSmartVerticalTooltipAnchor(midWidget), "ANCHOR_TOP", "Mid-screen widget anchors tooltip upward")

    assertEqual(dp:IsDrawerExpanded("barStyle"), false, "DynamicPrep Bar Style & Behaviour drawer starts collapsed")
end

function tests.T05_DynamicCursorZeroIdleOnUpdateAndDrawers()
    local env, st = BuildEnv()
    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)
    st.loadLua(UI_PATH, "DynamicSuite", addonTable)
    st.loadLua(CURSOR_PATH, "DynamicSuite", addonTable)
    st.initAddon("DynamicSuite")

    local dc = env.DynamicCursor
    assertTrue(dc ~= nil, "DynamicCursor loaded")
    local host = MakeMockWidget("Frame", nil, env.UIParent, st.allWidgets)
    dc:RenderEmbedded(host)

    -- Confirm ZERO DynamicCursor controls have an active idle OnUpdate script at rest
    local interactiveTracks = 0
    for _, w in ipairs(st.allWidgets) do
        if w.worldPeekLabel or (w:GetScript("OnMouseDown") ~= nil and w._type == "Frame") then
            interactiveTracks = interactiveTracks + 1
        end
        assertTrue(w:GetScript("OnUpdate") == nil, "DynamicCursor widget has zero idle OnUpdate script")
    end
    assertTrue(interactiveTracks > 0, "DynamicCursor built interactive slider/frame controls")
end

function tests.T06_PerModuleToastGatingAndGroupTickerTeardown()
    local env, st = BuildEnv()
    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)
    st.loadLua(UI_PATH, "DynamicSuite", addonTable)
    st.loadLua(GROUP_PATH, "DynamicSuite", addonTable)
    st.initAddon("DynamicSuite")

    local ds = env.DynamicSuite
    assertEqual(ds.IsModuleToastEnabled("DynamicGroup"), true, "DynamicGroup toast enabled by default")
    env.DynamicSuiteDB.global.toastModuleEnabled = env.DynamicSuiteDB.global.toastModuleEnabled or {}
    env.DynamicSuiteDB.global.toastModuleEnabled.DynamicGroup = false
    assertEqual(ds.IsModuleToastEnabled("DynamicGroup"), false, "DynamicGroup toast disabled via Studio toggle")

    -- Attempt to trigger DynamicGroup teleport toast while module toast is muted
    local beforeCalls = #st.soundCalls + #st.soundFileCalls
    env.DynamicGroup.activeTeleportToastData = {
        dungeonName = "Ara-Kara",
        code = "ARAK",
        mapID = 2660,
        numMembers = 3,
        lastMemberCount = 2,
    }
    env.DynamicGroup:UpdateTeleportToast(true, true)
    assertEqual(#st.soundCalls + #st.soundFileCalls, beforeCalls, "Muted DynamicGroup toast plays zero sounds")

    -- Group auto-refresh ticker teardown on soft disable
    env.DynamicGroupDB.autoRefreshInterval = 15
    env.DynamicGroup:UpdateAutoRefreshTicker()
    assertTrue(env.DynamicGroup.refreshTicker ~= nil, "Refresh ticker started while enabled")
    local tickerRef = env.DynamicGroup.refreshTicker
    local reg = ds.modules and (ds.modules.DynamicGroup or ds.modules.group)
    assertTrue(reg and type(reg.OnDisableInSuite) == "function", "OnDisableInSuite hook exists")
    reg.OnDisableInSuite()
    assertEqual(tickerRef.cancelled, true, "OnDisableInSuite cancels active DynamicGroup refreshTicker")
    assertEqual(env.DynamicGroup.refreshTicker, nil, "OnDisableInSuite clears refreshTicker reference")
end

function tests.T07_UnifiedSoundRegistryAndSearchablePicker()
    local env, st = BuildEnv()
    -- Populate full SOUNDKIT table for Blizzard sound verification
    env.SOUNDKIT.TELL_MESSAGE = 3081
    env.SOUNDKIT.UI_BNET_TOAST = 18019
    env.SOUNDKIT.MAP_PING = 3175
    env.SOUNDKIT.AUCTION_WINDOW_OPEN = 5274
    env.SOUNDKIT.IG_QUEST_LIST_COMPLETE = 878

    -- Pre-populate a custom sound in DynamicChatDB and legacy sound key in DynamicSuiteDB
    env.DynamicChatDB = {
        customSounds = {
            { id = "CUSTOM:my_ding_1", label = "My Custom Ding", path = "Interface\\AddOns\\CustomMedia\\ding.ogg" },
        },
        channelSounds = {
            WHISPER = "BLIZZ_WHISPER",
            GUILD   = "BLIZZ_BNET_TOAST",
        },
    }
    env.DynamicSuiteDB.global.toastSoundEnabled = true
    env.DynamicSuiteDB.global.toastSoundKey = "READY_CHIME"

    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)
    st.loadLua(UI_PATH, "DynamicSuite", addonTable)
    st.loadLua(CHAT_PATH, "DynamicSuite", addonTable)
    st.loadLua(DIALOGUE_PATH, "DynamicSuite", addonTable)
    st.loadLua(MAIL_PATH, "DynamicSuite", addonTable)
    st.initAddon("DynamicSuite")

    local ds = env.DynamicSuite
    local ui = ds and ds.UI
    assertTrue(ds and type(ds.SoundRegistry) == "table", "DynamicSuite.SoundRegistry exported")
    assertTrue(type(ds.GetAvailableSounds) == "function", "DynamicSuite.GetAvailableSounds exported")
    assertTrue(type(ds.PlaySuiteSound) == "function", "DynamicSuite.PlaySuiteSound exported")
    assertTrue(type(ds.NormalizeSoundKey) == "function", "DynamicSuite.NormalizeSoundKey exported")
    assertTrue(ui and type(ui.CreateSoundPicker) == "function", "UI.CreateSoundPicker exported")
    assertTrue(ui and type(ui.OpenSoundPickerPopover) == "function", "UI.OpenSoundPickerPopover exported")

    -- 1. Verify all 10 bundled .ogg chime paths exist on disk and play distinct file targets
    local avail = ds.GetAvailableSounds({ includeNone = false, force = true })
    local builtinItems = {}
    local blizzardItems = {}
    local customItems = {}
    local headerLabels = {}
    for _, item in ipairs(avail) do
        if item.isHeader then
            headerLabels[item.label] = true
        elseif item.group == "BUILTIN" then
            builtinItems[#builtinItems + 1] = item
        elseif item.group == "BLIZZARD" then
            blizzardItems[#blizzardItems + 1] = item
        elseif item.group == "CUSTOM" then
            customItems[#customItems + 1] = item
        end
    end
    assertEqual(#builtinItems, 10, "Exactly 10 bundled DynamicSuite chimes registered")
    assertEqual(#blizzardItems, 7, "Exactly 7 curated Blizzard sounds registered")
    assertEqual(#customItems, 1, "Custom sound from DynamicChatDB included in shared registry")
    assertTrue(headerLabels["DYNAMICSUITE CHIMES"] == true, "DYNAMICSUITE CHIMES header present")
    assertTrue(headerLabels["BLIZZARD SOUNDS"] == true, "BLIZZARD SOUNDS header present")
    assertTrue(headerLabels["CUSTOM SOUNDS"] == true, "CUSTOM SOUNDS header present")

    local seenPaths = {}
    for _, chime in ipairs(builtinItems) do
        assertTrue(type(chime.path) == "string" and chime.path:match("%.ogg$") ~= nil,
            "Bundled chime has .ogg path: " .. tostring(chime.value))
        local diskPath = chime.path:gsub("^Interface\\AddOns\\", ""):gsub("\\", "/")
        local fh = io.open(diskPath, "rb")
        assertTrue(fh ~= nil, "Bundled chime .ogg file exists on disk: " .. tostring(diskPath))
        fh:close()
        assertTrue(not seenPaths[chime.path], "Bundled chime path is unique: " .. tostring(chime.path))
        seenPaths[chime.path] = true

        local prevSoundCalls = #st.soundCalls
        local prevFileCalls = #st.soundFileCalls
        local played = ds.PlaySuiteSound(chime.value, "Master")
        assertEqual(played, true, "PlaySuiteSound succeeded for " .. tostring(chime.value))
        assertEqual(#st.soundCalls, prevSoundCalls, "Bundled chime never falls back to Battle.net PlaySound: " .. tostring(chime.value))
        assertEqual(#st.soundFileCalls, prevFileCalls + 1, "Bundled chime invokes PlaySoundFile: " .. tostring(chime.value))
        assertEqual(st.soundFileCalls[#st.soundFileCalls].path, chime.path, "Played exact bundled .ogg path")
    end

    -- 2. Verify all 7 Blizzard sounds resolve to distinct SOUNDKIT IDs
    local seenKits = {}
    for _, bItem in ipairs(blizzardItems) do
        assertTrue(type(bItem.soundKit) == "number", "Blizzard sound has numeric soundKit: " .. tostring(bItem.value))
        assertTrue(not seenKits[bItem.soundKit], "Blizzard soundKit ID is unique: " .. tostring(bItem.soundKit))
        seenKits[bItem.soundKit] = true
        local prevCalls = #st.soundCalls
        local played = ds.PlaySuiteSound(bItem.value, "Master")
        assertEqual(played, true, "PlaySuiteSound succeeded for " .. tostring(bItem.value))
        assertEqual(#st.soundCalls, prevCalls + 1, "Blizzard sound invokes PlaySound")
        assertEqual(st.soundCalls[#st.soundCalls].id, bItem.soundKit, "Played exact Blizzard SOUNDKIT ID")
    end

    -- 3. Verify legacy keys resolve to distinct targets without wiping SavedVariables (Invariant #3)
    assertEqual(env.DynamicSuiteDB.global.toastSoundKey, "READY_CHIME", "SavedVariables legacy key preserved non-destructively")
    local stToast = ds.GetSharedToastStyle()
    assertEqual(stToast.soundKey, "DC_CHIME_FOURTH", "GetSharedToastStyle normalises READY_CHIME to DC_CHIME_FOURTH")

    local beforeF = #st.soundFileCalls
    local beforeS = #st.soundCalls
    ds.PreviewToastSound("DS:READY_CHIME")
    assertEqual(#st.soundFileCalls, beforeF + 1, "DS:READY_CHIME plays distinct bundled .ogg chime")
    assertEqual(#st.soundCalls, beforeS, "DS:READY_CHIME does NOT fall back to Battle.net PlaySound")
    assertTrue(st.soundFileCalls[#st.soundFileCalls].path:find("DynamicChat_ChimeFourth.ogg", 1, true) ~= nil,
        "DS:READY_CHIME resolves to DynamicChat_ChimeFourth.ogg")

    local beforeS2 = #st.soundCalls
    ds.PreviewToastSound("BLIZZ_BNET_TOAST")
    assertEqual(#st.soundCalls, beforeS2 + 1, "BLIZZ_BNET_TOAST plays Blizzard Battle.net SOUNDKIT")
    assertEqual(st.soundCalls[#st.soundCalls].id, 18019, "BLIZZ_BNET_TOAST uses distinct UI_BNET_TOAST 18019")

    local beforeS3 = #st.soundCalls
    ds.PreviewToastSound("BLIZZ:TELL_MESSAGE")
    assertEqual(#st.soundCalls, beforeS3 + 1, "Legacy BLIZZ:TELL_MESSAGE plays cleanly")
    assertEqual(st.soundCalls[#st.soundCalls].id, 18019, "Legacy BLIZZ:TELL_MESSAGE maps to BLIZZ_BNET_TOAST 18019")

    -- Custom user sound plays cleanly through PlaySuiteSound
    local beforeFC = #st.soundFileCalls
    local playedCustom = ds.PlaySuiteSound("CUSTOM:my_ding_1", "Master")
    assertEqual(playedCustom, true, "Custom sound plays through PlaySuiteSound")
    assertEqual(#st.soundFileCalls, beforeFC + 1, "Custom sound calls PlaySoundFile")
    assertEqual(st.soundFileCalls[#st.soundFileCalls].path, "Interface\\AddOns\\CustomMedia\\ding.ogg", "Custom sound path matches")

    -- 4. Verify Suite Studio Toast Alert Chime picker & DynamicChat share the exact same catalogue & popover
    local f = addonTable.CreateMainConfigUI and addonTable.CreateMainConfigUI() or env.DynamicSuiteMainFrame
    assertTrue(f and f._studioToastChimePicker ~= nil, "Suite Studio uses shared UI.CreateSoundPicker")
    local pop = f._studioToastChimePicker:OpenMenu()
    assertTrue(pop ~= nil and pop:GetName() == "DynamicSuiteSoundPickerPopover", "Suite Studio opens shared DynamicSuiteSoundPickerPopover")
    assertTrue(pop:IsShown(), "Shared sound picker popover is shown")
    assertTrue(pop.searchBox ~= nil and pop.searchPlaceholder ~= nil, "Shared popover has search box")
    assertEqual(pop.searchPlaceholder:GetText(), "Search sounds...", "Search placeholder matches Obsidian Core spec")
    assertTrue(type(pop._rawOptions) == "table" and #pop._rawOptions >= 20, "Suite Studio popover lists all bundled chimes + Blizzard + custom sounds")

    -- Verify inline ">" preview button on first selectable chime row
    local foundPreviewBtn = false
    for _, row in ipairs(pop.rows) do
        if row._option and row._option.value == "DC_CHIME_SPARK" and row.prevBtn then
            foundPreviewBtn = true
            local preF = #st.soundFileCalls
            row.prevBtn:GetScript("OnClick")(row.prevBtn)
            assertEqual(#st.soundFileCalls, preF + 1, "Inline '>' button previews sound")
            assertTrue(pop:IsShown(), "Inline '>' preview keeps popover open")
            break
        end
    end
    assertTrue(foundPreviewBtn, "Found inline '>' preview button on DC_CHIME_SPARK row")
    ui.CloseSoundPickerPopover()
    assertEqual(ui.IsSoundPickerPopoverShown(), false, "CloseSoundPickerPopover dismisses popover")

    -- Verify DynamicChat draws from the exact same shared sound catalogue
    local chatPlayBefore = #st.soundFileCalls
    local chatPlayed = env.DynamicChat:PlaySoundOptionKey("DC_CHIME_PRISM", "WHISPER", true)
    assertEqual(chatPlayed, true, "DynamicChat delegates sound playback cleanly to shared engine")
    assertEqual(#st.soundFileCalls, chatPlayBefore + 1, "DynamicChat plays DC_CHIME_PRISM via shared PlaySoundFile")
    assertTrue(st.soundFileCalls[#st.soundFileCalls].path:find("DynamicChat_ChimePrism.ogg", 1, true) ~= nil,
        "DynamicChat played exact DynamicChat_ChimePrism.ogg path")

    -- 5. Verify DynamicDialogue Bloom chime plays real on-disk .ogg (not broken ds_bloom.ogg)
    local dlgBefore = #st.soundFileCalls
    assertTrue(type(env.DynamicDialogue.PlayQuestCompleteChime) == "function", "DynamicDialogue.PlayQuestCompleteChime exists")
    env.DynamicDialogue.PlayQuestCompleteChime()
    assertEqual(#st.soundFileCalls, dlgBefore + 1, "DynamicDialogue quest chime invokes PlaySoundFile")
    assertTrue(st.soundFileCalls[#st.soundFileCalls].path:find("DynamicChat_ChimeBloom.ogg", 1, true) ~= nil,
        "DynamicDialogue uses real DynamicChat_ChimeBloom.ogg file")
end

function tests.T08_DynamicPrepCutsceneSeenOnlyAndSkipAll()
    local env, st = BuildEnv()
    local shiftDown = false
    local secretArg = {}
    local movieStops = 0
    local cineCancels = 0
    local curSubZone = "Dornogal"
    local curMapID = 2339

    env.IsShiftKeyDown = function() return shiftDown end
    env.issecretvalue = function(v) return v == secretArg end
    env.MovieFrame = MakeMockWidget("Frame", "MovieFrame", env.UIParent, st.allWidgets)
    env.MovieFrame.StopMovie = function() movieStops = movieStops + 1 end
    env.MovieFrame_StopMovie = function() movieStops = movieStops + 1 end
    env.CinematicFrame = MakeMockWidget("Frame", "CinematicFrame", env.UIParent, st.allWidgets)
    env.CinematicFrame_CancelCinematic = function() cineCancels = cineCancels + 1 end
    env.StopCinematic = function() cineCancels = cineCancels + 1 end
    env.GetSubZoneText = function() return curSubZone end
    env.GetMinimapZoneText = function() return curSubZone end
    env.C_Map = { GetBestMapForUnit = function() return curMapID end }

    -- Existing enabled user with legacy DB (no cutsceneSkipMode yet, custom setting preserved)
    env.DynamicPrepDB = {
        cinematicMode = "BOTH",
        pullTimer = 15,
    }
    env.DynamicSuiteDB.global.surfaceTheme = "PITCH_OLED"

    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)
    st.loadLua(UI_PATH, "DynamicSuite", addonTable)
    st.loadLua(PREP_PATH, "DynamicSuite", addonTable)
    st.initAddon("DynamicSuite")

    local dp = env.DynamicPrep
    assertTrue(dp ~= nil and dp.db ~= nil, "DynamicPrep loaded and initialised")
    assertEqual(dp.db.cutsceneSkipMode, "SEEN_ONLY", "Existing enabled user migrates cleanly to SEEN_ONLY")
    assertEqual(dp.db.pullTimer, 15, "Existing DynamicPrepDB settings preserved non-destructively")

    -- 1. First-time PLAY_MOVIE(950) in SEEN_ONLY mode is NOT skipped and records movieID account-wide
    movieStops = 0
    st.fireEvent("PLAY_MOVIE", 950)
    assertEqual(movieStops, 0, "First-time PLAY_MOVIE(950) is NOT skipped in SEEN_ONLY mode")
    assertEqual(env.DynamicSuiteDB.global.seenMovies[950], true, "First-time PLAY_MOVIE(950) recorded in DynamicSuiteDB.global.seenMovies")

    -- 2. Second PLAY_MOVIE(950) in SEEN_ONLY mode IS skipped
    movieStops = 0
    st.fireEvent("PLAY_MOVIE", 950)
    assertTrue(movieStops >= 1, "Repeat PLAY_MOVIE(950) IS auto-skipped in SEEN_ONLY mode")

    -- 3. Holding Shift prevents skipping even for a seen movie
    shiftDown = true
    movieStops = 0
    st.fireEvent("PLAY_MOVIE", 950)
    assertEqual(movieStops, 0, "Holding Shift prevents skipping seen PLAY_MOVIE(950)")
    shiftDown = false

    -- 4. Outdoor/open-world CINEMATIC_START is NEVER skipped in SEEN_ONLY mode (first or repeat)
    st.setInstanceInfo({ "Khaz Algar", "none", 0, "Open World", 0, 0, false, 2552 })
    curSubZone = "Isle of Dorn"
    curMapID = 2248
    cineCancels = 0
    st.fireEvent("CINEMATIC_START")
    st.fireEvent("CINEMATIC_START")
    assertEqual(cineCancels, 0, "Open-world CINEMATIC_START is NEVER skipped in SEEN_ONLY mode")

    -- 5. Instanced CINEMATIC_START plays on first viewing, records composite key, and skips on repeat
    st.setInstanceInfo({ "Ara-Kara", "party", 8, "Mythic Keystone", 5, 0, false, 2660 })
    curSubZone = "The Silken Court"
    curMapID = 2357
    st.fireEvent("ENCOUNTER_START", 2920)
    cineCancels = 0
    st.fireEvent("CINEMATIC_START")
    assertEqual(cineCancels, 0, "First instanced CINEMATIC_START is NOT skipped in SEEN_ONLY mode")
    local mCnt, cCnt = dp:GetSeenCutsceneCounts()
    assertEqual(mCnt, 1, "Seen movie count is 1")
    assertEqual(cCnt, 1, "Seen instanced cutscene count is 1")

    cineCancels = 0
    st.fireEvent("CINEMATIC_START")
    assertTrue(cineCancels >= 1, "Repeat instanced CINEMATIC_START IS skipped in SEEN_ONLY mode")

    shiftDown = true
    cineCancels = 0
    st.fireEvent("CINEMATIC_START")
    assertEqual(cineCancels, 0, "Holding Shift prevents skipping repeat instanced CINEMATIC_START")
    shiftDown = false

    -- 6. SKIP_ALL mode skips unseen movies and open-world cinematics immediately unless Shift is held
    dp.db.cutsceneSkipMode = "SKIP_ALL"
    st.setInstanceInfo({ "Khaz Algar", "none", 0, "Open World", 0, 0, false, 2552 })
    movieStops = 0
    cineCancels = 0
    st.fireEvent("PLAY_MOVIE", 999)
    st.fireEvent("CINEMATIC_START")
    assertTrue(movieStops >= 1, "SKIP_ALL skips unseen PLAY_MOVIE(999) immediately")
    assertTrue(cineCancels >= 1, "SKIP_ALL skips open-world CINEMATIC_START immediately")

    shiftDown = true
    movieStops = 0
    cineCancels = 0
    st.fireEvent("PLAY_MOVIE", 1001)
    st.fireEvent("CINEMATIC_START")
    assertEqual(movieStops, 0, "Holding Shift prevents skipping in SKIP_ALL mode (movie)")
    assertEqual(cineCancels, 0, "Holding Shift prevents skipping in SKIP_ALL mode (cinematic)")
    shiftDown = false

    -- 7. Secret PLAY_MOVIE arg in SEEN_ONLY mode never crashes and never skips
    dp.db.cutsceneSkipMode = "SEEN_ONLY"
    movieStops = 0
    st.fireEvent("PLAY_MOVIE", secretArg)
    assertEqual(movieStops, 0, "Secret PLAY_MOVIE arg is never skipped in SEEN_ONLY mode")

    -- 8. ClearSeenCutscenes clears only seen history without touching other SavedVariables
    dp:ClearSeenCutscenes()
    local mAfter, cAfter = dp:GetSeenCutsceneCounts()
    assertEqual(mAfter, 0, "ClearSeenCutscenes resets seen movie count to 0")
    assertEqual(cAfter, 0, "ClearSeenCutscenes resets seen instance cutscene count to 0")
    assertEqual(env.DynamicSuiteDB.global.surfaceTheme, "PITCH_OLED", "ClearSeenCutscenes preserves other DynamicSuiteDB.global settings")
    assertEqual(dp.db.pullTimer, 15, "ClearSeenCutscenes preserves other DynamicPrepDB settings")

    movieStops = 0
    st.fireEvent("PLAY_MOVIE", 950)
    assertEqual(movieStops, 0, "After ClearSeenCutscenes, PLAY_MOVIE(950) plays once again")
end

function tests.T09_QuickGuidesAuditAndCompanionTriggers()
    local env, st = BuildEnv()
    env.PlayerSpellsFrame = MakeMockWidget("Frame", "PlayerSpellsFrame", env.UIParent, st.allWidgets)
    env.PlayerSpellsFrame:SetSize(1000, 680)
    env.PlayerSpellsFrame:Show()
    env.PlayerSpellsFrame.TalentsFrame = MakeMockWidget("Frame", nil, env.PlayerSpellsFrame, st.allWidgets)
    env.PlayerSpellsFrame.TalentsFrame:SetSize(1000, 680)
    env.PlayerSpellsFrame.TalentsFrame:Show()

    -- Minimal stubs for DynamicBags companion windows
    env.GetMoney = function() return 123456 end
    env.C_Container = {
        GetContainerNumSlots = function() return 16 end,
        GetContainerNumFreeSlots = function() return 16, 0 end,
        GetContainerItemInfo = function() return nil end,
        GetContainerItemLink = function() return nil end,
        GetBagName = function() return "Backpack" end,
    }
    env.C_CurrencyInfo = {
        GetCurrencyListSize = function() return 0 end,
        GetBackpackCurrencyInfo = function() return nil end,
    }
    env.Enum = {
        BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5 },
        BankType = { Character = 1, Account = 2, Guild = 3 },
    }

    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)
    st.loadLua(UI_PATH, "DynamicSuite", addonTable)
    st.loadLua(TALENT_PATH, "DynamicSuite", addonTable)
    st.loadLua(BAGS_PATH, "DynamicSuite", addonTable)
    st.initAddon("DynamicSuite")

    local ds = env.DynamicSuite
    local guides = ds and ds.MODULE_QUICK_GUIDES
    assertTrue(type(guides) == "table", "MODULE_QUICK_GUIDES table exported")

    -- 1. Every entry (suite + all 13 modules) has valid summary, slash, 3 non-empty tips, and zero stale copy
    local expectedKeys = {
        "suite", "prep", "talent", "marker", "cursor",
        "group", "chat", "mail", "bags", "vault", "dialogue",
        "load", "fps", "zoom",
    }
    for _, key in ipairs(expectedKeys) do
        local g = guides[key]
        assertTrue(type(g) == "table", "Quick Guide exists for " .. key)
        assertTrue(type(g.summary) == "string" and #g.summary >= 15, "Quick Guide summary valid for " .. key)
        assertTrue(type(g.slash) == "string" and g.slash:find("/", 1, true) ~= nil, "Quick Guide slash valid for " .. key)
        assertTrue(type(g.tips) == "table" and #g.tips == 3, "Quick Guide has exactly 3 tips for " .. key)
        local joined = (g.summary or "") .. "\n" .. table.concat(g.tips, "\n")
        for idx = 1, 3 do
            assertTrue(type(g.tips[idx]) == "string" and #g.tips[idx] >= 12, "Tip " .. idx .. " non-empty for " .. key)
        end
        assertTrue(joined:find("Reset Sort", 1, true) == nil, "Zero stale 'Reset Sort' in Quick Guide: " .. key)
        assertTrue(joined:find("Talent Loadouts Manager", 1, true) == nil, "Zero stale 'Talent Loadouts Manager' in Quick Guide: " .. key)
        if key == "talent" or key == "bags" then
            assertTrue(joined:find("Tab 2", 1, true) == nil, "Zero stale 'Tab 2' reference in Quick Guide: " .. key)
        end
    end

    -- 2. Verify updated current-behaviour highlights across key modules
    local function GuideText(k)
        local g = guides[k]
        return (g.summary or "") .. "\n" .. table.concat(g.tips or {}, "\n")
    end
    assertTrue(GuideText("suite"):find("4/3/3/3", 1, true) ~= nil, "Suite Quick Guide mentions 4/3/3/3 rail")
    assertTrue(GuideText("suite"):find("Sound Picker", 1, true) ~= nil, "Suite Quick Guide mentions shared Sound Picker")
    assertTrue(GuideText("talent"):find("Edit & Binds", 1, true) ~= nil, "Talent Quick Guide mentions Edit & Binds")
    assertTrue(GuideText("talent"):find("+ New Loadout / Import", 1, true) ~= nil, "Talent Quick Guide mentions + New Loadout / Import")
    assertTrue(GuideText("talent"):find("Hero", 1, true) ~= nil, "Talent Quick Guide mentions Hero Talent medallion flip")
    assertTrue(GuideText("prep"):find("Seen Only", 1, true) ~= nil, "Prep Quick Guide mentions Seen Only cutscene protection")
    assertTrue(GuideText("prep"):find("Hold Shift", 1, true) ~= nil, "Prep Quick Guide mentions Hold Shift cutscene override")
    assertTrue(GuideText("prep"):find("Edit & Binds", 1, true) ~= nil, "Prep Quick Guide mentions Talent Edit & Binds dock")
    assertTrue(GuideText("group"):find("Quick Sign-Up", 1, true) ~= nil, "Group Quick Guide mentions Quick Sign-Up")
    assertTrue(GuideText("group"):find("Cursor Snap", 1, true) ~= nil, "Group Quick Guide mentions Cursor Snap")
    assertTrue(GuideText("bags"):find("Upgrade Track", 1, true) ~= nil, "Bags Quick Guide mentions Upgrade Track")
    assertTrue(GuideText("bags"):find("Deposit Warbound", 1, true) ~= nil, "Bags Quick Guide mentions Deposit Warbound")
    assertTrue(GuideText("bags"):find("Housing Decor", 1, true) ~= nil, "Bags Quick Guide mentions Housing Decor")
    assertTrue(GuideText("bags"):find("Tab 3", 1, true) ~= nil, "Bags Quick Guide points to Tab 3 for vendor/Alt Vault")
    assertTrue(GuideText("dialogue"):find("EllesmereUI", 1, true) ~= nil, "Dialogue Quick Guide mentions EllesmereUI coexistence")
    assertTrue(GuideText("dialogue"):lower():find("currency", 1, true) ~= nil, "Dialogue Quick Guide mentions currency choice cards")
    assertTrue(GuideText("dialogue"):lower():find("reputation", 1, true) ~= nil, "Dialogue Quick Guide mentions reputation choice cards")

    -- 3. DynamicTalentLoadoutsDock '?' Quick Guide button in docked & floating modes + zero PlayerSpellsFrame mutation
    local dt = env.DynamicTalent
    assertTrue(dt ~= nil, "DynamicTalent loaded")
    local psfKeysBefore = {}
    for k in pairs(env.PlayerSpellsFrame) do psfKeysBefore[k] = true end

    dt:RefreshTalentDock()
    local dock = env.DynamicTalentLoadoutsDock
    assertTrue(dock ~= nil and dock.btnQuickGuide ~= nil, "DynamicTalentLoadoutsDock creates btnQuickGuide '?' button")
    assertEqual(dock.btnQuickGuide:GetParent(), dock, "btnQuickGuide parented to dock, never PlayerSpellsFrame")
    assertEqual(dock.btnQuickGuide.txt:GetText(), "?", "btnQuickGuide displays '?' glyph")
    assertTrue(dock.btnQuickGuide:IsShown(), "btnQuickGuide shown in Docked LIST mode")
    assertTrue(dock.emptyHint ~= nil and dock.emptyHint:IsShown(), "Loadouts empty-state hint shown when 0 saved builds")

    -- Switch to Docked EDIT mode -> btnQuickGuide remains shown, bind empty-state hint shown
    dock.dockMode = "EDIT"
    dt:RefreshTalentDock()
    assertTrue(dock.btnQuickGuide:IsShown(), "btnQuickGuide shown in Docked EDIT mode")
    assertTrue(dock.editPane and dock.editPane.bindEmptyFS and dock.editPane.bindEmptyFS:IsShown(), "Edit & Binds empty-state hint shown when 0 binds")

    -- Clicking '?' in Docked mode opens shared DynamicSuite Quick Guide modal for 'talent'
    dock.btnQuickGuide:GetScript("OnClick")(dock.btnQuickGuide)
    local qgModal = env.DynamicSuiteQuickGuideModal
    assertTrue(qgModal ~= nil and qgModal:IsShown(), "Clicking dock '?' opens DynamicSuiteQuickGuideModal")
    assertEqual(qgModal._activeGuideKey, "talent", "Quick Guide modal displays 'talent' guide")
    assertEqual(qgModal.titleFS:GetText(), "DynamicTalent", "Quick Guide modal title is DynamicTalent")
    qgModal:Hide()

    -- Verify Floating LIST & EDIT modes also show btnQuickGuide and open Quick Guide cleanly
    env.PlayerSpellsFrame:Hide()
    env.PlayerSpellsFrame.TalentsFrame:Hide()
    dock:Hide()
    dt:OpenTalentEditDock(nil, { mode = "LIST" })
    assertEqual(dock.isFloatingMode, true, "Dock opened in floating LIST mode")
    assertTrue(dock.btnQuickGuide:IsShown(), "btnQuickGuide shown in Floating LIST mode")

    dock.dockMode = "EDIT"
    dt:RefreshTalentDock()
    assertEqual(dock.isFloatingMode, true, "Dock stays in floating EDIT mode")
    assertTrue(dock.btnQuickGuide:IsShown(), "btnQuickGuide shown in Floating EDIT mode")
    dock.btnQuickGuide:GetScript("OnClick")(dock.btnQuickGuide)
    assertTrue(qgModal:IsShown() and qgModal._activeGuideKey == "talent", "Floating dock '?' opens DynamicTalent Quick Guide")
    qgModal:Hide()

    -- Verify zero custom fields added to PlayerSpellsFrame (Invariant #6)
    for k in pairs(env.PlayerSpellsFrame) do
        assertTrue(psfKeysBefore[k] == true, "PlayerSpellsFrame must not be mutated with custom field: " .. tostring(k))
    end

    -- Verify standalone fallback when hub ShowModuleQuickGuide is absent
    local savedShowGuide = ds.ShowModuleQuickGuide
    ds.ShowModuleQuickGuide = nil
    dock.btnQuickGuide:GetScript("OnClick")(dock.btnQuickGuide)
    local fallbackPop = env.DynamicTalentQuickGuidePopover
    assertTrue(fallbackPop ~= nil and fallbackPop:IsShown(), "Standalone fallback opens DynamicTalentQuickGuidePopover")
    local regInSpecial = false
    for _, nm in ipairs(env.UISpecialFrames) do
        if nm == "DynamicTalentQuickGuidePopover" then regInSpecial = true; break end
    end
    assertTrue(regInSpecial, "Standalone fallback popover registered in UISpecialFrames (Esc-closable)")
    dt:CloseTalentQuickGuide()
    assertTrue(not fallbackPop:IsShown(), "CloseTalentQuickGuide hides standalone fallback cleanly")
    ds.ShowModuleQuickGuide = savedShowGuide

    -- 4. DynamicBags & DynamicBank '?' Quick Guide buttons open 'bags' Quick Guide cleanly
    local dbag = env.DynamicBags
    assertTrue(dbag ~= nil, "DynamicBags loaded")
    assertTrue(type(env.SlashCmdList["DYNAMICBAGS"]) == "function", "DynamicBags slash handler registered")
    env.SlashCmdList["DYNAMICBAGS"]("open")
    local bagWin = env.DynamicBagsFrame
    assertTrue(bagWin ~= nil and bagWin.helpBtn ~= nil, "DynamicBagsFrame creates '?' helpBtn")
    assertEqual(bagWin.helpBtn.label:GetText(), "?", "DynamicBagsFrame helpBtn displays '?'")
    bagWin.helpBtn:GetScript("OnClick")(bagWin.helpBtn)
    assertTrue(qgModal:IsShown() and qgModal._activeGuideKey == "bags", "DynamicBagsFrame '?' opens DynamicBags Quick Guide")
    qgModal:Hide()

    env.SlashCmdList["DYNAMICBAGS"]("bank")
    local bankWin = env.DynamicBagsBankFrame
    assertTrue(bankWin ~= nil and bankWin.helpBtn ~= nil, "DynamicBagsBankFrame creates '?' helpBtn")
    assertEqual(bankWin.helpBtn.label:GetText(), "?", "DynamicBagsBankFrame helpBtn displays '?'")
    bankWin.helpBtn:GetScript("OnClick")(bankWin.helpBtn)
    assertTrue(qgModal:IsShown() and qgModal._activeGuideKey == "bags", "DynamicBagsBankFrame '?' opens DynamicBags Quick Guide")
    qgModal:Hide()
end

for name, fn in pairs(tests) do
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print("[PASS] " .. name)
    else
        failed = failed + 1
        print("[FAIL] " .. name .. ": " .. tostring(err))
    end
end

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
