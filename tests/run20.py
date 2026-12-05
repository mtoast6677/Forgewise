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
# build a scripted dungeon: 8 loot contests, Bob rolls low and never wins; /rolls too
random.seed(4)
msgs = []
for i in range(8):
    item = f"|cff1eff00|Hitem:{9000+i}::|h[Green Thing {i}]|h|r"
    rolls = {"Bob": random.randint(1, 35), "Ana": random.randint(30, 100), "Zed": random.randint(20, 100), "Chris": random.randint(10, 90)}
    if i == 3: rolls["Bob"] = rolls["Ana"] - 2 if rolls["Ana"] - 2 > rolls["Zed"] and rolls["Ana"] - 2 > rolls["Chris"] else rolls["Bob"]   # near miss
    kind = "Need" if i % 3 else "Greed"
    for who, r in rolls.items():
        msgs.append(("LOOT", f"{kind} Roll - {r} for {item} by {'You' if who=='Chris' else who}"))
    winner = max(rolls, key=rolls.get)
    msgs.append(("LOOT", f"You won: {item}" if winner == "Chris" else f"{winner} won: {item}"))
for who, r in [("Bob", 3), ("Bob", 12), ("Ana", 99), ("Chris", 1), ("Zed", 64), ("Bob", 1)]:
    msgs.append(("SYS", f"{who} rolls {r} (1-100)"))
msgs.append(("SYS", "Ana rolls 17 (1-20)"))
L.execute("""return function(ns, msgs)
  FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD'); FLUSH()
  for i = 1, #msgs do local m = msgs[i]; FIRE(m[1] == 'LOOT' and 'CHAT_MSG_LOOT' or 'CHAT_MSG_SYSTEM', m[2]) end
  FLUSH()
  local function total(scope) local n = 0; for _, st in pairs(ns.Rolls:Scope(scope)) do n = n + st.n end; return n end
  print('as Chris  -> dungeon', total('dungeon'), '| character', total('character'), '| all chars', total('lifetime'))
  -- log onto a different character: new per-character saved table
  ns.char = { professions = {}, skipped = {} }
  FIRE('CHAT_MSG_SYSTEM', 'Bob rolls 7 (1-100)'); FIRE('CHAT_MSG_SYSTEM', 'Ana rolls 88 (1-100)'); FLUSH()
  print('as Alt    -> dungeon', total('dungeon'), '| character', total('character'), '| all chars', total('lifetime'))
  ns.LuckMeter:Show()
  ns.settings.luckScope = 'character'; ns.LuckMeter:Render()
  for i, row in ipairs(ns.LuckMeter.rows) do local r = row.data; if r then print('  character tab:', r.name, r.n .. ' rolls') end end
  SlashCmdList.WOWFORDUMMIES('luck wipe character confirm')
  print('after wipe -> character', total('character'), '| all chars', total('lifetime'))
end""")(ns, L.table_from([L.table_from(m) for m in msgs]))
