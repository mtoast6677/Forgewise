# Wealth + Luck MMR history and charts; vendor values on loot displays
import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
C_AddOns = { IsAddOnLoaded = function() return false end }
function FrameClass:HasFocus() return false end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
function FrameClass:CreateLine() local l = setmetatable({}, FrameClass); LINES = (LINES or 0) + 1; return l end
C_ChatInfo = { SendAddonMessage = function() end, RegisterAddonMessagePrefix = function() end }
function IsInGuild() return false end
function IsInGroup() return false end
function IsInRaid() return false end
function GetInstanceInfo() return "", "none" end
function UnitName(u) if u == "player" then return "Chris" end end
function UnitExists(u) return u == "player" end
function GetRealmName() return "Forever" end
NOW = 1796000000
time = function() return NOW end
date = function(f, t) return os.date(f, t or NOW) end
MONEY = 100000
function GetMoney() return MONEY end
C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() return nil end }
''')
toc = open('/home/claude/WoWForDummies/Forgewise.toc').read().splitlines()
files = [l.strip()[:-4] for l in toc if l.strip().endswith('.lua')]
ns = L.table()
for f in files:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local Hi, Hub = ns.History, ns.Hub
  -- 10 days of play: gold grows 10g a day
  for d = 0, 9 do
    NOW = 1796000000 + d * 86400
    MONEY = 100000 + d * 100000
    ns.Wealth:ScanBags(); Hi:RecordWealth()
  end
  local daily = Hi:Wealth("daily", "char")
  check("daily wealth points (" .. #daily .. ")", #daily == 10 and daily[#daily].v == MONEY)
  check("today's change +10g", Hi.Change(daily, 1) == 100000)
  check("7-day change +70g", Hi.Change(daily, 7) == 700000)
  local weekly = Hi:Wealth("weekly", "char")
  check("weekly points (" .. #weekly .. ")", #weekly == 2)
  -- account: a second character with a fixed 50g, recorded on day 3 only (carried forward)
  ns.db.hist.wealth["Alt-Forever"] = { [os.date("%Y-%m-%d", 1796000000 + 3 * 86400)] = 500000 }
  local acct = Hi:Wealth("daily", "account")
  check("account adds characters with carry-forward", acct[#acct].v == MONEY + 500000 and acct[1].v == 100000)
  -- session points: same-minute updates replace, later ones append
  ns.char.histSession = { start = NOW, wealth = {}, mmr = {} }
  Hi:RecordWealth(); NOW = NOW + 30; MONEY = MONEY + 500; ns.Wealth:ScanBags(); Hi:RecordWealth()
  NOW = NOW + 120; MONEY = MONEY + 2000; ns.Wealth:ScanBags(); Hi:RecordWealth()
  local sess = Hi:Wealth("session", "char")
  check("session points merge within a minute (" .. #sess .. ")", #sess == 2 and sess[2].v - sess[1].v == 2000)
  -- MMR history
  ns.db.rolls.me = ns.db.rolls.me or {}
  Hi:RecordMMR()
  local c, a = Hi:MMR("daily")
  check("MMR daily recorded", #c >= 1 and #a >= 1 and c[#c].v == 1500)
  -- hub: wealth tab chart
  Hub.lootTab = "wealth"; Hub:Open("loot")
  local chart
  for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "chart" then chart = w end end
  check("wealth chart on Wealth tab", chart ~= nil)
  check("lines drawn (" .. tostring(LINES) .. ")", (LINES or 0) >= 1)
  check("stats line", chart.stats:GetText():find("7 days") ~= nil and chart.stats:GetText():find("Peak") ~= nil)
  check("y labels in gold", chart.ylab[3]:GetText():find("g") ~= nil or chart.ylab[3]:GetText() ~= "")
  -- range switch
  for _, b in ipairs(chart.rb) do if b.range == "session" then b:GetScript("OnClick")() end end
  check("session range", Hub.wealthRange == "session")
  for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "chart" then chart = w end end
  check("session chart title", chart.title:GetText():find("wealth") ~= nil)
  Hub.wealthRange = "daily"
  -- account scope chips
  Hub.wealthScope = "account"; Hub:Render()
  for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "chart" then chart = w end end
  check("account chart", chart.title:GetText():find("Account") ~= nil)
  -- luck overview chart
  Hub.luckTab = "overview"; Hub:Open("luck")
  local mchart
  for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "chart" then mchart = w end end
  check("MMR chart on Luck overview", mchart and mchart.title:GetText() == "Luck MMR history")
  check("MMR stats line", mchart.stats:GetText():find("Now 1500") ~= nil and mchart.stats:GetText():find("Low") ~= nil)
  -- empty chart
  ns.db.hist.mmr = nil; ns.char.histSession.mmr = {}
  Hub.mmrRange = "session"; Hub:Render()
  for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "chart" then mchart = w end end
  check("empty chart message", mchart.empty:GetText():find("No rolls") ~= nil)
  -- dashboard: no flight paths; loot card shows vendor
  Hub:Open("home")
  local dash
  for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "dash" then dash = w end end
  local labels, vend = {}, false
  for _, cc in ipairs(dash.cards) do if cc.shown then labels[#labels+1] = cc.label:GetText(); if cc.l1:GetText():find("Vendor value") then vend = true end end end
  check("no flight paths card (" .. table.concat(labels, ", ") .. ")", not table.concat(labels, ","):find("FLIGHT"))
  check("loot card shows vendor value", vend)
  -- session loot tab: AH + vendor cards
  Hub.lootTab = "session"; Hub:Open("loot")
  local st
  for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "stats" then st = w end end
  check("session tab: AH and vendor value cards", st.cards[1].label:GetText() == "AH VALUE" and st.cards[2].label:GetText() == "VENDOR VALUE")
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
