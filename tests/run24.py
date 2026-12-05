import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
QUEUE = {}
C_Timer = { After = function(d, fn) if d < 100 then table.insert(QUEUE, fn) end end }
function FLUSH() for _ = 1, 6 do local q = QUEUE; QUEUE = {}; for _, f in ipairs(q) do f() end end end
RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
LOOT_ROLL_ROLLED_NEED = "Need Roll - %d for %s by %s"
LOOT_ROLL_ROLLED_GREED = "Greed Roll - %d for %s by %s"
LOOT_ROLL_WON = "%s won: %s"; LOOT_ROLL_YOU_WON = "You won: %s"; YOU = "You"
function UnitName(u) if u == "player" then return "Chris" end local m = { party1="Bob", party2="Ana", party3="Zed" }; return m[u] end
function UnitExists(u) return u == "player" or u == "party1" or u == "party2" or u == "party3" end
function UnitClass(u) return "PRIEST", "PRIEST" end
function IsInRaid() return false end
function IsInGroup() return true end
function Ambiguate(n) return n end
function GetInstanceInfo() return "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 end
SOUNDKIT = { UI_EPICLOOT_TOAST = 31578, IG_QUEST_FAILED = 847 }
SOUNDS = {}
function PlaySound(id, ch) table.insert(SOUNDS, id .. "@" .. ch); return true end
''')
ns = L.table()
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip","FlightPaths","Rolls","RollsUI","Streaks"]:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
L.execute(r'''return function(ns)
  FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD'); FLUSH()
  local n = 0
  local function contest(players, winner)   -- players: {name, roll}
    n = n + 1
    local item = "|Hitem:" .. (5000 + n) .. "|h[Item " .. n .. "]|h"
    for _, p in ipairs(players) do FIRE('CHAT_MSG_LOOT', ("Need Roll - %d for %s by %s"):format(p[2], item, p[1] == "Chris" and "You" or p[1])) end
    FIRE('CHAT_MSG_LOOT', winner == "Chris" and ("You won: " .. item) or (winner .. " won: " .. item))
  end
  local function toasts(label)
    FLUSH()
    local t = _G.WoWForDummiesStreakToast
    print(label .. ' -> popup: ' .. (t and rawget(t, 'shown') and (rawget(t.title, 'text') .. ' | ' .. rawget(t.sub, 'text')) or 'none') .. ' | sounds: ' .. table.concat(SOUNDS, ','))
    SOUNDS = {}
    if t and rawget(t, 'shown') then t.outro:GetScript('OnFinished')(); t.shown = false end
  end
  for i = 1, 3 do contest({{"Chris", 40}, {"Bob", 60}}, "Bob") end
  toasts('3 straight 1v1 losses (12.5%)')
  contest({{"Chris", 10}, {"Bob", 60}}, "Bob")
  toasts('4th straight loss (6.3%)')
  contest({{"Chris", 90}, {"Bob", 10}, {"Ana", 20}, {"Zed", 30}}, "Chris")
  toasts('1 win vs 3 others (25%)')
  contest({{"Chris", 95}, {"Bob", 10}, {"Ana", 20}, {"Zed", 30}}, "Chris")
  toasts('2nd straight win vs 3 others (6.3%)')
  for _, r in ipairs({12, 7}) do FIRE('CHAT_MSG_SYSTEM', ('Chris rolls %d (1-100)'):format(r)) end
  toasts('/roll 12, 7')
  FIRE('CHAT_MSG_SYSTEM', 'Chris rolls 3 (1-100)')
  toasts('/roll 3 (3 cold rolls in a row)')
  FIRE('CHAT_MSG_SYSTEM', 'Bob rolls 2 (1-100)'); FIRE('CHAT_MSG_SYSTEM', 'Bob rolls 5 (1-100)'); FIRE('CHAT_MSG_SYSTEM', 'Bob rolls 9 (1-100)')
  toasts('Bob 3 cold rolls (streaks: me only)')
  SlashCmdList.WOWFORDUMMIES('luck popups')
  for _, r in ipairs({98, 99, 97}) do FIRE('CHAT_MSG_SYSTEM', ('Chris rolls %d (1-100)'):format(r)) end
  toasts('popups OFF, 3 hot rolls')
  SlashCmdList.WOWFORDUMMIES('luck popups'); SlashCmdList.WOWFORDUMMIES('luck sound')
  ns.Streaks:Test('lucky')
  toasts('sound OFF, preview')
  -- options menu toggles
  local o = ns.LuckMeter.opts; ns.LuckMeter:Show(); o:Show(); o:GetScript('OnShow')(o)
  local labels = {} for _, it in ipairs(o.items) do labels[#labels+1] = rawget(it.t, 'text') .. (it.o.get and (it.o.get() and ' [x]' or ' [ ]') or '') end
  print('options menu: ' .. table.concat(labels, ' · '))
end''')(ns)
