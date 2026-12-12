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

-- One overpriced listing can make Auctionator's latest price wild (3 Sleek Bat Pelts
-- up at 11g each when they sell for 15-55s). When the latest price is far above the
-- usual daily price of the past two weeks, use the usual price instead.
ns.OUTLIER_X = 3        -- latest > 3x the usual price ...
ns.OUTLIER_THIN = 10    -- ... with 10 or fewer up for sale, or
ns.OUTLIER_WILD = 6     -- ... more than 6x the usual price whatever the supply
local function median(t)
    table.sort(t)
    local n = #t
    if n == 0 then return nil end
    if n % 2 == 1 then return t[(n + 1) / 2] end
    return (t[n / 2] + t[n / 2 + 1]) / 2
end
function ns:UsualAHPrice(itemID)
    local db = Auctionator and Auctionator.Database
    if not (db and db.GetPriceHistory) then return nil end
    local ok, hist = pcall(db.GetPriceHistory, db, tostring(itemID))
    if not ok or type(hist) ~= "table" or #hist < 4 then return nil end
    local newest = hist[1].rawDay
    local prices = {}
    for i = 2, #hist do          -- newest first; skip the latest day itself
        local h = hist[i]
        if newest and h.rawDay and newest - h.rawDay > 14 then break end
        local p = h.maxSeen or h.minSeen
        if type(p) == "number" and p > 0 then prices[#prices + 1] = p end
    end
    if #prices < 3 then return nil end
    return median(prices), hist[1].available
end
function ns:SaneAHPrice(itemID, price)
    if not price or ns.settings.ahOutlierGuard == false then return price, false end
    local usual, available = ns:UsualAHPrice(itemID)
    if not usual or usual <= 0 then return price, false end
    local thin = type(available) ~= "number" or available <= ns.OUTLIER_THIN
    if (price > usual * ns.OUTLIER_X and thin) or price > usual * ns.OUTLIER_WILD then
        return math.floor(usual), true
    end
    return price, false
end

function ns:AHPriceUncached(itemID)
    if not itemID then return nil end
    local a = api()
    local price, age
    if a then
        local ok, p = pcall(a.GetAuctionPriceByItemID, CALLER, itemID)
        if ok and p and p > 0 then price = ns:SaneAHPrice(itemID, p) end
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
