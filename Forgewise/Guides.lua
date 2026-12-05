-- Forgewise: profession leveling routes (1-300), Forgewise's own.
-- Built by Forgewise's route builder from WoW Forever's own recipe data:
--   * skill-up colours (orange/yellow/green/grey) and reagents: LibProfessionDB
--     (MIT, (c) 2026 Pimptasty), built from the Forever 1.60.1 game files
--   * which recipes trainers teach: Forever trainer lists (Polestar Codex, from the
--     Forever TrinityCore world DB) plus the 1.12 lists (VMaNGOS, GPL-2.0-or-later)
--   * learn levels: Forever's own where it has them, else read off Forever trainers,
--     else estimated from the recipe's yellow level
-- Only recipes known from the start or taught by trainers; at each skill level
-- the recipe with the lowest cost per
-- expected skill point (orange = always a point, yellow falls off toward grey),
-- costed at vendor prices where a reagent is sold, otherwise an estimate.
-- These don't track live prices, so the addon's own Auctionator-based pick
-- (blue, "Addon pick") stays alongside them (purple). Past a route's last step,
-- the price-based pick takes over.
--
-- Step: { from, to, recipe, crafts, src }
--   src: "K" known at start, "T" trainer
local _, ns = ...
local G = {}
ns.Guides = G
G.SOURCE = "Forgewise route (built from WoW Forever recipe data)"
G.COLOR = { 0.73, 0.45, 1.0 }
G.HEX = "ba73ff"

local R = {}

R["Tailoring"] = {
    { 1, 28, "Bolt of Linen Cloth", 28, "K" },
    { 28, 36, "Brown Linen Shirt", 8, "K" },
    { 36, 46, "Brown Linen Vest", 10, "T" },
    { 46, 75, "Linen Belt", 47, "T" },
    { 75, 79, "Reinforced Linen Cape", 8, "T" },
    { 79, 103, "Woolen Cape", 38, "T" },
    { 103, 124, "Double-stitched Woolen Shoulders", 25, "T" },
    { 124, 141, "Gloves of Meditation", 24, "T" },
    { 141, 147, "Bolt of Mageweave", 7, "T" },
    { 147, 152, "Red Swashbuckler's Shirt", 6, "T" },
    { 152, 158, "Earthen Vest", 7, "T" },
    { 158, 172, "Crimson Silk Vest", 15, "T" },
    { 172, 180, "Crimson Silk Pantaloons", 8, "T" },
    { 180, 189, "Orange Mageweave Shirt", 10, "T" },
    { 189, 192, "Black Mageweave Leggings", 4, "T" },
    { 192, 195, "Black Mageweave Gloves", 3, "T" },
    { 195, 214, "Bolt of Runecloth", 22, "T" },
    { 214, 227, "Runecloth Belt", 14, "T" },
    { 227, 238, "Frostweave Gloves", 13, "T" },
    { 238, 253, "Brightcloth Cloak", 17, "T" },
    { 253, 272, "Runecloth Headband", 20, "T" },
    { 272, 297, "Wizardweave Turban", 42, "T" },
    { 297, 300, "Felcloth Shoulders", 8, "T" },
}
R["Alchemy"] = {
    { 1, 13, "Elixir of Minor Force", 13, "K" },
    { 13, 70, "Elixir of Minor Defense", 61, "K" },
    { 70, 95, "Blackmouth Oil", 37, "T" },
    { 95, 100, "Elixir of Wisdom", 5, "T" },
    { 100, 130, "Swim Speed Potion", 30, "T" },
    { 130, 165, "Fire Oil", 47, "T" },
    { 165, 194, "Elixir of Fire Power", 51, "T" },
    { 194, 195, "Elixir of Lesser Fortitude", 1, "T" },
    { 195, 230, "Elixir of Defense", 39, "T" },
    { 230, 240, "Draught of Detect Undead", 10, "T" },
    { 240, 258, "Stonescale Oil", 25, "T" },
    { 258, 263, "Draught of Detect Undead", 9, "T" },
    { 263, 276, "Elixir of Greater Agility", 21, "T" },
    { 276, 285, "Elixir of the Sages", 9, "T" },
    { 285, 300, "Greater Arcane Elixir", 15, "T" },
}
R["Blacksmithing"] = {
    { 1, 35, "Rough Sharpening Stone", 42, "K" },
    { 35, 74, "Rough Grinding Stone", 61, "T" },
    { 74, 80, "Coarse Grinding Stone", 14, "T" },
    { 80, 111, "Heavy Weightstone", 39, "T" },
    { 111, 127, "Iron Buckle", 17, "T" },
    { 127, 138, "Patterned Bronze Bracers", 15, "T" },
    { 138, 144, "Silvered Bronze Boots", 8, "T" },
    { 144, 155, "Silvered Bronze Gauntlets", 17, "T" },
    { 155, 183, "Solid Sharpening Stone", 35, "T" },
    { 183, 198, "Golden Scale Bracers", 20, "T" },
    { 198, 210, "Steel Plate Helm", 12, "T" },
    { 210, 234, "Dense Sharpening Stone", 27, "T" },
    { 234, 255, "Arcanite Skeleton Key", 23, "T" },
    { 255, 261, "Thorium Bracers", 10, "T" },
    { 261, 275, "Thorium Boots", 14, "T" },
    { 275, 300, "Thorium Leggings", 26, "T" },
}
R["Enchanting"] = {
    { 1, 11, "Dust to Motes", 10, "K" },
    { 11, 81, "Enchant Bracer - Minor Deflect", 70, "K" },
    { 81, 110, "Enchant Chest - Minor Absorption", 37, "T" },
    { 110, 130, "Enchant 2H Weapon - Minor Impact", 20, "T" },
    { 130, 150, "Enchant Bracer - Lesser Stamina", 20, "T" },
    { 150, 160, "Enchant Bracer - Lesser Intellect", 10, "T" },
    { 160, 181, "Enchant Boots - Lesser Agility", 21, "T" },
    { 181, 186, "Enchant Bracer - Spirit", 5, "T" },
    { 186, 201, "Enchant Bracer - Strength", 15, "T" },
    { 201, 206, "Enchant Chest - Greater Intellect", 5, "T" },
    { 206, 210, "Enchant Cloak - Greater Defense", 4, "T" },
    { 210, 231, "Enchant Bracer - Intellect", 21, "T" },
    { 231, 235, "Enchant Chest - Superior Intellect", 4, "T" },
    { 235, 276, "Enchant Boots - Agility", 50, "T" },
    { 276, 296, "Enchant Bracer - Greater Intellect", 29, "T" },
    { 296, 300, "Enchant Chest - Major Intellect", 4, "T" },
}
R["Engineering"] = {
    { 1, 35, "Rough Blasting Powder", 46, "K" },
    { 35, 56, "Handful of Copper Bolts", 29, "T" },
    { 56, 70, "Rough Copper Bomb", 16, "T" },
    { 70, 75, "Copper Tube", 5, "T" },
    { 75, 93, "Coarse Blasting Powder", 25, "T" },
    { 93, 111, "Copper Modulator", 25, "T" },
    { 111, 115, "Practice Lock", 4, "T" },
    { 115, 140, "Heavy Blasting Powder", 37, "T" },
    { 140, 159, "Aquadynamic Fish Attractor", 22, "T" },
    { 159, 165, "Bronze Framework", 9, "T" },
    { 165, 181, "Solid Blasting Powder", 17, "T" },
    { 181, 200, "Gyromatic Micro-Adjustor", 32, "T" },
    { 200, 235, "Hi-Impact Mithril Slugs", 49, "T" },
    { 235, 240, "Mithril Gyro-Shot", 5, "T" },
    { 240, 258, "Dense Blasting Powder", 25, "T" },
    { 258, 264, "Mithril Gyro-Shot", 10, "T" },
    { 264, 285, "Thorium Widget", 22, "T" },
    { 285, 300, "Thorium Shells", 15, "T" },
}
R["Leatherworking"] = {
    { 1, 52, "Light Armor Kit", 68, "K" },
    { 52, 75, "Embossed Leather Gloves", 24, "T" },
    { 75, 79, "Medium Leather", 5, "T" },
    { 79, 84, "Embossed Leather Gloves", 8, "T" },
    { 84, 106, "Fine Leather Belt", 36, "T" },
    { 106, 109, "Light Leather Pants", 4, "T" },
    { 109, 122, "Nimble Leather Gloves", 14, "T" },
    { 122, 125, "Hillman's Shoulders", 3, "T" },
    { 125, 142, "Cured Heavy Hide", 21, "T" },
    { 142, 152, "Heavy Armor Kit", 12, "T" },
    { 152, 155, "Green Leather Belt", 3, "T" },
    { 155, 175, "Cured Thick Hide", 20, "T" },
    { 175, 194, "Guardian Gloves", 22, "T" },
    { 194, 197, "Thick Armor Kit", 4, "T" },
    { 197, 205, "Nightscape Headband", 9, "T" },
    { 205, 231, "Cured Rugged Hide", 29, "T" },
    { 231, 240, "Rugged Armor Kit", 20, "T" },
    { 240, 266, "Wicked Leather Bracers", 27, "T" },
    { 266, 281, "Wicked Leather Headband", 16, "T" },
    { 281, 300, "Wicked Leather Belt", 20, "T" },
}
R["Cooking"] = {
    { 1, 10, "Roasted Boar Meat", 9, "K" },
    { 10, 78, "Kaldorei Spider Kabob", 88, "T" },
    { 78, 99, "Coyote Steak", 23, "T" },
    { 99, 134, "Crab Cake", 42, "T" },
    { 134, 143, "Dry Pork Ribs", 17, "T" },
    { 143, 194, "Goblin Deviled Clams", 73, "T" },
    { 194, 225, "Soothing Turtle Bisque", 33, "T" },
    { 225, 289, "Spotted Yellowtail", 76, "T" },
    { 289, 300, "Poached Sunscale Salmon", 13, "T" },
}
R["First Aid"] = {
    { 1, 78, "Minor Healing Potion", 88, "T" },
    { 78, 92, "Lesser Healing Potion", 15, "T" },
    { 92, 98, "Wool Bandage", 6, "T" },
    { 98, 126, "Simple Poultice", 33, "T" },
    { 126, 162, "Healing Potion", 53, "T" },
    { 162, 188, "Silk Bandage", 35, "T" },
    { 188, 210, "Heavy Silk Bandage", 25, "T" },
    { 210, 245, "Mageweave Bandage", 42, "T" },
    { 245, 290, "Runecloth Bandage", 57, "T" },
    { 290, 300, "Heavy Runecloth Bandage", 11, "T" },
}

G.ROUTES = R

-- Locale-independent profession lookup by skill line, for clients that
-- report profession names differently.
local SKILL_LINES = {
    [197] = "Tailoring", [171] = "Alchemy", [164] = "Blacksmithing", [333] = "Enchanting",
    [202] = "Engineering", [165] = "Leatherworking", [185] = "Cooking", [129] = "First Aid",
}
G.SKILL_LINES = SKILL_LINES

-- Name differences between the guide and in-game recipe names.
local ALIASES = {
    ["mithrilheadedtrout"] = "mithrilheadtrout",
}
local function norm(s)
    if not s then return nil end
    s = s:lower():gsub("[^%w]", "")
    return ALIASES[s] or s
end
G.Norm = norm

local function unpackStep(s)
    local horde = UnitFactionGroup("player") == "Horde"
    return {
        from = s[1], to = s[2], recipe = s[3], crafts = s[4], src = s[5],
        item = s[6], vendor = horde and s[8] or s[7], note = s[9],
    }
end

-- Current step for a skill level (nil once you're past the route).
function G:Step(prof, skill, offset)
    local route = R[prof]
    if not route or not skill then return nil end
    for i, s in ipairs(route) do
        if skill >= s[1] and skill < s[2] then
            -- Safety net: if the game says this step's recipe is already grey for you, move on.
            local skipped
            local base = i
            while route[base + 1] and G:IsGreyForYou(prof, route[base][3]) do
                skipped = skipped or {}
                skipped[#skipped + 1] = route[base][3]
                base = base + 1
            end
            local idx = base + (offset or 0)
            local t = route[idx]
            if not t then return nil end
            local st = unpackStep(t)
            st.index, st.total, st.skippedGrey = idx, #route, skipped
            return st
        end
    end
    return nil
end

-- True when the profession window last showed this recipe as grey (trivial) for you.
local TRIVIAL = (Enum and Enum.TradeskillRelativeDifficulty and Enum.TradeskillRelativeDifficulty.Trivial) or 3
function G:IsGreyForYou(prof, recipeName)
    if not recipeName then return false end
    local p = ns.char and ns.char.professions and ns.char.professions[prof]
    if not p or not p.recipes then return false end
    local want = norm(recipeName)
    for _, r in pairs(p.recipes) do
        if r.learned and r.name and norm(r.name) == want then
            return r.difficulty == TRIVIAL
        end
    end
    return false
end

-- Is this recipe the guide's pick for this skill level?
function G:IsCurrent(prof, recipeName, skill)
    local st = G:Step(prof, skill)
    return st and st.recipe and norm(st.recipe) == norm(recipeName) or false
end

-- Recipes the guide wants you to have for this step and the next `ahead` steps.
function G:Upcoming(prof, skill, ahead)
    local out = {}
    for k = 0, ahead or 1 do
        local st = G:Step(prof, skill, k)
        if st and st.recipe then out[norm(st.recipe)] = st end
    end
    return out
end

-- Find the cached recipe for a guide step in a profession.
-- The client can list more than one recipe ID with the same name (e.g. a learned
-- recipe plus an unlearned variant). Prefer the learned one, and also return every
-- matching ID so any of them can be highlighted.
function G:FindRecipe(prof, recipeName)
    local p = ns.char.professions[prof]
    if not p or not recipeName then return nil end
    local want = norm(recipeName)
    local bestID, bestR, all = nil, nil, {}
    for id, r in pairs(p.recipes or {}) do
        if norm(r.name) == want then
            all[id] = true
            if not bestID or (r.learned and not bestR.learned) or (r.learned == bestR.learned and id < bestID) then
                bestID, bestR = id, r
            end
        end
    end
    return bestID, bestR, all
end

-- Human-readable "where to get it".
function G:SourceText(st)
    if not st then return "" end
    if st.src == "K" then return "known from the start" end
    if st.src == "T" then return "profession trainer" end
    if st.src == "S" then return "special trainer: " .. (st.vendor or "?") end
    if st.src == "V" then return ("vendor: %s from %s"):format(st.item or "recipe", st.vendor or "?") end
    return ""
end
