-- ============================================================================
-- Headless Lua 5.1 Regression Suite: DynamicTalent Edit & Binds Usability Pass
-- Verifies:
--   1. Multi-select target checkbox dropdown (DynamicTalentDockTargetDrop)
--      across Raid (with N/H/M difficulty subsets and partial indicators),
--      M+ (with key tiers), PvP, and Zones (delves, outdoor, dungeons, raid).
--   2. Auto-save on checkbox click without closing dropdown, Select All / Clear
--      (preserving other builds' binds), and reassignment tags + clean Raid
--      difficulty splitting without duplicate keys.
--   3. Scannable bind list: Raid [N/H/M] / [H/M] tags, omitted "-> <Build>"
--      in This Build mode, included "-> <Build>" in All Spec Binds mode, and
--      human-readable PvP/Zone labels.
--   4. Clear Create (+ New -> Save New Build) vs Update (Update Build) flow
--      and inline two-click Delete -> Confirm? without StaticPopupDialogs.
-- Pure ASCII Only.
-- ============================================================================

local CORE_PATH   = "DynamicSuite/DynamicSuite_Core.lua"
local TALENT_PATH = "DynamicSuite/Modules/DynamicTalent.lua"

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
        _width = 326,
        _height = 24,
        _level = 10,
        _strata = "MEDIUM",
        _text = "",
        _fontSize = 11,
        _scripts = {},
        _points = {},
        _children = {},
        _focused = false,
        _enabled = true,
        _vScroll = 0,
    }
    function w:GetObjectType() return self._type end
    function w:GetName() return self._name end
    function w:GetParent() return self._parent end
    function w:SetParent(p) self._parent = p end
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
    function w:SetSize(wd, ht) self._width = wd; self._height = ht end
    function w:SetWidth(wd) self._width = wd end
    function w:SetHeight(ht) self._height = ht end
    function w:GetWidth() return self._width end
    function w:GetHeight() return self._height end
    function w:GetBottom() return 420 end
    function w:GetTop() return 600 end
    function w:GetEffectiveScale() return self._scale end
    function w:SetScale(sc) self._scale = sc or 1 end
    function w:SetAlpha(a) self._alpha = a or 1 end
    function w:GetAlpha() return self._alpha end
    function w:SetPoint(...) self._points[#self._points + 1] = { ... } end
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
    function w:EnableMouse() end
    function w:EnableMouseWheel() end
    function w:SetClipsChildren() end
    function w:RegisterForDrag() end
    function w:RegisterForClicks() end
    function w:SetBackdrop(bd) self._backdrop = bd end
    function w:SetBackdropColor(...) self._bgColor = { ... } end
    function w:SetBackdropBorderColor(...) self._bdrColor = { ... } end
    function w:SetTexture(t) self._texture = t end
    function w:SetColorTexture(...) self._colorTex = { ... } end
    function w:SetVertexColor(...) self._vertexColor = { ... } end
    function w:SetTexCoord() end
    function w:SetSnapToPixelGrid() end
    function w:SetTexelSnappingBias() end
    function w:SetBlendMode() end
    function w:SetText(t)
        self._text = tostring(t or "")
        if self._type == "EditBox" and self._scripts.OnTextChanged then
            self._scripts.OnTextChanged(self, false)
        end
    end
    function w:GetText() return self._text end
    function w:GetStringWidth() return #self._text * 6 end
    function w:SetTextColor(...) self._textColor = { ... } end
    function w:SetJustifyH() end
    function w:SetJustifyV() end
    function w:SetWordWrap() end
    function w:SetNonSpaceWrap() end
    function w:SetMaxLines() end
    function w:SetFont(p, sz, fl) self._hasFont = true; self._fontPath = p; self._fontSize = sz or 11; self._fontFlags = fl or "" end
    function w:GetFont() return self._fontPath or "Fonts\\FRIZQT__.TTF", self._fontSize or 11, self._fontFlags or "" end
    function w:SetAutoFocus() end
    function w:SetMultiLine() end
    function w:SetMaxLetters() end
    function w:SetTextInsets() end
    function w:SetFocus() self._focused = true end
    function w:ClearFocus() self._focused = false end
    function w:HasFocus() return self._focused == true end
    function w:HighlightText() end
    function w:SetCursorPosition() end
    function w:Enable() self._enabled = true end
    function w:Disable() self._enabled = false end
    function w:IsEnabled() return self._enabled end
    function w:IsMouseOver() return false end
    function w:Raise() end
    function w:SetScrollChild(c) self._scrollChild = c end
    function w:GetScrollChild() return self._scrollChild end
    function w:SetVerticalScroll(v) self._vScroll = v or 0 end
    function w:GetVerticalScroll() return self._vScroll or 0 end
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
    function w:RegisterEvent() end
    function w:UnregisterEvent() end
    function w:UnregisterAllEvents() end
    function w:CreateTexture(nm)
        local t = MakeMockWidget("Texture", nm, self)
        self._children[#self._children + 1] = t
        return t
    end
    function w:CreateFontString(nm, _, tmpl)
        local fs = MakeMockWidget("FontString", nm, self, tmpl)
        self._children[#self._children + 1] = fs
        return fs
    end
    function w:GetChildren() return unpack(self._children) end
    return w
end

local function BuildEnv()
    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env
    env.UIParent = MakeMockWidget("Frame", "UIParent", nil)
    env.UISpecialFrames = {}
    env.StaticPopupDialogs = {}
    env.SlashCmdList = {}
    env.CHAT_FRAMES = {}
    env.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
    env.GameTooltip = MakeMockWidget("GameTooltip", "GameTooltip", env.UIParent)
    env.GameTooltip.SetOwner = function() end
    env.GameTooltip.ClearLines = function() end
    env.GameTooltip.AddLine = function() end
    env.GameTooltip.AddDoubleLine = function() end

    env.PlayerSpellsFrame = MakeMockWidget("Frame", "PlayerSpellsFrame", env.UIParent)
    env.PlayerSpellsFrame.TalentsFrame = MakeMockWidget("Frame", "PlayerSpellsTalentsFrame", env.PlayerSpellsFrame)
    env.PlayerSpellsFrame:Show()
    env.PlayerSpellsFrame.TalentsFrame:Show()

    env.CreateFrame = function(ft, nm, parent, tmpl)
        local f = MakeMockWidget(ft, nm, parent, tmpl)
        if nm and nm ~= "" then env[nm] = f end
        return f
    end
    env.hooksecurefunc = function() end
    env.InCombatLockdown = function() return false end
    env.UnitAffectingCombat = function() return false end
    env.UnitClass = function() return "Paladin", "PALADIN", 2 end
    env.UnitName = function() return "Dentee" end
    env.GetRealmName = function() return "Frostmourne" end
    env.GetSpecialization = function() return 1 end
    env.GetSpecializationInfo = function() return 70, "Retribution", "", 135873, "DAMAGER" end
    env.GetTime = function() return 1000 end
    env.GetCursorPosition = function() return 400, 400 end
    env.IsMouseButtonDown = function() return false end
    env.IsShiftKeyDown = function() return false end
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.PlaySound = function() end
    env.PlaySoundFile = function() end
    env.issecretvalue = function() return false end
    env.canaccessvalue = function() return true end
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
    local function copyTbl(src)
        if type(src) ~= "table" then return src end
        local dst = {}
        for k, v in pairs(src) do dst[k] = copyTbl(v) end
        return dst
    end
    env.CopyTable = copyTbl
    env.strtrim = function(s) return tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "") end
    env.C_Timer = {
        After = function() end,
        NewTicker = function() return { Cancel = function() end } end,
    }
    env.C_AddOns = {
        GetAddOnMetadata = function() return "2.12.0" end,
        IsAddOnLoaded = function() return true end,
    }
    env.C_ClassTalents = {
        GetActiveConfigID = function() return 101 end,
        GetActiveHeroTalentSpec = function() return nil end,
        GetHeroTalentSpecsForClassSpec = function() return {} end,
        GetLastSelectedSavedConfigID = function() return 101 end,
        GetConfigIDsBySpecID = function() return {} end,
    }
    env.C_Traits = {
        GenerateImportString = function() return "CYEAAAAAAAAAAAAAAAAAAAAAAAAAAAAQzY2mZmZmtZmZmxMAAAAAAzMzyMzsMzMzMjxMzsNAAAAAWmZmZbmZ2mZmtBGAA" end,
        GetConfigInfo = function() return { ID = 101, name = "Live", treeIDs = { 1 } } end,
    }
    env.C_ChallengeMode = {
        GetMapTable = function() return { 501, 502, 503 } end,
        GetMapUIInfo = function(id)
            local names = { [501] = "Magisters' Terrace", [502] = "Maisara Caverns", [503] = "Windrunner Spire" }
            return names[id], id, 1800, 123456
        end,
    }
    env.C_Map = { GetBestMapForUnit = function() return 0 end }
    env.GetInstanceInfo = function() return "Silvermoon", "none", 0, "", 0, 0, false, 0 end
    env.C_Sound = {}
    env.SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 856, IG_MAINMENU_OPTION_CHECKBOX_OFF = 857 }
    env.GameFontNormal = MakeMockWidget("FontString", "GameFontNormal", nil)
    env.GameFontHighlight = MakeMockWidget("FontString", "GameFontHighlight", nil)
    env.GameFontHighlightSmall = MakeMockWidget("FontString", "GameFontHighlightSmall", nil)
    env.GameFontNormalSmall = MakeMockWidget("FontString", "GameFontNormalSmall", nil)
    env.GameFontNormalLarge = MakeMockWidget("FontString", "GameFontNormalLarge", nil)

    local addonTable = {}
    local function loadLua(path)
        local chunk, err = loadfile(path)
        assertTrue(chunk ~= nil, "Failed to load " .. path .. ": " .. tostring(err))
        setfenv(chunk, env)
        chunk("DynamicSuite", addonTable)
    end
    loadLua(CORE_PATH)
    loadLua(TALENT_PATH)

    local dt = env.DynamicTalent
    dt:InitDB()
    -- Isolate Edit & Binds UI tests from binary C_Traits bit-decoding
    dt.DecodeTalentImportString = function(_, s)
        if type(s) == "string" and #s >= 10 then
            return { specID = 70, nodes = {} }
        end
        return nil, "Invalid string"
    end
    -- Seed clean test builds directly into the active spec library
    local specID = dt:GetActiveSpecID()
    assertEqual(specID, 70, "Active specID is 70")
    dt.db.talentStringLibrary = dt.db.talentStringLibrary or {}
    dt.db.talentStringLibrary[specID] = {}
    local ok1, msg1, buildA = dt:ImportTalentString("Raid ST", "CYEAAAAAAAAAAAAAAAAAAAAAAAAAAAAQzY2mZmZmtZmZmxMAAAAAAzMzyMzsMzMzMjxMzsNAAAAAWmZmZbmZ2mZmtBGAA", "Raid")
    local ok2, msg2, buildB = dt:ImportTalentString("Raid Cleave", "CYEAAAAAAAAAAAAAAAAAAAAAAAAAAAAQzY2mZmZmtZmZmxMAAAAAAzMzyMzsMzMzMjxMzsNAAAAAWmZmZbmZ2mZmtBGBB", "Raid")
    assertTrue(ok1 and buildA ~= nil, "Imported Build A: " .. tostring(msg1))
    assertTrue(ok2 and buildB ~= nil, "Imported Build B: " .. tostring(msg2))

    dt:RefreshTalentDock()
    local dock = dt.talentDock or env.DynamicTalentLoadoutsDock
    assertTrue(dock ~= nil, "Talent dock created")
    dock.dockMode = "EDIT"
    dock.dockEditEntry = buildA
    dt:RefreshTalentDock()
    local pane = dock.editPane
    assertTrue(pane ~= nil, "Edit pane created")
    pane:Refresh(buildA, false)

    return env, dt, dock, pane, buildA, buildB, specID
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

-- Test 1: Raid multi-select checkbox dropdown, auto-save without closing, summary label, Select All
RunTest("T01_RaidMultiSelectCheckboxAutoSaveAndSelectAll", function()
    local env, dt, dock, pane, buildA, _, specID = BuildEnv()
    pane:SetBindMode("RAID")
    assertTrue(pane.tgtDropBtn ~= nil and pane.tgtDropBtn.chev ~= nil, "Target dropdown trigger with chevron exists")
    assertTrue(pane.subDiffRow:IsShown(), "Difficulty row shown on Raid scope")

    -- Open DynamicTalentDockTargetDrop
    pane.tgtDropBtn:GetScript("OnClick")(pane.tgtDropBtn)
    local drop = env.DynamicTalentDockTargetDrop
    assertTrue(drop ~= nil and drop:IsShown(), "DynamicTalentDockTargetDrop opens on trigger click")

    -- Check UISpecialFrames registration
    local inSpecial = false
    for _, n in ipairs(env.UISpecialFrames) do
        if n == "DynamicTalentDockTargetDrop" then inSpecial = true; break end
    end
    assertTrue(inSpecial, "DynamicTalentDockTargetDrop registered in UISpecialFrames for Esc dismissal")

    -- Find first two BOSS rows (row 1 is ALL_RAID, rows 2 and 3 are specific bosses)
    local bossRow1 = drop.rows[2]
    local bossRow2 = drop.rows[3]
    assertTrue(bossRow1 and bossRow1._item and bossRow1._item.kind == "BOSS", "Row 2 is a Raid boss")
    assertTrue(bossRow2 and bossRow2._item and bossRow2._item.kind == "BOSS", "Row 3 is a Raid boss")

    -- Click both rows in one go -> dropdown MUST stay open and auto-save both
    bossRow1:GetScript("OnClick")(bossRow1)
    assertTrue(drop:IsShown(), "Dropdown stays open after ticking first boss")
    bossRow2:GetScript("OnClick")(bossRow2)
    assertTrue(drop:IsShown(), "Dropdown stays open after ticking second boss")

    local bMap = dt.db.talentBossMap[specID]
    local k1 = bossRow1._item.name:lower() .. "|NHM"
    local k2 = bossRow2._item.name:lower() .. "|NHM"
    assertTrue(bMap[k1] ~= nil and bMap[k1].loadoutName == "Raid ST", "Boss 1 auto-saved with N/H/M")
    assertTrue(bMap[k2] ~= nil and bMap[k2].loadoutName == "Raid ST", "Boss 2 auto-saved with N/H/M")
    assertTrue(pane.tgtDropBtn.txt:GetText():find("(2 bound)", 1, true) ~= nil, "Closed trigger summary shows (2 bound)")

    -- Select All binds all specific Raid bosses
    drop.selectAllBtn:GetScript("OnClick")(drop.selectAllBtn)
    assertTrue(drop:IsShown(), "Dropdown stays open after Select All")
    assertTrue(pane.tgtDropBtn.txt:GetText():find("(All ", 1, true) ~= nil, "Summary shows (All N) after Select All")

    -- Clear unbinds all Raid targets for Build A
    drop.clearBtn:GetScript("OnClick")(drop.clearBtn)
    assertTrue(pane.tgtDropBtn.txt:GetText():find("Select Raid Bosses", 1, true) ~= nil, "Summary resets after Clear")
end)

-- Test 2: Raid partial difficulty indicator & clean difficulty reassignment without duplicates
RunTest("T02_RaidPartialDifficultyAndReassignment", function()
    local env, dt, dock, pane, buildA, buildB, specID = BuildEnv()
    pane:SetBindMode("RAID")
    local tgts = pane.GetTargetsForMode()
    local boss1 = tgts[2]
    local boss3 = tgts[4]
    assertTrue(boss1 and boss1.kind == "BOSS" and boss3 and boss3.kind == "BOSS", "Boss targets available")

    -- Bind boss1 on N/H/M to Build A
    pane:SetDiffState({ normal = true, heroic = true, mythic = true })
    pane:ToggleTargetBind(boss1)
    -- Bind boss3 on H/M only to Build A
    pane:SetDiffState({ normal = false, heroic = true, mythic = true })
    pane:ToggleTargetBind(boss3)

    -- Switch active pills back to N/H/M -> boss3 must be PARTIAL with partialMask "H/M"
    pane:SetDiffState({ normal = true, heroic = true, mythic = true })
    local st3 = pane:GetTargetBindState(boss3, buildA)
    assertEqual(st3.state, "PARTIAL", "Boss 3 bound on H/M is PARTIAL under N/H/M selection")
    assertEqual(st3.partialMask, "H/M", "Boss 3 partialMask is H/M")

    -- Open dropdown and confirm partial pip + [H/M] tag render on boss3 row
    pane.tgtDropBtn:GetScript("OnClick")(pane.tgtDropBtn)
    local drop = env.DynamicTalentDockTargetDrop
    local rw3 = drop.rows[4]
    assertTrue(rw3.chkPartial:IsShown(), "Partial amber bar shown on Boss 3 checkbox")
    assertTrue(rw3.tag:GetText():find("[H/M]", 1, true) ~= nil, "Partial [H/M] tag shown on Boss 3 row")
    dt:CloseDockTargetDropdown()

    -- Switch to Build B with only Mythic active -> boss1 should show OTHER with (Raid ST)
    pane:Refresh(buildB, false)
    pane:SetDiffState({ normal = false, heroic = false, mythic = true })
    local st1ForB = pane:GetTargetBindState(boss1, buildB)
    assertEqual(st1ForB.state, "OTHER", "Boss 1 reports OTHER for Build B")
    assertEqual(st1ForB.otherBuildName, "Raid ST", "Boss 1 reports Raid ST as current owner")

    -- Open dropdown on Build B -> verify muted (Raid ST) tag before clicking, then click to reassign Mythic only
    pane.tgtDropBtn:GetScript("OnClick")(pane.tgtDropBtn)
    local rw1 = drop.rows[2]
    assertTrue(rw1.tag:GetText():find("(Raid ST)", 1, true) ~= nil, "Muted (Raid ST) reassignment tag shown before clicking")
    rw1:GetScript("OnClick")(rw1)

    -- Verify Build B has boss1|M and Build A cleanly retains boss1|NH (no duplicate keys!)
    local bMap = dt.db.talentBossMap[specID]
    local kM = boss1.name:lower() .. "|M"
    local kNH = boss1.name:lower() .. "|NH"
    local kNHM = boss1.name:lower() .. "|NHM"
    assertEqual(bMap[kNHM], nil, "Old NHM key removed cleanly on split")
    assertTrue(bMap[kM] ~= nil and bMap[kM].loadoutName == "Raid Cleave", "Build B holds Mythic key")
    assertTrue(bMap[kNH] ~= nil and bMap[kNH].loadoutName == "Raid ST", "Build A retains Normal/Heroic key")
end)

-- Test 3: M+, PvP, and Zones scopes (including fixed outdoor/delves keys) & scoped Clear
RunTest("T03_MPlusPvPAndZonesScopesWithSafeClear", function()
    local env, dt, dock, pane, buildA, buildB, specID = BuildEnv()

    -- M+ scope: assign Dungeon 1 to Build B, then Select All + Clear on Build A must preserve Build B's bind
    pane:SetBindMode("MPLUS")
    assertTrue(pane.subDiffRow:IsShown(), "Key Tier row shown on M+ scope")
    local mTgts = pane.GetTargetsForMode()
    assertTrue(#mTgts >= 2, "M+ targets populated")
    pane:Refresh(buildB, false)
    pane:ToggleTargetBind(mTgts[2]) -- Bind dungeon 1 to Build B
    pane:Refresh(buildA, false)
    pane:SetKeyTier("HIGH")
    pane:ToggleTargetBind(mTgts[3]) -- Bind dungeon 2 (+10+) to Build A
    assertTrue(dt.db.talentDungeonMap[specID][mTgts[3].name:lower() .. "|HIGH"] ~= nil, "Dungeon 2 bound on HIGH tier")
    pane:SetKeyTier("ANY")
    pane:SelectAllTargets()
    assertTrue(pane.tgtDropBtn.txt:GetText():find("(All ", 1, true) ~= nil, "M+ Select All updates summary to (All N)")
    pane:ClearScopeTargets()
    assertTrue(pane.tgtDropBtn.txt:GetText():find("Select M+ Dungeons", 1, true) ~= nil, "M+ Clear resets Build A summary")

    -- PvP scope: subDiffRow hidden, Arena & Battlegrounds auto-save and Clear cleanly
    pane:SetBindMode("PVP")
    assertTrue(not pane.subDiffRow:IsShown(), "Difficulty/Tier row hidden on PvP scope")
    local pTgts = pane.GetTargetsForMode()
    pane:ToggleTargetBind(pTgts[2]) -- arena
    pane:ToggleTargetBind(pTgts[3]) -- bg
    assertTrue(dt.db.talentPvPMap[specID].arena ~= nil, "Arena bound")
    assertTrue(dt.db.talentPvPMap[specID].bg ~= nil, "Battlegrounds bound")
    assertTrue(pane.tgtDropBtn.txt:GetText():find("(2 bound)", 1, true) ~= nil, "PvP summary shows (2 bound)")
    pane:ClearScopeTargets()
    assertEqual(dt.db.talentPvPMap[specID].arena, nil, "Arena cleared")
    assertEqual(dt.db.talentPvPMap[specID].bg, nil, "Battlegrounds cleared")

    -- Zones scope: subDiffRow hidden, delves & outdoor save into talentZoneMap cleanly
    pane:SetBindMode("ZONES")
    assertTrue(not pane.subDiffRow:IsShown(), "Difficulty/Tier row hidden on Zones scope")
    local zTgts = pane.GetTargetsForMode()
    assertEqual(zTgts[1].key, "delves", "Zone 1 key is delves")
    assertEqual(zTgts[2].key, "outdoor", "Zone 2 key is outdoor (matches SetZoneDefaults)")
    pane:ToggleTargetBind(zTgts[1]) -- delves
    pane:ToggleTargetBind(zTgts[2]) -- outdoor
    assertTrue(dt.db.talentZoneMap[specID].delves ~= nil, "Delves bound in talentZoneMap")
    assertTrue(dt.db.talentZoneMap[specID].outdoor ~= nil, "Open World bound as outdoor in talentZoneMap")
    assertTrue(pane.tgtDropBtn.txt:GetText():find("(2 bound)", 1, true) ~= nil, "Zones summary shows (2 bound)")
    pane:ClearScopeTargets()
    assertEqual(dt.db.talentZoneMap[specID].delves, nil, "Delves cleared")
    assertEqual(dt.db.talentZoneMap[specID].outdoor, nil, "Outdoor cleared")
end)

-- Test 4: Scannable bind list formatting (This Build vs All Spec Binds)
RunTest("T04_ScannableBindListFormatting", function()
    local env, dt, dock, pane, buildA, buildB = BuildEnv()
    pane:SetBindMode("RAID")
    local rTgts = pane.GetTargetsForMode()
    pane:SetDiffState({ normal = false, heroic = true, mythic = true })
    pane:ToggleTargetBind(rTgts[2]) -- Build A: Boss 1 [H/M]

    pane:SetBindMode("PVP")
    local pTgts = pane.GetTargetsForMode()
    pane:ToggleTargetBind(pTgts[2]) -- Build A: Arena

    pane:SetBindMode("ZONES")
    local zTgts = pane.GetTargetsForMode()
    pane:ToggleTargetBind(zTgts[2]) -- Build A: Open World

    -- Also bind Boss 2 on Build B
    pane:Refresh(buildB, false)
    pane:SetBindMode("RAID")
    pane:SetDiffState({ normal = true, heroic = true, mythic = true })
    pane:ToggleTargetBind(rTgts[3])

    -- View This Build for Build A
    pane:Refresh(buildA, false)
    pane:SetScopeFilter("BUILD")
    local row1 = pane.bindRows[1].txt:GetText()
    local row2 = pane.bindRows[2].txt:GetText()
    local row3 = pane.bindRows[3].txt:GetText()
    assertTrue(row1:find("[H/M]", 1, true) ~= nil, "Raid row includes compact [H/M] difficulty tag")
    assertTrue(row1:find("->", 1, true) == nil, "This Build mode omits redundant -> <Build Name> on Raid row")
    assertTrue(row2:find("PvP: Arena", 1, true) ~= nil and row2:find("->", 1, true) == nil, "PvP row uses readable Arena label without arrow")
    assertTrue(row3:find("Zone: Open World", 1, true) ~= nil and row3:find("->", 1, true) == nil, "Zone row uses readable Open World label without arrow")

    -- Switch to All Spec Binds -> must include "-> <Build Name>" and show Build B's row too
    pane:SetScopeFilter("SPEC")
    local foundA, foundB = false, false
    for _, br in ipairs(pane.bindRows) do
        if br:IsShown() then
            local tx = br.txt:GetText()
            if tx:find("[H/M]", 1, true) and tx:find("-> Raid ST", 1, true) then foundA = true end
            if tx:find("[N/H/M]", 1, true) and tx:find("-> Raid Cleave", 1, true) then foundB = true end
        end
    end
    assertTrue(foundA, "All Spec Binds shows Build A row with [H/M] and -> Raid ST")
    assertTrue(foundB, "All Spec Binds shows Build B row with [N/H/M] and -> Raid Cleave")
end)

-- Test 5: + New create flow vs Update flow & inline two-click Delete (zero StaticPopupDialogs)
RunTest("T05_CreateVsUpdateAndInlineDelete", function()
    local env, dt, dock, pane, buildA, _, specID = BuildEnv()
    assertEqual(pane.saveBtn.txt:GetText(), "Update Build", "Existing build shows Update Build")
    assertTrue(pane.deleteBtn:IsShown(), "Delete button shown when editing an existing build")

    -- Click + New -> switches cleanly to Create mode without overwriting Build A
    pane.newBuildBtn:GetScript("OnClick")(pane.newBuildBtn)
    assertEqual(dock.dockEditEntry, nil, "+ New clears dockEditEntry")
    assertEqual(pane.nameEB:GetText(), "", "+ New clears name field")
    assertEqual(pane.strEB:GetText(), "", "+ New clears import string field")
    assertEqual(pane.saveBtn.txt:GetText(), "Save New Build", "Create mode shows Save New Build")
    assertTrue(not pane.deleteBtn:IsShown(), "Delete button hidden in Create mode")

    -- Save a new build
    pane.nameEB:SetText("M+ Burst")
    pane.strEB:SetText("CYEAAAAAAAAAAAAAAAAAAAAAAAAAAAAQzY2mZmZmtZmZmxMAAAAAAzMzyMzsMzMzMjxMzsNAAAAAWmZmZbmZ2mZmtBGCC")
    pane.saveBtn:GetScript("OnClick")(pane.saveBtn)
    assertTrue(dock.dockEditEntry ~= nil and dock.dockEditEntry.name == "M+ Burst", "New build created and selected")
    assertEqual(buildA.name, "Raid ST", "Original Build A was not overwritten")
    assertEqual(#dt.db.talentStringLibrary[specID], 3, "Library now has 3 builds")

    -- Click Delete once -> enters inline confirmation without deleting or touching StaticPopupDialogs
    pane.deleteBtn:GetScript("OnClick")(pane.deleteBtn)
    assertEqual(pane.deleteBtn.txt:GetText(), "Confirm?", "First Delete click switches to Confirm?")
    assertEqual(#dt.db.talentStringLibrary[specID], 3, "Build not deleted on first click")
    assertEqual(next(env.StaticPopupDialogs), nil, "StaticPopupDialogs remains completely untouched (zero taint)")

    -- Click Confirm? -> deletes build cleanly
    pane.deleteBtn:GetScript("OnClick")(pane.deleteBtn)
    assertEqual(#dt.db.talentStringLibrary[specID], 2, "Second click deletes the build cleanly")
    assertEqual(dock.dockEditEntry, nil, "Deleted build deselected cleanly")
    assertEqual(pane.saveBtn.txt:GetText(), "Save New Build", "Returns to Create mode after deletion")
end)

-- Test 6: Headless floating capture, Loadouts + auto-capture, context-aware labels & zero-taint guarantee
RunTest("T06_FloatingHeadlessCaptureQuickAddAndZeroTaint", function()
    local env, dt, dock, pane = BuildEnv()
    local toggleCalls, showPanelCalls = 0, 0
    env.TogglePlayerSpellsFrame = function() toggleCalls = toggleCalls + 1 end
    env.ShowUIPanel = function(fr)
        if fr == env.PlayerSpellsFrame then showPanelCalls = showPanelCalls + 1 end
    end

    local activeApiStr = "CYEAAAAAAAAAAAAAAAAAAAAAAAAAAAAQzY2mZmZmtZmZmxMAAAAAAzMzyMzsMzMzMjxMzsNAAAAAWmZmZbmZ2mZmtLIVE"
    local openTreeStr  = "CYEAAAAAAAAAAAAAAAAAAAAAAAAAAAAQzY2mZmZmtZmZmxMAAAAAAzMzyMzsMzMzMjxMzsNAAAAAWmZmZbmZ2mZmtTREE"
    env.C_Traits.GenerateImportString = function(cfgID)
        assertEqual(cfgID, 101, "GenerateImportString called with active configID 101")
        return activeApiStr
    end

    -- 1. Close/nil PlayerSpellsFrame -> open floating dock (zero taint: never calls TogglePlayerSpellsFrame / ShowUIPanel)
    local savedPSF = env.PlayerSpellsFrame
    env.PlayerSpellsFrame = nil
    dt:OpenTalentEditDock(nil, { mode = "EDIT", forceNew = true })
    assertEqual(toggleCalls, 0, "OpenTalentEditDock never calls TogglePlayerSpellsFrame (zero taint)")
    assertEqual(showPanelCalls, 0, "OpenTalentEditDock never calls ShowUIPanel(PlayerSpellsFrame) (zero taint)")
    assertEqual(dock.isFloatingMode, true, "Dock enters floating mode when PlayerSpellsFrame is nil")
    assertTrue(dock.floatHint and dock.floatHint:IsShown(), "Floating hint line shown when floating")
    assertEqual(pane.capBtn.txt:GetText(), "Capture Active Build", "Floating capture button labelled 'Capture Active Build'")

    -- 2. Click Capture Active Build while PlayerSpellsFrame is nil -> populates strEB via C_Traits.GenerateImportString
    pane.strEB:SetText("")
    pane.capBtn:GetScript("OnClick")(pane.capBtn)
    assertEqual(pane.strEB:GetText(), activeApiStr, "Capture Active Build populates import box headlessly")
    assertTrue(pane.saveStatus:GetText():find("Captured active build string", 1, true) ~= nil, "Inline confirmation shown after headless capture")

    -- 3. Switch to Loadouts tab and click '+' (btnQuickAdd) while PlayerSpellsFrame is nil
    dt:OpenTalentEditDock(nil, { mode = "LIST" })
    assertEqual(toggleCalls, 0, "Opening Loadouts mode never calls TogglePlayerSpellsFrame")
    assertEqual(dock.dockMode, "LIST", "Dock switched to LIST mode")
    pane.strEB:SetText("")
    pane.nameEB:SetText("Stale Name")
    dock.btnQuickAdd:GetScript("OnClick")(dock.btnQuickAdd)
    assertEqual(dock.dockMode, "EDIT", "Clicking + switches to EDIT mode")
    assertEqual(dock.dockEditEntry, nil, "Clicking + enters Create mode (dockEditEntry == nil)")
    assertEqual(pane.saveBtn.txt:GetText(), "Save New Build", "Create mode displays Save New Build")
    assertEqual(pane.nameEB:GetText(), "", "Clicking + clears build name ready for input")
    assertEqual(pane.nameEB:HasFocus(), true, "Clicking + focuses build name EditBox")
    assertEqual(pane.strEB:GetText(), activeApiStr, "Clicking + automatically populates import string via headless capture")

    -- 4. Restore and show PlayerSpellsFrame.TalentsFrame with GetLoadoutExportString -> docks cleanly & prefers tree string
    env.PlayerSpellsFrame = savedPSF
    savedPSF:Show()
    savedPSF.TalentsFrame:Show()
    savedPSF.TalentsFrame.GetLoadoutExportString = function() return openTreeStr end
    dt:RefreshTalentDock()
    assertEqual(dock.isFloatingMode, false, "Dock attaches when PlayerSpellsFrame is open")
    assertEqual(dock.floatHint:IsShown(), false, "Floating hint hidden when docked beside Blizzard's Talent Tree")
    assertEqual(pane.capBtn.txt:GetText(), "Capture Current Tree", "Docked capture button labelled 'Capture Current Tree'")
    pane.strEB:SetText("")
    pane.capBtn:GetScript("OnClick")(pane.capBtn)
    assertEqual(pane.strEB:GetText(), openTreeStr, "Docked Capture Current Tree prefers TalentsFrame:GetLoadoutExportString()")
    assertTrue(pane.saveStatus:GetText():find("Captured current talent tree", 1, true) ~= nil, "Docked capture shows tree confirmation")

    -- 5. Secret-value / unavailable fallback displays plain-English status line cleanly without Lua error
    env.PlayerSpellsFrame = nil
    local secretVal = {}
    env.issecretvalue = function(v) return v == secretVal end
    env.C_Traits.GenerateImportString = function() return secretVal end
    dt:InvalidateActiveTalentStringCache()
    pane.strEB:SetText("")
    pane.capBtn:GetScript("OnClick")(pane.capBtn)
    assertEqual(pane.strEB:GetText(), "", "Secret capture value is rejected safely")
    assertTrue(pane.saveStatus:GetText():find("No active talent build", 1, true) ~= nil, "Unavailable capture prints plain-English status line")
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
