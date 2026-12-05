-- Forgewise: where to buy a recipe. Vendor list (bundled 1.12 data, RecipeVendorData.lua),
-- vendor vs Auction House price, a map pin, and directions: Polestar's route planner when
-- Polestar is installed (Polestar.Nav.API), else TomTom, else the game's own map pin.
local _, ns = ...
local RV = {}
ns.RecipeVendors = RV

local OWNER = "Forgewise"

local function norm(s) return s and s:lower():gsub("[^%w]", "") or nil end
local function readable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end

local index
local function data() return ns.RecipeVendorData or { npc = {}, recipe = {} } end
local function lookup(name)
    if not name then return nil end
    if not index then
        index = {}
        for k, v in pairs(data().recipe) do index[norm(k)] = { name = k, raw = v } end
    end
    return index[norm(name)]
end

-- World (continent) coordinates -> map coordinates, done by the game itself
local function toMap(continent, wx, wy)
    if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
    local ok, uiMap, pos = pcall(C_Map.GetMapPosFromWorldPos, continent, CreateVector2D(wx, wy))
    if ok and uiMap and pos then
        local x, y = pos:GetXY()
        if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return uiMap, x, y end
    end
end

local function playerWorld()
    local ok, y, x, _, inst = pcall(UnitPosition, "player")
    -- UnitPosition's first value is the north axis (the database's x)
    if ok and readable(y) and readable(x) and y and x then return y, x, inst end
end

-- Cheap: vendors for your faction (price only, no map math). Cached per faction.
local quick, quickSide = {}, nil
local function quickInfo(recipeName)
    local hit = lookup(recipeName)
    if not hit then return nil end
    local side = (UnitFactionGroup("player") == "Horde") and "H" or "A"
    if side ~= quickSide then wipe(quick); quickSide = side end
    local q = quick[hit.name]
    if q then return q end
    local itemID, skill, req, list = strsplit("\t", hit.raw)
    q = { name = hit.name, item = tonumber(itemID), req = tonumber(req), n = 0 }
    for v in (list or ""):gmatch("[^;]+") do
        local _, sides, _, _, _, price = strsplit(":", v)
        if sides:find(side, 1, true) then
            q.n = q.n + 1
            price = tonumber(price) or 0
            if not q.price or price < q.price then q.price = price end
        end
    end
    quick[hit.name] = q
    return q
end

-- itemID -> recipe name, for the merchant window
local byItem
function RV:NameForItem(itemID)
    if not itemID then return nil end
    if not byItem then
        byItem = {}
        for k, v in pairs(data().recipe) do
            local id = tonumber((strsplit("\t", v)))
            if id then byItem[id] = k end
        end
    end
    return byItem[itemID]
end

-- Everything known about buying this recipe, vendors for your faction nearest first
function RV:Info(recipeName)
    local hit = lookup(recipeName)
    if not hit then return nil end
    local itemID, skill, req, list = strsplit("\t", hit.raw)
    local side = (UnitFactionGroup("player") == "Horde") and "H" or "A"
    local px, py, pinst = playerWorld()
    local info = { name = hit.name, item = tonumber(itemID), skill = tonumber(skill), req = tonumber(req), vendors = {} }
    for v in (list or ""):gmatch("[^;]+") do
        local npc, sides, cont, wx, wy, price, lim = strsplit(":", v)
        if sides:find(side, 1, true) then
            npc, cont, wx, wy = tonumber(npc), tonumber(cont), tonumber(wx), tonumber(wy)
            local raw = data().npc[npc] or ("NPC " .. npc)
            local nm, sub = strsplit("\t", raw)
            local e = { npc = npc, name = nm, sub = sub, cont = cont, wx = wx, wy = wy,
                price = tonumber(price) or 0, limited = lim == "1" }
            e.map, e.x, e.y = toMap(cont, wx, wy)
            local mi = e.map and C_Map.GetMapInfo(e.map)
            e.zone = mi and mi.name or (cont == 1 and "Kalimdor" or "Eastern Kingdoms")
            if px and pinst == cont then e.dist = math.sqrt((px - wx) ^ 2 + (py - wy) ^ 2) end
            info.vendors[#info.vendors + 1] = e
        end
    end
    table.sort(info.vendors, function(a, b)
        if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
        if a.dist and b.dist then return a.dist < b.dist end
        return a.name < b.name
    end)
    info.vendorPrice = info.vendors[1] and info.vendors[1].price
    if info.item then info.ahPrice, info.ahAge = ns:AHPrice(info.item) end
    return info
end

-- Cheapest vendor price for your faction (nil: no vendor sells it to you)
function RV:Price(recipeName)
    local q = quickInfo(recipeName)
    if not q or q.n == 0 then return nil end
    return q.price, q
end

function RV:Has(recipeName)
    local q = quickInfo(recipeName)
    return q and q.n > 0 or false
end

local function coordText(v)
    if not v.x then return v.zone end
    return ("%s (%.1f, %.1f)"):format(v.zone, v.x * 100, v.y * 100)
end
local function distText(v)
    if not v.dist then return "other continent" end
    if v.dist < 1000 then return ("%d yd"):format(math.floor(v.dist)) end
    return ("%.1fk yd"):format(v.dist / 1000)
end
RV.CoordText, RV.DistText = coordText, distText

local function itemLink(info)
    local link = info.item and select(2, C_Item.GetItemInfo(info.item))
    return link or ("[" .. info.name .. "]")
end

-- The chat line: recipe, vendor price, AH price, where
function RV:ChatLine(info, v)
    v = v or info.vendors[1]
    local parts = { itemLink(info) }
    if v then parts[#parts + 1] = "vendor " .. ns:Money(v.price, true) end
    if info.ahPrice then
        local age = info.ahAge and info.ahAge > 0 and (" (" .. info.ahAge .. "d old)") or ""
        parts[#parts + 1] = "AH " .. ns:Money(info.ahPrice, true) .. age
    else
        parts[#parts + 1] = "AH: no price"
    end
    if v then parts[#parts + 1] = v.name .. ", " .. coordText(v) .. (v.limited and " · limited stock" or "") end
    ns:Print(table.concat(parts, "  ·  "))
end

---------------------------------------------------------------------------
-- Map pin and directions
---------------------------------------------------------------------------
function RV:Provider()
    local api = Polestar and Polestar.Nav and Polestar.Nav.API
    if api and api.Navigate then return "Polestar" end
    if TomTom and TomTom.AddWaypoint then return "TomTom" end
    return "map pin"
end

function RV:Pin(v, open)
    if not v.map then return false end
    if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(v.map) then return false end
    local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(v.map, v.x, v.y))
    if ok and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
    if open and not InCombatLockdown() and OpenWorldMap then pcall(OpenWorldMap, v.map) end
    return ok
end

function RV:Directions(v, label)
    if not v.map then ns:Print("Can't place " .. v.name .. " on the map."); return end
    local title = label or v.name
    local api = Polestar and Polestar.Nav and Polestar.Nav.API
    if api and api.Navigate then
        if api.Navigate(OWNER, v.map, v.x, v.y, title) then
            ns:Print("Polestar is routing you to " .. v.name .. " (" .. coordText(v) .. ").")
            return
        end
    end
    if TomTom and TomTom.AddWaypoint then
        local ok = pcall(TomTom.AddWaypoint, TomTom, v.map, v.x, v.y, { title = title, from = OWNER, persistent = false })
        if ok then ns:Print("TomTom arrow set to " .. v.name .. " (" .. coordText(v) .. ").") return end
    end
    if RV:Pin(v, false) then
        ns:Print("Map pin set on " .. v.name .. " (" .. coordText(v) .. "). Follow the marker on your screen. Install Polestar for full walking and flight directions.")
    else
        ns:Print(v.name .. ": " .. coordText(v))
    end
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local F
local ROWS = 4
local function build()
    local Th = ns.Theme
    F = CreateFrame("Frame", "ForgewiseRecipeVendor", UIParent, "BackdropTemplate")
    F:SetSize(380, 112 + ROWS * 40)
    F:SetPoint("CENTER", 0, 120)
    F:SetFrameStrata("DIALOG")
    F:SetMovable(true); F:EnableMouse(true); F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving); F:SetScript("OnDragStop", F.StopMovingOrSizing)
    F:SetClampedToScreen(true)
    if Th and Th.Window then Th:Window(F) end
    if UISpecialFrames then tinsert(UISpecialFrames, "ForgewiseRecipeVendor") end
    F.icon = F:CreateTexture(nil, "ARTWORK"); F.icon:SetSize(32, 32); F.icon:SetPoint("TOPLEFT", 12, -12)
    F.title = F:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    F.title:SetPoint("TOPLEFT", F.icon, "TOPRIGHT", 8, -1); F.title:SetPoint("RIGHT", -30, 0); F.title:SetJustifyH("LEFT")
    F.prices = F:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    F.prices:SetPoint("TOPLEFT", F.icon, "BOTTOMRIGHT", 8, 14); F.prices:SetPoint("RIGHT", -12, 0); F.prices:SetJustifyH("LEFT")
    local close = CreateFrame("Button", nil, F, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    F.head = F:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    F.head:SetPoint("TOPLEFT", 12, -56); F.head:SetText("SOLD BY (nearest first)")
    F.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Frame", nil, F)
        r:SetSize(356, 36); r:SetPoint("TOPLEFT", 12, -70 - (i - 1) * 40)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.name:SetPoint("TOPLEFT", 0, -2); r.name:SetPoint("RIGHT", -150, 0); r.name:SetJustifyH("LEFT")
        r.where = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.where:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.where:SetPoint("RIGHT", -150, 0); r.where:SetJustifyH("LEFT")
        r.go = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        r.go:SetSize(78, 22); r.go:SetPoint("RIGHT", 0, 0); r.go:SetText("Directions")
        r.map = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        r.map:SetSize(62, 22); r.map:SetPoint("RIGHT", r.go, "LEFT", -4, 0); r.map:SetText("Map")
        F.rows[i] = r
    end
    F.foot = F:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    F.foot:SetPoint("BOTTOMLEFT", 12, 12); F.foot:SetPoint("RIGHT", -12, 0); F.foot:SetJustifyH("LEFT")
end

function RV:Show(recipeName, ask)
    local info = RV:Info(recipeName)
    if not info or #info.vendors == 0 then
        ns:Print("No vendor sells " .. (recipeName or "that recipe") .. " to your faction in the classic data.")
        return
    end
    if not F then build() end
    F.info = info
    F.icon:SetTexture(info.item and C_Item.GetItemIconByID(info.item) or 134939)
    local link = itemLink(info)
    F.title:SetText(link)
    local ah = info.ahPrice and (ns:Money(info.ahPrice, true) .. ((info.ahAge and info.ahAge > 0) and (" (" .. info.ahAge .. "d old)") or "")) or "no price"
    F.prices:SetText(("Vendor %s   ·   Auction House %s%s"):format(ns:Money(info.vendorPrice or 0, true), ah,
        info.req and info.req > 0 and ("   ·   needs skill " .. info.req) or ""))
    for i, r in ipairs(F.rows) do
        local v = info.vendors[i]
        if v then
            r:Show()
            r.name:SetText(v.name .. (v.sub and ("  |cff999999<" .. v.sub .. ">|r") or "") .. (v.limited and "  |cffffcc66limited|r" or ""))
            r.where:SetText(coordText(v) .. "  ·  " .. distText(v))
            r.map:SetEnabled(v.map ~= nil)
            r.map:SetScript("OnClick", function() RV:Pin(v, true) end)
            r.go:SetScript("OnClick", function() RV:Directions(v, info.name) end)
        else
            r:Hide()
        end
    end
    F:SetHeight(112 + math.min(ROWS, #info.vendors) * 40)
    F.foot:SetText("Directions use " .. RV:Provider() .. ".  Classic (1.12) vendor data; WoW Forever may differ.")
    F:Show()
    RV:Pin(info.vendors[1], false)
    if ns.settings.vendorChatInfo ~= false then RV:ChatLine(info) end
    if ask ~= false and ns.settings.vendorAskDirections ~= false then RV:Ask(info) end
end

-- "Get directions to <vendor>?"
-- Never assign the StaticPopupDialogs global itself (that taints every Blizzard popup);
-- only add our own key to the existing table.
local POPUPS = _G.StaticPopupDialogs
if POPUPS then POPUPS["FORGEWISE_VENDOR_DIRECTIONS"] = {
    text = "Get directions to %s in %s to buy %s?",
    button1 = YES, button2 = NO,
    OnAccept = function(self, data) if data then RV:Directions(data.v, data.label) end end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
} end
function RV:Ask(info)
    local v = info.vendors[1]
    if not v or not v.map then return end
    if not (POPUPS and StaticPopup_Show) then return end
    local d = StaticPopup_Show("FORGEWISE_VENDOR_DIRECTIONS", v.name, v.zone, info.name)
    if d then d.data = { v = v, label = info.name } end
end

---------------------------------------------------------------------------
-- Merchant window: purple glow on recipes Forgewise suggests buying
---------------------------------------------------------------------------
-- Recipe names (not yet learned) that show up in your picks: route steps, top
-- skill-ups, profits and upgrades for each of your professions.
function RV:Suggested()
    local out = {}
    if not (ns.char and ns.char.professions) then return out end
    local n = ns.settings.picksPerSection or 3
    local function add(e)
        local r = e and e.recipe
        if r and r.name and not e.learned and not r.learned then out[r.name] = true end
    end
    for pname, prof in pairs(ns.char.professions) do
        if type(prof) == "table" then
            local lists = {}
            if ns.settings.ourPicks ~= false then lists[#lists + 1] = function() return ns:GetSkillUps(pname) end end
            lists[#lists + 1] = function() return ns:GetProfitable(pname) end
            if ns.GetUpgrades then lists[#lists + 1] = function() return ns:GetUpgrades(pname) end end
            for _, fn in ipairs(lists) do
                local ok, list = pcall(fn)
                if ok and type(list) == "table" then for i = 1, math.min(n, #list) do add(list[i]) end end
            end
            -- route steps (current + next)
            if ns.Guides and ns.settings.guides ~= false and not (ns.Integrations and ns.Integrations.OurGuides and not ns.Integrations:OurGuides()) then
                for k = 0, 1 do
                    local ok, st = pcall(ns.Guides.Step, ns.Guides, pname, prof.skill or 0, k)
                    if ok and st and st.recipe then
                        local _, r = ns.Guides:FindRecipe(pname, st.recipe)
                        if not (r and r.learned) and st.src ~= "K" then out[r and r.name or st.recipe] = true end
                    end
                end
            end
        end
    end
    return out
end

local merchant = { suggested = nil, glowing = {} }
RV.merchant = merchant

local function clearMerchantGlow()
    for f in pairs(merchant.glowing) do ns:HideGlow(f) end
    wipe(merchant.glowing)
end

function RV:UpdateMerchant()
    clearMerchantGlow()
    if ns.settings.merchantGlow == false or not merchant.suggested then return end
    local mf = MerchantFrame
    if not (mf and mf:IsShown()) or (mf.selectedTab and mf.selectedTab ~= 1) then return end
    local per = MERCHANT_ITEMS_PER_PAGE or 10
    local page = mf.page or 1
    for i = 1, per do
        local f = _G["MerchantItem" .. i]
        local idx = (page - 1) * per + i
        local id = f and f:IsShown() and GetMerchantItemID and GetMerchantItemID(idx)
        local name = id and RV:NameForItem(id)
        if name and merchant.suggested[name] then
            ns:ShowGlow(f, ns.GLOW_PURPLE, 1)
            merchant.glowing[f] = true
        end
    end
end

local hooked
local function hookMerchant()
    if hooked then return end
    hooked = true
    for _, fn in ipairs({ "MerchantFrame_Update", "MerchantFrame_UpdateMerchantInfo" }) do
        if type(_G[fn]) == "function" then
            hooksecurefunc(fn, function() if merchant.suggested then RV:UpdateMerchant() end end)
        end
    end
end

function RV:OnMerchantShow()
    merchant.suggested = nil
    if ns.settings.merchantGlow == false then return end
    -- does this vendor sell any recipe at all? (cheap check before running the analysis)
    local sells = {}
    local count = (GetMerchantNumItems and GetMerchantNumItems()) or 0
    for i = 1, count do
        local id = GetMerchantItemID and GetMerchantItemID(i)
        local name = id and RV:NameForItem(id)
        if name then sells[#sells + 1] = { name = name, id = id } end
    end
    if #sells == 0 then return end
    local sug = RV:Suggested()
    local hits = {}
    for _, s in ipairs(sells) do if sug[s.name] then hits[#hits + 1] = s end end
    if #hits == 0 then return end
    merchant.suggested = sug
    hookMerchant()
    RV:UpdateMerchant()
    local names = {}
    for _, h in ipairs(hits) do
        names[#names + 1] = (select(2, C_Item.GetItemInfo(h.id))) or ("[" .. h.name .. "]")
    end
    ns:Print(("This vendor sells %d recipe%s Forgewise suggests (purple glow): %s"):format(#hits, #hits == 1 and "" or "s", table.concat(names, ", ")))
end

ns:On("MERCHANT_SHOW", function() ns:Debounce("fwMerchant", 0.2, function() RV:OnMerchantShow() end) end)
ns:On("MERCHANT_UPDATE", function() if merchant.suggested then ns:Debounce("fwMerchantUpd", 0.1, function() RV:UpdateMerchant() end) end end)
ns:On("MERCHANT_CLOSED", function() merchant.suggested = nil; clearMerchantGlow() end)
