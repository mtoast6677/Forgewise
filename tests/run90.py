# 1.0.51: solo kills with nothing to loot count as empty corpses (value per kill isn't inflated);
# the drop window shows kills and corpses looted separately
import lupa
src=open('run48.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local D = ns.Drops
  ns.settings.dropBlend = true
  HASLOOT = {}
  CanLootUnit = function(g) return HASLOOT[g] or false, true end
  local guid = "Creature-0-1-2-3-3-000AAA"
  -- simulate an empty corpse, then a looted one
  D:CheckEmpty(guid, 3)
  local s = ns.db.drops or {}
  local e
  for _, st in pairs({ ns.db.drops, ns.char and ns.char.drops }) do if st and st.own and st.own[3] then e = st.own[3] end end
  check("empty corpse counted", e and e.k == 1 and e.empty == 1)
  D:CheckEmpty(guid, 3)
  check("not counted twice", e.k == 1)
  -- second kill: had loot -> CheckEmpty does nothing
  local g2 = "Creature-0-1-2-3-3-000BBB"
  HASLOOT[g2] = true
  D:CheckEmpty(g2, 3)
  check("corpse with loot not counted as empty", e.k == 1)
  -- rate halves: 1 drop in 2 corpses
  local function link(id, name) return "|cff0070dd|Hitem:" .. id .. "::::::::|h[" .. name .. "]|h|r" end
  LOOT = { { guid = g2, link = link(7002, "Shiny Blue Blade") } }
  FIRE("LOOT_READY")
  check("looted corpse counted", e.k == 2 and e.i[7002] == 1)
  -- the empty one turns out to have loot after all: undone and recounted once
  LOOT = { { guid = guid, link = link(7000, "Broken Fang") } }
  FIRE("LOOT_READY")
  check("false empty undone (k=" .. e.k .. ", empty=" .. tostring(e.empty) .. ")", e.k == 2 and e.empty == 0 and e.i[7000] == 1)
  -- secret answer: skipped
  CanLootUnit = function() return SECRET end
  issecretvalue = function(v) return v == SECRET end
  SECRET = {}
  D:CheckEmpty("Creature-0-1-2-3-3-000CCC", 3)
  check("secret answer skipped", e.k == 2)
  issecretvalue = nil
  -- window line
  ns.DropsUI:Show(3, "Flesh Eater")
  local F = _G.WoWForDummiesDrops
  check("kills and looted shown (" .. tostring(F.sub:GetText()) .. ")", (F.sub:GetText() or ""):find("killed %d+") and (F.sub:GetText() or ""):find("looted %d+"))
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
