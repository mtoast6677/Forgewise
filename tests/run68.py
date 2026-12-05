# routes skip steps whose recipe the game shows as grey
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local G = ns.Guides
  ns.char.professions = { Tailoring = { skill = 143, recipes = {} } }
  local p = ns.char.professions.Tailoring
  local a = G:Step("Tailoring", 143)
  check("step 141-147 is Bolt of Mageweave (" .. tostring(a and a.recipe) .. ")", a and a.recipe == "Bolt of Mageweave")
  p.recipes[3865] = { name = "Bolt of Mageweave", learned = true, difficulty = 1 }
  check("yellow in game: still Bolt", G:Step("Tailoring", 143).recipe == "Bolt of Mageweave")
  p.recipes[3865].difficulty = 3
  local b = G:Step("Tailoring", 143)
  check("grey in game: moves to next step (" .. tostring(b and b.recipe) .. ")", b and b.recipe ~= "Bolt of Mageweave" and b.skippedGrey and b.skippedGrey[1] == "Bolt of Mageweave")
  local n = G:Step("Tailoring", 143, 1)
  check("next step follows on", n and n.index == b.index + 1)
  check("picks panel route still builds", pcall(function() ns.Highlight:ComputeGuide("Tailoring") end))
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
