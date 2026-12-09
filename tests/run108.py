# 1.0.74: Sessions tab keeps every past session (items, coins, quest rewards, mobs)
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
  local H, D = ns.Hub, ns.Drops
  D.Values = function(_, id) if id == 2589 then return 5000, 1000, { quality = 1 } end return nil, 0 end
  local page
  for _, p in ipairs(H.PAGES) do if p.key == "loot" then page = p end end
  local function find(items, t) local r = {} for _, it in ipairs(items) do if it.t == t then r[#r+1] = it end end return r end
  local function button(items, label)
    for _, it in ipairs(items) do if it.t == "actions" then for _, b in ipairs(it.buttons) do if b[1] == label then return b end end end end
  end

  local list = D:Sessions()
  for i = #list, 1, -1 do list[i] = nil end
  -- empty session isn't kept
  D:ResetSession()
  D:ResetSession()
  check("empty sessions not saved", #D:Sessions() == 0)
  -- session 1
  local se = D:Session()
  se.start = time() - 3600; se.copper = 5000; se.items[2589] = 4; se.kills = 7
  se.mobs[123] = { corpses = 5 }
  se.questCopper = 2500; se.questItems = { [2589] = 1 }; se.quests = 1
  D:ResetSession()
  check("reset saves the session", #D:Sessions() == 1)
  local s1 = D:Sessions()[1]
  check("all data kept: items, coins, kills, mobs, quests", s1.items[2589] == 4 and s1.copper == 5000 and s1.kills == 7
      and s1.mobs[123].corpses == 5 and s1.questCopper == 2500 and s1.questItems[2589] == 1 and s1.quests == 1)
  check("has start and stop", s1.start and s1.stop and s1.stop >= s1.start)
  check("new session is empty", D:Session().copper == 0 and next(D:Session().items) == nil)
  -- session 2 ends by idle logout: stop = when you logged out
  local se2 = D:Session(); se2.copper = 100
  ns.db.drops.lastSeen = time() - 4000
  FIRE('PLAYER_ENTERING_WORLD', true, false)
  check("30+ min logged out saves the old one", #D:Sessions() == 2)
  check("its stop is the logout time", D:Sessions()[2].stop == ns.db.drops.lastSeen)

  -- tab named Sessions
  H.lootTab = "session"; H.sessView = nil; H.lootSessionView = nil
  local items = page.build()
  local seg = find(items, "segtabs")
  local names = {}
  for _, sg in ipairs(seg) do for _, t in ipairs(sg.tabs) do names[#names+1] = t[2] end end
  local all = table.concat(names, "|")
  check("loot tab is called Sessions", all:find("Sessions") ~= nil)
  check("This session / Past sessions (2)", all:find("This session") and all:find("Past sessions %(2%)"))
  check("current view has the reset button", button(items, "Reset session") ~= nil)
  -- past list, newest first
  H.sessView = "past"
  items = page.build()
  local rows = find(items, "sessrow")
  check("two past rows", #rows == 2)
  check("newest first", rows[1].idx == 2 and rows[2].idx == 1)
  check("rows render", pcall(function() H:Open("loot") end))
  -- open session 1
  H.lootSessionView = 1
  items = page.build()
  local lr = find(items, "lootrow")
  -- Coins row (1.0.77) + loot item + quest reward item
  check("past session lists coins, its items and quest reward", #lr == 3 and lr[1].coins == 5000)
  local cards = find(items, "stats")[1].cards
  check("AH value incl quests: " .. cards[1][2], cards[1][2] == ns:Money(5000 + 20000 + 2500 + 5000, true))
  check("back button", button(items, "< Back to past sessions") ~= nil)
  check("no reset button on a past session", button(items, "Reset session") == nil)
  -- delete asks first
  for i = #POPUPS, 1, -1 do POPUPS[i] = nil end
  button(items, "Delete this session")[2]()
  check("delete asks first", POPUPS[1] and POPUPS[1][1] == "FORGEWISE_DELETE_SESSION" and #D:Sessions() == 2)
  StaticPopupDialogs["FORGEWISE_DELETE_SESSION"].OnAccept({}, 1)
  check("Yes deletes that one", #D:Sessions() == 1 and D:Sessions()[1].copper == 100)
  check("back on the past list", H.lootSessionView == nil and H.sessView == "past")
  -- cap
  for i = 1, D.MAX_SESSIONS + 5 do D:Session().copper = i; D:ResetSession() end
  check("capped at " .. D.MAX_SESSIONS, #D:Sessions() == D.MAX_SESSIONS)
  check("oldest dropped first", D:Sessions()[D.MAX_SESSIONS].copper == D.MAX_SESSIONS + 5)
  -- the window's List button lands on This session
  H.sessView = "past"; H.lootSessionView = 3
  ns.LootTracker:OpenDetails()
  check("List button opens This session", H.sessView == "current" and H.lootSessionView == nil)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
