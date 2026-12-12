# 1.0.68: session loot window off by default (also for 1.0.67 installs that had it on),
# smaller and at the top of the screen, no "Gold looted" row; minimap right-click menu
# turns session loot / luck meter on and off
import lupa, sys
src = open('run65.py').read()
head = src.split('res = L.execute')[0]

def run(saved, body):
    h = head.replace("L.execute(open('stubs.lua').read())",
        "L.execute(open('stubs.lua').read())\nL.execute(" + repr("ForgewiseDB = " + saved) + ")", 1)
    g = {}
    exec(h, g)
    L, ns = g['L'], g['ns']
    return L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  for _, fn in ipairs(ns.readyFns or {}) do pcall(fn) end
""" + body + """
  return table.concat(out, "\\n")
end""")(ns)

res = []
res.append(run("nil", r"""
  check("fresh install: off", ns.LootTracker:Enabled() == false)
"""))
res.append(run("{ settings = { tooltipRoles = true } }", r"""
  check("existing install: off", ns.LootTracker:Enabled() == false)
"""))
res.append(run("{ settings = { tooltipRoles = true, lootTracker = true }, lootTrackerPos = { 'RIGHT', -60, 120 } }", r"""
  local LT = ns.LootTracker
  check("1.0.67 install that had it on: now off", LT:Enabled() == false)
  check("old position cleared", ns.db.lootTrackerPos == nil)
  local oldSize = FrameClass.SetSize
  FrameClass.SetSize = function(self, x, y) rawset(self, "w", x); rawset(self, "h", y); if oldSize then return oldSize(self, x, y) end end
  check("frame not built while off", _G.ForgewiseLootTracker == nil)
  LT:SetShown(true)
  local F = _G.ForgewiseLootTracker
  local pt = F.lastPoint and F.lastPoint[1]
  check("default spot is the top of the screen (" .. tostring(pt) .. ")", pt == "TOP")
  local w, h = rawget(F, "w"), rawget(F, "h")
  check("smaller (" .. tostring(w) .. "x" .. tostring(h) .. ")", w and w <= 150 and h <= 70)
  check("no Gold looted row", F.coins == nil)
  -- choice sticks through a reload: migration runs once
  for _, fn in ipairs(ns.readyFns or {}) do pcall(fn) end
  check("turned on stays on after reload", LT:Enabled() == true)

  -- minimap right-click menu (fallback, no MenuUtil in the stubs)
  local H = ns.Hub
  Minimap = Minimap or CreateFrame("Frame")
  ns.settings.minimap = true
  H:UpdateMinimap()
  local MB = _G.WoWForDummiesMinimapButton
  check("minimap button exists", MB ~= nil)
  MB:GetScript("OnClick")(MB, "RightButton")
  local MM = _G.ForgewiseMinimapMenu
  check("right-click opens the menu", MM ~= nil and MM:IsShown())
  -- 1.0.82 added Loot rolls between them
  check("menu: Session loot, Loot rolls, Luck meter", #H.MINIMAP_MENU == 3 and H.MINIMAP_MENU[1].label == "Session loot" and H.MINIMAP_MENU[2].label == "Loot rolls" and H.MINIMAP_MENU[3].label == "Luck meter")
  check("session box ticked", MM.rows[1].box.on == true)
  MM.rows[1]:GetScript("OnClick")(MM.rows[1])
  check("click turns session loot off", LT:Enabled() == false and not F:IsShown() and MM.rows[1].box.on == false)
  MM.rows[1]:GetScript("OnClick")(MM.rows[1])
  check("click turns it back on", LT:Enabled() == true and F:IsShown())
  local M = ns.LuckMeter
  M:Hide(); ns.settings.luckShown = false
  MM.rows[3]:GetScript("OnClick")(MM.rows[3])
  check("click shows luck meter", M:IsShown() and ns.settings.luckShown == true and MM.rows[3].box.on == true)
  MM.rows[3]:GetScript("OnClick")(MM.rows[3])
  check("click hides luck meter", not M:IsShown() and ns.settings.luckShown == false)
  check("left-click still opens Forgewise", pcall(function() MB:GetScript("OnClick")(MB, "LeftButton") end))

  -- native menu when the client has MenuUtil
  local made = {}
  MenuUtil = { CreateContextMenu = function(owner, gen)
      local root = { CreateTitle = function(self, t) made.title = t end,
        CreateCheckbox = function(self, label, isSel, setSel) made[#made + 1] = { label, isSel, setSel } end }
      gen(owner, root) end }
  MB:GetScript("OnClick")(MB, "RightButton")
  check("MenuUtil menu: 3 checkboxes", #made == 3 and made[1][1] == "Session loot")
  check("MenuUtil reflects state", made[1][2]() == true)
  made[1][3]()
  check("MenuUtil click toggles", LT:Enabled() == false)
  MenuUtil = nil
"""))
out = "\n".join(res)
print(out)
sys.exit(1 if "FAIL" in out else 0)
