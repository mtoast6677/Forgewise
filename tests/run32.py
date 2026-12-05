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
  PROFS = {}
  GetProfessions = function() return PROFS[1], PROFS[2] end
  GetProfessionInfo = function(i) local n = { [1] = {'Tailoring', 197}, [2] = {'Enchanting', 333} }; return n[i][1], 'i', 1, 1, 1, 0, n[i][2] end
  hooksecurefunc = hooksecurefunc or function() end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false); FLUSH()
  local DE = ns.Disenchant
  -- 1) defaults by profession
  PROFS = { 1 }
  print('tailor only: deTab', ns:DEOption('deTab'), 'tooltipDE', ns:DEOption('tooltipDE'))
  PROFS = { 1, 2 }
  print('with enchanting: deTab', ns:DEOption('deTab'), 'tooltipDE', ns:DEOption('tooltipDE'))
  -- 2) modern AH with tabs
  local function mkAH() local f = CreateFrame('Frame'); f.Tabs = { CreateFrame('Button'), CreateFrame('Button'), CreateFrame('Button') }; f.SetDisplayMode = function() end; return f end
  AuctionHouseFrame = mkAH(); FIRE('AUCTION_HOUSE_SHOW'); FLUSH()
  print('modern:', DE.tabStatus, '| tabs now', #AuctionHouseFrame.Tabs)
  -- 3) modern AH where tab templates fail -> fallback button
  ns.Disenchant.panel = nil
  AuctionHouseFrame = mkAH()
  local realCF = CreateFrame
  CreateFrame = function(t, n, p, tmpl) if tmpl and tmpl:find('Tab') then error('Couldn\'t find inherited node \"' .. tmpl .. '\"') end return realCF(t, n, p, tmpl) end
  FIRE('AUCTION_HOUSE_SHOW'); FLUSH()
  CreateFrame = realCF
  print('templates fail:', DE.tabStatus)
  -- 4) classic AH
  ns.Disenchant.panel = nil
  AuctionHouseFrame = nil
  AuctionFrame = CreateFrame('Frame'); AuctionFrame.numTabs = 3
  for i = 1, 3 do _G['AuctionFrameTab' .. i] = CreateFrame('Button') end
  FIRE('AUCTION_HOUSE_SHOW'); FLUSH()
  print('classic:', DE.tabStatus, '| new tab global:', _G.AuctionFrameTab4 ~= nil)
  -- 5) non-enchanter: tab hidden, nothing added
  PROFS = { 1 }; AuctionFrame = nil; AuctionHouseFrame = mkAH(); ns.Disenchant.panel = nil
  FIRE('AUCTION_HOUSE_SHOW'); FLUSH()
  print('non-enchanter AH open: tab added =', ns.Disenchant.tabButton ~= nil)
  -- 6) setup: DE options start off for a non-enchanter, saved per character
  local S, F = ns.Setup, _G.WoWForDummiesSetup
  S:Open(); S:Go(4)
  for _, r in ipairs(F.rows) do if r.opt then print('  setup row', r.opt.key, 'draft on =', tostring(ns.Setup and r.check and nil or '?')) end end
  -- previews for the fixed options render
  S:Go(3); for _, r in ipairs(F.rows) do if r.opt and (r.opt.key == 'trainerHighlight' or r.opt.key == 'includeLearnable') then r:GetScript('OnEnter')(r); print('  preview ok:', r.opt.key, '| state:', rawget(F.pvState, 'text')) end end
  S:Go(6); for _, r in ipairs(F.rows) do if r.opt and r.opt.key == 'luckAutoShow' then r:GetScript('OnEnter')(r); print('  luckAutoShow state line:', rawget(F.pvState, 'text')) end end
  S:Go(4); for _, r in ipairs(F.rows) do if r.opt and r.opt.key == 'deTab' then r:GetScript('OnClick')(r) end end -- turn on for this char
  S:Finish()
  print('after finish: char.deTab', ns.char.deTab, 'char.tooltipDE', ns.char.tooltipDE, 'account deTab', ns.settings.deTab)
end""")(ns)
