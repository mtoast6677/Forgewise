# 1.0.98: loot rolls window shows each drop once (roll frame + loot history + chat merge, even after it finished)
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
  local RW = ns.RollWatch
  local T = 100
  GetTime = function() return T end
  local function clear() for i = #RW.live, 1, -1 do table.remove(RW.live, i) end end
  local LIB = "|cff1eff00|Hitem:22401::|h[Libram of Rapidity]|h|r"
  local BELT = "|cff1eff00|Hitem:15529::|h[Bloodlust Belt]|h|r"
  local function count(link) local n = 0; for _, d in ipairs(RW.live) do if d.link == link then n = n + 1 end end; return n end
  local ROLLS = { [1] = LIB, [2] = BELT, [3] = BELT }
  GetLootRollItemLink = function(id) return ROLLS[id] end
  local HIST = {}
  C_LootHistory = { GetSortedInfoForDrop = function(enc, list) return HIST[list] end, GetLootHistoryTime = function() return T * 1000 end }
  clear()
  -- roll frame, then loot history finishes it, then chat says who won
  FIRE("START_LOOT_ROLL", 1, 60000)
  HIST[11] = { itemHyperlink = LIB, rollInfos = { { playerName = "Severin Nightfall", state = 3, roll = 4 } }, winner = { playerName = "Severin Nightfall" } }
  FIRE("LOOT_HISTORY_UPDATE_DROP", 1, 11)
  T = T + 2
  RW:SetWinner(LIB, "Severin Nightfall")
  RW:SetChoice(LIB, "Severin Nightfall", "greed", 4)
  check("Libram shown once (" .. count(LIB) .. ")", count(LIB) == 1)
  -- history first, roll frame later
  clear()
  HIST[12] = { itemHyperlink = BELT, rollInfos = { { isSelf = true, state = 3, roll = 5 } }, winner = { isSelf = true } }
  FIRE("LOOT_HISTORY_UPDATE_DROP", 1, 12)
  FIRE("START_LOOT_ROLL", 2, 60000)
  check("Belt shown once (" .. count(BELT) .. ")", count(BELT) == 1)
  -- two of the same item really dropped: two rows
  clear()
  FIRE("START_LOOT_ROLL", 2, 60000)
  FIRE("START_LOOT_ROLL", 3, 60000)
  check("two real belts: two rows", count(BELT) == 2)
  HIST[21] = { itemHyperlink = BELT, rollInfos = {} }
  HIST[22] = { itemHyperlink = BELT, rollInfos = {} }
  FIRE("LOOT_HISTORY_UPDATE_DROP", 1, 21)
  FIRE("LOOT_HISTORY_UPDATE_DROP", 1, 22)
  check("their history joins them, still two", count(BELT) == 2)
  FIRE("LOOT_HISTORY_UPDATE_DROP", 1, 21)
  check("repeat updates don't add rows", count(BELT) == 2)
  -- the same item much later is a new drop
  clear()
  FIRE("START_LOOT_ROLL", 1, 60000)
  RW:SetWinner(LIB, "Someone Else")
  T = T + 600
  HIST[31] = { itemHyperlink = LIB, rollInfos = {} }
  FIRE("LOOT_HISTORY_UPDATE_DROP", 2, 31)
  local fresh
  for _, d in ipairs(RW.live) do if d.link == LIB and not d.winner then fresh = d end end
  check("same item 10 min later: a new row, not the old result", fresh ~= nil)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
