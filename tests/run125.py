# 1.0.92: unlucky streaks only from items actually lost, not low rolls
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
  local S, R = ns.Streaks, ns.Rolls
  ns.settings.streakPopups = true
  local shown = {}
  S.Show = function(_, kind, tier, name, detail) table.insert(shown, { kind, tier, detail }) end
  local me = UnitName("player")
  S:Reset()
  for i = 1, 6 do R:OnRollEvent(me, 0.05) end
  check("low rolls alone: no unlucky popup", #shown == 0)
  for i = 1, 4 do R:OnRollEvent(me, 0.9) end
  check("hot rolls still make a lucky popup", shown[1] and shown[1][1] == "lucky")
  shown = {}
  S:Reset()
  for i = 1, 4 do R:OnContestEvent(me, false, 0.5, "need") end
  check("4 lost 1-v-1 need rolls: unlucky", shown[1] and shown[1][1] == "unlucky" and shown[1][3]:find("lost"))
  shown = {}
  S:Reset()
  R:OnContestEvent(me, false, 0.5, "need"); R:OnContestEvent(me, true, 0.5, "need"); R:OnContestEvent(me, false, 0.5, "need")
  check("a win breaks the losing run", #shown == 0)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
