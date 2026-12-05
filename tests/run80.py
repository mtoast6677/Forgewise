# luck meter loot value: per-player totals from "receives loot" lines, max(vendor, AH)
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
  local R = ns.Rolls
  local function L(id, name) return "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r" end
  AH[4306] = { 2000, 0 }   -- silk sells for 20s on the AH (vendor 1s 50c)
  -- me: 3 silk (AH beats vendor), troll sweat (vendor only)
  FIRE("CHAT_MSG_LOOT", "You receive loot: " .. L(4306, "Silk Cloth") .. "x3.")
  FIRE("CHAT_MSG_LOOT", "You receive loot: " .. L(1520, "Troll Sweat") .. ".")
  -- a groupmate with a first and last name
  FIRE("CHAT_MSG_LOOT", "Frank Tuddrussel receives loot: " .. L(1520, "Troll Sweat") .. "x2.")
  local me = UnitName("player")
  local cut = 1 - (ns.settings.ahCut or 0.05)
  local mine = R:Scope("dungeon")[me]
  local want = math.floor(2000 * cut) * 3 + 71
  check("my loot value = 3 silk at AH + sweat at vendor (" .. tostring(mine and mine.lootValue) .. " vs " .. want .. ")", mine and mine.lootValue == want)
  check("item count 4", mine and mine.lootItems == 4)
  local fr = R:Scope("dungeon")["Frank Tuddrussel"]
  check("groupmate with two-part name tracked (" .. tostring(fr and fr.lootValue) .. ")", fr and fr.lootValue == 142)
  check("also kept per character and lifetime", (R:Scope("character")[me] or {}).lootValue == want and (R:Scope("lifetime")[me] or {}).lootValue == want)
  -- shows up in rows even without rolls, ranked by value
  local rows = R:Rows("dungeon", "value")
  check("value metric ranks me first", rows[1] and rows[1].name == me and rows[1].lootValue == want)
  -- meter text
  local M = ns.LuckMeter
  M:Show(); ns.settings.luckSimple = true; M:Render()
  check("short money: 85g", M.ShortMoney(850000):find("85", 1, true) ~= nil)
  -- setting off: not counted
  ns.settings.luckLootValue = false
  FIRE("CHAT_MSG_LOOT", "You receive loot: " .. L(1520, "Troll Sweat") .. ".")
  check("setting off: not counted", R:Scope("dungeon")[me].lootValue == want)
  ns.settings.luckLootValue = true
  -- roll lines still parse
  local ok = pcall(FIRE, "CHAT_MSG_LOOT", "Greed Roll - 33 for " .. L(4306, "Silk Cloth") .. " by Frank Tuddrussel")
  check("roll lines still handled", ok)
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
