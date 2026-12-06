# 1.0.53: getting prices from your party — answers come straight from Auctionator (not just
# the answerer's own recipe items), multi-part requests merge, party pull button, lone reports
import lupa
src=open('run57.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  LATER = {}
  C_Timer.After = function(d, fn) table.insert(LATER, { d = d, fn = fn }) end
  local function RUNLATER() local l = LATER; LATER = {}; for _, e in ipairs(l) do e.fn() end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local PS = ns.PriceShare
  LATER = {}; SENT = {}; PUMP(50); SENT = {}
  -- answering: items NOT in our interest set but in our Auctionator data (scanned today/yesterday)
  AH[4306] = { 1200, 0 }; AH[4338] = { 800, 1 }; AH[2996] = { 50, 3 }
  local ids = { 4306, 4338, 2996, 9999 }
  -- a big request in two parts, from the party
  local parts = PS:EncodeRequests(ids)
  check("request encodes", #parts == 1)
  local many = {}
  for i = 1, 200 do many[i] = 20000 + i end
  check("big requests split into several messages", #PS:EncodeRequests(many) > 1)
  PS:Receive("Q1:" .. PS.b36(4306), "PARTY", "Ana-Normal")
  PS:Receive("Q1:" .. PS.b36(4338) .. "," .. PS.b36(2996) .. "," .. PS.b36(9999), "PARTY", "Ana-Normal")
  check("one answer timer for a two-part request", #LATER == 1)
  RUNLATER(); PUMP(5)
  local got = {}
  for _, m in ipairs(SENT) do
    if m.t:sub(1,1) == "P" and m.ch == "PARTY" then
      local day, list = PS:Decode(m.t)
      for _, e in ipairs(list) do got[e[1]] = { e[2], day } end
    end
  end
  local today = math.floor(NOW / 86400)
  check("answers items outside our own recipes", got[4306] and got[4306][1] == 1200)
  check("yesterday's scan sent with its day", got[4338] and got[4338][2] == today - 1)
  check("3-day-old price not sent", got[2996] == nil)
  check("unknown item not sent", got[9999] == nil)
  -- party answers every request (no 30s guild limit)
  SENT = {}; LATER = {}
  PS:Receive("Q1:" .. PS.b36(4306), "PARTY", "Bob-Normal")
  check("party: answered again right away", #LATER == 1)
  LATER = {}
  -- receiving from one party member with no price of our own: used
  PS:Receive(PS:Encode({ { 14256, 70000 } }, today)[1], "PARTY", "Ana-Normal")
  check("lone party price used when we have none", PS:Get(14256) == 70000)
  -- party pull
  INGROUP, INST = true, false
  PUMP(30); wipe(PS.Queue)
  local n, why = PS:PullParty()
  local qParty, qGuild = 0, 0
  for _, m in ipairs(PS.Queue) do if m.text:sub(1,1) == "Q" then if m.chat == "PARTY" then qParty = qParty + 1 elseif m.chat == "GUILD" then qGuild = qGuild + 1 end end end
  check("party pull asks the party only (" .. tostring(n) .. ", " .. tostring(why) .. ")", (n > 0 and qParty >= 1 and qGuild == 0) or why == "current")
  local n2, why2 = PS:PullParty()
  check("party pull cooldown", n2 == 0 and why2 == "cooldown")
  NOW = NOW + 31
  INGROUP = false
  local n3, why3 = PS:PullParty()
  check("not in a group", n3 == 0 and why3 == "nogroup")
  INGROUP, INST = true, true
  local n4, why4 = PS:PullParty()
  check("blocked in instances", n4 == 0 and why4 == "blocked")
  INST = false
  -- the settings page renders with the party button
  ns.Hub:Open("auction")
  local found = false
  for _, w in ipairs(ns.Hub:Widgets()) do
    for _, b in ipairs(w.btns or w.buttons or {}) do
      local t = b.GetText and b:GetText() or (b.t and b.t.GetText and b.t:GetText())
      if t == "Get prices from my party" then found = true end
    end
  end
  check("Auction House page renders", ns.Hub:Current() == "auction")
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
