# taint guard: addon code may only create its own globals
# 1.0.10: vendor glow, vendor toggles, spec picker
import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r"""function strsplit(sep, s) local t = {} for p in (s .. sep):gmatch('(.-)' .. sep:gsub('%p','%%%0')) do t[#t+1] = p end return table.unpack(t) end
CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
C_Map = C_Map or {}
C_Map.GetMapPosFromWorldPos = function(cont, v) return (cont == 0 and 1436 or 1413), CreateVector2D(0.523, 0.471) end
C_Map.GetMapInfo = function(id) return { name = id == 1436 and "Westfall" or "The Barrens" } end
C_Map.CanSetUserWaypointOnMap = function() return true end
PINS = {}
C_Map.SetUserWaypoint = function(p) table.insert(PINS, p) end
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m = m, x = x, y = y } end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end }
UnitPosition = function() return -10500, 1000, 0, 0 end
UnitFactionGroup = function() return "Alliance" end
UISpecialFrames = {}
POPUPS = {}
StaticPopupDialogs = StaticPopupDialogs or {}
StaticPopup_Show = function(which, a, b, c) table.insert(POPUPS, { which, a, b, c }); return {} end
YES, NO = "Yes", "No"
OpenWorldMap = function(m) OPENED = m end
InCombatLockdown = function() return false end
C_Item.GetItemIconByID = C_Item.GetItemIconByID or function() return 1 end
""")
L.execute(r'''
HOOKS = {}
function hooksecurefunc(a, b, c) if type(a) == 'string' then HOOKS[a] = b end end
MERCH = {}
function GetMerchantNumItems() return #MERCH end
function GetMerchantItemID(i) return MERCH[i] end
MERCHANT_ITEMS_PER_PAGE = 10
function MerchantFrame_Update() end
C_AddOns = { IsAddOnLoaded = function() return false end }
function FrameClass:HasFocus() return false end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
SENT = {}
C_ChatInfo = { SendAddonMessage = function(p, t, ch) if p == "WFDAH" then table.insert(SENT, { t = t, ch = ch }) end return 0 end,
  RegisterAddonMessagePrefix = function() end, InChatMessagingLockdown = function() return LOCK end }
Enum = Enum or {}; Enum.SendAddonMessageResult = { Success = 0, AddonMessageThrottle = 3 }
GUILD, INGROUP, INST, LOCK = true, true, false, false
function IsInGuild() return GUILD end
function IsInGroup() return INGROUP end
function IsInRaid() return false end
function IsInInstance() return INST end
function GetInstanceInfo() return "", "none" end
function UnitName(u) if u == "player" then return "Chris" end end
function UnitExists() return false end
function UnitFactionGroup() return "Alliance" end
function GetRealmName() return "Normal" end
GUILDIES = { Ana = true }
C_GuildInfo = { MemberExistsByName = function(n) return GUILDIES[(n:gsub("%-.*$", ""))] or false end }
function date() return "Dec 01, 2026" end
NOW = 1796000000
time = function() return NOW end
TICKS = {}
C_Timer.NewTicker = function(d, fn) local t = { fn = fn, Cancel = function(self) self.dead = true end }; table.insert(TICKS, t); return t end
function PUMP(n) for i = 1, n do for _, t in ipairs(TICKS) do if not t.dead then t.fn() end end end end
-- Auctionator stub
AH = { [2589] = { 150, 0 }, [2592] = { 400, 0 }, [10940] = { 900, 5 }, [774] = { 3000, 20 } }
Auctionator = { API = { v1 = {
  GetAuctionPriceByItemID = function(_, id) return AH[id] and AH[id][1] end,
  GetAuctionAgeByItemID = function(_, id) return AH[id] and AH[id][2] end,
  RegisterForDBUpdate = function(_, fn) DBCB = fn end } } }
''')
toc = open('/home/claude/WoWForDummies/Forgewise.toc').read().splitlines()
files = [l.strip()[:-4] for l in toc if l.strip().endswith('.lua')]
L.globals().SETUP_SRC = open('/home/claude/WoWForDummies/Setup.lua').read()
ns = L.table()
for f in files:
    L.execute("""WR = WR or {}
ENVP = ENVP or setmetatable({}, { __index = _G, __newindex = function(t, k, v)
  local info = debug.getinfo(2, 'Sl'); WR[k] = (info.short_src or '?') .. ':' .. (info.currentline or 0); rawset(_G, k, v) end })
return function(src, ns, n) local fn = assert(load(src, n, 't', ENVP)); fn('WoWForDummies', ns) end""")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local PR = {}
  ns.Print = function(self, ...) table.insert(PR, table.concat({...}, " ")) end
  local RV = ns.RecipeVendors
  -- defaults on
  for _, k in ipairs({ "vendorMapButton", "vendorChatInfo", "vendorAskDirections", "vendorRecipePicks", "merchantGlow" }) do
    check(k .. " on by default", ns.settings[k] == true)
  end
  -- toggles in the hub/setup option list
  local found = {}
  for _, w in ipairs({ "vendorMapButton", "vendorChatInfo", "vendorAskDirections", "vendorRecipePicks", "merchantGlow" }) do found[w] = false end
  SlashCmdList.WOWFORDUMMIES("")
  local okH = pcall(function() ns.Hub:Show("professions") end)
  local okS = pcall(function() ns.Setup:Open(); for i = 1, #ns.Setup.PAGES + 1 do ns.Setup:Go(i) end end)
  check("hub professions page + setup still build", okS)
  local seen = 0
  local srcS = SETUP_SRC
  for k in pairs(found) do if srcS:find('key = "' .. k .. '"', 1, true) then seen = seen + 1 end end
  check("all 5 options listed in settings", seen == 5)
  -- chat + ask toggles
  PR, POPUPS = {}, {}
  ns.settings.vendorChatInfo = false; ns.settings.vendorAskDirections = false
  RV:Show("Red Linen Bag")
  check("chat info + prompt can be turned off", #PR == 0 and #POPUPS == 0)
  ns.settings.vendorChatInfo = true; ns.settings.vendorAskDirections = true
  PR, POPUPS = {}, {}
  RV:Show("Red Linen Bag")
  check("and back on", #PR == 1 and #POPUPS == 1)
  -- vendor recipe picks toggle
  ns.settings.vendorRecipePicks = false
  local ok1, cost1 = ns:LearnInfo({ skill = 80 }, { name = "Red Linen Bag", learned = false })
  check("vendor price ignored when off", cost1 ~= 200)
  ns.settings.vendorRecipePicks = true
  local _, cost2 = ns:LearnInfo({ skill = 80 }, { name = "Red Linen Bag", learned = false })
  check("vendor price counted when on", cost2 == 200)
  check("cheap Has/Price", RV:Has("Red Linen Bag") and RV:Price("Red Linen Bag") == 200 and RV:NameForItem(5771) == "Red Linen Bag")
  -- Suggested(): unlearned picks only
  ns.char.professions = { Tailoring = { skill = 80, maxSkill = 150, recipes = {} } }
  local real = ns.GetSkillUps
  ns.GetSkillUps = function() return { { recipe = { name = "Red Linen Bag" }, learned = false }, { recipe = { name = "Linen Cloak" }, learned = true } } end
  local sug = RV:Suggested()
  check("suggested = unlearned picks", sug["Red Linen Bag"] and not sug["Linen Cloak"])
  -- merchant glow
  MerchantFrame = CreateFrame("Frame"); MerchantFrame.page = 1; MerchantFrame.selectedTab = 1; MerchantFrame:Show()
  for i = 1, 10 do _G["MerchantItem" .. i] = CreateFrame("Frame", nil, MerchantFrame); _G["MerchantItem" .. i]:Show() end
  MERCH = { 2320, 5771, 2321 }
  local glows = {}
  local sg, hg = ns.ShowGlow, ns.HideGlow
  ns.ShowGlow = function(self, f, c) glows[f] = c end
  ns.HideGlow = function(self, f) glows[f] = nil end
  PR = {}
  RV:OnMerchantShow()
  check("suggested recipe glows purple at the vendor", glows[MerchantItem2] == ns.GLOW_PURPLE and not glows[MerchantItem1] and not glows[MerchantItem3])
  check("chat names it", PR[1] and PR[1]:find("Red Linen Bag") ~= nil)
  MerchantFrame.page = 2
  HOOKS.MerchantFrame_Update()
  check("page 2: no glow", next(glows) == nil)
  MerchantFrame.page = 1; HOOKS.MerchantFrame_Update()
  check("back to page 1: glow", glows[MerchantItem2] ~= nil)
  MerchantFrame.selectedTab = 2; HOOKS.MerchantFrame_Update()
  check("buyback tab: no glow", next(glows) == nil)
  MerchantFrame.selectedTab = 1
  FIRE("MERCHANT_CLOSED")
  check("closing clears", next(glows) == nil)
  ns.settings.merchantGlow = false
  PR = {}
  RV:OnMerchantShow()
  check("glow can be turned off", next(glows) == nil and #PR == 0)
  ns.settings.merchantGlow = true
  MERCH = { 2320 }
  RV:OnMerchantShow()
  check("vendor with no suggested recipe: nothing", next(glows) == nil)
  ns.GetSkillUps = real
  ns.ShowGlow, ns.HideGlow = sg, hg
  -- every setup page fits (max 11 rows), vendor previews draw
  local maxRows = 0
  for _, p in ipairs(ns.Setup.PAGES) do if p.options and #p.options > maxRows then maxRows = #p.options end end
  check("every setup page fits without scrolling (max " .. maxRows .. " rows)", maxRows <= 11)
  local vi
  for i, p in ipairs(ns.Setup.PAGES) do if p.key == "vendors" then vi = i end end
  local okV, eV = pcall(function()
    ns.Setup:Open(); ns.Setup:Go(vi)
    local F = _G.WoWForDummiesSetup
    for _, r in ipairs(F.rows) do if r:IsShown() and r.preview then r.preview() end end
  end)
  check("Recipe vendors page + all 5 previews draw " .. tostring(eV or ""), okV and vi ~= nil)
  _G.WoWForDummiesSetup:Hide()
  -- spec picker from the Gear page, twice, after the full wizard was used
  for n = 1, 2 do
    local ok, e = pcall(function() ns.Setup:Open("specs") end)
    local F = _G.WoWForDummiesSetup
    local rows = 0
    for _, r in ipairs(F.rows) do if r.spec and r:IsShown() then rows = rows + 1 end end
    check(("pick my specs opens (try %d) %s"):format(n, tostring(e or "")), ok and F:IsShown() and rows > 0)
    F:Hide()
  end
  return table.concat(out, "\n")
end""")(ns)
print(res)
import re
bad=[(k,v) for k,v in L.globals().WR.items() if not re.match(r'^(WoWForDummies|Forgewise|SLASH_WOWFORDUMMIES|BINDING_(HEADER|NAME)_WOWFORDUMMIES)', k)]
for k,v in bad: print("FAIL addon wrote Blizzard global", k, v)
print("ok   no Blizzard globals overwritten" if not bad else "")
print("TAINT FAILS:", len(bad))
print("FAILS:", res.count("FAIL "))
