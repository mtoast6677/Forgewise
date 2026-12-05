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
  FIRE("PLAYER_LOGOUT")
  local pl = ns.db.perfLog
  check("snapshot saved on logout", pl and pl.v == ns.version and type(pl.events) == "table" and type(pl.funcs) == "table")
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
