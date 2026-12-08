# 1.0.67: small session loot window - gold looted, AH value and vendor value
import lupa, sys
src = open('run65.py').read()
head = src.split('res = L.execute')[0]

def run(fresh, body):
    h = head.replace("L.execute(open('stubs.lua').read())",
        "L.execute(open('stubs.lua').read())\n" + ("L.execute('ForgewiseDB = nil')" if fresh else
        "L.execute('ForgewiseDB = { settings = { tooltipRoles = true } }')"), 1)
    g = {}
    exec(h, g)
    L, ns = g['L'], g['ns']
    return L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  for _, fn in ipairs(ns.readyFns or {}) do pcall(fn) end
""" + body + """
  return table.concat(out, "\\n")
end""")(ns)

fresh = run(True, r"""
  check("new install: window off", ns.LootTracker:Enabled() == false)
  check("new install: no frame", _G.ForgewiseLootTracker == nil or not _G.ForgewiseLootTracker:IsShown())
""")
existing = run(False, r"""
  local LT = ns.LootTracker
  check("existing install: window off by default (1.0.68)", LT:Enabled() == false)
  LT:SetShown(true)
  local F = _G.ForgewiseLootTracker
  check("frame built and shown", F ~= nil and F:IsShown())
  -- fake a session: 1g coins, 3 of item 2589 (AH 50s, vendor 10s)
  local D = ns.Drops
  D:ResetSession()
  local se = D:Session()
  se.copper = 10000; se.items[2589] = 3; se.start = time() - 1800
  local oldV = D.Values
  D.Values = function(_, id) if id == 2589 then return 5000, 1000, { quality = 1 } end return nil, 0 end
  local c, ah, ven, secs, n = LT:Totals()
  check("coins " .. c, c == 10000)
  check("AH value incl coins " .. ah, ah == 10000 + 15000)
  check("vendor value incl coins " .. ven, ven == 10000 + 3000)
  check("items counted " .. n, n == 3)
  LT:Update()
  check("window shows AH value", tostring(F.ah.text or (F.ah.GetText and F.ah:GetText()) or ""):find("2") ~= nil)
  check("rate line per hour", tostring(F.rate.text or (F.rate.GetText and F.rate:GetText()) or ""):find("per hour") ~= nil)
  D.Values = oldV
  -- right-click resets
  F:GetScript("OnMouseUp")(F, "RightButton"); StaticPopupDialogs["FORGEWISE_RESET_SESSION_LOOT"].OnAccept()
  local c2, ah2 = LT:Totals()
  check("right-click resets session", c2 == 0 and ah2 == 0)
  -- toggle via slash command
  SlashCmdList.WOWFORDUMMIES("tracker")
  check("/fw tracker hides", LT:Enabled() == false and not F:IsShown() and ns.settings.lootTracker == false)
  SlashCmdList.WOWFORDUMMIES("tracker")
  check("/fw tracker shows again", LT:Enabled() == true and F:IsShown())
  -- dragging saves position
  F:GetScript("OnDragStop")(F)
  check("position saved", type(ns.db.lootTrackerPos) == "table")
  -- close button
  LT:SetShown(false)
  check("close hides and remembers", not F:IsShown() and ns.settings.lootTracker == false)
""")
res = fresh + "\n" + existing
print(res)
sys.exit(1 if "FAIL" in res else 0)
