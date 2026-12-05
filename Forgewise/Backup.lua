-- Forgewise: export / import code
--
-- /fw export  -> a copyable code with your settings, roll history, Luck MMR,
--                 tracked items, and this character's specs + roll history.
-- /fw import  -> paste a code to restore it (e.g. on another computer).
-- /fw import undo -> put back what you had before the last import.
--
-- The code is read by a small custom parser: nothing in it is ever run as Lua,
-- so a code someone else gives you can't do anything but set addon data.
local _, ns = ...
local B = {}
ns.Backup = B

local A = ns.Theme.A
local PREFIX = "WFD1"

---------------------------------------------------------------------------
-- Serializer: n<number>; s<len>:<bytes> T F { key value ... }
---------------------------------------------------------------------------
local function ser(v, out, depth)
    local t = type(v)
    if t == "number" then
        if v == math.floor(v) and math.abs(v) < 2^53 then out[#out + 1] = ("n%d;"):format(v)
        else out[#out + 1] = ("n%.17g;"):format(v) end
    elseif t == "string" then
        out[#out + 1] = "s" .. #v .. ":" .. v
    elseif t == "boolean" then
        out[#out + 1] = v and "T" or "F"
    elseif t == "table" then
        if depth > 20 then out[#out + 1] = "F"; return end
        out[#out + 1] = "{"
        for k, x in pairs(v) do
            local kt, xt = type(k), type(x)
            if (kt == "string" or kt == "number") and (xt == "string" or xt == "number" or xt == "boolean" or xt == "table") then
                ser(k, out, depth + 1); ser(x, out, depth + 1)
            end
        end
        out[#out + 1] = "}"
    else
        out[#out + 1] = "F"
    end
end

local function serialize(v)
    local out = {}
    ser(v, out, 0)
    return table.concat(out)
end

local function deserialize(s)
    local pos, len = 1, #s
    local read
    read = function(depth)
        if depth > 25 then error("too deep") end
        local c = s:sub(pos, pos)
        if c == "n" then
            local e = s:find(";", pos, true); if not e then error("bad number") end
            local n = tonumber(s:sub(pos + 1, e - 1)); if not n then error("bad number") end
            pos = e + 1
            return n
        elseif c == "s" then
            local e = s:find(":", pos, true); if not e then error("bad string") end
            local l = tonumber(s:sub(pos + 1, e - 1)); if not l or l < 0 then error("bad string") end
            local str = s:sub(e + 1, e + l)
            if #str ~= l then error("truncated") end
            pos = e + l + 1
            return str
        elseif c == "T" then pos = pos + 1; return true
        elseif c == "F" then pos = pos + 1; return false
        elseif c == "{" then
            pos = pos + 1
            local t = {}
            while true do
                if pos > len then error("truncated") end
                if s:sub(pos, pos) == "}" then pos = pos + 1; return t end
                local k = read(depth + 1)
                local v = read(depth + 1)
                if type(k) == "string" or type(k) == "number" then t[k] = v end
            end
        end
        error("unexpected data")
    end
    local v = read(0)
    return v
end
B.Serialize, B.Deserialize = serialize, deserialize

---------------------------------------------------------------------------
-- Text encoding: compressed + base64 when the client offers it, else plain base64
---------------------------------------------------------------------------
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64I = {}
for i = 1, 64 do B64I[B64:sub(i, i)] = i - 1 end

local function b64enc(s)
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = s:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local c1 = math.floor(n / 262144) % 64
        local c2 = math.floor(n / 4096) % 64
        local c3 = math.floor(n / 64) % 64
        local c4 = n % 64
        out[#out + 1] = B64:sub(c1 + 1, c1 + 1) .. B64:sub(c2 + 1, c2 + 1)
            .. (b and B64:sub(c3 + 1, c3 + 1) or "=") .. (c and B64:sub(c4 + 1, c4 + 1) or "=")
    end
    return table.concat(out)
end

local function b64dec(s)
    s = s:gsub("[^%w%+/=]", "")
    local out = {}
    for i = 1, #s, 4 do
        local q = s:sub(i, i + 3)
        local v1, v2, v3, v4 = B64I[q:sub(1, 1)], B64I[q:sub(2, 2)], B64I[q:sub(3, 3)], B64I[q:sub(4, 4)]
        if not v1 or not v2 then break end
        local n = v1 * 262144 + v2 * 4096 + (v3 or 0) * 64 + (v4 or 0)
        out[#out + 1] = string.char(math.floor(n / 65536) % 256)
        if v3 then out[#out + 1] = string.char(math.floor(n / 256) % 256) end
        if v4 then out[#out + 1] = string.char(n % 256) end
    end
    return table.concat(out)
end

local function checksum(s)
    local h = 0
    for i = 1, #s, 7 do h = (h * 31 + s:byte(i)) % 16777213 end
    return h + #s % 1000
end

local EU = C_EncodingUtil
local function deflateMethod() return Enum and Enum.CompressionMethod and Enum.CompressionMethod.Deflate end

local function encode(raw)
    local sum = checksum(raw)
    if EU and EU.CompressString and EU.EncodeBase64 and deflateMethod() then
        local ok, z = pcall(EU.CompressString, raw, deflateMethod())
        if ok and z then
            local ok2, b = pcall(EU.EncodeBase64, z)
            if ok2 and b then return ("%s:z:%d:%s"):format(PREFIX, sum, b) end
        end
    end
    return ("%s:r:%d:%s"):format(PREFIX, sum, b64enc(raw))
end

local function decode(code)
    code = (code or ""):gsub("%s", "")
    local prefix, mode, sum, body = code:match("^(%w+):(%a):(%d+):(.+)$")
    if prefix ~= PREFIX then return nil, "That isn't a Forgewise code." end
    local raw
    if mode == "z" then
        if not (EU and EU.DecompressString and EU.DecodeBase64) then
            return nil, "This code was made on a newer game client and can't be read here."
        end
        local ok, z = pcall(EU.DecodeBase64, body)
        if not ok or not z then return nil, "The code is damaged (couldn't decode)." end
        local ok2, r = pcall(EU.DecompressString, z, deflateMethod())
        if not ok2 or not r then return nil, "The code is damaged (couldn't decompress)." end
        raw = r
    elseif mode == "r" then
        raw = b64dec(body)
    else
        return nil, "Unknown code format."
    end
    if checksum(raw) ~= tonumber(sum) then return nil, "The code is incomplete or damaged. Copy the whole thing and try again." end
    local ok, data = pcall(deserialize, raw)
    if not ok or type(data) ~= "table" then return nil, "The code is damaged (couldn't read the data)." end
    return data
end

---------------------------------------------------------------------------
-- What goes in
---------------------------------------------------------------------------
-- Screen positions differ between computers: keep the local ones.
local LOCAL_ONLY = { pos = true, picksOffset = true, luckPos = true, luckSize = true }
local ACCOUNT_ROLLS = { "lifetime", "me", "items", "watch" }
local CHAR_KEYS = { "rolls", "specs", "specsAsked", "deTab", "tooltipDE", "skipped" }

local function deepcopy(v, depth)
    if type(v) ~= "table" then return v end
    if (depth or 0) > 30 then return nil end
    local t = {}
    for k, x in pairs(v) do t[k] = deepcopy(x, (depth or 0) + 1) end
    return t
end

function B:Snapshot()
    local settings = {}
    for k, v in pairs(ns.settings) do if not LOCAL_ONLY[k] then settings[k] = v end end
    local rolls = {}
    for _, k in ipairs(ACCOUNT_ROLLS) do rolls[k] = ns.db.rolls and ns.db.rolls[k] end
    local char = {}
    for _, k in ipairs(CHAR_KEYS) do char[k] = ns.char[k] end
    return {
        v = 1, made = time(), version = ns.version,
        settings = settings, setupDone = ns.db.setupDone, rolls = rolls,
        charName = UnitName("player"), char = char,
        life = ns.db.life,   -- lifetime loot, all characters
    }
end

function B:Export()
    return encode(serialize(B:Snapshot()))
end

local function countPlayers(t)
    local n = 0
    if type(t) == "table" then for _ in pairs(t) do n = n + 1 end end
    return n
end
local function countRolls(t)
    local n = 0
    if type(t) == "table" then for _, s in pairs(t) do if type(s) == "table" then n = n + (tonumber(s.n) or 0) end end end
    return n
end

function B:Describe(data)
    local lines = {}
    local when = data.made and date("%b %d %Y, %H:%M", data.made) or "unknown date"
    lines[#lines + 1] = ("Made %s with v%s"):format(when, tostring(data.version or "?"))
    local r = type(data.rolls) == "table" and data.rolls or {}
    local me = type(r.me) == "table" and r.me or {}
    lines[#lines + 1] = ("Account: settings, %d players' roll history, %d items tracked, Luck MMR %d")
        :format(countPlayers(r.lifetime), countPlayers(r.watch), math.floor((tonumber(me.mmr) or 1500) + 0.5))
    local c = type(data.char) == "table" and data.char or {}
    lines[#lines + 1] = ("Character %s: %d rolls recorded, specs %s"):format(tostring(data.charName or "?"),
        countRolls(c.rolls), (type(c.specs) == "table" and next(c.specs)) and (function()
            local s = {}; for k in pairs(c.specs) do s[#s + 1] = k end; table.sort(s); return table.concat(s, ", ")
        end)() or "all roles")
    return lines
end

---------------------------------------------------------------------------
-- Applying (validated: only known keys, matching types)
---------------------------------------------------------------------------
local function sameType(a, b) return type(a) == type(b) end

function B:Apply(data, wantAccount, wantChar)
    -- keep a copy of what we're replacing for /fw import undo
    ns.db.importBackup = B:Snapshot()
    local applied = {}
    if wantAccount then
        local st = type(data.settings) == "table" and data.settings or {}
        for k, v in pairs(st) do
            if not LOCAL_ONLY[k] and type(k) == "string" then
                local def = ns.defaults[k]
                if def == nil or sameType(def, v) then ns.settings[k] = v end
            end
        end
        local r = type(data.rolls) == "table" and data.rolls or {}
        ns.db.rolls = ns.db.rolls or {}
        for _, k in ipairs(ACCOUNT_ROLLS) do
            if type(r[k]) == "table" then ns.db.rolls[k] = deepcopy(r[k]) end -- non-tables are ignored
        end
        if data.setupDone then ns.db.setupDone = true end
        if type(data.life) == "table" then ns.db.life = deepcopy(data.life) end
        applied[#applied + 1] = "account settings, roll history and lifetime loot"
    end
    if wantChar and type(data.char) == "table" then
        for _, k in ipairs(CHAR_KEYS) do
            local v = data.char[k]
            if v ~= nil and (type(v) == "table" or type(v) == "boolean") then ns.char[k] = deepcopy(v) end
        end
        applied[#applied + 1] = "this character's data"
    end
    if ns.Gear and ns.Gear.SpecsChanged then pcall(ns.Gear.SpecsChanged, ns.Gear) end
    if ns.Rolls and ns.Rolls.Changed then pcall(ns.Rolls.Changed, ns.Rolls) end
    return applied
end

function B:Undo()
    local prev = ns.db.importBackup
    if type(prev) ~= "table" then ns:Print("Nothing to undo."); return end
    local isSameChar = prev.charName == UnitName("player")
    B:Apply(prev, true, isSameChar)
    ns.db.importBackup = nil
    ns:Print("Restored what you had before the last import." .. (isSameChar and "" or " (Character data was from " .. tostring(prev.charName) .. ".)"))
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local F

local Th = ns.Theme
local function txt(parent, size, role)
    local fs = Th:Text(parent, size or 12, role or "text")
    fs:SetJustifyV("TOP")
    return fs
end
local function button(parent, label, w, primary)
    return Th:Button(parent, label, w, primary and "primary" or "button")
end
local function check(parent, label)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(300, 20)
    c.box = CreateFrame("Frame", nil, c, "BackdropTemplate"); Th:Paint(c.box, "check"); c.box:SetSize(14, 14); c.box:SetPoint("LEFT", 0, 0)
    c.mark = c.box:CreateTexture(nil, "OVERLAY"); c.mark:SetSize(20, 20); c.mark:SetPoint("CENTER", 1, 0)
    c.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    c.t = txt(c, 11); c.t:SetPoint("LEFT", 22, 0); c.t:SetJustifyV("MIDDLE"); c.t:SetText(label)
    c.on = true
    c.Set = function(self, on, enabled)
        self.on = on; self.mark:SetShown(on)
        self.enabled = enabled ~= false
        self.t:SetTextColor(Th:Color(self.enabled and "text" or "muted"))
    end
    c:SetScript("OnClick", function(self) if self.enabled then self:Set(not self.on, true) end end)
    return c
end

local function build()
    F = CreateFrame("Frame", nil, UIParent, "BackdropTemplate"); Th:Window(F)
    F:SetSize(520, 380); F:SetPoint("CENTER"); F:SetFrameStrata("DIALOG"); F:SetToplevel(true)
    F:EnableMouse(true); F:SetMovable(true); F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving); F:SetScript("OnDragStop", F.StopMovingOrSizing)
    F:SetClampedToScreen(true)
    _G.WoWForDummiesBackup = F
    if UISpecialFrames then table.insert(UISpecialFrames, "WoWForDummiesBackup") end

    F.title = txt(F, 15); F.title:SetPoint("TOPLEFT", 16, -14)
    local x = button(F, "x", 22); x:SetPoint("TOPRIGHT", -8, -10); x:SetScript("OnClick", function() F:Hide() end)
    F.help = txt(F, 11, "dim"); F.help:SetPoint("TOPLEFT", 16, -40); F.help:SetWidth(488)

    local holder = CreateFrame("Frame", nil, F, "BackdropTemplate"); Th:Paint(holder, "input")
    holder:SetPoint("TOPLEFT", 16, -82); holder:SetPoint("TOPRIGHT", -16, -82); holder:SetHeight(150)
    local sf = CreateFrame("ScrollFrame", nil, holder, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 6, -6); sf:SetPoint("BOTTOMRIGHT", -26, 6)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true); eb:SetAutoFocus(false); eb:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
    eb:SetWidth(450)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sf:SetScrollChild(eb)
    holder:EnableMouse(true)
    holder:SetScript("OnMouseDown", function() eb:SetFocus() end)
    F.eb = eb

    F.info = txt(F, 11); F.info:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -10); F.info:SetWidth(488)
    F.optAccount = check(F, "Account settings, roll history, Luck MMR, tracked items")
    F.optAccount:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -66)
    F.optChar = check(F, "This character's specs and roll history")
    F.optChar:SetPoint("TOPLEFT", F.optAccount, "BOTTOMLEFT", 0, -4)

    F.primary = button(F, "", 150, true); F.primary:SetPoint("BOTTOMRIGHT", -16, 14)
    F.secondary = button(F, "", 150); F.secondary:SetPoint("RIGHT", F.primary, "LEFT", -8, 0)
    F:Hide()
end

function B:OpenExport()
    if not F then build() end
    local code = B:Export()
    F.mode = "export"
    F.title:SetText((ns.Theme.AC() .. "Forgewise|r  export"))
    local copyKey = IsMacClient and IsMacClient() and "Cmd+C" or "Ctrl+C"
    F.help:SetText(("Your settings, roll history, Luck MMR, tracked items, and %s's specs and rolls. The code is selected: press %s to copy it, then keep it somewhere safe or paste it with /fw import on another computer.")
        :format(UnitName("player") or "this character", copyKey))
    F.eb:SetText(code)
    F.eb:SetScript("OnTextChanged", function(self, user) if user then self:SetText(code); self:HighlightText() end end)
    F.info:SetText(("|cff888888%s characters|r"):format(#code))
    F.optAccount:Hide(); F.optChar:Hide()
    F.secondary:Hide()
    F.primary.t:SetText("Done")
    F.primary:SetScript("OnClick", function() F:Hide() end)
    F:Show()
    F.eb:SetFocus(); F.eb:HighlightText()
end

function B:OpenImport()
    if not F then build() end
    F.mode = "import"
    F.title:SetText((ns.Theme.AC() .. "Forgewise|r  import"))
    local pasteKey = IsMacClient and IsMacClient() and "Cmd+V" or "Ctrl+V"
    F.help:SetText(("Paste a code from /fw export (%s), then choose what to restore. Screen positions stay as they are here. /fw import undo reverses it.")
        :format(pasteKey))
    F.eb:SetScript("OnTextChanged", function() B:CheckImport() end)
    F.eb:SetText("")
    F.info:SetText("")
    F.optAccount:Hide(); F.optChar:Hide()
    F.secondary:Show()
    F.secondary.t:SetText("Cancel")
    F.secondary:SetScript("OnClick", function() F:Hide() end)
    F.primary.t:SetText("Import")
    F.primary:SetScript("OnClick", function() B:DoImport() end)
    F:Show()
    F.eb:SetFocus()
end

function B:CheckImport()
    local code = F.eb:GetText()
    F.pending = nil
    if code == "" then F.info:SetText(""); F.optAccount:Hide(); F.optChar:Hide(); return end
    local data, err = decode(code)
    if not data then
        F.info:SetText("|cffe05555" .. err .. "|r"); F.optAccount:Hide(); F.optChar:Hide(); return
    end
    F.pending = data
    local okD, lines = pcall(B.Describe, B, data)
    F.info:SetText(okD and table.concat(lines, "\n") or "Code read OK.")
    local same = data.charName == UnitName("player")
    F.optAccount:Show(); F.optAccount:Set(true, true)
    F.optChar:Show()
    F.optChar:Set(same, same)
    F.optChar.t:SetText(same and ("This character's specs and roll history (" .. tostring(data.charName) .. ")")
        or ("Character data is from |cffffffff" .. tostring(data.charName) .. "|r: log in as them to restore it"))
end

function B:DoImport()
    local data = F.pending
    if not data then F.info:SetText("|cffe05555Paste a code first.|r"); return end
    local ok, applied = pcall(B.Apply, B, data, F.optAccount.on, F.optChar.on and F.optChar.enabled)
    if not ok then F.info:SetText("|cffe05555The code's data couldn't be applied. Nothing was changed.|r"); B:Undo(); return end
    if #applied == 0 then F.info:SetText("|cffe05555Nothing selected to import.|r"); return end
    F:Hide()
    ns:Print("Imported " .. table.concat(applied, " and ") .. (". " .. ns.Theme.AC() .. "/fw import undo|r reverses it. A /reload refreshes every window."))
end
