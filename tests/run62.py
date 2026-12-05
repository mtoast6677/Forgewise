# Dungeon mobs (secret GUIDs), min profit, routes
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
L.execute(r"""function strsplit(sep, s) local t = {} for p in (s .. sep):gmatch('(.-)' .. sep:gsub('%p','%%%0')) do t[#t+1] = p end return table.unpack(t) end""")
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local D = ns.Drops
  -- secret GUID, readable name
  local SECRET = {}
  issecretvalue = function(v) return SECRET[v] == true end
  UnitExists = function() return true end
  UnitIsPlayer = function() return false end
  UnitGUID = function() return "Creature-0-0-0-0-3-0000" end
  SECRET["Creature-0-0-0-0-3-0000"] = true
  UnitName = function() return "Flesh Eater" end
  UnitLevel = function() return 24 end
  check("secret GUID falls back to the mob's name", D.NPCForUnit("target") == 3)
  SECRET["Creature-0-0-0-0-3-0000"] = nil
  check("readable GUID still used", D.NPCForUnit("target") == 3)
  UnitGUID = function() return nil end
  UnitName = function() return "Not A Real Mob Name" end
  check("unknown name: nothing", D.NPCForUnit("target") == nil)
  issecretvalue = nil
  -- min profit
  check("min profit default 5s", ns.settings.minProfit == 500)
  local SL = SlashCmdList.WOWFORDUMMIES
  ns.Print = function() end
  SL("minprofit 1g"); check("/fw minprofit 1g", ns.settings.minProfit == 10000)
  SL("minprofit 25s"); check("/fw minprofit 25s", ns.settings.minProfit == 2500)
  SL("minprofit 2g50s"); check("/fw minprofit 2g50s", ns.settings.minProfit == 25000)
  SL("minprofit 7"); check("/fw minprofit 7 (silver)", ns.settings.minProfit == 700)
  ns.settings.minProfit = 500
  ns.Hub:Open("professions")
  local sl = false
  for _, it in ipairs(_G.WoWForDummiesHub.items) do if it.t == "slider" and it.key == "minProfit" then sl = true end end
  check("Minimum profit slider in Settings > Professions", sl)
  -- routes
  local G = ns.Guides
  check("route source is Forgewise's own", G.SOURCE:find("Forgewise") ~= nil and not G.SOURCE:find("Wowhead"))
  local st = G:Step("Tailoring", 50)
  check("Tailoring route has a step at 50", st and st.recipe ~= nil and st.from <= 50 and st.to > 50)
  local all = true
  for prof, route in pairs(G.ROUTES) do
    for i, s in ipairs(route) do if s[1] >= s[2] or (i > 1 and s[1] < route[i-1][2]) then all = false end end
  end
  check("routes are ordered and don't overlap", all)
  -- slash names
  check("/fw is the main command, /wfd still works", SLASH_WOWFORDUMMIES1 == "/fw" and SLASH_WOWFORDUMMIES3 == "/wfd")
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
