# Recipe vendors: where to buy, prices, directions
import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r"""function strsplit(sep, s) local t = {} for p in (s .. sep):gmatch('(.-)' .. sep:gsub('%p','%%%0')) do t[#t+1] = p end return table.unpack(t) end
CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
C_Map = C_Map or {}
C_Map.GetMapPosFromWorldPos = function(cont, v) return (cont == 0 and 1436 or 1413), CreateVector2D(0.523, 0.471) end
C_Map.GetMapInfo = function(id) return { name = id == 1436 and "Westfall" or "The Barrens" } end
C_Map.CanSetUserWaypointOnMap = function() return true end
PINS = {}
C_Map.SetUserWaypoint = function(p) table.insert(PINS, p) end
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m = m, x = x, y = y } end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end }
UnitPosition = function() return -10500, 1000, 0, 0 end
UnitFactionGroup = function() return "Alliance" end
UISpecialFrames = {}
POPUPS = {}
StaticPopupDialogs = StaticPopupDialogs or {}
StaticPopup_Show = function(which, a, b, c) table.insert(POPUPS, { which, a, b, c }); return {} end
YES, NO = "Yes", "No"
OpenWorldMap = function(m) OPENED = m end
InCombatLockdown = function() return false end
C_Item.GetItemIconByID = C_Item.GetItemIconByID or function() return 1 end
""")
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
  local PR = {}
  ns.Print = function(self, ...) table.insert(PR, table.concat({...}, " ")) end
  local RV = ns.RecipeVendors
  local info = RV:Info("Red Linen Bag")
  check("finds vendors for a recipe", info and #info.vendors >= 1)
  local allA = true
  for _, v in ipairs(info.vendors) do if v.npc == 3005 or v.npc == 3556 then allA = false end end
  check("only your faction's vendors (Alliance)", allA)
  check("nearest first, same continent has a distance", info.vendors[1].dist ~= nil and info.vendors[1].cont == 0)
  check("map coords from the game's world->map conversion", info.vendors[1].map == 1436 and math.abs(info.vendors[1].x - 0.523) < 1e-6)
  check("vendor price", RV:Price("Red Linen Bag") == 200)
  check("unknown recipe: nothing", RV:Info("Not a recipe") == nil and not RV:Has("Not a recipe"))
  -- chat line: link/name, vendor, AH, location
  PR = {}
  RV:ChatLine(info)
  local line = PR[1] or ""
  check("chat line has vendor price, AH and location", line:find("vendor") and line:find("AH") and line:find("Westfall") and line:find("52.3"))
  -- window + pin + directions prompt
  PR, PINS, POPUPS = {}, {}, {}
  RV:Show("Red Linen Bag")
  check("window opens", _G.ForgewiseRecipeVendor and _G.ForgewiseRecipeVendor:IsShown())
  check("vendor pinned on the map", #PINS == 1 and PINS[1].m == 1436)
  check("asks about directions", #POPUPS == 1 and POPUPS[1][1] == "FORGEWISE_VENDOR_DIRECTIONS")
  -- directions: Polestar first
  local nav
  Polestar = { Nav = { API = { Navigate = function(owner, m, x, y, t) nav = { owner, m, x, y, t }; return true end } } }
  RV:Directions(info.vendors[1], "Red Linen Bag")
  check("routes through Polestar when installed", nav and nav[1] == "Forgewise" and nav[2] == 1436 and RV:Provider() == "Polestar")
  Polestar = nil
  local tt
  TomTom = { AddWaypoint = function(self, m, x, y, o) tt = { m, x, y, o.title } end }
  RV:Directions(info.vendors[1], "Red Linen Bag")
  check("else TomTom", tt and tt[1] == 1436 and RV:Provider() == "TomTom")
  TomTom = nil
  PINS = {}
  RV:Directions(info.vendors[1], "Red Linen Bag")
  check("else the game's map pin", #PINS == 1 and RV:Provider() == "map pin")
  -- learn cost from bundled vendor price
  local ok, cost, how = ns:LearnInfo({ skill = 80 }, { name = "Red Linen Bag", learned = false, source = "vendor" })
  check("suggestions count the vendor price", ok and cost == 200 and how == "vendor")
  local ok2 = ns:LearnInfo({ skill = 20 }, { name = "Red Linen Bag", learned = false, source = "vendor" })
  check("not before you have the skill for it", not (ok2 and select(2, ns:LearnInfo({ skill = 20 }, { name = "Red Linen Bag", learned = false })) == 200))
  -- slash
  PR = {}
  SlashCmdList.WOWFORDUMMIES("buy red linen bag")
  check("/fw buy <recipe>", _G.ForgewiseRecipeVendor:IsShown() and #PR >= 1)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
