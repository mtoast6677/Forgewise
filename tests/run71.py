# loot filter: rules, your items, ignore, window
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  ITEMS = { [100] = { "Cheap Blue Ring", 3, 2 }, [101] = { "Pricey Blue Sword", 3, 2 }, [102] = { "Some Epic Cloak", 4, 2 },
            [103] = { "Mount Reins", 4, 1 }, [104] = { "Grey Junk", 0, 0 }, [105] = { "Bolt of Silk", 1, 0 }, [20632] = { "Mindtear Band", 4, 2 } }
  C_Item.GetItemInfo = function(id)
    local n = tonumber(tostring(id):match("item:(%d+)") or id)
    if not n then for k, t in pairs(ITEMS) do if t[1] == id then n = k end end end
    local t = n and ITEMS[n]; if not t then return nil end
    return t[1], "|Hitem:" .. n .. "|h[" .. t[1] .. "]|h", t[2], 60, 60, "Armor", "Cloth", 1, "INVTYPE_FINGER", 133345, 1, 4, 1, t[3]
  end
  C_Item.GetItemInfoInstant = function(l)
    local n = tonumber(tostring(l):match("item:(%d+)") or l)
    if n then return n end
    for k, t in pairs(ITEMS) do if t[1] == l then return k end end
  end
  C_Item.GetItemNameByID = function(id) return ITEMS[id] and ITEMS[id][1] end
  local PRICES = { [100] = 20000, [101] = 300000, [102] = 900000, [105] = 400000 }
  ns.AHPrice = function(_, id) return PRICES[id] end
  local played, toasts, jacks = {}, {}, {}
  local LS, LF = ns.LootSounds, ns.LootFilter
  local realPlay, realToast, realJack, realJS = LS.Play, LS.Toast, LS.Jackpot, LS.PlayJackpotSound
  LS.Play = function(_, t) played[#played + 1] = t end
  LS.Toast = function(_, t, l, title) toasts[#toasts + 1] = { t, title } end
  LS.Jackpot = function(_, l, why) jacks[#jacks + 1] = why end
  LS.PlayJackpotSound = function() end
  local function L(id) return "|cffffffff|Hitem:" .. id .. "::::|h[x]|h|r" end
  local function C(id) return (LF:Classify(L(id))) end
  ns.settings.lootPreset = "custom"; ns.settings.dropUpgrades = false
  -- defaults: any rare/epic BoE alerts, tier 1 for the BiS list
  check("cheap blue BoE alerts by default", C(100) == "rare")
  check("epic BoE big alert", C(102) == "epic")
  check("BiS world epic is tier 1", C(20632) == "tier1")
  check("soulbound epic: nothing", C(103) == nil)
  check("bolt worth 40g: nothing (any-item rule off)", C(105) == nil)
  -- rare minimum
  ns.settings.dropRareMin = 50000
  check("rare min 5g hides the 2g ring", C(100) == nil)
  check("...but not the 30g sword", C(101) == "rare")
  ns.settings.dropRareMin = 0
  ns.settings.dropSoundRare = false
  check("rare rule off", C(101) == nil)
  ns.settings.dropSoundRare = true
  ns.settings.dropEpicMin = 1000000
  check("epic min 100g hides the 90g cloak", C(102) == nil)
  ns.settings.dropEpicMin = 0
  -- any-item rule
  ns.settings.dropValuable = true; ns.settings.dropValuableMin = 200000
  check("any-item rule catches the 40g bolt", C(105) == "rare")
  ns.settings.dropValuable = false
  -- your items: soulbound mount -> tier 1, ignore a BoE, name-only match
  LF:Add("Mount Reins", "tier1")
  check("your soulbound item gets tier 1", C(103) == "tier1")
  LF:Add(L(102), "ignore")
  check("ignore silences a BoE epic", C(102) == nil)
  local e = LF:Add("Mystery Pattern", "epic")
  check("name-only entry kept", e and e.key == "mystery pattern" and e.id == nil)
  check("found by name", LF:Find(nil, "MYSTERY pattern") == e)
  local _, how = LF:Add("Mount Reins", "rare")
  check("adding again updates", how == "updated" and C(103) == "rare")
  -- Check integration: best of the batch wins, popup title says why
  played, toasts, jacks = {}, {}, {}
  LS:Check({ L(100), L(103) }, "loot")
  check("list item plays + 'Wanted drop!'", played[1] == "rare" and toasts[1] and toasts[1][2] == "Wanted drop!")
  played, toasts, jacks = {}, {}, {}
  LF:Find(103).action = "tier1"
  LS:Check({ L(101), L(103) .. " " }, "loot")
  check("tier 1 from your list beats a rare", jacks[1] == "list" and #played == 0)
  played, toasts = {}, {}
  LS:Check({ L(102) .. "  " }, "roll")
  check("ignored item: nothing", #played == 0 and #toasts == 0)
  ns.settings.dropSounds = false
  LS:Check({ L(101) .. "   " }, "roll")
  check("master switch off: nothing", #played == 0)
  ns.settings.dropSounds = true
  -- window
  local okW, eW = pcall(function() SlashCmdList.WOWFORDUMMIES("filter") end)
  local W = _G.ForgewiseLootFilter
  check("/fw filter opens the window " .. tostring(eW or ""), okW and W and W:IsShown())
  local shown = 0
  for _, r in ipairs(W.rows) do if r:IsShown() then shown = shown + 1 end end
  check("list shows your 3 items (" .. shown .. ")", shown == 3)
  -- click the first rule row (toggle rare), +/- on its value
  W.rules[3]:GetScript("OnClick")(W.rules[3])
  check("clicking a rule toggles it", ns.settings.dropSoundRare == false)
  W.rules[3]:GetScript("OnClick")(W.rules[3])
  W.rules[3].plus:GetScript("OnClick")(W.rules[3].plus)
  check("+ raises the minimum (" .. tostring(ns.settings.dropRareMin) .. ")", ns.settings.dropRareMin == 10000)
  W.rules[3].minus:GetScript("OnClick")(W.rules[3].minus)
  check("- back to any value", ns.settings.dropRareMin == 0)
  -- add from the box with a shift-clicked link
  W.input:SetText("Pricey Blue Sword"); W.input.link = "|cff0070dd|Hitem:101::::|h[Pricey Blue Sword]|h|r"
  W.newAction = "epic"
  W.add:GetScript("OnClick")(W.add)
  check("added from the box with its item ID", LF:Find(101) and LF:Find(101).action == "epic")
  -- cycle an action, test and remove from a row
  local row = W.rows[1]
  local before = row.e.action
  row.act:GetScript("OnClick")(row.act)
  check("row action cycles", row.e and row.e.action ~= before)
  local okT = pcall(function() for _, r in ipairs(W.rows) do if r:IsShown() then r.test:GetScript("OnClick")(r.test) end end end)
  check("Test buttons run", okT)
  local n0 = #LF.List()
  row.del:GetScript("OnClick")(row.del)
  check("remove", #LF.List() == n0 - 1)
  LS.Play, LS.Toast, LS.Jackpot, LS.PlayJackpotSound = realPlay, realToast, realJack, realJS
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
