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
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip","FlightPaths","Rolls","RollsUI","Streaks","MMR","Setup","Backup","LootSounds","DropData","Drops","DropsUI","LootLog","Wealth","Hub"]:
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
  local D, UI = ns.Drops, ns.DropsUI
  TARGET = 'Creature-0-1-0-1-589-0000000001'
  UnitGUID = function(u) if u == 'target' then return TARGET end end
  UnitExists = function(u) return u == 'target' and TARGET ~= nil or u == 'player' end
  UnitIsPlayer = function(u) return false end
  UnitName = function(u) if u == 'target' then return 'Defias Pillager' end return 'Huge' end
  local function strip(s) return (tostring(s or ''):gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')) end
  local F
  local function dump(label)
    F = _G.WoWForDummiesDrops
    local boxes = {}
    for _, b in ipairs(F.boxes) do if rawget(b, 'shown') ~= false then boxes[#boxes+1] = rawget(b.label,'text') .. '=' .. strip(rawget(b.value,'text')) end end
    local tabs = {}
    for _, t in ipairs(F.tabs) do if rawget(t, 'shown') ~= false then tabs[#tabs+1] = rawget(t.t, 'text') .. (t.key == UI.tab and '*' or '') end end
    local rows = {}
    for i, r in ipairs(F.rows) do if r.data and rawget(r, 'shown') ~= false and #rows < 4 then rows[#rows+1] = strip(rawget(r.mark,'text')) .. strip(rawget(r.name,'text')) .. ' ' .. strip(rawget(r.chance,'text')) .. ' ' .. strip(rawget(r.value,'text')) end end
    print('== ' .. label)
    print('   ' .. strip(rawget(F.title,'text')) .. ' | ' .. strip(rawget(F.sub,'text')))
    print('   boxes: ' .. table.concat(boxes, ', ') .. ' | tabs: ' .. table.concat(tabs, ' '))
    print('   rows: ' .. table.concat(rows, ' ; '))
    local e = strip(rawget(F.empty,'text')); if e ~= '' then print('   empty: ' .. e) end
    print('   foot: ' .. strip(rawget(F.foot,'text')))
  end
  -- button visibility
  FIRE('PLAYER_TARGET_CHANGED')
  print('button on target frame, mob targeted:', rawget(WoWForDummiesDropsButton, 'shown') ~= false)
  TARGET = nil; FIRE('PLAYER_TARGET_CHANGED'); print('no target -> button hidden:', rawget(WoWForDummiesDropsButton, 'shown') == false)
  TARGET = 'Creature-0-1-0-1-589-0000000001'
  WoWForDummiesDropsButton:GetScript('OnClick')(WoWForDummiesDropsButton, 'LeftButton')
  dump('Drops tab (Pillager)')
  UI.tab = 'quest'; UI:Refresh(); dump('Quest tab')
  -- turn things off
  ns.settings.dropQuestTab = false; ns.settings.dropShowAH = false; ns.settings.dropShowVendor = false
  UI.tab = 'quest'; UI:Refresh(); dump('quest tab off, AH+vendor boxes off')
  local questVisible = false
  for _, r in ipairs(F.rows) do if r.data and r.data.row and r.data.row.q then questVisible = true end end
  print('   quest items visible anywhere:', questVisible)
  ns.settings.dropShowEV = false; UI:Refresh(); dump('all value boxes off')
  ns.settings.dropShowEV = true; ns.settings.dropShowAH = true; ns.settings.dropShowVendor = true; ns.settings.dropQuestTab = true
  -- target changes follow
  TARGET = 'Creature-0-1-0-1-639-0000000002'; UnitName = function(u) if u == 'target' then return 'Edwin VanCleef' end return 'Huge' end
  FIRE('PLAYER_TARGET_CHANGED'); UI.tab = 'once'; UI:Refresh(); dump('followed target to VanCleef, One-time tab')
  -- right click sort toggle on drops
  UI.tab = 'drops'; UI:Refresh(); F.rows[1]:GetScript('OnClick')(F.rows[1], 'RightButton'); dump('sorted by chance')
  -- ctrl-click -> who drops
  IsControlKeyDown = function() return true end; IsModifiedClick = function() return false end
  local cape; for _, r in ipairs(F.rows) do if r.data and r.data.id == 5193 then cape = r end end
  UI.sortBy = 'value'; UI:Refresh(); for _, r in ipairs(F.rows) do if r.data and r.data.id == 5193 then cape = r end end
  if cape then cape:GetScript('OnClick')(cape, 'LeftButton'); dump('ctrl-click Cape -> who drops it') end
  IsControlKeyDown = function() return false end
  -- typed search
  UI:ToggleSearch(true); F.search:SetText('thief'); UI:Refresh(); dump('search "thief"')
  F.rows[1]:GetScript('OnClick')(F.rows[1], 'LeftButton'); dump('picked first result')
  F.rows[1]:GetScript('OnClick')(F.rows[1], 'LeftButton'); dump('clicked first mob')
  -- session
  local se = D:Session(); se.copper = 5400; se.items[2589] = 12; se.mobs[589] = { copper = 5400, items = { [2589] = 12 }, corpses = 20 }; se.kills = 20; se.start = time() - 1800
  UI.tab = 'session'; UI:Refresh(); dump('Session tab')
  ns.settings.dropSessionTab = false; UI:Refresh(); dump('session tab turned off')
  -- free-floating button
  ns.settings.dropButtonAttach = false; UI:PlaceButton(); TARGET = nil; FIRE('PLAYER_TARGET_CHANGED')
  print('free button shown without target:', rawget(WoWForDummiesDropsButton, 'shown') ~= false)
  -- /drops command
  F:Hide(); SlashCmdList['WOWFORDUMMIESDROPS']('cape of'); dump('/drops cape of')
end""")(ns)
