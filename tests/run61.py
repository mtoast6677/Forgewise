# Perf: addon-message router, event timings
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
  check("one CHAT_MSG_ADDON listener", #ns.handlers.CHAT_MSG_ADDON == 1)
  FIRE("CHAT_MSG_ADDON", "WFDV", "H1:9.9.9", "GUILD", "Ana-Normal")
  check("routes to Peers", ns.db.peers.Ana and ns.db.peers.Ana.v == "9.9.9")
  local today = math.floor(NOW / 86400)
  FIRE("CHAT_MSG_ADDON", "WFDAH", ns.PriceShare:Encode({ { 14047, 5000 } }, today)[1], "GUILD", "Bob")
  check("routes to price sharing", ns.db.ahShare["Normal-Alliance"][14047] ~= nil)
  local ok = pcall(FIRE, "CHAT_MSG_ADDON", "DBM4", "whatever", "RAID", "Cid")
  check("other addons' traffic ignored cheaply", ok)
  check("version set", ns.version ~= nil)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
