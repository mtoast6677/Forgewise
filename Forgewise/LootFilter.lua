-- Forgewise: loot filter
--
-- Decides which drops get a sound + popup, like a loot filter:
--   1. Your own list first: any item (any quality, soulbound too) with an action:
--      Alert (rare-style), Big alert (epic-style), Tier 1 (the full celebration) or Ignore.
--   2. Tier 1: Forever's chased BoE epics, or any BoE epic worth jackpotMin.
--   3. Epic / rare Bind-on-Equip items, each with its own minimum AH value.
--   4. Optional: any tradeable item worth at least a set amount.
-- /fw filter opens the window. The list is account-wide.
local _, ns = ...
local LF = {}
ns.LootFilter = LF

local BIND_ON_EQUIP, BIND_ON_PICKUP, BIND_QUEST = 2, 1, 4
LF.ACTIONS = {
    { key = "rare",  label = "Alert",     color = { 0.45, 0.75, 1.0 } },
    { key = "epic",  label = "Big alert", color = { 0.82, 0.55, 1.0 } },
    { key = "tier1", label = "Tier 1",    color = { 1.0, 0.82, 0.35 } },
    { key = "ignore", label = "Ignore",   color = { 0.6, 0.6, 0.6 } },
}
local ACT = {}
for i, a in ipairs(LF.ACTIONS) do ACT[a.key] = a; a.i = i end
LF.RANK = { tier1 = 3, epic = 2, rare = 1 }

local function list()
    ns.db.lootFilter = ns.db.lootFilter or { items = {} }
    ns.db.lootFilter.items = ns.db.lootFilter.items or {}
    return ns.db.lootFilter.items
end
LF.List = list

local function norm(s) return s and s:lower():gsub("^%s+", ""):gsub("%s+$", "") or nil end

-- Your rule for an item, by ID or name.
function LF:Find(itemID, name)
    local n = norm(name)
    for _, e in ipairs(list()) do
        if (itemID and e.id == itemID) or (n and e.key == n) then return e end
    end
end

function LF:Add(nameOrLink, action)
    if not nameOrLink or nameOrLink == "" then return nil, "Type an item name or shift-click an item." end
    local id = tonumber(nameOrLink:match("item:(%d+)"))
    local name = nameOrLink:match("%[(.-)%]") or nameOrLink
    if not id and C_Item.GetItemInfoInstant then
        local ok, iid = pcall(C_Item.GetItemInfoInstant, name)
        if ok and iid then id = iid end
    end
    if id and not nameOrLink:find("%[") then
        local real = C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
        if real then name = real end
    end
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    local e = LF:Find(id, name)
    if e then e.action = action or e.action; return e, "updated" end
    e = { id = id, name = name, key = norm(name), action = action or "rare" }
    table.insert(list(), 1, e)
    return e, "added"
end

function LF:Remove(e)
    local l = list()
    for i, x in ipairs(l) do if x == e then table.remove(l, i); return true end end
end

local function ahValue(itemID, info)
    if info and (info.bindType == BIND_ON_PICKUP or info.bindType == BIND_QUEST) then return nil end
    local p = ns.AHPrice and ns:AHPrice(itemID)
    if p then return math.floor(p * (1 - (ns.settings.ahCut or 0.05))) end
end
LF.Value = ahValue

-- A mount item (reins, whistle...)? Uses the mount journal when the client has it.
function LF:IsMount(itemID, info)
    if C_MountJournal and C_MountJournal.GetMountFromItem then
        local ok, mountID = pcall(C_MountJournal.GetMountFromItem, itemID)
        if ok and mountID and not (issecretvalue and issecretvalue(mountID)) then return true end
    end
    info = info or ns:ItemInfo(itemID)
    return info ~= nil and info.classID == 15 and info.subClassID == 5   -- Miscellaneous > Mount
end

local function passes(value, min) return (min or 0) <= 0 or (value and value >= min) end

-- What should this drop do? action ("tier1" | "epic" | "rare" | nil), reason, value, pending, detail.
-- reason: "list" (your items), "upgrade", "bis" / "value" (tier 1), "bigworth" (valuable drop), "boe", "worth" (any item rule)
function LF:Classify(link)
    if not link then return nil end
    local itemID = C_Item.GetItemInfoInstant(link)
    if not itemID then return nil end
    local info = ns:ItemInfo(itemID)
    if not info then return nil, nil, nil, true end
    local G = function(k) return LF:Get(k) end
    local value = ahValue(itemID, info)
    local rule = LF:Find(itemID, info.name)
    if rule then
        if rule.action == "ignore" then return nil, "ignored", value end
        return rule.action, "list", value
    end
    local q = info.quality or 0
    -- chase epics: rare drops worth having (special effects count), Tier 1
    if q >= 4 and G("t1Chase") ~= false then
        local ok, yes, label = pcall(LF.Chase, LF, link, info)
        if ok and yes then return "tier1", "chase", value, nil, label end
    end
    -- upgrades for your specs: soulbound or not, rare (blue) and better
    if G("dropUpgrades") and q >= 3 and LF:Usable(info) then
        local pct, label = LF:Upgrade(link)
        if pct then
            if q >= 4 and G("bigUpgradeTier1") and pct >= (G("bigUpgradePct") or 0.2) then return "tier1", "upgrade", value, nil, label end
            if pct >= (G("upgradeMinPct") or 0.03) then return "epic", "upgrade", value, nil, label end
        end
    end
    -- mounts (any bind, e.g. Deathcharger's Reins) and legendary items: tier 1
    if q >= 5 and G("t1Legendary") ~= false then return "tier1", "legendary", value end
    if q >= 3 and G("t1Mounts") ~= false and LF:IsMount(itemID, info) then return "tier1", "mount", value end
    if G("jackpotFx") ~= false and ns.LootSounds and ns.LootSounds.IsTier1 then
        local t1, why, v = ns.LootSounds:IsTier1(link, G("jackpotMin"))
        if t1 then return "tier1", why, v or value end
    end
    -- valuable drops of any kind (pets, rare world items, even white ones): a big alert.
    -- Your own bar in every preset (Settings > Loot sounds or the loot filter).
    -- (rare and epic BoE gear keep their own rules and minimums below)
    local boeGear = info.bindType == BIND_ON_EQUIP and q >= 3
    if not boeGear and G("dropBigValue") ~= false and value and value >= (G("dropBigValueMin") or 500000) then
        return "epic", "bigworth", value
    end
    if info.bindType == BIND_ON_EQUIP then
        if q >= 4 and G("dropSoundEpic") ~= false and passes(value, G("dropEpicMin")) then return "epic", "boe", value end
        if q == 3 and G("dropSoundRare") ~= false and passes(value, G("dropRareMin")) then return "rare", "boe", value end
    end
    if G("dropValuable") and value and value >= (G("dropValuableMin") or 200000) then return "rare", "worth", value end
    return nil, nil, value
end

---------------------------------------------------------------------------
-- Presets: Leveling (below 60) and Endgame (60), picked automatically by level
---------------------------------------------------------------------------
LF.MAX_LEVEL = 60
LF.LEVELING_GOLD = 200000   -- 20g: Leveling's Tier 1 epic and valuable-item bar
-- Values each preset uses. Anything not listed comes from your own (Custom) settings.
LF.PRESETS = {
    -- Leveling: a flat 20g bar for gold, all the way to 60. Any BoE epic worth 20g+ is a
    -- Tier 1 moment, and any tradeable item worth 20g+ gets an alert. Only the rare (blue)
    -- BoE minimum follows your level (5% of LF.TierValue, up to 5g).
    leveling = function(level)
        return {
            dropUpgrades = true, bigUpgradeTier1 = true,
            dropSoundRare = true, dropRareMin = math.min(50000, math.floor(LF.TierValue(level) * 0.05)),
            dropSoundEpic = true, dropEpicMin = 0,
            jackpotFx = true, jackpotMin = LF.LEVELING_GOLD,
            dropValuable = true, dropValuableMin = LF.LEVELING_GOLD,
        }
    end,
    endgame = function()
        return {
            dropUpgrades = true, bigUpgradeTier1 = true,
            dropSoundRare = true, dropRareMin = 50000,      -- 5g
            dropSoundEpic = true, dropEpicMin = 0,
            jackpotFx = true, jackpotMin = 3000000,         -- 300g
            dropValuable = true, dropValuableMin = 300000,  -- any tradeable item worth 30g+
        }
    end,
}
-- Level curve, in copper: 5g x 1.07^level, between 10g and 300g, rounded to the gold.
-- Leveling uses it only for the rare BoE minimum (5% of it).
function LF.TierValue(level)
    local g = math.floor(5 * 1.07 ^ (level or 1) + 0.5)
    return math.max(10, math.min(300, g)) * 10000
end

LF.PRESET_NAMES = { auto = "Auto", leveling = "Leveling", endgame = "Endgame", custom = "Custom" }

local function level() return (UnitLevel and UnitLevel("player")) or 1 end

-- "leveling" | "endgame" | "custom" in effect right now, and whether it was picked automatically.
function LF:Mode()
    local m = ns.settings.lootPreset or "auto"
    if m == "auto" then return (level() >= LF.MAX_LEVEL) and "endgame" or "leveling", true end
    return m, false
end

function LF:PresetValues()
    local m = LF:Mode()
    local fn = LF.PRESETS[m]
    return fn and fn(level()) or nil
end

-- The value a rule uses right now (preset first, then your settings, then defaults).
local DEFAULTS = { dropUpgrades = true, bigUpgradeTier1 = true, bigUpgradePct = 0.20, upgradeMinPct = 0.03,
    dropBigValue = true, dropBigValueMin = 500000, t1Mounts = true, t1Legendary = true, t1Chase = true, offspecUpgradeMin = 0.15 }
function LF:Get(key)
    local p = LF:PresetValues()
    if p and p[key] ~= nil then return p[key] end
    local v = ns.settings[key]
    if v == nil then return DEFAULTS[key] end
    return v
end

-- Switch to Custom, keeping whatever the preset was doing, so you can tweak from there.
function LF:MakeCustom()
    local p = LF:PresetValues()
    if p then for k, v in pairs(p) do ns.settings[k] = v end end
    ns.settings.lootPreset = "custom"
end

---------------------------------------------------------------------------
-- Can this character use the item?
---------------------------------------------------------------------------
-- armor subclasses: 1 cloth, 2 leather, 3 mail, 4 plate, 6 shield, 7 libram, 8 idol, 9 totem
local ARMOR = {
    WARRIOR = { [1] = 1, [2] = 1, [3] = 1, [4] = 40, [6] = 1 }, PALADIN = { [1] = 1, [2] = 1, [3] = 1, [4] = 40, [6] = 1, [7] = 1 },
    HUNTER = { [1] = 1, [2] = 1, [3] = 40 }, SHAMAN = { [1] = 1, [2] = 1, [3] = 40, [6] = 1, [9] = 1 },
    ROGUE = { [1] = 1, [2] = 1 }, DRUID = { [1] = 1, [2] = 1, [8] = 1 },
    PRIEST = { [1] = 1 }, MAGE = { [1] = 1 }, WARLOCK = { [1] = 1 },
}
-- weapon subclasses: 0 1H axe, 1 2H axe, 2 bow, 3 gun, 4 1H mace, 5 2H mace, 6 polearm, 7 1H sword,
-- 8 2H sword, 10 staff, 13 fist, 15 dagger, 16 thrown, 18 crossbow, 19 wand
local function set(...) local t = {}; for _, v in ipairs({ ... }) do t[v] = true end; return t end
local WEAPONS = {
    WARRIOR = set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18), PALADIN = set(0, 1, 4, 5, 6, 7, 8),
    HUNTER = set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18), ROGUE = set(2, 3, 4, 7, 13, 15, 16, 18),
    PRIEST = set(4, 10, 15, 19), SHAMAN = set(0, 1, 4, 5, 10, 13, 15), MAGE = set(7, 10, 15, 19),
    WARLOCK = set(7, 10, 15, 19), DRUID = set(4, 5, 6, 10, 13, 15),
}
function LF:Usable(info)
    if not info or not info.equipLoc or info.equipLoc == "" or info.equipLoc == "INVTYPE_NON_EQUIP_IGNORE" then return false end
    if (info.reqLevel or 0) > level() then return false end
    local _, class = UnitClass("player")
    if info.classID == 4 then          -- armor
        local need = ARMOR[class] and ARMOR[class][info.subClassID]
        if info.subClassID == 0 or info.equipLoc == "INVTYPE_CLOAK" then return true end   -- rings, necks, trinkets, cloaks
        return need ~= nil and level() >= need
    elseif info.classID == 2 then      -- weapon
        return WEAPONS[class] and WEAPONS[class][info.subClassID] or false
    end
    return true
end

-- Upgrade for one of your specs? Returns pct (math.huge for an empty slot) and a label like "+24% Shadow".
-- Chase epics (1.0.96): a purple that drops rarely (<= LF.CHASE_P from its best source) and
-- is worth having for you: an upgrade by stats, better than what you wear on your BiS list,
-- or an item with a special effect (Use: / Chance on hit / a proc) that stats can't value,
-- as long as its stats are within LF.EFFECT_SLACK of what you wear. Plays the Tier 1 alert.
LF.CHASE_P = 0.05
LF.EFFECT_SLACK = 0.15
local chanceCache = {}
-- Best chance any single mob drops it (bundled data), or nil when unknown
function LF:ChanceOf(itemID)
    if not itemID then return nil end
    local c = chanceCache[itemID]
    if c ~= nil then return c or nil end
    local D = ns.Drops
    local ok, rows = pcall(function() return D and D.WhoDrops and D:WhoDrops(itemID, 1) end)
    local p = ok and rows and rows[1] and rows[1].p or nil
    chanceCache[itemID] = p or false
    return p
end
function LF.ResetChanceCache() wipe(chanceCache) end

-- Use: / Chance on hit: / Equip: procs ("chance", "when", "your ... have a")
local effectCache = {}
function LF:SpecialEffect(link)
    local id = C_Item.GetItemInfoInstant(link)
    if id and effectCache[id] ~= nil then return effectCache[id] end
    local found = false
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
        for _, line in ipairs(ok and data and data.lines or {}) do
            local t = line.leftText and line.leftText:lower()
            if t and (t:find("^use:") or t:find("^chance on hit:")
                or (t:find("^equip:") and (t:find("chance") or t:find(" when ") or t:find("your .- have a")))) then
                found = true; break
            end
        end
    end
    if id then effectCache[id] = found end
    return found
end

-- Best upgrade % across your specs, including small downgrades (nil: can't compare)
function LF:UpgradePct(link)
    local Gr = ns.Gear
    if not (Gr and Gr.Compare and Gr.Roles) then return nil end
    local ok, res = pcall(Gr.Compare, Gr, link)
    if not ok or type(res) ~= "table" then return nil end
    -- the spec you're in when known, else every spec you picked
    local roles, active = {}, {}
    for _, role in ipairs(Gr:Roles()) do
        roles[#roles + 1] = role
        if Gr.IsActive and Gr:IsActive(role) then active[#active + 1] = role end
    end
    local best
    for _, role in ipairs(#active > 0 and active or roles) do
        local r = res[role]
        if type(r) == "table" then
            local v = r.empty and math.huge or r.pct
            if v and (not best or v > best) then best = v end
        end
    end
    return best
end

-- true, why-text when a drop is a chase epic worth a Tier 1 alert
function LF:Chase(link, info)
    if (info.quality or 0) < 4 or not LF:Usable(info) then return false end
    local p = LF:ChanceOf(info.itemID or C_Item.GetItemInfoInstant(link))
    if not p or p > LF.CHASE_P then return false end
    local chance = ("%.1f%% drop"):format(p * 100)
    local bis = ns.Bis and ns.Bis.ForItem and ns.Bis:ForItem(link)
    if bis and not bis.off then
        return true, chance .. ", " .. (bis.rank == 1 and "BiS" or ("#" .. bis.rank .. " on your BiS list"))
    end
    local up, upLabel = LF:Upgrade(link)
    if up and up > 0 then return true, chance .. ", " .. upLabel end
    local pct = LF:UpgradePct(link)
    if pct and pct >= -LF.EFFECT_SLACK and LF:SpecialEffect(link) then
        return true, chance .. ", special effect"
    end
    return false
end

-- Best upgrade for your specs. The spec you're in counts from LF upgradeMinPct (3%); a spec
-- you're not in (picked in /fw specs) only from offspecUpgradeMin (15%), labelled "Off-spec".
-- Returns pct, label, offspec
function LF:Upgrade(link)
    local G = ns.Gear
    if not (G and G.Compare and G.Roles) then return nil end
    local ok, res = pcall(G.Compare, G, link)
    if not ok or type(res) ~= "table" then return nil end
    local offMin = LF:Get("offspecUpgradeMin") or 0.15
    local main, off
    for _, role in ipairs(G:Roles()) do
        local r = res[role]
        if type(r) == "table" and r.delta and r.delta > 0 and (r.empty or (r.pct or 0) >= 0.005) then
            local v = r.empty and math.huge or r.pct
            local active = G.IsActive and G:IsActive(role)
            if active then
                if not main or v > main.v then main = { role = role, v = v } end
            elseif v >= offMin and (not off or v > off.v) then
                off = { role = role, v = v }
            end
        end
    end
    -- no spec known (nothing marked active): treat every spec as yours, as before
    if not main and not off then
        local anyActive = false
        for _, role in ipairs(G:Roles()) do if G.IsActive and G:IsActive(role) then anyActive = true end end
        if not anyActive then
            for _, role in ipairs(G:Roles()) do
                local r = res[role]
                if type(r) == "table" and r.delta and r.delta > 0 and (r.empty or (r.pct or 0) >= 0.005) then
                    local v = r.empty and math.huge or r.pct
                    if not main or v > main.v then main = { role = role, v = v } end
                end
            end
        end
    end
    local best = main or off
    if not best then return nil end
    local pct = best.v
    local who = (G.RoleLabel and G:RoleLabel(best.role)) or best.role
    local label = (pct == math.huge) and ("fills an empty slot (" .. who .. ")") or (("+%d%% %s"):format(math.floor(pct * 100 + 0.5), who))
    if best == off then label = "Off-spec: " .. label end
    return pct, label, best == off
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local F
local ROWS = 8
local RULES = {
    { on = "dropUpgrades", label = "Usable upgrades for your specs (blue or purple)", fixed = "Big alert" },
    { on = "bigUpgradeTier1", min = "bigUpgradePct", label = "Big epic upgrades get the Tier 1 effect", hint = "at least", pct = true,
      values = { 0.10, 0.15, 0.20, 0.30, 0.50 } },
    { on = "dropSoundRare", min = "dropRareMin", label = "Rare (blue) Bind on Equip", hint = "worth at least",
      values = { 0, 10000, 30000, 50000, 100000, 200000, 500000, 1000000 } },
    { on = "dropSoundEpic", min = "dropEpicMin", label = "Epic (purple) Bind on Equip", hint = "worth at least",
      values = { 0, 100000, 500000, 1000000, 2000000, 5000000 } },
    { on = "t1Chase", label = "Chase epics: 5% or rarer drops that help you (upgrade, BiS or special effect)", fixed = "Tier 1", free = true },
    { on = "t1Mounts", label = "Mounts (any bind, e.g. Deathcharger's Reins)", fixed = "Tier 1", free = true },
    { on = "t1Legendary", label = "Legendary (orange) items", fixed = "Tier 1", free = true },
    { on = "jackpotFx", min = "jackpotMin", label = "Tier 1: chased BiS epics, or any BoE epic", hint = "worth",
      values = { 500000, 1000000, 2000000, 3000000, 5000000, 10000000, 20000000 } },
    { on = "dropBigValue", min = "dropBigValueMin", label = "Valuable drop: pets, rare items, any quality", hint = "worth at least", free = true,
      values = { 100000, 200000, 300000, 500000, 1000000, 2000000, 5000000, 10000000 } },
    { on = "dropValuable", min = "dropValuableMin", label = "Any tradeable item (any quality)", hint = "worth at least",
      values = { 50000, 100000, 200000, 300000, 500000, 1000000, 2000000 } },
}

local function fmt(r, v)
    if r.pct then return ("%d%%"):format(math.floor((v or 0) * 100 + 0.5)) end
    return (v or 0) <= 0 and "any value" or ns:Money(v, true)
end
local function isOn(r)
    local v = LF:Get(r.on)
    if r.on == "dropValuable" then return v == true end
    return v ~= false
end
local function editing(r)
    if r and r.free then return end   -- your own setting in every preset
    if LF:Mode() ~= "custom" then LF:MakeCustom() end
end

local function step(r, dir)
    if not r.values then return end
    editing(r)
    local cur = LF:Get(r.min) or r.values[1]
    local idx = 1
    for i, v in ipairs(r.values) do if v <= cur + 1e-9 then idx = i end end
    idx = math.max(1, math.min(#r.values, idx + dir))
    ns.settings[r.min] = r.values[idx]
end

local function build()
    local Th = ns.Theme
    F = CreateFrame("Frame", "ForgewiseLootFilter", UIParent, "BackdropTemplate")
    F:SetSize(520, 690)
    F:SetPoint("CENTER", 0, 40)
    F:SetFrameStrata("DIALOG")
    F:SetToplevel(true)   -- clicking a window brings it to the front
    F:SetMovable(true); F:EnableMouse(true); F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving); F:SetScript("OnDragStop", F.StopMovingOrSizing)
    F:SetClampedToScreen(true)
    Th:Window(F)
    if UISpecialFrames then tinsert(UISpecialFrames, "ForgewiseLootFilter") end
    Th:TitleBar(F, "Loot filter")
    local intro = Th:Text(F, 11, "dim")
    intro:SetPoint("TOPLEFT", 12, -40); intro:SetPoint("RIGHT", -12, 0); intro:SetWordWrap(true)
    intro:SetText("Which drops get a sound and popup. Your own items come first, then the rules below.")

    -- presets
    F.presets = {}
    local px = 12
    for _, key in ipairs({ "auto", "leveling", "endgame", "custom" }) do
        local b = Th:Button(F, LF.PRESET_NAMES[key], key == "auto" and 132 or 96, "button", 26)
        b:SetPoint("TOPLEFT", px, -62); px = px + (key == "auto" and 138 or 102)
        b:SetScript("OnClick", function()
            if key == "custom" then LF:MakeCustom() else ns.settings.lootPreset = key end
            LF:Refresh()
        end)
        b.key = key
        F.presets[#F.presets + 1] = b
    end
    F.presetNote = Th:Text(F, 10, "dim"); F.presetNote:SetPoint("TOPLEFT", 12, -94); F.presetNote:SetPoint("RIGHT", -12, 0)
    F.presetNote:SetWordWrap(true)

    local head1 = Th:Text(F, 12, "accent"); head1:SetPoint("TOPLEFT", 12, -124); head1:SetText("Rules")
    F.rules = {}
    for i, r in ipairs(RULES) do
        local row = CreateFrame("Button", nil, F)
        row:SetSize(496, 28); row:SetPoint("TOPLEFT", 12, -142 - (i - 1) * 30)
        Th:Hover(row)
        row.box = Th:Check(row); row.box:SetPoint("LEFT", 2, 0)
        row.label = Th:Text(row, 12, "text"); row.label:SetPoint("LEFT", 26, 0); row.label:SetText(r.label)
        row.plus = Th:Button(row, "+", 22, "button", 20); row.plus:SetPoint("RIGHT", 0, 0)
        row.value = Th:Text(row, 12, "accentHi", "CENTER"); row.value:SetWidth(78); row.value:SetPoint("RIGHT", row.plus, "LEFT", -2, 0)
        row.minus = Th:Button(row, "-", 22, "button", 20); row.minus:SetPoint("RIGHT", row.value, "LEFT", -2, 0)
        row.hint = Th:Text(row, 10, "dim", "RIGHT"); row.hint:SetPoint("RIGHT", row.minus, "LEFT", -6, 0); row.hint:SetText(r.hint or "")
        if r.fixed then   -- no value to step: show what it does instead
            row.minus:Hide(); row.plus:Hide(); row.hint:Hide()
            row.value:ClearAllPoints(); row.value:SetPoint("RIGHT", 0, 0); row.value:SetWidth(120)
        end
        row:SetScript("OnClick", function() local on = isOn(r); editing(r); ns.settings[r.on] = not on; LF:Refresh() end)
        row.minus:SetScript("OnClick", function() step(r, -1); LF:Refresh() end)
        row.plus:SetScript("OnClick", function() step(r, 1); LF:Refresh() end)
        row.r = r
        F.rules[i] = row
    end

    local y = -142 - #RULES * 30 - 10
    local head2 = Th:Text(F, 12, "accent"); head2:SetPoint("TOPLEFT", 12, y); head2:SetText("Your items")
    local sub = Th:Text(F, 10, "dim"); sub:SetPoint("LEFT", head2, "RIGHT", 8, 0)
    sub:SetText("any quality, soulbound too · these win over the rules")
    y = y - 20
    F.input = CreateFrame("EditBox", nil, F, "BackdropTemplate")
    Th:Paint(F.input, "input"); Th:Style(F.input, 12, "text")
    F.input:SetTextInsets(6, 6, 0, 0); F.input:SetAutoFocus(false); F.input:SetHeight(24)
    F.input:SetPoint("TOPLEFT", 12, y); F.input:SetPoint("RIGHT", F, "RIGHT", -216, 0)
    F.input.hint = Th:Text(F.input, 11, "muted"); F.input.hint:SetPoint("LEFT", 7, 0)
    F.input.hint:SetText("Item name, or shift-click an item")
    F.input:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
    F.input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    F.newAction = "rare"
    F.act = Th:Button(F, "", 92, "button", 24); F.act:SetPoint("LEFT", F.input, "RIGHT", 6, 0)
    F.act.tip = "What this item does when it drops. Click to change."
    F.act:SetScript("OnClick", function()
        local i = ACT[F.newAction].i % #LF.ACTIONS + 1
        F.newAction = LF.ACTIONS[i].key; LF:Refresh()
    end)
    F.add = Th:Button(F, "Add", 80, "primary", 24); F.add:SetPoint("LEFT", F.act, "RIGHT", 6, 0)
    local function doAdd()
        local text = F.input:GetText()
        local link = F.input.link
        if link and link:match("%[(.-)%]") == text then text = link end   -- keep the exact item from a shift-click
        F.input.link = nil
        local e, how = LF:Add(text, F.newAction)
        if e then F.input:SetText(""); F.input:ClearFocus(); F.offset = 0; ns:Print(("%s %s: %s"):format(how == "updated" and "Updated" or "Added", e.name, ACT[e.action].label))
        else ns:Print(how) end
        LF:Refresh()
    end
    F.add:SetScript("OnClick", doAdd)
    F.input:SetScript("OnEnterPressed", doAdd)

    y = y - 32
    F.list = CreateFrame("Frame", nil, F)
    F.list:SetPoint("TOPLEFT", 12, y); F.list:SetPoint("BOTTOMRIGHT", -12, 30)
    F.list:EnableMouseWheel(true)
    F.offset = 0
    F.list:SetScript("OnMouseWheel", function(_, d)
        F.offset = math.max(0, math.min(math.max(0, #list() - ROWS), F.offset - d)); LF:Refresh()
    end)
    F.rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Frame", nil, F.list)
        row:SetSize(496, 26); row:SetPoint("TOPLEFT", 0, -(i - 1) * 27)
        Th:Hover(row)
        row:EnableMouse(true)
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(20, 20); row.icon:SetPoint("LEFT", 2, 0)
        row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        row.name = Th:Text(row, 12, "none"); row.name:SetPoint("LEFT", 28, 0); row.name:SetPoint("RIGHT", -190, 0)
        row.name:SetWordWrap(false)
        row.del = Th:Button(row, "x", 22, "ghost", 22); row.del:SetPoint("RIGHT", 0, 0); row.del.tip = "Remove from the list"
        row.test = Th:Button(row, "Test", 44, "button", 20); row.test:SetPoint("RIGHT", row.del, "LEFT", -4, 0)
        row.test.tip = "Play what happens when this drops"
        row.act = Th:Button(row, "", 92, "button", 20); row.act:SetPoint("RIGHT", row.test, "LEFT", -4, 0)
        row.act.tip = "Click to change what this item does"
        row:SetScript("OnEnter", function(self)
            if self.e and self.e.id then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetItemByID, GameTooltip, self.e.id); GameTooltip:Show() end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        F.rows[i] = row
    end
    F.empty = Th:Text(F.list, 11, "dim", "CENTER"); F.empty:SetPoint("TOP", 0, -30); F.empty:SetWidth(440); F.empty:SetWordWrap(true)
    F.empty:SetText("No items yet. Add anything you're farming: a recipe, a mount, a world epic, even soulbound loot. Set it to Ignore to silence a BoE you don't care about.")
    F.foot = Th:Text(F, 10, "muted"); F.foot:SetPoint("BOTTOMLEFT", 12, 10); F.foot:SetPoint("RIGHT", -12, 0)
    F.foot:SetText("/fw filter  ·  scroll the list with the mouse wheel  ·  hover an item for its tooltip")
end

local function paintAct(b, key)
    local a = ACT[key] or ACT.rare
    b.t:SetText(a.label); b.t:SetTextColor(a.color[1], a.color[2], a.color[3])
end

function LF:Test(e)
    local link = (e.id and select(2, C_Item.GetItemInfo(e.id))) or ("|cffffffff|Hitem:" .. (e.id or 6948) .. "::::::::60:::::::|h[" .. e.name .. "]|h|r")
    local LS = ns.LootSounds
    if e.action == "tier1" then LS:PlayJackpotSound(); LS:Jackpot(link, "list", e.id and LF.Value(e.id, e.id and ns:ItemInfo(e.id)))
    elseif e.action == "epic" or e.action == "rare" then LS:Play(e.action); LS:Toast(e.action, link, "Wanted drop!")
    else ns:Print(e.name .. " is set to Ignore: no sound, no popup.") end
end

function LF:Refresh()
    if not F or not F:IsShown() then return end
    local mode, auto = LF:Mode()
    local chosen = ns.settings.lootPreset or "auto"
    for _, b in ipairs(F.presets) do
        b:SetKind(b.key == chosen and "primary" or "button")
        if b.key == "auto" then b.t:SetText("Auto (" .. LF.PRESET_NAMES[mode == "custom" and "leveling" or mode] .. ")") end
    end
    if mode == "custom" then
        F.presetNote:SetText("Custom: the rules below are yours. Pick Auto to go back to level-based filtering.")
    elseif mode == "leveling" then
        F.presetNote:SetText(("Leveling%s (level %d): usable upgrades alert, big epic upgrades get Tier 1, any BoE epic worth %s+ gets Tier 1 and any tradeable item worth %s+ alerts, until %d. Changing a rule switches to Custom.")
            :format(auto and ", picked by level" or "", level(), ns:Money(LF.LEVELING_GOLD, true), ns:Money(LF.LEVELING_GOLD, true), LF.MAX_LEVEL))
    else
        F.presetNote:SetText(("Endgame%s: usable upgrades alert, big epic upgrades and chased BiS epics get Tier 1, plus any tradeable item worth 30g+. Changing a rule switches to Custom.")
            :format(auto and ", picked at level " .. LF.MAX_LEVEL or ""))
    end
    for _, row in ipairs(F.rules) do
        local r = row.r
        local on = isOn(r)
        row.box:Set(on)
        row.label:SetAlpha(on and 1 or 0.55)
        if r.fixed then row.value:SetText(r.fixed) else row.value:SetText(fmt(r, LF:Get(r.min) or r.values[1])) end
        row.value:SetAlpha(on and 1 or 0.45); row.hint:SetAlpha(on and 1 or 0.45)
    end
    paintAct(F.act, F.newAction)
    local l = list()
    F.offset = math.max(0, math.min(F.offset, math.max(0, #l - ROWS)))
    for i, row in ipairs(F.rows) do
        local e = l[i + F.offset]
        row.e = e
        if e then
            row:Show()
            local info = e.id and ns:ItemInfo(e.id)
            row.icon:SetTexture((info and info.icon) or (e.id and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.id)) or 134400)
            local q = info and info.quality
            local hex = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] and ITEM_QUALITY_COLORS[q].hex or "|cffffffff"
            row.name:SetText(hex .. e.name .. "|r" .. (e.id and "" or "  |cff888888(matched by name)|r"))
            paintAct(row.act, e.action)
            row.act:SetScript("OnClick", function()
                local k = ACT[e.action].i % #LF.ACTIONS + 1
                e.action = LF.ACTIONS[k].key; LF:Refresh()
            end)
            row.test:SetScript("OnClick", function() LF:Test(e) end)
            row.del:SetScript("OnClick", function() LF:Remove(e); LF:Refresh() end)
        else
            row:Hide()
        end
    end
    F.empty:SetShown(#l == 0)
end

function LF:Toggle()
    if not F then build() end
    if F:IsShown() then F:Hide() else F:Show(); LF:Refresh() end
end
function LF:Open()
    if not F then build() end
    -- open in front of the hub / setup windows it's usually opened from
    local top = 0
    for _, w in ipairs({ _G.WoWForDummiesHub or false, (ns.Setup and ns.Setup.frame) or false }) do
        if w and w.IsShown and w:IsShown() and w.GetFrameLevel and w:GetFrameStrata() == F:GetFrameStrata() then top = math.max(top, w:GetFrameLevel() or 0) end
    end
    if top > 0 then F:SetFrameLevel(top + 20) end
    F:Show(); F:Raise(); LF:Refresh()
end

-- shift-click an item while the box has focus
local function onInsertLink(link)
    if not (F and F:IsShown() and F.input:HasFocus()) or type(link) ~= "string" or not link:find("item:") then return end
    F.input:SetText(link:match("%[(.-)%]") or "")
    F.input.link = link
end
if hooksecurefunc then
    if type(ChatEdit_InsertLink) == "function" then hooksecurefunc("ChatEdit_InsertLink", onInsertLink) end
    if ChatFrameUtil and type(ChatFrameUtil.InsertLink) == "function" then hooksecurefunc(ChatFrameUtil, "InsertLink", onInsertLink) end
end
