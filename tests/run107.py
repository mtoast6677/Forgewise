# 1.0.73: /fw Loot > Session "Reset session" button asks before resetting (same prompt as the window)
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
  local H, D = ns.Hub, ns.Drops
  local page
  for _, p in ipairs(H.PAGES) do if p.key == "loot" then page = p end end
  check("loot page found", page ~= nil)
  H.lootTab = "session"
  D:ResetSession(); D:Session().copper = 777
  local items = page.build()
  local btn
  for _, it in ipairs(items) do
    if it.t == "actions" then for _, b in ipairs(it.buttons) do if b[1] == "Reset session" then btn = b end end end
  end
  check("Reset session button exists", btn ~= nil)
  for i = #POPUPS, 1, -1 do POPUPS[i] = nil end
  btn[2]()
  check("asks first", POPUPS[1] and POPUPS[1][1] == "FORGEWISE_RESET_SESSION_LOOT")
  check("nothing reset yet", D:Session().copper == 777)
  local rendered = 0
  local oldShown, oldRender = H.IsShown, H.Render
  H.IsShown = function() return true end
  H.Render = function() rendered = rendered + 1 end
  StaticPopupDialogs["FORGEWISE_RESET_SESSION_LOOT"].OnAccept()
  H.IsShown, H.Render = oldShown, oldRender
  check("Yes resets", D:Session().copper == 0)
  check("Session tab refreshes after reset", rendered >= 1)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
