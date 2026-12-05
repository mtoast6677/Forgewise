import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute('''
QUEUE = {}
C_Timer = { After = function(d, fn) table.insert(QUEUE, fn) end }
function FLUSH() for _ = 1, 5 do local q = QUEUE; QUEUE = {}; for _, f in ipairs(q) do f() end end end
function hooksecurefunc(t, name, fn) if type(t)=="string" then return end local o = t[name]; t[name] = function(...) local r = {o(...)}; fn(...); return table.unpack(r) end end
function UnitFactionGroup() return "Alliance" end
function FrameClass:GetObjectType() return rawget(self, "otype") or "Frame" end
function FrameClass:GetRegions() return table.unpack(rawget(self, "regions") or {}) end
function FrameClass:GetChildren() return end
function FrameClass:GetText() return rawget(self, "text") end
function GetProfessions() return 1 end
function GetProfessionInfo(i) return "Tailoring", 1, 128, 150, 0, 0, 197 end
ITEMS[5001] = {"Azure Silk Hood",2,30,25,"INVTYPE_HEAD",nil,0,300,2,4}
ITEMS[5002] = {"Spider Silk Slippers",2,30,25,"INVTYPE_FEET",nil,0,300,2,4}
ITEMS[5003] = {"Lesser Wizard's Robe",2,30,25,"INVTYPE_ROBE",nil,0,300,2,4}
-- Recipe list rows in the profession window
RLROWS = {}
for _, rid in ipairs({601, 602, 603}) do local f = CreateFrame(); f.GetElementData = function() return {GetData=function() return {recipeInfo={recipeID=rid}} end} end; RLROWS[#RLROWS+1] = f end
ProfessionsFrame = CreateFrame(); ProfessionsFrame.shown = true
ProfessionsFrame.CraftingPage = { RecipeList = { ScrollBox = { ForEachFrame = function(self, fn) for _, f in ipairs(RLROWS) do fn(f) end end } } }
-- Trainer
SERVICES = { {"Lesser Wizard's Robe","available",800,132}, {"Azure Silk Hood","used",600,125}, {"Silk Headband","available",500,120} }
function GetNumTrainerServices() return #SERVICES end
function GetTrainerServiceInfo(i) return SERVICES[i][1], nil, SERVICES[i][2] end
function GetTrainerServiceCost(i) return SERVICES[i][3] end
function GetTrainerServiceSkillReq(i) return "Tailoring", SERVICES[i][4], true end
TBTNS = {}
for i, s in ipairs(SERVICES) do local b = CreateFrame(); local fs = CreateFrame(); rawset(fs,"otype","FontString"); rawset(fs,"text",s[1]); rawset(b,"regions",{fs}); b.GetElementData = function() return {} end; TBTNS[i] = b end
ClassTrainerFrame = CreateFrame(); ClassTrainerFrame.shown = true
ClassTrainerFrame.ScrollBox = { ForEachFrame = function(self, fn) for _, b in ipairs(TBTNS) do fn(b) end end }
''')
ns = L.table()
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip","FlightPaths"]:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
L.execute("""return function(ns)
  FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FLUSH()
  ns.char.professions.Tailoring = { name='Tailoring', skill=128, maxSkill=150, count=3, recipes = {
    [601] = { name="Azure Silk Hood", learned=true, difficulty=1, numSkillUps=1, output=5001, qMin=1, qMax=1, reagents={{id=1,qty=4}} },     -- 2000c mats
    [602] = { name="Spider Silk Slippers", learned=true, difficulty=0, numSkillUps=1, output=5002, qMin=1, qMax=1, reagents={{id=2,qty=3}} }, -- 300c mats (cheaper -> green)
    [603] = { name="Lesser Wizard's Robe", learned=false, difficulty=0, numSkillUps=1, output=5003, qMin=1, qMax=1, reagents={{id=1,qty=5}} },
  } }
  ns.currentProf = 'Tailoring'
  ns.Highlight:Update(true)
  local names = { [601]="Azure Silk Hood", [602]="Spider Silk Slippers", [603]="Lesser Wizard's Robe" }
  print('--- profession window (skill 128)')
  for i, f in ipairs(RLROWS) do
    local col = '-'
    for c, g in pairs(rawget(f, 'fwGlows') or {}) do if g.pulse:IsPlaying() then col = (c == ns.GLOW_GREEN and 'GREEN') or (c == ns.GLOW_PURPLE and 'PURPLE') or '?' end end
    print('  ' .. names[600+i], col)
  end
  print('--- picks panel: guide section')
  for _, e in ipairs(ns.Highlight.picks.guide) do
    print('  ', e.recipe.name, e.guide.from .. '-' .. e.guide.to, 'x' .. tostring(e.guide.crafts), e.isNext and '(next)' or '(current)', 'learned=' .. tostring(e.learned), 'mats=' .. tostring(e.cost))
  end
  local p = _G.WoWForDummiesPicks
  for i = 1, 2 do local r = p.rows.guide[i]; print('  row:', rawget(r.name,'text'), '|', rawget(r.tag,'text'), '|', rawget(r.detail,'text')) end
  print('--- trainer')
  FIRE('TRAINER_SHOW'); FLUSH()
  for i, b in ipairs(TBTNS) do
    local col = '-'
    for c, g in pairs(rawget(b, 'fwGlows') or {}) do if g.pulse:IsPlaying() then col = (c == ns.GLOW_GREEN and 'GREEN') or (c == ns.GLOW_PURPLE and 'PURPLE') or (c == ns.GLOW_GOLD and 'GOLD') or '?' end end
    print(string.format('  %-22s %-10s %s', SERVICES[i][1], SERVICES[i][2], col))
  end
  print('--- full list Skill Up tab')
  ns.UI:Show(); ns.UI:SetTab(2)
  for _, e in ipairs(ns.UI.view) do print('  ', e.recipe.name, ns.Guides:IsCurrent('Tailoring', e.recipe.name, 128) and '[guide]' or '') end
  SlashCmdList.WOWFORDUMMIES('guide tailoring')
end""")(ns)
