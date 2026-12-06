-- ============================================================================
-- Headless Lua 5.1 Regression Suite: DynamicPrep PlayerChoice Combat Edge Cases
-- Covers:
--   T1. Leaving combat with multi-option or Shift-bypassed PlayerChoiceFrame open leaves it untouched
--   T2. Leaving combat after combat single-option door auto-confirm restores alpha and closes cleanly
--   T3. Newer PLAYER_CHOICE_UPDATE cancels stale 0s / 0.05s CloseChoiceUI timers
--   T4. PLAYER_INTERACTION_MANAGER_FRAME_HIDE for PlayerChoice restores alpha and clears pending state
-- Pure ASCII Only.
-- ============================================================================

local PREP_PATH = "DynamicSuite/Modules/DynamicPrep.lua"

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

local function CreateHarness(opts)
    opts = opts or {}
    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env

    local now = 100.0
    local timers = {}
    local eventFrames = {}
    local calls = {
        sendResponse = {},
        clearInteraction = {},
        onUIClosed = 0,
        hideUIPanel = 0,
        pcfHide = 0,
    }

    local state = {
        inCombat = false,
        shiftDown = false,
        choiceInfo = nil,
        pcfShown = false,
        pcfAlpha = 1,
        pcfProtected = false,
    }

    env.wipe = function(t) if type(t) == "table" then for k in pairs(t) do t[k] = nil end end; return t end
    env.tinsert = table.insert
    env.tremove = table.remove
    env.strtrim = function(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
    env.strsplit = function(sep, str)
        local res = {}
        for part in string.gmatch(tostring(str or ""), "([^" .. sep .. "]+)") do res[#res + 1] = part end
        return unpack(res)
    end
    env.CopyTable = function(src)
        if type(src) ~= "table" then return src end
        local dst = {}
        for k, v in pairs(src) do dst[k] = env.CopyTable(v) end
        return dst
    end
    env.GetTime = function() return now end
    env.GetLocale = function() return "enUS" end
    env.UnitName = function() return "Dentee" end
    env.UnitGUID = function() return "Player-1234-0001" end
    env.UnitClass = function() return "Druid", "DRUID", 11 end
    env.GetRealmName = function() return "Frostmourne" end
    env.InCombatLockdown = function() return state.inCombat end
    env.UnitAffectingCombat = function() return state.inCombat end
    env.IsShiftKeyDown = function() return state.shiftDown end
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.IsInInstance = function() return false, "none" end
    env.IsInRaid = function() return false end
    env.IsInGroup = function() return false end
    env.GetInventoryItemDurability = function() return 100, 100 end
    env.GetInventoryItemLink = function() return nil end
    env.GetNetStats = function() return 0, 0, 25, 25 end
    env.GetFramerate = function() return 120 end
    env.issecretvalue = function(v) return type(v) == "table" and v.__testSecret == true end
    env.canaccessvalue = function(v) return not (type(v) == "table" and v.__testSecret == true) end
    env.print = function() end
    env.SlashCmdList = {}
    env.UISpecialFrames = {}
    env.Enum = {
        PlayerInteractionType = {
            Gossip = 3,
            QuestGiver = 4,
            Banker = 8,
            AccountBanker = 68,
            GuildBanker = 10,
            PlayerChoice = 51,
        },
    }

    local function MakeDummyFrame(frameType, name, parent)
        local f = {
            _type = frameType,
            _name = name,
            _parent = parent,
            _shown = false,
            _alpha = 1,
            _events = {},
            _scripts = {},
        }
        local mt = {
            __index = function(self, k)
                if type(k) == "string" and k:sub(1, 1) == "_" then return nil end
                if k == "Show" then return function(s) s._shown = true end end
                if k == "Hide" then return function(s) s._shown = false end end
                if k == "IsShown" then return function(s) return s._shown == true end end
                if k == "SetAlpha" then return function(s, a) s._alpha = a end end
                if k == "GetAlpha" then return function(s) return s._alpha end end
                if k == "RegisterEvent" then return function(s, ev) s._events[ev] = true end end
                if k == "RegisterUnitEvent" then return function(s, ev) s._events[ev] = true end end
                if k == "UnregisterEvent" then return function(s, ev) s._events[ev] = nil end end
                if k == "SetScript" then return function(s, ev, fn) s._scripts[ev] = fn end end
                if k == "HookScript" then
                    return function(s, ev, fn)
                        local prev = s._scripts[ev]
                        s._scripts[ev] = function(...)
                            if prev then prev(...) end
                            fn(...)
                        end
                    end
                end
                if k == "CreateTexture" or k == "CreateFontString" then
                    return function() return MakeDummyFrame("Region") end
                end
                if k == "GetWidth" or k == "GetHeight" or k == "GetFrameLevel" or k == "GetEffectiveScale" then
                    return function() return 100 end
                end
                if k == "GetCenter" then return function() return 500, 500 end end
                if k == "GetNumPoints" then return function() return 0 end end
                return function() end
            end,
        }
        setmetatable(f, mt)
        table.insert(eventFrames, f)
        if name then env[name] = f end
        return f
    end

    env.CreateFrame = MakeDummyFrame
    env.UIParent = MakeDummyFrame("Frame", "UIParent")
    env.C_AddOns = {
        GetAddOnMetadata = function(_, field)
            if field == "Version" then return "2.12.0" end
            return nil
        end,
        IsAddOnLoaded = function() return false end,
    }
    env.C_Timer = {
        After = function(delay, fn)
            table.insert(timers, { runAt = now + (delay or 0), fn = fn })
        end,
    }
    env.C_PlayerChoice = {
        GetCurrentPlayerChoiceInfo = function() return state.choiceInfo end,
        SendPlayerChoiceResponse = function(respID)
            table.insert(calls.sendResponse, respID)
        end,
        OnUIClosed = function()
            calls.onUIClosed = calls.onUIClosed + 1
        end,
    }
    env.C_PlayerInteractionManager = {
        ClearInteraction = function(iType)
            table.insert(calls.clearInteraction, iType)
        end,
    }
    env.HideUIPanel = function(frame)
        calls.hideUIPanel = calls.hideUIPanel + 1
        if frame == env.PlayerChoiceFrame then
            state.pcfShown = false
        end
    end
    env.PlayerChoiceFrame = {
        IsShown = function() return state.pcfShown end,
        IsProtected = function() return state.pcfProtected end,
        Hide = function()
            calls.pcfHide = calls.pcfHide + 1
            state.pcfShown = false
        end,
        SetAlpha = function(_, a)
            state.pcfAlpha = a
        end,
        GetAlpha = function() return state.pcfAlpha end,
    }

    local chunk, loadErr = loadfile(PREP_PATH)
    if not chunk then error("Failed to load DynamicPrep.lua: " .. tostring(loadErr)) end
    setfenv(chunk, env)
    chunk("DynamicSuite", {})

    local dp = env.DynamicPrep
    assertTrue(type(dp) == "table", "DynamicPrep global must exist")
    dp:InitDB()
    dp.db.autoSinglePlayerChoice = true

    local function FireEvent(ev, ...)
        for _, f in ipairs(eventFrames) do
            if f._events[ev] and type(f._scripts.OnEvent) == "function" then
                f._scripts.OnEvent(f, ev, ...)
            end
        end
    end

    local function AdvanceTime(dt)
        now = now + (dt or 0)
        local guard = 0
        while guard < 50 do
            guard = guard + 1
            local ran = false
            local keep = {}
            local due = {}
            for _, t in ipairs(timers) do
                if t.runAt <= now + 1e-6 then
                    table.insert(due, t)
                else
                    table.insert(keep, t)
                end
            end
            timers = keep
            for _, t in ipairs(due) do
                ran = true
                t.fn()
            end
            if not ran then break end
        end
    end

    return {
        env = env,
        dp = dp,
        state = state,
        calls = calls,
        FireEvent = FireEvent,
        AdvanceTime = AdvanceTime,
    }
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
-- T1: Leaving Combat With Multi-Option PlayerChoiceFrame Open Leaves It Untouched
-- ============================================================================
RunTest("T1: Multi-Option PlayerChoiceFrame Stays Untouched on Combat End", function()
    local h = CreateHarness()
    h.state.inCombat = true
    h.state.pcfShown = true
    h.state.pcfAlpha = 1
    h.state.choiceInfo = {
        choiceID = 700,
        options = {
            { id = 1, buttons = { { id = 701 } } },
            { id = 2, buttons = { { id = 702 } } },
        },
    }

    h.FireEvent("PLAYER_CHOICE_UPDATE")
    h.AdvanceTime(0.1)
    assertEqual(#h.calls.sendResponse, 0, "Multi-option choice must never auto-confirm")
    assertEqual(h.state.pcfShown, true, "Multi-option PlayerChoiceFrame must remain open in combat")

    h.state.inCombat = false
    h.FireEvent("PLAYER_REGEN_ENABLED")
    h.AdvanceTime(0.1)

    assertEqual(h.state.pcfShown, true, "Multi-option PlayerChoiceFrame must stay open after leaving combat")
    assertEqual(h.calls.hideUIPanel, 0, "HideUIPanel must NOT be called for multi-option PlayerChoiceFrame")
    assertEqual(h.calls.pcfHide, 0, "PlayerChoiceFrame:Hide must NOT be called for multi-option choice")
    assertEqual(#h.calls.sendResponse, 0, "SendPlayerChoiceResponse must NOT fire on combat end for multi-option choice")
end)

-- ============================================================================
-- T2: Combat Single-Option Door Auto-Confirm Restores Alpha & Closes on Combat End
-- ============================================================================
RunTest("T2: Combat Single-Option Auto-Confirm Restores Alpha & Closes Cleanly on Combat End", function()
    local h = CreateHarness()
    h.state.inCombat = true
    h.state.pcfShown = true
    h.state.pcfProtected = true
    h.state.pcfAlpha = 1
    h.state.choiceInfo = {
        choiceID = 800,
        options = {
            { id = 1, buttons = { { id = 801 } } },
        },
    }

    h.FireEvent("PLAYER_CHOICE_UPDATE")
    assertEqual(#h.calls.sendResponse, 1, "Single-option door must auto-confirm in combat")
    assertEqual(h.calls.sendResponse[1], 801, "Must send response ID 801")
    assertTrue(#h.calls.clearInteraction >= 1, "Must call C_PlayerInteractionManager.ClearInteraction in combat")
    assertTrue(h.calls.onUIClosed >= 1, "Must call C_PlayerChoice.OnUIClosed in combat")
    assertEqual(h.calls.hideUIPanel, 0, "Must NEVER call HideUIPanel during combat lockdown")
    assertEqual(h.state.pcfAlpha, 0, "Protected lingering PlayerChoiceFrame should be dimmed to alpha 0 in combat")

    -- Combat ends: alpha restored to 1 and lingering frame closed cleanly via HideUIPanel
    h.state.inCombat = false
    h.FireEvent("PLAYER_REGEN_ENABLED")

    assertEqual(h.state.pcfAlpha, 1, "PlayerChoiceFrame alpha must be restored to 1 on combat end")
    assertEqual(h.state.pcfShown, false, "Lingering PlayerChoiceFrame must be closed cleanly on combat end")
    assertEqual(h.calls.hideUIPanel, 1, "HideUIPanel must run once out of combat")
    assertEqual(#h.calls.sendResponse, 1, "Must not double-send choice response on combat end")
end)

-- ============================================================================
-- T3: Newer PLAYER_CHOICE_UPDATE Cancels Stale 0s / 0.05s CloseChoiceUI Timers
-- ============================================================================
RunTest("T3: Newer PlayerChoice Update Cancels Stale 0s/0.05s CloseChoiceUI Timers", function()
    local h = CreateHarness()
    h.state.inCombat = false
    h.state.pcfShown = true
    h.state.pcfAlpha = 1
    h.state.choiceInfo = {
        choiceID = 900,
        options = {
            { id = 1, buttons = { { id = 901 } } },
        },
    }

    -- Fire single-option door (schedules 0s and 0.05s CloseChoiceUI timers)
    h.FireEvent("PLAYER_CHOICE_UPDATE")
    assertEqual(h.calls.hideUIPanel, 1, "Immediate CloseChoiceUI runs once for choice 900")

    -- Immediately before delayed timers fire, a new multi-option PlayerChoice opens!
    h.state.pcfShown = true
    h.state.choiceInfo = {
        choiceID = 905,
        options = {
            { id = 1, buttons = { { id = 9051 } } },
            { id = 2, buttons = { { id = 9052 } } },
        },
    }
    h.FireEvent("PLAYER_CHOICE_UPDATE")

    -- Advance past 0s and 0.05s timers: stale CloseChoiceUI callbacks MUST abort!
    h.AdvanceTime(0.1)

    assertEqual(h.state.pcfShown, true, "New multi-option PlayerChoiceFrame must NOT be closed by stale timers")
    assertEqual(h.calls.hideUIPanel, 1, "Stale 0s and 0.05s CloseChoiceUI callbacks must not call HideUIPanel")
end)

-- ============================================================================
-- T4: PLAYER_INTERACTION_MANAGER_FRAME_HIDE Restores Dimmed Alpha & Clears State
-- ============================================================================
RunTest("T4: PLAYER_INTERACTION_MANAGER_FRAME_HIDE Restores Alpha & Clears Pending Flags", function()
    local h = CreateHarness()
    h.state.inCombat = true
    h.state.pcfShown = true
    h.state.pcfProtected = true
    h.state.pcfAlpha = 1
    h.state.choiceInfo = {
        choiceID = 950,
        options = {
            { id = 1, buttons = { { id = 951 } } },
        },
    }

    h.FireEvent("PLAYER_CHOICE_UPDATE")
    assertEqual(h.state.pcfAlpha, 0, "Frame dimmed in combat")

    h.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", h.env.Enum.PlayerInteractionType.PlayerChoice)
    assertEqual(h.state.pcfAlpha, 1, "Frame alpha must restore to 1 when PlayerChoice interaction hides")
    assertEqual(h.dp._dimmedPlayerChoiceInCombat, nil, "_dimmedPlayerChoiceInCombat must be cleared")
    assertEqual(h.dp._pendingPlayerChoiceAfterCombat, nil, "_pendingPlayerChoiceAfterCombat must be cleared")
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
