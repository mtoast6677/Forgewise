# No restricted events; kill timing from target health
import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
REGISTERED = {}
local orig = FrameClass.RegisterEvent
function FrameClass:RegisterEvent(e) REGISTERED[e] = true; if e == "COMBAT_LOG_EVENT_UNFILTERED" then error("ADDON_ACTION_FORBIDDEN") end end
UNITFRAMES = {}
function FrameClass:RegisterUnitEvent(e, u) REGISTERED[e] = u; UNITFRAMES[e] = self end
C_AddOns = { IsAddOnLoaded = function() return false end }
function FrameClass:HasFocus() return false end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
C_ChatInfo = { SendAddonMessage = function() end, RegisterAddonMessagePrefix = function() end }
function IsInGuild() return false end
function IsInGroup() return false end
function IsInRaid() return false end
function GetInstanceInfo() return "", "none" end
function UnitName(u) if u == "player" then return "Chris" end return "Defias Pillager" end
function UnitExists(u) return true end
T = 100
function GetTime() return T end
HP, MAX, GUID, INCOMBAT = 100, 100, "Creature-0-1-0-1-589-0000000001", true
function UnitGUID(u) if u == "target" then return GUID end end
function UnitHealth() return HP end
function UnitHealthMax() return MAX end
function UnitIsDead() return HP <= 0 end
function UnitAffectingCombat() return INCOMBAT end
function UnitIsPlayer() return false end
function strsplit(sep, s) local t = {} for p in (s .. sep):gmatch('(.-)' .. sep:gsub('%p','%%%0')) do t[#t+1] = p end return table.unpack(t) end
''')
toc = open('/home/claude/WoWForDummies/Forgewise.toc').read().splitlines()
files = [l.strip()[:-4] for l in toc if l.strip().endswith('.lua')]
ns = L.table()
for f in files:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...)
    for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end
    local f = UNITFRAMES[ev]
    if f and select(1, ...) == REGISTERED[ev] then f:GetScript("OnEvent")(f, ev, ...) end
  end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  check("combat log never registered", not REGISTERED.COMBAT_LOG_EVENT_UNFILTERED)
  check("ns:On refuses restricted events", (function() ns:On("COMBAT_LOG_EVENT_UNFILTERED", function() end); return not REGISTERED.COMBAT_LOG_EVENT_UNFILTERED end)())
  check("target health registered for the target only", REGISTERED.UNIT_HEALTH == "target" and not ns.handlers.UNIT_HEALTH)
  -- a fight: full health -> damaged at t=100 -> dead at t=112
  FIRE("PLAYER_TARGET_CHANGED")
  HP = 80; FIRE("UNIT_HEALTH", "target")
  T = 112; HP = 0; FIRE("UNIT_HEALTH", "target")
  local o = ns.db.drops.own[589]
  check("kill counted", o and o.kills == 1)
  check("time to kill 12s", o and o.ttkN == 1 and math.abs(o.ttk - 12) < 1e-9)
  -- a damaged mob you never fought (not in combat): no timing
  GUID = "Creature-0-1-0-1-589-0000000002"; HP = 50; INCOMBAT = false; T = 200
  FIRE("PLAYER_TARGET_CHANGED"); HP = 0; FIRE("UNIT_HEALTH", "target")
  check("not your fight: not counted", o.kills == 1)
  -- secret health values are skipped
  issecretvalue = function(v) return v == "SECRET" end
  GUID = "Creature-0-1-0-1-589-0000000003"; INCOMBAT = true; HP = "SECRET"
  local ok = pcall(function() FIRE("UNIT_HEALTH", "target") end)
  check("secret health ignored without errors", ok and o.kills == 1)
  -- the drop window's per-minute estimate still works
  local res = ns.Drops:Lookup(589)
  check("lookup carries kill time", res.ttk == 12 and res.kills == 1)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
