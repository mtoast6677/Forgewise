# 1.0.91: WoW Forever sends AUCTION_CANCELED when an auction sells; the AH's own list decides the status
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
  local A = ns.Auctions
  local NOW = 1800000000
  time = function() return NOW end
  local queued = {}
  C_Timer.After = function(_, fn) table.insert(queued, fn) end
  local function run() local q = queued; queued = {}; for _, f in ipairs(q) do f() end end
  local queries = 0
  local OWNED = {}
  C_AuctionHouse = { QueryOwnedAuctions = function() queries = queries + 1 end, GetNumOwnedAuctions = function() return #OWNED end, GetOwnedAuctionInfo = function(i) return OWNED[i] end }
  local function lst(id, name, st, secs, buy) return { auctionID = id, itemKey = { itemID = id }, itemLink = "|Hitem:" .. id .. "::|h[" .. name .. "]|h", status = st, quantity = 1, timeLeftSeconds = secs, buyoutAmount = buy } end
  local function get(id) for _, e in ipairs(A:List()) do if e.id == id then return e end end end
  OWNED = { lst(1, "Large Brilliant Shard", 0, 12 * 3600, 21555), lst(2, "Morning Glory Dew", 0, 12 * 3600, 533), lst(3, "Dream Dust", 0, 12 * 3600, 2018) }
  FIRE("OWNED_AUCTIONS_UPDATED")
  check("3 listed", A:Summary().active == 3)
  -- shard sells: the game fires AUCTION_CANCELED, then the AH list shows it sold
  FIRE("AUCTION_CANCELED", 1)
  check("cancel alone doesn't end it", get(1).status == "active")
  run()
  check("re-query after the cancel event", queries >= 1)
  OWNED[1] = lst(1, "Large Brilliant Shard", 1, 3540, 21555)
  FIRE("OWNED_AUCTIONS_UPDATED")
  check("shard sold", get(1).status == "sold" and get(1).deliverAt == NOW + 3540)
  -- a real cancel: gone from the list
  FIRE("AUCTION_CANCELED", 3)
  table.remove(OWNED, 3)
  FIRE("OWNED_AUCTIONS_UPDATED")
  check("real cancel: cancelled", get(3).status == "canceled")
  -- old data: entries wrongly marked cancelled get fixed by the AH list
  get(2).status = "canceled"; get(2).ended = NOW
  local e4 = { id = 4, name = "Illusion Dust", status = "canceled", ended = NOW - 100, posted = NOW - 500, buyout = 3266, qty = 2 }
  table.insert(A:List(), e4)
  table.insert(OWNED, lst(4, "Illusion Dust", 1, 3000, 3266))
  FIRE("OWNED_AUCTIONS_UPDATED")
  check("wrongly cancelled listing back to listed", get(2).status == "active" and not get(2).ended)
  check("wrongly cancelled sale now sold", e4.status == "sold" and e4.price == 3266)
  check("sold dashboard counts both", A:Summary().sold == 2)
  check("log says what it fixed", (function() for _, l in ipairs(A:Store().log) do if l[2] == "sync listed" and l[4]:find("was canceled") then return true end end end)())
  -- collected stays collected
  get(1).status = "collected"
  FIRE("OWNED_AUCTIONS_UPDATED")
  check("collected not revived", get(1).status == "collected")
  -- expired by time still works when no cancel was seen
  OWNED = { lst(5, "Wool Cloth", 0, 1800, 300) }
  FIRE("OWNED_AUCTIONS_UPDATED")
  NOW = NOW + 2000
  OWNED = {}
  FIRE("OWNED_AUCTIONS_UPDATED")
  check("expired", get(5).status == "expired")
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
