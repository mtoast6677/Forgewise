# Peers / version check
import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
C_AddOns = { IsAddOnLoaded = function() return false end }
function FrameClass:HasFocus() return false end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
SENT = {}
C_ChatInfo = { SendAddonMessage = function(p, t, ch) table.insert(SENT, { p = p, t = t, ch = ch }) return 0 end,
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
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  LATER = {}
  C_Timer.After = function(d, fn) table.insert(LATER, { d = d, fn = fn }) end
  local function RUNLATER() local l = LATER; LATER = {}; for _, e in ipairs(l) do e.fn() end end
  local PRINTED = {}
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local orig = ns.Print
  ns.Print = function(self, ...) table.insert(PRINTED, table.concat({...}, " ")); end
  local P = ns.Peers
  check("version set", ns.version ~= nil)
  check("on by default", ns.settings.versionCheck == true)
  check("compare", P:Compare("1.0.0","0.27.0") == 1 and P:Compare("1.0.10","1.0.9") == 1 and P:Compare("1.0","1.0.0") == 0 and P:Compare("0.9","1.0") == -1)
  -- login hello to guild
  SENT = {}
  RUNLATER()
  local hello = false
  for _, m in ipairs(SENT) do if m.p == "WFDV" and m.t == "H1:" .. ns.version and m.ch == "GUILD" then hello = true end end
  check("hello to guild after login", hello)
  -- receive hellos
  P:Receive("H1:" .. ns.version, "GUILD", "Ana-Normal")
  P:Receive("H1:0.27.0", "PARTY", "Bob-Normal")
  local s = P:Summary()
  check("counts peers by character", s.total == 2 and s.current == 1 and s.older == 1 and ns.db.peers.Ana.v == ns.version)
  check("no newer-version warning yet", #PRINTED == 0)
  P:Receive("H1:9.1.0", "GUILD", "Cid")
  check("warns once about a newer version", #PRINTED == 1 and PRINTED[1]:find("9.1.0") and PRINTED[1]:find("Cid"))
  P:Receive("H1:9.2.0", "GUILD", "Dee")
  check("...only once", #PRINTED == 1)
  local l = P:List()
  check("list sorted newest version first", l[1].name == "Dee" and l[#l].name == "Bob")
  -- own echo, whisper, junk ignored
  P:Receive("H1:9.9.9", "GUILD", "Chris-Normal")
  P:Receive("H1:9.9.9", "WHISPER", "Eve")
  P:Receive("hello", "GUILD", "Fay")
  check("ignores self, whispers, junk", not ns.db.peers.Chris and not ns.db.peers.Eve and not ns.db.peers.Fay)
  -- query -> random-delayed hello, once per minute per channel
  SENT = {}; LATER = {}
  P:Receive("Q1:1.0.0", "GUILD", "Ana")
  check("answers a check after 1-8s", #LATER == 1 and LATER[1].d >= 1 and LATER[1].d <= 8)
  RUNLATER()
  check("answer is a hello", SENT[1] and SENT[1].t == "H1:" .. ns.version and SENT[1].ch == "GUILD")
  P:Receive("Q1:1.0.0", "GUILD", "Bob")
  check("one answer per minute per channel", #LATER == 0)
  -- manual check
  NOW = NOW + 120; SENT = {}
  local ok = P:Check(true)
  local q = {}
  for _, m in ipairs(SENT) do if m.t:sub(1,2) == "Q1" then q[m.ch] = true end end
  check("check asks guild + party", ok and q.GUILD and q.PARTY)
  local ok2, why = P:Check(true)
  check("check cooldown", not ok2 and why == "cooldown")
  INST = true; NOW = NOW + 120
  local ok3, why3 = P:Check(true)
  check("blocked in instances", not ok3 and why3 == "blocked")
  INST = false
  -- forget after 30 days from list
  ns.db.peers.Old = { v = "0.1.0", seen = NOW - 40 * 86400 }
  local found = false
  for _, e in ipairs(P:List()) do if e.name == "Old" then found = true end end
  check("30-day window", not found)
  -- off
  ns.settings.versionCheck = false
  P:Receive("H1:1.0.0", "GUILD", "Gus")
  check("off: nothing recorded", not ns.db.peers.Gus and not P:Check(true))
  ns.settings.versionCheck = true
  -- hub page
  ns.Hub:Open("integrations")
  local names, btn = 0, false
  for _, it in ipairs(_G.WoWForDummiesHub.items) do
    if it.t == "text" and (tostring(it.text):find("Ana") or tostring(it.text):find("Dee")) then names = names + 1 end
    if it.t == "actions" then for _, b in ipairs(it.buttons) do if b[1] == "Check now" then btn = true end end end
  end
  check("settings lists users by name + Check now", names >= 2 and btn)
  -- slash
  PRINTED = {}
  ns.Print = orig
  local okc = pcall(ns.Slash or SlashCmdList.WOWFORDUMMIES, "peers")
  check("/wfd peers runs", okc)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
