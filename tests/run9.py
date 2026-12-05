import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute('''
QUEUE = {}
C_Timer = { After = function(d, fn) table.insert(QUEUE, fn) end }
function FLUSH() for _ = 1, 5 do local q = QUEUE; QUEUE = {}; for _, f in ipairs(q) do f() end end end
function hooksecurefunc(t, name, fn) if type(t)=="string" then return end local o = t[name]; t[name] = function(...) local r = {o(...)}; fn(...); return table.unpack(r) end end
function FrameClass:IsObjectType(t) return t == "Button" end
function FrameClass:GetWidth() return 37 end
function FrameClass:GetHeight() return 37 end
function FrameClass:HookScript(s, fn) local h = rawget(self, "hooks") or {}; rawset(self, "hooks", h); h[s] = fn end
function FrameClass:GetStringWidth() return 120 end
-- equipment: 1H + buckler (so shields/2H compare cleanly)
ITEMS[902] = {"Short Sword",2,20,18,"INVTYPE_WEAPON",nil,0,100,2,2}
ITEMS[904] = {"Buckler",2,20,18,"INVTYPE_SHIELD",nil,0,100,2,4}
local base = C_Item.GetItemStats
C_Item.GetItemStats = function(link)
  if link:find("item:902") then return {ITEM_MOD_STRENGTH_SHORT=4, ITEM_MOD_DAMAGE_PER_SECOND_SHORT=12} end
  if link:find("item:904") then return {ITEM_MOD_STAMINA_SHORT=6, RESISTANCE0_NAME=900, ITEM_MOD_STRENGTH_SHORT=5} end
  return base(link) end
function GetInventoryItemLink(_, s) if s==16 then return "|Hitem:902|h[Short Sword]|h" end if s==17 then return "|Hitem:904|h[Buckler]|h" end end
C_TooltipInfo.GetItemByID = function() return {lines={{leftText="a"},{leftText="b"}}} end
-- trainer
SERVICES = { {"Heavy Mace","available",2500}, {"Copper Chain Vest","used",100}, {"Tower Shield","unavailable",900} }
function GetNumTrainerServices() return #SERVICES end
function GetTrainerServiceInfo(i) return SERVICES[i][1], nil, SERVICES[i][2] end
function GetTrainerServiceCost(i) return SERVICES[i][3] end
function GetTrainerServiceSkillReq(i) return "Blacksmithing", 75, true end
TBUTTONS = {}
for i = 1, 3 do local b = CreateFrame(); b.GetElementData = function() return { skillIndex = i } end; TBUTTONS[i] = b end
ClassTrainerFrame = CreateFrame(); ClassTrainerFrame.shown = true
ClassTrainerFrame.ScrollBox = { ForEachFrame = function(self, fn) for _, b in ipairs(TBUTTONS) do fn(b) end end }
OWNER = CreateFrame()
GameTooltip.GetOwner = function() return OWNER end
''')
ns = L.table()
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip"]:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
L.execute("""return function(ns)
  FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD'); FLUSH()
  ns:ScanTradeSkill(); FLUSH()
  -- TRAINER
  FIRE('TRAINER_SHOW'); FLUSH()
  print('trainer rec:', ns.Trainer.rec and ns.Trainer.rec.recipe.name, 'index', ns.Trainer.recIndex, 'why', ns.Trainer.why)
  for i, b in ipairs(TBUTTONS) do
    local on = false
    for _, g in pairs(rawget(b, 'fwGlows') or {}) do if g.pulse:IsPlaying() then on = true end end
    print('  trainer row', i, SERVICES[i][1], on and 'GLOW' or '-')
  end
  -- TOOLTIP: hover shield (tank upgrade for Protection warrior = active spec)
  local function hover(link)
    GameTooltip.lines = {}
    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.GetItem = function() return 'x', link end
    TT_HOOK(GameTooltip)
    FLUSH()
    local badge
    for _, f in ipairs(ALLFRAMES) do if rawget(f,'text') and type(rawget(f,'text'))=='table' and rawget(rawget(f,'text'),'text') and rawget(rawget(f,'text'),'text'):find('UPGRADE') then badge = f end end
    local tipGlow, ownerGlow = false, false
    for _, g in pairs(rawget(GameTooltip,'fwGlows') or {}) do if g.pulse:IsPlaying() then tipGlow = true end end
    for _, g in pairs(rawget(OWNER,'fwGlows') or {}) do if g.pulse:IsPlaying() then ownerGlow = true end end
    print(link:match('%[(.-)%]'), '| badge:', badge and rawget(badge,'shown') and rawget(rawget(badge,'text'),'text') or '-', '| tooltip glow:', tipGlow, '| slot glow:', ownerGlow)
  end
  hover('|Hitem:103|h[Tower Shield]|h')
  hover('|Hitem:101|h[Heavy Mace]|h')
  hover('|Hitem:902|h[Short Sword]|h')   -- equipped item: not an upgrade
end""")(ns)
