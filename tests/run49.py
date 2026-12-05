# Simple luck meter, MMR only on tooltips/hub, hub luck tabs (party/raid search + sort)
import lupa, random
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
C_AddOns = { IsAddOnLoaded = function() return false end }
function FrameClass:HasFocus() return rawget(self, "focus") end
function FrameClass:SetFocus() rawset(self, "focus", true) end
function FrameClass:ClearFocus() rawset(self, "focus", false) end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
SENT = {}
C_ChatInfo = { SendAddonMessage = function(p, t, ch, tg) table.insert(SENT, ch .. ' ' .. t) end, RegisterAddonMessagePrefix = function() end }
function GetTime() return (TIME or 0) end
function IsInGuild() return false end
function strsplit(sep, s) local t = {} for p in (s .. sep):gmatch('(.-)' .. sep:gsub('%p','%%%0')) do t[#t+1] = p end return table.unpack(t) end
QUEUE = {}
C_Timer = { After = function(d, fn) if d < 100 then table.insert(QUEUE, fn) end end }
function FLUSH() for _ = 1, 6 do local q = QUEUE; QUEUE = {}; for _, f in ipairs(q) do f() end end end
RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
LOOT_ROLL_ROLLED_NEED = "Need Roll - %d for %s by %s"
LOOT_ROLL_WON = "%s won: %s"; LOOT_ROLL_YOU_WON = "You won: %s"; YOU = "You"
GROUP = true
function UnitName(u) if u == "player" then return "Chris" end local m = { party1="Bob", party2="Ana", party3="Zed" }; return GROUP and m[u] or nil end
function UnitExists(u) return u == "player" or (GROUP and (u == "party1" or u == "party2" or u == "party3")) end
CLS = { player = "PRIEST", party1 = "WARRIOR", party2 = "MAGE", party3 = "ROGUE" }
function UnitClass(u) return "x", CLS[u] or "PRIEST" end
function IsInRaid() return false end
function IsInGroup() return GROUP end
function UnitIsPlayer() return true end
function Ambiguate(n) return n end
function GetInstanceInfo() return "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 end
RAID_CLASS_COLORS = { PRIEST={r=1,g=1,b=1}, WARRIOR={r=.78,g=.61,b=.43}, MAGE={r=.41,g=.8,b=.94}, ROGUE={r=1,g=.96,b=.41} }
function date() return "12/01" end
''')
toc = open('/home/claude/WoWForDummies/Forgewise.toc').read().splitlines()
files = [l.strip()[:-4] for l in toc if l.strip().endswith('.lua')]
ns = L.table()
for f in files:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
random.seed(3)
msgs = []
for i in range(30):
    for who in ["Chris", "Bob", "Ana", "Zed", "Kel"]:
        lo = {"Chris": 1, "Bob": 40, "Ana": 10, "Zed": 1, "Kel": 30}[who]
        msgs.append(f"{who} rolls {random.randint(lo, 100)} (1-100)")
res = L.execute(r"""return function(ns, msgs)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false); FLUSH()
  for i = 1, #msgs do FIRE("CHAT_MSG_SYSTEM", msgs[i]) end
  FLUSH()
  local M, Hub = ns.LuckMeter, ns.Hub
  -- shared MMR from Bob (addon user)
  ns.db.rolls.mmrCache = ns.db.rolls.mmrCache or {}
  ns.db.rolls.mmrCache.Bob = { acct = 1712, char = 1690, n = 300 }

  check("simple meter is the default", ns.settings.luckSimple == true)
  M:Show(); M:Render()
  check("simple: title", M.rows and _G.WoWForDummiesLuck and true)
  local names = {}
  for _, row in ipairs(M.rows) do if row.data then names[#names+1] = row.data.name end end
  table.sort(names)
  check("simple: only the group (" .. table.concat(names, ",") .. ")", table.concat(names, ",") == "Ana,Bob,Chris,Zed")
  check("simple: detailed controls hidden", not M.search:IsShown() and not M.filterBtn:IsShown())
  check("simple: list starts high", (M.rows[1].lastPoint[3] or 0) == -30)
  check("simple: footer", M.footer:GetText():find("group avg") ~= nil)
  -- MMR not in the meter
  local mmrInMenu = false
  for _, it in ipairs(M.menu.items) do if it.key == "mmr" then mmrInMenu = true end end
  check("MMR view removed from the meter", not mmrInMenu)
  GameTooltip.lines = {}
  M:Tooltip(M.rows[1])
  local mmrLine = false
  for _, l in ipairs(GameTooltip.lines) do if tostring(l):find("MMR") then mmrLine = true end end
  check("no MMR in meter row tooltip", not mmrLine)
  ns.settings.luckMetric = "mmr"
  -- solo: just you
  GROUP = false; M:Render()
  local n = 0
  for _, row in ipairs(M.rows) do if row.data then n = n + 1 end end
  check("simple solo: only you (" .. n .. ")", n == 1 and M.rows[1].data.name == "Chris")
  GROUP = true
  -- detailed meter
  ns.settings.luckSimple = false; M:Render()
  check("detailed: controls back", M.search:IsShown() and M.filterBtn:IsShown())
  check("detailed: saved 'mmr' view falls back", ns.settings.luckMetric == "vsgroup")
  check("detailed: list below tabs", (M.rows[1].lastPoint[3] or 0) == -74)
  ns.settings.luckSimple = true; M:Render()

  -- hub luck page
  Hub:Open("luck")
  local F = _G.WoWForDummiesHub
  local kinds = {}
  for _, w in ipairs(Hub:Widgets()) do kinds[w.poolKind] = (kinds[w.poolKind] or 0) + 1 end
  check("overview: tabs + cards", kinds.segtabs == 1 and kinds.luckcards == 1)
  local cards
  for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "luckcards" then cards = w end end
  check("MMR card has a rating", tonumber(cards.cards[1].big:GetText()) ~= nil)
  -- party / raid tab
  local tabs
  for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "segtabs" then tabs = w end end
  tabs.b[2]:GetScript("OnClick")()
  local rows = {}
  for _, it in ipairs(F.items) do if it.t == "prow" then rows[#rows+1] = it.r end end
  local order = {}
  for _, r in ipairs(rows) do order[#order+1] = r.name .. ":" .. tostring(r.mmr) end
  check("party tab lists the group (" .. table.concat(order, " ") .. ")", #rows == 4)
  check("highest MMR first", rows[1].name == "Bob" and rows[1].mmr == 1690)
  local desc = true
  for i = 2, #rows do if rows[i].mmr and rows[i-1].mmr and rows[i].mmr > rows[i-1].mmr then desc = false end end
  check("sorted high to low", desc)
  check("non-group player not listed", (function() for _, r in ipairs(rows) do if r.name == "Kel" then return false end end return true end)())
  -- search
  local sb
  for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "searchbox" then sb = w end end
  sb.box:SetFocus(); sb.box:SetText("an")
  sb.box:GetScript("OnTextChanged")(sb.box, true)
  rows = {}
  for _, it in ipairs(F.items) do if it.t == "prow" then rows[#rows+1] = it.r end end
  check("search filters (" .. #rows .. ")", #rows == 1 and rows[1].name == "Ana")
  check("search keeps focus", sb.box:HasFocus())
  sb.box:SetText(""); sb.box:GetScript("OnTextChanged")(sb.box, true)
  -- sort toggle
  sb.sort:GetScript("OnClick")()
  rows = {}
  for _, it in ipairs(F.items) do if it.t == "prow" then rows[#rows+1] = it.r end end
  check("lowest first after toggle", rows[1].mmr and rows[#rows].mmr == nil or rows[1].mmr <= (rows[2].mmr or 99999))
  Hub.luckAsc = false
  -- all players tab includes Kel
  for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "segtabs" then tabs = w end end
  tabs.b[3]:GetScript("OnClick")()
  local kel = false
  for _, it in ipairs(F.items) do if it.t == "prow" and it.r.name == "Kel" then kel = true end end
  check("all players includes non-group players", kel)
  -- luck settings live under Settings > Roll luck
  Hub:Open("luckset")
  local keys = {}
  for _, it in ipairs(F.items) do if it.opt then keys[it.opt.key] = true end end
  check("settings tab: simple meter, MMR tooltip, sharing", keys.luckSimple and keys.mmrTooltip and keys.mmrShare and keys.mmrAccount)
  -- rail search still finds luck settings
  Hub:SetQuery("simple meter")
  check("search finds simple meter", F.items[1] and F.items[1].opt and F.items[1].opt.key == "luckSimple")
  Hub:SetQuery("")
  -- player tooltip still shows MMR
  check("tooltip MMR lines", #(ns.MMR:Lines("Bob")) >= 1)
  -- "more" opens the hub at luck
  Hub:Hide()
  return table.concat(out, "\n")
end""")(ns, L.table_from(msgs))
print(res)
print("FAILS:", res.count("FAIL "))
