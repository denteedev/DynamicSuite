-- ============================================================================
-- Headless Lua 5.1 Regression Suite: DynamicTalent ApplyTalentLibraryEntry Hardening
-- Covers:
--   T1. Reverse/unsorted node order: never calls PurchaseRank/SetSelection while locked
--   T2. Choice/Selection nodes: only call SetSelection when unlocked, never PurchaseRank
--   T3. Free/granted baseline nodes (activeRank/currentRank): skipped cleanly
--   T4. Partial/stalled tree: rolls back via RollbackConfig and never calls CommitConfig
--   T5. CanChangeTalents() == false: aborts before RollbackConfig/ResetTree and prints reason
-- Pure ASCII Only.
-- ============================================================================

local TALENT_PATH = "DynamicSuite/Modules/DynamicTalent.lua"

local passed = 0
local failed = 0

local function assertTrue(cond, msg)
    if not cond then
        failed = failed + 1
        error("ASSERTION FAILED: " .. tostring(msg), 2)
    end
end

local function assertEqual(actual, expected, msg)
    if actual ~= expected then
        failed = failed + 1
        error(string.format("ASSERTION FAILED: %s (expected=%s, actual=%s)",
            tostring(msg), tostring(expected), tostring(actual)), 2)
    end
end

local function CreateHarness(scenario)
    scenario = scenario or {}
    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env

    local calls = {
        rollback = 0,
        resetTree = 0,
        commit = 0,
        purchaseRank = {},
        setSelection = {},
        lockedViolations = {},
        printLog = {},
    }

    local state = {
        configID = 1001,
        treeID = 2001,
        specID = 105,
        canChangeTalents = true,
        canChangeSecond = scenario.canChangeSecond,
        canChangeReason = scenario.canChangeReason,
        nodes = {},
        commitResult = true,
    }
    if scenario.canChangeTalents ~= nil then state.canChangeTalents = scenario.canChangeTalents end
    if scenario.commitResult ~= nil then state.commitResult = scenario.commitResult end

    for id, nd in pairs(scenario.nodes or {}) do
        local copy = {}
        for k, v in pairs(nd) do
            if type(v) == "table" then
                local tc = {}
                for tk, tv in pairs(v) do tc[tk] = tv end
                copy[k] = tc
            else
                copy[k] = v
            end
        end
        state.nodes[id] = copy
    end

    local function RefreshDynamicLocks()
        for _, nd in pairs(state.nodes) do
            if type(nd.requiresNodeID) == "number" then
                local req = state.nodes[nd.requiresNodeID]
                local reqMet = req and ((req.ranksPurchased or 0) > 0 or (req.activeRank or 0) > 0 or (req.currentRank or 0) > 0)
                nd.meetsEdgeRequirements = reqMet and true or false
                nd.canPurchaseRank = reqMet and true or false
            end
        end
    end
    RefreshDynamicLocks()

    env.wipe = function(t) if type(t) ~= "table" then return t end; for k in pairs(t) do t[k] = nil end; return t end
    env.tinsert = table.insert
    env.tremove = table.remove
    env.strtrim = function(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
    env.GetTime = function() return 100.0 end
    env.InCombatLockdown = function() return false end
    env.UnitAffectingCombat = function() return false end
    env.UnitCastingInfo = function() return nil end
    env.UnitChannelInfo = function() return nil end
    env.IsShiftKeyDown = function() return false end
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.issecretvalue = function(v) return type(v) == "table" and v.__testSecret == true end
    env.canaccessvalue = function(v) return not (type(v) == "table" and v.__testSecret == true) end
    env.print = function(...)
        local parts = {}
        for i = 1, select("#", ...) do
            parts[#parts + 1] = tostring(select(i, ...))
        end
        table.insert(calls.printLog, table.concat(parts, " "))
    end

    env.UIParent = {
        GetWidth = function() return 1920 end,
        GetHeight = function() return 1080 end,
        GetCenter = function() return 960, 540 end,
        GetEffectiveScale = function() return 1 end,
    }
    env.UISpecialFrames = {}
    env.SlashCmdList = {}
    env.Enum = {
        TraitNodeType = {
            Single = 0,
            Tiered = 1,
            Selection = 2,
            SubTreeSelection = 3,
        },
    }

    local function MakeFrame(frameType, name, parent)
        local f = {
            _type = frameType,
            _name = name,
            _parent = parent,
            _shown = true,
            _scripts = {},
            _events = {},
        }
        function f:SetPoint() end
        function f:ClearAllPoints() end
        function f:SetAllPoints() end
        function f:SetSize() end
        function f:SetWidth() end
        function f:SetHeight() end
        function f:GetWidth() return 220 end
        function f:GetHeight() return 400 end
        function f:SetFrameStrata() end
        function f:SetFrameLevel() end
        function f:GetFrameLevel() return 10 end
        function f:SetAlpha() end
        function f:GetAlpha() return 1 end
        function f:SetBackdrop() end
        function f:SetBackdropColor() end
        function f:SetBackdropBorderColor() end
        function f:EnableMouse() end
        function f:EnableMouseWheel() end
        function f:SetMovable() end
        function f:SetResizable() end
        function f:SetClampedToScreen() end
        function f:RegisterForDrag() end
        function f:RegisterForClicks() end
        function f:Show() self._shown = true end
        function f:Hide() self._shown = false end
        function f:IsShown() return self._shown == true end
        function f:RegisterEvent(ev) self._events[ev] = true end
        function f:RegisterUnitEvent(ev) self._events[ev] = true end
        function f:UnregisterEvent(ev) self._events[ev] = nil end
        function f:SetScript(s, fn) self._scripts[s] = fn end
        function f:HookScript(s, fn)
            local prev = self._scripts[s]
            self._scripts[s] = function(...)
                if prev then prev(...) end
                fn(...)
            end
        end
        function f:CreateTexture()
            return {
                SetPoint = function() end,
                ClearAllPoints = function() end,
                SetAllPoints = function() end,
                SetSize = function() end,
                SetWidth = function() end,
                SetHeight = function() end,
                SetColorTexture = function() end,
                SetTexture = function() end,
                SetTexCoord = function() end,
                SetVertexColor = function() end,
                Show = function() end,
                Hide = function() end,
            }
        end
        function f:CreateFontString()
            return {
                SetPoint = function() end,
                ClearAllPoints = function() end,
                SetJustifyH = function() end,
                SetWordWrap = function() end,
                SetFont = function() end,
                GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end,
                SetText = function() end,
                SetTextColor = function() end,
                Show = function() end,
                Hide = function() end,
            }
        end
        if name then env[name] = f end
        return f
    end

    env.CreateFrame = MakeFrame
    env.C_Timer = { After = function(_, fn) if fn then fn() end end }
    env.C_AddOns = {
        GetAddOnMetadata = function(_, field)
            if field == "Version" then return "2.12.0" end
            return nil
        end,
        IsAddOnLoaded = function() return false end,
    }
    env.C_ChallengeMode = { IsChallengeModeActive = function() return false end }
    env.C_SpecializationInfo = {
        GetSpecialization = function() return 1 end,
        GetSpecializationInfo = function() return state.specID, "Restoration", "", 136041 end,
    }
    env.GetSpecialization = env.C_SpecializationInfo.GetSpecialization
    env.GetSpecializationInfo = env.C_SpecializationInfo.GetSpecializationInfo

    env.C_Traits = {
        RollbackConfig = function()
            calls.rollback = calls.rollback + 1
            return true
        end,
        ResetTree = function()
            calls.resetTree = calls.resetTree + 1
            for _, nd in pairs(state.nodes) do
                if not nd.isBaselineGranted then
                    nd.ranksPurchased = 0
                    nd.currentRank = 0
                    nd.activeRank = 0
                    nd.activeEntry = nil
                end
            end
            RefreshDynamicLocks()
            return true
        end,
        GetNodeInfo = function(_, nodeID)
            RefreshDynamicLocks()
            return state.nodes[nodeID]
        end,
        CanPurchaseRank = function(_, nodeID, entryID)
            RefreshDynamicLocks()
            local nd = state.nodes[nodeID]
            if not nd then return false end
            if nd.canPurchaseApiOverride ~= nil then
                return nd.canPurchaseApiOverride
            end
            return (nd.meetsEdgeRequirements ~= false) and (nd.canPurchaseRank ~= false)
        end,
        SetSelection = function(_, nodeID, entryID)
            RefreshDynamicLocks()
            local nd = state.nodes[nodeID]
            table.insert(calls.setSelection, { nodeID = nodeID, entryID = entryID })
            if not nd or nd.meetsEdgeRequirements == false or nd.canPurchaseRank == false or nd.canPurchaseApiOverride == false then
                table.insert(calls.lockedViolations, "SetSelection on locked node " .. tostring(nodeID))
                return false
            end
            nd.ranksPurchased = 1
            nd.currentRank = 1
            nd.activeRank = 1
            nd.activeEntry = { entryID = entryID, rank = 1 }
            RefreshDynamicLocks()
            return true
        end,
        PurchaseRank = function(_, nodeID)
            RefreshDynamicLocks()
            local nd = state.nodes[nodeID]
            table.insert(calls.purchaseRank, nodeID)
            if not nd or nd.meetsEdgeRequirements == false or nd.canPurchaseRank == false or nd.canPurchaseApiOverride == false then
                table.insert(calls.lockedViolations, "PurchaseRank on locked node " .. tostring(nodeID))
                return false
            end
            nd.ranksPurchased = (nd.ranksPurchased or 0) + 1
            nd.currentRank = nd.ranksPurchased
            nd.activeRank = nd.ranksPurchased
            RefreshDynamicLocks()
            return true
        end,
    }

    env.C_ClassTalents = {
        GetActiveConfigID = function() return state.configID end,
        GetLastSelectedSavedConfigID = function() return state.configID end,
        CanChangeTalents = function()
            return state.canChangeTalents, state.canChangeSecond, state.canChangeReason
        end,
        CommitConfig = function()
            calls.commit = calls.commit + 1
            return state.commitResult
        end,
    }

    local chunk, loadErr = loadfile(TALENT_PATH)
    if not chunk then error("Failed to load DynamicTalent.lua: " .. tostring(loadErr)) end
    setfenv(chunk, env)
    chunk("DynamicSuite", {})

    local dt = env.DynamicTalent
    assertTrue(type(dt) == "table", "DynamicTalent global must be created")
    dt:InitDB()

    -- Stub DecodeTalentImportString for deterministic topological tests
    dt.DecodeTalentImportString = function(_, _)
        return {
            configID = state.configID,
            treeID = state.treeID,
            specID = state.specID,
            entries = scenario.decodedEntries or {},
        }, nil
    end

    return { env = env, dt = dt, calls = calls, state = state }
end

local function RunTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print("[PASS] " .. name)
    else
        failed = failed + 1
        print("[FAIL] " .. name .. "\n       " .. tostring(err))
    end
end

-- ============================================================================
-- T1: Reverse / Unsorted Node Order Never Calls PurchaseRank While Locked
-- ============================================================================
RunTest("T1: Reverse/Unsorted Node Order Respects Prerequisite Gates", function()
    local h = CreateHarness({
        nodes = {
            [101] = { type = 0, maxRanks = 1, ranksPurchased = 0, meetsEdgeRequirements = true, canPurchaseRank = true, entryIDs = { 1001 } },
            [102] = { type = 0, maxRanks = 2, ranksPurchased = 0, requiresNodeID = 101, entryIDs = { 1002 } },
            [103] = { type = 0, maxRanks = 1, ranksPurchased = 0, requiresNodeID = 102, entryIDs = { 1003 } },
        },
        decodedEntries = {
            { nodeID = 103, isPartial = false, isChoice = false },
            { nodeID = 102, isPartial = false, isChoice = false },
            { nodeID = 101, isPartial = false, isChoice = false },
        },
    })

    h.dt:ApplyTalentLibraryEntry({ id = "t1", name = "Raid ST", importString = "DUMMY_STR" })

    assertEqual(#h.calls.lockedViolations, 0, "Must never call PurchaseRank/SetSelection on a locked node")
    assertEqual(#h.calls.purchaseRank, 4, "Must purchase 1 + 2 + 1 = 4 ranks total")
    assertEqual(h.calls.purchaseRank[1], 101, "First purchased node must be unlocked root 101")
    assertEqual(h.calls.purchaseRank[2], 102, "Second purchased node must be 102 rank 1")
    assertEqual(h.calls.purchaseRank[3], 102, "Third purchased node must be 102 rank 2")
    assertEqual(h.calls.purchaseRank[4], 103, "Fourth purchased node must be 103")
    assertEqual(h.calls.commit, 1, "CommitConfig must be called once when all nodes succeed")
end)

-- ============================================================================
-- T2: Choice / Selection Nodes Never Invoke PurchaseRank
-- ============================================================================
RunTest("T2: Choice/Selection Nodes Only Call SetSelection Once Unlocked", function()
    local h = CreateHarness({
        nodes = {
            [201] = { type = 0, maxRanks = 1, ranksPurchased = 0, meetsEdgeRequirements = true, canPurchaseRank = true, entryIDs = { 2001 } },
            [202] = { type = 2, maxRanks = 1, ranksPurchased = 0, requiresNodeID = 201, entryIDs = { 2021, 2022 } },
        },
        decodedEntries = {
            { nodeID = 202, isPartial = false, isChoice = true, choiceIdx = 2 },
            { nodeID = 201, isPartial = false, isChoice = false },
        },
    })

    h.dt:ApplyTalentLibraryEntry({ id = "t2", name = "Choice Build", importString = "DUMMY_STR" })

    assertEqual(#h.calls.lockedViolations, 0, "Choice node must wait until prerequisite is unlocked")
    assertEqual(#h.calls.setSelection, 1, "SetSelection must be called exactly once for choice node 202")
    assertEqual(h.calls.setSelection[1].nodeID, 202, "Selection nodeID must be 202")
    assertEqual(h.calls.setSelection[1].entryID, 2022, "Selection entryID must match choiceIdx 2")
    for _, nid in ipairs(h.calls.purchaseRank) do
        assertTrue(nid ~= 202, "PurchaseRank must NEVER be called on a Choice/Selection node")
    end
    assertEqual(h.calls.commit, 1, "CommitConfig must be called once")
end)

-- ============================================================================
-- T3: Free / Granted Baseline Nodes Are Skipped Cleanly
-- ============================================================================
RunTest("T3: Baseline/Granted Nodes (activeRank/currentRank) Skipped Cleanly", function()
    local h = CreateHarness({
        nodes = {
            [301] = { type = 0, maxRanks = 1, ranksPurchased = 0, activeRank = 1, currentRank = 1, isBaselineGranted = true, meetsEdgeRequirements = true, canPurchaseRank = false, entryIDs = { 3001 } },
            [302] = { type = 0, maxRanks = 1, ranksPurchased = 0, activeRank = 0, currentRank = 1, isBaselineGranted = true, meetsEdgeRequirements = true, canPurchaseRank = false, entryIDs = { 3002 } },
            [303] = { type = 0, maxRanks = 1, ranksPurchased = 0, requiresNodeID = 301, entryIDs = { 3003 } },
        },
        decodedEntries = {
            { nodeID = 301, isPartial = false, isChoice = false },
            { nodeID = 302, isPartial = false, isChoice = false },
            { nodeID = 303, isPartial = false, isChoice = false },
        },
    })

    h.dt:ApplyTalentLibraryEntry({ id = "t3", name = "Granted Build", importString = "DUMMY_STR" })

    assertEqual(#h.calls.lockedViolations, 0, "Must never attempt to purchase granted baseline nodes")
    assertEqual(#h.calls.purchaseRank, 1, "Only non-granted node 303 should be purchased")
    assertEqual(h.calls.purchaseRank[1], 303, "Purchased node must be 303")
    assertEqual(h.calls.commit, 1, "CommitConfig must succeed cleanly")
end)

-- ============================================================================
-- T4: Partial / Stalled Tree Rolls Back Without Calling CommitConfig
-- ============================================================================
RunTest("T4: Partial/Stalled Tree Rolls Back and Never Calls CommitConfig", function()
    local h = CreateHarness({
        nodes = {
            [401] = { type = 0, maxRanks = 1, ranksPurchased = 0, meetsEdgeRequirements = true, canPurchaseRank = true, entryIDs = { 4001 } },
            [402] = { type = 0, maxRanks = 1, ranksPurchased = 0, meetsEdgeRequirements = false, canPurchaseRank = false, entryIDs = { 4002 } },
        },
        decodedEntries = {
            { nodeID = 401, isPartial = false, isChoice = false },
            { nodeID = 402, isPartial = false, isChoice = false },
        },
    })

    h.dt:ApplyTalentLibraryEntry({ id = "t4", name = "Outdated Build", importString = "DUMMY_STR" })

    assertEqual(#h.calls.lockedViolations, 0, "Must never call PurchaseRank on locked node 402")
    assertEqual(h.calls.commit, 0, "CommitConfig must NOT be called for a partial tree")
    assertTrue(h.calls.rollback >= 2, "RollbackConfig must be called both pre-reset and on partial tree abort")
    local sawNotice = false
    for _, line in ipairs(h.calls.printLog) do
        if line:find("out of date", 1, true) or line:find("could not be learned", 1, true) then
            sawNotice = true
            break
        end
    end
    assertTrue(sawNotice, "Must print plain-English notice explaining partial tree rollback")
end)

-- ============================================================================
-- T5: CanChangeTalents() Returning False Aborts Before ResetTree / Rollback
-- ============================================================================
RunTest("T5: CanChangeTalents() == false Aborts Before ResetTree and Prints Reason", function()
    local h = CreateHarness({
        canChangeTalents = false,
        canChangeSecond = false,
        canChangeReason = "Cannot change talents while abilities are on cooldown.",
        nodes = {
            [501] = { type = 0, maxRanks = 1, ranksPurchased = 0, meetsEdgeRequirements = true, canPurchaseRank = true, entryIDs = { 5001 } },
        },
        decodedEntries = {
            { nodeID = 501, isPartial = false, isChoice = false },
        },
    })

    h.dt:ApplyTalentLibraryEntry({ id = "t5", name = "Cooldown Build", importString = "DUMMY_STR" })

    assertEqual(h.calls.rollback, 0, "RollbackConfig must NOT be called when CanChangeTalents returns false")
    assertEqual(h.calls.resetTree, 0, "ResetTree must NOT be called when CanChangeTalents returns false")
    assertEqual(#h.calls.purchaseRank, 0, "PurchaseRank must NOT be called when CanChangeTalents returns false")
    assertEqual(h.calls.commit, 0, "CommitConfig must NOT be called when CanChangeTalents returns false")

    local sawReason = false
    for _, line in ipairs(h.calls.printLog) do
        if line:find("abilities are on cooldown", 1, true) then
            sawReason = true
            break
        end
    end
    assertTrue(sawReason, "Must print the reason returned by C_ClassTalents.CanChangeTalents()")
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
