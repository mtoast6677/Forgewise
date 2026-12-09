# 1.0.77: Sessions item list shows the coins looted as its own "Coins" row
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
  D.Values = function(_, id) if id == 2589 then return 5000, 1000, { quality = 1 } end return nil, 0 end
  local page
  for _, p in ipairs(H.PAGES) do if p.key == "loot" then page = p end end
  H.lootTab = "session"; H.sessView = "current"; H.lootSessionView = nil; H.sessWho = nil
  D:ResetSession()
  local function rows() local r = {} for _, it in ipairs(page.build()) do if it.t == "lootrow" then r[#r+1] = it end end return r end
  check("no Coins row with no coins", #rows() == 0)
  D:Session().copper = 12345; D:Session().items[2589] = 2
  local r = rows()
  check("Coins row first", r[1] and r[1].coins == 12345)
  check("items after it", r[2] and r[2].r and r[2].r.id == 2589)
  check("renders", pcall(function() H:Open("loot") end))
  -- coins only: no "Nothing looted" text
  D:Session().items = {}
  local txt = ""
  for _, it in ipairs(page.build()) do if it.t == "text" then txt = txt .. (it.text or "") end end
  check("coins alone isn't 'nothing looted'", not txt:find("Nothing looted"))
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
