-- Forgewise: character and account wealth
--
-- Like the gold/wealth trackers of old (Accountant, Altoholic, TSM's ledger):
-- each character's gold, bags and bank are remembered, and the account total
-- adds every character together. Items are valued at their Auction House price
-- after the cut when they can be sold there, otherwise at vendor price
-- (soulbound items are always vendor). Prices are applied when you look, so
-- totals follow the market. Bank contents update whenever you open the bank.
-- Equipped gear isn't counted.
--
--   ns.db.wealth = { chars = { [key] = { name, class, gold, bags = {}, bagsBound = {},
--                     bank = {}, bankBound = {}, at, bankAt } }, warband = { items = {}, at } }
local _, ns = ...
local W = {}
ns.Wealth = W

local function key() return ns.LootLog and ns.LootLog.CharKey() or (UnitName("player") or "?") end

local function store()
    ns.db.wealth = ns.db.wealth or {}
    local s = ns.db.wealth
    s.chars = s.chars or {}
    return s
end

function W:Char(k)
    local s = store()
    k = k or key()
    local c = s.chars[k]
    if not c then c = { gold = 0, bags = {}, bagsBound = {}, bank = {}, bankBound = {} }; s.chars[k] = c end
    if k == key() then
        c.name = UnitName("player"); c.class = select(2, UnitClass("player"))
    end
    return c
end

---------------------------------------------------------------------------
-- Scanning
---------------------------------------------------------------------------
local function scanInto(bags, free, bound)
    wipe(free); wipe(bound)
    if not (C_Container and C_Container.GetContainerNumSlots) then return end
    for _, bag in ipairs(bags) do
        local n = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, n do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                local t = info.isBound and bound or free
                t[info.itemID] = (t[info.itemID] or 0) + (info.stackCount or 1)
            end
        end
    end
end

local function bagList()
    local out = {}
    local last = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or ((NUM_BAG_SLOTS or 4) + 1))
    for b = 0, last do out[#out + 1] = b end
    return out
end

local function bankList(account)
    local out, seen = {}, {}
    local E = Enum and Enum.BagIndex
    if E then
        for k, v in pairs(E) do
            if type(k) == "string" and type(v) == "number" and not seen[v] then
                local isAcct = k:match("^AccountBankTab") ~= nil
                local isChar = k == "Bank" or k == "Reagentbank" or k:match("^BankBag") or k:match("^CharacterBankTab")
                if (account and isAcct) or (not account and isChar) then out[#out + 1] = v; seen[v] = true end
            end
        end
    end
    if not account and #out == 0 then
        out = { BANK_CONTAINER or -1 }
        local first = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5) + 1
        for b = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do out[#out + 1] = b end
    end
    table.sort(out)
    return out
end

function W:ScanBags()
    local c = W:Char()
    c.gold = GetMoney and GetMoney() or c.gold
    scanInto(bagList(), c.bags, c.bagsBound)
    c.at = time()
end

function W:ScanBank()
    local c = W:Char()
    scanInto(bankList(false), c.bank, c.bankBound)
    c.bankAt = time()
    local acct = bankList(true)
    if #acct > 0 then
        local s = store()
        s.warband = s.warband or { items = {}, bound = {} }
        scanInto(acct, s.warband.items, s.warband.bound)
        if next(s.warband.items) or next(s.warband.bound) then s.warband.at = time() end
    end
end

local bankOpen = false
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if not ns.db or ns.settings.wealth == false then return end
    if isLogin or isReload then
        W.loginGold = GetMoney and GetMoney() or 0
        W.loginAt = time()
    end
    C_Timer.After(3, function() pcall(W.ScanBags, W) end)
end)
ns:On("PLAYER_MONEY", function()
    if not ns.db or ns.settings.wealth == false then return end
    W:Char().gold = GetMoney()
end)
ns:On("BAG_UPDATE_DELAYED", function()
    if not ns.db or ns.settings.wealth == false then return end
    ns:Debounce("wealthBags", 2, function()
        if InCombatLockdown() then W.scanAfterCombat = true; return end
        pcall(W.ScanBags, W)
        if bankOpen then pcall(W.ScanBank, W) end
    end)
end)
ns:On("BANKFRAME_OPENED", function()
    bankOpen = true
    if ns.db and ns.settings.wealth ~= false then C_Timer.After(0.5, function() pcall(W.ScanBank, W) end) end
end)
ns:On("BANKFRAME_CLOSED", function() bankOpen = false end)
ns:On("PLAYERBANKSLOTS_CHANGED", function()
    if bankOpen and ns.settings.wealth ~= false then ns:Debounce("wealthBank", 1, function() pcall(W.ScanBank, W) end) end
end)

---------------------------------------------------------------------------
-- Values
---------------------------------------------------------------------------
-- Market value of one unit: AH after cut when it can be sold there (and beats vendor), else vendor.
function W:Unit(itemID, bound)
    local ah, vendor = 0, 0
    if ns.Drops then
        local a, v = ns.Drops:Values(itemID)
        ah, vendor = a or 0, v or 0
    end
    if bound then return vendor end
    return math.max(ah, vendor)
end

local function sum(free, bound)
    local v = 0
    for id, n in pairs(free or {}) do v = v + n * W:Unit(id, false) end
    for id, n in pairs(bound or {}) do v = v + n * W:Unit(id, true) end
    return v
end

-- { gold, bags, bank, total, at, bankAt, name, class }
function W:Summary(k)
    local c = W:Char(k)
    local bags = sum(c.bags, c.bagsBound)
    local bank = sum(c.bank, c.bankBound)
    return { key = k or key(), name = c.name or k, class = c.class, gold = c.gold or 0, bags = bags, bank = bank,
        total = (c.gold or 0) + bags + bank, at = c.at, bankAt = c.bankAt }
end

function W:Account()
    local s = store()
    local out = { gold = 0, bags = 0, bank = 0, warband = 0, total = 0, chars = {} }
    for k in pairs(s.chars) do
        local sm = W:Summary(k)
        out.chars[#out.chars + 1] = sm
        out.gold = out.gold + sm.gold; out.bags = out.bags + sm.bags; out.bank = out.bank + sm.bank
    end
    if s.warband then out.warband = sum(s.warband.items, s.warband.bound); out.warbandAt = s.warband.at end
    out.total = out.gold + out.bags + out.bank + out.warband
    table.sort(out.chars, function(a, b) return a.total > b.total end)
    return out
end

-- Every item a character (key) or the whole account ("account") holds, most valuable first.
-- Each: { id, n, bound, unit, value, name, quality, where = { ["Bags"]=n, ["Bank"]=n } or by character }
-- query: part of the item's name (any case)
function W:Items(scope, query)
    local s = store()
    query = (query or ""):lower()
    local agg, out = {}, {}
    local function add(map, bound, where)
        for id, n in pairs(map or {}) do
            local k = id .. (bound and "b" or "")
            local e = agg[k]
            if not e then e = { id = id, n = 0, bound = bound, where = {} }; agg[k] = e end
            e.n = e.n + n
            e.where[where] = (e.where[where] or 0) + n
        end
    end
    local acct = scope == "account"
    for k, c in pairs(s.chars) do
        if acct or k == (scope or key()) then
            local nm = c.name or k
            add(c.bags, false, acct and nm or "Bags"); add(c.bagsBound, true, acct and nm or "Bags")
            add(c.bank, false, acct and nm or "Bank"); add(c.bankBound, true, acct and nm or "Bank")
        end
    end
    if acct and s.warband then add(s.warband.items, false, "Warband bank"); add(s.warband.bound, true, "Warband bank") end
    for _, e in pairs(agg) do
        local info = ns:ItemInfo(e.id)
        local d = ns.Drops and ns.Drops:Item(e.id)
        e.name = (info and info.name) or (d and d.name) or ("item:" .. e.id)
        e.quality = (info and info.quality) or (d and d.q) or 1
        if query == "" or e.name:lower():find(query, 1, true) then
            e.unit = W:Unit(e.id, e.bound)
            e.value = e.n * e.unit
            out[#out + 1] = e
        end
    end
    table.sort(out, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.name < b.name
    end)
    return out
end

-- Most valuable stacks: scope "char" or "account"
function W:TopItems(scope, limit)
    local s = store()
    local agg = {}
    local function add(map, bound, who)
        for id, n in pairs(map or {}) do
            local k = id .. (bound and "b" or "")
            local e = agg[k]
            if not e then e = { id = id, n = 0, bound = bound, who = {} }; agg[k] = e end
            e.n = e.n + n
            e.who[who] = true
        end
    end
    for k, c in pairs(s.chars) do
        if scope == "account" or k == key() then
            add(c.bags, false, c.name or k); add(c.bank, false, c.name or k)
            add(c.bagsBound, true, c.name or k); add(c.bankBound, true, c.name or k)
        end
    end
    if scope == "account" and s.warband then add(s.warband.items, false, "Warband bank"); add(s.warband.bound, true, "Warband bank") end
    local out = {}
    for _, e in pairs(agg) do
        e.value = e.n * W:Unit(e.id, e.bound)
        if e.value > 0 then out[#out + 1] = e end
    end
    table.sort(out, function(a, b) return a.value > b.value end)
    if limit then for i = #out, limit + 1, -1 do out[i] = nil end end
    return out
end

function W:SessionChange()
    if not W.loginGold or not GetMoney then return 0 end
    return GetMoney() - W.loginGold
end

function W:Forget(k)
    local s = store()
    if k and k ~= key() then s.chars[k] = nil end
end

ns:On("PLAYER_REGEN_ENABLED", function()
    if W.scanAfterCombat then W.scanAfterCombat = false; ns:Debounce("wealthBags", 2, function() pcall(W.ScanBags, W) end) end
end)
