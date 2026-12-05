-- Forgewise: who else runs the addon, and which version.
-- Tiny "hello" messages on their own prefix (WFDV), guild and group only:
--   "H1:<version>"  hello: sent once ~30s after login (guild) and on joining a group
--   "Q1:<version>"  who's there?: everyone answers with a hello after a random
--                   1-8s wait, at most once a minute per channel
-- Friends: online character friends (your friends list is always your server and
-- faction) get the same hello as a hidden whisper (at most every 30 min each).
-- Battle.net friends were tried and removed: the game doesn't report their
-- server reliably on Forever, so whispers went to people who couldn't receive them.
-- Friends who answer are "live" and also get shared prices (PriceShare).
-- Stored account-wide in ns.db.peers[name] = { v = version, seen = time, chat = "GUILD" | "FRIEND" }.
local ADDON, ns = ...
local P = {}
ns.Peers = P

local PREFIX = "WFDV"
local REPLY_EVERY, CHECK_COOLDOWN, FORGET_DAYS = 60, 60, 30
local lastReply, pending = {}, {}
local FRIEND_HELLO_EVERY, MAX_FRIENDS = 30 * 60, 20
local helloed, live = {}, {}       -- [name] = time we last whispered a hello / time they answered (this session)
P.live = live

local function enabled() return ns.settings and ns.settings.versionCheck ~= false end
local function shortName(s) return (s or ""):gsub("%-.*$", "") end

function P:DB()
    ns.db.peers = ns.db.peers or {}
    return ns.db.peers
end

-- "1.2.10" -> comparable numbers. Returns -1, 0, 1.
function P:Compare(a, b)
    local function parts(v) local t = {}; for n in tostring(v or "0"):gmatch("%d+") do t[#t + 1] = tonumber(n) end; return t end
    local x, y = parts(a), parts(b)
    for i = 1, math.max(#x, #y) do
        local p, q = x[i] or 0, y[i] or 0
        if p ~= q then return p < q and -1 or 1 end
    end
    return 0
end

local function canSend()
    if not enabled() or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return false end
    if IsInInstance and IsInInstance() then return false end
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
    return t
end

local function send(kind, chat, target)
    if not canSend() then return false end
    local ok = pcall(C_ChatInfo.SendAddonMessage, PREFIX, kind .. "1:" .. ns.version, chat, target)
    return ok
end

-- Whispers go out one a second so a long friends list can't hit WoW's addon throttle.
local wq, wticker = {}, nil
local function whisper(kind, name)
    for _, m in ipairs(wq) do if m[1] == kind and m[2] == name then return end end
    wq[#wq + 1] = { kind, name }
    if kind == "H" then helloed[name] = time() end
    if not wticker and C_Timer and C_Timer.NewTicker then
        wticker = C_Timer.NewTicker(1, function()
            if #wq == 0 then wticker:Cancel(); wticker = nil; return end
            if not canSend() then return end
            local m = table.remove(wq, 1)
            if P:Friends(true)[m[2]] then send(m[1], "WHISPER", m[2]) end -- still online? else skip (no "No player named" spam)
        end)
    end
end
P.WhisperQueue = wq

---------------------------------------------------------------------------
-- Friends who are online and in your market (same server and faction)
---------------------------------------------------------------------------
local friendCache, friendAt = {}, -100
function P:Friends(fresh)
    local now = GetTime and GetTime() or time()
    if not fresh and now - friendAt < 5 then return friendCache end
    local out = {}
    if ns.settings.friendsShare ~= false and C_FriendList and C_FriendList.GetNumFriends then
        local ok, n = pcall(C_FriendList.GetNumFriends)
        for i = 1, (ok and n or 0) do
            local ok2, info = pcall(C_FriendList.GetFriendInfoByIndex, i)
            if ok2 and info and info.connected and info.name and info.name ~= "" then out[shortName(info.name)] = "friend" end
        end
    end
    out[UnitName("player") or ""] = nil
    friendCache, friendAt = out, now
    return out
end

function P:IsFriend(name) return P:Friends()[shortName(name)] ~= nil end

-- Whisper targets ("W:<name>") for friends who answered a hello this session and are still online
function P:FriendTargets()
    local out, f = {}, P:Friends()
    if not enabled() then return out end
    local names = {}
    for name in pairs(live) do if f[name] then names[#names + 1] = name end end
    table.sort(names, function(a, b) return live[a] > live[b] end)
    for i = 1, math.min(#names, MAX_FRIENDS) do out[#out + 1] = "W:" .. names[i] end
    return out
end

function P:HelloFriends(force)
    if not enabled() then return 0 end
    local n, now = 0, time()
    for name in pairs(P:Friends(true)) do
        if force or now - (helloed[name] or 0) >= FRIEND_HELLO_EVERY then
            whisper(force and "Q" or "H", name); n = n + 1
            if force then helloed[name] = now end
        end
    end
    return n
end

function P:Hello(chats)
    for _, chat in ipairs(chats or targets()) do send("H", chat) end
end

-- Ask everyone in guild/group to say hello. Returns false + reason when it can't.
function P:Check(manual)
    if not enabled() then return false, "off" end
    local now = time()
    if manual and P.lastCheck and now - P.lastCheck < CHECK_COOLDOWN then return false, "cooldown" end
    local chats = targets()
    if #chats == 0 and not next(P:Friends(true)) then return false, "alone" end
    if not canSend() then return false, "blocked" end
    P.lastCheck = now
    for _, chat in ipairs(chats) do send("Q", chat); lastReply[chat] = now end -- asking counts as our hello
    P:HelloFriends(true)
    return true
end

local warned
function P:Receive(text, chat, sender)
    if not enabled() then return end
    if issecretvalue and (issecretvalue(text) or issecretvalue(sender)) then return end
    if chat ~= "GUILD" and chat ~= "PARTY" and chat ~= "RAID" and chat ~= "WHISPER" then return end
    local kind, v = text:match("^([HQ])1:([%w%.%-]+)$")
    if not kind then return end
    local who = shortName(sender)
    if who == "" or who == UnitName("player") then return end
    local db = P:DB()
    if chat == "WHISPER" then
        local kindOf = P:Friends()[who]
        if not kindOf then return end -- only friends may whisper us
        db[who] = { v = v, seen = time(), chat = "FRIEND" }
        local first = not live[who]
        live[who] = time()
        -- answer: always for a check, otherwise only if we haven't said hello lately (no ping-pong)
        local now = time()
        if kind == "Q" then
            if now - (lastReply["W:" .. who] or 0) >= REPLY_EVERY then lastReply["W:" .. who] = now; whisper("H", who) end
        elseif now - (helloed[who] or 0) >= FRIEND_HELLO_EVERY then
            whisper("H", who)
        end
        if first and ns.PriceShare and ns.PriceShare.OnFriendPeer then
            C_Timer.After(5, function() ns.PriceShare:OnFriendPeer(who) end)
        end
    else
        db[who] = { v = v, seen = time(), chat = chat }
    end
    if not warned and P:Compare(v, ns.version) > 0 then
        warned = true
        ns:Print(("A newer version (|cffffffff%s|r) is out: %s has it. You're on %s."):format(v, who, ns.version))
    end
    if kind == "Q" and chat ~= "WHISPER" and not pending[chat] and time() - (lastReply[chat] or 0) >= REPLY_EVERY then
        pending[chat] = true
        C_Timer.After(1 + math.random() * 7, function()
            pending[chat] = nil
            lastReply[chat] = time()
            send("H", chat)
        end)
    end
    if ns.Hub and ns.Hub.Current and ns.Hub:Current() == "integrations" then ns:Debounce("peersRender", 1, function() ns.Hub:Render() end) end
end

-- Sorted list: newest version first, then most recently seen.
function P:List(days)
    local out, cutoff = {}, time() - (days or FORGET_DAYS) * 86400
    for name, e in pairs(P:DB()) do
        if (e.seen or 0) >= cutoff then out[#out + 1] = { name = name, v = e.v, seen = e.seen, chat = e.chat } end
    end
    table.sort(out, function(a, b)
        local c = P:Compare(a.v, b.v)
        if c ~= 0 then return c > 0 end
        return (a.seen or 0) > (b.seen or 0)
    end)
    return out
end

function P:Summary()
    local list = P:List()
    local s = { total = #list, current = 0, older = 0, newer = 0, recent = 0, newest = ns.version }
    local hour = time() - 3600
    for _, e in ipairs(list) do
        local c = P:Compare(e.v, ns.version)
        if c == 0 then s.current = s.current + 1 elseif c < 0 then s.older = s.older + 1 else s.newer = s.newer + 1 end
        if P:Compare(e.v, s.newest) > 0 then s.newest = e.v end
        if (e.seen or 0) >= hour then s.recent = s.recent + 1 end
    end
    return s
end

function P:PrintList()
    local list = P:List()
    if #list == 0 then ns:Print("No other Forgewise users seen yet. Try /fw peers check."); return end
    local s = P:Summary()
    ns:Print(("%d players seen (%d in the last hour). You: %s."):format(s.total, s.recent, ns.version))
    for _, e in ipairs(list) do
        local c = P:Compare(e.v, ns.version)
        local col = c > 0 and "ff40ff40" or c < 0 and "ffff8040" or "ffffffff"
        local d = time() - (e.seen or 0)
        local ago = d < 3600 and (math.floor(d / 60) .. "m") or d < 86400 and (math.floor(d / 3600) .. "h") or (math.floor(d / 86400) .. "d")
        print(("  %s  |c%s%s|r  %s, %s ago"):format(e.name, col, e.v or "?", (e.chat or ""):lower(), ago))
    end
end

ns:OnAddon(PREFIX, function(prefix, text, chat, sender)
    if prefix == PREFIX then pcall(P.Receive, P, text, chat, sender) end
end)

ns:WhenReady(function()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
    -- forget players not seen in a month
    local cutoff = time() - FORGET_DAYS * 86400
    local db = P:DB()
    for name, e in pairs(db) do if (e.seen or 0) < cutoff or e.chat == "BNET" then db[name] = nil end end
end)

ns:On("PLAYER_ENTERING_WORLD", function(isLogin)
    if not isLogin then return end
    C_Timer.After(30, function() if IsInGuild and IsInGuild() then P:Hello({ "GUILD" }) end end)
end)

-- friends: hello ~40s after login, and when friends come online (debounced)
ns:On("PLAYER_ENTERING_WORLD", function(isLogin)
    if isLogin then C_Timer.After(40, function() P:HelloFriends() end) end
end)
local function friendsChanged()
    if ns.Debounce then ns:Debounce("wfdFriendHello", 15, function() P:HelloFriends() end) end
end
ns:On("FRIENDLIST_UPDATE", friendsChanged)

ns:On("GROUP_JOINED", function()
    C_Timer.After(5, function()
        local chat = IsInRaid and IsInRaid() and "RAID" or "PARTY"
        P:Hello({ chat })
    end)
end)
