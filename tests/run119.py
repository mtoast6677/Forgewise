# 1.0.86: green weapons/armor count at vendor price in AH value; green trade goods keep AH price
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
  local D, LL = ns.Drops, ns.LootLog
  local INFO = {
    [9001] = { name = "Bandit Cinch", quality = 2, sellPrice = 1500, classID = 4, bindType = 2 },   -- green armor
    [9002] = { name = "Ironwood Blade", quality = 2, sellPrice = 3000, classID = 2, bindType = 2 },  -- green weapon
    [9003] = { name = "Lesser Eternal Essence", quality = 2, sellPrice = 0, classID = 7, bindType = 0 }, -- green trade good
    [9004] = { name = "Blue Ring", quality = 3, sellPrice = 2000, classID = 4, bindType = 2 },      -- blue armor
  }
  local oldInfo = ns.ItemInfo
  ns.ItemInfo = function(_, id) return INFO[id] or oldInfo(ns, id) end
  local oldAH = ns.AHPrice
  ns.AHPrice = function(_, id) return ({ [9001] = 80000, [9002] = 120000, [9003] = 50000, [9004] = 300000 })[id] end
  check("on by default", ns.settings.greensAtVendor ~= false)
  local a, v = D:Values(9001)
  check("green armor: AH value = vendor (" .. tostring(a) .. ")", a == 1500 and v == 1500)
  a = D:Values(9002)
  check("green weapon: vendor", a == 3000)
  a = D:Values(9003)
  check("green trade good keeps AH (minus cut)", a == 47500)
  a = D:Values(9004)
  check("blue keeps AH", a == 285000)
  local ah, ven = LL:Totals({ copper = 100, items = { [9001] = 2, [9003] = 1 } })
  check("session totals use it (" .. ah .. ")", ah == 100 + 3000 + 47500 and ven == 100 + 3000)
  -- setting off
  local box
  for _, p in ipairs(ns.Hub.PAGES) do
    if p.key == "lootset" then
      for _, it in ipairs(p.build and p.build() or p.items or {}) do if it.opt and it.opt.key == "greensAtVendor" then box = it.opt end end
    end
  end
  check("setting in Loot & wealth", box ~= nil and box.get() == true)
  box.set(false)
  a = D:Values(9001)
  check("off: green armor back to AH", a == 76000)
  box.set(true)
  ns.ItemInfo, ns.AHPrice = oldInfo, oldAH
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
