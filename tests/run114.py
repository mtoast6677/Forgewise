# 1.0.80: a "buyer has been found" message wins over an earlier cancelled/ended mark; auction event log (/fw ahlog)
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
  C_Timer.After = function(_, fn) fn() end
  local OWNED = {
    { auctionID = 41, itemKey = { itemID = 13444 }, itemLink = "|cffffffff|Hitem:13444::|h[Major Mana Potion]|h|r", status = 0, quantity = 1, timeLeftSeconds = 12 * 3600, buyoutAmount = 40000 },
  }
  C_AuctionHouse = { QueryOwnedAuctions = function() end, GetNumOwnedAuctions = function() return #OWNED end, GetOwnedAuctionInfo = function(i) return OWNED[i] end }
  FIRE("OWNED_AUCTIONS_UPDATED")
  -- the game says cancelled first, then the sale message arrives
  FIRE("AUCTION_CANCELED", 41)
  check("cancel noted, not trusted alone", A:List()[1].status == "active" and A:List()[1].cancelAt)
  NOW = NOW + 5
  FIRE("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Major Mana Potion.")
  local e = A:List()[1]
  check("sale wins: now sold", e.status == "sold" and #A:List() == 1)
  check("gold on the way 4g minus 5%", A:Summary().incoming == 38000)
  check("due in 60 minutes", e.deliverAt == NOW + 3600)
  -- same when the listing vanished from the AH list first ("ended")
  OWNED = { { auctionID = 42, itemKey = { itemID = 4338 }, itemLink = "|cffffffff|Hitem:4338::|h[Mageweave Cloth]|h|r", status = 0, quantity = 20, timeLeftSeconds = 12 * 3600, buyoutAmount = 30000 } }
  FIRE("OWNED_AUCTIONS_UPDATED")
  OWNED = {}
  FIRE("OWNED_AUCTIONS_UPDATED")
  local m
  for _, x in ipairs(A:List()) do if x.id == 42 then m = x end end
  check("vanished listing: ended", m.status == "ended")
  FIRE("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Mageweave Cloth.")
  check("then sold", m.status == "sold" and m.price == 30000)
  -- an old cancellation (2+ days ago) isn't revived
  OWNED = { { auctionID = 43, itemKey = { itemID = 2589 }, itemLink = "|cffffffff|Hitem:2589::|h[Linen Cloth]|h|r", status = 0, quantity = 1, timeLeftSeconds = 7200, buyoutAmount = 100 } }
  FIRE("OWNED_AUCTIONS_UPDATED")
  FIRE("AUCTION_CANCELED", 43)
  OWNED = {}
  FIRE("OWNED_AUCTIONS_UPDATED")
  NOW = NOW + 3 * 86400
  FIRE("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Linen Cloth.")
  local old
  for _, x in ipairs(A:List()) do if x.id == 43 then old = x end end
  check("old cancel stays cancelled", old.status == "canceled")
  -- log
  local log = A:Store().log
  local kinds = {}
  for _, l in ipairs(log) do kinds[l[2]] = true end
  check("log has cancel, sale and sync events", kinds["AUCTION_CANCELED"] and kinds["sold msg"] and kinds["sync gone"])
  local printed = 0
  local oldPrint = ns.Print
  ns.Print = function() printed = printed + 1 end
  SlashCmdList.WOWFORDUMMIES("ahlog 5")
  ns.Print = oldPrint
  check("/fw ahlog prints", printed == 6)
  for i = 1, 150 do A:Log("x", i) end
  check("log capped at 100", #A:Store().log == 100)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
