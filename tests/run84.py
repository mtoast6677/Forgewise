# valuable drop rule: any quality (white pet, trade item) worth 50g+ -> epic alert, own bar in every preset
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local LF = ns.LootFilter
  local INFO = {
    [8485] = { "Cat Carrier (Bombay)", 1, 0, 15, 2 },   -- white pet, no binding
    [8486] = { "Cat Carrier (Cornish Rex)", 1, 0, 15, 1 }, -- bind on pickup
    [4306] = { "Silk Cloth", 1, 0, 7, 0 },
  }
  C_Item.GetItemInfo = function(id)
    if type(id) == "string" then id = tonumber(id:match("item:(%d+)")) end
    local i = INFO[id]; if not i then return nil end
    return i[1], "|cffffffff|Hitem:" .. id .. "|h[" .. i[1] .. "]|h|r", i[2], 30, 0, "Misc", "Junk", 1, "", 1, 100, i[4], 0, i[5]
  end
  C_Item.GetItemInfoInstant = function(l) local id = tonumber(tostring(l):match("item:(%d+)")) or l; return id end
  local function L(id) return "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[x]|h|r" end
  AH[8485] = { 800000, 0 }   -- 80g pet
  AH[8486] = { 900000, 0 }
  AH[4306] = { 2000, 0 }
  if ns.ResetPriceCache then ns:ResetPriceCache() end
  ns.settings.lootPreset = "leveling"
  local a, why, v = LF:Classify(L(8485))
  check("80g white pet: epic alert as valuable drop (" .. tostring(a) .. "/" .. tostring(why) .. ")", a == "epic" and why == "bigworth" and v and v > 500000)
  check("soulbound pet: not valuable (can't sell)", select(2, LF:Classify(L(8486))) ~= "bigworth")
  check("cheap cloth: no big alert", select(2, LF:Classify(L(4306))) ~= "bigworth")
  ns.settings.dropBigValueMin = 1000000
  check("raising the bar to 100g: the 80g pet drops to the normal valuable rule", select(2, LF:Classify(L(8485))) == "worth")
  check("still Leveling preset (own bar, not a preset value)", LF:Mode() == "leveling")
  ns.settings.dropBigValueMin = nil
  ns.settings.dropBigValue = false
  check("turned off", select(2, LF:Classify(L(8485))) ~= "bigworth")
  ns.settings.dropBigValue = nil
  -- toast says what it's worth
  local toast
  local oT = ns.LootSounds.Toast
  ns.LootSounds.Toast = function(self, tier, link, title, extra) toast = { tier = tier, title = title, extra = extra } end
  ns.LootSounds:Check({ L(8485) }, "test")
  check("popup: Valuable drop! with its value (" .. tostring(toast and toast.extra) .. ")", toast and toast.title == "Valuable drop!" and toast.extra and toast.extra:find("AH", 1, true))
  ns.LootSounds.Toast = oT
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
