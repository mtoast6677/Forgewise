# loot filter presets (Leveling / Endgame by level) and the upgrade rule
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local LVL, CLASS = 30, "PRIEST"
  UnitLevel = function() return LVL end
  UnitClass = function() return "Priest", CLASS end
  -- items: id -> name, quality, bind, reqLevel, equipLoc, classID, subClassID
  ITEMS = {
    [1] = { "Epic Cloth Robe", 4, 1, 28, "INVTYPE_CHEST", 4, 1 },     -- usable, soulbound
    [2] = { "Epic Plate Chest", 4, 2, 28, "INVTYPE_CHEST", 4, 4 },    -- priest can't wear
    [3] = { "Blue Cloth Gloves", 3, 1, 25, "INVTYPE_HAND", 4, 1 },
    [4] = { "Epic Staff", 4, 2, 35, "INVTYPE_2HWEAPON", 2, 10 },      -- level too high
    [5] = { "Epic Ring", 4, 2, 28, "INVTYPE_FINGER", 4, 0 },
    [6] = { "Epic Sword", 4, 2, 28, "INVTYPE_WEAPON", 2, 7 },         -- priests can't use swords
    [7] = { "Cheap Blue BoE", 3, 2, 20, "INVTYPE_WAIST", 4, 2 },      -- leather: not usable, BoE
  }
  C_Item.GetItemInfo = function(id)
    local n = tonumber(tostring(id):match("item:(%d+)") or id); local t = ITEMS[n]; if not t then return nil end
    return t[1], "link", t[2], 30, t[4], "Armor", "x", 1, t[5], 133345, 1, t[6], t[7], t[3]
  end
  C_Item.GetItemInfoInstant = function(l) local n = tonumber(tostring(l):match("item:(%d+)") or l); local t = ITEMS[n]; return n, nil, nil, t and t[5] end
  local PCT = { [1] = 0.35, [2] = 0.5, [3] = 0.08, [4] = 0.6, [5] = 0.12, [6] = 0.4, [7] = 0.3 }
  local G = ns.Gear
  G.Compare = function(_, link) local n = tonumber(link:match("item:(%d+)")); return { DPS = { pct = PCT[n], delta = 1 } } end
  G.BestUpgrade = function(_, res) return { role = "DPS", r = res.DPS } end
  G.RoleLabel = function() return "Shadow" end
  G.Roles = function() return { "DPS" } end
  G.IsActive = function(_, r) return r == "DPS" end
  local PRICES = { [7] = 33000 }  -- 3.13g after the 5% AH cut
  ns.AHPrice = function(_, id) return PRICES[id] end
  local LF = ns.LootFilter
  local function L(id) return "|cffa335ee|Hitem:" .. id .. "::::|h[x]|h|r" end
  local function C(id) local a, w, v, p, d = LF:Classify(L(id)); return a, w, d end
  ns.settings.lootPreset = "auto"
  check("level 30 = Leveling (auto)", LF:Mode() == "leveling")
  local a, w, d = C(1)
  check("usable soulbound epic +35% -> Tier 1 (" .. tostring(a) .. ", " .. tostring(d) .. ")", a == "tier1" and w == "upgrade" and d == "+35% Shadow")
  check("plate for a priest: not an upgrade alert", (C(2)) ~= "tier1" and select(2, C(2)) ~= "upgrade")
  check("blue +8% upgrade -> Big alert", (C(3)) == "epic")
  check("epic above your level: not tier 1 as upgrade", select(2, C(4)) ~= "upgrade")
  check("epic ring +12% (below 20%) -> Big alert", (C(5)) == "epic")
  check("sword for a priest: no upgrade alert", select(2, C(6)) ~= "upgrade")
  -- leveling minimum for rare BoEs scales with level: 30 -> 3g; the 3g leather belt passes at 30, not at 40
  check("tier 1 value at level 20 is ~19g", LF.TierValue(20) == 190000)
  check("leveling rare min at 30 = 1.9g", LF:Get("dropRareMin") == 19000)
  check("3g BoE blue alerts at 30", (C(7)) == "rare")
  LVL = 50
  check("...but not at 50 (min 5g cap)", LF:Get("dropRareMin") == 50000 and (C(7)) == nil)
  check("leveling valuable rule: flat 20g", LF:Get("dropValuable") == true and LF:Get("dropValuableMin") == 200000)
  check("leveling tier 1 value: flat 20g at 50", LF:Get("jackpotMin") == 200000)
  LVL = 20
  ITEMS[8] = { "Rare Lvl20 Epic", 4, 2, 20, "INVTYPE_WAIST", 4, 2 }   -- leather: not usable by a priest, so value decides
  PRICES[8] = 220000; PCT[8] = nil
  check("level 20: a 20g BoE epic is tier 1 by value", select(2, LF:Classify(L(8))) == "value")
  LVL = 50
  check("level 50: the same 22g epic is still tier 1 (flat 20g to 60)", select(2, LF:Classify(L(8) .. " ")) == "value")
  LVL = 10
  check("level 10: tier 1 bar is 20g too", LF:Get("jackpotMin") == 200000 and LF:Get("dropValuableMin") == 200000)
  PRICES[8] = 150000
  check("level 10: a 15g epic is not tier 1", select(2, LF:Classify(L(8) .. "  ")) ~= "value")
  PRICES[8] = 220000
  -- endgame
  LVL = 60
  check("level 60 = Endgame (auto)", LF:Mode() == "endgame")
  check("endgame: any tradeable item 30g+ on", LF:Get("dropValuable") == true and LF:Get("dropValuableMin") == 300000)
  check("endgame tier 1 value 300g", LF:Get("jackpotMin") == 3000000)
  check("endgame: big usable epic upgrade still Tier 1", (C(1)) == "tier1")
  -- big upgrade threshold
  ns.settings.lootPreset = "custom"; ns.settings.bigUpgradePct = 0.40
  check("custom 40% bar: +35% epic is a Big alert", (C(1)) == "epic")
  ns.settings.bigUpgradePct = 0.20
  -- pinning a preset
  ns.settings.lootPreset = "leveling"
  check("pinned Leveling at 60", LF:Mode() == "leveling")
  -- MakeCustom keeps the preset's values
  LVL = 30; ns.settings.lootPreset = "auto"
  LF:MakeCustom()
  check("switching to Custom keeps Leveling's values", ns.settings.lootPreset == "custom" and ns.settings.dropRareMin == 19000)
  -- window: presets, editing switches to custom
  ns.settings.lootPreset = "auto"
  local ok, e = pcall(function() LF:Open() end)
  local W = _G.ForgewiseLootFilter
  check("window opens with presets " .. tostring(e or ""), ok and #W.presets == 4)
  W.presets[3]:GetScript("OnClick")(W.presets[3])
  check("Endgame button pins Endgame", ns.settings.lootPreset == "endgame")
  W.rules[2].plus:GetScript("OnClick")(W.rules[2].plus)
  check("changing a rule switches to Custom (" .. tostring(ns.settings.lootPreset) .. ", " .. tostring(ns.settings.bigUpgradePct) .. ")", ns.settings.lootPreset == "custom" and ns.settings.bigUpgradePct == 0.30)
  W.presets[1]:GetScript("OnClick")(W.presets[1])
  check("Auto goes back", ns.settings.lootPreset == "auto")
  -- popup detail for an upgrade
  local LS = ns.LootSounds
  local got
  local rt, rj, rp, rjs = LS.Toast, LS.Jackpot, LS.Play, LS.PlayJackpotSound
  LS.Toast = function(_, t, l, title, extra) got = { t, title, extra } end
  LS.Jackpot = function(_, l, why, v, extra) got = { "tier1", why, extra } end
  LS.Play = function() end; LS.PlayJackpotSound = function() end
  LS:Check({ L(3) }, "loot")
  check("upgrade popup says 'Upgrade!' with the gain", got and got[2] == "Upgrade!" and got[3] == "+8% Shadow")
  LS:Check({ L(1) .. " " }, "loot")
  check("big upgrade -> tier 1 show with the gain", got and got[1] == "tier1" and got[2] == "upgrade" and got[3] == "+35% Shadow")
  LS.Toast, LS.Jackpot, LS.Play, LS.PlayJackpotSound = rt, rj, rp, rjs
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
