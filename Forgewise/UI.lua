-- Forgewise: UI
local _, ns = ...

local ROW_H, NUM_ROWS = 22, 16
local W, H = 760, 40 + 30 + 22 + ROW_H * NUM_ROWS + 34
local A = ns.ACCENT
local DIFF_COLOR = { [0] = "ff8040", [1] = "ffff00", [2] = "40bf40", [3] = "808080" }
local DIFF_NAME = { [0] = "Orange", [1] = "Yellow", [2] = "Green", [3] = "Gray" }

---------------------------------------------------------------------------
-- Small widget helpers
---------------------------------------------------------------------------
local Th = ns.Theme
local function flat(frame, kind) Th:Paint(frame, kind) end

local function text(parent, size, justify, role)
    local fs = Th:Text(parent, size or 12, role or "text", justify)
    fs:SetWordWrap(false)
    return fs
end

local function button(parent, label, w, h)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h or 22)
    flat(b, "button")
    b.label = text(b, 12, "CENTER")
    b.label:SetPoint("CENTER")
    b.label:SetText(label)
    b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(Th:Color("accentHi")) end)
    b:SetScript("OnLeave", function(self) self:SetActive(self.active) end)
    function b:SetActive(on)
        self.active = on
        if on then
            flat(self, "primary")
            Th:Style(self.label, nil, "accentHi")
        else
            flat(self, "button")
            Th:Style(self.label, nil, "text")
        end
    end
    Th:OnChange(function() b:SetActive(b.active) end)
    b:SetActive(false)
    return b
end

local function toggle(parent, label, get, set)
    local b = button(parent, "", 22, 18)
    b:SetWidth(18)
    b.check = b:CreateTexture(nil, "OVERLAY")
    b.check:SetPoint("TOPLEFT", 4, -4); b.check:SetPoint("BOTTOMRIGHT", -4, 4)
    b.check:SetColorTexture(A[1], A[2], A[3], 1)
    Th:OnChange(function() b.check:SetColorTexture(A[1], A[2], A[3], 1) end)
    b.caption = text(parent, 12)
    b.caption:SetPoint("LEFT", b, "RIGHT", 6, 0)
    b.caption:SetText(label)
    function b:Sync() self.check:SetShown(get()) end
    b:SetScript("OnClick", function(self) set(not get()); self:Sync(); ns.UI:Refresh() end)
    return b
end

local function money(v) return ns:Money(v) end

local function learnText(e)
    if e.learned then return "|cff666666known|r" end
    local cost = e.learnCost and ns:Money(e.learnCost) or "?"
    if e.learnHow == "ah" then return ("|cffffd100AH|r %s"):format(cost) end
    local how = e.learnHow == "vendor" and "Vendor" or "Trainer"
    return ("|cff9fd0ff%s|r %s"):format(how, cost)
end

---------------------------------------------------------------------------
-- Tab definitions: columns { title, width, justify, render(e), sort(e) }
---------------------------------------------------------------------------
local function nameOf(e)
    local info = e.recipe.output and ns:ItemInfo(e.recipe.output)
    if info and info.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality] then
        return ITEM_QUALITY_COLORS[info.quality].hex .. (e.recipe.name or info.name) .. "|r"
    end
    return e.recipe.name or "?"
end

-- Role columns follow your scored specs: column i = the i-th scoring key.
local function roleCol(i)
    local function key() return ns.Gear:Roles()[i] end
    return { function() local k = key(); return k and ns.Gear:RoleLabel(k) or "" end, 70, "RIGHT", function(e)
        local role = key()
        local r = e.roles and e.roles[role]
        if not r then return "|cff444444--|r" end
        return ns.Gear.PctText(r)
    end, function(e)
        local role = key()
        local r = e.roles and role and e.roles[role]
        if not r then return -math.huge end
        return r.empty and math.huge or (r.pct or 0)
    end }
end

local TABS = {
    {
        key = "profit", label = "Profit",
        fetch = function(p) return ns:GetProfitable(p) end,
        empty = "No profitable crafts found. Run an Auctionator scan, then open your professions.",
        cols = {
            { "Craft", 270, "LEFT", nameOf, function(e) return e.recipe.name or "" end },
            { "Cost", 95, "RIGHT", function(e) return money(e.cost) end, function(e) return e.cost end },
            { "Value", 95, "RIGHT", function(e) return money(e.value) end, function(e) return e.value or 0 end },
            { "Profit", 95, "RIGHT", function(e) return money(e.profit) end, function(e) return e.profit or 0 end },
            { "Margin", 60, "RIGHT", function(e) return ("%d%%"):format(math.floor((e.margin or 0) * 100)) end, function(e) return e.margin or 0 end },
            { "Learn", 110, "RIGHT", learnText, function(e) return e.learnCost or 0 end },
        },
    },
    {
        key = "skill", label = "Skill Up",
        fetch = function(p) return ns:GetSkillUps(p) end,
        empty = "Nothing found that gives skill. Open the profession window to scan recipes.",
        cols = {
            { "Recipe", 250, "LEFT", function(e)
                local c = DIFF_COLOR[e.recipe.difficulty] or "ffffff"
                local tag = ""
                if ns.settings.guides and ns.Guides and ns.Guides:IsCurrent(e.prof.name, e.recipe.name, e.prof.skill) then
                    tag = " |cffba73ff[guide]|r"
                end
                return ("|cff%s%s|r%s"):format(c, e.recipe.name or "?", tag)
            end, function(e) return e.recipe.name or "" end },
            { "Color", 60, "CENTER", function(e)
                local d = e.recipe.difficulty
                return ("|cff%s%s|r"):format(DIFF_COLOR[d] or "ffffff", DIFF_NAME[d] or "?")
            end, function(e) return e.recipe.difficulty or 9 end },
            { "Pts/craft", 65, "RIGHT", function(e) return ("%.2f"):format(e.chance) end, function(e) return e.chance end },
            { "Net/craft", 95, "RIGHT", function(e) return money(e.netPerCraft) end, function(e) return e.netPerCraft end },
            { "Per point", 95, "RIGHT", function(e) return money(e.perPoint) end, function(e) return e.perPoint end },
            { "Learn", 120, "RIGHT", learnText, function(e) return e.learnCost or 0 end },
        },
    },
    {
        key = "upgrades", label = "Upgrades",
        fetch = function(p) return ns:GetUpgrades(p) end,
        empty = "No craftable upgrades found for your current gear.",
        cols = {
            { "Item", 200, "LEFT", function(e) return e.item.link or nameOf(e) end, function(e) return e.item.name or "" end },
            { "Slot", 70, "LEFT", function(e) return ns.Gear.SLOT_NAMES[e.slot] or "" end, function(e) return e.slot or 0 end },
            roleCol(1), roleCol(2), roleCol(3),
            { "Mats", 90, "RIGHT", function(e)
                if not e.complete then return "|cffe0a040partial|r " .. money(e.cost) end
                return money(e.cost)
            end, function(e) return e.cost end },
            { "Learn", 130, "RIGHT", learnText, function(e) return e.learnCost or 0 end },
        },
    },
}

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------
local UI = CreateFrame("Frame", "WoWForDummiesFrame", UIParent, "BackdropTemplate")
ns.UI = UI
UI:SetSize(W, H)
UI:SetPoint("CENTER")
UI:SetFrameStrata("HIGH")
UI:SetMovable(true); UI:EnableMouse(true); UI:SetClampedToScreen(true)
UI:RegisterForDrag("LeftButton")
UI:SetScript("OnDragStart", UI.StartMoving)
UI:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.settings.pos = { p, rp, x, y }
end)
Th:Window(UI)
UI:Hide()
tinsert(UISpecialFrames, "WoWForDummiesFrame") -- Esc closes

-- accent line
local bar = UI:CreateTexture(nil, "ARTWORK")
bar:SetColorTexture(A[1], A[2], A[3], 1)
Th:OnChange(function() bar:SetColorTexture(A[1], A[2], A[3], 1) end)
bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(2)

local title = text(UI, 15)
title:SetPoint("TOPLEFT", 14, -12)
local function paintTitle() title:SetText(Th.AC() .. "Forge|r" .. Th:Esc("text") .. "wise|r") end
paintTitle(); Th:OnChange(paintTitle)

local close = button(UI, "x", 22, 22)
close:SetPoint("TOPRIGHT", -8, -8)
close:SetScript("OnClick", function() UI:Hide() end)

-- tabs
UI.tabButtons = {}
local prev
for i, tab in ipairs(TABS) do
    local b = button(UI, tab.label, 90, 24)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 162, -8) end
    b:SetScript("OnClick", function() UI:SetTab(i) end)
    UI.tabButtons[i] = b
    prev = b
end

-- Profession tabs: one per cached profession + "Both"/"All" to combine them.
-- Default: the profession window you have open. "Both" is remembered until you
-- pick a single profession again.
local profBar = CreateFrame("Frame", nil, UI)
profBar:SetPoint("TOPLEFT", 14, -44)
profBar:SetSize(10, 22)
profBar.buttons = {}

local function profButton(i)
    local b = profBar.buttons[i]
    if b then return b end
    b = button(profBar, "", 80, 22)
    b:SetScript("OnClick", function(self)
        if self.key == false then
            ns.settings.listScope = "all"
            UI.prof = nil
        else
            ns.settings.listScope = "current"
            UI.prof = self.key
        end
        UI.offset = 0
        UI:Refresh()
    end)
    profBar.buttons[i] = b
    return b
end

function UI:LayoutProfTabs()
    local names = {}
    for name in pairs(ns.char.professions or {}) do table.insert(names, name) end
    table.sort(names, function(a, b)
        -- the open profession first, then alphabetical
        if a == ns.currentProf then return true end
        if b == ns.currentProf then return false end
        return a < b
    end)
    local entries = {}
    for _, n in ipairs(names) do table.insert(entries, { label = n, key = n }) end
    if #names > 1 then table.insert(entries, { label = #names == 2 and "Both" or "All", key = false }) end

    local x = 0
    for i, e in ipairs(entries) do
        local b = profButton(i)
        b.key = e.key
        b.label:SetText(e.label)
        b:SetWidth(math.max(56, math.floor((b.label:GetStringWidth() or 60) + 20)))
        b:ClearAllPoints(); b:SetPoint("LEFT", profBar, "LEFT", x, 0)
        local active = (e.key == false and ns.settings.listScope == "all") or (e.key ~= false and ns.settings.listScope ~= "all" and e.key == self.prof)
        b:SetActive(active)
        b:Show()
        x = x + b:GetWidth() + 4
    end
    for i = #entries + 1, #profBar.buttons do profBar.buttons[i]:Hide() end
    profBar:SetWidth(math.max(10, x - 4))
end

-- Decide which profession the list shows.
function UI:ResolveProf()
    if ns.settings.listScope == "all" then
        self.prof = nil
        self.lastCurrent = ns.currentProf
        return
    end
    -- follow the profession window when it changes
    if ns.currentProf and ns.currentProf ~= self.lastCurrent then
        self.prof = ns.currentProf
    end
    self.lastCurrent = ns.currentProf
    if not self.prof or not ns.char.professions[self.prof] then
        self.prof = ns.currentProf
        if not self.prof then for name in pairs(ns.char.professions) do self.prof = name; break end end
    end
end

local learnToggle = toggle(UI, "Include learnable recipes",
    function() return ns.settings.includeLearnable end,
    function(v) ns.settings.includeLearnable = v end)
learnToggle:SetPoint("LEFT", profBar, "RIGHT", 14, 0)

local ownedToggle = toggle(UI, "Bag mats free",
    function() return ns.settings.ownedMatsFree end,
    function(v) ns.settings.ownedMatsFree = v end)
ownedToggle:SetPoint("LEFT", learnToggle.caption, "RIGHT", 16, 0)

-- search box
local search = CreateFrame("EditBox", nil, UI, "BackdropTemplate")
search:SetSize(150, 22)
search:SetPoint("TOPRIGHT", -38, -9) -- title bar, left of the close button
flat(search, "input")
search:SetFont(STANDARD_TEXT_FONT, 12, "")
search:SetTextInsets(6, 6, 0, 0)
search:SetAutoFocus(false)
search.hint = text(search, 12); search.hint:SetPoint("LEFT", 6, 0)
search.hint:SetText("|cff666666Search...|r")
search:SetScript("OnEscapePressed", search.ClearFocus)
search:SetScript("OnEnterPressed", search.ClearFocus)
search:SetScript("OnTextChanged", function(self)
    self.hint:SetShown(self:GetText() == "")
    UI.filter = self:GetText():lower()
    UI:Render()
end)

-- list area
local list = CreateFrame("Frame", nil, UI, "BackdropTemplate")
list:SetPoint("TOPLEFT", 10, -74)
list:SetPoint("BOTTOMRIGHT", -10, 34)
flat(list, "inset")

-- header
local header = CreateFrame("Frame", nil, list)
header:SetPoint("TOPLEFT", 1, -1); header:SetPoint("TOPRIGHT", -12, -1); header:SetHeight(22)
local hbg = header:CreateTexture(nil, "BACKGROUND"); hbg:SetAllPoints()
local function paintHeader() local c = Th.C.raised; hbg:SetColorTexture(c[1], c[2], c[3], 1) end
paintHeader(); Th:OnChange(paintHeader)
header.cells = {}
for c = 1, 7 do
    local hb = CreateFrame("Button", nil, header)
    hb:SetHeight(22)
    hb.fs = text(hb, 11, nil, "accent"); hb.fs:SetAllPoints()
    hb:SetScript("OnClick", function()
        if UI.sortCol == c then UI.sortDesc = not UI.sortDesc else UI.sortCol, UI.sortDesc = c, true end
        UI:Render()
    end)
    header.cells[c] = hb
end

-- rows
UI.rows = {}
for i = 1, NUM_ROWS do
    local row = CreateFrame("Button", nil, list)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", 1, -23 - (i - 1) * ROW_H)
    row:SetPoint("TOPRIGHT", -12, -23 - (i - 1) * ROW_H)
    row.bg = row:CreateTexture(nil, "BACKGROUND"); row.bg:SetAllPoints()
    local function stripe() local c = Th.C.hover; row.bg:SetColorTexture(c[1], c[2], c[3], (i % 2 == 0) and (c[4] or 0.05) * 0.5 or 0) end
    stripe(); Th:OnChange(stripe)
    row.hl = row:CreateTexture(nil, "HIGHLIGHT"); row.hl:SetAllPoints()
    row.hl:SetColorTexture(A[1], A[2], A[3], 0.12)
    Th:OnChange(function() row.hl:SetColorTexture(A[1], A[2], A[3], 0.12) end)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_H - 4, ROW_H - 4); row.icon:SetPoint("LEFT", 6, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.cells = {}
    for c = 1, 7 do row.cells[c] = text(row, 12) end
    row:RegisterForClicks("LeftButtonUp")
    row:SetScript("OnEnter", function(self) UI:ShowTooltip(self) end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnClick", function(self) UI:ClickRow(self) end)
    UI.rows[i] = row
end

-- scrollbar
local slider = CreateFrame("Slider", nil, list, "BackdropTemplate")
slider:SetPoint("TOPRIGHT", -2, -2); slider:SetPoint("BOTTOMRIGHT", -2, 2); slider:SetWidth(8)
slider:SetOrientation("VERTICAL")
flat(slider, "inset")
slider:SetThumbTexture("Interface\\Buttons\\WHITE8x8")
local thumb = slider:GetThumbTexture()
thumb:SetVertexColor(A[1], A[2], A[3], 0.7); thumb:SetSize(8, 40)
Th:OnChange(function() thumb:SetVertexColor(A[1], A[2], A[3], 0.7) end)
slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
slider:SetMinMaxValues(0, 0); slider:SetValue(0)
slider:SetScript("OnValueChanged", function(_, v)
    v = math.floor(v + 0.5)
    if v ~= UI.offset then UI.offset = v; UI:Render(true) end
end)
list:EnableMouseWheel(true)
list:SetScript("OnMouseWheel", function(_, delta)
    local lo, hi = slider:GetMinMaxValues()
    slider:SetValue(math.max(lo, math.min(hi, (UI.offset or 0) - delta * 3)))
end)

-- footer
local status = text(UI, 11)
status:SetPoint("BOTTOMLEFT", 14, 12)
status:SetPoint("RIGHT", UI, "RIGHT", -110, 0)
Th:Style(status, nil, "muted")

local rescan = button(UI, "Rescan", 80, 20)
rescan:SetPoint("BOTTOMRIGHT", -12, 8)
rescan:SetScript("OnClick", function() ns:ScanTradeSkill(); UI:Refresh() end)

local emptyText = text(list, 12, "CENTER")
emptyText:SetPoint("CENTER")
Th:Style(emptyText, nil, "muted")

---------------------------------------------------------------------------
-- Behavior
---------------------------------------------------------------------------
function UI:SetTab(i)
    self.tab = i
    self.sortCol, self.sortDesc = nil, nil
    self.offset = 0
    for j, b in ipairs(self.tabButtons) do b:SetActive(j == i) end
    self:Refresh()
end

function UI:Toggle()
    if self:IsShown() then self:Hide() else self:Show() end
end

UI:SetScript("OnShow", function(self)
    self.lastCurrent = nil -- re-follow whatever profession window is open now
    if not self.tab then self:SetTab(1) else self:Refresh() end
end)

function UI:Refresh()
    if not self:IsShown() or not ns.char then return end
    return ns:Timed("fullList", UI.RefreshNow, self)
end

function UI:RefreshNow()
    local tab = TABS[self.tab or 1]
    self:ResolveProf()
    local ok, data = pcall(tab.fetch, self.prof)
    if not ok then geterrorhandler()(data); data = {} end
    self.data = data
    self:Render()
end

function UI:Render(keepOffset)
    local tab = TABS[self.tab or 1]
    self:LayoutProfTabs()
    learnToggle:Sync(); ownedToggle:Sync()

    -- filter + sort
    local rows = {}
    local f = self.filter
    for _, e in ipairs(self.data or {}) do
        if not f or f == "" or (e.recipe.name or ""):lower():find(f, 1, true) then table.insert(rows, e) end
    end
    if self.sortCol then
        local key, desc = tab.cols[self.sortCol][5], self.sortDesc
        table.sort(rows, function(a, b)
            local x, y = key(a), key(b)
            if desc then return x > y end
            return x < y
        end)
    end
    self.view = rows

    -- header
    local x = 0
    for c, hb in ipairs(header.cells) do
        local col = tab.cols[c]
        hb:SetShown(col ~= nil)
        if col then
            hb:ClearAllPoints(); hb:SetPoint("LEFT", header, "LEFT", x + 6, 0); hb:SetWidth(col[2] - 8)
            local arrow = (self.sortCol == c) and (self.sortDesc and " v" or " ^") or ""
            hb.fs:SetJustifyH(col[3]); hb.fs:SetText((type(col[1]) == "function" and col[1]() or col[1]) .. arrow)
            x = x + col[2]
        end
    end

    -- scroll range
    local maxOff = math.max(0, #rows - NUM_ROWS)
    if not keepOffset then self.offset = math.min(self.offset or 0, maxOff) end
    slider:SetMinMaxValues(0, maxOff)
    slider:SetShown(maxOff > 0)
    if not keepOffset then slider:SetValue(self.offset) end

    for i, row in ipairs(self.rows) do
        local e = rows[i + (self.offset or 0)]
        row.entry = e
        row:SetShown(e ~= nil)
        if e then
            local icon = e.recipe.icon
            if e.recipe.output then icon = C_Item.GetItemIconByID(e.recipe.output) or icon end
            row.icon:SetTexture(icon or 134400)
            local cx = 0
            for c, fs in ipairs(row.cells) do
                local col = tab.cols[c]
                fs:SetShown(col ~= nil)
                if col then
                    local pad = (c == 1) and (ROW_H + 4) or 0
                    fs:ClearAllPoints()
                    fs:SetPoint("LEFT", row, "LEFT", cx + 6 + pad, 0)
                    fs:SetWidth(col[2] - 8 - pad)
                    fs:SetJustifyH(col[3])
                    local ok, s = pcall(col[4], e)
                    fs:SetText(ok and s or "")
                    cx = cx + col[2]
                end
            end
        end
    end

    emptyText:SetShown(#rows == 0)
    emptyText:SetText(tab.empty)

    -- status line
    local nProf, nRec = 0, 0
    for _, p in pairs(ns.char.professions) do nProf = nProf + 1; nRec = nRec + (p.count or 0) end
    local parts = {}
    table.insert(parts, ns:HasAuctionator() and "|cff60d060Auctionator|r" or "|cffe05555Auctionator not found|r")
    if ns.PriceShare then table.insert(parts, ns.PriceShare:RefreshedText(true)) end
    if (self.tab or 1) == 3 then
        local spec, role = ns.Gear:ActiveSpec()
        local roles = {}
        for _, r in ipairs(ns.Gear:Roles()) do table.insert(roles, ns.Gear:RoleLabel(r)) end
        table.insert(parts, "roles: " .. table.concat(roles, "/") .. (spec and (" · spec " .. spec) or ""))
    end
    table.insert(parts, ("%d professions, %d recipes cached"):format(nProf, nRec))
    table.insert(parts, ("%d results"):format(#rows))
    status:SetText(table.concat(parts, "  ·  "))
end

function UI:ShowTooltip(row)
    local e = row.entry
    if not e then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if e.recipe.output then GameTooltip:SetItemByID(e.recipe.output) else GameTooltip:SetText(e.recipe.name or "?") end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine((ns.Theme.AC() .. "Forgewise|r  ") .. (e.prof.name or ""))
    for _, rg in ipairs(e.recipe.reagents or {}) do
        local name = C_Item.GetItemNameByID(rg.id) or ("item:" .. rg.id)
        local unit, src = ns:ReagentUnitCost(rg.id)
        local have = C_Item.GetItemCount(rg.id, true, false, true) or 0
        local left = ("%dx %s |cff888888(have %d)|r"):format(rg.qty, name, have)
        local right = unit and (ns:Money(unit * rg.qty) .. (src == "vendor" and " |cff9fd0ffV|r" or "")) or "|cffe05555no price|r"
        GameTooltip:AddDoubleLine(left, right, 0.85, 0.85, 0.85)
    end
    GameTooltip:AddDoubleLine("Mats total", ns:Money(e.cost), 1, 1, 1)
    if e.value then
        local suffix = e.valueSrc == "vendor" and " (vendor)" or (e.valueSrc == "de" and " (disenchant mats)" or " (AH, after cut)")
        local yield = e.yield ~= 1 and (" x%.1f"):format(e.yield) or ""
        GameTooltip:AddDoubleLine("Sells for" .. yield .. suffix, ns:Money(e.value), 1, 1, 1)
    end
    if e.crafts and e.crafts > 0 then GameTooltip:AddLine(("You can craft %d now from your bags."):format(e.crafts), 0.5, 0.9, 0.5) end
    if not e.learned then
        GameTooltip:AddLine(("Not known — get it from %s%s"):format(e.learnHow == "ah" and "the AH" or (e.learnHow or "?"),
            e.reqSkill and (" at skill " .. e.reqSkill) or ""), 0.62, 0.82, 1)
        if e.recipe.sourceText then GameTooltip:AddLine(e.recipe.sourceText, 0.6, 0.6, 0.6, true) end
    end
    GameTooltip:AddLine("Click: open recipe  ·  Shift-click: link", 0.45, 0.45, 0.45)
    GameTooltip:Show()
end

function UI:ClickRow(row)
    local e = row.entry
    if not e then return end
    if IsModifiedClick("CHATLINK") and e.recipe.output then
        local info = ns:ItemInfo(e.recipe.output)
        if info and info.link then
            if ChatFrameUtil and ChatFrameUtil.InsertLink then ChatFrameUtil.InsertLink(info.link)
            elseif ChatEdit_InsertLink then ChatEdit_InsertLink(info.link) end
        end
        return
    end
    if C_TradeSkillUI and C_TradeSkillUI.OpenRecipe then
        pcall(C_TradeSkillUI.OpenRecipe, e.recipeID)
    end
end

---------------------------------------------------------------------------
-- Launcher button on the profession window
---------------------------------------------------------------------------
-- Small tab on the profession window's right edge. Only shown while the picks
-- panel is closed (the panel has its own "full list" link). Left-click: reopen
-- picks. Right-click: full window.
local function attachLauncher()
    local pf = ProfessionsFrame or TradeSkillFrame
    if not pf or UI.launcher then return end
    local b = button(pf, "Forgewise", 118, 22)
    local o = ns.settings.picksOffset or (ns.Highlight and ns.Highlight.DEFAULT_OFFSET) or { 46, 0 }
    b:SetPoint("TOPLEFT", pf, "TOPRIGHT", o[1], o[2] - 2)
    b:SetFrameLevel(pf:GetFrameLevel() + 40)
    Th:Style(b.label, nil, "accent")
    b.logo = b:CreateTexture(nil, "OVERLAY"); b.logo:SetSize(16, 16); b.logo:SetPoint("LEFT", 5, 0); b.logo:SetTexture(ns.ICON)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then UI:Toggle(); return end
        ns.settings.showPanel = true
        if ns.Highlight then ns.Highlight:Update(true) end
    end)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Forgewise")
        GameTooltip:AddLine("Left-click: show picks", 1, 1, 1)
        GameTooltip:AddLine("Right-click: full window", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    UI.launcher = b
    UI:UpdateLauncher()
end

function UI:UpdateLauncher()
    local pf = ProfessionsFrame or TradeSkillFrame
    local b = UI.launcher
    if not b then return end
    local panel = _G.WoWForDummiesPicks
    b:SetShown(not (panel and panel:IsShown()))
end

ns:WhenReady(function()
    local pos = ns.settings.pos
    if pos then UI:ClearAllPoints(); UI:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) end
    if EventUtil and EventUtil.ContinueOnAddOnLoaded then
        EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", attachLauncher)
    end
end)
ns:On("TRADE_SKILL_SHOW", function() attachLauncher() end)
