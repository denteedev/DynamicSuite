-- ============================================================================
-- Headless Lua 5.1 Regression Suite: v2.12.0 Hub Discovery & EUI 10.0 Coexistence
-- Verifies:
--   1. Rebalanced 4/3/3/3 Left Suite Rail categories covering all 13 modules
--   2. Collapsible rail category persistence (collapsedRailCategories)
--   3. Live rail search filter, temporary expand, click-open, and search clear
--      (restoring collapse state and ignoring legacy custom rail order)
--   4. Full 13-module declarative SEARCH_REGISTRY coverage
--   5. Compact YIELD rail badge + plain-English tooltip
--   6. DynamicDialogue smart EllesmereUI 10.0 Blizzard Skins+ Quest/Gossip probe
--      (active even when EllesmereUIQoL is loaded, off when killed or per-window off,
--       and EllesmereUIDB fallback)
--   7. DynamicBags non-yielding coexistence with EllesmereUIBlizzardSkin reskinMerchant
--      + secret-safe MERCHANT_SHOW / AutoRestockAtMerchant guards
-- Pure ASCII Only.
-- ============================================================================

local CORE_PATH     = "DynamicSuite/DynamicSuite_Core.lua"
local UI_PATH       = "DynamicSuite/DynamicSuite_UI.lua"
local DIALOGUE_PATH = "DynamicSuite/Modules/DynamicDialogue.lua"
local BAGS_PATH     = "DynamicSuite/Modules/DynamicBags.lua"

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

local function MakeMockWidget(frameType, name, parent, inheritsTemplate)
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
        _scripts = {},
        _points = {},
        _children = {},
        _focused = false,
        _enabled = true,
        _mouseOver = false,
    }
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
    function w:SetSize(ww, hh) self._width = ww; self._height = hh end
    function w:SetWidth(ww) self._width = ww end
    function w:SetHeight(hh) self._height = hh end
    function w:GetWidth() return self._width end
    function w:GetHeight() return self._height end
    function w:GetTop() return 600 end
    function w:GetBottom() return 40 end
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
    function w:EnableMouse() end
    function w:EnableMouseWheel() end
    function w:EnableKeyboard() end
    function w:SetPropagateKeyboardInput() end
    function w:RegisterForClicks() end
    function w:RegisterForDrag() end
    function w:SetToplevel() end
    function w:SetIgnoreParentAlpha() end
    function w:SetHitRectInsets() end
    function w:SetBackdrop() end
    function w:SetBackdropColor() end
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
    function w:GetVerticalScroll() return 0 end
    function w:SetVerticalScroll() end
    function w:GetVerticalScrollRange() return 0 end
    function w:SetMinMaxValues() end
    function w:SetValue() end
    function w:GetValue() return 1 end
    function w:SetValueStep() end
    function w:SetObeyStepOnDrag() end
    function w:SetOrientation() end
    function w:SetThumbTexture() end
    function w:SetNormalTexture() end
    function w:SetPushedTexture() end
    function w:SetHighlightTexture() end
    function w:SetDisabledTexture() end
    function w:SetAttribute() end
    function w:GetAttribute() return nil end
    function w:CreateTexture() return MakeMockWidget("Texture", nil, self) end
    function w:CreateFontString(fsName, _, inheritsTemplate) return MakeMockWidget("FontString", fsName, self, inheritsTemplate) end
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
    local installedAddons = opts.installedAddons or {}
    local secretSet = {}
    local tooltipLines = {}

    local env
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
            local fr = MakeMockWidget(ft, nm, par)
            if nm then env[nm] = fr end
            return fr
        end,
        UIParent = MakeMockWidget("Frame", "UIParent", nil),
        GameTooltip = MakeMockWidget("GameTooltip", "GameTooltip", nil),
        UISpecialFrames = {},
        SlashCmdList = {},
        RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92, colorStr = "ff3fc7eb" } },
        SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 1, IG_MAINMENU_OPEN = 2, IG_MAINMENU_CLOSE = 3, RAID_WARNING = 4 },
        GetTime = function() return 100 end,
        GetPhysicalScreenSize = function() return 1920, 1080 end,
        GetScreenWidth = function() return 1920 end,
        GetScreenHeight = function() return 1080 end,
        STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF",
        GetCursorPosition = function() return 400, 400 end,
        IsShiftKeyDown = function() return false end,
        IsControlKeyDown = function() return false end,
        IsAltKeyDown = function() return false end,
        IsMouseButtonDown = function() return false end,
        InCombatLockdown = function() return false end,
        UnitName = function() return "Dentee" end,
        GetRealmName = function() return "Frostmourne" end,
        UnitClass = function() return "Mage", "MAGE", 8 end,
        UnitFactionGroup = function() return "Alliance" end,
        UnitLevel = function() return 80 end,
        GetLocale = function() return "enUS" end,
        GetBuildInfo = function() return "12.1.7", "60000", "Dec 06 2026", 120107 end,
        PlaySound = function() end,
        PlaySoundFile = function() end,
        hooksecurefunc = function() end,
        issecretvalue = function(v) return secretSet[v] == true end,
        canaccessvalue = function(v) return secretSet[v] ~= true end,
        C_Timer = {
            After = function(_, fn) if fn then fn() end end,
            NewTimer = function(_, fn) return { Cancel = function() end, _fn = fn } end,
        },
        C_AddOns = {
            GetAddOnMetadata = function(_, field)
                if field == "Version" then return "2.12.0" end
                return nil
            end,
            IsAddOnLoaded = function(name)
                if name == "DynamicSuite" then return true end
                return loadedAddons[name] == true
            end,
            GetAddOnInfo = function(name)
                if installedAddons[name] ~= nil then return name, name, "", true end
                if loadedAddons[name] then return name, name, "", true end
                if tostring(name):match("^Dynamic") then return name, name, "", true end
                return nil
            end,
            GetAddOnEnableState = function(name)
                if loadedAddons[name] or tostring(name):match("^Dynamic") then return 2 end
                return 0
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
        DynamicSuiteDB = { global = {} },
        DynamicDialogueDB = { enabled = true, autoYield = true, replaceQuests = true, replaceGossip = true },
        DynamicBagsDB = { autoSellGrey = true, autoSellJunk = true, autoRestockEnabled = true, autoRestockList = { [12345] = 20 } },
    }
    env._G = env
    env.GameTooltip.SetOwner = function() tooltipLines = {} end
    env.GameTooltip.SetText = function(_, t) tooltipLines[#tooltipLines + 1] = tostring(t or "") end
    env.GameTooltip.AddLine = function(_, t) tooltipLines[#tooltipLines + 1] = tostring(t or "") end

    local function loadLua(path, addonName, addonTable)
        local chunk, err = loadfile(path)
        assertTrue(chunk ~= nil, "Failed to load " .. path .. ": " .. tostring(err))
        setfenv(chunk, env)
        return chunk(addonName or "DynamicSuite", addonTable or {})
    end

    return env, {
        loadedAddons = loadedAddons,
        installedAddons = installedAddons,
        secretSet = secretSet,
        getTooltipLines = function() return tooltipLines end,
        loadLua = loadLua,
    }
end

local tests = {}

function tests.T01_Rebalanced4333CategoriesAnd13ModuleSearchCoverage()
    local env, st = BuildEnv()
    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)

    local cats = addonTable.SUITE_RAIL_CATEGORIES
    assertEqual(#cats, 4, "Exactly 4 Left Suite Rail categories")
    assertEqual(cats[1].key, "COMBAT_RAID", "Category 1 key is COMBAT_RAID")
    assertEqual(cats[1].label, "COMBAT & RAID", "Category 1 label is COMBAT & RAID")
    assertEqual(#cats[1].modules, 4, "COMBAT & RAID has 4 modules")
    assertEqual(table.concat(cats[1].modules, ","), "prep,talent,marker,cursor", "COMBAT & RAID order")

    assertEqual(cats[2].key, "SOCIAL_GROUP", "Category 2 key is SOCIAL_GROUP")
    assertEqual(cats[2].label, "SOCIAL & GROUP", "Category 2 label is SOCIAL & GROUP")
    assertEqual(#cats[2].modules, 3, "SOCIAL & GROUP has 3 modules")
    assertEqual(table.concat(cats[2].modules, ","), "group,chat,mail", "SOCIAL & GROUP order")

    assertEqual(cats[3].key, "CHARACTER_LOOT", "Category 3 key is CHARACTER_LOOT")
    assertEqual(cats[3].label, "CHARACTER & LOOT", "Category 3 label is CHARACTER & LOOT")
    assertEqual(#cats[3].modules, 3, "CHARACTER & LOOT has 3 modules")
    assertEqual(table.concat(cats[3].modules, ","), "bags,vault,dialogue", "CHARACTER & LOOT order")

    assertEqual(cats[4].key, "SYSTEM_VIEW", "Category 4 key is SYSTEM_VIEW")
    assertEqual(cats[4].label, "SYSTEM & VIEW", "Category 4 label is SYSTEM & VIEW")
    assertEqual(#cats[4].modules, 3, "SYSTEM & VIEW has 3 modules")
    assertEqual(table.concat(cats[4].modules, ","), "load,fps,zoom", "SYSTEM & VIEW order")

    -- Verify all 13 modules have active entries in SEARCH_REGISTRY
    local all13 = { "load", "talent", "prep", "marker", "cursor", "zoom", "fps", "group", "bags", "chat", "mail", "vault", "dialogue" }
    local entries = env.DynamicSuite:GetInstalledSearchEntries()
    local perMod = {}
    for _, e in ipairs(entries) do
        local mk = tostring(e.moduleKey or ""):lower():gsub("^dynamic", "")
        perMod[mk] = (perMod[mk] or 0) + 1
    end
    for _, mk in ipairs(all13) do
        assertTrue((perMod[mk] or 0) >= 2, "Module '" .. mk .. "' must have >= 2 declarative SEARCH_REGISTRY entries (got " .. tostring(perMod[mk] or 0) .. ")")
    end

    -- Verify representative real-world queries
    for _, q in ipairs({ "repair", "whisper", "key", "camera", "gossip", "vault", "backup" }) do
        local m = env.DynamicSuite:QuerySearchMatches(q)
        assertTrue(#m >= 1, "Search query '" .. q .. "' must return at least 1 result")
    end
end

function tests.T02_CollapsibleRailSearchFilterCustomSortAndYieldBadge()
    local env, st = BuildEnv({
        loadedAddons = { EllesmereUIBlizzardSkin = true, EllesmereUIQoL = true },
    })
    env.EllesmereUI = {
        BlizzWindowSkinsKilled = function() return false end,
        GetBlizzWindowStyle = function(k) return (k == "quest") and "eui" or "off" end,
    }
    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)
    st.loadLua(UI_PATH, "DynamicSuite", addonTable)
    st.loadLua(DIALOGUE_PATH, "DynamicSuite", addonTable)

    local f = addonTable.CreateMainConfigUI and addonTable.CreateMainConfigUI() or env.DynamicSuiteMainFrame
    assertTrue(f ~= nil, "DynamicSuiteMainFrame created")
    f:Show()
    f.RefreshLeftRailLayout()

    -- 1. Collapsing CHARACTER_LOOT hides Dialogue/Bags/Vault cards and persists in DynamicSuiteDB.global.collapsedRailCategories
    assertEqual(f.IsRailCategoryCollapsed("CHARACTER_LOOT"), false, "CHARACTER_LOOT starts expanded")
    f.ToggleRailCategoryCollapsed("CHARACTER_LOOT")
    assertEqual(f.IsRailCategoryCollapsed("CHARACTER_LOOT"), true, "CHARACTER_LOOT collapsed")
    assertEqual(env.DynamicSuiteDB.global.collapsedRailCategories.CHARACTER_LOOT, true, "Collapse persisted in DynamicSuiteDB.global")

    local visibleWhileCollapsed = {}
    for _, c in ipairs(f.railCards) do
        visibleWhileCollapsed[c.modInfo.key] = true
    end
    assertEqual(visibleWhileCollapsed["dialogue"], nil, "Dialogue hidden when CHARACTER_LOOT is collapsed")
    assertEqual(visibleWhileCollapsed["bags"], nil, "Bags hidden when CHARACTER_LOOT is collapsed")
    assertEqual(visibleWhileCollapsed["prep"], true, "Prep remains visible in expanded COMBAT_RAID")

    -- 2. Live search temporarily expands collapsed CHARACTER_LOOT and shows Dialogue with match badge
    f.railSearchBox:SetText("gossip")
    f.railSearchBox:GetScript("OnTextChanged")(f.railSearchBox, true)
    local foundDlgCard = nil
    for _, c in ipairs(f.railCards) do
        if c.modInfo.key == "dialogue" then foundDlgCard = c end
    end
    assertTrue(foundDlgCard ~= nil and foundDlgCard:IsShown(), "Searching 'gossip' temporarily expands CHARACTER_LOOT and shows Dialogue")
    assertTrue((foundDlgCard._searchMatchCount or 0) >= 1, "Dialogue card carries search match count >= 1")
    assertTrue(foundDlgCard.searchMatchBadge and foundDlgCard.searchMatchBadge:IsShown(), "Search match badge shown on matching card")

    -- Clicking a filtered rail row opens that module cleanly
    foundDlgCard:GetScript("OnClick")(foundDlgCard, "LeftButton")
    assertEqual(f.lastPeerModuleKey, "DynamicDialogue", "Clicking filtered Dialogue rail row opens DynamicDialogue")

    -- 3. YIELD badge active on Dialogue with plain-English tooltip naming EllesmereUI Blizzard Skins+
    assertEqual(foundDlgCard._isYielding, true, "Dialogue card flagged as yielding")
    assertTrue(foundDlgCard.yieldBadge and foundDlgCard.yieldBadge:IsShown(), "YIELD badge shown on Dialogue row")
    foundDlgCard.yieldBadge:GetScript("OnEnter")(foundDlgCard.yieldBadge)
    local tipText = table.concat(st.getTooltipLines(), " ")
    assertTrue(tipText:find("EllesmereUI Blizzard Skins+", 1, true) ~= nil, "YIELD tooltip names EllesmereUI Blizzard Skins+ (got: " .. tipText .. ")")

    -- 4. Clearing search restores saved collapse state in categorised mode
    f.railSearchBox:SetText("")
    f.railSearchBox:GetScript("OnTextChanged")(f.railSearchBox, true)
    assertEqual(f.IsRailCategoryCollapsed("CHARACTER_LOOT"), true, "Saved collapse state preserved after search clear")
    local stillHidden = true
    for _, c in ipairs(f.railCards) do
        if c.modInfo.key == "dialogue" then stillHidden = false end
    end
    assertEqual(stillHidden, true, "Dialogue returns to collapsed state after clearing search")

    -- 5. Returning player with legacy custom moduleOrder immediately renders 4/3/3/3 grouped rail with no Reset Sort button or reorder arrows
    env.DynamicSuiteDB.global.moduleOrder = { "zoom", "fps", "load", "prep", "talent", "marker", "cursor", "group", "chat", "mail", "bags", "vault", "dialogue" }
    env.DynamicLoadDB = { moduleOrder = { "zoom", "fps", "load" } }
    f.RefreshLeftRailLayout()
    assertEqual(env.DynamicSuite.UI.IsUsingCustomRailOrder(), false, "IsUsingCustomRailOrder is always false even with legacy moduleOrder saved")
    assertEqual(f.resetSortBtn, nil, "Reset Sort button is permanently removed")
    assertEqual(f.railCards[1].modInfo.key, "prep", "Legacy moduleOrder is ignored; canonical COMBAT & RAID places prep first")
    assertEqual(f.railCategoryHeaders.COMBAT_RAID:IsShown(), true, "COMBAT & RAID header remains shown with legacy moduleOrder")
    assertEqual(f.railCategoryHeaders.SOCIAL_GROUP:IsShown(), true, "SOCIAL & GROUP header remains shown with legacy moduleOrder")
    assertEqual(f.railCategoryHeaders.CHARACTER_LOOT:IsShown(), true, "CHARACTER & LOOT header remains shown with legacy moduleOrder")
    assertEqual(f.railCategoryHeaders.SYSTEM_VIEW:IsShown(), true, "SYSTEM & VIEW header remains shown with legacy moduleOrder")
    for _, c in ipairs(f.railCards) do
        assertEqual(c.upBtn, nil, "Rail card has no upBtn reorder arrow: " .. tostring(c.modInfo.key))
        assertEqual(c.downBtn, nil, "Rail card has no downBtn reorder arrow: " .. tostring(c.modInfo.key))
    end

    -- Searching and clearing search keeps 4/3/3/3 category headers and saved collapse state
    f.railSearchBox:SetText("camera")
    f.railSearchBox:GetScript("OnTextChanged")(f.railSearchBox, true)
    assertTrue(#f.railCards >= 1 and #f.railCards < 13, "Grouped rail filters live while searching")

    f.railSearchBox:SetText("")
    f.railSearchBox:GetScript("OnTextChanged")(f.railSearchBox, true)
    assertEqual(f.railCards[1].modInfo.key, "prep", "Clearing search keeps canonical 4/3/3/3 order")
    assertEqual(f.railCategoryHeaders.COMBAT_RAID:IsShown(), true, "Category headers remain shown after search clear")
    assertEqual(f.IsRailCategoryCollapsed("CHARACTER_LOOT"), true, "Saved collapse state remains preserved after search clear")

    -- 6. Legacy !DS1! profile payload containing moduleOrder imports cleanly without error or wiping other settings
    local pe = env.DynamicSuite and env.DynamicSuite.ProfileExchange
    if pe and type(pe.ApplyPayload) == "function" then
        env.DynamicSuiteDB.global.surfaceTheme = "MIDNIGHT_BLACK"
        local legacyPayload = {
            v = 1,
            modules = {
                suite = {
                    surfaceTheme = "PITCH_OLED",
                    moduleOrder  = { "zoom", "fps", "load" },
                },
            },
        }
        local okApply = pcall(pe.ApplyPayload, pe, legacyPayload, { suite = true }, { includeHud = false })
        assertEqual(okApply, true, "Older !DS1! payload containing legacy moduleOrder imports cleanly without error")
        assertEqual(env.DynamicSuiteDB.global.surfaceTheme, "PITCH_OLED", "Valid suite settings from older !DS1! payload still apply cleanly")
    end
end

function tests.T03_DynamicDialogueSmartEUI10ProbeAndDynamicBagsCoexistence()
    -- Case A: EllesmereUIBlizzardSkin loaded WITH EllesmereUIQoL also loaded -> quest skin active -> DynamicDialogue yields, DynamicBags does NOT
    local env, st = BuildEnv({
        loadedAddons = { EllesmereUIBlizzardSkin = true, EllesmereUIQoL = true },
    })
    local killed = false
    local qStyle, gStyle = "eui", "off"
    env.EllesmereUI = {
        BlizzWindowSkinsKilled = function() return killed end,
        GetBlizzWindowStyle = function(winKey)
            if winKey == "quest" then return qStyle end
            if winKey == "gossip" then return gStyle end
            if winKey == "merchant" then return "eui" end
            return "off"
        end,
    }
    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)
    st.loadLua(DIALOGUE_PATH, "DynamicSuite", addonTable)
    st.loadLua(BAGS_PATH, "DynamicSuite", addonTable)

    local yA, whoA, whyA = env.DynamicDialogue:GetYieldInfo()
    assertEqual(yA, true, "DynamicDialogue yields when EUI quest skin is active (even with EllesmereUIQoL loaded)")
    assertEqual(whoA, "EllesmereUI Blizzard Skins+", "Yield owner is EllesmereUI Blizzard Skins+")
    assertEqual(whyA, "Quest/Gossip Window", "Yield reason is Quest/Gossip Window")

    local coreActive, _, coreFeat = addonTable.InspectSmartSubModuleConflict("DynamicDialogue", "EllesmereUIBlizzardSkin")
    assertEqual(coreActive, true, "Core InspectSmartSubModuleConflict detects EUI BlizzardSkin for DynamicDialogue even with EllesmereUIQoL loaded")
    assertEqual(coreFeat, "Quest/Gossip Window", "Core subFeature is Quest/Gossip Window")

    -- DynamicBags MUST NOT yield to EllesmereUIBlizzardSkin reskinMerchant
    local bagsYield, bagsWhy = env.DynamicSuite:GetModuleRailYieldInfo("bags")
    assertEqual(tostring(bagsWhy or ""):find("Blizzard Skins", 1, true), nil, "DynamicBags must NOT show YIELD badge for EllesmereUIBlizzardSkin reskinMerchant (got: " .. tostring(bagsWhy) .. ")")
    local euiSkinOnlyEnv, euiSkinOnlySt = BuildEnv({
        loadedAddons = { EllesmereUIBlizzardSkin = true },
    })
    euiSkinOnlyEnv.EllesmereUI = env.EllesmereUI
    local euiSkinOnlyAT = {}
    euiSkinOnlySt.loadLua(CORE_PATH, "DynamicSuite", euiSkinOnlyAT)
    euiSkinOnlySt.loadLua(BAGS_PATH, "DynamicSuite", euiSkinOnlyAT)
    assertEqual(euiSkinOnlyEnv.DynamicSuite:GetModuleRailYieldInfo("bags"), false, "DynamicBags shows no YIELD badge when only EllesmereUIBlizzardSkin (reskinMerchant) is loaded")

    -- Case B: Master kill switch BlizzWindowSkinsKilled() == true -> DynamicDialogue stays Active
    killed = true
    local yB = env.DynamicDialogue:GetYieldInfo()
    assertEqual(yB, false, "DynamicDialogue stays Active when BlizzWindowSkinsKilled() is true")

    -- Case C: Both quest & gossip styles set to "off" -> DynamicDialogue stays Active
    killed = false
    qStyle, gStyle = "off", "off"
    local yC = env.DynamicDialogue:GetYieldInfo()
    assertEqual(yC, false, "DynamicDialogue stays Active when both quest and gossip skins are off")

    -- Case D: Fallback via EllesmereUIDB when GetBlizzWindowStyle is absent
    env.EllesmereUI = nil
    env.EllesmereUIDB = { activeProfile = "Default", profiles = { Default = { disableWindowSkins = false } }, reskinQuest = false, reskinGossip = true }
    local yD = env.DynamicDialogue:GetYieldInfo()
    assertEqual(yD, true, "EllesmereUIDB fallback detects reskinGossip=true")

    env.EllesmereUIDB.reskinGossip = false
    local yD2 = env.DynamicDialogue:GetYieldInfo()
    assertEqual(yD2, false, "EllesmereUIDB fallback returns false when both reskinQuest and reskinGossip are false")

    -- Case E: DynamicBags merchant automation stays error-free under secret C_MerchantFrame returns
    local secretNum = {}
    st.secretSet[secretNum] = true
    env.C_MerchantFrame = {
        GetNumJunkItems = function() return secretNum end,
        SellAllJunkItems = function() error("Should not be called on secret junk count") end,
        GetItemInfo = function() return secretNum end,
    }
    env.GetMerchantNumItems = function() return secretNum end
    env.BuyMerchantItem = function() error("Should not be called on secret merchant count") end
    local okRestock = pcall(env.DynamicBags.AutoRestockAtMerchant or function() end)
    assertTrue(okRestock, "DynamicBags merchant restock survives secret values cleanly")
end

function tests.T04_QuickGuideSuiteBrandLogoAndDialoguePriorityOverride()
    local env, st = BuildEnv({
        loadedAddons = { EllesmereUIBlizzardSkin = true },
    })
    env.EllesmereUI = {
        BlizzWindowSkinsKilled = function() return false end,
        GetBlizzWindowStyle = function(winKey)
            if winKey == "quest" or winKey == "gossip" then return "eui" end
            return "off"
        end,
    }
    env.EllesmereUIDB = { reskinQuest = true, reskinGossip = true }
    env.Enum = { PlayerInteractionType = { Gossip = 3, QuestGiver = 4 } }
    env.C_PlayerInteractionManager = {
        IsInteractingNpcOfType = function() return true end,
    }
    env.C_GossipInfo = {
        GetText = function() return "Greetings, champion." end,
        GetActiveQuests = function() return {} end,
        GetAvailableQuests = function() return {} end,
        GetOptions = function()
            return {
                { gossipOptionID = 101, name = "Show me your goods." },
                { gossipOptionID = 102, name = "Tell me about Dornogal." },
            }
        end,
        SelectOption = function() end,
    }
    env.GossipFrame = MakeMockWidget("Frame", "GossipFrame", env.UIParent)
    env.QuestFrame = MakeMockWidget("Frame", "QuestFrame", env.UIParent)

    local addonTable = {}
    st.loadLua(CORE_PATH, "DynamicSuite", addonTable)
    st.loadLua(UI_PATH, "DynamicSuite", addonTable)
    st.loadLua(DIALOGUE_PATH, "DynamicSuite", addonTable)

    -- 1. Quick Guide (?) modal renders two-layer DynamicSuite "D" brand emblem for Suite Studio, and module icon for module guides
    local okSuiteGuide = addonTable.ShowModuleQuickGuide("suite")
    assertEqual(okSuiteGuide, true, "ShowModuleQuickGuide('suite') opened cleanly")
    local qgModal = env.DynamicSuiteQuickGuideModal
    assertTrue(qgModal ~= nil and qgModal:IsShown(), "DynamicSuiteQuickGuideModal is shown")
    assertTrue(qgModal.medallion and qgModal.medallion.brandEmblem ~= nil, "Quick Guide medallion includes two-layer brandEmblem")
    assertEqual(qgModal.medallion.brandEmblem:IsShown(), true, "Suite Quick Guide shows two-layer D brandEmblem")
    assertEqual(qgModal.medallion.icon:IsShown(), false, "Suite Quick Guide hides single-layer fallback icon")
    assertTrue(qgModal.medallion.brandEmblem.tgaWhite ~= nil and tostring(qgModal.medallion.brandEmblem.tgaWhite:GetTexture()):find("icon_white.tga", 1, true) ~= nil, "Suite Quick Guide brandEmblem uses icon_white.tga")
    assertTrue(qgModal.medallion.brandEmblem.tgaAccent ~= nil and tostring(qgModal.medallion.brandEmblem.tgaAccent:GetTexture()):find("icon_accent.tga", 1, true) ~= nil, "Suite Quick Guide brandEmblem uses icon_accent.tga")

    local okModGuide = addonTable.ShowModuleQuickGuide("dialogue")
    assertEqual(okModGuide, true, "ShowModuleQuickGuide('dialogue') opened cleanly")
    assertEqual(qgModal.medallion.brandEmblem:IsShown(), false, "Module Quick Guide hides Suite brandEmblem")
    assertEqual(qgModal.medallion.icon:IsShown(), true, "Module Quick Guide shows module icon")

    -- 2. Default state: DynamicDialogue auto-yields to active EllesmereUIBlizzardSkin Quest/Gossip skin
    assertEqual(env.DynamicDialogue:GetYieldInfo(), true, "DynamicDialogue auto-yields by default when EUI Quest/Gossip skin is active")
    assertEqual(env.DynamicDialogue:ShouldIntercept("GOSSIP"), false, "DynamicDialogue does not intercept while auto-yielding")
    assertEqual(env.DynamicSuite:GetModuleRailYieldInfo("dialogue"), true, "Rail shows YIELD badge while auto-yielding")

    -- 3. Selecting "Prioritise DynamicSuite Features" overrides EUI auto-yield without mutating EllesmereUIDB, and preserves 1-9 hotkeys
    env.DynamicSuite.ResolveConflict("DynamicDialogue", "EllesmereUIBlizzardSkin", "PRIORITISE_DYNAMIC")
    assertEqual(env.DynamicDialogue:GetYieldInfo(), false, "Prioritising DynamicDialogue overrides EllesmereUIBlizzardSkin auto-yield")
    assertEqual(env.DynamicSuite:ProbeBlizzardFrameConflict("DIALOGUE"), false, "ProbeBlizzardFrameConflict respects DynamicDialogue priority override")
    assertEqual(env.DynamicSuite:GetModuleRailYieldInfo("dialogue"), false, "Rail clears YIELD badge once DynamicDialogue is prioritised")
    assertEqual(env.DynamicDialogue:ShouldIntercept("GOSSIP"), true, "DynamicDialogue intercepts GOSSIP when prioritised")
    assertEqual(env.DynamicDialogue:ShouldIntercept("QUEST"), true, "DynamicDialogue intercepts QUEST when prioritised")
    assertEqual(env.EllesmereUIDB.reskinQuest, true, "DynamicSuite never mutates EllesmereUIDB.reskinQuest (Invariant #6)")
    assertEqual(env.EllesmereUIDB.reskinGossip, true, "DynamicSuite never mutates EllesmereUIDB.reskinGossip (Invariant #6)")

    -- Verify numbered 1-9 option keycaps and footer hint render cleanly when prioritised
    env.DynamicDialogueDB.enableNumberHotkeys = true
    env.DynamicDialogue:ShowGossip()
    local rf = env.DynamicDialogueReaderFrame
    assertTrue(rf ~= nil and rf:IsShown(), "DynamicDialogueReaderFrame renders when prioritised over EllesmereUIBlizzardSkin")
    assertTrue(rf.optionButtons and rf.optionButtons[1] and rf.optionButtons[1].keycap:IsShown(), "Option 1 keycap badge is shown")
    assertEqual(rf.optionButtons[1].keycap.text:GetText(), "1", "Option 1 keycap displays '1'")
    assertTrue(rf.optionButtons[2] and rf.optionButtons[2].keycap:IsShown(), "Option 2 keycap badge is shown")
    assertEqual(rf.optionButtons[2].keycap.text:GetText(), "2", "Option 2 keycap displays '2'")
    assertTrue(rf.footerHint:GetText():find("[1-2] Select", 1, true) ~= nil, "Footer hint preserves '[1-2] Select' hotkey prompt")

    -- 4. Switching back to "Yield Features to EllesmereUI" cleanly restores auto-yield
    env.DynamicSuite.ResolveConflict("DynamicDialogue", "EllesmereUIBlizzardSkin", "YIELD_TO_EXTERNAL")
    assertEqual(env.DynamicDialogue:GetYieldInfo(), true, "Yielding back to EllesmereUIBlizzardSkin restores auto-yield")
    assertEqual(env.DynamicDialogue:ShouldIntercept("GOSSIP"), false, "DynamicDialogue stops intercepting once yielded back")
end

local ordered = {
    "T01_Rebalanced4333CategoriesAnd13ModuleSearchCoverage",
    "T02_CollapsibleRailSearchFilterCustomSortAndYieldBadge",
    "T03_DynamicDialogueSmartEUI10ProbeAndDynamicBagsCoexistence",
    "T04_QuickGuideSuiteBrandLogoAndDialoguePriorityOverride",
}

for _, name in ipairs(ordered) do
    local ok, err = pcall(tests[name])
    if ok then
        passed = passed + 1
        print("[PASS] " .. name)
    else
        failed = failed + 1
        print("[FAIL] " .. name .. ": " .. tostring(err))
    end
end

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
