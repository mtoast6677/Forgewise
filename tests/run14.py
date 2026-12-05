import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute('''
QUEUE = {}
C_Timer = { After = function(d, fn) table.insert(QUEUE, fn) end }
function FLUSH() for _ = 1, 5 do local q = QUEUE; QUEUE = {}; for _, f in ipairs(q) do f() end end end
function UnitFactionGroup() return "Alliance" end
Enum.FlightPathFaction = { Neutral = 0, Horde = 1, Alliance = 2 }
Enum.FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 }
Enum.UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3 }
ERR_NEWTAXIPATH = "New flight path discovered!"
local V = function(x, y) return { x = x, y = y, GetXY = function(s) return s.x, s.y end } end
CreateVector2D = V
MAPS = { [1415] = { mapID = 1415, mapType = 2, name = "Eastern Kingdoms" }, [1433] = { mapID = 1433, mapType = 3, parentMapID = 1415, name = "Redridge" } }
C_Map = {
  GetMapInfo = function(id) return MAPS[id] end,
  GetBestMapForUnit = function() return 1433 end,
  GetPlayerMapPosition = function() return V(0.30, 0.59) end,
}
ZONE_NODES = {
  { nodeID = 2, name = "Stormwind, Elwynn", position = V(0.1, 0.1), faction = 2 },
  { nodeID = 5, name = "Lakeshire, Redridge", position = V(0.30, 0.59), faction = 2 },
  { nodeID = 9, name = "Crossroads (Horde)", position = V(0.5, 0.5), faction = 1 },
  { nodeID = 19, name = "Booty Bay (neutral)", position = V(0.4, 0.9), faction = 0 },
}
C_TaxiMap = {
  GetTaxiNodesForMap = function(id) return ZONE_NODES end,
  GetAllTaxiNodes = function(id) return {
     { nodeID = 2, name = "Stormwind, Elwynn", state = 0, position = V(0.1,0.1) },
     { nodeID = 5, name = "Lakeshire, Redridge", state = 2, isUndiscovered = true, position = V(0.3,0.59) },
  } end,
}
function GetTaxiMapID() return 1415 end
MapCanvasDataProviderMixin = {}
MapCanvasPinMixin = {}
function CreateFromMixins(...) local t = {} for _, m in ipairs({...}) do for k, v in pairs(m) do t[k] = v end end return t end
PINS = {}
MAP = { GetMapID = function() return 1433 end, RemoveAllPinsByTemplate = function() PINS = {} end,
        AcquirePin = function(self, tmpl, node) table.insert(PINS, node) end }
WorldMapFrame = { AddDataProvider = function(self, p) p.GetMap = function() return MAP end; PROVIDER = p end }
''')
ns = L.table()
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip","FlightPaths"]:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
L.execute("""return function(ns)
  FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FLUSH()
  local function show(label)
    PROVIDER:RefreshAllData()
    local names = {}
    for _, n in ipairs(PINS) do names[#names+1] = n.name .. (n.unconfirmed and ' (?)' or ' (!)') end
    print(label .. ': ' .. (#names > 0 and table.concat(names, ', ') or 'no pins'))
  end
  show('before talking to a flight master')
  FIRE('TAXIMAP_OPENED'); FLUSH()
  show('after syncing at Stormwind')
  FIRE('UI_INFO_MESSAGE', 0, 'New flight path discovered!')
  show('after discovering Lakeshire')
  SlashCmdList.WOWFORDUMMIES('fp neutral'); show('neutral off')
end""")(ns)
