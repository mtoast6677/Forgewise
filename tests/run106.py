# 1.0.72: loot window - right-click asks before resetting; no hover tooltip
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
  local before = StaticPopupDialogs
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  check("Blizzard popup table not replaced", StaticPopupDialogs == before)
  local LT, D = ns.LootTracker, ns.Drops
  LT:SetShown(true)
  local F = _G.ForgewiseLootTracker
  check("no hover tooltip", F:GetScript("OnEnter") == nil and F:GetScript("OnLeave") == nil)
  check("List button has no tooltip", F.more.tip == nil)
  D:ResetSession(); D:Session().copper = 12345
  for i = #POPUPS, 1, -1 do POPUPS[i] = nil end
  F:GetScript("OnMouseUp")(F, "RightButton")
  check("right-click asks first", POPUPS[1] and POPUPS[1][1] == "FORGEWISE_RESET_SESSION_LOOT")
  check("nothing reset yet", D:Session().copper == 12345)
  local dlg = StaticPopupDialogs["FORGEWISE_RESET_SESSION_LOOT"]
  check("dialog has Yes / No", dlg and dlg.button1 == YES and dlg.button2 == NO and dlg.hideOnEscape)
  check("No keeps the session", D:Session().copper == 12345)
  dlg.OnAccept()
  check("Yes resets", D:Session().copper == 0)
  F:GetScript("OnMouseUp")(F, "LeftButton")
  check("left-click doesn't ask", #POPUPS == 1)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
