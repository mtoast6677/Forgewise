# 1.0.93: narrow loot/luck meter - header links fold into "...", footer shortens, nothing overlaps
import lupa, sys
src = open('run65.py').read()
head = src.split('res = L.execute')[0]
g = {}
exec(head, g)
L, ns = g['L'], g['ns']
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local M = ns.LuckMeter
  local W = 380
  M.SetWidth = function(self, w) W = w end
  M.GetWidth = function() return W end
  ns.settings.luckSimple = false
  ns.settings.luckView = "loot"; ns.settings.lootValueKind = "vendor"
  M:Show()
  M:SetWidth(380)
  local ok, err = pcall(M.Render, M)
  check("renders wide " .. tostring(err or ""), ok)
  check("wide: links shown, no ...", M.reportBtn:IsShown() and not M.kebab:IsShown())
  M:SetWidth(250)
  ok, err = pcall(M.Render, M)
  check("renders narrow " .. tostring(err or ""), ok)
  check("narrow: links folded into ...", not M.reportBtn:IsShown() and M.kebab:IsShown())
  local ft = M.filterBtn.t:GetText() or ""
  check("narrow: filter shortened (" .. ft .. ")", not ft:find("·"))
  M.kebab:GetScript("OnClick")(M.kebab)
  check("... menu opens", M.cmenu:IsShown() and #M.cmenu.items == 3)
  local asked = false
  local oldAsk = M.AskReset
  M.AskReset = function() asked = true end
  M.cmenu.items[3]:GetScript("OnClick")(M.cmenu.items[3])
  check("reset from ... menu", asked and not M.cmenu:IsShown())
  M.AskReset = oldAsk
  M.kebab:GetScript("OnClick")(M.kebab)
  M.cmenu.items[1]:GetScript("OnClick")(M.cmenu.items[1])
  check("options from ... menu", M.opts:IsShown())
  M:SetWidth(380); pcall(M.Render, M)
  check("wide again: ... hidden", not M.kebab:IsShown() and not M.cmenu:IsShown())
  check("no stray global", rawget(_G, "openAnnounce") == nil)
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
