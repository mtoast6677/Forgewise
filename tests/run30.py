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
LOOT_ROLL_YOU_WON_NO_SPAM_GREED = 'You won: %s |cff818181(Greed - %d)|r'
LOOT_ROLL_WON_NO_SPAM_NEED = '%1$s won: %3$s |cff818181(Need - %2$d)|r'
NEED='Need'
Enum = Enum or {}
Enum.EncounterLootDropRollState = { NeedMainSpec=0, NeedOffSpec=1, Transmog=2, Greed=3, NoRoll=4, Pass=5 }
HIST = {}
C_LootHistory = { GetSortedInfoForDrop = function(e, l) return HIST[l] end }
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
for case in [("party frames say first name, loot says First Last", '{player="Huge",party1="Bob",party2="Ana",party3="Zed"}', '{bob="Bob Stalagg",ana="Ana Skeram"}'),
             ("full names everywhere", '{player="Huge",party1="Bob Stalagg",party2="Ana Skeram",party3="Zed Quill"}', '{bob="Bob Stalagg",ana="Ana Skeram"}'),
             ("first names everywhere", '{player="Huge",party1="Bob",party2="Ana",party3="Zed"}', '{bob="Bob",ana="Ana"}')]:
  print("### " + case[0])
  L.execute("PARTY = " + case[1] + "; LOOTNAME = " + case[2] + "; HIST = {}; C_LootHistory = { GetSortedInfoForDrop = function(e, l) return HIST[l] end }")
  for k in list(ns.keys()): pass
  L.execute(r"""return function(ns)
  FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  -- cross-realm LFG group: Huge (you), Bob-Stalagg, Ana-Skeram, Zed (same realm)
  local FULL = PARTY
  UnitName = function(u) return FULL[u] end
  GetUnitName = function(u, realm) return FULL[u] end
  UnitIsUnit = function(a, b) return a == b end
  if not ns.loaded then FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true); FLUSH(); ns.loaded = true end
  ns.Rolls:ResetDungeon(nil, nil)
  ns.settings.streakPopups = false
  local L1 = '|cff1eff00|Hitem:9001::|h[A]|h|r'
  HIST[1] = { itemHyperlink = L1, startTime = math.random(1e9), winner = { playerName = LOOTNAME.bob },
    rollInfos = { { playerName='Huge', isSelf=true, roll=20, state=3 }, { playerName=LOOTNAME.bob, roll=88, state=3 }, { playerName=LOOTNAME.ana, roll=50, state=3 } } }
  FIRE('LOOT_HISTORY_UPDATE_DROP', 1, 1); FLUSH()
  local M = ns.LuckMeter
  for _, metric in ipairs({ 'winall' }) do
    ns.settings.luckMetric = metric; ns.settings.luckScope = 'dungeon'; M:Show(); M:Render()
    print('== ' .. metric)
    for _, row in ipairs(M.rows) do if row.data and row:IsShown() ~= false then print(string.format('  %-28s %s', rawget(row.name,'text'), rawget(row.value,'text') or '')) end end
  end
  end""")(ns)
