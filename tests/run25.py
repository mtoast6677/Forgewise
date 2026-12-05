import lupa, random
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
function PlaySound() return true end
function FrameClass:GetWidth() return 300 end
function FrameClass:HasFocus() return rawget(self, "focus") end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
function date(f, t) return "11/25" end
''')
ns = L.table()
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip","FlightPaths","Rolls","RollsUI","Streaks"]:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
random.seed(7)
items = {9001: "Smite's Mighty Hammer", 9002: "Cookie's Tenderizer", 9003: "Blackened Defias Belt", 9004: "Cape of the Brotherhood"}
msgs = []
for i in range(14):
    iid = list(items)[i % 4]
    link = f"|cff1eff00|Hitem:{iid}::|h[{items[iid]}]|h|r"
    rolls = {"Chris": random.randint(1, 60), "Bob": random.randint(20, 100), "Ana": random.randint(10, 100), "Zed": random.randint(30, 100)}
    for who, r in rolls.items():
        msgs.append(f"Need Roll - {r} for {link} by {'You' if who == 'Chris' else who}")
    w = max(rolls, key=rolls.get)
    msgs.append(f"You won: {link}" if w == "Chris" else f"{w} won: {link}")
L.execute(r'''return function(ns, msgs)
  FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD'); FLUSH()
  ns.settings.streakPopups = false
  for i = 1, #msgs do FIRE('CHAT_MSG_LOOT', msgs[i]) end
  FLUSH()
  local M = ns.LuckMeter
  M:Show(); M:Render()
  local function dump(label)
    print('=== ' .. label .. ' | title: ' .. (rawget(M.search.hint, 'text') or ''))
    for i, row in ipairs(M.rows) do if row.data then
      print(string.format('  %-14s %-8s %s', rawget(row.name,'text'), rawget(row.label,'text') or '', rawget(row.value,'text') or '')) end end
  end
  dump('default view: ' .. ns.settings.luckMetric)
  for _, f in ipairs(ALLFRAMES) do end
  -- footer text
  local function footer() return rawget(M.footer, 'text') end
  print('  footer:', footer())
  -- search: type "cape"
  local s = M.search; rawset(s, 'focus', true); s:SetText('cape'); s:GetScript('OnTextChanged')(s, true)
  print('--- suggestions for "cape"')
  -- find suggestion frame entries
  for _, f in ipairs(ALLFRAMES) do local e = rawget(f, 'entries'); if e then for _, x in ipairs(e) do print('   ', x.label, x.right) end end end
  s:GetScript('OnEnterPressed')(s)
  dump('tracking item')
  print('  footer:', footer())
  -- search an item that has never dropped and watch it
  rawset(s, 'focus', true); s:SetText('Blue Dragon Robe'); s:GetScript('OnTextChanged')(s, true); s:GetScript('OnEnterPressed')(s)
  M:Render()
  print('  empty:', rawget(M.empty, 'text'))
  ns.settings.streakPopups = true
  ns.Rolls:ToggleWatch(ns.settings.luckItem)
  FIRE('CHAT_MSG_LOOT', 'Need Roll - 50 for |cff0070dd|Hitem:9999::|h[Blue Dragon Robe]|h|r by Bob'); FLUSH()
  local t = _G.WoWForDummiesStreakToast
  print('  watched drop popup:', t and rawget(t.title, 'text'), '|', t and rawget(t.sub, 'text'))
end''')(ns, L.table_from(msgs))
