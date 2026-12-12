# 1.0.89: one-off AH price spikes ignored (Sleek Bat Pelt 11g vs usual 15-55s); route goes to Polestar's arrow
import lupa, sys
src = open('run65.py').read()
head = src.split('res = L.execute')[0]
g = {}
exec(head, g)
L, ns = g['L'], g['ns']
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local PR = {}
  ns.Print = function(self, ...) table.insert(PR, table.concat({...}, " ")) end
  -- Sleek Bat Pelt: latest scan 3 up at 11g09s; past days 13s-1g09s
  AH[11402] = { 110900, 0 }
  local HIST = { [11402] = {
    { rawDay = 2537, maxSeen = 110900, available = 3 },
    { rawDay = 2533, maxSeen = 1318 }, { rawDay = 2531, maxSeen = 1319 }, { rawDay = 2530, maxSeen = 2400 },
    { rawDay = 2529, maxSeen = 3700 }, { rawDay = 2525, maxSeen = 1600 }, { rawDay = 2520, maxSeen = 1500 },
    { rawDay = 2519, maxSeen = 5500 }, { rawDay = 2518, maxSeen = 10900 } } }
  Auctionator.Database = { GetPriceHistory = function(self, key) return HIST[tonumber(key)] or {} end }
  ns:ResetPriceCache()
  local p = ns:AHPrice(11402)
  check("spike ignored: " .. tostring(p), p and p < 5000 and p > 1000)
  -- a real, well-supplied rise is kept
  HIST[11402][1].available = 80
  AH[11402] = { 5000, 0 }
  ns:ResetPriceCache()
  check("3.x rise with lots for sale kept", ns:AHPrice(11402) == 5000)
  -- but a 6x+ jump is ignored whatever the supply
  AH[11402] = { 110900, 0 }
  ns:ResetPriceCache()
  check("wild jump ignored", ns:AHPrice(11402) < 5000)
  -- too little history: trust the price
  AH[999] = { 50000, 0 }
  HIST[999] = { { rawDay = 2537, maxSeen = 50000, available = 1 }, { rawDay = 2530, maxSeen = 100 } }
  ns:ResetPriceCache()
  check("little history: price kept", ns:AHPrice(999) == 50000)
  -- old history (more than 14 days before) ignored
  HIST[998] = { { rawDay = 2537, maxSeen = 90000, available = 1 }, { rawDay = 2500, maxSeen = 100 }, { rawDay = 2499, maxSeen = 100 }, { rawDay = 2498, maxSeen = 100 } }
  AH[998] = { 90000, 0 }
  ns:ResetPriceCache()
  check("stale history ignored", ns:AHPrice(998) == 90000)
  -- setting off
  ns.settings.ahOutlierGuard = false
  ns:ResetPriceCache()
  check("guard off: raw price", ns:AHPrice(11402) == 110900)
  ns.settings.ahOutlierGuard = true
  check("guard on by default", ns.settings.ahOutlierGuard ~= false)
  -- no Auctionator database: unchanged
  Auctionator.Database = nil
  ns:ResetPriceCache()
  check("no history API: raw price", ns:AHPrice(11402) == 110900)

  -- Polestar handoff
  local T = ns.Travel
  local nav = {}
  Polestar = { Nav = { API = {
    Navigate = function(owner, map, x, y, title) nav = { owner = owner, map = map, x = x, y = y, title = title }; return true end,
    Estimate = function() return 245 end,
    Cancel = function(owner) nav.cancelled = owner; return true end } } }
  C_Map.GetMapInfo = function(id) return { name = "Eastern Plaguelands", mapType = 3 } end
  WorldMapFrame = WorldMapFrame or CreateFrame("Frame")
  WorldMapFrame.GetMapID = function() return 1423 end
  IsControlKeyDown = function() return true end
  PR = {}
  check("ctrl+right-click consumed", T.OnCanvasClick(WorldMapFrame, "RightButton", 0.75, 0.5) == true)
  check("handed to Polestar", nav.owner == "Forgewise" and nav.map == 1423 and nav.x == 0.75 and nav.title == "Eastern Plaguelands 75.0, 50.0")
  check("no own route drawn", T.current == nil)
  check("chat says Polestar + time", PR[1] and PR[1]:find("Polestar") and PR[1]:find("4:05") ~= nil)
  SlashCmdList.WOWFORDUMMIES("route")
  check("/fw route cancels Polestar target", nav.cancelled == "Forgewise")
  -- setting off: own planner used
  ns.settings.travelPolestar = false
  nav = {}
  check("Polestar off: not handed over", T:PolestarAPI() == nil)
  ns.settings.travelPolestar = true
  Polestar = nil
  check("no Polestar: own planner", T:PolestarAPI() == nil)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
