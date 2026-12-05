# Friends + Battle.net friends
import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
C_AddOns = { IsAddOnLoaded = function() return false end }
function FrameClass:HasFocus() return false end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
SENT = {}
C_ChatInfo = { SendAddonMessage = function(p, t, ch, to) table.insert(SENT, { p = p, t = t, ch = ch, to = to }) return 0 end,
  RegisterAddonMessagePrefix = function() end, InChatMessagingLockdown = function() return LOCK end }
Enum = Enum or {}; Enum.SendAddonMessageResult = { Success = 0, AddonMessageThrottle = 3 }
GUILD, INGROUP, INST, LOCK = true, true, false, false
function IsInGuild() return GUILD end
function IsInGroup() return INGROUP end
function IsInRaid() return false end
function IsInInstance() return INST end
function GetInstanceInfo() return "", "none" end
function UnitName(u) if u == "player" then return "Chris" end end
function UnitExists() return false end
function UnitFactionGroup() return "Alliance" end
function GetRealmName() return "Normal" end
GUILDIES = { Ana = true }
C_GuildInfo = { MemberExistsByName = function(n) return GUILDIES[(n:gsub("%-.*$", ""))] or false end }
function date() return "Dec 01, 2026" end
NOW = 1796000000
time = function() return NOW end
TICKS = {}
C_Timer.NewTicker = function(d, fn) local t = { fn = fn, Cancel = function(self) self.dead = true end }; table.insert(TICKS, t); return t end
function PUMP(n) for i = 1, n do for _, t in ipairs(TICKS) do if not t.dead then t.fn() end end end end
-- Auctionator stub
AH = { [2589] = { 150, 0 }, [2592] = { 400, 0 }, [10940] = { 900, 5 }, [774] = { 3000, 20 } }
Auctionator = { API = { v1 = {
  GetAuctionPriceByItemID = function(_, id) return AH[id] and AH[id][1] end,
  GetAuctionAgeByItemID = function(_, id) return AH[id] and AH[id][2] end,
  RegisterForDBUpdate = function(_, fn) DBCB = fn end } } }
''')
toc = open('/home/claude/WoWForDummies/Forgewise.toc').read().splitlines()
files = [l.strip()[:-4] for l in toc if l.strip().endswith('.lua')]
ns = L.table()
for f in files:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
L.execute(r"""
FRIENDS = { { name = "Fred", connected = true }, { name = "Offy", connected = false } }
C_FriendList = { GetNumFriends = function() return #FRIENDS end, GetFriendInfoByIndex = function(i) return FRIENDS[i] end }
WOW_PROJECT_ID = 2; BNET_CLIENT_WOW = "WoW"
BN = {
  { { isOnline = true, clientProgram = "WoW", wowProjectID = 2, realmName = "Normal", factionName = "Alliance", characterName = "Bea" } },
  { { isOnline = true, clientProgram = "WoW", wowProjectID = 2, realmName = "PvP", factionName = "Alliance", characterName = "Pvpguy" } },
  { { isOnline = true, clientProgram = "WoW", wowProjectID = 2, realmName = "Normal", factionName = "Horde", characterName = "Hordey" } },
  { { isOnline = true, clientProgram = "WoW", wowProjectID = 1, realmName = "Normal", factionName = "Alliance", characterName = "Retaily" } },
  { { isOnline = true, clientProgram = "App" } },
}
function BNGetNumFriends() return #BN end
C_BattleNet = { GetFriendNumGameAccounts = function(i) return #BN[i] end, GetFriendGameAccountInfo = function(i, j) return BN[i][j] end }
function GetTime() return NOW end
""")
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  LATER = {}
  C_Timer.After = function(d, fn) table.insert(LATER, { d = d, fn = fn }) end
  local function RUNLATER() local l = LATER; LATER = {}; for _, e in ipairs(l) do e.fn() end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  ns.Print = function() end
  local P, PS = ns.Peers, ns.PriceShare
  check("friend setting on by default", ns.settings.friendsShare == true)
  local f = P:Friends(true)
  check("online character friend included, offline not", f.Fred == "friend" and not f.Offy)
  check("Battle.net friends never included", not f.Bea and not f.Pvpguy and not f.Hordey and not f.Retaily)
  table.insert(FRIENDS, { name = "Faye Hexwhisper", connected = true })
  table.insert(FRIENDS, { name = "Bea", connected = true })
  f = P:Friends(true)
  check("first + last names work (Forever names have a space)", f["Faye Hexwhisper"] == "friend" and f.Bea == "friend")
  P:Receive("H1:" .. ns.version, "WHISPER", "Faye Hexwhisper")
  check("hello from a two-word name recorded", ns.db.peers["Faye Hexwhisper"] ~= nil)
  -- login hello whispers
  SENT = {}
  RUNLATER()  -- runs the 30s guild hello and 40s friend hello
  PUMP(10)
  local wh = {}
  for _, m in ipairs(SENT) do if m.p == "WFDV" and m.ch == "WHISPER" then wh[m.to] = m.t end end
  check("hello whispered to Fred", wh.Fred and wh.Fred:sub(1,2) == "H1")
  check("nobody else whispered", not wh.Pvpguy and not wh.Hordey and not wh.Offy)
  -- not repeated within 30 min
  SENT = {}
  check("no repeat hello within 30 min", P:HelloFriends() == 0)
  -- friend answers -> recorded as friend, live; we don't hello back (already helloed)
  SENT = {}
  P:Receive("H1:" .. ns.version, "WHISPER", "Fred")
  PUMP(3)
  check("friend recorded", ns.db.peers.Fred and ns.db.peers.Fred.chat == "FRIEND")
  local pp = 0
  for _, m in ipairs(SENT) do if m.p == "WFDV" then pp = pp + 1 end end
  check("no ping-pong", pp == 0)
  P:Receive("H1:" .. ns.version, "WHISPER", "Bea-Normal")
  check("second friend recorded", ns.db.peers.Bea and ns.db.peers.Bea.chat == "FRIEND")
  -- strangers can't whisper in
  P:Receive("H1:9.9.9", "WHISPER", "Stranger")
  check("non-friend whispers ignored", not ns.db.peers.Stranger)
  -- live friends become price-share targets
  local t = {}
  for _, w in ipairs(P:FriendTargets()) do t[w] = true end
  check("live friends are share targets", t["W:Fred"] and t["W:Bea"])
  -- new friend peer gets today's prices once
  ns.char.professions = { Tailoring = { recipes = { [1] = { output = 2580, reagents = { { id = 2589 }, { id = 2592 } } } } } }
  SENT = {}
  RUNLATER(); PUMP(5)
  local gotP = {}
  for _, m in ipairs(SENT) do if m.p == "WFDAH" and m.ch == "WHISPER" and m.t:sub(1,1) == "P" then gotP[m.to] = true end end
  check("friends sent today's prices on discovery", gotP.Fred and gotP.Bea)
  -- ShareFresh includes friend whispers alongside guild
  SENT = {}
  PS:ShareFresh(); PUMP(10)
  local ch = {}
  for _, m in ipairs(SENT) do if m.p == "WFDAH" then ch[m.ch == "WHISPER" and ("W:" .. m.to) or m.ch] = true end end
  check("scan shares to guild, party and friends", ch.GUILD and ch.PARTY and ch["W:Fred"] and ch["W:Bea"])
  -- prices whispered by a friend are accepted, by a stranger not
  local today = math.floor(NOW / 86400)
  PS:Receive(PS:Encode({ { 4444, 100 } }, today)[1], "WHISPER", "Fred")
  PS:Receive(PS:Encode({ { 4444, 110 } }, today)[1], "WHISPER", "Bea")
  check("friend prices count", PS:Get(4444) ~= nil)
  PS:Receive(PS:Encode({ { 5555, 100 } }, today)[1], "WHISPER", "Stranger")
  PS:Receive(PS:Encode({ { 5555, 100 } }, today)[1], "WHISPER", "Stranger2")
  check("stranger prices ignored", ns.db.ahShare["Normal-Alliance"][5555] == nil)
  -- a friend's price request gets a whisper answer
  SENT = {}; LATER = {}
  PS:Receive(PS:EncodeRequest({ 2589 }), "WHISPER", "Fred")
  RUNLATER(); PUMP(30)
  local ans = false
  for _, m in ipairs(SENT) do if m.p == "WFDAH" and m.ch == "WHISPER" and m.to == "Fred" and m.t:sub(1,1) == "P" then ans = true end end
  check("friend's request answered by whisper", ans)
  -- friend goes offline: no longer a target
  FRIENDS[1].connected = false
  NOW = NOW + 10
  local still = false
  for _, w in ipairs(P:FriendTargets()) do if w == "W:Fred" then still = true end end
  check("offline friend dropped", not still)
  -- friend logs off after a message was queued: it's dropped, never sent
  FRIENDS[1].connected = true; NOW = NOW + 10
  SENT = {}
  PS:ShareFresh()
  FRIENDS[1].connected = false
  PUMP(10)
  local toFred = false
  for _, m in ipairs(SENT) do if m.to == "Fred" then toFred = true end end
  check("queued whisper to a friend who logged off is dropped", not toFred)
  FRIENDS[1].connected = true; NOW = NOW + 10
  -- toggles
  ns.settings.friendsShare = false
  check("friends off: excluded", next(P:Friends(true)) == nil)
  ns.settings.friendsShare = true
  -- check-now whispers a Q to friends; friends answer Qs
  SENT = {}; NOW = NOW + 120
  P:Check(true); PUMP(10)
  local q = {}
  for _, m in ipairs(SENT) do if m.p == "WFDV" and m.ch == "WHISPER" and m.t:sub(1,2) == "Q1" then q[m.to] = true end end
  check("Check now asks friends too", q.Fred and q.Bea)
  SENT = {}
  P:Receive("Q1:" .. ns.version, "WHISPER", "Fred"); PUMP(3)
  local fa = false
  for _, m in ipairs(SENT) do if m.p == "WFDV" and m.to == "Fred" and m.t:sub(1,2) == "H1" then fa = true end end
  check("friend check answered", fa)
  -- hub list label
  ns.Hub:Open("integrations")
  local lab = false
  for _, it in ipairs(_G.WoWForDummiesHub.items) do if it.t == "text" and tostring(it.text):find("Bea") and tostring(it.text):find("friend") then lab = true end end
  check("settings shows friends", lab)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
