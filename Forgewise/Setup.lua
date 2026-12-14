-- Forgewise: first-run setup
--
-- One page per feature area. Every option starts at the recommended setting
-- (checked = on). Hovering or clicking an option shows a live example of what it
-- does plus a description; the welcome page can turn those previews off.
-- "Skip setup" keeps everything at the recommended defaults.
--
--   /fw setup   run it again        /fw specs   just the spec picker
local _, ns = ...
local S = {}
ns.Setup = S

local A = ns.Theme.A
local Th = ns.Theme
local W_FULL, W_SLIM, H = 790, 420, 500
local PREVIEW_W, PREVIEW_H = 340, 210

local function txt(parent, size, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(STANDARD_TEXT_FONT, size or 12, "")
    fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
    fs:SetTextColor(0.9, 0.9, 0.9)
    return fs
end

local function box(parent, bg, border)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    bg = bg or { 0.06, 0.06, 0.075, 0.97 }
    f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    border = border or { 0.25, 0.25, 0.3, 1 }
    f:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
    return f
end

local function button(parent, label, w, primary)
    return Th:Button(parent, label, w, primary and "primary" or "button", 26)
end

---------------------------------------------------------------------------
-- Preview drawing kit: small mock-ups in the addon's real style
---------------------------------------------------------------------------
local P = {} -- [key] = function(canvas) builds and returns a frame
local draft, draftSpecs -- working copy of choices (declared early so previews can read it)

local function mockTooltip(parent, x, y, w, lines)
    local t = box(parent, { 0.03, 0.03, 0.09, 0.96 }, { 0.55, 0.55, 0.6, 1 })
    t:SetPoint("TOPLEFT", x, y); t:SetWidth(w)
    local yy = -8
    t.lines = {}
    for i, l in ipairs(lines) do
        local left = txt(t, l.size or 11); left:SetPoint("TOPLEFT", 8, yy); left:SetText(l[1] or "")
        if l.c then left:SetTextColor(l.c[1], l.c[2], l.c[3]) end
        local right
        if l[2] then
            right = txt(t, l.size or 11); right:SetPoint("TOPRIGHT", -8, yy); right:SetJustifyH("RIGHT"); right:SetText(l[2])
        end
        -- a holder frame per line so a glow can wrap just that line
        local holder = CreateFrame("Frame", nil, t)
        holder:SetPoint("TOPLEFT", 4, yy + 2); holder:SetPoint("TOPRIGHT", -4, yy + 2); holder:SetHeight((l.size or 11) + 4)
        t.lines[i] = holder
        yy = yy - ((l.size or 11) + 4)
    end
    t:SetHeight(-yy + 6)
    return t
end

local function mockList(parent, x, y, w, rows, title)
    local f = box(parent, { 0.09, 0.08, 0.07, 1 }, { 0.4, 0.35, 0.25, 1 })
    f:SetPoint("TOPLEFT", x, y); f:SetWidth(w)
    local yy = -6
    if title then
        local t = txt(f, 11); t:SetPoint("TOPLEFT", 8, yy); t:SetText(title); t:SetTextColor(1, 0.82, 0)
        yy = yy - 18
    end
    f.rows = {}
    for i, r in ipairs(rows) do
        local row = CreateFrame("Frame", nil, f)
        row:SetPoint("TOPLEFT", 4, yy); row:SetPoint("TOPRIGHT", -4, yy); row:SetHeight(18)
        local icon = row:CreateTexture(nil, "ARTWORK"); icon:SetSize(14, 14); icon:SetPoint("LEFT", 3, 0)
        icon:SetTexture(r.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local t = txt(row, 11); t:SetPoint("LEFT", 22, 0); t:SetJustifyV("MIDDLE"); t:SetText(r[1])
        if r.c then t:SetTextColor(r.c[1], r.c[2], r.c[3]) end
        if r[2] then
            local rt = txt(row, 10); rt:SetPoint("RIGHT", -4, 0); rt:SetJustifyH("RIGHT"); rt:SetJustifyV("MIDDLE"); rt:SetText(r[2])
        end
        if r.glow then ns:ShowGlow(row, r.glow, 1) end
        f.rows[i] = row
        yy = yy - 20
    end
    f:SetHeight(-yy + 4)
    return f
end

local function caption(parent, s, y)
    local c = txt(parent, 10); c:SetPoint("BOTTOMLEFT", 6, y or 4); c:SetPoint("BOTTOMRIGHT", -6, y or 4)
    c:SetTextColor(0.6, 0.6, 0.65); c:SetText(s)
    return c
end

local ORANGE, YELLOW, GREEN, GREY = { 1, 0.5, 0.25 }, { 1, 1, 0 }, { 0.25, 0.75, 0.25 }, { 0.6, 0.6, 0.6 }

-- Profession recipe list with both highlight colors and a small key.
local function profWindow(f, focus)
    local rows = {
        { "Bolt of Silk Cloth", "|cff33a0ffAddon pick|r", c = ORANGE, glow = ns.GLOW_PICK, icon = 4305 },
        { "Azure Silk Hood", "|cffbb73ffGuide|r", c = ORANGE, glow = ns.GLOW_PURPLE, icon = 7048 },
        { "Green Silk Pack", c = YELLOW, icon = 5765 }, { "Spider Belt", c = YELLOW, icon = 4328 },
        { "Silk Headband", c = GREEN, icon = 7050 },
    }
    for _, r in ipairs(rows) do
        local tex = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(r.icon)
        r.icon = tex or "Interface\\Icons\\Trade_Tailoring"
    end
    local list = mockList(f, 10, -10, 210, rows, "Tailoring  (180/225)")
    -- key
    local key = CreateFrame("Frame", nil, f); key:SetPoint("TOPLEFT", 232, -14); key:SetSize(104, 150)
    local entries = {
        { ns.GLOW_PICK, "Addon pick", "cheapest skill point at AH prices", "pick" },
        { ns.GLOW_PURPLE, "Route", "the route's step for your skill", "guide" },
    }
    for i, e in ipairs(entries) do
        local y = -(i - 1) * 58
        local sw = key:CreateTexture(nil, "ARTWORK"); sw:SetSize(10, 10); sw:SetPoint("TOPLEFT", 0, y - 2)
        sw:SetColorTexture(e[1][1], e[1][2], e[1][3], 1)
        local l = txt(key, 11); l:SetPoint("TOPLEFT", 15, y); l:SetText(e[2]); l:SetTextColor(e[1][1], e[1][2], e[1][3])
        local d = txt(key, 10); d:SetPoint("TOPLEFT", 15, y - 14); d:SetWidth(90); d:SetText(e[3])
        d:SetTextColor(focus == e[4] and 0.9 or 0.6, focus == e[4] and 0.9 or 0.6, focus == e[4] and 0.92 or 0.65)
    end
    return list
end

local function picksPanel(f, x)
    local p = box(f, { 0.06, 0.06, 0.075, 0.97 }, { A[1], A[2], A[3], 0.8 })
    p:SetPoint("TOPLEFT", x or 216, -10); p:SetSize(116, 150)
    local t = txt(p, 10); t:SetPoint("TOPLEFT", 6, -6); t:SetText((ns.Theme.AC() .. "Forgewise|r")); t:SetWidth(104)
    -- tabs: Next (selected) | Profit | Upgrades
    for i, name in ipairs({ "Next", "Profit", "Upgr." }) do
        local tb = box(p, i == 1 and { A[1] * 0.35, A[2] * 0.35, A[3] * 0.35, 1 } or { 0.12, 0.12, 0.14, 1 }, i == 1 and { A[1], A[2], A[3], 1 } or nil)
        tb:SetSize(34, 13); tb:SetPoint("TOPLEFT", 6 + (i - 1) * 36, -22)
        local tt = txt(tb, 8); tt:SetPoint("CENTER"); tt:SetJustifyH("CENTER"); tt:SetText(name)
    end
    local lines = {
        { "|cffbb73ffRoute|r", "Azure Silk Hood", "skill 165-180" },
        { "|cff33a0ffAddon pick|r", "Bolt of Silk Cloth", "costs 4s/pt" },
    }
    local yy = -42
    for _, l in ipairs(lines) do
        local h = txt(p, 9); h:SetPoint("TOPLEFT", 6, yy); h:SetText(l[1])
        local v = txt(p, 9); v:SetPoint("TOPLEFT", 6, yy - 11); v:SetWidth(104); v:SetText(l[2])
        local d = txt(p, 8); d:SetPoint("TOPLEFT", 6, yy - 22); d:SetWidth(104); d:SetText("|cff999999" .. l[3] .. "|r")
        yy = yy - 46
    end
    return p
end

P.showPanel = function(f)
    mockList(f, 10, -10, 210, {
        { "Bolt of Silk Cloth", c = ORANGE }, { "Azure Silk Hood", c = ORANGE }, { "Green Silk Pack", c = YELLOW },
        { "Spider Belt", c = YELLOW }, { "Silk Headband", c = GREEN },
    }, "Tailoring  (180/225)")
    ns:ShowGlow(picksPanel(f), ns.GLOW_GOLD, 2)
    caption(f, "A small panel beside the profession window: your next step first; Profit and Upgrades on their own tabs.")
end
P.highlight = function(f)
    profWindow(f)
    caption(f, "Recommended recipes glow in the profession window's recipe list.")
end
P.ourPicks = function(f)
    profWindow(f, "pick")
    caption(f, "Priced from Auctionator: the craft with the lowest cost per skill point.")
end
P.pickUseful = function(f)
    mockList(f, 10, -10, 320, {
        { "Bolt of Mageweave", "|cff999999used in other recipes|r", glow = ns.GLOW_PICK },
        { "Heavy Silk Bandage", "|cff999999consumable|r" },
        { "Spider Belt", "|cffff9050gear: slow to sell|r", c = GREY },
    }, "Addon pick candidates")
    caption(f, "Commonly used crafts are picked first; slow-selling gear only as a last resort.")
end
P.pickDisenchant = function(f)
    mockList(f, 10, -10, 320, {
        { "Spider Belt", "|cff999999craft & disenchant (~1g 40s mats)|r", glow = ns.GLOW_PICK },
        { "Black Mageweave Robe", "|cffff9050gear: slow to sell|r", c = GREY },
    }, "Tailoring + Enchanting")
    mockList(f, 10, -92, 320, {
        { "Spider Belt", "|cff40ff40+35s|r  ·  then disenchant" },
    }, "Profit")
    caption(f, "Gear you can disenchant is valued at its enchanting mats when that's worth more than selling it.")
end
P.guides = function(f)
    profWindow(f, "guide")
    caption(f, "The leveling route's step glows purple. The blue Addon pick stays separate.")
end
P.trainerHighlight = function(f)
    -- The trainer window as it looks in WoW Forever, scaled down to fit.
    local W = 330
    local win = box(f, { 0.07, 0.06, 0.055, 1 }, { 0.42, 0.36, 0.30, 1 })
    local SC = 0.55
    win:SetScale(SC)
    win:SetPoint("TOPLEFT", 8 / SC, -4 / SC)
    win:SetSize(W, 306)
    local function icon(parent, itemID, size)
        local t = parent:CreateTexture(nil, "ARTWORK"); t:SetSize(size, size)
        local tex = itemID and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)
        t:SetTexture(tex or "Interface\\Icons\\Trade_Tailoring")
        return t
    end
    local function silver(parent, amount, right)
        local c = parent:CreateTexture(nil, "ARTWORK"); c:SetSize(14, 14); c:SetPoint("RIGHT", right, 0)
        c:SetTexture("Interface\\MoneyFrame\\UI-SilverIcon")
        local n = txt(parent, 15); n:SetPoint("RIGHT", c, "LEFT", -1, 0); n:SetJustifyH("RIGHT"); n:SetJustifyV("MIDDLE"); n:SetText(amount)
    end

    -- header: round portrait, NPC name, close button
    local portrait = win:CreateTexture(nil, "OVERLAY"); portrait:SetSize(62, 62); portrait:SetPoint("TOPLEFT", -10, 10)
    portrait:SetTexture("Interface\\Icons\\Trade_Tailoring")
    if portrait.SetMask then pcall(portrait.SetMask, portrait, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
    local ring = box(win, { 0, 0, 0, 0 }, { 0.55, 0.45, 0.32, 1 }); ring:SetAllPoints(portrait); ring:SetFrameLevel(win:GetFrameLevel() + 2)
    local name = txt(win, 15); name:SetPoint("TOP", 20, -10); name:SetJustifyH("CENTER"); name:SetText("|cffffd100Georgio Bolero|r")
    local close = box(win, { 0.55, 0.1, 0.06, 1 }, { 0.75, 0.6, 0.35, 1 }); close:SetSize(22, 22); close:SetPoint("TOPRIGHT", -6, -5)
    local cx = txt(close, 15); cx:SetPoint("CENTER", 1, 0); cx:SetJustifyH("CENTER"); cx:SetText("|cffffd100X|r")

    -- skill bar + Settings
    local bar = box(win, { 0.05, 0.05, 0.12, 1 }, { 0.45, 0.45, 0.5, 1 }); bar:SetSize(140, 18); bar:SetPoint("TOPLEFT", 66, -40)
    local fill = bar:CreateTexture(nil, "ARTWORK"); fill:SetPoint("TOPLEFT", 1, -1); fill:SetSize(138 * 180 / 225, 16)
    fill:SetColorTexture(0.1, 0.25, 0.75, 1)
    local bt = txt(bar, 12); bt:SetPoint("CENTER"); bt:SetJustifyH("CENTER"); bt:SetText("180/225")
    local sb = box(win, { 0.14, 0.14, 0.15, 1 }, { 0.45, 0.45, 0.5, 1 }); sb:SetSize(108, 20); sb:SetPoint("TOPRIGHT", -14, -39)
    local st = txt(sb, 13); st:SetPoint("CENTER"); st:SetJustifyH("CENTER"); st:SetText("|cffffd100Settings  >|r")

    -- selected service
    local sel = box(win, { 0.06, 0.05, 0.05, 1 }, { 0.38, 0.2, 0.15, 1 }); sel:SetPoint("TOPLEFT", 8, -66); sel:SetSize(W - 16, 48)
    local si = icon(sel, nil, 38); si:SetPoint("LEFT", 5, 0)
    local sn = txt(sel, 14); sn:SetPoint("TOPLEFT", 50, -6); sn:SetText("|cffffd100Expert Tailoring|r")
    local sk = txt(sel, 12); sk:SetPoint("TOPLEFT", 50, -27); sk:SetText("Already known")

    -- service list: two-line rows, gold names, cost on the right
    local rows = {
        { "Bolt of Mageweave", 4339, "165", false, "18", ns.GLOW_GOLD },
        { "Black Mageweave Vest", 9998, "165", false, "27", ns.GLOW_PICK },
        { "Cindercloth Robe", 10042, "190", true, "45" },
    }
    for i, r in ipairs(rows) do
        local row = box(win, { 0.22, 0.10, 0.07, 1 }, { 0.32, 0.17, 0.11, 1 })
        row:SetPoint("TOPLEFT", 8, -120 - (i - 1) * 46); row:SetSize(W - 30, 42)
        local ic = icon(row, r[2], 34); ic:SetPoint("LEFT", 5, 0)
        local rn = txt(row, 14); rn:SetPoint("TOPLEFT", 46, -5); rn:SetText("|cffffd100" .. r[1] .. "|r")
        local rq = txt(row, 12); rq:SetPoint("TOPLEFT", 46, -24)
        rq:SetText("Requires: Tailoring (" .. (r[4] and ("|cffe03030" .. r[3] .. "|r") or r[3]) .. ")")
        silver(row, r[5], -6)
        if r[6] then ns:ShowGlow(row, r[6], 1) end
    end
    -- scrollbar
    local track = box(win, { 0.03, 0.03, 0.03, 1 }, { 0.25, 0.22, 0.2, 1 }); track:SetSize(10, 134); track:SetPoint("TOPRIGHT", -8, -122)

    -- money + Train
    local money = box(win, { 0.05, 0.05, 0.05, 1 }, { 0.35, 0.3, 0.25, 1 }); money:SetSize(140, 22); money:SetPoint("BOTTOMLEFT", 8, 8)
    local mt = txt(money, 13); mt:SetPoint("CENTER"); mt:SetJustifyH("CENTER")
    mt:SetText("67|TInterface\\MoneyFrame\\UI-GoldIcon:0|t 94|TInterface\\MoneyFrame\\UI-SilverIcon:0|t 89|TInterface\\MoneyFrame\\UI-CopperIcon:0|t")
    local train = box(win, { 0.45, 0.07, 0.05, 1 }, { 0.6, 0.4, 0.3, 1 }); train:SetSize(120, 24); train:SetPoint("BOTTOMRIGHT", -8, 7)
    local tt = txt(train, 14); tt:SetPoint("CENTER"); tt:SetJustifyH("CENTER"); tt:SetText("|cffffd100Train|r")

    -- the addon's hint bar under the window (as in game)
    local hint = box(win, { 0.10, 0.11, 0.14, 0.97 }, { 0.3, 0.32, 0.38, 1 })
    hint:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 4, -4); hint:SetSize(W - 8, 52)
    local h1 = txt(hint, 12); h1:SetPoint("TOPLEFT", 8, -6); h1:SetWidth(W - 24)
    h1:SetText("|cff" .. ns.PICK_HEX .. "Addon pick:|r Black Mageweave Vest |cff888888(27s · cheapest skill point)|r")
    local h2 = txt(hint, 12); h2:SetPoint("TOPLEFT", 8, -21); h2:SetText("|cffffc74dAlways train:|r Bolt of Mageweave")
    local h3 = txt(hint, 12); h3:SetPoint("TOPLEFT", 8, -36)
    h3:SetText("|cff" .. ((ns.Guides and ns.Guides.HEX) or "bb73ff") .. "Route 180-190:|r Orange Mageweave Shirt |cff888888(already known)|r")

    -- color key beside the scaled-down window
    local key = CreateFrame("Frame", nil, f); key:SetPoint("TOPLEFT", 214, -14); key:SetSize(120, 180)
    local entries = {
        { ns.GLOW_PICK, "Addon pick", "best skill-up to learn here" },
        { ns.GLOW_GOLD, "Always train", "staples like bolts and smelts" },
        { ns.GLOW_PURPLE, "Guide", "Route step (in the hint bar)" },
    }
    for i, e in ipairs(entries) do
        local y = -(i - 1) * 50
        local sw = key:CreateTexture(nil, "ARTWORK"); sw:SetSize(10, 10); sw:SetPoint("TOPLEFT", 0, y - 2)
        sw:SetColorTexture(e[1][1], e[1][2], e[1][3], 1)
        local l = txt(key, 11); l:SetPoint("TOPLEFT", 16, y); l:SetText(e[2]); l:SetTextColor(e[1][1], e[1][2], e[1][3])
        local d = txt(key, 10); d:SetPoint("TOPLEFT", 16, y - 14); d:SetWidth(104); d:SetText(e[3]); d:SetTextColor(0.65, 0.65, 0.7)
    end
    local note = txt(key, 10); note:SetPoint("TOPLEFT", 0, -154); note:SetWidth(120); note:SetTextColor(0.55, 0.55, 0.6)
    note:SetText("Nothing glows if you already know the best option.")
end
P.includeLearnable = function(f)
    -- the full recipe list (/fw), Skill Up tab, with its Learn column
    local w = box(f, { 0.055, 0.055, 0.065, 0.98 }, { A[1], A[2], A[3], 0.8 })
    w:SetPoint("TOPLEFT", 6, -4); w:SetSize(328, 178)
    local t = txt(w, 12); t:SetPoint("TOPLEFT", 8, -7); t:SetText((ns.Theme.AC() .. "Forgewise|r"))
    local tabs = { "Profit", "Skill Up", "Upgrades" }
    for i, n in ipairs(tabs) do
        local tb = txt(w, 11); tb:SetPoint("TOPLEFT", 8 + (i - 1) * 64, -26)
        tb:SetText(i == 2 and ((ns.Theme.AC()) .. n .. "|r") or ("|cff888888" .. n .. "|r"))
    end
    local ul = w:CreateTexture(nil, "ARTWORK"); ul:SetColorTexture(A[1], A[2], A[3], 1); ul:SetPoint("TOPLEFT", 72, -40); ul:SetSize(48, 2)
    local cols = { { "Recipe", 8 }, { "pt/craft", 150 }, { "cost/pt", 200 }, { "Learn", 262 } }
    for _, c in ipairs(cols) do
        local h = txt(w, 10); h:SetPoint("TOPLEFT", c[2], -48); h:SetText("|cff999999" .. c[1] .. "|r")
    end
    local rows = {
        { "Azure Silk Gloves", "1.00", "9s", "|cffffd100vendor 1g 50s|r", ns.GLOW_PICK },
        { "Spider Silk Slippers", "1.00", "11s", "|cffffd100AH 4g 10s|r" },
        { "Bolt of Silk Cloth", "1.00", "12s", "|cff888888known|r" },
        { "Crimson Silk Belt", "0.75", "15s", "|cffffd100trainer 45s|r" },
        { "Green Silk Pack", "0.75", "21s", "|cff888888known|r" },
    }
    for i, r in ipairs(rows) do
        local row = CreateFrame("Frame", nil, w); row:SetPoint("TOPLEFT", 4, -62 - (i - 1) * 22); row:SetSize(320, 20)
        for k, c in ipairs(cols) do
            local cell = txt(row, 10); cell:SetPoint("LEFT", c[2] - 4, 0); cell:SetJustifyV("MIDDLE"); cell:SetText(r[k])
        end
        if r[5] then ns:ShowGlow(row, r[5], 1) end
    end
    caption(f, "")
end
P.deTab = function(f)
    local list = mockList(f, 10, -10, 320, {
        { "Glimmering Shield", "buy 1g 10s · DE 2g 05s", c = { 0.12, 1, 0 } },
        { "Twilight Cowl", "buy 85s · DE 1g 40s", c = { 0.12, 1, 0 } },
        { "Feral Bindings", "buy 2g 90s · DE 3g 10s", c = { 0, 0.44, 0.87 } },
    }, "Disenchant  ·  most profitable first")
    local tabs = { "Buy", "Sell", "Auctions", "Disenchant" }
    for i, n in ipairs(tabs) do
        local t = box(f, { 0.1, 0.1, 0.12, 1 }, i == 4 and { A[1], A[2], A[3], 1 } or nil)
        t:SetSize(74, 20); t:SetPoint("TOPLEFT", list, "BOTTOMLEFT", (i - 1) * 78, -4)
        local s = txt(t, 10); s:SetPoint("CENTER"); s:SetText(i == 4 and ((ns.Theme.AC()) .. n .. "|r") or n)
    end
    caption(f, "A tab at the bottom of the Auction House that finds gear worth more disenchanted.")
end
P.tooltipDE = function(f)
    mockTooltip(f, 40, -12, 260, {
        { "Glimmering Shield", c = { 0.12, 1, 0 }, size = 12 }, { "Shield", "Armor 535" }, { "+5 Stamina" },
        { "Auctionator", "1g 05s", c = { 0.4, 0.8, 1 } }, { (ns.Theme.AC() .. "Disenchant|r"), (ns.Theme.AC() .. "1g 62s|r") },
    })
    caption(f, "Expected disenchant value, right under Auctionator's price.")
end
P.tooltipRoles = function(f)
    local t = mockTooltip(f, 40, -8, 260, {
        { "Robe of the Void", c = { 0, 0.44, 0.87 }, size = 12 }, { "Chest", "Cloth" }, { "+14 Intellect" },
        { "Equip: +22 Shadow spell damage", c = { 0.12, 1, 0 } }, { " " },
        { (ns.Theme.AC() .. "Forgewise|r") }, { "  |cffffd100*|r Shadow |cff888888DPS|r", "|cff40ff40+6.2%|r |cff888888Shadow Dmg, Int|r" },
        { "  Holy |cff888888Heal|r", "|cffff5050-2.1%|r" },
    })
    caption(f, "How much better or worse each piece is for the specs you play (* = current spec).")
    return t
end
P.upgradeGlow = function(f)
    local t = P.tooltipRoles(f)
    ns:ShowGlow(t.lines[7], ns.GLOW_GREEN, 1)
end
local function meter(f, title)
    local m = box(f, { 0.05, 0.05, 0.06, 0.95 }, { 0.3, 0.3, 0.35, 1 })
    m:SetPoint("TOPLEFT", 30, -10); m:SetSize(280, 140)
    local t = txt(m, 11); t:SetPoint("TOPLEFT", 8, -6); t:SetText((ns.Theme.AC()) .. (title or "You vs group") .. "|r")
    local data = { { "Ana", 0.78, { 0.25, 0.78, 0.92 } }, { "Bob", 0.62, { 0.78, 0.61, 0.43 } },
        { "Huge (you)", 0.31, { 1, 1, 1 } }, { "Zed", 0.18, { 0.96, 0.55, 0.73 } } }
    for i, d in ipairs(data) do
        local y = -26 - (i - 1) * 26
        local bar = m:CreateTexture(nil, "ARTWORK")
        bar:SetPoint("TOPLEFT", 6, y); bar:SetSize(268 * d[2], 22)
        local col = d[2] >= 0.5 and { 0.3, 0.7, 0.35 } or { 0.75, 0.3, 0.3 }
        bar:SetColorTexture(col[1], col[2], col[3], 0.55)
        local n = txt(m, 11); n:SetPoint("TOPLEFT", 12, y - 5); n:SetText(i .. ". " .. d[1]); n:SetTextColor(d[3][1], d[3][2], d[3][3])
        local v = txt(m, 11); v:SetPoint("TOPRIGHT", -10, y - 5); v:SetJustifyH("RIGHT"); v:SetText(math.floor(d[2] * 100) .. "%")
    end
    return m
end
P.rolls = function(f)
    meter(f)
    caption(f, "A damage-meter style window showing how lucky your group's rolls have been. /luck to open.")
end
P.luckAutoShow = function(f)
    meter(f)
    caption(f, "Off by default. When on, the meter opens by itself the first time your group rolls on loot.")
end
local function toast(f, title, detail, color)
    local t = box(f, { 0.05, 0.05, 0.06, 0.97 }, { color[1], color[2], color[3], 0.9 })
    t:SetPoint("TOP", 0, -30); t:SetSize(300, 58)
    local ic = t:CreateTexture(nil, "ARTWORK"); ic:SetSize(38, 38); ic:SetPoint("LEFT", 10, 0)
    ic:SetTexture("Interface\\Icons\\INV_Misc_Dice_01")
    local a = txt(t, 13); a:SetPoint("TOPLEFT", 56, -10); a:SetText(title); a:SetTextColor(color[1], color[2], color[3])
    local b = txt(t, 10); b:SetPoint("TOPLEFT", 56, -30); b:SetWidth(236); b:SetText(detail)
    ns:ShowGlow(t, color, 2)
    return t
end
local function tryButton(f, label, fn)
    local b = button(f, label, 110)
    b:SetPoint("TOP", 0, -100)
    b:SetScript("OnClick", fn)
end
P.streakPopups = function(f)
    toast(f, "Hot streak!", "3 contested loot rolls won in a row · 1.6% chance", { 0.35, 1, 0.45 })
    tryButton(f, "Show it for real", function()
        if ns.Streaks then ns.Streaks:Notify("Hot streak!", "3 contested loot rolls won in a row · 1.6% chance", { 0.35, 1, 0.45 }, nil, "lucky") end
    end)
    caption(f, "A popup when you hit an unusually lucky or unlucky run of rolls.")
end
P.streakSound = function(f)
    toast(f, "Cursed...", "5 contested Need rolls lost in a row · 3% chance", { 0.9, 0.35, 0.35 })
    local b1 = button(f, "Play lucky sound", 130); b1:SetPoint("TOP", -70, -100)
    local DIR = (ns.PATH or "Interface\\AddOns\\Forgewise\\") .. "Sounds\\"
    b1:SetScript("OnClick", function() pcall(PlaySoundFile, DIR .. "streak_lucky.ogg", "Master") end)
    local b2 = button(f, "Play unlucky sound", 130); b2:SetPoint("TOP", 70, -100)
    b2:SetScript("OnClick", function() pcall(PlaySoundFile, DIR .. "streak_unlucky.ogg", "Master") end)
    caption(f, "A brass fanfare when lucky, a heavy \"dun, dun, DUNNN\" when not.")
end
P.watchAlerts = function(f)
    toast(f, "Tracked item dropped!", "[Cape of the Brotherhood] is up for rolls", { 1, 0.78, 0.3 })
    tryButton(f, "Show it for real", function()
        if ns.Streaks then ns.Streaks:Notify("Tracked item dropped!", "[Cape of the Brotherhood] is up for rolls", { 1, 0.78, 0.3 }, nil, "lucky") end
    end)
    caption(f, "Star an item in the meter's search; you get this alert whenever it drops.")
end
local function playerTip(f, lines)
    local base = {
        { "Bob Stalagg", c = { 0.78, 0.61, 0.43 }, size = 12 }, { "<Thunder Brew>", c = { 0.25, 1, 0.25 } },
        { "Level 60 Human Warrior" },
    }
    for _, l in ipairs(lines) do base[#base + 1] = l end
    return mockTooltip(f, 50, -14, 240, base)
end
local function dropWindow(f, focus)
    local w = box(f, { 0.05, 0.05, 0.06, 0.96 }, { A[1], A[2], A[3], 0.7 })
    w:SetPoint("TOPLEFT", 40, -4); w:SetSize(260, 198)
    local t = txt(w, 12); t:SetPoint("TOPLEFT", 8, -6); t:SetText("Defias Pillager")
    local st = txt(w, 9); st:SetPoint("TOPLEFT", 8, -21); st:SetText(("|cff999999Level 14-15  ·  " .. ns.Theme.AC() .. "classic + 37 Forever kills|r"))
    local labels = { { "AH value", "12c", "dropShowAH" }, { "Vendor value", "60c", "dropShowVendor" }, { "Per kill", "64c", "dropShowEV" } }
    for i, l in ipairs(labels) do
        local b = box(w, { 0.1, 0.1, 0.12, 1 }, focus == l[3] and { A[1], A[2], A[3], 1 } or { 0.2, 0.2, 0.25, 1 })
        b:SetSize(78, 28); b:SetPoint("TOPLEFT", 8 + (i - 1) * 83, -34)
        local a = txt(b, 8); a:SetPoint("TOP", 0, -3); a:SetJustifyH("CENTER"); a:SetText("|cff999999" .. l[1] .. "|r")
        local v = txt(b, 11); v:SetPoint("BOTTOM", 0, 3); v:SetJustifyH("CENTER"); v:SetText(l[2])
        if focus == l[3] then ns:ShowGlow(b, ns.GLOW_GOLD, 1) end
    end
    local tabs = { { "Drops", nil }, { "Quest", "dropQuestTab" }, { "One-time", "dropOneTimeTab" }, { "Lifetime", "lifetimeLoot" } }
    for i, tb in ipairs(tabs) do
        local x = txt(w, 10); x:SetPoint("TOPLEFT", 12 + (i - 1) * 62, -68)
        x:SetText((i == 1 or focus == tb[2]) and ("|cffffe7a8" .. tb[1] .. "|r") or ("|cff888888" .. tb[1] .. "|r"))
        if focus == tb[2] and tb[2] then
            local u = w:CreateTexture(nil, "ARTWORK"); u:SetColorTexture(A[1], A[2], A[3], 1)
            u:SetPoint("TOPLEFT", x, "BOTTOMLEFT", 0, -2); u:SetSize(44, 2)
        end
    end
    local rows
    if focus == "dropQuestTab" then rows = { { "Red Leather Bandana", "80%", "", { 1, 1, 1 } } }
    elseif focus == "dropOneTimeTab" then rows = { { "Gold Pickup Schedule", "2.0%", "", { 1, 1, 1 } } }
    elseif focus == "dropSessionTab" then rows = { { "Defias Pillager", "12x", "5g 40s", { 0.9, 0.9, 0.9 } }, { "Defias Looter", "8x", "3g 05s", { 0.9, 0.9, 0.9 } } }
    else rows = {
        { "Blue Leather Bag", "0.1%", "8s 75c", { 1, 1, 1 }, "" },
        { "Red Defias Mask", "2.0%", "81c", { 1, 1, 1 }, focus == "dropHighlight" and "|cff40ff40^|r" or "" },
        { "Linen Cloth", "38%", "13c", { 1, 1, 1 }, focus == "dropHighlight" and "|cff33a0ffR|r" or "" },
        { "Lesser Healing Potion", "1.4%", "25c", { 1, 1, 1 }, focus == "dropHighlight" and "|cffffd100*|r" or "" },
    } end
    for i, r in ipairs(rows) do
        local y = -86 - (i - 1) * 18
        local m = txt(w, 10); m:SetPoint("TOPLEFT", 8, y); m:SetText(r[5] or "")
        local n = txt(w, 10); n:SetPoint("TOPLEFT", 20, y); n:SetText(r[1]); n:SetTextColor(r[4][1], r[4][2], r[4][3])
        local c = txt(w, 10); c:SetPoint("TOPRIGHT", -58, y); c:SetJustifyH("RIGHT"); c:SetText(r[2])
        local v = txt(w, 9); v:SetPoint("TOPRIGHT", -8, y); v:SetJustifyH("RIGHT"); v:SetText(r[3])
    end
    if focus == "dropSessionTab" then
        local s2 = txt(w, 9); s2:SetPoint("TOPLEFT", 8, -158); s2:SetText("|cff999999Session: 8g 45s  ·  12g 60s/hour  ·  20 kills|r")
    end
    return w
end
P.dropLookup = function(f) dropWindow(f) end
P.dropShowAH = function(f) dropWindow(f, "dropShowAH") end
P.dropShowVendor = function(f) dropWindow(f, "dropShowVendor") end
P.dropShowEV = function(f) dropWindow(f, "dropShowEV") end
P.dropQuestTab = function(f) dropWindow(f, "dropQuestTab") end
P.dropOneTimeTab = function(f) dropWindow(f, "dropOneTimeTab") end
P.dropSessionTab = function(f) dropWindow(f, "dropSessionTab") end
P.dropHighlight = function(f) dropWindow(f, "dropHighlight") end
local function targetMock(f, attached)
    local tf = box(f, { 0.12, 0.1, 0.08, 1 }, { 0.5, 0.42, 0.3, 1 })
    tf:SetSize(170, 52); tf:SetPoint("TOPLEFT", 80, -60)
    local pn = txt(tf, 12); pn:SetPoint("TOPLEFT", 10, -8); pn:SetText("|cffffd100Defias Pillager|r")
    local hp = tf:CreateTexture(nil, "ARTWORK"); hp:SetColorTexture(0.1, 0.7, 0.1, 1); hp:SetPoint("TOPLEFT", 10, -28); hp:SetSize(150, 8)
    local b = box(f, { 0.05, 0.05, 0.06, 0.9 }, { A[1], A[2], A[3], 0.9 })
    b:SetSize(26, 26)
    if attached then b:SetPoint("BOTTOMRIGHT", tf, "TOPRIGHT", -20, -6) else b:SetPoint("TOPLEFT", 20, -150) end
    local ic = b:CreateTexture(nil, "ARTWORK"); ic:SetPoint("TOPLEFT", 2, -2); ic:SetPoint("BOTTOMRIGHT", -2, 2)
    ic:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    ns:ShowGlow(b, ns.GLOW_GOLD, 2)
end
P.dropButton = function(f) targetMock(f, true); caption(f, "Click: your target's drops. Right-click: find which mobs drop an item.") end
P.dropButtonAttach = function(f) targetMock(f, draft and draft.dropButtonAttach ~= false); caption(f, "On the target frame, or anywhere you drag it.") end
P.dropTooltip = function(f)
    mockTooltip(f, 50, -20, 250, {
        { "Defias Pillager", c = { 1, 0.82, 0 }, size = 12 }, { "Level 15 Humanoid" },
        { (ns.Theme.AC() .. "Loot|r"), "64c/kill  ·  2s 10c/min  |cffd9cc73average|r" },
    })
    caption(f, "Rated against typical mobs of the same level.")
end
P.dropShare = function(f)
    local you = box(f, { 0.1, 0.1, 0.12, 1 }, { A[1], A[2], A[3], 1 }); you:SetSize(90, 40); you:SetPoint("TOPLEFT", 30, -50)
    local yt = txt(you, 11); yt:SetPoint("CENTER"); yt:SetJustifyH("CENTER"); yt:SetText("Your kills")
    for i, n in ipairs({ "Party", "Guild" }) do
        local b = box(f, { 0.1, 0.1, 0.12, 1 }); b:SetSize(110, 30); b:SetPoint("TOPLEFT", 200, -34 - (i - 1) * 40)
        local t = txt(b, 11); t:SetPoint("CENTER"); t:SetJustifyH("CENTER"); t:SetText(n .. " addon users")
        local arrow = txt(f, 14); arrow:SetPoint("TOPLEFT", 140, -40 - (i - 1) * 40); arrow:SetText((ns.Theme.AC() .. "<->|r"))
    end
    caption(f, "Drop counts only (which mob, what dropped). Nothing appears in chat.")
end

local function dropPreview(f, tier)
    local col = tier == "epic" and { 0.64, 0.21, 0.93 } or { 0, 0.44, 0.87 }
    local name = tier == "epic" and "Blade of Hanna" or "Thorbia's Gauntlets"
    mockList(f, 10, -10, 320, {
        { name, "|cff999999Binds when equipped|r", c = col, glow = tier == "epic" and ns.GLOW_PURPLE or ns.GLOW_BLUE },
    }, "Loot")
    local b = button(f, "Play " .. tier .. " sound", 140); b:SetPoint("TOP", 0, -76)
    b:SetScript("OnClick", function()
        local key = draft and draft[tier == "epic" and "dropSoundEpicChoice" or "dropSoundRareChoice"]
        if ns.LootSounds then ns.LootSounds:Preview(key or ns.LootSounds:Selected(tier)) end
    end)
    caption(f, "Pick the sound in the dropdown next to the option. Your own files appear there too.")
end
P.streakFx = function(f)
    toast(f, "Blessed by RNG", "4 contested loot rolls won in a row · 0.4% chance", { 0.35, 1, 0.45 })
    local b1 = button(f, "Lucky, for real", 130); b1:SetPoint("TOP", -70, -100)
    b1:SetScript("OnClick", function() if ns.Streaks then ns.Streaks:Test("lucky", 3) end end)
    local b2 = button(f, "Unlucky, for real", 130); b2:SetPoint("TOP", 70, -100)
    b2:SetScript("OnClick", function() if ns.Streaks then ns.Streaks:Test("unlucky", 3) end end)
    caption(f, "Screen glow, sparks and rays for lucky streaks; a red pulse, shake and embers for unlucky ones.")
end
P.dropToast = function(f)
    toast(f, "Epic drop!", "|cffa335ee[Hammer of the Northern Wind]|r  ·  ~85g", { 0.64, 0.21, 0.93 })
    local b1 = button(f, "Epic, for real", 130); b1:SetPoint("TOP", -70, -100)
    b1:SetScript("OnClick", function() if ns.Setup and ns.Setup.RunFx then ns.Setup.RunFx("epic") end end)
    local b2 = button(f, "Rare, for real", 130); b2:SetPoint("TOP", 70, -100)
    b2:SetScript("OnClick", function() if ns.Setup and ns.Setup.RunFx then ns.Setup.RunFx("rare") end end)
    caption(f, "The popup, a glow in the item's colour and a burst of sparks.")
end
P.jackpotFx = function(f)
    mockList(f, 10, -10, 320, {
        { "Mindtear Band", "|cffffd257TIER 1|r  ·  Pre-raid best in slot", c = { 0.64, 0.21, 0.93 }, glow = ns.GLOW_GOLD },
    }, "Loot")
    local b = button(f, "Show it for real", 140); b:SetPoint("TOP", 0, -76)
    b:SetScript("OnClick", function() if ns.LootSounds then ns.LootSounds:TestJackpot() end end)
    caption(f, "Its own sound, a pillar of light, a flash, shockwaves and a shower of sparks. Click to close.")
end
local function runFx(which)
    local link = which == "epic" and "|cffa335ee|Hitem:810::::::::60:::::::|h[Hammer of the Northern Wind]|h|r"
        or "|cff0070dd|Hitem:2879::::::::30:::::::|h[Antipodean Rod]|h|r"
    if ns.LootSounds then ns.LootSounds:Play(which); ns.LootSounds:Toast(which, link) end
end
S.RunFx = runFx
P.dropSounds = function(f) dropPreview(f, "epic") end
P.dropSoundEpic = function(f) dropPreview(f, "epic") end
P.dropSoundRare = function(f) dropPreview(f, "rare") end
P.mmrAccount = function(f)
    local t = playerTip(f, { { (ns.Theme.AC() .. "Luck MMR (account)|r"), "|cff73d966 1623 · Lucky|r" }, { (ns.Theme.AC() .. "Luck MMR (character)|r"), "|cffd9c759 1512 · Average|r" } })
    ns:ShowGlow(t.lines[4], ns.GLOW_GOLD, 1)
    caption(f, "A luck rating across all your characters. Starts at 1500, follows your recent rolls.")
end
P.mmrChar = function(f)
    local t = playerTip(f, { { (ns.Theme.AC() .. "Luck MMR (account)|r"), "|cff73d966 1623 · Lucky|r" }, { (ns.Theme.AC() .. "Luck MMR (character)|r"), "|cffd9c759 1512 · Average|r" } })
    ns:ShowGlow(t.lines[5], ns.GLOW_GOLD, 1)
    caption(f, "A separate luck rating for just this character.")
end
P.mmrTooltip = function(f)
    playerTip(f, { { (ns.Theme.AC() .. "Luck MMR|r"), "|cff73d966 1623 · Lucky|r" } })
    caption(f, "Hover any player to see their Luck MMR, like GearScore. Non-users show an estimate.")
end
P.mmrShare = function(f)
    local you = box(f, { 0.1, 0.1, 0.12, 1 }, { A[1], A[2], A[3], 1 }); you:SetSize(90, 40); you:SetPoint("TOPLEFT", 30, -50)
    local yt = txt(you, 11); yt:SetPoint("CENTER"); yt:SetJustifyH("CENTER"); yt:SetText("You\n|cff73d9661623|r")
    local names = { "Party", "Raid", "Guild" }
    for i, n in ipairs(names) do
        local b = box(f, { 0.1, 0.1, 0.12, 1 }); b:SetSize(100, 30); b:SetPoint("TOPLEFT", 210, -20 - (i - 1) * 38)
        local t = txt(b, 11); t:SetPoint("CENTER"); t:SetJustifyH("CENTER"); t:SetText(n .. " addon users")
        local arrow = txt(f, 14); arrow:SetPoint("TOPLEFT", 140, -26 - (i - 1) * 38); arrow:SetText((ns.Theme.AC() .. "<->|r"))
    end
    caption(f, "Sends your rating to other addon users over the hidden addon channel. Nothing appears in chat.")
end
local function map(f, neutral)
    local m = box(f, { 0.33, 0.28, 0.18, 1 }, { 0.2, 0.17, 0.1, 1 }); m:SetPoint("TOPLEFT", 30, -10); m:SetSize(280, 150)
    local spots = { { 60, -40, "Interface\\Minimap\\Tracking\\FlightMaster" }, { 180, -90, "Interface\\Minimap\\Tracking\\FlightMaster" } }
    if neutral then spots[#spots + 1] = { 220, -30, "Interface\\Minimap\\Tracking\\FlightMaster", true } end
    for _, s in ipairs(spots) do
        local p = CreateFrame("Frame", nil, m); p:SetSize(22, 22); p:SetPoint("TOPLEFT", s[1], s[2])
        local tex = p:CreateTexture(nil, "ARTWORK"); tex:SetAllPoints(); tex:SetTexture(s[3])
        if s[4] then tex:SetVertexColor(1, 0.85, 0.4) end
        ns:ShowGlow(p, s[4] and ns.GLOW_GOLD or ns.GLOW_GREEN, 2)
    end
    local tip = mockTooltip(m, 90, -46, 150, { { "Thorium Point", c = { 1, 0.82, 0 } }, { neutral and "Neutral flight master" or "Not learned yet", c = GREY } })
    return m, tip
end
P.flightPins = function(f)
    map(f)
    caption(f, "World map pins for flight masters you haven't discovered yet (your faction only).")
end
P.flightNeutral = function(f)
    map(f, true)
    caption(f, "Also pins neutral flight masters (goblin towns etc.) that both factions can use.")
end
P.specs = function(f)
    local lines = {
        { "Robe of the Void", c = { 0, 0.44, 0.87 }, size = 12 }, { "Equip: +22 Shadow spell damage", c = { 0.12, 1, 0 } }, { " " },
        { (ns.Theme.AC() .. "Forgewise|r") },
    }
    local picked = S:PickedSpecList()
    if #picked == 0 then lines[#lines + 1] = { "  |cff888888every role your class can play|r" } end
    for i, s in ipairs(picked) do
        local val = (i == 1) and "|cff40ff40+6.2%|r" or ("|cff%s%+.1f%%|r"):format(i % 2 == 0 and "ff5050" or "40ff40", (i % 2 == 0 and -1 or 1) * (1.1 + i))
        lines[#lines + 1] = { "  " .. s.name .. " |cff888888" .. (ns.Gear.ROLE_LABEL[s.role] or s.role) .. "|r", val }
    end
    mockTooltip(f, 40, -8, 260, lines)
    caption(f, "Upgrade lines are scored for the specs you pick: one line per spec that values gear differently.")
end


---------------------------------------------------------------------------
-- Recipe vendor previews
---------------------------------------------------------------------------
local SCROLL = "Interface\\Icons\\INV_Scroll_03"
local MAPICON = "Interface\\Icons\\INV_Misc_Map_01"
local PURPLE_HEX = "bb73ff"

-- A picks-panel row for an unlearned vendor recipe, with the map icon
local function pickRow(f, y, showMap, costText)
    local row = box(f, { 0.08, 0.07, 0.06, 1 }, { 0.4, 0.35, 0.25, 1 })
    row:SetPoint("TOPLEFT", 10, y); row:SetSize(320, 40)
    local ic = row:CreateTexture(nil, "ARTWORK"); ic:SetSize(22, 22); ic:SetPoint("LEFT", 6, 0); ic:SetTexture(SCROLL)
    local n = txt(row, 11); n:SetPoint("TOPLEFT", 34, -6); n:SetText("Pattern: Red Linen Bag"); n:SetTextColor(1, 1, 1)
    local d = txt(row, 10); d:SetPoint("TOPLEFT", 34, -21); d:SetText(costText or "learn: |cffffd100vendor 2s|r  ·  3.1s per point")
    d:SetTextColor(0.7, 0.7, 0.7)
    if showMap then
        local b = CreateFrame("Frame", nil, row); b:SetSize(16, 16); b:SetPoint("BOTTOMRIGHT", -6, 4)
        local t = b:CreateTexture(nil, "ARTWORK"); t:SetAllPoints(); t:SetTexture(MAPICON); t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        ns:ShowGlow(b, ns.GLOW_GOLD, 1)
    end
    return row
end

local function chatBox(f, y, lines)
    local c = box(f, { 0, 0, 0, 0.55 }, { 0.2, 0.2, 0.22, 1 })
    c:SetPoint("TOPLEFT", 10, y); c:SetSize(320, 14 * #lines + 10)
    for i, l in ipairs(lines) do
        local t = txt(c, 10); t:SetPoint("TOPLEFT", 6, -5 - (i - 1) * 14); t:SetPoint("RIGHT", -6, 0); t:SetJustifyH("LEFT")
        t:SetWordWrap(false); t:SetText(l)
    end
    return c
end

P.vendorRecipePicks = function(f)
    mockList(f, 10, -10, 320, {
        { "Pattern: Red Linen Bag", "|cffffd100vendor 2s|r", c = { 1, 1, 1 }, icon = SCROLL, glow = ns.GLOW_PICK },
        { "Pattern: Red Linen Bag", "|cff888888AH 45s|r", c = { 0.6, 0.6, 0.6 }, icon = SCROLL },
        { "Heavy Linen Gloves", "trainer 50c", c = { 1, 1, 1 }, icon = "Interface\\Icons\\INV_Gauntlets_18" },
    }, "Skill up  (Tailoring 80)")
    caption(f, "A recipe sold by a vendor is priced at the vendor's price, so it can beat the same pattern on the Auction House.")
end
P.vendorMapButton = function(f)
    pickRow(f, -10, true)
    local w = box(f, { 0.06, 0.06, 0.075, 0.97 }, { 0.55, 0.55, 0.6, 1 })
    w:SetPoint("TOPLEFT", 40, -58); w:SetSize(290, 108)
    local t = txt(w, 11); t:SetPoint("TOPLEFT", 8, -6); t:SetText("|cff1eff00[Pattern: Red Linen Bag]|r")
    local pr = txt(w, 9); pr:SetPoint("TOPLEFT", 8, -22); pr:SetText("Vendor 2s  ·  Auction House 45s"); pr:SetTextColor(0.8, 0.8, 0.8)
    local h = txt(w, 9); h:SetPoint("TOPLEFT", 8, -38); h:SetText("SOLD BY (nearest first)"); h:SetTextColor(1, 0.82, 0)
    for i, v in ipairs({ { "Drake Lindgren", "Elwynn Forest (83.2, 66.6)  ·  640 yd" }, { "Jennabink Powerseam", "Wetlands (8.2, 56.0)  ·  4.1k yd" } }) do
        local y = -52 - (i - 1) * 26
        local a = txt(w, 10); a:SetPoint("TOPLEFT", 8, y); a:SetText(v[1]); a:SetTextColor(1, 1, 1)
        local b = txt(w, 9); b:SetPoint("TOPLEFT", 8, y - 12); b:SetText(v[2]); b:SetTextColor(0.55, 0.55, 0.55)
        local btn = box(w, { 0.35, 0.05, 0.03, 1 }, { 0.6, 0.5, 0.3, 1 }); btn:SetSize(58, 16); btn:SetPoint("TOPRIGHT", -8, y)
        local bt = txt(btn, 9); bt:SetPoint("CENTER"); bt:SetText("Directions"); bt:SetTextColor(1, 0.82, 0)
    end
    caption(f, "Click the map icon on a pick: a map pin plus the nearest vendors, with Map and Directions buttons.")
end
P.vendorChatInfo = function(f)
    pickRow(f, -10, true)
    chatBox(f, -60, {
        "|cffd4a24cForgewise|r: |cff1eff00[Pattern: Red Linen Bag]|r  ·  vendor 2s  ·  AH 45s",
        "    ·  Drake Lindgren, Elwynn Forest (83.2, 66.6)",
    })
    caption(f, "Chat shows the vendor price, the current Auction House price, and where the vendor is.")
end
P.vendorAskDirections = function(f)
    pickRow(f, -10, true)
    local d = box(f, { 0.05, 0.05, 0.05, 0.95 }, { 0.6, 0.6, 0.6, 1 })
    d:SetPoint("TOPLEFT", 35, -62); d:SetSize(270, 74)
    local q = txt(d, 10); q:SetPoint("TOPLEFT", 10, -10); q:SetPoint("RIGHT", -10, 0); q:SetJustifyH("CENTER")
    q:SetText("Get directions to Drake Lindgren in Elwynn Forest to buy Red Linen Bag?"); q:SetTextColor(1, 0.82, 0)
    for i, l in ipairs({ "Yes", "No" }) do
        local b = box(d, { 0.35, 0.05, 0.03, 1 }, { 0.6, 0.5, 0.3, 1 }); b:SetSize(70, 18)
        b:SetPoint("BOTTOM", (i == 1) and -40 or 40, 8)
        local t = txt(b, 10); t:SetPoint("CENTER"); t:SetText(l); t:SetTextColor(1, 0.82, 0)
    end
    caption(f, "Yes: Polestar plans the route if you have it, else TomTom's arrow, else the game's map pin.")
end
P.merchantGlow = function(f)
    local win = box(f, { 0.09, 0.08, 0.07, 1 }, { 0.42, 0.36, 0.30, 1 })
    win:SetPoint("TOPLEFT", 10, -8); win:SetSize(320, 150)
    local t = txt(win, 11); t:SetPoint("TOPLEFT", 8, -6); t:SetText("Drake Lindgren"); t:SetTextColor(1, 0.82, 0)
    local items = {
        { "Coarse Thread", "1c", "Interface\\Icons\\INV_Fabric_Linen_02" },
        { "Pattern: Red Linen Bag", "2s", SCROLL, true },
        { "Red Dye", "50c", "Interface\\Icons\\INV_Drink_04" },
        { "Pattern: Blue Linen Vest", "2s", SCROLL },
        { "Fine Thread", "25c", "Interface\\Icons\\INV_Fabric_Linen_01" },
        { "Pattern: Gray Woolen Robe", "7s", SCROLL },
    }
    for i, it in ipairs(items) do
        local col, rowN = (i - 1) % 2, math.floor((i - 1) / 2)
        local cell = CreateFrame("Frame", nil, win); cell:SetSize(150, 36)
        cell:SetPoint("TOPLEFT", 6 + col * 156, -24 - rowN * 40)
        local ic = cell:CreateTexture(nil, "ARTWORK"); ic:SetSize(28, 28); ic:SetPoint("LEFT", 4, 0); ic:SetTexture(it[3])
        local n = txt(cell, 9); n:SetPoint("TOPLEFT", 36, -4); n:SetPoint("RIGHT", -2, 0); n:SetJustifyH("LEFT"); n:SetText(it[1])
        local pr = txt(cell, 9); pr:SetPoint("BOTTOMLEFT", 36, 4); pr:SetText(it[2]); pr:SetTextColor(0.8, 0.8, 0.8)
        if it[4] then ns:ShowGlow(cell, ns.GLOW_PURPLE, 1) end
    end
    chatBox(f, -164, { "|cffd4a24cForgewise|r: This vendor sells 1 recipe Forgewise suggests (purple glow): |cff1eff00[Pattern: Red Linen Bag]|r" })
    caption(f, "")
end
---------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------
local PAGES = {
    { key = "welcome", title = "Welcome" },
    { key = "specs", title = "Your specs" },
    { key = "professions", title = "Professions", intro = "Recommendations in the profession and trainer windows.", options = {
        { key = "showPanel", label = "Picks panel", desc = "A small panel beside the profession window. The Next tab shows the route step and the Addon pick (whichever you have on); Profit and Upgrades have their own tabs. Drag it anywhere; right-click a pick to skip it." },
        { key = "highlight", label = "Highlight recipes", desc = "Glows around recommended recipes in the profession window's recipe list." },
        { key = "ourPicks", label = "Addon pick (blue)", desc = "Forgewise' own skill-up suggestion, shown with a blue glow. Uses Auctionator prices to find the cheapest craft per skill point, counting what the result sells back for." },
        { key = "pickUseful", label = "Addon pick: commonly used crafts first", parent = "ourPicks", preview = "pickUseful", desc = "The Addon pick prefers crafts that sell or get used: bolts, bars and parts used in later recipes, consumables, bags, and blues that sold recently with real profit. Slow-selling gear (like most green armor) is only picked when nothing else gives skill, and is valued at vendor price." },
        { key = "pickDisenchant", label = "Enchanters: craft and disenchant", parent = "ourPicks", desc = "If this character has Enchanting, crafted gear is also valued at what disenchanting it gives. When that beats selling it, the pick says 'craft & disenchant', so a slow-selling green can still be the cheapest skill point (or a profit) once turned into enchanting mats." },
        { key = "guides", label = "Leveling route (purple)", desc = "Marks the step Forgewise's leveling route recommends at your skill: trainer recipes with the best skill-up odds for the materials. Doesn't use live prices, so it can differ from the blue Addon pick." },
        { key = "trainerHighlight", label = "Highlight at the trainer", desc = "At a profession trainer: blue (Addon pick) marks the best new skill-up to learn, gold marks staples like bolts and smelts. Nothing glows if you already know the best option." },
        { key = "includeLearnable", label = "Include recipes you can still get", desc = "Recommendations also consider recipes you haven't learned yet from trainers, vendors, or the Auction House, and show what they cost." },
    } },
    { key = "vendors", title = "Recipe vendors", intro = "Buying recipes from vendors: where to find them, and what to look for while you shop.", options = {
        { key = "vendorRecipePicks", label = "Count vendor recipes", parent = "includeLearnable", desc = "Recipes sold by vendors count in suggestions at their vendor price, so a cheap vendor pattern can beat a pricier one from the Auction House." },
        { key = "vendorMapButton", label = "Where to buy (map icon)", desc = "A map icon on picks for recipes a vendor sells. Click it for a map pin and a window listing the nearest vendors with Map and Directions buttons." },
        { key = "vendorChatInfo", label = "Vendor info in chat", parent = "vendorMapButton", desc = "When you click the map icon, chat shows the recipe's vendor price, current Auction House price, and the vendor's name, zone and coordinates." },
        { key = "vendorAskDirections", label = "Ask about directions", parent = "vendorMapButton", desc = "When you click the map icon, asks if you want directions to the nearest vendor. Uses Polestar if installed, then TomTom, then the game's map pin." },
        { key = "merchantGlow", label = "Glow suggested recipes at vendors", desc = "While a vendor window is open, recipes Forgewise suggests buying (route steps and top picks you haven't learned) glow purple, and chat lists them." },
    } },
    { key = "auction", title = "Auction House", intro = "Extras that need Auctionator's price data. The Disenchant options start off unless this character has Enchanting.", options = {
        { key = "deTab", perChar = true, label = "Disenchant tab", desc = "Adds a Disenchant tab to the bottom of the Auction House. Scan finds gear selling for less than its disenchanted materials, most profitable first. Saved per character, and on by default only if this character has Enchanting." },
        { key = "ahShare", label = "Share prices with other addon users", desc = "Your fresh Auctionator prices go to guildmates and group members who also run Forgewise (they share your auction house), and theirs fill in prices you're missing or that are older. A price from one player is used when you have none of your own; if you do, it has to be within 2x of yours (two players agreeing always counts). Settings > Auction House has a Get prices from my party button (or /fw pp)." },
        { key = "tooltipDE", perChar = true, label = "Disenchant value on tooltips", desc = "Adds the expected value of an item's disenchant materials under Auctionator's price line. Saved per character, and on by default only if this character has Enchanting." },
    } },
    { key = "gear", title = "Gear upgrades", intro = "Is this item better than what you're wearing?", options = {
        { key = "tooltipRoles", label = "Upgrade lines on item tooltips", desc = "Every equippable item shows a % better or worse than your current gear for each spec you play, with the stats driving it. A gold * marks your current spec." },
        { key = "upgradeGlow", label = "Glow on upgrades", desc = "Upgrade lines pulse green (your current spec) or blue (another spec), so you can tell at a glance.", parent = "tooltipRoles" },
    } },
    { key = "luck", title = "Roll luck", intro = "A damage-meter style tracker for loot rolls. /luck opens it.", options = {
        { key = "rolls", label = "Track rolls", desc = "Records loot rolls and /rolls for you and your group, in dungeons and the open world. Turning this off disables the whole luck section." },
        { key = "luckSimple", label = "Simple meter", parent = "rolls", desc = "The meter shows just your current group's luck this session. Turn off for the detailed meter: other views (win %, need vs greed, average roll), character and all-character tabs, and the item tracker. Luck MMR is on player tooltips and in /fw either way." },
        { key = "luckLootValue", label = "Track loot value", parent = "rolls", desc = "Adds up what each player loots (each item at its vendor price or AH value, whichever is higher). The meter gets a Loot tab next to Luck: everyone's total, most first, with the group total underneath." },
        { key = "luckAutoShow", label = "Open the meter when my group rolls", desc = "Off by default. When on, the meter pops open by itself the first time your group rolls on loot.", parent = "rolls" },
        { key = "streakPopups", label = "Streak popups", desc = "A popup when you or a groupmate hits an unusually lucky or unlucky run of rolls. Only fires for genuinely rare streaks.", parent = "rolls" },
        { key = "streakSound", label = "Popup sound", desc = "Plays a sound with each streak popup: a brass fanfare when lucky, a heavy \"dun, dun, DUNNN\" when not.", parent = "streakPopups" },
        { key = "streakFx", label = "Streak effects", desc = "Lucky: the screen edges glow green, sparks burst, golden rays spin behind the star. Unlucky: two red heartbeat pulses, the popup shakes, embers fall. Rarer streaks get bigger effects.", parent = "streakPopups" },
        { key = "watchAlerts", label = "Tracked item alerts", desc = "Star an item from the meter's search box and you'll get a popup whenever it drops.", parent = "rolls" },
    } },
    { key = "lootsounds", title = "Loot alerts", intro = "A sound and animation the moment a valuable item drops, before anyone rolls.", options = {
        { key = "dropSounds", label = "Loot alerts", desc = "Plays a sound when an epic or rare Bind on Equip item shows up in a loot window or comes up for a group roll. One sound per drop; the best item decides which. Fine-tune it in the loot filter (/fw filter): Leveling and Endgame presets picked by your level (usable upgrades alert; big epic upgrades get Tier 1), minimum values, your own wanted items, items to ignore." },
        { key = "dropSoundEpic", label = "Epic (purple) BoEs", parent = "dropSounds", desc = "Pick the sound in the dropdown: Starfall by default, or other sounds made for this addon, a few WoW sounds, or your own file. Picking one plays it." },
        { key = "dropToast", label = "Drop popup", parent = "dropSounds", desc = "A popup with the item, its icon and its AH value when an epic or rare BoE drops, solo or in a group: the screen edges glow in the item's colour and sparks burst (epics also get spinning rays). Click it to dismiss." },
        { key = "jackpotFx", label = "Tier 1 drop celebration", parent = "dropSounds", desc = "Pick its sound in the dropdown (Card Reveal by default, Tier 1 Fanfare, any other sound, or your own tier1.ogg). For the BoE epics people chase (Mindtear Band, Lion Horn of Stormwind and other pre-raid best-in-slot world drops) or any BoE epic worth 300g+: its own big sound, a pillar of light, a white flash, shockwaves and a shower of sparks. Click to close." },
        { key = "dropSoundRare", label = "Rare (blue) BoEs", parent = "dropSounds", desc = "Pick the sound in the dropdown: Radiant Bell by default, or other sounds made for this addon, a few WoW sounds, or your own file. Any sound can be used for either tier." },
    } },
    { key = "drops", title = "Lookup drops", intro = "See what your target drops and what a kill is worth, from bundled classic (1.12) loot databases. Wowhead's current Forever page is one click away.", options = {
        { key = "dropLookup", label = "Lookup drops", desc = "The drop window and everything on this and the next page. Rates come from two classic (patch 1.12) loot databases, CMaNGOS and VMaNGOS, cross-checked against each other. Forever changed some drops, so each item and mob has a Wowhead link for the current numbers." },
        { key = "dropButton", label = "On-screen button", parent = "dropLookup", desc = "A small bag button. Click it for your target's drops; right-click to search which mobs drop an item. You can also type /drops." },
        { key = "dropButtonAttach", label = "Keep the button on the target frame", parent = "dropButton", desc = "On: the button sits on your target's portrait and only shows when you target a mob. Off: it stays on screen wherever you drag it." },
        { key = "dropShowAH", label = "AH value", parent = "dropLookup", desc = "Expected Auction House value of one kill's drops, after the AH cut. Items Auctionator hasn't priced aren't counted." },
        { key = "dropShowVendor", label = "Vendor value", parent = "dropLookup", desc = "What one kill's drops sell to a vendor for, plus coins." },
        { key = "dropShowEV", label = "Expected value per kill", parent = "dropLookup", desc = "Each item at the better of its AH or vendor price, times its drop chance, plus coins. Quest and one-time items aren't counted." },
    } },
    { key = "drops2", title = "Lookup drops: extras", intro = "Extra tabs and helpers for the drop window. Turning a tab off hides those items completely.", options = {
        { key = "dropQuestTab", label = "Quest items tab", parent = "dropLookup", desc = "Quest items get their own tab. Off (default): they're listed under Drops in a Quest items section." },
        { key = "dropOneTimeTab", label = "One-time drops tab", parent = "dropLookup", desc = "Items that start a quest (you only need one) get their own tab. Off: they don't show anywhere in the window." },
        { key = "dropDungeonTab", label = "Dungeon tab", parent = "dropLookup", desc = "Inside a dungeon or raid: its bosses with their drops, plus the items only that dungeon's trash drops (and new Forever items you've looted there). /fw dungeon opens it." },
        { key = "dropHighlight", label = "Highlight drops I care about", parent = "dropLookup", desc = "Marks drops that are gear upgrades for your specs (green ^), reagents for your recipes (blue R), or items you're tracking in the luck meter (gold *)." },
        { key = "dropTooltip", label = "Worth-killing rating on mobs", parent = "dropLookup", desc = "Mob tooltips show loot value per kill (and per minute once you've killed a few), rated great / good / average / poor against a typical mob of that level, both at AH prices (vendor if higher)." },
        { key = "dropSections", label = "Rare and world drop sections", parent = "dropLookup", desc = "Drops only a handful of mobs have (a dungeon's pool, a boss's own loot) are listed first under Rare drops; drops that come from mobs all over the world go last under World drops." },
        { key = "lifetimeLoot", label = "Loot tracking", desc = "Records everything you loot (kept on even with the drop window off: AH value, vendor value and coins, best loot first, by item or by mob, for this character or your whole account." },
        { key = "lifeGreys", label = "Lifetime: list grey items", parent = "lifetimeLoot", desc = "Off: all grey items are one row with their total vendor value. On: each grey item gets its own row." },
        { key = "dropBlend", label = "Blend my own loot into drop rates", parent = "dropLookup", desc = "Off (recommended): drop rates come only from the bundled classic databases, the same for everyone. On: rates slowly shift toward what you (and other addon users, if sharing is on) actually loot in Forever. Your own loot always shows in the Lifetime tab either way." },
        { key = "dropShare", label = "Share drop data", parent = "dropLookup", desc = "Swaps what drops from corpses with other Forgewise users in your group and guild, once a minute over the hidden addon channel. Forever's new mobs (no classic data) get their drop rates from this plus your own kills; with blending on, it also shifts classic rates." },
    } },
    { key = "mmr", title = "Luck MMR", intro = "A luck rating like an arena MMR. Starts at 1500 and follows your recent rolls.", options = {
        { key = "mmrAccount", label = "Account-wide rating", desc = "One rating built from every roll by all your characters.", parent = "rolls" },
        { key = "mmrChar", label = "Character rating", desc = "A separate rating for just this character, so an alt starts fresh.", parent = "rolls" },
        { key = "mmrTooltip", label = "Show MMR on player tooltips", desc = "Hover a player to see their Luck MMR. Players without the addon show an estimate from rolls you've seen, marked (est.).", parent = "rolls" },
        { key = "mmrShare", label = "Share my rating", desc = "Sends your rating to other addon users in your group and guild over the hidden addon channel. Nothing appears in chat.", parent = "rolls" },
    } },
    { key = "map", title = "World map", intro = "Help finding flight paths and getting places.", options = {
        { key = "travelRoutes", label = "Route finder (Ctrl + right-click)", desc = "Ctrl + right-click a spot on the world map for the fastest way there: running, flight paths you know, your hearthstone when it's off cooldown, boats, zeppelins, the tram and class teleports. Drawn on the map with a step list." },
        { key = "travelPolestar", label = "Use Polestar's arrow when installed", desc = "With Polestar installed, the route goes to Polestar's arrow, which follows real walking paths and plans flights and your hearthstone itself.", parent = "travelRoutes" },
        { key = "flightPins", label = "Unlearned flight paths", desc = "Pins on the world map for every flight master of your faction you haven't discovered yet. Pins disappear as you learn them." },
        { key = "flightNeutral", label = "Include neutral flight masters", desc = "Also pins neutral flight masters (goblin towns and similar) that both factions can use.", parent = "flightPins" },
    } },
    { key = "done", title = "All set" },
}
S.PAGES = PAGES -- the hub's settings pages reuse these options

---------------------------------------------------------------------------
-- The setup wizard: one checkbox per feature (1.0.65). Each feature switches a group of
-- settings: on = the recommended values, off = all off. Every single option stays in
-- Settings (/fw settings). Auction House, gear tooltips, Luck MMR and the drop window's
-- extras have no page: they run on their recommended settings in the background.
---------------------------------------------------------------------------
local FEATURES = {
    { key = "lootalerts", title = "Loot alerts", label = "Loot alerts",
      intro = "A sound and an animation the moment something worth having drops: rare and epic BoEs, valuable items, mounts, legendaries and the big pre-raid epics people chase.",
      desc = "The best drop decides the alert. Tier 1 drops get the full celebration shown here. Pick styles, sounds and which drops count in Settings > Loot alerts and the loot filter (/fw filter).",
      keys = { "dropSounds", "dropToast", "jackpotFx", "dropSoundEpic", "dropSoundRare" }, preview = "lootAlertsMini" },
    { key = "professions", title = "Professions", label = "Profession helper",
      intro = "What to craft next, for profit and for skill, right in the profession and trainer windows.",
      desc = "A picks panel beside the profession window, glows on the recipes worth making, the cheapest skill-ups from your Auctionator prices, a leveling route, and suggestions at the trainer.",
      keys = { "showPanel", "highlight", "ourPicks", "pickUseful", "pickDisenchant", "guides", "trainerHighlight", "includeLearnable" },
      previews = { { "showPanel", "Picks panel" }, { "ourPicks", "Cheapest skill-up" }, { "guides", "Leveling route" }, { "trainerHighlight", "At the trainer" } } },
    { key = "vendors", title = "Professions", label = "Recipe vendors", parent = "professions", page = "professions",
      desc = "Recipes vendors sell count in suggestions, a map icon shows where to buy them, and suggested recipes glow while a vendor is open.",
      keys = { "vendorRecipePicks", "vendorMapButton", "vendorChatInfo", "vendorAskDirections", "merchantGlow" },
      previews = { { "vendorMapButton", "Where to buy" }, { "merchantGlow", "At the vendor" } } },
    { key = "luck", title = "Roll luck", label = "Luck popups and MMR on tooltips",
      intro = "Your group's roll luck is always tracked in the background (/luck opens the meter). This adds the popups and tooltips.",
      desc = "A popup when someone hits a lucky or unlucky streak, alerts for items you're tracking, and each player's Luck MMR on their tooltip.",
      keys = { "streakPopups", "watchAlerts", "mmrTooltip" }, allOn = true,
      previews = { { "streakFx", "Streak popups" }, { "mmrTooltip", "MMR on tooltips" } } },
    { key = "drops", title = "Lookup drops", label = "Lookup drops",
      intro = "What your target drops and what a kill is worth. Your loot is tracked either way.",
      desc = "A bag button on your target with its drops and rates, value per kill, and a worth-killing rating on mob tooltips.",
      keys = { "dropLookup" },
      previews = { { "dropLookup", "Drop window" }, { "dropButton", "Bag button" }, { "dropTooltip", "Mob ratings" } } },
    { key = "map", title = "World map", label = "Unlearned flight paths", noSetup = true,
      intro = "Help finding flight paths.",
      desc = "Pins on the world map for every flight master you haven't discovered yet.",
      keys = { "flightPins", "flightNeutral" }, previews = { { "flightPins", "Flight path pins" } } },
}
S.FEATURES = FEATURES
local FEATURE = {}
for _, f in ipairs(FEATURES) do FEATURE[f.key] = f end

-- Is a feature on? (its first setting)
function S:FeatureOn(fkey)
    local f = FEATURE[fkey]
    return f and ns.settings[f.keys[1]] ~= false or false
end
-- Turn a feature on (recommended values) or off (everything in it off)
function S:SetFeature(fkey, on)
    local f = FEATURE[fkey]
    if not f then return end
    for i, k in ipairs(f.keys) do
        local v = false
        if on then
            if i == 1 or f.allOn then v = true
            else v = ns.defaults[k]; if v == nil then v = true end end
        end
        ns.settings[k] = v
    end
    ns.settingsVersion = (ns.settingsVersion or 0) + 1
end

-- Wizard pages: welcome, specs, the features, done
local WP = { { key = "welcome", title = "Welcome" }, { key = "specs", title = "Your specs" } }
do
    local byPage = {}
    for _, f in ipairs(FEATURES) do
      if not f.noSetup then
        local pk = f.page or f.key
        if not byPage[pk] then
            byPage[pk] = { key = pk, title = f.title, intro = f.intro, options = {} }
            WP[#WP + 1] = byPage[pk]
        end
        local o = { key = "feat_" .. f.key, feature = f.key, label = f.label, desc = f.desc,
            parent = f.parent and ("feat_" .. f.parent) or nil }
        table.insert(byPage[pk].options, o)
      end
    end
    WP[#WP + 1] = { key = "done", title = "All set" }
end
S.WIZARD = WP

-- A feature's example: its own preview, or its options' examples taking turns.
local function carousel(f, items)
    local slides = {}
    for i, it in ipairs(items) do
        local c = CreateFrame("Frame", nil, f); c:SetAllPoints()
        if P[it[1]] then P[it[1]](c) end
        c:Hide()
        slides[i] = c
    end
    local tag = txt(f, 10); tag:SetPoint("TOPRIGHT", -6, -4); tag:SetTextColor(0.75, 0.75, 0.8)
    local i, t = 0, 99
    local function show(n)
        i = (n - 1) % #slides + 1
        for j, c in ipairs(slides) do c:SetShown(j == i) end
        tag:SetText(#slides > 1 and (items[i][2] .. "  |cff888888" .. i .. "/" .. #slides .. "|r") or "")
        t = 0
    end
    f:SetScript("OnShow", function() show(1) end)
    f:SetScript("OnUpdate", function(_, e)
        t = t + (e or 0)
        if t > 4 and #slides > 1 then show(i + 1) end
    end)
    show(1)
end

-- The tier 1 celebration in miniature, inside the example box, with the default tier 1 sound.
P.lootAlertsMini = function(f)
    local MED = (ns.PATH or "Interface\\AddOns\\Forgewise\\") .. "Media\\"
    local W, Hh = PREVIEW_W, PREVIEW_H
    local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.02, 0.02, 0.03, 1)
    local function tex(file, layer, blend)
        local t = f:CreateTexture(nil, layer or "ARTWORK")
        t:SetTexture(MED .. file); if blend then t:SetBlendMode(blend) end
        t:SetAlpha(0)
        return t
    end
    local GOLD = { 1, 0.82, 0.34 }
    local cx, cy = W / 2, Hh / 2 + 18
    local beam = tex("FX_Beam", "BORDER", "ADD"); beam:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    beam:SetPoint("BOTTOM", f, "BOTTOMLEFT", cx, 0); beam:SetWidth(70)
    local glow = tex("FX_Glow", "BORDER", "ADD"); glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3]); glow:SetSize(150, 150)
    glow:SetPoint("CENTER", f, "BOTTOMLEFT", cx, cy)
    local rays = tex("FX_Rays", "ARTWORK", "ADD"); rays:SetVertexColor(GOLD[1], GOLD[2], GOLD[3]); rays:SetSize(170, 170)
    rays:SetPoint("CENTER", f, "BOTTOMLEFT", cx, cy)
    local ring = tex("FX_Ring", "ARTWORK", "ADD"); ring:SetVertexColor(1, 0.9, 0.6)
    ring:SetPoint("CENTER", f, "BOTTOMLEFT", cx, cy)
    local icon = f:CreateTexture(nil, "OVERLAY"); icon:SetSize(40, 40); icon:SetPoint("CENTER", f, "BOTTOMLEFT", cx, cy)
    icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(20632)) or "Interface\\Icons\\INV_Jewelry_Ring_37")
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93); icon:SetAlpha(0)
    local frame = f:CreateTexture(nil, "OVERLAY", nil, -1); frame:SetSize(46, 46); frame:SetPoint("CENTER", icon); frame:SetColorTexture(0.64, 0.21, 0.93, 1); frame:SetAlpha(0)
    local banner = txt(f, 13); banner:SetPoint("BOTTOM", f, "BOTTOMLEFT", cx, cy + 56); banner:SetText("|cffffd257T I E R   1   D R O P|r"); banner:SetAlpha(0)
    local name = txt(f, 13); name:SetPoint("TOP", f, "BOTTOMLEFT", cx, cy - 30); name:SetText("|cffa335ee[Mindtear Band]|r"); name:SetAlpha(0)
    local sub = txt(f, 10); sub:SetPoint("TOP", name, "BOTTOM", 0, -3); sub:SetText("|cffb0b0b8Pre-raid best in slot  ·  ~520g|r"); sub:SetAlpha(0)
    local flash = f:CreateTexture(nil, "OVERLAY", nil, 7); flash:SetAllPoints(); flash:SetColorTexture(1, 1, 1, 1); flash:SetAlpha(0)
    local sparks = {}
    for k = 1, 14 do
        local sp = tex("FX_Spark", "OVERLAY", "ADD"); sp:SetVertexColor(1, 0.85, 0.45); sp:SetSize(10, 10)
        local a = (k / 14) * math.pi * 2 + (k % 3) * 0.3
        sparks[k] = { t = sp, vx = math.cos(a) * (70 + (k % 4) * 18), vy = math.sin(a) * (70 + (k % 4) * 18) + 30 }
    end
    local replay = button(f, "Play tier 1 alert", 120); replay:SetPoint("BOTTOMRIGHT", -6, 6)
    -- the example plays the tier 1 sound you picked; the hit lands when that sound's does
    local HIT = 0.82
    local t, running = 0, false
    local function start(withSound)
        t, running = 0, true
        local LS = ns.LootSounds
        local key = LS and LS.Selected and LS:Selected("tier1") or "drop_reveal"
        HIT = (LS and LS.HIT and LS.HIT[key]) or 0.82
        if withSound and LS and LS.Preview then LS:Preview(key, true) end
    end
    replay:SetScript("OnClick", function() start(true) end)
    f:SetScript("OnShow", function() start(true) end)
    f:SetScript("OnHide", function() running = false end)
    f:SetScript("OnUpdate", function(_, e)
        if not running then return end
        t = t + (e or 0.016)
        local END = HIT + 4.2
        local fade = t > END and math.max(0, 1 - (t - END) / 0.8) or 1
        -- build-up: the beam rises and the glow swells
        local b = math.min(1, t / HIT)
        beam:SetHeight(math.max(1, Hh * b)); beam:SetAlpha((0.25 + 0.55 * b) * fade)
        glow:SetAlpha(0.6 * b * fade)
        if t < HIT then
            icon:SetAlpha(0); frame:SetAlpha(0); banner:SetAlpha(0); name:SetAlpha(0); sub:SetAlpha(0); rays:SetAlpha(0); ring:SetAlpha(0)
            flash:SetAlpha(0)
            for _, s2 in ipairs(sparks) do s2.t:SetAlpha(0) end
            return
        end
        -- the hit
        local h = t - HIT
        flash:SetAlpha(math.max(0, 0.55 - h * 1.6))
        local pop = h < 0.18 and (0.6 + h / 0.18 * 0.55) or math.max(1, 1.15 - (h - 0.18) * 0.8)
        icon:SetSize(40 * pop, 40 * pop); frame:SetSize(46 * pop, 46 * pop)
        icon:SetAlpha(fade); frame:SetAlpha(fade)
        rays:SetAlpha(0.7 * math.min(1, h * 3) * fade); rays:SetRotation(h * 0.6)
        local rs = 20 + h * 260
        ring:SetSize(rs, rs); ring:SetAlpha(math.max(0, 0.9 - h * 1.2))
        banner:SetAlpha(math.min(1, h * 2.5) * fade); name:SetAlpha(math.min(1, (h - 0.15) * 2.5) * fade); sub:SetAlpha(math.min(1, (h - 0.3) * 2.5) * fade)
        for _, s2 in ipairs(sparks) do
            local x = cx + s2.vx * h
            local y = cy + s2.vy * h - 90 * h * h
            s2.t:ClearAllPoints(); s2.t:SetPoint("CENTER", f, "BOTTOMLEFT", x, y)
            s2.t:SetAlpha(math.max(0, 1 - h / 1.6) * fade)
        end
        if t > END + 0.8 then running = false end
    end)
end

-- Examples for the options in Settings: an "Example" link on each checkbox that has one
-- opens it in a small window beside the settings.
function S:HasExample(key) return key ~= nil and P[key] ~= nil end
local EX
function S:ShowExample(key, label, desc, anchor)
    if not P[key] then return end
    if not EX then
        EX = CreateFrame("Frame", nil, UIParent, "BackdropTemplate"); Th:Window(EX)
        EX:SetSize(PREVIEW_W + 24, PREVIEW_H + 120)
        EX:SetFrameStrata("FULLSCREEN_DIALOG"); EX:SetToplevel(true); EX:EnableMouse(true)
        EX:SetMovable(true); EX:RegisterForDrag("LeftButton"); EX:SetClampedToScreen(true)
        EX:SetScript("OnDragStart", EX.StartMoving); EX:SetScript("OnDragStop", EX.StopMovingOrSizing)
        _G.WoWForDummiesExample = EX
        if UISpecialFrames then table.insert(UISpecialFrames, "WoWForDummiesExample") end
        EX.title = txt(EX, 13); EX.title:SetPoint("TOPLEFT", 12, -10); Th:Style(EX.title, 13, "accentHi")
        local x = button(EX, "x", 22); x:SetPoint("TOPRIGHT", -8, -8); x:SetScript("OnClick", function() EX:Hide() end)
        EX.host = CreateFrame("Frame", nil, EX, "BackdropTemplate"); Th:Paint(EX.host, "inset")
        EX.host:SetPoint("TOPLEFT", 12, -36); EX.host:SetSize(PREVIEW_W, PREVIEW_H); EX.host:SetClipsChildren(true)
        EX.desc = txt(EX, 11); Th:Style(EX.desc, 11, "text"); EX.desc:SetPoint("TOPLEFT", EX.host, "BOTTOMLEFT", 2, -8); EX.desc:SetWidth(PREVIEW_W - 4)
        EX:SetScript("OnHide", function() if EX.canvas then EX.canvas:Hide() end end)
    end
    if EX.canvas then EX.canvas:Hide(); EX.canvas:SetParent(nil) end
    local c = CreateFrame("Frame", nil, EX.host); c:SetAllPoints()
    P[key](c)
    EX.canvas = c
    EX.title:SetText(label or "Example")
    EX.desc:SetText(desc or "")
    local dh = EX.desc:GetStringHeight() or 40
    if not dh or dh <= 0 then dh = 40 end
    EX:SetHeight(PREVIEW_H + 56 + dh)
    EX:ClearAllPoints()
    if anchor then EX:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 0) else EX:SetPoint("CENTER") end
    EX:Show(); EX:Raise(); c:Show()
end

-- Wizard examples for each feature
for _, ft in ipairs(FEATURES) do
    local key = "feat_" .. ft.key
    if ft.preview then P[key] = P[ft.preview]
    elseif ft.previews then P[key] = function(c) carousel(c, ft.previews) end end
end


---------------------------------------------------------------------------
-- "Use your own sounds" guide: a popup with Windows / Mac tabs.
-- Opens on the tab for the system WoW is running on (Windows if unsure).
---------------------------------------------------------------------------
local SOUND_GUIDE = {
    Windows = {
        { "1. Find the sound files", "In Path of Exile: |cffffd100Options > Game > Open filter folder|r. Or open File Explorer and paste |cffffd100%USERPROFILE%\\Documents\\My Games\\Path of Exile|r into the address bar.\nOpen your NeverSink/FilterBlade |cffffd100.filter|r file in Notepad, press |cffffd100Ctrl+F|r and search for |cffffd100Divine Orb|r. In that section, the |cffffd100CustomAlertSound|r line names its sound file (it's in the same folder). Do the same for |cffffd100Chaos Orb|r." },
        { "2. Convert them to .ogg", "WoW only plays Ogg Vorbis files. In the free app |cffffd100Audacity|r: File > Open the sound, then |cffffd100File > Export Audio|r and pick |cffffd100Ogg Vorbis|r." },
        { "3. Name them", "Divine Orb sound: |cffffd100epic.ogg|r     Chaos Orb sound: |cffffd100rare.ogg|r   (lowercase). Two more slots for anything else: |cffffd100custom1.ogg|r, |cffffd100custom2.ogg|r." },
        { "4. Put them in the addon's Sounds folder", "In the Battle.net app, click the gear next to |cffffd100Play|r > |cffffd100Show in Explorer|r. Then open |cffffd100_<version>_\\Interface\\AddOns\\Forgewise\\Sounds|r and copy both files there." },
        { "5. Restart WoW, then pick them", "Exit the game and start it again (|cffffd100/reload|r isn't enough for new sound files). Then in |cffffd100/fw settings > Loot alerts|r, pick |cffffd100Your own: epic.ogg|r for epic drops and |cffffd100rare.ogg|r for rare ones (and |cffffd100tier1.ogg|r for tier 1 drops)." },
    },
    Mac = {
        { "1. Find the sound files", "In Path of Exile: |cffffd100Options > Game > Open filter folder|r. Or in Finder press |cffffd100Cmd+Shift+G|r and go to |cffffd100~/Documents/My Games/Path of Exile|r.\nOpen your NeverSink/FilterBlade |cffffd100.filter|r file in TextEdit, press |cffffd100Cmd+F|r and search for |cffffd100Divine Orb|r. In that section, the |cffffd100CustomAlertSound|r line names its sound file (it's in the same folder). Do the same for |cffffd100Chaos Orb|r." },
        { "2. Convert them to .ogg", "WoW only plays Ogg Vorbis files. In the free app |cffffd100Audacity|r for Mac: File > Open the sound, then |cffffd100File > Export Audio|r and pick |cffffd100Ogg Vorbis|r." },
        { "3. Name them", "Divine Orb sound: |cffffd100epic.ogg|r     Chaos Orb sound: |cffffd100rare.ogg|r   (lowercase). Two more slots for anything else: |cffffd100custom1.ogg|r, |cffffd100custom2.ogg|r." },
        { "4. Put them in the addon's Sounds folder", "In the Battle.net app, click the gear next to |cffffd100Play|r > |cffffd100Show in Finder|r. Then open |cffffd100_<version>_/Interface/AddOns/Forgewise/Sounds|r and copy both files there." },
        { "5. Restart WoW, then pick them", "Quit with |cffffd100Cmd+Q|r and open it again (|cffffd100/reload|r isn't enough for new sound files). Then in |cffffd100/fw settings > Loot alerts|r, pick |cffffd100Your own: epic.ogg|r for epic drops and |cffffd100rare.ogg|r for rare ones (and |cffffd100tier1.ogg|r for tier 1 drops)." },
    },
}
local SOUND_GUIDE_NOTE = "WoW can't look inside folders, so the dropdown lists these fixed file names; if one is picked but missing, the addon's sound plays instead. If a filter section uses |cffffd100PlayAlertSound|r with a number, that sound is built into Path of Exile and isn't a file you can copy. Any .ogg works, not just PoE sounds."

local G
function S:OpenSoundGuide(tab)
    if not G then
        G = CreateFrame("Frame", nil, UIParent, "BackdropTemplate"); Th:Window(G)
        G:SetSize(560, 515); G:SetPoint("CENTER"); G:SetFrameStrata("FULLSCREEN_DIALOG"); G:SetToplevel(true)
        G:EnableMouse(true); G:SetMovable(true); G:RegisterForDrag("LeftButton")
        G:SetScript("OnDragStart", G.StartMoving); G:SetScript("OnDragStop", G.StopMovingOrSizing)
        G:SetClampedToScreen(true)
        _G.WoWForDummiesSoundGuide = G
        if UISpecialFrames then table.insert(UISpecialFrames, "WoWForDummiesSoundGuide") end
        local title = txt(G, 15); title:SetPoint("TOPLEFT", 16, -14); title:SetText((ns.Theme.AC() .. "Use your own drop sounds|r"))
        local x = button(G, "x", 22); x:SetPoint("TOPRIGHT", -8, -10); x:SetScript("OnClick", function() G:Hide() end)
        -- tabs
        G.tabs = {}
        for i, name in ipairs({ "Windows", "Mac" }) do
            local t = button(G, name, 100)
            t:SetPoint("TOPLEFT", 16 + (i - 1) * 106, -42)
            t:SetScript("OnClick", function() S:OpenSoundGuide(name) end)
            G.tabs[name] = t
        end
        G.detected = txt(G, 10); G.detected:SetPoint("LEFT", G.tabs.Mac, "RIGHT", 12, 0); Th:Style(G.detected, 10, "muted")
        local line = Th:Rule(G, 0.3)
        line:SetPoint("TOPLEFT", 12, -72); line:SetPoint("TOPRIGHT", -12, -72); line:SetHeight(1)
        G.steps = {}
        for i = 1, 5 do
            local h = txt(G, 12); h:SetWidth(528); Th:Style(h, 12, "accentHi")
            local b = txt(G, 11); b:SetWidth(516); Th:Style(b, 11, "text")
            G.steps[i] = { h = h, b = b }
        end
        G.note = txt(G, 10); G.note:SetWidth(528); Th:Style(G.note, 10, "dim")
        local pe = button(G, "Test epic.ogg", 120); pe:SetPoint("BOTTOMLEFT", 16, 14)
        pe:SetScript("OnClick", function()
            if ns.LootSounds and ns.LootSounds:Preview("own_epic") ~= "missing" then ns:Print("Found your epic.ogg.") end
        end)
        local pr = button(G, "Test rare.ogg", 120); pr:SetPoint("LEFT", pe, "RIGHT", 8, 0)
        pr:SetScript("OnClick", function()
            if ns.LootSounds and ns.LootSounds:Preview("own_rare") ~= "missing" then ns:Print("Found your rare.ogg.") end
        end)
        local pt = button(G, "Test tier1.ogg", 120); pt:SetPoint("LEFT", pr, "RIGHT", 8, 0)
        pt:SetScript("OnClick", function()
            if ns.LootSounds and ns.LootSounds:Preview("own_tier1") ~= "missing" then ns:Print("Found your tier1.ogg.") end
        end)
        local done = button(G, "Close", 90, true); done:SetPoint("BOTTOMRIGHT", -16, 14)
        done:SetScript("OnClick", function() G:Hide() end)
    end
    local isMac = IsMacClient and IsMacClient() and true or false
    tab = tab or (isMac and "Mac" or "Windows")
    for name, t in pairs(G.tabs) do
        t:SetKind(name == tab and "primary" or "button")
    end
    G.detected:SetText("You're playing on " .. (isMac and "a Mac" or "Windows"))
    local y = -84
    for i, st in ipairs(SOUND_GUIDE[tab]) do
        local row = G.steps[i]
        row.h:ClearAllPoints(); row.h:SetPoint("TOPLEFT", 16, y); row.h:SetText(st[1])
        row.b:ClearAllPoints(); row.b:SetPoint("TOPLEFT", 28, y - 17); row.b:SetText(st[2])
        local bh = row.b:GetStringHeight()
        if not bh or bh <= 0 then bh = 14 end
        y = y - 17 - bh - 10
    end
    G.note:ClearAllPoints(); G.note:SetPoint("TOPLEFT", 16, y - 2); G.note:SetText(SOUND_GUIDE_NOTE)
    G.tab = tab
    G:Show(); G:Raise()
end

---------------------------------------------------------------------------
-- Sound dropdown (Loot sounds page)
---------------------------------------------------------------------------
local DDM -- the shared open menu
local function soundMenu(owner, current, onPick)
    if not DDM then
        DDM = CreateFrame("Frame", nil, UIParent, "BackdropTemplate"); Th:Paint(DDM, "popup")
        DDM:SetFrameStrata("FULLSCREEN_DIALOG"); DDM:SetToplevel(true); DDM:EnableMouse(true)
        DDM:SetWidth(200)
        DDM.items = {}
        DDM:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
        DDM:SetScript("OnHide", function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
        DDM:SetScript("OnEvent", function(self)
            if not self:IsMouseOver() and not (self.owner and self.owner:IsMouseOver()) then self:Hide() end
        end)
        _G.WoWForDummiesSoundMenu = DDM
    end
    for _, it in ipairs(DDM.items) do it:Hide() end
    local LS = ns.LootSounds
    local y, n, lastGroup = -4, 0, nil
    local function item()
        n = n + 1
        local it = DDM.items[n]
        if not it then
            it = CreateFrame("Button", nil, DDM)
            it:SetHeight(18)
            it.hl = it:CreateTexture(nil, "HIGHLIGHT"); it.hl:SetAllPoints(); it.hl:SetColorTexture(A[1], A[2], A[3], 0.15)
            it.t = txt(it, 11); it.t:SetPoint("LEFT", 8, 0); it.t:SetJustifyV("MIDDLE")
            DDM.items[n] = it
        end
        it:ClearAllPoints(); it:SetPoint("TOPLEFT", 2, y); it:SetPoint("TOPRIGHT", -2, y)
        it:Show()
        y = y - 18
        return it
    end
    for _, c in ipairs(LS.CHOICES) do
        if c.group ~= lastGroup then
            local h = item(); h:EnableMouse(false); h.hl:Hide()
            h.t:SetText("|cff888888" .. c.group:upper() .. "|r"); h.t:SetFont(STANDARD_TEXT_FONT, 9, "")
            lastGroup = c.group
        end
        local it = item(); it:EnableMouse(true); it.hl:Show(); it.t:SetFont(STANDARD_TEXT_FONT, 11, "")
        local label = c.own and c.own or c.label
        it.t:SetText((c.key == current and (ns.Theme.AC() .. "> ") or "   ") .. label .. (c.key == current and "|r" or ""))
        it:SetScript("OnClick", function() DDM:Hide(); onPick(c.key) end)
    end
    DDM:SetHeight(-y + 4)
    DDM.owner = owner
    DDM:ClearAllPoints(); DDM:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -2)
    DDM:Show(); DDM:Raise()
end

local function soundDropdown(parent)
    local d = CreateFrame("Button", nil, parent, "BackdropTemplate")
    d:SetSize(150, 20)
    Th:Paint(d, "input")
    d.t = txt(d, 11); Th:Style(d.t, 11, "text"); d.t:SetPoint("LEFT", 6, 0); d.t:SetPoint("RIGHT", -16, 0); d.t:SetJustifyV("MIDDLE")
    d.t:SetWordWrap(false)
    d.arrow = txt(d, 11); d.arrow:SetPoint("RIGHT", -5, 0); d.arrow:SetJustifyV("MIDDLE"); d.arrow:SetText((ns.Theme.AC() .. "v|r"))
    d:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(A[1], A[2], A[3], 1) end)
    d:SetScript("OnLeave", function(self) Th:Paint(self, "input") end)
    return d
end

-- Working copy of choices; applied on Finish (or Skip keeps current settings).

function S:PickedSpecList()
    local out = {}
    local cls = select(2, UnitClass("player"))
    for _, s in ipairs((ns.Gear and ns.Gear.SPECS[cls]) or {}) do
        if draftSpecs and draftSpecs[s.name] then out[#out + 1] = s end
    end
    return out
end

local function defaultSpecs()
    if type(ns.char.specs) == "table" and next(ns.char.specs) then
        local c = {}
        for k, v in pairs(ns.char.specs) do c[k] = v end
        return c
    end
    local cls = select(2, UnitClass("player"))
    local list = (ns.Gear and ns.Gear.SPECS[cls]) or {}
    local active, activeRole = ns.Gear and ns.Gear:ActiveSpec()
    local out = {}
    if active then
        for _, s in ipairs(list) do
            local base = s.name:gsub("%s*%(.*%)", ""):gsub(" Tank$", "")
            if active:lower():find(base:lower(), 1, true) and (not activeRole or activeRole == s.role) then out[s.name] = true end
        end
    end
    if not next(out) then for _, s in ipairs(list) do out[s.name] = true end end
    return out
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local F

-- draft values: nil counts as on, except per-character options already resolved in Open()
local function previewsOn() return draft and draft.setupPreviews ~= false end

local function build()
    F = CreateFrame("Frame", nil, UIParent, "BackdropTemplate"); Th:Window(F)
    S.frame = F
    F:SetSize(W_FULL, H)
    F:SetPoint("CENTER")
    F:SetFrameStrata("DIALOG")
    F:SetToplevel(true)
    F:EnableMouse(true)
    F:SetMovable(true)
    F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving)
    F:SetScript("OnDragStop", F.StopMovingOrSizing)
    F:SetClampedToScreen(true)
    if UISpecialFrames then table.insert(UISpecialFrames, "WoWForDummiesSetup") end
    _G.WoWForDummiesSetup = F

    F.title = txt(F, 15); F.title:SetPoint("TOPLEFT", 16, -14); F.title:SetText((ns.Theme.AC() .. "Forgewise|r  setup"))
    F.step = txt(F, 11); F.step:SetPoint("TOPRIGHT", -40, -17); F.step:SetJustifyH("RIGHT"); Th:Style(F.step, 11, "dim")
    local x = button(F, "x", 22); x:SetPoint("TOPRIGHT", -8, -10)
    x:SetScript("OnClick", function() S:Skip() end)
    local line = Th:Rule(F, 0.3)
    line:SetPoint("TOPLEFT", 12, -38); line:SetPoint("TOPRIGHT", -12, -38); line:SetHeight(1)

    -- left: page content
    F.left = CreateFrame("Frame", nil, F)
    F.left:SetPoint("TOPLEFT", 16, -48); F.left:SetPoint("BOTTOMLEFT", 16, 50); F.left:SetWidth(W_SLIM - 32)
    F.pageTitle = txt(F.left, 16); F.pageTitle:SetPoint("TOPLEFT", 0, 0); Th:Style(F.pageTitle, 16, "accentHi")
    F.intro = txt(F.left, 11); F.intro:SetPoint("TOPLEFT", 0, -26); F.intro:SetWidth(W_SLIM - 32); Th:Style(F.intro, 11, "dim")

    -- right: preview
    F.right = CreateFrame("Frame", nil, F, "BackdropTemplate"); Th:Paint(F.right, "inset")
    F.right:SetPoint("TOPRIGHT", -16, -48); F.right:SetPoint("BOTTOMRIGHT", -16, 50); F.right:SetWidth(PREVIEW_W + 12)
    F.pvLabel = txt(F.right, 10); F.pvLabel:SetPoint("TOPLEFT", 8, -6); Th:Style(F.pvLabel, 10, "muted")
    F.pvLabel:SetText("EXAMPLE")
    F.canvasHost = CreateFrame("Frame", nil, F.right)
    F.canvasHost:SetPoint("TOPLEFT", 6, -20); F.canvasHost:SetSize(PREVIEW_W, PREVIEW_H)
    F.canvasHost:SetClipsChildren(true)
    F.pvTitle = txt(F.right, 13); F.pvTitle:SetPoint("TOPLEFT", F.canvasHost, "BOTTOMLEFT", 4, -10); Th:Style(F.pvTitle, 13, "accentHi")
    F.pvTitle:SetWidth(PREVIEW_W - 8)
    F.pvState = txt(F.right, 10); F.pvState:SetPoint("TOPLEFT", F.pvTitle, "BOTTOMLEFT", 0, -3)
    F.pvDesc = txt(F.right, 11); Th:Style(F.pvDesc, 11, "text"); F.pvDesc:SetPoint("TOPLEFT", F.pvState, "BOTTOMLEFT", 0, -6); F.pvDesc:SetWidth(PREVIEW_W - 8)
    F.canvases = {}

    -- bottom bar
    F.skip = button(F, "Skip setup (use recommended)", 220); F.skip:SetPoint("BOTTOMLEFT", 16, 14)
    F.skip:SetScript("OnClick", function() S:Skip() end)
    F.next = button(F, "Next", 110, true); F.next:SetPoint("BOTTOMRIGHT", -16, 14)
    F.next:SetScript("OnClick", function() S:Go(F.page + 1) end)
    F.back = button(F, "Back", 90); F.back:SetPoint("RIGHT", F.next, "LEFT", -8, 0)
    F.back:SetScript("OnClick", function() S:Go(F.page - 1) end)

    F.rows = {}
    F.pageWidgets = {}
    F:Hide() -- shown by S:Go once a page is built
end

local function clearPage()
    for _, w in ipairs(F.pageWidgets) do w:Hide() end
    wipe(F.pageWidgets)
    for _, r in ipairs(F.rows) do r:Hide(); r.opt = nil; if r.dd then r.dd:Hide() end end
    if DDM then DDM:Hide() end
end

local function showPreview(key, label, desc, on)
    if not previewsOn() then return end
    for k, c in pairs(F.canvases) do c:SetShown(k == key) end
    if key and P[key] then
        local c = F.canvases[key]
        if not c or key == "specs" then
            if c then c:Hide() end
            c = CreateFrame("Frame", nil, F.canvasHost)
            c:SetAllPoints()
            F.canvases[key] = c
            P[key](c)
        end
        c:Show()
    end
    F.pvTitle:SetText(label or "")
    F.pvDesc:SetText(desc or "")
    if on == nil then F.pvState:SetText("")
    else F.pvState:SetText(on and "|cff59ff73Currently on|r" or "|cffe05555Currently off|r") end
end

-- One checkbox row. `get`/`set` work on the draft.
local function makeRow(i)
    local r = F.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, F.left)
    r:SetHeight(30)
    r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(A[1], A[2], A[3], 0.10); r.hl:Hide()
    Th:OnChange(function() r.hl:SetColorTexture(A[1], A[2], A[3], 0.10) end)
    r.box = CreateFrame("Frame", nil, r, "BackdropTemplate"); Th:Paint(r.box, "check")
    r.box:SetSize(16, 16); r.box:SetPoint("TOPLEFT", 6, -7)
    r.check = r.box:CreateTexture(nil, "OVERLAY"); r.check:SetSize(22, 22); r.check:SetPoint("CENTER", 1, 0)
    r.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    r.label = txt(r, 12); r.label:SetPoint("TOPLEFT", 30, -8); Th:Style(r.label, 12, "none")
    r.desc = txt(r, 10); r.desc:SetPoint("TOPLEFT", 30, -24); Th:Style(r.desc, 10, "dim")
    r:SetScript("OnEnter", function(self)
        for _, o in ipairs(F.rows) do o.hl:SetShown(o == self) end
        if self.preview then self.preview() end
    end)
    r:SetScript("OnClick", function(self)
        if self.disabled then return end
        self.toggle()
        S:Refresh()
        if self.preview then self.preview() end
    end)
    F.rows[i] = r
    return r
end

local function layoutRow(r, i, y, indent)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", F.left, "TOPLEFT", indent or 0, y)
    r:SetWidth((W_SLIM - 32) - (indent or 0))
    -- descriptions under each option only when the preview pane is off
    local showDesc = not previewsOn() and r.descText ~= nil
    r.desc:SetShown(false)
    r:SetHeight(28)
    if showDesc then r:SetHeight(28) end
end

-- Does an option's parent chain allow it?
local function parentsOn(opt)
    local p = opt.parent
    while p do
        if draft[p] == false then return false end
        local found
        for _, page in ipairs(WP) do
            for _, o in ipairs(page.options or {}) do if o.key == p then found = o end end
        end
        p = found and found.parent
    end
    return true
end

function S:Refresh()
    local page = WP[F.page]
    for _, r in ipairs(F.rows) do
        if r.opt then
            local on = draft[r.opt.key] ~= false
            local enabled = parentsOn(r.opt)
            r.disabled = not enabled
            r.check:SetShown(on)
            r.label:SetTextColor(Th:Color(enabled and "text" or "muted"))
            if on then r.box:SetBackdropBorderColor(A[1], A[2], A[3], enabled and 1 or 0.4) else Th:Paint(r.box, "check") end
        elseif r.spec then
            local on = draftSpecs[r.spec.name] and true or false
            r.check:SetShown(on)
            r.label:SetTextColor(Th:Color("text"))
        elseif r.custom then
            r.check:SetShown(r.custom.get())
            r.label:SetTextColor(Th:Color("text"))
        end
    end
    if page.key == "specs" and previewsOn() then showPreview("specs", "Your specs", F.specsDesc, nil) end
end

local function pageText(page)
    local idx, total = 0, 0
    for i, p in ipairs(WP) do
        if p.key ~= "welcome" and p.key ~= "done" then total = total + 1; if i <= F.page then idx = idx + 1 end end
    end
    if page.key == "welcome" then return "" end
    if page.key == "done" then return "Done" end
    return ("Step %d of %d"):format(idx, total)
end

function S:Go(n)
    if not F then build() end
    -- past the last page (or the spec-only picker): save and close
    if (F.only and F.page and n > F.page) or n > #WP then S:Finish(); return end
    n = math.max(1, math.min(#WP, n))
    F.page = n
    local page = WP[n]
    clearPage()
    local pv = previewsOn()
    F:SetWidth(pv and W_FULL or W_SLIM)
    F.right:SetShown(pv and page.key ~= "welcome" and page.key ~= "done")
    if page.key == "welcome" or page.key == "done" then F:SetWidth(W_SLIM + 120) end
    F.left:SetWidth((page.key == "welcome" or page.key == "done") and (W_SLIM + 88) or (W_SLIM - 32))
    F.intro:SetWidth(F.left:GetWidth())
    F.pageTitle:SetText(page.title)
    F.step:SetText(pageText(page))
    F.back:SetShown(n > 1 and not F.only)
    F.skip:SetShown(page.key ~= "done" and not F.only)
    F.next.t:SetText((page.key == "done" or F.only) and "Finish" or (page.key == "welcome" and "Start setup" or "Next"))
    F.intro:SetText(page.intro or "")

    if page.key == "welcome" then
        F.intro:SetText("Let's set things up. Each page is one feature with one checkbox, already set to what we recommend, so you can just click Next, or skip setup entirely.\n\nEach page shows an example of what the feature does. Every detail can be fine-tuned later in /fw settings.")
        local r = makeRow(1); r:Show(); r.opt, r.spec = nil, nil
        r.custom = { get = function() return draft.setupPreviews ~= false end }
        r.label:SetText("Show examples and descriptions for each option")
        r.toggle = function() draft.setupPreviews = not (draft.setupPreviews ~= false) end
        r.preview = nil
        layoutRow(r, 1, -110)
        local note = txt(F.left, 10); note:SetPoint("TOPLEFT", 30, -142); note:SetWidth(F.left:GetWidth() - 30)
        Th:Style(note, nil, "dim")
        note:SetText("Turn this off for a compact checklist without previews.")
        table.insert(F.pageWidgets, note); note:Show()
        local again = txt(F.left, 10); again:SetPoint("TOPLEFT", 0, -200); again:SetWidth(F.left:GetWidth())
        Th:Style(again, nil, "dim")
        again:SetText(("You can run this again any time with " .. ns.Theme.AC() .. "/fw setup|r."))
        table.insert(F.pageWidgets, again); again:Show()
    elseif page.key == "specs" then
        local cls, clsName = select(2, UnitClass("player")), UnitClass("player")
        local list = (ns.Gear and ns.Gear.SPECS[cls]) or {}
        local active = ns.Gear and ns.Gear:ActiveSpec()
        F.intro:SetText(("Which %s specs do you play, or want to? Gear upgrades are scored for these. Pick every spec you'd gear for. This is saved per character."):format(clsName or "class"))
        F.specsDesc = "Each spec you pick gets its own upgrade line when it values gear differently. Arms and Fury share one line; Fire and Frost get separate lines because they use different spell damage schools. Spell damage of your spec's school counts the same as plain spell damage (e.g. +Shadow for Shadow Priests)."
        for i, s in ipairs(list) do
            local r = makeRow(i); r:Show(); r.opt, r.custom = nil, nil
            r.spec = s
            local isActive = active and active:lower():find((s.name:gsub("%s*%(.*%)", ""):gsub(" Tank$", "")):lower(), 1, true)
            r.label:SetText(s.name .. "  |cff888888" .. (ns.Gear.ROLE_LABEL[s.role] or s.role) .. "|r" .. (isActive and "  |cff59ff73(current)|r" or ""))
            r.toggle = function() draftSpecs[s.name] = not draftSpecs[s.name] or nil end
            r.preview = function() showPreview("specs", "Your specs", F.specsDesc, nil) end
            layoutRow(r, i, -56 - (i - 1) * 30)
        end
        local hint = txt(F.left, 10); hint:SetPoint("TOPLEFT", 0, -56 - #list * 30 - 10); hint:SetWidth(F.left:GetWidth())
        Th:Style(hint, nil, "dim")
        hint:SetText(("Pick none to score every role your class can play. Change later with " .. ns.Theme.AC() .. "/fw specs|r."))
        table.insert(F.pageWidgets, hint); hint:Show()
        showPreview("specs", "Your specs", F.specsDesc, nil)
    elseif page.key == "done" then
        local lines = {}
        for _, ft in ipairs(FEATURES) do
          if not ft.noSetup then
            local o = { key = "feat_" .. ft.key, parent = ft.parent and ("feat_" .. ft.parent) or nil }
            local on = draft[o.key] ~= false and parentsOn(o)
            lines[#lines + 1] = ("%s  %s"):format(ft.label, on and "|cff59ff73on|r" or "|cff888888off|r")
          end
        end
        lines[#lines + 1] = "|cff888888Auction House, gear upgrades, Luck MMR, loot tracking and the world map run on their recommended settings. Change anything in /fw settings.|r"
        local specs = {}
        for _, s in ipairs(S:PickedSpecList()) do specs[#specs + 1] = s.name end
        table.insert(lines, 1, "Specs  |cff888888" .. (#specs > 0 and table.concat(specs, ", ") or "all roles") .. "|r")
        F.intro:SetText("Here's your setup. Click Finish to save.\n\n" .. table.concat(lines, "\n") ..
            ("\n\n" .. ns.Theme.AC() .. "/fw setup|r runs this again · " .. ns.Theme.AC() .. "/fw specs|r changes specs · " .. ns.Theme.AC() .. "/luck|r opens the luck meter · " .. ns.Theme.AC() .. "/fw|r opens the full recipe list · " .. ns.Theme.AC() .. "/fw export|r backs up your settings and history"))
    else
        local y = -56
        for i, o in ipairs(page.options) do
            local r = makeRow(i); r:Show(); r.spec, r.custom = nil, nil
            r.opt = o
            local depth = 0
            -- indent options whose parent is on this same page
            for _, other in ipairs(page.options) do if other.key == o.parent then depth = 1 end end
            r.label:SetText(o.label)
            r.toggle = function() draft[o.key] = not (draft[o.key] ~= false) end
            r.descText = o.desc
            r.preview = function() showPreview(o.key, o.label, o.desc, draft[o.key] ~= false and parentsOn(o)) end
            r.descText = o.desc
            layoutRow(r, i, y, depth * 18)
            if o.feature then
                r.desc:SetText(o.desc or ""); r.desc:SetWidth(r:GetWidth() - 36); r.desc:SetShown(true)
                local dh = r.desc:GetStringHeight() or 24
                if not dh or dh <= 0 then dh = 24 end
                r:SetHeight(30 + dh)
                y = y - dh - 6
            end
            -- sound pickers on the Loot sounds page
            local tier = (o.key == "dropSoundEpic" and "epic") or (o.key == "dropSoundRare" and "rare") or (o.key == "jackpotFx" and "tier1") or nil
            if tier and ns.LootSounds then
                if not r.dd then r.dd = soundDropdown(r) end
                local field = ns.LootSounds.FIELD[tier]
                r.dd:ClearAllPoints(); r.dd:SetPoint("RIGHT", r, "RIGHT", -2, 0)
                r.dd.t:SetText(ns.LootSounds:Label(draft[field] or ns.LootSounds:Selected(tier)))
                r.dd:SetScript("OnClick", function(self)
                    soundMenu(self, draft[field] or ns.LootSounds:Selected(tier), function(key)
                        draft[field] = key
                        self.t:SetText(ns.LootSounds:Label(key))
                        ns.LootSounds:Preview(key)
                    end)
                end)
                r.dd:Show()
            elseif r.dd then
                r.dd:Hide()
            end
            if not pv then
                -- compact mode: no descriptions, just the checklist
            end
            y = y - 30
        end
        if page.key == "lootalerts" then
            if not F.soundGuideBtn then
                local b = CreateFrame("Button", nil, F.left)
                b:SetSize(300, 20)
                b.t = txt(b, 12); b.t:SetPoint("LEFT"); b.t:SetJustifyV("MIDDLE")
                b.t:SetText((ns.Theme.AC() .. "Use your own sounds (e.g. Path of Exile)  >|r"))
                b:SetScript("OnEnter", function(self) self.t:SetText("|cffffe7a8Use your own sounds (e.g. Path of Exile)  >|r") end)
                b:SetScript("OnLeave", function(self) self.t:SetText((ns.Theme.AC() .. "Use your own sounds (e.g. Path of Exile)  >|r")) end)
                b:SetScript("OnClick", function() S:OpenSoundGuide() end)
                F.soundGuideBtn = b
            end
            F.soundGuideBtn:ClearAllPoints()
            F.soundGuideBtn:SetPoint("TOPLEFT", F.left, "TOPLEFT", 0, y - 10)
            F.soundGuideBtn:Show()
            table.insert(F.pageWidgets, F.soundGuideBtn)
        end
        if pv and page.options[1] then
            local o = page.options[1]
            showPreview(o.key, o.label, o.desc, draft[o.key] ~= false and parentsOn(o))
        end
    end
    S:Refresh()
    F:Show()
end

-- Save choices.
function S:Finish()
    local perChar = {}
    for _, p in ipairs(PAGES) do for _, o in ipairs(p.options or {}) do if o.perChar then perChar[o.key] = true end end end
    for k, v in pairs(draft) do
        local fkey = type(k) == "string" and k:match("^feat_(.+)$")
        if fkey then
            -- only features you changed are rewritten, so fine-tuned settings stay as they are
            local want = v ~= false
            local parent = FEATURE[fkey] and FEATURE[fkey].parent
            if parent and draft["feat_" .. parent] == false then want = false end
            if want ~= S:FeatureOn(fkey) then S:SetFeature(fkey, want) end
        elseif k == "setupPreviews" then ns.settings[k] = v
        elseif perChar[k] then ns.char[k] = v else ns.settings[k] = v end
        ns.settingsVersion = (ns.settingsVersion or 0) + 1
    end
    if draftSpecs then
        local picked = {}
        for k, v in pairs(draftSpecs) do if v then picked[k] = true end end
        ns.char.specs = next(picked) and picked or false -- false = asked, chose "all roles"
    end
    ns.db.setupDone = true
    ns.char.specsAsked = true
    F:Hide()
    if ns.Gear and ns.Gear.SpecsChanged then pcall(ns.Gear.SpecsChanged, ns.Gear) end
    if ns.LuckMeter and ns.LuckMeter.Render then pcall(ns.LuckMeter.Render, ns.LuckMeter) end
    ns:Print(("Setup saved. " .. ns.Theme.AC() .. "/fw setup|r to change it later."))
end

-- Close / skip: keep everything as it is (the recommended defaults on a first run).
function S:Skip()
    ns.db.setupDone = true
    if not ns.char.specsAsked then
        ns.char.specsAsked = true -- specs stay on "detect / all roles"
    end
    if F then F:Hide() end
    ns:Print(("Setup skipped: using the recommended settings. " .. ns.Theme.AC() .. "/fw setup|r any time."))
end

-- Open the wizard. `only` = "specs" shows just the spec page.
-- Open the wizard straight at one page (e.g. "lootsounds" for the sound dropdowns).
function S:OpenPage(key)
    S:Open()
    if not F or not F:IsShown() then return end
    if key == "lootsounds" then key = "lootalerts" end
    for i, p in ipairs(WP) do if p.key == key then S:Go(i) end end
end

function S:Open(only)
    if InCombatLockdown and InCombatLockdown() then ns:Print("Setup will open after combat."); S.pending = only or true; return end
    if not F then build() end
    draft = {}
    for _, ft in ipairs(FEATURES) do if not ft.noSetup then draft["feat_" .. ft.key] = S:FeatureOn(ft.key) end end
    draft.setupPreviews = ns.settings.setupPreviews
    draftSpecs = defaultSpecs()
    F.only = nil
    F.page = nil
    if only == "specs" then
        for i, p in ipairs(WP) do if p.key == "specs" then F.only = true; S:Go(i) end end
        F.pageTitle:SetText("Your specs")
        return
    end
    S:Go(1)
end

ns:On("PLAYER_REGEN_ENABLED", function()
    if S.pending then local o = S.pending; S.pending = nil; S:Open(o ~= true and o or nil) end
end)

-- First login with the addon: full setup. New character later: just the spec picker.
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if not (isLogin or isReload) or S.checked then return end
    S.checked = true
    C_Timer.After(3, function()
        if not ns.db then return end
        if not ns.db.setupDone then S:Open()
        elseif not ns.char.specsAsked and not ns.char.specs then S:Open("specs") end
    end)
end)
