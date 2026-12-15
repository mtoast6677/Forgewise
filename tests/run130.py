# 1.0.97: off-spec upgrades need +15% and are labelled "Off-spec"; main spec keeps 3%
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
  local LF, G = ns.LootFilter, ns.Gear
  -- Shadowy Laced Handwraps vs Dreamweave Gloves, shadow priest with Holy/Disc also picked
  G.Roles = function() return { "DPS", "HEAL" } end
  G.RoleLabel = function(_, r) return r == "HEAL" and "Healer" or "Shadow" end
  local ACTIVE = "DPS"
  G.IsActive = function(_, r) return r == ACTIVE end
  local RES = { DPS = { delta = -4.5, pct = -0.217, new = 16.25, old = 20.75 }, HEAL = { delta = 1.55, pct = 0.065, new = 25.25, old = 23.7 } }
  G.Compare = function() return RES end
  local pct, label, off = LF:Upgrade("x")
  check("Shadow: +6.5% healer is not enough off-spec (" .. tostring(label) .. ")", pct == nil)
  RES.HEAL.pct = 0.22; RES.HEAL.delta = 5
  pct, label, off = LF:Upgrade("x")
  check("off-spec +22% counts, labelled (" .. tostring(label) .. ")", pct == 0.22 and off and label:find("^Off%-spec: %+22%% Healer"))
  RES.DPS = { delta = 1, pct = 0.04 }
  pct, label, off = LF:Upgrade("x")
  check("main spec +4% wins over off-spec", pct == 0.04 and not off and label == "+4% Shadow")
  -- in Holy: the healer upgrade is main spec now
  ACTIVE = "HEAL"; RES.HEAL.pct = 0.065; RES.HEAL.delta = 1.55
  pct, label, off = LF:Upgrade("x")
  check("in Holy: +6.5% counts", pct == 0.065 and not off)
  -- spec unknown: old behaviour (best of all)
  ACTIVE = nil
  pct, label, off = LF:Upgrade("x")
  check("spec unknown: best of all", pct == 0.065 and not off)
  -- threshold setting
  ACTIVE = "DPS"; RES.DPS = { delta = -4.5, pct = -0.217 }; RES.HEAL.pct = 0.12; RES.HEAL.delta = 3
  check("12% off-spec below 15%", LF:Upgrade("x") == nil)
  ns.settings.offspecUpgradeMin = 0.10
  check("setting lowers it", LF:Upgrade("x") == 0.12)
  ns.settings.offspecUpgradeMin = nil
  -- UpgradePct (chase special-effect slack) uses the spec you're in
  check("UpgradePct = Shadow's", math.abs(LF:UpgradePct("x") + 0.217) < 1e-9)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
