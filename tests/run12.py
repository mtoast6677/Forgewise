import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute('''
CALLS = { price = 0, stats = 0, tip = 0 }
local gp = Auctionator.API.v1.GetAuctionPriceByItemID
Auctionator.API.v1.GetAuctionPriceByItemID = function(...) CALLS.price = CALLS.price + 1; return gp(...) end
local gs = C_Item.GetItemStats
C_Item.GetItemStats = function(...) CALLS.stats = CALLS.stats + 1; return gs(...) end
local gh = C_TooltipInfo.GetHyperlink
C_TooltipInfo.GetHyperlink = function(...) CALLS.tip = CALLS.tip + 1; return gh(...) end
GameTooltip.GetName = function() return "GameTooltip" end
GameTooltip.NumLines = function() return #GameTooltip.lines end
GameTooltip.GetOwner = function() return nil end
''')
ns = L.table()
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip"]:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
L.execute("""return function(ns)
  for _,fn in ipairs(ns.handlers.ADDON_LOADED) do fn('WoWForDummies') end
  for _,fn in ipairs(ns.handlers.PLAYER_ENTERING_WORLD) do fn() end
  ns:ScanTradeSkill()
  local function snap() return CALLS.price, CALLS.stats, CALLS.tip end
  local p0, s0, t0 = snap()
  for i = 1, 20 do ns.Highlight:Update(true) end
  local p1, s1, t1 = snap()
  print(('20 picks recomputes: %d Auctionator lookups, %d stat reads, %d tooltip reads'):format(p1-p0, s1-s0, t1-t0))
  for i = 1, 50 do GameTooltip.lines = {}; GameTooltip.GetItem = function() return 'x', '|Hitem:103|h[Tower Shield]|h' end; TT_HOOK(GameTooltip) end
  local p2, s2, t2 = snap()
  print(('50 tooltip refreshes: %d Auctionator lookups, %d stat reads, %d tooltip reads'):format(p2-p1, s2-s1, t2-t1))
  -- Auctionator DB update -> caches cleared once
  ns:ResetPriceCache(); ns.Highlight:Update(true)
  local p3 = snap()
  print(('after a price update, one recompute: %d Auctionator lookups'):format(p3-p2))
  -- rescans: schematic read once
  local sc = 0; local gsch = C_TradeSkillUI.GetRecipeSchematic
  C_TradeSkillUI.GetRecipeSchematic = function(...) sc = sc + 1; return gsch(...) end
  for i = 1, 10 do ns:ScanTradeSkill() end
  print('10 rescans (e.g. while crafting): schematic reads =', sc)
  SlashCmdList.WOWFORDUMMIES('perf')
end""")(ns)
