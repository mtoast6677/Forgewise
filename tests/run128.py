# 1.0.95: auction mail collected without MAIL_CLOSED: reconcile when the mailbox opens; invoices that vanish = collected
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
  local list = A:List()
  for i = #list, 1, -1 do table.remove(list, i) end
  local function add(id, name, st, price) table.insert(list, { id = id, name = name, status = st, price = price, qty = 1, soldAt = NOW - 86400 + id, deliverAt = NOW - 80000 + id, posted = NOW - 90000 }) end
  -- yesterday's sales, gold already taken, stuck "in your mailbox"
  add(1, "Mooncloth", "mail", 453300); add(2, "Refined Deeprock Salt", "mail", 230000); add(3, "Righteous Orb", "mail", 59992)
  -- one still really in the box
  add(4, "Dream Dust", "mail", 2018)
  -- one sale whose gold arrived early (still "on the way")
  add(5, "Illusion Dust", "sold", 3266); list[5].deliverAt = NOW + 600
  local INV = { "Dream Dust", "Illusion Dust" }
  GetInboxNumItems = function() return #INV end
  GetInboxInvoiceInfo = function(i) if INV[i] then return "seller", INV[i], "Buyer" end end
  check("91g-style stuck mail before", A:Summary().mail == 4)
  -- no MAIL_SHOW / MAIL_CLOSED on this client: the interaction manager tells us
  Enum = Enum or {}; Enum.PlayerInteractionType = Enum.PlayerInteractionType or { MailInfo = 17 }
  FIRE("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", Enum.PlayerInteractionType.MailInfo)
  check("waits for the inbox", A:Summary().mail == 4)
  run()
  local s = A:Summary()
  check("stuck ones collected when the mailbox opens (" .. s.mail .. ")", s.mail == 1 and s.mailGold == A:Net(2018))
  -- take the Illusion Dust gold (arrived before Forgewise expected)
  INV = { "Dream Dust" }
  FIRE("MAIL_INBOX_UPDATE")
  local e5
  for _, e in ipairs(A:List()) do if e.id == 5 then e5 = e end end
  check("taken early-arrival sale collected", e5 and e5.status == "collected")
  -- take Dream Dust
  INV = {}
  FIRE("MAIL_INBOX_UPDATE")
  check("taken mail collected while open", A:Summary().mail == 0)
  FIRE("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", Enum.PlayerInteractionType.MailInfo)
  check("closed", not A.mailOpen)
  -- some other frame's interaction doesn't count
  FIRE("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 5)
  check("other windows ignored", not A.mailOpen)
  -- log shows it
  local logged = false
  for _, l in ipairs(A:Store().log) do if tostring(l[2]):find("mail open") then logged = true end end
  check("logged", logged)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
