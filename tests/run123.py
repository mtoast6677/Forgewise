# 1.0.90: G:ScoreAs scores an item for any class/spec; ForgewiseAPI handle for companion addons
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
  check("ForgewiseAPI", ForgewiseAPI == ns)
  local G = ns.Gear
  local STATS = { ["item:900"] = { INT = 10, SPD = 20 }, ["item:901"] = { STR = 20, STA = 10 }, ["item:902"] = { HEAL = 30, MP5 = 5 }, ["item:903"] = { SPD_FIRE = 30 } }
  G.ItemStats = function(_, link) return STATS[link:match("item:%d+")] end
  C_Item.GetItemInfoInstant = function(x) return 1, "Armor", "Cloth", "INVTYPE_HEAD", 1, 4, 1 end
  local S = function(id, c, s) return G:ScoreAs("|Hitem:" .. id .. "|h", c, s, 1) end
  check("mage: spell power > strength", S(900, "MAGE", "Fire") > S(901, "MAGE", "Fire"))
  check("warrior: strength > spell power", S(901, "WARRIOR", "Arms") > S(900, "WARRIOR", "Arms"))
  check("holy priest: healing", S(902, "PRIEST", "Holy") > S(900, "PRIEST", "Holy"))
  check("fire damage: fire mage > frost mage", S(903, "MAGE", "Fire") > S(903, "MAGE", "Frost"))
  check("tank scores", S(901, "WARRIOR", "Protection") > 0)
  check("feral cat", S(901, "DRUID", "Feral (Cat)") > 0)
  check("unknown spec: first spec", S(901, "WARRIOR", "Nope") == S(901, "WARRIOR", "Arms"))
  check("unknown class: 0", S(901, "MONK", "x") == 0)
  check("no stats: 0", S(999, "MAGE", "Fire") == 0)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
