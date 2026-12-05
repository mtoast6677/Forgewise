# Luck MMR only from gear upgrades (any level) and valuable BoEs
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0].replace('# 1.0.10: vendor glow, vendor toggles, spec picker','# mmr gating')
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  ns.settings.rolls = true
  local R = ns.Rolls
  GetMaxPlayerLevel = function() return 60 end
  -- item table: id -> quality, reqLevel, bindType
  ITEMS = { [1001] = { 3, 30, 2 }, [1002] = { 2, 30, 2 }, [1003] = { 4, 60, 1 }, [1004] = { 3, 58, 1 }, [1005] = { 2, 20, 1 }, [1006] = { 3, 40, 2 } }
  C_Item.GetItemInfo = function(link)
    local id = tonumber(tostring(link):match("item:(%d+)"))
    local t = ITEMS[id]; if not t then return nil end
    return "Item" .. id, link, t[1], 60, t[2], "Armor", "Cloth", 1, "INVTYPE_CHEST", 1, 1, 4, 1, t[3]
  end
  AH[1001] = { 250000, 0 }  -- 25g BoE
  AH[1002] = { 50000, 0 }   -- 5g BoE green
  UPG = { [1003] = true }
  ns.Gear.Compare = function(self, link) local id = tonumber(link:match("item:(%d+)")); return { DPS = { up = UPG[id] } } end
  ns.Gear.BestUpgrade = function(self, res) return res.DPS.up and {} or nil end
  local function L(id) return "|cff0070dd|Hitem:" .. id .. "::::|h[Item" .. id .. "]|h|r" end
  local c1 = R:MMRItem(L(1001)); check("BoE worth 25g counts", c1)
  local c2, w2 = R:MMRItem(L(1002)); check("BoE worth 5g does not (" .. tostring(w2) .. ")", not c2)
  check("BoE blue with no AH price counts", R:MMRItem(L(1006)))
  check("endgame upgrade counts", R:MMRItem(L(1003)))
  local c4, w4 = R:MMRItem(L(1004)); check("endgame non-upgrade does not (" .. tostring(w4) .. ")", not c4)
  check("low-level bind-on-pickup non-upgrade does not", not R:MMRItem(L(1005)))
  UPG[1005] = true
  check("leveling upgrade (lvl 20, bind on pickup) counts", R:MMRItem(L(1005)))
  UPG[1002] = true
  check("cheap BoE that's an upgrade counts", R:MMRItem(L(1002)))
  UPG[1005] = nil; UPG[1002] = nil
  ns.settings.mmrBoeMin = 300000
  check("value limit is a setting", not R:MMRItem(L(1001)))
  ns.settings.mmrBoeMin = 200000
  -- /random rolls no longer move MMR
  local me = UnitName("player")
  local before = R:MyAccount().mmr or 1500
  R:OnSystem("Chris rolls 100 (1-100)")
  check("/random 100 leaves MMR alone", (R:MyAccount().mmr or 1500) == before)
  check("but still counts for stats", (R:Scope("lifetime")[me] or {}).n == 1)
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
