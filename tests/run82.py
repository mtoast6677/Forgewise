# routes: no recipe too early (Tailoring 195 = Black Mageweave Gloves, Runecloth from 205); vendor steps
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
  local st = G:Step("Tailoring", 195)
  check("tailoring 195: Black Mageweave Gloves (" .. tostring(st and st.recipe) .. ")", st and st.recipe == "Black Mageweave Gloves")
  check("tailoring 204: still gloves", G:Step("Tailoring", 204).recipe == "Black Mageweave Gloves")
  check("tailoring 205: Bolt of Runecloth", G:Step("Tailoring", 205).recipe == "Bolt of Runecloth")
  -- every profession: steps are contiguous-ish, inside 1-300, crafts > 0
  for prof, route in pairs(G.ROUTES) do
    local ok, last = true, 0
    for _, s in ipairs(route) do
      if not (s[1] >= 1 and s[2] <= 300 and s[1] < s[2] and s[1] >= last and (s[4] or 1) > 0) then ok = false end
      last = s[2]
    end
    check(prof .. ": route is ordered and ends at 300 (" .. last .. ")", ok and last == 300)
  end
  -- vendor steps say where to buy the recipe
  local vend
  for _, s in ipairs(G.ROUTES["Tailoring"]) do if s[5] == "V" then vend = s end end
  if vend then
    local st2 = G:Step("Tailoring", vend[1])
    local txt = G:SourceText(st2)
    check("vendor step source text: " .. txt, txt:find("vendor:", 1, true) and txt:find(vend[6], 1, true) and not txt:find("\t", 1, true))
  else
    check("tailoring has a vendor step", false)
  end
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
