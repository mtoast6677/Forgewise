# 1.0.85: BiS drops glow (main: orange/purple/blue, off-spec: pink/teal/silver + OS tag) on loot window + roll frames,
# from AtlasLoot Forever BiS ToolTip lists, only when better than what you wear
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
  local B = ns.Bis
  C_Timer.After = function(_, fn) fn() end
  check("on by default", ns.settings.bisGlow ~= false and ns.settings.bisGlowOffspec ~= false)
  check("no AtlasLoot BiS addon: no glow", B:ForItem("|Hitem:5001::|h[x]|h") == nil and not B:Available())
  -- a priest, in Shadow, also picked Holy
  UnitClass = function() return "Priest", "PRIEST" end
  ns.Gear.ActiveSpec = function() return "Shadow", "DPS" end
  ns.Gear.SelectedSpecs = function() return { { name = "Shadow", role = "DPS" }, { name = "Holy", role = "HEAL" } } end
  -- items: equip slots
  local LOC = { [5001] = "INVTYPE_HEAD", [5002] = "INVTYPE_HEAD", [5003] = "INVTYPE_HEAD", [5004] = "INVTYPE_HEAD",
                [5005] = "INVTYPE_FINGER", [5006] = "INVTYPE_FINGER", [5007] = "INVTYPE_FINGER", [5008] = "INVTYPE_HEAD", [5009] = "INVTYPE_HEAD", [5010] = "INVTYPE_HEAD" }
  local oldInst = C_Item.GetItemInfoInstant
  C_Item.GetItemInfoInstant = function(x)
    local id = type(x) == "string" and tonumber(x:match("item:(%d+)")) or x
    if LOC[id] then return id, nil, nil, LOC[id] end
    return oldInst(x)
  end
  -- AtlasLoot BiS ToolTip data (as that addon registers it)
  sliccNote = { BIS = {}, Items = {} }
  local function reg(cls, spec) local o = { class = cls, spec = spec, comment = "" }; o.ID = cls .. spec; sliccNote.BIS[o.ID] = o; return o end
  local function rec(o, id, r) sliccNote.Items[tostring(id)] = sliccNote.Items[tostring(id)] or {}; sliccNote.Items[tostring(id)][o.ID] = tostring(r) end
  local sh, ho, mage = reg("Priest", "Shadow_P0"), reg("Priest", "Holy_P0"), reg("Mage", "Fire_P0")
  rec(sh, 5001, 1); rec(sh, 5002, 3); rec(sh, 5003, 7); rec(sh, 5004, 4)
  rec(ho, 5008, 1); rec(ho, 5009, 4); rec(ho, 5010, 9)
  rec(mage, 5004, 1)
  rec(sh, 5005, 2); rec(sh, 5006, 5); rec(sh, 5007, 6)
  local WORN = { [1] = 5004, [11] = 5005, [12] = 5007 }   -- wearing the rank-4 Shadow helm; rings rank 2 and 6
  GetInventoryItemID = function(_, slot) return WORN[slot] end
  local L = function(id) return "|cffa335ee|Hitem:" .. id .. "::|h[Item " .. id .. "]|h|r" end
  local r = B:ForItem(L(5001))
  check("main BiS: orange", r and r.tier == "bis" and not r.off and r.color == B.COLORS.main.bis and B:TagText(r) == "BiS")
  r = B:ForItem(L(5002))
  check("main rank 3 (better than your rank 4): purple #3", r and r.tier == "top5" and r.rank == 3 and B:TagText(r) == "#3")
  check("main rank 7 (worse than your rank 4): no glow", B:ForItem(L(5003)) == nil)
  check("the helm you wear: no glow", B:ForItem(L(5004)) == nil)
  r = B:ForItem(L(5006))
  check("ring rank 5 beats your weaker ring (6): purple", r and r.tier == "top5")
  check("ring rank 7 (not on list) no glow", B:ForItem(L(5007)) == nil)
  r = B:ForItem(L(5008))
  check("off-spec BiS: pink OS BiS", r and r.off and r.tier == "bis" and r.color == B.COLORS.off.bis and B:TagText(r) == "OS BiS")
  r = B:ForItem(L(5009))
  check("off-spec rank 4: teal OS #4", r and r.off and r.tier == "top5" and B:TagText(r) == "OS #4")
  r = B:ForItem(L(5010))
  check("off-spec rank 9: silver", r and r.off and r.tier == "top10" and r.color == B.COLORS.off.top10)
  ns.settings.bisGlowOffspec = false
  check("off-spec off: no off glow", B:ForItem(L(5008)) == nil and B:ForItem(L(5001)) ~= nil)
  ns.settings.bisGlowOffspec = true
  -- main beats off: an item on both lists shows main
  rec(ho, 5002, 1)
  r = B:ForItem(L(5002))
  check("main spec wins over off-spec", r and not r.off and r.rank == 3)
  -- phase from the AtlasLoot addon: Phase 2 lists only
  slcDB = { bisPhase = 2 }
  check("other phase: no glow", B:ForItem(L(5001)) == nil)
  slcDB = nil
  -- blue tier
  rec(sh, 5003, 8); WORN[1] = nil
  r = B:ForItem(L(5003))
  check("rank 8 vs nothing on list: blue", r and r.tier == "top10" and r.color == B.COLORS.main.top10)
  WORN[1] = 5004
  -- loot window (classic buttons) and roll frames
  local made = 0
  local oldMake = ns.MakeGlow
  ns.MakeGlow = function(self, f, c, inset) made = made + 1; local g = { on = false, c = c }; g.Start = function(s) s.on = true end; g.Stop = function(s) s.on = false end; return g end
  LootButton1 = CreateFrame("Button"); LootButton1:Show(); LootButton1.slot = 1
  LootButton2 = CreateFrame("Button"); LootButton2:Show(); LootButton2.slot = 2
  GetLootSlotLink = function(s) return s == 1 and L(5001) or L(5003 + 100) end
  FIRE("LOOT_OPENED")
  local m1, m2 = B:MarkOf(LootButton1), B:MarkOf(LootButton2)
  check("loot slot glows BiS", m1 and m1.tier == "bis")
  check("other loot slot plain", m2 == nil)
  FIRE("LOOT_CLOSED")
  check("cleared on close", B:MarkOf(LootButton1) == nil)
  GroupLootFrame1 = CreateFrame("Frame"); GroupLootFrame1:Show(); GroupLootFrame1.rollID = 9
  GroupLootFrame1.IconFrame = CreateFrame("Frame")
  GetLootRollItemLink = function(id) return id == 9 and L(5008) or nil end
  FIRE("START_LOOT_ROLL", 9, 60000)
  local m = B:MarkOf(GroupLootFrame1.IconFrame)
  check("roll frame item box glows off-spec BiS", m and m.off and m.tier == "bis")
  GroupLootFrame1:Hide()
  FIRE("CANCEL_LOOT_ROLL", 9)
  check("roll frame cleared", B:MarkOf(GroupLootFrame1.IconFrame) == nil)
  ns.settings.bisGlow = false
  check("setting off: nothing", B:ForItem(L(5001)) == nil)
  ns.settings.bisGlow = true
  ns.MakeGlow = oldMake
  check("glows made", made >= 2)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
