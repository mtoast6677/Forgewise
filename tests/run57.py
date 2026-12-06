# Pulling shared prices
import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
C_AddOns = { IsAddOnLoaded = function() return false end }
function FrameClass:HasFocus() return false end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
SENT = {}
C_ChatInfo = { SendAddonMessage = function(p, t, ch) if p == "WFDAH" then table.insert(SENT, { t = t, ch = ch }) end return 0 end,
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
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local PS = ns.PriceShare
  check("default pull interval 30 min", ns.settings.ahPullMinutes == 30)
  local sched = false
  for _, t in ipairs(TICKS) do if not t.dead then sched = true end end
  check("auto-pull scheduled at login", sched)
  local login60 = false
  for _, e in ipairs(LATER) do if e.d == 60 then login60 = true end end
  check("pull queued ~1 min after login", login60)
  LATER = {}
  ns.char.professions = { Tailoring = { recipes = { [1] = { output = 2580, reagents = { { id = 2589 }, { id = 2592 }, { id = 774 } } } } } }
  -- request codec
  local q = PS:EncodeRequest({ 774, 14047 })
  local ids = PS:DecodeRequest(q)
  check("request round trip", ids[1] == 774 and ids[2] == 14047 and q:sub(1,2) == "Q1")
  -- wanted: 774 is 20 days old -> asked; 2589/2592 fresh -> not
  local w = {}
  for _, id in ipairs(PS:Wanted()) do w[id] = true end
  check("asks only for missing/old prices", w[774] and not w[2589] and not w[2592])
  -- manual pull sends a Q to guild+party
  SENT = {}
  local n = PS:Pull(true)
  PUMP(3)
  local qs = {}
  for _, m in ipairs(SENT) do if m.t:sub(1,1) == "Q" then qs[m.ch] = true end end
  check("manual pull asks guild and party (" .. n .. " items)", n > 0 and qs.GUILD and qs.PARTY)
  local n2, why = PS:Pull(true)
  check("manual pull has a 1-minute cooldown", n2 == 0 and why == "cooldown")
  NOW = NOW + 61
  GUILD, INGROUP = false, false
  local n3, why3 = PS:Pull(true)
  check("alone: nothing to ask", n3 == 0 and why3 == "alone")
  GUILD, INGROUP = true, true
  -- answering someone else's request for items we scanned today
  SENT = {}
  PS:Receive(PS:EncodeRequest({ 2589, 2592, 5555 }), "GUILD", "Ana-Normal")
  check("answer waits a random 6-14s", #LATER == 1 and LATER[1].d >= 6 and LATER[1].d <= 14)
  RUNLATER(); PUMP(3)
  local ans
  for _, m in ipairs(SENT) do if m.ch == "GUILD" and m.t:sub(1,1) == "P" then ans = m.t end end
  local _, l = PS:Decode(ans or "")
  local got = {}
  for _, e in ipairs(l or {}) do got[e[1]] = e[2] end
  check("answers with own fresh prices only", got[2589] == 150 and got[2592] == 400 and got[5555] == nil)
  -- second request within 30s: stays quiet
  SENT = {}; LATER = {}
  PS:Receive(PS:EncodeRequest({ 2589 }), "GUILD", "Bob-Normal")
  check("at most one answer per 30s per channel", #LATER == 0)
  -- someone else answers first -> we stay quiet
  NOW = NOW + 31
  SENT = {}; LATER = {}
  PS:Receive(PS:EncodeRequest({ 2589 }), "GUILD", "Bob-Normal")
  local today = math.floor(NOW / 86400)
  PS:Receive(PS:Encode({ { 2589, 155 } }, today)[1], "GUILD", "Ana-Normal")
  RUNLATER(); PUMP(3)
  local dbg = {}
  for _, m in ipairs(SENT) do if m.t:sub(1,1) == "P" then dbg[#dbg+1] = m.t end end
  check("skips answering if someone beat us to it", #dbg == 0)
  -- nothing to answer -> no timer
  NOW = NOW + 31; LATER = {}
  PS:Receive(PS:EncodeRequest({ 5555 }), "GUILD", "Bob-Normal")
  check("no answer if we have nothing", #LATER == 0)
  -- whispers/other channels ignored
  PS:Receive(PS:EncodeRequest({ 2589 }), "WHISPER", "Bob-Normal")
  check("ignores requests outside guild/group", #LATER == 0)
  -- pulled answers counted
  NOW = NOW + 61
  PS:Pull(true)
  PS:Receive(PS:Encode({ { 774, 2900 } }, today)[1], "GUILD", "Ana-Normal")
  check("pull tracks answers", PS.pulling.got >= 1 and PS.pulling.from.Ana)
  -- interval setting reschedules, min 15
  ns.settings.ahPullMinutes = 5
  local live0 = 0
  for _, t in ipairs(TICKS) do if not t.dead then live0 = live0 + 1 end end
  local before = #TICKS
  PS:Schedule()
  local live1 = 0
  for _, t in ipairs(TICKS) do if not t.dead then live1 = live1 + 1 end end
  check("reschedules on setting change", #TICKS == before + 1 and live1 == live0)
  -- off: no pulls, no answers
  ns.settings.ahShare = false
  check("off: no pulls", (PS:Pull(true)) == 0)
  ns.settings.ahShare = true
  -- settings page shows the button + slider
  ns.Hub:Open("auction")
  local btn, slider = false, false
  for _, it in ipairs(_G.WoWForDummiesHub.items) do
    if it.t == "actions" then for _, b in ipairs(it.buttons) do if b[1] == "Pull prices now" then btn = true end end end
    if it.t == "slider" and it.key == "ahPullMinutes" then slider = true end
  end
  check("Pull prices now button + interval slider in settings", btn and slider)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
