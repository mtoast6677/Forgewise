-- Forgewise: history for charts (wealth, Luck MMR)
--
-- Daily values are account-wide so the Account view can add characters up:
--   ns.db.hist = { wealth = { [charKey] = { [day] = total } },
--                  mmr = { acct = { [day] = v }, chars = { [charKey] = { [day] = v } } } }
-- The current session's points live with the character:
--   ns.char.histSession = { start, wealth = { {t, v, a} }, mmr = { {t, c, a} } }
-- A new session starts at login (a /reload keeps it).
local _, ns = ...
local H = {}
ns.History = H

local KEEP_DAYS = 400
local MAX_POINTS = 240
local function charKey() return ns.LootLog and ns.LootLog.CharKey() or (UnitName("player") or "?") end
local function today(t) return date("%Y-%m-%d", t or time()) end
H.Today = today

local function store()
    ns.db.hist = ns.db.hist or {}
    local h = ns.db.hist
    h.wealth = h.wealth or {}
    h.mmr = h.mmr or {}
    h.mmr.acct = h.mmr.acct or {}
    h.mmr.chars = h.mmr.chars or {}
    return h
end

local function session()
    ns.char.histSession = ns.char.histSession or { start = time(), wealth = {}, mmr = {} }
    return ns.char.histSession
end

local function prune(map)
    local n = 0
    for _ in pairs(map) do n = n + 1 end
    if n <= KEEP_DAYS then return end
    local days = {}
    for d in pairs(map) do days[#days + 1] = d end
    table.sort(days)
    for i = 1, n - KEEP_DAYS do map[days[i]] = nil end
end

-- Append a session point; points less than a minute apart replace the last one.
local function push(list, point)
    local last = list[#list]
    if last and point.t - last.t < 60 then list[#list] = point else list[#list + 1] = point end
    if #list > MAX_POINTS then
        -- keep the shape: drop every other point from the older half
        local keep = {}
        local half = math.floor(#list / 2)
        for i, p in ipairs(list) do if i > half or i % 2 == 1 then keep[#keep + 1] = p end end
        for i = 1, #list do list[i] = keep[i] end
    end
end

---------------------------------------------------------------------------
-- Recording
---------------------------------------------------------------------------
function H:RecordWealth()
    if not (ns.Wealth and ns.settings.wealth ~= false and ns.db) then return end
    local ok, s, a = pcall(function() return ns.Wealth:Summary(), ns.Wealth:Account() end)
    if not ok then return end
    local h = store()
    local k = charKey()
    h.wealth[k] = h.wealth[k] or {}
    h.wealth[k][today()] = math.floor(s.total)
    prune(h.wealth[k])
    push(session().wealth, { t = time(), v = math.floor(s.total), a = math.floor(a.total) })
end

function H:RecordMMR()
    if not (ns.MMR and ns.db and ns.settings.rolls ~= false) then return end
    local me = UnitName("player")
    local c = ns.MMR:Get(me, "char")
    local a = ns.MMR:Get(me, "account")
    if not c and not a then return end
    local h = store()
    local k = charKey()
    if a then h.mmr.acct[today()] = a; prune(h.mmr.acct) end
    if c then
        h.mmr.chars[k] = h.mmr.chars[k] or {}
        h.mmr.chars[k][today()] = c
        prune(h.mmr.chars[k])
    end
    push(session().mmr, { t = time(), c = c, a = a })
end

ns:On("PLAYER_ENTERING_WORLD", function(isLogin)
    if not ns.db then return end
    if isLogin then ns.char.histSession = { start = time(), wealth = {}, mmr = {} } end
    C_Timer.After(5, function() pcall(H.RecordWealth, H); pcall(H.RecordMMR, H) end)
end)
ns:On("PLAYER_MONEY", function() if ns.db then ns:Debounce("histWealth", 5, function() pcall(H.RecordWealth, H) end) end end)
ns:On("BAG_UPDATE_DELAYED", function() if ns.db then ns:Debounce("histWealth", 5, function() pcall(H.RecordWealth, H) end) end end)
-- called from Rolls:Changed
function H:RollsChanged() ns:Debounce("histMMR", 2, function() pcall(H.RecordMMR, H) end) end

---------------------------------------------------------------------------
-- Series for charts: { { label, v, t } ... } oldest first
---------------------------------------------------------------------------
local DAY = 86400

-- Value of a day map on each of the last n days, carrying the last known value forward.
local function daily(map, n)
    local out = {}
    local now = time()
    local days = {}
    for d in pairs(map or {}) do days[#days + 1] = d end
    table.sort(days)
    if #days == 0 then return out end
    local carry = nil
    local startT = now - (n - 1) * DAY
    for _, d in ipairs(days) do if d < today(startT) then carry = map[d] end end
    for i = n - 1, 0, -1 do
        local t = now - i * DAY
        local d = today(t)
        if map[d] then carry = map[d] end
        if carry then out[#out + 1] = { label = date("%b %d", t), v = carry, t = t } end
    end
    return out
end

-- Last value of each week (ending today), last n weeks
local function weekly(map, n)
    local all = daily(map, n * 7)
    local out = {}
    for i = #all, 1, -7 do table.insert(out, 1, all[i]) end
    for _, p in ipairs(out) do p.label = "wk of " .. date("%b %d", p.t - 6 * DAY) end
    return out
end

local function sessionSeries(list, field)
    local out = {}
    for _, p in ipairs(list or {}) do
        if p[field] then out[#out + 1] = { label = date("%H:%M", p.t), v = p[field], t = p.t } end
    end
    return out
end

-- Sum several day maps (account wealth): each character carried forward on its own.
local function sumMaps(maps, n)
    local out, byDay = {}, {}
    for _, m in pairs(maps) do
        for _, p in ipairs(daily(m, n)) do
            local d = today(p.t)
            byDay[d] = byDay[d] or { t = p.t, v = 0 }
            byDay[d].v = byDay[d].v + p.v
        end
    end
    local days = {}
    for d in pairs(byDay) do days[#days + 1] = d end
    table.sort(days)
    for _, d in ipairs(days) do out[#out + 1] = { label = date("%b %d", byDay[d].t), v = byDay[d].v, t = byDay[d].t } end
    return out
end

-- range: "session" | "daily" (30 days) | "weekly" (26 weeks); scope: "char" | "account"
function H:Wealth(range, scope)
    local h = store()
    if range == "session" then return sessionSeries(session().wealth, scope == "account" and "a" or "v") end
    local n = range == "weekly" and 26 * 7 or 30
    local series
    if scope == "account" then series = sumMaps(h.wealth, n)
    else series = daily(h.wealth[charKey()], n) end
    if range == "weekly" then
        local out = {}
        for i = #series, 1, -7 do table.insert(out, 1, series[i]) end
        for _, p in ipairs(out) do p.label = "wk of " .. date("%b %d", p.t - 6 * DAY) end
        return out
    end
    return series
end

-- Returns two series: character, account (either may be empty if that rating is off)
function H:MMR(range)
    local h = store()
    if range == "session" then
        local s = session().mmr
        return sessionSeries(s, "c"), sessionSeries(s, "a")
    end
    local f = range == "weekly" and weekly or daily
    local n = range == "weekly" and 26 or 30
    return f(h.mmr.chars[charKey()], n), f(h.mmr.acct, n)
end

-- Change over the last `days` days for a series (nil if not enough data)
function H.Change(series, days)
    if #series < 2 then return nil end
    local last = series[#series]
    local cutoff = last.t - days * DAY
    local base
    for _, p in ipairs(series) do if p.t <= cutoff + 1 then base = p end end
    base = base or series[1]
    return last.v - base.v
end
