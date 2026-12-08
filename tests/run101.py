# 1.0.65: simpler setup - one checkbox per feature, recommended defaults for new installs only,
# feature examples (mini tier 1 celebration), Example links in Settings, Loot alerts renamed and moved
import lupa, sys
MODE = sys.argv[1] if len(sys.argv) > 1 else "all"
src = open('run65.py').read()
head = src.split('res = L.execute')[0]

def run(fresh, body):
    h = head.replace("L.execute(open('stubs.lua').read())",
        "L.execute(open('stubs.lua').read())\n" + ("L.execute('ForgewiseDB = nil')" if fresh else
        "L.execute('ForgewiseDB = { settings = { tooltipRoles = true, dropLookup = true, flightPins = true, streakPopups = true, mmrTooltip = true, watchAlerts = true, dropDungeonTab = true, upgradeGlow = true } }')"), 1)
    g = {}
    exec(h, g)
    L, ns = g['L'], g['ns']
    return L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  FrameClass.SetShown = function(self, v) if v then self:Show() else self:Hide() end end
""" + body + """
  return table.concat(out, "\\n")
end""")(ns)

fresh = run(True, r"""
  local s = ns.settings
  check("fresh install detected", ns.freshInstall == true)
  check("professions on", s.showPanel ~= false and s.ourPicks ~= false and s.guides ~= false)
  check("recipe vendors on", s.vendorMapButton ~= false and s.merchantGlow ~= false)
  check("Disenchant tab off for everyone", ns:DEOption("deTab") == false)
  HASENCH = true
  local oh = ns.HasEnchanting; ns.HasEnchanting = function() return true end
  check("enchanters: DE tooltips on", ns:DEOption("tooltipDE") == true)
  check("enchanters: DE tab still off", ns:DEOption("deTab") == false)
  ns.HasEnchanting = function() return false end
  check("others: DE tooltips off", ns:DEOption("tooltipDE") == false)
  ns.HasEnchanting = oh
  check("price sharing on", s.ahShare ~= false)
  check("gear tooltips off", s.tooltipRoles == false)
  check("luck popups off", s.streakPopups == false and s.mmrTooltip == false)
  check("roll tracking and MMR still on", s.rolls ~= false and s.mmrAccount ~= false and s.mmrShare ~= false)
  check("loot alerts on", s.dropSounds ~= false and s.jackpotFx ~= false)
  check("drop lookup off, dungeon tab off", s.dropLookup == false and s.dropDungeonTab == false)
  check("loot tracking on", s.lifetimeLoot ~= false)
  check("world map off", s.flightPins == false)
  -- loot tracking keeps running with the drop window off
  check("drop learning not gated by the window", (function()
    local ok = pcall(function() ns.Drops:OnLootReady() end); return ok end)())
  -- wizard
  local S = ns.Setup
  local titles = {}
  for _, p in ipairs(S.WIZARD) do titles[#titles + 1] = p.title end
  local list = table.concat(titles, ",")
  check("wizard pages (" .. list .. ")", list == "Welcome,Your specs,Loot alerts,Professions,Roll luck,Lookup drops,World map,All set")
  local nOpts = 0
  for _, p in ipairs(S.WIZARD) do for _ in ipairs(p.options or {}) do nOpts = nOpts + 1 end end
  check("one checkbox per feature (" .. nOpts .. ")", nOpts == 6)
  S:Open()
  local F = _G.WoWForDummiesSetup
  for i = 1, #S.WIZARD do
    local ok, e = pcall(function() S:Go(i) end)
    check("page " .. i .. " renders " .. tostring(e or ""), ok)
  end
  -- turn drops on and luck popups on in the wizard, professions off
  S:Open()
  local function setDraft(k, v)
    for i = 1, #S.WIZARD do S:Go(i); for _, r in ipairs(F.rows) do if r.opt and r.opt.key == k and r:IsShown() then
      if (r.check:IsShown() and true or false) ~= v then r:GetScript("OnClick")(r) end end end end
  end
  setDraft("feat_drops", true); setDraft("feat_luck", true); setDraft("feat_professions", false)
  S:Go(#S.WIZARD); S:Finish()
  check("wizard: drops turned on", s.dropLookup == true and s.dropDungeonTab == false)
  check("wizard: luck popups on", s.streakPopups == true and s.mmrTooltip == true and s.watchAlerts == true)
  check("wizard: professions off", s.showPanel == false and s.ourPicks == false and s.guides == false)
  check("wizard: vendors off with professions", s.vendorMapButton == false)
  check("wizard: map untouched", s.flightPins == false)
  check("setup done", ns.db.setupDone == true)
  -- turning a feature back on restores the recommended values
  S:SetFeature("professions", true)
  check("professions back on at recommended values", s.showPanel == true and s.pickUseful == true)
  -- examples
  local P = S.HasExample
  check("feature examples exist", S:HasExample("feat_lootalerts") and S:HasExample("feat_professions") and S:HasExample("feat_map"))
  local ok, e = pcall(function() S:ShowExample("feat_lootalerts", "Loot alerts", "x") end)
  check("mini tier 1 example opens " .. tostring(e or ""), ok)
  local EX = _G.WoWForDummiesExample
  local played
  local oPrev = ns.LootSounds.Preview
  ns.LootSounds.Preview = function(self, k) played = k; return "addon" end
  EX.canvas:Hide(); EX.canvas:Show(); local os = EX.canvas:GetScript("OnShow"); if os then os(EX.canvas) end
  check("example plays the default tier 1 sound (" .. tostring(played) .. ")", played == "drop_reveal")
  local upd = EX.canvas:GetScript("OnUpdate")
  local ran = true
  for i = 1, 400 do if not pcall(upd, EX.canvas, 0.02) then ran = false end end
  check("animation runs to the end", ran)
  ns.LootSounds.Preview = oPrev
  ok, e = pcall(function() S:ShowExample("feat_professions", "Professions", "x") end)
  check("professions example (carousel) " .. tostring(e or ""), ok)
  local cu = EX.canvas:GetScript("OnUpdate")
  ok = pcall(function() for i = 1, 300 do cu(EX.canvas, 0.05) end end)
  check("carousel cycles", ok)
  -- settings: Loot alerts right after General, Example links
  local Hub = ns.Hub
  local order = {}
  for _, pg in ipairs(Hub.PAGES or {}) do if pg.section == "settings" then order[#order + 1] = pg.title end end
  check("Loot alerts after General (" .. table.concat(order, ",") .. ")", order[1] == "General" and order[2] == "Loot alerts")
  for _, key in ipairs({ "lootsounds", "professions", "drops", "luckset", "map", "auction", "gear" }) do
    local ok2, e2 = pcall(function() Hub:Open(key) end); check("settings page " .. key .. " renders " .. tostring(e2 or ""), ok2)
  end
  check("drop popup option has an example", S:HasExample("dropToast") and S:HasExample("flightPins"))
""")
print(fresh)

existing = run(False, r"""
  local s = ns.settings
  check("existing install: not fresh", not ns.freshInstall)
  check("existing: gear tooltips stay on", s.tooltipRoles == true and s.upgradeGlow == true)
  check("existing: drop lookup stays on", s.dropLookup == true and s.dropDungeonTab == true)
  check("existing: luck popups stay on", s.streakPopups == true and s.mmrTooltip == true and s.watchAlerts == true)
  check("existing: map stays on", s.flightPins == true)
  local oh = ns.HasEnchanting; ns.HasEnchanting = function() return true end
  check("existing enchanter: DE tab as before", ns:DEOption("deTab") == true)
  ns.HasEnchanting = oh
  -- opening and finishing setup without changes changes nothing
  local before = {}
  for k, v in pairs(s) do if type(v) ~= "table" then before[k] = v end end
  ns.Setup:Open(); ns.Setup:Go(#ns.Setup.WIZARD); ns.Setup:Finish()
  local changed = {}
  for k, v in pairs(before) do if s[k] ~= v then changed[#changed + 1] = k end end
  check("finishing setup unchanged keeps every setting (" .. table.concat(changed, ",") .. ")", #changed == 0)
""")
print(existing)
print("FAILS:", (fresh + existing).count("FAIL "))
