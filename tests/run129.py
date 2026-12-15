# 1.0.96: chase epics (rare drops that help you: upgrade, BiS or special effect) play the Tier 1 alert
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
  local LF, D = ns.LootFilter, ns.Drops
  -- real bundled data: Headmaster's Charge (13937)
  local p = LF:ChanceOf(13937)
  check("Headmaster's Charge drop chance known (" .. tostring(p) .. ")", p and p > 0 and p <= 0.05)
  check("cached", LF:ChanceOf(13937) == p)
  -- an item mobs drop often isn't chase
  check("unknown item: no chance", LF:ChanceOf(99999999) == nil)
  -- stubs for a drop
  local INFO = { name = "Headmaster's Charge", quality = 4, equipLoc = "INVTYPE_2HWEAPON", classID = 2, subClassID = 10, reqLevel = 57, bindType = 1 }
  ns.ItemInfo = function(_, id) return INFO end
  LF.Usable = function() return true end
  local PCT = -0.08
  LF.UpgradePct = function() return PCT end
  LF.Upgrade = function() if PCT > 0 then return PCT, ("+%d%% Shadow"):format(math.floor(PCT * 100 + 0.5)) end end
  local TIP = { { leftText = "Headmaster's Charge" }, { leftText = "Use: Gives 20 additional intellect to party members within 30 yards." } }
  C_TooltipInfo = C_TooltipInfo or {}
  C_TooltipInfo.GetHyperlink = function() return { lines = TIP } end
  local link = "|cffa335ee|Hitem:13937::::|h[Headmaster's Charge]|h|r"
  C_Item.GetItemInfoInstant = function(x) local id = tonumber(tostring(x):match("item:(%d+)")) or tonumber(x); return id, "Weapon", "Staves", "INVTYPE_2HWEAPON", 0, 2, 10 end
  local a, why, _, _, label = LF:Classify(link)
  check("special effect, 8% weaker stats: Tier 1 (" .. tostring(a) .. "/" .. tostring(label) .. ")", a == "tier1" and why == "chase" and label:find("special effect"))
  PCT = -0.3
  a = LF:Classify(link)
  check("far weaker stats: not chase", a ~= "tier1" or select(2, LF:Classify(link)) ~= "chase")
  PCT = 0.04
  TIP = { { leftText = "x" } }
  LF.ResetChanceCache()
  -- effect cache keyed by item: a different item id for the no-effect case
  local a2, w2, _, _, l2 = LF:Classify("|cffa335ee|Hitem:13937::::|h[Headmaster's Charge]|h|r")
  check("small stat upgrade: Tier 1 (" .. tostring(l2) .. ")", a2 == "tier1" and w2 == "chase" and l2:find("%+4%%"))
  -- common epic (drops 20%): not chase
  local oldW = D.WhoDrops
  D.WhoDrops = function() return { { p = 0.2 } } end
  LF.ResetChanceCache()
  local a3, w3 = LF:Classify(link)
  check("common epic: not chase", w3 ~= "chase")
  -- setting off
  D.WhoDrops = function() return { { p = 0.01 } } end
  LF.ResetChanceCache()
  ns.settings.t1Chase = false
  local a4, w4 = LF:Classify(link)
  check("rule off: not chase", w4 ~= "chase")
  ns.settings.t1Chase = nil
  -- blue items are never chase
  INFO.quality = 3
  local a5, w5 = LF:Classify(link)
  check("blue: not chase", w5 ~= "chase")
  D.WhoDrops = oldW
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
