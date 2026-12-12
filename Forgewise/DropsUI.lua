-- Forgewise: "Lookup drops" window, target button, loot tracker, mob tooltip
local _, ns = ...
local UI = {}
ns.DropsUI = UI
local D = ns.Drops

local A = ns.Theme.A
local W, ROWS, ROW_H = 300, 13, 20

local Th = ns.Theme
local function txt(parent, size, justify, role)
    return Th:Text(parent, size or 11, role or "text", justify)
end
local function money(c, short) return ns:Money(math.floor((c or 0) + 0.5), short) end
local QC = function(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end
local function pctText(p)
    if p >= 0.995 then return "100%" end
    if p >= 0.1 then return ("%d%%"):format(math.floor(p * 100 + 0.5)) end
    if p >= 0.01 then return ("%.1f%%"):format(p * 100) end
    if p >= 0.001 then return ("%.2f%%"):format(p * 100) end
    return "<0.1%"
end
UI.PctText = pctText

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local F
local TABS = {
    { key = "drops", label = "Drops" },
    { key = "quest", label = "Quest", setting = "dropQuestTab" },
    { key = "once", label = "One-time", setting = "dropOneTimeTab" },
    { key = "life", label = "Lifetime", setting = "lifetimeLoot" },
    { key = "dungeon", label = "Dungeon", setting = "dropDungeonTab", when = function() return UI.DungeonLoot() ~= nil end },
}
local TAB_BY_KEY = {}
for _, t in ipairs(TABS) do TAB_BY_KEY[t.key] = t end
local BOX_LABELS = {
    default = { "AH value", "Vendor value", "Per kill" },
    life = { "AH value", "Vendor value", "Coins" },
}

local function tabOn(t)
    if t.when and not t.when() then return false end
    return not t.setting or ns.settings[t.setting] ~= false
end

local function build()
    F = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    Th:Window(F)
    F:SetSize(W, 420)
    F:SetFrameStrata("MEDIUM"); F:SetToplevel(true); F:SetClampedToScreen(true)
    F:EnableMouse(true); F:SetMovable(true); F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving)
    F:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        ns.settings.dropPos = { p, rp, x, y }
    end)
    _G.WoWForDummiesDrops = F
    if UISpecialFrames then table.insert(UISpecialFrames, "WoWForDummiesDrops") end
    local pos = ns.settings.dropPos
    if pos then F:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    elseif TargetFrame then F:SetPoint("TOPLEFT", TargetFrame, "BOTTOMLEFT", 10, -10)
    else F:SetPoint("CENTER", 250, 0) end

    -- header
    F.title = txt(F, 13); F.title:SetPoint("TOPLEFT", 10, -9); F.title:SetPoint("RIGHT", -78, 0); F.title:SetWordWrap(false)
    F.sub = txt(F, 10, nil, "dim"); F.sub:SetPoint("TOPLEFT", 10, -26); F.sub:SetPoint("RIGHT", -10, 0)
    -- dungeons: "could be one of these" switcher
    F.cand = CreateFrame("Button", nil, F); F.cand:SetSize(70, 16)
    F.cand.t = txt(F.cand, 10, "RIGHT"); F.cand.t:SetAllPoints()
    F.cand:SetScript("OnClick", function() UI:NextCandidate() end)
    F.cand:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText("Which mob is it?")
        GameTooltip:AddLine("Inside dungeons the game hides which mob you're targeting. These mobs here match its level and type. Click to see the next one.", 1, 1, 1, true)
        for i, id in ipairs(UI.cands or {}) do
            local c = D:Classic(id)
            GameTooltip:AddLine((i == UI.candIdx and "> " or "   ") .. ((c and c.name) or tostring(id)), 0.9, 0.82, 0.5)
        end
        GameTooltip:Show()
    end)
    F.cand:SetScript("OnLeave", function() GameTooltip:Hide() end)
    F.cand:Hide()
    local close = CreateFrame("Button", nil, F); close:SetSize(18, 18); close:SetPoint("TOPRIGHT", -6, -6)
    close.t = txt(close, 13, "CENTER"); close.t:SetAllPoints(); close.t:SetText("x")
    close:SetScript("OnClick", function() F:Hide() end)
    local find = CreateFrame("Button", nil, F); find:SetSize(18, 18); find:SetPoint("RIGHT", close, "LEFT", -4, 0)
    find.t = find:CreateTexture(nil, "ARTWORK"); find.t:SetAllPoints(); find.t:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    find:SetScript("OnClick", function() UI:ToggleSearch() end)
    find:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Find an item")
        GameTooltip:AddLine("See which mobs drop it, and how often.", 1, 1, 1, true); GameTooltip:Show()
    end)
    find:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local wh = CreateFrame("Button", nil, F); wh:SetSize(24, 18); wh:SetPoint("RIGHT", find, "LEFT", -4, 0)
    wh.t = txt(wh, 11, "CENTER", "accent"); wh.t:SetAllPoints(); wh.t:SetText("WH")
    wh:SetScript("OnClick", function()
        if UI.searchItem and F.search:IsShown() then UI:ShowLink("item", UI.searchItem)
        elseif UI.npc and UI.tab ~= "life" and UI.tab ~= "session" then UI:ShowLink("npc", UI.npc, UI.npcName)
        else ns:Print("Pick a mob or an item first, or Alt-click any row.") end
    end)
    wh:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Open on Wowhead")
        GameTooltip:AddLine("Current WoW Forever drop rates for this mob (or item). Alt-click any row for that item or mob.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    wh:SetScript("OnLeave", function() GameTooltip:Hide() end)
    F.wh = wh

    -- value boxes
    F.boxes = {}
    for i, def in ipairs({ { "ah", "AH value", "dropShowAH" }, { "vendor", "Vendor value", "dropShowVendor" }, { "ev", "Per kill", "dropShowEV" } }) do
        local b = CreateFrame("Frame", nil, F, "BackdropTemplate"); Th:Paint(b, "panel")
        b:SetHeight(36)
        b.label = txt(b, 9, "CENTER", "muted"); b.label:SetPoint("TOP", 0, -4); b.label:SetText(def[2])
        b.value = txt(b, 12, "CENTER"); b.value:SetPoint("BOTTOM", 0, 5)
        b.key, b.setting = def[1], def[3]
        b:EnableMouse(true)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            local tips = {
                ah = "Expected Auction House value of one kill's drops (after the AH cut). Items without a known AH price aren't counted.",
                vendor = "What one kill's drops sell to a vendor for, plus coins.",
                ev = "Expected value of one kill: each item at the better of AH or vendor price, times its drop chance, plus coins. Quest and one-time items aren't counted.",
            }
            if self.life then
                local lt = { ah = "Everything looted, with each item at its Auction House price after the cut (vendor price if it can't be sold there), plus coins.",
                    vendor = "Everything looted at vendor price, plus coins.", ev = "Coins looted." }
                GameTooltip:SetText(self.label:GetText()); GameTooltip:AddLine(lt[def[1]], 1, 1, 1, true); GameTooltip:Show()
                return
            end
            GameTooltip:SetText(def[2]); GameTooltip:AddLine(tips[def[1]], 1, 1, 1, true)
            if F.res and F.res.ttk and def[1] == "ev" then
                GameTooltip:AddLine(("~%s per minute at your average %ds kill time"):format(money(F.ev / F.res.ttk * 60, true), math.floor(F.res.ttk)), 0.5, 1, 0.5, true)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        F.boxes[i] = b
    end

    -- search box (reverse lookup)
    F.search = CreateFrame("EditBox", nil, F, "BackdropTemplate")
    Th:Paint(F.search, "input")
    Th:Style(F.search, 11, "text"); F.search:SetTextInsets(6, 6, 0, 0)
    F.search:SetAutoFocus(false); F.search:SetHeight(22)
    F.search:SetPoint("TOPLEFT", 8, -42); F.search:SetPoint("TOPRIGHT", -8, -42)
    F.search:SetScript("OnEscapePressed", function(self) self:ClearFocus(); UI:ToggleSearch(false) end)
    F.search:SetScript("OnTextChanged", function(self, user) if user then UI.searchItem = nil; UI:Refresh() end end)
    F.search.hint = txt(F.search, 11, nil, "muted"); F.search.hint:SetPoint("LEFT", 7, 0)
    F.search.hint:SetText("Item name, or shift-click an item")
    F.search:Hide()

    -- tabs
    F.tabs = {}
    for i, t in ipairs(TABS) do
        local b = CreateFrame("Button", nil, F)
        b:SetHeight(18)
        b.t = txt(b, 11, "CENTER"); b.t:SetAllPoints(); b.t:SetText(t.label)
        b.line = b:CreateTexture(nil, "ARTWORK"); b.line:SetColorTexture(A[1], A[2], A[3], 1)
        Th:OnChange(function() b.line:SetColorTexture(A[1], A[2], A[3], 1) end)
        b.line:SetPoint("BOTTOMLEFT", 4, 0); b.line:SetPoint("BOTTOMRIGHT", -4, 0); b.line:SetHeight(2)
        b.key = t.key
        b:SetScript("OnClick", function() UI.tab = t.key; UI:Refresh() end)
        F.tabs[i] = b
    end

    -- Lifetime tab: view + scope chips
    F.chips = CreateFrame("Frame", nil, F)
    F.chips:SetHeight(20)
    F.chips.b = {}
    local CHIPS = {
        { "Items", function() UI.lifeView = "items"; UI.lifeMob = nil; UI.lifeAll = true end, function() return (UI.lifeView or "items") == "items" and not UI.lifeMob end },
        { "By mob", function() UI.lifeView = "mobs"; UI.lifeMob = nil; UI.lifeAll = true end, function() return UI.lifeView == "mobs" or UI.lifeMob ~= nil end },
        { "Character", function() UI.lifeScope = "char" end, function() return (UI.lifeScope or "char") == "char" end },
        { "Account", function() UI.lifeScope = "account" end, function() return UI.lifeScope == "account" end },
    }
    for i, c in ipairs(CHIPS) do
        local b = Th:Button(F.chips, c[1], 66, "button", 18)
        Th:Style(b.t, 10)
        b:SetPoint("LEFT", (i - 1) * 70 + (i > 2 and 4 or 0), 0)
        b.isOn = c[3]
        b:SetScript("OnClick", function() c[2](); UI.offset = 0; UI:Refresh() end)
        F.chips.b[i] = b
    end
    F.chips:Hide()

    -- large icon beside the item tooltip
    F.big = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    F.big:SetSize(46, 46); F.big:SetFrameStrata("TOOLTIP")
    F.big:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
    F.big.tex = F.big:CreateTexture(nil, "ARTWORK"); F.big.tex:SetPoint("TOPLEFT", 2, -2); F.big.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    F.big.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    F.big:Hide()

    -- list
    F.list = CreateFrame("Frame", nil, F)
    F.list:SetPoint("LEFT", 6, 0); F.list:SetPoint("RIGHT", -6, 0)
    F.list:SetHeight(ROWS * ROW_H)
    F.list:EnableMouseWheel(true)
    F.list:SetScript("OnMouseWheel", function(_, d) UI.offset = math.max(0, (UI.offset or 0) - d * 3); UI:Refresh() end)
    F.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Button", nil, F.list)
        r:SetHeight(ROW_H); r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H); r:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW_H)
        r.hl = Th:Hover(r)
        r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("LEFT", 3, 0)
        r.mark = txt(r, 11, "CENTER"); r.mark:SetPoint("LEFT", r.icon, "RIGHT", 2, 0); r.mark:SetWidth(12)
        r.name = txt(r, 11); r.name:SetPoint("LEFT", r.mark, "RIGHT", 1, 0); r.name:SetPoint("RIGHT", -96, 0); r.name:SetWordWrap(false)
        r.chance = txt(r, 11, "RIGHT"); r.chance:SetPoint("RIGHT", -52, 0); r.chance:SetWidth(42)
        r.value = txt(r, 10, "RIGHT"); r.value:SetPoint("RIGHT", -3, 0); r.value:SetWidth(50)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnEnter", function(self) UI:RowTooltip(self) end)
        r:SetScript("OnLeave", function() GameTooltip:Hide(); F.big:Hide() end)
        r:SetScript("OnClick", function(self, btn) UI:RowClick(self, btn) end)
        F.rows[i] = r
    end
    F.empty = txt(F.list, 11, "CENTER"); F.empty:SetPoint("TOPLEFT", 10, -30); F.empty:SetPoint("TOPRIGHT", -10, -30)
    Th:Style(F.empty, nil, "dim"); F.empty:SetJustifyV("TOP")
    F.foot = txt(F, 10, nil, "muted"); F.foot:SetPoint("BOTTOMLEFT", 10, 7); F.foot:SetPoint("BOTTOMRIGHT", -10, 7)
    -- Drops tab sort: value per kill -> item value -> chance (world drops always stay at the bottom)
    F.sort = CreateFrame("Button", nil, F); F.sort:SetSize(130, 14); F.sort:SetPoint("BOTTOMRIGHT", -10, 6)
    F.sort.t = txt(F.sort, 10, "RIGHT"); F.sort.t:SetAllPoints()
    F.sort:SetScript("OnClick", function() UI:NextSort() end)
    F.sort:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Sort drops")
        GameTooltip:AddLine("Value per kill: chance x price. Item value: priciest item first. Chance: most likely first. World drops stay at the bottom.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    F.sort:SetScript("OnLeave", function() GameTooltip:Hide() end)
    F.sort:Hide()
    F:Hide()
end

-- Shift-clicking an item while the search box is open searches for it
if hooksecurefunc and ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", function(link)
    if F and F:IsShown() and F.search:IsShown() and F.search:HasFocus() and type(link) == "string" then
        local id = link:match("item:(%d+)")
        if id then UI.searchItem = tonumber(id); F.search:SetText(C_Item.GetItemNameByID and C_Item.GetItemNameByID(UI.searchItem) or ""); UI:Refresh() end
    end
end) end

---------------------------------------------------------------------------
-- What do we care about? (highlights)
---------------------------------------------------------------------------
local function interest(itemID)
    if ns.settings.dropHighlight == false then return nil end
    if ns.Rolls and ns.Rolls.IsWatched and ns.Rolls:IsWatched("item:" .. itemID) then return "|cffffd100*|r", "Tracked item" end
    if ns.Gear and ns.Gear.Compare and ns.Gear.BestUpgrade then
        local link = select(2, C_Item.GetItemInfo(itemID))
        if link and select(4, C_Item.GetItemInfoInstant(link)) ~= "" then
            local ok, best = pcall(function() return ns.Gear:BestUpgrade(ns.Gear:Compare(link)) end)
            if ok and best and best.r then
                local pct = best.r.empty and "empty slot" or ("+%.1f%%"):format((best.r.pct or 0) * 100)
                return "|cff40ff40^|r", ("Upgrade for %s: %s"):format(ns.Gear:RoleLabel(best.role), pct)
            end
        end
    end
    if ns.UsedAsReagent and ns.UsedAsReagent(itemID) then return "|cff33a0ffR|r", "Used in one of your recipes" end
end
UI.Interest = interest

---------------------------------------------------------------------------
-- Rendering
---------------------------------------------------------------------------
local function rowH() return ns.settings.compactDrops and 17 or ROW_H end

local function layout()
    -- compact mode: slimmer value boxes and rows
    local compact = ns.settings.compactDrops and true or false
    if F.compact ~= compact then
        F.compact = compact
        for _, b in ipairs(F.boxes) do
            b:SetHeight(compact and 22 or 36)
            b.label:ClearAllPoints(); b.value:ClearAllPoints()
            if compact then
                b.label:SetPoint("LEFT", 6, 0); b.value:SetPoint("RIGHT", -6, 0)
                b.label:SetJustifyH("LEFT"); b.value:SetJustifyH("RIGHT")
            else
                b.label:SetPoint("TOP", 0, -4); b.value:SetPoint("BOTTOM", 0, 5)
                b.label:SetJustifyH("CENTER"); b.value:SetJustifyH("CENTER")
            end
        end
        local h = rowH()
        for i, r in ipairs(F.rows) do
            r:SetHeight(h); r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -(i - 1) * h); r:SetPoint("TOPRIGHT", 0, -(i - 1) * h)
        end
        F.list:SetHeight(ROWS * h)
    end
    -- value boxes that are on
    local shown = {}
    local life = UI.tab == "life" and not F.search:IsShown()
    local labels = life and BOX_LABELS.life or BOX_LABELS.default
    for i, b in ipairs(F.boxes) do
        b.label:SetText(labels[i])
        b.life = life
        local on = life or (ns.settings[b.setting] ~= false and not F.search:IsShown() and UI.tab ~= "session")
        if on then shown[#shown + 1] = b else b:Hide() end
    end
    local y = F.search:IsShown() and -70 or -42
    if #shown > 0 then
        local w = (W - 16 - (#shown - 1) * 6) / #shown
        for i, b in ipairs(shown) do
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", 8 + (i - 1) * (w + 6), -42); b:SetWidth(w); b:Show()
        end
        y = compact and -70 or -84
    end
    -- tabs
    local tabs = {}
    for i, t in ipairs(TABS) do if tabOn(t) and not F.search:IsShown() then tabs[#tabs + 1] = F.tabs[i] else F.tabs[i]:Hide() end end
    if #tabs > 1 then
        local tw = (W - 16) / #tabs
        for i, b in ipairs(tabs) do
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", 8 + (i - 1) * tw, y); b:SetWidth(tw); b:Show()
            local on = b.key == UI.tab
            b.line:SetShown(on); b.t:SetTextColor(Th:Color(on and "accentHi" or "muted"))
        end
        y = y - 22
    else
        for _, b in ipairs(tabs) do b:Hide() end
    end
    if life then
        F.chips:ClearAllPoints(); F.chips:SetPoint("TOPLEFT", 8, y - 2); F.chips:SetPoint("TOPRIGHT", -8, y - 2)
        F.chips:Show()
        for _, b in ipairs(F.chips.b) do b:SetKind(b.isOn() and "primary" or "button") end
        y = y - 24
    else
        F.chips:Hide()
    end
    F.list:ClearAllPoints(); F.list:SetPoint("TOPLEFT", 6, y); F.list:SetPoint("TOPRIGHT", -6, y)
    F:SetHeight(-y + ROWS * rowH() + 26)
end

local function setRow(r, d)
    r.data = d
    if not d then r:Hide(); return end
    if d.header then
        r.icon:Hide(); r.hl:SetAlpha(0)
        r.name:SetText(d.name or ""); r.name:SetTextColor(Th:Color("accent"))
        r.mark:SetText(""); r.chance:SetText(d.chance or ""); r.value:SetText("")
        r:Show()
        return
    end
    r.icon:Show(); r.hl:SetAlpha(1)
    r.icon:SetTexture(d.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    r.name:SetText(d.name or "")
    if d.color then r.name:SetTextColor(d.color[1], d.color[2], d.color[3]) else r.name:SetTextColor(Th:Color("text")) end
    r.mark:SetText(d.mark or "")
    r.chance:SetText(d.chance or ""); r.value:SetText(d.value or "")
    r:Show()
end

function UI:Refresh()
    if not F or not F:IsShown() then return end
    if UI.tab and not (TAB_BY_KEY[UI.tab] and tabOn(TAB_BY_KEY[UI.tab])) then UI.tab = "drops" end
    UI.tab = UI.tab or "drops"
    layout()
    UI.sortBy = UI.sortBy or (ns.settings and UI.SORT_LABEL[ns.settings.dropSort or ""] and ns.settings.dropSort) or "value"
    F.sort:Hide(); F.foot:SetPoint("BOTTOMRIGHT", -10, 7)
    local items = {}
    F.empty:SetText("")
    if F.search:IsShown() then
        UI:RenderSearch(items)
    elseif UI.tab == "session" then
        UI:RenderSession(items)
    elseif UI.tab == "life" then
        UI:RenderLife(items)
    elseif UI.tab == "dungeon" then
        UI:RenderDungeon(items)
    else
        UI:RenderNPC(items)
    end
    local maxOff = math.max(0, #items - ROWS)
    UI.offset = math.min(UI.offset or 0, maxOff)
    for i = 1, ROWS do setRow(F.rows[i], items[i + UI.offset]) end
end

function UI:RenderNPC(items)
    local res = UI.npc and D:Lookup(UI.npc)
    F.res = res
    if not res then
        if F.cand then F.cand:Hide() end
        F.title:SetText(UI.npcName or "No target")
        F.sub:SetText("")
        for _, b in ipairs(F.boxes) do b.value:SetText("--") end
        F.empty:SetText("No drop data for this mob yet. Loot a few and it'll appear here.")
        F.foot:SetText("")
        return
    end
    local rank = ({ e = " Elite", R = " Rare Elite", b = " Boss", r = " Rare" })[res.rank or ""] or ""
    local lvl = res.lo and (res.lo == res.hi and tostring(res.lo) or (res.lo .. "-" .. res.hi)) or "?"
    F.title:SetText(res.name)
    if UI.cands and #UI.cands > 1 then
        F.title:SetText(res.name .. " |cff999999?|r")
        F.cand.t:SetText(("|cffffd100%d of %d ›|r"):format(UI.candIdx or 1, #UI.cands))
        F.cand:ClearAllPoints(); F.cand:SetPoint("TOPRIGHT", -52, -8)
        F.cand:Show()
    else
        F.cand:Hide()
    end
    local srcText = ({
        classic = "|cff999999classic 1.12 data|r",
        blend = ((ns.Theme.AC() .. "classic + %d Forever corpses|r")):format(res.corpses),
        forever = ("|cff59ff73Forever data, %d corpses%s|r"):format(res.corpses, res.shared and res.shared > 0 and (" (" .. res.shared .. " from other players)") or ""),
    })[res.source] or ""
    local killed
    do
        local mc = ns.LootLog and ns.settings.lifetimeLoot ~= false and ns.LootLog:Data("char").mobs[res.id]
        local looted = mc and mc.k or 0
        killed = ("  ·  |cffffffffkilled %d|r  ·  looted %d"):format(math.max(res.kills or 0, looted), looted)
    end
    F.sub:SetText(("Level %s%s  ·  %s%s"):format(lvl, rank, srcText, killed))
    local ahT, venT, evT = D:Totals(res)
    F.ev = evT
    F.boxes[1].value:SetText(money(ahT, true))
    F.boxes[2].value:SetText(money(venT, true))
    F.boxes[3].value:SetText(money(evT, true) .. (res.coinsKnown and "" or "|cff888888*|r"))
    local minP = (ns.settings.dropMinChance or 0.1) / 100
    local sections = UI.tab == "drops" and ns.settings.dropSections ~= false
    for _, r in ipairs(res.rows) do
        local kind = (r.o and "once") or (r.q and "quest") or "drops"
        if kind == "once" and ns.settings.dropOneTimeTab == false then kind = nil end
        if kind == "quest" and ns.settings.dropQuestTab == false then kind = "drops" end   -- no Quest tab: listed under Drops
        -- rare and world drops are unlikely per kill (often 0.02-0.05%) but worth knowing: they skip the minimum
        local worldOK = false
        if sections and kind == "drops" and r.p < minP and r.p >= 0.0001 then
            local cls = D:DropClass(r.id)
            worldOK = cls == "world" or cls == "rare"
        end
        if kind == UI.tab and (r.p >= minP or kind ~= "drops" or worldOK) then
            local it = D:Item(r.id)
            local mark, why = interest(r.id)
            items[#items + 1] = {
                id = r.id, row = r, name = it.name .. (r.new and " |cff59ff73new|r" or ""),
                color = { QC(it.quality) }, icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(r.id),
                chance = pctText(r.p), mark = mark, why = why,
                value = (kind == "drops" and r.value and r.value > 0) and money(r.value, true) or "",
                sort = (UI.sortBy == "chance") and r.p
                    or (UI.sortBy == "item") and ((r.value or 0) + r.p * 0.0001)
                    or (r.p * (r.mult or 1) * (r.value or 0) + r.p * 0.0001),
                quest = r.q or nil,
            }
        end
    end
    table.sort(items, function(a, b) return a.sort > b.sort end)
    -- Drops tab: rare drops (only a handful of mobs drop them) on top, world drops at the bottom
    if UI.tab == "drops" and ns.settings.dropSections ~= false and #items > 0 then
        local groups = { rare = {}, normal = {}, world = {}, quest = {} }
        for _, it in ipairs(items) do
            local cls, n = D:DropClass(it.id)
            it.droppers = n
            table.insert(groups[it.quest and "quest" or cls], it)
        end
        if #groups.rare > 0 or #groups.world > 0 or #groups.quest > 0 then
            wipe(items)
            UI.open = UI.open or {}
            local function add(list, title, hint, cap, key)
                if #list == 0 then return end
                local h = { header = true, name = title, chance = hint }
                items[#items + 1] = h
                local shown = #list
                if cap and #list > cap and not UI.open[key] then
                    shown = cap
                    h.name = title .. "  |cff888888(top " .. cap .. " of " .. #list .. ")|r"
                    h.chance, h.toggle = "show all", key
                elseif cap and #list > cap then
                    h.chance, h.toggle = "show less", key
                end
                for i = 1, shown do items[#items + 1] = list[i] end
            end
            add(groups.rare, "Rare drops", "few mobs", 10, "rare")
            add(groups.normal, "Drops", "")
            add(groups.quest, "Quest items", "")
            add(groups.world, "World drops", "anywhere", 5, "world")
        end
    end
    if #items == 0 then
        F.empty:SetText(({ quest = "No quest items from this mob.", once = "No one-time drops from this mob." })[UI.tab]
            or "Nothing above the minimum drop chance.")
    end
    local coins = res.coinsKnown and ("coins ~" .. money(res.coins, true)) or "coins: not known yet"
    if ns.LootLog and ns.settings.lifetimeLoot ~= false then
        local m = ns.LootLog:Store().mobs[res.id]
        if m and (m.k or 0) > 0 then
            local ahT = ns.LootLog:Totals(m)
            coins = coins .. "  ·  you: " .. m.k .. " looted, " .. money(ahT, true)
        end
    end
    F.foot:SetText(coins)
    if UI.tab == "drops" or UI.tab == "once" or UI.tab == "quest" then
        F.sort.t:SetText("sort: |cffffd100" .. UI.SORT_LABEL[UI.sortBy or "value"] .. "|r")
        F.sort:Show(); F.foot:SetPoint("BOTTOMRIGHT", -144, 7)
    end
end

UI.SORT_ORDER = { "value", "item", "chance" }
UI.SORT_LABEL = { value = "value per kill", item = "item value", chance = "chance" }
function UI:NextSort()
    local cur = UI.sortBy or "value"
    for i, k in ipairs(UI.SORT_ORDER) do
        if k == cur then UI.sortBy = UI.SORT_ORDER[i % #UI.SORT_ORDER + 1]; break end
    end
    if ns.settings then ns.settings.dropSort = UI.sortBy end
    UI.offset = 0
    UI:Refresh()
end

-- The dungeon you're in: its name and loot table (bosses + exclusive trash), or nil.
local parsedLoot = {}
function UI.DungeonLoot()
    if not (ns.InstanceLoot and ns.InstanceMobs and GetInstanceInfo) then return nil end
    local inInst = IsInInstance and IsInInstance()
    if not inInst then return nil end
    local ok, name, _, _, _, _, _, _, mapID = pcall(GetInstanceInfo)
    if not ok then return nil end
    local readable = function(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
    local key = readable(mapID) and ns.InstanceLoot[mapID] and mapID
    if not key and readable(name) then
        for id, e in pairs(ns.InstanceMobs) do if e[1] == name then key = id; break end end
    end
    if not key or not ns.InstanceLoot[key] then return nil end
    local L = parsedLoot[key]
    if not L then
        local raw = ns.InstanceLoot[key]
        L = { map = key, name = ns.InstanceMobs[key] and ns.InstanceMobs[key][1] or tostring(name), bosses = {}, trash = {}, mobs = {} }
        for npc, list in (raw.b or ""):gmatch("(%d+)=([^;]+)") do
            local b = { npc = tonumber(npc), items = {} }
            for id, pct in list:gmatch("(%d+)@([%d%.]+)") do b.items[#b.items + 1] = { id = tonumber(id), p = tonumber(pct) / 100 } end
            L.bosses[#L.bosses + 1] = b
        end
        for id, pct in (raw.t or ""):gmatch("(%d+)@([%d%.]+)") do L.trash[#L.trash + 1] = { id = tonumber(id), p = tonumber(pct) / 100 } end
        for id in (ns.InstanceMobs[key] and ns.InstanceMobs[key][2] or ""):gmatch("(%d+):%d+:%d+") do L.mobs[tonumber(id)] = true end
        parsedLoot[key] = L
    end
    return L
end

local function dungeonItemRow(id, p)
    local it = D:Item(id)
    local mark, why = interest(id)
    local value = D:Values(id)
    return { id = id, name = it.name, color = { QC(it.quality) }, icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(id),
        chance = p and pctText(p) or "", mark = mark, why = why, value = (value and value > 0) and money(value, true) or "",
        dchance = p, forever = not p or nil }
end

function UI:RenderDungeon(items)
    local L = UI.DungeonLoot()
    if F.cand then F.cand:Hide() end
    for _, b in ipairs(F.boxes) do b.value:SetText("--") end
    F.foot:SetText("Click a boss for its full loot · Alt-click for Wowhead")
    if not L then F.title:SetText("Not in a dungeon"); F.sub:SetText(""); F.empty:SetText("Enter a dungeon or raid to see its bosses and drops."); return end
    F.title:SetText(L.name)
    F.sub:SetText(("%d bosses · %d drops only found here"):format(#L.bosses, #L.trash))
    local seen = {}
    if #L.bosses > 0 then
        items[#items + 1] = { header = true, name = "Bosses", chance = "chance" }
        for _, b in ipairs(L.bosses) do
            local c = D:Classic(b.npc)
            local lvl = c and c.lo and (" |cff999999" .. c.lo .. "|r") or ""
            items[#items + 1] = { npc = b.npc, name = ((c and c.name) or ("NPC " .. b.npc)) .. lvl, color = { 1, 0.82, 0.25 },
                icon = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull", chance = "", value = "loot ›", boss = true }
            for _, e in ipairs(b.items) do items[#items + 1] = dungeonItemRow(e.id, e.p); seen[e.id] = true end
        end
    end
    if #L.trash > 0 then
        items[#items + 1] = { header = true, name = "Trash drops only found here", chance = "per kill" }
        for _, e in ipairs(L.trash) do items[#items + 1] = dungeonItemRow(e.id, e.p); seen[e.id] = true end
    end
    -- WoW Forever's own additions, from corpses you (and shared players) looted here
    local forever = {}
    local store = ns.LootLog and ns.LootLog.Store and ns.LootLog:Store()
    for npc in pairs(L.mobs) do
        local m = store and store.mobs and store.mobs[npc]
        for id in pairs((m and m.i) or {}) do
            if not seen[id] and not (ns.DropData and ns.DropData.item[id]) then
                local it = D:Item(id)
                if (it.quality or 0) >= 3 or ((it.quality or 0) == 2 and it.bind == 1) then forever[id] = true end
            end
        end
    end
    local fl = {}
    for id in pairs(forever) do fl[#fl + 1] = id end
    table.sort(fl)
    if #fl > 0 then
        items[#items + 1] = { header = true, name = "New in Forever (seen here)", chance = "" }
        for _, id in ipairs(fl) do items[#items + 1] = dungeonItemRow(id, nil) end
    end
    if #items == 0 then F.empty:SetText("No boss or dungeon-only loot known for " .. L.name .. ".") end
end

function UI:RenderSearch(items)
    local text = F.search:GetText() or ""
    F.search.hint:SetShown(text == "")
    if UI.searchItem then
        local it = D:Item(UI.searchItem)
        F.title:SetText("Who drops " .. it.name .. "?")
        F.sub:SetText("Best chance first · click a mob to see its drops")
        for _, r in ipairs(D:WhoDrops(UI.searchItem, 60)) do
            local rank = ({ e = " elite", R = " rare elite", b = " boss", r = " rare" })[r.rank or ""] or ""
            items[#items + 1] = { npc = r.id, name = r.name .. " |cff888888" .. (r.lo or "?") .. rank .. "|r",
                chance = pctText(r.p), value = r.forever and "|cff59ff73Forever|r" or "", icon = "Interface\\Icons\\INV_Misc_Bag_10" }
        end
        if #items == 0 then F.empty:SetText("No known mob drops this item.") end
        F.foot:SetText("Classic estimates until Forever kills are recorded")
        return
    end
    F.title:SetText("Find an item")
    F.sub:SetText("Type at least 2 letters, or shift-click an item")
    for _, r in ipairs(D:FindItems(text, 60)) do
        items[#items + 1] = { pick = r.id, name = r.name, color = { QC(r.q) },
            icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(r.id) }
    end
    if #text >= 2 and #items == 0 then F.empty:SetText("No items match.") end
    F.foot:SetText("")
end

function UI:RenderSession(items)
    local se = D:Session()
    local secs = math.max(60, time() - se.start)
    local total = D:SessionValue(se)
    F.title:SetText("Loot this session")
    local venT = 0
    if ns.LootLog then venT = select(2, ns.LootLog:Totals({ copper = se.copper, items = se.items })) end
    F.sub:SetText(("%s  ·  vendor %s  ·  %s/hour  ·  %d kills"):format(money(total, true), money(venT or 0, true), money(total / secs * 3600, true), se.kills or 0))
    local list = {}
    for npcID, m in pairs(se.mobs) do
        local v = m.copper
        for id, n in pairs(m.items) do
            local ah, vendor = D:Values(id)
            v = v + n * math.max(ah or 0, vendor or 0)
        end
        local c = D:Classic(npcID)
        local o = D.Observed(npcID)
        list[#list + 1] = { npc = npcID, name = (c and c.name) or (o and o.name) or ("NPC " .. npcID),
            chance = (m.corpses or 0) .. "x", value = money(v, true), sort = v, icon = "Interface\\Icons\\INV_Misc_Bag_10" }
    end
    table.sort(list, function(a, b) return a.sort > b.sort end)
    for _, l in ipairs(list) do items[#items + 1] = l end
    if #items == 0 then F.empty:SetText("Nothing looted yet this session.") end
    F.foot:SetText("Right-click here to reset the session")
end

local function showBig(icon, quality)
    if not icon then F.big:Hide(); return end
    F.big.tex:SetTexture(icon)
    local qr, qg, qb = QC(quality or 1)
    F.big:SetBackdropBorderColor(qr, qg, qb, 1)
    F.big:ClearAllPoints(); F.big:SetPoint("TOPRIGHT", GameTooltip, "TOPLEFT", -3, 0)
    F.big:Show()
end

local function mobName(npcID, m)
    if npcID == (ns.LootLog and ns.LootLog.OTHER) then return "Other (chests, fishing, containers)" end
    local c = D:Classic(npcID)
    local o = D.Observed(npcID)
    return (c and c.name) or (m and m.name) or (o and o.name) or ("NPC " .. npcID)
end

-- item rows for a lifetime item map (best first, greys folded)
local function lifeItemRows(items, map, corpses, npcID)
    local rows, grey = ns.LootLog:Rows(map)
    for _, x in ipairs(rows) do
        local it = D:Item(x.id)
        items[#items + 1] = { id = x.id, name = it.name, color = { QC(x.quality) }, corpses = corpses, npcID = npcID,
            icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(x.id),
            chance = "x" .. x.n, value = money(x.ah, true), life = x }
    end
    if grey then
        local icon = C_Item.GetItemIconByID and grey.best and C_Item.GetItemIconByID(grey.best)
        items[#items + 1] = { grey = grey, name = "Grey items", color = { QC(0) }, icon = icon or "Interface\\Icons\\INV_Misc_Bone_01",
            chance = "x" .. grey.n, value = money(grey.value, true) }
    end
end

function UI:RenderLife(items)
    local LL = ns.LootLog
    if not LL then return end
    local scope = UI.lifeScope or "char"
    local data = LL:Data(scope)
    -- opened on a mob (bag button, target): Lifetime is what you've looted from that mob
    if UI.npc and not UI.lifeAll and not UI.lifeMob then UI.lifeMob = UI.npc end
    local who = scope == "account" and "Account" or (UnitName("player") or "Character")
    if UI.lifeMob then
        local m = data.mobs[UI.lifeMob] or { k = 0, copper = 0, items = {} }
        local ahT, venT = LL:Totals(m)
        F.title:SetText(mobName(UI.lifeMob, m))
        local own = ns.Drops:Lookup(UI.lifeMob)
        local kills = math.max(own and own.kills or 0, m.k or 0)
        F.sub:SetText(("%s  ·  |cffffffffkilled %d|r  ·  looted %d  ·  lifetime"):format(who, kills, m.k or 0))
        F.boxes[1].value:SetText(money(ahT, true)); F.boxes[2].value:SetText(money(venT, true)); F.boxes[3].value:SetText(money(m.copper, true))
        items[#items + 1] = { back = true, name = "< All mobs", icon = "Interface\\Icons\\INV_Misc_Bag_10" }
        lifeItemRows(items, m.items, m.k, UI.lifeMob)
        if #items == 1 then F.empty:SetText("Nothing looted from this mob yet.") end
        F.foot:SetText("Values: AH after cut where it sells there, otherwise vendor")
        return
    end
    local ahT, venT = LL:Totals(data)
    local kills = 0
    for _, m in pairs(data.mobs) do kills = kills + (m.k or 0) end
    F.title:SetText("Lifetime loot")
    F.sub:SetText(("%s  ·  %d corpses looted  ·  since %s"):format(who, kills, date("%b %d, %Y", data.start or time())))
    F.boxes[1].value:SetText(money(ahT, true)); F.boxes[2].value:SetText(money(venT, true)); F.boxes[3].value:SetText(money(data.copper, true))
    if (UI.lifeView or "items") == "mobs" then
        local list = {}
        for npcID, m in pairs(data.mobs) do
            local a, v = LL:Totals(m)
            list[#list + 1] = { npc = npcID, name = mobName(npcID, m), chance = (m.k or 0) .. "x", value = money(a, true),
                sort = a, lifeMob = m, lifeAH = a, lifeVendor = v, icon = "Interface\\Icons\\INV_Misc_Bag_10" }
        end
        table.sort(list, function(a, b) return a.sort > b.sort end)
        for _, l in ipairs(list) do items[#items + 1] = l end
        if #items == 0 then F.empty:SetText("Nothing looted yet.") end
        F.foot:SetText("Click a mob for everything you've looted from it")
    else
        lifeItemRows(items, data.items)
        if #items == 0 then F.empty:SetText("Nothing looted yet. Loot is recorded from now on.") end
        F.foot:SetText("Best loot first  ·  AH after cut where it sells there, else vendor")
    end
end

function UI:RowTooltip(r)
    local d = r.data
    if not d then return end
    if d.header then
        if d.toggle then
            GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
            local open = UI.open and UI.open[d.toggle]
            if d.toggle == "world" then
                GameTooltip:SetText("World drops")
                GameTooltip:AddLine("Dropped by mobs all over the world, so the chance from any one mob is tiny.", 1, 1, 1, true)
            else
                GameTooltip:SetText("Rare drops")
                GameTooltip:AddLine("Only a handful of mobs drop these (a dungeon's shared pool, or this mob's own loot).", 1, 1, 1, true)
            end
            GameTooltip:AddLine(open and "Click to show only the most valuable." or "Click to show them all.", 0.55, 0.55, 0.6)
            GameTooltip:Show()
        end
        return
    end
    GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
    if d.grey then
        GameTooltip:SetText("Grey items", 0.62, 0.62, 0.62)
        GameTooltip:AddDoubleLine(d.grey.n .. " items, " .. d.grey.kinds .. " kinds", money(d.grey.value, true), 0.8, 0.8, 0.8, 1, 1, 1)
        for i = 1, math.min(10, #d.grey.list) do
            local g = d.grey.list[i]
            GameTooltip:AddDoubleLine(D:Item(g.id).name .. " x" .. g.n, money(g.value, true), 0.62, 0.62, 0.62, 0.8, 0.8, 0.8)
        end
        if #d.grey.list > 10 then GameTooltip:AddLine("+" .. (#d.grey.list - 10) .. " more", 0.5, 0.5, 0.5) end
        GameTooltip:AddLine("Vendor value. /fw > Lookup drops can list them one by one.", 0.55, 0.55, 0.6, true)
        GameTooltip:Show()
        showBig(d.icon, 0)
        return
    end
    if d.id or d.pick then
        GameTooltip:SetItemByID(d.id or d.pick)
        if d.life then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine((ns.Theme.AC() .. "Looted|r"), "x" .. d.life.n)
            GameTooltip:AddDoubleLine("AH value", money(d.life.ah, true), 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:AddDoubleLine("Vendor value", money(d.life.vendor, true), 0.8, 0.8, 0.8, 1, 1, 1)
            if d.corpses and d.corpses > 0 then
                GameTooltip:AddDoubleLine("Your rate", ("%s  (%d in %d corpses)"):format(pctText(math.min(1, d.life.n / d.corpses)), d.life.n, d.corpses), 0.8, 0.8, 0.8, 0.4, 1, 0.5)
                local c = d.npcID and D:Classic(d.npcID)
                local cd = c and c.drops[d.id]
                if cd then GameTooltip:AddDoubleLine("Database rate", pctText(cd.p), 0.8, 0.8, 0.8, 1, 1, 1) end
            end
        end
        if d.droppers then
            local cls = D:DropClass(d.id)
            local what = cls == "rare" and "Rare drop" or (cls == "world" and "World drop" or "Dropped")
            GameTooltip:AddLine(what .. ": " .. d.droppers .. (d.droppers == 1 and " mob" or " mobs") .. " drop it (classic data)", 0.6, 0.6, 0.65)
        end
        if d.row then
            local x = d.row
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine((ns.Theme.AC() .. "Drop chance|r"), pctText(x.p))
            if x.classic and x.seen and x.seen > 0 then
                GameTooltip:AddDoubleLine("  classic estimate", pctText(x.classic), 0.6, 0.6, 0.65, 0.6, 0.6, 0.65)
                GameTooltip:AddDoubleLine("  seen in Forever", ("%d of %d kills"):format(x.seen, F.res and F.res.corpses or 0), 0.6, 0.6, 0.65, 0.6, 0.6, 0.65)
            elseif x.new then
                GameTooltip:AddLine("New in Forever (not in classic data)", 0.35, 1, 0.45)
            end
            if x.ah then GameTooltip:AddDoubleLine("AH (after cut)", money(x.ah, true), 0.8, 0.8, 0.8, 1, 1, 1) end
            if x.vendor and x.vendor > 0 then GameTooltip:AddDoubleLine("Vendor", money(x.vendor, true), 0.8, 0.8, 0.8, 1, 1, 1) end
            if (x.mult or 1) > 1.05 then GameTooltip:AddDoubleLine("Usual stack", ("%.1f"):format(x.mult), 0.8, 0.8, 0.8, 1, 1, 1) end
        end
        if d.dchance then GameTooltip:AddLine(" "); GameTooltip:AddDoubleLine((ns.Theme.AC() .. "Drop chance|r"), pctText(d.dchance)) end
        if d.forever then GameTooltip:AddLine("New in Forever (not in classic data). Seen dropping in this dungeon.", 0.35, 1, 0.45, true) end
        if d.why then GameTooltip:AddLine(d.why, 0.4, 1, 0.4) end
        GameTooltip:AddLine("Ctrl-click: who else drops this  ·  Alt-click: Wowhead", 0.55, 0.55, 0.6)
        GameTooltip:Show()
        showBig(d.icon, D:Item(d.id or d.pick).quality)
        return
    elseif d.npc then
        GameTooltip:SetText(d.name)
        if d.lifeMob then
            GameTooltip:AddDoubleLine("Looted", d.lifeMob.k .. "x", 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:AddDoubleLine("AH value", money(d.lifeAH, true), 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:AddDoubleLine("Vendor value", money(d.lifeVendor, true), 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:AddLine("Click to see what you've looted from it", 0.55, 0.55, 0.6)
        else
            GameTooltip:AddLine("Click to see this mob's drops", 0.55, 0.55, 0.6)
        end
    end
    GameTooltip:Show()
    F.big:Hide()
end

function UI:RowClick(r, btn)
    local d = r.data
    if btn == "RightButton" then
        if UI.tab == "session" and not F.search:IsShown() then D:ResetSession()
        else UI:NextSort() end
        UI:Refresh(); return
    end
    if d and d.toggle then UI.open = UI.open or {}; UI.open[d.toggle] = not UI.open[d.toggle]; UI:Refresh(); return end
    if d and IsAltKeyDown and IsAltKeyDown() then
        if d.id or d.pick then UI:ShowLink("item", d.id or d.pick); return end
        if d.npc and d.npc ~= 0 then UI:ShowLink("npc", d.npc, d.name); return end
    end
    if not d or d.header or d.grey then return end
    if d.lifeMob then UI.lifeMob = d.npc; UI.offset = 0; UI:Refresh(); return end
    if d.back then UI.lifeMob = nil; UI.lifeAll = true; UI.offset = 0; UI:Refresh(); return end
    if d.pick then UI.searchItem = d.pick; UI.offset = 0; UI:Refresh(); return end
    if d.npc then UI:Show(d.npc, d.name); return end
    if d.id then
        if IsModifiedClick and IsModifiedClick("CHATLINK") then
            local link = select(2, C_Item.GetItemInfo(d.id))
            if link then ChatEdit_InsertLink(link) end
        elseif IsControlKeyDown and IsControlKeyDown() then
            UI:ToggleSearch(true); UI.searchItem = d.id; UI.offset = 0; UI:Refresh()
        end
    end
end

function UI:ToggleSearch(on)
    if not F then build() end
    if on == nil then on = not F.search:IsShown() end
    if on then F.search:Show(); F.search:SetText(""); UI.searchItem = nil; F.search:SetFocus()
    else F.search:Hide(); F.search:ClearFocus() end
    UI.offset = 0
    if not F:IsShown() then F:Show() end
    UI:Refresh()
end

function UI:ShowCandidates(cands)
    UI.cands, UI.candIdx = cands, 1
    UI:Show(cands[1], nil, true)
end
function UI:NextCandidate()
    if not UI.cands or #UI.cands < 2 then return end
    UI.candIdx = UI.candIdx % #UI.cands + 1
    UI:Show(UI.cands[UI.candIdx], nil, true)
end

function UI:Show(npcID, name, keepCands)
    if not F then build() end
    if not keepCands then UI.cands, UI.candIdx = nil, nil end
    if name and issecretvalue and issecretvalue(name) then name = nil end
    UI.npc, UI.npcName, UI.offset = npcID, name, 0
    UI.lifeAll, UI.lifeMob = nil, nil   -- Lifetime shows this mob's loot again
    if F.search:IsShown() then F.search:Hide() end
    if UI.tab == "session" or UI.tab == "life" then UI.tab = "drops" end
    F:Show(); F:Raise()
    UI:Refresh()
end

function UI:ShowTarget()
    local npc = D.NPCForUnit("target")
    if not npc then
        local cands = D.Candidates and D.Candidates("target")
        if cands and #cands > 0 then UI:ShowCandidates(cands); return end
        if not F then build() end
        UI.npc, UI.npcName = nil, nil
        F:Show(); UI:ToggleSearch(true)
        return
    end
    UI:Show(npc, ns.Open(UnitName("target")))
end

---------------------------------------------------------------------------
-- Wowhead link popup: WoW can't open a browser, so show the link ready to copy
---------------------------------------------------------------------------
local LINK
function UI:WowheadURL(kind, id) return ("https://www.wowhead.com/forever/%s=%d"):format(kind, id) end
function UI:ShowLink(kind, id, name)
    if not id then return end
    if not LINK then
        LINK = CreateFrame("Frame", "WoWForDummiesLink", UIParent, "BackdropTemplate")
        Th:Window(LINK)
        LINK:SetSize(400, 104); LINK:SetPoint("CENTER", 0, 180)
        LINK:SetFrameStrata("FULLSCREEN_DIALOG"); LINK:SetToplevel(true); LINK:EnableMouse(true)
        LINK:SetMovable(true); LINK:RegisterForDrag("LeftButton")
        LINK:SetScript("OnDragStart", LINK.StartMoving); LINK:SetScript("OnDragStop", LINK.StopMovingOrSizing)
        if UISpecialFrames then table.insert(UISpecialFrames, "WoWForDummiesLink") end
        LINK.title = txt(LINK, 13); LINK.title:SetPoint("TOPLEFT", 12, -10); LINK.title:SetPoint("RIGHT", -30, 0); LINK.title:SetWordWrap(false)
        Th:Close(LINK)
        LINK.box = CreateFrame("EditBox", nil, LINK, "BackdropTemplate")
        LINK.box:SetPoint("TOPLEFT", 12, -36); LINK.box:SetPoint("TOPRIGHT", -12, -36); LINK.box:SetHeight(24)
        Th:Paint(LINK.box, "input"); Th:Style(LINK.box, 12, "text"); LINK.box:SetTextInsets(8, 8, 0, 0)
        LINK.box:SetAutoFocus(false)
        LINK.box:SetScript("OnEscapePressed", function() LINK:Hide() end)
        LINK.box:SetScript("OnEnterPressed", function() LINK:Hide() end)
        -- keep the text intact: any edit puts the link back
        LINK.box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(LINK.url or ""); self:HighlightText() end end)
        LINK.box:SetScript("OnMouseUp", function(self) self:HighlightText() end)
        LINK.hint = txt(LINK, 11, nil, "dim"); LINK.hint:SetPoint("TOPLEFT", 12, -70); LINK.hint:SetPoint("RIGHT", -12, 0)
        LINK.hint:SetText((IsMacClient and IsMacClient() and "Cmd" or "Ctrl") .. "+C to copy, then paste it into your browser.")
    end
    local label = name
    if not label then
        if kind == "item" then label = (D:Item(id) or {}).name else local c = D:Classic(id); label = c and c.name end
    end
    LINK.url = UI:WowheadURL(kind, id)
    LINK.title:SetText("Wowhead: " .. (label or (kind .. " " .. id)))
    LINK.box:SetText(LINK.url)
    LINK:Show(); LINK:Raise()
    LINK.box:SetFocus(); LINK.box:HighlightText()
end
ns.ShowWowhead = function(kind, id, name) UI:ShowLink(kind, id, name) end

function UI:OpenTab(key)
    if key == "session" and ns.Hub then   -- session loot lives in /fw loot now
        ns.Hub.lootTab = "session"; ns.Hub:Open("loot"); return
    end
    if not F then build() end
    if F.search:IsShown() then F.search:Hide() end
    UI.tab, UI.offset = key, 0
    F:Show(); F:Raise()
    UI:Refresh()
end

function UI:Toggle()
    if F and F:IsShown() then F:Hide() else UI:ShowTarget() end
end

-- right-click anywhere on the window background on the Session tab resets it
ns:WhenReady(function()
    if not F then build() end
    F:SetScript("OnMouseUp", function(_, btn)
        if btn == "RightButton" and UI.tab == "session" and not F.search:IsShown() then D:ResetSession(); UI:Refresh() end
    end)
end)

-- follow your target while the window is open
ns:On("PLAYER_TARGET_CHANGED", function()
    if F and F:IsShown() and not F.search:IsShown() and ns.settings.dropFollowTarget ~= false then
        local npc = D.NPCForUnit("target")
        if npc then
            local nm = UnitName("target")
            if issecretvalue and issecretvalue(nm) then nm = nil end
            UI.cands, UI.candIdx = nil, nil
            UI.npc, UI.npcName, UI.offset = npc, nm, 0; UI:Refresh()
        else
            local cands = D.Candidates and D.Candidates("target")
            if cands and #cands > 0 then UI:ShowCandidates(cands) end
        end
    end
    UI:UpdateButton()
end)

---------------------------------------------------------------------------
-- The on-screen button
---------------------------------------------------------------------------
local B
local function buildButton()
    B = CreateFrame("Button", "WoWForDummiesDropsButton", UIParent, "BackdropTemplate")
    B:SetSize(26, 26)
    Th:Paint(B, "popup")
    B.icon = B:CreateTexture(nil, "ARTWORK"); B.icon:SetPoint("TOPLEFT", 2, -2); B.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    B.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    B:SetFrameStrata("MEDIUM")
    B:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    B:SetMovable(true); B:RegisterForDrag("LeftButton")
    B:SetScript("OnDragStart", function(self) if ns.settings.dropButtonAttach == false then self:StartMoving() end end)
    B:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        ns.settings.dropButtonPos = { p, rp, x, y }
    end)
    B:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then UI:ToggleSearch(true)
        elseif B.cands then
            if F and F:IsShown() and UI.cands then F:Hide() else UI:ShowCandidates(B.cands) end
        elseif B.unknown then
            if UI.DungeonLoot() and ns.settings.dropDungeonTab ~= false then
                UI:OpenTab("dungeon")
            else
                ns:Print("The game hides which mob this is inside dungeons, so here's everything you've looted this session. Loot a corpse to see what that mob drops.")
                if ns.Hub then ns.Hub.lootTab = "session"; ns.Hub:Open("loot") end
            end
        else UI:Toggle() end
    end)
    B:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Lookup drops")
        GameTooltip:AddLine("Click: your target's drops and value", 1, 1, 1)
        GameTooltip:AddLine("Right-click: find which mobs drop an item", 1, 1, 1)
        if ns.settings.dropButtonAttach == false then GameTooltip:AddLine("Drag to move", 0.6, 0.6, 0.65) end
        GameTooltip:Show()
    end)
    B:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function UI:PlaceButton()
    if not B then buildButton() end
    B:ClearAllPoints()
    if ns.settings.dropButtonAttach ~= false and TargetFrame then
        -- anchored to the target frame, but never parented to it (it's a secure unit frame)
        B:SetParent(UIParent)
        B:SetFrameStrata("MEDIUM")
        B:SetFrameLevel((TargetFrame:GetFrameLevel() or 1) + 10)
        B:SetPoint("BOTTOMRIGHT", TargetFrame, "TOPRIGHT", -40, -18)
    else
        B:SetParent(UIParent)
        local pos = ns.settings.dropButtonPos
        if pos then B:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else B:SetPoint("CENTER", 0, -200) end
    end
    UI:UpdateButton()
end

-- Does the target look like a mob, even when the game hides who it is? (dungeons)
local function hiddenMob(unit)
    local okE, exists = pcall(UnitExists, unit)
    if not okE then return false end
    local secret = issecretvalue and issecretvalue(exists)
    if not secret and not exists then return false end
    local okP, isPlayer = pcall(UnitIsPlayer, unit)
    if okP and not (issecretvalue and issecretvalue(isPlayer)) and isPlayer then return false end
    return true
end

function UI:UpdateButton()
    if not B then return end
    local on = ns.settings.dropLookup ~= false and ns.settings.dropButton ~= false
    B.unknown, B.cands = nil, nil
    if on and ns.settings.dropButtonAttach ~= false then
        -- D.NPCForUnit copes with dungeon "secret" values; anything else that errors means "no button"
        local ok, npc = pcall(D.NPCForUnit, "target")
        if ok and npc then
            on = true
        else
            -- inside a dungeon the game can hide which mob you're targeting: still show the
            -- button, and open this run's loot instead of one mob's drops
            local inInst = IsInInstance and IsInInstance()
            on = (inInst and hiddenMob("target")) and true or false
            local cands = on and D.Candidates and D.Candidates("target")
            B.cands = (cands and #cands > 0) and cands or nil
            B.unknown = (on and not B.cands) or nil
        end
    end
    if B.icon then B.icon:SetDesaturated(B.unknown and true or false) end
    if on then B:Show() else B:Hide() end
end

-- Automatic dungeon check: what the game let us read about the last few targets, saved
-- (ForgewiseDB.dropDiag) so a bug report or /fw dropcheck can show it later.
local function snap(f, ...)
    if not f then return "missing" end
    local ok, v = pcall(f, ...)
    if not ok then return "error" end
    if v == nil then return "nil" end
    if issecretvalue and issecretvalue(v) then return "secret" end
    return (type(v) == "string" and v ~= "") and "ok" or tostring(v)
end
function UI:RecordDiag()
    if not ns.db then return end
    local inInst = IsInInstance and IsInInstance()
    if not inInst then return end
    local okE, exists = pcall(UnitExists, "target")
    if okE and not (issecretvalue and issecretvalue(exists)) and not exists then return end
    local ok, npc = pcall(D.NPCForUnit, "target")
    local d = ns.db.dropDiag or {}
    ns.db.dropDiag = d
    local inst = GetInstanceInfo and select(1, GetInstanceInfo()) or "?"
    table.insert(d, 1, {
        t = time and time() or 0, v = ns.version, inst = (issecretvalue and issecretvalue(inst)) and "secret" or inst,
        exists = snap(UnitExists, "target"), player = snap(UnitIsPlayer, "target"), guid = snap(UnitGUID, "target"),
        name = snap(UnitName, "target"), level = snap(UnitLevel, "target"),
        tip = D.TooltipName and (D.TooltipName("target") and "ok" or "no") or "missing",
        result = ok and (npc or "none") or "error", cands = D.Candidates and #(D.Candidates("target") or {}) or 0,
        class = snap(UnitClassification, "target"), ctype = snap(UnitCreatureType, "target"), button = (B and B:IsShown()) and (B.unknown and "shown (unknown mob)" or "shown") or "hidden",
    })
    for i = #d, 9, -1 do d[i] = nil end
end
UI.DiagLines = function()
    local out = {}
    for i, e in ipairs((ns.db and ns.db.dropDiag) or {}) do
        if i > 5 then break end
        out[#out + 1] = ("%s · exists %s, guid %s, name %s, level %s, class %s, type %s, tooltip %s -> %s (%s candidates), button %s"):format(
            tostring(e.inst), tostring(e.exists), tostring(e.guid), tostring(e.name), tostring(e.level), tostring(e.class), tostring(e.ctype),
            tostring(e.tip), tostring(e.result), tostring(e.cands), tostring(e.button))
    end
    return out
end

-- target details can arrive a moment after the target changes (dungeons especially)
local diagAt = 0
local function recheck()
    UI:UpdateButton()
    local now = GetTime and GetTime() or 0
    if now - diagAt > 2 then diagAt = now; pcall(UI.RecordDiag, UI) end
end
ns:On("UNIT_NAME_UPDATE", function(unit) if unit == "target" then recheck() end end)
ns:On("PLAYER_TARGET_CHANGED", function() C_Timer.After(0.3, recheck) end)

-- /fw dropcheck: what the game lets Forgewise see about your target (and mouseover)
function UI:Diagnose()
    local function call(f, ...)
        if not f then return "missing" end
        local ok, v, v2 = pcall(f, ...)
        if not ok then return "|cffff4040error: " .. tostring(v):sub(1, 60) .. "|r" end
        if v == nil then return "nil" end
        if issecretvalue and issecretvalue(v) then return "|cffff8040hidden by the game|r" end
        return tostring(v) .. (v2 ~= nil and not (issecretvalue and issecretvalue(v2)) and (" / " .. tostring(v2)) or "")
    end
    ns:Print("Drop lookup check (Forgewise " .. ns.version .. ")")
    local inInst, kind = IsInInstance()
    print("  In instance: " .. tostring(inInst) .. (kind and (" (" .. tostring(kind) .. ")") or ""))
    for _, unit in ipairs({ "target", "mouseover" }) do
        local okE, exists = pcall(UnitExists, unit)
        local secretE = okE and issecretvalue and issecretvalue(exists)
        if okE and not secretE and not exists then
            print(("  %s: none%s"):format(unit, unit == "target" and " |cffffd100(target a living mob, then run this again)|r" or ""))
        else
            print(("  %s: exists %s · player %s · dead %s"):format(unit, call(UnitExists, unit), call(UnitIsPlayer, unit), call(UnitIsDead, unit)))
            local okG, guid = pcall(UnitGUID, unit)
            print("    GUID: " .. call(UnitGUID, unit) .. "  ->  NPC ID: " .. tostring(okG and D.NPCFromGUID(guid) or nil))
            local okN, name = pcall(UnitName, unit); local okL, level = pcall(UnitLevel, unit)
            print("    Name: " .. call(UnitName, unit) .. " · level: " .. call(UnitLevel, unit) .. " · classification: " .. call(UnitClassification, unit)
                .. "  ->  by name: " .. tostring(D.NPCByName(okN and name or nil, okL and level or nil)))
            print("    Creature type: " .. call(UnitCreatureType, unit) .. " · can attack: " .. call(UnitCanAttack, "player", unit)
                .. " · tooltip name: " .. tostring(D.TooltipName and D.TooltipName(unit) or "not readable"))
            local ok, npc = pcall(D.NPCForUnit, unit)
            print("    Result: " .. (ok and (npc and ("NPC " .. npc .. ((D:Classic(npc) or {}).name and (" (" .. D:Classic(npc).name .. ")") or "")) or "not found") or ("error: " .. tostring(npc))))
        end
    end
    local tfShown = TargetFrame and TargetFrame.IsShown and TargetFrame:IsShown()
    print("  Button: " .. ((B and B:IsShown()) and "shown" or "hidden") .. " · attached to target frame: " .. tostring(ns.settings.dropButtonAttach ~= false)
        .. " · target frame shown: " .. tostring(tfShown) .. " · lookup on: " .. tostring(ns.settings.dropLookup ~= false) .. " · button on: " .. tostring(ns.settings.dropButton ~= false))
    local hist = UI.DiagLines()
    if #hist > 0 then
        print("  Recent dungeon targets:")
        for _, l in ipairs(hist) do print("    " .. l) end
    end
end

ns:WhenReady(function()
    UI:PlaceButton()
    if C_Timer and C_Timer.After then C_Timer.After(8, function() UI.BuildLevelIndex() end) end
end)

---------------------------------------------------------------------------
-- Mob tooltip: value per kill + worth-killing rating
---------------------------------------------------------------------------
-- Typical vendor value per kill (coins + vendor drops) for regular mobs around a
-- level, worked out from the classic data when the addon was built.
local function typicalAt(level)
    local t = ns.DropData and ns.DropData.typical
    if not t or not level then return 0 end
    return t[level] or t[math.max(1, math.min(63, level))] or 0
end
UI.TypicalAt = typicalAt

-- Typical loot value per kill at a level, at AH prices (AH after cut, or vendor if
-- higher): the median of regular mobs of that level in the classic data, priced with
-- your current AH data. Worked out once per level and again only when prices change.
-- Building the index reads every mob in the data (tens of thousands), which froze the
-- game for ~0.3s on the first mob tooltip. It's now built in small slices after login;
-- until it's ready, ratings use the vendor baseline.
local byLevel        -- [level] = { npcIDs } (regular mobs), set when the slices finish
local ahTypical = {} -- [level] = { v, pv, at }
UI.PER_LEVEL = 40    -- mobs priced per level (median of these)
local building
function UI.BuildLevelIndex(sliceSize, now)
    if byLevel or building then return end
    local npcs = ns.DropData and ns.DropData.npc
    if not npcs then byLevel = {}; return end
    building = true
    local ids = {}
    for id in pairs(npcs) do ids[#ids + 1] = id end
    table.sort(ids)
    local out, i = {}, 1
    local function slice()
        local stop = math.min(#ids, i + (sliceSize or 1500) - 1)
        for k = i, stop do
            local id = ids[k]
            local lo, rank = npcs[id]:match("^[^\t]*\t(%d+)\t%d+\t([^\t]*)\t")
            lo = tonumber(lo)
            if lo and rank == "" then
                local t = out[lo] or {}
                out[lo] = t
                if #t < UI.PER_LEVEL then t[#t + 1] = id end
            end
        end
        i = stop + 1
        if i > #ids then byLevel, building = out, nil
        elseif now or not (C_Timer and C_Timer.After) then slice()
        else C_Timer.After(0, slice) end
    end
    slice()
end
function UI.ResetLevelIndex() byLevel, building = nil, nil; wipe(ahTypical) end   -- tests
local function mobsAt(level)
    if not byLevel then UI.BuildLevelIndex(); return nil end
    return byLevel[level] or {}
end
local function classicAHValue(npcID)
    local c = D:Classic(npcID)
    if not c then return nil end
    local v = (c.gMin + c.gMax) / 2
    for id, d in pairs(c.drops) do
        if not d.q and not d.o then
            local ah, vendor = D:Values(id)
            v = v + d.p * (d.mult or 1) * math.max(ah or 0, vendor or 0)
        end
    end
    return v
end
function UI.TypicalAH(level)
    level = math.max(1, math.min(63, level or 1))
    local pv = ns.priceVersion or 0
    local c = ahTypical[level]
    local now = GetTime and GetTime() or 0
    -- prices change in small steps (shared prices arrive all day): re-price at most every 10 min
    if c and (c.pv == pv or now - (c.at or 0) < 600) then return c.v end
    local mobs = mobsAt(level)
    if not mobs then return typicalAt(level) end   -- index still building
    local vals = {}
    for _, id in ipairs(mobs) do
        local v = classicAHValue(id)
        if v and v > 0 then vals[#vals + 1] = v end
    end
    local v
    if #vals >= 5 then
        table.sort(vals)
        v = vals[math.floor((#vals + 1) / 2)]
    else
        v = typicalAt(level)   -- too few mobs at this level: vendor baseline
    end
    ahTypical[level] = { v = v, pv = pv, at = now }
    return v
end

-- Rated on loot value per kill at AH prices (AH after cut, or vendor if higher),
-- against a typical regular mob of the same level priced the same way
function UI:Worth(res, value)
    local lvl = res.lo or UnitLevel("player")
    local typical = UI.TypicalAH(lvl)
    if not typical or typical <= 0 then return nil end
    local r = value / typical
    if r >= 2 then return "great", { 0.3, 1, 0.45 }
    elseif r >= 1.25 then return "good", { 0.6, 0.95, 0.4 }
    elseif r >= 0.75 then return "average", { 0.85, 0.8, 0.45 }
    else return "poor", { 0.75, 0.5, 0.5 } end
end

local function onUnitTooltip(tt)
    if tt ~= GameTooltip or ns.settings.dropLookup == false or ns.settings.dropTooltip == false then return end
    local ok, _, unit = pcall(tt.GetUnit, tt)
    if not ok or not unit or UnitIsPlayer(unit) then return end
    local npc = D.NPCForUnit(unit)
    if not npc then return end
    -- tooltips refresh several times a second: work the line out once per mob, reuse for 15s
    local now = GetTime()
    local c = UI.tipCache[npc]
    if not c or now - c.t > 15 then
        local right
        local res = D:Lookup(npc)
        if res then
            local _, _, ev = D:Totals(res)
            local word, col = UI:Worth(res, ev)
            right = money(ev, true) .. "/kill"
            if res.ttk and res.ttk > 0 then right = right .. "  ·  " .. money(ev / res.ttk * 60, true) .. "/min" end
            right = right .. (word and ("  |cff%02x%02x%02x%s|r"):format(math.floor(col[1] * 255), math.floor(col[2] * 255), math.floor(col[3] * 255), word) or "")
        end
        c = { t = now, right = right }
        UI.tipCache[npc] = c
    end
    if c.right then tt:AddDoubleLine((ns.Theme.AC() .. "Loot|r"), c.right) end
end
UI.tipCache = {}
ns:On("PLAYER_ENTERING_WORLD", function()
    if UI.tipHooked or not (TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit) then return end
    UI.tipHooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) ns:Timed("tip:unit drops", pcall, onUnitTooltip, tt) end)
end)
