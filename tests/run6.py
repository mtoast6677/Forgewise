import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(open('run4.py').read().split("L.execute('''")[1].split("''')")[0])
L.execute('''
QUEUE = {}
C_Timer = { After = function(d, fn) table.insert(QUEUE, fn) end }
function FLUSH() local q = QUEUE; QUEUE = {}; for _, f in ipairs(q) do f() end end
function IsShiftKeyDown() return SHIFT end
GameTooltip.HookScript = function(self, s, fn) self.cleared = fn end
GameTooltip.NumLines = function() return #GameTooltip.lines end
GameTooltip.IsShown = function() return true end
GameTooltip.Show = function() end
GameTooltip.AddDoubleLine = function(self, a, b) table.insert(GameTooltip.lines, a.."  ||  "..b) end
''')
ns = L.table()
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip"]:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
L.execute("""return function(ns)
  for _,fn in ipairs(ns.handlers.ADDON_LOADED) do fn('WoWForDummies') end
  for _,fn in ipairs(ns.handlers.PLAYER_ENTERING_WORLD) do fn() end
  FLUSH()
  for _, shift in ipairs({false, true}) do
    SHIFT = shift
    GameTooltip.lines = {'Purple Cloak (req 60)'}
    if GameTooltip.cleared then GameTooltip.cleared(GameTooltip) end
    GameTooltip.GetItem = function() return 'x', '|Hitem:2004|h[Purple Cloak]|h' end
    table.insert(GameTooltip.lines, 'Auction  ||  1g 50s')   -- Auctionator's post-call (registered first)
    TT_HOOK(GameTooltip)                                   -- ours, same frame
    local n1 = #GameTooltip.lines
    FLUSH()
    print('lines added synchronously, nothing deferred:', n1 == #GameTooltip.lines)
    print(shift and '--- with Shift' or '--- normal'); for _, l in ipairs(GameTooltip.lines) do print('  '..l) end
  end
end""")(ns)
