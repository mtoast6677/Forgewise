import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute('''
function hooksecurefunc(t, name, fn) if type(t)=="string" then return end local orig = t[name]; t[name] = function(...) local r = {orig(...)}; fn(...); return table.unpack(r) end end
function GetTime() return os.clock() end
SOUNDKIT = {}; function PlaySound() end
function date(f, t) return "10:30" end
-- gear: name, quality, ilvl, req, equipLoc, _, _, sell, bind, classID
ITEMS[2001] = {"Green Gloves (req 22)",2,27,22,"INVTYPE_HAND",nil,0,300,2,4}
ITEMS[2002] = {"Green Sword (req 22)",2,27,22,"INVTYPE_WEAPON",nil,0,300,2,2}
ITEMS[2003] = {"Blue Ring (req 58)",3,63,58,"INVTYPE_FINGER",nil,0,2000,2,4}
ITEMS[2004] = {"Purple Cloak (req 60)",4,70,60,"INVTYPE_CLOAK",nil,0,9000,2,4}
ITEMS[2005] = {"Green Shirt",2,20,15,"INVTYPE_BODY",nil,0,10,2,4}
ITEMS[11083] = {"Soul Dust",1,1,0,"",nil,0,0,nil,7}
ITEMS[11082] = {"Greater Astral Essence",1,1,0,"",nil,0,0,nil,7}
ITEMS[11084] = {"Large Glimmering Shard",1,1,0,"",nil,0,0,nil,7}
ITEMS[14344] = {"Large Brilliant Shard",1,1,0,"",nil,0,0,nil,7}
ITEMS[20725] = {"Nexus Crystal",1,1,0,"",nil,0,0,nil,7}
PRICES[11083]=2000; PRICES[11082]=6000; PRICES[11084]=8000; PRICES[14344]=60000; PRICES[20725]=150000
-- professions: Enchanting 140
function GetProfessions() return 1, nil end
function GetProfessionInfo(i) return "Enchanting", 1, 140, 225, 0, 0, 333 end
-- AH
BROWSE = {
  {itemKey={itemID=2001,itemLevel=27}, minPrice=1500, totalQuantity=2},
  {itemKey={itemID=2002,itemLevel=27}, minPrice=9000, totalQuantity=1},
  {itemKey={itemID=2003,itemLevel=63}, minPrice=40000, totalQuantity=1},
  {itemKey={itemID=2004,itemLevel=70}, minPrice=100000, totalQuantity=1},
  {itemKey={itemID=2005,itemLevel=20}, minPrice=1, totalQuantity=1},
}
local calls = 0
C_AuctionHouse = {
  SendBrowseQuery = function(q) LASTQUERY = q; FIRE("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") end,
  GetBrowseResults = function() return BROWSE end,
  HasFullBrowseResults = function() calls = calls + 1; return calls > 1 end,
  RequestMoreBrowseResults = function() FIRE("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") end,
}
AuctionHouseFrame = CreateFrame(); AuctionHouseFrame.Tabs = { CreateFrame(), CreateFrame(), CreateFrame() }
AuctionHouseFrame.GetFrameLevel = function() return 1 end
AuctionHouseFrame.SetDisplayMode = function(self, m) LASTMODE = m end
AuctionHouseFrame.SelectBrowseResult = function(self, r) SELECTED = r.itemKey.itemID end
AuctionHouseFrameDisplayMode = { Buy = {"x"} }
function PanelTemplates_SetNumTabs(f, n) NUMTABS = n end
function PanelTemplates_SetTab(f, id) CURTAB = id end
-- loot
function SpellIsTargeting() return true end
C_Container = { GetContainerItemLink = function(b, s) return "|Hitem:2001|h[x]|h" end, UseContainerItem = function() end }
function GetNumLootItems() return 1 end
function GetLootSlotLink(i) return "|Hitem:11083|h[Soul Dust]|h" end
function GetLootSlotInfo(i) return 1, "Soul Dust", 2 end
''')
ns = L.table()
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant"]:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
L.execute("""return function(ns)
  FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED', 'WoWForDummies')
  FIRE('AUCTION_HOUSE_SHOW')
  local DE = ns.Disenchant
  print('tab added:', ns.Disenchant.tabButton ~= nil, 'numtabs', NUMTABS)
  ns.Disenchant.tabButton:GetScript('OnClick')(ns.Disenchant.tabButton)
  print('tab click -> mode', LASTMODE and LASTMODE[1], 'curtab', CURTAB, 'panel shown', DE.panel:IsShown())
  print('skill', DE:EnchantingSkill())
  DE:Scan()
  print('query filters n', #LASTQUERY.filters, 'class filters', #LASTQUERY.itemClassFilters, 'scanning', DE.scanning)
  table.sort(DE.results, function(a,b) return a.profit > b.profit end)
  for _, e in ipairs(DE.results) do print(string.format('%-24s buy=%6d ev=%9.1f profit=%9.1f', e.info.name, e.price, e.value, e.profit)) end
  print('status:', DE.panel.status.text)
  print('panel skill line:', DE.panel.skill.text)
  -- open listing
  DE:Open(DE.results[1]); print('selected', SELECTED)
  -- observe a disenchant: 2x soul dust from req-22 green gloves
  C_Container.UseContainerItem(0, 1)
  FIRE('UNIT_SPELLCAST_SUCCEEDED', 'player', 'guid', 13262)
  FIRE('LOOT_READY')
  for k, v in pairs(ns.db.deObs) do print('obs', k, v.n, v.mats[11083]) end
  local ev = DE:Evaluate(2001); print('gloves EV after 1 obs', ev)
  -- skill gate
  ns.settings.deSkillGate = true
  DE:Rebuild(BROWSE); print('with classic gate (skill 140):', #DE.results, 'results')
end""")(ns)
