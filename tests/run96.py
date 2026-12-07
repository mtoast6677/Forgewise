# 1.0.59: build your own alert for each alert (valuable / tier 1 / epic / rare), and copy a
# preset (or the standard look) as the starting point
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
  check("defaults: valuable Gold Rush, others standard", DS:StyleKey("valuable") == "goldrush" and DS:StyleKey("tier1") == "standard"
    and DS:StyleKey("epic") == "standard" and DS:StyleKey("rare") == "standard")
  -- capture what plays
  local notified, jackpot
  local oN, oJ = S.Notify, LS.Jackpot
  S.Notify = function(self, title, detail, color, icon, snd, fx) notified = { title = title, fx = fx } end
  LS.Jackpot = function(self, link) jackpot = link end
  local LF = ns.LootFilter
  local oC = LF.Classify
  local function drop(action, why, id)
    notified, jackpot = nil, nil
    LF.Classify = function() return action, why, 900000 end
    LS:Check({ "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[Thing " .. id .. "]|h|r" }, "t" .. id)
  end
  drop("tier1", "bis", 9001)
  check("tier 1 standard: the celebration", jackpot ~= nil and notified == nil)
  drop("epic", "boe", 9002)
  check("epic standard: epic popup", notified and notified.fx == "epic")
  -- 1) pick which alert to build: tier 1
  set("editAlert", "tier1")
  check("editor loads tier 1's standard look", ns.settings.vs_beam == true and ns.settings.vs_glow == 3)
  -- 2) copy Gold Rush as the baseline
  set("copyStyle", "goldrush")
  check("copy Gold Rush into tier 1", ns.settings.style_tier1 == "custom" and ns.settings.vs_coins == true and ns.settings.vs_sound == "drop_coins")
  check("copy picker resets", ns.settings.copyStyle == nil)
  check("valuable untouched", DS:StyleKey("valuable") == "goldrush")
  -- 3) tweak it
  set("vs_shake", 3)
  local cfg = DS:Config(nil, "tier1")
  check("tier 1 custom = Gold Rush + shake 3", cfg and cfg.coins == true and cfg.shake == 3)
  drop("tier1", "bis", 9003)
  check("tier 1 drop now plays your style", notified and notified.title == "Tier 1 drop!" and type(notified.fx) == "table" and notified.fx.style.shake == 3 and jackpot == nil)
  -- switch to editing rare: tier 1 keeps its custom
  set("editAlert", "rare")
  check("editor loads rare (standard)", ns.settings.vs_coins == false and ns.settings.vs_sparks == 1)
  set("copyStyle", "reveal")
  set("vs_coins", true)
  check("rare custom = Card Reveal + coins", DS:Config(nil, "rare").rays == true and DS:Config(nil, "rare").coins == true)
  check("tier 1 kept its own custom", DS:Config(nil, "tier1").shake == 3 and DS:Config(nil, "tier1").rays ~= true)
  drop("rare", "boe", 9004)
  check("rare drop plays your style", notified and notified.title == "Rare drop!" and type(notified.fx) == "table")
  -- back to tier 1 in the editor: your settings come back
  set("editAlert", "tier1")
  check("tier 1 editor restored", ns.settings.vs_shake == 3 and ns.settings.vs_coins == true)
  -- pick a preset straight from the main page
  set("style_epic", "impact")
  drop("epic", "upgrade", 9005)
  check("epic uses Big Impact", notified and notified.title == "Upgrade!" and notified.fx.style.flash == true)
  -- back to standard
  DS:Pick("standard", "tier1")
  drop("tier1", "bis", 9006)
  check("tier 1 back to standard", jackpot ~= nil)
  -- copying standard as a base
  set("editAlert", "epic"); set("copyStyle", "standard")
  check("copy standard", ns.settings.style_epic == "custom" and DS:Config(nil, "epic").sparks == 1)
  -- old 'use for every big alert' migrates
  ns.settings.style_epic = "standard"; ns.settings.styleAllDrops = true
  check("old setting still honoured", DS:StyleKey("epic") == "valuable" and DS:Config(nil, "epic").coins == true)
  ns.settings.styleAllDrops = nil
  -- reset to defaults: tier 1 / epic / rare back to standard, valuable kept
  ns.settings.style_tier1 = "custom"; ns.settings.style_rare = "impact"; ns.settings.valuableStyle = "beam"
  DS:ResetAlerts(false)
  check("reset: tier 1, epic, rare standard", DS:StyleKey("tier1") == "standard" and DS:StyleKey("epic") == "standard" and DS:StyleKey("rare") == "standard")
  check("reset: custom styles forgotten", ns.settings.customStyles.tier1 == nil and ns.settings.customStyles.rare == nil)
  check("reset: valuable kept", DS:StyleKey("valuable") == "beam")
  DS:ResetAlerts(true)
  check("reset everything: valuable back to Gold Rush", DS:StyleKey("valuable") == "goldrush")
  check("one-time reset flag set", ns.settings.alertsResetV1 == true)
  -- simulator runs every alert
  for _, a in ipairs({ "rare", "epic", "valuable", "tier1" }) do
    check("simulate " .. a, pcall(function() LS:Simulate(a) end))
  end
  LF.Classify, S.Notify, LS.Jackpot = oC, oN, oJ
  -- pages render
  Hub:Open("lootsounds")
  Hub.lootSoundsTab = "basic"
  local ok, e = pcall(function() Hub:Render() end); check("main page renders " .. tostring(e or ""), ok)
  Hub.lootSoundsTab = "advanced"
  for _, a in ipairs({ "valuable", "tier1", "epic", "rare" }) do
    ns.settings.editAlert = a
    local ok2, e2 = pcall(function() Hub:Render() end); check("advanced renders for " .. a .. " " .. tostring(e2 or ""), ok2)
  end
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
