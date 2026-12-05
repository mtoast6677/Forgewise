-- Forgewise: data capture
--  * Recipes: cached per profession whenever you open the profession window
--    (the client only exposes recipe data while it's open).
--  * Trainers: recipe costs + skill requirements when you open a trainer.
--  * Vendors: recipe item prices and reagent buy prices when you open a merchant.
local _, ns = ...

local TSUI = C_TradeSkillUI

local function sourceKind(text)
    if not text or text == "" then return nil end
    local t = ns:StripCodes(text):lower()
    if t:find("trainer") then return "trainer" end
    if t:find("vendor") then return "vendor" end
    return "other"
end

local function professionInfo()
    local info = TSUI.GetChildProfessionInfo and TSUI.GetChildProfessionInfo()
    if not info or not info.professionID or info.professionID == 0 then
        info = TSUI.GetBaseProfessionInfo and TSUI.GetBaseProfessionInfo()
    end
    if not info or not info.professionName or info.professionName == "" then return nil end
    return info
end

local scanSig -- in memory only: last scan's fingerprint per profession

function ns:ScanTradeSkill()
    if not TSUI or not TSUI.GetAllRecipeIDs then return end
    if TSUI.IsTradeSkillReady and not TSUI.IsTradeSkillReady() then return end
    -- Only scan our own professions, not linked/guild/NPC crafting views.
    if TSUI.IsTradeSkillLinked and TSUI.IsTradeSkillLinked() then return end
    if TSUI.IsTradeSkillGuild and TSUI.IsTradeSkillGuild() then return end
    if TSUI.IsNPCCrafting and TSUI.IsNPCCrafting() then return end

    local info = professionInfo()
    if not info then return end

    local key = info.professionName
    local prof = ns.char.professions[key] or {}
    ns.char.professions[key] = prof
    prof.name = key
    prof.professionID = info.professionID
    prof.skill = info.skillLevel or prof.skill or 0
    prof.maxSkill = info.maxSkillLevel or prof.maxSkill or 0
    prof.scanned = time()
    prof.recipes = prof.recipes or {}

    local count = 0
    for _, recipeID in ipairs(TSUI.GetAllRecipeIDs() or {}) do
        local ri = TSUI.GetRecipeInfo(recipeID)
        if ri and not ri.isDummyRecipe and not ri.isRecraft and not ri.isSalvageRecipe then
            local r = prof.recipes[recipeID] or {}
            r.name = ri.name
            r.icon = ri.icon
            r.learned = ri.learned and true or false
            r.difficulty = ri.relativeDifficulty
            r.numSkillUps = ri.numSkillUps or 1

            -- Reagents/outputs never change, so only read the schematic once per recipe.
            local schem = (not r.reagents) and TSUI.GetRecipeSchematic and TSUI.GetRecipeSchematic(recipeID, false)
            if schem then
                r.output = (schem.outputItemID and schem.outputItemID > 0) and schem.outputItemID or nil
                r.qMin = schem.quantityMin or 1
                r.qMax = schem.quantityMax or r.qMin
                r.reagents = {}
                for _, slot in ipairs(schem.reagentSlotSchematics or {}) do
                    local first = slot.reagents and slot.reagents[1]
                    if slot.required ~= false and first and first.itemID then
                        table.insert(r.reagents, { id = first.itemID, qty = slot.quantityRequired or 1 })
                    end
                end
            end

            if not r.learned and not r.sourceText then
                local text = TSUI.GetRecipeSourceText and TSUI.GetRecipeSourceText(recipeID)
                r.sourceText = text and ns:StripCodes(text) or nil
                r.source = sourceKind(text)
            elseif r.learned then
                r.source, r.sourceText = nil, nil
            end

            if r.output and not (C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(r.output)) then
                C_Item.RequestLoadItemDataByID(r.output)
            end
            prof.recipes[recipeID] = r
            count = count + 1
        end
    end

    prof.count = count
    -- did anything the picks use change? (skill, which recipes are learned, their colours)
    local sig = {}
    sig[1] = prof.skill
    for id, r in pairs(prof.recipes) do
        if r.learned then sig[#sig + 1] = id .. (r.difficulty or "") end
    end
    table.sort(sig, function(a, b) return tostring(a) < tostring(b) end)
    local s = table.concat(sig, ",")
    scanSig = scanSig or {}
    if s ~= scanSig[key] then scanSig[key] = s; ns.scanVersion = (ns.scanVersion or 0) + 1 end
    ns.currentProf = key
    if ns.UI and ns.UI:IsShown() then ns.UI:Refresh() end
    if ns.Highlight then ns.Highlight:Update() end
end

ns:On("TRADE_SKILL_CLOSE", function() ns.currentProf = nil end)

local function queueScan()
    -- Crafting fires list updates on every craft; one rescan per burst is plenty.
    ns:Debounce("tradeskill", 1.0, function() ns:Timed("scan", ns.ScanTradeSkill, ns) end)
end
ns:On("TRADE_SKILL_SHOW", queueScan)
ns:On("TRADE_SKILL_LIST_UPDATE", queueScan)
ns:On("TRADE_SKILL_DATA_SOURCE_CHANGED", queueScan)
ns:On("SKILL_LINES_CHANGED", queueScan)

---------------------------------------------------------------------------
-- Trainers
---------------------------------------------------------------------------
-- Trainer service info, independent of how the client orders its returns.
-- Retail-style clients return (name, subText, type, ...), older ones (name, rank, type, ...);
-- we look for the status word among the returns. Status may still be nil.
local STATUS = { available = true, unavailable = true, used = true, header = true }
function ns:TrainerServiceInfo(i)
    local r = { n = select("#", GetTrainerServiceInfo(i)), GetTrainerServiceInfo(i) }
    local name, status = r[1], nil
    for k = 2, r.n do
        local v = r[k]
        if type(v) == "string" and STATUS[v:lower()] then status = v:lower(); break end
    end
    return name, status, r
end

local function scanTrainer()
    if not GetNumTrainerServices then return end
    local n = GetNumTrainerServices() or 0
    for i = 1, n do
        local name, category = ns:TrainerServiceInfo(i)
        if name and category ~= "header" then
            local cost = GetTrainerServiceCost and GetTrainerServiceCost(i) or nil
            local skillName, skillLevel
            if GetTrainerServiceSkillReq then skillName, skillLevel = GetTrainerServiceSkillReq(i) end
            ns.db.trainer[name] = { cost = cost, req = skillLevel, skill = skillName, seen = time() }
        end
    end
    if ns.UI and ns.UI:IsShown() then ns.UI:Refresh() end
end
ns:On("TRAINER_SHOW", function() ns:Debounce("trainer", 0.3, scanTrainer) end)
ns:On("TRAINER_UPDATE", function() ns:Debounce("trainer", 0.3, scanTrainer) end)

---------------------------------------------------------------------------
-- Merchants
---------------------------------------------------------------------------
local RECIPE_CLASS = (Enum and Enum.ItemClass and Enum.ItemClass.Recipe) or 9

local function merchantItem(i)
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local t = C_MerchantFrame.GetItemInfo(i)
        if t then return t.name, t.price, t.stackCount, t.hasExtendedCost end
        return
    end
    local name, _, price, stack, _, _, _, ext = GetMerchantItemInfo(i)
    return name, price, stack, ext
end

local function scanMerchant()
    local n = GetMerchantNumItems and GetMerchantNumItems() or 0
    for i = 1, n do
        local itemID = GetMerchantItemID and GetMerchantItemID(i)
        local name, price, stack, ext = merchantItem(i)
        if itemID and name and price and price > 0 and not ext then
            stack = (stack and stack > 0) and stack or 1
            ns.db.vendorItems[itemID] = price / stack
            local classID = select(6, C_Item.GetItemInfoInstant(itemID))
            if classID == RECIPE_CLASS then
                -- "Pattern: Heavy Leather Ball" -> "Heavy Leather Ball"
                local recipeName = name:match("^[^:]+:%s*(.+)$") or name
                ns.db.vendorRecipes[recipeName] = { cost = price, itemID = itemID, seen = time() }
                if ns.IndexRecipeItem then ns:IndexRecipeItem(itemID) end
            end
        end
    end
    if ns.UI and ns.UI:IsShown() then ns.UI:Refresh() end
end
ns:On("MERCHANT_SHOW", function() ns:Debounce("merchant", 0.5, scanMerchant) end)
ns:On("MERCHANT_UPDATE", function() ns:Debounce("merchant", 0.5, scanMerchant) end)

-- Keep cached skill levels current between window opens.
ns:On("CHAT_MSG_SKILL", function()
    ns:Debounce("skillmsg", 1.0, function()
        if not GetProfessions then return end
        local list = { GetProfessions() } -- may contain nil gaps
        for i = 1, 6 do
            local idx = list[i]
            if idx then
                local name, _, rank, maxRank = GetProfessionInfo(idx)
                local p = name and ns.char.professions[name]
                if p then p.skill, p.maxSkill = rank, maxRank end
            end
        end
    end)
end)
