-- ============================================================================
-- Permanent Static Taint, Nil-Call & Guard Audit for DynamicSuite (Lua 5.1)
-- Checks all 15 files (DynamicSuite_Core, DynamicSuite_UI, 13 Modules) for:
--   1. Undefined local namespace / helper / module table method calls
--      (plus cross-file addonTable and UI calls)
--   2. Unsafe direct HookScript / SetScript on Blizzard taint-sensitive frames
--      (ChatFrame*EditBox, BankFrame, GuildBankFrame, CompactRaidFrame*,
--       GameTooltip, ItemRefTooltip, StaticPopup*)
--   3. Missing secret-value / UIFrameFade guards on SetAlpha, UIFrameFade*,
--      Blizzard fontString GetStringWidth, and unit aura index reads
-- Plus self-tests proving each check detects real regressions.
-- Pure ASCII Only.
-- ============================================================================

local TARGET_FILES = {
    "DynamicSuite/DynamicSuite_Core.lua",
    "DynamicSuite/DynamicSuite_UI.lua",
    "DynamicSuite/Modules/DynamicBags.lua",
    "DynamicSuite/Modules/DynamicChat.lua",
    "DynamicSuite/Modules/DynamicCursor.lua",
    "DynamicSuite/Modules/DynamicDialogue.lua",
    "DynamicSuite/Modules/DynamicFPS.lua",
    "DynamicSuite/Modules/DynamicGroup.lua",
    "DynamicSuite/Modules/DynamicLoad.lua",
    "DynamicSuite/Modules/DynamicMail.lua",
    "DynamicSuite/Modules/DynamicMarker.lua",
    "DynamicSuite/Modules/DynamicPrep.lua",
    "DynamicSuite/Modules/DynamicTalent.lua",
    "DynamicSuite/Modules/DynamicVault.lua",
    "DynamicSuite/Modules/DynamicZoom.lua",
}

local FRAME_WIDGET_METHODS = {
    RegisterEvent = true, UnregisterEvent = true, UnregisterAllEvents = true,
    SetScript = true, GetScript = true, HookScript = true,
    Show = true, Hide = true, SetShown = true, IsShown = true, IsVisible = true,
    GetName = true, SetParent = true, GetParent = true, SetAlpha = true, GetAlpha = true,
    SetScale = true, GetScale = true, GetEffectiveScale = true,
    SetSize = true, SetWidth = true, SetHeight = true, GetWidth = true, GetHeight = true,
    ClearAllPoints = true, SetPoint = true, SetAllPoints = true, GetPoint = true, GetNumPoints = true,
    SetFrameStrata = true, SetFrameLevel = true, GetFrameStrata = true, GetFrameLevel = true,
    EnableMouse = true, EnableMouseWheel = true, EnableKeyboard = true,
    SetAttribute = true, GetAttribute = true, RegisterUnitEvent = true,
    CreateTexture = true, CreateFontString = true,
    SetBackdrop = true, SetBackdropColor = true, SetBackdropBorderColor = true,
    SetMovable = true, SetResizable = true, SetResizeBounds = true,
    SetClampedToScreen = true, SetClampRectInsets = true, SetToplevel = true,
    StartMoving = true, StopMovingOrSizing = true, Raise = true, Lower = true,
    IsEventRegistered = true, IsForbidden = true, SetUserPlaced = true,
    RegisterForDrag = true, RegisterForClicks = true, SetHitRectInsets = true,
    SetClipsChildren = true, SetPropagateKeyboardInput = true,
    GetLeft = true, GetRight = true, GetTop = true, GetBottom = true, GetCenter = true,
    IsMouseOver = true, GetObjectType = true, SetText = true, GetText = true,
    SetColorTexture = true, SetTexture = true, SetVertexColor = true, SetTexCoord = true,
    SetFont = true, SetTextColor = true, SetJustifyH = true, SetJustifyV = true,
}

-- Explicit allowlist ONLY for verified dynamic/external keys with documented reasons.
local ALLOW_EXTERNAL_TABLE_CALLS = {
    -- Example: ["DynamicBags.lua:U.SomeExternalFn"] = "Reason",
}

local HELPER_NAMESPACE_TABLES = {
    addonTable = true, DynamicSuite = true, Suite = true,
    UI = true, U = true, DM = true, DC_NS = true, DP_NS = true,
    DT_NS = true, DG_NS = true, DL_NS = true,
    TypographyMgr = true, SoundMgr = true, DesktopWindows = true,
}

local WOW_STD_GLOBAL_ALLOW = {
    type = true, next = true, select = true, print = true, date = true, time = true,
    pairs = true, ipairs = true, tostring = true, tonumber = true, pcall = true, xpcall = true,
    unpack = true, error = true, assert = true, math = true, string = true, table = true,
    bit = true, wipe = true, tinsert = true, tremove = true,
    GetTime = true, CreateFrame = true, ReloadUI = true, CopyTable = true,
    GetRealmName = true, UnitName = true, UnitClass = true, UnitGUID = true,
    InCombatLockdown = true, IsShiftKeyDown = true, PlaySound = true, PlaySoundFile = true,
    UIParent = true, GameTooltip = true, C_Timer = true, C_AddOns = true, C_CVar = true, C_Map = true,
    SettingsPanel = true, GameMenuFrame = true, RAID_CLASS_COLORS = true, SOUNDKIT = true, Enum = true,
    Show = true, Hide = true, Clear = true, Reset = true, Open = true, Close = true,
    Refresh = true, Update = true, Init = true, Toggle = true, Print = true,
    GetText = true, SetText = true, GetWidth = true, GetHeight = true,
    SetAlpha = true, GetAlpha = true, SetScale = true, GetScale = true,
    IsShown = true, GetName = true, GetParent = true, SetParent = true,
}

local function ReadAll(path)
    local fh, err = io.open(path, "rb")
    if not fh then
        error("Unable to read " .. tostring(path) .. ": " .. tostring(err))
    end
    local data = fh:read("*a")
    fh:close()
    return data
end

-- Linear Lua 5.1 comment & string stripper that preserves exact line numbers.
-- Returns (codeOnly, noCommentsOnly).
local function StripCommentsAndStrings(src)
    local outCode = {}
    local outNoComments = {}
    local n = #src
    local i = 1

    local function pushSpacePreserveNL(dst, s, a, b)
        local seg = s:sub(a, b)
        dst[#dst + 1] = seg:gsub("[^\r\n]", " ")
    end

    local function matchLongBracket(s, pos)
        if s:sub(pos, pos) ~= "[" then return nil end
        local j = pos + 1
        while s:sub(j, j) == "=" do
            j = j + 1
        end
        if s:sub(j, j) == "[" then
            return j - pos - 1, j + 1
        end
        return nil
    end

    while i <= n do
        local c = src:sub(i, i)
        if c == "-" and src:sub(i + 1, i + 1) == "-" then
            local eqCount, bodyStart = matchLongBracket(src, i + 2)
            if eqCount then
                local closePat = "]" .. string.rep("=", eqCount) .. "]"
                local closeStart, closeEnd = src:find(closePat, bodyStart, true)
                local stopAt = closeEnd or n
                pushSpacePreserveNL(outCode, src, i, stopAt)
                pushSpacePreserveNL(outNoComments, src, i, stopAt)
                i = stopAt + 1
            else
                local nl = src:find("\n", i + 2, true)
                local stopAt = nl and (nl - 1) or n
                pushSpacePreserveNL(outCode, src, i, stopAt)
                pushSpacePreserveNL(outNoComments, src, i, stopAt)
                i = stopAt + 1
            end
        elseif c == "[" then
            local eqCount, bodyStart = matchLongBracket(src, i)
            if eqCount then
                local closePat = "]" .. string.rep("=", eqCount) .. "]"
                local closeStart, closeEnd = src:find(closePat, bodyStart, true)
                local stopAt = closeEnd or n
                pushSpacePreserveNL(outCode, src, i, stopAt)
                outNoComments[#outNoComments + 1] = src:sub(i, stopAt)
                i = stopAt + 1
            else
                outCode[#outCode + 1] = c
                outNoComments[#outNoComments + 1] = c
                i = i + 1
            end
        elseif c == '"' or c == "'" then
            local q = c
            local j = i + 1
            while j <= n do
                local ch = src:sub(j, j)
                if ch == "\\" then
                    j = j + 2
                elseif ch == q or ch == "\n" then
                    break
                else
                    j = j + 1
                end
            end
            local stopAt = (j <= n) and j or n
            pushSpacePreserveNL(outCode, src, i, stopAt)
            outNoComments[#outNoComments + 1] = src:sub(i, stopAt)
            i = stopAt + 1
        else
            outCode[#outCode + 1] = c
            outNoComments[#outNoComments + 1] = c
            i = i + 1
        end
    end

    return table.concat(outCode), table.concat(outNoComments)
end

local function SplitLines(s)
    local lines = {}
    local start = 1
    while true do
        local nl = s:find("\n", start, true)
        if not nl then
            local tail = s:sub(start):gsub("\r$", "")
            lines[#lines + 1] = tail
            break
        end
        lines[#lines + 1] = s:sub(start, nl - 1):gsub("\r$", "")
        start = nl + 1
    end
    return lines
end

local function EscapePattern(s)
    return (s:gsub("([^%w])", "%%%1"))
end

local function CollectTableDefs(codeOnly, noComments, tblName, defs)
    defs = defs or {}
    local esc = EscapePattern(tblName)
    for k in noComments:gmatch("function%s+" .. esc .. "[%.:]([%a_][%w_]*)%s*%(") do
        defs[k] = true
    end
    for k in noComments:gmatch(esc .. "%.([%a_][%w_]*)%s*=") do
        defs[k] = true
    end
    for k in noComments:gmatch(esc .. "%[%s*[\"']([%a_][%w_]*)[\"']%s*%]%s*=") do
        defs[k] = true
    end
    -- Detect inline literal keys in `local <tblName> = { ... }` or `<tblName> = { ... }`
    local lines = SplitLines(codeOnly)
    local rawLines = SplitLines(noComments)
    local inLiteral = false
    local depth = 0
    for idx = 1, #lines do
        local ln = lines[idx]
        if not inLiteral then
            local afterEq = ln:match("^%s*local%s+" .. esc .. "%s*=%s*(.*)$")
                or ln:match("^%s*" .. esc .. "%s*=%s*(.*)$")
            if afterEq and afterEq:find("{", 1, true) then
                inLiteral = true
                depth = 0
            end
        end
        if inLiteral then
            local rln = rawLines[idx]
            for cIdx = 1, #ln do
                local ch = ln:sub(cIdx, cIdx)
                if ch == "{" then
                    depth = depth + 1
                elseif ch == "}" then
                    depth = depth - 1
                    if depth <= 0 then
                        inLiteral = false
                        break
                    end
                end
            end
            if depth == 1 then
                for k in rln:gmatch("([%a_][%w_]*)%s*=") do
                    defs[k] = true
                end
            end
        end
    end
    return defs
end

local function DiscoverLocalTables(codeOnly)
    local tbls = {}
    local isFrameBacked = {}
    local lines = SplitLines(codeOnly)
    for _, ln in ipairs(lines) do
        local name, rhs = ln:match("^local%s+([%a_][%w_]*)%s*=%s*(.+)$")
        if name and rhs and name ~= "DynamicSuite" then
            if rhs:match("^%s*{") then
                tbls[name] = true
            elseif rhs:match("CreateFrame%s*%(") then
                tbls[name] = true
                isFrameBacked[name] = true
            elseif rhs:match("^_G%.DynamicSuite%.UI%b()") or rhs:match("^_G%.DynamicSuite%.UI%s*$") then
                tbls[name] = "SUITE_UI"
            end
        end
    end
    return tbls, isFrameBacked
end

local function IsGuardedCall(lines, lineIdx, escTbl, key)
    local line = lines[lineIdx] or ""
    local prev1 = lines[lineIdx - 1] or ""
    local prev2 = lines[lineIdx - 2] or ""
    local ctx = prev2 .. "\n" .. prev1 .. "\n" .. line
    if line:match("type%s*%(%s*" .. escTbl .. "%s*[%.%[]") then return true end
    if ctx:match("if%s+.-" .. escTbl .. "[%.:]" .. key .. "%s+then") then return true end
    if ctx:match("if%s+not%s+" .. escTbl .. "[%.:]" .. key) then return true end
    if ctx:match(escTbl .. "[%.:]" .. key .. "%s+and%s+" .. escTbl .. "[%.:]" .. key) then return true end
    if line:match("or%s+" .. escTbl .. "[%.:]" .. key .. "%s*%(") then return true end
    if ctx:match("type%s*%(%s*" .. escTbl .. "[%.:]" .. key .. "%s*%)%s*==%s*[\"']function[\"']") then return true end
    return false
end

local function AuditUndefinedTableMethods(fileSpecs)
    local violations = {}
    local sharedAddonTableDefs = {}
    local sharedUIDefs = {}
    local parsed = {}

    for _, spec in ipairs(fileSpecs) do
        local codeOnly, noComments = StripCommentsAndStrings(spec.src)
        parsed[#parsed + 1] = {
            name = spec.name,
            codeOnly = codeOnly,
            noComments = noComments,
            lines = SplitLines(codeOnly),
            rawLines = SplitLines(spec.src),
        }
        if spec.name == "DynamicSuite_Core.lua" or spec.name == "DynamicSuite_UI.lua" or spec.name == "DynamicLoad.lua" then
            CollectTableDefs(codeOnly, noComments, "addonTable", sharedAddonTableDefs)
        end
        if spec.name == "DynamicSuite_UI.lua" then
            CollectTableDefs(codeOnly, noComments, "UI", sharedUIDefs)
        end
    end

    for _, pf in ipairs(parsed) do
        local tbls, isFrameBacked = DiscoverLocalTables(pf.codeOnly)
        if pf.name == "DynamicSuite_Core.lua" or pf.name == "DynamicSuite_UI.lua" or pf.name == "DynamicLoad.lua" then
            tbls["addonTable"] = "ADDON_TABLE"
        end
        if pf.name == "DynamicVault.lua" or pf.name == "DynamicLoad.lua" then
            -- Both files bind local UI from _G.DynamicSuite.UI (conditional or direct)
            if pf.codeOnly:find("local%s+UI%s*=") then
                tbls["UI"] = "SUITE_UI"
            end
        end

        for tblName, kind in pairs(tbls) do
            local defs = {}
            if kind == "ADDON_TABLE" then
                defs = sharedAddonTableDefs
            elseif kind == "SUITE_UI" then
                defs = sharedUIDefs
                CollectTableDefs(pf.codeOnly, pf.noComments, tblName, defs)
            else
                CollectTableDefs(pf.codeOnly, pf.noComments, tblName, defs)
            end

            local esc = EscapePattern(tblName)
            for idx, ln in ipairs(pf.lines) do
                if not ln:match("^%s*local%s+function%s+" .. esc .. "[%.:]")
                    and not ln:match("^%s*function%s+" .. esc .. "[%.:]") then
                    local pos = 1
                    while true do
                        local sPos, ePos, op, key = ln:find(esc .. "([%.:])([%a_][%w_]*)%s*%(", pos)
                        if not sPos then break end
                        local prevCh = (sPos > 1) and ln:sub(sPos - 1, sPos - 1) or ""
                        if not prevCh:match("[%w_%.%:]") then
                            local isDefined = (defs[key] == true)
                            local isFrameCall = (isFrameBacked[tblName] and FRAME_WIDGET_METHODS[key] == true)
                            local allowKey = pf.name .. ":" .. tblName .. "." .. key
                            if not isDefined and not isFrameCall and not ALLOW_EXTERNAL_TABLE_CALLS[allowKey] then
                                if not IsGuardedCall(pf.lines, idx, esc, key) then
                                    violations[#violations + 1] = string.format(
                                        "[Check1 Undefined Method] %s:%d -> %s%s%s() is never defined/assigned",
                                        pf.name, idx, tblName, op, key
                                    )
                                end
                            end
                        end
                        pos = ePos + 1
                    end
                end
            end
        end
    end

    local tableHelperKeys = {}
    for _, pf in ipairs(parsed) do
        for tblName in pairs(HELPER_NAMESPACE_TABLES) do
            local esc = EscapePattern(tblName)
            for k in pf.noComments:gmatch("function%s+" .. esc .. "[%.:]([%a_][%w_]*)%s*%(") do
                if #k >= 4 and not WOW_STD_GLOBAL_ALLOW[k] then
                    tableHelperKeys[k] = true
                end
            end
            for k in pf.noComments:gmatch(esc .. "%.([%a_][%w_]*)%s*=%s*function%b()") do
                if #k >= 4 and not WOW_STD_GLOBAL_ALLOW[k] then
                    tableHelperKeys[k] = true
                end
            end
            for k in pf.noComments:gmatch(esc .. "%.([%a_][%w_]*)%s*=%s*function%s*%(") do
                if #k >= 4 and not WOW_STD_GLOBAL_ALLOW[k] then
                    tableHelperKeys[k] = true
                end
            end
        end
    end

    for _, pf in ipairs(parsed) do
        local sameFileDefined = {}
        for fn in pf.noComments:gmatch("local%s+function%s+([%a_][%w_]*)%s*%(") do
            sameFileDefined[fn] = true
        end
        for fn in pf.noComments:gmatch("%f[%a_]function%s+([%a_][%w_]*)%s*%(") do
            sameFileDefined[fn] = true
        end
        for fn in pf.noComments:gmatch("_G%.([%a_][%w_]*)%s*=") do
            sameFileDefined[fn] = true
        end
        for _, ln in ipairs(pf.lines) do
            for declList in ln:gmatch("local%s+([%a_][%w_%s,]*)%s*=") do
                for id in declList:gmatch("[%a_][%w_]*") do
                    sameFileDefined[id] = true
                end
            end
            local fwdList = ln:match("^%s*local%s+([%a_][%w_%s,]*)%s*$")
            if fwdList then
                for id in fwdList:gmatch("[%a_][%w_]*") do
                    sameFileDefined[id] = true
                end
            end
        end
        for idx, ln in ipairs(pf.lines) do
            if not ln:match("^%s*function%s+") and not ln:match("^%s*local%s+function%s+") then
                local pos = 1
                while true do
                    local sPos, ePos, fnName = ln:find("([%a_][%w_]*)%s*%(", pos)
                    if not sPos then break end
                    local prevCh = (sPos > 1) and ln:sub(sPos - 1, sPos - 1) or ""
                    if prevCh ~= "." and prevCh ~= ":" and not prevCh:match("[%w_]") then
                        if tableHelperKeys[fnName] and not sameFileDefined[fnName] then
                            violations[#violations + 1] = string.format(
                                "[Check1b Bare Table Helper] %s:%d -> %s() called without table prefix",
                                pf.name, idx, fnName
                            )
                        end
                    end
                    pos = ePos + 1
                end
            end
        end
    end

    return violations
end

local SENSITIVE_BLIZZ_PATTERNS = {
    { pat = "ChatFrame%d*EditBox", label = "ChatFrame*EditBox" },
    { pat = "BankFrame", label = "BankFrame" },
    { pat = "GuildBankFrame", label = "GuildBankFrame" },
    { pat = "CompactRaidFrame%d*", label = "CompactRaidFrame*" },
    { pat = "GameTooltip", label = "GameTooltip" },
    { pat = "ItemRefTooltip", label = "ItemRefTooltip" },
    { pat = "StaticPopup%d*", label = "StaticPopup*" },
    { pat = "LFGListApplicationDialog", label = "LFGListApplicationDialog" },
    { pat = "LFGListFrame%.SearchPanel", label = "LFGListFrame.SearchPanel" },
}

local function MatchesSensitiveBlizzFrame(expr)
    if not expr or expr == "" then return nil end
    for _, spec in ipairs(SENSITIVE_BLIZZ_PATTERNS) do
        if expr:match("%f[%a_]" .. spec.pat .. "%f[^%w_]") then
            return spec.label
        end
    end
    if expr:match("EditBox") and expr:match("ChatFrame") then
        return "ChatFrame*EditBox"
    end
    if expr:match("StaticPopup") then
        return "StaticPopup*"
    end
    return nil
end

local function AuditBlizzardFrameHooks(fileSpecs)
    local violations = {}
    for _, spec in ipairs(fileSpecs) do
        local codeOnly, noComments = StripCommentsAndStrings(spec.src)
        local lines = SplitLines(codeOnly)
        local rawLines = SplitLines(noComments)
        local localBindings = {}
        local localCreated = {}

        for idx, ln in ipairs(lines) do
            local rln = rawLines[idx] or ln
            -- Track local variable bindings pointing to sensitive Blizzard frames (within recent scope)
            local varName, rhs = rln:match("local%s+([%a_][%w_]*)%s*=%s*(.+)$")
            if varName and rhs then
                if rhs:match("CreateFrame%s*%(") then
                    localCreated[varName] = idx
                    localBindings[varName] = nil
                else
                    localCreated[varName] = nil
                    local sens = MatchesSensitiveBlizzFrame(rhs)
                    if sens then
                        localBindings[varName] = { label = sens, line = idx }
                    else
                        localBindings[varName] = nil
                    end
                end
            end
            -- Also track function parameters named panel/popup/tooltip/eb when caller passes sensitive frame
            for _, fnWord in ipairs({ "HookScript", "SetScript" }) do
                local pos = 1
                while true do
                    local sPos, ePos, recv = ln:find("([%a_][%w_%.%[%]]*)%s*:%s*" .. fnWord .. "%s*%(", pos)
                    if not sPos then
                        sPos, ePos, recv = ln:find("([%a_][%w_%.%[%]]*)%s*%." .. fnWord .. "%s*%(", pos)
                    end
                    if not sPos then break end

                    local isAddonCreated = (localCreated[recv] ~= nil and (idx - localCreated[recv]) <= 60)
                    local sens = MatchesSensitiveBlizzFrame(recv)
                    if not sens and localBindings[recv] and (idx - localBindings[recv].line) <= 35 then
                        sens = localBindings[recv].label
                    end
                    -- Check for SuppressBankPanel(BankFrame, ...) style wrapper in surrounding 30 lines
                    if not sens and not isAddonCreated and (recv == "panel" or recv == "popup" or recv == "dialog" or recv == "eb" or recv == "editBox") then
                        local wStart = math.max(1, idx - 30)
                        local wEnd = math.min(#rawLines, idx + 35)
                        local window = table.concat(rawLines, "\n", wStart, wEnd)
                        local wSens = MatchesSensitiveBlizzFrame(window)
                        if wSens and not window:match("CreateFrame%s*%([^%)]*" .. EscapePattern(recv)) then
                            sens = wSens
                        end
                    end

                    if sens then
                        violations[#violations + 1] = string.format(
                            "[Check2 Blizzard Hook Hygiene] %s:%d -> direct %s:%s(...) on taint-sensitive %s",
                            spec.name, idx, recv, fnWord, sens
                        )
                    end
                    pos = ePos + 1
                end
            end
        end
    end
    return violations
end

local function GetLineWindow(lines, idx, back, fwd)
    local a = math.max(1, idx - (back or 15))
    local b = math.min(#lines, idx + (fwd or 2))
    return table.concat(lines, "\n", a, b)
end

local function AuditSecretAndFadeGuards(fileSpecs)
    local violations = {}
    for _, spec in ipairs(fileSpecs) do
        local codeOnly, noComments = StripCommentsAndStrings(spec.src)
        local lines = SplitLines(codeOnly)
        local rawLines = SplitLines(noComments)

        for idx, ln in ipairs(lines) do
            -- (3a) Strict ban on SetAlpha (including dot-call, SetRegionAlphaSafe, and StripTextureSafe) on
            --      Blizzard ChatFrame*, ChatFrame*Tab, ChatFrame*Background, ChatFrame*ButtonFrame,
            --      ChatFrame*ScrollBar (and its arrows/sub-textures), and GeneralDockManager fade-managed
            --      regions (prevents FrameUtil startAlpha taint), plus fade guard requirement for BankFrame /
            --      GuildBankFrame / GameTooltip SetAlpha calls.
            local alphaTargets = {}
            local seenTarget = {}
            local function AddAlphaTarget(t)
                if t and not seenTarget[t] then
                    seenTarget[t] = true
                    alphaTargets[#alphaTargets + 1] = t
                end
            end
            for t in ln:gmatch("([%a_][%w_%.]*)%s*:%s*SetAlpha%s*%(") do AddAlphaTarget(t) end
            for t in ln:gmatch("pcall%s*%(%s*([%a_][%w_%.]*)%.SetAlpha%s*,") do AddAlphaTarget(t) end
            for t in ln:gmatch("([%a_][%w_%.]*)%.SetAlpha%s*%(") do AddAlphaTarget(t) end
            for t in ln:gmatch("SetRegionAlphaSafe%s*%(%s*([%a_][%w_%.]*)%s*,") do AddAlphaTarget(t) end
            for t in ln:gmatch("StripTextureSafe%s*%(%s*([%a_][%w_%.]*)%s*,") do AddAlphaTarget(t) end

            for _, alphaTarget in ipairs(alphaTargets) do
                local isForbiddenChatAlpha = false
                if alphaTarget:match("^_G%.ChatFrame%d*Tab")
                    or alphaTarget:match("^ChatFrame%d*Tab")
                    or alphaTarget:match("^_G%.ChatFrame%d+$")
                    or alphaTarget:match("^ChatFrame%d+$")
                    or alphaTarget:match("^_G%.ChatFrame%d*Background$")
                    or alphaTarget:match("^ChatFrame%d*Background$")
                    or alphaTarget:match("^_G%.ChatFrame%d*ButtonFrame")
                    or alphaTarget:match("^ChatFrame%d*ButtonFrame")
                    or alphaTarget:match("^_G%.ChatFrame%d*ScrollBar")
                    or alphaTarget:match("^ChatFrame%d*ScrollBar")
                    or alphaTarget:match("%.ScrollBar$")
                    or alphaTarget:match("%.ScrollBar%.")
                    or alphaTarget == "_G.GeneralDockManager"
                    or alphaTarget == "GeneralDockManager"
                    or alphaTarget == "_G.GeneralDockManagerScrollFrame"
                    or alphaTarget == "GeneralDockManagerScrollFrame"
                    or alphaTarget == "_G.GeneralDockManagerOverflowButton"
                    or alphaTarget == "GeneralDockManagerOverflowButton" then
                    isForbiddenChatAlpha = true
                elseif spec.name == "DynamicChat.lua" and (
                    alphaTarget == "cf" or alphaTarget == "cf1" or alphaTarget == "dock"
                    or alphaTarget == "tab" or alphaTarget == "fs" or alphaTarget == "tabFS" or alphaTarget == "convIcon" or alphaTarget == "selfTab"
                    or alphaTarget == "glowReg" or alphaTarget == "gGlow" or alphaTarget == "fGlow"
                    or alphaTarget == "bg" or alphaTarget == "bfBg" or alphaTarget == "resizeBtn"
                    or alphaTarget == "cf.Background" or alphaTarget == "cf.NineSlice"
                    or alphaTarget == "dockClutter" or alphaTarget == "btn" or alphaTarget == "selfBtn" or alphaTarget == "selfReg"
                    or alphaTarget == "sb" or alphaTarget:match("^sb%.")
                    or alphaTarget == "thumb" or alphaTarget:match("^thumb%.")
                    or alphaTarget == "arrowBtn" or alphaTarget == "selfArr"
                    or alphaTarget == "stb" or alphaTarget == "cf.ScrollToBottomButton"
                    or alphaTarget == "reg"
                ) then
                    isForbiddenChatAlpha = true
                end
                if isForbiddenChatAlpha then
                    violations[#violations + 1] = string.format(
                        "[Check3a UIFrameFade Guard] %s:%d -> forbidden %s SetAlpha() on Blizzard ChatFrame/Tab/Dock fade-managed region (taints FrameUtil startAlpha)",
                        spec.name, idx, alphaTarget
                    )
                else
                    local isBlizzAlpha = (alphaTarget == "BankFrame" or alphaTarget == "_G.BankFrame"
                        or alphaTarget == "GuildBankFrame" or alphaTarget == "_G.GuildBankFrame"
                        or alphaTarget == "GameTooltip" or alphaTarget == "_G.GameTooltip")
                    if isBlizzAlpha then
                        local win = GetLineWindow(lines, idx, 18, 2)
                        local hasFadeGuard = win:match("fadeInfo")
                            or win:match("SafeSetBlizzFrameAlpha")
                            or win:match("SetRegionAlphaSafe")
                        if not hasFadeGuard then
                            violations[#violations + 1] = string.format(
                                "[Check3a UIFrameFade Guard] %s:%d -> unguarded %s SetAlpha() without fadeInfo guard",
                                spec.name, idx, alphaTarget
                            )
                        end
                    end
                end
            end

            -- (3b) Permanent ban on Blizzard UIFrameFade* / UIFrameFlash* / UIFrameIsFading / UIFrameIsFlashing,
            --      FADEFRAMES / FLASHFRAMES access, direct FCF_FadeIn/OutChatFrame or FCFTab_UpdateAlpha calls,
            --      and .fadeInfo writes across all 15 Lua files.
            local rawLn = rawLines[idx] or ln
            if ln:match("%f[%a_]UIFrameFade[%a_]*")
                or ln:match("%f[%a_]UIFrameFlash[%a_]*")
                or ln:match("%f[%a_]UIFrameIsFad[%a_]*")
                or ln:match("%f[%a_]UIFrameIsFlash[%a_]*")
                or ln:match("%f[%a_]FADEFRAMES%f[^%a_]")
                or ln:match("%f[%a_]FLASHFRAMES%f[^%a_]")
                or rawLn:match("%[%s*[\"']UIFrameFade[%a_]*[\"']%s*%]")
                or rawLn:match("%[%s*[\"']UIFrameFlash[%a_]*[\"']%s*%]")
                or rawLn:match("%[%s*[\"']UIFrameIsFad[%a_]*[\"']%s*%]")
                or rawLn:match("%[%s*[\"']UIFrameIsFlash[%a_]*[\"']%s*%]")
                or rawLn:match("%[%s*[\"']FADEFRAMES[\"']%s*%]")
                or rawLn:match("%[%s*[\"']FLASHFRAMES[\"']%s*%]") then
                violations[#violations + 1] = string.format(
                    "[Check3b UIFrameFade/FADEFRAMES Ban] %s:%d -> forbidden Blizzard UIFrameFade*/UIFrameFlash*/FADEFRAMES usage",
                    spec.name, idx
                )
            end
            if ln:match("%f[%a_]FCF_FadeInChatFrame%s*%(")
                or ln:match("%f[%a_]FCF_FadeOutChatFrame%s*%(")
                or ln:match("%f[%a_]FCFTab_UpdateAlpha%s*%(")
                or ln:match("pcall%s*%(%s*_G%.FCF_FadeInChatFrame")
                or ln:match("pcall%s*%(%s*_G%.FCF_FadeOutChatFrame")
                or ln:match("pcall%s*%(%s*_G%.FCFTab_UpdateAlpha")
                or ln:match("pcall%s*%(%s*FCF_FadeInChatFrame")
                or ln:match("pcall%s*%(%s*FCF_FadeOutChatFrame")
                or ln:match("pcall%s*%(%s*FCFTab_UpdateAlpha") then
                violations[#violations + 1] = string.format(
                    "[Check3b UIFrameFade/FADEFRAMES Ban] %s:%d -> forbidden direct FCF_Fade*/FCFTab_UpdateAlpha call",
                    spec.name, idx
                )
            end
            if ln:match("%.fadeInfo%s*=[^=]")
                or rawLn:match("%[%s*[\"']fadeInfo[\"']%s*%]%s*=[^=]") then
                violations[#violations + 1] = string.format(
                    "[Check3b FadeInfo Write Ban] %s:%d -> forbidden .fadeInfo write (taints Blizzard FrameUtil fade state)",
                    spec.name, idx
                )
            end

            -- (3c) GetStringWidth on Blizzard chat/editbox/tooltip headers must use pcall + secret guard
            local swTarget = ln:match("([%a_][%w_%.]*)%s*:%s*GetStringWidth%s*%(")
                or ln:match("pcall%s*%(%s*([%a_][%w_%.]*)%.GetStringWidth")
            if swTarget then
                local isSensitiveHeader = swTarget:match("ChatFrame")
                    or swTarget:match("EditBox")
                    or swTarget:match("GameTooltip")
                    or swTarget == "hdr"
                    or swTarget == "hdrSuffix"
                    or swTarget == "eb.header"
                    or swTarget == "eb.headerSuffix"
                    or swTarget == "editBox.header"
                    or swTarget == "editBox.headerSuffix"
                if isSensitiveHeader then
                    local win = GetLineWindow(lines, idx, 12, 6)
                    local hasPcall = win:match("pcall")
                    local hasSecret = win:match("IsSecretValue") or win:match("issecretvalue") or win:match("_IsSecret") or win:match("SafeGetStringWidth")
                    if not (hasPcall and hasSecret) then
                        violations[#violations + 1] = string.format(
                            "[Check3c Secret GetStringWidth] %s:%d -> %s:GetStringWidth() missing pcall + secret guard",
                            spec.name, idx, swTarget
                        )
                    end
                end
            end

            -- (3d) Unit aura index/direct reads must guard secret values
            if ln:match("C_UnitAuras%.GetAuraDataByIndex")
                or ln:match("C_UnitAuras%.GetBuffDataByIndex")
                or ln:match("%f[%a_]UnitAura%s*%(") then
                local win = GetLineWindow(lines, idx, 8, 22)
                local hasSecret = win:match("_IsSecret")
                    or win:match("IsSecretValue")
                    or win:match("IsSecret")
                    or win:match("issecretvalue")
                    or win:match("canaccessvalue")
                if not hasSecret then
                    violations[#violations + 1] = string.format(
                        "[Check3d Secret Aura Guard] %s:%d -> aura read missing secret-value guard",
                        spec.name, idx
                    )
                end
            end
        end
    end
    return violations
end

-- ============================================================================
-- Check 4: Blizzard Global Function, Mixin & Frame Method/Field Overwrite Audit
-- Fails if any Lua file directly overwrites a Blizzard global function
-- (e.g. _G.UpdateScaleForFit, FrameUtil.*, UIPanel*), Blizzard mixin method,
-- Blizzard frame method (e.g. PlayerSpellsFrame.SetMinimized, mmf.Maximize),
-- or taint-prone Blizzard SearchPanel / Quest / Catalyst fields, or directly
-- invokes LFGListSearchPanel_UpdateResults from addon code.
-- ============================================================================
local ALLOWED_G_ROOTS = {
    DynamicSuite = true,
    DynamicSuiteDB = true,
    DynamicLoad = true,
    DynamicLoadDB = true,
    DynamicLoadToastFrame = true,
    DynamicTalent = true,
    DynamicTalentDB = true,
    DynamicPrep = true,
    DynamicPrepDB = true,
    DynamicMarker = true,
    DynamicMarkerDB = true,
    DynamicCursor = true,
    DynamicCursorDB = true,
    DynamicZoom = true,
    DynamicZoomDB = true,
    DynamicFPS = true,
    DynamicFPSDB = true,
    DynamicGroup = true,
    DynamicGroupDB = true,
    DynamicBags = true,
    DynamicBagsDB = true,
    DynamicChat = true,
    DynamicChatDB = true,
    DynamicMail = true,
    DynamicMailDB = true,
    DynamicVault = true,
    DynamicVaultDB = true,
    DynamicDialogue = true,
    DynamicDialogueDB = true,
    FocusMarkerDB = true,
    SlashCmdList = true,
    StaticPopupDialogs = true,
    UISpecialFrames = true,
    UIPanelWindows = true,
    LeaPlusDB = true,
    EllesmereUIDB = true,
}

local function IsAllowedGAssignmentRoot(root)
    if not root or root == "" then return false end
    if ALLOWED_G_ROOTS[root] then return true end
    if root:match("^Dynamic") or root:match("^SLASH_") or root:match("^BINDING_") then
        return true
    end
    return false
end

local BLIZZ_GLOBAL_FN_PREFIXES = {
    "^UpdateScaleForFit$",
    "^UIPanelUpdateScaleForFit$",
    "^UIPanel",
    "^ShowUIPanel$",
    "^HideUIPanel$",
    "^UpdateUIPanelPositions$",
    "^FrameUtil$",
    "^PlayerSpellsUtil$",
    "^LFGList",
    "^ChatEdit_",
    "^ChatFrame_",
    "^FCF_",
    "^FCFDock_",
    "^FCFTab_",
    "^FloatingChatFrame_",
    "^GameTooltip_",
    "^StaticPopup_",
    "^ToggleGameMenu$",
    "^ToggleTalentFrame$",
    "^ToggleSpellBook$",
    "^ToggleFriendsFrame$",
    "^ToggleGuildFrame$",
    "^ToggleCharacter$",
    "^ToggleAllBags$",
    "^ToggleWorldMap$",
    "^ToggleQuestLog$",
    "^ToggleProfessionsBook$",
    "^ToggleBackpack$",
    "^ToggleBag$",
    "^PVEFrame_ToggleFrame$",
    "^C_%u",
    "Mixin$",
}

local function MatchesBlizzGlobalOverwriteName(name)
    if not name or name == "" then return false end
    if IsAllowedGAssignmentRoot(name) then return false end
    for _, pat in ipairs(BLIZZ_GLOBAL_FN_PREFIXES) do
        if name:match(pat) then
            return true
        end
    end
    return false
end

local BLIZZ_FRAME_BINDING_PATTERNS = {
    "PlayerSpellsFrame",
    "MaximizeMinimizeFrame",
    "LFGListFrame%.SearchPanel",
    "LFGListApplicationDialog",
    "QuestInfoFrame",
    "ItemInteractionFrame",
    "CommunitiesFrame",
    "WorldMapFrame",
    "PVEFrame",
    "BankFrame",
    "GuildBankFrame",
    "GameTooltip",
    "ItemRefTooltip",
    "ChatFrame%d+",
    "GeneralDockManager",
    "StaticPopup%d+",
}

local function MatchesBlizzFrameTarget(expr)
    if not expr or expr == "" then return nil end
    for _, pat in ipairs(BLIZZ_FRAME_BINDING_PATTERNS) do
        if expr:match(pat) then
            return pat
        end
    end
    return nil
end

local BLIZZ_FRAME_FORBIDDEN_FIELDS = {
    -- Blizzard frame methods that must never be overwritten (use hooksecurefunc instead)
    TrySetMinimized = true,
    SetMinimized = true,
    UpdateFrameMinimizeState = true,
    CheckAndUpdateMinimizedState = true,
    Maximize = true,
    Minimize = true,
    UpdateScaleForFit = true,
    SetScale = true,
    SetTab = true,
    StartMoving = true,
    StopMovingOrSizing = true,
    SynchronizeDisplayState = true,
    UpdateRoles = true,
    UpdateValidState = true,
    MessageEventHandler = true,
    -- Taint-prone Blizzard SearchPanel / Quest / Catalyst state fields
    results = true,
    totalResults = true,
    selectedResult = true,
    itemChoice = true,
    _dpCatalystFrameHooked = true,
    _dpCatalystHooked = true,
}

local function ExtractLineStatements(ln)
    local stmts = { ln }
    local work = ln
    -- Also inspect inline statement bodies after `then`, `do`, `else`, or `;`
    for afterKw in work:gmatch("%f[%a_]then%s+(.+)$") do
        stmts[#stmts + 1] = afterKw
    end
    for afterKw in work:gmatch("%f[%a_]do%s+(.+)$") do
        stmts[#stmts + 1] = afterKw
    end
    for afterKw in work:gmatch("%f[%a_]else%s+(.+)$") do
        stmts[#stmts + 1] = afterKw
    end
    if work:find(";", 1, true) then
        for seg in work:gmatch("[^;]+") do
            stmts[#stmts + 1] = seg
        end
    end
    return stmts
end

local function AuditBlizzardGlobalAndMethodOverwrites(fileSpecs)
    local violations = {}
    for _, spec in ipairs(fileSpecs) do
        local codeOnly, noComments = StripCommentsAndStrings(spec.src)
        local lines = SplitLines(codeOnly)
        local rawLines = SplitLines(noComments)
        local blizzBindings = {}

        for idx, ln in ipairs(lines) do
            local rln = rawLines[idx] or ln
            local lineLogged = {}
            local function AddViolation(msg)
                if not lineLogged[msg] then
                    lineLogged[msg] = true
                    violations[#violations + 1] = msg
                end
            end

            -- Track local aliases to Blizzard frames/subframes (e.g. `local mmf = frame.MaximizeMinimizeFrame`)
            local varName, rhs = rln:match("^%s*local%s+([%a_][%w_]*)%s*=%s*(.+)$")
            if varName and rhs then
                if rhs:match("CreateFrame%s*%(") then
                    blizzBindings[varName] = nil
                else
                    local matchedBlizz = MatchesBlizzFrameTarget(rhs)
                    if matchedBlizz then
                        blizzBindings[varName] = { label = matchedBlizz, line = idx }
                    else
                        blizzBindings[varName] = nil
                    end
                end
            end

            local codeStmts = ExtractLineStatements(ln)
            local rawStmts = ExtractLineStatements(rln)

            for _, stmt in ipairs(codeStmts) do
                -- (4a-1) Direct `_G.<root> = ...` or `_G.<root>.<member> = ...` to non-addon globals
                local gRoot, gRest = stmt:match("^%s*_G%.([%a_][%w_]*)([%w_%.%[%]]*)%s*=%s*[^=]")
                if gRoot and not IsAllowedGAssignmentRoot(gRoot) then
                    AddViolation(string.format(
                        "[Check4a Blizzard Global Overwrite] %s:%d -> direct assignment to _G.%s%s (use hooksecurefunc)",
                        spec.name, idx, gRoot, gRest or ""
                    ))
                end

                -- (4a-3) `function _G.<name>(...)` or `function <BlizzGlobal>[.:]<member>(...)`
                local fnRoot, fnSub = stmt:match("^%s*function%s+([%a_][%w_]*)([%.:][%a_][%w_]*)?%s*%(")
                if fnRoot then
                    if fnRoot == "_G" or MatchesBlizzGlobalOverwriteName(fnRoot) then
                        AddViolation(string.format(
                            "[Check4a Blizzard Global Overwrite] %s:%d -> direct global function overwrite %s%s (use hooksecurefunc)",
                            spec.name, idx, fnRoot, fnSub or ""
                        ))
                    end
                end

                local bareRoot, bareSub = stmt:match("^%s*([%a_][%w_]*)([%.%a%w_%[%]]*)%s*=%s*[^=]")
                if bareRoot and bareRoot ~= "local" and bareRoot ~= "_G" and MatchesBlizzGlobalOverwriteName(bareRoot) then
                    if not (bareRoot == "UIPanelWindows" and bareSub and bareSub:sub(1, 1) == "[") then
                        AddViolation(string.format(
                            "[Check4a Blizzard Global Overwrite] %s:%d -> direct overwrite of Blizzard global %s%s (use hooksecurefunc)",
                            spec.name, idx, bareRoot, bareSub or ""
                        ))
                    end
                end

                -- (4b-1) Direct overwrites of Blizzard frame methods or taint-prone SearchPanel/Quest/Catalyst fields
                local lhsObj, lhsKey = stmt:match("^%s*([%a_][%w_%.]*)%.([%a_][%w_]*)%s*=%s*[^=]")
                if not lhsObj then
                    lhsObj, lhsKey = stmt:match("^%s*([%a_][%w_%.]*)%[%s*methodName%s*%]%s*=%s*[^=]")
                end
                if lhsObj and not lhsObj:match("^_G%.") then
                    local rootId = lhsObj:match("^([%a_][%w_]*)")
                    local isBlizzObj = MatchesBlizzFrameTarget(lhsObj)
                        or (rootId and blizzBindings[rootId] and (idx - blizzBindings[rootId].line) <= 120)
                    if not isBlizzObj and (lhsKey == "results" or lhsKey == "totalResults" or lhsKey == "selectedResult")
                        and (lhsObj == "panel" or lhsObj == "sp") and spec.name:find("Group", 1, true) then
                        isBlizzObj = "LFGListFrame.SearchPanel"
                    end
                    if isBlizzObj and (lhsKey == nil or BLIZZ_FRAME_FORBIDDEN_FIELDS[lhsKey]) then
                        AddViolation(string.format(
                            "[Check4b Blizzard Frame Method/Field Overwrite] %s:%d -> direct assignment to %s.%s (use hooksecurefunc / private weak table)",
                            spec.name, idx, lhsObj, tostring(lhsKey or "[methodName]")
                        ))
                    end
                end

                -- (4b-2) `function <BlizzFrameOrAlias>[.:]<method>(...)`
                local fObj, fSep, fMethod = stmt:match("^%s*function%s+([%a_][%w_%.]*)([%.:])([%a_][%w_]*)%s*%(")
                if fObj and fMethod and not fObj:match("^_G$") and not fObj:match("^_G%.") then
                    local fRoot = fObj:match("^([%a_][%w_]*)")
                    local isBlizzFnObj = MatchesBlizzFrameTarget(fObj)
                        or (fRoot and blizzBindings[fRoot] and (idx - blizzBindings[fRoot].line) <= 120)
                    if isBlizzFnObj and BLIZZ_FRAME_FORBIDDEN_FIELDS[fMethod] then
                        AddViolation(string.format(
                            "[Check4b Blizzard Frame Method/Field Overwrite] %s:%d -> direct method definition %s%s%s() (use hooksecurefunc)",
                            spec.name, idx, fObj, fSep, fMethod
                        ))
                    end
                end
            end

            for _, rStmt in ipairs(rawStmts) do
                -- (4a-2) Direct `_G["<key>"] = ...` or `_G['<key>'] = ...` on Blizzard globals
                local gBracketKey = rStmt:match("^%s*_G%[%s*[\"']([%a_][%w_]*)[\"']%s*%]%s*=%s*[^=]")
                if gBracketKey and not IsAllowedGAssignmentRoot(gBracketKey) then
                    AddViolation(string.format(
                        "[Check4a Blizzard Global Overwrite] %s:%d -> direct assignment to _G[\"%s\"] (use hooksecurefunc)",
                        spec.name, idx, gBracketKey
                    ))
                end

                -- (4a-4 / 4b-3) `rawset(_G / BlizzGlobal / BlizzFrame, "key", ...)` bypasses
                for rawTarget, rawKey in rStmt:gmatch("rawset%s*%(%s*([%a_][%w_%.]*)%s*,%s*[\"']([%a_][%w_]*)[\"']") do
                    if rawTarget == "_G" and not IsAllowedGAssignmentRoot(rawKey) then
                        AddViolation(string.format(
                            "[Check4a Blizzard Global Overwrite] %s:%d -> rawset(_G, \"%s\", ...) overwrite (use hooksecurefunc)",
                            spec.name, idx, rawKey
                        ))
                    elseif MatchesBlizzGlobalOverwriteName(rawTarget:match("^([%a_][%w_]*)")) then
                        AddViolation(string.format(
                            "[Check4a Blizzard Global Overwrite] %s:%d -> rawset(%s, \"%s\", ...) overwrite (use hooksecurefunc)",
                            spec.name, idx, rawTarget, rawKey
                        ))
                    else
                        local rRoot = rawTarget:match("^([%a_][%w_]*)")
                        local isBlizzRaw = MatchesBlizzFrameTarget(rawTarget)
                            or (rRoot and blizzBindings[rRoot] and (idx - blizzBindings[rRoot].line) <= 120)
                        if not isBlizzRaw and (rawKey == "results" or rawKey == "totalResults" or rawKey == "selectedResult")
                            and (rawTarget == "panel" or rawTarget == "sp") and spec.name:find("Group", 1, true) then
                            isBlizzRaw = "LFGListFrame.SearchPanel"
                        end
                        if isBlizzRaw and BLIZZ_FRAME_FORBIDDEN_FIELDS[rawKey] then
                            AddViolation(string.format(
                                "[Check4b Blizzard Frame Method/Field Overwrite] %s:%d -> rawset(%s, \"%s\", ...) overwrite (use hooksecurefunc / private weak table)",
                                spec.name, idx, rawTarget, rawKey
                            ))
                        end
                    end
                end
            end

            -- (4c) Direct invocation of LFGListSearchPanel_UpdateResults / UpdateButtonStatus from addon code
            for _, forbiddenFn in ipairs({ "LFGListSearchPanel_UpdateResults", "LFGListSearchPanel_UpdateButtonStatus" }) do
                if ln:match(forbiddenFn) then
                    local isSafeRef = ln:match("hooksecurefunc%s*%(")
                        or ln:match("type%s*%(%s*_G%." .. forbiddenFn .. "%s*%)")
                        or ln:match("type%s*%(%s*" .. forbiddenFn .. "%s*%)")
                    if not isSafeRef then
                        AddViolation(string.format(
                            "[Check4c Direct %s Call] %s:%d -> direct call taints Blizzard LFGListSearchEntry_Update",
                            forbiddenFn, spec.name, idx
                        ))
                    end
                end
            end
        end
    end
    return violations
end

-- ============================================================================
-- Check 5: Pre-12.1.7 Chat Invariant #1 & Tooltip Post-Call Hygiene Audit
--   5a. DynamicChat must never call SetClampedToScreen(true) on Blizzard chat frames
--   5b. DynamicChat must never register ChatFrame_AddMessageEventFilter(...)
--   5c. No TooltipDataProcessor.AddTooltipPostCall callback may call tooltip:Show() / GameTooltip:Show()
-- ============================================================================
local function AuditChatInvariantAndTooltipPostCalls(fileSpecs)
    local violations = {}
    for _, spec in ipairs(fileSpecs) do
        local codeOnly = StripCommentsAndStrings(spec.src)
        local lines = SplitLines(codeOnly)
        local isChatFile = (spec.name:find("Chat", 1, true) ~= nil)
        local isFPSFile = (spec.name:find("FPS", 1, true) ~= nil)
        local rawLines = SplitLines(spec.src)

        local inTooltipPostCall = false
        local postCallDepth = 0

        for idx, ln in ipairs(lines) do
            local rawLn = rawLines[idx] or ""
            -- (5d) Never hook StaticPopupDialogs[key] or dlg.OnShow inside StaticPopupDialogs
            if ln:match("hooksecurefunc%s*%(%s*StaticPopupDialogs")
                or (rawLn:match('hooksecurefunc%s*%(%s*dlg%s*,%s*["\']OnShow["\']') and not rawLn:match("^%s*%-%-")) then
                violations[#violations + 1] = string.format(
                    "[Check5d StaticPopupDialogs Hook] %s:%d -> direct hooksecurefunc on StaticPopupDialogs (use StaticPopup_OnShow / StaticPopupMixin.OnShow)",
                    spec.name, idx
                )
            end
            if isFPSFile then
                if ln:match("UIErrorsFrame%s*%.%s*UnregisterEvent") or ln:match("UIErrorsFrame%s*:%s*UnregisterEvent") then
                    violations[#violations + 1] = string.format(
                        "[Check5e FPS UIErrorsFrame Hijack] %s:%d -> DynamicFPS must not unregister UI_ERROR_MESSAGE from UIErrorsFrame",
                        spec.name, idx
                    )
                end
            end
            if isChatFile then
                if (rawLn:match('hooksecurefunc%s*%(%s*cf%s*,%s*["\']AddMessage["\']')
                    or rawLn:match('hooksecurefunc%s*%(%s*curEB%s*,%s*["\']SetPoint["\']')
                    or ln:match("ChatFrameEditBoxMixin")
                    or ln:match("ChatFrameEditBoxBaseMixin"))
                    and not rawLn:match("^%s*%-%-") then
                    violations[#violations + 1] = string.format(
                        "[Check5f Chat Instance/Mixin Hook] %s:%d -> forbidden instance AddMessage/SetPoint or EditBoxMixin hook in DynamicChat",
                        spec.name, idx
                    )
                end
                if (rawLn:match("FCF_OpenTemporaryWindow%s*%(") or rawLn:match("FCF_OpenTemporaryWindow%s*,"))
                    and not rawLn:match("^%s*%-%-")
                    and not rawLn:match("hooksecurefunc%s*%(")
                    and not rawLn:match("type%s*%(") then
                    violations[#violations + 1] = string.format(
                        "[Check5g Chat FCF_OpenTemporaryWindow] %s:%d -> direct FCF_OpenTemporaryWindow call taints Blizzard CHAT_FRAMES/HistoryKeeper",
                        spec.name, idx
                    )
                end
                -- (5a) Never call SetClampedToScreen(true) on Blizzard chat frames/backgrounds/editboxes
                local clampObj = ln:match("([%a_][%w_%.]*)%s*:%s*SetClampedToScreen%s*%(%s*true%s*%)")
                    or ln:match("pcall%s*%(%s*([%a_][%w_%.]*)%.SetClampedToScreen%s*,%s*[%a_][%w_%.]*%s*,%s*true%s*%)")
                if clampObj then
                    local isBlizzChatObj = (clampObj == "cf" or clampObj == "cf1" or clampObj == "chatFrame"
                        or clampObj == "outerPanel" or clampObj == "curEB"
                        or clampObj:match("ChatFrame%d") ~= nil)
                    if isBlizzChatObj then
                        violations[#violations + 1] = string.format(
                            "[Check5a Chat Invariant1 Clamping] %s:%d -> forbidden SetClampedToScreen(true) on %s",
                            spec.name, idx, clampObj
                        )
                    end
                end

                -- (5b) Never call ChatFrame_AddMessageEventFilter(...) in DynamicChat
                if ln:match("%f[%a_]ChatFrame_AddMessageEventFilter%s*%(") then
                    violations[#violations + 1] = string.format(
                        "[Check5b Chat Message Filter] %s:%d -> forbidden ChatFrame_AddMessageEventFilter() call",
                        spec.name, idx
                    )
                end
            end

            -- (5c) Track TooltipDataProcessor.AddTooltipPostCall(...) bodies for synchronous :Show()
            if not inTooltipPostCall and ln:match("TooltipDataProcessor%.AddTooltipPostCall%s*%(") then
                inTooltipPostCall = true
                postCallDepth = 0
            end
            if inTooltipPostCall then
                if ln:match("%f[%a_]tooltip%s*:%s*Show%s*%(")
                    or ln:match("%f[%a_]GameTooltip%s*:%s*Show%s*%(")
                    or ln:match("pcall%s*%(%s*tooltip%.Show")
                    or ln:match("pcall%s*%(%s*[%a_%.]*GameTooltip%.Show") then
                    violations[#violations + 1] = string.format(
                        "[Check5c TooltipPostCall Sync Show] %s:%d -> synchronous Show() inside TooltipDataProcessor.AddTooltipPostCall",
                        spec.name, idx
                    )
                end
                for _ in ln:gmatch("%f[%a_]function%f[^%w_]") do postCallDepth = postCallDepth + 1 end
                for _ in ln:gmatch("%f[%a_]if%f[^%w_]") do postCallDepth = postCallDepth + 1 end
                for _ in ln:gmatch("%f[%a_]for%f[^%w_]") do postCallDepth = postCallDepth + 1 end
                for _ in ln:gmatch("%f[%a_]while%f[^%w_]") do postCallDepth = postCallDepth + 1 end
                for _ in ln:gmatch("%f[%a_]do%f[^%w_]") do
                    -- `for ... do` and `while ... do` already counted above; standalone `do` is rare inside post-calls
                end
                for _ in ln:gmatch("%f[%a_]end%f[^%w_]") do postCallDepth = postCallDepth - 1 end
                if postCallDepth <= 0 and ln:match("%f[%a_]end%s*%)") then
                    inTooltipPostCall = false
                    postCallDepth = 0
                end
            end
        end
    end
    return violations
end

-- ============================================================================
-- Check 6: Retail 12.1.7 Shared ActionBar / StanceBar / ZoneAbility / EditMode / UIPanel Taint Guards
--   6a. Never write or delete entries in _G.UIPanelWindows (or use RemoveTexture on it)
--   6b. Never call SetAttribute("UIPanelLayout-*", ...) on Blizzard panels
--   6c. Never shift or wipe Blizzard entries in _G.UISpecialFrames via table.remove / tremove
--   6d. Never attach hooksecurefunc directly onto EditModeManagerFrame or UIParent*ManageFramePositions
--   6e. Never attach HookScript onto ContainerFrameCombinedBags / ContainerFrame* or write dbOrigParent
--   6f. Never call Blizzard global CooldownFrame_Set(...) from addon code (use secret-guarded cd:SetCooldown / Clear)
--   6g. Every EditMacro / CreateMacro call must be guarded by CanSafelyEditMacroNow()
-- ============================================================================
local function AuditSharedActionBarAndPanelTaint(fileSpecs)
    local violations = {}
    for _, spec in ipairs(fileSpecs) do
        local codeOnly, noComments = StripCommentsAndStrings(spec.src)
        local lines = SplitLines(codeOnly)
        local rawLines = SplitLines(noComments)

        for idx, ln in ipairs(lines) do
            local rln = rawLines[idx] or ""

            -- (6a) _G.UIPanelWindows write / delete / RemoveTexture
            if ln:match("UIPanelWindows%s*%b[]%s*=%s*[^=]")
                or rln:match("SafeRemoveTableKey%s*%(%s*_G%.UIPanelWindows")
                or rln:match("SafeRemoveUIPanelKey%s*%(%s*_G%.UIPanelWindows")
                or (rln:match("TextureLoadingGroupMixin%.RemoveTexture") and GetLineWindow(rawLines, idx, 8, 8):match("UIPanelWindows")) then
                violations[#violations + 1] = string.format(
                    "[Check6a UIPanelWindows Mutation] %s:%d -> mutating _G.UIPanelWindows taints UIPanel / EditMode / ActionBar",
                    spec.name, idx
                )
            end

            -- (6b) SetAttribute("UIPanelLayout-*", ...)
            if rln:match("SetAttribute") and rln:match("[\"']UIPanelLayout%-") then
                violations[#violations + 1] = string.format(
                    "[Check6b UIPanelLayout Attribute Mutation] %s:%d -> SetAttribute('UIPanelLayout-*') taints Blizzard UIPanel layout",
                    spec.name, idx
                )
            end

            -- (6c) table.remove / tremove on UISpecialFrames (direct or via local alias/helper)
            local remArg = rln:match("table%.remove%s*%(%s*([%w_%.]+)") or rln:match("tremove%s*%(%s*([%w_%.]+)")
            if remArg then
                local isSpecialTarget = (remArg == "UISpecialFrames" or remArg == "_G.UISpecialFrames")
                if not isSpecialTarget and not remArg:find("%.") then
                    local win = GetLineWindow(rawLines, idx, 18, 0)
                    if win:match("local%s+" .. remArg .. "%s*=%s*[_G%.]*UISpecialFrames")
                        or win:match("function%s+[%w_%.]*SpecialFrame[%w_]*%s*%(%s*" .. remArg .. "%f[^%w_]") then
                        isSpecialTarget = true
                    end
                end
                if isSpecialTarget then
                    violations[#violations + 1] = string.format(
                        "[Check6c UISpecialFrames Shift] %s:%d -> table.remove on UISpecialFrames shifts & taints Blizzard entries",
                        spec.name, idx
                    )
                end
            end

            -- (6d) Direct hooksecurefunc on EditModeManagerFrame or UIParent*ManageFramePositions
            if rln:match("hooksecurefunc%s*%(%s*[_G%.]*EditModeManagerFrame%s*,") then
                violations[#violations + 1] = string.format(
                    "[Check6d EditModeManagerFrame Hook] %s:%d -> direct hooksecurefunc on EditModeManagerFrame (use EventRegistry EditMode.Exit)",
                    spec.name, idx
                )
            end
            if rln:match("hooksecurefunc%s*%(%s*[\"']UIParent_?ManageFramePositions[\"']") then
                violations[#violations + 1] = string.format(
                    "[Check6d UIParentManageFramePositions Hook] %s:%d -> hooking UIParent*ManageFramePositions risks layout/EditMode taint",
                    spec.name, idx
                )
            end

            -- (6e) ContainerFrame* direct HookScript or custom field writes
            if rln:match("ContainerFrameCombinedBags%s*:%s*HookScript%s*%(")
                or rln:match("ContainerFrame%d*%s*:%s*HookScript%s*%(")
                or ln:match("%.dbOrigParent%s*=%s*[^=]") then
                violations[#violations + 1] = string.format(
                    "[Check6e ContainerFrame Hygiene] %s:%d -> direct HookScript or field write on Blizzard ContainerFrame*",
                    spec.name, idx
                )
            end

            -- (6f) Direct Blizzard global CooldownFrame_Set(...) call
            if ln:match("%f[%a_]CooldownFrame_Set%s*%(") then
                violations[#violations + 1] = string.format(
                    "[Check6f CooldownFrame_Set Call] %s:%d -> call secret-guarded cd:SetCooldown / cd:Clear instead of global CooldownFrame_Set",
                    spec.name, idx
                )
            end

            -- (6g) EditMacro / CreateMacro must be guarded by CanSafelyEditMacroNow()
            if ln:match("pcall%s*%(%s*[_G%.]*EditMacro%s*,")
                or ln:match("pcall%s*%(%s*[_G%.]*CreateMacro%s*,")
                or ln:match("%f[%a_]EditMacro%s*%(")
                or ln:match("%f[%a_]CreateMacro%s*%(") then
                local win = GetLineWindow(lines, idx, 10, 2)
                if not win:match("CanSafelyEditMacroNow") then
                    violations[#violations + 1] = string.format(
                        "[Check6g Unguarded Macro Edit] %s:%d -> EditMacro/CreateMacro missing CanSafelyEditMacroNow() secret-cooldown guard",
                        spec.name, idx
                    )
                end
            end

            -- (6h) Never call HideUIPanel(GameMenuFrame) (use direct GameMenuFrame:Hide())
            if rln:match("HideUIPanel%s*%(%s*[_G%.]*GameMenuFrame")
                or rln:match("HideUIPanel%s*,%s*[_G%.]*GameMenuFrame") then
                violations[#violations + 1] = string.format(
                    "[Check6h HideUIPanel GameMenuFrame] %s:%d -> use direct GameMenuFrame:Hide() instead of HideUIPanel(GameMenuFrame)",
                    spec.name, idx
                )
            end

            -- (6i) DynamicChat must use RawClearAndSetChatPoint / RawSetChatScale on ChatFrame1
            if spec.name:match("DynamicChat%.lua$") then
                if ln:match("%f[%a_]cf1?%s*:%s*ClearAllPoints%s*%(")
                    or ln:match("%f[%a_]cf1?%s*:%s*SetPoint%s*%(")
                    or ln:match("%f[%a_]cf1?%s*:%s*SetScale%s*%(") then
                    violations[#violations + 1] = string.format(
                        "[Check6i ChatFrame1 EditMode Wrapper] %s:%d -> use DC_NS.RawClearAndSetChatPoint / DC_NS.RawSetChatScale instead of EditModeSystemMixin wrapper",
                        spec.name, idx
                    )
                end
            end
        end
    end
    return violations
end

-- ============================================================================
-- Run Self-Tests on Synthetic Bug Snippets
-- ============================================================================
local function RunSelfTests()
    local selfCases = {
        {
            name = "Catches undefined U.GetSuiteAccent()",
            fn = AuditUndefinedTableMethods,
            spec = {
                name = "SyntheticBags.lua",
                src = "local U = {}\nlocal function f()\n  local r, g, b = U.GetSuiteAccent()\nend\n",
            },
            expectSub = "U.GetSuiteAccent",
        },
        {
            name = "Catches bare GetActiveAccentColor() missing UI. prefix",
            fn = AuditUndefinedTableMethods,
            spec = {
                name = "SyntheticUI.lua",
                src = "local UI = {}\nfunction UI.GetActiveAccentColor() return 1, 1, 1 end\nlocal function f()\n  local r, g, b = GetActiveAccentColor()\nend\n",
            },
            expectSub = "Check1b Bare Table Helper",
        },
        {
            name = "Catches ChatFrame1EditBox:HookScript('OnTextChanged')",
            fn = AuditBlizzardFrameHooks,
            spec = {
                name = "SyntheticChat.lua",
                src = "local function h(eb)\n  ChatFrame1EditBox:HookScript(\"OnTextChanged\", function() end)\nend\n",
            },
            expectSub = "ChatFrame*EditBox",
        },
        {
            name = "Catches BankFrame:HookScript('OnShow')",
            fn = AuditBlizzardFrameHooks,
            spec = {
                name = "SyntheticBags.lua",
                src = "local function s()\n  BankFrame:HookScript(\"OnShow\", function() end)\nend\n",
            },
            expectSub = "BankFrame",
        },
        {
            name = "Catches StaticPopup1:HookScript('OnShow')",
            fn = AuditBlizzardFrameHooks,
            spec = {
                name = "SyntheticPrep.lua",
                src = "local popup = _G[\"StaticPopup1\"]\npopup:HookScript(\"OnShow\", function() end)\n",
            },
            expectSub = "StaticPopup*",
        },
        {
            name = "Catches GameTooltip:HookScript('OnShow') and CompactRaidFrame1:SetScript('OnEvent')",
            fn = AuditBlizzardFrameHooks,
            spec = {
                name = "SyntheticTooltip.lua",
                src = "GameTooltip:HookScript(\"OnShow\", function() end)\nCompactRaidFrame1:SetScript(\"OnEvent\", function() end)\n",
            },
            expectSub = "GameTooltip",
        },
        {
            name = "Catches LFGListApplicationDialog:HookScript('OnShow')",
            fn = AuditBlizzardFrameHooks,
            spec = {
                name = "SyntheticGroup.lua",
                src = "_G.LFGListApplicationDialog:HookScript(\"OnShow\", function() end)\n",
            },
            expectSub = "LFGListApplicationDialog",
        },
        {
            name = "Catches unguarded _G.ChatFrame1:SetAlpha(1.0)",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "SyntheticUI.lua",
                src = "local function f()\n  _G.ChatFrame1:SetAlpha(1.0)\nend\n",
            },
            expectSub = "Check3a UIFrameFade Guard",
        },
        {
            name = "Catches unguarded ChatFrame1EditBox.header:GetStringWidth()",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "SyntheticChat.lua",
                src = "local function f()\n  local w = ChatFrame1EditBox.header:GetStringWidth()\nend\n",
            },
            expectSub = "Check3c Secret GetStringWidth",
        },
        {
            name = "Catches unguarded C_UnitAuras.GetBuffDataByIndex",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "SyntheticAura.lua",
                src = "local function f()\n  local a = C_UnitAuras.GetBuffDataByIndex(\"player\", 1)\n  return a.name\nend\n",
            },
            expectSub = "Check3d Secret Aura Guard",
        },
        {
            name = "Catches direct overwrite of _G.UpdateScaleForFit",
            fn = AuditBlizzardGlobalAndMethodOverwrites,
            spec = {
                name = "SyntheticCore.lua",
                src = "local orig = _G.UpdateScaleForFit\n_G.UpdateScaleForFit = function(...) return orig(...) end\n",
            },
            expectSub = "Check4a Blizzard Global Overwrite",
        },
        {
            name = "Catches direct overwrite of _G.FrameUtil.UpdateScaleForFit",
            fn = AuditBlizzardGlobalAndMethodOverwrites,
            spec = {
                name = "SyntheticCore.lua",
                src = "_G.FrameUtil.UpdateScaleForFit = function() end\n",
            },
            expectSub = "Check4a Blizzard Global Overwrite",
        },
        {
            name = "Catches direct overwrite of UIPanelUpdateScaleForFit and LFGListSearchEntryMixin.OnClick",
            fn = AuditBlizzardGlobalAndMethodOverwrites,
            spec = {
                name = "SyntheticMixin.lua",
                src = "UIPanelUpdateScaleForFit = function() end\nLFGListSearchEntryMixin.OnClick = function() end\n",
            },
            expectSub = "Check4a Blizzard Global Overwrite",
        },
        {
            name = "Catches direct overwrite of PlayerSpellsFrame.SetMinimized and mmf.Maximize",
            fn = AuditBlizzardGlobalAndMethodOverwrites,
            spec = {
                name = "SyntheticCore.lua",
                src = "local mmf = frame.MaximizeMinimizeFrame\nmmf.Maximize = function() end\n",
            },
            expectSub = "Check4b Blizzard Frame Method/Field Overwrite",
        },
        {
            name = "Catches direct write to SearchPanel panel.results / sp.selectedResult",
            fn = AuditBlizzardGlobalAndMethodOverwrites,
            spec = {
                name = "SyntheticGroup.lua",
                src = "local function f(panel)\n  panel.results = {}\nend\n",
            },
            expectSub = "Check4b Blizzard Frame Method/Field Overwrite",
        },
        {
            name = "Catches direct call to _G.LFGListSearchPanel_UpdateResults",
            fn = AuditBlizzardGlobalAndMethodOverwrites,
            spec = {
                name = "SyntheticGroup.lua",
                src = "local function f(sp)\n  pcall(_G.LFGListSearchPanel_UpdateResults, sp)\nend\n",
            },
            expectSub = "Check4c Direct LFGListSearchPanel_UpdateResults Call",
        },
        {
            name = "Catches inline _G.UpdateScaleForFit overwrite inside if-then",
            fn = AuditBlizzardGlobalAndMethodOverwrites,
            spec = {
                name = "SyntheticInlineGlobal.lua",
                src = "if true then _G.UpdateScaleForFit = function() end end\n",
            },
            expectSub = "Check4a Blizzard Global Overwrite",
        },
        {
            name = "Catches inline SearchPanel panel.results overwrite inside if-then",
            fn = AuditBlizzardGlobalAndMethodOverwrites,
            spec = {
                name = "SyntheticInlineGroup.lua",
                src = "if panel then panel.results = {} end\n",
            },
            expectSub = "Check4b Blizzard Frame Method/Field Overwrite",
        },
        {
            name = "Catches colon method definition on Blizzard frame alias (function mmf:Maximize)",
            fn = AuditBlizzardGlobalAndMethodOverwrites,
            spec = {
                name = "SyntheticMethodDef.lua",
                src = "local mmf = frame.MaximizeMinimizeFrame\nfunction mmf:Maximize() end\n",
            },
            expectSub = "Check4b Blizzard Frame Method/Field Overwrite",
        },
        {
            name = "Catches rawset(_G, 'UpdateScaleForFit', fn) bypass",
            fn = AuditBlizzardGlobalAndMethodOverwrites,
            spec = {
                name = "SyntheticRawset.lua",
                src = "rawset(_G, \"UpdateScaleForFit\", function() end)\n",
            },
            expectSub = "Check4a Blizzard Global Overwrite",
        },
        {
            name = "Catches direct call to _G.LFGListSearchPanel_UpdateButtonStatus",
            fn = AuditBlizzardGlobalAndMethodOverwrites,
            spec = {
                name = "SyntheticGroupBtn.lua",
                src = "local function f(sp)\n  pcall(_G.LFGListSearchPanel_UpdateButtonStatus, sp)\nend\n",
            },
            expectSub = "Check4c Direct LFGListSearchPanel_UpdateButtonStatus Call",
        },
        {
            name = "Catches ChatFrame1:SetClampedToScreen(true) in DynamicChat",
            fn = AuditChatInvariantAndTooltipPostCalls,
            spec = {
                name = "SyntheticChatClamp.lua",
                src = "local function f(cf)\n  cf:SetClampedToScreen(true)\nend\n",
            },
            expectSub = "Check5a Chat Invariant1 Clamping",
        },
        {
            name = "Catches ChatFrame_AddMessageEventFilter in DynamicChat",
            fn = AuditChatInvariantAndTooltipPostCalls,
            spec = {
                name = "SyntheticChatFilter.lua",
                src = "ChatFrame_AddMessageEventFilter(\"CHAT_MSG_GUILD\", function() end)\n",
            },
            expectSub = "Check5b Chat Message Filter",
        },
        {
            name = "Catches synchronous tooltip:Show() inside TooltipDataProcessor.AddTooltipPostCall",
            fn = AuditChatInvariantAndTooltipPostCalls,
            spec = {
                name = "SyntheticTooltipPost.lua",
                src = "TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)\n  tooltip:Show()\nend)\n",
            },
            expectSub = "Check5c TooltipPostCall Sync Show",
        },
        {
            name = "Catches hooksecurefunc on StaticPopupDialogs table",
            fn = AuditChatInvariantAndTooltipPostCalls,
            spec = {
                name = "SyntheticBagsPopup.lua",
                src = "local dlg = StaticPopupDialogs['NON_TRADEABLE_ITEM']\nhooksecurefunc(dlg, 'OnShow', function() end)\n",
            },
            expectSub = "Check5d StaticPopupDialogs Hook",
        },
        {
            name = "Catches DynamicFPS UIErrorsFrame UnregisterEvent",
            fn = AuditChatInvariantAndTooltipPostCalls,
            spec = {
                name = "SyntheticFPS.lua",
                src = "pcall(UIErrorsFrame.UnregisterEvent, UIErrorsFrame, 'UI_ERROR_MESSAGE')\n",
            },
            expectSub = "Check5e FPS UIErrorsFrame Hijack",
        },
        {
            name = "Catches DynamicChat ChatFrameEditBoxMixin hook",
            fn = AuditChatInvariantAndTooltipPostCalls,
            spec = {
                name = "SyntheticChatMixin.lua",
                src = "hooksecurefunc(_G.ChatFrameEditBoxMixin, 'OnTextChanged', function() end)\n",
            },
            expectSub = "Check5f Chat Instance/Mixin Hook",
        },
        {
            name = "Catches direct FCF_OpenTemporaryWindow call in DynamicChat",
            fn = AuditChatInvariantAndTooltipPostCalls,
            spec = {
                name = "SyntheticChatTemp.lua",
                src = "pcall(_G.FCF_OpenTemporaryWindow, 'WHISPER', 'Alice')\n",
            },
            expectSub = "Check5g Chat FCF_OpenTemporaryWindow",
        },
        {
            name = "Catches _G.UIPanelWindows write/delete mutation",
            fn = AuditSharedActionBarAndPanelTaint,
            spec = {
                name = "SyntheticCoreUIPanel.lua",
                src = "_G.UIPanelWindows['CharacterFrame'] = nil\n",
            },
            expectSub = "Check6a UIPanelWindows Mutation",
        },
        {
            name = "Catches SetAttribute('UIPanelLayout-defined', nil) on Blizzard panel",
            fn = AuditSharedActionBarAndPanelTaint,
            spec = {
                name = "SyntheticCoreAttr.lua",
                src = "pcall(frame.SetAttribute, frame, 'UIPanelLayout-defined', nil)\n",
            },
            expectSub = "Check6b UIPanelLayout Attribute Mutation",
        },
        {
            name = "Catches table.remove on _G.UISpecialFrames",
            fn = AuditSharedActionBarAndPanelTaint,
            spec = {
                name = "SyntheticSpecialShift.lua",
                src = "table.remove(_G.UISpecialFrames, 1)\n",
            },
            expectSub = "Check6c UISpecialFrames Shift",
        },
        {
            name = "Catches hooksecurefunc on EditModeManagerFrame",
            fn = AuditSharedActionBarAndPanelTaint,
            spec = {
                name = "SyntheticEditModeHook.lua",
                src = "hooksecurefunc(_G.EditModeManagerFrame, 'UpdateBottomActionBarPositions', function() end)\n",
            },
            expectSub = "Check6d EditModeManagerFrame Hook",
        },
        {
            name = "Catches hooksecurefunc on UIParentManageFramePositions",
            fn = AuditSharedActionBarAndPanelTaint,
            spec = {
                name = "SyntheticUIParentPosHook.lua",
                src = "hooksecurefunc('UIParentManageFramePositions', function() end)\n",
            },
            expectSub = "Check6d UIParentManageFramePositions Hook",
        },
        {
            name = "Catches ContainerFrameCombinedBags:HookScript and f.dbOrigParent field write",
            fn = AuditSharedActionBarAndPanelTaint,
            spec = {
                name = "SyntheticBagsContainer.lua",
                src = "ContainerFrameCombinedBags:HookScript('OnShow', function() end)\nf.dbOrigParent = UIParent\n",
            },
            expectSub = "Check6e ContainerFrame Hygiene",
        },
        {
            name = "Catches global CooldownFrame_Set call",
            fn = AuditSharedActionBarAndPanelTaint,
            spec = {
                name = "SyntheticCooldownSet.lua",
                src = "CooldownFrame_Set(cd, 10, 30, 1)\n",
            },
            expectSub = "Check6f CooldownFrame_Set Call",
        },
        {
            name = "Catches unguarded EditMacro call without CanSafelyEditMacroNow",
            fn = AuditSharedActionBarAndPanelTaint,
            spec = {
                name = "SyntheticMacroEdit.lua",
                src = "local function f()\n  pcall(EditMacro, 1, 'DynamicHeal', 'INV_Misc_QuestionMark', '/use item:5512')\nend\n",
            },
            expectSub = "Check6g Unguarded Macro Edit",
        },
        {
            name = "Catches aliased table.remove on UISpecialFrames",
            fn = AuditSharedActionBarAndPanelTaint,
            spec = {
                name = "SyntheticAliasedSpecial.lua",
                src = "local function RemoveSpecialFrameEntry(t, n)\n  table.remove(t, 1)\nend\n",
            },
            expectSub = "Check6c UISpecialFrames Shift",
        },
        {
            name = "Catches HideUIPanel(GameMenuFrame) call",
            fn = AuditSharedActionBarAndPanelTaint,
            spec = {
                name = "SyntheticHideGameMenu.lua",
                src = "pcall(_G.HideUIPanel, _G.GameMenuFrame)\n",
            },
            expectSub = "Check6h HideUIPanel GameMenuFrame",
        },
        {
            name = "Catches direct cf1:SetPoint / cf:SetScale EditMode wrapper in DynamicChat.lua",
            fn = AuditSharedActionBarAndPanelTaint,
            spec = {
                name = "DynamicChat.lua",
                src = "cf1:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', 0, 0)\ncf:SetScale(1.0)\n",
            },
            expectSub = "Check6i ChatFrame1 EditMode Wrapper",
        },
        {
            name = "Catches UIFrameFadeIn / UIFrameFlash / FADEFRAMES usage",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "SyntheticFade.lua",
                src = "local function f(fr)\n  UIFrameFadeIn(fr, 0.2, 0, 1)\n  UIFrameFlash(fr, 1, 1, -1, false, 0, 0)\n  local n = #FADEFRAMES\nend\n",
            },
            expectSub = "Check3b UIFrameFade/FADEFRAMES Ban",
        },
        {
            name = "Catches .fadeInfo write on Blizzard tab",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "SyntheticFadeInfoWrite.lua",
                src = "local function f()\n  ChatFrame15Tab.fadeInfo = { startAlpha = 0, endAlpha = 1 }\nend\n",
            },
            expectSub = "Check3b FadeInfo Write Ban",
        },
        {
            name = "Catches tab:SetAlpha(1.0) in DynamicChat.lua even with fadeInfo check",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "DynamicChat.lua",
                src = "local function f(tab)\n  if tab.fadeInfo == nil then pcall(tab.SetAlpha, tab, 1.0) end\nend\n",
            },
            expectSub = "Check3a UIFrameFade Guard",
        },
        {
            name = "Catches SetRegionAlphaSafe on GeneralDockManagerScrollFrame / ChatFrame1Background",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "DynamicChat.lua",
                src = "local function f()\n  SetRegionAlphaSafe(_G.GeneralDockManagerScrollFrame, 0)\n  ChatFrame1Background.SetAlpha(ChatFrame1Background, 0)\nend\n",
            },
            expectSub = "Check3a UIFrameFade Guard",
        },
        {
            name = "Catches SetRegionAlphaSafe(sb, 0) in DynamicChat.lua",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "DynamicChat.lua",
                src = "local function f(sb)\n  SetRegionAlphaSafe(sb, 0)\nend\n",
            },
            expectSub = "Check3a UIFrameFade Guard",
        },
        {
            name = "Catches SetRegionAlphaSafe(arrowBtn / selfArr, 0) in DynamicChat.lua",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "DynamicChat.lua",
                src = "local function f(arrowBtn, selfArr)\n  SetRegionAlphaSafe(arrowBtn, 0)\n  SetRegionAlphaSafe(selfArr, 0)\nend\n",
            },
            expectSub = "Check3a UIFrameFade Guard",
        },
        {
            name = "Catches StripTextureSafe(sb.Background, true) in DynamicChat.lua",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "DynamicChat.lua",
                src = "local function f(sb)\n  StripTextureSafe(sb.Background, true)\nend\n",
            },
            expectSub = "Check3a UIFrameFade Guard",
        },
        {
            name = "Catches ChatFrame1ScrollBar:SetAlpha(0) across files",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "SyntheticScrollBar.lua",
                src = "local function f()\n  ChatFrame1ScrollBar:SetAlpha(0)\nend\n",
            },
            expectSub = "Check3a UIFrameFade Guard",
        },
        {
            name = "Catches direct FCF_FadeOutChatFrame / FCFTab_UpdateAlpha calls",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "SyntheticDirectFCFFade.lua",
                src = "local function f(cf)\n  FCF_FadeOutChatFrame(cf)\nend\n",
            },
            expectSub = "Check3b UIFrameFade/FADEFRAMES Ban",
        },
        {
            name = "Catches pcall(FCF_FadeInChatFrame, cf) without _G prefix",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "SyntheticPcallFCFFade.lua",
                src = "local function f(cf)\n  pcall(FCF_FadeInChatFrame, cf)\nend\n",
            },
            expectSub = "Check3b UIFrameFade/FADEFRAMES Ban",
        },
        {
            name = "Catches string-indexed _G['UIFrameFadeIn'] usage",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "SyntheticStringFade.lua",
                src = "local function f(fr)\n  _G[\"UIFrameFadeIn\"](fr, 0.2, 0, 1)\nend\n",
            },
            expectSub = "Check3b UIFrameFade/FADEFRAMES Ban",
        },
        {
            name = "Catches second SetAlpha on same line targeting Blizzard tab",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "DynamicChat.lua",
                src = "local function f(panel, tab)\n  panel:SetAlpha(1); tab:SetAlpha(1)\nend\n",
            },
            expectSub = "Check3a UIFrameFade Guard",
        },
        {
            name = "Catches GeneralDockManager / dock / cf SetAlpha in DynamicChat.lua",
            fn = AuditSecretAndFadeGuards,
            spec = {
                name = "DynamicChat.lua",
                src = "local function f(dock)\n  dock:SetAlpha(1)\nend\n",
            },
            expectSub = "Check3a UIFrameFade Guard",
        },
    }

    for _, tc in ipairs(selfCases) do
        local hits = tc.fn({ tc.spec })
        local matched = false
        for _, h in ipairs(hits) do
            if h:find(tc.expectSub, 1, true) then
                matched = true
                break
            end
        end
        if not matched then
            error("SELF-TEST FAILED: " .. tc.name .. " (got " .. tostring(#hits) .. " hit(s))")
        end
    end
    print(string.format("[SELF-TEST OK] Verified %d synthetic taint/nil/fade/global audit detections", #selfCases))
end

-- ============================================================================
-- Execute Full Static Audit Across All 15 DynamicSuite Lua Files
-- ============================================================================
RunSelfTests()

local fileSpecs = {}
for _, relPath in ipairs(TARGET_FILES) do
    local baseName = relPath:match("([^/]+)$")
    fileSpecs[#fileSpecs + 1] = {
        name = baseName,
        path = relPath,
        src = ReadAll(relPath),
    }
end

local allViolations = {}
for _, v in ipairs(AuditUndefinedTableMethods(fileSpecs)) do allViolations[#allViolations + 1] = v end
for _, v in ipairs(AuditBlizzardFrameHooks(fileSpecs)) do allViolations[#allViolations + 1] = v end
for _, v in ipairs(AuditSecretAndFadeGuards(fileSpecs)) do allViolations[#allViolations + 1] = v end
for _, v in ipairs(AuditBlizzardGlobalAndMethodOverwrites(fileSpecs)) do allViolations[#allViolations + 1] = v end
for _, v in ipairs(AuditChatInvariantAndTooltipPostCalls(fileSpecs)) do allViolations[#allViolations + 1] = v end
for _, v in ipairs(AuditSharedActionBarAndPanelTaint(fileSpecs)) do allViolations[#allViolations + 1] = v end

if #allViolations > 0 then
    print(string.format("[STATIC AUDIT FAILED] Found %d violation(s):", #allViolations))
    for _, v in ipairs(allViolations) do
        print("  - " .. v)
    end
    os.exit(1)
end

print(string.format("[STATIC AUDIT PASS] 0 violations across %d DynamicSuite Lua file(s)", #fileSpecs))
