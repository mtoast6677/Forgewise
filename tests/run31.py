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
  GetSpecialization = nil; GetSpecializationInfo = nil
  GetNumTalentTabs = function() return 3 end
  GetTalentTabInfo = function(i) local t = { {"Discipline", 5}, {"Holy", 0}, {"Shadow", 31} }; return t[i][1], "icon", t[i][2] end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false); FLUSH()
  local S, F = ns.Setup, _G.WoWForDummiesSetup
  print('auto-opened on first login:', F ~= nil and rawget(F, 'shown') ~= false)
  print('active spec detected:', ns.Gear:ActiveSpec())
  for i = 1, 9 do
    S:Go(i)
    local rows = {}
    for _, r in ipairs(F.rows) do if r.opt or r.spec or r.custom then if rawget(r, 'shown') ~= false then rows[#rows+1] = (rawget(r.label,'text') or '?') .. (r.check:IsShown() and ' [x]' or ' [ ]') end end end
    print(('page %d %-13s %-12s | %s'):format(i, rawget(F.pageTitle,'text'), rawget(F.step,'text') or '', table.concat(rows, ' · ')))
  end
  -- page 2: add Holy; page 6: turn off streak popups (sound row should grey out)
  S:Go(2); for _, r in ipairs(F.rows) do if r.spec and r.spec.name == 'Holy' and r:IsShown() then r:GetScript('OnClick')(r) end end
  S:Go(6); for _, r in ipairs(F.rows) do if r.opt and r.opt.key == 'streakPopups' then r:GetScript('OnClick')(r) end end
  for _, r in ipairs(F.rows) do if r.opt and r.opt.key == 'streakSound' then print('sound row disabled after popups off:', r.disabled) end end
  -- hover every option on every page to build all previews
  local built = 0
  for i = 1, 9 do S:Go(i); for _, r in ipairs(F.rows) do if r.preview and (r.opt or r.spec) then r:GetScript('OnEnter')(r); built = built + 1 end end end
  print('previews built without errors:', built)
  S:Go(9); print('summary:', (rawget(F.intro,'text') or ''):gsub('\n', ' / '):sub(1, 220))
  S:Finish()
  print('saved: streakPopups=', ns.settings.streakPopups, ' setupDone=', ns.db.setupDone)
  local specs = {} for k in pairs(ns.char.specs) do specs[#specs+1] = k end table.sort(specs)
  print('saved specs:', table.concat(specs, ', '))
  local G = ns.Gear
  local keys = G:Roles()
  for _, k in ipairs(keys) do print('  key', k, 'label', G:RoleLabel(k), 'active', G:IsActive(k)) end
  -- +22 Shadow vs +22 all-school spell damage for the Shadow key
  local STATS = { a = { SPD_SHADOW = 22 }, b = { SPD = 22 }, c = { SPD_FROST = 22 } }
  G.ItemStats = function(self, l) return STATS[l] end
  print(('Shadow DPS score: +22 shadow = %.1f, +22 spell dmg = %.1f, +22 frost = %.1f'):format(G:Score('a','DPS',5), G:Score('b','DPS',5), G:Score('c','DPS',5)))
  -- mage Fire + Frost => two keys; Arms+Fury warrior => one
  CLASS, CLASSNAME = 'MAGE', 'Mage'; ns.char.specs = { Fire = true, Frost = true }; G:SpecsChanged()
  local ks = G:Roles(); print('mage Fire+Frost keys:', table.concat(ks, ', '))
  print(('  +22 frost on Frost key = %.1f, on Fire key = %.1f'):format(G:Score('c', ks[2] == 'DPS:Frost' and ks[2] or ks[1], 5), G:Score('c', ks[1] == 'DPS:Fire' and ks[1] or ks[2], 5)))
  CLASS, CLASSNAME = 'WARRIOR', 'Warrior'; ns.char.specs = { Arms = true, Fury = true, Protection = true }; G:SpecsChanged()
  ks = G:Roles(); local o = {} for _, k in ipairs(ks) do o[#o+1] = k .. '=' .. G:RoleLabel(k) end; print('warrior Arms+Fury+Prot:', table.concat(o, ', '))
  -- spec-only prompt for a new character
  CLASS, CLASSNAME = 'PRIEST', 'Priest'
  ns.char.specs = nil; ns.char.specsAsked = nil; S.checked = nil; F:Hide()
  FIRE('PLAYER_ENTERING_WORLD', true, false); FLUSH()
  print('new character prompt:', F:IsShown(), rawget(F.pageTitle,'text'), 'next button:', rawget(F.next.t,'text'), 'skip shown:', F.skip:IsShown())
  -- previews off => compact
  S:Open(); S:Go(1); F.rows[1]:GetScript('OnClick')(F.rows[1]); S:Go(3)
  print('previews off: preview pane shown =', F.right:IsShown(), ' width =', F:GetWidth())
end""")(ns)
