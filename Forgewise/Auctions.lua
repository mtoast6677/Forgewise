-- Forgewise: your auction house listings, what sold, and the gold on its way to your mailbox
--
-- Listings are read from the auction house (your owned auctions) whenever you're there.
-- Sales and expiries are also caught anywhere from the system messages ("A buyer has been
-- found for your auction of ..."), so a sale shows up even while you're out questing.
--
-- Gold you'll receive = sale price minus the auction house cut (5%); your deposit comes
-- back on top. Auction mail takes 60 minutes in WoW Forever (Blizzard's Nov 10 hotfix notes
-- restored "the intended 60-minute delivery time"), so a sale's gold is due an hour after it
-- sold. When the auction house tells us the time left on a sold auction, that's used instead.
--
-- Per character (ForgewiseCharDB.auctions): mail goes to the character who listed it.
--   list[i] = { id, itemID, name, link, qty, buyout, bid, posted, expires,
--               status = "active" | "sold" | "mail" | "collected" | "expired" | "canceled" | "ended",
--               soldAt, deliverAt, price, ended }
local _, ns = ...
local A = {}
ns.Auctions = A

A.CUT = 0.05            -- auction house cut on a sale
A.MAIL_DELAY = 3600     -- seconds from sale to mailbox
A.KEEP = 300            -- finished listings kept in the history
local BANDS = { [0] = 30 * 60, [1] = 2 * 3600, [2] = 12 * 3600, [3] = 48 * 3600 }   -- AuctionHouseTimeLeftBand upper bounds

local function enabled() return ns.settings and ns.settings.ahTracker ~= false end

-- Event log (last 100): what the game told us, so a wrong status can be traced. /fw ahlog
function A:Log(ev, a, b)
    local st = A:Store()
    st.log = st.log or {}
    local log = st.log
    log[#log + 1] = { time(), ev, a ~= nil and tostring(a) or nil, b ~= nil and tostring(b) or nil }
    while #log > 100 do table.remove(log, 1) end
end

function A:Store()
    local c = ns.char or {}
    c.auctions = c.auctions or { list = {} }
    c.auctions.list = c.auctions.list or {}
    return c.auctions
end
function A:List() return A:Store().list end

local function nameOf(link, itemID)
    local n = link and link:match("%[(.-)%]")
    if not n and itemID and C_Item and C_Item.GetItemNameByID then n = C_Item.GetItemNameByID(itemID) end
    return n
end

local function money(v)
    if type(v) == "number" then return v end
    if v ~= nil then return tonumber(tostring(v)) or 0 end   -- BigUInteger
    return 0
end

-- Gold you get for a sale: price minus the cut
function A:Net(price) return math.floor((price or 0) * (1 - A.CUT) + 0.5) end

local function byID(id)
    for _, e in ipairs(A:List()) do if e.id == id then return e end end
end

local function trim()
    local list = A:List()
    local done = 0
    for _, e in ipairs(list) do if e.status == "collected" or e.status == "expired" or e.status == "canceled" or e.status == "ended" then done = done + 1 end end
    local i = 1
    while done > A.KEEP and i <= #list do
        local e = list[i]
        if e.status == "collected" or e.status == "expired" or e.status == "canceled" or e.status == "ended" then
            table.remove(list, i); done = done - 1
        else i = i + 1 end
    end
end

local REVIVE = { active = true, ended = true, canceled = true, expired = true }
local function markSold(e, now, deliverIn)
    if not REVIVE[e.status] then
        if deliverIn and e.status == "sold" then e.deliverAt = now + deliverIn end
        return
    end
    e.status = "sold"
    e.ended, e.cancelAt = nil, nil
    e.soldAt = e.soldAt or now
    e.price = e.price or (e.buyout and e.buyout > 0 and e.buyout) or e.bid or 0
    e.deliverAt = deliverIn and (now + deliverIn) or (e.soldAt + A.MAIL_DELAY)
end

-- Move sold auctions whose mail is due into "in your mailbox", and past-expiry ones to expired
function A:Tick(now)
    now = now or time()
    for _, e in ipairs(A:List()) do
        if e.status == "sold" and e.deliverAt and now >= e.deliverAt then e.status = "mail"; e.arrived = e.deliverAt end
        if e.status == "active" and e.expires and now > e.expires + 120 then e.status = "expired"; e.ended = e.expires end
    end
end

---------------------------------------------------------------------------
-- Reading the auction house
---------------------------------------------------------------------------
function A:Query()
    if not enabled() or not (C_AuctionHouse and C_AuctionHouse.QueryOwnedAuctions) then return end
    pcall(C_AuctionHouse.QueryOwnedAuctions, {})
end

-- Your owned auctions as the auction house lists them
function A:Sync()
    if not enabled() or not (C_AuctionHouse and C_AuctionHouse.GetNumOwnedAuctions) then return end
    local now = time()
    local n = C_AuctionHouse.GetNumOwnedAuctions() or 0
    local seen = {}
    for i = 1, n do
        local info = C_AuctionHouse.GetOwnedAuctionInfo(i)
        if info and info.auctionID then
            seen[info.auctionID] = true
            local e = byID(info.auctionID)
            local itemID = info.itemKey and info.itemKey.itemID
            if not e then
                e = { id = info.auctionID, posted = now, status = "active" }
                table.insert(A:List(), e)
            end
            e.itemID = e.itemID or itemID
            e.link = info.itemLink or e.link
            e.name = e.name or nameOf(info.itemLink, e.itemID)
            e.qty = info.quantity or e.qty or 1
            e.buyout = money(info.buyoutAmount)
            e.bid = money(info.bidAmount)
            local left = info.timeLeftSeconds or (info.timeLeft and BANDS[info.timeLeft])
            -- the auction house's own list decides: it beats any event we saw before
            if info.status == 1 then
                if REVIVE[e.status] then A:Log("sync sold", e.id, (e.name or "?") .. (e.status ~= "active" and (" (was " .. e.status .. ")") or "")) end
                markSold(e, now, info.timeLeftSeconds)
                if e.status == "sold" and (e.price or 0) == 0 then e.price = e.buyout > 0 and e.buyout or e.bid end
            elseif REVIVE[e.status] then
                if e.status ~= "active" then A:Log("sync listed", e.id, (e.name or "?") .. " (was " .. e.status .. ")") end
                e.status = "active"
                e.ended = nil
                if left then e.expires = now + left end
            end
        end
    end
    -- Listed before but gone now (and not sold): expired if its time ran out, else it ended
    -- some other way (cancelled, or a sale whose message we missed)
    for _, e in ipairs(A:List()) do
        if e.status == "active" and e.id and not seen[e.id] then
            if e.cancelAt then e.status = "canceled"
            elseif e.expires and now >= e.expires - 60 then e.status = "expired" else e.status = "ended" end
            e.ended = now
            A:Log("sync gone", e.id, (e.name or "?") .. " -> " .. e.status)
        end
    end
    A:Tick(now)
    trim()
    A:Changed()
end

function A:Changed()
    local H = ns.Hub
    local cur = H and H.Current and H:Current()
    if H and H.IsShown and H:IsShown() and (cur == "auctions" or cur == "home") then pcall(H.Render, H) end
end

---------------------------------------------------------------------------
-- System messages: sold / expired, wherever you are
---------------------------------------------------------------------------
local function toPattern(fmt)
    if not fmt then return nil end
    local p = fmt:gsub("%%(%d)%$", "%%"):gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
    return "^" .. p:gsub("%%s", "(.+)") .. "$"
end
local PAT
local function patterns()
    PAT = PAT or {
        sold = toPattern(ERR_AUCTION_SOLD_S or "A buyer has been found for your auction of %s."),
        expired = toPattern(ERR_AUCTION_EXPIRED_S or "Your auction of %s has expired."),
        removed = toPattern(ERR_AUCTION_REMOVED_S or "Your auction of %s has been cancelled by the seller."),
    }
    return PAT
end

-- The oldest active listing of that item (the one most likely to have sold or run out)
local function oldestActive(name)
    local best
    for _, e in ipairs(A:List()) do
        if e.status == "active" and e.name == name then
            if not best or (e.posted or 0) < (best.posted or 0) then best = e end
        end
    end
    return best
end

function A:OnSystem(msg)
    if not enabled() or type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return end
    local P = patterns()
    local now = time()
    local name = msg:match(P.sold)
    if name then
        A:Log("sold msg", name)
        local e = oldestActive(name)
        if not e then
            -- the sale message is the strongest signal: if that item was just marked
            -- cancelled / ended / expired, it actually sold
            local best
            for _, x in ipairs(A:List()) do
                if x.name == name and (x.status == "canceled" or x.status == "ended" or x.status == "expired")
                    and now - (x.ended or 0) < 48 * 3600 and (not best or (x.ended or 0) > (best.ended or 0)) then best = x end
            end
            if best then best.status = "active"; best.ended = nil; e = best end
        end
        if not e then
            -- a sale of something listed before Forgewise saw it: still worth counting
            e = { name = name, qty = 1, status = "active", posted = now, unknown = true }
            table.insert(A:List(), e)
        end
        markSold(e, now)
        A:Changed()
        return
    end
    name = msg:match(P.expired)
    if name then
        A:Log("expired msg", name)
        local e = oldestActive(name)
        if e then e.status = "expired"; e.ended = now; A:Changed() end
        return
    end
    name = P.removed and msg:match(P.removed)
    if name then
        A:Log("removed msg", name)
        local e = oldestActive(name)
        if e then e.status = "canceled"; e.ended = now; A:Changed() end
    end
end

---------------------------------------------------------------------------
-- Mailbox: sale gold you've taken counts as collected
---------------------------------------------------------------------------
-- 1.0.95: WoW Forever's client doesn't always send MAIL_CLOSED, so sales got stuck "in your
-- mailbox". Now: when the mailbox opens (MAIL_SHOW or the interaction-manager event), wait for
-- the inbox, then anything marked "in your mailbox" without a sale invoice there was collected.
-- While it's open, each sale invoice that disappears marks one sale of that item collected.
A.mailOpen, A.mailSnap = false, nil

-- sale invoices in the inbox, by item name
function A:InboxInvoices()
    local out, n = {}, (GetInboxNumItems and GetInboxNumItems()) or 0
    for i = 1, n do
        local ok, kind, itemName = pcall(GetInboxInvoiceInfo, i)
        if ok and kind == "seller" and itemName then out[itemName] = (out[itemName] or 0) + 1 end
    end
    return out
end

-- mark up to `count` sales of `name` collected: arrived ones first, then ones still "on the way"
local function collect(name, count, alsoSold)
    local pool = {}
    for _, e in ipairs(A:List()) do
        if e.name == name and (e.status == "mail" or (alsoSold and e.status == "sold")) then pool[#pool + 1] = e end
    end
    table.sort(pool, function(x, y)
        if (x.status == "mail") ~= (y.status == "mail") then return x.status == "mail" end
        return (x.soldAt or 0) < (y.soldAt or 0)
    end)
    local done = 0
    for _, e in ipairs(pool) do
        if done >= count then break end
        e.status = "collected"; e.ended = time(); done = done + 1
    end
    return done
end

-- everything marked "in your mailbox" beyond the invoices actually there was collected
function A:Reconcile(why)
    if not enabled() then return end
    A:Tick()
    local waiting = A:InboxInvoices()
    local have = {}
    for _, e in ipairs(A:List()) do if e.status == "mail" then have[e.name or "?"] = (have[e.name or "?"] or 0) + 1 end end
    local n = 0
    for name, c in pairs(have) do
        local extra = c - (waiting[name] or 0)
        if extra > 0 then n = n + collect(name, extra, false) end
    end
    A.mailSnap = waiting
    A:Log("mail " .. (why or "check"), "", n > 0 and (n .. " collected") or nil)
    if n > 0 then trim() end
    A:Changed()
end

function A:MailOpened()
    if A.mailOpen then return end
    A.mailOpen, A.mailSnap = true, nil
    if CheckInbox then pcall(CheckInbox) end
    C_Timer.After(2, function() if A.mailOpen then pcall(A.Reconcile, A, "open") end end)
end

function A:OnInboxUpdate()
    if not enabled() then return end
    if not A.mailOpen and MailFrame and MailFrame:IsShown() then A:MailOpened() end
    if not A.mailOpen or not A.mailSnap then return end
    local now = A:InboxInvoices()
    local n = 0
    for name, c in pairs(A.mailSnap) do
        local gone = c - (now[name] or 0)
        if gone > 0 then n = n + collect(name, gone, true) end
    end
    A.mailSnap = now
    if n > 0 then A:Log("mail taken", "", n .. " collected"); trim(); A:Changed() end
end

function A:MailClosed()
    pcall(A.Reconcile, A, "close")
    A.mailOpen, A.mailSnap = false, nil
end
A.OnMailClosed = A.MailClosed   -- old name

---------------------------------------------------------------------------
-- Summary for the dashboard and the page
---------------------------------------------------------------------------
-- { active, activeValue, sold, incoming (net gold on the way), nextAt, mail, mailGold, soldToday }
function A:Summary(now)
    now = now or time()
    A:Tick(now)
    local s = { active = 0, activeValue = 0, sold = 0, incoming = 0, mail = 0, mailGold = 0, soldDay = 0, soldDayGold = 0 }
    for _, e in ipairs(A:List()) do
        if e.status == "active" then
            s.active = s.active + 1
            s.activeValue = s.activeValue + ((e.buyout and e.buyout > 0) and e.buyout or (e.bid or 0))
        elseif e.status == "sold" then
            s.sold = s.sold + 1
            s.incoming = s.incoming + A:Net(e.price)
            if e.deliverAt and (not s.nextAt or e.deliverAt < s.nextAt) then s.nextAt = e.deliverAt end
            if not s.lastAt or e.deliverAt > s.lastAt then s.lastAt = e.deliverAt end
        elseif e.status == "mail" then
            s.mail = s.mail + 1
            s.mailGold = s.mailGold + A:Net(e.price)
        end
        if e.soldAt and now - e.soldAt < 86400 then s.soldDay = s.soldDay + 1; s.soldDayGold = s.soldDayGold + A:Net(e.price) end
    end
    return s
end

-- Lists for the page, each sorted
function A:Groups(now)
    now = now or time()
    A:Tick(now)
    local g = { active = {}, sold = {}, mail = {}, history = {} }
    for _, e in ipairs(A:List()) do
        if e.status == "active" then g.active[#g.active + 1] = e
        elseif e.status == "sold" then g.sold[#g.sold + 1] = e
        elseif e.status == "mail" then g.mail[#g.mail + 1] = e
        else g.history[#g.history + 1] = e end
    end
    table.sort(g.active, function(x, y) return (x.expires or math.huge) < (y.expires or math.huge) end)
    table.sort(g.sold, function(x, y) return (x.deliverAt or 0) < (y.deliverAt or 0) end)
    table.sort(g.mail, function(x, y) return (x.deliverAt or 0) < (y.deliverAt or 0) end)
    table.sort(g.history, function(x, y) return (x.ended or x.soldAt or 0) > (y.ended or y.soldAt or 0) end)
    return g
end

-- "34m", "1h 05m"
function A.Until(t, now)
    local s = math.max(0, (t or 0) - (now or time()))
    if s < 60 then return "under 1m" end
    local h, m = math.floor(s / 3600), math.floor(s % 3600 / 60)
    if h > 0 then return ("%dh %02dm"):format(h, m) end
    return m .. "m"
end

function A:PrintLog(n)
    local log = A:Store().log or {}
    ns:Print(("Auction log (last %d of %d):"):format(math.min(n or 25, #log), #log))
    for i = math.max(1, #log - (n or 25) + 1), #log do
        local l = log[i]
        ns:Print(("%s  %s  %s %s"):format(date("%H:%M:%S", l[1]), l[2], l[3] or "", l[4] or ""))
    end
end

function A:ClearHistory()
    local list = A:List()
    for i = #list, 1, -1 do
        local st = list[i].status
        if st == "collected" or st == "expired" or st == "canceled" or st == "ended" then table.remove(list, i) end
    end
    A:Changed()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local function soon(fn) if C_Timer and C_Timer.After then C_Timer.After(1, fn) else fn() end end
ns:On("AUCTION_HOUSE_SHOW", function() soon(function() A:Query() end) end)
ns:On("AUCTION_HOUSE_AUCTION_CREATED", function() soon(function() A:Query() end) end)
ns:On("OWNED_AUCTIONS_UPDATED", function() pcall(A.Sync, A) end)
ns:On("AUCTION_HOUSE_AUCTION_CREATED", function(id) A:Log("AUCTION_CREATED", id) end)
ns:On("AUCTION_CANCELED", function(id)
    local e = id and byID(id)
    A:Log("AUCTION_CANCELED", id, e and e.name)
    -- WoW Forever also sends this when an auction sells: don't trust it alone. Note it and
    -- let the auction house's list decide (still listed: active; listed as sold: sold;
    -- gone: cancelled)
    if e and e.status == "active" then e.cancelAt = time() end
    soon(function() A:Query() end)
end)
ns:On("AUCTION_HOUSE_AUCTIONS_EXPIRED", function(id)
    local e = id and byID(id)
    A:Log("AUCTIONS_EXPIRED", id, e and e.name)
    if e and e.status == "active" then e.status = "expired"; e.ended = time(); A:Changed() end
end)
ns:On("CHAT_MSG_SYSTEM", function(msg) pcall(A.OnSystem, A, msg) end)
ns:On("MAIL_SHOW", function() pcall(A.MailOpened, A) end)
ns:On("MAIL_CLOSED", function() pcall(A.MailClosed, A) end)
ns:On("MAIL_INBOX_UPDATE", function() pcall(A.OnInboxUpdate, A) end)
local function isMail(kind)
    local T = Enum and Enum.PlayerInteractionType
    return T and T.MailInfo and kind == T.MailInfo
end
ns:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind) if isMail(kind) then pcall(A.MailOpened, A) end end)
ns:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(kind) if isMail(kind) then pcall(A.MailClosed, A) end end)
ns:WhenReady(function()
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(30, function() pcall(A.Tick, A) end) end
end)
