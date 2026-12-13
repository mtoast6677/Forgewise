# 1.0.79: Auctions - your listings, what sold, gold on the way and when it reaches your mailbox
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
  local A, H = ns.Auctions, ns.Hub
  local NOW = 1800000000
  time = function() return NOW end
  C_Timer.After = function(_, fn) fn() end
  check("on by default", ns.settings.ahTracker ~= false)
  -- the auction house's owned list
  local OWNED = {
    { auctionID = 11, itemKey = { itemID = 4338 }, itemLink = "|cffffffff|Hitem:4338::|h[Mageweave Cloth]|h|r", status = 0, quantity = 20, timeLeftSeconds = 12 * 3600, buyoutAmount = 30000 },
    { auctionID = 12, itemKey = { itemID = 4306 }, itemLink = "|cffffffff|Hitem:4306::|h[Silk Cloth]|h|r", status = 0, quantity = 20, timeLeftSeconds = 2 * 3600, buyoutAmount = 20000 },
    { auctionID = 13, itemKey = { itemID = 7068 }, itemLink = "|cffffffff|Hitem:7068::|h[Elemental Fire]|h|r", status = 1, quantity = 1, timeLeftSeconds = 1500, buyoutAmount = 100000 },
  }
  local queried = 0
  C_AuctionHouse = {
    QueryOwnedAuctions = function() queried = queried + 1 end,
    GetNumOwnedAuctions = function() return #OWNED end,
    GetOwnedAuctionInfo = function(i) return OWNED[i] end,
  }
  FIRE("AUCTION_HOUSE_SHOW")
  check("asks for your auctions at the AH", queried == 1)
  FIRE("OWNED_AUCTIONS_UPDATED")
  local s = A:Summary()
  check("2 listed", s.active == 2 and s.activeValue == 50000)
  check("1 sold on the way: 10g minus 5% = 9g 50s", s.sold == 1 and s.incoming == 95000)
  check("delivery from the AH's time left (25m)", s.nextAt == NOW + 1500)
  -- a sale caught from the system message, away from the AH
  NOW = NOW + 600
  FIRE("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Silk Cloth.")
  s = A:Summary()
  check("chat sale counted", s.sold == 2 and s.active == 1 and s.incoming == 95000 + 19000)
  local silk
  for _, e in ipairs(A:List()) do if e.id == 12 then silk = e end end
  check("silk due 60 minutes after it sold", silk.deliverAt == NOW + 3600)
  check("Until text", A.Until(NOW + 3900, NOW) == "1h 05m" and A.Until(NOW + 120, NOW) == "2m")
  -- 25 minutes later the Elemental Fire mail has arrived
  NOW = NOW + 1000
  s = A:Summary()
  check("first sale now in the mailbox", s.mail == 1 and s.mailGold == 95000 and s.sold == 1)
  -- mailbox: you take the gold, then close
  GetInboxNumItems = function() return 0 end
  GetInboxInvoiceInfo = function() return nil end
  FIRE("MAIL_CLOSED")
  s = A:Summary()
  check("collected after emptying the mail", s.mail == 0)
  local fire
  for _, e in ipairs(A:List()) do if e.id == 13 then fire = e end end
  check("history says sold", fire.status == "collected")
  -- a sale mail you left in the box stays "in your mailbox"
  NOW = NOW + 3600
  GetInboxNumItems = function() return 1 end
  GetInboxInvoiceInfo = function(i) return "seller", "Silk Cloth", "Buyer", 0, 20000, 100, 1000 end
  FIRE("MAIL_CLOSED")
  check("uncollected sale stays in the mailbox", A:Summary().mail == 1)
  -- expiry message
  FIRE("CHAT_MSG_SYSTEM", "Your auction of Mageweave Cloth has expired.")
  check("expired from chat", A:Summary().active == 0)
  -- cancel event
  OWNED = { { auctionID = 21, itemKey = { itemID = 2589 }, itemLink = "|cffffffff|Hitem:2589::|h[Linen Cloth]|h|r", status = 0, quantity = 5, timeLeftSeconds = 7200, buyoutAmount = 500 } }
  FIRE("AUCTION_HOUSE_AUCTION_CREATED", 21)
  check("new post picked up", queried >= 2)
  FIRE("OWNED_AUCTIONS_UPDATED")
  check("new listing", A:Summary().active == 1)
  FIRE("AUCTION_CANCELED", 21)
  OWNED = {}
  FIRE("OWNED_AUCTIONS_UPDATED")   -- the re-query after the cancel: gone
  check("cancelled", A:Summary().active == 0)
  -- a listing that runs out with no message
  OWNED = { { auctionID = 31, itemKey = { itemID = 2592 }, itemLink = "|cffffffff|Hitem:2592::|h[Wool Cloth]|h|r", status = 0, quantity = 1, timeLeftSeconds = 1800, buyoutAmount = 300 } }
  FIRE("OWNED_AUCTIONS_UPDATED")
  NOW = NOW + 4000
  check("expired by time", A:Summary().active == 0)
  -- a sale of something listed before Forgewise saw it
  FIRE("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Thorium Bar.")
  check("unknown listing sale still on the way", A:Summary().sold == 1)

  -- page and dashboard
  local page
  for _, p in ipairs(H.PAGES) do if p.key == "auctions" then page = p end end
  check("Auctions page in the sidebar", page and page.section == "info")
  local items = page.build()
  local kinds = {}
  for _, it in ipairs(items) do kinds[it.t] = (kinds[it.t] or 0) + 1 end
  check("page: stats, headers, rows", kinds.stats == 1 and (kinds.ahrow or 0) >= 4 and (kinds.header or 0) >= 3)
  check("page renders", pcall(function() H:Open("auctions") end))
  local card
  for _, c in ipairs(H:DashData()) do if c.page == "auctions" then card = c end end
  check("dashboard card", card and card.label == "AUCTIONS")
  check("card shows gold arriving", card and card.l2:find("arriving") ~= nil)
  -- off
  ns.settings.ahTracker = false
  FIRE("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Copper Bar.")
  check("off: nothing tracked", A:Summary().sold == 1)
  local off = false
  for _, c in ipairs(H:DashData()) do if c.page == "auctions" then off = true end end
  check("off: no dashboard card", not off)
  ns.settings.ahTracker = true
  -- clear history
  A:ClearHistory()
  check("clear history keeps open items", A:Summary().sold == 1 and #A:Groups().history == 0)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
