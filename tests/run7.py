import lupa
def run(cls, spec, label):
    L = lupa.LuaRuntime(unpack_returned_tuples=True)
    L.execute(open('stubs.lua').read())
    L.execute(f'''
    function UnitClass() return "{cls}", "{cls}" end
    function UnitLevel() return 60 end
    function GetSpecialization() return {1 if spec else 0} end
    function GetSpecializationInfo() return 1, "{spec or ''}", "", 0, "DAMAGER" end
    ITEMS[3001] = {{"Ring of Frost",2,60,55,"INVTYPE_FINGER",nil,0,100,2,4}}
    ITEMS[3002] = {{"Ring of Shadow",2,60,55,"INVTYPE_FINGER",nil,0,100,2,4}}
    ITEMS[3003] = {{"Ring of Sorcery",2,60,55,"INVTYPE_FINGER",nil,0,100,2,4}}
    ITEMS[3010] = {{"Old Ring",2,40,35,"INVTYPE_FINGER",nil,0,100,2,4}}
    ITEMS[3011] = {{"Old Ring 2",2,40,35,"INVTYPE_FINGER",nil,0,100,2,4}}
    local base = C_Item.GetItemStats
    C_Item.GetItemStats = function(link)
      if link:find("item:3001") then return {{ITEM_MOD_STAMINA_SHORT=4}} end
      if link:find("item:3002") then return {{ITEM_MOD_STAMINA_SHORT=4}} end
      if link:find("item:3003") then return {{ITEM_MOD_STAMINA_SHORT=4, ITEM_MOD_SPELL_DAMAGE_DONE_SHORT=9}} end
      if link:find("item:301") then return {{ITEM_MOD_INTELLECT_SHORT=6, ITEM_MOD_STAMINA_SHORT=4}} end
      return base(link) end
    C_TooltipInfo.GetHyperlink = function(link)
      if link:find("item:3001") then return {{lines={{{{leftText="Equip: Increases damage done by Frost spells and effects by up to 13."}}}}}} end
      if link:find("item:3002") then return {{lines={{{{leftText="+13 Shadow Spell Damage"}}}}}} end
      return {{lines={{}}}} end
    C_TooltipInfo.GetItemByID = function() return {{lines={{{{leftText="x"}},{{leftText="y"}}}}}} end
    function GetInventoryItemLink(_, s) if s==11 then return "|Hitem:3010|h[Old Ring]|h" end if s==12 then return "|Hitem:3011|h[Old Ring 2]|h" end end
    GameTooltip.AddDoubleLine = function(self, a, b) table.insert(GameTooltip.lines, a.."  ||  "..b) end
    ''')
    ns = L.table()
    for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip"]:
        L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
    print(f"===== {label}")
    L.execute("""return function(ns)
      for _,fn in ipairs(ns.handlers.ADDON_LOADED) do fn('WoWForDummies') end
      for _, item in ipairs({'|Hitem:3001|h[Ring of Frost]|h', '|Hitem:3002|h[Ring of Shadow]|h', '|Hitem:3003|h[Ring of Sorcery]|h'}) do
        GameTooltip.lines = {}
        ns.Gear:AddLines(GameTooltip, item)
        print(item:match('%[(.-)%]')); for _,l in ipairs(GameTooltip.lines) do if l:find('%S') then print('   ', l) end end
      end
      SlashCmdList.WOWFORDUMMIES('stats')
    end""")(ns)
run("PRIEST", "Shadow", "Shadow Priest")
run("MAGE", "Frost", "Frost Mage")
run("MAGE", None, "Mage, spec unreadable, no school gear")
