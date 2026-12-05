# profiler: jobs + tooltips timed, loading-screen share, saved snapshot on logout
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  ns:Debounce("testjob", 0, function() end)
  check("debounced jobs are timed", ns.perf["job:testjob"] and ns.perf["job:testjob"].n == 1)
  local P = {}; local op = ns.Print; ns.Print = function(self, ...) P[#P+1] = table.concat({...}, " ") end
  local ok = pcall(SlashCmdList.WOWFORDUMMIES, "perf")
  check("/fw perf runs", ok)
  ns.Print = op
  -- picks aren't recomputed when nothing changed; are when an input changes
  local H = ns.Highlight
  local n = 0
  local oc = H.Compute
  H.Compute = function(self) n = n + 1 end
  H.lastKey, H.lastComputeAt = nil, nil
  H:UpdateNow(); H:UpdateNow(); H:UpdateNow()
  check("same inputs: computed once (" .. n .. ")", n == 1)
  ns.priceVersion = (ns.priceVersion or 0) + 1
  H:UpdateNow()
  check("price change: recomputed", n == 2)
  H:UpdateNow(true)
  check("force: recomputed", n == 3)
  H.Compute = oc
  -- item info from other addons is ignored; items Forgewise waits for count
  local v = ns.itemVersion
  FIRE("GET_ITEM_INFO_RECEIVED", 999999, true)
  check("unrequested item info ignored", ns.itemVersion == v)
  ns.itemWaiting[424242] = true
  FIRE("GET_ITEM_INFO_RECEIVED", 424242, true)
  check("requested item info counts", ns.itemVersion == v + 1 and not ns.itemWaiting[424242])
  FIRE("PLAYER_LOGOUT")
  local pl = ns.db.perfLog
  check("snapshot saved on logout", pl and pl.v == ns.version and type(pl.events) == "table" and type(pl.funcs) == "table")
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
