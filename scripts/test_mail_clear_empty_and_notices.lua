-- ============================================================================
-- Headless Lua 5.1 Test Suite: DynamicMail OpenAllMail Hide, Event-Driven
-- Clear Empty Queue & Empty Blizzard Recovery Notice Handling
-- ============================================================================

local passed, failed = 0, 0
local function assertEq(actual, expected, label)
    if actual == expected then
        passed = passed + 1
    else
        failed = failed + 1
        print(string.format("[FAIL] %s: expected=%s got=%s", tostring(label), tostring(expected), tostring(actual)))
    end
end

local function assertTrue(cond, label)
    if cond then
        passed = passed + 1
    else
        failed = failed + 1
        print(string.format("[FAIL] %s: expected truthy", tostring(label)))
    end
end

-- Minimal WoW frame & API harness
local framesByName = {}
local activeTimers = {}
local chatLog = {}
local nowSec = 100.0

local function makeFontString()
    local fs = { _text = "" }
    function fs:SetFont() end
    function fs:SetPoint() end
    function fs:SetJustifyH() end
    function fs:SetWordWrap() end
    function fs:SetMaxLines() end
    function fs:SetTextColor() end
    function fs:SetText(t) self._text = tostring(t or "") end
    function fs:GetText() return self._text end
    function fs:SetShown(v) self._shown = not not v end
    function fs:Show() self._shown = true end
    function fs:Hide() self._shown = false end
    return fs
end

local function makeTexture()
    local tx = {}
    function tx:SetSize() end
    function tx:SetHeight() end
    function tx:SetWidth() end
    function tx:SetPoint() end
    function tx:SetAllPoints() end
    function tx:SetTexture() end
    function tx:SetColorTexture() end
    function tx:SetVertexColor() end
    function tx:SetShown() end
    function tx:Show() end
    function tx:Hide() end
    return tx
end

local function makeFrame(ftype, name, parent)
    local f = {
        _type = ftype or "Frame",
        _name = name,
        _parent = parent,
        _shown = true,
        _level = 10,
        _scripts = {},
        _events = {},
    }
    function f:SetSize() end
    function f:SetWidth() end
    function f:SetHeight() end
    function f:SetPoint() end
    function f:SetAllPoints() end
    function f:ClearAllPoints() end
    function f:SetFrameStrata() end
    function f:SetFrameLevel(lvl) self._level = lvl or 1 end
    function f:GetFrameLevel() return self._level end
    function f:EnableMouse() end
    function f:RegisterForClicks() end
    function f:SetBackdrop() end
    function f:SetBackdropColor() end
    function f:SetBackdropBorderColor() end
    function f:GetTop() return 600 end
    function f:GetParent() return self._parent end
    function f:Show() self._shown = true end
    function f:Hide() self._shown = false end
    function f:SetShown(v)
        if v then self:Show() else self:Hide() end
    end
    function f:IsShown() return self._shown == true end
    function f:IsVisible() return self._shown == true end
    function f:SetScript(ev, fn) self._scripts[ev] = fn end
    function f:GetScript(ev) return self._scripts[ev] end
    function f:RegisterEvent(ev) self._events[ev] = true end
    function f:UnregisterEvent(ev) self._events[ev] = nil end
    function f:CreateFontString() return makeFontString() end
    function f:CreateTexture() return makeTexture() end
    if name then
        _G[name] = f
        framesByName[name] = f
    end
    return f
end

_G.CreateFrame = makeFrame
_G.SlashCmdList = {}
_G.UIParent = makeFrame("Frame", "UIParent", nil)
_G.UIParent.GetTop = function() return 1080 end
_G.MailFrame = makeFrame("Frame", "MailFrame", _G.UIParent)
_G.SendMailFrame = makeFrame("Frame", "SendMailFrame", _G.MailFrame)
_G.SendMailFrame:Hide()
_G.InboxFrame = makeFrame("Frame", "InboxFrame", _G.MailFrame)
_G.OpenAllMail = makeFrame("Button", "OpenAllMail", _G.InboxFrame)
_G.OpenAllMail:Show()

_G.DEFAULT_CHAT_FRAME = {
    AddMessage = function(_, msg)
        chatLog[#chatLog + 1] = tostring(msg or "")
    end,
}

_G.GetTime = function() return nowSec end
_G.time = os.time
_G.date = os.date
_G.UnitName = function() return "Dentee" end
_G.GetRealmName = function() return "Frostmourne" end
_G.UnitClass = function() return "Priest", "PRIEST" end
_G.UnitFactionGroup = function() return "Alliance" end
_G.UnitLevel = function() return 90 end
_G.GetMoney = function() return 500000 end
local inCombat = false
_G.InCombatLockdown = function() return inCombat end
_G.IsShiftKeyDown = function() return false end
_G.IsAltKeyDown = function() return false end
_G.IsControlKeyDown = function() return false end
_G.C_AddOns = {
    GetAddOnMetadata = function() return "2.12.0" end,
    IsAddOnLoaded = function() return false end,
}
_G.C_Container = {
    GetContainerNumFreeSlots = function() return 20 end,
}
_G.C_Mail = {
    CanCheckInbox = function() return false end,
}
_G.C_Timer = {
    NewTimer = function(delay, fn)
        local handle = { delay = delay, fn = fn, cancelled = false }
        function handle:Cancel() self.cancelled = true end
        activeTimers[#activeTimers + 1] = handle
        return handle
    end,
    After = function(delay, fn)
        local handle = { delay = delay, fn = fn, cancelled = false }
        function handle:Cancel() self.cancelled = true end
        activeTimers[#activeTimers + 1] = handle
        return handle
    end,
}

_G.hooksecurefunc = function(tblOrName, fnName, hookFn)
    if type(tblOrName) == "string" then
        local orig = _G[tblOrName]
        local cb = fnName
        _G[tblOrName] = function(...)
            local res = orig and orig(...)
            cb(...)
            return res
        end
    elseif type(tblOrName) == "table" then
        local orig = tblOrName[fnName]
        tblOrName[fnName] = function(...)
            local res = orig and orig(...)
            hookFn(...)
            return res
        end
    end
end

_G.InboxFrame_Update = function()
    if _G.OpenAllMail then _G.OpenAllMail:Show() end
end

-- Mock inbox state
local inbox = {}
local textFetchedFor = {}
local deleteCalls = {}
local dropCountById = {}
local stuckIds = {}

local function fireEvent(ev, arg1)
    local fn = _G.DynamicMail and _G.DynamicMail:GetScript("OnEvent")
    if fn then fn(_G.DynamicMail, ev, arg1) end
end

local function flushTimers(maxSteps)
    local steps = 0
    while #activeTimers > 0 and steps < (maxSteps or 200) do
        local t = table.remove(activeTimers, 1)
        if not t.cancelled and type(t.fn) == "function" then
            nowSec = nowSec + (t.delay or 0.1)
            steps = steps + 1
            t.fn()
        end
    end
    return steps
end

_G.GetInboxNumItems = function()
    return #inbox, #inbox
end

_G.GetInboxHeaderInfo = function(idx)
    local m = inbox[idx]
    if not m then return nil end
    return nil, nil, m.sender, m.subject, m.money or 0, m.cod or 0, m.daysLeft or 29.99,
        m.hasItem or 0, m.wasRead == true, false, false, m.canReply == true, m.isGM == true
end

_G.GetInboxInvoiceInfo = function(idx)
    local m = inbox[idx]
    if not m or not m.invoiceType then return nil end
    return m.invoiceType, m.itemName or "Item", m.sender or "Buyer", 0, 0, 0, 0, m.moneyDelay or 0
end

_G.InboxItemCanDelete = function(idx)
    local m = inbox[idx]
    if not m then return false end
    if m.canDelete == false then return false end
    return (m.money or 0) == 0 and (m.hasItem or 0) == 0 and (m.cod or 0) == 0
end

_G.GetInboxText = function(idx)
    local m = inbox[idx]
    if not m then return nil end
    textFetchedFor[m.id] = (textFetchedFor[m.id] or 0) + 1
    m.wasRead = true
    return m.body or "", nil, nil, m.invoiceType ~= nil
end

_G.DeleteInboxItem = function(idx)
    local m = inbox[idx]
    if not m then return end
    deleteCalls[#deleteCalls + 1] = { index = idx, id = m.id, wasRead = m.wasRead == true }
    if stuckIds[m.id] then
        -- Server refuses to delete (no MAIL_INBOX_UPDATE)
        return
    end
    if (dropCountById[m.id] or 0) > 0 then
        dropCountById[m.id] = dropCountById[m.id] - 1
        -- Simulated dropped packet (no MAIL_INBOX_UPDATE; watchdog must retry)
        return
    end
    if not m.wasRead then
        -- Retail server rejects deleting unread empty letters
        return
    end
    table.remove(inbox, idx)
    -- Schedule realistic async MAIL_INBOX_UPDATE
    _G.C_Timer.After(0.05, function()
        fireEvent("MAIL_INBOX_UPDATE")
    end)
end

_G.TakeInboxMoney = function(idx)
    local m = inbox[idx]
    if not m then return end
    m.money = 0
end

_G.AutoLootMailItem = function(idx)
    local m = inbox[idx]
    if not m then return end
    m.hasItem = 0
end

-- Seed pre-existing DynamicMailDB WITHOUT deleteEmptyBlizzardNotices to test non-destructive migration
_G.DynamicMailDB = {
    enabled = true,
    mailboxBarEnabled = true,
    protectUnreadText = true,
    deleteEmptyLetters = true,
    deleteEmptySystemMail = false,
    keepFreeBagSlots = 2,
}
_G.DynamicSuiteDB = { global = { disabledModules = {} } }

-- Load DynamicMail.lua
local chunk, loadErr = loadfile("DynamicSuite/Modules/DynamicMail.lua")
assertTrue(chunk ~= nil, "DynamicMail.lua loads cleanly (" .. tostring(loadErr) .. ")")
chunk("DynamicSuite")

fireEvent("ADDON_LOADED", "DynamicSuite")
fireEvent("PLAYER_LOGIN")

-- Check non-destructive migration
assertEq(_G.DynamicMailDB.deleteEmptyBlizzardNotices, true, "deleteEmptyBlizzardNotices migrates to true")
assertEq(_G.DynamicMailDB.keepFreeBagSlots, 2, "existing keepFreeBagSlots preserved during migration")
assertEq(_G.DynamicMailDB.protectUnreadText, true, "existing protectUnreadText preserved")
assertEq(_G.DynamicMailDB.deleteEmptySystemMail, false, "existing deleteEmptySystemMail preserved")

-- ============================================================================
-- TEST 1: Blizzard OpenAllMail hide & restore
-- ============================================================================
assertEq(_G.OpenAllMail:IsShown(), false, "OpenAllMail hidden on PLAYER_LOGIN when mailboxBarEnabled is true")

-- Blizzard tries to re-show OpenAllMail via InboxFrame_Update() or direct Show()
_G.InboxFrame_Update()
assertEq(_G.OpenAllMail:IsShown(), false, "OpenAllMail stays hidden after InboxFrame_Update()")
_G.OpenAllMail:Show()
assertEq(_G.OpenAllMail:IsShown(), false, "OpenAllMail stays hidden after direct Show() via hooksecurefunc")

-- Verify no custom fields were written onto Blizzard's OpenAllMail button
local customFields = 0
for k in pairs(_G.OpenAllMail) do
    if tostring(k):find("dmail") or tostring(k):find("Dynamic") or tostring(k):find("hooked") then
        customFields = customFields + 1
    end
end
assertEq(customFields, 0, "Zero custom fields written onto Blizzard OpenAllMail frame")

-- Turn off mailboxBarEnabled -> OpenAllMail must be restored
_G.DynamicMailDB.mailboxBarEnabled = false
_G.DynamicMail:SyncBlizzardOpenAllMailVisibility()
assertEq(_G.OpenAllMail:IsShown(), true, "OpenAllMail restored when mailboxBarEnabled is false")

-- Re-enable mailboxBarEnabled -> hidden again
_G.DynamicMailDB.mailboxBarEnabled = true
fireEvent("MAIL_SHOW")
flushTimers(10)
assertEq(_G.OpenAllMail:IsShown(), false, "OpenAllMail hidden again on MAIL_SHOW when mailboxBarEnabled is true")

-- Disable DynamicMail in DynamicSuite -> OpenAllMail restored
_G.DynamicSuiteDB.global.disabledModules.DynamicMail = true
_G.DynamicMail:TeardownDisabledState()
assertEq(_G.OpenAllMail:IsShown(), true, "OpenAllMail restored when DynamicMail is disabled in DynamicSuite")

-- Re-enable DynamicMail for remaining tests
_G.DynamicSuiteDB.global.disabledModules.DynamicMail = nil
fireEvent("MAIL_SHOW")
flushTimers(10)
assertEq(_G.OpenAllMail:IsShown(), false, "OpenAllMail hidden again after re-enabling DynamicMail")

-- ============================================================================
-- TEST 2: Single-click Clear Empty clears 14+ empty mails (incl. 8 identical
--         unread Lost Currency notices, server drops/retries, and a stuck mail)
-- ============================================================================
inbox = {}
textFetchedFor = {}
deleteCalls = {}
dropCountById = {}
stuckIds = {}
chatLog = {}

-- 14 eligible empty mails + 1 permanently stuck empty mail + 6 protected mails
local function addMail(m) inbox[#inbox + 1] = m end

-- Protected mails interspersed throughout the inbox
addMail({ id = "prot_unread_player", sender = "FriendPlayer", subject = "Hey there", wasRead = false, canReply = true })
addMail({ id = "prot_prank_player",  sender = "Prankster",    subject = "Lost Currency", wasRead = false, canReply = true })
addMail({ id = "prot_cod",           sender = "Crafter",      subject = "Crafted Helm", cod = 50000, wasRead = true, canReply = true })
addMail({ id = "prot_gold",          sender = "Auction House", subject = "Auction successful", money = 120000, wasRead = false })
addMail({ id = "prot_item",          sender = "The Postmaster", subject = "Recovered Item", hasItem = 1, wasRead = false })
addMail({ id = "prot_pending_ah",    sender = "Auction House", subject = "Sale Pending", invoiceType = "seller_temp_invoice", moneyDelay = 3600, wasRead = false })
addMail({ id = "prot_lore_npc",      sender = "Chromie",      subject = "Timewalking Event", wasRead = false, canReply = false })
addMail({ id = "prot_gm",            sender = "GM",           subject = "Support", isGM = true, wasRead = true })

-- 14 eligible empty mails (8 identical unread Lost Currency + 2 Thaumaturge + 2 AH receipts + 2 read player letters)
for i = 1, 8 do
    addMail({ id = "lost_" .. i, sender = "The Postmaster", subject = "Lost Currency", daysLeft = 29.99, wasRead = false, canReply = false })
end
addMail({ id = "thaum_1", sender = "Thaumaturge Vashreen", subject = "Recovered Currency", daysLeft = 29.99, wasRead = false, canReply = false })
addMail({ id = "thaum_2", sender = "Thaumaturge Vashreen", subject = "Currency Recovery", daysLeft = 29.99, wasRead = false, canReply = false })
addMail({ id = "ah_rcpt_1", sender = "Auction House", subject = "Auction won: Ore", daysLeft = 28.50, wasRead = false, invoiceType = "buyer", moneyDelay = 0 })
addMail({ id = "ah_rcpt_2", sender = "Auction House", subject = "Auction expired: Herb", daysLeft = 28.50, wasRead = true })
addMail({ id = "read_pl_1", sender = "Guildie", subject = "Thanks", daysLeft = 25.00, wasRead = true, canReply = true })
addMail({ id = "read_pl_2", sender = "AltChar", subject = "Old note", daysLeft = 24.00, wasRead = true, canReply = true })

-- 1 stuck mail (server never confirms deletion -> bounded retry must skip without hanging)
addMail({ id = "stuck_1", sender = "The Postmaster", subject = "Lost Currency", daysLeft = 29.99, wasRead = false, canReply = false })
stuckIds["stuck_1"] = true

-- Simulate server dropping 2 delete requests on lost_4 (watchdog must retry and succeed on 3rd)
dropCountById["lost_4"] = 2

-- Start single-click Clear Empty
_G.DynamicMail:StartBatchOpen("CLEAN_EMPTY")

-- Verify live progress label on Clear Empty button immediately after start
local bar = framesByName["DynamicMailInboxBar"]
assertTrue(bar ~= nil and bar.btnClean ~= nil, "DynamicMailInboxBar and btnClean exist")
assertTrue(bar.btnClean.txt:GetText():match("^Clearing %(%d+%)%.%.%.$") ~= nil, "btnClean shows live Clearing (N)... label while active")

-- Verify first target is highest index (back-to-front)
assertEq(textFetchedFor["stuck_1"], 1, "Back-to-front scan starts at highest index and pre-fetches unread text via GetInboxText")

-- Run event/timer queue to completion
flushTimers(400)

-- All 14 non-stuck eligible empty mails must be deleted; 8 protected + 1 stuck remain (9 total)
local remainingById = {}
for _, m in ipairs(inbox) do remainingById[m.id] = true end

assertEq(#inbox, 9, "All 14 eligible empty mails cleared in one click (8 protected + 1 stuck remain)")
for i = 1, 8 do
    assertEq(remainingById["lost_" .. i], nil, "Identical Lost Currency #" .. i .. " cleared")
    assertTrue((textFetchedFor["lost_" .. i] or 0) >= 1, "GetInboxText pre-fetched unread Lost Currency #" .. i)
end
assertEq(remainingById["thaum_1"], nil, "Thaumaturge Recovered Currency cleared")
assertEq(remainingById["thaum_2"], nil, "Thaumaturge Currency Recovery cleared")
assertEq(remainingById["ah_rcpt_1"], nil, "Empty AH buyer receipt cleared")
assertEq(remainingById["ah_rcpt_2"], nil, "Empty AH expired receipt cleared")
assertEq(remainingById["read_pl_1"], nil, "Read empty player letter 1 cleared")
assertEq(remainingById["read_pl_2"], nil, "Read empty player letter 2 cleared")

-- Strictly protected mails must ALL survive and unread player letters must NEVER have GetInboxText called
assertEq(remainingById["prot_unread_player"], true, "Unread player letter strictly protected")
assertEq(textFetchedFor["prot_unread_player"], nil, "GetInboxText NEVER called on unread player letter")
assertEq(remainingById["prot_prank_player"], true, "Unread player letter titled 'Lost Currency' strictly protected")
assertEq(textFetchedFor["prot_prank_player"], nil, "GetInboxText NEVER called on unread player prank letter")
assertEq(remainingById["prot_cod"], true, "COD mail strictly protected")
assertEq(remainingById["prot_gold"], true, "Gold mail strictly protected")
assertEq(remainingById["prot_item"], true, "Item attachment mail strictly protected")
assertEq(remainingById["prot_pending_ah"], true, "Pending AH invoice strictly protected")
assertEq(remainingById["prot_lore_npc"], true, "General unread lore/event NPC mail strictly protected")
assertEq(remainingById["prot_gm"], true, "GM mail strictly protected")
assertEq(remainingById["stuck_1"], true, "Stuck mail safely skipped after bounded retries without hanging")

-- Button label resets to Clear Empty and summary was printed
assertEq(bar.btnClean.txt:GetText(), "Clear Empty", "btnClean label resets to Clear Empty after completion")
local sawSummary = false
for _, line in ipairs(chatLog) do
    if line:find("Deleted 14 empty letter", 1, true) then
        sawSummary = true
        break
    end
end
assertTrue(sawSummary, "Concise completion summary printed for 14 deleted empty letters")

-- ============================================================================
-- TEST 3: Click-to-cancel, MAIL_CLOSED, combat stop & deleteEmptyBlizzardNotices=false
-- ============================================================================
inbox = {}
activeTimers = {}
for i = 1, 5 do
    addMail({ id = "cancel_" .. i, sender = "The Postmaster", subject = "Lost Currency", wasRead = false, canReply = false })
end
_G.DynamicMail:StartBatchOpen("CLEAN_EMPTY")
assertTrue(bar.btnClean.txt:GetText():match("^Clearing %(5%)%.%.%.$") ~= nil, "Clearing (5)... shown on start")
-- Click Clear Empty again to cancel
_G.DynamicMail:StartBatchOpen("CLEAN_EMPTY")
assertEq(bar.btnClean.txt:GetText(), "Clear Empty", "Clicking Clear Empty again cancels and resets label")

-- Combat stop test
_G.DynamicMail:StartBatchOpen("CLEAN_EMPTY")
inCombat = true
fireEvent("PLAYER_REGEN_DISABLED")
inCombat = false
assertEq(bar.btnClean.txt:GetText(), "Clear Empty", "Combat lockdown stops Clear Empty cleanly")

-- deleteEmptyBlizzardNotices = false protects Lost Currency notices
_G.DynamicMailDB.deleteEmptyBlizzardNotices = false
inbox = {
    { id = "blizz_off_1", sender = "The Postmaster", subject = "Lost Currency", wasRead = false, canReply = false },
}
activeTimers = {}
_G.DynamicMail:StartBatchOpen("CLEAN_EMPTY")
flushTimers(50)
assertEq(#inbox, 1, "Lost Currency notice protected when deleteEmptyBlizzardNotices is false")

-- Open All (with deleteEmptyLetters = true & deleteEmptyBlizzardNotices = true) clears Lost Currency
_G.DynamicMailDB.deleteEmptyBlizzardNotices = true
_G.DynamicMailDB.deleteEmptyLetters = true
inbox = {
    { id = "openall_lc", sender = "The Postmaster", subject = "Lost Currency", wasRead = false, canReply = false },
    { id = "openall_pl", sender = "Friend", subject = "Hi", wasRead = false, canReply = true },
}
activeTimers = {}
_G.DynamicMail:StartBatchOpen("ALL")
flushTimers(80)
assertEq(#inbox, 1, "Open All clears empty Lost Currency notice while keeping unread player letter")
assertEq(inbox[1].id, "openall_pl", "Unread player letter survives Open All")

if failed > 0 then
    print(string.format("[SUMMARY] FAILED (%d passed, %d failed)", passed, failed))
    os.exit(1)
else
    print(string.format("[SUMMARY] PASS (%d assertions)", passed))
end
