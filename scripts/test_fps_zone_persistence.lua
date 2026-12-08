-- ============================================================================
-- Headless Lua 5.1 Regression Suite: DynamicFPS Persistence, Undo & 12.1.7 Guard
-- Verifies:
--   1. Editing Cities settings, 1-click Apply Cities to All, and surviving a
--      full /reload (PLAYER_LOGOUT baseline restore firing synchronous
--      CVAR_UPDATE + fresh reload ADDON_LOADED + PLAYER_LOGIN + stray
--      CVAR_UPDATE noise) without reverting any of the 6 zones.
--   2. RAIDsettingsEnabled is disabled when DynamicFPS manages zones while
--      preserving the original value in savedBaselineCVars.
--   3. 1-step Undo restores all 6 zones to their exact pre-Apply values.
--   4. Patch 12.1.7 Flicker & Graphics Check detects Multisample AA + DirectX 11,
--      refuses safely during combat, switches cleanly to Image-Based or None
--      out of combat while preserving baseline AA CVars, and never prints raw
--      CVar names in UI text.
--   5. 6 zone tab hover tooltips summarise active preset/custom state and key
--      settings (Shadow Quality, Particle Density, View Distance, Spell Density).
-- Pure ASCII Only.
-- ============================================================================

local FPS_PATH = "DynamicSuite/Modules/DynamicFPS.lua"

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

local function MakeMockWidget(frameType, name, parent, state)
    local w = {
        _type = frameType or "Frame",
        _name = name,
        _parent = parent,
        _shown = true,
        _width = 760,
        _height = 540,
        _level = 10,
        _strata = "MEDIUM",
        _text = "",
        _scripts = {},
        _points = {},
        _children = {},
        _events = {},
        _value = 1,
        _min = 1,
        _max = 10,
        _vScroll = 0,
    }
    function w:GetObjectType() return self._type end
    function w:GetName() return self._name end
    function w:GetParent() return self._parent end
    function w:SetParent(p) self._parent = p end
    function w:Show() self._shown = true end
    function w:Hide() self._shown = false end
    function w:SetShown(v) self._shown = (v == true) end
    function w:IsShown() return self._shown == true end
    function w:IsVisible() return self._shown == true end
    function w:SetSize(wd, ht) self._width = wd or self._width; self._height = ht or self._height end
    function w:SetWidth(wd) self._width = wd or self._width end
    function w:SetHeight(ht) self._height = ht or self._height end
    function w:GetWidth() return self._width end
    function w:GetHeight() return self._height end
    function w:SetPoint(...) self._points[#self._points + 1] = { ... } end
    function w:GetPoint(idx) local p = self._points[idx or 1]; if not p then return nil end return unpack(p) end
    function w:SetAllPoints() end
    function w:ClearAllPoints() self._points = {} end
    function w:SetFrameStrata(s) self._strata = s end
    function w:GetFrameStrata() return self._strata end
    function w:SetFrameLevel(l) self._level = l end
    function w:GetFrameLevel() return self._level end
    function w:SetToplevel() end
    function w:SetClampedToScreen() end
    function w:SetMovable() end
    function w:SetResizable() end
    function w:SetResizeBounds() end
    function w:EnableMouse() end
    function w:EnableMouseWheel() end
    function w:SetClipsChildren() end
    function w:SetHitRectInsets() end
    function w:SetAlpha() end
    function w:GetAlpha() return 1 end
    function w:SetScale() end
    function w:GetEffectiveScale() return 1 end
    function w:GetTop() return 600 end
    function w:GetBottom() return 200 end
    function w:GetLeft() return 100 end
    function w:GetRight() return 800 end
    function w:RegisterForDrag() end
    function w:RegisterForClicks() end
    function w:SetBackdrop() end
    function w:SetBackdropColor() end
    function w:SetBackdropBorderColor() end
    function w:SetTexture(t) self._texture = t end
    function w:SetColorTexture(...) self._colorTex = { ... } end
    function w:SetVertexColor(...) self._vertexColor = { ... } end
    function w:SetDesaturated() end
    function w:SetTexCoord() end
    function w:SetSnapToPixelGrid() end
    function w:SetTexelSnappingBias() end
    function w:SetBlendMode() end
    function w:SetText(t) self._text = tostring(t or "") end
    function w:GetText() return self._text end
    function w:GetStringWidth() return #self._text * 6 end
    function w:GetUnboundedStringWidth() return #self._text * 6 end
    function w:SetTextColor() end
    function w:SetJustifyH() end
    function w:SetJustifyV() end
    function w:SetWordWrap() end
    function w:SetMaxLines() end
    function w:SetFont() return true end
    function w:GetFont() return "Fonts\\FRIZQT__.TTF", 11, "" end
    function w:SetShadowOffset() end
    function w:SetShadowColor() end
    function w:SetOrientation() end
    function w:SetMinMaxValues(a, b) self._min = a; self._max = b end
    function w:SetValue(v) self._value = v end
    function w:GetValue() return self._value end
    function w:SetValueStep() end
    function w:SetObeyStepOnDrag() end
    function w:SetThumbTexture() end
    function w:SetScrollChild(c) self._scrollChild = c end
    function w:SetVerticalScroll(v) self._vScroll = v or 0 end
    function w:GetVerticalScroll() return self._vScroll end
    function w:IsMouseOver() return false end
    function w:Raise() end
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
    function w:RegisterEvent(ev)
        self._events[ev] = true
        state.eventFrames[ev] = state.eventFrames[ev] or {}
        state.eventFrames[ev][self] = true
    end
    function w:UnregisterEvent(ev)
        self._events[ev] = nil
        if state.eventFrames[ev] then state.eventFrames[ev][self] = nil end
    end
    function w:UnregisterAllEvents()
        for ev in pairs(self._events) do
            if state.eventFrames[ev] then state.eventFrames[ev][self] = nil end
        end
        self._events = {}
    end
    function w:CreateTexture(nm) return MakeMockWidget("Texture", nm, self, state) end
    function w:CreateFontString(nm) return MakeMockWidget("FontString", nm, self, state) end
    return w
end

local function DeepCopy(src)
    if type(src) ~= "table" then return src end
    local dst = {}
    for k, v in pairs(src) do dst[k] = DeepCopy(v) end
    return dst
end

local function BootDynamicFPS(savedDB, initialCVars, opts)
    opts = opts or {}
    local state = {
        eventFrames = {},
        cvars = DeepCopy(initialCVars or {
            graphicsQuality           = "7",
            graphicsShadowQuality     = "4",
            RAIDgraphicsShadowQuality = "4",
            graphicsLiquidDetail      = "3",
            graphicsParticleDensity   = "4",
            graphicsSSAO              = "3",
            graphicsDepthEffects      = "2",
            graphicsComputeEffects    = "3",
            graphicsSpellDensity      = "5",
            graphicsViewDistance      = "9",
            graphicsEnvironmentDetail = "9",
            graphicsGroundClutter     = "8",
            graphicsTextureResolution = "2",
            graphicsOutlineMode       = "2",
            RAIDsettingsEnabled       = "1",
            MSAAQuality               = "0",
            ffxAntiAliasingMode       = "4",
            GxApi                     = "D3D12",
            projectedTextures         = "1",
            RAIDprojectedTextures     = "1",
            SpellQueueWindow          = "400",
        }),
        inCombat = false,
        now = 1000,
        tooltipLines = {},
        toasts = {},
        settingsOpen = false,
    }

    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env
    env.print = function() end
    env.UIParent = MakeMockWidget("Frame", "UIParent", nil, state)
    env.UISpecialFrames = {}
    env.SlashCmdList = {}
    env.SettingsPanel = MakeMockWidget("Frame", "SettingsPanel", env.UIParent, state)
    env.SettingsPanel:Hide()

    env.GameTooltip = MakeMockWidget("GameTooltip", "GameTooltip", env.UIParent, state)
    env.GameTooltip.SetOwner = function() end
    env.GameTooltip.ClearLines = function() state.tooltipLines = {} end
    env.GameTooltip.AddLine = function(_, txt) state.tooltipLines[#state.tooltipLines + 1] = tostring(txt or "") end
    env.GameTooltip.AddDoubleLine = function(_, l, r)
        state.tooltipLines[#state.tooltipLines + 1] = tostring(l or "") .. " " .. tostring(r or "")
    end

    env.CreateFrame = function(ft, nm, parent)
        local f = MakeMockWidget(ft, nm, parent, state)
        if nm and nm ~= "" then env[nm] = f end
        return f
    end

    local function fireEvent(ev, ...)
        local list = {}
        for f in pairs(state.eventFrames[ev] or {}) do list[#list + 1] = f end
        for _, f in ipairs(list) do
            if f._scripts.OnEvent then
                f._scripts.OnEvent(f, ev, ...)
            end
        end
    end
    state.fireEvent = fireEvent

    local function setCVarImpl(k, v)
        state.cvars[k] = tostring(v)
        -- Simulate WoW's synchronous CVAR_UPDATE emission on CVar changes!
        fireEvent("CVAR_UPDATE", k, tostring(v))
        return true
    end
    env.C_CVar = {
        GetCVar = function(k) return state.cvars[k] end,
        SetCVar = setCVarImpl,
    }
    env.GetCVar = env.C_CVar.GetCVar
    env.SetCVar = setCVarImpl

    env.C_AddOns = {
        GetAddOnMetadata = function() return "2.12.0" end,
        IsAddOnLoaded = function() return false end,
    }
    env.C_Timer = {
        After = function() end,
        NewTimer = function(_, fn) fn(); return { Cancel = function() end } end,
        NewTicker = function() return { Cancel = function() end } end,
    }
    env.C_Map = {
        GetBestMapForUnit = function() return opts.mapID or 2339 end, -- Default: Dornogal (CITIES)
    }
    env.IsInInstance = function() return opts.inInstance or false, opts.instanceType or "none" end
    env.IsResting = function() return (opts.isResting ~= false) end
    env.InCombatLockdown = function() return state.inCombat end
    env.GetTime = function() return state.now end
    env.GetFramerate = function() return 120 end
    env.GetNetStats = function() return 0, 0, 22, 24 end
    env.GetSpecialization = function() return 1 end
    env.GetSpecializationInfo = function() return 70, "Retribution" end
    env.UnitSpellHaste = function() return 15 end
    env.issecretvalue = function() return false end
    env.canaccessvalue = function() return true end
    env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

    if savedDB then
        env.DynamicFPSDB = DeepCopy(savedDB)
    end
    env.DynamicSuite = {
        version = "2.12.0",
        modules = {},
        Changelogs = {},
        ShowToast = function(_, msg) state.toasts[#state.toasts + 1] = tostring(msg or "") end,
    }

    local chunk, err = loadfile(FPS_PATH)
    assertTrue(chunk ~= nil, "Failed to load DynamicFPS.lua: " .. tostring(err))
    setfenv(chunk, env)
    chunk("DynamicSuite", {})

    fireEvent("ADDON_LOADED", "DynamicSuite")
    fireEvent("PLAYER_LOGIN")

    local host = env.CreateFrame("Frame", "TestFPSHost", env.UIParent)
    host:SetSize(780, 560)
    env.DynamicFPS.RenderEmbedded(env.DynamicFPS, host)

    return env, env.DynamicFPS, state
end

local function RunTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print("[PASS] " .. name)
    else
        failed = failed + 1
        print("[FAIL] " .. name .. ": " .. tostring(err))
    end
end

-- Test 1: Edit Cities -> 1-click Apply Cities to All -> simulate full /reload -> all 6 zones persist
RunTest("T01_EditCitiesAndApplyToAllPersistsAcrossReload", function()
    local env, dfps, state = BootDynamicFPS(nil, nil, { mapID = 2339 })
    assertEqual(dfps.GetCurrentZoneContext(), "CITIES", "Player starts in CITIES (Dornogal)")
    assertEqual(env.DynamicFPSDB.savedBaselineCVars["RAIDsettingsEnabled"], "1", "Baseline RAIDsettingsEnabled preserved")

    -- Select CITIES tab and mutate settings in live _G.DynamicFPSDB
    dfps.SelectSubTab("CITIES")
    local zCities = env.DynamicFPSDB.zones.CITIES
    zCities.shadowQuality = 2
    zCities.particleDensity = 4
    zCities.viewDistance = 7
    zCities.spellDensity = "REDUCED"
    dfps.ApplyGraphicsPipeline(true)

    -- Verify live CVars updated immediately and Blizzard Raid split override disabled
    assertEqual(state.cvars["RAIDsettingsEnabled"], "0", "RAIDsettingsEnabled disabled while DynamicFPS manages zones")
    assertEqual(state.cvars["graphicsShadowQuality"], "2", "Live shadow quality applied")
    assertEqual(state.cvars["RAIDgraphicsShadowQuality"], "2", "Mirrored RAID shadow quality applied")
    assertEqual(state.cvars["graphicsViewDistance"], "6", "Live view distance applied (0-based 6 == UI 7)")

    -- 1-click Apply Cities to All (must NOT require a second confirmation click!)
    local applyBtn = dfps._uiApplyAllBtn
    local undoBtn = dfps._uiUndoApplyAllBtn
    assertTrue(applyBtn ~= nil and undoBtn ~= nil, "Apply-to-All and Undo buttons exist")
    applyBtn:GetScript("OnClick")(applyBtn)
    assertTrue(applyBtn.lbl:GetText():find("Applied", 1, true) ~= nil, "1-click Apply shows green Applied confirmation")
    assertTrue(undoBtn:IsShown(), "Inline Undo button shown after Apply to All")
    assertTrue(#state.toasts >= 1, "Non-blocking Suite toast fired")

    local allZones = { "OUTDOOR", "CITIES", "DELVES", "DUNGEONS", "RAID", "PVP" }
    for _, zk in ipairs(allZones) do
        local z = env.DynamicFPSDB.zones[zk]
        assertEqual(z.shadowQuality, 2, zk .. " shadowQuality == 2 after 1-click Apply")
        assertEqual(z.particleDensity, 4, zk .. " particleDensity == 4 after 1-click Apply")
        assertEqual(z.viewDistance, 7, zk .. " viewDistance == 7 after 1-click Apply")
        assertEqual(z.spellDensity, "REDUCED", zk .. " spellDensity == REDUCED after 1-click Apply")
    end

    -- Simulate full WoW /reload:
    -- 1. PLAYER_LOGOUT runs RestoreBaselineCVarsOnly() -> fires synchronous CVAR_UPDATE with old baseline values!
    state.now = state.now + 10
    state.fireEvent("PLAYER_LOGOUT")
    assertEqual(state.cvars["graphicsShadowQuality"], "4", "Baseline CVar restored on logout")
    assertEqual(env.DynamicFPSDB.zones.CITIES.shadowQuality, 2, "PLAYER_LOGOUT CVAR_UPDATE did NOT overwrite CITIES shadowQuality")
    assertEqual(env.DynamicFPSDB.zones.CITIES.viewDistance, 7, "PLAYER_LOGOUT CVAR_UPDATE did NOT overwrite CITIES viewDistance")

    -- 2. Save DB to disk snapshot and boot fresh session (ADDON_LOADED + PLAYER_LOGIN + stray CVAR_UPDATE)
    local persistedDB = DeepCopy(env.DynamicFPSDB)
    local env2, dfps2, state2 = BootDynamicFPS(persistedDB, state.cvars, { mapID = 2339 })
    -- Fire stray background CVAR_UPDATE noise with SettingsPanel closed
    state2.now = state2.now + 10
    state2.fireEvent("CVAR_UPDATE", "graphicsShadowQuality", "4")
    state2.fireEvent("CVAR_UPDATE", "graphicsViewDistance", "9")

    for _, zk in ipairs(allZones) do
        local z = env2.DynamicFPSDB.zones[zk]
        assertEqual(z.shadowQuality, 2, "Post-reload " .. zk .. " shadowQuality retained")
        assertEqual(z.particleDensity, 4, "Post-reload " .. zk .. " particleDensity retained")
        assertEqual(z.viewDistance, 7, "Post-reload " .. zk .. " viewDistance retained")
        assertEqual(z.spellDensity, "REDUCED", "Post-reload " .. zk .. " spellDensity retained")
    end
    assertEqual(state2.cvars["graphicsShadowQuality"], "2", "Post-reload live shadow CVar applied from saved CITIES profile")
    assertEqual(state2.cvars["graphicsViewDistance"], "6", "Post-reload live view distance applied from saved CITIES profile")
end)

-- Test 2: 1-step Undo restores all 6 zones to exact pre-Apply values
RunTest("T02_OneStepUndoRestoresPreviousSixZones", function()
    local env, dfps = BootDynamicFPS(nil, nil, { mapID = 2339 })
    env.DynamicFPSDB.zones.OUTDOOR.shadowQuality = 4
    env.DynamicFPSDB.zones.OUTDOOR.viewDistance = 10
    env.DynamicFPSDB.zones.RAID.shadowQuality = 0
    env.DynamicFPSDB.zones.RAID.viewDistance = 4
    env.DynamicFPSDB.zones.CITIES.shadowQuality = 2
    env.DynamicFPSDB.zones.CITIES.viewDistance = 6

    dfps.SelectSubTab("CITIES")
    dfps._uiApplyAllBtn:GetScript("OnClick")(dfps._uiApplyAllBtn)
    assertEqual(env.DynamicFPSDB.zones.OUTDOOR.shadowQuality, 2, "OUTDOOR updated by Apply to All")
    assertEqual(env.DynamicFPSDB.zones.RAID.viewDistance, 6, "RAID updated by Apply to All")
    assertTrue(dfps.HasApplyAllUndo(), "Undo snapshot available")

    dfps._uiUndoApplyAllBtn:GetScript("OnClick")(dfps._uiUndoApplyAllBtn)
    assertEqual(env.DynamicFPSDB.zones.OUTDOOR.shadowQuality, 4, "OUTDOOR shadowQuality restored by Undo")
    assertEqual(env.DynamicFPSDB.zones.OUTDOOR.viewDistance, 10, "OUTDOOR viewDistance restored by Undo")
    assertEqual(env.DynamicFPSDB.zones.RAID.shadowQuality, 0, "RAID shadowQuality restored by Undo")
    assertEqual(env.DynamicFPSDB.zones.RAID.viewDistance, 4, "RAID viewDistance restored by Undo")
    assertEqual(dfps.HasApplyAllUndo(), false, "Undo snapshot cleared after restore")
    assertEqual(dfps._uiUndoApplyAllBtn:IsShown(), false, "Undo button hidden after restore")
end)

-- Test 3: Patch 12.1.7 Flicker & Graphics Check detection, combat safety, and baseline preservation
RunTest("T03_Patch1217FlickerDetectionSafeSwitchAndRestore", function()
    local env, dfps, state = BootDynamicFPS(nil, {
        graphicsQuality       = "7",
        MSAAQuality           = "2",
        ffxAntiAliasingMode   = "0",
        GxApi                 = "D3D11",
        projectedTextures     = "1",
        RAIDprojectedTextures = "1",
    })
    dfps.SelectSubTab("GUARD_QUEUE")
    local st = dfps.GetGraphicsStabilityStatus()
    assertEqual(st.isMultisample, true, "Detected Multisample AA (MSAAQuality=2)")
    assertEqual(st.isDX11, true, "Detected DirectX 11 (GxApi=D3D11)")
    assertEqual(st.hasWarning, true, "Flicker warning active")

    local card = dfps._uiFlickerCard
    assertTrue(card ~= nil, "12.1.7 Flicker & Graphics Check card exists")
    local desc = card.desc:GetText()
    assertTrue(desc:find("Multisample", 1, true) ~= nil, "Plain-English warning mentions Multisample Anti-Aliasing")
    assertTrue(desc:find("DirectX 11", 1, true) ~= nil, "Plain-English warning mentions DirectX 11")
    -- Assert ZERO raw CVar names in UI text
    assertTrue(desc:find("MSAAQuality", 1, true) == nil, "No raw MSAAQuality CVar in UI text")
    assertTrue(desc:find("ffxAntiAliasingMode", 1, true) == nil, "No raw ffxAntiAliasingMode CVar in UI text")
    assertTrue(desc:find("GxApi", 1, true) == nil, "No raw GxApi CVar in UI text")

    -- Combat lockdown safety check
    state.inCombat = true
    local okCombat, reason = dfps.ApplySafeAntiAliasing("IMAGE_BASED")
    assertEqual(okCombat, false, "Refuses AA change during combat")
    assertEqual(reason, "COMBAT", "Returns COMBAT reason during lockdown")
    assertEqual(state.cvars["MSAAQuality"], "2", "MSAA unchanged during combat")

    -- Out-of-combat switch to Image-Based Techniques
    state.inCombat = false
    card.btnAAImage:GetScript("OnClick")(card.btnAAImage)
    assertEqual(state.cvars["MSAAQuality"], "0", "MSAA disabled cleanly")
    assertEqual(state.cvars["ffxAntiAliasingMode"], "4", "Switched to Image-Based Techniques (CMAA 2)")
    assertEqual(env.DynamicFPSDB.savedBaselineCVars["MSAAQuality"], "2", "Original MSAAQuality preserved in baseline snapshot")

    -- Switch to None and move to DirectX 12 -> warning clears
    card.btnAANone:GetScript("OnClick")(card.btnAANone)
    assertEqual(state.cvars["MSAAQuality"], "0", "MSAA remains 0")
    assertEqual(state.cvars["ffxAntiAliasingMode"], "0", "Anti-Aliasing set to None")
    state.cvars["GxApi"] = "D3D12"
    local stClean = dfps.GetGraphicsStabilityStatus()
    assertEqual(stClean.isMultisample, false, "Multisample cleared")
    assertEqual(stClean.isDX11, false, "DirectX 12 recognised")
    assertEqual(stClean.hasWarning, false, "All clear with None AA + DirectX 12")
end)

-- Test 4: 6 zone tabs show summary tooltips with active preset/custom and key settings
RunTest("T04_ZoneTabHoverTooltipsSummary", function()
    local env, dfps, state = BootDynamicFPS(nil, nil, { mapID = 2339 })
    env.DynamicFPSDB.zones.CITIES.shadowQuality = 3
    env.DynamicFPSDB.zones.CITIES.particleDensity = 5
    env.DynamicFPSDB.zones.CITIES.viewDistance = 8
    env.DynamicFPSDB.zones.CITIES.spellDensity = "EVERYTHING"
    env.DynamicFPSDB.activePresets.CITIES = "CUSTOM"

    local btnCities = dfps._uiZoneTabButtons and dfps._uiZoneTabButtons["CITIES"]
    assertTrue(btnCities ~= nil and type(btnCities:GetScript("OnEnter")) == "function", "CITIES tab has OnEnter tooltip")
    btnCities:GetScript("OnEnter")(btnCities)
    local joined = table.concat(state.tooltipLines, "\n")
    assertTrue(joined:find("Profile: Custom", 1, true) ~= nil, "Tooltip shows Custom profile state")
    assertTrue(joined:find("Shadow Quality: High", 1, true) ~= nil, "Tooltip shows Shadow Quality")
    assertTrue(joined:find("Particle Density: Ultra", 1, true) ~= nil, "Tooltip shows Particle Density")
    assertTrue(joined:find("View Distance: 8 / 10", 1, true) ~= nil, "Tooltip shows View Distance")
    assertTrue(joined:find("Spell Density: Everything", 1, true) ~= nil, "Tooltip shows Spell Density")
    assertTrue(joined:find("graphicsShadowQuality", 1, true) == nil, "Zero raw CVar names in zone tab tooltip")
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
