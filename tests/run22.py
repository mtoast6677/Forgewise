import lupa, random
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
QUEUE = {}
C_Timer = { After = function(d, fn) if d < 100 then table.insert(QUEUE, fn) end end }
function FLUSH() for _ = 1, 5 do local q = QUEUE; QUEUE = {}; for _, f in ipairs(q) do f() end end end
RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
LOOT_ROLL_ROLLED_NEED = "Need Roll - %d for %s by %s"
LOOT_ROLL_ROLLED_GREED = "Greed Roll - %d for %s by %s"
LOOT_ROLL_WON = "%s won: %s"
LOOT_ROLL_YOU_WON = "You won: %s"
YOU = "You"
function UnitName(u) if u == "player" then return "Chris" end local m = { party1="Bob", party2="Ana", party3="Zed" }; return m[u] end
function UnitExists(u) return u == "player" or u == "party1" or u == "party2" or u == "party3" end
function UnitClass(u) local m = { player="PRIEST", party1="WARRIOR", party2="MAGE", party3="ROGUE" }; return m[u], m[u] end
function IsInRaid() return false end
function IsInGroup() return true end
function Ambiguate(n) return n end
function GetInstanceInfo() return "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 end
RAID_CLASS_COLORS = { PRIEST={r=1,g=1,b=1}, WARRIOR={r=.78,g=.61,b=.43}, MAGE={r=.25,g=.78,b=.92}, ROGUE={r=1,g=.96,b=.41} }
function FrameClass:GetWidth() return 300 end
SENT = {}
function SendChatMessage(msg, ch) table.insert(SENT, ch .. ": " .. msg) end
''')
ns = L.table()
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip","FlightPaths","Rolls","RollsUI"]:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)

def item(i): return f"|cff1eff00|Hitem:{9100+i}::|h[Thing {i}]|h|r"
msgs = []
# 1) only Chris needs; Bob/Ana greed
msgs += [("LOOT", f"Need Roll - 12 for {item(1)} by You"), ("LOOT", f"Greed Roll - 90 for {item(1)} by Bob"), ("LOOT", f"Greed Roll - 70 for {item(1)} by Ana"), ("LOOT", f"You won: {item(1)}")]
# 2) Chris + Bob need (Bob wins), Ana greeds
msgs += [("LOOT", f"Need Roll - 40 for {item(2)} by You"), ("LOOT", f"Need Roll - 42 for {item(2)} by Bob"), ("LOOT", f"Greed Roll - 99 for {item(2)} by Ana"), ("LOOT", f"Bob won: {item(2)}")]
# 3) all three greed (Ana wins)
msgs += [("LOOT", f"Greed Roll - 30 for {item(3)} by You"), ("LOOT", f"Greed Roll - 20 for {item(3)} by Bob"), ("LOOT", f"Greed Roll - 77 for {item(3)} by Ana"), ("LOOT", f"Ana won: {item(3)}")]
# 4) only Bob greeds (others passed)
msgs += [("LOOT", f"Greed Roll - 5 for {item(4)} by Bob"), ("LOOT", f"Bob won: {item(4)}")]
L.execute("""return function(ns, msgs)
  FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD'); FLUSH()
  for i = 1, #msgs do local m = msgs[i]; FIRE('CHAT_MSG_LOOT', m[2]) end
  FLUSH()
  for _, name in ipairs({'Chris','Bob','Ana'}) do
    local r = ns.Rolls:Summary(ns.Rolls:Scope('dungeon')[name])
    print(string.format('%-5s contests %d won %d (fair %.2f) | uncontested %d | outranked %d | need %d greed %d (%.0f%% need)',
      name, r.contests, r.wins, r.exp, r.uncontested, r.outranked, r.needRolls, r.greedRolls, (r.needShare or 0) * 100))
  end
  ns.LuckMeter:Show(); ns.LuckMeter:Render()
  local menu = ns.LuckMeter.menu
  -- open the dropdown, pick "Need vs greed"
  menu:Show(); menu:GetScript('OnShow')(menu)
  local labels = {}
  for _, it in ipairs(menu.items) do labels[#labels+1] = rawget(it.name,'text') .. ' (' .. rawget(it.desc,'text') .. ')' end
  print('dropdown items:'); for _, l in ipairs(labels) do print('  ' .. l) end
  menu.items[3]:GetScript('OnClick')(menu.items[3])
  print('picked ->', ns.settings.luckMetric, '| menu open:', rawget(menu,'shown'))
  print('--- Need vs greed view')
  for i, row in ipairs(ns.LuckMeter.rows) do local r = row.data; if r then print('  ' .. i .. '. ' .. r.name .. '  ' .. (rawget(row.value, 'text') or '')) end end
  print('--- Chris tooltip')
  GameTooltip.lines = {}
  GameTooltip.AddDoubleLine = function(self, a, b) table.insert(GameTooltip.lines, a .. '  ||  ' .. b) end
  GameTooltip.AddLine = function(self, a) table.insert(GameTooltip.lines, a) end
  for _, row in ipairs(ns.LuckMeter.rows) do if row.data and row.data.name == 'Chris' then ns.LuckMeter:Tooltip(row) end end
  for _, l in ipairs(GameTooltip.lines) do if l:find('%S') then print('  ' .. l) end end
end""")(ns, L.table_from([L.table_from(m) for m in msgs]))
