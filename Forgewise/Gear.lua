-- Forgewise: role-aware gear evaluation (DPS / Healing / Tanking)
--
-- Each class gets stat weights per role it can actually fill in WoW: Forever.
-- Tank score = survival + (tankBlend x threat), so tank picks stay alive first
-- but still hold aggro. Ratings are converted to % at your level using the
-- client's own combat-rating tables when available (fallback: 10 hit / 14 crit per 1%).
-- Soft caps: hit (melee/spell) and defense (440) drop sharply in value once reached.
local _, ns = ...
local G = {}
ns.Gear = G

---------------------------------------------------------------------------
-- Roles per class (Forever)
---------------------------------------------------------------------------
local CLASS_ROLES = {
    WARRIOR = { "DPS", "TANK" },
    PALADIN = { "DPS", "HEAL", "TANK" },
    DRUID   = { "DPS", "HEAL", "TANK" },
    SHAMAN  = { "DPS", "HEAL", "TANK" }, -- Enhancement can tank in Forever
    PRIEST  = { "DPS", "HEAL" },
    ROGUE   = { "DPS" }, HUNTER = { "DPS" }, MAGE = { "DPS" }, WARLOCK = { "DPS" },
}
G.ROLE_LABEL = { DPS = "DPS", HEAL = "Heal", TANK = "Tank" }

-- Specs you can pick in setup (/fw specs). `variant` picks the DPS weight set.
G.SPECS = {
    WARRIOR = { { name = "Arms", role = "DPS" }, { name = "Fury", role = "DPS" }, { name = "Protection", role = "TANK" } },
    PALADIN = { { name = "Holy", role = "HEAL" }, { name = "Protection", role = "TANK" }, { name = "Retribution", role = "DPS" } },
    HUNTER  = { { name = "Beast Mastery", role = "DPS" }, { name = "Marksmanship", role = "DPS" }, { name = "Survival", role = "DPS" } },
    ROGUE   = { { name = "Assassination", role = "DPS" }, { name = "Combat", role = "DPS" }, { name = "Subtlety", role = "DPS" } },
    PRIEST  = { { name = "Discipline", role = "HEAL" }, { name = "Holy", role = "HEAL" }, { name = "Shadow", role = "DPS" } },
    SHAMAN  = { { name = "Elemental", role = "DPS", variant = "Elemental" }, { name = "Enhancement", role = "DPS", variant = "Enhancement" },
                { name = "Restoration", role = "HEAL" }, { name = "Enhancement Tank", role = "TANK" } },
    MAGE    = { { name = "Arcane", role = "DPS" }, { name = "Fire", role = "DPS" }, { name = "Frost", role = "DPS" } },
    WARLOCK = { { name = "Affliction", role = "DPS" }, { name = "Demonology", role = "DPS" }, { name = "Destruction", role = "DPS" } },
    DRUID   = { { name = "Balance", role = "DPS", variant = "Balance" }, { name = "Feral (Cat)", role = "DPS", variant = "Feral" },
                { name = "Feral (Bear)", role = "TANK" }, { name = "Restoration", role = "HEAL" } },
}

---------------------------------------------------------------------------
-- Stat weights. Units: per point for stats, per 1% for HIT/CRIT/HASTE/DODGE/PARRY/BLOCK.
-- DEF and EXP are per point as printed on the item.
---------------------------------------------------------------------------
local MELEE_STR = { STR = 1.0, AGI = 0.65, AP = 0.5, HIT = 12, CRIT = 14, EXP = 0.9, HASTE = 9, STA = 0.05, WDPS = 6 }
local RET       = { STR = 1.0, AGI = 0.55, AP = 0.5, HIT = 12, CRIT = 13, EXP = 0.8, HASTE = 8, SPD = 0.35, SP = 0.35, INT = 0.25, STA = 0.05, WDPS = 6 }
local ENH       = { STR = 1.0, AGI = 0.6, AP = 0.5, INT = 0.6, HIT = 12, CRIT = 12, EXP = 0.8, HASTE = 8, SPD = 0.3, SP = 0.3, STA = 0.05, WDPS = 5 }
local ROGUE     = { AGI = 1.0, STR = 0.55, AP = 0.5, HIT = 12, CRIT = 13, EXP = 0.9, HASTE = 10, STA = 0.05, WDPS = 5 }
local HUNTER    = { AGI = 1.0, AP = 0.45, RAP = 0.45, HIT = 12, CRIT = 13, HASTE = 9, INT = 0.15, STA = 0.05, WDPS = 3 }
local CAT       = { STR = 1.0, AGI = 1.0, AP = 0.5, FAP = 0.5, HIT = 12, CRIT = 13, EXP = 0.8, HASTE = 6, STA = 0.05 }
local CASTER    = { SPD = 1.0, SP = 1.0, INT = 0.35, SPI = 0.1, HIT = 13, CRIT = 10, HASTE = 10, PEN = 0.2, MP5 = 0.6, STA = 0.05 }
local SHADOW    = { SPD = 1.0, SP = 1.0, INT = 0.25, SPI = 0.25, HIT = 13, CRIT = 6, HASTE = 10, PEN = 0.25, MP5 = 0.5, STA = 0.05 }

local HEAL_PRIEST  = { HEAL = 1.0, SP = 1.0, MP5 = 2.0, INT = 0.55, SPI = 0.5, CRIT = 6, HASTE = 8, STA = 0.05 }
local HEAL_PALADIN = { HEAL = 1.0, SP = 1.0, MP5 = 1.8, INT = 0.75, SPI = 0.05, CRIT = 10, HASTE = 7, STA = 0.05 }
local HEAL_SHAMAN  = { HEAL = 1.0, SP = 1.0, MP5 = 2.0, INT = 0.6, SPI = 0.15, CRIT = 7, HASTE = 8, STA = 0.05 }
local HEAL_DRUID   = { HEAL = 1.0, SP = 1.0, MP5 = 1.8, INT = 0.5, SPI = 0.45, CRIT = 5, HASTE = 9, STA = 0.05 }

-- Tanks: survival (Stamina = 1.0 baseline) + threat
local TANK = {
    WARRIOR = {
        surv   = { STA = 1.0, DEF = 0.85, ARMOR = 0.04, AGI = 0.5, DODGE = 11, PARRY = 10, BLOCK = 4, BLOCKVAL = 0.25, STR = 0.05 },
        threat = { HIT = 14, EXP = 1.0, STR = 0.6, AGI = 0.4, AP = 0.3, CRIT = 8, HASTE = 5, WDPS = 2.5 },
    },
    PALADIN = {
        surv   = { STA = 1.0, DEF = 0.85, ARMOR = 0.04, DODGE = 10, PARRY = 9, BLOCK = 4, BLOCKVAL = 0.3, AGI = 0.35, INT = 0.1 },
        threat = { SPD = 0.6, SP = 0.6, INT = 0.25, STR = 0.35, HIT = 12, EXP = 0.6, CRIT = 4, WDPS = 1.5 },
    },
    DRUID = { -- bear: no parry/block, armor scales hard
        surv   = { STA = 1.0, ARMOR = 0.08, AGI = 0.75, DEF = 0.7, DODGE = 12 },
        threat = { STR = 0.6, AGI = 0.4, AP = 0.3, FAP = 0.3, HIT = 14, EXP = 1.0, CRIT = 8 },
    },
    SHAMAN = {
        surv   = { STA = 1.0, DEF = 0.8, ARMOR = 0.04, DODGE = 10, PARRY = 9, BLOCK = 4, BLOCKVAL = 0.25, AGI = 0.4 },
        threat = { STR = 0.5, AP = 0.3, INT = 0.3, SPD = 0.3, SP = 0.3, HIT = 14, EXP = 1.0, CRIT = 7, WDPS = 2.5 },
    },
}

-- DPS variants; `match` = spec names that select it directly.
local DPS = {
    WARRIOR = { { name = "Melee", w = MELEE_STR } },
    PALADIN = { { name = "Retribution", w = RET } },
    ROGUE   = { { name = "Melee", w = ROGUE } },
    HUNTER  = { { name = "Hunter", w = HUNTER } },
    MAGE    = { { name = "Caster", w = CASTER } },
    WARLOCK = { { name = "Caster", w = CASTER } },
    PRIEST  = { { name = "Shadow", w = SHADOW } },
    SHAMAN  = { { name = "Enhancement", w = ENH, match = "Enhancement" }, { name = "Elemental", w = CASTER, match = "Elemental" } },
    DRUID   = { { name = "Feral", w = CAT, match = "Feral" }, { name = "Balance", w = CASTER, match = "Balance" } },
}
local HEAL = { PRIEST = HEAL_PRIEST, PALADIN = HEAL_PALADIN, SHAMAN = HEAL_SHAMAN, DRUID = HEAL_DRUID }

-- What each school's damage is worth (1 = as good as all-school spell damage).
-- Entries are tried in order against your spec name; `match = false` = class default.
local SCHOOLS = {
    MAGE = {
        { match = "Fire",   s = { FIRE = 1.0, ARCANE = 0.1, FROST = 0.05 } },
        { match = "Frost",  s = { FROST = 1.0, ARCANE = 0.1, FIRE = 0.05 } },
        { match = "Arcane", s = { ARCANE = 1.0, FIRE = 0.15, FROST = 0.15 } },
    },
    WARLOCK = {
        { match = "Affliction",  s = { SHADOW = 1.0, FIRE = 0.15 } },
        { match = "Demonology",  s = { SHADOW = 0.9, FIRE = 0.3 } },
        { match = "Destruction", s = { SHADOW = 0.6, FIRE = 0.6 } },
    },
    PRIEST  = { { match = false, s = { SHADOW = 1.0 } } },               -- the DPS spec is Shadow
    DRUID   = { { match = false, s = { ARCANE = 0.7, NATURE = 0.5 } } },  -- Balance (Starfire / Wrath)
    SHAMAN  = {
        { match = "Elemental",   s = { NATURE = 1.0, FIRE = 0.2, FROST = 0.05 } },
        { match = "Enhancement", s = { NATURE = 0.4, FIRE = 0.4, FROST = 0.2 } },
    },
    PALADIN = { { match = false, s = { HOLY = 1.0 } } },
}
-- Tank threat from spells
local TANK_SCHOOLS = {
    PALADIN = { HOLY = 1.0 },
    SHAMAN = { NATURE = 0.5, FIRE = 0.5, FROST = 0.3 },
}
G.SCHOOLS = SCHOOLS

G.CAT_LABEL = {
    STR = "Str", AGI = "Agi", STA = "Sta", INT = "Int", SPI = "Spi", AP = "AP", RAP = "RAP", FAP = "Feral AP",
    SP = "Spell Power", SPD = "Spell Dmg", HEAL = "Healing", MP5 = "MP5", PEN = "Spell Pierce",
    HIT = "Hit", CRIT = "Crit", HASTE = "Haste", EXP = "Expertise", ARMOR = "Armor", DEF = "Defense",
    DODGE = "Dodge", PARRY = "Parry", BLOCK = "Block", BLOCKVAL = "Block Value", WDPS = "Weapon DPS",
    SPD_FIRE = "Fire Dmg", SPD_FROST = "Frost Dmg", SPD_ARCANE = "Arcane Dmg",
    SPD_SHADOW = "Shadow Dmg", SPD_NATURE = "Nature Dmg", SPD_HOLY = "Holy Dmg",
}

---------------------------------------------------------------------------
-- Item stat parsing
---------------------------------------------------------------------------
local KEYMAP = {
    ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
    ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI",
    ITEM_MOD_ATTACK_POWER_SHORT = "AP", ITEM_MOD_MELEE_ATTACK_POWER_SHORT = "AP",
    ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "RAP", ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "FAP",
    ITEM_MOD_SPELL_POWER_SHORT = "SP", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SPD",
    ITEM_MOD_SPELL_HEALING_DONE_SHORT = "HEAL",
    ITEM_MOD_MANA_REGENERATION_SHORT = "MP5", ITEM_MOD_POWER_REGEN0_SHORT = "MP5",
    ITEM_MOD_SPELL_PENETRATION_SHORT = "PEN",
    RESISTANCE0_NAME = "ARMOR", ITEM_MOD_EXTRA_ARMOR_SHORT = "ARMOR",
    ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCKVAL",
    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEF", ITEM_MOD_EXPERTISE_RATING_SHORT = "EXP",
    ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "WDPS",
}
-- rating key -> { category, combat-rating global, fallback rating per 1% }
local RATINGMAP = {
    ITEM_MOD_HIT_RATING_SHORT = { "HIT", "CR_HIT_MELEE", 10 },
    ITEM_MOD_HIT_MELEE_RATING_SHORT = { "HIT", "CR_HIT_MELEE", 10 },
    ITEM_MOD_HIT_RANGED_RATING_SHORT = { "HIT", "CR_HIT_RANGED", 10 },
    ITEM_MOD_HIT_SPELL_RATING_SHORT = { "HIT", "CR_HIT_SPELL", 10 },
    ITEM_MOD_CRIT_RATING_SHORT = { "CRIT", "CR_CRIT_MELEE", 14 },
    ITEM_MOD_CRIT_MELEE_RATING_SHORT = { "CRIT", "CR_CRIT_MELEE", 14 },
    ITEM_MOD_CRIT_RANGED_RATING_SHORT = { "CRIT", "CR_CRIT_RANGED", 14 },
    ITEM_MOD_CRIT_SPELL_RATING_SHORT = { "CRIT", "CR_CRIT_SPELL", 14 },
    ITEM_MOD_HASTE_RATING_SHORT = { "HASTE", "CR_HASTE_MELEE", 10 },
    ITEM_MOD_HASTE_SPELL_RATING_SHORT = { "HASTE", "CR_HASTE_SPELL", 10 },
    ITEM_MOD_DODGE_RATING_SHORT = { "DODGE", "CR_DODGE", 14 },
    ITEM_MOD_PARRY_RATING_SHORT = { "PARRY", "CR_PARRY", 14 },
    ITEM_MOD_BLOCK_RATING_SHORT = { "BLOCK", "CR_BLOCK", 7 },
}
-- Classic-style "Equip:" text, used only when the stat API didn't report that category.
local EQUIP_PATTERNS = {
    { "chance to hit by (%d+)%%", "HIT" },
    { "chance to get a critical strike by (%d+)%%", "CRIT" },
    { "critical strike chance by (%d+)%%", "CRIT" },
    { "chance to dodge an attack by (%d+)%%", "DODGE" },
    { "chance to parry an attack by (%d+)%%", "PARRY" },
    { "chance to block attacks with a shield by (%d+)%%", "BLOCK" },
    { "block value of your shield by (%d+)", "BLOCKVAL" },
    { "increased defense %+(%d+)", "DEF" },
    { "defense by (%d+)", "DEF" },
    { "%+(%d+) attack power", "AP" },
    { "damage and healing done by magical spells and effects by up to (%d+)", "SP" },
    { "healing done by spells and effects by up to (%d+)", "HEAL" },
    { "(%d+) mana per 5 sec", "MP5" },
    { "spell penetration by (%d+)", "PEN" },
}

-- Spell schools. School-specific damage ("+13 Frost Spell Damage") is its own stat;
-- how much it's worth depends on class and spec (see SCHOOLS below).
local SCHOOL_WORDS = { fire = "FIRE", frost = "FROST", arcane = "ARCANE", shadow = "SHADOW", nature = "NATURE", holy = "HOLY" }
G.SCHOOL_NAMES = { FIRE = "Fire", FROST = "Frost", ARCANE = "Arcane", SHADOW = "Shadow", NATURE = "Nature", HOLY = "Holy" }

-- Returns category, amount for spell-damage text, or nil.
local function parseSpellDamage(t)
    local word, n = t:match("damage done by (%a+) spells and effects by up to (%d+)")
    if word then
        if SCHOOL_WORDS[word] then return "SPD_" .. SCHOOL_WORDS[word], tonumber(n) end
        if word == "magical" then return "SPD", tonumber(n) end
    end
    n, word = t:match("^%+(%d+) (%a+) spell damage")
    if n and SCHOOL_WORDS[word] then return "SPD_" .. SCHOOL_WORDS[word], tonumber(n) end
    n = t:match("^%+(%d+) spell damage")
    if n then return "SPD", tonumber(n) end
    return nil
end

local ratioCache = {}
local function ratingToPct(crName, value, fallback)
    local cr = _G[crName]
    local lvl = UnitLevel("player")
    local key = crName .. ":" .. lvl
    local ratio = ratioCache[key]
    if ratio == nil then
        ratio = false
        if cr and GetCombatRatingBonusForCombatRatingValue then
            local ok, pct = pcall(GetCombatRatingBonusForCombatRatingValue, cr, 100)
            if ok and pct and pct > 0 then ratio = pct / 100 end
        end
        ratioCache[key] = ratio
    end
    if ratio then return value * ratio end
    return value / fallback
end

local statCache = {}
function G:ItemStats(link)
    if not link then return nil end
    local cached = statCache[link]
    if cached then return cached end
    local raw = C_Item.GetItemStats(link)
    if not raw then return nil end
    local s, fromAPI = {}, {}
    for k, v in pairs(raw) do
        local cat = KEYMAP[k]
        if cat then
            s[cat] = (s[cat] or 0) + v; fromAPI[cat] = true
        else
            local r = RATINGMAP[k]
            if r then
                s[r[1]] = (s[r[1]] or 0) + ratingToPct(r[2], v, r[3]); fromAPI[r[1]] = true
            elseif k:find("DAMAGE") then
                -- school-specific stat keys, if the client exposes any (e.g. ..._FROST_...DAMAGE...)
                for word, school in pairs(SCHOOL_WORDS) do
                    if k:find(school) then
                        local c = "SPD_" .. school
                        s[c] = (s[c] or 0) + v; fromAPI[c] = true
                        break
                    end
                end
            end
        end
    end
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
        if ok and data and data.lines then
            for _, line in ipairs(data.lines) do
                local t = line.leftText and line.leftText:lower()
                if t and (t:find("^equip:") or t:find("^%+%d")) then
                    local cat, n = parseSpellDamage(t)
                    if cat then
                        if not fromAPI[cat] then s[cat] = (s[cat] or 0) + n end
                    else
                        for _, p in ipairs(EQUIP_PATTERNS) do
                            local m = t:match(p[1])
                            if m and not fromAPI[p[2]] then s[p[2]] = (s[p[2]] or 0) + tonumber(m) end
                        end
                    end
                end
            end
        end
    end
    statCache[link] = s
    return s
end

---------------------------------------------------------------------------
-- Character context: class, roles, active spec, caps
---------------------------------------------------------------------------
local function class() return select(2, UnitClass("player")) end

-- Active spec: modern spec API if the client has it, else the talent tree with the most points.
function G:ActiveSpec()
    if GetSpecialization and GetSpecializationInfo then
        local ok, idx = pcall(GetSpecialization)
        if ok and idx and idx > 0 then
            local ok2, _, name, _, _, role = pcall(GetSpecializationInfo, idx)
            if ok2 and name then
                local map = { TANK = "TANK", HEALER = "HEAL", DAMAGER = "DPS" }
                return name, map[role]
            end
        end
    end
    if GetNumTalentTabs and GetTalentTabInfo then
        local okN, n = pcall(GetNumTalentTabs)
        local bestName, bestPts = nil, 0
        for i = 1, (okN and n or 0) do
            local r = { pcall(GetTalentTabInfo, i) }
            if r[1] then
                local name, pts
                if type(r[2]) == "number" then name, pts = r[3], r[6] -- id, name, desc, icon, points
                else name, pts = r[2], r[4] end                       -- name, icon, points
                if type(name) == "string" and type(pts) == "number" and pts > bestPts then bestName, bestPts = name, pts end
            end
        end
        if bestName then
            local role, hits = nil, 0
            for _, s in ipairs(G.SPECS[class()] or {}) do
                local base = s.name:gsub("%s*%(.*%)", ""):gsub(" Tank$", "")
                if bestName:lower():find(base:lower(), 1, true) then hits = hits + 1; role = s.role end
            end
            return bestName, (hits == 1) and role or nil
        end
    end
end

---------------------------------------------------------------------------
-- Scoring keys: "DPS" / "HEAL" / "TANK", or "DPS:<Spec>" when you picked two
-- DPS specs that value gear differently (e.g. Fire + Frost mage).
---------------------------------------------------------------------------
local rolesCache, schoolCache, variantCache = nil, {}, {}
G.keyInfo = {}

function G:SelectedSpecs()
    local sel = ns.char and ns.char.specs
    local list = G.SPECS[class()]
    if type(sel) ~= "table" or not list then return nil end
    local out = {}
    for _, s in ipairs(list) do if sel[s.name] then out[#out + 1] = s end end
    return #out > 0 and out or nil
end

function G:Roles()
    if rolesCache then return rolesCache end
    local specs = G:SelectedSpecs()
    if not specs then
        G.keyInfo = {}
        rolesCache = CLASS_ROLES[class()] or { "DPS" }
        return rolesCache
    end
    local groups, order = {}, {}
    for _, s in ipairs(specs) do
        local sig = s.role
        if s.role == "DPS" then
            local _, sname = G:DPSSchools(s.name)
            sig = "DPS|" .. G:DPSProfile(s).name .. "|" .. tostring(sname)
        end
        if not groups[sig] then groups[sig] = { role = s.role, specs = {} }; order[#order + 1] = sig end
        table.insert(groups[sig].specs, s)
    end
    local perRole = {}
    for _, sig in ipairs(order) do local r = groups[sig].role; perRole[r] = (perRole[r] or 0) + 1 end
    local keys, info = {}, {}
    for _, sig in ipairs(order) do
        local grp = groups[sig]
        local key = perRole[grp.role] > 1 and (grp.role .. ":" .. grp.specs[1].name) or grp.role
        local names = {}
        for _, s in ipairs(grp.specs) do names[#names + 1] = s.name end
        keys[#keys + 1] = key
        info[key] = { role = grp.role, spec = grp.specs[1], specs = grp.specs, label = table.concat(names, "/") }
    end
    G.keyInfo, rolesCache = info, keys
    return keys
end

function G:RoleBase(key)
    if not key then return nil end
    G:Roles()
    local i = G.keyInfo[key]
    return i and i.role or key:match("^(%u+)")
end

function G:RoleLabel(key)
    G:Roles()
    local i = G.keyInfo[key]
    return i and i.label or G.ROLE_LABEL[key] or key
end

-- Is this key the spec you're playing right now?
function G:IsActive(key)
    local ctx = G:Context()
    local base = G:RoleBase(key)
    local i = G.keyInfo[key]
    if i and ctx.specName then
        for _, s in ipairs(i.specs) do
            local n = s.name:gsub("%s*%(.*%)", ""):gsub(" Tank$", "")
            if ctx.specName:lower():find(n:lower(), 1, true) and (not ctx.specRole or ctx.specRole == base) then return true end
        end
        return false
    end
    return ctx.specRole ~= nil and ctx.specRole == base
end

local function hitNow(spell)
    local h = 0
    if GetCombatRatingBonus then
        local cr = spell and _G.CR_HIT_SPELL or _G.CR_HIT_MELEE
        if cr then local ok, v = pcall(GetCombatRatingBonus, cr); if ok and v then h = h + v end end
    end
    local fn = spell and GetSpellHitModifier or GetHitModifier
    if fn then local ok, v = pcall(fn); if ok and type(v) == "number" then h = h + v end end
    return h
end

local function defenseNow()
    if not UnitDefense then return 0 end
    local ok, base, mod = pcall(UnitDefense, "player")
    if not ok then return 0 end
    return (base or 0) + (mod or 0)
end

local ctxCache
function G:Context()
    if ctxCache then return ctxCache end
    local specName, specRole = G:ActiveSpec()
    local s = ns.settings
    ctxCache = {
        class = class(), specName = specName, specRole = specRole,
        meleeHitCapped = hitNow(false) >= (s.meleeHitCap or 8),
        spellHitCapped = hitNow(true) >= (s.spellHitCap or 17),
        defCapped = defenseNow() >= (s.defenseCap or 440),
    }
    return ctxCache
end

---------------------------------------------------------------------------
-- Scoring
---------------------------------------------------------------------------
local function isCasterWeights(w) return (w.SPD or 0) >= 1 or (w.HEAL or 0) >= 1 end

-- Returns score and per-category contributions.
local function weigh(stats, w, ctx, equipLoc, slot, schools)
    if not stats or not w then return 0, {} end
    local total, parts = 0, {}
    for cat, v in pairs(stats) do
        local wt = w[cat] or 0
        local school = cat:match("^SPD_(%u+)$")
        if school then wt = (w.SPD or 0) * ((schools and schools[school]) or 0) end
        if wt ~= 0 then
            if cat == "HIT" then
                local capped = isCasterWeights(w) and ctx.spellHitCapped or ctx.meleeHitCapped
                if capped then wt = wt * 0.1 end
            elseif cat == "DEF" and ctx.defCapped then
                wt = wt * 0.35
            elseif cat == "WDPS" then
                local ranged = equipLoc == "INVTYPE_RANGED" or equipLoc == "INVTYPE_RANGEDRIGHT" or equipLoc == "INVTYPE_THROWN" or slot == 18
                if ctx.class == "HUNTER" then
                    if not ranged then wt = wt * 0.4 end
                elseif ranged then
                    wt = 0
                elseif slot == 17 then
                    wt = wt * 0.5 -- off-hand swings for less
                end
            end
            local c = wt * v
            total = total + c
            parts[cat] = (parts[cat] or 0) + c
        end
    end
    return total, parts
end

local dpsChoice
function G:DPSProfile(spec)
    local list = DPS[class()]
    if not list then return { name = "Generic", w = MELEE_STR } end
    if #list == 1 then return list[1] end
    if spec then
        if variantCache[spec.name] then return variantCache[spec.name] end
        for _, p in ipairs(list) do
            if (spec.variant and (p.name == spec.variant or p.match == spec.variant))
                or (p.match and spec.name:find(p.match, 1, true)) then
                variantCache[spec.name] = p
                return p
            end
        end
    end
    if dpsChoice then return dpsChoice end
    local ctx = G:Context()
    -- 1) active spec name
    for _, p in ipairs(list) do
        if p.match and ctx.specName and ctx.specName:find(p.match) then dpsChoice = p; return p end
    end
    -- 2) whichever variant your current gear leans toward
    local best, bestScore = list[1], -1
    for _, p in ipairs(list) do
        local total = 0
        for slot = 1, 18 do
            local link = GetInventoryItemLink("player", slot)
            if link then total = total + (weigh(G:ItemStats(link), p.w, ctx, nil, slot)) end
        end
        if total > bestScore then best, bestScore = p, total end
    end
    dpsChoice = best
    return best
end

-- Which schools matter for DPS. Order: /fw casterspec override, active spec,
-- the DPS variant (Shaman), then what your equipped gear is stacking.
local schoolChoice
function G:DPSSchools(forSpec)
    local ck = forSpec or "_"
    if schoolCache[ck] then return schoolCache[ck].s, schoolCache[ck].name end
    local s, n = G:DPSSchoolsUncached(forSpec)
    schoolCache[ck] = { s = s, name = n }
    return s, n
end
function G:DPSSchoolsUncached(forSpec)
    schoolChoice = nil
    local cls = class()
    local list = SCHOOLS[cls]
    if not list then schoolChoice = { s = {}, name = nil }; return schoolChoice.s end
    local override = ns.settings.casterSpec
    local specName = G:Context().specName
    local variant = G:DPSProfile().name
    local keys = { override, specName, variant } -- may contain nils: walk by index
    if forSpec then keys = { forSpec, override, variant } end
    for i = 1, 3 do
        local key = keys[i]
        if key then
            for _, e in ipairs(list) do
                if e.match and key:lower():find(e.match:lower()) then
                    schoolChoice = { s = e.s, name = e.match }
                    return e.s, e.match
                end
            end
        end
    end
    for _, e in ipairs(list) do
        if e.match == false then schoolChoice = { s = e.s, name = nil }; return e.s end
    end
    -- infer from equipped gear: which listed spec's schools does your gear carry most of?
    local best, bestScore = nil, 0
    for _, e in ipairs(list) do
        local total = 0
        for slot = 1, 18 do
            local st = G:ItemStats(GetInventoryItemLink("player", slot))
            if st then
                for sc, f in pairs(e.s) do total = total + (st["SPD_" .. sc] or 0) * f end
            end
        end
        if total > bestScore then best, bestScore = e, total end
    end
    if best then
        schoolChoice = { s = best.s, name = best.match .. "?" }
        return best.s, schoolChoice.name
    end
    -- unknown: every school the class uses at half value
    local half = {}
    for _, e in ipairs(list) do for sc in pairs(e.s) do half[sc] = 0.5 end end
    schoolChoice = { s = half, name = "spec unknown" }
    return half, schoolChoice.name
end

-- Score one item (by link) for a role. Returns total, parts, [surv, threat] for tanks.
function G:Score(link, role, slot)
    local stats = G:ItemStats(link)
    if not stats then return 0, {} end
    local ctx = G:Context()
    local equipLoc = link and select(4, C_Item.GetItemInfoInstant(link))
    local info = G.keyInfo[role]
    local spec = info and info.spec
    role = G:RoleBase(role)
    if role == "DPS" then
        return weigh(stats, G:DPSProfile(spec).w, ctx, equipLoc, slot, (G:DPSSchools(spec and spec.name)))
    elseif role == "HEAL" then
        return weigh(stats, HEAL[ctx.class], ctx, equipLoc, slot)
    elseif role == "TANK" then
        local t = TANK[ctx.class]
        if not t then return 0, {} end
        local surv, sp = weigh(stats, t.surv, ctx, equipLoc, slot)
        local thr, tp = weigh(stats, t.threat, ctx, equipLoc, slot, TANK_SCHOOLS[ctx.class])
        local blend = ns.settings.tankBlend or 0.35
        local parts = {}
        for k, v in pairs(sp) do parts[k] = (parts[k] or 0) + v end
        for k, v in pairs(tp) do parts[k] = (parts[k] or 0) + v * blend end
        return surv + blend * thr, parts, surv, thr
    end
    return 0, {}
end

-- Score an item for any class and spec (another character's view of it). Caps are
-- assumed not reached. cls = class token ("PRIEST"), specName = a G.SPECS name.
function G:ScoreAs(link, cls, specName, slot)
    local stats = link and G:ItemStats(link)
    local specs = G.SPECS[cls]
    if not stats or not specs then return 0 end
    local spec = specs[1]
    for _, sp in ipairs(specs) do if sp.name == specName then spec = sp end end
    local ctx = { class = cls, specName = spec.name, meleeHitCapped = false, spellHitCapped = false, defCapped = false }
    local equipLoc = select(4, C_Item.GetItemInfoInstant(link))
    if spec.role == "HEAL" then return (weigh(stats, HEAL[cls], ctx, equipLoc, slot)) end
    if spec.role == "TANK" then
        local t = TANK[cls]
        if not t then return 0 end
        local surv = weigh(stats, t.surv, ctx, equipLoc, slot)
        local thr = weigh(stats, t.threat, ctx, equipLoc, slot, TANK_SCHOOLS[cls])
        return surv + (ns.settings.tankBlend or 0.35) * thr
    end
    local list = DPS[cls] or {}
    local p = list[1]
    for _, x in ipairs(list) do
        if (spec.variant and (x.name == spec.variant or x.match == spec.variant)) or (x.match and spec.name:find(x.match, 1, true)) then p = x end
    end
    local schools
    for _, e in ipairs(SCHOOLS[cls] or {}) do
        if e.match == false or (e.match and spec.name:find(e.match, 1, true)) then schools = e.s; break end
    end
    return (weigh(stats, p and p.w or MELEE_STR, ctx, equipLoc, slot, schools))
end

---------------------------------------------------------------------------
-- Compare against what's equipped
---------------------------------------------------------------------------
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 },
    INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
G.SLOTS = SLOTS
G.SLOT_NAMES = {
    [1] = "Head", [2] = "Neck", [3] = "Shoulder", [4] = "Shirt", [5] = "Chest", [6] = "Waist",
    [7] = "Legs", [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Ring", [12] = "Ring",
    [13] = "Trinket", [14] = "Trinket", [15] = "Back", [16] = "Main Hand", [17] = "Off Hand", [18] = "Ranged",
}

local function isTwoHand(link)
    return link and select(4, C_Item.GetItemInfoInstant(link)) == "INVTYPE_2HWEAPON"
end

-- Can the player use this item? Red tooltip text = no. Level is checked separately
-- so `levelLookahead` can show near-future upgrades.
local levelPattern
local equipCache = {}
function G:CanEquip(itemID, reqLevel)
    local lvl = UnitLevel("player")
    if reqLevel and reqLevel > lvl + (ns.settings.levelLookahead or 0) then return false end
    local cached = equipCache[itemID]
    if cached ~= nil then return cached end
    local result, final = G:CanEquipUncached(itemID)
    if final then equipCache[itemID] = result end
    return result
end

function G:CanEquipUncached(itemID)
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return true end
    if not levelPattern and ITEM_MIN_LEVEL then
        levelPattern = "^" .. ITEM_MIN_LEVEL:gsub("%%d", "%%d+") .. "$"
    end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
    if not ok or not data or not data.lines then return true, false end
    local loaded = #data.lines >= 2 -- a bare name line means the item isn't cached yet
    for _, line in ipairs(data.lines) do
        for _, side in ipairs({ { line.leftText, line.leftColor }, { line.rightText, line.rightColor } }) do
            local text, c = side[1], side[2]
            if text and c and c.r and c.r > 0.9 and c.g < 0.2 and c.b < 0.2 then
                if not (levelPattern and text:match(levelPattern)) then return false, loaded end
            end
        end
    end
    return true, loaded
end

-- Comparisons are cached per item link until your gear/spec/level changes.
local compareCache = {}
function G:Compare(link)
    local c = compareCache[link]
    if c then return c[1], c[2], c[3], c[4] end
    local a, b, n, t = G:CompareUncached(link)
    compareCache[link] = { a, b, n, t }
    return a, b, n, t
end

-- Returns { [role] = { new, old, delta, pct, parts, surv, threat } }, slot, note
function G:CompareUncached(link)
    local equipLoc = select(4, C_Item.GetItemInfoInstant(link))
    local slots = SLOTS[equipLoc]
    if not slots then return nil end
    local mh = GetInventoryItemLink("player", 16)
    local note
    if (slots[1] == 17) and isTwoHand(mh) then note = "needs a one-hander (you use a 2H)" end

    local out = {}
    local shieldTank = { WARRIOR = true, PALADIN = true, SHAMAN = true }
    for _, role in ipairs(G:Roles()) do
      if G:RoleBase(role) == "TANK" and equipLoc == "INVTYPE_2HWEAPON" and shieldTank[G:Context().class] then
        out.TANK2H = true -- tanks in these classes use a shield
      else
        local new, newParts, newSurv, newThr = G:Score(link, role, slots[1])
        local old, oldParts, oldSurv, oldThr, slot = 0, {}, 0, 0, slots[1]
        local function eq(s)
            local l = GetInventoryItemLink("player", s)
            if not l then return 0, {}, 0, 0 end
            return G:Score(l, role, s)
        end
        if equipLoc == "INVTYPE_2HWEAPON" then
            local a, ap, as, at = eq(16)
            local b, bp, bs, bt = eq(17)
            old, oldSurv, oldThr = a + b, (as or 0) + (bs or 0), (at or 0) + (bt or 0)
            oldParts = {}
            for k, v in pairs(ap) do oldParts[k] = (oldParts[k] or 0) + v end
            for k, v in pairs(bp) do oldParts[k] = (oldParts[k] or 0) + v end
        elseif #slots == 2 then
            local oh = GetInventoryItemLink("player", 17)
            local ohIsWeapon = oh and select(4, C_Item.GetItemInfoInstant(oh)) == "INVTYPE_WEAPON"
            local useBoth = equipLoc ~= "INVTYPE_WEAPON" or ohIsWeapon
            local a, ap, as, at = eq(slots[1])
            old, oldParts, oldSurv, oldThr = a, ap, as, at
            if useBoth then
                local b, bp, bs, bt = eq(slots[2])
                if b < a then old, oldParts, oldSurv, oldThr, slot = b, bp, bs, bt, slots[2] end
            end
        else
            old, oldParts, oldSurv, oldThr = eq(slots[1])
        end
        if note then new = 0 end
        if new > 0 or old > 0 then
            local delta = new - old
            local parts = {}
            for k, v in pairs(newParts or {}) do parts[k] = v end
            for k, v in pairs(oldParts or {}) do parts[k] = (parts[k] or 0) - v end
            out[role] = {
                new = new, old = old, delta = delta, pct = old > 0 and delta / old or nil,
                empty = old <= 0, parts = parts, slot = slot,
                surv = newSurv and (newSurv - (oldSurv or 0)) or nil,
                threat = newThr and (newThr - (oldThr or 0)) or nil,
                survPct = (newSurv and oldSurv and oldSurv > 0) and (newSurv - oldSurv) / oldSurv or nil,
                threatPct = (newThr and oldThr and oldThr > 0) and (newThr - oldThr) / oldThr or nil,
            }
        end
      end
    end
    local tank2H = out.TANK2H
    out.TANK2H = nil
    return out, slots[1], note, tank2H
end

-- Top stats driving a change, e.g. "Sta, Def, Hit"
function G:Drivers(parts, n, positive)
    local list = {}
    for k, v in pairs(parts or {}) do
        if (positive and v > 0.001) or (not positive and v < -0.001) then table.insert(list, { k, v }) end
    end
    table.sort(list, function(a, b) return math.abs(a[2]) > math.abs(b[2]) end)
    local names = {}
    for i = 1, math.min(n or 3, #list) do table.insert(names, G.CAT_LABEL[list[i][1]] or list[i][1]) end
    return table.concat(names, ", ")
end

local function pctText(r)
    if r.empty then return "|cff40ff40empty slot|r" end
    if not r.pct then return "" end
    local p = r.pct * 100
    if math.abs(p) < 0.05 then return "|cffaaaaaa±0%|r" end
    return (p > 0 and "|cff40ff40+%.1f%%|r" or "|cffff5050%.1f%%|r"):format(p)
end
G.PctText = pctText

-- Tooltip lines (also used in the Upgrades tab hover).
function G:AddLines(tt, link)
    local res, _, note, tank2H = G:Compare(link)
    if not res then return end
    local itemID = C_Item.GetItemInfoInstant(link)
    local reqLevel = select(5, C_Item.GetItemInfo(link))
    tt:AddLine(" ")
    if itemID and not G:CanEquip(itemID, reqLevel) then
        tt:AddLine((ns.Theme.AC() .. "Forgewise|r  |cff888888can't use this item|r"))
        return nil
    end
    tt:AddLine((ns.Theme.AC() .. "Forgewise|r") .. (note and ("  |cffe0a040" .. note .. "|r") or ""))
    local ctx = G:Context()
    local lineOf = {} -- role -> tooltip line number, so the upgrade line can be highlighted
    for _, role in ipairs(G:Roles()) do
        local r = res[role]
        local base = G:RoleBase(role)
        local info = G.keyInfo[role]
        if base == "TANK" and tank2H then
            tt:AddDoubleLine("  " .. G:RoleLabel(role), "|cff888888n/a (tanks use 1H + shield)|r", 0.85, 0.85, 0.85)
        end
        if r then
            local label
            if info then
                -- you picked specs: "Shadow  DPS"
                label = info.label .. " |cff888888" .. G.ROLE_LABEL[base] .. "|r"
            else
                label = G.ROLE_LABEL[base] or role
                if base == "DPS" then
                    local _, schoolSpec = G:DPSSchools()
                    local w = G:DPSProfile().w
                    local name = ((w.SPD or 0) > 0 and schoolSpec) or G:DPSProfile().name
                    label = label .. " |cff888888(" .. name .. ")|r"
                end
            end
            if G:IsActive(role) then label = "|cffffd100*|r " .. label end
            local why = r.delta > 0 and G:Drivers(r.parts, 3, true) or G:Drivers(r.parts, 2, false)
            local right = pctText(r)
            if why ~= "" then right = right .. " |cff888888" .. why .. "|r" end
            tt:AddDoubleLine("  " .. label, right, 0.85, 0.85, 0.85)
            lineOf[role] = tt.NumLines and tt:NumLines() or nil
            if base == "TANK" and r.surv and r.threat and not r.empty then
                local function f(v, p)
                    if p then return (p >= 0 and "|cff40ff40+%.1f%%|r" or "|cffff5050%.1f%%|r"):format(p * 100) end
                    return (v >= 0 and "|cff40ff40+%.1f|r" or "|cffff5050%.1f|r"):format(v)
                end
                tt:AddDoubleLine("    survival / threat", f(r.surv, r.survPct) .. " / " .. f(r.threat, r.threatPct), 0.6, 0.6, 0.6)
            end
        end
    end
    -- Call out school damage this character can't use (e.g. Frost on a Shadow Priest).
    local stats = G:ItemStats(link)
    if stats then
        -- best use of each school across every DPS spec you score
        local dpsS, tankS = {}, {}
        for _, role in ipairs(G:Roles()) do
            local base, info = G:RoleBase(role), G.keyInfo[role]
            if base == "DPS" then
                local spec = info and info.spec
                if (G:DPSProfile(spec).w.SPD or 0) > 0 then
                    for sc, f in pairs((G:DPSSchools(spec and spec.name))) do dpsS[sc] = math.max(dpsS[sc] or 0, f) end
                end
            elseif base == "TANK" then tankS = TANK_SCHOOLS[ctx.class] or {} end
        end
        for cat, v in pairs(stats) do
            local sc = cat:match("^SPD_(%u+)$")
            if sc then
                local f = math.max(dpsS[sc] or 0, tankS[sc] or 0)
                if f < 0.25 then
                    tt:AddLine(("  |cff888888+%d %s spell damage: %s|r"):format(v, G.SCHOOL_NAMES[sc] or sc,
                        f == 0 and "your spells don't use it" or "your spells barely use it"))
                end
            end
        end
    end
    local best = G:BestUpgrade(res)
    if best then
        best.line = lineOf[best.role]
        -- every role this item upgrades, so each line can be highlighted
        best.lines = {}
        for _, role in ipairs(G:Roles()) do
            local r = res[role]
            if r and lineOf[role] and r.delta > 0 and (r.empty or (r.pct or 0) >= 0.005) then
                table.insert(best.lines, lineOf[role])
            end
        end
    end
    return best
end

-- The headline upgrade: your active spec's role wins, otherwise the biggest gain.
-- Ignores sub-0.5% noise. Returns { role, r, spec } or nil.
function G:BestUpgrade(res)
    if not res then return nil end
    local ctx, best = G:Context(), nil
    for _, role in ipairs(G:Roles()) do
        local r = res[role]
        if r and r.delta > 0 and (r.empty or (r.pct or 0) >= 0.005) then
            local v = r.empty and math.huge or r.pct
            local spec = G:IsActive(role)
            if not best or (spec and not best.spec) or (spec == best.spec and v > best.v) then
                best = { role = role, r = r, v = v, spec = spec }
            end
        end
    end
    return best
end

-- Stat priorities (for /fw stats)
function G:PrintPriorities()
    local ctx = G:Context()
    local function show(title, w)
        local list = {}
        for k, v in pairs(w) do if k ~= "WDPS" then table.insert(list, { k, v }) end end
        -- normalize %-stats to per-rating at 10/14 so they're comparable to flat stats
        local per = { HIT = 10, CRIT = 14, HASTE = 10, DODGE = 14, PARRY = 14, BLOCK = 7 }
        for _, e in ipairs(list) do e[3] = e[2] / (per[e[1]] or 1) end
        table.sort(list, function(a, b) return a[3] > b[3] end)
        local names = {}
        for i = 1, math.min(7, #list) do table.insert(names, G.CAT_LABEL[list[i][1]] or list[i][1]) end
        ns:Print(title .. ": " .. table.concat(names, " > "))
    end
    for _, key in ipairs(G:Roles()) do
        local role, info = G:RoleBase(key), G.keyInfo[key]
        local spec = info and info.spec
        if role == "DPS" then
            show("DPS (" .. (info and info.label or G:DPSProfile().name) .. ")", G:DPSProfile(spec).w)
            if (G:DPSProfile(spec).w.SPD or 0) > 0 then
                local s, name = G:DPSSchools(spec and spec.name)
                local list = {}
                for sc, f in pairs(s) do table.insert(list, { sc, f }) end
                table.sort(list, function(a, b) return a[2] > b[2] end)
                local parts = {}
                for _, e in ipairs(list) do table.insert(parts, ("%s %d%%"):format(G.SCHOOL_NAMES[e[1]], math.floor(e[2] * 100 + 0.5))) end
                ns:Print(("Spell schools (%s): %s — other schools count as 0"):format(name or "class default", table.concat(parts, ", ")))
            end
        elseif role == "HEAL" and HEAL[ctx.class] then show("Healing", HEAL[ctx.class])
        elseif role == "TANK" and TANK[ctx.class] then
            show("Tank survival", TANK[ctx.class].surv)
            show(("Tank threat (x%.2f)"):format(ns.settings.tankBlend or 0.35), TANK[ctx.class].threat)
        end
    end
end

---------------------------------------------------------------------------
-- Craftable upgrades (Upgrades tab + recommendations)
---------------------------------------------------------------------------
function ns:GetUpgrades(filterProf)
    local out = {}
    local ctxRole
    for _, k in ipairs(G:Roles()) do if G:IsActive(k) then ctxRole = k end end
    ns:EachRecipe(filterProf, function(prof, id, r)
        if not r.output then return end
        local info = ns:ItemInfo(r.output)
        if not info or not info.link or not SLOTS[info.equipLoc] then return end
        if not G:CanEquip(r.output, info.reqLevel) then return end
        local res, slot, note = G:Compare(info.link)
        if not res or note then return end
        local best, bestRole
        for role, x in pairs(res) do
            local v = x.empty and math.huge or (x.pct or 0)
            if x.delta > 0 and (not best or v > best or (v == best and role == ctxRole)) then best, bestRole = v, role end
        end
        if not best then return end
        local e = ns:EvaluateRecipe(prof, id, r)
        if not e then return end
        e.item, e.slot, e.roles, e.bestRole, e.best = info, slot, res, bestRole, best
        -- your active spec's role counts double for ranking
        e.rank = (best == math.huge and 1e6 or best) * ((ctxRole and res[ctxRole] and res[ctxRole].delta > 0) and 2 or 1)
        table.insert(out, e)
    end)
    table.sort(out, function(a, b) return a.rank > b.rank end)
    return out
end

---------------------------------------------------------------------------
-- Tooltip hook + cache invalidation
---------------------------------------------------------------------------
local function invalidate()
    ctxCache, dpsChoice, schoolChoice, rolesCache = nil, nil, nil, nil
    wipe(schoolCache); wipe(variantCache)
    wipe(compareCache)
end
G.Invalidate = invalidate
local function invalidateAll()
    invalidate(); wipe(statCache); wipe(ratioCache); wipe(equipCache)
end
ns:On("PLAYER_EQUIPMENT_CHANGED", invalidate)
ns:On("PLAYER_SPECIALIZATION_CHANGED", invalidate)
ns:On("ACTIVE_TALENT_GROUP_CHANGED", invalidate)
ns:On("CHARACTER_POINTS_CHANGED", invalidate)
ns:On("PLAYER_LEVEL_UP", invalidateAll)
-- picked specs changed (setup / /fw specs)
function G:SpecsChanged() invalidate(); if ns.RefreshAll then pcall(ns.RefreshAll, ns) end end

-- Tooltip registration lives in Tooltip.lua (so the disenchant line can sit
-- directly under Auctionator's price, with role lines below it).
