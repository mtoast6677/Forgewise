-- Forgewise: pricing (Auctionator API v1 + merchant prices + vendor sell price)
local _, ns = ...

local CALLER = "WoWForDummies"

local function api()
    return Auctionator and Auctionator.API and Auctionator.API.v1
end

function ns:HasAuctionator()
    return api() ~= nil
end

-- Prices only change when Auctionator's database does, so cache lookups until then.
local memo = {}
local NONE = {}
function ns:ResetPriceCache()
    wipe(memo)
    ns.priceVersion = (ns.priceVersion or 0) + 1
    if ns.Disenchant and ns.Disenchant.ClearCache then ns.Disenchant:ClearCache() end
end

-- Returns AH price (copper), age in days, and source ("auctionator" | "shared"),
-- or nil if unknown/too old.
function ns:AHPrice(itemID)
    if not itemID then return nil end
    local m = memo[itemID]
    if m then
        if m == NONE then return nil end
        return m[1], m[2], m[3]
    end
    local price, age, src = ns:AHPriceUncached(itemID)
    memo[itemID] = price and { price, age, src } or NONE
    return price, age, src
end

function ns:AHPriceUncached(itemID)
    if not itemID then return nil end
    local a = api()
    local price, age
    if a then
        local ok, p = pcall(a.GetAuctionPriceByItemID, CALLER, itemID)
        if ok and p and p > 0 then price = p end
        if price and a.GetAuctionAgeByItemID then
            local ok2, d = pcall(a.GetAuctionAgeByItemID, CALLER, itemID)
            if ok2 then age = d end
        end
    end
    local tooOld = age and ns.settings.maxPriceAgeDays and age > ns.settings.maxPriceAgeDays
    -- other addon users' prices: only when yours is missing, too old, or older than theirs
    if ns.PriceShare then
        local sp, sage = ns.PriceShare:Get(itemID, price)
        if sp and (not price or tooOld or (age and sage < age)) then
            return sp, sage, "shared"
        end
    end
    if not price then return nil end
    if tooOld then return nil, age end
    return price, age, "auctionator"
end

-- Per-unit price to buy from a merchant (captured when you visit vendors).
function ns:VendorBuy(itemID)
    return ns.db.vendorItems[itemID]
end

-- Price a vendor pays you.
function ns:VendorSell(itemID)
    local info = ns:ItemInfo(itemID)
    return info and info.sellPrice or nil
end

-- Cheapest way to acquire one unit of a reagent.
-- Returns copper, source ("ah" | "vendor")
function ns:ReagentUnitCost(itemID)
    local ah = ns:AHPrice(itemID)
    local vendor = ns:VendorBuy(itemID)
    if ah and vendor then
        if vendor <= ah then return vendor, "vendor" end
        return ah, "ah"
    end
    if vendor then return vendor, "vendor" end
    if ah then return ah, "ah" end
    return nil
end

-- What one crafted item is worth to you, after AH cut.
-- Soulbound items fall back to the vendor sell price.
-- Returns copper, source ("ah" | "vendor")
function ns:OutputUnitValue(itemID)
    local info = ns:ItemInfo(itemID)
    local bop = info and info.bindType == 1
    local ah = (not bop) and ns:AHPrice(itemID) or nil
    local net = ah and ah * (1 - ns.settings.ahCut) or nil
    local vend = info and info.sellPrice or 0
    if net and net >= vend then return net, "ah" end
    if vend and vend > 0 then return vend, "vendor" end
    if net then return net, "ah" end
    return nil
end

-- Auctionator finished a scan: our numbers are stale.
ns:WhenReady(function()
    local a = api()
    if a and a.RegisterForDBUpdate then
        pcall(a.RegisterForDBUpdate, CALLER, function()
            ns:Debounce("ahupdate", 2.0, function()
                ns:ResetPriceCache()
                if ns.UI and ns.UI:IsShown() then ns.UI:Refresh() end
            end)
        end)
    end
end)
