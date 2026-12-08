-- ============================================================================
-- Permanent Headless Lua 5.1 Contract Gate:
--   13-Module Save/Reload Persistence, Cross-Module Schemas & Standalone Parity
--
-- Covers:
--   T01: Full Save & /reload persistence across DynamicSuiteDB + all 13 modules
--        (ADDON_LOADED -> PLAYER_LOGIN -> PLAYER_ENTERING_WORLD -> mutate ->
--        PLAYER_LOGOUT -> SavedVariables snapshot -> fresh reload cycle).
--   T02: Hub UI.GetActiveSurfaceColors() & UI.GetThemeColors() dual-format
--        ([1..4] AND r,g,b,a) under both default Obsidian and Pitch OLED,
--        plus DynamicZoom / DynamicCursor Pitch OLED surface parity.
--   T03: SelectSubTab / SelectTab deep-link safety (dot & colon signatures)
--        across all tabbed modules registered in DynamicSuite.modules.
--   T04: Cross-module DynamicBagsDB.vault.warbandBank.money -> DynamicVault
--        Account Gold total flow (both API and rendered Tab 1 banner).
--   T05: Standalone DynamicMarker boot, /reload persistence, and lockstep
--        version/interface metadata parity with DynamicSuite.toc.
--
-- Pure ASCII Only. Lua 5.1 Compatible.
-- ============================================================================

local TOC_FILES = {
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

local SAVED_VAR_NAMES = {
    "DynamicSuiteDB",
    "DynamicLoadDB",
    "DynamicTalentDB",
    "DynamicPrepDB",
    "DynamicMarkerDB",
    "DynamicCursorDB",
    "DynamicZoomDB",
    "DynamicFPSDB",
    "DynamicGroupDB",
    "DynamicBagsDB",
    "DynamicChatDB",
    "DynamicMailDB",
    "DynamicVaultDB",
    "DynamicDialogueDB",
    "FocusMarkerDB",
}

local TABBED_MODULES = {
    { key = "load",   addon = "DynamicLoad",   tabs = { 2, 1 } },
    { key = "talent", addon = "DynamicTalent", tabs = { 2, 1 } },
    { key = "prep",   addon = "DynamicPrep",   tabs = { 2, 1 } },
    { key = "marker", addon = "DynamicMarker", tabs = { 2, 1 } },
    { key = "cursor", addon = "DynamicCursor", tabs = { 2, 1 } },
    { key = "zoom",   addon = "DynamicZoom",   tabs = { 2, 1 } },
    { key = "fps",    addon = "DynamicFPS",    tabs = { "RAID", "GUARD", 2, 1 } },
    { key = "group",  addon = "DynamicGroup",  tabs = { 2, 1 } },
    { key = "bags",   addon = "DynamicBags",   tabs = { 2, 1 } },
    { key = "chat",   addon = "DynamicChat",   tabs = { 2, 1 } },
    { key = "mail",   addon = "DynamicMail",   tabs = { 2, 1 } },
    { key = "vault",  addon = "DynamicVault",  tabs = { 2, 3, 1 } },
}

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

-- Simulates WoW's SavedVariables serializer: deep copies plain Lua data only.
local function DeepClonePlain(val, seen)
    local tv = type(val)
    if tv == "number" or tv == "string" or tv == "boolean" then
        return val
    end
    if tv ~= "table" then
        return nil
    end
    seen = seen or {}
    if seen[val] then return seen[val] end
    local copy = {}
    seen[val] = copy
    for k, v in pairs(val) do
        local tk = type(k)
        if tk == "string" or tk == "number" or tk == "boolean" then
            local cv = DeepClonePlain(v, seen)
            if cv ~= nil then
                copy[k] = cv
            end
        end
    end
    return copy
end

local function SnapshotSavedVars(env)
    local snap = {}
    for _, svName in ipairs(SAVED_VAR_NAMES) do
        if type(env[svName]) == "table" then
            snap[svName] = DeepClonePlain(env[svName])
        end
    end
    return snap
end

local function ReadTocMeta(path)
    local f, err = io.open(path, "r")
    assertTrue(f ~= nil, "Unable to open TOC file " .. path .. ": " .. tostring(err))
    local meta = {}
    for line in f:lines() do
        local k, v = line:match("^##%s*([%w%-_]+)%s*:%s*(.-)%s*$")
        if k and v then
            meta[k] = v
        end
    end
    f:close()
    return meta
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
    function ag:IsPlaying() return self._playing end
    return ag
end

local function MakeMockWidget(frameType, name, parent, state, inheritsTemplate)
    local w = {
        _type = frameType or "Frame",
        _name = name,
        _parent = parent,
        _hasFont = (frameType ~= "FontString") or (type(inheritsTemplate) == "string" and inheritsTemplate ~= ""),
        _shown = true,
        _alpha = 1.0,
        _scale = 1.0,
        _width = 720,
        _height = 540,
        _level = 10,
        _strata = "MEDIUM",
        _text = "",
        _fontSize = 11,
        _scripts = {},
        _points = {},
        _children = {},
        _regions = {},
        _focused = false,
        _enabled = true,
        _checked = false,
        _vScroll = 0,
        _hScroll = 0,
        _value = 1,
        _min = 0,
        _max = 10,
        _id = 0,
        _events = {},
    }
    if parent and type(parent._children) == "table" and frameType ~= "Texture" and frameType ~= "FontString" then
        parent._children[#parent._children + 1] = w
    elseif parent and type(parent._regions) == "table" and (frameType == "Texture" or frameType == "FontString") then
        parent._regions[#parent._regions + 1] = w
    end

    function w:GetObjectType() return self._type end
    function w:GetName() return self._name end
    function w:GetParent() return self._parent end
    function w:SetParent(p)
        self._parent = p
        if p and type(p._children) == "table" then
            p._children[#p._children + 1] = self
        end
    end
    function w:Show()
        local was = self._shown
        self._shown = true
        if (not was) and self._scripts.OnShow then self._scripts.OnShow(self) end
    end
    function w:Hide()
        local was = self._shown
        self._shown = false
        if was and self._scripts.OnHide then self._scripts.OnHide(self) end
    end
    function w:SetShown(v) if v then self:Show() else self:Hide() end end
    function w:IsShown() return self._shown == true end
    function w:IsVisible()
        local cur = self
        while cur do
            if not cur._shown then return false end
            cur = cur._parent
        end
        return true
    end
    function w:SetSize(wd, ht) self._width = wd or self._width; self._height = ht or self._height end
    function w:SetWidth(wd) self._width = wd or self._width end
    function w:SetHeight(ht) self._height = ht or self._height end
    function w:GetWidth() return self._width end
    function w:GetHeight() return self._height end
    function w:GetSize() return self._width, self._height end
    function w:GetBottom() return 200 end
    function w:GetTop() return 700 end
    function w:GetLeft() return 100 end
    function w:GetRight() return 820 end
    function w:GetCenter() return 460, 450 end
    function w:GetEffectiveScale() return self._scale end
    function w:SetScale(sc) self._scale = sc or 1 end
    function w:GetScale() return self._scale end
    function w:SetAlpha(a) self._alpha = a or 1 end
    function w:GetAlpha() return self._alpha end
    function w:SetIgnoreParentAlpha() end
    function w:SetIgnoreParentScale() end
    function w:SetID(id) self._id = id or 0 end
    function w:GetID() return self._id or 0 end
    function w:SetPoint(...) self._points[#self._points + 1] = { ... } end
    function w:GetNumPoints() return #self._points end
    function w:GetPoint(idx)
        local p = self._points[idx or 1]
        if not p then return nil end
        return unpack(p)
    end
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
    function w:SetMinResize() end
    function w:SetMaxResize() end
    function w:SetUserPlaced() end
    function w:EnableMouse() end
    function w:EnableMouseWheel() end
    function w:EnableKeyboard() end
    function w:SetPropagateKeyboardInput() end
    function w:SetClipsChildren() end
    function w:SetHitRectInsets() end
    function w:RegisterForDrag() end
    function w:RegisterForClicks() end
    function w:SetPassThroughButtons() end
    function w:SetAttribute() end
    function w:GetAttribute() return nil end
    function w:SetBackdrop(bd) self._backdrop = bd end
    function w:GetBackdrop() return self._backdrop end
    function w:SetBackdropColor(r, g, b, a)
        if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
            state.nilColorErrors[#state.nilColorErrors + 1] = string.format(
                "[%s] SetBackdropColor(%s, %s, %s, %s) on %s",
                tostring(state.currentModule), tostring(r), tostring(g), tostring(b), tostring(a), tostring(self._name or self._type)
            )
            error(state.nilColorErrors[#state.nilColorErrors], 2)
        end
        self._bgColor = { r, g, b, a }
    end
    function w:SetBackdropBorderColor(r, g, b, a)
        if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
            state.nilColorErrors[#state.nilColorErrors + 1] = string.format(
                "[%s] SetBackdropBorderColor(%s, %s, %s, %s) on %s",
                tostring(state.currentModule), tostring(r), tostring(g), tostring(b), tostring(a), tostring(self._name or self._type)
            )
            error(state.nilColorErrors[#state.nilColorErrors], 2)
        end
        self._bdrColor = { r, g, b, a }
    end
    function w:SetTexture(t) self._texture = t end
    function w:GetTexture() return self._texture end
    function w:SetAtlas(a) self._atlas = a end
    function w:SetColorTexture(r, g, b, a) self._colorTex = { r, g, b, a } end
    function w:SetVertexColor(r, g, b, a) self._vertexColor = { r, g, b, a } end
    function w:SetDesaturated() end
    function w:SetTexCoord() end
    function w:SetRotation() end
    function w:SetSnapToPixelGrid() end
    function w:SetTexelSnappingBias() end
    function w:SetBlendMode() end
    function w:SetDrawLayer() end
    function w:SetGradient() end
    function w:SetMask() end
    function w:AddMaskTexture() end
    function w:SetText(t)
        self._text = tostring(t or "")
        if self._type == "EditBox" and self._scripts.OnTextChanged then
            self._scripts.OnTextChanged(self, false)
        end
    end
    function w:GetText() return self._text end
    function w:SetFormattedText(fmt, ...) self:SetText(string.format(fmt, ...)) end
    function w:GetStringWidth() return #self._text * 6 end
    function w:GetStringHeight() return 14 end
    function w:SetTextColor(r, g, b, a) self._textColor = { r, g, b, a } end
    function w:GetTextColor() return 1, 1, 1, 1 end
    function w:SetShadowOffset() end
    function w:SetShadowColor() end
    function w:SetJustifyH() end
    function w:SetJustifyV() end
    function w:SetWordWrap() end
    function w:SetNonSpaceWrap() end
    function w:SetMaxLines() end
    function w:SetSpacing() end
    function w:SetFont(p, sz, fl) self._hasFont = true; self._fontPath = p; self._fontSize = sz or 11; self._fontFlags = fl or ""; return true end
    function w:GetFont() return self._fontPath or "Fonts\\FRIZQT__.TTF", self._fontSize or 11, self._fontFlags or "" end
    function w:SetFontObject() end
    function w:SetNormalFontObject() end
    function w:SetHighlightFontObject() end
    function w:SetNormalTexture() end
    function w:SetPushedTexture() end
    function w:SetHighlightTexture() end
    function w:SetCheckedTexture() end
    function w:SetDisabledTexture() end
    function w:SetAutoFocus() end
    function w:SetMultiLine() end
    function w:SetNumeric() end
    function w:SetMaxLetters() end
    function w:SetTextInsets() end
    function w:SetFocus() self._focused = true end
    function w:ClearFocus() self._focused = false end
    function w:HasFocus() return self._focused == true end
    function w:HighlightText() end
    function w:SetCursorPosition() end
    function w:Insert(s) self._text = self._text .. tostring(s or "") end
    function w:Enable() self._enabled = true end
    function w:Disable() self._enabled = false end
    function w:SetEnabled(v) self._enabled = (v == true) end
    function w:IsEnabled() return self._enabled end
    function w:SetChecked(v) self._checked = (v == true) end
    function w:GetChecked() return self._checked == true end
    function w:IsMouseOver() return false end
    function w:Raise() end
    function w:Lower() end
    function w:SetOrientation() end
    function w:SetMinMaxValues(mn, mx) self._min = mn or 0; self._max = mx or 1 end
    function w:GetMinMaxValues() return self._min, self._max end
    function w:SetValue(v) self._value = v or 0 end
    function w:GetValue() return self._value or 0 end
    function w:SetValueStep() end
    function w:SetObeyStepOnDrag() end
    function w:SetStatusBarTexture() end
    function w:SetStatusBarColor() end
    function w:SetThumbTexture() end
    function w:SetScrollChild(c)
        self._scrollChild = c
        if c and c._parent ~= self then c:SetParent(self) end
    end
    function w:GetScrollChild() return self._scrollChild end
    function w:UpdateScrollChildRect() end
    function w:SetVerticalScroll(v) self._vScroll = v or 0 end
    function w:GetVerticalScroll() return self._vScroll or 0 end
    function w:GetVerticalScrollRange() return 200 end
    function w:SetHorizontalScroll(v) self._hScroll = v or 0 end
    function w:GetHorizontalScroll() return self._hScroll or 0 end
    function w:AddMessage() end
    function w:Clear() end
    function w:SetFading() end
    function w:SetTimeVisible() end
    function w:SetInsertMode() end
    function w:SetHyperlinksEnabled() end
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
    function w:CreateMaskTexture(nm) return MakeMockWidget("MaskTexture", nm, self, state) end
    function w:CreateFontString(nm, _, tmpl) return MakeMockWidget("FontString", nm, self, state, tmpl) end
    function w:CreateAnimationGroup() return MakeAnimGroup() end
    function w:GetChildren() return unpack(self._children) end
    function w:GetRegions() return unpack(self._regions) end
    return w
end

local function CreateBaseEnv(opts)
    opts = opts or {}
    local state = {
        currentModule = "BOOT",
        nilColorErrors = {},
        eventFrames = {},
        cvars = {
            graphicsShadowQuality = "3",
            graphicsLiquidDetail = "2",
            graphicsParticleDensity = "4",
            graphicsSSAO = "2",
            graphicsDepthEffects = "2",
            graphicsComputeEffects = "2",
            graphicsOutlineMode = "2",
            graphicsTextureResolution = "2",
            graphicsViewDistance = "7",
            graphicsEnvironmentDetail = "7",
            graphicsGroundClutter = "7",
            graphicsProjectedTextures = "1",
            RAIDsettingsEnabled = "1",
            cameraDistanceMaxZoomFactor = "2.6",
            cameraZoomSpeed = "35",
        },
    }

    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env

    if type(opts.savedVars) == "table" then
        for _, svName in ipairs(SAVED_VAR_NAMES) do
            if type(opts.savedVars[svName]) == "table" then
                env[svName] = DeepClonePlain(opts.savedVars[svName])
            end
        end
    end

    env.UIParent = MakeMockWidget("Frame", "UIParent", nil, state)
    env.WorldFrame = MakeMockWidget("Frame", "WorldFrame", nil, state)
    env.UISpecialFrames = {}
    env.StaticPopupDialogs = {}
    env.SlashCmdList = {}
    env.CHAT_FRAMES = { "ChatFrame1" }
    env.ChatFrame1 = MakeMockWidget("ScrollingMessageFrame", "ChatFrame1", env.UIParent, state)
    env.ChatFrame1EditBox = MakeMockWidget("EditBox", "ChatFrame1EditBox", env.UIParent, state)
    env.DEFAULT_CHAT_FRAME = env.ChatFrame1
    env.GameTooltip = MakeMockWidget("GameTooltip", "GameTooltip", env.UIParent, state)
    env.GameTooltip.SetOwner = function() end
    env.GameTooltip.ClearLines = function() end
    env.GameTooltip.AddLine = function() end
    env.GameTooltip.AddDoubleLine = function() end
    env.GameTooltip.SetHyperlink = function() end
    env.GameTooltip.SetInventoryItem = function() end
    env.GameTooltip.SetBagItem = function() end
    env.GameTooltip.NumLines = function() return 0 end

    env.PlayerSpellsFrame = MakeMockWidget("Frame", "PlayerSpellsFrame", env.UIParent, state)
    env.PlayerSpellsFrame.TalentsFrame = MakeMockWidget("Frame", "PlayerSpellsTalentsFrame", env.PlayerSpellsFrame, state)
    env.Minimap = MakeMockWidget("Frame", "Minimap", env.UIParent, state)
    env.MainMenuBar = MakeMockWidget("Frame", "MainMenuBar", env.UIParent, state)
    env.LFGListFrame = MakeMockWidget("Frame", "LFGListFrame", env.UIParent, state)
    env.MailFrame = MakeMockWidget("Frame", "MailFrame", env.UIParent, state)
    env.WeeklyRewardsFrame = MakeMockWidget("Frame", "WeeklyRewardsFrame", env.UIParent, state)
    env.QuestFrame = MakeMockWidget("Frame", "QuestFrame", env.UIParent, state)
    env.GossipFrame = MakeMockWidget("Frame", "GossipFrame", env.UIParent, state)

    env.CreateFrame = function(ft, nm, parent, tmpl)
        local f = MakeMockWidget(ft, nm, parent, state, tmpl)
        if nm and nm ~= "" then env[nm] = f end
        return f
    end
    env.hooksecurefunc = function() end
    env.CreateColor = function(r, g, b, a)
        return {
            r = r or 1, g = g or 1, b = b or 1, a = a or 1,
            GetRGB = function(s) return s.r, s.g, s.b end,
            GetRGBA = function(s) return s.r, s.g, s.b, s.a end,
        }
    end
    env.RAID_CLASS_COLORS = {
        PALADIN = { r = 0.96, g = 0.55, b = 0.73, colorStr = "fff48cba" },
    }
    env.InCombatLockdown = function() return false end
    env.UnitAffectingCombat = function() return false end
    env.UnitClass = function() return "Paladin", "PALADIN", 2 end
    env.UnitName = function() return "Dentee" end
    env.UnitFullName = function() return "Dentee", "Frostmourne" end
    env.UnitGUID = function() return "Player-3725-00000001" end
    env.UnitLevel = function() return 90 end
    env.UnitFactionGroup = function() return "Alliance", "Alliance" end
    env.UnitRace = function() return "Human", "Human" end
    env.UnitExists = function() return false end
    env.UnitIsPlayer = function() return true end
    env.UnitIsDeadOrGhost = function() return false end
    env.UnitHealth = function() return 100 end
    env.UnitHealthMax = function() return 100 end
    env.GetRealmName = function() return "Frostmourne" end
    env.GetNormalizedRealmName = function() return "Frostmourne" end
    env.GetSpecialization = function() return 1 end
    env.GetSpecializationInfo = function() return 70, "Retribution", "", 135873, "DAMAGER" end
    env.GetNumSpecializations = function() return 3 end
    env.GetMoney = function() return 50000000 end
    env.GetTime = function() return 1000 end
    env.time = os.time
    env.date = os.date
    env.GetFramerate = function() return 120 end
    env.GetNetStats = function() return 0, 0, 20, 22 end
    env.GetCursorPosition = function() return 400, 400 end
    env.GetScreenWidth = function() return 1920 end
    env.GetScreenHeight = function() return 1080 end
    env.GetPhysicalScreenSize = function() return 1920, 1080 end
    env.IsMouseButtonDown = function() return false end
    env.IsShiftKeyDown = function() return false end
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.IsInInstance = function() return false, "none" end
    env.IsInGroup = function() return false end
    env.IsInRaid = function() return false end
    env.IsResting = function() return true end
    env.IsMounted = function() return false end
    env.GetInstanceInfo = function() return "Silvermoon", "none", 0, "", 0, 0, false, 0 end
    env.GetZoneText = function() return "Silvermoon City" end
    env.GetRealZoneText = function() return "Silvermoon City" end
    env.GetSubZoneText = function() return "Bazaar" end
    env.GetBuildInfo = function() return "12.1.5", "60000", "Dec 8 2026", 120105 end
    env.GetCVar = function(k) return state.cvars[k] or "1" end
    env.GetCVarBool = function(k) local v = state.cvars[k]; return v == "1" or v == true end
    env.SetCVar = function(k, v) state.cvars[k] = tostring(v) end
    env.C_CVar = {
        GetCVar = env.GetCVar,
        GetCVarBool = env.GetCVarBool,
        SetCVar = env.SetCVar,
    }
    env.GetBindingKey = function() return nil end
    env.PlaySound = function() end
    env.PlaySoundFile = function() end
    env.ReloadUI = function() end
    env.issecretvalue = function() return false end
    env.canaccessvalue = function() return true end
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
    env.tinsert = table.insert
    env.tremove = table.remove
    env.format = string.format
    env.strfind = string.find
    env.strlower = string.lower
    env.strupper = string.upper
    env.strsub = string.sub
    env.gsub = string.gsub
    env.strlen = string.len
    env.CopyTable = DeepClonePlain
    env.strtrim = function(s) return tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "") end
    if not string.trim then
        string.trim = env.strtrim
    end
    env.strsplit = function(sep, str)
        local out = {}
        for part in tostring(str or ""):gmatch("([^" .. sep .. "]+)") do
            out[#out + 1] = part
        end
        return unpack(out)
    end
    env.BreakUpLargeNumbers = function(n) return tostring(n or 0) end
    env.GetCoinTextureString = function(c) return tostring(math.floor((c or 0) / 10000)) .. "g" end
    env.SecondsToTime = function(s) return tostring(s or 0) .. "s" end
    env.GetAverageItemLevel = function() return 680, 680, 680 end
    env.GetInventoryItemDurability = function() return 100, 100 end
    env.GetInventoryItemLink = function() return nil end
    env.GetInventoryItemID = function() return nil end
    env.GetNumGroupMembers = function() return 0 end
    env.GetNumSubgroupMembers = function() return 0 end
    env.GetInboxNumItems = function() return 0, 0 end
    env.GetLocale = function() return "enUS" end
    env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    env.GameFontNormal = MakeMockWidget("FontString", "GameFontNormal", nil, state)
    env.GameFontHighlight = MakeMockWidget("FontString", "GameFontHighlight", nil, state)
    env.GameFontHighlightSmall = MakeMockWidget("FontString", "GameFontHighlightSmall", nil, state)
    env.GameFontNormalSmall = MakeMockWidget("FontString", "GameFontNormalSmall", nil, state)
    env.GameFontNormalLarge = MakeMockWidget("FontString", "GameFontNormalLarge", nil, state)
    env.ChatFontNormal = MakeMockWidget("FontString", "ChatFontNormal", nil, state)
    env.SOUNDKIT = {
        IG_MAINMENU_OPTION_CHECKBOX_ON = 856,
        IG_MAINMENU_OPTION_CHECKBOX_OFF = 857,
        IG_MAINMENU_OPEN = 850,
        IG_MAINMENU_CLOSE = 851,
        RAID_WARNING = 8959,
    }
    env.Enum = {
        BankType = { Character = 0, Account = 2 },
        BagIndex = { Backpack = 0, ReagentBag = 5 },
        WeeklyRewardChestThresholdType = { Raid = 3, Activities = 1, World = 6 },
        ItemQuality = { Poor = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5 },
    }
    env.C_Timer = {
        After = function() end,
        NewTicker = function() return { Cancel = function() end } end,
        NewTimer = function() return { Cancel = function() end } end,
    }

    local loadedAddons = opts.loadedAddons or { DynamicSuite = true }
    local tocVersion = opts.tocVersion or "2.12.0"
    env.C_AddOns = {
        GetAddOnMetadata = function(addonName, field)
            if field == "Version" then return tocVersion end
            return nil
        end,
        IsAddOnLoaded = function(addonName)
            return loadedAddons[addonName] == true
        end,
        GetNumAddOns = function() return 1 end,
        GetAddOnInfo = function()
            local nm = opts.primaryAddon or "DynamicSuite"
            return nm, nm, "Addon", true, nil, "INSECURE", false
        end,
        GetAddOnEnableState = function(addonName)
            return loadedAddons[addonName] and 2 or 0
        end,
        EnableAddOn = function() end,
        DisableAddOn = function() end,
        LoadAddOn = function() return true end,
        GetAddOnDependencies = function() return nil end,
        GetAddOnOptionalDependencies = function() return nil end,
    }
    env.IsAddOnLoaded = env.C_AddOns.IsAddOnLoaded

    env.C_ClassTalents = {
        GetActiveConfigID = function() return 101 end,
        GetActiveHeroTalentSpec = function() return nil end,
        GetHeroTalentSpecsForClassSpec = function() return {} end,
        GetLastSelectedSavedConfigID = function() return 101 end,
        GetConfigIDsBySpecID = function() return {} end,
    }
    env.C_Traits = {
        GenerateImportString = function() return "" end,
        GetConfigInfo = function() return { ID = 101, name = "Live", treeIDs = { 1 } } end,
    }
    env.C_ChallengeMode = {
        GetMapTable = function() return { 501, 502 } end,
        GetMapUIInfo = function(id) return "Dungeon " .. tostring(id), id, 1800, 123456 end,
        GetOverallDungeonScore = function() return 2500 end,
        GetActiveKeystoneInfo = function() return 0, {}, false end,
    }
    env.C_Map = { GetBestMapForUnit = function() return 0 end, GetMapInfo = function() return { name = "Silvermoon" } end }
    env.C_Container = {
        GetContainerNumSlots = function() return 0 end,
        GetContainerNumFreeSlots = function() return 0, 0 end,
        GetContainerItemInfo = function() return nil end,
        GetContainerItemLink = function() return nil end,
    }
    env.C_Bank = {
        FetchDepositedMoney = function() return 0 end,
        FetchPurchasedBankTabData = function() return {} end,
        CanViewBank = function() return false end,
    }
    env.C_CurrencyInfo = {
        GetCurrencyInfo = function() return nil end,
        GetCurrencyListSize = function() return 0 end,
    }
    env.C_WeeklyRewards = {
        GetActivities = function() return {} end,
        HasAvailableRewards = function() return false end,
        CanClaimRewards = function() return false end,
    }
    env.C_Item = {
        GetItemInfo = function() return nil end,
        GetItemInfoInstant = function() return nil end,
        GetItemCount = function() return 0 end,
        GetItemIconByID = function() return 134400 end,
    }
    env.C_Spell = {
        GetSpellInfo = function() return nil end,
        GetSpellTexture = function() return 134400 end,
        IsSpellUsable = function() return false end,
    }
    env.C_UnitAuras = {
        GetBuffDataByIndex = function() return nil end,
        GetAuraDataByIndex = function() return nil end,
    }
    env.C_EquipmentSet = {
        GetEquipmentSetIDs = function() return {} end,
    }
    env.C_DateAndTime = {
        GetCurrentCalendarTime = function() return { year = 2026, month = 12, monthDay = 8, weekday = 3, hour = 18, minute = 0 } end,
    }
    env.C_GossipInfo = {
        GetOptions = function() return {} end,
        GetAvailableQuests = function() return {} end,
        GetActiveQuests = function() return {} end,
        GetText = function() return "" end,
    }
    env.C_QuestLog = {
        GetNumQuestLogEntries = function() return 0, 0 end,
        GetInfo = function() return nil end,
    }
    env.C_LFGList = {
        GetActiveEntryInfo = function() return nil end,
        GetSearchResults = function() return 0, {} end,
        GetApplications = function() return {} end,
    }
    env.C_MythicPlus = {
        GetOwnedKeystoneChallengeMapID = function() return nil end,
        GetOwnedKeystoneLevel = function() return nil end,
        GetSeasonBestAffixScoreInfoForMap = function() return nil end,
        GetRunHistory = function() return {} end,
    }
    env.C_ChatInfo = {
        RegisterAddonMessagePrefix = function() return true end,
    }
    env.C_Sound = {}
    env.C_Texture = { GetAtlasInfo = function() return nil end }
    env.C_SettingsUtil = {}
    env.Settings = {
        RegisterCanvasLayoutCategory = function() return { GetID = function() return 1 end } end,
        RegisterAddOnCategory = function() end,
    }

    local function fireEvent(ev, ...)
        state.currentModule = ev
        local list = {}
        for f in pairs(state.eventFrames[ev] or {}) do
            list[#list + 1] = f
        end
        for _, f in ipairs(list) do
            if f._scripts.OnEvent then
                f._scripts.OnEvent(f, ev, ...)
            end
        end
    end

    return env, state, fireEvent
end

local function BootFullSuite(savedVarsSnapshot)
    local env, state, fireEvent = CreateBaseEnv({
        savedVars = savedVarsSnapshot,
        loadedAddons = { DynamicSuite = true },
        primaryAddon = "DynamicSuite",
        tocVersion = "2.12.0",
    })
    local addonTable = {}
    for _, path in ipairs(TOC_FILES) do
        state.currentModule = path
        local chunk, err = loadfile(path)
        assertTrue(chunk ~= nil, "Failed to load " .. path .. ": " .. tostring(err))
        setfenv(chunk, env)
        chunk("DynamicSuite", addonTable)
    end
    fireEvent("ADDON_LOADED", "DynamicSuite")
    fireEvent("PLAYER_LOGIN")
    fireEvent("PLAYER_ENTERING_WORLD", true, false)
    return env, addonTable, state, fireEvent
end

local function BootStandaloneDynamicMarker(savedVarsSnapshot, tocVersion)
    local env, state, fireEvent = CreateBaseEnv({
        savedVars = savedVarsSnapshot,
        loadedAddons = { DynamicMarker = true, DynamicSuite = false },
        primaryAddon = "DynamicMarker",
        tocVersion = tocVersion or "2.12.0",
    })
    local addonTable = {}
    local chunk, err = loadfile("DynamicSuite/Modules/DynamicMarker.lua")
    assertTrue(chunk ~= nil, "Failed to load standalone DynamicMarker.lua: " .. tostring(err))
    setfenv(chunk, env)
    chunk("DynamicMarker", addonTable)
    fireEvent("ADDON_LOADED", "DynamicMarker")
    fireEvent("PLAYER_LOGIN")
    fireEvent("PLAYER_ENTERING_WORLD", true, false)
    return env, addonTable, state, fireEvent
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

local function AssertDualColor(c, label)
    assertTrue(type(c) == "table", label .. " is table")
    assertTrue(type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number" and type(c[4]) == "number",
        label .. " has numeric [1..4]")
    assertTrue(type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number" and type(c.a) == "number",
        label .. " has numeric r/g/b/a")
    assertEqual(c[1], c.r, label .. " [1] == r")
    assertEqual(c[2], c.g, label .. " [2] == g")
    assertEqual(c[3], c.b, label .. " [3] == b")
    assertEqual(c[4], c.a, label .. " [4] == a")
end

-- ============================================================================
-- T01: 13-Module + Hub Save & /reload Persistence Contract
-- ============================================================================
RunTest("T01_SaveAndReloadPersistenceAll13Modules", function()
    local env1, _, state1, fire1 = BootFullSuite(nil)

    -- Mutate representative user settings across DynamicSuiteDB + all 13 modules
    -- 0. DynamicSuiteDB
    env1.DynamicSuiteDB.global.surfaceTheme = "PITCH_OLED"
    env1.DynamicSuiteDB.global.windowAlpha = 0.88

    -- 1. DynamicLoad
    env1.DynamicLoadDB.autoSwitch = false
    env1.DynamicLoadDB.toastDuration = 18
    env1.DynamicLoadDB.lockedAddons = env1.DynamicLoadDB.lockedAddons or {}
    env1.DynamicLoadDB.lockedAddons["ContractTestAddon"] = true

    -- 2. DynamicTalent
    env1.DynamicTalentDB.prioritiseCurrentZone = true
    env1.DynamicTalentDB.rightClickHeroSwap = false
    env1.DynamicTalentDB.talentBackdropDimmer = 55
    env1.DynamicTalentDB.talentStringLibrary = env1.DynamicTalentDB.talentStringLibrary or {}
    env1.DynamicTalentDB.talentStringLibrary["70"] = {
        { id = "contract_1", name = "Contract Raid Build", group = "Raid", importString = "TEST_IMPORT_STR" },
    }

    -- 3. DynamicPrep
    env1.DynamicPrepDB.cutsceneSkipMode = "SKIP_ALL"
    env1.DynamicPrepDB.pullTimer = 15
    env1.DynamicPrepDB.barCompactMode = true

    -- 4. DynamicMarker
    env1.DynamicMarkerDB.focusIcon = 4
    env1.DynamicMarkerDB.targetBarZones.RAIDS = true
    env1.DynamicMarkerDB.flareBarScale = 1.25

    -- 5. DynamicCursor
    env1.DynamicCursorDB.ringRadius = 42
    env1.DynamicCursorDB.crosshairEnabled = true
    env1.DynamicCursorDB.crosshairShowDot = true
    env1.DynamicCursorDB.crosshairShowCircle = true
    env1.DynamicCursorDB.trailEnabled = true

    -- 6. DynamicZoom
    env1.DynamicZoomDB.maxZoomYards = 32
    env1.DynamicZoomDB.zoomOutdoor = 27
    env1.DynamicZoomDB.indoorRule = "25"
    env1.DynamicZoomDB.scrollSpeed = 42
    env1.DynamicZoomDB.npcDialogZoom = true

    -- 7. DynamicFPS
    env1.DynamicFPSDB.zones.RAID.shadowQuality = 2
    env1.DynamicFPSDB.zones.RAID.textureResolution = 1
    env1.DynamicFPSDB.zones.RAID.viewDistance = 7
    env1.DynamicFPSDB.activePresets.RAID = "CUSTOM"

    -- 8. DynamicGroup
    env1.DynamicGroupDB.minLeaderScore = 2500
    env1.DynamicGroupDB.whisperKeywords = "inv, boost, 456"
    env1.DynamicGroupDB.enabledRegions.OCE = false

    -- 9. DynamicBags
    env1.DynamicBagsDB.viewMode = "GRID"
    env1.DynamicBagsDB.bagColumns = 10
    env1.DynamicBagsDB.splitHousingDecor = false
    env1.DynamicBagsDB.badges.upgradeTrack = false

    -- 10. DynamicChat
    env1.DynamicChatDB.chatFontSize = 15
    env1.DynamicChatDB.editBoxPosition = "TOP"
    env1.DynamicChatDB.chatFramePos.width = 512
    env1.DynamicChatDB.chatFramePos.height = 260

    -- 11. DynamicMail
    env1.DynamicMailDB.deleteEmptyBlizzardNotices = false
    env1.DynamicMailDB.keepFreeBagSlots = 3
    env1.DynamicMailDB.lastRecipient = "Bankalt-Frostmourne"

    -- 12. DynamicVault
    env1.DynamicVaultDB.minLevelFilter = 75
    env1.DynamicVaultDB.sortMode = "ILVL"
    env1.DynamicVaultDB.filterMaxLevelOnly = true

    -- 13. DynamicDialogue
    env1.DynamicDialogueDB.hideInCombat = true
    env1.DynamicDialogueDB.fontSize = 16
    env1.DynamicDialogueDB.playCompleteChime = false

    -- Fire PLAYER_LOGOUT before snapshotting (catches logout-time clobber bugs)
    fire1("PLAYER_LOGOUT")
    assertEqual(#state1.nilColorErrors, 0, "Session 1 had 0 nil color errors")

    local snapshot = SnapshotSavedVars(env1)

    -- Session 2: Simulate full /reload (fresh environment + reload all 15 Lua files)
    local env2, _, state2 = BootFullSuite(snapshot)
    assertEqual(#state2.nilColorErrors, 0, "Session 2 had 0 nil color errors")

    -- Assert DynamicSuiteDB survived
    assertEqual(env2.DynamicSuiteDB.global.surfaceTheme, "PITCH_OLED", "DynamicSuiteDB.global.surfaceTheme persisted")
    assertEqual(env2.DynamicSuiteDB.global.windowAlpha, 0.88, "DynamicSuiteDB.global.windowAlpha persisted")

    -- Assert all 13 modules survived intact
    assertEqual(env2.DynamicLoadDB.autoSwitch, false, "DynamicLoadDB.autoSwitch persisted")
    assertEqual(env2.DynamicLoadDB.toastDuration, 18, "DynamicLoadDB.toastDuration persisted")
    assertEqual(env2.DynamicLoadDB.lockedAddons["ContractTestAddon"], true, "DynamicLoadDB.lockedAddons persisted")

    assertEqual(env2.DynamicTalentDB.prioritiseCurrentZone, true, "DynamicTalentDB.prioritiseCurrentZone persisted")
    assertEqual(env2.DynamicTalentDB.rightClickHeroSwap, false, "DynamicTalentDB.rightClickHeroSwap persisted")
    assertEqual(env2.DynamicTalentDB.talentBackdropDimmer, 55, "DynamicTalentDB.talentBackdropDimmer persisted")
    assertTrue(type(env2.DynamicTalentDB.talentStringLibrary["70"]) == "table" and env2.DynamicTalentDB.talentStringLibrary["70"][1].name == "Contract Raid Build",
        "DynamicTalentDB.talentStringLibrary persisted")

    assertEqual(env2.DynamicPrepDB.cutsceneSkipMode, "SKIP_ALL", "DynamicPrepDB.cutsceneSkipMode persisted")
    assertEqual(env2.DynamicPrepDB.pullTimer, 15, "DynamicPrepDB.pullTimer persisted")
    assertEqual(env2.DynamicPrepDB.barCompactMode, true, "DynamicPrepDB.barCompactMode persisted")

    assertEqual(env2.DynamicMarkerDB.focusIcon, 4, "DynamicMarkerDB.focusIcon persisted")
    assertEqual(env2.DynamicMarkerDB.targetBarZones.RAIDS, true, "DynamicMarkerDB.targetBarZones.RAIDS persisted")
    assertEqual(env2.DynamicMarkerDB.flareBarScale, 1.25, "DynamicMarkerDB.flareBarScale persisted")

    assertEqual(env2.DynamicCursorDB.ringRadius, 42, "DynamicCursorDB.ringRadius persisted")
    assertEqual(env2.DynamicCursorDB.crosshairEnabled, true, "DynamicCursorDB.crosshairEnabled persisted")
    assertEqual(env2.DynamicCursorDB.crosshairShowDot, true, "DynamicCursorDB.crosshairShowDot persisted")
    assertEqual(env2.DynamicCursorDB.crosshairShowCircle, true, "DynamicCursorDB.crosshairShowCircle persisted")
    assertEqual(env2.DynamicCursorDB.trailEnabled, true, "DynamicCursorDB.trailEnabled persisted")

    assertEqual(env2.DynamicZoomDB.maxZoomYards, 32, "DynamicZoomDB.maxZoomYards persisted")
    assertEqual(env2.DynamicZoomDB.zoomOutdoor, 27, "DynamicZoomDB.zoomOutdoor persisted")
    assertEqual(env2.DynamicZoomDB.indoorRule, "25", "DynamicZoomDB.indoorRule persisted")
    assertEqual(env2.DynamicZoomDB.scrollSpeed, 42, "DynamicZoomDB.scrollSpeed persisted")
    assertEqual(env2.DynamicZoomDB.npcDialogZoom, true, "DynamicZoomDB.npcDialogZoom persisted")

    assertEqual(env2.DynamicFPSDB.zones.RAID.shadowQuality, 2, "DynamicFPSDB.zones.RAID.shadowQuality persisted")
    assertEqual(env2.DynamicFPSDB.zones.RAID.textureResolution, 1, "DynamicFPSDB.zones.RAID.textureResolution persisted")
    assertEqual(env2.DynamicFPSDB.zones.RAID.viewDistance, 7, "DynamicFPSDB.zones.RAID.viewDistance persisted")
    assertEqual(env2.DynamicFPSDB.activePresets.RAID, "CUSTOM", "DynamicFPSDB.activePresets.RAID persisted")

    assertEqual(env2.DynamicGroupDB.minLeaderScore, 2500, "DynamicGroupDB.minLeaderScore persisted")
    assertEqual(env2.DynamicGroupDB.whisperKeywords, "inv, boost, 456", "DynamicGroupDB.whisperKeywords persisted")
    assertEqual(env2.DynamicGroupDB.enabledRegions.OCE, false, "DynamicGroupDB.enabledRegions.OCE persisted")

    assertEqual(env2.DynamicBagsDB.viewMode, "GRID", "DynamicBagsDB.viewMode persisted")
    assertEqual(env2.DynamicBagsDB.bagColumns, 10, "DynamicBagsDB.bagColumns persisted")
    assertEqual(env2.DynamicBagsDB.splitHousingDecor, false, "DynamicBagsDB.splitHousingDecor persisted")
    assertEqual(env2.DynamicBagsDB.badges.upgradeTrack, false, "DynamicBagsDB.badges.upgradeTrack persisted")

    assertEqual(env2.DynamicChatDB.chatFontSize, 15, "DynamicChatDB.chatFontSize persisted")
    assertEqual(env2.DynamicChatDB.editBoxPosition, "TOP", "DynamicChatDB.editBoxPosition persisted")
    assertEqual(env2.DynamicChatDB.chatFramePos.width, 512, "DynamicChatDB.chatFramePos.width persisted")
    assertEqual(env2.DynamicChatDB.chatFramePos.height, 260, "DynamicChatDB.chatFramePos.height persisted")

    assertEqual(env2.DynamicMailDB.deleteEmptyBlizzardNotices, false, "DynamicMailDB.deleteEmptyBlizzardNotices persisted")
    assertEqual(env2.DynamicMailDB.keepFreeBagSlots, 3, "DynamicMailDB.keepFreeBagSlots persisted")
    assertEqual(env2.DynamicMailDB.lastRecipient, "Bankalt-Frostmourne", "DynamicMailDB.lastRecipient persisted")

    assertEqual(env2.DynamicVaultDB.minLevelFilter, 75, "DynamicVaultDB.minLevelFilter persisted (not clobbered by 80->90 migration)")
    assertEqual(env2.DynamicVaultDB.sortMode, "ILVL", "DynamicVaultDB.sortMode persisted")
    assertEqual(env2.DynamicVaultDB.filterMaxLevelOnly, true, "DynamicVaultDB.filterMaxLevelOnly persisted")

    assertEqual(env2.DynamicDialogueDB.hideInCombat, true, "DynamicDialogueDB.hideInCombat persisted (not clobbered by v2 migration)")
    assertEqual(env2.DynamicDialogueDB.fontSize, 16, "DynamicDialogueDB.fontSize persisted")
    assertEqual(env2.DynamicDialogueDB.playCompleteChime, false, "DynamicDialogueDB.playCompleteChime persisted")
end)

-- ============================================================================
-- T02: Hub Surface & Theme Dual-Format Contract (Obsidian Default & Pitch OLED)
-- ============================================================================
RunTest("T02_HubSurfaceAndThemeDualFormatContract", function()
    local env, _, state = BootFullSuite(nil)
    local ui = env.DynamicSuite and env.DynamicSuite.UI
    assertTrue(ui ~= nil, "DynamicSuite.UI exists")
    assertTrue(type(ui.GetActiveSurfaceColors) == "function", "GetActiveSurfaceColors exists")
    assertTrue(type(ui.GetThemeColors) == "function", "GetThemeColors exists")

    local surfaceKeys = { "bg", "panel", "header", "rail", "card", "cell", "bevel", "border" }
    for _, preset in ipairs({ "MIDNIGHT_BLACK", "PITCH_OLED" }) do
        env.DynamicSuiteDB.global.surfaceTheme = preset
        if ui.RefreshPaletteCache then ui.RefreshPaletteCache() end

        local surf = ui.GetActiveSurfaceColors()
        local theme = ui.GetThemeColors()
        for _, k in ipairs(surfaceKeys) do
            AssertDualColor(surf[k], preset .. ".GetActiveSurfaceColors." .. k)
            AssertDualColor(theme[k], preset .. ".GetThemeColors." .. k)
        end
        AssertDualColor(theme.accent, preset .. ".GetThemeColors.accent")
    end

    -- Verify DynamicZoom reflects PITCH_OLED (distinct darker surface than MIDNIGHT_BLACK)
    local function findFirstBackdropColor(frame, depth)
        depth = depth or 0
        if not frame or not frame._shown or depth > 8 then return nil end
        if type(frame._bgColor) == "table" and type(frame._bgColor[1]) == "number" then
            return { frame._bgColor[1], frame._bgColor[2], frame._bgColor[3], frame._bgColor[4] }
        end
        for _, ch in ipairs(frame._children or {}) do
            local found = findFirstBackdropColor(ch, depth + 1)
            if found then return found end
        end
        return nil
    end

    local zoomMod = env.DynamicSuite.modules.zoom or env.DynamicZoom
    local zoomHost = env.CreateFrame("Frame", "ContractZoomHost", env.UIParent)
    zoomHost:SetSize(700, 520)
    zoomHost:Show()
    env.DynamicSuiteDB.global.surfaceTheme = "MIDNIGHT_BLACK"
    zoomMod:RenderEmbedded(zoomHost)
    local midBg = findFirstBackdropColor(zoomHost)
    env.DynamicSuiteDB.global.surfaceTheme = "PITCH_OLED"
    if zoomMod.ApplyTheme then zoomMod:ApplyTheme() end
    local oledBg = findFirstBackdropColor(zoomHost)
    assertTrue(type(midBg) == "table" and type(oledBg) == "table", "DynamicZoom renders visible backdrop surface")
    assertTrue(oledBg[1] < midBg[1], string.format(
        "DynamicZoom Pitch OLED surface must be darker than MIDNIGHT_BLACK (oled=%.4f, mid=%.4f)",
        oledBg[1], midBg[1]
    ))
    assertEqual(#state.nilColorErrors, 0, "Zero nil color errors in T02")
end)

-- ============================================================================
-- T03: SelectSubTab / SelectTab Deep-Link Safety Across All Tabbed Modules
-- ============================================================================
RunTest("T03_SelectSubTabAndSelectTabDeepLinkContract", function()
    local env, _, state = BootFullSuite(nil)

    for _, spec in ipairs(TABBED_MODULES) do
        state.currentModule = "TAB:" .. spec.addon
        local mod = (env.DynamicSuite.modules and (env.DynamicSuite.modules[spec.addon] or env.DynamicSuite.modules[spec.key])) or env[spec.addon]
        assertTrue(type(mod) == "table", spec.addon .. " registered")

        local host = env.CreateFrame("Frame", "TabHost_" .. spec.addon, env.UIParent)
        host:SetSize(700, 520)
        host:Show()
        if type(mod.RenderEmbedded) == "function" then
            local okR, errR = pcall(mod.RenderEmbedded, mod, host)
            assertTrue(okR, spec.addon .. " RenderEmbedded failed: " .. tostring(errR))
        elseif type(mod.BuildEmbeddedPanel) == "function" then
            local okR, errR = pcall(mod.BuildEmbeddedPanel, mod, host)
            assertTrue(okR, spec.addon .. " BuildEmbeddedPanel failed: " .. tostring(errR))
        end

        assertTrue(type(mod.SelectSubTab) == "function", spec.addon .. " exposes SelectSubTab")
        assertTrue(type(mod.SelectTab) == "function", spec.addon .. " exposes SelectTab")

        for _, targetTab in ipairs(spec.tabs) do
            local ok1, err1 = pcall(mod.SelectSubTab, targetTab)
            assertTrue(ok1, spec.addon .. ".SelectSubTab(" .. tostring(targetTab) .. ") dot-call failed: " .. tostring(err1))
            local ok2, err2 = pcall(mod.SelectSubTab, mod, targetTab)
            assertTrue(ok2, spec.addon .. ":SelectSubTab(" .. tostring(targetTab) .. ") colon-call failed: " .. tostring(err2))
            local ok3, err3 = pcall(mod.SelectTab, targetTab)
            assertTrue(ok3, spec.addon .. ".SelectTab(" .. tostring(targetTab) .. ") dot-call failed: " .. tostring(err3))
            local ok4, err4 = pcall(mod.SelectTab, mod, targetTab)
            assertTrue(ok4, spec.addon .. ":SelectTab(" .. tostring(targetTab) .. ") colon-call failed: " .. tostring(err4))
        end
    end
    assertEqual(#state.nilColorErrors, 0, "Zero nil color errors across all SelectSubTab/SelectTab calls")
end)

-- ============================================================================
-- T04: Cross-Module DynamicBagsDB.vault.warbandBank.money -> DynamicVault Gold
-- ============================================================================
RunTest("T04_DynamicBagsWarbandGoldToDynamicVaultContract", function()
    local env, _, state = BootFullSuite(nil)

    -- Disable live C_Bank gold so DynamicVault must read from DynamicBagsDB.vault.warbandBank.money
    env.C_Bank.FetchDepositedMoney = function() return 0 end

    -- Seed 1 character with 5,000g (50,000,000 copper) and Warband Bank with 123,456g (1,234,560,000 copper)
    env.DynamicVaultDB.characters = {
        ["Dentee-Frostmourne"] = {
            name = "Dentee",
            realm = "Frostmourne",
            class = "PALADIN",
            level = 90,
            ilvl = 680,
            gold = 50000000,
            rating = 2500,
            vault = { raid = {}, mplus = {}, world = {} },
            currencies = {},
            lastUpdated = os.time(),
        },
    }
    env.DynamicBagsDB.vault = env.DynamicBagsDB.vault or {}
    env.DynamicBagsDB.vault.warbandBank = { money = 1234560000 }

    assertTrue(type(env.DynamicVault.GetWarbandBankGold) == "function", "DynamicVault.GetWarbandBankGold exists")
    assertEqual(env.DynamicVault.GetWarbandBankGold(), 1234560000, "GetWarbandBankGold reads DynamicBagsDB.vault.warbandBank.money")

    local host = env.CreateFrame("Frame", "VaultGoldContractHost", env.UIParent)
    host:SetSize(720, 540)
    host:Show()
    local vaultMod = env.DynamicSuite.modules.vault or env.DynamicVault
    vaultMod:RenderEmbedded(host)

    local function findBannerText(frame, depth)
        depth = depth or 0
        if not frame or not frame._shown or depth > 6 then return nil end
        if frame.bannerSub and type(frame.bannerSub.GetText) == "function" then
            return frame.bannerSub:GetText()
        end
        for _, ch in ipairs(frame._children or {}) do
            local found = findBannerText(ch, depth + 1)
            if found then return found end
        end
        return nil
    end

    local txt1 = findBannerText(host)
    assertTrue(type(txt1) == "string" and txt1:find("128%.5k g") ~= nil,
        "Account Gold banner includes 5,000g + 123,456g = 128.5k g (actual: " .. tostring(txt1) .. ")")

    -- Increase Warband Bank gold by +100,000g -> total 228,456g (228.5k g)
    env.DynamicBagsDB.vault.warbandBank.money = 2234560000
    assertEqual(env.DynamicVault.GetWarbandBankGold(), 2234560000, "GetWarbandBankGold reflects updated Warband gold")
    vaultMod:SelectSubTab(1)

    local txt2 = findBannerText(host)
    assertTrue(type(txt2) == "string" and txt2:find("228%.5k g") ~= nil,
        "Account Gold banner updates to 228.5k g after Warband deposit (actual: " .. tostring(txt2) .. ")")
    assertEqual(#state.nilColorErrors, 0, "Zero nil color errors in T04")
end)

-- ============================================================================
-- T05: Standalone DynamicMarker Boot, Reload Persistence & Lockstep Parity
-- ============================================================================
RunTest("T05_StandaloneDynamicMarkerBootPersistenceAndVersionParity", function()
    local suiteToc = ReadTocMeta("DynamicSuite/DynamicSuite.toc")
    local markerToc = ReadTocMeta("Packaging/StandaloneTOCs/DynamicMarker.toc")

    assertTrue(type(suiteToc.Version) == "string" and suiteToc.Version ~= "", "DynamicSuite.toc has Version")
    assertEqual(markerToc.Version, suiteToc.Version, "Standalone DynamicMarker.toc Version matches DynamicSuite.toc")
    assertEqual(markerToc.Interface, suiteToc.Interface, "Standalone DynamicMarker.toc Interface matches DynamicSuite.toc")

    -- Session 1: Boot standalone DynamicMarker (without DynamicSuite)
    local env1, _, state1, fire1 = BootStandaloneDynamicMarker(nil, markerToc.Version)
    assertTrue(type(env1.DynamicMarkerDB) == "table", "Standalone DynamicMarker initialized DynamicMarkerDB")
    assertTrue(type(env1.DynamicMarker) == "table", "Standalone DynamicMarker exposed global namespace")
    assertEqual(env1.DynamicMarker.version, suiteToc.Version, "Standalone DynamicMarker.version matches lockstep TOC")
    assertEqual(env1.DynamicMarker.CHANGELOG and env1.DynamicMarker.CHANGELOG.version, suiteToc.Version, "Standalone DynamicMarker.CHANGELOG.version matches lockstep TOC")

    -- Mutate representative settings
    env1.DynamicMarkerDB.focusIcon = 3
    env1.DynamicMarkerDB.targetBarZones.RAIDS = true
    env1.DynamicMarkerDB.targetBarScale = 1.15
    env1.DynamicMarkerDB.flareBarOpacity = 0.72
    if type(env1.DynamicSuiteDB) == "table" and type(env1.DynamicSuiteDB.global) == "table" then
        env1.DynamicSuiteDB.global.surfaceTheme = "PITCH_OLED"
    end

    fire1("PLAYER_LOGOUT")
    assertEqual(#state1.nilColorErrors, 0, "Standalone DynamicMarker Session 1 had 0 nil color errors")

    local snap = SnapshotSavedVars(env1)

    -- Session 2: Reboot standalone DynamicMarker with saved snapshot
    local env2, _, state2 = BootStandaloneDynamicMarker(snap, markerToc.Version)
    assertEqual(#state2.nilColorErrors, 0, "Standalone DynamicMarker Session 2 had 0 nil color errors")
    assertEqual(env2.DynamicMarkerDB.focusIcon, 3, "Standalone DynamicMarkerDB.focusIcon persisted across reload")
    assertEqual(env2.DynamicMarkerDB.targetBarZones.RAIDS, true, "Standalone DynamicMarkerDB.targetBarZones.RAIDS persisted")
    assertEqual(env2.DynamicMarkerDB.targetBarScale, 1.15, "Standalone DynamicMarkerDB.targetBarScale persisted")
    assertEqual(env2.DynamicMarkerDB.flareBarOpacity, 0.72, "Standalone DynamicMarkerDB.flareBarOpacity persisted")
    assertEqual(env2.DynamicMarker.version, suiteToc.Version, "Standalone DynamicMarker.version still matches after reload")
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
