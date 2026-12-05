import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute('''
QUEUE = {}
C_Timer = { After = function(d, fn) table.insert(QUEUE, fn) end }
function FLUSH() for _ = 1, 5 do local q = QUEUE; QUEUE = {}; for _, f in ipairs(q) do f() end end end
function FrameClass:GetStringHeight() return 14 end
ITEMS[7001] = {"Black Mageweave Vest",2,40,35,"INVTYPE_CHEST",nil,0,300,2,4}
ITEMS[7002] = {"Green Silk Pack",1,40,0,"INVTYPE_BAG",nil,0,300,2,1}
RLROWS = {}
for _, rid in ipairs({702, 800}) do local f = CreateFrame(); f.GetElementData = function() return {GetData=function() return {recipeInfo={recipeID=rid}} end} end; RLROWS[#RLROWS+1] = f end
ProfessionsFrame = CreateFrame(); ProfessionsFrame.shown = true
ProfessionsFrame.CraftingPage = { RecipeList = { ScrollBox = { ForEachFrame = function(self, fn) for _, f in ipairs(RLROWS) do fn(f) end end } } }
''')
ns = L.table()
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip","FlightPaths"]:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
L.execute("""return function(ns)
  for _,fn in ipairs(ns.handlers.ADDON_LOADED) do fn('WoWForDummies') end
  ns.char.professions.Tailoring = { name='Tailoring', skill=175, maxSkill=225, count=3, recipes = {
    [701] = { name="Black Mageweave Vest", learned=false, difficulty=0, numSkillUps=1, output=7001, qMin=1, qMax=1, reagents={{id=1,qty=2}} },  -- unlearned duplicate
    [702] = { name="Black Mageweave Vest", learned=true,  difficulty=0, numSkillUps=1, output=7001, qMin=1, qMax=1, reagents={{id=1,qty=2}} },  -- the one in your list
    [800] = { name="Green Silk Pack",      learned=true,  difficulty=0, numSkillUps=1, output=7002, qMin=1, qMax=1, reagents={{id=2,qty=1}} },  -- cheaper -> green
  } }
  ns.currentProf = 'Tailoring'
  ns.Highlight:Update(true)
  local names = { [702] = "Black Mageweave Vest (learned)", [800] = "Green Silk Pack" }
  for i, f in ipairs(RLROWS) do
    local col = '-'
    for c, g in pairs(rawget(f, 'fwGlows') or {}) do if g.pulse:IsPlaying() then col = (c == ns.GLOW_GREEN and 'GREEN') or (c == ns.GLOW_PURPLE and 'PURPLE') or '?' end end
    print('  ' .. names[({702,800})[i]], col)
  end
  local g = ns.Highlight.picks.guide[1]
  print('  panel guide row learned =', g.learned, '| tag =', '[' .. (rawget(_G.WoWForDummiesPicks.rows.guide[1].tag, 'text') or '') .. ']')
  SlashCmdList.WOWFORDUMMIES('why')
end""")(ns)
