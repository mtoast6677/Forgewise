# 1.0.70: session loot window counts quest rewards (gold + reward items), shown apart in the tooltip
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
  local LT, D = ns.LootTracker, ns.Drops
  local NOW = 1000
  GetTime = function() return NOW end
  D.Values = function(_, id)
    if id == 2589 then return 5000, 1000, { quality = 1 } end   -- loot: AH 50s, vendor 10s
    if id == 7000 then return 40000, 8000, { quality = 3 } end  -- quest reward: AH 4g, vendor 80s
    if id == 159 then return nil, 25, { quality = 1 } end       -- vendor water
    return nil, 0
  end
  check("quest rewards on by default", LT:QuestsOn() == true)
  D:ResetSession()
  local se = D:Session()
  se.copper = 10000; se.items[2589] = 2
  local _, ah0, ven0 = LT:Totals()
  check("loot only: AH " .. ah0, ah0 == 20000)
  -- reward item line arrives just BEFORE the turn-in event (buffered)
  FIRE("CHAT_MSG_LOOT", "You receive item: |cff0070dd|Hitem:7000::|h[Blue Ring]|h|r.")
  NOW = NOW + 0.5
  FIRE("QUEST_TURNED_IN", 123, 5000, 25000)   -- 2g 50s
  local qa, qv, nq = LT:QuestTotals()
  check("quest counted", nq == 1)
  check("quest AH: gold + item " .. qa, qa == 25000 + 40000)
  check("quest vendor: gold + item " .. qv, qv == 25000 + 8000)
  local _, ah1, ven1 = LT:Totals()
  check("window AH includes quests " .. ah1, ah1 == 20000 + 65000)
  check("window vendor includes quests " .. ven1, ven1 == 10000 + 2000 + 33000)
  -- a second item right AFTER the turn-in also counts (multi-item reward)
  NOW = NOW + 1
  FIRE("CHAT_MSG_LOOT", "You receive item: |cffffffff|Hitem:159::|h[Refreshing Spring Water]|hx5.")
  check("item just after turn-in counts", (D:Session().questItems[159] or 0) == 5)
  -- a vendor purchase later is NOT a quest reward
  NOW = NOW + 60
  FIRE("CHAT_MSG_LOOT", "You receive item: |cffffffff|Hitem:159::|h[Refreshing Spring Water]|hx20.")
  NOW = NOW + 10
  check("vendor purchase later not counted", (D:Session().questItems[159] or 0) == 5)
  -- an old buffered purchase isn't claimed by a later turn-in
  FIRE("CHAT_MSG_LOOT", "You receive item: |cffffffff|Hitem:159::|h[Refreshing Spring Water]|hx3.")
  NOW = NOW + 30
  FIRE("QUEST_TURNED_IN", 124, 0, 0)
  check("stale purchase not claimed", (D:Session().questItems[159] or 0) == 5 and D:Session().quests == 2)
  -- regular loot lines aren't quest rewards
  FIRE("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2589::|h[Linen Cloth]|h.")
  check("loot lines ignored", (D:Session().questItems[2589] or 0) == 0)
  -- turning it off
  ns.settings.lootTrackerQuests = false
  local _, ah2 = LT:Totals()
  -- (the "You receive loot" line above is your loot since 1.0.75: 3 Linen now)
  check("off: window back to loot only " .. ah2, ah2 == 25000)
  ns.settings.lootTrackerQuests = true
  -- tooltip / update don't error with quests
  LT:SetShown(true)
  local F = _G.ForgewiseLootTracker
  check("no hover tooltip", F:GetScript("OnEnter") == nil)
  local rate = tostring(F.rate.text or "")
  check("bottom line is gold per hour only (" .. rate .. ")", rate:find("per hour") ~= nil and not rate:find("item") and not rate:find("quest"))
  -- hub session tab
  ns.Hub.lootTab = "session"
  check("hub session tab renders", pcall(function() ns.Hub:Open("loot") end))
  -- reset clears quests
  F:GetScript("OnMouseUp")(F, "RightButton"); StaticPopupDialogs["FORGEWISE_RESET_SESSION_LOOT"].OnAccept()
  local qa3, _, nq3 = LT:QuestTotals()
  check("reset clears quest rewards", qa3 == 0 and nq3 == 0)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
