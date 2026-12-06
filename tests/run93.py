# 1.0.54: sharing works with every version. Runs the real 1.0.13 PriceShare.lua (same as every
# release from 1.0.5 to 1.0.52) next to the current one and trades messages both ways.
import lupa, os
src=open('run57.py').read()
head=src.split('res = L.execute')[0]
exec(head)
OLD = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'PriceShare_1013.lua')).read()
res = L.execute(r"""return function(ns, OLDSRC)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  LATER = {}
  C_Timer.After = function(d, fn) table.insert(LATER, { d = d, fn = fn }) end
  local function RUNLATER() local l = LATER; LATER = {}; table.sort(l, function(a, b) return a.d < b.d end); for _, e in ipairs(l) do e.fn() end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local PS = ns.PriceShare
  for _, t in ipairs(TICKS) do t.dead = true end
  LATER = {}
  -- the old addon, on its own namespace
  local old = { db = { settings = {} }, char = { professions = { Tailoring = { recipes = {
      { output = 4306, reagents = { { id = 2589 }, { id = 2592 } } } } } } }, handlers = {} }
  old.settings = old.db.settings
  function old:On() end
  function old:WhenReady() end
  local oldAddon
  function old:OnAddon(prefix, fn) oldAddon = fn end
  function old:Debounce(_, _, fn) end
  assert(load(OLDSRC, "PriceShare_1013"))("Forgewise", old)
  local OPS = old.PriceShare
  GUILD, INGROUP, INST, LOCK = false, true, false, false
  local function drain() for i = 1, 40 do for _, t in ipairs(TICKS) do if not t.dead then t.fn() end end end end
  local function sentP(ch)
    local got = {}
    for _, m in ipairs(SENT) do if m.t:sub(1,1) == "P" and (not ch or m.ch == ch) then
      local day, list = PS:Decode(m.t); for _, e in ipairs(list) do got[e[1]] = e[2] end end end
    return got
  end
  local today = math.floor(NOW / 86400)

  -- 1) old player scans -> new player gets the prices and uses a lone report
  AH[2589], AH[2592], AH[4306] = { 150, 0 }, { 400, 0 }, { 9000, 0 }
  SENT = {}
  check("old shares its scan", OPS:ShareFresh({ "PARTY" }) > 0)
  drain()
  local msgs = {}
  for _, m in ipairs(SENT) do if m.t:sub(1,1) == "P" then msgs[#msgs + 1] = m.t end end
  check("old message format unchanged (" .. tostring(msgs[1]) .. ")", #msgs > 0 and PS:Decode(msgs[1]) == today)
  for _, t in ipairs(msgs) do PS:Receive(t, "PARTY", "Oldie-Normal") end
  check("new player uses an old player's lone price", PS:Get(4306) == 9000)

  -- 2) new player asks the party -> old player answers part 1 (its recipe items)
  SENT = {}; wipe(PS.Queue)
  local ids = { 2589, 2592, 4306 }
  for i = 1, 150 do ids[#ids + 1] = 30000 + i end
  table.sort(ids)
  local parts = PS:EncodeRequests(ids)
  check("request needs several parts (" .. #parts .. ")", #parts > 1)
  check("old decodes a new request", #OPS:DecodeRequest(parts[1]) > 0)
  -- the old addon answers the first part it hears
  LATER = {}
  oldAddon("WFDAH", parts[1], "PARTY", "Newbie-Normal")
  oldAddon("WFDAH", parts[2], "PARTY", "Newbie-Normal")
  check("old takes one part at a time", #LATER == 1)
  RUNLATER(); drain()
  local fromOld = sentP("PARTY")
  check("old answers what it can (" .. tostring(fromOld[2589]) .. ")", fromOld[2589] == 150 and fromOld[4306] == 9000)
  -- 3) pacing: party pull with an old-version member spaces the parts 45s apart
  ns.Peers:DB()["Oldie"] = { v = "1.0.13", seen = NOW, chat = "PARTY" }
  GetNumGroupMembers = function() return 2 end
  local realUnitName = UnitName
  UnitName = function(u) if u == "party1" then return "Oldie" end return realUnitName(u) end
  check("group has an older version", PS:GroupHasOld())
  for i = 1, 150 do AH[30000 + i] = nil end
  ns.char.professions = { Tailoring = { recipes = { { output = 4306, reagents = (function() local t = {}; for i = 1, 150 do t[i] = { id = 30000 + i } end; return t end)() } } } }
  wipe(PS.Queue); LATER = {}
  local n = PS:PullParty()
  local later45 = 0
  for _, e in ipairs(LATER) do if e.d >= 45 then later45 = later45 + 1 end end
  check("parts after the first wait for the old version (" .. n .. " items, " .. later45 .. " later)", #PS.Queue == 1 and later45 >= 1)
  -- 4) new player answers an old player's request from its whole scan
  SENT = {}; LATER = {}
  AH[14256] = { 70000, 0 }
  PS:Receive(OPS:EncodeRequest({ 14256 }), "PARTY", "Oldie-Normal")
  RUNLATER(); drain()
  check("new answers an old request", sentP("PARTY")[14256] == 70000)
  -- 5) old player receives the new player's prices
  local m = PS:Encode({ { 14256, 70000 } }, today)[1]
  oldAddon("WFDAH", m, "PARTY", "Newbie-Normal")
  local st = old.db.ahShare and select(2, next(old.db.ahShare))
  check("old stores the new player's price", st and st[14256] and st[14256][1][2] == 70000)
  check("old uses it once it matches its own price", OPS:Get(14256, 65000) == 70000)
  UnitName = realUnitName
  return table.concat(out, "\n")
end""")(ns, OLD)
print(res)
print("FAILS:", res.count("FAIL "))
