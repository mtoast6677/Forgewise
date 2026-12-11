# 1.0.81: Lifetime loot card tooltips no longer error (gsub's 2nd return); /fw perf addon report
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
  -- tooltip SetText must get one string, like the real client enforces
  local oldSet = GameTooltip.SetText
  local bad = 0
  GameTooltip.SetText = function(self, text, r, ...) if r ~= nil and type(r) ~= "table" then bad = bad + 1 end end  -- 2nd arg must be a color, like the client says
  local H = ns.Hub
  H.lootTab = "loot"
  H:Open("loot")
  local hovered = 0
  for _, w in ipairs(H:Widgets()) do
    for _, c in ipairs(w.cards or {}) do
      local f = c.GetScript and c:GetScript("OnEnter")
      if f then f(c); hovered = hovered + 1 end
    end
  end
  GameTooltip.SetText = oldSet
  check("hovered stat cards (" .. hovered .. ")", hovered > 0)
  check("tooltip title gets one value", bad == 0)
  -- /fw perf
  Enum = Enum or {}
  Enum.AddOnProfilerMetric = { SessionAverageTime = 0, RecentAverageTime = 1, PeakTime = 4 }
  C_AddOnProfiler = { IsEnabled = function() return true end,
    GetApplicationMetric = function() return 10 end, GetOverallMetric = function() return 2.5 end,
    GetAddOnMetric = function(name, m) local t = { Polestar = 1.6, Forgewise = 0.3, Auctionator = 0.6 } return m == 4 and 40 or (t[name] or 0) end }
  local names = { "Polestar", "Forgewise", "Auctionator", "TomTom" }
  C_AddOns = C_AddOns or {}
  C_AddOns.GetNumAddOns = function() return #names end
  C_AddOns.GetAddOnInfo = function(i) return names[i] end
  C_AddOns.IsAddOnLoaded = function(n) return n ~= "TomTom" end
  local lines = {}
  local oldPrint = ns.Print
  ns.Print = function(_, s) lines[#lines+1] = s end
  SlashCmdList.WOWFORDUMMIES("perf")
  ns.Print = oldPrint
  check("summary line", lines[1] and lines[1]:find("10.0 ms") and lines[1]:find("100 fps") and lines[1]:find("25%%"))
  check("worst addon first", lines[2] and lines[2]:find("Polestar") ~= nil)
  check("only loaded addons", #lines == 4)
  C_AddOnProfiler = nil
  lines = {}
  ns.Print = function(_, s) lines[#lines+1] = s end
  SlashCmdList.WOWFORDUMMIES("perf")
  ns.Print = oldPrint
  check("no profiler: says so", lines[1] and lines[1]:find("isn't available") ~= nil)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
