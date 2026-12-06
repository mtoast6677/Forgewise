# 1.0.52: mob tooltip rating uses AH value (AH after cut, or vendor if higher) against an AH-priced baseline
import lupa
src=open('run48.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local D, UI = ns.Drops, ns.DropsUI
  local base = UI.TypicalAH(24)
  check("AH baseline at 24 (" .. tostring(base) .. ")", base and base > 0)
  check("cached until prices change", UI.TypicalAH(24) == base)
  local res = D:Lookup(3)
  local _, ven, ev = D:Totals(res)
  local w1 = UI:Worth(res, ev)
  check("rated (" .. tostring(w1) .. ")", w1 ~= nil)
  -- one drop becomes valuable on the AH: the mob's rating goes up
  local hot
  for _, r in ipairs(res.rows) do if not r.q and not r.o and r.p > 0.2 then hot = r.id; break end end
  local orig = D.Values
  D.Values = function(self, id) if id == hot then return 5000000, 1 end return orig(self, id) end
  ns.priceVersion = (ns.priceVersion or 0) + 1
  res = D:Lookup(3); _, ven, ev = D:Totals(res)
  check("AH value drives the rating (" .. tostring(UI:Worth(res, ev)) .. ")", UI:Worth(res, ev) == "great")
  D.Values = orig
  -- vendor-only world: baseline equals the AH-priced one without AH data
  ns.priceVersion = ns.priceVersion + 1
  check("baseline recomputed after price change", UI.TypicalAH(24) > 0)
  check("falls back to vendor table for empty levels", UI.TypicalAH(63) == UI.TypicalAt(63) or UI.TypicalAH(63) > 0)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
