-- Forgewise: recipe market
-- Maps recipe names -> the item that teaches them ("Plans: Heavy Mace" -> Heavy Mace),
-- so unknown recipes can be priced from Auctionator. Sources:
--   * Auctionator's price database (every item it has seen in a scan)
--   * AH browse results while you search
--   * Merchant windows
local _, ns = ...

local RECIPE_CLASS = (Enum and Enum.ItemClass and Enum.ItemClass.Recipe) or 9
local pending = {}

local function recipeNameFromItem(name)
    return name:match("^[^:]+:%s*(.+)$") or name
end

-- "Requires Blacksmithing (125)" on the recipe item tooltip
local function skillReq(itemID)
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
    if not ok or not data or not data.lines then return end
    for _, line in ipairs(data.lines) do
        local t = line.leftText
        if t then
            local skill, lvl = t:match("^Requires (.-) %((%d+)%)$")
            if skill and lvl then return skill, tonumber(lvl) end
        end
    end
end

function ns:IsRecipeItem(itemID)
    return itemID and select(6, C_Item.GetItemInfoInstant(itemID)) == RECIPE_CLASS
end

function ns:IndexRecipeItem(itemID, observedPrice)
    if not ns.db or not ns:IsRecipeItem(itemID) then return end
    local name = C_Item.GetItemNameByID(itemID) or (C_Item.GetItemInfo(itemID))
    if not name then
        pending[itemID] = observedPrice or true
        C_Item.RequestLoadItemDataByID(itemID)
        return
    end
    local key = recipeNameFromItem(name)
    local e = ns.db.recipeItems[key] or {}
    e.id, e.itemName = itemID, name
    if observedPrice and observedPrice > 0 then e.observed, e.seen = observedPrice, time() end
    if not e.reqChecked then
        e.reqSkill, e.req = skillReq(itemID)
        e.reqChecked = true
    end
    ns.db.recipeItems[key] = e
end

ns:On("GET_ITEM_INFO_RECEIVED", function(itemID, success)
    local p = pending[itemID]
    if p == nil then return end
    pending[itemID] = nil
    if success then ns:IndexRecipeItem(itemID, p ~= true and p or nil) end
end)

-- Best current listing for a recipe you don't know.
-- Returns entry, price, ageDays
function ns:RecipeListing(recipeName)
    local e = ns.db.recipeItems[recipeName]
    if not e or not e.id then return nil end
    local price, age = ns:AHPrice(e.id)
    if not price and e.observed and e.seen then
        local days = (time() - e.seen) / 86400
        if days <= (ns.settings.maxPriceAgeDays or 14) then price, age = e.observed, math.floor(days) end
    end
    return e, price, age
end

---------------------------------------------------------------------------
-- Auctionator DB sweep (chunked so it never hitches)
---------------------------------------------------------------------------
-- Each item ID is looked at once per session; later sweeps only touch new IDs.
local sweeping = false
local checked = {}
local function sweepAuctionatorDB()
    if sweeping then return end
    local db = _G.AUCTIONATOR_PRICE_DATABASE
    if type(db) ~= "table" then return end
    local ids = {}
    for _, realm in pairs(db) do
        if type(realm) == "table" then
            for k in pairs(realm) do
                local id = tonumber(k)
                if id and not checked[id] then checked[id] = true; table.insert(ids, id) end
            end
        end
    end
    if #ids == 0 then return end
    sweeping = true
    local i = 1
    local function step()
        local t0 = debugprofilestop and debugprofilestop() or 0
        -- stay under ~2 ms per frame
        while i <= #ids do
            local id = ids[i]
            i = i + 1
            if ns:IsRecipeItem(id) then ns:IndexRecipeItem(id) end
            if debugprofilestop and (debugprofilestop() - t0) > 2 then break end
        end
        if i <= #ids then C_Timer.After(0, step) else sweeping = false end
    end
    step()
end

ns:WhenReady(function()
    ns.db.recipeItems = ns.db.recipeItems or {}
    C_Timer.After(8, sweepAuctionatorDB)
    local a = Auctionator and Auctionator.API and Auctionator.API.v1
    if a and a.RegisterForDBUpdate then
        pcall(a.RegisterForDBUpdate, "WoWForDummiesRecipes", function()
            ns:Debounce("recipesweep", 15, sweepAuctionatorDB)
        end)
    end
end)

---------------------------------------------------------------------------
-- Live AH browsing
---------------------------------------------------------------------------
-- each browse update hands back the whole list: only look at listings not seen yet
local browsed = {}
local function indexBrowse(results)
    for _, b in ipairs(results or {}) do
        local id = b.itemKey and b.itemKey.itemID
        if id and browsed[id] ~= b.minPrice then
            browsed[id] = b.minPrice or false
            ns:IndexRecipeItem(id, b.minPrice)
        end
    end
end
ns:On("AUCTION_HOUSE_CLOSED", function() wipe(browsed) end)
ns:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function()
    if C_AuctionHouse and C_AuctionHouse.GetBrowseResults then indexBrowse(C_AuctionHouse.GetBrowseResults()) end
end)
ns:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function(added) indexBrowse(added) end)

-- Search the AH for a recipe item (uses Auctionator if the AH is open).
function ns:SearchAHFor(entry)
    if not entry or not entry.itemName then return false end
    local a = Auctionator and Auctionator.API and Auctionator.API.v1
    local ahOpen = AuctionHouseFrame and AuctionHouseFrame:IsShown()
    if a and a.MultiSearchExact and ahOpen then
        return pcall(a.MultiSearchExact, "WoWForDummies", { entry.itemName })
    end
    ns:Print(("Buy |cffffd100%s|r at the Auction House."):format(entry.itemName))
    return false
end
