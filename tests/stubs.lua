-- Minimal WoW API stubs
local function noop() end
local Frame = {}
FrameClass = Frame
Frame.__index = function(t,k) if Frame[k] then return Frame[k] end if type(k)=="string" and k:match("^%u") and not k:match("^Forgewise") and not k:match("^WoWForDummies") then return noop end end
function Frame:RegisterEvent(e) rawset(self,"ev",true) end
function Frame:SetScript(k, fn) local s = rawget(self,"scripts") or {}; rawset(self,"scripts",s); s[k]=fn end
function Frame:GetScript(k) local s=rawget(self,"scripts"); return s and s[k] end
function Frame:CreateTexture() return setmetatable({}, Frame) end
function Frame:CreateFontString() return setmetatable({}, Frame) end
function Frame:GetThumbTexture() return setmetatable({}, Frame) end
function Frame:GetMinMaxValues() return 0, self.max or 0 end
function Frame:SetMinMaxValues(a,b) self.max=b end
function Frame:GetHeight() return 400 end
function Frame:GetWidth() return 760 end
function Frame:IsShown() return rawget(self,"shown") end
function Frame:Show() self.shown=true; local sc=rawget(self,"scripts"); local s=sc and sc.OnShow; if s then s(self) end end
function Frame:Hide() self.shown=false end
function Frame:SetText(t) self.text=t end
function Frame:GetText() return rawget(self,"text") or "" end
function Frame:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
ALLFRAMES = {}
function CreateFrame(t, name) local f = setmetatable({}, Frame); table.insert(ALLFRAMES, f); if name then _G[name]=f end; return f end
UIParent = CreateFrame()
UISpecialFrames = {}
tinsert = table.insert
wipe = function(t) for k in pairs(t) do t[k]=nil end return t end
STANDARD_TEXT_FONT = "x"
ITEM_MIN_LEVEL = "Requires Level %d"
GameTooltip = CreateFrame()
time = os.time
geterrorhandler = function() return function(e) print("LUA ERROR:", e) end end
C_Timer = { After = function(d, fn) fn() end }
function UnitClass() return "Warrior", "WARRIOR" end
function UnitLevel() return 30 end
function IsModifiedClick() return false end

ITEMS = {
  [1] = {"Copper Bar",1,1,0,"",nil,0,10,nil,7},
  [2] = {"Linen Cloth",1,1,0,"",nil,0,5,nil,7},
  [100] = {"Copper Chain Vest",2,10,8,"INVTYPE_CHEST",nil,0,50,2,4},
  [101] = {"Heavy Mace",2,30,28,"INVTYPE_2HWEAPON",nil,0,300,2,2},
  [102] = {"Soulbound Thing",2,30,28,"INVTYPE_FINGER",nil,0,700,1,4},
  [103] = {"Tower Shield",2,30,28,"INVTYPE_SHIELD",nil,0,300,2,4},
  [500] = {"Plans: Heavy Mace",1,30,0,"",nil,0,100,nil,9},
  [900] = {"Old Axe",2,20,18,"INVTYPE_2HWEAPON",nil,0,100,2,2},
  [901] = {"Old Helm",2,20,18,"INVTYPE_HEAD",nil,0,100,2,4},
}
C_Item = {
  GetItemInfo = function(id) if type(id)=="string" then id = tonumber(id:match("item:(%d+)")) end local i = ITEMS[id]; if not i then return nil end
     return i[1], "|Hitem:"..id.."|h["..i[1].."]|h", i[2], i[3], i[4], nil, nil, nil, i[5], 134400, i[8], i[10], 0, i[9] end,
  RequestLoadItemDataByID = noop,
  GetItemCount = function(id) return id==1 and 12 or 0 end,
  GetItemStats = function(link)
     if link:find("item:101") then return {ITEM_MOD_STRENGTH_SHORT=20, ITEM_MOD_DAMAGE_PER_SECOND_SHORT=25} end
     if link:find("item:102") then return {ITEM_MOD_STRENGTH_SHORT=5} end
     if link:find("item:100") then return {ITEM_MOD_STRENGTH_SHORT=1} end
     if link:find("item:900") then return {ITEM_MOD_STRENGTH_SHORT=10, ITEM_MOD_DAMAGE_PER_SECOND_SHORT=15} end
     if link:find("item:103") then return {ITEM_MOD_STAMINA_SHORT=15, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT=8, RESISTANCE0_NAME=1200, ITEM_MOD_BLOCK_VALUE_SHORT=20} end
     if link:find("item:901") then return {ITEM_MOD_STAMINA_SHORT=5} end
     return {} end,
  GetItemInfoInstant = function(id) if type(id)=="string" then id = tonumber(id:match("item:(%d+)")) end local i = ITEMS[id]; if not i then return nil end return id, nil, nil, i[5], 1, i[10], 0 end,
  GetItemIconByID = function() return 1 end,
  GetItemNameByID = function(id) return ITEMS[id] and ITEMS[id][1] end,
}
function GetInventoryItemLink(_, slot) if slot==16 then return "|Hitem:900|h[Old Axe]|h" end if slot==1 then return "|Hitem:901|h[Old Helm]|h" end end
C_TooltipInfo = {
  GetItemByID = function(id) if id==500 then return {lines={{leftText="Requires Blacksmithing (75)", leftColor={r=1,g=1,b=1}}}} end return { lines = { {leftText="Requires Level 28", leftColor={r=1,g=0.1,b=0.1}} } } end,
  GetHyperlink = function(link) if link:find("item:102") then return {lines={{leftText="Equip: Improves your chance to hit by 1%."}}} end return {lines={}} end,
}
AUCTIONATOR_PRICE_DATABASE = { ["Realm"] = { ["500"] = {}, ["1"] = {}, ["g:123"] = {} } }
CR_HIT_MELEE = 6
function GetCombatRatingBonusForCombatRatingValue(cr, v) return v/10 end
function GetSpecialization() return 3 end
function GetSpecializationInfo() return 73, "Protection", "", 0, "TANK" end
TooltipDataProcessor = { AddTooltipPostCall = function(t, fn) TT_HOOK = fn end }
Enum = { TooltipDataType = { Item = 0 }, ItemClass = { Recipe = 9 } }
function InCombatLockdown() return false end
GameTooltip.GetItem = function() return "Tower Shield", "|Hitem:103|h[Tower Shield]|h" end
GameTooltip.lines = {}
GameTooltip.AddLine = function(self, t) table.insert(GameTooltip.lines, t) end
GameTooltip.AddDoubleLine = function(self, a, b) table.insert(GameTooltip.lines, a.."  ||  "..b) end
-- Professions frame with a recipe list
local rowFrames = {}
for _, rid in ipairs({10,11,12}) do local f = CreateFrame(); f.GetElementData = function() return {GetData=function() return {recipeInfo={recipeID=rid}} end} end; rowFrames[#rowFrames+1]=f end
ProfessionsFrame = CreateFrame(); ProfessionsFrame.shown = true
ProfessionsFrame.CraftingPage = { RecipeList = { ScrollBox = { ForEachFrame = function(self, fn) for _,f in ipairs(rowFrames) do fn(f) end end } } }
ROWFRAMES = rowFrames

PRICES = { [1]=500, [2]=100, [100]=9000, [101]=50000, [102]=99999, [500]=1500 }
Auctionator = { API = { v1 = {
  GetAuctionPriceByItemID = function(c, id) return PRICES[id] end,
  GetAuctionAgeByItemID = function() return 1 end,
  RegisterForDBUpdate = noop,
}}}

RECIPES = {
  [10] = { name="Copper Chain Vest", learned=true, relativeDifficulty=1, numSkillUps=1, out=100, reag={{1,3}} },
  [11] = { name="Heavy Mace", learned=false, relativeDifficulty=0, numSkillUps=1, out=101, reag={{1,10},{2,4}}, src="|cffffd100Trainer:|r Blacksmith" },
  [12] = { name="Soulbound Thing", learned=true, relativeDifficulty=3, numSkillUps=1, out=102, reag={{1,1}} },
  [13] = { name="Mystery Drop", learned=false, relativeDifficulty=0, out=100, reag={{1,1}}, src="Drop: Some boss" },
}
C_TradeSkillUI = {
  IsTradeSkillReady = function() return true end,
  GetChildProfessionInfo = function() return { professionID=164, professionName="Blacksmithing", skillLevel=90, maxSkillLevel=150 } end,
  GetAllRecipeIDs = function() local t={} for k in pairs(RECIPES) do t[#t+1]=k end table.sort(t) return t end,
  GetRecipeInfo = function(id) local r=RECIPES[id]; return {name=r.name, learned=r.learned, relativeDifficulty=r.relativeDifficulty, numSkillUps=r.numSkillUps, icon=1} end,
  GetRecipeSchematic = function(id) local r=RECIPES[id]; local slots={}
     for _,g in ipairs(r.reag) do slots[#slots+1]={required=true, quantityRequired=g[2], reagents={{itemID=g[1]}}} end
     return {outputItemID=r.out, quantityMin=1, quantityMax=1, reagentSlotSchematics=slots} end,
  GetRecipeSourceText = function(id) return RECIPES[id].src end,
}
SlashCmdList = {}
function Frame:CreateAnimationGroup() local g = setmetatable({}, Frame); g.playing=false; return g end
function Frame:CreateAnimation() return setmetatable({}, Frame) end
function Frame:Play() rawset(self, "playing", true) end
function Frame:Stop() rawset(self, "playing", false) end
function Frame:IsPlaying() return rawget(self, "playing") end
function Frame:GetLeft() return rawget(self,"left") or 100 end
function Frame:GetRight() return rawget(self,"right") or 600 end
function Frame:GetTop() return rawget(self,"top") or 700 end
function Frame:GetFrameLevel() return 5 end
function Frame:SetPoint(...) rawset(self, "lastPoint", {...}) end
CreateColor = function(r,g,b,a) return {r=r,g=g,b=b,a=a} end
function debugprofilestop() return os.clock() * 1000 end
function GetTime() return os.clock() end
function UnitFactionGroup() return "Alliance" end

-- tests behave like an existing install unless they clear this (fresh installs get the 1.0.65 recommended setup)
if ForgewiseDB == nil then ForgewiseDB = { settings = { testExisting = true } } end
