# 1.0.55: loot meter tracks AH value and vendor value; each is its own entry in the title dropdown
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  ns.settings.rolls = true
  FrameClass.SetShown = function(self, v) if v then self:Show() else self:Hide() end end
  local R, M = ns.Rolls, ns.LuckMeter
  local function L(id, name) return "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r" end
  AH[4306] = { 2000, 0 }
  local me = UnitName("player")
  FIRE("CHAT_MSG_LOOT", "You receive loot: " .. L(4306, "Silk Cloth") .. "x3.")     -- AH 20s, vendor 1s50c
  FIRE("CHAT_MSG_LOOT", "Frank Tuddrussel receives loot: " .. L(1520, "Troll Sweat") .. "x20.") -- vendor 71c each
  local cut = 1 - (ns.settings.ahCut or 0.05)
  local mine = R:Scope("dungeon")[me]
  local fr = R:Scope("dungeon")["Frank Tuddrussel"]
  check("AH value tracked (" .. tostring(mine.lootValue) .. ")", mine.lootValue == math.floor(2000 * cut) * 3)
  check("vendor value tracked (" .. tostring(mine.lootVendor) .. ")", mine.lootVendor == 150 * 3)
  check("vendor-only item same both ways", fr.lootValue == 1420 and fr.lootVendor == 1420)
  check("kept per character and lifetime too", R:Scope("character")[me].lootVendor == 450 and R:Scope("lifetime")[me].lootVendor == 450)
  local ah = R:Rows("dungeon", "value")
  check("AH value: silk first", ah[1].name == me)
  local ven = R:Rows("dungeon", "vendor")
  check("vendor value: sweat first, rows carry vendor totals", ven[1].name == "Frank Tuddrussel" and ven[2].lootValue == 450)
  -- dropdown: both entries, each opens the Loot tab with its own numbers
  M:Show(); ns.settings.luckSimple = false; M:Render()
  local items = {}
  for _, it in ipairs(M.menu.items) do items[it.key] = it end
  check("dropdown has AH value and Vendor value", items.value and items.vendor and items.value.name:GetText() == "AH value" and items.vendor.name:GetText() == "Vendor value")
  items.vendor:GetScript("OnClick")(items.vendor)
  check("Vendor value opens the Loot tab", ns.settings.luckView == "loot" and ns.settings.lootValueKind == "vendor" and M.LootMetric() == "vendor")
  local lines = M:AnnounceLines()
  check("announce says vendor value (" .. tostring(lines[1]) .. ")", lines[1] and lines[1]:find("vendor value") ~= nil)
  items.value:GetScript("OnClick")(items.value)
  check("AH value switches back", ns.settings.luckView == "loot" and M.LootMetric() == "value")
  lines = M:AnnounceLines()
  check("announce says AH value (" .. tostring(lines[1]) .. ")", lines[1] and lines[1]:find("AH value") ~= nil)
  -- old saved data without a vendor total doesn't break anything
  R:Scope("dungeon")["Old Timer"] = { lootValue = 5000, lootItems = 2 }
  local ok = pcall(function() return R:Rows("dungeon", "vendor") end)
  check("old records without vendor totals", ok)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
