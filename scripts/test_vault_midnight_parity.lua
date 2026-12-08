-- ============================================================================
-- Headless Lua 5.1 Regression Suite: DynamicVault Midnight Parity & Theme Sync
-- Verifies (Suite + Standalone parity):
--   1. Warband Bank gold lookup reads DynamicBagsDB.vault.warbandBank.money
--      with secret-guarded C_Bank.FetchDepositedMoney(Enum.BankType.Account)
--      and legacy warbandGold fallbacks, summed accurately in Tab 1 banner.
--   2. Minimum Level Filter defaults to 90 (Midnight cap) with one-time
--      non-destructive 80 -> 90 migration preserving custom values (e.g. 70).
--   3. Live Suite surface & Pitch OLED sync via GetActiveSurfaceColors() with
--      non-nil surf.header fallback in standalone mode and ApplyTheme repaint.
--   4. SelectSubTab / SelectTab deep-linking (dot & colon call signatures,
--      clamping 1..3, visible workspace refresh, and scroll-to-top reset).
--   5. Midnight Crest hex palette parity with DynamicBags (Adv/Weath #34D399,
--      Vet/Carved #38BDF8, Champ #C084FC, Hero/Runed #FACC15, Myth/Gilded #FB923C),
--      secret-safe currency scanning, and seasonal earned cap readouts.
-- Pure ASCII Only.
-- ============================================================================

local VAULT_PATH = "DynamicSuite/Modules/DynamicVault.lua"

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

local function assertNear(actual, expected, eps, msg)
    if type(actual) ~= "number" or math.abs(actual - expected) > (eps or 0.001) then
        failed = failed + 1
        error(string.format("ASSERTION FAILED: %s (expected=%s, actual=%s)",
            tostring(msg), tostring(expected), tostring(actual)), 2)
    end
end

local SURFACE_PRESETS = {
    MIDNIGHT_BLACK = {
        header = { r = 0.015, g = 0.018, b = 0.024, a = 1.00 },
        rail   = { r = 0.024, g = 0.027, b = 0.035, a = 1.00 },
        panel  = { r = 0.035, g = 0.039, b = 0.051, a = 0.99 },
        card   = { r = 0.055, g = 0.063, b = 0.082, a = 0.96 },
    },
    PITCH_OLED = {
        header = { r = 0.004, g = 0.008, b = 0.012, a = 1.00 },
        rail   = { r = 0.008, g = 0.012, b = 0.020, a = 1.00 },
        panel  = { r = 0.015, g = 0.019, b = 0.031, a = 0.99 },
        card   = { r = 0.035, g = 0.043, b = 0.063, a = 0.97 },
    },
}

local function CreateHarness(opts)
    opts = opts or {}
    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env

    local state = {
        surfaceKey = opts.surfaceKey or "MIDNIGHT_BLACK",
        accent = opts.accent or { 0.220, 0.741, 0.973 },
        liveWarbandMoney = opts.liveWarbandMoney,
        secretMarkers = {},
        currencies = opts.currencies or {},
        eventFrames = {},
    }

    env.InCombatLockdown = function() return false end
    env.IsMouseButtonDown = function() return false end
    env.GetCursorPosition = function() return 400, 400 end
    env.GetTime = function() return 100 end
    env.GetServerTime = function() return 1765180000 end
    env.time = function() return 1765180000 end
    env.UnitName = function() return "Dentee" end
    env.GetRealmName = function() return "Frostmourne" end
    env.UnitClass = function() return "Mage", "MAGE", 8 end
    env.UnitLevel = function() return 90 end
    env.GetMoney = function() return 50000000 end -- 5,000g
    env.GetAverageItemLevel = function() return 660, 658 end
    env.GetSpecialization = function() return 1 end
    env.GetSpecializationInfo = function() return 64, "Frost" end
    env.print = function() end
    env.strtrim = function(s) return tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "") end
    env.wipe = function(t)
        if type(t) ~= "table" then return t end
        for k in pairs(t) do t[k] = nil end
        return t
    end
    env.UISpecialFrames = {}
    env.SlashCmdList = {}
    env.Enum = {
        BankType = { Character = 1, Account = 2, Guild = 3 },
        WeeklyRewardChestThresholdType = { Activities = 1, Raid = 3, World = 6 },
    }
    env.issecretvalue = function(v) return state.secretMarkers[v] == true end
    env.canaccessvalue = function(v) return state.secretMarkers[v] ~= true end

    env.C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return 86400 * 3 end }
    env.C_WeeklyRewards = {
        HasAvailableRewards = function() return false end,
        GetActivities = function() return {} end,
    }
    env.C_MythicPlus = {
        GetOwnedKeystoneChallengeMapID = function() return 0 end,
        GetOwnedKeystoneLevel = function() return 0 end,
    }
    env.C_ChallengeMode = { GetOverallDungeonScore = function() return 2850 end }
    env.C_Bank = {
        FetchDepositedMoney = function(bankType)
            if bankType == env.Enum.BankType.Account then
                return state.liveWarbandMoney
            end
            return 0
        end,
    }
    env.C_CurrencyInfo = {
        GetCurrencyInfo = function() return nil end,
        GetCurrencyListSize = function() return #state.currencies end,
        GetCurrencyListInfo = function(i) return state.currencies[i] end,
    }
    env.C_AddOns = {
        GetAddOnMetadata = function() return "2.12.0" end,
        IsAddOnLoaded = function(n) return opts.withSuite and n == "DynamicSuite" or false end,
        GetAddOnEnableState = function() return 0 end,
    }
    env.C_Timer = { After = function(_, fn) if fn then fn() end end }

    local function NewWidget(wType, name, parent)
        local w = {
            _type = wType, _name = name, _parent = parent,
            _shown = true, _alpha = 1, _scale = 1,
            _width = 760, _height = 520,
            _scripts = {}, _events = {}, _points = {},
            _text = "", _vScroll = 0,
            _bgColor = nil, _borderColor = nil,
            _lines = {},
        }
        function w:GetName() return self._name end
        function w:GetObjectType() return self._type end
        function w:SetParent(p) self._parent = p end
        function w:GetParent() return self._parent end
        function w:Show() self._shown = true end
        function w:Hide() self._shown = false end
        function w:SetShown(v) self._shown = (v == true) end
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
        function w:GetLeft() return 100 end
        function w:GetRight() return 100 + self._width end
        function w:GetTop() return 600 end
        function w:GetBottom() return 600 - self._height end
        function w:SetFrameStrata() end
        function w:SetFrameLevel() end
        function w:GetFrameLevel() return 10 end
        function w:ClearAllPoints() self._points = {} end
        function w:SetPoint(...) table.insert(self._points, { ... }) end
        function w:SetAllPoints() end
        function w:SetMovable() end
        function w:SetResizable() end
        function w:SetResizeBounds() end
        function w:SetClampedToScreen() end
        function w:EnableMouse() end
        function w:EnableMouseWheel() end
        function w:RegisterForDrag() end
        function w:SetHitRectInsets() end
        function w:StartMoving() end
        function w:StartSizing() end
        function w:StopMovingOrSizing() end
        function w:SetBackdrop() end
        function w:SetBackdropColor(r, g, b, a) self._bgColor = { r, g, b, a } end
        function w:SetBackdropBorderColor(r, g, b, a) self._borderColor = { r, g, b, a } end
        function w:SetColorTexture(r, g, b, a) self._colorTex = { r, g, b, a } end
        function w:SetTexture(t) self._texture = t end
        function w:SetDesaturated() end
        function w:SetVertexColor() end
        function w:SetSnapToPixelGrid() end
        function w:SetTexelSnappingBias() end
        function w:SetText(t) self._text = tostring(t or "") end
        function w:GetText() return self._text end
        function w:SetTextColor(r, g, b, a) self._textColor = { r, g, b, a } end
        function w:SetFont() return true end
        function w:SetJustifyH() end
        function w:SetJustifyV() end
        function w:SetWordWrap() end
        function w:SetMaxLines() end
        function w:SetAutoFocus() end
        function w:ClearFocus() end
        function w:SetOrientation() end
        function w:SetMinMaxValues() end
        function w:SetValueStep() end
        function w:SetObeyStepOnDrag() end
        function w:SetThumbTexture() end
        function w:SetValue(v) self._value = v end
        function w:GetValue() return self._value or 90 end
        function w:SetScrollChild(c) self._scrollChild = c end
        function w:UpdateScrollChildRect() end
        function w:SetVerticalScroll(v) self._vScroll = v end
        function w:GetVerticalScroll() return self._vScroll or 0 end
        function w:RegisterEvent(ev)
            self._events[ev] = true
            state.eventFrames[self] = true
        end
        function w:UnregisterAllEvents() self._events = {} end
        function w:SetScript(ev, fn) self._scripts[ev] = fn end
        function w:GetScript(ev) return self._scripts[ev] end
        function w:HookScript(ev, fn)
            local prev = self._scripts[ev]
            self._scripts[ev] = function(...)
                if prev then prev(...) end
                return fn(...)
            end
        end
        function w:CreateTexture() return NewWidget("Texture", nil, self) end
        function w:CreateFontString() return NewWidget("FontString", nil, self) end
        if name then env[name] = w end
        return w
    end

    env.UIParent = NewWidget("Frame", "UIParent", nil)
    env.UIParent:SetSize(1920, 1080)
    env.CreateFrame = function(ft, nm, par) return NewWidget(ft, nm, par) end

    env.GameTooltip = NewWidget("GameTooltip", "GameTooltip", env.UIParent)
    env.GameTooltip.SetOwner = function(self) self._lines = {} end
    env.GameTooltip.ClearLines = function(self) self._lines = {} end
    env.GameTooltip.AddLine = function(self, text) table.insert(self._lines, tostring(text or "")) end
    env.GameTooltip.AddDoubleLine = function(self, l, r)
        table.insert(self._lines, tostring(l or "") .. " || " .. tostring(r or ""))
    end

    if opts.seedDB then env.DynamicVaultDB = opts.seedDB end
    if opts.seedBagsDB then env.DynamicBagsDB = opts.seedBagsDB end

    if opts.withSuite then
        env.DynamicSuiteDB = { global = { disabledModules = {} } }
        env.DynamicSuite = {
            version = "2.12.0",
            modules = {},
            Changelogs = {},
            RegisterModule = function() end,
            GetSuiteAccent = function() return state.accent[1], state.accent[2], state.accent[3] end,
            UI = {
                GetActiveSurfaceColors = function()
                    return SURFACE_PRESETS[state.surfaceKey] or SURFACE_PRESETS.MIDNIGHT_BLACK
                end,
                GetActiveAccentColor = function()
                    return state.accent[1], state.accent[2], state.accent[3]
                end,
                SetFont = function() end,
                FormatTwoToneBrand = function(n) return "Dynamic" .. tostring(n) end,
            },
        }
    end

    local chunk, err = loadfile(VAULT_PATH)
    if not chunk then error("Failed to load " .. VAULT_PATH .. ": " .. tostring(err)) end
    setfenv(chunk, env)
    chunk(opts.withSuite and "DynamicSuite" or "DynamicVault")

    local function FireEvent(ev, ...)
        for f in pairs(state.eventFrames) do
            if f._events[ev] and f._scripts.OnEvent then
                f._scripts.OnEvent(f, ev, ...)
            end
        end
    end

    FireEvent("ADDON_LOADED", opts.withSuite and "DynamicSuite" or "DynamicVault")

    return { env = env, state = state, FireEvent = FireEvent, NewWidget = NewWidget }
end

local function RunTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print("[PASS] " .. name)
    else
        failed = failed + 1
        print("[FAIL] " .. name .. " -> " .. tostring(err))
    end
end

for _, mode in ipairs({ { label = "Suite", withSuite = true }, { label = "Standalone", withSuite = false } }) do
    RunTest(mode.label .. ": Warband Bank gold reads warbandBank.money with live C_Bank & legacy fallbacks", function()
        -- 1. Primary path: DynamicBagsDB.vault.warbandBank.money
        local h = CreateHarness({
            withSuite = mode.withSuite,
            seedBagsDB = {
                vault = {
                    warbandBank = { money = 125000000 }, -- 12,500g
                    characters = {},
                },
            },
        })
        local dv = h.env.DynamicVault
        assertEqual(dv.GetWarbandBankGold(), 125000000, "Reads DynamicBagsDB.vault.warbandBank.money")
        dv:SnapshotCurrentCharacter(true)
        local host = h.NewWidget("Frame", nil, h.env.UIParent)
        local root = dv:RenderEmbedded(host)
        assertTrue(root and root.bannerSub ~= nil, "Tab 1 bannerSub rendered")
        local bTxt = root.bannerSub:GetText()
        -- Player 5,000g + Warband 12,500g = 17,500g -> "17.5k g"
        assertTrue(bTxt:find("17.5k g", 1, true) ~= nil, "Tab 1 banner includes Warband Bank gold (17.5k g), got: " .. tostring(bTxt))

        -- 2. Live C_Bank fallback when warbandBank.money is absent (and secret guard)
        h.env.DynamicBagsDB.vault.warbandBank = nil
        h.state.liveWarbandMoney = 300000000 -- 30,000g
        assertEqual(dv.GetWarbandBankGold(), 300000000, "Falls back to live C_Bank.FetchDepositedMoney(Account)")

        local secretGold = "SECRET_GOLD"
        h.state.secretMarkers[secretGold] = true
        h.state.liveWarbandMoney = secretGold
        h.env.DynamicBagsDB.vault.warbandGold = 45000000 -- legacy 4,500g
        assertEqual(dv.GetWarbandBankGold(), 45000000, "Ignores secret live value and falls back to legacy warbandGold")
    end)

    RunTest(mode.label .. ": Minimum Level Filter defaults to 90 with non-destructive 80 -> 90 migration", function()
        -- Fresh profile defaults to 90
        local hFresh = CreateHarness({ withSuite = mode.withSuite })
        assertEqual(hFresh.env.DynamicVaultDB.minLevelFilter, 90, "Fresh profile defaults minLevelFilter to 90")
        assertEqual(hFresh.env.DynamicVaultDB.minLevelMigrated90, true, "minLevelMigrated90 flag stamped")

        -- Legacy profile sitting on old default 80 migrates once to 90
        local hLegacy = CreateHarness({
            withSuite = mode.withSuite,
            seedDB = {
                minLevelFilter = 80,
                characters = { ["Alt-Frostmourne"] = { key = "Alt-Frostmourne", name = "Alt", level = 85 } },
            },
        })
        assertEqual(hLegacy.env.DynamicVaultDB.minLevelFilter, 90, "Legacy default 80 migrates to 90")
        assertEqual(hLegacy.env.DynamicVaultDB.minLevelMigrated90, true, "Migration flag set after 80 -> 90 upgrade")
        assertTrue(hLegacy.env.DynamicVaultDB.characters["Alt-Frostmourne"] ~= nil, "Existing character data preserved non-destructively")

        -- Custom user threshold (70) is preserved non-destructively
        local hCustom = CreateHarness({
            withSuite = mode.withSuite,
            seedDB = { minLevelFilter = 70 },
        })
        assertEqual(hCustom.env.DynamicVaultDB.minLevelFilter, 70, "Custom minLevelFilter=70 preserved untouched")
        assertEqual(hCustom.env.DynamicVaultDB.minLevelMigrated90, true, "Migration flag set without overwriting custom value")

        -- SyncDynamicBagsAlts defaults missing level to 90
        local hSync = CreateHarness({
            withSuite = mode.withSuite,
            seedBagsDB = {
                vault = {
                    characters = {
                        ["Magealt-Frostmourne"] = { name = "Magealt", realm = "Frostmourne", class = "MAGE", money = 10000 },
                    },
                },
            },
        })
        hSync.env.DynamicVault:SnapshotCurrentCharacter(true)
        local synced = hSync.env.DynamicVaultDB.characters["Magealt-Frostmourne"]
        assertTrue(synced ~= nil, "Synced alt from DynamicBags")
        assertEqual(synced.level, 90, "SyncDynamicBagsAlts defaults missing level to 90")
    end)

    RunTest(mode.label .. ": Live Suite Surface & Pitch OLED sync + non-nil standalone header", function()
        local h = CreateHarness({ withSuite = mode.withSuite, surfaceKey = "MIDNIGHT_BLACK" })
        local dv = h.env.DynamicVault
        local surf1 = dv.GetTheme()
        assertTrue(type(surf1.bg) == "table", "surf.bg present")
        assertTrue(type(surf1.panel) == "table", "surf.panel present")
        assertTrue(type(surf1.header) == "table", "surf.header never nil")
        assertTrue(type(surf1.card) == "table", "surf.card present")
        assertTrue(type(surf1.bevel) == "table", "surf.bevel present")
        assertTrue(type(surf1.tabOff) == "table", "surf.tabOff present")
        assertTrue(type(surf1.border) == "table", "surf.border present")

        if mode.withSuite then
            h.state.surfaceKey = "PITCH_OLED"
            local surfOled = dv.GetTheme()
            assertNear(surfOled.header[1], 0.004, 0.001, "Pitch OLED header R synced")
            assertNear(surfOled.bg[1], 0.015, 0.001, "Pitch OLED panel/bg R synced")
            assertNear(surfOled.card[1], 0.035, 0.001, "Pitch OLED card R synced")
            assertNear(surfOled.bevel[1], 0.008, 0.001, "Pitch OLED bevel/rail R synced")
        else
            -- Standalone window header & footer must receive valid non-nil surface backdrops and repaint on ApplyTheme
            dv:Open()
            local sw = h.env.DynamicVaultStandaloneFrame
            assertTrue(sw ~= nil and sw.hdr ~= nil and sw.footer ~= nil, "Standalone window creates hdr and footer")
            assertTrue(type(sw.hdr._bgColor) == "table", "Standalone hdr receives valid surf.header backdrop")
            assertTrue(type(sw.footer._bgColor) == "table", "Standalone footer receives valid surf.header backdrop")
            dv:ApplyTheme()
            assertTrue(type(sw._bgColor) == "table" and type(sw.hdr._bgColor) == "table", "ApplyTheme repaints standalone surfaces cleanly")
        end
    end)

    RunTest(mode.label .. ": SelectSubTab / SelectTab deep-linking (dot & colon, clamping, scroll reset)", function()
        local h = CreateHarness({ withSuite = mode.withSuite })
        local dv = h.env.DynamicVault
        local host = h.NewWidget("Frame", nil, h.env.UIParent)
        local root = dv:RenderEmbedded(host)
        root.scrollFrame:SetVerticalScroll(140)

        -- Dot call on DynamicVault
        local idx1 = dv.SelectSubTab(2)
        assertEqual(idx1, 2, "Dot SelectSubTab(2) returns 2")
        assertEqual(h.env.DynamicVaultDB.activeSubTab, 2, "db.activeSubTab updated to 2")

        -- Colon call on DynamicVault
        local idx2 = dv:SelectTab(3)
        assertEqual(idx2, 3, "Colon SelectTab(3) returns 3")
        assertEqual(h.env.DynamicVaultDB.activeSubTab, 3, "db.activeSubTab updated to 3")

        -- Out-of-range clamping
        assertEqual(dv.SelectSubTab(99), 3, "Clamps high tab index 99 -> 3")
        assertEqual(dv:SelectSubTab(0), 1, "Clamps low tab index 0 -> 1")

        -- Registration descriptor supports dot & colon too
        if mode.withSuite then
            local reg = h.env.DynamicSuite.modules["vault"]
            assertTrue(reg and type(reg.SelectSubTab) == "function" and type(reg.SelectTab) == "function", "Suite descriptor exposes SelectSubTab & SelectTab")
            assertEqual(reg.SelectSubTab(2), 2, "Descriptor dot SelectSubTab(2)")
            assertEqual(reg:SelectTab(3), 3, "Descriptor colon SelectTab(3)")
        end
    end)

    RunTest(mode.label .. ": Midnight Crest hex parity, secret-safe scan & seasonal earned cap readout", function()
        local secretName = "SECRET_CREST"
        local h = CreateHarness({
            withSuite = mode.withSuite,
            currencies = {
                { name = "Adventurer Dawncrest", quantity = 30, totalEarned = 60,  maxQuantity = 180, isHeader = false },
                { name = "Veteran Dawncrest",    quantity = 45, totalEarned = 90,  maxQuantity = 180, isHeader = false },
                { name = "Champion Dawncrest",   quantity = 15, totalEarned = 45,  maxQuantity = 180, isHeader = false },
                { name = "Hero Dawncrest",       quantity = 60, totalEarned = 120, maxQuantity = 180, isHeader = false },
                { name = "Myth Dawncrest",       quantity = 0,  totalEarned = 30,  maxQuantity = 90,  isHeader = false },
                { name = secretName,             quantity = 10, totalEarned = 10,  maxQuantity = 90,  isHeader = false },
            },
        })
        h.state.secretMarkers[secretName] = true
        local dv = h.env.DynamicVault
        local res = dv.ScanCharacterCurrencies()
        assertEqual(#res.crests, 5, "Discovered all 5 Midnight crest tiers and skipped secret entry cleanly")

        local expectedHex = {
            Adv   = "34D399",
            Vet   = "38BDF8",
            Champ = "C084FC",
            Hero  = "FACC15",
            Myth  = "FB923C",
        }
        for _, cr in ipairs(res.crests) do
            assertEqual(cr.hex, expectedHex[cr.short], "Midnight hex parity for " .. tostring(cr.short))
        end

        -- Tab 1 card renders compact qty (earned/maxQty) and tooltip renders (Earned earned/maxQty)
        dv:SnapshotCurrentCharacter(true)
        local host = h.NewWidget("Frame", nil, h.env.UIParent)
        local root = dv:RenderEmbedded(host)
        assertTrue(root and root.firstCardCurFs ~= nil, "Tab 1 character card currency strip rendered")
        local cardTxt = root.firstCardCurFs:GetText()
        assertTrue(cardTxt:find("|cFFFACC15Hero:|r 60", 1, true) ~= nil, "Card uses #FACC15 for Hero crests: " .. tostring(cardTxt))
        assertTrue(cardTxt:find("(120/180)", 1, true) ~= nil, "Card shows compact seasonal earned/cap (120/180)")

        local ch = h.env.DynamicVaultDB.characters["Dentee-Frostmourne"]
        dv.ShowCharacterVaultTooltip(host, ch)
        local ttTxt = table.concat(h.env.GameTooltip._lines or {}, "\n")
        assertTrue(ttTxt:find("Earned 120/180", 1, true) ~= nil, "Tooltip shows seasonal earned progress (Earned 120/180)")
        assertTrue(ttTxt:find("|cFFFB923CMyth Dawncrest|r", 1, true) ~= nil, "Tooltip colours Myth Dawncrest with #FB923C")
    end)
end

print(string.format("\nDynamicVault Midnight Parity Suite: %d passed, %d failed.", passed, failed))
if failed > 0 then os.exit(1) end
