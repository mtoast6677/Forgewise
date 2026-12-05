-- Forgewise: analysis (profit + skill-up). Gear upgrades live in Gear.lua.
local _, ns = ...

local function bagCount(itemID)
    return C_Item.GetItemCount(itemID, true, false, true) or 0
end

-- How a recipe you don't know can be obtained right now, cheapest first.
-- Returns learnable, cost, how ("trainer"|"vendor"|"ah"), reqSkill, ageDays
function ns:LearnInfo(prof, r)
    if r.learned then return true, 0 end
    local skill = prof.skill or 0
    local options = {}

    local t = ns.db.trainer[r.name]
    if t and ((not t.req) or t.req <= skill) then
        table.insert(options, { cost = t.cost, how = "trainer", req = t.req })
    end
    local v = ns.db.vendorRecipes[r.name]
    if v then table.insert(options, { cost = v.cost, how = "vendor" })
    elseif ns.RecipeVendors and ns.settings.vendorRecipePicks ~= false and (r.source == "vendor" or r.source == nil) then
        local price, info = ns.RecipeVendors:Price(r.name)
        if price and ((info.req or 0) <= skill) then table.insert(options, { cost = price, how = "vendor", req = info.req }) end
    end

    local listing, price, age = ns:RecipeListing(r.name)
    if listing and price and ((not listing.req) or listing.req <= skill) then
        table.insert(options, { cost = price, how = "ah", req = listing.req, age = age })
    end

    if #options == 0 then
        -- Source known from the recipe itself, cost not seen yet.
        if (r.source == "trainer" and not t) or r.source == "vendor" then
            return true, nil, r.source
        end
        return false
    end
    table.sort(options, function(a, b) return (a.cost or math.huge) < (b.cost or math.huge) end)
    local o = options[1]
    return true, o.cost, o.how, o.req, o.age
end

function ns:EvaluateRecipe(prof, recipeID, r)
    local learnable, learnCost, how, reqSkill, learnAge = ns:LearnInfo(prof, r)
    if not r.learned and not (ns.settings.includeLearnable and learnable) then return nil end

    local cost, missing, crafts = 0, {}, math.huge
    for _, rg in ipairs(r.reagents or {}) do
        local unit = ns:ReagentUnitCost(rg.id)
        local have = bagCount(rg.id)
        crafts = math.min(crafts, math.floor(have / rg.qty))
        if unit then
            local need = rg.qty
            if ns.settings.ownedMatsFree then need = math.max(0, rg.qty - have) end
            cost = cost + unit * need
        else
            table.insert(missing, rg.id)
        end
    end
    if crafts == math.huge then crafts = 0 end

    local yield = ((r.qMin or 1) + (r.qMax or r.qMin or 1)) / 2
    local unitValue, valueSrc
    if r.output then unitValue, valueSrc = ns:OutputUnitValue(r.output) end
    local value = unitValue and unitValue * yield or nil

    return {
        recipeID = recipeID, recipe = r, prof = prof,
        cost = cost, missing = missing, complete = #missing == 0,
        value = value, valueSrc = valueSrc, yield = yield,
        profit = value and (value - cost) or nil,
        crafts = crafts,
        learned = r.learned, learnCost = learnCost, learnHow = how, reqSkill = reqSkill, learnAge = learnAge,
    }
end

function ns:EachRecipe(filterProf, fn)
    for name, prof in pairs(ns.char.professions or {}) do
        if not filterProf or filterProf == name then
            for id, r in pairs(prof.recipes or {}) do fn(prof, id, r) end
        end
    end
end

---------------------------------------------------------------------------
-- 1. Profitable crafts
---------------------------------------------------------------------------
function ns:GetProfitable(filterProf)
    local out = {}
    ns:EachRecipe(filterProf, function(prof, id, r)
        if not r.output then return end
        local e = ns:EvaluateRecipe(prof, id, r)
        if e and e.complete and e.cost > 0 then
            -- enchanters: disenchanting the result may beat selling it
            local de = ns:CraftDisenchantValue(r.output)
            if de then
                de = de * (e.yield or 1)
                if not e.value or de > e.value then
                    e.value, e.valueSrc, e.profit, e.viaDE = de, "de", de - e.cost, true
                end
            end
        end
        if e and e.complete and e.value and e.cost > 0 and e.profit and e.profit >= math.max(1, ns.settings.minProfit or 500) then
            e.margin = e.profit / e.cost
            table.insert(out, e)
        end
    end)
    table.sort(out, function(a, b) return a.profit > b.profit end)
    return out
end

---------------------------------------------------------------------------
-- What the crafted item is good for. The Addon pick only counts resale value
-- for things that actually sell or get used:
--   reagent  - used in other recipes you know or can learn (bolts, bars, tubes, parts)
--   common   - consumables, bags, ammo, trade goods
--   popular  - blue (rare+) gear listed on the AH recently with a real profit
--   gear     - other gear: slow to sell, valued at vendor price, picked last
---------------------------------------------------------------------------
local reagentSet
local function usedAsReagent(itemID)
    if not reagentSet then
        reagentSet = {}
        for _, prof in pairs(ns.char.professions or {}) do
            for _, r in pairs(prof.recipes or {}) do
                for _, rg in ipairs(r.reagents or {}) do reagentSet[rg.id] = true end
            end
        end
    end
    return reagentSet[itemID]
end
ns.UsedAsReagent = usedAsReagent

-- What crafting this and disenchanting it is worth to *this* character
-- (needs Enchanting high enough for the item). Per crafted item; nil if not possible.
function ns:CraftDisenchantValue(itemID)
    if ns.settings.pickDisenchant == false or not itemID then return nil end
    local DE = ns.Disenchant
    if not (DE and DE.Evaluate and DE.CanDisenchant) then return nil end
    local ok, ev, _, missing, _, info, band = pcall(DE.Evaluate, DE, itemID)
    if not ok or not ev or ev <= 0 or not info then return nil end
    local can = DE:CanDisenchant(info, band)
    if not can then return nil end
    return ev, missing
end

local COMMON_CLASS = { [0] = "consumable", [1] = "bag", [5] = "reagent", [6] = "ammo", [7] = "trade good", [12] = "quest item" }
ns.POPULAR_MAX_AGE = 2       -- days since Auctionator last saw it listed
ns.POPULAR_MIN_PROFIT = 5000 -- 50s, and at least 25% over material cost

function ns:OutputUse(e)
    local itemID = e.recipe and e.recipe.output
    if not itemID then return "common", nil end -- enchants etc.: nothing to sell
    if usedAsReagent(itemID) then return "reagent", "used in other recipes" end
    local classID = select(6, C_Item.GetItemInfoInstant(itemID))
    if classID and COMMON_CLASS[classID] then return "common", COMMON_CLASS[classID] end
    local info = ns:ItemInfo(itemID)
    local quality = (info and info.quality) or (C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID)) or 0
    if quality >= 3 and e.profit and e.cost then
        local price, age = ns:AHPrice(itemID)
        if price and (age == nil or age <= ns.POPULAR_MAX_AGE)
            and e.profit >= math.max(ns.POPULAR_MIN_PROFIT, e.cost * 0.25) then
            return "popular", "sought-after blue"
        end
    end
    return "gear", "gear: slow to sell"
end

---------------------------------------------------------------------------
-- 2. Best skill-ups (lowest net cost per expected skill point; commonly used
--    crafts first when pickUseful is on)
---------------------------------------------------------------------------
function ns:GetSkillUps(filterProf)
    local out = {}
    reagentSet = nil -- rebuilt from every scanned profession, so parts used later count
    ns:EachRecipe(filterProf, function(prof, id, r)
        if (prof.maxSkill or 0) > 0 and (prof.skill or 0) >= prof.maxSkill then return end
        if ns:IsSkipped(r.name) then return end
        local diff = r.difficulty
        if diff == nil then return end
        local chance = (ns.settings.skillChance[diff] or 0) * (r.numSkillUps or 1)
        if chance <= 0 then return end
        local e = ns:EvaluateRecipe(prof, id, r)
        if not e or not e.complete then return end
        local net = e.cost
        e.useKind, e.useLabel = ns:OutputUse(e)
        e.useful = e.useKind ~= "gear"
        if ns.settings.recoverValue then
            local back = 0 -- what you get back per craft
            if e.value and (e.useful or ns.settings.pickUseful == false) then back = e.value
            else back = (ns:VendorSell(r.output) or 0) * (e.yield or 1) end -- hard-to-sell gear: vendor price
            -- enchanters: craft it, then disenchant it, if that's worth more
            local de = ns:CraftDisenchantValue(r.output)
            if de then
                de = de * (e.yield or 1)
                e.deValue = de
                if de > back then
                    back = de
                    e.viaDE = true
                    e.useKind, e.useLabel, e.useful = "disenchant", ("craft & disenchant (~%s mats)"):format(ns:Money(de, true)), true
                end
            end
            net = e.cost - back
        end
        e.chance = chance
        e.netPerCraft = net
        e.perPoint = net / chance
        table.insert(out, e)
    end)
    local useful = ns.settings.pickUseful ~= false
    table.sort(out, function(a, b)
        if useful and a.useful ~= b.useful then return a.useful end
        if a.perPoint ~= b.perPoint then return a.perPoint < b.perPoint end
        return a.chance > b.chance
    end)
    return out
end
