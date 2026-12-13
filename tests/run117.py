# 1.0.83: luck meter menus (options, view, announce) stay on screen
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
  local Th = ns.Theme
  UIParent.GetWidth = function() return 1920 end
  UIParent.GetHeight = function() return 1080 end
  UIParent.GetEffectiveScale = function() return 1 end
  local function anchor(l, r, t, b)
    return { GetLeft = function() return l end, GetRight = function() return r end, GetTop = function() return t end,
             GetBottom = function() return b end, GetEffectiveScale = function() return 1 end }
  end
  local function popup(w, h)
    local p = { pts = {} }
    p.ClearAllPoints = function(self) self.pts = {} end
    p.SetPoint = function(self, a, rel, b, x, y) self.pts[#self.pts+1] = { a, b } end
    p.SetClampedToScreen = function(self, v) self.clamped = v end
    p.GetEffectiveScale = function() return 1 end
    p.GetWidth = function() return w end
    p.GetHeight = function() return h end
    return p
  end
  -- your case: meter at the left edge, options button near its right side
  local p = popup(250, 380)
  local side, below = Th:PlacePopup(p, anchor(160, 208, 630, 612), "right")
  check("button near the left edge: opens rightwards (" .. tostring(side) .. ")", side == "left" and p.pts[1][1] == "TOPLEFT" and p.pts[1][2] == "BOTTOMLEFT")
  check("clamped to the screen", p.clamped == true)
  -- room on the left: keeps the usual right-aligned spot
  p = popup(250, 380)
  side = Th:PlacePopup(p, anchor(1500, 1548, 630, 612), "right")
  check("room to the left: right-aligned as before", side == "right" and p.pts[1][1] == "TOPRIGHT")
  -- near the bottom: opens above
  p = popup(250, 380)
  side, below = Th:PlacePopup(p, anchor(1500, 1548, 200, 182), "right")
  check("near the bottom: opens above", below == false and p.pts[1][1] == "BOTTOMRIGHT" and p.pts[1][2] == "TOPRIGHT")
  -- left-side menu at the right edge flips
  p = popup(210, 200)
  side = Th:PlacePopup(p, anchor(1800, 1900, 600, 580), "left")
  check("left menu at the right edge flips", side == "right")
  -- the real menus use it
  local M = ns.LuckMeter
  local used = 0
  local oldPlace = Th.PlacePopup
  Th.PlacePopup = function(self, ...) used = used + 1 end
  local optsBtn
  if M and M.opts then
    M:Show()
    M.opts:Hide()
  end
  Th.PlacePopup = oldPlace
  local src = io.open(ns.TEST_ROOT and (ns.TEST_ROOT .. "/RollsUI.lua") or "/home/claude/WoWForDummies/RollsUI.lua"):read("*a")
  local n = 0
  for _ in src:gmatch("Th:PlacePopup%(") do n = n + 1 end
  check("options, view, announce and ... menus all placed on screen (" .. n .. ")", n == 4)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
