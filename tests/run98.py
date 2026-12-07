# 1.0.62: no stray flash/darkening at the end of the tier 1 celebration (any sound timing,
# closed early or on schedule): screen layers belong to the newest effect only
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
  FrameClass.SetAlpha = function(self, a) rawset(self, "_a", a) end
  FrameClass.GetAlpha = function(self) return rawget(self, "_a") or 1 end
  local T = 1000
  GetTime = function() return T end
  local LS, FX = ns.LootSounds, ns.FX
  LS.Preview = function() return "addon" end
  local link = "|cffa335ee|Hitem:20632::::::::60:::::|h[Mindtear Band]|h|r"
  local function step(n, onTick)
    for i = 1, n do
      T = T + 0.05
      for _, f in ipairs(ALLFRAMES) do
        local fn = f.GetScript and f:GetScript("OnUpdate")
        if fn then pcall(fn, f, 0.05) end
      end
      if onTick then onTick() end
    end
  end
  for _, key in ipairs({ "jackpot", "own_custom1", "drop_reveal" }) do
    LS:StopShow()
    LS.lastJackpotKey = key
    local BUILD = LS.HIT[key] or 0.5
    LS:Jackpot(link, "bis", 5000000)
    local s = FX.Screen()
    local endAt = T + BUILD + 6.4
    local rises, prevDim, prevFlash, maxLateFlash = 0, nil, nil, 0
    step(260, function()
      local d = s.dim:GetAlpha()
      if T > endAt + 0.05 then
        if prevDim and d > prevDim + 0.01 then rises = rises + 1 end
        maxLateFlash = math.max(maxLateFlash, s.flash:GetAlpha(), s.vignette:GetAlpha() > 0.75 and 1 or 0)
      end
      prevDim = d
    end)
    check(key .. ": screen never darkens again after the end", rises == 0)
    check(key .. ": no flash after the end", maxLateFlash < 0.05)
    check(key .. ": everything clear afterwards", s.dim:GetAlpha() < 0.01 and s.flash:GetAlpha() < 0.01 and s.vignette:GetAlpha() < 0.01)
  end
  -- closed early by clicking: the scheduled dim must not come back
  LS:StopShow()
  LS.lastJackpotKey = "jackpot"
  LS:Jackpot(link, "bis", 5000000)
  step(40)
  LS:EndJackpot(0.3)
  local s = FX.Screen()
  local back = 0
  step(200, function() if s.dim:GetAlpha() > 0.05 then back = back + 1 end end)
  check("closed early: the dim doesn't come back", back < 8)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
