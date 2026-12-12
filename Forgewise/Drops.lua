-- Forgewise: drop data (lookup, learning, sharing)
--
-- Rates come from two places, blended per mob:
--   * DropData.lua - classic (1.12) loot tables from CMaNGOS: a starting estimate
--   * Forever data  - what actually drops from corpses you loot (and, if sharing is
--                     on, corpses other addon users loot). As kills add up, these
--                     replace the classic estimate; items new in Forever show up too.
local _, ns = ...
local D = {}
ns.Drops = D

local PRIOR_WEIGHT = 25      -- the classic rate counts like this many kills
D.PRIOR_WEIGHT = PRIOR_WEIGHT
local PREFIX = "WFDDROP"

local function store()
    ns.db.drops = ns.db.drops or {}
    local s = ns.db.drops
    s.own = s.own or {}         -- [npcID] = { k = corpses, c = copper, i = { [itemID] = count }, kills, ttk, ttkN, name, lvl }
    s.shared = s.shared or {}   -- same shape, from other addon users
    s.session = s.session or nil
    return s
end

---------------------------------------------------------------------------
-- Classic data (parsed lazily, cached)
---------------------------------------------------------------------------
local DB = function() return ns.DropData or { npc = {}, item = {}, ref = {} } end
local parsedRef, parsedNPC = {}, {}

local function parseList(s, out, scale, times)
    -- tokens: |itemID:pct[:flags[:mult]]|
    for tok in s:gmatch("[^|]+") do
        local id, pct, flags, mult = tok:match("^(%d+):([%d%.]+):?(%a*):?([%d%.]*)$")
        if id then
            id = tonumber(id)
            local p = tonumber(pct) / 100 * (scale or 1)
            if times and times > 1 then p = 1 - (1 - p) ^ times end
            local m = tonumber(mult) or 1
            local e = out[id]
            if e then
                e.p = 1 - (1 - e.p) * (1 - p)
            else
                out[id] = { p = p, mult = m, q = flags:find("q") ~= nil, o = flags:find("o") ~= nil }
            end
        end
    end
end

local function refItems(ref)
    local r = parsedRef[ref]
    if r then return r end
    r = {}
    local s = DB().ref and DB().ref[ref]
    if s then parseList(s, r) end
    parsedRef[ref] = r
    return r
end

-- Classic entry for an npc: { name, lo, hi, rank, gMin, gMax, drops = { [itemID] = {p, mult, q, o} } }
function D:Classic(npcID)
    if parsedNPC[npcID] ~= nil then return parsedNPC[npcID] or nil end
    local raw = DB().npc[npcID]
    if not raw then parsedNPC[npcID] = false; return nil end
    local name, lo, hi, rank, g0, g1, list = strsplit("\t", raw)
    local e = { id = npcID, name = name, lo = tonumber(lo), hi = tonumber(hi), rank = rank,
        gMin = tonumber(g0) or 0, gMax = tonumber(g1) or 0, drops = {} }
    -- direct items
    local direct = (list or ""):gsub("|R[^|]+", "")
    parseList(direct, e.drops)
    -- shared lists: |R<ref>:<pct>[:times]|
    for ref, pct, times in (list or ""):gmatch("|R(%d+):([%d%.]+):?(%d*)") do
        local c = tonumber(pct) / 100
        local t = tonumber(times) or 1
        for id, it in pairs(refItems(tonumber(ref))) do
            local p = 1 - (1 - c * it.p) ^ t
            local x = e.drops[id]
            if x then x.p = 1 - (1 - x.p) * (1 - p)
            else e.drops[id] = { p = p, mult = it.mult, q = it.q, o = it.o } end
        end
    end
    parsedNPC[npcID] = e
    return e
end

-- Static item facts from the bundled data: name, quality, vendor sell, class, bonding
function D:ItemFacts(itemID)
    local raw = DB().item[itemID]
    if not raw then return nil end
    local name, q, sell, cls, bind = strsplit("\t", raw)
    return { name = name, quality = tonumber(q) or 1, sell = tonumber(sell) or 0, class = tonumber(cls), bind = tonumber(bind) }
end

-- Best available item info: live client data first (Forever may have changed it)
function D:Item(itemID)
    local info = ns:ItemInfo(itemID)
    local f = D:ItemFacts(itemID)
    return {
        name = (info and info.name) or (f and f.name) or ("item:" .. itemID),
        quality = (info and info.quality) or (f and f.quality) or 1,
        sell = (info and info.sellPrice) or (f and f.sell) or 0,
        class = (info and info.classID) or (f and f.class),
        bind = (info and info.bindType) or (f and f.bind),
        live = info ~= nil,
    }
end

-- How widely an item drops, from the bundled data (distinct mob names).
--   "rare"  : green or better, dropped by only a handful of mobs (a dungeon's pool or one boss)
--   "world" : green or better, dropped by mobs all over the world (world drops)
--   "normal": everything else, and items new in Forever that the data doesn't know
D.RARE_MAX, D.WORLD_MIN = 40, 100
function D:Droppers(itemID)
    local t = DB().droppers
    return t and t[itemID]
end
function D:DropClass(itemID)
    local n = D:Droppers(itemID)
    if not n then return "normal", nil end
    local it = D:Item(itemID)
    if (it.quality or 1) < 2 then return "normal", n end
    if n <= D.RARE_MAX then return "rare", n end
    if n >= D.WORLD_MIN then return "world", n end
    return "normal", n
end

---------------------------------------------------------------------------
-- Blended view of one npc
---------------------------------------------------------------------------
local function obsFor(npcID)
    local s = store()
    local a, b = s.own[npcID], ns.settings.dropShare ~= false and s.shared[npcID] or nil
    if not a and not b then return nil end
    local o = { k = 0, c = 0, i = {}, kills = 0, ttk = 0, ttkN = 0 }
    for _, src in ipairs({ a or {}, b or {} }) do
        o.k = o.k + (src.k or 0); o.c = o.c + (src.c or 0)
        o.kills = o.kills + (src.kills or 0)
        o.ttk = o.ttk + (src.ttk or 0); o.ttkN = o.ttkN + (src.ttkN or 0)
        for id, n in pairs(src.i or {}) do o.i[id] = (o.i[id] or 0) + n end
        o.name = o.name or src.name; o.lvl = o.lvl or src.lvl
    end
    o.ownK = a and a.k or 0
    o.sharedK = b and b.k or 0
    return o
end
D.Observed = obsFor

-- Returns { id, name, level, rank, kills, source, coins, ttk, rows = { {id, p, mult, q, o, src} } }
-- Bundled data only by default; your own loot blends in only with dropBlend on.
-- Mobs the classic databases don't have (Forever's new mobs) always use what you and
-- other Forgewise users have looted from them: there's nothing else to show.
function D:Blending() return ns.settings.dropBlend == true end

function D:Lookup(npcID)
    local c = D:Classic(npcID)
    local obs = obsFor(npcID)          -- kills + time-to-kill always come from your own fights
    local o = (D:Blending() or not c) and obs or nil
    if not c and not (o and (o.k or 0) > 0) then return nil end
    local K = o and o.k or 0
    local W = c and PRIOR_WEIGHT or 0
    local res = {
        id = npcID, name = (c and c.name) or (o and o.name) or ("NPC " .. npcID),
        lo = c and c.lo or (o and o.lvl), hi = c and c.hi or (o and o.lvl), rank = c and c.rank or "",
        corpses = K, kills = obs and obs.kills or 0, rows = {}, shared = o and o.sharedK or 0,
    }
    if K == 0 then res.source = "classic"
    elseif not c then res.source = "forever"
    elseif K < PRIOR_WEIGHT * 4 then res.source = "blend"
    else res.source = "forever" end
    -- coins (copper per kill)
    local classicCoins = c and (c.gMin + c.gMax) / 2 or 0
    if K > 0 then
        res.coins = (o.c + (classicCoins > 0 and classicCoins * W or 0)) / (K + (classicCoins > 0 and W or 0))
    else
        res.coins = classicCoins
    end
    res.coinsKnown = K > 0 or classicCoins > 0
    if obs and obs.ttkN > 0 then res.ttk = obs.ttk / obs.ttkN end
    -- items
    local seen = {}
    if c then
        for id, d in pairs(c.drops) do
            local n = o and o.i[id] or 0
            local p = (K > 0) and ((n + d.p * W) / (K + W)) or d.p
            table.insert(res.rows, { id = id, p = p, mult = d.mult, q = d.q, o = d.o, seen = n, classic = d.p })
            seen[id] = true
        end
    end
    if o then
        for id, n in pairs(o.i) do
            if not seen[id] then
                local f = D:ItemFacts(id)
                local info = ns:ItemInfo(id)
                local quest = (f and (f.class == 12 or f.bind == 4)) or (info and (info.classID == 12 or info.bindType == 4))
                table.insert(res.rows, { id = id, p = math.min(1, n / math.max(K, 1)), mult = 1, q = quest or false,
                    o = false, seen = n, new = c ~= nil })
            end
        end
    end
    return res
end

---------------------------------------------------------------------------
-- Value
---------------------------------------------------------------------------
-- Classic-only vendor value per kill (coins + vendor price), for comparing mobs
local classicVendor = {}
function D:ClassicVendor(npcID)
    if classicVendor[npcID] then return classicVendor[npcID] end
    local c = D:Classic(npcID)
    local v = 0
    if c then
        v = (c.gMin + c.gMax) / 2
        for id, d in pairs(c.drops) do
            if not d.q and not d.o then
                local f = D:ItemFacts(id)
                if f then v = v + d.p * (d.mult or 1) * f.sell end
            end
        end
    end
    classicVendor[npcID] = v
    return v
end

-- Per-unit values: AH (after cut, nil if unknown/soulbound), vendor
-- Green (uncommon) weapons and armor count at vendor price in "AH value" (setting
-- greensAtVendor, on): their AH prices swing a lot and most end up vendored anyway.
-- Green trade goods (enchanting essences, Righteous Orb...) keep their AH price.
function D:GreenAtVendor(it)
    return ns.settings and ns.settings.greensAtVendor ~= false and it and it.quality == 2 and (it.class == 2 or it.class == 4)
end

function D:Values(itemID)
    local it = D:Item(itemID)
    local vendor = it.sell or 0
    local ah
    if D:GreenAtVendor(it) then
        ah = vendor
    elseif it.bind ~= 1 and it.bind ~= 4 then
        local price = ns:AHPrice(itemID)
        if price then ah = math.floor(price * (1 - (ns.settings.ahCut or 0.05))) end
    end
    return ah, vendor, it
end

-- Totals per kill: ahValue, vendorValue (incl. coins), expected (best of each + coins)
function D:Totals(res)
    local ahT, venT, evT = 0, res.coins or 0, res.coins or 0
    for _, r in ipairs(res.rows) do
        if not r.q and not r.o then
            local ah, vendor = D:Values(r.id)
            local n = r.p * (r.mult or 1)
            if ah then ahT = ahT + n * ah end
            venT = venT + n * vendor
            evT = evT + n * math.max(ah or 0, vendor)
            r.value = math.max(ah or 0, vendor)
            r.ah, r.vendor = ah, vendor
        else
            local ah, vendor = D:Values(r.id)
            r.value, r.ah, r.vendor = 0, ah, vendor
        end
    end
    return ahT, venT, evT
end

---------------------------------------------------------------------------
-- Reverse lookup: who drops this item?
---------------------------------------------------------------------------
function D:WhoDrops(itemID, limit)
    local out = {}
    local needle = "|" .. itemID .. ":"
    -- shared lists containing it
    local refsWith = {}
    for ref, s in pairs(DB().ref or {}) do
        if s:find(needle, 1, true) then refsWith[ref] = true end
    end
    for npcID, raw in pairs(DB().npc) do
        local hit = raw:find(needle, 1, true)
        if not hit and next(refsWith) then
            for ref in raw:gmatch("|R(%d+):") do
                if refsWith[tonumber(ref)] then hit = true; break end
            end
        end
        if hit then
            local c = D:Classic(npcID)
            local d = c and c.drops[itemID]
            if d then out[#out + 1] = { id = npcID, name = c.name, lo = c.lo, hi = c.hi, rank = c.rank, p = d.p } end
        end
    end
    -- Forever observations (includes items new in Forever), only when blending
    local s = store()
    for _, src in ipairs(D:Blending() and { s.own, s.shared } or {}) do
        for npcID, o in pairs(src) do
            if o.i and o.i[itemID] then
                local found
                for _, r in ipairs(out) do if r.id == npcID then found = r end end
                local res = D:Lookup(npcID)
                local p
                for _, row in ipairs(res and res.rows or {}) do if row.id == itemID then p = row.p end end
                if found then found.p = p or found.p; found.forever = true
                elseif p then out[#out + 1] = { id = npcID, name = res.name, lo = res.lo, hi = res.hi, rank = res.rank, p = p, forever = true } end
            end
        end
    end
    table.sort(out, function(a, b) return a.p > b.p end)
    if limit then for i = #out, limit + 1, -1 do out[i] = nil end end
    return out
end

-- Search item names (bundled data + items you've seen) for reverse lookup
function D:FindItems(text, limit)
    text = (text or ""):lower()
    if #text < 2 then return {} end
    local out, seen = {}, {}
    for id, raw in pairs(DB().item) do
        local name = raw:match("^[^\t]+")
        if name and name:lower():find(text, 1, true) then
            out[#out + 1] = { id = id, name = name, q = tonumber(raw:match("^[^\t]+\t(%d)")) or 1 }
            seen[id] = true
        end
    end
    local s = store()
    for _, src in ipairs({ s.own, s.shared }) do
        for _, o in pairs(src) do
            for id in pairs(o.i or {}) do
                if not seen[id] then
                    local info = ns:ItemInfo(id)
                    if info and info.name and info.name:lower():find(text, 1, true) then
                        out[#out + 1] = { id = id, name = info.name, q = info.quality or 1 }; seen[id] = true
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b)
        local as, bs = a.name:lower():find(text, 1, true) == 1, b.name:lower():find(text, 1, true) == 1
        if as ~= bs then return as end
        if a.q ~= b.q then return a.q > b.q end
        return a.name < b.name
    end)
    if limit then for i = #out, limit + 1, -1 do out[i] = nil end end
    return out
end

---------------------------------------------------------------------------
-- Learning: what drops from corpses you loot
---------------------------------------------------------------------------
local function npcFromGUID(guid)
    if not guid or (issecretvalue and issecretvalue(guid)) then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end
D.NPCFromGUID = npcFromGUID

-- Inside dungeons the game hides creature GUIDs from addons (Midnight "secret"
-- values), so fall back to the mob's name: every NPC in the loot data with that
-- name, the one whose level range fits best.
local byName
local function readable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
function D.NPCByName(name, level)
    if not readable(name) or name == "" then return nil end
    if not byName then
        byName = {}
        for id, raw in pairs(DB().npc or {}) do
            local n = raw:match("^([^\t]+)")
            if n then
                local list = byName[n]
                if not list then list = {}; byName[n] = list end
                list[#list + 1] = id
            end
        end
    end
    local list = byName[name]
    if not list then return nil end
    if #list == 1 or not readable(level) then return list[1] end
    local best, bestD
    for _, id in ipairs(list) do
        local c = D:Classic(id)
        local d = 999
        if c and c.lo and c.hi then d = (level < c.lo and c.lo - level) or (level > c.hi and level - c.hi) or 0 end
        if not bestD or d < bestD then best, bestD = id, d end
    end
    return best
end

-- NPC ID for a unit token: its GUID when readable, else its name (dungeons).
function D.NPCForUnit(unit)
    if not unit then return nil end
    local oke, exists = pcall(UnitExists, unit)
    if not oke or not readable(exists) or not exists then return nil end
    local ok, guid = pcall(UnitGUID, unit)
    local id = ok and npcFromGUID(guid) or nil
    if id then return id end
    local okp, isPlayer = pcall(UnitIsPlayer, unit)
    if okp and readable(isPlayer) and isPlayer then return nil end
    local okn, name = pcall(UnitName, unit)
    local okl, level = pcall(UnitLevel, unit)
    level = okl and level or nil
    local id2 = D.NPCByName(okn and name or nil, level)
    if id2 then return id2 end
    -- last try: the unit's tooltip text (sometimes readable when UnitName isn't)
    local tn = D.TooltipName(unit)
    local id3 = tn and D.NPCByName(tn, level) or nil
    if id3 then return id3 end
    -- dungeons: only one mob here fits what we can see
    local cands = D.Candidates(unit)
    if cands and #cands == 1 then return cands[1] end
    return nil
end

-- Dungeons: when the game hides who the target is, narrow this instance's mobs down by what
-- it still shows (level, classification, creature type). Returns a list of NPC IDs, most
-- common spawn first, or nil outside known instances.
local CLASS_RANK = { worldboss = "b", elite = "e", rareelite = "r", rare = "r", normal = "", trivial = "", minus = "" }
local TYPE_ID = { Beast = 1, Dragonkin = 2, Demon = 3, Elemental = 4, Giant = 5, Undead = 6, Humanoid = 7,
    Critter = 8, Mechanical = 9, ["Not specified"] = 10 }
local parsedInst = {}
local function instanceMobs()
    if not (ns.InstanceMobs and GetInstanceInfo) then return nil end
    local ok, name, _, _, _, _, _, _, mapID = pcall(GetInstanceInfo)
    if not ok then return nil end
    local entry = readable(mapID) and ns.InstanceMobs[mapID]
    if not entry and readable(name) then
        for _, e in pairs(ns.InstanceMobs) do if e[1] == name then entry = e; break end end
    end
    if not entry then return nil end
    local list = parsedInst[entry]
    if not list then
        list = {}
        for id, ty, n in entry[2]:gmatch("(%d+):(%d+):(%d+)") do
            list[#list + 1] = { id = tonumber(id), type = tonumber(ty), n = tonumber(n) }
        end
        parsedInst[entry] = list
    end
    return list
end
D.InstanceMobs = instanceMobs

local function val(f, ...)
    if not f then return nil end
    local ok, a, b = pcall(f, ...)
    if not ok or not readable(a) then return nil end
    return a, (readable(b) and b or nil)
end
function D.Candidates(unit)
    local list = instanceMobs()
    if not list then return nil end
    local level = val(UnitLevel, unit)
    local class = val(UnitClassification, unit)
    local tname, tid = val(UnitCreatureType, unit)
    local rank = class and CLASS_RANK[class]
    local typeID = (type(tid) == "number" and tid) or (tname and TYPE_ID[tname]) or nil
    local function pick(useRank, useType)
        local out = {}
        for _, m in ipairs(list) do
            local c = D:Classic(m.id)
            if c then
                local okL = not level or level <= 0 or ((c.lo or 0) <= level and level <= (c.hi or 99))
                local okR = not useRank or rank == nil or (c.rank or "") == rank
                local okT = not useType or not typeID or m.type == 0 or m.type == typeID
                if okL and okR and okT then out[#out + 1] = m.id end
            end
        end
        return out
    end
    local out = pick(true, true)
    if #out == 0 then out = pick(false, true) end
    if #out == 0 then out = pick(false, false) end
    return out
end

-- The first tooltip line for a unit, if the game lets us read it.
function D.TooltipName(unit)
    if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
    if not ok or type(data) ~= "table" or (issecretvalue and issecretvalue(data)) then return nil end
    local lines = data.lines
    if type(lines) ~= "table" or (issecretvalue and issecretvalue(lines)) then return nil end
    local l1 = lines[1]
    local t = type(l1) == "table" and l1.leftText
    if type(t) == "string" and not (issecretvalue and issecretvalue(t)) and t ~= "" then return t end
end

local function moneyFromText(s)
    if not s or (issecretvalue and issecretvalue(s)) then return 0 end
    local total = 0
    local function amt(fmt, mult, fallback)
        local pat = (fmt or fallback):gsub("%%d", "(%%d+)"):gsub("%%s", ".-")
        local n = s:match(pat)
        if n then total = total + tonumber(n) * mult end
    end
    amt(GOLD_AMOUNT, 10000, "%d Gold"); amt(SILVER_AMOUNT, 100, "%d Silver"); amt(COPPER_AMOUNT, 1, "%d Copper")
    return total
end
D.MoneyFromText = moneyFromText

local countedCorpse = {}   -- [guid] = time (don't count a corpse twice)
local emptyCorpse = {}     -- [guid] = npcID: counted as "nothing dropped" (no loot sparkle)
local pending = {}         -- deltas to share: [npcID] = { k, c, i = {} }

local function bump(t, npcID, name, lvl)
    local e = t[npcID]
    if not e then e = { k = 0, c = 0, i = {} }; t[npcID] = e end
    if name and not e.name then e.name = name end
    if lvl and not e.lvl then e.lvl = lvl end
    return e
end

-- Per-mob session stats from the loot window (corpses, what was on them). What YOU got
-- (se.items, se.copper) comes from your own loot messages instead (LootTracker), so items
-- that went to party members and the rest of a split coin pile aren't counted as yours.
local function sessionAdd(npcID, copper, itemID, qty)
    local s = store()
    if not s.session then s.session = { start = time(), copper = 0, items = {}, mobs = {}, kills = 0 } end
    local se = s.session
    local m = se.mobs[npcID] or { copper = 0, items = {}, corpses = 0 }
    se.mobs[npcID] = m
    m.copper = m.copper + (copper or 0)
    if itemID then
        m.items[itemID] = (m.items[itemID] or 0) + qty
    end
    return m
end

function D:OnLootReady()
    -- loot and kill tracking runs in the background even with the drop window off
    if ns.settings.lifetimeLoot == false and ns.settings.dropLookup == false then return end
    local n = GetNumLootItems and GetNumLootItems() or 0
    if n == 0 then return end
    local s = store()
    local now = GetTime()
    local newCorpse = {}
    for slot = 1, n do
        local src = { GetLootSourceInfo(slot) }
        local slotType = GetLootSlotType and GetLootSlotType(slot)
        local _, lootName, quantity = GetLootSlotInfo(slot)
        local link = GetLootSlotLink(slot)
        local itemID = link and C_Item.GetItemInfoInstant(link)
        for k = 1, #src, 2 do
            local guid, qty = src[k], src[k + 1] or quantity or 1
            local npcID = npcFromGUID(guid)
            if npcID and emptyCorpse[guid] then
                -- we counted it as empty but it had loot after all: undo, then count it normally
                local e, m = s.own[npcID], s.session and s.session.mobs[npcID]
                if e then e.k = math.max(0, e.k - 1); e.empty = math.max(0, (e.empty or 1) - 1) end
                local p = bump(pending, npcID); p.k = p.k - 1
                if m then m.corpses = math.max(0, m.corpses - 1) end
                emptyCorpse[guid], countedCorpse[guid] = nil, nil
            end
            if npcID then
                if not countedCorpse[guid] or countedCorpse[guid] == now then
                    if not countedCorpse[guid] then
                        countedCorpse[guid] = now
                        newCorpse[guid] = npcID
                        local c = D:Classic(npcID)
                        local e = bump(s.own, npcID, c and c.name or (UnitExists("target") and ns.Open(UnitGUID("target")) == guid and ns.Open(UnitName("target"))), nil)
                        e.k = e.k + 1
                        local p = bump(pending, npcID); p.k = p.k + 1
                        local m = sessionAdd(npcID, 0)
                        m.corpses = m.corpses + 1
                    end
                    if newCorpse[guid] then
                        local e = s.own[npcID]
                        if slotType == (LOOT_SLOT_MONEY or 2) then
                            local copper = moneyFromText(lootName)
                            if #src > 2 then copper = math.floor(copper * (qty or 0) / math.max(1, quantity or 1)) end
                            e.c = e.c + copper
                            local p = bump(pending, npcID); p.c = p.c + copper
                            sessionAdd(npcID, copper)
                        elseif itemID then
                            local q = qty or 1
                            e.i[itemID] = (e.i[itemID] or 0) + 1   -- drop events, not stack size
                            local p = bump(pending, npcID); p.i[itemID] = (p.i[itemID] or 0) + 1
                            sessionAdd(npcID, 0, itemID, q)
                        end
                    end
                end
            end
        end
    end
    -- forget old corpses
    for g, t in pairs(countedCorpse) do if now - t > 900 then countedCorpse[g] = nil; emptyCorpse[g] = nil end end
    if ns.DropsUI and ns.DropsUI.Refresh then ns.DropsUI:Refresh() end
end

-- A kill of yours that leaves nothing to loot (no sparkle) still counts as a corpse
-- with nothing on it, so rates and value per kill aren't inflated by only counting
-- corpses that had loot. Solo and your own tap only (in a group the loot may be
-- someone else's). Skipped quietly if the game hides the answer.
function D:CheckEmpty(guid, npcID)
    if not guid or countedCorpse[guid] or not CanLootUnit then return end
    local ok, hasLoot = pcall(CanLootUnit, guid)
    if not ok or (issecretvalue and issecretvalue(hasLoot)) or hasLoot ~= false then return end
    local s = store()
    countedCorpse[guid], emptyCorpse[guid] = GetTime(), npcID
    local c = D:Classic(npcID)
    local e = bump(s.own, npcID, c and c.name)
    e.k = e.k + 1; e.empty = (e.empty or 0) + 1
    local p = bump(pending, npcID); p.k = p.k + 1
    local m = sessionAdd(npcID, 0)
    m.corpses = m.corpses + 1
    if ns.DropsUI and ns.DropsUI.Refresh then ns.DropsUI:Refresh() end
end
ns:On("LOOT_READY", function() pcall(D.OnLootReady, D) end)

-- Kills and time-to-kill from your target's health. (The combat log is off
-- limits to addons in the current client: even registering for it is blocked.)
-- A fight starts when your target first drops below full health while you're
-- in combat, and ends when it dies. Skipped quietly if health is hidden.
local engaged = {}   -- [guid] = time the fight started
local function readable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
local function checkTarget()
    -- loot and kill tracking runs in the background even with the drop window off
    if ns.settings.lifetimeLoot == false and ns.settings.dropLookup == false then return end
    local guid = UnitGUID("target")
    if not readable(guid) or not guid then return end
    local npcID = npcFromGUID(guid)
    if not npcID then return end
    local hp, max = UnitHealth("target"), UnitHealthMax("target")
    if not readable(hp) or not readable(max) or not max or max <= 0 then return end
    local dead = hp <= 0 or (UnitIsDead and UnitIsDead("target"))
    if not dead then
        if hp < max and not engaged[guid] and UnitAffectingCombat and UnitAffectingCombat("player") then
            engaged[guid] = GetTime()
        end
        return
    end
    local t0 = engaged[guid]
    if not t0 then return end
    engaged[guid] = nil
    if not (IsInGroup and IsInGroup()) and not (UnitIsTapDenied and UnitIsTapDenied("target")) and C_Timer and C_Timer.After then
        C_Timer.After(1.5, function() pcall(D.CheckEmpty, D, guid, npcID) end)
    end
    local s = store()
    local e = bump(s.own, npcID)
    e.kills = (e.kills or 0) + 1
    local dt = GetTime() - t0
    if dt > 0.5 and dt < 300 then e.ttk = (e.ttk or 0) + dt; e.ttkN = (e.ttkN or 0) + 1 end
    if s.session then s.session.kills = (s.session.kills or 0) + 1 end
end
D.CheckTarget = checkTarget
ns:OnUnit("UNIT_HEALTH", "target", function() checkTarget() end)
ns:On("PLAYER_TARGET_CHANGED", function() pcall(checkTarget) end)
-- forget fights that never finished
ns:On("PLAYER_REGEN_ENABLED", function()
    local now = GetTime()
    for g, t in pairs(engaged) do if now - t > 300 then engaged[g] = nil end end
end)

---------------------------------------------------------------------------
-- Sharing with other addon users (group + guild), batched once a minute
---------------------------------------------------------------------------
local function send(text, channel)
    if InCombatLockdown() then return false end
    local fn = C_ChatInfo and C_ChatInfo.SendAddonMessage
    if fn then pcall(fn, PREFIX, text, channel) end
    return true
end

local function groupChannel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
end

-- Shared whenever sharing is on (1.0.78): Forever's new mobs have no other data, so
-- everyone's corpses count even with blending off.
function D:Flush()
    if not next(pending) or ns.settings.dropShare == false or InCombatLockdown() then return end
    local channels = {}
    local g = groupChannel(); if g then channels[#channels + 1] = g end
    if IsInGuild and IsInGuild() then channels[#channels + 1] = "GUILD" end
    if #channels == 0 then wipe(pending); return end
    for npcID, p in pairs(pending) do
        -- D1:npc:corpses:copper:item=n,item=n   (split to stay under 255 bytes)
        local head = ("D1:%d:%d:%d:"):format(npcID, p.k, p.c)
        local parts, msg = {}, head
        for id, n in pairs(p.i) do
            local tok = id .. "=" .. n
            if #msg + #tok + 1 > 240 then
                parts[#parts + 1] = msg
                msg = ("D1:%d:0:0:"):format(npcID)
            end
            msg = msg .. (msg:sub(-1) == ":" and "" or ",") .. tok
        end
        parts[#parts + 1] = msg
        for _, m in ipairs(parts) do for _, ch in ipairs(channels) do send(m, ch) end end
    end
    wipe(pending)
end

ns:OnAddon(PREFIX, function(prefix, text, channel, sender)
    if prefix ~= PREFIX or type(text) ~= "string" or ns.settings.dropShare == false then return end
    if issecretvalue and issecretvalue(text) then return end
    local who = sender and (Ambiguate and Ambiguate(sender, "none") or sender)
    if not who or who == UnitName("player") then return end
    local v, npc, k, c, items = text:match("^D(%d+):(%d+):(%d+):(%d+):?(.*)$")
    if v ~= "1" then return end
    npc, k, c = tonumber(npc), tonumber(k), tonumber(c)
    if not npc or k > 50 or c > 5000000 then return end -- sanity caps per batch
    local e = bump(store().shared, npc)
    e.k = e.k + k; e.c = e.c + c
    for sid, sn in items:gmatch("(%d+)=(%d+)") do
        local id, n = tonumber(sid), tonumber(sn)
        if n <= math.max(k, 1) * 3 or k == 0 then e.i[id] = (e.i[id] or 0) + n end
    end
end)

ns:WhenReady(function()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
    if C_Timer.NewTicker then C_Timer.NewTicker(60, function() pcall(D.Flush, D) end) end
    store()
end)

---------------------------------------------------------------------------
-- Session loot tracker
---------------------------------------------------------------------------
function D:Session()
    local s = store()
    if not s.session then s.session = { start = time(), copper = 0, items = {}, mobs = {}, kills = 0 } end
    return s.session
end
-- Past sessions, oldest first: each is the whole session table (items, coins, quest
-- rewards, mobs, kills) plus .stop. Kept on reset and when a new session starts.
D.MAX_SESSIONS = 200
function D:Sessions()
    local s = store()
    s.sessions = s.sessions or {}
    if not s.sessionsSlim then   -- sessions saved before 1.0.87
        s.sessionsSlim = true
        for _, se in ipairs(s.sessions) do D.SlimSession(se) end
    end
    return s.sessions
end

local function hasLoot(se)
    if not se then return false end
    return (se.copper or 0) > 0 or next(se.items or {}) ~= nil or (se.questCopper or 0) > 0 or next(se.party or {}) ~= nil
        or next(se.questItems or {}) ~= nil or (se.kills or 0) > 0 or (se.quests or 0) > 0
end
D.SessionHasLoot = hasLoot

-- Keep the current session in the history (empty ones aren't kept)
function D:ArchiveSession(stop)
    local s = store()
    local se = s.session
    if not hasLoot(se) then return end
    se.stop = stop or time()
    D.SlimSession(se)
    local list = D:Sessions()
    list[#list + 1] = se
    while #list > D.MAX_SESSIONS do table.remove(list, 1) end
end

-- A past session doesn't need what dropped from each mob (the session's own item list has
-- it all): keep each mob's corpse and kill counts. Saves ~80% of the space per session.
function D.SlimSession(se)
    for id, m in pairs(se.mobs or {}) do
        if type(m) == "table" then se.mobs[id] = { corpses = m.corpses, kills = m.kills } end
    end
end

function D:ResetSession(stop)
    D:ArchiveSession(stop)
    store().session = { start = time(), copper = 0, items = {}, mobs = {}, kills = 0 }
end

function D:DeleteSession(i)
    local list = D:Sessions()
    if list[i] then table.remove(list, i) end
end

-- A new session after 30+ minutes logged out (matches the luck meter's Session);
-- the old one ends when you logged out
ns:On("PLAYER_ENTERING_WORLD", function(isLogin)
    if not isLogin or not ns.db then return end
    local s = store()
    if s.session and s.lastSeen and time() - s.lastSeen > 1800 then D:ResetSession(s.lastSeen) end
end)
ns:On("PLAYER_LOGOUT", function() if ns.db then store().lastSeen = time() end end)

-- Value of everything looted this session: coins + items at max(AH, vendor)
function D:SessionValue(se)
    se = se or D:Session()
    local v = se.copper
    for id, n in pairs(se.items) do
        local ah, vendor = D:Values(id)
        v = v + n * math.max(ah or 0, vendor or 0)
    end
    return v
end
