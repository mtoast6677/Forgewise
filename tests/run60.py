# Last refreshed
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
  RegisterForDBUpdate = function(_, fn) CBS = CBS or {}; table.insert(CBS, fn); DBCB = function() for _, f in ipairs(CBS) do pcall(f) end end end } } }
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
  check("nothing yet", PS:LastRefreshed() == nil and PS:RefreshedText():find("not refreshed"))
  DBCB()  -- Auctionator finished a scan
  local t, src, role = PS:LastRefreshed()
  check("scan recorded", t == NOW and src == "your scan" and role == "good")
  check("just now text", PS:RefreshedText():find("just now") and PS:RefreshedText():find("your scan"))
  NOW = NOW + 12 * 60
  check("12m ago", PS:RefreshedText(true):find("prices 12m ago"))
  -- shared prices newer than the scan
  local today = math.floor(NOW / 86400)
  PS:Receive(PS:Encode({ { 14047, 5000 } }, today)[1], "GUILD", "Ana-Normal")
  local t2, src2 = PS:LastRefreshed()
  check("shared prices count as a refresh", t2 == NOW and src2 == "shared by Ana")
  NOW = NOW + 3 * 3600
  local _, _, role2 = PS:LastRefreshed()
  check("ages to warn after an hour", role2 == "warn" and PS:RefreshedText(true):find("3h ago"))
  NOW = NOW + 2 * 86400
  local _, _, role3 = PS:LastRefreshed()
  check("old after a day", role3 == "bad" and PS:RefreshedText(true):find("2d ago"))
  -- per market, saved
  check("saved per market", ns.db.priceFresh["Normal-Alliance"].scan ~= nil and ns.db.priceFresh["Normal-Alliance"].from == "Ana")
  -- pull recorded
  ns.char.professions = { Tailoring = { recipes = { [1] = { output = 2580, reagents = { { id = 774 } } } } } }
  PS:Pull(true)
  check("pull recorded", ns.db.priceFresh["Normal-Alliance"].pull == NOW)
  -- settings page + dashboard show it
  ns.Hub:Open("auction")
  local a = false
  for _, it in ipairs(_G.WoWForDummiesHub.items) do if it.t == "text" and tostring(it.text):find("Prices refreshed") and tostring(it.text):find("last pull") then a = true end end
  check("Auction House settings show last refreshed", a)
  local d = false
  for _, c in ipairs(ns.Hub:DashData()) do if c.page == "profs" and tostring(c.l2):find("Prices 2d ago") then d = true end end
  local dbg = ""
  for _, c in ipairs(ns.Hub:DashData()) do if c.page == "profs" then dbg = tostring(c.l2) end end
  check("dashboard professions card shows it [" .. dbg .. "]", d)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
