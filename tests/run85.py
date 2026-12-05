# loot history per player: totals, runs, best drops; hub Loot > Players tab
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  ns.settings.rolls = true
  FrameClass.SetShown = function(self, v) if v then self:Show() else self:Hide() end end
  local R = ns.Rolls
  local function L(id, n) return "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. n .. "]|h|r" end
  AH[4306] = { 2000, 0 }
  FIRE("CHAT_MSG_LOOT", "Frank Tuddrussel receives loot: " .. L(4306, "Silk Cloth") .. "x5.")
  FIRE("CHAT_MSG_LOOT", "Frank Tuddrussel receives loot: " .. L(1520, "Troll Sweat") .. ".")
  FIRE("CHAT_MSG_LOOT", "Cold Skis receives loot: " .. L(1520, "Troll Sweat") .. ".")
  local list = R:LootPlayers()
  check("two players, most first", #list == 2 and list[1].name == "Frank Tuddrussel")
  local f = list[1]
  check("totals and items", f.value > 0 and f.items == 6)
  check("one run", f.runs == 1)
  check("best drops kept, best first", f.best and #f.best == 2 and f.best[1].v >= f.best[2].v and f.best[1].l:find("Silk", 1, true))
  -- new run counts
  R:ResetDungeon("Maraudon", 349); ns.Rolls:Scope("dungeon")
  local d = ns.db.rolls and ns.db.rolls.dungeon
  if d then d.started = (d.started or 0) + 100 end
  FIRE("CHAT_MSG_LOOT", "Frank Tuddrussel receives loot: " .. L(1520, "Troll Sweat") .. ".")
  check("second run counted (" .. tostring(R:LootPlayers()[1].runs) .. ")", R:LootPlayers()[1].runs == 2)
  check("search", #R:LootPlayers("cold") == 1)
  -- survives a session reset (history is account-wide)
  R:ResetSession()
  check("history survives session reset", #R:LootPlayers() == 2)
  -- hub tab renders
  ns.Hub:Open("loot"); ns.Hub.lootTab = "players"
  local ok, e = pcall(function() ns.Hub:Render() end)
  check("hub Loot > Players renders " .. tostring(e or ""), ok)
  local found = false
  for _, fr in ipairs(ALLFRAMES) do if fr.c and fr.c[1] and fr.c[1].GetText and (fr.c[1]:GetText() or ""):find("Frank Tuddrussel", 1, true) then found = true end end
  check("Frank listed in the tab", found)
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
