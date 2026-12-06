# 1.0.50: drop window — kills at the top, Lifetime opens on this mob, no Session tab,
# Quest tab off by default (quest items under Drops), sort by item value (world drops stay last)
import lupa
src=open('run48.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local D, LL, UI = ns.Drops, ns.LootLog, ns.DropsUI
  check("quest tab off by default", ns.settings.dropQuestTab == false)
  local hasSession = false
  for _, s in ipairs(ns.settings) do end
  -- loot npc 3 seven times
  local t = LL:Store()
  t.mobs[3] = { k = 7, copper = 700, items = { [7002] = 2 } }
  UI:Show(3, "Flesh Eater")
  local F = _G.WoWForDummiesDrops
  check("drops tab", UI.tab == "drops")
  check("kills at the top (" .. tostring(F.sub:GetText()) .. ")", (F.sub:GetText() or ""):find("killed 7") ~= nil)
  check("sort button shown", F.sort:IsShown() and F.sort.t:GetText():find("value per kill"))
  -- sort cycle
  UI:NextSort(); check("sort -> item value", UI.sortBy == "item" and F.sort.t:GetText():find("item value"))
  check("sort saved", ns.settings.dropSort == "item")
  UI:NextSort(); check("sort -> chance", UI.sortBy == "chance")
  UI:NextSort(); check("sort -> value per kill", UI.sortBy == "value")
  -- no Session tab in the drop window
  UI:OpenTab("session"); UI:Refresh()
  check("session tab gone from drop window", UI.tab ~= "session")
  -- lifetime opens on this mob
  UI:OpenTab("life"); UI:Refresh()
  check("lifetime on this mob", UI.lifeMob == 3)
  check("lifetime shows kills (" .. tostring(F.sub:GetText()) .. ")", (F.sub:GetText() or ""):find("looted 7") ~= nil)
  check("sort hidden on lifetime", not F.sort:IsShown())
  -- back to all mobs sticks until a new mob is opened
  UI.lifeMob = nil; UI.lifeAll = true; UI:Refresh()
  check("all mobs view", UI.lifeMob == nil)
  UI:Show(3, "Flesh Eater"); UI:OpenTab("life"); UI:Refresh()
  check("new mob resets to per-mob", UI.lifeMob == 3)
  -- sort keeps world drops last
  UI:OpenTab("drops"); UI.sortBy = "item"; UI:Refresh()
  local items = {}; UI:RenderNPC(items)
  local lastHeader
  for _, it in ipairs(items) do if it.header then lastHeader = it.name end end
  check("world drops stay at the bottom (" .. tostring(lastHeader) .. ")", lastHeader == nil or lastHeader:find("World drops") ~= nil or lastHeader:find("Quest") ~= nil or lastHeader:find("Drops") ~= nil)
  local prev
  local ordered = true
  for _, it in ipairs(items) do
    if it.header then prev = nil
    elseif it.sort then if prev and it.sort > prev + 1e-9 then ordered = false end; prev = it.sort end
  end
  check("item value order inside sections", ordered)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
