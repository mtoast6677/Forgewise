# drop button in dungeons: tooltip-name fallback, hidden-mob fallback button, saved diagnostics
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local UI, D = ns.DropsUI, ns.Drops
  local B = _G.WoWForDummiesDropsButton
  SECRET = {}
  issecretvalue = function(v) return v == SECRET end
  INST = true
  IsInInstance = function() return INST, "party" end
  GetInstanceInfo = function() return "Maraudon", "party" end
  UnitExists = function(u) return u == "target" end
  UnitIsPlayer = function() return SECRET end
  UnitGUID = function() return SECRET end
  UnitLevel = function(u) if u == "target" then return SECRET end return 30 end
  UnitName = function(u) if u == "target" then return SECRET end return "Chris" end
  -- 1) name hidden, tooltip readable -> identified
  C_TooltipInfo = { GetUnit = function() return { lines = { { leftText = "Corruptor" } } } end }
  check("tooltip name fallback finds Corruptor", D.NPCForUnit("target") == 12217)
  UI:UpdateButton()
  check("button shown, normal mode", B:IsShown() and not B.unknown)
  -- 2) everything hidden -> fallback button
  C_TooltipInfo = { GetUnit = function() return SECRET end }
  check("fully hidden: not identified", D.NPCForUnit("target") == nil)
  UI:UpdateButton()
  check("fully hidden in a dungeon: button still shown as unknown", B:IsShown() and B.unknown)
  local opened
  local oo = UI.OpenTab; UI.OpenTab = function(self, k) opened = k end
  B:GetScript("OnClick")(B, "LeftButton")
  check("click opens this run's loot", opened == "session")
  UI.OpenTab = oo
  -- 3) open world, hidden -> no button
  INST = false; UI:UpdateButton()
  check("outside instances: no fallback button", not B:IsShown())
  INST = true
  -- 4) no target -> no button
  UnitExists = function() return false end
  UI:UpdateButton()
  check("no target: no button", not B:IsShown())
  UnitExists = function(u) return u == "target" end
  -- 5) diagnostics saved and shown in the bug report
  ns.db.dropDiag = nil
  UI:RecordDiag()
  local d = ns.db.dropDiag and ns.db.dropDiag[1]
  check("diag saved", d and d.inst == "Maraudon" and d.guid == "secret" and d.name == "secret" and d.tip == "no")
  GetBuildInfo = function() return "1.60.1", "1" end
  local r = ns.BugReport:Build("x")
  check("bug report includes dungeon targets", r:find("Recent dungeon targets", 1, true) and r:find("Maraudon", 1, true))
  for i = 1, 12 do UI:RecordDiag() end
  check("keeps at most 8", #ns.db.dropDiag == 8)
  issecretvalue = nil
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
