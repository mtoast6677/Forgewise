# 1.0.76: price requests ask in priority order: bags/bank > level-appropriate recipes > trade goods for your level > the rest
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
  local PS = ns.PriceShare
  UnitLevel = function() return 42 end
  -- bags: a soulbound item (skipped) and two sellable ones
  C_Container = C_Container or {}
  local BAG = { [0] = { { itemID = 9999, isBound = true }, { itemID = 5500 }, { itemID = 5501, stackCount = 4 } } }
  C_Container.GetContainerNumSlots = function(bag) return BAG[bag] and #BAG[bag] or 0 end
  C_Container.GetContainerItemInfo = function(bag, slot) return BAG[bag] and BAG[bag][slot] end
  -- bank seen by Wealth
  local c = ns.Wealth:Char(ns.LootLog.CharKey())
  c.bank = { [6600] = 2 }
  -- professions: orange, yellow, green, gray, and an unlearnable one
  ns.char.professions = { Tailoring = { skill = 200, recipes = {
      [1] = { learned = true, difficulty = 2, output = 7001, reagents = { { id = 7101, qty = 1 } } },  -- green
      [2] = { learned = true, difficulty = 0, output = 7002, reagents = { { id = 4338, qty = 2 } } },  -- orange (Mageweave)
      [3] = { learned = true, difficulty = 1, output = 7003, reagents = {} },                          -- yellow
      [4] = { learned = true, difficulty = 3, output = 7004, reagents = { { id = 7104, qty = 1 } } },  -- gray
      [5] = { learned = false, difficulty = 0, name = "Nope", output = 7005, reagents = {} },          -- can't learn
  } } }
  local oldLearn = ns.LearnInfo
  ns.LearnInfo = function(_, prof, r) return false end
  local list, tier = PS:Priority()
  ns.LearnInfo = oldLearn
  local pos = {}
  for i, id in ipairs(list) do pos[id] = pos[id] or i end
  check("bags first", pos[5500] == 1 and pos[5501] == 2)
  check("soulbound skipped", pos[9999] == nil)
  check("bank right after bags", pos[6600] == 3 and tier[6600] == 1)
  check("orange recipe before yellow before green", pos[7002] < pos[7003] and pos[7003] < pos[7001])
  check("recipe reagents included (Mageweave is tier 2)", tier[4338] == 2 and pos[4338] < pos[7003])
  check("recipes after bags", pos[7002] > pos[6600])
  check("gray recipe not in tier 2", tier[7004] ~= 2 and tier[7104] ~= 2)
  check("unlearnable recipe not in tier 2", tier[7005] ~= 2)
  -- level 42 trade goods: Mageweave, Iron Ore, Elemental Fire; not Linen or Runecloth
  check("Iron Ore for level 42", tier[2772] == 3)
  check("Elemental Fire for level 42", tier[7068] == 3)
  check("Silk for level 42", tier[4306] == 3)
  check("Linen not for level 42", tier[2589] == nil or tier[2589] == 4)
  check("Runecloth not for level 42", tier[14047] == nil or tier[14047] == 4)
  local lastRecipe, firstGood = 0, math.huge
  for i, id in ipairs(list) do
    if tier[id] == 2 then lastRecipe = i end
    if tier[id] == 3 and i < firstGood then firstGood = i end
  end
  check("trade goods after recipes", firstGood > lastRecipe)
  -- the rest at the end
  local lastGood, firstRest = 0, math.huge
  for i, id in ipairs(list) do
    if tier[id] == 3 then lastGood = i end
    if tier[id] == 4 and i < firstRest then firstRest = i end
  end
  check("everything else last", firstRest == math.huge or firstRest > lastGood)

  -- level 10 gets Linen and Copper
  UnitLevel = function() return 10 end
  local _, t10 = PS:Priority()
  check("level 10: Linen and Copper Ore", t10[2589] == 3 and t10[2770] == 3 and t10[4338] ~= 3)

  -- Wanted keeps the order and stops at the limit
  UnitLevel = function() return 42 end
  Auctionator = nil
  local w = PS:Wanted(5)
  check("Wanted keeps priority order", #w == 5 and w[1] == 5500 and w[2] == 5501 and w[3] == 6600)
  -- first request message starts with the bag items
  local msgs = PS:EncodeRequests(PS:Wanted(400))
  local first = PS:DecodeRequest(msgs[1])
  check("first request message starts with your bags", first[1] == 5500 and first[2] == 5501)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
