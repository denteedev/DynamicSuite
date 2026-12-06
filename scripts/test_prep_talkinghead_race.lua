-- ============================================================================
-- Headless Lua 5.1 Regression Suite: DynamicPrep Talking Head Suppression Race
-- Covers:
--   T1. TALKINGHEAD_REQUESTED on DynamicPrep before TalkingHeadFrame:PlayCurrent()
--       does NOT clear/ignore the talking head prematurely, and suppresses it cleanly
--       right after PlayCurrent() completes (preventing TalkingHeadUI.lua:144 nil crash).
--   T2. Holding Shift or having TalkingHeadFrame in Edit Mode skips suppression cleanly.
--   T3. Toggling cinematicMode to "BOTH" does not call CloseImmediately() when nothing
--       is playing or when already closing, and closes cleanly when actively playing.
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

local function CreateHarness()
    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env

    local eventFrames = {}
    local calls = {
        ignoreCount = 0,
        closeCount = 0,
        playCount = 0,
        onShowHookCount = 0,
    }

    local state = {
        shiftDown = false,
        lineText = "Champion, the Azerite wounds need healing!",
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
    env.GetTime = function() return 100.0 end
    env.GetLocale = function() return "enUS" end
    env.UnitName = function() return "Dentee" end
    env.UnitGUID = function() return "Player-1234-0001" end
    env.UnitClass = function() return "Druid", "DRUID", 11 end
    env.GetRealmName = function() return "Frostmourne" end
    env.InCombatLockdown = function() return false end
    env.UnitAffectingCombat = function() return false end
    env.IsShiftKeyDown = function() return state.shiftDown end
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.IsInInstance = function() return false, "none" end
    env.IsInRaid = function() return false end
    env.IsInGroup = function() return false end
    env.issecretvalue = function(v) return type(v) == "table" and v.__testSecret == true end
    env.canaccessvalue = function(v) return not (type(v) == "table" and v.__testSecret == true) end
    env.print = function() end
    env.SlashCmdList = {}
    env.UISpecialFrames = {}
    env.hooksecurefunc = function(tbl, method, hookFn)
        if type(tbl) == "string" then
            hookFn = method
            method = tbl
            tbl = env
        end
        local orig = tbl[method]
        tbl[method] = function(...)
            local a, b, c = orig(...)
            hookFn(...)
            return a, b, c
        end
    end

    local function MakeDummyFrame(frameType, name, parent)
        local f = {
            _type = frameType,
            _name = name,
            _parent = parent,
            _shown = false,
            _events = {},
            _scripts = {},
        }
        local mt = {
            __index = function(self, k)
                if type(k) == "string" and k:sub(1, 1) == "_" then return nil end
                if k == "Show" then return function(s) s._shown = true end end
                if k == "Hide" then return function(s) s._shown = false end end
                if k == "IsShown" then return function(s) return s._shown == true end end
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
    env.C_Timer = { After = function(_, fn) if fn then fn() end end }
    env.C_TalkingHead = {
        GetCurrentLineInfo = function()
            return state.lineText
        end,
        IgnoreCurrentTalkingHead = function()
            calls.ignoreCount = calls.ignoreCount + 1
            state.lineText = nil
        end,
    }

    -- Simulated Blizzard TalkingHeadFrame mirroring TalkingHeadUI.lua:144
    local th = {
        _shown = false,
        isPlaying = false,
        isClosing = false,
        isInEditMode = false,
    }
    function th:IsShown() return self._shown == true end
    function th:Show() self._shown = true end
    function th:Hide() self._shown = false; self.isPlaying = false end
    function th:HookScript(scriptName, _)
        if scriptName == "OnShow" then
            calls.onShowHookCount = calls.onShowHookCount + 1
        end
    end
    function th:CloseImmediately()
        calls.closeCount = calls.closeCount + 1
        self.isClosing = true
        self.isPlaying = false
        self._shown = false
        env.C_TalkingHead.IgnoreCurrentTalkingHead()
        self.isClosing = false
    end
    function th:PlayCurrent()
        calls.playCount = calls.playCount + 1
        local text = env.C_TalkingHead.GetCurrentLineInfo()
        -- Mirrors Blizzard_FrameXML/TalkingHeadUI.lua:144 string.format(text) crash if nil!
        local _ = string.format("%s", text)
        self.isPlaying = true
        self:Show()
    end
    env.TalkingHeadFrame = th

    local chunk, loadErr = loadfile(PREP_PATH)
    if not chunk then error("Failed to load DynamicPrep.lua: " .. tostring(loadErr)) end
    setfenv(chunk, env)
    chunk("DynamicSuite", {})

    local dp = env.DynamicPrep
    assertTrue(type(dp) == "table", "DynamicPrep global must exist")
    dp:InitDB()
    dp.db.cinematicMode = "BOTH"

    local function FireEvent(ev, ...)
        for _, f in ipairs(eventFrames) do
            if f._events[ev] and type(f._scripts.OnEvent) == "function" then
                f._scripts.OnEvent(f, ev, ...)
            end
        end
    end

    return { env = env, dp = dp, th = th, state = state, calls = calls, FireEvent = FireEvent }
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
-- T1: TALKINGHEAD_REQUESTED Before PlayCurrent() Never Crashes & Suppresses After
-- ============================================================================
RunTest("T1: TALKINGHEAD_REQUESTED Installs Post-Hook Only and Suppresses After PlayCurrent()", function()
    local h = CreateHarness()
    h.state.lineText = "Heroes, step forward!"

    -- DynamicPrep receives TALKINGHEAD_REQUESTED BEFORE Blizzard's TalkingHeadFrame:PlayCurrent()
    h.FireEvent("TALKINGHEAD_REQUESTED")

    assertEqual(h.calls.onShowHookCount, 0, "Must NOT install an OnShow hook on TalkingHeadFrame")
    assertEqual(h.calls.closeCount, 0, "Must NOT call CloseImmediately synchronously on TALKINGHEAD_REQUESTED")
    assertEqual(h.calls.ignoreCount, 0, "Must NOT ignore TalkingHead before PlayCurrent() runs")
    assertEqual(h.state.lineText, "Heroes, step forward!", "Current line info must remain intact for Blizzard PlayCurrent()")

    -- Now Blizzard's TalkingHeadFrame:PlayCurrent() runs cleanly without nil format crash
    h.th:PlayCurrent()

    assertEqual(h.calls.playCount, 1, "PlayCurrent() must finish cleanly")
    assertEqual(h.calls.closeCount, 1, "Post-hook must suppress TalkingHead right after PlayCurrent() completes")
    assertEqual(h.th:IsShown(), false, "TalkingHeadFrame must be hidden after post-hook suppression")
end)

-- ============================================================================
-- T2: Shift Held or Edit Mode Skips Suppression Cleanly
-- ============================================================================
RunTest("T2: Holding Shift or Edit Mode Skips Suppression Cleanly", function()
    local h = CreateHarness()
    h.FireEvent("TALKINGHEAD_REQUESTED")

    -- Shift held
    h.state.shiftDown = true
    h.state.lineText = "Listen closely..."
    h.th:PlayCurrent()
    assertEqual(h.calls.closeCount, 0, "Holding Shift must skip Talking Head suppression")
    assertEqual(h.th:IsShown(), true, "TalkingHeadFrame must remain visible when Shift is held")

    -- Edit Mode active
    h.state.shiftDown = false
    h.th.isInEditMode = true
    h.state.lineText = "Edit Mode preview line"
    h.th:PlayCurrent()
    assertEqual(h.calls.closeCount, 0, "Edit Mode must skip Talking Head suppression")
    assertEqual(h.th:IsShown(), true, "TalkingHeadFrame must remain visible in Edit Mode")
end)

-- ============================================================================
-- T3: Toggling cinematicMode to BOTH Only Closes When Actively Playing
-- ============================================================================
RunTest("T3: Settings Toggle to BOTH Respects isPlaying, isClosing, and isInEditMode", function()
    local h = CreateHarness()
    h.dp.db.cinematicMode = "OFF"
    h.FireEvent("ADDON_LOADED", "Blizzard_TalkingHeadUI")

    -- Nothing playing -> toggling to BOTH must NOT call CloseImmediately
    h.th.isPlaying = false
    h.th._shown = false
    h.dp.db.cinematicMode = "BOTH"
    h.dp:UpdateTalkingHeadSuppression(true)
    assertEqual(h.calls.closeCount, 0, "Must NOT call CloseImmediately when nothing is playing")

    -- Already closing -> must NOT call CloseImmediately
    h.th.isPlaying = true
    h.th.isClosing = true
    h.dp:UpdateTalkingHeadSuppression(true)
    assertEqual(h.calls.closeCount, 0, "Must NOT call CloseImmediately when already closing")

    -- In Edit Mode -> must NOT call CloseImmediately
    h.th.isClosing = false
    h.th.isInEditMode = true
    h.dp:UpdateTalkingHeadSuppression(true)
    assertEqual(h.calls.closeCount, 0, "Must NOT call CloseImmediately in Edit Mode")

    -- Actively playing (not closing, not Edit Mode) -> closes cleanly
    h.th.isInEditMode = false
    h.th.isPlaying = true
    h.th._shown = true
    h.dp:UpdateTalkingHeadSuppression(true)
    assertEqual(h.calls.closeCount, 1, "Must call CloseImmediately once when actively playing")
end)

print(string.format("\nSummary: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
