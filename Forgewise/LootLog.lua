-- Forgewise: lifetime loot
--
-- Records what you actually receive (the "You receive loot" and coin messages),
-- not just what was on the corpse, so items someone else won aren't counted.
-- Each item is tied to the mob whose loot window it came from a moment earlier;
-- loot with no mob (chests, fishing, containers, roll wins later on) goes under
-- "Other". Saved per character; the Account view adds every character together.
--
--   ns.db.life[charKey] = { name, class, start, copper, items = { [id] = n },
--                           mobs = { [npcID] = { k = corpses, copper, items = { [id] = n }, name } } }
local _, ns = ...
local L = {}
ns.LootLog = L

local OTHER = 0 -- pseudo npcID for loot without a mob

local function charKey()
    return (UnitName("player") or "?") .. "-" .. ((GetRealmName and GetRealmName()) or "")
end
L.CharKey = charKey

function L:Store(key)
    ns.db.life = ns.db.life or {}
    key = key or charKey()
    local t = ns.db.life[key]
    if not t then
        t = { start = time(), copper = 0, items = {}, mobs = {} }
        ns.db.life[key] = t
    end
    if key == charKey() then
        t.name = UnitName("player")
        t.class = select(2, UnitClass("player"))
    end
    return t
end

local function mobEntry(t, npcID)
    local m = t.mobs[npcID]
    if not m then m = { k = 0, copper = 0, items = {} }; t.mobs[npcID] = m end
    return m
end

---------------------------------------------------------------------------
-- Message patterns built from the client's own strings
---------------------------------------------------------------------------
local function toPattern(fmt)
    if not fmt then return nil end
    local p = fmt:gsub("%%(%d)%$", "%%")                 -- "%1$s" -> "%s"
    p = p:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")      -- escape magic characters
    p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    return "^" .. p
end

local PAT = {}
local function patterns()
    if PAT.ready then return PAT end
    PAT.multi = toPattern(LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.")
    PAT.single = toPattern(LOOT_ITEM_SELF or "You receive loot: %s.")
    PAT.money = {}
    for _, f in ipairs({ YOU_LOOT_MONEY_GUILD or false, YOU_LOOT_MONEY or "You loot %s", LOOT_MONEY_SPLIT_GUILD or false,
        LOOT_MONEY_SPLIT or "Your share of the loot is %s." }) do
        if f then PAT.money[#PAT.money + 1] = toPattern(f) end
    end
    PAT.ready = true
    return PAT
end
L.Patterns = patterns

-- "You receive loot: [item]x3." -> link, qty
function L.ParseItem(msg)
    if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return nil end
    local P = patterns()
    local link, n = msg:match(P.multi)
    if link then return link, tonumber(n) or 1 end
    link = msg:match(P.single)
    if link then return link, 1 end
end

function L.ParseMoney(msg)
    if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return 0 end
    for _, pat in ipairs(patterns().money) do
        local s = msg:match(pat)
        if s and ns.Drops then return ns.Drops.MoneyFromText(s) end
    end
    return 0
end

---------------------------------------------------------------------------
-- Attribution: what the last loot windows held, and from which mob
---------------------------------------------------------------------------
local recentItems = {}   -- [itemID] = { { npc, t }, ... }
local recentMoney = nil  -- { npc, t }
local seenCorpse = {}    -- [guid] = time
local WINDOW = 15        -- seconds between the loot window and the loot message

function L:OnLootReady()
    local n = GetNumLootItems and GetNumLootItems() or 0
    if n == 0 or not ns.Drops then return end
    local now = GetTime()
    local t = L:Store()
    for slot = 1, n do
        local src = { GetLootSourceInfo(slot) }
        local guid = src[1]
        local npcID = guid and ns.Drops.NPCFromGUID(guid)
        if npcID then
            if not seenCorpse[guid] then
                seenCorpse[guid] = now
                local m = mobEntry(t, npcID)
                m.k = m.k + 1
                if not m.name then
                    local c = ns.Drops:Classic(npcID)
                    m.name = c and c.name or (ns.Open(UnitGUID("target")) == guid and ns.Open(UnitName("target"))) or nil
                end
            end
            local slotType = GetLootSlotType and GetLootSlotType(slot)
            if slotType == (LOOT_SLOT_MONEY or 2) then
                recentMoney = { npc = npcID, t = now }
            else
                local link = GetLootSlotLink(slot)
                local itemID = link and C_Item.GetItemInfoInstant(link)
                if itemID then
                    recentItems[itemID] = recentItems[itemID] or {}
                    table.insert(recentItems[itemID], { npc = npcID, t = now })
                end
            end
        end
    end
    for g, tm in pairs(seenCorpse) do if now - tm > 900 then seenCorpse[g] = nil end end
end

local function sourceFor(itemID)
    local list = recentItems[itemID]
    local now = GetTime()
    while list and list[1] do
        local e = table.remove(list, 1)
        if now - e.t <= WINDOW then return e.npc end
    end
    return OTHER
end

function L:AddItem(link, qty)
    local itemID = link and C_Item.GetItemInfoInstant(link)
    if not itemID then return end
    qty = qty or 1
    local t = L:Store()
    t.items[itemID] = (t.items[itemID] or 0) + qty
    local m = mobEntry(t, sourceFor(itemID))
    m.items[itemID] = (m.items[itemID] or 0) + qty
    if ns.DropsUI and ns.DropsUI.Refresh then ns.DropsUI:Refresh() end
    return itemID
end

function L:AddMoney(copper)
    if not copper or copper <= 0 then return end
    local t = L:Store()
    t.copper = t.copper + copper
    local npc = OTHER
    if recentMoney and GetTime() - recentMoney.t <= WINDOW then npc = recentMoney.npc; recentMoney = nil end
    local m = mobEntry(t, npc)
    m.copper = m.copper + copper
end

ns:On("LOOT_READY", function() if ns.settings.lifetimeLoot ~= false then pcall(L.OnLootReady, L) end end)

ns:On("CHAT_MSG_LOOT", function(msg)
    local link, qty = L.ParseItem(msg)
    if not link then return end
    if ns.settings.lifetimeLoot ~= false then pcall(L.AddItem, L, link, qty) end
    -- also catches BoEs the loot window missed (fast auto-loot, roll wins, containers)
    if ns.LootSounds then pcall(ns.LootSounds.Check, ns.LootSounds, { link }, "received") end
end)

ns:On("CHAT_MSG_MONEY", function(msg)
    if ns.settings.lifetimeLoot == false then return end
    pcall(L.AddMoney, L, L.ParseMoney(msg))
end)

---------------------------------------------------------------------------
-- Views
---------------------------------------------------------------------------
-- Merge every character (scope "account") or return this character's log.
function L:Data(scope)
    if scope ~= "account" then return L:Store() end
    local out = { copper = 0, items = {}, mobs = {}, start = time() }
    for _, t in pairs(ns.db.life or {}) do
        out.copper = out.copper + (t.copper or 0)
        if t.start and t.start < out.start then out.start = t.start end
        for id, n in pairs(t.items or {}) do out.items[id] = (out.items[id] or 0) + n end
        for npc, m in pairs(t.mobs or {}) do
            local o = mobEntry(out, npc)
            o.k = o.k + (m.k or 0); o.copper = o.copper + (m.copper or 0); o.name = o.name or m.name
            for id, n in pairs(m.items or {}) do o.items[id] = (o.items[id] or 0) + n end
        end
    end
    return out
end

-- Per-item values for loot: AH (after cut) when it can be sold there, else vendor.
-- Returns ahUnit (AH or vendor fallback), vendorUnit, quality
function L:Unit(itemID)
    local D = ns.Drops
    local ah, vendor, it = D:Values(itemID)
    vendor = vendor or 0
    return (ah and ah > 0) and ah or vendor, vendor, (it and it.quality) or 1
end

-- Totals for an { copper, items } set: AH total, vendor total (both incl. coins)
function L:Totals(t)
    local ahT, venT = t.copper or 0, t.copper or 0
    for id, n in pairs(t.items or {}) do
        local a, v = L:Unit(id)
        ahT = ahT + n * a; venT = venT + n * v
    end
    return ahT, venT
end

-- Rows for a list: best loot first, grey items folded into one row unless lifeGreys is on.
-- groupGreys: always fold greys (the hub's Loot tab), regardless of lifeGreys
function L:Rows(items, groupGreys)
    local rows, grey = {}, { n = 0, value = 0, kinds = 0, best = nil, bestV = -1, list = {} }
    for id, n in pairs(items or {}) do
        local a, v, q = L:Unit(id)
        if q == 0 and (groupGreys or not ns.settings.lifeGreys) then
            grey.n = grey.n + n; grey.value = grey.value + n * v; grey.kinds = grey.kinds + 1
            if n * v > grey.bestV then grey.best, grey.bestV = id, n * v end
            grey.list[#grey.list + 1] = { id = id, n = n, value = n * v }
        else
            rows[#rows + 1] = { id = id, n = n, ah = n * a, vendor = n * v, quality = q }
        end
    end
    table.sort(rows, function(x, y) if x.ah ~= y.ah then return x.ah > y.ah end return x.id < y.id end)
    table.sort(grey.list, function(x, y) return x.value > y.value end)
    return rows, grey.n > 0 and grey or nil
end

L.OTHER = OTHER
