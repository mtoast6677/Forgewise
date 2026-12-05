# hub: resizable with a grip, size lock, relayout rebuilds for the new width, actions wrap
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
  local W, Hh = 800, 540
  FrameClass.SetSize = function(self, w, h) rawset(self, "_w", w); rawset(self, "_h", h) end
  FrameClass.GetWidth = function(self) return rawget(self, "_w") or 300 end
  FrameClass.GetHeight = function(self) return rawget(self, "_h") or 300 end
  ns.Hub:Open("lootsounds")
  local F = _G.WoWForDummiesHub
  check("grip shown when unlocked", F.grip:IsShown())
  check("lock button says unlocked", F.lock.t:GetText() == "Size: unlocked")
  F.lock:GetScript("OnClick")(F.lock, "LeftButton")
  check("locking hides the grip", ns.settings.hubLocked == true and not F.grip:IsShown() and F.lock.t:GetText() == "Size: locked")
  F.grip:GetScript("OnMouseDown")(F.grip, "LeftButton")
  check("locked: can't start sizing", not F.sizing)
  F.lock:GetScript("OnClick")(F.lock, "LeftButton")
  -- resize to 1100 wide
  F.grip:GetScript("OnMouseDown")(F.grip, "LeftButton")
  F:SetSize(1100, 700)
  F.grip:GetScript("OnMouseUp")(F.grip)
  check("size saved", ns.settings.hubSize and ns.settings.hubSize[1] == 1100 and ns.settings.hubSize[2] == 700)
  local ok, e = pcall(function() ns.Hub:Render() end)
  check("renders after resize " .. tostring(e or ""), ok)
  -- right-click resets
  F.lock:GetScript("OnClick")(F.lock, "RightButton")
  check("right-click resets size", ns.settings.hubSize == nil and F:GetWidth() == 800)
  -- every page still builds
  local bad = {}
  for _, key in ipairs({ "lootsounds", "luckset", "general", "loot", "luck" }) do
    ns.Hub:Open(key)
    local ok2, e2 = pcall(function() ns.Hub:Render() end)
    if not ok2 then bad[#bad+1] = key .. ": " .. tostring(e2) end
  end
  check("pages render: " .. table.concat(bad, "; "), #bad == 0)
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
