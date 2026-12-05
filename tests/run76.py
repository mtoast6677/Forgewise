# drop simulator buttons + loot filter opens in front of the hub
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local LS = ns.LootSounds
  local toasts, plays, jack = {}, {}, 0
  local oN, oP, oJ = ns.Streaks.Notify, LS.Play, LS.Jackpot
  ns.Streaks.Notify = function(self, title, detail, color, icon, snd, fx) toasts[#toasts+1] = { title = title, fx = fx, detail = detail } end
  LS.Play = function(self, tier) plays[#plays+1] = tier end
  LS.Jackpot = function() jack = jack + 1 end
  LS:Simulate("rare"); LS:Simulate("epic"); LS:Simulate("tier1")
  check("rare sim: sound + popup with rare fx", plays[1] == "rare" and toasts[1] and toasts[1].fx == "rare" and toasts[1].detail:find("Shadowfang", 1, true))
  check("epic sim: sound + popup with epic fx", plays[2] == "epic" and toasts[2] and toasts[2].fx == "epic")
  check("tier 1 sim: full jackpot show", jack == 1)
  SlashCmdList.WOWFORDUMMIES("sounds sim rare")
  check("/fw sounds sim rare", #toasts == 3 and toasts[3].fx == "rare")
  ns.settings.dropToast = false; LS:Simulate("epic"); ns.settings.dropToast = nil
  check("popup off: only the sound", #toasts == 3 and plays[#plays] == "epic")
  ns.Streaks.Notify, LS.Play, LS.Jackpot = oN, oP, oJ
  -- hub page has the three simulate buttons
  ns.Hub:Open("lootsounds")
  local found = 0
  for _, f in ipairs(ALLFRAMES) do
    local t = f.t or f.text
    local s = type(t) == "table" and t.GetText and t:GetText() or (type(t) == "string" and t) or ""
    if type(s) == "string" and (s == "Rare drop" or s == "Epic drop" or s == "Tier 1 drop" or s == "Valuable drop") then found = found + 1 end
  end
  check("hub shows simulate buttons (" .. found .. ")", found >= 3)
  local FC = FrameClass
  FC.SetFrameLevel = function(self, v) rawset(self, "_lvl", v) end
  FC.GetFrameLevel = function(self) return rawget(self, "_lvl") or 5 end
  FC.SetFrameStrata = function(self, v) rawset(self, "_strata", v) end
  FC.GetFrameStrata = function(self) return rawget(self, "_strata") or "MEDIUM" end
  local hub = _G.WoWForDummiesHub
  hub:SetFrameStrata("DIALOG")
  hub:SetFrameLevel(40)
  ns.LootFilter:Open()
  local lf = _G.ForgewiseLootFilter
  check("loot filter opens above the hub", lf:IsShown() and (lf:GetFrameLevel() or 0) > 40)
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
