-- ============================================================================
-- Headless Lua 5.1 Regression Suite: DynamicBags Midnight Endgame Enhancements
-- Verifies (Suite + Standalone parity):
--   1. U.ScanGearTooltip extracts and caches Upgrade Track tokens ("V4/8",
--      "C3/8", "H2/6", "M1/6", "A5/8", "E1/8") with 0 repeat tooltip scans,
--      safe secret-value handling, non-destructive badge migration, and
--      U.ObjMatches filtering for "hero", "myth", "champ", "champion", "vet",
--      "veteran", "adv", "adventurer", "exp", "explorer", and "midnight".
--   2. Real Character & Warband Bank tab names/icons populate from
--      C_Bank.FetchPurchasedBankTabData with clean "Tab N" fallback.
--   3. "Deposit Warbound" deposits only eligible Warbound gear, respects
--      combat lockdown, and skips locked, soulbound, BoE, set, and non-gear items.
--   4. ShowCurrencyPickerMenu lifts the 18-entry cap cleanly (> 18 currencies)
--      with live search enabled.
--   5. Optional Housing Decor sub-split routes unopened Housing Decor into
--      "misc:decor" ("Housing Decor") when enabled, falls back to "misc" when
--      disabled, and keeps Open (N) (EvaluateBagSlotOpenable) intact.
--   6. U.CreateSlotButton uses pure native ContainerFrameItemButtonTemplate
--      without SecureActionButtonTemplate, never sets type1/item1/type2/item2
--      attributes or overwrites OnClick, delegates normal and spell-targeting
--      Left-Clicks cleanly to Blizzard's native OnClick without double-calling
--      PickupContainerItem or equipping gear, and keeps Alt + Right-Click Pin
--      Menu, Alt + Left-Click DynamicMail attach, and live Warband/sub-tab
--      Right-Click bank deposits working cleanly and combat-safely.
-- Pure ASCII Only.
-- ============================================================================

local BAGS_PATH = "DynamicSuite/Modules/DynamicBags.lua"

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

local function CreateHarness(opts)
    opts = opts or {}
    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env

    local state = {
        inCombat = false,
        tooltipScanCalls = 0,
        pickupCalls = {},
        useContainerCalls = {},
        nativeOnClickCalls = {},
        secretMarkers = {},
        bagSlots = {},       -- [bagID] = { numSlots = N, items = { [slot] = info } }
        bagTooltips = {},    -- ["bag:slot"] = { lines = { ... } }
        linkTooltips = {},   -- [link] = { lines = { ... } }
        itemMeta = {},       -- [itemID] = { classID, subClassID, equipLoc, expacID, itemType, itemSubType, isDecor, isWue, bankAllowed }
        bankTabData = {},    -- [bankType] = { { ID, name, icon }, ... }
        currencies = {},     -- array of { name, quantity, iconFileID, isHeader, isShowInBackpack, currencyID }
        eventFrames = {},
    }

    env.InCombatLockdown = function() return state.inCombat end
    env.IsControlKeyDown = function() return false end
    env.IsShiftKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.GetCursorInfo = function() return nil end
    env.SpellIsTargeting = function() return false end
    env.ClearCursor = function() end
    env.GetMoney = function() return 123456 end
    env.GetTime = function() return 100 end
    env.time = function() return 1700000000 end
    env.GetScreenWidth = function() return 1920 end
    env.GetScreenHeight = function() return 1080 end
    env.UnitName = function() return "Dentee" end
    env.UnitLevel = function() return 90 end
    env.UnitClass = function() return "Mage", "MAGE", 8 end
    env.GetRealmName = function() return "Frostmourne" end
    env.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
    env.UISpecialFrames = {}
    env.SlashCmdList = {}
    env.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
    env.ITEM_SOULBOUND = "Soulbound"
    env.ITEM_BIND_ON_EQUIP = "Binds when equipped"
    env.ITEM_ACCOUNTBOUND_UNTIL_EQUIP = "Warbound until equipped"
    env.Enum = {
        ItemClass = {
            Consumable = 0, Container = 1, Weapon = 2, Gem = 3, Armor = 4,
            Reagent = 5, Tradegoods = 7, ItemEnhancement = 8, Recipe = 9,
            Questitem = 12, Miscellaneous = 15, Housing = 20,
        },
        ItemQuality = { Poor = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4 },
        BankType = { Character = 1, Account = 2, Guild = 3 },
        BagIndex = {
            Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5,
            CharacterBankTab_1 = 6, CharacterBankTab_2 = 7,
            AccountBankTab_1 = 13, AccountBankTab_2 = 14,
        },
    }

    env.issecretvalue = function(v)
        return state.secretMarkers[v] == true
    end
    env.canaccessvalue = function(v)
        return state.secretMarkers[v] ~= true
    end

    env.ItemLocation = {
        CreateFromBagAndSlot = function(_, bagID, slotID)
            return {
                bagID = bagID,
                slotIndex = slotID,
                HasAnyLocation = function() return true end,
            }
        end,
    }

    env.C_Item = {
        DoesItemExist = function(loc)
            local b = state.bagSlots[loc.bagID]
            return b ~= nil and b.items[loc.slotIndex] ~= nil
        end,
        IsBoundToAccountUntilEquip = function(loc)
            local b = state.bagSlots[loc.bagID]
            local info = b and b.items[loc.slotIndex]
            local meta = info and state.itemMeta[info.itemID]
            if meta and meta.isWue ~= nil then return meta.isWue end
            return false
        end,
        IsBound = function(loc)
            local b = state.bagSlots[loc.bagID]
            local info = b and b.items[loc.slotIndex]
            return info and info.isBound == true or false
        end,
        GetItemInfoInstant = function(ref)
            local id = type(ref) == "number" and ref or tonumber(tostring(ref or ""):match("item:(%d+)")) or 0
            local m = state.itemMeta[id] or {}
            return id, m.itemType or "Miscellaneous", m.itemSubType or "Junk",
                m.equipLoc or "", m.icon or 134400, m.classID or 15, m.subClassID or 0
        end,
        GetItemInfo = function(ref)
            local id = type(ref) == "number" and ref or tonumber(tostring(ref or ""):match("item:(%d+)")) or 0
            local m = state.itemMeta[id] or {}
            return m.name or ("Item " .. id), ref, m.quality or 4, m.ilvl or 655, 0,
                m.itemType or "Miscellaneous", m.itemSubType or "Other", 1,
                m.equipLoc or "", m.icon or 134400, 0, m.classID or 15, m.subClassID or 0,
                0, m.expacID or 11
        end,
        GetDetailedItemLevelInfo = function(ref)
            local id = type(ref) == "number" and ref or tonumber(tostring(ref or ""):match("item:(%d+)")) or 0
            local m = state.itemMeta[id]
            return (m and m.ilvl) or 655
        end,
        GetItemIconByID = function() return 134400 end,
    }

    env.C_Housing = {
        IsDecorItem = function(ref)
            local id = type(ref) == "number" and ref or tonumber(tostring(ref or ""):match("item:(%d+)")) or 0
            local m = state.itemMeta[id]
            return m ~= nil and m.isDecor == true
        end,
    }

    env.C_TooltipInfo = {
        GetBagItem = function(bagID, slotID)
            state.tooltipScanCalls = state.tooltipScanCalls + 1
            return state.bagTooltips[bagID .. ":" .. slotID]
        end,
        GetHyperlink = function(link)
            state.tooltipScanCalls = state.tooltipScanCalls + 1
            return state.linkTooltips[link]
        end,
    }

    env.C_Container = {
        GetContainerNumSlots = function(bagID)
            local b = state.bagSlots[bagID]
            return b and b.numSlots or 0
        end,
        GetContainerNumFreeSlots = function(bagID)
            local b = state.bagSlots[bagID]
            if not b then return 0, 0 end
            local used = 0
            for _ in pairs(b.items) do used = used + 1 end
            return math.max(0, (b.numSlots or 0) - used), 0
        end,
        GetContainerItemInfo = function(bagID, slotID)
            local b = state.bagSlots[bagID]
            return b and b.items[slotID] or nil
        end,
        GetContainerItemCooldown = function() return 0, 0, 0 end,
        PickupContainerItem = function(bagID, slotID)
            table.insert(state.pickupCalls, { bag = bagID, slot = slotID })
            if #state.pickupCalls % 2 == 0 then
                local src = state.pickupCalls[#state.pickupCalls - 1]
                local dst = state.pickupCalls[#state.pickupCalls]
                local sb = state.bagSlots[src.bag]
                local db = state.bagSlots[dst.bag]
                if sb and db then
                    db.items[dst.slot] = sb.items[src.slot]
                    sb.items[src.slot] = nil
                end
            end
        end,
        UseContainerItem = function(bagID, slotID, target, bankType, isReagent)
            table.insert(state.useContainerCalls, { bag = bagID, slot = slotID, bankType = bankType, isReagent = isReagent })
        end,
    }

    env.C_CurrencyInfo = {
        GetBackpackCurrencyInfo = function() return nil end,
        GetCurrencyListSize = function() return #state.currencies end,
        GetCurrencyListInfo = function(i) return state.currencies[i] end,
        GetCurrencyListLink = function(i)
            local c = state.currencies[i]
            if c and c.currencyID then
                return string.format("|Hcurrency:%d|h[%s]|h", c.currencyID, c.name or "Currency")
            end
            return nil
        end,
        SetCurrencyBackpack = function() end,
    }

    env.C_Bank = {
        FetchDepositedMoney = function() return 0 end,
        CanUseBank = function() return true end,
        FetchPurchasedBankTabData = function(bankType)
            return state.bankTabData[bankType]
        end,
        IsItemAllowedInBankType = function(bankType, loc)
            if bankType ~= env.Enum.BankType.Account then return true end
            local b = state.bagSlots[loc.bagID]
            local info = b and b.items[loc.slotIndex]
            local meta = info and state.itemMeta[info.itemID]
            if meta and meta.bankAllowed ~= nil then return meta.bankAllowed end
            return true
        end,
    }

    env.GetGuildBankMoney = function() return 0 end
    env.GetGuildBankWithdrawMoney = function() return 0 end
    env.CanWithdrawGuildBankMoney = function() return false end
    env.IsInGuild = function() return false end
    env.tinsert = table.insert
    env.tremove = table.remove
    env.wipe = function(t)
        if type(t) ~= "table" then return t end
        for k in pairs(t) do t[k] = nil end
        return t
    end
    env.hooksecurefunc = function() end
    env.C_AddOns = {
        GetAddOnMetadata = function() return "2.12.0" end,
        IsAddOnLoaded = function() return false end,
        GetAddOnEnableState = function() return 0 end,
    }
    env.C_Timer = {
        After = function(_, fn) if fn then fn() end end,
        NewTimer = function() return { Cancel = function() end } end,
    }
    env.C_EventUtils = { IsEventValid = function() return true end }

    local function NewWidget(wType, name, parent)
        local w = {
            _type = wType, _name = name, _parent = parent,
            _shown = true, _alpha = 1, _scale = 1,
            _width = 560, _height = 420,
            _scripts = {}, _events = {}, _points = {},
            _attrs = {}, _setAttrCalls = {},
            _text = "", _texture = nil,
            _textColor = nil, _borderColor = nil,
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
        function w:EnableMouse() end
        function w:EnableMouseWheel() end
        function w:EnableKeyboard() end
        function w:SetPropagateKeyboardInput() end
        function w:SetMovable() end
        function w:SetResizable() end
        function w:SetResizeBounds() end
        function w:SetToplevel() end
        function w:SetUserPlaced() end
        function w:RegisterForDrag() end
        function w:RegisterForClicks() end
        function w:SetAttribute(k, v)
            self._attrs[k] = v
            table.insert(self._setAttrCalls, { key = k, value = v, inCombat = state.inCombat })
        end
        function w:GetAttribute(k) return self._attrs[k] end
        function w:StartMoving() end
        function w:StopMovingOrSizing() end
        function w:SetClipsChildren() end
        function w:SetClampedToScreen() end
        function w:SetClampRectInsets() end
        function w:SetHitRectInsets() end
        function w:SetFrameStrata() end
        function w:SetFrameLevel() end
        function w:GetFrameLevel() return 10 end
        function w:GetFrameStrata() return "MEDIUM" end
        function w:SetAutoFocus() end
        function w:SetMaxLetters() end
        function w:SetNumeric() end
        function w:SetTextInsets() end
        function w:SetFontObject() end
        function w:SetFocus() end
        function w:ClearFocus() end
        function w:HasFocus() return false end
        function w:HighlightText() end
        function w:SetCursorPosition() end
        function w:SetScrollChild(c) self._scrollChild = c end
        function w:GetScrollChild() return self._scrollChild end
        function w:SetVerticalScroll(v) self._vScroll = v end
        function w:GetVerticalScroll() return self._vScroll or 0 end
        function w:GetVerticalScrollRange() return 0 end
        function w:SetColorTexture() end
        function w:SetTexture(tex) self._texture = tex end
        function w:GetTexture() return self._texture end
        function w:SetVertexColor() end
        function w:SetTexCoord() end
        function w:SetRotation() end
        function w:SetDesaturated() end
        function w:SetSnapToPixelGrid() end
        function w:SetTexelSnappingBias() end
        function w:SetNormalTexture() end
        function w:SetPushedTexture() end
        function w:SetHighlightTexture() end
        function w:GetStringWidth() return (#tostring(self._text or "")) * 6.5 end
        function w:GetUnboundedStringWidth() return (#tostring(self._text or "")) * 6.5 end
        function w:GetStringHeight() return 14 end
        function w:SetEnabled() end
        function w:Enable() end
        function w:Disable() end
        function w:IsEnabled() return true end
        function w:IsMouseOver() return false end
        function w:Raise() end
        function w:SetSize(ww, hh) self._width = ww; self._height = hh end
        function w:SetWidth(ww) self._width = ww end
        function w:SetHeight(hh) self._height = hh end
        function w:GetWidth() return self._width end
        function w:GetHeight() return self._height end
        function w:GetLeft() return 200 end
        function w:GetRight() return 200 + self._width end
        function w:GetTop() return 620 end
        function w:GetBottom() return 620 - self._height end
        function w:SetScale(s) self._scale = s end
        function w:GetScale() return self._scale end
        function w:GetEffectiveScale() return self._scale end
        function w:ClearAllPoints() self._points = {} end
        function w:SetPoint(pt, relTo, relPt, x, y) table.insert(self._points, { pt, relTo, relPt, x, y }) end
        function w:SetAllPoints() end
        function w:SetBackdrop() end
        function w:SetBackdropColor() end
        function w:SetBackdropBorderColor(r, g, b, a) self._borderColor = { r, g, b, a } end
        function w:SetText(t) self._text = t end
        function w:GetText() return self._text end
        function w:SetTextColor(r, g, b, a) self._textColor = { r, g, b, a } end
        function w:SetFont() return true end
        function w:SetShadowColor() end
        function w:SetShadowOffset() end
        function w:SetJustifyH() end
        function w:SetJustifyV() end
        function w:SetWordWrap() end
        function w:SetID(id) self._id = id end
        function w:GetID() return self._id or 0 end
        function w:CreateAnimationGroup()
            return {
                SetLooping = function() end,
                CreateAnimation = function()
                    return { SetFromAlpha = function() end, SetToAlpha = function() end, SetDuration = function() end }
                end,
                IsPlaying = function() return false end,
                Play = function() end,
                Stop = function() end,
            }
        end
        function w:RegisterEvent(ev)
            self._events[ev] = true
            state.eventFrames[self] = true
        end
        function w:UnregisterEvent(ev) self._events[ev] = nil end
        function w:SetScript(ev, fn) self._scripts[ev] = fn end
        function w:GetScript(ev) return self._scripts[ev] end
        function w:HookScript(ev, fn)
            local prev = self._scripts[ev]
            self._scripts[ev] = function(...)
                if prev then prev(...) end
                fn(...)
            end
        end
        function w:CreateFontString() return NewWidget("FontString", nil, self) end
        function w:CreateTexture() return NewWidget("Texture", nil, self) end
        if name then env[name] = w end
        return w
    end

    env.UIParent = NewWidget("Frame", "UIParent", nil)
    env.UIParent._width = 1920
    env.UIParent._height = 1080
    env.CreateFrame = function(wType, name, parent, template)
        local w = NewWidget(wType, name, parent)
        w._template = template
        if type(template) == "string" and template:find("ContainerFrameItemButtonTemplate", 1, true) then
            local nativeOnClick = function(self, button)
                local p = self:GetParent()
                local bID = (p and p.GetBagID and p:GetBagID()) or (p and p.GetID and p:GetID()) or self.dbBag
                local sID = self:GetID()
                table.insert(state.nativeOnClickCalls, { bag = bID, slot = sID, button = button })
            end
            w._nativeOnClick = nativeOnClick
            w._scripts["OnClick"] = nativeOnClick
        end
        return w
    end
    env.GameTooltip = NewWidget("GameTooltip", "GameTooltip", env.UIParent)
    env.GameTooltip.SetOwner = function(self) self._lines = {} end
    env.GameTooltip.ClearLines = function(self) self._lines = {} end
    env.GameTooltip.AddLine = function(self, text)
        self._lines = self._lines or {}
        table.insert(self._lines, text)
    end
    env.GameTooltip.AddDoubleLine = function(self, l, r)
        self._lines = self._lines or {}
        table.insert(self._lines, tostring(l) .. " " .. tostring(r))
    end

    if opts.seedDB then
        env.DynamicBagsDB = opts.seedDB
    end

    if opts.withSuite then
        env.DynamicSuite = {
            version = "2.12.0",
            modules = {},
            Changelogs = {},
            RegisterModule = function() end,
            GetSuiteAccent = function() return 0.22, 0.74, 0.97 end,
        }
        env.DynamicSuiteDB = { global = { disabledModules = {} } }
    end

    local chunk, err = loadfile(BAGS_PATH)
    if not chunk then error("Failed to load " .. BAGS_PATH .. ": " .. tostring(err)) end
    setfenv(chunk, env)
    chunk(opts.withSuite and "DynamicSuite" or "DynamicBags")

    local function FireEvent(ev, ...)
        for f in pairs(state.eventFrames) do
            if f._events[ev] and f._scripts.OnEvent then
                f._scripts.OnEvent(f, ev, ...)
            end
        end
    end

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
    RunTest(mode.label .. ": Upgrade Track extraction, caching, secret-value safety & search tokens", function()
        local h = CreateHarness({
            withSuite = mode.withSuite,
            seedDB = { badges = { ilvl = false } },
        })
        local dbag = h.env.DynamicBags
        local U = dbag.U
        dbag.InitDB()

        -- Non-destructive migration: user's ilvl=false preserved, upgradeTrack defaults true
        assertEqual(h.env.DynamicBagsDB.badges.ilvl, false, "Existing ilvl=false must be preserved")
        assertEqual(h.env.DynamicBagsDB.badges.upgradeTrack, true, "upgradeTrack must migrate to default true")

        local cases = {
            { slot = 1, link = "|Hitem:1001|h[Vet Helm]|h",   line = "Upgrade Level: Veteran 4/8",                 expTrack = "veteran",    expTag = "V4/8" },
            { slot = 2, link = "|Hitem:1002|h[Champ Chest]|h", line = "Upgrade Level: Champion 3/8",               expTrack = "champion",   expTag = "C3/8" },
            { slot = 3, link = "|Hitem:1003|h[Hero Legs]|h",   line = "Upgrade Level: Hero 2/6",                   expTrack = "hero",       expTag = "H2/6" },
            { slot = 4, link = "|Hitem:1004|h[Myth Blade]|h",  line = "Upgrade Level: Myth 1/6",                   expTrack = "myth",       expTag = "M1/6" },
            { slot = 5, link = "|Hitem:1005|h[Adv Boots]|h",   line = "|cFF00FF00Upgrade Level: Adventurer 5/8|r", expTrack = "adventurer", expTag = "A5/8" },
            { slot = 6, link = "|Hitem:1006|h[Exp Belt]|h",    line = "Upgrade Level: Explorer 1/8",               expTrack = "explorer",   expTag = "E1/8" },
        }

        local entries = {}
        for _, c in ipairs(cases) do
            h.state.bagTooltips["0:" .. c.slot] = {
                lines = {
                    { leftText = "Soulbound" },
                    { leftText = c.line },
                },
            }
            local e = {
                bag = 0, slot = c.slot, itemID = 1000 + c.slot, link = c.link,
                classID = h.env.Enum.ItemClass.Armor, quality = 4, isBound = true,
                expacID = 11, name = "Gear " .. c.slot,
            }
            U.ScanGearTooltip(e)
            assertEqual(e.upgradeTrack, c.expTrack, "Track key for " .. c.expTag)
            assertEqual(e.upgradeTrackTag, c.expTag, "Track tag for " .. c.expTag)
            entries[c.expTrack] = e
        end

        -- Verify zero extra tooltip scans on repeat U.ScanGearTooltip call
        local scansBefore = h.state.tooltipScanCalls
        U.ScanGearTooltip(entries.hero)
        assertEqual(h.state.tooltipScanCalls, scansBefore, "Cached ScanGearTooltip must perform 0 extra tooltip calls")
        assertEqual(entries.hero.upgradeTrackTag, "H2/6", "Cached tag must remain H2/6")

        -- Verify secret-value tooltip line does not throw
        local secretStr = "SECRET_UPGRADE_LINE"
        h.state.secretMarkers[secretStr] = true
        h.state.bagTooltips["0:9"] = { lines = { { leftText = secretStr } } }
        local secretEntry = { bag = 0, slot = 9, itemID = 1009, link = "|Hitem:1009|h[Secret]|h", classID = 4, quality = 4, isBound = true }
        U.ScanGearTooltip(secretEntry)
        assertEqual(secretEntry.upgradeTrackTag, nil, "Secret tooltip line must safely yield nil track")

        -- Verify U.ObjMatches upgrade track & midnight tokens
        assertTrue(U.ObjMatches(entries.myth, "myth"), "ObjMatches 'myth'")
        assertTrue(not U.ObjMatches(entries.hero, "myth"), "Hero item must not match 'myth'")
        assertTrue(U.ObjMatches(entries.hero, "hero"), "ObjMatches 'hero'")
        assertTrue(U.ObjMatches(entries.champion, "champ"), "ObjMatches 'champ'")
        assertTrue(U.ObjMatches(entries.champion, "champion"), "ObjMatches 'champion'")
        assertTrue(U.ObjMatches(entries.veteran, "vet"), "ObjMatches 'vet'")
        assertTrue(U.ObjMatches(entries.veteran, "veteran"), "ObjMatches 'veteran'")
        assertTrue(U.ObjMatches(entries.adventurer, "adv"), "ObjMatches 'adv'")
        assertTrue(U.ObjMatches(entries.adventurer, "adventurer"), "ObjMatches 'adventurer'")
        assertTrue(U.ObjMatches(entries.explorer, "exp"), "ObjMatches 'exp'")
        assertTrue(U.ObjMatches(entries.explorer, "explorer"), "ObjMatches 'explorer'")
        assertTrue(U.ObjMatches(entries.hero, "midnight"), "expacID 11 item matches 'midnight'")
        local oldItem = { name = "Legacy Plate", expacID = 10, classID = 4 }
        assertTrue(not U.ObjMatches(oldItem, "midnight"), "expacID 10 item must not match 'midnight'")

        -- Verify slot overlay renders Upgrade Track badge and respects toggle + stack count
        local btn = h.NewWidget("Button", nil, h.env.UIParent)
        U.BuildOverlay(btn)
        U.StyleButton(btn, entries.hero)
        assertEqual(btn.dbOverlay.track:GetText(), "H2/6", "Overlay track text must show H2/6")
        assertTrue(btn.dbOverlay.trackBg:IsShown(), "Overlay trackBg must show when enabled")

        h.env.DynamicBagsDB.badges.upgradeTrack = false
        U.StyleButton(btn, entries.hero)
        assertEqual(btn.dbOverlay.track:GetText(), "", "Overlay track text must hide when toggle is Off")
        assertTrue(not btn.dbOverlay.trackBg:IsShown(), "Overlay trackBg must hide when toggle is Off")

        h.env.DynamicBagsDB.badges.upgradeTrack = true
        entries.hero.count = 5
        U.StyleButton(btn, entries.hero)
        assertEqual(btn.dbOverlay.track:GetText(), "", "Overlay track must not overlap stack counts (count > 1)")
    end)

    RunTest(mode.label .. ": Real Bank Tab Names & Icons + clean Tab N fallback", function()
        local h = CreateHarness({ withSuite = mode.withSuite })
        local dbag = h.env.DynamicBags
        local U = dbag.U
        dbag.InitDB()

        h.state.bagSlots[6]  = { numSlots = 98, items = {} }
        h.state.bagSlots[7]  = { numSlots = 98, items = {} }
        h.state.bagSlots[13] = { numSlots = 98, items = {} }
        h.state.bagSlots[14] = { numSlots = 98, items = {} }

        h.state.bankTabData[h.env.Enum.BankType.Character] = {
            { ID = 6, name = "Raid Gear",   icon = 135349 },
            { ID = 7, name = "Consumables", icon = 134830 },
        }
        h.state.bankTabData[h.env.Enum.BankType.Account] = {
            { ID = 13, name = "Warbound Vault", icon = 133633 },
            { ID = 14, name = "Midnight Mats",  icon = 134400 },
        }

        h.FireEvent("BANKFRAME_OPENED")

        local charTabs = U.GetVaultTabsMeta("BANK")
        assertEqual(#charTabs, 2, "Character bank should have 2 tabs")
        assertEqual(charTabs[1].name, "Raid Gear", "Character tab 1 real name")
        assertEqual(charTabs[1].icon, 135349, "Character tab 1 real icon")
        assertEqual(charTabs[2].name, "Consumables", "Character tab 2 real name")

        local wbTabs = U.GetVaultTabsMeta("WARBAND")
        assertEqual(#wbTabs, 2, "Warband bank should have 2 tabs")
        assertEqual(wbTabs[1].name, "Warbound Vault", "Warband tab 1 real name")
        assertEqual(wbTabs[1].icon, 133633, "Warband tab 1 real icon")
        assertEqual(wbTabs[2].name, "Midnight Mats", "Warband tab 2 real name")

        -- SnapshotBank persists real names/icons and RenderCompanionBank populates buttons
        U.SnapshotBank(true)
        local bw = U.EnsureCompanionBankWindow()
        bw:Show()
        U.RenderCompanionBank(true)
        assertEqual(bw.subTabBtns[2]._tooltipName, "Raid Gear", "Sub-tab 1 tooltip must use real name")
        assertEqual(bw.subTabBtns[2].tabIcon:GetTexture(), 135349, "Sub-tab 1 icon must use real icon")

        -- Fallback when C_Bank.FetchPurchasedBankTabData is unavailable
        h.env.C_Bank.FetchPurchasedBankTabData = nil
        local fallbackChar = U.GetVaultTabsMeta("BANK")
        assertEqual(fallbackChar[1].name, "Tab 1", "Fallback tab 1 name must be Tab 1")
        assertEqual(fallbackChar[2].name, "Tab 2", "Fallback tab 2 name must be Tab 2")

        -- Fallback when C_Bank.FetchPurchasedBankTabData throws or returns secret names
        local secName = "SECRET_TAB"
        h.state.secretMarkers[secName] = true
        h.env.C_Bank.FetchPurchasedBankTabData = function()
            return { { ID = 13, name = secName, icon = secName }, { ID = 14, name = "", icon = nil } }
        end
        local fallbackWb = U.GetVaultTabsMeta("WARBAND")
        assertEqual(fallbackWb[1].name, "Tab 1", "Secret tab name must fall back cleanly to Tab 1")
        assertEqual(fallbackWb[1].icon, nil, "Secret tab icon must be ignored")
        assertEqual(fallbackWb[2].name, "Tab 2", "Empty tab name must fall back cleanly to Tab 2")
    end)

    RunTest(mode.label .. ": One-Click Deposit Warbound safety, filtering & combat guard", function()
        local h = CreateHarness({ withSuite = mode.withSuite })
        local dbag = h.env.DynamicBags
        local U = dbag.U
        dbag.InitDB()

        local Armor = h.env.Enum.ItemClass.Armor
        local Weapon = h.env.Enum.ItemClass.Weapon
        local Consumable = h.env.Enum.ItemClass.Consumable

        -- Setup items in player bag 0
        h.state.itemMeta[2001] = { classID = Armor,      isWue = true,  bankAllowed = true }
        h.state.itemMeta[2002] = { classID = Weapon,     isWue = true,  bankAllowed = true }
        h.state.itemMeta[2003] = { classID = Armor,      isWue = false, bankAllowed = false } -- Soulbound
        h.state.itemMeta[2004] = { classID = Armor,      isWue = false, bankAllowed = true }  -- BoE
        h.state.itemMeta[2005] = { classID = Weapon,     isWue = true,  bankAllowed = true }
        h.state.itemMeta[2006] = { classID = Consumable, isWue = true,  bankAllowed = true }  -- Non-gear

        h.state.bagSlots[0] = {
            numSlots = 6,
            items = {
                [1] = { itemID = 2001, hyperlink = "|Hitem:2001|h[Warbound Helm]|h",  stackCount = 1, quality = 4, isLocked = false, isBound = true },
                [2] = { itemID = 2002, hyperlink = "|Hitem:2002|h[Locked Blade]|h",   stackCount = 1, quality = 4, isLocked = true,  isBound = true },
                [3] = { itemID = 2003, hyperlink = "|Hitem:2003|h[Soulbound Legs]|h", stackCount = 1, quality = 4, isLocked = false, isBound = true },
                [4] = { itemID = 2004, hyperlink = "|Hitem:2004|h[BoE Belt]|h",       stackCount = 1, quality = 4, isLocked = false, isBound = false },
                [5] = { itemID = 2005, hyperlink = "|Hitem:2005|h[Warbound Axe]|h",   stackCount = 1, quality = 4, isLocked = false, isBound = true },
                [6] = { itemID = 2006, hyperlink = "|Hitem:2006|h[Warbound Food]|h",  stackCount = 5, quality = 1, isLocked = false, isBound = true },
            },
        }
        h.state.bagSlots[13] = { numSlots = 10, items = {} }

        -- Offline guard
        local offCount, offReason = U.DepositWarboundGear()
        assertEqual(offCount, 0, "Offline deposit must move 0 items")
        assertEqual(offReason, "offline", "Offline deposit reason")

        -- Open live Banker
        h.FireEvent("BANKFRAME_OPENED")
        local bw = U.EnsureCompanionBankWindow()
        bw:Show()
        U.RenderCompanionBank(true)
        assertTrue(bw.depositWarboundBtn:IsShown(), "Deposit Warbound button must show at live Banker out of combat")

        -- Combat guard
        h.state.inCombat = true
        h.FireEvent("PLAYER_REGEN_DISABLED")
        assertTrue(not bw.depositWarboundBtn:IsShown(), "Deposit Warbound button must hide in combat")
        local cCount, cReason = U.DepositWarboundGear()
        assertEqual(cCount, 0, "Combat deposit must move 0 items")
        assertEqual(cReason, "combat", "Combat deposit reason")
        assertEqual(#h.state.pickupCalls, 0, "Zero PickupContainerItem calls during combat")

        -- Out of combat: deposit eligible Warbound gear only (slots 1 and 5)
        h.state.inCombat = false
        h.FireEvent("PLAYER_REGEN_ENABLED")
        assertTrue(bw.depositWarboundBtn:IsShown(), "Deposit Warbound button must re-show after combat")
        local deposited, reason = U.DepositWarboundGear()
        assertEqual(reason, "ok", "DepositWarboundGear should succeed")
        assertEqual(deposited, 2, "Must deposit exactly 2 eligible Warbound gear items")
        assertEqual(h.state.bagSlots[0].items[1], nil, "Slot 1 (eligible WUE armor) moved out of bags")
        assertEqual(h.state.bagSlots[0].items[5], nil, "Slot 5 (eligible WUE weapon) moved out of bags")
        assertTrue(h.state.bagSlots[0].items[2] ~= nil, "Slot 2 (locked WUE) must stay in bags")
        assertTrue(h.state.bagSlots[0].items[3] ~= nil, "Slot 3 (soulbound) must stay in bags")
        assertTrue(h.state.bagSlots[0].items[4] ~= nil, "Slot 4 (BoE) must stay in bags")
        assertTrue(h.state.bagSlots[0].items[6] ~= nil, "Slot 6 (non-gear) must stay in bags")
        assertEqual(h.state.bagSlots[13].items[1].itemID, 2001, "Warband slot 1 received item 2001")
        assertEqual(h.state.bagSlots[13].items[2].itemID, 2005, "Warband slot 2 received item 2005")
    end)

    RunTest(mode.label .. ": Currency Picker cap lift (> 18 currencies) & Housing Decor sub-split", function()
        local h = CreateHarness({ withSuite = mode.withSuite })
        local dbag = h.env.DynamicBags
        local U = dbag.U
        dbag.InitDB()

        -- 1. Populate 25 valid currencies + 2 headers
        table.insert(h.state.currencies, { name = "Midnight", isHeader = true })
        for i = 1, 25 do
            table.insert(h.state.currencies, {
                name = "Test Currency " .. i,
                quantity = i * 10,
                iconFileID = 134400 + i,
                isHeader = false,
                isShowInBackpack = (i == 1),
                currencyID = 3000 + i,
            })
        end
        table.insert(h.state.currencies, { name = "Legacy", isHeader = true })

        local anchor = h.NewWidget("Button", nil, h.env.UIParent)
        local entries = U.ShowCurrencyPickerMenu(anchor)
        assertEqual(#entries, 26, "Currency picker must include all 25 currencies + Blizzard tab link (no 18 cap)")
        assertTrue(h.env.DynamicBagsDropdownMenu.searchWrap:IsShown(), "Search bar must be shown for > 12 currencies")

        -- 2. Housing Decor sub-split & Open (N) compatibility
        assertEqual(h.env.DynamicBagsDB.splitHousingDecor, true, "splitHousingDecor must default to true")
        h.state.itemMeta[5001] = { classID = 15, subClassID = 0, name = "Silvermoon Chandelier", isDecor = true, quality = 3 }
        h.state.itemMeta[5002] = { classID = 15, subClassID = 0, name = "Plain Stone", isDecor = false, quality = 1 }
        h.state.bagSlots[0] = {
            numSlots = 2,
            items = {
                [1] = { itemID = 5001, hyperlink = "|Hitem:5001|h[Silvermoon Chandelier]|h", stackCount = 1, quality = 3, isBound = true },
                [2] = { itemID = 5002, hyperlink = "|Hitem:5002|h[Plain Stone]|h",           stackCount = 1, quality = 1, isBound = false },
            },
        }
        h.state.bagTooltips["0:1"] = {
            lines = {
                { leftText = "Soulbound" },
                { leftText = "Housing Decor" },
                { leftText = "Use: Add this decor to your House Chest." },
            },
        }

        local eDecor = U.MakeEntry(0, 1, h.state.bagSlots[0].items[1])
        local eMisc  = U.MakeEntry(0, 2, h.state.bagSlots[0].items[2])
        assertTrue(eDecor.isHousingDecor == true, "Decor item must be flagged isHousingDecor=true")
        assertTrue(eMisc.isHousingDecor == false, "Plain misc item must not be flagged isHousingDecor")

        -- Enabled: routes to misc:decor ("Housing Decor")
        local layoutOn = U.PackLayout({ eDecor, eMisc }, "CATEGORY", 10, 36, 12, nil)
        local foundDecorSec, foundMiscSec = false, false
        for _, sec in ipairs(layoutOn.sections) do
            if sec.key == "misc:decor" and sec.label == "Housing Decor" then
                foundDecorSec = true
            elseif sec.key == "misc" then
                foundMiscSec = true
            end
        end
        assertTrue(foundDecorSec, "Housing Decor must route to misc:decor ('Housing Decor') when enabled")
        assertTrue(foundMiscSec, "Plain misc item must remain in misc section")

        -- Open (N) compatibility check: EvaluateBagSlotOpenable still classifies as DECOR
        local cand = U.EvaluateBagSlotOpenable(0, 1, {})
        assertTrue(cand ~= nil and cand.kind == "DECOR", "Open (N) EvaluateBagSlotOpenable must remain intact for Housing Decor")

        -- Disabled: Housing Decor falls back to misc
        h.env.DynamicBagsDB.splitHousingDecor = false
        local layoutOff = U.PackLayout({ eDecor, eMisc }, "CATEGORY", 10, 36, 12, nil)
        local stillHasDecorSec = false
        for _, sec in ipairs(layoutOff.sections) do
            if sec.key == "misc:decor" then stillHasDecorSec = true end
        end
        assertTrue(not stillHasDecorSec, "Housing Decor must fall back to misc when splitHousingDecor=false")
    end)

    RunTest(mode.label .. ": Fixed-Corner Upgrade Track & Context-Aware Equipment Set Pip Layout", function()
        local h = CreateHarness({ withSuite = mode.withSuite })
        local dbag = h.env.DynamicBags
        local U = dbag.U
        dbag.InitDB()

        local btnPlain = h.NewWidget("Button", nil, h.env.UIParent)
        local btnEq    = h.NewWidget("Button", nil, h.env.UIParent)
        local btnWue   = h.NewWidget("Button", nil, h.env.UIParent)
        U.BuildOverlay(btnPlain)
        U.BuildOverlay(btnEq)
        U.BuildOverlay(btnWue)

        assertEqual(btnEq.dbOverlay.set, nil, "Legacy EQ FontString removed so 3-digit ilvl never overlaps")
        assertTrue(btnEq.dbOverlay.setPip ~= nil and btnEq.dbOverlay.setPipBorder ~= nil, "Compact gold pip and border textures exist")
        assertEqual(btnEq.dbOverlay.setPip:GetWidth(), 5, "Gold pip width is 5px")
        assertEqual(btnEq.dbOverlay.setPip:GetHeight(), 5, "Gold pip height is 5px")
        assertEqual(btnEq.dbOverlay.setPipBorder:GetWidth(), 7, "Gold pip 1px border width is 7px")
        assertEqual(btnEq.dbOverlay.setPipBorder:GetHeight(), 7, "Gold pip 1px border height is 7px")

        local plainGear = {
            classID = h.env.Enum.ItemClass.Armor, quality = 4, ilvl = 340, count = 1,
            cat = "gear", upgradeTrack = "hero", upgradeTrackTag = "H4/6",
        }
        local eqGear = {
            bag = 0, slot = 1,
            classID = h.env.Enum.ItemClass.Armor, quality = 4, ilvl = 340, count = 1,
            cat = "eqset", setName = "Raid", upgradeTrack = "myth", upgradeTrackTag = "M6/6",
        }
        local wueGear = {
            classID = h.env.Enum.ItemClass.Armor, quality = 4, ilvl = 320, count = 1,
            cat = "wue", binding = "WUE", upgradeTrack = "veteran", upgradeTrackTag = "V2/6",
        }

        for _, iconSz in ipairs({ 36, 28 }) do
            h.env.DynamicBagsDB.iconSize = iconSz
            h.env.DynamicBagsDB.viewMode = "CATEGORY"
            h.env.DynamicBagsDB.badges.eqset = true
            h.env.C_Container.IsContainerItemAnUpgrade = function() return false end
            eqGear.cat = "eqset"
            eqGear.upgradeGen = nil

            U.StyleButton(btnPlain, plainGear)
            U.StyleButton(btnEq, eqGear)
            U.StyleButton(btnWue, wueGear)

            local pPlain = btnPlain.dbOverlay.track._points[1]
            local pEq    = btnEq.dbOverlay.track._points[1]
            local pWue   = btnWue.dbOverlay.track._points[1]

            assertEqual(pPlain[1], "BOTTOMRIGHT", "Non-EQ track point at iconSize " .. iconSz)
            assertEqual(pPlain[4], -2, "Non-EQ track x offset")
            assertEqual(pPlain[5], 2, "Non-EQ track y offset")

            assertEqual(pEq[1], "BOTTOMRIGHT", "EQ track point must stay BOTTOMRIGHT at iconSize " .. iconSz)
            assertEqual(pEq[4], pPlain[4], "EQ track x offset must match non-EQ")
            assertEqual(pEq[5], pPlain[5], "EQ track y offset must match non-EQ (never shifted to centre)")

            assertEqual(pWue[1], "BOTTOMRIGHT", "WUE track point must stay BOTTOMRIGHT at iconSize " .. iconSz)
            assertEqual(pWue[5], 2, "WUE track y offset must remain 2")

            local bindPt = btnWue.dbOverlay.bind._points[1]
            assertEqual(btnWue.dbOverlay.bind:GetText(), "WUE", "WUE bind badge shown")
            assertEqual(bindPt[1], "BOTTOMLEFT", "Bind badge locked to BOTTOMLEFT")

            -- (a) Category view + inside Equipment Set category: pip hidden automatically
            assertEqual(btnEq.dbOverlay.ilvl:GetText(), "340", "3-digit ilvl renders cleanly")
            assertTrue(not btnEq.dbOverlay.setPip:IsShown(), "Gold pip hidden inside eqset category at iconSize " .. iconSz)
            assertTrue(not btnEq.dbOverlay.setPipBorder:IsShown(), "Gold pip border hidden inside eqset category")

            -- (b1) Single Grid mode: gold pip shown at TOPRIGHT (-2, -2) even when cat == 'eqset'
            h.env.DynamicBagsDB.viewMode = "GRID"
            U.StyleButton(btnEq, eqGear)
            assertTrue(btnEq.dbOverlay.setPip:IsShown(), "Gold pip shown in Single Grid mode at iconSize " .. iconSz)
            assertTrue(btnEq.dbOverlay.setPipBorder:IsShown(), "Gold pip border shown in Single Grid mode")
            local pipPtGrid = btnEq.dbOverlay.setPip._points[1]
            assertEqual(pipPtGrid[1], "TOPRIGHT", "Gold pip anchored TOPRIGHT in Grid mode")
            assertEqual(pipPtGrid[4], -2, "Gold pip x offset -2")
            assertEqual(pipPtGrid[5], -2, "Gold pip y offset -2 when no upgrade arrow")

            -- (b2) Category view outside eqset (New Items or pinned to gear): gold pip shown
            h.env.DynamicBagsDB.viewMode = "CATEGORY"
            eqGear.cat = "new"
            U.StyleButton(btnEq, eqGear)
            assertTrue(btnEq.dbOverlay.setPip:IsShown(), "Gold pip shown for set item in New Items category")

            eqGear.cat = "gear"
            U.StyleButton(btnEq, eqGear)
            assertTrue(btnEq.dbOverlay.setPip:IsShown(), "Gold pip shown for set item pinned to Gear category")

            -- (b3) Upgrade arrow visible: gold pip shifts clear to TOPRIGHT (-2, -16)
            h.env.C_Container.IsContainerItemAnUpgrade = function() return true end
            eqGear.upgradeGen = nil
            U.StyleButton(btnEq, eqGear)
            assertTrue(btnEq.dbOverlay.up:IsShown(), "Upgrade arrow shown")
            assertTrue(btnEq.dbOverlay.setPip:IsShown(), "Gold pip remains shown with upgrade arrow")
            local pipPtUp = btnEq.dbOverlay.setPip._points[1]
            assertEqual(pipPtUp[1], "TOPRIGHT", "Gold pip stays TOPRIGHT with upgrade arrow")
            assertEqual(pipPtUp[4], -2, "Gold pip x offset -2 with upgrade arrow")
            assertEqual(pipPtUp[5], -16, "Gold pip shifts down to y=-16 clear of upgrade arrow")

            -- (c) Disabling db.badges.eqset hides pip everywhere (Category outside eqset & Single Grid)
            h.env.DynamicBagsDB.badges.eqset = false
            U.StyleButton(btnEq, eqGear)
            assertTrue(not btnEq.dbOverlay.setPip:IsShown(), "Gold pip hidden in Category view when db.badges.eqset=false")
            assertTrue(not btnEq.dbOverlay.setPipBorder:IsShown(), "Gold pip border hidden when db.badges.eqset=false")

            h.env.DynamicBagsDB.viewMode = "GRID"
            U.StyleButton(btnEq, eqGear)
            assertTrue(not btnEq.dbOverlay.setPip:IsShown(), "Gold pip hidden in Single Grid mode when db.badges.eqset=false")
            assertTrue(not btnEq.dbOverlay.setPipBorder:IsShown(), "Gold pip border hidden in Grid mode when db.badges.eqset=false")
        end
    end)

    RunTest(mode.label .. ": Guild Bank Gold Withdraw & Repairs Only footer + GUILDBANK_UPDATE_WITHDRAWMONEY", function()
        local h = CreateHarness({ withSuite = mode.withSuite })
        local dbag = h.env.DynamicBags
        local U = dbag.U
        dbag.InitDB()

        local gbState = {
            money = 5000000, -- 500g
            canWithdraw = true,
            canRepair = true,
            limit = -1,
        }
        h.env.GetGuildBankMoney = function() return gbState.money end
        h.env.CanWithdrawGuildBankMoney = function() return gbState.canWithdraw end
        h.env.CanGuildBankRepair = function() return gbState.canRepair end
        h.env.GetGuildBankWithdrawMoney = function() return gbState.limit end
        h.env.DepositGuildBankMoney = function() end
        h.env.WithdrawGuildBankMoney = function() end
        h.env.IsInGuild = function() return true end
        h.env.GetNumGuildBankTabs = function() return 1 end
        h.env.GetGuildBankTabInfo = function() return "Consumables", 134400, true, true, 5, 5 end
        h.env.GetGuildBankItemInfo = function() return nil end
        h.env.GetGuildBankItemLink = function() return nil end

        h.FireEvent("GUILDBANKFRAME_OPENED")
        U.OpenCompanionBank("GUILD", nil, true)
        local bw = U.EnsureCompanionBankWindow()
        bw:Show()
        U.RenderCompanionBank(true)

        -- State 1: CanWithdrawGuildBankMoney=true, limit=-1 (Unlimited)
        local txt1 = bw.footer.goldText:GetText()
        assertTrue(txt1:find("Gold Withdraw:", 1, true) ~= nil, "State 1 shows Gold Withdraw label")
        assertTrue(txt1:find("Unlimited", 1, true) ~= nil, "State 1 shows Unlimited")
        assertEqual(bw.footer.withdrawBtn.isDisabled, false, "State 1 enables Withdraw button")

        -- State 1b: Huge sentinel limit
        gbState.limit = 999999999999
        U.UpdateBankGoldFooter()
        assertTrue(bw.footer.goldText:GetText():find("Unlimited", 1, true) ~= nil, "Huge sentinel treated as Unlimited")

        -- State 2: CanWithdrawGuildBankMoney=true, numeric limit > 0
        gbState.limit = 1000000 -- 100g
        U.UpdateBankGoldFooter()
        local txt2 = bw.footer.goldText:GetText()
        assertTrue(txt2:find("Gold Withdraw:", 1, true) ~= nil, "State 2 shows Gold Withdraw label")
        assertTrue(txt2:find("100", 1, true) ~= nil, "State 2 formats numeric gold allowance")
        assertEqual(bw.footer.withdrawBtn.isDisabled, false, "State 2 enables Withdraw button")

        -- State 3: CanWithdrawGuildBankMoney=false, CanGuildBankRepair=true (Raider Repairs Only)
        gbState.canWithdraw = false
        gbState.canRepair = true
        gbState.limit = 250000 -- 25g
        U.UpdateBankGoldFooter()
        local txt3 = bw.footer.goldText:GetText()
        assertTrue(txt3:find("Repairs Only:", 1, true) ~= nil, "State 3 shows Repairs Only")
        assertTrue(txt3:find("Withdraw: None", 1, true) == nil, "State 3 never shows Withdraw: None")
        assertTrue(txt3:find("F87171", 1, true) == nil, "State 3 never uses alarming red text")
        assertEqual(bw.footer.withdrawBtn.isDisabled, true, "State 3 keeps cash Withdraw button disabled")
        bw.footer.withdrawBtn:GetScript("OnEnter")(bw.footer.withdrawBtn)
        local repTT = table.concat(h.env.GameTooltip._lines or {}, "\n")
        assertTrue(repTT:find("guild bank repairs", 1, true) ~= nil, "State 3 Withdraw tooltip explains guild repairs")

        -- State 3b: Repairs Only Unlimited
        gbState.limit = -1
        U.UpdateBankGoldFooter()
        local txt3b = bw.footer.goldText:GetText()
        assertTrue(txt3b:find("Repairs Only:", 1, true) ~= nil and txt3b:find("Unlimited", 1, true) ~= nil, "State 3b shows Repairs Only: Unlimited")

        -- State 4: Neither gold withdrawal nor repair permitted -> muted grey Gold Withdraw: None
        gbState.canWithdraw = false
        gbState.canRepair = false
        gbState.limit = 0
        U.UpdateBankGoldFooter()
        local txt4 = bw.footer.goldText:GetText()
        assertTrue(txt4:find("Gold Withdraw: None", 1, true) ~= nil, "State 4 shows Gold Withdraw: None")
        assertTrue(txt4:find("94A3B8", 1, true) ~= nil, "State 4 uses muted grey text")
        assertTrue(txt4:find("F87171", 1, true) == nil, "State 4 never uses alarming red text")
        assertEqual(bw.footer.withdrawBtn.isDisabled, true, "State 4 keeps Withdraw button disabled")
        bw.footer.goldHit:GetScript("OnEnter")(bw.footer.goldHit)
        local noneTT = table.concat(h.env.GameTooltip._lines or {}, "\n")
        assertTrue(noneTT:find("gold only", 1, true) ~= nil, "State 4 tooltip clarifies gold-only limit")

        -- Event refresh: GUILDBANK_UPDATE_WITHDRAWMONEY updates footer immediately
        gbState.canWithdraw = false
        gbState.canRepair = true
        gbState.limit = 500000 -- 50g
        h.FireEvent("GUILDBANK_UPDATE_WITHDRAWMONEY")
        assertTrue(bw.footer.goldText:GetText():find("Repairs Only:", 1, true) ~= nil, "GUILDBANK_UPDATE_WITHDRAWMONEY immediately refreshes footer")
    end)

    -- ------------------------------------------------------------------------
    -- Test 7: Pure native ContainerFrameItemButtonTemplate slot clicks in
    --         U.CreateSlotButton (Left-Click pickup/spell-targeting, no equip
    --         regression, Pin Menu, DynamicMail attach, live Warband deposit)
    -- ------------------------------------------------------------------------
    RunTest(mode.label .. ": Native ContainerFrameItemButtonTemplate slot clicks in U.CreateSlotButton", function()
        local h = CreateHarness({ withSuite = mode.withSuite })
        local dbag = h.env.DynamicBags
        local U = dbag.U
        dbag.InitDB()

        local btn = U.CreateSlotButton(2, 7)
        assertTrue(btn ~= nil, "CreateSlotButton returns slot button")

        -- (a) Pure native ContainerFrameItemButtonTemplate without SecureActionButtonTemplate,
        --     zero SetAttribute overrides, and OnClick never overwritten.
        assertEqual(btn._template, "ContainerFrameItemButtonTemplate", "Slot button uses pure ContainerFrameItemButtonTemplate")
        assertTrue(btn._template:find("SecureActionButtonTemplate", 1, true) == nil, "Slot button never mixes SecureActionButtonTemplate")
        assertEqual(btn:GetID(), 7, "Slot button ID matches slotID")
        assertEqual(btn.dbBag, 2, "Slot button tracks dbBag")
        assertEqual(btn.dbSlot, 7, "Slot button tracks dbSlot")
        assertEqual(#btn._setAttrCalls, 0, "CreateSlotButton never calls SetAttribute")
        assertEqual(btn:GetAttribute("type1"), nil, "type1 is never set")
        assertEqual(btn:GetAttribute("item1"), nil, "item1 is never set")
        assertEqual(btn:GetAttribute("type2"), nil, "type2 is never set")
        assertEqual(btn:GetAttribute("item2"), nil, "item2 is never set")
        assertTrue(type(btn._nativeOnClick) == "function", "Template provided native OnClick")
        assertEqual(btn:GetScript("OnClick"), btn._nativeOnClick, "CreateSlotButton never overwrites native OnClick")

        local preClick = btn:GetScript("PreClick")
        local onClick = btn:GetScript("OnClick")
        local postClick = btn:GetScript("PostClick")
        assertTrue(type(preClick) == "function", "Slot button has PreClick hook")
        assertTrue(type(postClick) == "function", "Slot button has PostClick hook")

        local function simulateClick(button)
            preClick(btn, button, false)
            onClick(btn, button, false)
            postClick(btn, button, false)
        end

        -- (b) Normal Left-Click and SpellIsTargeting() == true Left-Click both delegate
        --     cleanly to Blizzard's native OnClick without double-calling PickupContainerItem
        --     or calling UseContainerItem / equipping gear.
        h.state.inCombat = false
        h.env.SpellIsTargeting = function() return false end
        h.state.pickupCalls = {}
        h.state.useContainerCalls = {}
        h.state.nativeOnClickCalls = {}

        simulateClick("LeftButton")
        assertEqual(#h.state.nativeOnClickCalls, 1, "Normal Left-Click runs native OnClick once")
        assertEqual(h.state.nativeOnClickCalls[1].bag, 2, "Normal Left-Click resolves bag 2")
        assertEqual(h.state.nativeOnClickCalls[1].slot, 7, "Normal Left-Click resolves slot 7")
        assertEqual(h.state.nativeOnClickCalls[1].button, "LeftButton", "Normal Left-Click passes LeftButton")
        assertEqual(#h.state.pickupCalls, 0, "PostClick does not double-call PickupContainerItem on normal Left-Click")
        assertEqual(#h.state.useContainerCalls, 0, "Normal Left-Click never calls UseContainerItem / equips gear")
        assertEqual(#btn._setAttrCalls, 0, "Normal Left-Click never calls SetAttribute")

        h.env.SpellIsTargeting = function() return true end
        h.state.pickupCalls = {}
        h.state.useContainerCalls = {}
        h.state.nativeOnClickCalls = {}

        simulateClick("LeftButton")
        assertEqual(#h.state.nativeOnClickCalls, 1, "Spell-targeting Left-Click runs native OnClick once")
        assertEqual(h.state.nativeOnClickCalls[1].bag, 2, "Spell-targeting Left-Click resolves bag 2")
        assertEqual(h.state.nativeOnClickCalls[1].slot, 7, "Spell-targeting Left-Click resolves slot 7")
        assertEqual(btn:GetAttribute("type1"), nil, "Spell-targeting Left-Click never sets type1")
        assertEqual(btn:GetAttribute("item1"), nil, "Spell-targeting Left-Click never sets item1")
        assertEqual(#h.state.pickupCalls, 0, "PostClick does not double-call PickupContainerItem during spell targeting")
        assertEqual(#h.state.useContainerCalls, 0, "Spell-targeting Left-Click never equips/uses gear via addon")
        assertEqual(#btn._setAttrCalls, 0, "Spell-targeting Left-Click never calls SetAttribute")

        -- Modified Shift+Left-Click does not double-fire ContainerFrameItemButton_OnModifiedClick from PostClick
        local modClickCalls = 0
        h.env.IsShiftKeyDown = function() return true end
        h.env.IsModifiedClick = function() return true end
        h.env.ContainerFrameItemButton_OnModifiedClick = function() modClickCalls = modClickCalls + 1 end
        h.state.pickupCalls = {}
        simulateClick("LeftButton")
        assertEqual(modClickCalls, 0, "PostClick does not double-call ContainerFrameItemButton_OnModifiedClick")
        assertEqual(#h.state.pickupCalls, 0, "Shift+Left-Click does not manually call PickupContainerItem")
        h.env.IsShiftKeyDown = function() return false end
        h.env.IsModifiedClick = function() return false end

        -- (c) Alt + Right-Click opens the Pin Menu in PreClick
        local pinMenuCalls = {}
        local origShowPinMenu = U.ShowPinMenu
        U.ShowPinMenu = function(targetBtn)
            table.insert(pinMenuCalls, targetBtn)
        end
        h.env.IsAltKeyDown = function() return true end
        simulateClick("RightButton")
        assertEqual(#pinMenuCalls, 1, "Alt + Right-Click opens Pin Menu once")
        assertEqual(pinMenuCalls[1], btn, "Alt + Right-Click passes clicked slot button to ShowPinMenu")
        U.ShowPinMenu = origShowPinMenu
        h.env.IsAltKeyDown = function() return false end

        -- (d) Alt + Left-Click at open Send Mail window triggers DynamicMail.HandleBagSlotAltClick
        local mailAttachCalls = {}
        h.env.IsAltKeyDown = function() return true end
        h.env.MailFrame = { IsShown = function() return true end }
        h.env.SendMailFrame = { IsShown = function() return true end }
        h.env.DynamicMail = {
            HandleBagSlotAltClick = function(_, b, s)
                table.insert(mailAttachCalls, { bag = b, slot = s })
            end,
        }
        simulateClick("LeftButton")
        assertEqual(#mailAttachCalls, 1, "Alt + Left-Click triggers DynamicMail.HandleBagSlotAltClick")
        assertEqual(mailAttachCalls[1].bag, 2, "DynamicMail Alt + Left-Click receives bag 2")
        assertEqual(mailAttachCalls[1].slot, 7, "DynamicMail Alt + Left-Click receives slot 7")
        -- Debounce prevents double-trigger on same timestamp
        simulateClick("LeftButton")
        assertEqual(#mailAttachCalls, 1, "DynamicMail Alt + Left-Click debounce prevents duplicate trigger")
        -- Combat lockdown blocks DynamicMail Alt + Left-Click
        h.env.GetTime = function() return 200 end
        h.state.inCombat = true
        simulateClick("LeftButton")
        assertEqual(#mailAttachCalls, 1, "Combat lockdown skips DynamicMail Alt + Left-Click")
        h.state.inCombat = false
        h.env.IsAltKeyDown = function() return false end

        -- (e) Unmodified Right-Click at live Warband Bank runs U.DepositBagItemToActiveBank in PreClick
        local depositCalls = {}
        local origDeposit = U.DepositBagItemToActiveBank
        U.DepositBagItemToActiveBank = function(b, s)
            table.insert(depositCalls, { bag = b, slot = s })
            return true
        end
        h.FireEvent("BANKFRAME_OPENED")
        U.OpenCompanionBank("WARBAND", nil, true)
        local bw = U.EnsureCompanionBankWindow()
        bw:Show()

        simulateClick("RightButton")
        assertEqual(#depositCalls, 1, "Live Warband Right-Click calls U.DepositBagItemToActiveBank in PreClick")
        assertEqual(depositCalls[1].bag, 2, "Warband Right-Click passes bag 2")
        assertEqual(depositCalls[1].slot, 7, "Warband Right-Click passes slot 7")
        assertEqual(#btn._setAttrCalls, 0, "Live Warband Right-Click never calls SetAttribute")

        -- Combat lockdown skips live Warband Right-Click deposit and never calls SetAttribute
        h.state.inCombat = true
        simulateClick("RightButton")
        assertEqual(#depositCalls, 1, "Combat lockdown skips live Warband Right-Click deposit")
        assertEqual(#btn._setAttrCalls, 0, "Combat lockdown never calls SetAttribute")
        h.state.inCombat = false
        U.DepositBagItemToActiveBank = origDeposit
    end)
end

print(string.format("\nDynamicBags Midnight Endgame Suite: %d passed, %d failed.", passed, failed))
if failed > 0 then os.exit(1) end
