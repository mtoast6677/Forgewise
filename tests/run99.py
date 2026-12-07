# 1.0.63: mounts and legendaries are tier 1; "Also use this alert for" plays one alert's look for others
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
  local DS, LS, LF, S, Hub = ns.DropStyles, ns.LootSounds, ns.LootFilter, ns.Streaks, ns.Hub
  -- items
  local INFO = {
    [13335] = { name = "Deathcharger's Reins", quality = 4, bindType = 1, classID = 15, subClassID = 5, sellPrice = 0 },
    [17182] = { name = "Sulfuras, Hand of Ragnaros", quality = 5, bindType = 1, classID = 2, subClassID = 5, equipLoc = "INVTYPE_2HWEAPON", sellPrice = 0 },
    [2589]  = { name = "Linen Cloth", quality = 1, bindType = 0, classID = 7, subClassID = 5, sellPrice = 13 },
  }
  local oInst = C_Item.GetItemInfoInstant
  C_Item.GetItemInfoInstant = function(l) local id = type(l) == "string" and tonumber(l:match("item:(%d+)")) or l; if INFO[id] then return id end return oInst(l) end
  local oI = ns.ItemInfo
  ns.ItemInfo = function(self, id) return INFO[id] or oI(self, id) end
  local function L(id) return "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[" .. (INFO[id] and INFO[id].name or "x") .. "]|h|r" end
  local a, why = LF:Classify(L(13335))
  check("Deathcharger's Reins (soulbound mount) -> tier 1", a == "tier1" and why == "mount")
  a, why = LF:Classify(L(17182))
  check("legendary (soulbound) -> tier 1", a == "tier1" and why == "legendary")
  a = LF:Classify(L(2589))
  check("linen cloth -> nothing", a == nil)
  ns.settings.t1Mounts = false
  check("mount rule can be turned off", LF:Classify(L(13335)) ~= "tier1")
  ns.settings.t1Mounts = nil
  -- your ignore list still wins
  -- links
  check("not linked by default", DS:Source("epic") == "epic" and DS:LinkOf("epic") == nil)
  DS:SetLink("epic", "tier1")
  check("epic plays tier 1", DS:Source("epic") == "tier1" and DS:Label("epic") == "Same as tier 1 drop")
  local jackpot, banner, notified
  local oJ, oN, oP, oJS = LS.Jackpot, S.Notify, LS.Preview, LS.PlayJackpotSound
  LS.Jackpot = function(self, link, why, v, x, b) jackpot, banner = link, b end
  S.Notify = function(self, title, d, c, i, snd, fx) notified = { title = title, fx = fx } end
  LS.Preview = function() return "addon" end
  LS.PlayJackpotSound = function() end
  LS:Fire("epic", L(17182), "boe")
  check("linked epic drop gets the tier 1 celebration", jackpot ~= nil and notified == nil)
  check("...with its own banner (" .. tostring(banner) .. ")", banner == "EPIC DROP")
  -- custom tier 1 (built-in animation + your sound) carries over to linked alerts
  ns.settings.editAlert = "tier1"; Hub:Applied("editAlert")
  ns.settings.vs_sound = "own_custom1"; Hub:Applied("vs_sound")
  local played
  LS.Preview = function(self, k) played = k; return "addon" end
  jackpot = nil
  LS:Fire("epic", L(17182), "boe")
  check("linked alert uses tier 1's custom sound", jackpot ~= nil and played == "own_custom1")
  -- valuable linked to tier 1
  DS:SetLink("valuable", "tier1")
  jackpot = nil
  LS:Fire("epic", L(2589), "bigworth", 900000)
  check("valuable drop linked to tier 1", jackpot ~= nil and banner == "VALUABLE DROP")
  -- no loops
  DS:SetLink("tier1", "epic")
  check("no loop: tier 1 -> epic while epic -> tier 1", DS:Source("tier1") ~= "tier1" or DS:Source("epic") ~= "epic")
  local s1, s2 = DS:Source("tier1"), DS:Source("epic")
  check("sources settle (" .. s1 .. ", " .. s2 .. ")", DS:Source(s1) == s1 and DS:Source(s2) == s2)
  -- unlink
  DS:SetLink("tier1", nil); DS:SetLink("epic", nil); DS:SetLink("valuable", nil)
  notified, jackpot = nil, nil
  LS:Fire("epic", L(17182), "boe")
  check("unlinked: epic back to its own look", notified and notified.fx == "epic" and jackpot == nil)
  LS.Jackpot, S.Notify, LS.Preview, LS.PlayJackpotSound = oJ, oN, oP, oJS
  -- pages
  Hub:Open("lootsounds"); Hub.lootSoundsTab = "advanced"
  for _, ed in ipairs({ "tier1", "epic", "valuable" }) do
    ns.settings.editAlert = ed
    local ok, e = pcall(function() Hub:Render() end); check("advanced renders (" .. ed .. ") " .. tostring(e or ""), ok)
  end
  DS:SetLink("rare", "tier1"); ns.settings.editAlert = "rare"
  local ok, e = pcall(function() Hub:Render() end); check("advanced renders for a linked alert " .. tostring(e or ""), ok)
  -- the loot filter window shows the new rules
  local ok2, e2 = pcall(function() LF:Open() end); check("loot filter opens " .. tostring(e2 or ""), ok2)
  -- the real banner text
  local ok3 = pcall(function() oJ(LS, L(13335), "mount", 0, nil, "EPIC DROP") end)
  check("celebration runs with a custom banner", ok3)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
