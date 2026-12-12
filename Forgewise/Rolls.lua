-- Forgewise: roll luck tracking
--
-- Records every /roll and every Need/Greed loot roll from chat, per player, in three
-- scopes: "dungeon" = Session (resets on entering a new instance or after 30 min logged out), "character" (kept per
-- character) and "lifetime" (all characters on the account). From that it rates how lucky each player is:
--
--   Roll luck : how unusual a player's average roll is versus pure chance.
--               Rolls are normalised to 0..1 (so /roll 1-20 counts too). For n rolls
--               the average of a fair die has sd = sqrt(1/12/n), so
--               z = (avg - 0.5) / sqrt(1/12/n) and the rating is the normal
--               percentile of z. Few rolls -> wide spread -> stays near "Average".
--   Loot luck : wins vs expected wins in loot contests. In a contest with k players
--               rolling in the top tier (Need beats Greed), each expects 1/k wins.
--               z = (wins - expected) / sqrt(sum p(1-p)).
--               If you're the only one rolling in the top tier (sole Need, or sole
--               Greed when nobody Needed) it's an *uncontested* win: tracked, but not a
--               contest. Greeding while someone Needed is *outranked*: also not luck.
--               The roll number itself always counts toward Roll luck.
local _, ns = ...
local R = {}
ns.Rolls = R

R.MIN_ROLLS = 5    -- below this, no roll-luck rating is shown
R.MIN_CONTESTS = 3 -- below this, no win-rate / loot-luck rating is shown

---------------------------------------------------------------------------
-- Maths
---------------------------------------------------------------------------
-- Standard normal CDF (Abramowitz-Stegun 7.1.26), accurate to ~1e-7.
local function phi(z)
    local sign = z < 0 and -1 or 1
    local x = math.abs(z) / math.sqrt(2)
    local t = 1 / (1 + 0.3275911 * x)
    local y = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * math.exp(-x * x)
    return 0.5 * (1 + sign * y)
end
R.Phi = phi

R.LABELS = {
    { 0.05, "Cursed",  { 0.85, 0.22, 0.22 } },
    { 0.25, "Unlucky", { 0.90, 0.48, 0.25 } },
    { 0.75, "Average", { 0.85, 0.78, 0.35 } },
    { 0.95, "Lucky",   { 0.45, 0.85, 0.40 } },
    { 1.01, "Blessed", { 0.30, 0.90, 0.75 } },
}
function R:Label(p)
    for _, l in ipairs(R.LABELS) do
        if p < l[1] then return l[2], l[3] end
    end
end

local ensure -- defined in Storage below

-- Derived numbers for one player's stats table.
function R:Summary(s)
    local out = { n = s.n or 0 }
    if out.n > 0 then
        out.avgU = s.sumU / s.n
        out.avg100 = 1 + out.avgU * 99               -- shown on the familiar 1-100 scale
        local z = (out.avgU - 0.5) / math.sqrt(1 / 12 / s.n)
        out.rollZ, out.rollP = z, phi(z)
    end
    out.contests, out.wins, out.exp = s.contests or 0, s.wins or 0, s.expWins or 0
    if out.contests >= R.MIN_CONTESTS and (s.varWins or 0) > 0 then
        local z = (out.wins - out.exp) / math.sqrt(s.varWins)
        out.lootZ, out.lootP = z, phi(z)
    end
    ensure(s)
    out.needRolls, out.greedRolls = s.byKind.need.rolls, s.byKind.greed.rolls
    out.lootRolls = out.needRolls + out.greedRolls
    out.needShare = out.lootRolls > 0 and out.needRolls / out.lootRolls or nil
    out.uncontested, out.outranked = s.uncontested, s.outranked
    out.lootValue, out.lootItems = s.lootValue or 0, s.lootItems or 0
    out.lootAH, out.lootVendor = out.lootValue, s.lootVendor or 0
    -- win rate in contested rolls: overall and per kind, with fair share and luck percentile
    local function rate(wins, contests, exp, var)
        if (contests or 0) == 0 then return nil end
        local w = { wins = wins, contests = contests, rate = wins / contests, fair = exp / contests }
        if (var or 0) > 0 and contests >= R.MIN_CONTESTS then w.p = phi((wins - exp) / math.sqrt(var)) end
        return w
    end
    out.winAll = rate(out.wins, out.contests, out.exp, s.varWins)
    out.winNeed = rate(s.byKind.need.wins, s.byKind.need.contests, s.byKind.need.expWins, s.byKind.need.varWins)
    out.winGreed = rate(s.byKind.greed.wins, s.byKind.greed.contests, s.byKind.greed.expWins, s.byKind.greed.varWins)
    out.rated = out.n >= R.MIN_ROLLS
    -- Overall luck: roll luck and loot luck combined (Stouffer's method).
    local zs = {}
    if out.rated and out.rollZ then table.insert(zs, out.rollZ) end
    if out.lootZ then table.insert(zs, out.lootZ) end
    if #zs > 0 then
        local sum = 0
        for _, z in ipairs(zs) do sum = sum + z end
        out.overallP = phi(sum / math.sqrt(#zs))
    end
    return out
end

---------------------------------------------------------------------------
-- Storage
---------------------------------------------------------------------------
local function db()
    ns.db.rolls = ns.db.rolls or {}
    local r = ns.db.rolls
    r.lifetime = r.lifetime or {}
    r.dungeon = r.dungeon or { players = {}, name = nil, id = nil, started = time() }
    return r
end

-- Scopes: "dungeon" (current instance), "character" (everything recorded while
-- playing this character, saved per character), "lifetime" (all characters).
function R:Scope(which)
    local r = db()
    if which == "lifetime" then return r.lifetime end
    if which == "character" then
        ns.char.rolls = ns.char.rolls or {}
        return ns.char.rolls
    end
    return r.dungeon.players
end

R.SCOPES = { "dungeon", "character", "lifetime" }
local function allScopes()
    return { R:Scope("dungeon"), R:Scope("character"), R:Scope("lifetime") }
end

function R:WipeCharacter()
    ns.char.rolls = {}
    R:Changed()
end

function R:DungeonName()
    local d = db().dungeon
    return d.name
end

-- Session = the "dungeon" scope. It resets when you enter a new instance or after
-- 30+ minutes logged out, and keeps counting in the open world in between.
R.SESSION_IDLE = 1800
function R:SessionLabel()
    local d = db().dungeon
    if GetInstanceInfo then
        local _, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
        if (instanceType == "party" or instanceType == "raid") and d.id == instanceID and d.name then return d.name end
    end
    return d.name and ("since " .. d.name) or "this session"
end

-- Favorite players (account-wide): listed first in Loot > Players.
local function favs() db(); ns.db.rolls.lootFavs = ns.db.rolls.lootFavs or {}; return ns.db.rolls.lootFavs end
function R:IsFavorite(name) return name and favs()[name] == true or false end
function R:ToggleFavorite(name)
    if not name then return end
    local f = favs()
    f[name] = (not f[name]) or nil
    R:Changed()
    return f[name] == true
end

-- Take a player off the Loot > Players list: clears the loot history you kept for them
-- (all characters). Their roll luck stays. If you loot with them again they come back.
function R:ForgetLoot(name)
    local st = name and R:Scope("lifetime")[name]
    if not st then return false end
    st.lootValue, st.lootVendor, st.lootItems = nil, nil, nil
    st.lootFirst, st.lootLast, st.lootRuns, st.lootRun, st.best = nil, nil, nil, nil, nil
    favs()[name] = nil
    R:Changed()
    return true
end

-- Your guild's roster: { [name] = classFile }, refreshed when the game sends it.
local guild, guildAt = {}, 0
local function stripRealm(n) return n and (n:gsub("%-[^%-]*$", "")) end
function R:ReadGuild()
    if not (IsInGuild and IsInGuild()) then guild = {}; return guild end
    local n = (GetNumGuildMembers and GetNumGuildMembers()) or 0
    if n == 0 then return guild end
    local t = {}
    for i = 1, n do
        local ok, name, _, _, _, _, _, _, _, _, _, classFile = pcall(GetGuildRosterInfo, i)
        if ok and name and not (issecretvalue and issecretvalue(name)) then t[stripRealm(name)] = classFile or true end
    end
    guild, guildAt = t, time()
    return guild
end
function R:GuildMembers()
    if not (IsInGuild and IsInGuild()) then return {} end
    if not next(guild) then R:ReadGuild() end
    return guild
end
function R:RequestGuild()
    if not (IsInGuild and IsInGuild()) then return end
    if time() - guildAt < 20 then return end
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster)
    elseif GuildRoster then pcall(GuildRoster) end
end
-- The game fires this hundreds of times a session; reading a big roster each time adds up.
-- Read it at most once every 10 seconds (straight away when the Guild tab is open).
ns:On("GUILD_ROSTER_UPDATE", function()
    local H = ns.Hub
    local watching = H and H.IsShown and H:IsShown() and H:Current() == "loot" and H.lootTab == "players" and H.lootPlayerShow == "guild"
    if not watching and next(guild) and time() - guildAt < 10 then return end
    R:ReadGuild()
    if watching then pcall(H.Render, H) end
end)

-- Everyone whose loot you've seen (all characters): favorites first, then most loot value.
-- show: nil/"all", "favs" (just favorites), "guild" (your guild: everyone on the roster,
-- including people you haven't looted with yet). true = "favs" (older callers).
function R:LootPlayers(query, show)
    if show == true then show = "favs" end
    local out = {}
    query = query and query:lower() or ""
    local f = favs()
    local g = R:GuildMembers()
    local seen = {}
    local function want(name) return query == "" or name:lower():find(query, 1, true) end
    for name, st in pairs(R:Scope("lifetime")) do
        if (st.lootValue or 0) > 0 and want(name) and (show ~= "favs" or f[name]) and (show ~= "guild" or g[name]) then
            seen[name] = true
            out[#out + 1] = { name = name, class = st.class, value = st.lootValue, vendor = st.lootVendor or 0,
                items = st.lootItems or 0, runs = st.lootRuns or 0, first = st.lootFirst, last = st.lootLast,
                best = st.best, fav = f[name] == true, guild = g[name] ~= nil }
        end
    end
    if show == "guild" then
        local me = UnitName and UnitName("player")
        for name, class in pairs(g) do
            if not seen[name] and want(name) then
                out[#out + 1] = { name = name, class = type(class) == "string" and class or nil, value = 0, vendor = 0,
                    items = 0, runs = 0, fav = f[name] == true, guild = true, none = true, me = name == me }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.fav ~= b.fav then return a.fav end
        if a.value ~= b.value then return a.value > b.value end
        return a.name < b.name
    end)
    return out
end

-- Clear the current session/instance tally, keeping which instance it is.
function R:ResetSession()
    local d = db().dungeon or {}
    R:ResetDungeon(d.name, d.id)
end

function R:ResetDungeon(name, id)
    local r = db()
    r.dungeon = { players = {}, name = name, id = id, started = time() }
    R:Changed()
end

-- Luck MMR: starts at 1500, drifts 1% back toward 1500 on every update so it
-- reflects recent luck. Only loot rolls on items that matter move it (see
-- R:MMRItem): each roll by up to +-8, a contested roll by 24 x (won - fair share).
-- /random rolls and rolls on everyday loot still count toward luck % and stats.
R.MMR_START = 1500
local function bumpMMR(s, delta)
    s.mmr = R.MMR_START + ((s.mmr or R.MMR_START) - R.MMR_START) * 0.99 + delta
end

-- Account-wide rating for *you*: every roll/contest by any of your characters.
function R:MyAccount()
    local d = ns.db.rolls
    d.me = d.me or { mmr = R.MMR_START, n = 0, contests = 0, wins = 0 }
    return d.me
end
local function bumpAccount(delta, field, won)
    local a = R:MyAccount()
    bumpMMR(a, delta)
    if field then a[field] = (a[field] or 0) + 1 end
    if won then a.wins = (a.wins or 0) + 1 end
end

local function newStats() return { n = 0, sumU = 0, min = nil, max = nil, ones = 0, tops = 0, contests = 0, wins = 0,
    expWins = 0, varWins = 0, nearMiss = 0, winRollSum = 0, recent = {} } end

local function newKind() return { rolls = 0, sumU = 0, contests = 0, wins = 0, expWins = 0, varWins = 0, uncontested = 0 } end

-- Fields added later are filled in for older saved stats.
ensure = function(s)
    s.uncontested = s.uncontested or 0
    s.outranked = s.outranked or 0
    s.byKind = s.byKind or {}
    for _, k in ipairs({ "need", "greed" }) do s.byKind[k] = s.byKind[k] or newKind() end
    return s
end

local function statsFor(scope, name)
    local s = scope[name]
    if not s then s = newStats(); scope[name] = s end
    return ensure(s)
end

---------------------------------------------------------------------------
-- Who is who (class colours)
---------------------------------------------------------------------------
-- One name per player everywhere: "Bob" on your realm, "Bob-Realm" from other realms
-- (matches how chat, loot history and addon messages name them).
function R:UnitKey(unit)
    local full = ns.Open(GetUnitName and GetUnitName(unit, true) or UnitName(unit))
    if not full then return nil end
    if Ambiguate then full = Ambiguate(full, "none") end
    return full
end

local function firstToken(name) return name and name:match("^[^%s%-]+") end
local function aliases(unit)
    local out = {}
    local function add(n) if n and n ~= "" then out[n] = true; local f = firstToken(n); if f then out[f] = true end end end
    add(R:UnitKey(unit)); add(ns.Open(UnitName(unit)))
    if GetUnitName then add(ns.Open(GetUnitName(unit, false))) end
    return out
end

local function unitForName(name)
    if UnitName("player") == name then return "player" end
    local prefix, n = "party", 4
    if IsInRaid and IsInRaid() then prefix, n = "raid", 40 end
    for i = 1, n do
        local u = prefix .. i
        if UnitExists(u) then
            if aliases(u)[name] then return u end
        end
    end
end

local function normName(name)
    if not name then return nil end
    name = ns:StripCodes(name)
    if name == YOU or name == "You" then return UnitName("player") end
    if Ambiguate then name = Ambiguate(name, "none") end
    return name
end

local function remember(s, name)
    if s.class then return end
    local u = unitForName(name)
    if u then s.class = select(2, UnitClass(u)) end
end

---------------------------------------------------------------------------
-- Recording
---------------------------------------------------------------------------
local function addRoll(name, roll, lo, hi, mmr)
    name = normName(name)
    if not name or not roll or not lo or not hi or hi <= lo then return end
    local u = (roll - lo) / (hi - lo)
    if u < 0 or u > 1 then return end
    for _, scope in ipairs(allScopes()) do
        local s = statsFor(scope, name)
        remember(s, name)
        s.n = s.n + 1
        s.sumU = s.sumU + u
        local r100 = 1 + u * 99
        s.min = math.min(s.min or r100, r100)
        s.max = math.max(s.max or r100, r100)
        if roll == lo then s.ones = s.ones + 1 end
        if roll == hi then s.tops = s.tops + 1 end
        table.insert(s.recent, math.floor(r100 + 0.5))
        if #s.recent > 20 then table.remove(s.recent, 1) end
        -- character scope: per-character rating; lifetime: rating per player you've seen
        if mmr and scope ~= R:Scope("dungeon") then bumpMMR(s, 8 * (2 * u - 1)) end
        if mmr and scope == R:Scope("lifetime") and name == UnitName("player") then bumpAccount(8 * (2 * u - 1), "n") end
    end
    if R.OnRollEvent then pcall(R.OnRollEvent, R, name, u, roll) end
end

-- Loot contests: rolls grouped by item until someone wins.
local contests = {}
local TIER = { need = 3, greed = 2, de = 2 }

local function itemKey(link)
    local id = link and link:match("item:(%d+)")
    return id and tonumber(id), link and link:match("%[(.-)%]")
end

local function recordItem(link, c, winner)
    local r = db()
    r.items = r.items or {}
    local id, name = itemKey(link)
    if not id then return end
    local it = r.items[id] or { name = name, link = link, drops = 0, hist = {} }
    it.name, it.link, it.drops = name or it.name, link, it.drops + 1
    local d = r.dungeon
    local entry = { t = time(), inst = d.id, instName = d.name, char = UnitName("player"), winner = winner, rolls = {} }
    for n, roll in pairs(c.rolls) do entry.rolls[n] = { roll = roll.roll, kind = roll.kind, tier = roll.tier } end
    table.insert(it.hist, entry)
    if #it.hist > 100 then table.remove(it.hist, 1) end
    r.items[id] = it
end

-- Does a loot roll on this item move Luck MMR?
--   * Bind-on-Equip worth at least ns.settings.mmrBoeMin (default 20g) at the AH;
--     with no AH price, BoE blues and purples count.
--   * Endgame gear (needs level max-5 or higher) that's an upgrade for one of your specs.
-- Returns counts, reason ("boe" | "upgrade" | why not).
function R:MMRItem(link)
    if not link then return false, "no item" end
    local id = itemKey(link)
    local ok, _, _, quality, _, reqLevel, _, _, _, _, _, _, _, _, bindType = pcall(C_Item.GetItemInfo, link)
    if not ok or not quality then return false, "item not loaded" end
    if bindType == 2 then -- Bind on Equip
        local price = id and ns:AHPrice(id)
        local min = ns.settings.mmrBoeMin or 200000
        if price then
            if price >= min then return true, "boe" end
        elseif quality >= 3 then
            return true, "boe"
        end
    end
    -- gear that's an upgrade for one of your specs, at any level (leveling or endgame)
    if ns.Gear then
        local okC, res = pcall(ns.Gear.Compare, ns.Gear, link)
        if okC and res and ns.Gear:BestUpgrade(res) then return true, "upgrade" end
    end
    return false, bindType == 2 and "BoE under the value limit, not an upgrade" or "not an upgrade or valuable BoE"
end

-- Items already counted from the loot history (by item ID), so the chat copy is skipped.
local handled = {}
local function applyContest(link, c, winnerName)
    local okM, counts, why = pcall(R.MMRItem, R, link)
    counts = okM and counts or false
    if ns.settings.luckDebug then ns:Print("|cff888888[luck] MMR " .. (counts and "counts" or "unchanged") .. " (" .. tostring(why) .. ")|r", link) end
    for name, r in pairs(c.rolls) do
        addRoll(name, r.roll, 1, 100, counts)
        for _, scope in ipairs(allScopes()) do
            local bk = statsFor(scope, name).byKind[r.kind]
            bk.rolls = bk.rolls + 1
            bk.sumU = bk.sumU + (r.roll - 1) / 99
        end
    end
    local top = 0
    for _, r in pairs(c.rolls) do if r.tier > top then top = r.tier end end
    local field = {}
    for name, r in pairs(c.rolls) do if r.tier == top then table.insert(field, { name = name, roll = r.roll }) end end
    if #field == 0 then return end
    -- winner: from the "won" message, else highest roll in the top tier
    local winner = winnerName and normName(winnerName)
    local winRoll
    if not winner or not c.rolls[winner] then
        table.sort(field, function(a, b) return a.roll > b.roll end)
        winner = field[1].name
    end
    winRoll = c.rolls[winner] and c.rolls[winner].roll
    local k = #field
    pcall(recordItem, link, c, winner)
    if k > 1 and R.OnContestEvent then
        for _, f in ipairs(field) do
            pcall(R.OnContestEvent, R, f.name, f.name == winner, 1 / k, c.rolls[f.name].kind)
        end
    end
    for _, scope in ipairs(allScopes()) do
        -- rolled in a lower tier (e.g. Greed while someone Needed): couldn't win, not luck
        for name, roll in pairs(c.rolls) do
            if roll.tier < top then statsFor(scope, name).outranked = statsFor(scope, name).outranked + 1 end
        end
        if k == 1 then
            -- only roller in the top tier: an uncontested win, not a contest
            local s = statsFor(scope, field[1].name)
            local kind = c.rolls[field[1].name].kind
            s.uncontested = s.uncontested + 1
            s.byKind[kind].uncontested = s.byKind[kind].uncontested + 1
        else
            for _, f in ipairs(field) do
                local s = statsFor(scope, f.name)
                local bk = s.byKind[c.rolls[f.name].kind]
                local p = 1 / k
                s.contests = s.contests + 1
                s.expWins = s.expWins + p
                s.varWins = s.varWins + p * (1 - p)
                bk.contests = bk.contests + 1
                bk.expWins = bk.expWins + p
                bk.varWins = (bk.varWins or 0) + p * (1 - p)
                local d = counts and 24 * (((f.name == winner) and 1 or 0) - p) or 0
                if counts and scope ~= R:Scope("dungeon") then bumpMMR(s, d) end
                if scope == R:Scope("lifetime") and f.name == UnitName("player") then
                    if counts then bumpAccount(d, "contests", f.name == winner)
                    else local a = R:MyAccount(); a.contests = (a.contests or 0) + 1; if f.name == winner then a.wins = (a.wins or 0) + 1 end end
                end
                if f.name == winner then
                    s.wins = s.wins + 1
                    bk.wins = bk.wins + 1
                    s.winRollSum = s.winRollSum + (f.roll or 0)
                elseif winRoll and f.roll and winRoll - f.roll <= 3 then
                    s.nearMiss = s.nearMiss + 1
                end
            end
        end
    end
    R:Changed()
end

-- Chat path: wait a moment so the loot history (more complete) can claim the drop first.
local function finalize(link, winnerName)
    local c = contests[link]
    if not c then return end
    contests[link] = nil
    C_Timer.After(3, function()
        local id = itemKey(link) or link
        if handled[id] and GetTime() - handled[id] < 30 then return end
        if ns.settings.luckDebug then ns:Print("|cff888888[luck] counted from chat|r", link, winnerName or "?") end
        applyContest(link, c, winnerName)
    end)
end

local function addLootRoll(kind, roll, link, name)
    name = normName(name)
    if not name or not roll or not link then return end
    local c = contests[link]
    if not c then
        c = { rolls = {}, t = GetTime() }
        contests[link] = c
        if R:IsWatched(link) and ns.settings.watchAlerts and ns.Streaks then
            local id = itemKey(link)
            local icon = id and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or nil
            ns.Streaks:Notify("Tracked item dropped!", link .. " is up for rolls", { 1.0, 0.78, 0.30 }, icon, "lucky")
        end
        -- safety net: close the contest if no "won" message ever arrives
        C_Timer.After(120, function() if contests[link] == c then finalize(link) end end)
    end
    local k = (kind == "need") and "need" or "greed" -- disenchant / transmog count as greed
    c.rolls[name] = { roll = roll, tier = TIER[kind] or 2, kind = k }
    if ns.settings.luckDebug then ns:Print("|cff888888[luck] roll|r", name, kind, roll, link) end
end

---------------------------------------------------------------------------
-- Chat parsing (built from the client's own format strings)
---------------------------------------------------------------------------
local function toPattern(fmt)
    if type(fmt) ~= "string" then return nil end
    local out, i, n = {}, 1, #fmt
    while i <= n do
        local ch = fmt:sub(i, i)
        if ch == "%" then
            local _, b, conv = fmt:find("^%%%d+%$([sd])", i)    -- positional %1$s / %2$d
            if not b then _, b, conv = fmt:find("^%%([sd])", i) end
            if b then
                out[#out + 1] = (conv == "d") and "(%d+)" or "(.+)"
                i = b + 1
            else
                out[#out + 1] = "%%"; i = i + (fmt:sub(i + 1, i + 1) == "%" and 2 or 1)
            end
        else
            out[#out + 1] = ch:match("[%(%)%.%+%-%*%?%[%]%^%$]") and ("%" .. ch) or ch
            i = i + 1
        end
    end
    return "^" .. table.concat(out) .. "$"
end

local P = {}
local KINDS = { NEED = "need", GREED = "greed", DE = "de", TRANSMOG = "greed" }
local function buildPatterns()
    P.roll = toPattern(RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)")
    P.rolled = {}
    for G, kind in pairs(KINDS) do
        local fmt = _G["LOOT_ROLL_ROLLED_" .. G]
        if not fmt then
            fmt = ({ NEED = "Need Roll - %d for %s by %s", GREED = "Greed Roll - %d for %s by %s",
                DE = "Disenchant Roll - %d for %s by %s" })[G]
        end
        if fmt then table.insert(P.rolled, { toPattern(fmt), kind }) end
    end
    -- "no spam" win lines carry the winner's roll: "You won: [item] (Greed - 87)"
    P.wonRoll = {}
    for G, kind in pairs(KINDS) do
        for _, base in ipairs({ "LOOT_ROLL_YOU_WON_NO_SPAM_", "LOOT_ROLL_WON_NO_SPAM_" }) do
            local fmt = _G[base .. G]
            if fmt then table.insert(P.wonRoll, { toPattern(fmt), kind, base:find("YOU") and true or false }) end
        end
    end
    P.won = toPattern(LOOT_ROLL_WON or "%s won: %s")
    P.youWon = toPattern(LOOT_ROLL_YOU_WON or "You won: %s")
    -- who got what (loot value per player): multiple-item forms first
    P.got = {}
    for _, e in ipairs({
        { LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.", true },
        { LOOT_ITEM_SELF or "You receive loot: %s.", true },
        { LOOT_ITEM_MULTIPLE or "%s receives loot: %sx%d.", false },
        { LOOT_ITEM or "%s receives loot: %s.", false },
    }) do
        local pat = toPattern(e[1])
        if pat then table.insert(P.got, { pat, e[2] }) end
    end
end
R.ToPattern = toPattern

-- Sort captures by what they look like (format arg order differs between clients).
local function classify(...)
    local roll, link, name
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if v == nil then -- fewer captures than slots
        elseif v:match("^%d+$") then roll = tonumber(v)
        elseif v:find("|H", 1, true) then link = v
        else name = v end
    end
    return roll, link, name
end

local function readable(msg)
    if type(msg) ~= "string" then return false end
    if issecretvalue and issecretvalue(msg) then return false end -- hidden in combat on some clients
    return true
end

function R:OnSystem(msg)
    if not readable(msg) or not P.roll then return end
    local name, roll, lo, hi = msg:match(P.roll)
    if name then
        addRoll(name, tonumber(roll), tonumber(lo), tonumber(hi))
        R:Changed()
    end
end

local function tailKind(word)
    if not word then return "greed" end
    if word == NEED or word:lower() == "need" then return "need" end
    return "greed"
end

-- Value of one looted item: the higher of its vendor price and its AH value (after cut).
-- Second return: vendor value alone.
function R:ItemValue(link, qty)
    local id = link and tonumber(link:match("item:(%d+)"))
    if not id or not ns.Drops then return nil end
    local ah, vendor, it = ns.Drops:Values(id)
    if not (it and (it.live or (ns.DropData and ns.DropData.item[id]))) and not ah then return nil end -- not loaded yet
    return math.max(ah or 0, vendor or 0) * (qty or 1), (vendor or 0) * (qty or 1)
end

local function addLootValue(name, link, qty, tries)
    local v, vv = R:ItemValue(link, qty)
    if not v then
        if (tries or 0) < 3 and C_Timer then C_Timer.After(1, function() addLootValue(name, link, qty, (tries or 0) + 1) end) end
        return
    end
    for _, scope in ipairs(allScopes()) do
        local st = statsFor(scope, name)
        st.lootValue = (st.lootValue or 0) + v
        st.lootVendor = (st.lootVendor or 0) + (vv or 0)
        st.lootItems = (st.lootItems or 0) + (qty or 1)
        remember(st, name)
    end
    -- loot history per player (all characters): when, how many runs together, best items
    local lt = R:Scope("lifetime")[name]
    if lt then
        local now = time()
        lt.lootFirst = lt.lootFirst or now
        lt.lootLast = now
        local run = db().dungeon and db().dungeon.started or 0
        if lt.lootRun ~= run then lt.lootRun = run; lt.lootRuns = (lt.lootRuns or 0) + 1 end
        lt.best = lt.best or {}
        local b = lt.best
        if #b < 5 or v > (b[#b].v or 0) then
            b[#b + 1] = { l = link, v = v, n = qty or 1, t = now }
            table.sort(b, function(x, y) return x.v > y.v end)
            for i = #b, 6, -1 do b[i] = nil end
        end
    end
    R:Changed()
end
R.AddLootValue = addLootValue

-- "X receives loot: [item]x2." -> loot value for X. Returns true when the line was one.
function R:OnReceived(msg)
    if not P.got then return false end
    for _, pk in ipairs(P.got) do
        local a, b, c = msg:match(pk[1])
        if a then
            local who, link, qty
            if pk[2] then link, qty = a, b else who, link, qty = a, b, c end
            if pk[2] then who = UnitName("player") end
            -- format argument order can differ: the link is whichever capture has |H
            if who and who:find("|H", 1, true) then who, link = link, who end
            if not (link and link:find("|Hitem:", 1, true)) then return false end
            who = normName(who and who:gsub("%s*%+.*$", ""))
            if who then addLootValue(who, link, tonumber(qty) or 1) end
            return true
        end
    end
    return false
end

function R:OnLoot(msg)
    if not readable(msg) or not P.rolled then return end
    if ns.settings.luckLootValue ~= false and R:OnReceived(msg) then return true end
    for _, pk in ipairs(P.rolled) do
        local a, b, c = msg:match(pk[1])
        if a then
            local roll, link, name = classify(a, b, c)
            -- strip things like " + Role Bonus" some clients append to the name
            name = name and name:gsub("%s*%+.*$", "")
            addLootRoll(pk[2], roll, link, name)
            return true
        end
    end
    for _, pk in ipairs(P.wonRoll) do
        local a, b, c = msg:match(pk[1])
        if a then
            local roll, link, name = classify(a, b, c)
            if pk[3] then name = UnitName("player") end
            if link and name then
                if roll then addLootRoll(pk[2], roll, link, name) end
                finalize(link, name)
                return true
            end
        end
    end
    -- unknown wording: peel a trailing "(Kind - 87)" off the win line and retry
    local core, kindWord, tailRoll = msg, nil, nil
    local pre, k2, r2 = msg:match("^(.-)%s*|c%x%x%x%x%x%x%x%x%((.-) %- (%d+)%)|r%s*$")
    if not pre then pre, k2, r2 = msg:match("^(.-)%s*%((.-) %- (%d+)%)%s*$") end
    if pre then core, kindWord, tailRoll = pre, k2, tonumber(r2) end
    local link = P.youWon and core:match(P.youWon)
    local who = UnitName("player")
    if not link and P.won then
        local x, y = core:match(P.won)
        if x and y then
            if x:find("|H", 1, true) then link, who = x, y else who, link = x, y end
        end
    end
    if link then
        if tailRoll then addLootRoll(tailKind(kindWord), tailRoll, link, who) end
        finalize(link, who)
        return true
    end
    if ns.settings.luckDebug and (msg:find("won", 1, true) or msg:find("Roll", 1, true)) then
        ns:Print("|cff888888[luck] unmatched loot line:|r", (msg:gsub("|", "||")))
    end
end

---------------------------------------------------------------------------
-- Loot history (modern client): every roll for every drop, even when the chat
-- only shows the winner. Counted once per drop; the chat copy is skipped.
---------------------------------------------------------------------------
local STATE_KIND = { [0] = "need", [1] = "need", [2] = "greed", [3] = "greed" } -- 4 no roll, 5 pass
local function stateKind(state)
    local E = Enum and Enum.EncounterLootDropRollState
    if E then
        if state == E.NeedMainSpec or state == E.NeedOffSpec then return "need" end
        if state == E.Greed or state == E.Transmog then return "greed" end
        if state == E.Pass or state == E.NoRoll then return nil end
    end
    return STATE_KIND[state]
end

function R:OnHistoryDrop(encounterID, lootListID)
    if not (C_LootHistory and C_LootHistory.GetSortedInfoForDrop) then return end
    local ok, info = pcall(C_LootHistory.GetSortedInfoForDrop, encounterID, lootListID)
    if not ok or type(info) ~= "table" or not info.itemHyperlink then return end
    local link = info.itemHyperlink
    if issecretvalue and issecretvalue(link) then return end
    local key = ("%s:%s:%s"):format(tostring(encounterID), tostring(lootListID), tostring(info.startTime or link))
    local seen = db()
    seen.histSeen = seen.histSeen or {}
    if seen.histSeen[key] then return end
    local winner = info.winner and info.winner.playerName
    if not winner and not info.allPassed then
        -- still rolling: just the tracked-item alert, once
        if not contests["hist:" .. key] then
            contests["hist:" .. key] = { rolls = {}, t = GetTime() }
            if R:IsWatched(link) and ns.settings.watchAlerts and ns.Streaks then
                local id = itemKey(link)
                local icon = id and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or nil
                ns.Streaks:Notify("Tracked item dropped!", link .. " is up for rolls", { 1.0, 0.78, 0.30 }, icon, "lucky")
            end
        end
        return
    end
    seen.histSeen[key] = time()
    contests["hist:" .. key] = nil
    local c = { rolls = {}, t = GetTime() }
    for _, ri in ipairs(info.rollInfos or {}) do
        local kind = stateKind(ri.state)
        local name = ri.isSelf and UnitName("player") or normName(ri.playerName)
        if kind and ri.roll and name then
            c.rolls[name] = { roll = ri.roll, tier = TIER[kind], kind = kind }
            if ri.playerClass then
                for _, scope in ipairs(allScopes()) do statsFor(scope, name).class = statsFor(scope, name).class or ri.playerClass end
            end
        end
    end
    local id = itemKey(link) or link
    handled[id] = GetTime()
    -- drop any half-built chat contest for the same item
    for l in pairs(contests) do if (itemKey(l) or l) == id then contests[l] = nil end end
    if not next(c.rolls) then return end
    if info.winner and info.winner.isSelf then winner = UnitName("player") end
    if ns.settings.luckDebug then ns:Print("|cff888888[luck] counted from loot history|r", link, winner or "?") end
    applyContest(link, c, winner)
end

ns:On("LOOT_HISTORY_UPDATE_DROP", function(enc, list) if ns.settings.rolls then R:OnHistoryDrop(enc, list) end end)
ns:On("LOOT_HISTORY_UPDATE_ENCOUNTER", function(enc)
    if not ns.settings.rolls or not (C_LootHistory and C_LootHistory.GetSortedDropsForEncounter) then return end
    local ok, drops = pcall(C_LootHistory.GetSortedDropsForEncounter, enc)
    if ok and type(drops) == "table" then
        for _, d in ipairs(drops) do if d.lootListID then R:OnHistoryDrop(enc, d.lootListID) end end
    end
end)
-- forget history keys after 3 days
ns:WhenReady(function()
    local h = db().histSeen
    if h then for k, t in pairs(h) do if time() - t > 259200 then h[k] = nil end end end
end)

ns:On("CHAT_MSG_SYSTEM", function(msg) if ns.settings.rolls then R:OnSystem(msg) end end)
ns:On("CHAT_MSG_LOOT", function(msg) if ns.settings.rolls then R:OnLoot(msg) end end)

---------------------------------------------------------------------------
-- Dungeon scope follows the instance you're in
---------------------------------------------------------------------------
local function checkInstance()
    if not GetInstanceInfo then return end
    local name, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
    if instanceType ~= "party" and instanceType ~= "raid" then return end
    local d = db().dungeon
    if d.id ~= instanceID then R:ResetDungeon(name, instanceID) end
end
ns:On("PLAYER_ENTERING_WORLD", function(isLogin)
    if isLogin then
        local d = db().dungeon
        local away = d.logout or d.last
        if away and time() - away > R.SESSION_IDLE and next(d.players) then R:ResetDungeon(nil, nil) end
        d.logout = nil
    end
    C_Timer.After(1, checkInstance)
end)
ns:On("PLAYER_LOGOUT", function() if ns.db then db().dungeon.logout = time() end end)
ns:On("ZONE_CHANGED_NEW_AREA", function() C_Timer.After(1, checkInstance) end)

ns:WhenReady(function()
    buildPatterns()
    db()
end)

---------------------------------------------------------------------------
-- Item tracking: search, watch list, per-item rows
---------------------------------------------------------------------------
local function lower(s) return s and s:lower() or "" end

-- Items seen in loot rolls whose name contains `text`, most-dropped first.
function R:ItemSuggestions(text, limit)
    local out, t = {}, lower(text)
    for id, it in pairs(db().items or {}) do
        if t == "" or lower(it.name):find(t, 1, true) then table.insert(out, { id = id, name = it.name, drops = it.drops, link = it.link }) end
    end
    table.sort(out, function(a, b) if a.drops ~= b.drops then return a.drops > b.drops end return a.name < b.name end)
    while #out > (limit or 6) do table.remove(out) end
    return out
end

-- Find an item record by id or by (case-insensitive) name.
function R:FindItem(sel)
    if not sel then return nil end
    local items = db().items or {}
    if sel.id and items[sel.id] then return sel.id, items[sel.id] end
    for id, it in pairs(items) do if lower(it.name) == lower(sel.name) then return id, it end end
end

function R:Watchlist()
    local r = db()
    r.watch = r.watch or {}
    return r.watch
end

function R:IsWatched(linkOrName)
    local w = R:Watchlist()
    local id, name = itemKey(linkOrName)
    name = name or linkOrName
    if id and w["id:" .. id] then return true end
    return w[lower(name)] ~= nil
end

function R:ToggleWatch(sel)
    local w = R:Watchlist()
    local key = sel.id and ("id:" .. sel.id) or lower(sel.name)
    local nameKey = lower(sel.name)
    if w[key] or w[nameKey] then w[key], w[nameKey] = nil, nil; return false end
    w[key] = sel.name
    w[nameKey] = sel.name
    return true
end

-- Per-player rows for one item, filtered by scope and (optionally) group.
function R:ItemRows(sel, scopeName, onlyNames)
    local id, it = R:FindItem(sel)
    local summary = { drops = 0, name = sel and sel.name, link = it and it.link, id = id }
    if not it then return {}, summary end
    local d = db().dungeon
    local me = UnitName("player")
    local players = {}
    for _, e in ipairs(it.hist) do
        local inScope = (scopeName == "lifetime")
            or (scopeName == "character" and e.char == me)
            or (scopeName == "dungeon" and e.inst == d.id and e.t >= (d.started or 0))
        if inScope then
            summary.drops = summary.drops + 1
            local top, k = 0, 0
            for _, rr in pairs(e.rolls) do if rr.tier > top then top = rr.tier end end
            for _, rr in pairs(e.rolls) do if rr.tier == top then k = k + 1 end end
            for n, rr in pairs(e.rolls) do
                local p = players[n] or { name = n, rolls = 0, best = 0, sum = 0, wins = 0, contests = 0, fair = 0, history = {} }
                p.rolls = p.rolls + 1
                p.sum = p.sum + rr.roll
                if rr.roll > p.best then p.best = rr.roll end
                if rr.tier == top and k > 1 then
                    p.contests = p.contests + 1
                    p.fair = p.fair + 1 / k
                end
                if e.winner == n then p.wins = p.wins + 1 end
                table.insert(p.history, { roll = rr.roll, kind = rr.kind, won = e.winner == n, t = e.t, where = e.instName })
                players[n] = p
            end
        end
    end
    local rows = {}
    for n, p in pairs(players) do
        if not onlyNames or R:GroupUnit(onlyNames, n) then
            local s = R:Scope("lifetime")[n]
            p.stats = { class = s and s.class }
            p.avg = p.sum / p.rolls
            table.insert(rows, p)
        end
    end
    table.sort(rows, function(a, b)
        if a.wins ~= b.wins then return a.wins > b.wins end
        if a.best ~= b.best then return a.best > b.best end
        return a.name < b.name
    end)
    local mine = players[me]
    summary.mine = mine
    return rows, summary
end

---------------------------------------------------------------------------
-- Change notifications (UI listens)
---------------------------------------------------------------------------
function R:Changed()
    db().dungeon.last = time()
    if ns.History then ns.History:RollsChanged() end
    ns:Debounce("rollsUI", 0.2, function()
        if R.OnChanged then R:OnChanged() end
    end)
end

-- Rows for a scope, sorted unluckiest first for the chosen metric.
-- Names of everyone in your current party/raid (you included), or nil when solo.
-- Name forms seen for one player: "Bob", "Bob Stalagg" (Forever first+last names),
-- "Bob-Realm". Every form maps back to the same unit so lookups match whichever
-- form chat, loot history or the party frames happen to use.
-- Group lookup table: alias -> unit, plus .units = { unit = displayName }; nil when solo.
function R:GroupNames()
    if not (IsInGroup and IsInGroup()) then return nil end
    local set = { units = {} }
    local function addUnit(u)
        set.units[u] = R:UnitKey(u) or ns.Open(UnitName(u))
        for n in pairs(aliases(u)) do if not set[n] then set[n] = u end end
    end
    addUnit("player")
    local raid = IsInRaid and IsInRaid()
    local n = GetNumGroupMembers and GetNumGroupMembers() or 5
    for i = 1, raid and n or 4 do
        local u = (raid and "raid" or "party") .. i
        if UnitExists(u) and not (raid and UnitIsUnit and UnitIsUnit(u, "player")) then addUnit(u) end
    end
    return set
end

-- Your group, or just you when solo (the simple meter's "current group").
function R:GroupOrSelf()
    local g = R:GroupNames()
    if g then return g end
    local set = { units = { player = R:UnitKey("player") or UnitName("player") } }
    for n in pairs(aliases("player")) do set[n] = "player" end
    return set
end

-- Which group unit (if any) a recorded name belongs to.
function R:GroupUnit(set, name)
    if not set or not name then return nil end
    return set[name] or set[firstToken(name)]
end

function R:Rows(scopeName, metric, onlyNames)
    local rows = {}
    for name, s in pairs(R:Scope(scopeName)) do
        local sum = R:Summary(s)
        if (sum.n > 0 or sum.contests > 0 or (sum.lootValue or 0) > 0) and (not onlyNames or R:GroupUnit(onlyNames, name)) then
            sum.name, sum.stats = name, s
            table.insert(rows, sum)
        end
    end
    -- group view: everyone in the group gets a row, even before their first roll
    if onlyNames then
        local have = {}
        for _, row in ipairs(rows) do local u = R:GroupUnit(onlyNames, row.name); if u then have[u] = true end end
        for unit, name in pairs(onlyNames.units or {}) do
            if not have[unit] then
                local s = ensure(newStats())
                if type(unit) == "string" and UnitClass then s.class = select(2, UnitClass(unit)) end
                local sum = R:Summary(s)
                sum.name, sum.stats, sum.empty = name, s, true
                table.insert(rows, sum)
            end
        end
    end
    local key = ({
        luck = function(r) return r.rated and r.rollP or 0.5 end,
        loot = function(r) return r.lootP or 0.5 end,
        avg = function(r) return r.avg100 or 50.5 end,
        need = function(r) return -(r.needShare or -1) end, -- neediest first
        vsgroup = function(r) return r.overallP and -r.overallP or 1 end, -- luckiest first; unrated last
        mmr = function(r) return -((ns.MMR and ns.MMR:Get(r.name)) or R.MMR_START) end,
        -- win rates: highest first, like a damage meter; no contests sink to the bottom
        winall = function(r) return r.winAll and -r.winAll.rate or 1 end,
        winneed = function(r) return r.winNeed and -r.winNeed.rate or 1 end,
        wingreed = function(r) return r.winGreed and -r.winGreed.rate or 1 end,
        count = function(r) return -(r.n or 0) end,
        value = function(r) return -(r.lootValue or 0) end,    -- most loot value first
        vendor = function(r) return -(r.lootValue or 0) end,   -- (lootValue is the vendor total here)
    })[metric or "luck"]
    -- vendor view: the rows carry the vendor total as their loot value
    if metric == "vendor" then for _, r in ipairs(rows) do r.lootValue = r.lootVendor or 0 end end
    table.sort(rows, function(a, b)
        if (a.empty or false) ~= (b.empty or false) then return not a.empty end
        local x, y = key(a), key(b)
        if x ~= y then return x < y end
        return a.name < b.name
    end)
    return rows
end
