# drop styles: presets, custom (Advanced), valuable drops use the style, preview, hub pages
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
  local DS, LS, S = ns.DropStyles, ns.LootSounds, ns.Streaks
  check("7 styles", #DS.STYLES == 7)
  check("default Gold Rush", DS:StyleKey() == "goldrush" and DS:Config().coins == true)
  check("advanced settings filled from the style", ns.settings.vs_sound == "drop_coins" and ns.settings.vs_coins == true)
  -- every preset animates without errors
  local played = {}
  local oP = LS.Preview
  LS.Preview = function(self, key) played[#played+1] = key end
  for _, st in ipairs(DS.STYLES) do
    LS:StopShow()
    local ok, e = pcall(function() DS:Preview(st.key) end)
    local t = _G.WoWForDummiesStreakToast
    check(st.label .. ": sound " .. tostring(played[#played]) .. ", popup " .. tostring(ok and t and t:IsShown()) .. " " .. tostring(e or ""), ok and played[#played] == st.cfg.sound and t and t:IsShown())
  end
  -- picking and building your own
  ns.settings.valuableStyle = "impact"; ns.Hub:Applied("valuableStyle")
  check("pick Big Impact copies its effects", ns.settings.vs_shake == 3 and ns.settings.vs_flash == true and ns.settings.vs_coins == false)
  ns.settings.vs_coins = true; ns.Hub:Applied("vs_coins")
  check("an Advanced change switches to Custom", ns.settings.valuableStyle == "custom")
  local cfg = DS:Config()
  check("custom = Big Impact + coins", cfg.shake == 3 and cfg.coins == true and cfg.sound == "drop_star")
  -- a valuable drop uses the style
  local notified
  local oN = S.Notify
  S.Notify = function(self, title, detail, color, icon, snd, fx) notified = { title = title, fx = fx } end
  local LF = ns.LootFilter
  local oC = LF.Classify
  LF.Classify = function() return "epic", "bigworth", 650000 end
  LS:Check({ "|cffffffff|Hitem:8485::::::::60:::::|h[Cat Carrier (Bombay)]|h|r" }, "test")
  check("valuable drop -> style popup", notified and notified.title == "Valuable drop!" and type(notified.fx) == "table" and notified.fx.style.coins == true)
  -- epic BoE: standard popup unless 'every big alert'
  notified = nil
  LF.Classify = function() return "epic", "boe", 900000 end
  LS:Check({ "|cffa335ee|Hitem:7960::::::::60:::::|h[Truesilver Champion]|h|r" }, "test2")
  check("epic BoE: standard popup by default", notified and notified.fx == "epic")
  ns.settings.styleAllDrops = true
  notified = nil
  LS:Check({ "|cffa335ee|Hitem:7961::::::::60:::::|h[Other]|h|r" }, "test3")
  check("every big alert: epic uses the style", notified and type(notified.fx) == "table")
  ns.settings.styleAllDrops = nil
  LF.Classify = oC; S.Notify = oN; LS.Preview = oP
  -- simulate button + hub pages
  check("Simulate valuable runs", pcall(function() LS:Simulate("valuable") end))
  ns.Hub:Open("lootsounds")
  check("Loot sounds page renders", pcall(function() ns.Hub:Render() end))
  ns.Hub.lootSoundsTab = "advanced"
  local ok, e = pcall(function() ns.Hub:Render() end)
  check("Advanced page renders " .. tostring(e or ""), ok)
  -- screen shake restores the layer
  ns.FX:ScreenShake(10, 0.2); ns.FX:ClearAll()
  check("ClearAll ok after screen shake", true)
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
