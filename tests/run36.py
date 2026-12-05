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
function UnitClass(u) return CLASSNAME or 'Priest', CLASS or 'PRIEST' end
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
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip","FlightPaths","Rolls","RollsUI","Streaks","MMR","Setup"]:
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
L.execute(r"""return function(ns)
  FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false); FLUSH()
  -- items: class, quality, AH price, vendor sell
  local ITEMS = {
    [4339] = { 'Bolt of Mageweave', 7, 1, 3000, 100 },       -- trade good
    [4306] = { 'Silk Cloth', 7, 1, 800, 37 },
    [4338] = { 'Mageweave Cloth', 7, 1, 1500, 25 },
    [4328] = { 'Spider Belt', 4, 2, 9000, 900 },              -- green belt, pricey on AH
    [10001] = { 'Black Mageweave Robe', 4, 2, 4000, 700 },
    [6795] = { 'Heavy Silk Bandage', 0, 1, 700, 0 },           -- consumable
    [10021] = { 'Dreamweave Gloves', 4, 3, 60000, 1500 },      -- blue, good profit
    [3182] = { 'Spider Silk', 7, 1, 2500, 0 },
  }
  AGE = {}
  C_Item.GetItemInfoInstant = function(id) local i = ITEMS[id]; if i then return id, '', '', '', 0, i[2], 0 end end
  ns.ItemInfo = function(self, id) local i = ITEMS[id]; if i then return { name = i[1], quality = i[3], classID = i[2], sellPrice = i[5], bindType = 2 } end end
  ns.AHPrice = function(self, id) local i = ITEMS[id]; if i then return i[4], AGE[id] or 1 end end
  ns.VendorSell = function(self, id) local i = ITEMS[id]; return i and i[5] end
  ns.settings.recoverValue = true
  local function R(name, out, diff, reagents) return { name = name, output = out, difficulty = diff, learned = true, numSkillUps = 1, qMin = 1, qMax = 1, reagents = reagents } end
  ns.char.professions = { Tailoring = { skill = 180, maxSkill = 225, recipes = {
    [1] = R('Bolt of Mageweave', 4339, 1, { { id = 4338, qty = 2 } }),          -- yellow: 3000 cost, sells 3000
    [2] = R('Spider Belt', 4328, 0, { { id = 4306, qty = 4 }, { id = 3182, qty = 2 } }), -- orange: 8200 cost, AH 9000
    [3] = R('Heavy Silk Bandage', 6795, 1, { { id = 4306, qty = 1 } }),
    [4] = R('Black Mageweave Robe', 10001, 0, { { id = 4339, qty = 2 } }),
    [5] = R('Dreamweave Gloves', 10021, 1, { { id = 4339, qty = 4 }, { id = 3182, qty = 4 } }),
  } } }
  local function show(label)
    print('== ' .. label)
    for i, e in ipairs(ns:GetSkillUps('Tailoring')) do
      print(('  %d. %-22s %-18s useful=%-5s %s/pt'):format(i, e.recipe.name, e.useKind, tostring(e.useful), math.floor(e.perPoint)))
      if i == 5 then break end
    end
  end
  ns.settings.pickUseful = false; show('old behaviour (resale counted for everything)')
  ns.settings.pickUseful = true;  show('new: commonly used first')
  AGE[10021] = 9; show('Dreamweave not seen on AH for 9 days')
  -- Bronze Tube style: a gear-looking item used as a reagent later
  ITEMS[4371] = { 'Bronze Tube', 4, 1, 900, 50 }
  ns.char.professions.Engineering = { skill = 100, maxSkill = 150, recipes = {
    [10] = R('Bronze Tube', 4371, 0, { { id = 4339, qty = 1 } }),
    [11] = R('Minor Recombobulator', 4381, 3, { { id = 4371, qty = 1 } }),
  } }
  ITEMS[4381] = { 'Minor Recombobulator', 4, 2, 9000, 100 }
  local e = ns:GetSkillUps('Engineering')[1]
  print('Bronze Tube classified as:', e.recipe.name, e.useKind, e.useLabel)
  -- glow strong style builds
  local fr = CreateFrame('Frame'); local g = ns:ShowGlow(fr, ns.GLOW_PICK, 1); print('strong blue glow built:', g ~= nil)
  -- setup preview for new option
  local S, F = ns.Setup, _G.WoWForDummiesSetup
  S:Open(); S:Go(3); local n = 0
  for _, r in ipairs(F.rows) do if r.opt and r:IsShown() ~= false then r:GetScript('OnEnter')(r); n = n + 1 end end
  print('professions page previews built:', n)
end""")(ns)
