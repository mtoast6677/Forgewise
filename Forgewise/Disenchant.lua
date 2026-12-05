-- Forgewise: Disenchant tab on the Auction House
--
-- Scans the AH for disenchantable gear (green/blue/purple weapons & armor), estimates
-- the expected value of the materials, and ranks listings by profit.
--
-- Yields follow the WoW: Forever disenchant table (bands by *required level*):
--   green armor  : 75% dust / 20% essence / 5% shard
--   green weapon : 20% dust / 75% essence / 5% shard
--   blue         : 1 shard (≈0.5% Nexus Crystal at 51+)
--   purple       : shards at ≤50, Nexus Crystal at 51+
-- Forever lets you disenchant anything from Enchanting skill 1. A classic skill gate
-- is available (/fw degate) in case Blizzard changes that.
--
-- Your own disenchants are recorded and blended into the odds (Forever has new gear,
-- so real results beat the table once you have a sample).
local _, ns = ...
local DE = {}
ns.Disenchant = DE

local DISENCHANT_SPELL = 13262
local ENCHANTING_LINE = 333

---------------------------------------------------------------------------
-- Materials and bands
---------------------------------------------------------------------------
local M = {
    STRANGE = 10940, SOUL = 11083, VISION = 11137, DREAM = 11176, ILLUSION = 16204,
    LME = 10938, GME = 10939, LAE = 10998, GAE = 11082, LMYE = 11134, GMYE = 11135,
    LNE = 11174, GNE = 11175, LEE = 16202, GEE = 16203,
    SGS = 10978, LGS = 11084, SGLS = 11138, LGLS = 11139, SRS = 11177, LRS = 11178,
    SBS = 14343, LBS = 14344, NEXUS = 20725,
}
DE.MATS = M
-- { maxReqLevel, dust, dustMin, dustMax, essence, essMin, essMax, shard, classicSkill }
local BANDS = {
    { 10, M.STRANGE, 1, 2, M.LME, 1, 2, nil, 1 },
    { 15, M.STRANGE, 2, 3, M.GME, 1, 2, M.SGS, 1 },
    { 20, M.STRANGE, 4, 6, M.LAE, 1, 2, M.SGS, 25 },
    { 25, M.SOUL, 1, 2, M.GAE, 1, 2, M.LGS, 50 },
    { 30, M.SOUL, 2, 5, M.LMYE, 1, 2, M.SGLS, 75 },
    { 35, M.VISION, 1, 2, M.GMYE, 1, 2, M.LGLS, 100 },
    { 40, M.VISION, 2, 5, M.LNE, 1, 2, M.SRS, 125 },
    { 45, M.DREAM, 1, 2, M.GNE, 1, 2, M.LRS, 150 },
    { 50, M.DREAM, 2, 5, M.LEE, 1, 2, M.SBS, 175 },
    { 55, M.ILLUSION, 1, 2, M.GEE, 1, 2, M.LBS, 200 },
    { 999, M.ILLUSION, 2, 5, M.GEE, 1, 3, M.LBS, 225 },
}

local WEAPON, ARMOR = 2, 4
local NO_DE_SLOTS = { INVTYPE_BODY = true, INVTYPE_TABARD = true, INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true }

local function bandFor(reqLevel, ilvl)
    local lvl = reqLevel
    if not lvl or lvl <= 0 then lvl = math.max(1, (ilvl or 1) - 5) end
    for i, b in ipairs(BANDS) do
        if lvl <= b[1] then return i, b end
    end
    return #BANDS, BANDS[#BANDS]
end

-- Expected outcomes: list of { itemID, chance, avgQty }
local function outcomes(quality, classID, band, bandIndex)
    local b = band
    local dust, dAvg = b[2], (b[3] + b[4]) / 2
    local ess, eAvg = b[5], (b[6] + b[7]) / 2
    local shard = b[8]
    local high = bandIndex >= 10 -- required level 51+
    if quality == 2 then
        local dP, eP = 0.75, 0.20
        if classID == WEAPON then dP, eP = 0.20, 0.75 end
        if not shard then -- lowest band has no shard: split its 5% across dust/essence
            return { { dust, dP / (dP + eP), dAvg }, { ess, eP / (dP + eP), eAvg } }
        end
        return { { dust, dP, dAvg }, { ess, eP, eAvg }, { shard, 0.05, 1 } }
    elseif quality == 3 then
        if not shard then return { { ess, 1, eAvg } } end
        if high then return { { shard, 0.995, 1 }, { M.NEXUS, 0.005, 1 } } end
        return { { shard, 1, 1 } }
    elseif quality == 4 then
        if high then return { { M.NEXUS, 1, 1 } } end
        return { { shard or ess, 1, 3 } }
    end
    return nil
end

---------------------------------------------------------------------------
-- Player skill
---------------------------------------------------------------------------
function DE:EnchantingSkill()
    if GetProfessions and GetProfessionInfo then
        local list = { GetProfessions() }
        for i = 1, 6 do
            local idx = list[i]
            if idx then
                local name, _, rank, maxRank, _, _, skillLine = GetProfessionInfo(idx)
                if skillLine == ENCHANTING_LINE or name == "Enchanting" then return rank, maxRank end
            end
        end
    end
    local p = ns.char and ns.char.professions and ns.char.professions.Enchanting
    if p then return p.skill, p.maxSkill end
    return nil
end

---------------------------------------------------------------------------
-- Observed results (blend into the table)
---------------------------------------------------------------------------
local PRIOR_WEIGHT = 20 -- observations needed before your data counts as much as the table

local function obsKey(bandIndex, quality, classID)
    return ("%d:%d:%d"):format(bandIndex, quality, classID)
end

local function matValue(itemID)
    local p = ns:AHPrice(itemID)
    if not p then return nil end
    if ns.settings.deValueAfterCut then p = p * (1 - ns.settings.ahCut) end
    return p
end

-- Cached until prices change or you record a new disenchant.
local evalCache = {}
function DE:ClearCache() wipe(evalCache) end
function DE:Evaluate(itemID)
    local c = evalCache[itemID]
    if c then return c[1], c[2], c[3], c[4], c[5], c[6] end
    local a, b, m, n, info, band = DE:EvaluateUncached(itemID)
    if info then evalCache[itemID] = { a, b, m, n, info, band } end
    return a, b, m, n, info, band
end

-- Returns expectedValue, breakdown, missingPrices, sampleSize
function DE:EvaluateUncached(itemID)
    local info = ns:ItemInfo(itemID)
    if not info then return nil end
    if (info.classID ~= WEAPON and info.classID ~= ARMOR) or NO_DE_SLOTS[info.equipLoc] then return nil end
    if not info.quality or info.quality < 2 or info.quality > 4 then return nil end
    local bi, band = bandFor(info.reqLevel, info.ilvl)
    local list = outcomes(info.quality, info.classID, band, bi)
    if not list then return nil end

    local ev, missing, breakdown = 0, false, {}
    for _, o in ipairs(list) do
        local v = matValue(o[1])
        if v then ev = ev + o[2] * o[3] * v else missing = true end
        table.insert(breakdown, { id = o[1], chance = o[2], qty = o[3], value = v })
    end

    local obs = ns.db.deObs[obsKey(bi, info.quality, info.classID)]
    local n = obs and obs.n or 0
    if n > 0 then
        local oev, omiss = 0, false
        for id, total in pairs(obs.mats) do
            local v = matValue(id)
            if v then oev = oev + (total / n) * v else omiss = true end
        end
        if not omiss then ev = (ev * PRIOR_WEIGHT + oev * n) / (PRIOR_WEIGHT + n) end
    end

    return ev, breakdown, missing, n, info, band
end

function DE:CanDisenchant(info, band)
    local skill = DE:EnchantingSkill()
    if not skill then return false, "no Enchanting" end
    if ns.settings.deSkillGate and band and skill < band[9] then return false, ("needs %d"):format(band[9]) end
    return true
end

-- Record a disenchant you just did.
-- (No hook on C_Container.UseContainerItem: it's a protected path for bag clicks.
-- The disenchanted item is read from the loot window's source instead.)
local pendingLink, castAt = nil, 0
ns:OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", function(unit, _, spellID)
    if unit == "player" and spellID == DISENCHANT_SPELL then castAt = GetTime() end
end)
ns:On("LOOT_READY", function()
    if GetTime() - castAt > 5 then return end
    castAt = 0
    local link = pendingLink
    pendingLink = nil
    if not link and GetLootSourceInfo and C_Item.GetItemLinkByGUID then
        local guid = GetLootSourceInfo(1)
        if guid then local ok, l = pcall(C_Item.GetItemLinkByGUID, guid); if ok then link = l end end
    end
    local itemID = link and C_Item.GetItemInfoInstant(link)
    local info = itemID and ns:ItemInfo(itemID)
    if not info or not info.quality then return end
    local bi = bandFor(info.reqLevel, info.ilvl)
    local key = obsKey(bi, info.quality, info.classID)
    local obs = ns.db.deObs[key] or { n = 0, mats = {} }
    for i = 1, (GetNumLootItems and GetNumLootItems() or 0) do
        local slotLink = GetLootSlotLink(i)
        local id = slotLink and C_Item.GetItemInfoInstant(slotLink)
        local qty = select(3, GetLootSlotInfo(i)) or 1
        if id then obs.mats[id] = (obs.mats[id] or 0) + qty end
    end
    obs.n = obs.n + 1
    ns.db.deObs[key] = obs
    DE:ClearCache()
end)

---------------------------------------------------------------------------
-- AH scan
---------------------------------------------------------------------------
DE.results = {}
DE.scanning = false

local function evalBrowse(r)
    local key = r.itemKey
    if not key or not key.itemID or not r.minPrice or r.minPrice <= 0 then return end
    local ev, breakdown, missing, n, info, band = DE:Evaluate(key.itemID)
    if not ev or not info then return end
    local ok, why = DE:CanDisenchant(info, band)
    if not ok and ns.settings.deSkillGate then return end
    local profit = ev - r.minPrice
    return {
        itemID = key.itemID, info = info, browse = r, price = r.minPrice, qty = r.totalQuantity or 1,
        value = ev, profit = profit, margin = r.minPrice > 0 and profit / r.minPrice or 0,
        breakdown = breakdown, missing = missing, samples = n, band = band, blocked = (not ok) and why or nil,
    }
end

-- Browse results arrive in pages and each update hands back the whole list, so remember
-- what each listing was worth for the rest of the scan instead of working it out again.
local evalMemo, NOEVAL = {}, {}
function DE:Rebuild(list)
    local seen, out = {}, {}
    for _, r in ipairs(list or {}) do
        local id = r.itemKey and r.itemKey.itemID
        local k = id and (id .. ":" .. (r.itemKey.itemLevel or 0)) or nil
        if k and not seen[k] then
            seen[k] = true
            local mk = k .. ":" .. (r.minPrice or 0)
            local e = evalMemo[mk]
            if e == nil then e = evalBrowse(r) or NOEVAL; evalMemo[mk] = e end
            if e ~= NOEVAL and e.profit >= (ns.settings.deMinProfit or 0) then table.insert(out, e) end
        end
    end
    self.results = out
    self:RenderSoon()
end

-- redraw at most ~4 times a second while pages stream in
function DE:RenderSoon()
    if not (self.panel and self.panel:IsShown()) then return end
    if self.renderQueued then return end
    self.renderQueued = true
    C_Timer.After(0.25, function()
        self.renderQueued = false
        if self.panel and self.panel:IsShown() then self.panel:Render() end
    end)
end

function DE:Scan()
    if not (C_AuctionHouse and C_AuctionHouse.SendBrowseQuery) then
        ns:Print("This Auction House version doesn't support scanning from addons yet. The tooltip disenchant values still work.")
        return
    end
    local F = Enum.AuctionHouseFilter or {}
    local query = {
        searchString = "",
        sorts = { { sortOrder = Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0, reverseSort = false } },
        filters = { F.UncommonQuality, F.RareQuality, F.EpicQuality },
        itemClassFilters = { { classID = WEAPON }, { classID = ARMOR } },
    }
    self.scanning = true
    self.scanStarted = GetTime()
    wipe(evalMemo)
    local ok, err = pcall(C_AuctionHouse.SendBrowseQuery, query)
    if not ok then self.scanning = false; ns:Print("AH scan failed:", tostring(err)) end
    if self.panel then self.panel:Render() end
end

local function onBrowse()
    if not DE.scanning then return end
    local list = C_AuctionHouse.GetBrowseResults()
    DE:Rebuild(list)
    DE.count = #(list or {})
    if C_AuctionHouse.HasFullBrowseResults and not C_AuctionHouse.HasFullBrowseResults() then
        C_Timer.After(0.2, function()
            if DE.scanning then pcall(C_AuctionHouse.RequestMoreBrowseResults) end
        end)
    else
        DE.scanning = false
        DE.lastScan = time()
    end
    DE:RenderSoon()
end
ns:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", onBrowse)
ns:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", onBrowse)
ns:On("AUCTION_HOUSE_CLOSED", function() DE.scanning = false end)

---------------------------------------------------------------------------
-- Panel (lives inside the Auction House frame)
---------------------------------------------------------------------------
local A = ns.ACCENT
local ROW_H = 22

local Th = ns.Theme
local function txt(parent, size, justify, role)
    local fs = Th:Text(parent, size or 12, role or "text", justify)
    fs:SetWordWrap(false)
    return fs
end
local function flat(f, kind) Th:Paint(f, kind) end
local function accentTex(tex, a)
    local function p() tex:SetColorTexture(A[1], A[2], A[3], a or 1) end
    p(); Th:OnChange(p)
end

local COLS = {
    { "Item", 0.34, "LEFT", function(e) return e.info.link or e.info.name end, function(e) return e.info.name or "" end },
    { "Req", 0.06, "RIGHT", function(e) return tostring(e.info.reqLevel or 0) end, function(e) return e.info.reqLevel or 0 end },
    { "Listed", 0.07, "RIGHT", function(e) return tostring(e.qty) end, function(e) return e.qty end },
    { "Buyout", 0.14, "RIGHT", function(e) return ns:Money(e.price) end, function(e) return e.price end },
    { "DE value", 0.14, "RIGHT", function(e)
        return ns:Money(e.value) .. (e.missing and " |cffe0a040?|r" or "")
    end, function(e) return e.value end },
    { "Profit", 0.14, "RIGHT", function(e)
        local s = ns:Money(e.profit)
        if e.profit > 0 then s = "|cff40ff40+|r" .. s end
        return s
    end, function(e) return e.profit end },
    { "Margin", 0.11, "RIGHT", function(e)
        local p = math.floor(e.margin * 100 + 0.5)
        return (p >= 0 and "|cff40ff40%d%%|r" or "|cffff5050%d%%|r"):format(p)
    end, function(e) return e.margin end },
}

local function buildPanel(ahf)
    local p = CreateFrame("Frame", nil, ahf, "BackdropTemplate")
    p:SetPoint("TOPLEFT", ahf, "TOPLEFT", 6, -60)
    p:SetPoint("BOTTOMRIGHT", ahf, "BOTTOMRIGHT", -6, 28)
    p:SetFrameLevel(ahf:GetFrameLevel() + 200) -- above other addons' AH pages (Auctionator)
    p:EnableMouse(true) -- clicks stay on the panel, not the auctions under it
    flat(p, "window")
    -- always solid, whatever the window-opacity setting: other addons' AH pages sit underneath
    local function solid()
        if p.SetBackdropColor and p.GetBackdropColor then
            local r, g, b = p:GetBackdropColor()
            if r then p:SetBackdropColor(r, g, b, 1) end
        end
    end
    solid(); Th:OnChange(solid); p:HookScript("OnShow", solid)
    p:Hide()
    p.sortCol, p.sortDesc, p.offset = 6, true, 0

    local bar = p:CreateTexture(nil, "ARTWORK")
    accentTex(bar, 1)
    bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(2)

    local title = txt(p, 14); title:SetPoint("TOPLEFT", 12, -12)
    title:SetText((ns.Theme.AC() .. "Forgewise|r  Disenchant"))

    p.skill = txt(p, 11, nil, "dim"); p.skill:SetPoint("LEFT", title, "RIGHT", 14, 0)

    local scan = CreateFrame("Button", nil, p, "BackdropTemplate")
    scan:SetSize(110, 24); scan:SetPoint("TOPRIGHT", -10, -8)
    flat(scan, "primary")
    scan.t = txt(scan, 12, "CENTER", "accentHi"); scan.t:SetPoint("CENTER")
    scan:SetScript("OnClick", function() DE:Scan() end)
    p.scanBtn = scan

    p.status = txt(p, 11); p.status:SetPoint("RIGHT", scan, "LEFT", -12, 0); p.status:SetJustifyH("RIGHT")
    Th:Style(p.status, nil, "dim")

    local list = CreateFrame("Frame", nil, p, "BackdropTemplate")
    list:SetPoint("TOPLEFT", 8, -40); list:SetPoint("BOTTOMRIGHT", -8, 8)
    flat(list, "inset")
    p.list = list

    local header = CreateFrame("Frame", nil, list)
    header:SetPoint("TOPLEFT", 1, -1); header:SetPoint("TOPRIGHT", -12, -1); header:SetHeight(22)
    local hbg = header:CreateTexture(nil, "BACKGROUND"); hbg:SetAllPoints()
    local function ph() local c = Th.C.raised; hbg:SetColorTexture(c[1], c[2], c[3], 1) end
    ph(); Th:OnChange(ph)
    p.header = header
    header.cells = {}
    for c = 1, #COLS do
        local hb = CreateFrame("Button", nil, header)
        hb:SetHeight(22)
        hb.fs = txt(hb, 11, nil, "accent"); hb.fs:SetAllPoints()
        hb:SetScript("OnClick", function()
            if p.sortCol == c then p.sortDesc = not p.sortDesc else p.sortCol, p.sortDesc = c, true end
            p:Render()
        end)
        header.cells[c] = hb
    end

    p.rows = {}
    local function ensureRows()
        local h = (list:GetHeight() or 0) - 24
        local n = math.max(1, math.floor(h / ROW_H))
        for i = #p.rows + 1, n do
            local row = CreateFrame("Button", nil, list)
            row:SetHeight(ROW_H)
            row:SetPoint("TOPLEFT", 1, -23 - (i - 1) * ROW_H); row:SetPoint("TOPRIGHT", -12, -23 - (i - 1) * ROW_H)
            local bg = row:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints()
            local function stripe() local c = Th.C.hover; bg:SetColorTexture(c[1], c[2], c[3], (i % 2 == 0) and (c[4] or 0.05) * 0.5 or 0) end
            stripe(); Th:OnChange(stripe)
            local hl = row:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); accentTex(hl, 0.12)
            row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(ROW_H - 4, ROW_H - 4); row.icon:SetPoint("LEFT", 6, 0)
            row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.cells = {}
            for c = 1, #COLS do row.cells[c] = txt(row, 12) end
            row:SetScript("OnEnter", function(self) DE:Tooltip(self) end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
            row:SetScript("OnClick", function(self) DE:Open(self.entry) end)
            p.rows[i] = row
        end
        p.visible = n
    end

    local slider = CreateFrame("Slider", nil, list, "BackdropTemplate")
    slider:SetPoint("TOPRIGHT", -2, -2); slider:SetPoint("BOTTOMRIGHT", -2, 2); slider:SetWidth(8)
    slider:SetOrientation("VERTICAL")
    flat(slider, "inset")
    slider:SetThumbTexture("Interface\\Buttons\\WHITE8x8")
    local thumb = slider:GetThumbTexture(); thumb:SetVertexColor(A[1], A[2], A[3], 0.7); thumb:SetSize(8, 40)
    Th:OnChange(function() thumb:SetVertexColor(A[1], A[2], A[3], 0.7) end)
    slider:SetValueStep(1); slider:SetObeyStepOnDrag(true); slider:SetMinMaxValues(0, 0); slider:SetValue(0)
    slider:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v + 0.5)
        if v ~= p.offset then p.offset = v; p:Render(true) end
    end)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, d)
        local lo, hi = slider:GetMinMaxValues()
        slider:SetValue(math.max(lo, math.min(hi, p.offset - d * 3)))
    end)
    p.slider = slider

    p.empty = txt(list, 12, "CENTER", "muted"); p.empty:SetPoint("CENTER")

    function p:Render(keepOffset)
        ensureRows()
        local skill, maxSkill = DE:EnchantingSkill()
        if skill then
            self.skill:SetText(("Enchanting %d/%d%s"):format(skill, maxSkill or 0,
                ns.settings.deSkillGate and "  ·  skill gate on" or "  ·  Forever: no skill requirement"))
        else
            self.skill:SetText("|cffe05555You don't know Enchanting|r — values shown for reference")
        end
        self.scanBtn.t:SetText(DE.scanning and "Scanning..." or "Scan AH")

        local rows = {}
        for _, e in ipairs(DE.results) do table.insert(rows, e) end
        local key, desc = COLS[self.sortCol][5], self.sortDesc
        table.sort(rows, function(a, b)
            local x, y = key(a), key(b)
            if desc then return x > y end
            return x < y
        end)
        self.view = rows

        local w = header:GetWidth()
        if not w or w <= 0 then w = 700 end
        local x = 0
        for c, hb in ipairs(header.cells) do
            local cw = COLS[c][2] * w
            hb:ClearAllPoints(); hb:SetPoint("LEFT", header, "LEFT", x + 6, 0); hb:SetWidth(cw - 8)
            local arrow = (self.sortCol == c) and (self.sortDesc and " v" or " ^") or ""
            hb.fs:SetJustifyH(COLS[c][3]); hb.fs:SetText(COLS[c][1] .. arrow)
            x = x + cw
        end

        local maxOff = math.max(0, #rows - self.visible)
        if not keepOffset then self.offset = math.min(self.offset, maxOff) end
        self.slider:SetMinMaxValues(0, maxOff); self.slider:SetShown(maxOff > 0)
        if not keepOffset then self.slider:SetValue(self.offset) end

        for i, row in ipairs(self.rows) do
            local e = (i <= self.visible) and rows[i + self.offset] or nil
            row.entry = e
            row:SetShown(e ~= nil)
            if e then
                row.icon:SetTexture(e.info.icon or 134400)
                local cx = 0
                for c, fs in ipairs(row.cells) do
                    local cw = COLS[c][2] * w
                    local pad = (c == 1) and (ROW_H + 4) or 0
                    fs:ClearAllPoints(); fs:SetPoint("LEFT", row, "LEFT", cx + 6 + pad, 0); fs:SetWidth(cw - 8 - pad)
                    fs:SetJustifyH(COLS[c][3])
                    local ok, s = pcall(COLS[c][4], e)
                    fs:SetText(ok and s or "")
                    cx = cx + cw
                end
            end
        end

        local profitable = 0
        for _, e in ipairs(rows) do if e.profit > 0 then profitable = profitable + 1 end end
        if DE.scanning then
            self.status:SetText(("Scanning... %d listings checked"):format(DE.count or 0))
        elseif DE.lastScan then
            self.status:SetText(("%d profitable of %d disenchantable  ·  scanned %s"):format(
                profitable, #rows, date("%H:%M", DE.lastScan)))
        else
            self.status:SetText(ns:HasAuctionator() and "" or "|cffe05555Auctionator not found: can't price materials|r")
        end
        self.empty:SetShown(#rows == 0)
        self.empty:SetText(DE.scanning and "Scanning the Auction House..." or
            "Click Scan AH to find disenchantable gear priced below its materials.")
    end

    p:SetScript("OnShow", function(self) self:Render() end)
    p:SetScript("OnSizeChanged", function(self) if self:IsShown() then self:Render() end end)
    return p
end

function DE:Tooltip(row)
    local e = row.entry
    if not e then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(e.itemID)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine((ns.Theme.AC() .. "Forgewise|r  disenchant estimate"))
    for _, b in ipairs(e.breakdown) do
        local name = C_Item.GetItemNameByID(b.id) or ("item:" .. b.id)
        local left = ("%s%% · %.1fx %s"):format(b.chance >= 0.995 and "100" or tostring(math.floor(b.chance * 1000 + 0.5) / 10), b.qty, name)
        GameTooltip:AddDoubleLine(left, b.value and ns:Money(b.value * b.qty) or "|cffe05555no price|r", 0.85, 0.85, 0.85)
    end
    GameTooltip:AddDoubleLine("Expected value" .. (ns.settings.deValueAfterCut and " (after AH cut)" or ""), ns:Money(e.value), 1, 1, 1)
    GameTooltip:AddDoubleLine("Buyout", ns:Money(e.price), 1, 1, 1)
    GameTooltip:AddDoubleLine("Profit", ns:Money(e.profit), 1, 1, 1)
    if e.samples > 0 then
        GameTooltip:AddLine(("Blended with %d of your own disenchants in this bracket."):format(e.samples), 0.5, 0.9, 0.5)
    end
    if e.missing then GameTooltip:AddLine("Some materials have no Auctionator price; value is understated.", 0.9, 0.6, 0.2, true) end
    if e.blocked then GameTooltip:AddLine("Can't disenchant: " .. e.blocked, 1, 0.3, 0.3) end
    GameTooltip:AddLine("Click to open the listing.", 0.45, 0.45, 0.45)
    GameTooltip:Show()
end

-- One line under Auctionator's price: "Disenchant   1g 20s". Hold Shift for the odds.
function DE:AddTooltipLine(tt, link)
    local itemID = C_Item.GetItemInfoInstant(link)
    if not itemID then return false end
    local ev, breakdown, missing, n = DE:Evaluate(itemID)
    if not ev then return false end
    local right
    if missing and ev <= 0 then
        right = "|cff888888no mat prices yet|r"
    else
        right = ns:Money(ev) .. (missing and " |cffe0a040?|r" or "")
    end
    local skill = DE:EnchantingSkill()
    local label = skill and "Disenchant" or "Disenchant |cff888888(enchanter)|r"
    tt:AddDoubleLine(label, right, 0.4, 0.78, 1, 1, 1, 1)
    if IsShiftKeyDown() then
        for _, b in ipairs(breakdown) do
            local name = C_Item.GetItemNameByID(b.id) or ("item:" .. b.id)
            local pct = b.chance >= 0.995 and "100" or tostring(math.floor(b.chance * 1000 + 0.5) / 10)
            tt:AddDoubleLine(("  %s%% · %.1fx %s"):format(pct, b.qty, name),
                b.value and ns:Money(b.value * b.qty) or "|cffe05555no price|r", 0.7, 0.7, 0.7, 0.7, 0.7, 0.7)
        end
        if n > 0 then tt:AddLine(("  blended with %d of your disenchants"):format(n), 0.5, 0.9, 0.5) end
    end
    return true
end

-- Open a result for buying. Only through Auctionator's search API: selecting a
-- result or switching the AH's view from addon code taints the Buy button, and
-- the purchase then gets blocked ("only available to the Blizzard UI").
function DE:Open(e)
    if not e then return end
    if DE.panel then DE.panel:Hide() end
    ns:SearchAHFor({ itemName = e.info.name })
end

---------------------------------------------------------------------------
-- Bottom tab on the Auction House frame
---------------------------------------------------------------------------
-- Attach to whichever Auction House this client has. Tries, in order:
--   1) a bottom tab on the modern AuctionHouseFrame
--   2) a bottom tab on the classic AuctionFrame
--   3) a "Disenchant" button on the AH window (always works)
-- DE.tabStatus records what happened (/fw detab).
DE.tabStatus = "Auction House not opened yet"

local function showPanel(panel)
    panel:Show(); panel:Raise()
    if panel.Refresh then pcall(panel.Refresh, panel) end
end

-- A tab-looking button of our own next to the AH's tabs. It is never added to
-- AuctionHouseFrame.Tabs and never calls SetDisplayMode or PanelTemplates on
-- the AH: changing the AH's own state from addon code taints its Buy button.
local function modernTab(ahf, panel)
    local tabs = {}
    local function isFrame(t) return type(t) == "table" and type(t.GetRight) == "function" end
    for _, t in ipairs(type(ahf.Tabs) == "table" and ahf.Tabs or {}) do if isFrame(t) then tabs[#tabs + 1] = t end end
    for _, k in ipairs({ "BuyTab", "SellTab", "AuctionsTab" }) do if isFrame(ahf[k]) then tabs[#tabs + 1] = ahf[k] end end
    if #tabs == 0 then return nil, "no tabs on AuctionHouseFrame" end
    local tab, lastErr
    for _, tmpl in ipairs({ "PanelTabButtonTemplate", "AuctionHouseFrameTabTemplate" }) do
        local ok, t = pcall(CreateFrame, "Button", "WoWForDummiesDETab", ahf, tmpl)
        if ok and t then tab = t; break end
        lastErr = t
    end
    if not tab then return nil, "couldn't create a tab: " .. tostring(lastErr) end
    -- After the rightmost tab in the AH's tab row, whoever added it (Blizzard,
    -- Auctionator, TSM, ...), using Blizzard's own spacing. Worked out in screen
    -- pixels so tabs with a different scale still line up.
    local function sc(f) return (f.GetEffectiveScale and f:GetEffectiveScale()) or 1 end
    local function usable(t)
        return t ~= tab and isFrame(t) and t.IsShown and t:IsShown() and t:GetRight() and t:GetTop() and t:GetLeft()
    end
    local function place()
        local base = {}
        for _, t in ipairs(tabs) do if usable(t) then base[#base + 1] = t end end
        if #base == 0 then return end
        -- the row: Blizzard's tabs set the height band; other buttons in that band count too
        local rowTop, rowBottom = -math.huge, math.huge
        for _, t in ipairs(base) do
            rowTop = math.max(rowTop, t:GetTop() * sc(t)); rowBottom = math.min(rowBottom, t:GetBottom() * sc(t))
        end
        local mid = (rowTop + rowBottom) / 2
        local cands, seen = {}, {}
        local function consider(t)
            if seen[t] or not usable(t) then return end
            seen[t] = true
            if not (t.IsObjectType and t:IsObjectType("Button")) then return end
            local top, bot = t:GetTop() * sc(t), t:GetBottom() * sc(t)
            if bot <= mid and top >= mid then cands[#cands + 1] = t end
        end
        for _, t in ipairs(base) do consider(t) end
        local at = AuctionatorAHTabsContainer and AuctionatorAHTabsContainer.Tabs
        for _, t in ipairs(type(at) == "table" and at or {}) do consider(t) end
        for _, host in ipairs({ ahf, AuctionatorAHTabsContainer }) do
            if host and host.GetChildren then for _, c in ipairs({ host:GetChildren() }) do consider(c) end end
        end
        local last, topLevel = nil, 0
        for _, t in ipairs(cands) do
            if not last or t:GetRight() * sc(t) > last:GetRight() * sc(last) then last = t end
            topLevel = math.max(topLevel, t:GetFrameLevel() or 0)
        end
        -- never underneath another addon's tab
        if (tab:GetFrameLevel() or 0) <= topLevel then tab:SetFrameLevel(topLevel + 2) end
        -- Blizzard's gap between two neighbouring tabs (screen pixels)
        table.sort(base, function(a, b) return a:GetLeft() * sc(a) < b:GetLeft() * sc(b) end)
        local gap = 2
        if #base >= 2 then gap = base[2]:GetLeft() * sc(base[2]) - base[1]:GetRight() * sc(base[1]) end
        -- unselected tabs sit lowest: line our top up with the lowest top in the row
        local refTop = math.huge
        for _, t in ipairs(base) do refTop = math.min(refTop, t:GetTop() * sc(t)) end
        local st, sa = sc(tab), sc(ahf)
        local x = (last:GetRight() * sc(last) + gap - ahf:GetLeft() * sa) / st
        local y = (refTop - ahf:GetTop() * sa) / st
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", ahf, "TOPLEFT", x, y)
    end
    DE.PlaceTab = place
    local function placeSoon()
        place()
        C_Timer.After(0.1, function() pcall(place) end)
        C_Timer.After(0.6, function() pcall(place) end)  -- after other addons finish laying out their tabs
    end
    if AuctionatorAHTabsContainer and AuctionatorAHTabsContainer.HookScript then
        AuctionatorAHTabsContainer:HookScript("OnShow", placeSoon)
    end
    -- Other addons add or move tabs whenever they like (Auctionator can take a
    -- second or two): while the AH is open, re-check our spot twice a second.
    local acc = 0
    tab:SetScript("OnUpdate", function(_, dt)
        acc = acc + (dt or 0)
        if acc < 0.5 then return end
        acc = 0
        if ahf:IsShown() then pcall(place) end
    end)
    tab:SetText("Disenchant")
    if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tab, 0) end
    if PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, tab) end
    tab:SetScript("OnClick", function(self)
        if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        if panel:IsShown() then
            panel:Hide()
        else
            showPanel(panel)
            if PanelTemplates_SelectTab then pcall(PanelTemplates_SelectTab, self) end
        end
    end)
    panel:HookScript("OnHide", function() if PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, tab) end end)
    if ahf.SetDisplayMode then
        -- a post-hook only (doesn't change the AH): any other tab closes our panel
        hooksecurefunc(ahf, "SetDisplayMode", function() panel:Hide(); pcall(place) end)
    end
    ahf:HookScript("OnShow", placeSoon)
    placeSoon()
    tab:Show()
    return tab
end

local function classicTab(af, panel)
    local n = (af.numTabs or 0)
    if n == 0 then
        while _G["AuctionFrameTab" .. (n + 1)] do n = n + 1 end
    end
    if n == 0 then return nil, "no tabs on AuctionFrame" end
    local tab, lastErr
    for _, tmpl in ipairs({ "AuctionTabTemplate", "CharacterFrameTabButtonTemplate", "PanelTabButtonTemplate" }) do
        local ok, t = pcall(CreateFrame, "Button", "AuctionFrameTab" .. (n + 1), af, tmpl)
        if ok and t then tab = t; break end
        lastErr = t
    end
    if not tab then return nil, "couldn't create a tab: " .. tostring(lastErr) end
    tab:SetID(n + 1)
    tab:SetText("Disenchant")
    tab:SetPoint("LEFT", _G["AuctionFrameTab" .. n], "RIGHT", -15, 0)
    if PanelTemplates_SetNumTabs then pcall(PanelTemplates_SetNumTabs, af, n + 1) end
    if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tab, 0) end
    if PanelTemplates_EnableTab then pcall(PanelTemplates_EnableTab, af, n + 1) end
    tab:SetScript("OnClick", function(self)
        if PanelTemplates_SetTab then pcall(PanelTemplates_SetTab, af, self:GetID()) end
        for _, k in ipairs({ "AuctionFrameBrowse", "AuctionFrameBid", "AuctionFrameAuctions" }) do
            if _G[k] then _G[k]:Hide() end
        end
        showPanel(panel)
    end)
    if AuctionFrameTab_OnClick then
        hooksecurefunc("AuctionFrameTab_OnClick", function(self)
            if self ~= tab then panel:Hide() end
        end)
    end
    tab:Show()
    return tab
end

local function fallbackButton(host, panel)
    local b = CreateFrame("Button", "WoWForDummiesDEButton", host, "BackdropTemplate")
    b:SetSize(110, 24)
    b:SetPoint("TOPRIGHT", host, "BOTTOMRIGHT", -6, 2)
    flat(b, "primary")
    b.t = txt(b, 12, "CENTER"); b.t:SetPoint("CENTER"); b.t:SetText((ns.Theme.AC() .. "Disenchant|r"))
    b:SetScript("OnClick", function()
        if panel:IsShown() then panel:Hide() else showPanel(panel) end
    end)
    if host.SetDisplayMode then
        hooksecurefunc(host, "SetDisplayMode", function() panel:Hide() end)
    end
    b:Show()
    return b
end

local function addTab()
    local host = AuctionHouseFrame or AuctionFrame
    if not host then DE.tabStatus = "no Auction House frame found"; return end
    if DE.tabButton and DE.tabHost == host then return end
    DE.tabHost = host
    local panel = DE.panel or buildPanel(host)
    DE.panel = panel

    local tab, why
    if AuctionHouseFrame then
        local ok, t, err = pcall(modernTab, host, panel)
        tab, why = ok and t or nil, ok and err or t
        DE.tabStatus = tab and "tab on the Auction House" or ("modern tab failed: " .. tostring(why))
    else
        local ok, t, err = pcall(classicTab, host, panel)
        tab, why = ok and t or nil, ok and err or t
        DE.tabStatus = tab and "tab on the classic Auction House" or ("classic tab failed: " .. tostring(why))
    end
    if not tab then
        local ok, b = pcall(fallbackButton, host, panel)
        if ok and b then
            tab = b
            DE.tabStatus = DE.tabStatus .. "; using the Disenchant button under the AH window"
        end
    end
    DE.tabButton = tab
    if not tab then ns:Print("|cffe05555Couldn't add the Disenchant tab:|r " .. tostring(why) .. " (/fw detab)") end
end
DE.AddTab = addTab

local function deEnabled() return ns:DEOption("deTab") end

ns:On("AUCTION_HOUSE_SHOW", function()
    local host = AuctionHouseFrame or AuctionFrame
    if not deEnabled() then
        if host and DE.tabButton then DE.tabButton:Hide() end
        if DE.panel then DE.panel:Hide() end
        return
    end
    if host and DE.tabButton and DE.tabHost == host then DE.tabButton:Show(); return end
    -- Let other addons (Auctionator) add their tabs first so ours lands at the end.
    C_Timer.After(0.3, function()
        local ok, err = pcall(addTab)
        if not ok then
            DE.tabStatus = "error: " .. tostring(err)
            ns:Print("|cffe05555Couldn't add the Disenchant tab:|r " .. tostring(err))
        end
    end)
end)
ns:On("AUCTION_HOUSE_CLOSED", function() if DE.panel then DE.panel:Hide() end end)

ns:WhenReady(function()
    ns.db.deObs = ns.db.deObs or {}
end)
