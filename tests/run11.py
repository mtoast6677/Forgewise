import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute('''
QUEUE = {}
C_Timer = { After = function(d, fn) table.insert(QUEUE, fn) end }
function FLUSH() for _ = 1, 5 do local q = QUEUE; QUEUE = {}; for _, f in ipairs(q) do f() end end end
function FrameClass:IsObjectType(t) return t == "Button" end
function FrameClass:GetWidth() return 37 end
function FrameClass:GetHeight() return 37 end
function FrameClass:HookScript(s, fn) local h = rawget(self, "hooks") or {}; rawset(self, "hooks", h); h[s] = fn end
function FrameClass:SetPoint(...) local p = rawget(self, "points") or {}; rawset(self, "points", p); p[#p+1] = {...} end
function FrameClass:ClearAllPoints() rawset(self, "points", {}) end
function UnitClass() return "PRIEST", "PRIEST" end
function UnitLevel() return 60 end
function GetSpecializationInfo() return 258, "Shadow", "", 0, "DAMAGER" end
ITEMS[3020] = {"Robe of Power",3,60,55,"INVTYPE_CHEST",nil,0,100,2,4}
ITEMS[3021] = {"Old Robe",2,40,35,"INVTYPE_CHEST",nil,0,100,2,4}
local base = C_Item.GetItemStats
C_Item.GetItemStats = function(link)
  if link:find("item:3020") then return {ITEM_MOD_SPELL_POWER_SHORT=20, ITEM_MOD_INTELLECT_SHORT=10, ITEM_MOD_STAMINA_SHORT=8} end
  if link:find("item:3021") then return {ITEM_MOD_INTELLECT_SHORT=6, ITEM_MOD_STAMINA_SHORT=6} end
  return base(link) end
C_TooltipInfo.GetHyperlink = function() return {lines={}} end
C_TooltipInfo.GetItemByID = function() return {lines={{leftText="a"},{leftText="b"}}} end
function GetInventoryItemLink(_, s) if s==5 then return "|Hitem:3021|h[Old Robe]|h" end end
OWNER = CreateFrame()
GameTooltip.GetOwner = function() return OWNER end
GameTooltip.GetName = function() return "GameTooltip" end
GameTooltip.NumLines = function() return #GameTooltip.lines end
for i = 1, 30 do _G["GameTooltipTextLeft"..i] = CreateFrame(); rawset(_G["GameTooltipTextLeft"..i], "lineNo", i) end
''')
ns = L.table()
for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip"]:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
L.execute("""return function(ns)
  for _,fn in ipairs(ns.handlers.ADDON_LOADED) do fn('WoWForDummies') end
  for _,fn in ipairs(ns.handlers.PLAYER_ENTERING_WORLD) do fn() end
  FLUSH()
  local function hover(link)
    GameTooltip.lines = {}
    if GameTooltip.hooks then GameTooltip.hooks.OnTooltipCleared(GameTooltip) end
    GameTooltip.GetItem = function() return 'x', link end
    TT_HOOK(GameTooltip); FLUSH()
    print(link:match('%[(.-)%]'))
    -- which lines have a visible, pulsing bar?
    local lit = {}
    for _, f in ipairs(ALLFRAMES) do
      if rawget(f, 'pulse') and rawget(f, 'shown') and f.pulse:IsPlaying() and rawget(f, 'points') and f.points[1] then
        local rel = f.points[1][2]; if type(rel) == 'table' and rawget(rel, 'lineNo') then lit[rel.lineNo] = true end
      end
    end
    for i, l in ipairs(GameTooltip.lines) do if l:find('%S') then print((lit[i] and '  [LIT] ' or '        ') .. l) end end
    local tipGlow = false
    for _, g in pairs(rawget(GameTooltip,'fwGlows') or {}) do if g.pulse:IsPlaying() then tipGlow = true end end
    print('  whole-tooltip glow:', tipGlow)
  end
  hover('|Hitem:3020|h[Robe of Power]|h')
  hover('|Hitem:3021|h[Old Robe]|h')
end""")(ns)
