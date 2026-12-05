# bug report: contents, error log, taint events, window
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  GetBuildInfo = function() return "1.60.1", "70938" end
  local BR = ns.BugReport
  local r = BR:Build("Glow stayed on")
  check("has the description", r:find("Glow stayed on", 1, true) ~= nil)
  check("has the version", r:find("Forgewise " .. ns.version, 1, true) ~= nil)
  check("has level + class", r:find("Level 30 WARRIOR", 1, true) ~= nil)
  check("no character name", not r:find(UnitName("player") or "zzzz", 1, true))
  check("no errors yet", r:find("Errors this session: none", 1, true) ~= nil)
  ns:LogError("test", "something broke\nstack line")
  FIRE("ADDON_ACTION_BLOCKED", "WoWForDummies", "UseAction()")
  FIRE("ADDON_ACTION_BLOCKED", "OtherAddon", "CastSpell()")
  r = BR:Build("")
  check("logged error shows (first line only)", r:find("something broke", 1, true) ~= nil and not r:find("stack line", 1, true))
  check("blocked action blamed on Forgewise shows", r:find("UseAction()", 1, true) ~= nil)
  check("other addons' blocked actions don't", not r:find("CastSpell()", 1, true))
  local ok, e = pcall(function() SlashCmdList.WOWFORDUMMIES("bug") end)
  local W = _G.ForgewiseBugReport
  check("/fw bug opens the window " .. tostring(e or ""), ok and W and W:IsShown())
  W.desc:SetText("Typed description")
  W.desc:GetScript("OnTextChanged")(W.desc)
  check("report updates as you type", (W.reportText or ""):find("Typed description", 1, true) ~= nil)
  check("link box shows the issue page", W.url:GetText() == BR.URL)
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
