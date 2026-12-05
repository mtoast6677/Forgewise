# /fw dropcheck runs without errors: no target, readable target, secret target
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local P = {}; local oldp = print; print = function(s) P[#P+1] = s end
  local ok, e = pcall(function() SlashCmdList.WOWFORDUMMIES("dropcheck") end)
  check("no target: runs " .. tostring(e or ""), ok)
  check("no target: says to target a mob", table.concat(P, "\n"):find("target a living mob", 1, true))
  local oldE, oldN, oldG, oldL = UnitExists, UnitName, UnitGUID, UnitLevel
  UnitExists = function(u) return u == "target" end
  UnitName = function(u) if u == "target" then return "Sandfury Witch Doctor" end return "Chris" end
  UnitGUID = function() return nil end
  UnitLevel = function() return 44 end
  P = {}
  ok, e = pcall(function() SlashCmdList.WOWFORDUMMIES("dropcheck") end)
  check("named target: runs " .. tostring(e or ""), ok)
  check("named target: found by name", table.concat(P, "\n"):find("NPC 5650", 1, true))
  SECRET = {}
  issecretvalue = function(v) return v == SECRET end
  UnitName = function(u) if u == "target" then return SECRET end return "Chris" end
  P = {}
  ok, e = pcall(function() SlashCmdList.WOWFORDUMMIES("dropcheck") end)
  check("secret name: runs " .. tostring(e or ""), ok)
  check("secret name: reported as hidden", table.concat(P, "\n"):find("hidden by the game", 1, true))
  issecretvalue = nil; UnitExists, UnitName, UnitGUID, UnitLevel = oldE, oldN, oldG, oldL
  print = oldp
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
