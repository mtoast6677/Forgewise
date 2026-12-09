# 1.0.75: sessions count only what YOU received; party members' loot is kept apart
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
  local H, D, LT = ns.Hub, ns.Drops, ns.LootTracker
  D.Values = function(_, id)
    if id == 2589 then return 5000, 1000, { quality = 1 } end
    if id == 4306 then return 20000, 2000, { quality = 1 } end
    return nil, 0
  end
  D:ResetSession()
  local list = D:Sessions(); for i = #list, 1, -1 do list[i] = nil end

  -- a group corpse: the loot window shows 2 Linen, 1 Silk and 10s, but you only get 1 Linen + your 2s50c share
  GetNumLootItems = function() return 3 end
  local GUID = "Creature-0-0-0-0-1234-0000000001"
  GetLootSourceInfo = function(slot) return GUID, 1 end
  GetLootSlotType = function(slot) return slot == 3 and 2 or 1 end
  GetLootSlotInfo = function(slot) if slot == 3 then return nil, "10 Silver", 1 end return nil, "x", slot == 1 and 2 or 1 end
  GetLootSlotLink = function(slot) if slot == 1 then return "|Hitem:2589::|h[Linen Cloth]|h" elseif slot == 2 then return "|Hitem:4306::|h[Silk Cloth]|h" end end
  FIRE("LOOT_READY")
  local se = D:Session()
  check("loot window alone adds nothing to your loot", next(se.items) == nil and (se.copper or 0) == 0)
  check("corpse still counted", se.mobs[1234] and se.mobs[1234].corpses == 1)

  FIRE("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2589::|h[Linen Cloth]|h.")
  FIRE("CHAT_MSG_MONEY", "Your share of the loot is 2 Silver, 50 Copper.")
  FIRE("CHAT_MSG_LOOT", "Ella Brightwood receives loot: |cffffffff|Hitem:2589::|h[Linen Cloth]|h.")
  FIRE("CHAT_MSG_LOOT", "Tomas Reed receives loot: |cffffffff|Hitem:4306::|h[Silk Cloth]|hx2.")
  check("your items: 1 Linen", se.items[2589] == 1 and se.items[4306] == nil)
  check("your coins: your share only (" .. tostring(se.copper) .. ")", se.copper == 250)
  check("party kept apart", se.party["Ella Brightwood"][2589] == 1 and se.party["Tomas Reed"][4306] == 2)
  local _, ah = LT:Totals()
  check("window = yours only (" .. ah .. ")", ah == 250 + 5000)

  -- solo: "You loot" money
  FIRE("CHAT_MSG_MONEY", "You loot 1 Silver")
  check("solo coins counted", se.copper == 350)

  -- Sessions tab: Your loot / Party loot (2 players)
  local page
  for _, p in ipairs(H.PAGES) do if p.key == "loot" then page = p end end
  H.lootTab = "session"; H.sessView = "current"; H.lootSessionView = nil; H.sessWho = nil
  local items = page.build()
  local tabs = ""
  for _, it in ipairs(items) do if it.t == "segtabs" then for _, t in ipairs(it.tabs) do tabs = tabs .. t[2] .. "|" end end end
  check("Your loot / Party loot (2 players) tabs", tabs:find("Your loot") and tabs:find("Party loot %(2 players%)"))
  H.sessWho = "party"
  items = page.build()
  local heads, rows = {}, 0
  for _, it in ipairs(items) do
    if it.t == "header" then heads[#heads+1] = it.text end
    if it.t == "lootrow" then rows = rows + 1 end
  end
  check("party view: one section per player", #heads == 2 and heads[1]:find("Tomas Reed") and heads[2]:find("Ella Brightwood"))
  check("party view rows", rows == 2)
  check("party tab survives a re-render", (function() page.build(); return H.sessWho == "party" end)())
  check("renders", pcall(function() H:Open("loot") end))
  H.sessWho = nil

  -- reset saves party loot with the session
  D:ResetSession()
  local s1 = D:Sessions()[1]
  check("past session keeps party loot", s1 and s1.party and s1.party["Tomas Reed"][4306] == 2)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
