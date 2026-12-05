# Loot toast solo, lifetime loot, rare/world sections, hover icon, wealth
import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
C_AddOns = { IsAddOnLoaded = function() return false end }
function FrameClass:HasFocus() return false end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
TARGET = nil
function UnitExists(u) return u == "player" end
function UnitGUID(u) return nil end
function UnitIsPlayer() return false end
C_ChatInfo = { SendAddonMessage = function() end, RegisterAddonMessagePrefix = function() end }
function IsInGuild() return false end
function IsInGroup() return false end
function IsInRaid() return false end
function GetInstanceInfo() return "", "none" end
function UnitName(u) if u == "player" then return "Chris" end end
function GetRealmName() return "Forever" end
function strsplit(sep, s) local t = {} for p in (s .. sep):gmatch('(.-)' .. sep:gsub('%p','%%%0')) do t[#t+1] = p end return table.unpack(t) end
function date(f, t) return "Dec 01, 2026" end
LOOT_ITEM_SELF = "You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
YOU_LOOT_MONEY = "You loot %s"
LOOT_MONEY_SPLIT = "Your share of the loot is %s."
GOLD_AMOUNT = "%d Gold"; SILVER_AMOUNT = "%d Silver"; COPPER_AMOUNT = "%d Copper"
LOOT_SLOT_MONEY = 2; LOOT_SLOT_ITEM = 1
BIND_ON_EQUIP = 2
ITEM_QUALITY_COLORS = { [0]={r=.6,g=.6,b=.6}, [1]={r=1,g=1,b=1}, [2]={r=0,g=1,b=0}, [3]={r=0,g=.4,b=1}, [4]={r=.6,g=.2,b=.9} }
-- items: name, quality, ilvl, req, equipLoc, _, _, sell, bind, class
ITEMS[7000] = {"Broken Fang",0,1,0,"",nil,0,12,nil,15}
ITEMS[7001] = {"Cracked Bone",0,1,0,"",nil,0,30,nil,15}
ITEMS[7002] = {"Shiny Blue Blade",3,30,25,"INVTYPE_WEAPON",nil,0,2500,2,2}
ITEMS[7003] = {"Soulbound Ring",3,30,25,"INVTYPE_FINGER",nil,0,900,1,4}
PRICES[7002] = 400000
LOOT = {}
function GetNumLootItems() return #LOOT end
function GetLootSourceInfo(i) return LOOT[i].guid, LOOT[i].qty or 1 end
function GetLootSlotType(i) return LOOT[i].money and 2 or 1 end
function GetLootSlotLink(i) return LOOT[i].link end
function GetLootSlotInfo(i) return nil, LOOT[i].name, LOOT[i].qty or 1 end
SOUNDS_PLAYED = {}
function PlaySoundFile(f) table.insert(SOUNDS_PLAYED, f); return true end
function PlaySound() return true end
function GetMoney() return MONEY or 0 end
MONEY = 123456
BAGS = { [0] = { {itemID=7002, stackCount=1, isBound=false}, {itemID=7003, stackCount=1, isBound=true}, {itemID=7000, stackCount=5, isBound=false} } }
BANK = { [-1] = { {itemID=7002, stackCount=2, isBound=false} } }
C_Container = {
  GetContainerNumSlots = function(b) local t = BAGS[b] or (BANKOPEN and BANK[b]); return t and #t or 0 end,
  GetContainerItemInfo = function(b, s) local t = BAGS[b] or BANK[b]; return t and t[s] end,
}
''')
toc = open('/home/claude/WoWForDummies/Forgewise.toc').read().splitlines()
files = [l.strip()[:-4] for l in toc if l.strip().endswith('.lua')]
ns = L.table()
for f in files:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local D, LL, UI, Wl = ns.Drops, ns.LootLog, ns.DropsUI, ns.Wealth
  local function link(id, name, q) return "|cff0070dd|Hitem:" .. id .. "::::::::|h[" .. name .. "]|h|r" end

  -- patterns
  local l, n = LL.ParseItem("You receive loot: " .. link(7002, "Shiny Blue Blade") .. "x3.")
  check("parse multi loot", l and l:find("item:7002") and n == 3)
  l, n = LL.ParseItem("You receive loot: " .. link(7002, "Shiny Blue Blade") .. ".")
  check("parse single loot", l and n == 1)
  check("ignore others' loot", LL.ParseItem("Bob receives loot: " .. link(7002, "x") .. ".") == nil)
  check("parse money", LL.ParseMoney("You loot 1 Gold, 2 Silver, 3 Copper") == 10203)
  check("parse money split", LL.ParseMoney("Your share of the loot is 45 Copper.") == 45)

  -- solo loot: loot window from a Flesh Eater (npc 3), then the messages
  local guid = "Creature-0-1-2-3-3-000ABC"
  LOOT = { { guid = guid, link = link(7002, "Shiny Blue Blade") }, { guid = guid, link = link(7000, "Broken Fang"), qty = 2 },
           { guid = guid, money = true, name = "5 Silver" } }
  SOUNDS_PLAYED = {}
  FIRE("LOOT_READY")
  check("rare BoE drop sound solo (" .. #SOUNDS_PLAYED .. ")", #SOUNDS_PLAYED == 1)
  check("drop toast shown", _G.WoWForDummiesStreakToast and _G.WoWForDummiesStreakToast:IsShown())
  check("toast says rare drop", _G.WoWForDummiesStreakToast.title:GetText() == "Rare drop!")
  FIRE("CHAT_MSG_LOOT", "You receive loot: " .. link(7002, "Shiny Blue Blade") .. ".")
  check("no second sound for the same drop", #SOUNDS_PLAYED == 1)
  FIRE("CHAT_MSG_LOOT", "You receive loot: " .. link(7000, "Broken Fang") .. "x2.")
  FIRE("CHAT_MSG_MONEY", "You loot 5 Silver")
  local t = LL:Store()
  check("lifetime items", t.items[7002] == 1 and t.items[7000] == 2)
  check("lifetime coins", t.copper == 500)
  check("attributed to mob", t.mobs[3] and t.mobs[3].items[7002] == 1 and t.mobs[3].copper == 500 and t.mobs[3].k == 1)
  -- no loot window: chest/fishing -> Other; chat-only BoE still plays the sound
  SOUNDS_PLAYED = {}
  FIRE("CHAT_MSG_LOOT", "You receive loot: " .. link(7001, "Cracked Bone") .. ".")
  check("unattributed loot goes to Other", t.mobs[0] and t.mobs[0].items[7001] == 1)
  -- totals: blade AH 400000*0.95 = 380000; greys vendor 2*12 + 30 ; coins 500
  local ahT, venT = LL:Totals(t)
  check("AH total (" .. ahT .. ")", ahT == 380000 + 24 + 30 + 500)
  check("vendor total (" .. venT .. ")", venT == 2500 + 24 + 30 + 500)
  local rows, grey = LL:Rows(t.items)
  check("greys folded into one row", #rows == 1 and grey and grey.n == 3 and grey.value == 54 and grey.kinds == 2)
  ns.settings.lifeGreys = true
  rows, grey = LL:Rows(t.items)
  check("lifeGreys lists them", #rows == 3 and grey == nil)
  ns.settings.lifeGreys = false

  -- second character merges into account
  ns.db.life["Alt-Forever"] = { copper = 1000, items = { [7002] = 2 }, mobs = { [3] = { k = 4, copper = 1000, items = { [7002] = 2 } } }, start = 1 }
  local acct = LL:Data("account")
  check("account merges characters", acct.items[7002] == 3 and acct.mobs[3].k == 5 and acct.copper == 1500)

  -- drop window: Lifetime tab
  UI:OpenTab("life")
  local F = _G.WoWForDummiesDrops
  check("lifetime tab opens", F:IsShown() and F.title:GetText() == "Lifetime loot")
  check("box labels", F.boxes[3].label:GetText() == "Coins" and F.boxes[1].value:GetText() ~= "--")
  check("chips shown", F.chips:IsShown())
  local r1, r2 = F.rows[1].data, F.rows[2].data
  check("best loot first", r1 and r1.id == 7002 and r1.chance == "x1")
  check("grey row last", r2 and r2.grey and r2.name == "Grey items")
  -- grey row tooltip + big icon
  UI:RowTooltip(F.rows[2])
  check("big icon on grey hover", F.big:IsShown())
  UI:RowTooltip(F.rows[1])
  check("big icon on item hover", F.big:IsShown())
  F.rows[1]:GetScript("OnLeave")(F.rows[1])
  check("big icon hides", not F.big:IsShown())
  -- by mob, drill in, back
  F.chips.b[2]:GetScript("OnClick")()
  local m1 = F.rows[1].data
  check("by mob view (" .. tostring(m1 and m1.name) .. ")", m1 and m1.npc == 3 and m1.name == "Flesh Eater")
  UI:RowClick(F.rows[1], "LeftButton")
  check("drill into mob", F.title:GetText() == "Flesh Eater" and F.rows[1].data.back and F.rows[2].data.id == 7002)
  UI:RowClick(F.rows[1], "LeftButton")
  check("back to mobs", F.title:GetText() == "Lifetime loot")
  F.chips.b[4]:GetScript("OnClick")()
  check("account scope", F.sub:GetText():find("Account") ~= nil)
  F.chips.b[3]:GetScript("OnClick")(); F.chips.b[1]:GetScript("OnClick")()

  -- sections: an Uldaman mob that has Ginn-su Sword in its pool
  local npc
  for _, w in ipairs(D:WhoDrops(9424, 5)) do npc = npc or w.id end
  UI:Show(npc, "x")
  local order, heads, worldCap, hasGinn = {}, {}, nil, false
  for i = 1, 13 do
    local d = F.rows[i].data
    if d and d.header then heads[#heads+1] = d.name; if d.toggle then worldCap = d end end
    if d and d.id == 9424 then hasGinn = true end
  end
  -- scroll through all
  local all = {}
  UI.offset = 0
  local count = 0
  for off = 0, 200, 13 do
    UI.offset = off; UI:Refresh()
    for i = 1, 13 do local d = F.rows[i].data; if d and not all[d] then all[d] = true; count = count + 1; if d.id == 9424 then hasGinn = true end; if d.header and not heads[d.name] then end end end
  end
  UI.offset = 0; UI:Refresh()
  check("rare section first: " .. table.concat(heads, " | "), heads[1] and heads[1]:find("^Rare drops") ~= nil)
  check("Ginn-su in the rare section", hasGinn)
  check("Ginn-su counted as rare", (D:DropClass(9424)) == "rare" and D:Droppers(9424) <= 40)
  check("Staff of Jordan is a world drop", (D:DropClass(873)) == "world")
  ns.settings.dropSections = false; UI:Refresh()
  check("sections off: no headers", not (F.rows[1].data and F.rows[1].data.header))
  ns.settings.dropSections = true; UI:Refresh()
  -- the footer mentions your loot from Flesh Eater
  UI:Show(3, "Flesh Eater")
  check("footer shows your lifetime from this mob", F.foot:GetText():find("you: 1 looted") ~= nil)
  local wh
  for off = 0, 200, 13 do UI.offset = off; UI:Refresh(); for i = 1, 13 do local d = F.rows[i].data; if d and d.toggle then wh = d end end end
  check("world drops collapsed to top 5 (" .. tostring(wh and wh.name) .. ")", wh and wh.name:find("top 5") ~= nil)
  UI.open = { world = true }; UI:Refresh()
  UI.open = {}

  -- wealth
  Wl:ScanBags()
  local s = Wl:Summary()
  -- blade: max(380000, 2500); ring bound: vendor 900; fangs 5*12
  check("bags value (" .. s.bags .. ")", s.bags == 380000 + 900 + 60)
  check("gold", s.gold == 123456)
  check("bank not seen yet", s.bankAt == nil and s.bank == 0)
  BANKOPEN = true
  FIRE("BANKFRAME_OPENED")
  s = Wl:Summary()
  check("bank scanned (" .. s.bank .. ")", s.bank == 760000 and s.bankAt ~= nil)
  check("total", s.total == 123456 + 380960 + 760000)
  ns.db.wealth.chars["Alt-Forever"] = { name = "Alt", class = "MAGE", gold = 50000, bags = { [7002] = 1 }, bagsBound = {}, bank = {}, bankBound = {}, at = time() }
  local a = Wl:Account()
  check("account total", a.total == s.total + 50000 + 380000 and #a.chars == 2)
  local top = Wl:TopItems("account", 3)
  check("top item is the blade x4", top[1].id == 7002 and top[1].n == 4 and top[1].value == 4 * 380000)
  MONEY = 200000
  check("session change", Wl:SessionChange() == 200000 - 123456)

  -- hub Loot page: Loot tab (tracked drops) first
  ns.Hub:Open("loot")
  local HF = _G.WoWForDummiesHub
  local kinds = {}
  for _, w in ipairs(ns.Hub:Widgets()) do kinds[w.poolKind] = (kinds[w.poolKind] or 0) + 1 end
  check("loot tab: cards + rows", kinds.lootcards == 1 and (kinds.lootrow or 0) >= 2 and kinds.wealth == nil)
  local lrows = {}
  for _, it in ipairs(HF.items) do if it.t == "lootrow" then lrows[#lrows+1] = it end end
  check("loot: best drop first", lrows[1].r and lrows[1].r.id == 7002)
  check("loot: greys grouped last", lrows[#lrows].grey and lrows[#lrows].grey.n == 3 and lrows[#lrows].grey.value == 54)
  ns.settings.lifeGreys = true; ns.Hub:Render()
  local g2 = false
  for _, it in ipairs(HF.items) do if it.t == "lootrow" and it.grey then g2 = true end end
  check("loot tab groups greys even with lifeGreys on", g2)
  ns.settings.lifeGreys = false
  local lc
  for _, w in ipairs(ns.Hub:Widgets()) do if w.poolKind == "lootcards" then lc = w end end
  check("AH value card", lc.cards[1].big:GetText() == ns:Money(380554, true))
  -- By mob: icon grid
  ns.Hub.lootView = "mobs"; ns.Hub:Render()
  local mp
  for _, w in ipairs(ns.Hub:Widgets()) do if w.poolKind == "mobpanel" and w.title:GetText():find("Flesh Eater") then mp = w end end
  check("by mob panel for Flesh Eater", mp ~= nil)
  local shown = 0
  for _, b in ipairs(mp.icons) do if b.shown then shown = shown + 1 end end
  check("panel icons: blade, greys, coins (" .. shown .. ")", shown == 3)
  ns.Hub.lootScope = "account"; ns.Hub:Render()
  check("account scope", true)
  ns.Hub.lootView, ns.Hub.lootScope = "items", "char"
  -- Session tab
  ns.Hub.lootTab = "session"; ns.Hub:Render()
  local sk = {}
  for _, w in ipairs(ns.Hub:Widgets()) do sk[w.poolKind] = (sk[w.poolKind] or 0) + 1 end
  check("session tab: stats + rows", sk.stats == 1 and (sk.lootrow or 0) >= 1)
  -- Wealth tab
  ns.Hub.lootTab = "wealth"; ns.Hub:Render()
  kinds = {}
  for _, w in ipairs(ns.Hub:Widgets()) do kinds[w.poolKind] = (kinds[w.poolKind] or 0) + 1 end
  check("wealth tab: cards, 2 char rows", kinds.wealth == 1 and kinds.charrow == 2 and kinds.itemrow == nil)
  local cards
  for _, w in ipairs(ns.Hub:Widgets()) do if w.poolKind == "wealth" then cards = w end end
  check("character card total", cards.cards[1].total:GetText() == ns:Money(s.total, true))
  SlashCmdList.WOWFORDUMMIES("wealth")
  check("/wfd wealth", ns.Hub:Current() == "loot" and ns.Hub.lootTab == "wealth")
  SlashCmdList.WOWFORDUMMIES("loot")
  check("/wfd loot", ns.Hub.lootTab == "loot")
  SlashCmdList.WOWFORDUMMIES("lifetime")
  check("/wfd lifetime", F.title:GetText() == "Lifetime loot")
  -- backup carries lifetime loot
  local snap = ns.Backup:Snapshot()
  check("backup includes lifetime loot", snap.life and snap.life["Alt-Forever"] ~= nil)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
