# Dungeon tab: bosses with drops, dungeon-only trash drops, Forever additions; only in instances
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local UI = ns.DropsUI
  INST = false
  IsInInstance = function() return INST, INST and "party" or "none" end
  GetInstanceInfo = function() if INST then return "Zul'Farrak", "party", 1, "Normal", 5, 0, false, 209 end return "Kalimdor", "none", 0, "", 0, 0, false, 1 end
  check("outside: no dungeon", UI.DungeonLoot() == nil)
  INST = true
  local L = UI.DungeonLoot()
  check("Zul'Farrak known", L and L.name == "Zul'Farrak")
  local names = {}
  for _, b in ipairs(L.bosses) do local c = ns.Drops:Classic(b.npc); names[c and c.name or "?"] = #b.items end
  check("Chief Ukorz is a boss with drops", (names["Chief Ukorz Sandscalp"] or 0) >= 3)
  check("Antu'sul is a boss", (names["Antu'sul"] or 0) >= 1)
  check("trash drops listed (" .. #L.trash .. ")", #L.trash >= 5)
  -- Forever-only item looted from a ZF mob shows up
  local store = ns.LootLog:Store()
  store.mobs = store.mobs or {}
  store.mobs[5650] = { i = { [274638] = 1 }, k = 3 }
  C_Item.GetItemInfo = function(id) if id == 274638 or id == "item:274638" then return "Sandfury Pauldrons", "|cff0070dd|Hitem:274638|h[Sandfury Pauldrons]|h|r", 3, 45, 40, "Armor", "Cloth", 1, "INVTYPE_SHOULDER", 1, 100, 4, 1, 1 end end
  if ns.ItemInfoCache then ns.ItemInfoCache[274638] = nil end
  SlashCmdList.WOWFORDUMMIES("dungeon")
  check("/fw dungeon opens the Dungeon tab", UI.tab == "dungeon")
  local items = {}
  UI:RenderDungeon(items)
  local hdr, boss, forever = 0, 0, false
  for _, it in ipairs(items) do
    if it.header then hdr = hdr + 1 end
    if it.boss then boss = boss + 1 end
    if it.id == 274638 then forever = true end
  end
  check("bosses section rows (" .. boss .. ")", boss >= 3)
  check("sections: bosses + trash (+ Forever) headers (" .. hdr .. ")", hdr >= 2)
  check("Forever-only blue looted here is listed", forever)
  -- leaving the dungeon hides the tab
  INST = false
  UI:Refresh()
  check("tab falls back to Drops outside", UI.tab == "drops")
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
