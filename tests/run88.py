# no effect shape (beam, ring, rays...) is left on screen after a style plays, is cut off, or runs out
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  FrameClass.SetShown = function(self, v) if v then self:Show() else self:Hide() end end
  local T = 1000
  GetTime = function() return T end
  local DS, LS, FX = ns.DropStyles, ns.LootSounds, ns.FX
  LS.Preview = function() end
  local function runOut()
    for i = 1, 400 do
      T = T + 0.05
      for _, f in ipairs(ALLFRAMES) do
        local fn = f.GetScript and f:GetScript("OnUpdate")
        if fn then pcall(fn, f, 0.05) end
      end
    end
  end
  for _, st in ipairs(DS.STYLES) do
    DS:Preview(st.key)
    local during = FX.LiveShapes()
    runOut()
    check(st.label .. ": shapes during " .. during .. ", after it runs out " .. FX.LiveShapes(), FX.LiveShapes() == 0)
  end
  -- cut off mid-animation by another preview (the reported case: Loot Beam, then Card Reveal)
  DS:Preview("beam")
  T = T + 0.3
  DS:Preview("reveal")
  runOut()
  check("Loot Beam cut off by Card Reveal: nothing left (" .. FX.LiveShapes() .. ")", FX.LiveShapes() == 0)
  DS:Preview("beam"); LS:StopShow()
  check("StopShow clears a beam at once", FX.LiveShapes() == 0)
  -- tier 1 show too
  LS:TestJackpot(); runOut()
  check("tier 1: nothing left (" .. FX.LiveShapes() .. ")", FX.LiveShapes() == 0)
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
