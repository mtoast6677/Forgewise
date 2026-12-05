-- Forgewise: profession window integration
--  * Marks recommended recipes in the recipe list (stripe + tag).
--  * "Forgewise picks" panel docked to the window: best skill-ups, profits and
--    gear upgrades for the open profession, including recipes you don't know yet
--    with where to get them (trainer / vendor / current AH price).
local _, ns = ...
local H = {}
ns.Highlight = H

local A = ns.ACCENT
local KIND = {
    guide  = { color = { 0.73, 0.45, 1.00 }, tag = "ROUTE", title = "Route" },
    skill  = { color = { 0.20, 0.62, 1.0 }, tag = "SKILL", title = "Skill up" },
    profit = { color = { 0.83, 0.64, 0.30 }, tag = "PROFIT", title = "Profit" },
    gear   = { color = { 0.35, 1.00, 0.45 }, tag = "GEAR", title = "Upgrades" }, -- green, apart from the blue addon pick
}
local ORDER = { "guide", "skill", "profit", "gear" }

H.marks = {}  -- [recipeID] = { kinds = {skill=rank,...}, first = kind }
H.picks = {}  -- [kind] = { entries }

---------------------------------------------------------------------------
-- Recommendations for the open profession
---------------------------------------------------------------------------
function H:Compute()
    wipe(self.marks)
    wipe(self.picks)
    self.glowID = nil
    local prof = ns.currentProf
    if not prof or not ns.char then return end
    local n = ns.settings.picksPerSection or 3
    local sources = {
        guide = function() return {} end, -- filled in below
        skill = function()
            if not ns.settings.ourPicks then return {} end
            return ns:GetSkillUps(prof)
        end,
        profit = function() return ns:GetProfitable(prof) end,
        gear = function() return ns:GetUpgrades(prof) end,
    }
    for _, kind in ipairs(ORDER) do
        local ok, list = pcall(sources[kind])
        local picks = {}
        if ok and list then
            for i = 1, math.min(n, #list) do
                local e = list[i]
                table.insert(picks, e)
                if kind ~= "skill" then -- skill-ups get the glow instead of a tag
                    local m = self.marks[e.recipeID] or { kinds = {} }
                    m.kinds[kind] = i
                    m.first = m.first or kind
                    self.marks[e.recipeID] = m
                end
            end
            if kind == "skill" then
                -- Glow the best skill-up you already know (unknown recipes aren't in the list).
                for _, e in ipairs(list) do
                    if e.learned then self.glowID = e.recipeID; break end
                end
            end
        elseif not ok then
            geterrorhandler()(list)
        end
        self.picks[kind] = picks
    end
    self:ComputeGuide(prof)
end

-- Route: the current step (+ the next one) for your skill level.
function H:ComputeGuide(prof)
    self.guideID, self.guideStep, self.guideIDs = nil, nil, {}
    self.picks.guide = {}
    local p = ns.char.professions[prof]
    if not (ns.Guides and p and ns.settings.guides) or (ns.Integrations and not ns.Integrations:OurGuides()) then return end
    local picks = {}
    for k = 0, 1 do
        local st = ns.Guides:Step(prof, p.skill or 0, k)
        if st then
            local id, r, allIDs = ns.Guides:FindRecipe(prof, st.recipe)
            local e
            if id and r then
                -- price the mats even if we don't know where to learn it yet
                local wasLearned = r.learned
                r.learned = true
                local ok, ev = pcall(ns.EvaluateRecipe, ns, p, id, r)
                r.learned = wasLearned
                e = ok and ev or nil
                if e then
                    e.learned = wasLearned
                    if not wasLearned then
                        local okL, learnable, cost, how, req, age = pcall(ns.LearnInfo, ns, p, r)
                        if okL and learnable then e.learnCost, e.learnHow, e.reqSkill, e.learnAge = cost, how, req, age end
                    end
                end
            end
            e = e or {
                recipeID = id, prof = p, learned = r and r.learned or (st.src == "K"),
                recipe = r or { name = st.recipe or st.note, icon = (st.src == "N") and 132878 or nil },
            }
            e.guide, e.isNext = st, (k == 1)
            table.insert(picks, e)
            if k == 0 then
                self.guideID, self.guideStep = id, st
                for gid in pairs(allIDs or {}) do self.guideIDs[gid] = true end
            end
        end
    end
    self.picks.guide = picks
    -- Guide agrees with the Addon pick: tag it instead of a second glow.
    if self.glowID and self.guideIDs[self.glowID] then
        self.guideID = self.glowID
        local m = self.marks[self.guideID] or { kinds = {} }
        m.kinds.guide = 1
        m.first = m.first or "guide"
        self.marks[self.guideID] = m
    end
end

---------------------------------------------------------------------------
-- Recipe list decoration
---------------------------------------------------------------------------
local function recipeList()
    local pf = ProfessionsFrame
    local page = pf and pf.CraftingPage
    local rl = page and page.RecipeList
    return rl and rl.ScrollBox
end

local function recipeIDOf(frame)
    if not frame.GetElementData then return end
    local ok, node = pcall(frame.GetElementData, frame)
    if not ok or not node then return end
    local data = node.GetData and node:GetData() or node
    return data and data.recipeInfo and data.recipeInfo.recipeID
end

local function decorate(frame)
    local id = recipeIDOf(frame)
    -- glow on the best skill-up you can craft
    local glowOn = ns.settings.highlight and id and id == H.glowID
    local guideOn = ns.settings.highlight and ns.settings.guides and (not ns.Integrations or ns.Integrations:OurGuides()) and id and H.guideIDs and H.guideIDs[id] and not glowOn
    if glowOn then
        ns:ShowGlow(frame, ns.GLOW_PICK, 1)
    elseif guideOn then
        ns:ShowGlow(frame, ns.GLOW_PURPLE, 1)
    else
        ns:HideGlow(frame)
    end

    local mark = ns.settings.highlight and H.marks[id or -1]
    if not mark then
        if frame.fwStripe then frame.fwStripe:Hide(); frame.fwGlow:Hide(); frame.fwTag:Hide() end
        return
    end
    if not frame.fwStripe then
        frame.fwStripe = frame:CreateTexture(nil, "OVERLAY")
        frame.fwStripe:SetPoint("TOPLEFT", 0, -1); frame.fwStripe:SetPoint("BOTTOMLEFT", 0, 1); frame.fwStripe:SetWidth(3)
        frame.fwGlow = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
        frame.fwGlow:SetAllPoints()
        frame.fwTag = frame:CreateFontString(nil, "OVERLAY")
        frame.fwTag:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
        frame.fwTag:SetPoint("RIGHT", frame, "RIGHT", -24, 0)
    end
    local c = KIND[mark.first].color
    frame.fwStripe:SetColorTexture(c[1], c[2], c[3], 1)
    frame.fwGlow:SetColorTexture(c[1], c[2], c[3], 0.10)
    local tags = {}
    for _, kind in ipairs(ORDER) do
        local rank = mark.kinds[kind]
        if rank then
            local kc = KIND[kind].color
            table.insert(tags, ("|cff%02x%02x%02x%s%s|r"):format(math.floor(kc[1] * 255), math.floor(kc[2] * 255), math.floor(kc[3] * 255),
                KIND[kind].tag, rank == 1 and "*" or ""))
        end
    end
    frame.fwTag:SetText(table.concat(tags, " "))
    frame.fwStripe:Show(); frame.fwGlow:Show(); frame.fwTag:Show()
end

function H:Paint()
    local sb = recipeList()
    if not sb or not sb.ForEachFrame then return end
    pcall(sb.ForEachFrame, sb, decorate)
end

local hooked = false
local function hookList()
    if hooked then return end
    local sb = recipeList()
    if not sb then return end
    hooked = true
    if ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        pcall(ScrollUtil.AddInitializedFrameCallback, sb, function(_, frame) decorate(frame) end, H, true)
    end
    if sb.RegisterCallback and ScrollBoxListMixin and ScrollBoxListMixin.Event then
        pcall(sb.RegisterCallback, sb, ScrollBoxListMixin.Event.OnDataRangeChanged, function() H:Paint() end, H)
    end
end

---------------------------------------------------------------------------
-- Picks panel
---------------------------------------------------------------------------
local ROW_H, ICON = 38, 28
local PANEL_W = 300
local panel

local function shortMoney(v)
    return ns:Money(v)
end

-- Right-aligned tag on the name line: where to get a recipe you don't know.
local G_R, G_G, G_B = 0.73, 0.45, 1.0

local function learnTag(e)
    if e.guide and not e.learnHow then
        local st = e.guide
        if e.learned or st.src == "K" or st.src == "N" then return "" end
        if st.src == "V" then return "|cff9fd0ffVendor|r" end
        if st.src == "S" then return "|cff9fd0ffSpecial trainer|r" end
        return "|cff9fd0ffTrainer|r"
    end
    if e.learned then return "" end
    local cost = e.learnCost and shortMoney(e.learnCost) or "?"
    if e.learnHow == "ah" then return "|cffffd100AH|r " .. cost end
    if e.learnHow == "vendor" then return "|cff9fd0ffVendor|r " .. cost end
    return "|cff9fd0ffTrainer|r " .. cost
end

local function detailLine(kind, e)
    if kind == "guide" then
        local st = e.guide
        local range = ("|cff%s%d-%d|r"):format(ns.Guides.HEX, st.from, st.to)
        if st.src == "N" then return range .. "  ·  " .. (st.note or "") end
        local parts = { range }
        if st.crafts then table.insert(parts, ("~%d crafts"):format(st.crafts)) end
        if e.cost and e.complete then
            local total = st.crafts and ("  (%s total)"):format(ns:Money(e.cost * st.crafts, true)) or ""
            table.insert(parts, ("mats %s each%s"):format(ns:Money(e.cost, true), total))
        end
        if e.isNext then table.insert(parts, "|cff888888next|r") end
        return table.concat(parts, "  ·  ")
    elseif kind == "skill" then
        local d = e.recipe.difficulty
        local col = ({ [0] = "ff8040", [1] = "ffff00", [2] = "40bf40", [3] = "808080" })[d] or "ffffff"
        local per = e.perPoint or 0
        local cost = per <= 0 and ("|cff40ff40earns %s|r/pt"):format(ns:Money(-per, true))
            or ("costs %s/pt"):format(ns:Money(per))
        local use = ""
        if e.useLabel then
            use = "  ·  " .. (e.useful and ("|cff999999" .. e.useLabel .. "|r") or ("|cffff9050" .. e.useLabel .. "|r"))
        end
        return ("|cff%s%.2f pt/craft|r  ·  %s%s"):format(col, e.chance or 0, cost, use)
    elseif kind == "profit" then
        return ("|cff40ff40+%s|r profit  ·  %d%% margin%s"):format(ns:Money(e.profit, true), math.floor((e.margin or 0) * 100),
            e.viaDE and ("  ·  " .. ns.Theme.AC() .. "then disenchant|r") or "")
    elseif kind == "gear" then
        local parts = {}
        for _, role in ipairs(ns.Gear:Roles()) do
            local r = e.roles and e.roles[role]
            if r and r.delta > 0 then table.insert(parts, ns.Gear:RoleLabel(role) .. " " .. ns.Gear.PctText(r)) end
        end
        return table.concat(parts, "   ")
    end
    return ""
end

local function fs(parent, size, justify, role)
    local f = ns.Theme:Text(parent, size, role or "text", justify)
    f:SetWordWrap(false)
    return f
end

-- Default sits clear of the profession window's side tabs (the column of
-- profession icons along its right edge).
H.DEFAULT_OFFSET = { 46, 0 }
function H:PlacePanel()
    local pf = ProfessionsFrame
    if not pf then return end
    local o = ns.settings.picksOffset or H.DEFAULT_OFFSET
    if panel then
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", pf, "TOPRIGHT", o[1], o[2])
    end
    local b = ns.UI and ns.UI.launcher
    if b then
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", pf, "TOPRIGHT", o[1], o[2] - 2)
    end
end

local function buildPanel()
    local pf = ProfessionsFrame
    if not pf or panel then return panel end
    panel = CreateFrame("Frame", "WoWForDummiesPicks", pf, "BackdropTemplate")
    panel:SetWidth(PANEL_W)
    panel:SetFrameLevel(pf:GetFrameLevel() + 40) -- above the profession side tabs
    H:PlacePanel()
    panel:SetMovable(true); panel:EnableMouse(true); panel:SetClampedToScreen(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", function(self) self:StartMoving() end)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if self.SetUserPlaced then pcall(self.SetUserPlaced, self, false) end
        -- store the offset from the profession window so the panel follows it
        local x = (self:GetLeft() or 0) - (pf:GetRight() or 0)
        local y = (self:GetTop() or 0) - (pf:GetTop() or 0)
        ns.settings.picksOffset = { math.floor(x + 0.5), math.floor(y + 0.5) }
        H:PlacePanel()
    end)
    panel:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then ns.settings.picksOffset = nil; H:PlacePanel() end
    end)
    ns.Theme:Window(panel)
    panel:SetClipsChildren(true)
    local bar = panel:CreateTexture(nil, "ARTWORK")
    bar:SetColorTexture(A[1], A[2], A[3], 1)
    ns.Theme:OnChange(function() bar:SetColorTexture(A[1], A[2], A[3], 1) end)
    bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(2)

    panel.title = fs(panel, 13)
    panel.title:SetPoint("TOPLEFT", 10, -10)
    panel.title:SetText((ns.Theme.AC() .. "Forgewise|r"))
    panel.fresh = fs(panel, 10)
    panel.fresh:SetPoint("LEFT", panel.title, "RIGHT", 6, -1)
    local tick = 0
    panel:HookScript("OnUpdate", function(_, e)
        tick = tick + e
        if tick > 30 then tick = 0; H:UpdateFresh() end
    end)
    panel:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Forgewise picks")
        if ns.PriceShare then GameTooltip:AddLine(ns.PriceShare:RefreshedText(), 1, 1, 1) end
        GameTooltip:AddLine("Drag to move. Right-click to reset position.", 1, 1, 1)
        GameTooltip:Show()
    end)
    panel:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local close = CreateFrame("Button", nil, panel)
    close:SetSize(18, 18); close:SetPoint("TOPRIGHT", -6, -7)
    close.t = fs(close, 12, "CENTER"); close.t:SetPoint("CENTER"); close.t:SetText("|cff888888x|r")
    close:SetScript("OnClick", function() ns.settings.showPanel = false; H:Update(true) end)
    local open = CreateFrame("Button", nil, panel)
    open:SetSize(60, 18); open:SetPoint("RIGHT", close, "LEFT", -6, 0)
    open:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Full list")
        GameTooltip:AddLine("Every skill-up, profit craft and upgrade for your professions, sortable.", 1, 1, 1, true); GameTooltip:Show()
    end)
    open:SetScript("OnLeave", function() GameTooltip:Hide() end)
    open.t = fs(open, 11, "RIGHT"); open.t:SetPoint("RIGHT"); open.t:SetText((ns.Theme.AC() .. "full list|r"))
    open:SetScript("OnClick", function() if ns.UI then ns.UI:Toggle() end end)
    -- Tabs: Next (guide + Addon pick) | Profit | Upgrades
    panel.tabs = {}
    local TABS = { { "next", "Next" }, { "profit", "Profit" }, { "gear", "Upgrades" } }
    local tw = (PANEL_W - 20 - 8) / 3
    for i, t in ipairs(TABS) do
        local b = ns.Theme:Button(panel, t[2], tw, "button", 20)
        ns.Theme:Style(b.t, 11)
        b:SetPoint("TOPLEFT", 10 + (i - 1) * (tw + 4), -30)
        b.key = t[1]
        b:SetScript("OnClick", function() ns.settings.picksTab = t[1]; H:RenderPanel() end)
        panel.tabs[i] = b
    end

    panel.sections, panel.rows = {}, {}
    for _, kind in ipairs(ORDER) do
        local c = KIND[kind].color
        local head = fs(panel, 10)
        head:SetTextColor(c[1], c[2], c[3])
        head:SetText(({ guide = "ROUTE", skill = "ADDON PICK  ·  cheapest skill-up",
            profit = "MOST PROFITABLE", gear = "UPGRADES YOU CAN CRAFT" })[kind] or KIND[kind].title:upper())
        panel.sections[kind] = head
        panel.rows[kind] = {}
        for i = 1, 5 do
            local row = CreateFrame("Button", nil, panel)
            row:SetHeight(ROW_H)
            row:SetClipsChildren(true)
            row.hl = ns.Theme:Hover(row)
            row.stripe = row:CreateTexture(nil, "ARTWORK")
            row.stripe:SetPoint("TOPLEFT", 0, -3); row.stripe:SetPoint("BOTTOMLEFT", 0, 3); row.stripe:SetWidth(2)
            row.stripe:SetColorTexture(c[1], c[2], c[3], 0.9)
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetPoint("TOPLEFT", 8, -((ROW_H - ICON) / 2))
            row.icon:SetSize(ICON, ICON)
            row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.tag = fs(row, 11, "RIGHT")
            row.tag:SetPoint("TOPRIGHT", -6, -6)
            row.buy = CreateFrame("Button", nil, row)
            row.buy:SetSize(16, 16); row.buy:SetPoint("BOTTOMRIGHT", -6, 4)
            row.buy.icon = row.buy:CreateTexture(nil, "ARTWORK"); row.buy.icon:SetAllPoints()
            row.buy.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01"); row.buy.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.buy:SetScript("OnClick", function(self)
                local e = self:GetParent().entry
                if e and ns.RecipeVendors then ns.RecipeVendors:Show(e.recipe.name) end
            end)
            row.buy:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Where to buy")
                GameTooltip:AddLine("Vendor and Auction House price, the vendor on your map, and directions.", 1, 1, 1, true); GameTooltip:Show()
            end)
            row.buy:SetScript("OnLeave", function() GameTooltip:Hide() end)
            row.buy:Hide()
            row.name = fs(row, 12)
            row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 7, 0)
            row.name:SetPoint("RIGHT", row.tag, "LEFT", -6, 0)
            ns.Theme:Style(row.name, nil, "text")
            row.detail = fs(row, 10)
            row.detail:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 7, 1)
            row.detail:SetPoint("RIGHT", -6, 0)
            ns.Theme:Style(row.detail, nil, "dim")
            row:SetScript("OnEnter", function(self)
                local e = self.entry
                if not e then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if e.recipe.output then GameTooltip:SetItemByID(e.recipe.output) else GameTooltip:SetText(e.recipe.name or "?") end
                if e.guide then
                    local st = e.guide
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine(("Route step %d/%d: skill %d-%d%s"):format(st.index, st.total, st.from, st.to,
                        st.crafts and (", ~" .. st.crafts .. " crafts") or ""), G_R, G_G, G_B)
                    if st.note then GameTooltip:AddLine(st.note, 1, 1, 1, true) end
                    if st.skippedGrey then GameTooltip:AddLine("Skipped (already grey for you): " .. table.concat(st.skippedGrey, ", "), 0.6, 0.6, 0.6, true) end
                    if not e.learned and st.src ~= "N" then
                        GameTooltip:AddLine("Get it from: " .. ns.Guides:SourceText(st), 1, 1, 1, true)
                    end
                    if e.cost and e.complete then
                        GameTooltip:AddDoubleLine("Mats per craft (Auctionator)", ns:Money(e.cost), 1, 1, 1)
                    end
                    GameTooltip:AddLine("The guide doesn't track prices; the Addon pick (blue) does.", 0.5, 0.5, 0.5, true)
                    GameTooltip:Show()
                    return
                end
                if not e.learned then
                    GameTooltip:AddLine(" ")
                    local how = e.learnHow == "ah" and "Auction House" or (e.learnHow == "vendor" and "Vendor" or "Trainer")
                    GameTooltip:AddDoubleLine("Not known: get it from " .. how,
                        e.learnCost and ns:Money(e.learnCost) or "?", 1, 1, 1, 1, 1, 1)
                    if e.learnHow == "ah" and e.learnAge then
                        GameTooltip:AddLine(("AH price seen %d day(s) ago"):format(e.learnAge), 0.6, 0.6, 0.6)
                    end
                    if e.reqSkill then GameTooltip:AddLine(("Requires skill %d"):format(e.reqSkill), 0.6, 0.6, 0.6) end
                    if e.recipe.sourceText then GameTooltip:AddLine(e.recipe.sourceText, 0.6, 0.6, 0.6, true) end
                    if self.buy:IsShown() then GameTooltip:AddLine("Map icon: where to buy, with directions.", 0.5, 0.8, 1) end
                    if e.learnHow == "ah" then GameTooltip:AddLine("Click to search the AH (when open).", 0.5, 0.5, 0.5) end
                else
                    GameTooltip:AddLine("Click to select this recipe.", 0.5, 0.5, 0.5)
                end
                if kind == "skill" then GameTooltip:AddLine("Right-click: skip this recommendation", 0.5, 0.5, 0.5) end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
            row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            row:SetScript("OnClick", function(self, button)
                local e = self.entry
                if not e then return end
                if button == "RightButton" and kind == "skill" then
                    ns:Skip(e.recipe.name)
                    return
                end
                if e.guide and not e.recipeID then
                    ns:Print("Route: " .. (e.recipe.name or "") .. " — " .. ns.Guides:SourceText(e.guide))
                    return
                end
                if not e.learned and e.learnHow == "ah" then
                    ns:SearchAHFor(ns.db.recipeItems[e.recipe.name])
                elseif C_TradeSkillUI and C_TradeSkillUI.OpenRecipe then
                    pcall(C_TradeSkillUI.OpenRecipe, e.recipeID)
                end
            end)
            panel.rows[kind][i] = row
        end
    end
    panel.empty = fs(panel, 11, "CENTER")
    ns.Theme:Style(panel.empty, nil, "muted")
    panel.empty:SetPoint("TOP", 0, -40); panel.empty:SetWidth(PANEL_W - 30); panel.empty:SetWordWrap(true)
    return panel
end

local TAB_KINDS = { next = { "guide", "skill" }, profit = { "profit" }, gear = { "gear" } }
local TAB_EMPTY = {
    next = "Nothing to suggest at this skill. Run an Auctionator scan so the Addon pick has prices.",
    profit = "No profitable crafts right now. Prices come from your last Auctionator scan.",
    gear = "Nothing you can craft would be an upgrade for your specs.",
}

function H:RenderPanel()
    local p = buildPanel()
    if not p then return end
    if not ns.settings.showPanel or not ns.currentProf then
        p:Hide()
        if ns.UI and ns.UI.UpdateLauncher then ns.UI:UpdateLauncher() end
        return
    end
    p:Show()
    local tab = ns.settings.picksTab or "next"
    if not TAB_KINDS[tab] then tab = "next" end
    for _, b in ipairs(p.tabs) do
        local n = #(self.picks[b.key == "next" and "skill" or b.key] or {})
        if b.key == "next" then n = n + #(self.picks.guide or {}) end
        b:SetKind(b.key == tab and "primary" or "button")
        b.t:SetText(({ next = "Next", profit = "Profit", gear = "Upgrades" })[b.key] .. ((b.key ~= "next" and n > 0) and ("  |cff999999" .. math.min(n, 3) .. "|r") or ""))
    end
    -- which kinds show on this tab, and how many rows each
    local show, per = {}, (tab == "next") and 1 or 3
    for _, kind in ipairs(TAB_KINDS[tab]) do show[kind] = true end
    if tab == "next" then
        if not ns.settings.guides then show.guide = nil end
        if not ns.settings.ourPicks then show.skill = nil end
    end
    -- guide and Addon pick agree: one row
    local agree = tab == "next" and show.guide and show.skill and self.picks.guide and self.picks.skill
        and self.picks.guide[1] and self.picks.skill[1] and self.picks.guide[1].recipeID
        and self.picks.guide[1].recipeID == self.picks.skill[1].recipeID
    local y, any = -58, false
    for _, kind in ipairs(ORDER) do
        local picks = (show[kind] and not (agree and kind == "skill")) and (self.picks[kind] or {}) or {}
        local head = p.sections[kind]
        head:ClearAllPoints()
        head:SetShown(#picks > 0)
        if #picks > 0 then
            any = true
            head:SetPoint("TOPLEFT", 10, y)
            if kind == "guide" then
                head:SetText(agree and "ROUTE  +  ADDON PICK agree" or "ROUTE")
            end
            y = y - 16
        end
        for i, row in ipairs(p.rows[kind]) do
            local e = (i <= per) and picks[i] or nil
            row.entry = e
            row:ClearAllPoints()
            row:SetShown(e ~= nil)
            if e then
                row:SetPoint("TOPLEFT", p, "TOPLEFT", 4, y)
                row:SetPoint("RIGHT", p, "RIGHT", -4, 0)
                local icon = e.recipe.output and C_Item.GetItemIconByID(e.recipe.output) or e.recipe.icon
                row.icon:SetTexture(icon or 134400)
                row.name:SetText(e.recipe.name or "?")
                row.tag:SetText(learnTag(e))
                row.detail:SetText(detailLine(kind, e))
                local buy = not e.learned and ns.settings.vendorMapButton ~= false and ns.RecipeVendors and e.recipe.name and ns.RecipeVendors:Has(e.recipe.name)
                row.buy:SetShown(buy and true or false)
                row.detail:SetPoint("RIGHT", buy and -26 or -6, 0)
                y = y - ROW_H - 2
            end
        end
        if #picks > 0 then y = y - 8 end
    end
    p.empty:ClearAllPoints(); p.empty:SetPoint("TOP", 0, -66)
    p.empty:SetShown(not any)
    if tab == "next" and not ns.settings.guides and not ns.settings.ourPicks then
        p.empty:SetText("The route and the Addon pick are both off. Turn either on in /fw settings > Professions.")
    else
        p.empty:SetText(TAB_EMPTY[tab])
    end
    p:SetHeight(any and (-y + 4) or 120)
    if ns.UI and ns.UI.UpdateLauncher then ns.UI:UpdateLauncher() end
end

-- Cheap fingerprint of the picks so we only redraw when something changed.
local function signature()
    local parts = { tostring(ns.settings.picksTab), tostring(ns.settings.showPanel), tostring(ns.currentProf), tostring(H.glowID), tostring(ns.settings.highlight),
        tostring(H.guideID), tostring(H.guideStep and H.guideStep.index), tostring(ns.settings.guides), tostring(ns.settings.ourPicks) }
    for _, kind in ipairs(ORDER) do
        for _, e in ipairs(H.picks[kind] or {}) do
            table.insert(parts, ("%s:%s:%d:%s"):format(kind, tostring(e.recipeID),
                math.floor((e.profit or e.perPoint or e.rank or 0) / 100), tostring(e.learnCost)))
        end
    end
    return table.concat(parts, "|")
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
function H:Update(force)
    if not ProfessionsFrame or not ProfessionsFrame:IsShown() then return end
    if InCombatLockdown() then self.pendingAfterCombat = true; return end
    return ns:Timed("picks", H.UpdateNow, H, force)
end

-- What the picks depend on; when none of it changed, the last picks still stand.
local function inputsKey()
    local prof = ns.currentProf
    local p = prof and ns.char and ns.char.professions[prof]
    return table.concat({ tostring(prof), p and p.skill or 0, p and p.count or 0, ns.scanVersion or 0, ns.priceVersion or 0,
        ns.gearVersion or 0, ns.itemVersion or 0, ns.settingsVersion or 0 }, "|")
end

function H:UpdateNow(force)
    hookList()
    local key = inputsKey()
    local now = GetTime and GetTime() or 0
    -- settings changes don't all bump a version, so recompute at least every 20s anyway
    if force or key ~= self.lastKey or now - (self.lastComputeAt or 0) > 20 then
        self:Compute()
        self.lastKey, self.lastComputeAt = key, now
    end
    self:UpdateFresh()
    local sig = signature()
    if not force and sig == self.lastSig then return end -- nothing changed: no redraw, no flicker
    self.lastSig = sig
    self:Paint()
    self:RenderPanel()
end

-- the "prices 12m ago" note beside the panel title (also ticks over each minute)
function H:UpdateFresh()
    local p = panel
    if p and p.fresh and ns.PriceShare then p.fresh:SetText(ns.PriceShare:RefreshedText(true)) end
end

-- /fw why : explain the profession-window highlights
function H:Explain()
    local prof = ns.currentProf
    if not prof then ns:Print("Open a profession window first."); return end
    self:Update(true)
    local p = ns.char.professions[prof]
    ns:Print(("%s skill %s/%s · cached recipes: %d"):format(prof, tostring(p and p.skill), tostring(p and p.maxSkill), p and p.count or 0))
    local function nm(id) return id and p and p.recipes[id] and p.recipes[id].name or "none" end
    ns:Print(("Addon pick (blue): %s%s"):format(nm(self.glowID), ns.settings.ourPicks and "" or " · turned off"))
    local st = self.guideStep
    if not st then
        ns:Print("Guide: no step for this skill" .. (ns.settings.guides and "" or " (guides turned off)"))
    else
        local ids = {}
        for id in pairs(self.guideIDs or {}) do
            table.insert(ids, ("%d (%s)"):format(id, p.recipes[id].learned and "learned" or "not learned"))
        end
        ns:Print(("Guide %d-%d: %s · matching recipe IDs: %s"):format(st.from, st.to, st.recipe or st.note or "?",
            #ids > 0 and table.concat(ids, ", ") or "none - name not found in your recipe list"))
    end
    local rows, lit = 0, 0
    local sb = recipeList()
    if sb and sb.ForEachFrame then
        pcall(sb.ForEachFrame, sb, function(f)
            rows = rows + 1
            for _, g in pairs(f.fwGlows or {}) do if g:IsShown() then lit = lit + 1; break end end
        end)
    end
    ns:Print(("Recipe list rows on screen: %d · glowing: %d (scroll so the recipe is visible)"):format(rows, lit))
end

local function queue() ns:Debounce("highlight", 0.5, function() H:Update() end) end
local function queueSlow() ns:Debounce("highlightSlow", 2.5, function() H:Update() end) end
ns:On("TRADE_SKILL_SHOW", queue)
ns:On("BAG_UPDATE_DELAYED", queueSlow) -- looting while the window is open
ns:On("PLAYER_REGEN_ENABLED", function()
    if H.pendingAfterCombat then H.pendingAfterCombat = false; queue() end
end)
ns:On("PLAYER_EQUIPMENT_CHANGED", function() ns.gearVersion = (ns.gearVersion or 0) + 1; queue() end)
ns:OnItemArrived(function() ns:Debounce("highlightItems", 4, function() H:Update() end) end)
ns:On("TRADE_SKILL_SHOW", function() H.lastSig = nil end)
ns:WhenReady(function()
    local a = Auctionator and Auctionator.API and Auctionator.API.v1
    if a and a.RegisterForDBUpdate then pcall(a.RegisterForDBUpdate, "WoWForDummiesPicks", queueSlow) end
end)
