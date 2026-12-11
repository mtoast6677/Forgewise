# 1.0.78: Forever's new mobs (no classic data) show drop rates from your own + shared kills
# even with blending off; drop data is shared whenever sharing is on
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
  local D = ns.Drops
  ns.settings.dropBlend = false; ns.settings.dropShare = true
  local s = ns.db.drops
  -- a Forever-only mob (no classic entry) you've looted 20 times
  local NEW = 256799
  check("test mob has no classic data", D:Classic(NEW) == nil)
  s.own[NEW] = { k = 20, c = 4000, i = { [4338] = 10, [265821] = 5 }, name = "Twilight Champion", lvl = 52 }
  local r = D:Lookup(NEW)
  check("Forever mob shows with blending off", r ~= nil and r.source == "forever" and r.corpses == 20)
  local p = {}
  for _, row in ipairs(r and r.rows or {}) do p[row.id] = row.p end
  check("rates from your kills (Mageweave 50%, 25%)", math.abs((p[4338] or 0) - 0.5) < 1e-9 and math.abs((p[265821] or 0) - 0.25) < 1e-9)
  check("coins per kill", math.abs(r.coins - 200) < 1e-9)
  -- a mob seen but never looted: nothing to show
  s.own[999001] = { k = 0, c = 0, i = {}, kills = 3, name = "Unlooted" }
  check("no corpses: no lookup", D:Lookup(999001) == nil)
  -- classic mob: your loot still ignored with blending off
  s.own[6] = { k = 50, c = 0, i = { [2589] = 50 } }
  local rc = D:Lookup(6)
  check("classic mob stays classic-only", rc and rc.source == "classic")
  local hasLinen = false
  for _, row in ipairs(rc.rows) do if row.id == 2589 then hasLinen = true end end
  check("your classic-mob loot not mixed in", not hasLinen)

  -- sharing works with blending off
  local SENT = {}
  C_ChatInfo = C_ChatInfo or {}
  C_ChatInfo.SendAddonMessage = function(prefix, text, ch) SENT[#SENT+1] = { prefix, text, ch } end
  IsInGuild = function() return true end
  InCombatLockdown = function() return false end
  -- loot a Twilight Champion corpse (adds to what gets shared)
  GetNumLootItems = function() return 1 end
  GetLootSourceInfo = function() return "Creature-0-0-0-0-256799-0000000001", 1 end
  GetLootSlotType = function() return 1 end
  GetLootSlotInfo = function() return nil, "x", 1 end
  GetLootSlotLink = function() return "|Hitem:4338::|h[Mageweave Cloth]|h" end
  FIRE("LOOT_READY")
  check("corpse recorded", s.own[NEW].k == 21)
  D:Flush()
  local chans = {}
  for _, m in ipairs(SENT) do chans[#chans+1] = tostring(m[3]) end
  check("shares with blending off (" .. table.concat(chans, ",") .. ")", #SENT > 0 and SENT[1][1] == "WFDDROP" and SENT[1][2]:find("^D1:256799:1:") ~= nil)
  ns.settings.dropShare = false
  SENT = {}
  GetLootSourceInfo = function() return "Creature-0-0-0-0-256799-0000000002", 1 end
  FIRE("LOOT_READY")
  D:Flush()
  check("no sharing when off", #SENT == 0)
  ns.settings.dropShare = true

  -- someone else's corpses add to the Forever mob
  FIRE("CHAT_MSG_ADDON", "WFDDROP", "D1:256799:10:2000:4338=4", "GUILD", "Ella-Realm")
  local r2 = D:Lookup(NEW)
  check("shared corpses counted (" .. tostring(r2.corpses) .. ")", r2.corpses == s.own[NEW].k + 10 and r2.shared == 10)
  ns.settings.dropShare = false
  check("sharing off ignores shared", D:Lookup(NEW).shared == 0)
  ns.settings.dropShare = true
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
