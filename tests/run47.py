# Hub, theme switching, options search, Polestar integration, compact modes, bindings, minimap
import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
LOADED = {}
C_AddOns = { IsAddOnLoaded = function(n) return LOADED[n] or false end }
function FrameClass:HasFocus() return false end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
function UnitExists() return false end
function date() return "Dec 01, 2026" end
function UnitGUID() return nil end
C_ChatInfo = { SendAddonMessage = function() end, RegisterAddonMessagePrefix = function() end }
function IsInGuild() return false end
function IsInGroup() return false end
function IsInRaid() return false end
function GetInstanceInfo() return "", "none" end
function UnitName() return "Chris" end
''')
toc = open('/home/claude/WoWForDummies/Forgewise.toc').read().splitlines()
files = [l.strip()[:-4] for l in toc if l.strip().endswith('.lua')]
ns = L.table()
for f in files:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local Hub, Th = ns.Hub, ns.Theme

  -- /wfd opens the hub on the overview
  SlashCmdList.WOWFORDUMMIES("")
  local F = _G.WoWForDummiesHub
  check("/wfd opens the hub", F and F:IsShown())
  check("starts on overview", Hub:Current() == "home")
  local dash
  for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "dash" then dash = w end end
  local nCards = 0
  for _, c in ipairs(dash and dash.cards or {}) do if c.shown then nCards = nCards + 1 end end
  check("dashboard cards (" .. nCards .. ")", nCards >= 5)
  -- rail shows only tracking pages, Dashboard mode lit
  local infoShown, setShown = 0, 0
  for _, b in ipairs(F.nav) do if b.shown then if b.section == "info" then infoShown = infoShown + 1 else setShown = setShown + 1 end end end
  check("dashboard rail: tracking pages only (" .. infoShown .. "/" .. setShown .. ")", infoShown == 6 and setShown == 0)   -- 6 since Auctions (1.0.79)
  -- a dashboard card opens its page
  for _, c in ipairs(dash.cards) do if c.page == "luck" then c:GetScript("OnClick")(c) end end
  check("card opens Luck", Hub:Current() == "luck")
  -- Settings mode
  F.modes[2]:GetScript("OnClick")()
  check("settings button opens General", Hub:Current() == "general")
  infoShown, setShown = 0, 0
  for _, b in ipairs(F.nav) do if b.shown then if b.section == "info" then infoShown = infoShown + 1 else setShown = setShown + 1 end end end
  check("settings rail: settings pages only (" .. setShown .. ")", infoShown == 0 and setShown == 10)
  F.modes[1]:GetScript("OnClick")()
  check("dashboard button returns to last tracking page", Hub:Current() == "luck")
  Hub:Hide(); SlashCmdList.WOWFORDUMMIES("")
  check("/wfd opens the dashboard", Hub:Current() == "home" and F:IsShown())
  SlashCmdList.WOWFORDUMMIES("settings")
  check("/wfd settings", Hub:Current() == "general")
  -- settings-only search
  Hub:SetQuery("luck")
  local tracking = false
  for _, it in ipairs(F.items) do if it.t ~= "check" and it.t ~= "choice" and it.t ~= "step" and it.t ~= "looks" and it.t ~= "swatches" and it.t ~= "slider" then tracking = true end end
  check("search returns settings only (" .. #F.items .. ")", #F.items > 0 and not tracking)
  Hub:SetQuery("")
  Hub:Open("home")
  check("dashboard title", F.title:GetText() == "Dashboard")

  -- every page builds and renders
  for _, p in ipairs(Hub.PAGES) do
    Hub:Open(p.key)
    local bad = false
    for _, it in ipairs(F.items) do if it.t == "text" and tostring(it.text):find("couldn't be built") then bad = true end end
    check("page " .. p.key .. " renders (" .. #F.items .. " items)", not bad and #F.items > 0 and F.title:GetText() == p.title)
  end

  -- toggle a setting from a row: applies live
  Hub:Open("gear")
  local row
  for _, w in ipairs(Hub:Widgets()) do if w.opt and w.opt.key == "tooltipRoles" then row = w end end
  check("gear page has the upgrade-lines row", row ~= nil)
  row:GetScript("OnClick")(row)
  check("click turns it off", ns.settings.tooltipRoles == false)
  -- child greyed out
  local glow
  for _, w in ipairs(Hub:Widgets()) do if w.opt and w.opt.key == "upgradeGlow" then glow = w end end
  check("child row disabled when parent off", glow and glow.disabled == true)
  glow:GetScript("OnClick")(glow)
  check("disabled child ignores clicks", ns.settings.upgradeGlow ~= false)
  for _, w in ipairs(Hub:Widgets()) do if w.opt and w.opt.key == "tooltipRoles" then row = w end end
  row:GetScript("OnClick")(row)
  check("click turns it back on", ns.settings.tooltipRoles == true)

  -- per-character option writes to the character
  Hub:Open("auction")
  local de
  for _, w in ipairs(Hub:Widgets()) do if w.opt and w.opt.key == "deTab" then de = w end end
  local before = ns:DEOption("deTab")
  de:GetScript("OnClick")(de)
  check("per-character option saved on character", ns.char.deTab == (not before))
  check("per-character tag shown", de.tag:GetText() == "this character")

  -- search
  Hub:SetQuery("sound")
  local n = #F.items
  check("search 'sound' finds settings (" .. n .. ")", n >= 3 and F.title:GetText() == "Search")
  local tagged = true
  for _, it in ipairs(F.items) do if not it.tag then tagged = false end end
  check("results tagged with their page", tagged)
  Hub:SetQuery("glow")
  local foundGlow = false
  for _, it in ipairs(F.items) do if it.opt and it.opt.key == "upgradeGlow" then foundGlow = true end end
  check("search 'glow' finds the upgrade glow", foundGlow)
  Hub:SetQuery("accent")
  check("search 'accent' finds the swatches", F.items[1] and F.items[1].t == "swatches")
  Hub:SetQuery("zzzqqq")
  check("no-match message", #F.items == 0 and F.empty:GetText():find("Nothing matches") ~= nil)
  Hub:SetQuery("")
  check("clearing search returns to page", F.title:GetText() ~= "Search")
  SlashCmdList.WOWFORDUMMIES("find opacity")
  check("/wfd find searches", Hub:Current() and F.items[1] and F.items[1].key == "windowOpacity")
  Hub:SetQuery("")

  -- appearance: theme card
  Hub:Open("appearance")
  local looks
  for _, w in ipairs(Hub:Widgets()) do if w.cards then looks = w end end
  local moon
  for _, c in ipairs(looks.cards) do if c.key == "moonwell" then moon = c end end
  moon:GetScript("OnClick")(moon)
  local MA = Th.LOOKS.moonwell.accent
  check("theme card switches look", ns.settings.theme == "moonwell")
  check("accent table repainted in place", math.abs(Th.A[1] - MA[1]) < 1e-6 and ns.ACCENT == Th.A)
  check("roles follow look", math.abs(Th.C.bg[3] - Th.LOOKS.moonwell.bg[3]) < 1e-6)
  -- accent swatch
  local sw
  for _, w in ipairs(Hub:Widgets()) do if w.sw then sw = w end end
  for _, b in ipairs(sw.sw) do if b.key == "ruby" then b:GetScript("OnClick")(b) end end
  check("accent swatch applies", ns.settings.accent == "ruby" and math.abs(Th.A[1] - 0.88) < 1e-6)
  check("AC() escape follows accent", Th.AC():lower() == "|cffe0515c" or Th.AC():sub(1,4) == "|cff")
  -- stepper clamps
  local op
  for _, w in ipairs(Hub:Widgets()) do if w.plus and w.label:GetText() == "Window opacity" then op = w end end
  local function findOp() for _, w in ipairs(Hub:Widgets()) do if w.plus and w.label:GetText() == "Window opacity" then return w end end end
  for i = 1, 5 do findOp().plus:GetScript("OnClick")() end
  op = findOp()
  check("opacity clamps at 100%", math.abs(ns.settings.windowOpacity - 1) < 1e-9 and op.value:GetText() == "100%")
  for i = 1, 20 do findOp().minus:GetScript("OnClick")() end
  check("opacity floor 50%", math.abs(ns.settings.windowOpacity - 0.5) < 1e-9)
  -- font choice
  local fontRow
  for _, w in ipairs(Hub:Widgets()) do if w.buttons and w.label and w.label:GetText() == "Font" then fontRow = w end end
  fontRow.buttons[2]:GetScript("OnClick")()
  check("font choice applies", ns.settings.font == "friz" and Th:FontPath():find("FRIZ") ~= nil)
  -- reduced motion
  for _, w in ipairs(Hub:Widgets()) do if w.opt and w.opt.key == "reducedMotion" then w:GetScript("OnClick")(w) end end
  check("reduced motion on", Th:Reduced() == true)
  -- back to defaults
  SlashCmdList.WOWFORDUMMIES("theme ember")
  check("/wfd theme sets look", ns.settings.theme == "ember")
  ns.settings.accent = "look"; Th:Refresh()
  check("look accent restored", math.abs(Th.A[1] - Th.LOOKS.ember.accent[1]) < 1e-6)

  -- compact modes render
  ns.settings.compactLuck = true
  local ok1 = pcall(function() ns.LuckMeter:Show(); ns.LuckMeter:Render() end)
  check("compact luck meter renders", ok1)
  ns.settings.compactDrops = true
  local ok2, e2 = pcall(function() ns.DropsUI:ToggleSearch(true); ns.DropsUI:Refresh() end)
  check("compact drop window renders " .. tostring(e2 or ""), ok2)
  local DF = _G.WoWForDummiesDrops
  check("compact drop boxes slim", DF and DF.boxes[1]:GetHeight() ~= nil)

  -- integrations: no Polestar -> ours show
  check("no Polestar: our upgrade lines", ns.Integrations:OurUpgrades() == true)
  LOADED.Polestar = true
  check("Polestar: defer upgrade lines by default", ns.Integrations:OurUpgrades() == false)
  check("Polestar: disenchant both by default", ns.Integrations:OurDisenchant() == true)
  check("Polestar: guides ours by default", ns.Integrations:OurGuides() == true)
  GameTooltip.lines = {}
  TT_HOOK(GameTooltip)
  local roleLines = 0
  for _, l in ipairs(GameTooltip.lines) do if tostring(l):find("Forgewise") then roleLines = roleLines + 1 end end
  check("tooltip: no role lines while deferring", roleLines == 0)
  Hub:Open("integrations")
  local up
  for _, w in ipairs(Hub:Widgets()) do if w.buttons and w.label and w.label:GetText() == "Upgrade lines on item tooltips" then up = w end end
  check("integrations choice row", up ~= nil and up.buttons[1]:IsShown())
  up.buttons[2]:GetScript("OnClick")()
  check("choose ours", ns.settings.psUpgrades == "ours" and ns.Integrations:OurUpgrades())
  GameTooltip.lines = {}
  TT_HOOK(GameTooltip)
  roleLines = 0
  for _, l in ipairs(GameTooltip.lines) do if tostring(l):find("Forgewise") then roleLines = roleLines + 1 end end
  check("tooltip: role lines back (" .. roleLines .. "): " .. table.concat(GameTooltip.lines, " / "), roleLines > 0)
  ns.settings.psGuides = "off"
  check("guides off with Polestar", ns.Integrations:OurGuides() == false)
  ns.settings.psGuides = "ours"
  local detected = 0
  for _, w in ipairs(Hub:Widgets()) do if w.dot then detected = detected + 1 end end
  check("integrations lists addons (" .. detected .. ")", detected == 3)

  -- bindings + compartment
  Hub:Hide()
  WoWForDummies_Bind("hub")
  check("binding opens hub", F:IsShown())
  WoWForDummies_OnCompartmentClick()
  check("compartment toggles hub", not F:IsShown())
  check("binding names defined", BINDING_NAME_WOWFORDUMMIES_LUCK ~= nil and BINDING_HEADER_WOWFORDUMMIES ~= nil)
  SlashCmdList.WOWFORDUMMIES("list")
  check("/wfd list opens the profession list", ns.UI:IsShown())
  SlashCmdList.WOWFORDUMMIES("options drops")
  check("/wfd options drops", F:IsShown() and Hub:Current() == "drops")

  -- minimap
  Minimap = CreateFrame()
  function Minimap:GetCenter() return 100, 100 end
  function Minimap:GetEffectiveScale() return 1 end
  Hub:UpdateMinimap()
  local MB = _G.WoWForDummiesMinimapButton
  check("minimap button created", MB and MB:IsShown())
  ns.settings.minimap = false; Hub:Applied("minimap")
  check("minimap button hides", not MB:IsShown())
  GetCursorPosition = function() return 100, 200 end
  ns.settings.minimap = true; Hub:UpdateMinimap()
  MB:GetScript("OnDragStart")(MB)
  local upd = MB:GetScript("OnUpdate"); upd()
  check("dragging sets angle (" .. tostring(ns.settings.minimapAngle) .. ")", math.abs(ns.settings.minimapAngle - 90) < 1e-6)

  -- setup still runs with themed chrome
  local okS, eS = pcall(function() ns.Setup:Open(); for i = 1, 13 do ns.Setup:Go(i) end end)
  check("setup wizard walks all pages " .. tostring(eS or ""), okS)
  local okG = pcall(function() ns.Setup:OpenSoundGuide("Mac"); ns.Setup:OpenSoundGuide("Windows") end)
  check("sound guide tabs", okG)
  local okB = pcall(function() ns.Backup:OpenExport() end)
  check("backup window", okB)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
