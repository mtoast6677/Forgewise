-- Forgewise: sharing Auctionator prices with other addon users
--
-- WoW Forever has one auction house per ruleset + faction + region. Everyone
-- in your guild or group is in your market, so prices travel over GUILD and
-- PARTY/RAID addon messages (the same channels Polestar uses; Forever offers
-- no realm-wide addon channel). When you get prices from a group member
-- outside your guild, the trusted ones are passed on to your guild, so prices
-- spread from guild to guild as people group up. Friends on your friends
-- list who have the addon get
-- hidden whispers: chat "W:<name>" internally (see ns.Peers:FriendTargets).
--
-- What's shared: items the addon prices (your recipes' reagents and products,
-- disenchanting materials, items you've looted), only from scans in the last
-- day. Shared prices are kept apart from Auctionator's database and only used
-- when your own price is missing or older. One report alone isn't trusted
-- unless it's close to your own last-known price; two players agreeing is.
--
--   ns.db.ahShare[market] = { [itemID] = { { who, price, day } x up to 6 } }
--   market = realm .. "-" .. faction (ruleset and faction in Forever)
local _, ns = ...
local PS = {}
ns.PriceShare = PS

local PREFIX = "WFDAH"
local MAX_LEN = 250
local SEND_EVERY = 1.5     -- seconds between messages (WoW throttles addon comms)
local MAX_AGE_DAYS = 3     -- reports older than this are ignored (and deleted at login)
PS.MAX_AGE_DAYS = MAX_AGE_DAYS
local AGREE = 1.5          -- two reports agree when within 50% of each other
local MAX_PRICE = 10000 * 10000 -- 10,000g sanity cap
local REPORTS = 6

local function today() return math.floor(time() / 86400) end
local function market()
    return (GetRealmName and GetRealmName() or "?") .. "-" .. ((UnitFactionGroup and UnitFactionGroup("player")) or "?")
end
local function store()
    ns.db.ahShare = ns.db.ahShare or {}
    local m = market()
    ns.db.ahShare[m] = ns.db.ahShare[m] or {}
    return ns.db.ahShare[m]
end
PS.stats = { sent = 0, received = 0, peers = {} }

-- Reports older than MAX_AGE_DAYS are never used again: delete them (and empty items).
function PS:Prune()
    if not ns.db or not ns.db.ahShare then return 0 end
    local cut, n = today() - (PS.MAX_AGE_DAYS or 3) - 1, 0
    for _, items in pairs(ns.db.ahShare) do
        for id, reps in pairs(items) do
            if type(reps) == "table" then
                for i = #reps, 1, -1 do
                    if type(reps[i]) ~= "table" or (reps[i][3] or 0) < cut then table.remove(reps, i); n = n + 1 end
                end
                if #reps == 0 then items[id] = nil end
            end
        end
    end
    return n
end
PS.OLD_GAP = 45            -- seconds between request parts for versions before 1.0.53

---------------------------------------------------------------------------
-- Last refreshed: when prices last changed, per market (saved across sessions)
--   scan = your last Auctionator scan · shared = last prices from another player
--   from = who sent them · pull = last time you asked for prices
---------------------------------------------------------------------------
function PS:Fresh_DB()
    ns.db.priceFresh = ns.db.priceFresh or {}
    local m = market()
    ns.db.priceFresh[m] = ns.db.priceFresh[m] or {}
    return ns.db.priceFresh[m]
end
function PS:Touch(key, who)
    if not ns.db then return end
    local f = PS:Fresh_DB()
    f[key] = time()
    if who then f.from = who end
end

function PS.Ago(t)
    if not t then return nil end
    local d = math.max(0, time() - t)
    if d < 60 then return "just now" end
    if d < 3600 then return math.floor(d / 60) .. "m ago" end
    if d < 86400 then return math.floor(d / 3600) .. "h ago" end
    return math.floor(d / 86400) .. "d ago"
end

-- Newest refresh: time, source ("your scan" / "from <name>"), and a colour role by age
function PS:LastRefreshed()
    local f = ns.db and PS:Fresh_DB() or {}
    local t, src = f.scan, "your scan"
    if f.shared and (not t or f.shared > t) then t, src = f.shared, "shared by " .. (f.from or "another player") end
    if not t then return nil end
    local age = time() - t
    local role = age < 3600 and "good" or age < 86400 and "warn" or "bad"
    return t, src, role
end

-- "Prices refreshed 12m ago (your scan)" / "Prices: not refreshed yet"
function PS:RefreshedText(short)
    local t, src, role = PS:LastRefreshed()
    local Th = ns.Theme
    local wrap = function(r, x) return Th and Th.Wrap and Th:Wrap(r, x) or x end
    if not t then return wrap("muted", short and "prices: no scan yet" or "Prices: not refreshed yet. Run an Auctionator scan.") end
    if short then return wrap(role, "prices " .. PS.Ago(t)) end
    return "Prices refreshed " .. wrap(role, PS.Ago(t)) .. " (" .. src .. ")"
end

local function enabled() return ns.db and ns.settings.ahShare ~= false end

-- base36 keeps messages short
local function b36(n)
    n = math.floor(n)
    local d, s = "0123456789abcdefghijklmnopqrstuvwxyz", ""
    repeat local r = n % 36; s = d:sub(r + 1, r + 1) .. s; n = math.floor(n / 36) until n == 0
    return s
end
local function unb36(s) return tonumber(s, 36) end
PS.b36, PS.unb36 = b36, unb36

---------------------------------------------------------------------------
-- Reading shared prices
---------------------------------------------------------------------------
local function median(t)
    table.sort(t)
    local n = #t
    if n == 0 then return nil end
    if n % 2 == 1 then return t[(n + 1) / 2] end
    return (t[n / 2] + t[n / 2 + 1]) / 2
end

-- Trusted shared price for an item: price, ageDays, reporters (or nil)
-- ownStale: your own (old) Auctionator price, used to sanity-check a lone report
function PS:Get(itemID, ownStale)
    if not enabled() then return nil end
    local list = store()[itemID]
    if not list then return nil end
    local day = today()
    local recent, who = {}, {}
    local newest = -1
    for _, r in ipairs(list) do
        if day - r[3] <= MAX_AGE_DAYS and not who[r[1]] then
            who[r[1]] = true
            recent[#recent + 1] = r[2]
            newest = math.max(newest, r[3])
        end
    end
    if #recent == 0 then return nil end
    local med = median(recent)
    local agreeing = 0
    for _, p in ipairs(recent) do if p <= med * AGREE and p >= med / AGREE then agreeing = agreeing + 1 end end
    if agreeing >= 2 then return math.floor(med), day - newest, agreeing end
    -- a single report: used when you have no price of your own at all (nothing to
    -- check it against, and it came from your guild, group or a friend), otherwise
    -- only if it's in line with your own last-known price
    if not ownStale or ownStale <= 0 then return math.floor(med), day - newest, 1 end
    if med <= ownStale * 2 and med >= ownStale / 2 then
        return math.floor(med), day - newest, 1
    end
    return nil
end

local function addReport(itemID, who, price, day)
    if price <= 0 or price > MAX_PRICE then return false end
    local s = store()
    local list = s[itemID]
    if not list then list = {}; s[itemID] = list end
    for i, r in ipairs(list) do
        if r[1] == who then
            if day >= r[3] then list[i] = { who, price, day } end
            return true
        end
    end
    list[#list + 1] = { who, price, day }
    table.sort(list, function(a, b) return a[3] > b[3] end)
    while #list > REPORTS do table.remove(list) end
    return true
end
PS.AddReport = addReport

---------------------------------------------------------------------------
-- What to share: items the addon actually prices
---------------------------------------------------------------------------
function PS:Interest()
    local set = {}
    for _, prof in pairs(ns.char and ns.char.professions or {}) do
        for _, r in pairs(type(prof) == "table" and prof.recipes or {}) do
            if r.output then set[r.output] = true end
            for _, rg in ipairs(r.reagents or {}) do
                local id = type(rg) == "table" and (rg.id or rg.itemID or rg[1]) or nil
                if id then set[id] = true end
            end
        end
    end
    for _, id in pairs(ns.Disenchant and ns.Disenchant.MATS or {}) do set[id] = true end
    if ns.LootLog then for id in pairs(ns.LootLog:Data("char").items or {}) do set[id] = true end end
    return set
end

-- Your own fresh Auctionator prices for the interest set: { {id, price}, ... }
function PS:Fresh(maxAge)
    local a = Auctionator and Auctionator.API and Auctionator.API.v1
    if not (a and a.GetAuctionPriceByItemID) then return {} end
    local out = {}
    for id in pairs(PS:Interest()) do
        local ok, price = pcall(a.GetAuctionPriceByItemID, "WoWForDummies", id)
        local age = 0
        if a.GetAuctionAgeByItemID then
            local ok2, d = pcall(a.GetAuctionAgeByItemID, "WoWForDummies", id)
            age = ok2 and d or 99
        end
        if ok and price and price > 0 and (age or 99) <= (maxAge or 0) then out[#out + 1] = { id, price, age or 0 } end
    end
    table.sort(out, function(x, y) return x[1] < y[1] end)
    return out
end

---------------------------------------------------------------------------
-- Sending (queued and throttled)
---------------------------------------------------------------------------
local queue = {}
local ticker

local function canSend()
    if not enabled() or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return false end
    if IsInInstance and IsInInstance() then return false end -- addon messages are blocked in instances
    if C_ChatInfo.InChatMessagingLockdown then
        local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if ok and locked then return false end
    end
    return true
end

local function targets()
    local t = {}
    if IsInGuild and IsInGuild() then t[#t + 1] = "GUILD" end
    if IsInRaid and IsInRaid() then t[#t + 1] = "RAID" elseif IsInGroup and IsInGroup() then t[#t + 1] = "PARTY" end
    if ns.Peers then for _, w in ipairs(ns.Peers:FriendTargets()) do t[#t + 1] = w end end
    return t
end

local function pump()
    if #queue == 0 then
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    if not canSend() then return end
    local m = table.remove(queue, 1)
    local chat, target = m.chat, nil
    if chat:sub(1, 2) == "W:" then
        chat, target = "WHISPER", chat:sub(3)
        if not (ns.Peers and ns.Peers:Friends(true)[target]) then return end -- went offline: drop it quietly
    end
    local ok, r = pcall(C_ChatInfo.SendAddonMessage, PREFIX, m.text, chat, target)
    local success = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success or 0
    if ok and (r == nil or r == true or r == success) then PS.stats.sent = PS.stats.sent + 1
    elseif ok and Enum and Enum.SendAddonMessageResult and r == Enum.SendAddonMessageResult.AddonMessageThrottle then
        table.insert(queue, 1, m) -- throttled: try again next tick
    end
end

local function enqueue(text, chat)
    for _, m in ipairs(queue) do if m.text == text and m.chat == chat then return end end
    queue[#queue + 1] = { text = text, chat = chat }
    if not ticker and C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(SEND_EVERY, pump) end
end
PS.Queue = queue

-- "P1:<day>:<id>=<price>,<id>=<price>..." (base36), split to fit 250 chars
function PS:Encode(entries, day)
    local msgs, head = {}, "P1:" .. b36(day) .. ":"
    local cur = head
    for _, e in ipairs(entries) do
        local tok = b36(e[1]) .. "=" .. b36(e[2])
        if #cur + #tok + 1 > MAX_LEN then msgs[#msgs + 1] = cur; cur = head end
        cur = cur .. (cur == head and "" or ",") .. tok
    end
    if cur ~= head then msgs[#msgs + 1] = cur end
    return msgs
end

function PS:Decode(text)
    local ver, day, body = text:match("^P(%d+):(%w+):(.*)$")
    if ver ~= "1" or not day then return nil end
    day = unb36(day)
    local out = {}
    for idText, priceText in body:gmatch("(%w+)=(%w+)") do
        local id, price = unb36(idText), unb36(priceText)
        if id and price then out[#out + 1] = { id, price } end
    end
    return day, out
end

-- Share your fresh prices (after a scan) to guild and group
function PS:ShareFresh(chats)
    local fresh = PS:Fresh(0)
    if #fresh == 0 then return 0 end
    local day = today()
    for _, chat in ipairs(chats or targets()) do
        for _, m in ipairs(PS:Encode(fresh, day)) do enqueue(m, chat) end
    end
    PS.lastShared = time()
    return #fresh
end

-- Pass on trusted prices learned from outside the guild (guild-to-guild spread)
local relay = {}
local function flushRelay()
    if not (IsInGuild and IsInGuild()) or not next(relay) then return end
    local byDay = {}
    for id, r in pairs(relay) do
        byDay[r.day] = byDay[r.day] or {}
        table.insert(byDay[r.day], { id, r.price })
    end
    wipe(relay)
    for day, list in pairs(byDay) do
        for _, m in ipairs(PS:Encode(list, day)) do enqueue(m, "GUILD") end
    end
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
local function shortName(s) return (s or ""):gsub("%-.*$", "") end

local heard = {}      -- [itemID] = time someone answered it (so we stay quiet)
function PS:Receive(text, chat, sender)
    if not enabled() then return end
    if issecretvalue and (issecretvalue(text) or issecretvalue(sender)) then return end
    local me = UnitName("player")
    local who = shortName(sender)
    if who == me then return end
    if chat == "WHISPER" then
        if not (ns.Peers and ns.Peers:IsFriend(who)) then return end -- whispers only from friends
        chat = "W:" .. who
    end
    if text:sub(1, 1) == "Q" then return PS:OnRequest(text, chat, who) end
    local day, list = PS:Decode(text)
    if not day or today() - day > MAX_AGE_DAYS or day > today() + 1 then return end
    local n = 0
    local now = time()
    for _, e in ipairs(list) do
        if addReport(e[1], who, e[2], day) then n = n + 1 end
        heard[e[1]] = now
    end
    if PS.pulling then PS.pulling.got = PS.pulling.got + n; PS.pulling.from[who] = true end
    if n > 0 then PS:Touch("shared", who) end
    PS.stats.received = PS.stats.received + n
    PS.stats.peers[who] = time()
    -- heard from outside the guild: relay what's now trusted to the guild
    if chat ~= "GUILD" and IsInGuild and IsInGuild() then
        local guildmate = false
        if C_GuildInfo and C_GuildInfo.MemberExistsByName then
            local ok, r = pcall(C_GuildInfo.MemberExistsByName, sender)
            guildmate = ok and r
        end
        if not guildmate then
            for _, e in ipairs(list) do
                local p = PS:Get(e[1])
                if p then relay[e[1]] = { price = p, day = day } end
            end
            ns:Debounce("ahRelay", 30, flushRelay)
        end
    end
    if n > 0 and ns.ResetPriceCache then ns:Debounce("ahShareCache", 3, function() ns:ResetPriceCache() end) end
end

ns:OnAddon(PREFIX, function(prefix, text, chat, sender)
    if prefix == PREFIX then pcall(PS.Receive, PS, text, chat, sender) end
end)

---------------------------------------------------------------------------
-- Pulling: ask the guild/group for prices you're missing or that are a day+ old
--   "Q1:<id>,<id>,..." (base36). One player answers: each waits 2-12s at random
--   and stays quiet if someone else already answered those items, and answers
--   at most once per 30s per channel (the same etiquette Polestar uses).
---------------------------------------------------------------------------
local REPLY_EVERY, REPLY_MIN, REPLY_MAX = 30, 2, 12
local PULL_COOLDOWN = 60          -- manual pulls: at most once a minute
local lastReply, pendingReply = {}, {}

---------------------------------------------------------------------------
-- Asking order: what matters to you right now goes first, so the first request
-- message (and a short automatic pull) covers it.
--   1. items in your bags, then your bank (not soulbound)
--   2. level-appropriate recipes: known or learnable, orange > yellow > green (outputs + reagents)
--   3. common trade goods that drop around your level (cloth, leather, ore, herbs, elementals, enchanting mats)
--   4. everything else Forgewise prices (other recipes, disenchant mats, things you've looted)
---------------------------------------------------------------------------
-- { itemID, minLevel, maxLevel }: the levels you typically see it drop or gather it
PS.TRADE_GOODS = {
    -- cloth
    { 2589, 1, 22 }, { 2592, 14, 34 }, { 4306, 24, 44 }, { 4338, 34, 54 }, { 14047, 46, 60 }, { 14256, 52, 60 },
    -- leather and hides
    { 2318, 1, 22 }, { 783, 1, 22 }, { 2319, 14, 34 }, { 4232, 14, 34 }, { 4234, 24, 44 }, { 4235, 24, 44 },
    { 4304, 34, 54 }, { 8169, 34, 54 }, { 8170, 44, 60 }, { 8171, 44, 60 },
    -- ore, bars, stone
    { 2770, 1, 22 }, { 2840, 1, 22 }, { 2835, 1, 22 }, { 2771, 10, 32 }, { 3576, 10, 32 }, { 2836, 10, 32 }, { 2775, 14, 34 },
    { 2772, 24, 44 }, { 3575, 24, 44 }, { 2838, 24, 44 }, { 2776, 26, 46 },
    { 3858, 34, 54 }, { 3860, 34, 54 }, { 7912, 34, 54 }, { 7911, 38, 56 },
    { 10620, 46, 60 }, { 12359, 46, 60 }, { 12365, 46, 60 },
    -- herbs
    { 2447, 1, 20 }, { 765, 1, 20 }, { 2449, 1, 22 }, { 785, 10, 30 }, { 2450, 10, 30 }, { 2453, 12, 32 },
    { 3355, 20, 40 }, { 3356, 20, 40 }, { 3357, 20, 40 }, { 3369, 22, 42 },
    { 3821, 30, 50 }, { 3358, 30, 50 }, { 3818, 30, 50 },
    { 8838, 38, 56 }, { 8831, 38, 56 }, { 4625, 40, 56 }, { 8836, 40, 56 }, { 8839, 40, 56 }, { 8845, 42, 58 }, { 8846, 42, 58 },
    { 13464, 48, 60 }, { 13463, 48, 60 }, { 13465, 50, 60 }, { 13466, 50, 60 }, { 13467, 50, 60 }, { 13468, 54, 60 },
    -- elementals
    { 7068, 34, 56 }, { 7067, 34, 56 }, { 7070, 34, 56 }, { 7069, 34, 56 },
    { 7077, 44, 60 }, { 7075, 44, 60 }, { 7079, 44, 60 }, { 7081, 44, 60 },
    { 7078, 50, 60 }, { 7076, 50, 60 }, { 7080, 50, 60 }, { 7082, 50, 60 }, { 12808, 50, 60 }, { 12803, 50, 60 },
    -- enchanting mats (from disenchanting what drops at your level)
    { 10940, 1, 26 }, { 10938, 1, 20 }, { 10939, 10, 26 }, { 10978, 14, 30 },
    { 11083, 20, 36 }, { 10998, 20, 32 }, { 11082, 24, 36 }, { 11084, 24, 36 },
    { 11137, 30, 46 }, { 11134, 30, 42 }, { 11135, 34, 46 }, { 11138, 30, 42 }, { 11139, 36, 46 },
    { 11176, 40, 56 }, { 11174, 40, 52 }, { 11175, 44, 56 }, { 11177, 40, 52 }, { 11178, 46, 56 },
    { 16204, 50, 60 }, { 16202, 50, 60 }, { 16203, 52, 60 }, { 14343, 50, 60 }, { 14344, 54, 60 },
}

local function bagItems(out, seen)
    if not (C_Container and C_Container.GetContainerNumSlots) then return end
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or ((NUM_BAG_SLOTS or 4) + 1)
    for bag = 0, last do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            if id and not info.isBound and not seen[id] then seen[id] = 1; out[#out + 1] = id end
        end
    end
end

-- Level-appropriate recipes you know or can learn: orange, yellow, green (gray skipped)
local function recipeItems(out, seen)
    local groups = { {}, {}, {} }
    for _, prof in pairs(ns.char and ns.char.professions or {}) do
        if type(prof) == "table" then
            for _, r in pairs(prof.recipes or {}) do
                local d = r.difficulty
                if type(d) == "number" and d <= 2 then
                    local ok = r.learned
                    if not ok and ns.LearnInfo then
                        local fine, learnable = pcall(ns.LearnInfo, ns, prof, r)
                        ok = fine and learnable
                    end
                    if ok then
                        local g = groups[d + 1]
                        if r.output then g[#g + 1] = r.output end
                        for _, rg in ipairs(r.reagents or {}) do
                            local id = type(rg) == "table" and (rg.id or rg.itemID or rg[1]) or nil
                            if id then g[#g + 1] = id end
                        end
                    end
                end
            end
        end
    end
    for _, g in ipairs(groups) do
        for _, id in ipairs(g) do if not seen[id] then seen[id] = 2; out[#out + 1] = id end end
    end
end

local function tradeGoods(out, seen)
    local lvl = (UnitLevel and UnitLevel("player")) or 60
    -- closest to your level first
    local list = {}
    for _, t in ipairs(PS.TRADE_GOODS) do
        if lvl >= t[2] and lvl <= t[3] then
            list[#list + 1] = { t[1], math.abs(lvl - (t[2] + t[3]) / 2) }
        end
    end
    table.sort(list, function(x, y) if x[2] ~= y[2] then return x[2] < y[2] end return x[1] < y[1] end)
    for _, e in ipairs(list) do if not seen[e[1]] then seen[e[1]] = 3; out[#out + 1] = e[1] end end
end

-- Every item to ask about, in priority order. seen[id] = its tier (1-4).
function PS:Priority()
    local out, seen = {}, {}
    pcall(bagItems, out, seen)
    -- bank (as last seen by Wealth)
    local W, LL = ns.Wealth, ns.LootLog
    if W and LL and LL.CharKey then
        local ok, c = pcall(W.Char, W, LL.CharKey())
        if ok and c then
            local bank = {}
            for id in pairs(c.bank or {}) do if not seen[id] then bank[#bank + 1] = id end end
            table.sort(bank)
            for _, id in ipairs(bank) do seen[id] = 1; out[#out + 1] = id end
        end
    end
    pcall(recipeItems, out, seen)
    tradeGoods(out, seen)
    local rest = {}
    for id in pairs(PS:Interest()) do if not seen[id] then rest[#rest + 1] = id end end
    table.sort(rest)
    for _, id in ipairs(rest) do seen[id] = 4; out[#out + 1] = id end
    return out, seen
end

-- Items worth asking for, most important first: your own price missing or 1+ day
-- old, and no trusted shared price from today.
function PS:Wanted(limit)
    local a = Auctionator and Auctionator.API and Auctionator.API.v1
    local out = {}
    for _, id in ipairs((PS:Priority())) do
        local own, age
        if a then
            local ok, p = pcall(a.GetAuctionPriceByItemID, "WoWForDummies", id)
            if ok and p and p > 0 then own = p end
            if own and a.GetAuctionAgeByItemID then
                local ok2, d = pcall(a.GetAuctionAgeByItemID, "WoWForDummies", id)
                age = ok2 and d or nil
            end
        end
        local _, sage = PS:Get(id, own)
        if (not own or (age or 99) >= 1) and not (sage and sage == 0) then out[#out + 1] = id end
        if #out >= (limit or 60) then break end
    end
    return out
end

function PS:EncodeRequest(ids)
    return PS:EncodeRequests(ids)[1] or "Q1:"
end

-- All ids, split into as many "Q1:" messages as needed
function PS:EncodeRequests(ids)
    local msgs, cur = {}, "Q1:"
    for _, id in ipairs(ids) do
        local tok = b36(id)
        if #cur + #tok + 1 > MAX_LEN then msgs[#msgs + 1] = cur; cur = "Q1:" end
        cur = cur .. (cur == "Q1:" and "" or ",") .. tok
    end
    if cur ~= "Q1:" then msgs[#msgs + 1] = cur end
    return msgs
end

function PS:DecodeRequest(text)
    local body = text:match("^Q1:(.*)$")
    if not body then return nil end
    local ids = {}
    for t in body:gmatch("%w+") do local id = unb36(t); if id then ids[#ids + 1] = id end end
    return ids
end

-- Ask. Returns how many items were asked for (0 = nothing needed or nobody to ask).
function PS:Pull(manual)
    if not enabled() then return 0, "off" end
    local now = time()
    if manual and PS.lastPull and now - PS.lastPull < PULL_COOLDOWN then return 0, "cooldown" end
    local chats = targets()
    if #chats == 0 then return 0, "alone" end
    if not canSend() then return 0, "blocked" end
    local ids = PS:Wanted(manual and 300 or 60)
    if #ids == 0 then return 0, "current" end
    PS.lastPull = now
    PS:Touch("pull")
    PS.pulling = { at = now, got = 0, from = {}, asked = #ids }
    -- extra parts 45s apart: versions before 1.0.53 take one request message at a time
    for i, text in ipairs(PS:EncodeRequests(ids)) do
        for _, chat in ipairs(chats) do
            if i == 1 then enqueue(text, chat)
            else C_Timer.After((i - 1) * PS.OLD_GAP, function() enqueue(text, chat) end) end
        end
    end
    return #ids
end

-- Party/raid only: ask the people you're grouped with for their Auctionator prices
-- on everything Forgewise prices for you that you haven't scanned today.
PS.partyCooldown = 30
function PS:PullParty()
    if not enabled() then return 0, "off" end
    if not (IsInGroup and IsInGroup()) then return 0, "nogroup" end
    if not canSend() then return 0, "blocked" end
    local now = time()
    if PS.lastPartyPull and now - PS.lastPartyPull < PS.partyCooldown then return 0, "cooldown" end
    local ids = PS:Wanted(400)
    if #ids == 0 then return 0, "current" end
    local chat = (IsInRaid and IsInRaid()) and "RAID" or "PARTY"
    PS.lastPartyPull, PS.lastPull = now, now
    PS:Touch("pull")
    PS.pulling = { at = now, got = 0, from = {}, asked = #ids, party = true }
    -- Versions before 1.0.53 take one request message at a time (and then wait 30s),
    -- so with anyone older (or not heard from yet) in the group the parts go out 45s
    -- apart. Newer versions merge the parts either way.
    local parts = PS:EncodeRequests(ids)
    local paced = PS:GroupHasOld()
    for i, text in ipairs(parts) do
        if i == 1 or not paced then enqueue(text, chat)
        else C_Timer.After((i - 1) * PS.OLD_GAP, function() if IsInGroup and IsInGroup() then enqueue(text, chat) end end) end
    end
    PS.pulling.parts, PS.pulling.paced = #parts, paced
    if ns.Peers and ns.Peers.Check then pcall(ns.Peers.Check, ns.Peers, false) end   -- learn who in the group has Forgewise
    return #ids
end

-- Anyone in your group on a version before 1.0.53, or who hasn't said which version yet?
function PS:GroupHasOld()
    if not (IsInGroup and IsInGroup()) then return false end
    local db = ns.Peers and ns.Peers:DB() or {}
    local raid = IsInRaid and IsInRaid()
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    local me = UnitName("player")
    local any = false
    for i = 1, raid and n or math.max(0, n - 1) do
        local ok, name = pcall(UnitName, (raid and "raid" or "party") .. i)
        if ok and name and not (issecretvalue and issecretvalue(name)) and name ~= me then
            any = true
            local e = db[name]
            if not e or not e.v or (ns.Peers and ns.Peers:Compare(e.v, "1.0.53") < 0) then return true end
        end
    end
    return not any   -- can't read the group: play it safe
end

-- Your Auctionator prices (seen today or yesterday) for these items: { [id] = { price, ageDays } }
function PS:Lookup(ids)
    local a = Auctionator and Auctionator.API and Auctionator.API.v1
    local out = {}
    if not (a and a.GetAuctionPriceByItemID) then return out end
    for _, id in ipairs(ids) do
        local ok, price = pcall(a.GetAuctionPriceByItemID, "WoWForDummies", id)
        if ok and price and price > 0 then
            local age = 0
            if a.GetAuctionAgeByItemID then
                local ok2, d = pcall(a.GetAuctionAgeByItemID, "WoWForDummies", id)
                age = ok2 and d or 99
            end
            if (age or 99) <= 1 then out[id] = { price, age or 0 } end
        end
    end
    return out
end

-- Answers come straight from your Auctionator data (anything you scanned today or
-- yesterday), not only items your own recipes use. A request can span several
-- messages: the parts that arrive while an answer is pending are merged into it.
function PS:OnRequest(text, chat, who)
    if chat ~= "GUILD" and chat ~= "PARTY" and chat ~= "RAID" and chat:sub(1, 2) ~= "W:" then return end
    local ids = PS:DecodeRequest(text)
    if not ids then return end
    local p = pendingReply[chat]
    if p then
        for _, id in ipairs(ids) do p.ids[#p.ids + 1] = id end
        return
    end
    local small = chat ~= "GUILD"   -- party, raid, friend: answer every request
    if not small and time() - (lastReply[chat] or 0) < REPLY_EVERY then return end
    if not next(PS:Lookup(ids)) and not small then return end   -- guild: nothing of ours to offer
    p = { ids = {}, asked = time() }
    for _, id in ipairs(ids) do p.ids[#p.ids + 1] = id end
    pendingReply[chat] = p
    local wait = small and 6 or (REPLY_MIN + 4 + math.random() * (REPLY_MAX - REPLY_MIN - 2))
    C_Timer.After(wait, function()
        pendingReply[chat] = nil
        local mine = PS:Lookup(p.ids)
        local byAge, seen = {}, {}
        for _, id in ipairs(p.ids) do
            local m = mine[id]
            -- skip items someone else answered while we waited (guild only: in a group, everyone's answer helps)
            if m and not seen[id] and (small or not (heard[id] and heard[id] >= p.asked)) then
                seen[id] = true
                byAge[m[2]] = byAge[m[2]] or {}
                table.insert(byAge[m[2]], { id, m[1] })
            end
        end
        if not next(byAge) then return end
        lastReply[chat] = time()
        for age, list in pairs(byAge) do
            for _, m in ipairs(PS:Encode(list, today() - age)) do enqueue(m, chat) end
        end
    end)
end

-- A friend with the addon just came online: send them today's prices once per session
local sentFriend = {}
function PS:OnFriendPeer(name)
    if not enabled() or sentFriend[name] then return end
    sentFriend[name] = true
    local fresh = PS:Fresh(1)
    if #fresh == 0 then return end
    for _, m in ipairs(PS:Encode(fresh, today())) do enqueue(m, "W:" .. name) end
end

-- Automatic pulls: every ahPullMinutes (default 30) while you're in a guild/group
local pullTicker
function PS:Schedule()
    if pullTicker then pullTicker:Cancel(); pullTicker = nil end
    if not enabled() or not (C_Timer and C_Timer.NewTicker) then return end
    local mins = math.max(15, ns.settings.ahPullMinutes or 30)
    pullTicker = C_Timer.NewTicker(mins * 60, function() if canSend() then PS:Pull(false) end end)
end

---------------------------------------------------------------------------
-- When to send
---------------------------------------------------------------------------
ns:WhenReady(function()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
    -- after every Auctionator scan
    local a = Auctionator and Auctionator.API and Auctionator.API.v1
    if a and a.RegisterForDBUpdate then
        pcall(a.RegisterForDBUpdate, "WoWForDummies", function()
            PS:Touch("scan")
            ns:Debounce("ahShareScan", 20, function() if enabled() then PS:ShareFresh() end end)
        end)
    end
end)
-- at login, share what was scanned in the last day (once), then ask for what's missing
ns:On("PLAYER_ENTERING_WORLD", function(isLogin)
    if not isLogin then return end
    PS:Schedule()
    C_Timer.After(60, function() if enabled() and canSend() then PS:Pull(false) end end)
    C_Timer.After(45, function()
        if not enabled() then return end
        local fresh = PS:Fresh(1)
        if #fresh > 0 then
            local day = today()
            for _, chat in ipairs(targets()) do
                for _, m in ipairs(PS:Encode(fresh, day)) do enqueue(m, chat) end
            end
        end
    end)
end)
-- joining a group: send that group your fresh prices
ns:On("GROUP_JOINED", function()
    C_Timer.After(10, function()
        if not enabled() then return end
        local chat = (IsInRaid and IsInRaid()) and "RAID" or ((IsInGroup and IsInGroup()) and "PARTY" or nil)
        if chat then PS:ShareFresh({ chat }) end
    end)
    C_Timer.After(20, function() if enabled() and canSend() then PS:Pull(false) end end)
end)

-- Summary for the settings page
function PS:Status()
    local items, peers, now = 0, 0, time()
    for _ in pairs(store()) do items = items + 1 end
    for _, t in pairs(PS.stats.peers) do if now - t < 86400 then peers = peers + 1 end end
    return { items = items, peers = peers, sent = PS.stats.sent, received = PS.stats.received, queued = #queue, last = PS.lastShared,
        lastPull = PS.lastPull, market = market() }
end

ns:WhenReady(function() pcall(PS.Prune, PS) end)
