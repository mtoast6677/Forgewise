# drop simulator spam: only the last click plays; queued popups, timers and sounds are dropped
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local TIMERS = {}
  C_Timer.After = function(d, fn) TIMERS[#TIMERS+1] = fn end
  local h = 0; local STOPPED = {}
  PlaySoundFile = function() h = h + 1; return true, h end
  StopSound = function(x) STOPPED[#STOPPED+1] = x end
  ns.settings.streakPopups = true
  local S, LS = ns.Streaks, ns.LootSounds
  local shows = 0
  local oc = S.Celebrate
  S.Celebrate = function(self, t, item) shows = shows + 1 end
  for i = 1, 7 do LS:Simulate("epic") end
  local t = _G.WoWForDummiesStreakToast
  check("7 clicks: shown 7 times, each replacing the last (" .. shows .. ")", shows == 7 and t:IsShown())
  check("earlier sounds were stopped (" .. #STOPPED .. ")", #STOPPED >= 6)
  -- the toast finishing must not reveal 6 queued copies
  t.outro:GetScript("OnFinished")()
  check("nothing queued behind it", shows == 7 and not t:IsShown())
  -- old hold timers must not close a newer popup
  LS:Simulate("rare")
  local before = #TIMERS
  for i = 1, before - 1 do TIMERS[i]() end
  check("old timers don't fade the new popup", not t.outro:IsPlaying())
  TIMERS[before]()
  check("its own timer does", t.outro:IsPlaying())
  -- tier 1 spam: one show, earlier one cut
  local jack = 0; local oj = LS.Jackpot
  LS.Jackpot = function(...) jack = jack + 1; return oj(...) end
  for i = 1, 3 do LS:Simulate("tier1") end
  check("tier 1 spam ran 3 times without error", jack == 3 and _G.ForgewiseJackpot:IsShown())
  LS:Simulate("rare")
  check("switching to rare clears the tier 1 show", not _G.ForgewiseJackpot:IsShown() and t:IsShown())
  S.Celebrate = oc; LS.Jackpot = oj
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
