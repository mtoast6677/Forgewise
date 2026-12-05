import lupa, random
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
SENT = {}
C_ChatInfo = { SendAddonMessage = function(p, t, ch, tg) table.insert(SENT, ch .. ' ' .. t) end, RegisterAddonMessagePrefix = function() end }
function InCombatLockdown() return false end
function GetTime() return (TIME or 0) end
function IsInGuild() return false end
function strsplit(sep, s) local t = {} for p in (s .. sep):gmatch('(.-)' .. sep:gsub('%p','%%%0')) do t[#t+1] = p end return table.unpack(t) end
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
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip","FlightPaths","Rolls","RollsUI","Streaks","MMR"]:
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
L.execute(r"""return function(ns, msgs)
  FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD'); FLUSH()
  ns.settings.streakPopups = false
  for i = 1, #msgs do FIRE('CHAT_MSG_LOOT', msgs[i]) end
  FLUSH()
  local X = ns.MMR
  local function show(n) local l = X:Lines(n); local o = {} for _, x in ipairs(l) do o[#o+1] = x[1] .. ' = ' .. x[2]:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','') end print(n, '->', #o == 0 and '(none)' or table.concat(o, ' ; ')) end
  print('account me', ns.Rolls:MyAccount().mmr, 'n', ns.Rolls:MyAccount().n, 'contests', ns.Rolls:MyAccount().contests)
  show('Chris'); show('Bob')
  -- simulate an alt: wipe character scope, account should persist
  ns.char.rolls = {}
  show('Chris')
  -- receive v2 and v1 shares
  FIRE('CHAT_MSG_ADDON', 'WFDLUCK', 'M:2:1712:1388:40:12:5', 'PARTY', 'Ana')
  FIRE('CHAT_MSG_ADDON', 'WFDLUCK', 'M:1:1550:20:3:1', 'GUILD', 'Zed')
  show('Ana'); show('Zed')
  -- toggles
  ns.settings.mmrChar = false; show('Ana'); show('Bob')
  ns.settings.mmrChar = true; ns.settings.mmrAccount = false; show('Ana')
  ns.settings.mmrChar = false; show('Ana'); print('Get none:', X:Get('Ana'))
  SENT = {}; TIME = 1000; X:Broadcast(); print('sent while both off:', #SENT)
  ns.settings.mmrChar = true; ns.settings.mmrAccount = true; TIME = 2000; X:Broadcast(); print('sent:', SENT[1])
  FIRE('CHAT_MSG_ADDON', 'WFDLUCK', 'Q:2', 'WHISPER', 'Bob'); print('reply:', SENT[#SENT])
  -- meter metric
  ns.settings.luckMetric = 'mmr'; local M = ns.LuckMeter; M:Show(); M:Render()
  for _, row in ipairs(M.rows) do if row.data then print(string.format('  %-6s %-8s %s', rawget(row.name,'text'), rawget(row.label,'text') or '', rawget(row.value,'text') or '')) end end
end""")(ns, L.table_from(msgs))
