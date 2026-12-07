# 1.0.61: keep an alert's built-in animation (tier 1 celebration, epic/rare popup) and only change its sound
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
  local DS, LS, S, Hub = ns.DropStyles, ns.LootSounds, ns.Streaks, ns.Hub
  local function set(key, v) ns.settings[key] = v; Hub:Applied(key) end
  local played, notified, jackpot = {}, nil, nil
  local oP, oN, oJ, oJS, oPlay = LS.Preview, S.Notify, LS.Jackpot, LS.PlayJackpotSound, LS.Play
  LS.Preview = function(self, key) played[#played + 1] = key; return "addon" end
  LS.PlayJackpotSound = function() played[#played + 1] = "JACKPOT_SOUND"; LS.lastJackpotKey = "drop_reveal" end
  LS.Play = function(self, tier) played[#played + 1] = "STD_" .. tier end
  S.Notify = function(self, title, detail, color, icon, snd, fx) notified = { title = title, fx = fx } end
  LS.Jackpot = function(self, link) jackpot = link end
  local function fire(action) played, notified, jackpot = {}, nil, nil; LS:Fire(action, "|cffa335ee|Hitem:20632::::::::60:::::|h[Mindtear Band]|h|r", "bis", 5200000) end
  -- tier 1: editor opens on the standard look -> built-in animation
  set("editAlert", "tier1")
  check("editor: standard tier 1 keeps the built-in animation", ns.settings.vs_anim == "standard")
  -- copy Standard explicitly, then pick your own sound
  set("copyStyle", "standard")
  set("vs_sound", "own_custom1")
  check("tier 1 is now custom", ns.settings.style_tier1 == "custom" and DS:Config(nil, "tier1").anim == "standard")
  fire("tier1")
  check("plays the real tier 1 celebration", jackpot ~= nil and notified == nil)
  check("with your sound, not the tier 1 sound", played[#played] == "own_custom1")
  check("the celebration's hit is timed to your sound", LS.lastJackpotKey == "own_custom1")
  -- build my own animation: effects take over
  set("vs_anim", false)
  fire("tier1")
  check("build my own: style popup instead", jackpot == nil and notified and type(notified.fx) == "table")
  set("vs_anim", "standard")
  fire("tier1")
  check("use the standard animation again", jackpot ~= nil)
  -- epic: built-in popup, your sound
  set("editAlert", "epic"); set("vs_sound", "own_custom1")
  played, notified = {}, nil
  LS:Fire("epic", "|cffa335ee|Hitem:7960::::::::60:::::|h[Truesilver Champion]|h|r", "boe")
  check("epic: standard purple popup", notified and notified.fx == "epic")
  check("epic: your sound, not the standard one", played[1] == "own_custom1" and #played == 1)
  -- valuable never uses the built-in animation
  set("editAlert", "valuable"); set("vs_anim", "standard")
  check("valuable ignores built-in animation", DS:Config(nil, "valuable").anim == nil)
  LS.Preview, S.Notify, LS.Jackpot, LS.PlayJackpotSound, LS.Play = oP, oN, oJ, oJS, oPlay
  -- pages render in both modes
  Hub:Open("lootsounds"); Hub.lootSoundsTab = "advanced"
  ns.settings.editAlert = "tier1"; ns.settings.vs_anim = "standard"
  local ok, e = pcall(function() Hub:Render() end); check("advanced (built-in) renders " .. tostring(e or ""), ok)
  ns.settings.vs_anim = false
  ok, e = pcall(function() Hub:Render() end); check("advanced (effects) renders " .. tostring(e or ""), ok)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
