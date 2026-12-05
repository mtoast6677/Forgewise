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
C_EncodingUtil = { CompressString = function(s) return s:reverse() end, DecompressString = function(s) return s:reverse() end, EncodeBase64 = function(s) return (s:gsub('.', function(c) return ('%02x'):format(c:byte()) end)) end, DecodeBase64 = function(s) return (s:gsub('..', function(h) return string.char(tonumber(h, 16)) end)) end }
Enum = Enum or {}; Enum.CompressionMethod = { Deflate = 0 }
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
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip","FlightPaths","Rolls","RollsUI","Streaks","MMR","Setup","Backup"]:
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
  ns.char.specs = { Shadow = true }; ns.settings.luckMetric = 'mmr'; ns.settings.luckPos = { 'CENTER', 'CENTER', 1, 2 }
  ns.db.rolls.watch = { [9004] = true }
  local B = ns.Backup
  local before = B:Snapshot()
  local function eq(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= 'table' then return a == b or (a ~= a and b ~= b) end
    for k, v in pairs(a) do if not eq(v, b[k]) then print('   differs at', k); return false end end
    for k in pairs(b) do if a[k] == nil then print('   extra key', k); return false end end
    return true
  end
  local function fp(t) return t end
  local code = B:Export()
  print('code length', #code, 'starts', code:sub(1, 12))
  -- wipe and restore
  ns.db.rolls = { lifetime = {}, dungeon = { players = {} } }; ns.char.specs = nil; ns.char.rolls = {}; ns.settings.luckMetric = 'vsgroup'
  ns.settings.luckPos = { 'TOP', 'TOP', 9, 9 }
  B:OpenImport(); local F = _G.WoWForDummiesBackup
  F.eb:SetText(code); B:CheckImport()
  print('import preview:', (rawget(F.info, 'text') or ''):gsub('\n', ' | '))
  B:DoImport()
  local after = B:Snapshot()
  print('rolls identical after restore:', eq(after.rolls, before.rolls), ' char identical:', eq(after.char, before.char))
  print('metric restored:', ns.settings.luckMetric, ' screen position kept local:', ns.settings.luckPos[1])
  print('MMR after restore:', ns.MMR:Get('Chris', 'account'))
  -- damaged code
  F.eb:SetText(code:sub(1, #code - 40)); B:CheckImport(); print('truncated ->', rawget(F.info, 'text'))
  F.eb:SetText('hello'); B:CheckImport(); print('garbage ->', rawget(F.info, 'text'))
  -- crafted code with wrong types + code-like strings: nothing executes, bad types ignored
  local evil = { v = 1, settings = { streakPopups = 'os.exit()', luckMetric = 'count', rolls = { 1, 2 } }, rolls = { lifetime = 'x' }, charName = 'Mallory', char = { specs = { Frost = true } } }
  local raw = B.Serialize(evil)
  local sum = 0
  F.eb:SetText(B.Serialize and ('WFD1:r:' .. '0:' .. 'AAAA')); B:CheckImport(); print('bad checksum ->', rawget(F.info, 'text'))
  -- build a valid code for the evil payload via the public encoder path
  local oldSnap = B.Snapshot
  B.Snapshot = function() return evil end
  local evilCode = B:Export()
  B.Snapshot = oldSnap
  F.eb:SetText(evilCode); B:CheckImport()
  print('other character option enabled:', F.optChar.enabled, '|', rawget(F.optChar.t, 'text'))
  B:DoImport()
  print('after crafted import: streakPopups', ns.settings.streakPopups, 'luckMetric', ns.settings.luckMetric, 'lifetime is table', type(ns.db.rolls.lifetime), 'specs still', next(ns.char.specs))
  B:Undo()
  print('after undo: luckMetric', ns.settings.luckMetric)
  -- compressed path with a fake C_EncodingUtil
  C_EncodingUtil = { CompressString = function(s) return s:reverse() end, DecompressString = function(s) return s:reverse() end,
    EncodeBase64 = function(s) return (s:gsub('.', function(c) return ('%02x'):format(c:byte()) end)) end, DecodeBase64 = function(s) return (s:gsub('..', function(h) return string.char(tonumber(h, 16)) end)) end }
  Enum = Enum or {}; Enum.CompressionMethod = { Deflate = 0 }
  print('note: compressed-path test needs reload of Backup (EU captured at load); skipped')
end""")(ns, L.table_from(msgs))
