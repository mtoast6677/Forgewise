# Auctionator price sharing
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
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local PS = ns.PriceShare
  check("on by default", ns.settings.ahShare == true)
  -- codec
  local msgs = PS:Encode({ { 2589, 150 }, { 14047, 123456 } }, 20555)
  local day, list = PS:Decode(msgs[1])
  check("encode/decode round trip", day == 20555 and list[1][1] == 2589 and list[2][2] == 123456)
  local big = {}
  for i = 1, 200 do big[i] = { 1000 + i, 99999 } end
  local parts = PS:Encode(big, 20555)
  local fits = true
  for _, m in ipairs(parts) do if #m > 255 then fits = false end end
  check("long lists split under 255 chars (" .. #parts .. " msgs)", fits and #parts > 1)
  -- what gets shared: interest set = DE mats + recipes + loot; only today's scans
  ns.char.professions = { Tailoring = { recipes = { [1] = { output = 2580, reagents = { { id = 2589 }, { id = 2592 } } } } } }
  local fresh = PS:Fresh(0)
  local ids = {}
  for _, e in ipairs(fresh) do ids[e[1]] = true end
  check("shares today's scans of items the addon uses", ids[2589] and ids[2592] and not ids[10940] and not ids[774])
  -- after an Auctionator scan: queued to guild and party, throttled
  SENT = {}
  DBCB()
  for k in pairs(ns.debounce or {}) do end
  PS:ShareFresh()
  PUMP(5)
  local chans = {}
  for _, m in ipairs(SENT) do chans[m.ch] = true end
  check("sent to GUILD and PARTY", chans.GUILD and chans.PARTY)
  -- never in instances / lockdown
  SENT = {}; INST = true; PS:ShareFresh({ "PARTY" }); PUMP(3)
  check("nothing sent inside instances", #SENT == 0)
  INST = false; PUMP(3)
  check("sent once out of the instance", #SENT >= 1)
  SENT = {}; LOCK = true; PS:ShareFresh({ "GUILD" }); PUMP(3)
  check("nothing sent during chat lockdown", #SENT == 0)
  LOCK = false; PUMP(3)
  -- receiving: one report alone, no price of your own -> used (1.0.53)
  local today = math.floor(NOW / 86400)
  local m1 = PS:Encode({ { 14047, 5000 } }, today)[1]
  PS:Receive(m1, "GUILD", "Ana-Normal")
  check("one report alone, no own price: used", PS:Get(14047) == 5000)
  check("one report alone, far from your own price: not used", PS:Get(14047, 50000) == nil)
  -- second player agrees -> trusted (median)
  PS:Receive(PS:Encode({ { 14047, 6000 } }, today)[1], "GUILD", "Bob-Normal")
  local p, age, n = PS:Get(14047)
  check("two agreeing reports: used (" .. tostring(p) .. ")", p == 5500 and n == 2 and age == 0)
  -- outlier doesn't move it much / is outvoted
  PS:Receive(PS:Encode({ { 14047, 900000 } }, today)[1], "GUILD", "Troll-Normal")
  p = PS:Get(14047)
  check("outlier outvoted (" .. tostring(p) .. ")", p and p <= 6000)
  -- single report close to your own old price is trusted
  PS:Receive(PS:Encode({ { 774, 2800 } }, today)[1], "GUILD", "Ana-Normal")
  check("lone report near your old price: used", PS:Get(774, 3000) == 2800)
  check("lone report far from your price: ignored", PS:Get(774, 100) == nil)
  -- pricing: your 20-day-old Linen... 774 is too old (max 14) -> shared used
  ns:ResetPriceCache()
  local price, a2, src = ns:AHPrice(774)
  check("stale own price -> shared price (" .. tostring(price) .. " " .. tostring(src) .. ")", price == 2800 and src == "shared")
  -- fresh own price wins
  local own, _, src2 = ns:AHPrice(2589)
  check("fresh own price wins", own == 150 and src2 == "auctionator")
  -- missing own price -> shared
  local sp, _, src3 = ns:AHPrice(14047)
  check("no own price -> shared (" .. tostring(sp) .. ")", sp == 6000 and src3 == "shared")
  -- ignore own echo, stale days, junk
  PS:Receive(PS:Encode({ { 999, 5 } }, today)[1], "GUILD", "Chris-Normal")
  check("own messages ignored", ns.db.ahShare["Normal-Alliance"][999] == nil)
  PS:Receive(PS:Encode({ { 998, 5 } }, today - 10)[1], "GUILD", "Ana")
  check("old scans ignored", ns.db.ahShare["Normal-Alliance"][998] == nil)
  PS:Receive("garbage", "GUILD", "Ana")
  check("junk ignored", true)
  -- relay: party member outside the guild -> trusted prices forwarded to GUILD
  SENT = {}
  PS:Receive(PS:Encode({ { 14047, 5800 } }, today)[1], "PARTY", "Zed-Normal")
  PUMP(5)
  local relayed = false
  for _, m in ipairs(SENT) do if m.ch == "GUILD" then local d, l = PS:Decode(m.t); for _, e in ipairs(l or {}) do if e[1] == 14047 then relayed = true end end end end
  check("prices from outside the guild relayed to the guild", relayed)
  -- guildmate's message is not relayed back
  SENT = {}
  PS:Receive(PS:Encode({ { 14047, 5900 } }, today)[1], "PARTY", "Ana-Normal")
  PUMP(5)
  local ps = 0
  for _, m in ipairs(SENT) do if m.t:sub(1,1) == "P" then ps = ps + 1 end end
  check("guildmate's prices not relayed", ps == 0)
  -- turned off: no receive, no send
  ns.settings.ahShare = false
  PS:Receive(PS:Encode({ { 3000, 77 } }, today)[1], "GUILD", "Bob")
  check("off: nothing stored", ns.db.ahShare["Normal-Alliance"][3000] == nil and PS:Get(14047) == nil)
  ns.settings.ahShare = true
  -- settings page status
  ns.Hub:Open("auction")
  local found = false
  for _, it in ipairs(_G.WoWForDummiesHub.items) do if it.t == "text" and tostring(it.text):find("Price sharing") then found = true end end
  check("status line on Auction House settings", found)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
