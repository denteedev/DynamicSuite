-- ============================================================================
-- Headless Lua 5.1 Smoke Test: All 13 Modules Embedded Render & Surface Audit
-- Verifies:
--   1. UI.GetActiveSurfaceColors() & UI.GetThemeColors() return valid numeric
--      [1..4] AND .r/.g/.b/.a on all 8 surface keys (bg, panel, header, rail,
--      card, cell, bevel, border) across every preset including PITCH_OLED.
--   2. All 13 DynamicSuite modules (Load, Talent, Prep, Marker, Cursor, Zoom,
--      FPS, Group, Bags, Chat, Mail, Vault, Dialogue) render cleanly inside
--      their embedded /ds workspace container under both MIDNIGHT_BLACK and
--      PITCH_OLED with zero Lua errors, zero nil RGB channels passed to
--      SetBackdropColor / SetBackdropBorderColor, and visible child controls.
--   3. DynamicSuite host renders peer modules via the Left Suite Rail cleanly.
-- Pure ASCII Only.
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

local ALL_13_MODULES = {
    { key = "load",     addon = "DynamicLoad" },
    { key = "talent",   addon = "DynamicTalent" },
    { key = "prep",     addon = "DynamicPrep" },
    { key = "marker",   addon = "DynamicMarker" },
    { key = "cursor",   addon = "DynamicCursor" },
    { key = "zoom",     addon = "DynamicZoom" },
    { key = "fps",      addon = "DynamicFPS" },
    { key = "group",    addon = "DynamicGroup" },
    { key = "bags",     addon = "DynamicBags" },
    { key = "chat",     addon = "DynamicChat" },
    { key = "mail",     addon = "DynamicMail" },
    { key = "vault",    addon = "DynamicVault" },
    { key = "dialogue", addon = "DynamicDialogue" },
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
    function w:SetMaxLines() end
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
    function w:CreateTexture(nm)
        return MakeMockWidget("Texture", nm, self, state)
    end
    function w:CreateMaskTexture(nm)
        return MakeMockWidget("MaskTexture", nm, self, state)
    end
    function w:CreateFontString(nm, _, tmpl)
        return MakeMockWidget("FontString", nm, self, state, tmpl)
    end
    function w:CreateAnimationGroup()
        return MakeAnimGroup()
    end
    function w:GetChildren() return unpack(self._children) end
    function w:GetRegions() return unpack(self._regions) end
    return w
end

local function CountVisibleDescendants(frame, depth)
    depth = depth or 0
    if not frame or depth > 8 then return 0 end
    local count = 0
    for _, ch in ipairs(frame._children or {}) do
        if ch._shown then
            count = count + 1 + CountVisibleDescendants(ch, depth + 1)
        end
    end
    for _, rg in ipairs(frame._regions or {}) do
        if rg._shown then
            count = count + 1
        end
    end
    return count
end

local function BootFullSuite()
    local state = {
        currentModule = "BOOT",
        nilColorErrors = {},
        eventFrames = {},
    }
    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env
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
    env.GetMoney = function() return 25000000 end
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
    env.GetCVar = function() return "1" end
    env.GetCVarBool = function() return true end
    env.SetCVar = function() end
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
    local function copyTbl(src)
        if type(src) ~= "table" then return src end
        local dst = {}
        for k, v in pairs(src) do dst[k] = copyTbl(v) end
        return dst
    end
    env.CopyTable = copyTbl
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
    env.C_AddOns = {
        GetAddOnMetadata = function() return "2.12.0" end,
        IsAddOnLoaded = function() return true end,
        GetNumAddOns = function() return 1 end,
        GetAddOnInfo = function() return "DynamicSuite", "DynamicSuite", "Hub", true, nil, "INSECURE", false end,
        GetAddOnEnableState = function() return 2 end,
        EnableAddOn = function() end,
        DisableAddOn = function() end,
        LoadAddOn = function() return true end,
        GetAddOnDependencies = function() return nil end,
        GetAddOnOptionalDependencies = function() return nil end,
    }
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

    local addonTable = {}
    for _, path in ipairs(TOC_FILES) do
        state.currentModule = path
        local chunk, err = loadfile(path)
        assertTrue(chunk ~= nil, "Failed to load " .. path .. ": " .. tostring(err))
        setfenv(chunk, env)
        chunk("DynamicSuite", addonTable)
    end

    local function fireEvent(ev, ...)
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

    state.currentModule = "ADDON_LOADED"
    fireEvent("ADDON_LOADED", "DynamicSuite")
    state.currentModule = "PLAYER_LOGIN"
    fireEvent("PLAYER_LOGIN")

    return env, addonTable, state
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

local env, addonTable, state = BootFullSuite()

-- Test 1: Every surface preset & GetThemeColors() returns valid dual-format RGBA
RunTest("T01_SurfacePresetsAndThemeColorsDualFormat", function()
    local ui = env.DynamicSuite and env.DynamicSuite.UI
    assertTrue(ui ~= nil, "DynamicSuite.UI exists")
    assertTrue(type(ui.GetActiveSurfaceColors) == "function", "GetActiveSurfaceColors exists")
    assertTrue(type(ui.GetThemeColors) == "function", "GetThemeColors exists")

    local presets = { "MIDNIGHT_BLACK", "OBSIDIAN_DARK", "SLATE_STEEL", "SMOKED_GLASS", "PITCH_OLED" }
    local keys = { "bg", "panel", "header", "rail", "card", "cell", "bevel", "border" }
    for _, preset in ipairs(presets) do
        env.DynamicSuiteDB.global.surfaceTheme = preset
        local surf = ui.GetActiveSurfaceColors()
        assertTrue(type(surf) == "table", preset .. " surface returned")
        for _, k in ipairs(keys) do
            AssertDualColor(surf[k], preset .. ".surf." .. k)
        end
        local theme = ui.GetThemeColors()
        for _, k in ipairs(keys) do
            AssertDualColor(theme[k], preset .. ".theme." .. k)
        end
        AssertDualColor(theme.accent, preset .. ".theme.accent")
    end
end)

local function RenderAndVerifyAll13(surfaceKey)
    env.DynamicSuiteDB.global.surfaceTheme = surfaceKey
    if env.DynamicSuite.UI.RefreshPaletteCache then
        env.DynamicSuite.UI.RefreshPaletteCache()
    end

    for _, m in ipairs(ALL_13_MODULES) do
        state.currentModule = surfaceKey .. ":" .. m.addon
        local regMod = (env.DynamicSuite.modules and (env.DynamicSuite.modules[m.addon] or env.DynamicSuite.modules[m.key])) or env[m.addon]
        assertTrue(type(regMod) == "table", m.addon .. " registered in DynamicSuite.modules")
        local renderFn = regMod.RenderEmbedded or regMod.BuildEmbeddedPanel or regMod.Render or regMod.BuildUI or regMod.BuildConfigUI
        assertTrue(type(renderFn) == "function", m.addon .. " exposes embedded render function")

        local host = env.CreateFrame("Frame", "TestHost_" .. surfaceKey .. "_" .. m.addon, env.UIParent)
        host:SetSize(700, 520)
        host:Show()

        local ok, err
        if regMod.RenderEmbedded then
            ok, err = pcall(regMod.RenderEmbedded, regMod, host)
        elseif regMod.BuildEmbeddedPanel then
            ok, err = pcall(regMod.BuildEmbeddedPanel, regMod, host)
        else
            ok, err = pcall(renderFn, host)
        end
        assertTrue(ok, string.format("%s RenderEmbedded failed under %s: %s", m.addon, surfaceKey, tostring(err)))

        -- Also exercise ApplyTheme / RefreshWorkspace / RefreshConfigUI if exposed
        if type(regMod.ApplyTheme) == "function" then
            local okT, errT = pcall(regMod.ApplyTheme, regMod)
            assertTrue(okT, string.format("%s ApplyTheme failed under %s: %s", m.addon, surfaceKey, tostring(errT)))
        end
        local liveGlobal = env[m.addon]
        if type(liveGlobal) == "table" and type(liveGlobal.RefreshConfigUI) == "function" then
            local okR, errR = pcall(liveGlobal.RefreshConfigUI, liveGlobal)
            assertTrue(okR, string.format("%s RefreshConfigUI failed under %s: %s", m.addon, surfaceKey, tostring(errR)))
        end

        local visCount = CountVisibleDescendants(host)
        assertTrue(visCount > 0, string.format("%s rendered 0 visible child controls under %s (blank panel!)", m.addon, surfaceKey))
    end
    assertEqual(#state.nilColorErrors, 0, "Zero nil RGB channels passed to SetBackdropColor/SetBackdropBorderColor under " .. surfaceKey)
end

-- Test 2: All 13 modules render cleanly under default Obsidian (MIDNIGHT_BLACK)
RunTest("T02_All13ModulesRenderUnderObsidianDefault", function()
    RenderAndVerifyAll13("MIDNIGHT_BLACK")
end)

-- Test 3: All 13 modules render cleanly under Pitch OLED (PITCH_OLED)
RunTest("T03_All13ModulesRenderUnderPitchOLED", function()
    RenderAndVerifyAll13("PITCH_OLED")
end)

-- Test 4: Opening /ds main hub and switching modules via Suite host renders cleanly
RunTest("T04_DynamicSuiteHostDispatchesModulesCleanly", function()
    state.currentModule = "HUB_DISPATCH"
    env.DynamicSuiteDB.global.surfaceTheme = "PITCH_OLED"
    if addonTable.ToggleUI then
        addonTable.ToggleUI(true)
    elseif addonTable.ToggleConfigUI then
        addonTable.ToggleConfigUI(true)
    end
    local mainFrame = env.DynamicSuiteMainFrame
    assertTrue(mainFrame ~= nil and mainFrame:IsShown(), "DynamicSuiteMainFrame opened")
    for _, m in ipairs(ALL_13_MODULES) do
        state.currentModule = "HUB:" .. m.addon
        if type(env.DynamicSuite.OpenModule) == "function" then
            env.DynamicSuite:OpenModule(m.addon)
        end
    end
    assertEqual(#state.nilColorErrors, 0, "Zero nil RGB errors across full hub OpenModule sweep")
end)

local function StripWoWFormatting(str)
    local s = tostring(str or "")
    s = s:gsub("|T.-|t", "")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|r", "")
    s = s:gsub("||", "|")
    s = s:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return s
end

local function CountPipeSegments(plain)
    local segs = {}
    for seg in (plain .. "|"):gmatch("([^|]*)|") do
        local trimmed = seg:gsub("^%s+", ""):gsub("%s+$", "")
        if trimmed ~= "" then
            segs[#segs + 1] = trimmed
        end
    end
    return #segs, segs
end

local function AssertPureASCII(str, label)
    for i = 1, #str do
        local b = str:byte(i)
        assertTrue(b >= 9 and b <= 126, string.format("%s contains non-ASCII byte %d at pos %d", label, b, i))
    end
end

-- Test 5: All 13 modules expose standardised 3-segment Obsidian header status bars
RunTest("T05_All13ModulesStandardisedHeaderStatusBars", function()
    local mainFrame = env.DynamicSuiteMainFrame
    if mainFrame and mainFrame.SetWidth then
        mainFrame:SetWidth(800)
    end
    for _, m in ipairs(ALL_13_MODULES) do
        state.currentModule = "STATUS:" .. m.addon
        local regMod = (env.DynamicSuite.modules and (env.DynamicSuite.modules[m.addon] or env.DynamicSuite.modules[m.key])) or env[m.addon]
        assertTrue(type(regMod) == "table" and type(regMod.GetStatusText) == "function", m.addon .. " exposes GetStatusText()")
        local ok, raw = pcall(regMod.GetStatusText, regMod)
        assertTrue(ok and type(raw) == "string" and raw ~= "", string.format("%s GetStatusText() returned non-empty string (err=%s)", m.addon, tostring(raw)))
        AssertPureASCII(raw, m.addon .. ":GetStatusText()")
        assertTrue(raw:find("|cFF475569|||r", 1, true) ~= nil, m.addon .. " uses standardised muted slate separator |cFF475569|||r")
        local plain = StripWoWFormatting(raw)
        local segCount = CountPipeSegments(plain)
        assertTrue(segCount == 3, string.format("%s expected 3 pipe-separated segments, got %d: %s", m.addon, segCount, plain))
        assertTrue(#plain <= 82, string.format("%s status bar too wide for 800px (%d chars): %s", m.addon, #plain, plain))
        print(string.format("    [%s] (%d chars): %s", m.addon, #plain, plain))

        if mainFrame and type(env.DynamicSuite.OpenModule) == "function" then
            env.DynamicSuite:OpenModule(m.addon)
            if type(env.DynamicSuite.RefreshHeaderStatus) == "function" then
                env.DynamicSuite.RefreshHeaderStatus()
            end
        end
    end

    -- Verify live setting changes update GetStatusText immediately
    local prevRem = env.DynamicTalentDB.talentReminderEnabled
    env.DynamicTalentDB.talentReminderEnabled = false
    local tPlain = StripWoWFormatting(env.DynamicTalent:GetStatusText())
    assertTrue(tPlain:find("Alerts: Off", 1, true) ~= nil, "DynamicTalent status reflects disabled swap alerts live: " .. tPlain)
    env.DynamicTalentDB.talentReminderEnabled = prevRem

    local prevShort = env.DynamicChatDB.shortChannelNames
    env.DynamicChatDB.shortChannelNames = true
    local cPlain = StripWoWFormatting(env.DynamicChat:GetStatusText())
    assertTrue(cPlain:find("Tags: Compact", 1, true) ~= nil, "DynamicChat status reflects Compact tags live: " .. cPlain)
    env.DynamicChatDB.shortChannelNames = prevShort

    local prevAuto = env.DynamicZoomDB.autoZoomEnabled
    env.DynamicZoomDB.autoZoomEnabled = false
    local zPlain = StripWoWFormatting(env.DynamicZoom:GetStatusText())
    assertTrue(zPlain:find("Auto-Zoom: Off", 1, true) ~= nil, "DynamicZoom status reflects Auto-Zoom Off live: " .. zPlain)
    env.DynamicZoomDB.autoZoomEnabled = prevAuto

    local prevRep, prevSell = env.DynamicBagsDB.autoRepairEnabled, env.DynamicBagsDB.autoSellGrey
    env.DynamicBagsDB.autoRepairEnabled = false
    env.DynamicBagsDB.autoSellGrey = false
    local bPlain = StripWoWFormatting(env.DynamicBags:GetStatusText())
    assertTrue(bPlain:find("Repair & Sell: Off", 1, true) ~= nil, "DynamicBags status reflects Repair & Sell Off live: " .. bPlain)
    env.DynamicBagsDB.autoRepairEnabled = prevRep
    env.DynamicBagsDB.autoSellGrey = prevSell

    -- Verify DynamicVault Reward Ready! + Keys + Reset formatting
    local pKey = (env.UnitName("player") or "Test") .. "-" .. ((env.GetRealmName() or "Realm"):gsub("%s+", ""))
    env.DynamicVaultDB.characters = env.DynamicVaultDB.characters or {}
    env.DynamicVaultDB.characters[pKey] = {
        vault = {
            raid = { unlocked = 3 }, mplus = { unlocked = 3 }, world = { unlocked = 0 },
            hasAvailableReward = true,
        },
        currencies = { cofferKeys = 4 },
    }
    local savedWeekly = env.C_DateAndTime and env.C_DateAndTime.GetSecondsUntilWeeklyReset
    if env.C_DateAndTime then
        env.C_DateAndTime.GetSecondsUntilWeeklyReset = function() return 2 * 86400 + 14 * 3600 end
    end
    local vPlain = StripWoWFormatting(env.DynamicVault:GetStatusText())
    assertTrue(vPlain:find("Vault: Reward Ready!", 1, true) ~= nil, "DynamicVault shows Reward Ready!: " .. vPlain)
    assertTrue(vPlain:find("Keys: 4", 1, true) ~= nil, "DynamicVault shows Keys: 4: " .. vPlain)
    assertTrue(vPlain:find("Reset: 2d 14h", 1, true) ~= nil, "DynamicVault shows Reset: 2d 14h: " .. vPlain)
    if env.C_DateAndTime then
        env.C_DateAndTime.GetSecondsUntilWeeklyReset = savedWeekly
    end
end)

-- Test 6: Secret-value chaos safety across all 13 GetStatusText() implementations
RunTest("T06_All13ModulesHeaderStatusSecretValueSafe", function()
    local secretSentinel = {}
    local savedIsSecret = env.issecretvalue
    local savedCanAccess = env.canaccessvalue
    local savedUnitName = env.UnitName
    local savedGetRealm = env.GetRealmName
    local savedGetZone = env.GetZoneText
    local savedGetRealZone = env.GetRealZoneText
    local savedGetSpecInfo = env.GetSpecializationInfo
    local savedWeeklyReset = env.C_DateAndTime and env.C_DateAndTime.GetSecondsUntilWeeklyReset

    env.issecretvalue = function(v) return v == secretSentinel end
    env.canaccessvalue = function(v) return v ~= secretSentinel end
    env.UnitName = function() return secretSentinel end
    env.GetRealmName = function() return secretSentinel end
    env.GetZoneText = function() return secretSentinel end
    env.GetRealZoneText = function() return secretSentinel end
    env.GetSpecializationInfo = function() return 105, secretSentinel, "desc", 136041, "HEALER" end
    if env.C_DateAndTime then
        env.C_DateAndTime.GetSecondsUntilWeeklyReset = function() return secretSentinel end
    end

    local okAll, errAll = pcall(function()
        for _, m in ipairs(ALL_13_MODULES) do
            state.currentModule = "SECRET_STATUS:" .. m.addon
            local regMod = (env.DynamicSuite.modules and (env.DynamicSuite.modules[m.addon] or env.DynamicSuite.modules[m.key])) or env[m.addon]
            local ok, raw = pcall(regMod.GetStatusText, regMod)
            assertTrue(ok and type(raw) == "string" and raw ~= "", string.format("%s GetStatusText() failed under secret values: %s", m.addon, tostring(raw)))
            local segCount = CountPipeSegments(StripWoWFormatting(raw))
            assertTrue(segCount >= 2, string.format("%s secret-value status fell below 2 segments: %s", m.addon, tostring(raw)))
        end
        if env.DynamicSuiteMainFrame and env.DynamicSuiteMainFrame.UpdateStatusBar then
            env.DynamicSuiteMainFrame.UpdateStatusBar(true)
        end
    end)

    env.issecretvalue = savedIsSecret
    env.canaccessvalue = savedCanAccess
    env.UnitName = savedUnitName
    env.GetRealmName = savedGetRealm
    env.GetZoneText = savedGetZone
    env.GetRealZoneText = savedGetRealZone
    env.GetSpecializationInfo = savedGetSpecInfo
    if env.C_DateAndTime then
        env.C_DateAndTime.GetSecondsUntilWeeklyReset = savedWeeklyReset
    end

    assertTrue(okAll, "Secret-value status bar chaos failed: " .. tostring(errAll))
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
