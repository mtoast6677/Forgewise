# 1.0.87 audit: hidden names in dungeons, mob tooltip freeze, guild roster churn, old shared prices, slim past sessions
import lupa, sys
src = open('run65.py').read()
head = src.split('res = L.execute')[0]
g = {}
exec(head, g)
L, ns = g['L'], g['ns']
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  -- 1. hidden (secret) names: no errors comparing them
  local SECRET = setmetatable({}, { __eq = function() error("attempt to compare a secret string value") end,
                                    __concat = function() error("secret") end, __index = function() error("secret") end })
  local oldIs = issecretvalue
  issecretvalue = function(v) return v == nil and false or rawequal(v, SECRET) end
  check("ns.Open hides secrets", ns.Open(SECRET) == nil and ns.Open("Ella") == "Ella")
  local oldGUN, oldUN = GetUnitName, UnitName
  GetUnitName = function(u) if u == "mouseover" then return SECRET end return oldGUN and oldGUN(u) end
  UnitName = function(u) if u == "mouseover" then return SECRET end return oldUN(u) end
  check("UnitKey of a hidden unit is nil (no compare error)", pcall(function() return ns.Rolls:UnitKey("mouseover") == "x" end) and ns.Rolls:UnitKey("mouseover") == nil)
  GetUnitName, UnitName = oldGUN, oldUN
  issecretvalue = oldIs
  -- 2. mob value baseline: index builds in slices, no single long freeze
  local UI = ns.DropsUI
  local queued = {}
  local oldAfter = C_Timer.After
  C_Timer.After = function(_, fn) queued[#queued + 1] = fn end
  UI.ResetLevelIndex()
  local v = UI.TypicalAH(30)
  check("before the index is built: vendor baseline, no freeze", v == UI.TypicalAt(30))
  check("index work queued in slices", #queued >= 1)
  local guard = 0
  while #queued > 0 and guard < 500 do local fn = table.remove(queued, 1); fn(); guard = guard + 1 end
  C_Timer.After = oldAfter
  local t = 1000
  local oldGT = GetTime
  GetTime = function() return t end
  ns.priceVersion = (ns.priceVersion or 0) + 1
  local a = UI.TypicalAH(30)
  check("after: AH baseline works", a and a > 0)
  ns.priceVersion = (ns.priceVersion or 0) + 1
  local calls = 0
  local oldV = ns.Drops.Values
  ns.Drops.Values = function(...) calls = calls + 1; return oldV(...) end
  UI.TypicalAH(30)
  check("price change within 10 min: not re-priced", calls == 0)
  t = t + 700
  UI.TypicalAH(30)
  check("after 10 min: re-priced", calls > 0)
  ns.Drops.Values = oldV
  GetTime = oldGT
  -- 3. guild roster read at most every 10s
  IsInGuild = function() return true end
  local reads = 0
  GetNumGuildMembers = function() reads = reads + 1; return 1 end
  GetGuildRosterInfo = function() return "Ella Brightwood", nil, nil, nil, nil, nil, nil, nil, nil, nil, "PRIEST" end
  for i = 1, 50 do FIRE("GUILD_ROSTER_UPDATE") end
  check("50 roster updates, 1 read (" .. reads .. ")", reads == 1)
  -- 4. old shared prices deleted
  local PS = ns.PriceShare
  local day = math.floor(time() / 86400)
  ns.db.ahShare = { ["Realm-Alliance"] = { [2589] = { { "A", 100, day }, { "B", 90, day - 10 } }, [2592] = { { "C", 50, day - 9 } } } }
  local n = PS:Prune()
  local m = ns.db.ahShare["Realm-Alliance"]
  check("old reports deleted (" .. n .. ")", n == 2 and #m[2589] == 1 and m[2592] == nil)
  -- 5. past sessions keep corpse counts, not each mob's items
  local D = ns.Drops
  D:ResetSession()
  local se = D:Session()
  se.copper = 10; se.items[2589] = 3
  se.mobs[123] = { copper = 10, items = { [2589] = 3 }, corpses = 2, kills = 2 }
  D:ResetSession()
  local last = D:Sessions()[#D:Sessions()]
  check("archived mob keeps corpses", last.mobs[123].corpses == 2 and last.mobs[123].items == nil)
  check("session item list kept", last.items[2589] == 3)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
