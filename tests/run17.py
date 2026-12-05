import lupa
STUB = r'''
QUEUE = {}
C_Timer = { After = function(d, fn) table.insert(QUEUE, fn) end }
function FLUSH() for _ = 1, 5 do local q = QUEUE; QUEUE = {}; for _, f in ipairs(q) do f() end end end
function hooksecurefunc(t, name, fn) if type(t)=="string" then return end local o = t[name]; t[name] = function(...) local r = {o(...)}; fn(...); return table.unpack(r) end end
function FrameClass:GetObjectType() return rawget(self, "otype") or "Frame" end
function FrameClass:GetRegions() return table.unpack(rawget(self, "regions") or {}) end
function FrameClass:GetChildren() return end
function FrameClass:GetText() return rawget(self, "text") end
function FrameClass:GetStringHeight() return 14 end
function GetProfessions() return 1 end
function GetProfessionInfo(i) return "Tailoring", 1, 170, 225, 0, 0, 197 end
function GetNumTrainerServices() return #SERVICES end
function GetTrainerServiceInfo(i) local s = SERVICES[i]; return s[1], s[4] end
function GetTrainerServiceCost(i) return SERVICES[i][5] end
function GetTrainerServiceSkillReq(i) return "Tailoring", SERVICES[i][2], SERVICES[i][3] end
'''
SCEN = r'''
return function(ns, leg, vest, extra)
  SERVICES = {
    {"Robe of Power", 155, true, "used", 900},
    {"Crimson Silk Pantaloons", 160, true, "available", 2700},
    {"Black Mageweave Leggings", 170, true, leg, 3600},
    {"Black Mageweave Vest", 170, true, vest, 3600},
    {"Black Mageweave Robe", 175, false, "unavailable", 3600},
    {"Crimson Silk Gloves", 175, false, "unavailable", 4500},
  }
  TBTNS = {}
  for i, s in ipairs(SERVICES) do local b = CreateFrame(); local fs = CreateFrame(); rawset(fs,"otype","FontString"); rawset(fs,"text",s[1]); rawset(b,"regions",{fs}); b.GetElementData = function() return {} end; TBTNS[i] = b end
  ClassTrainerFrame = CreateFrame(); ClassTrainerFrame.shown = true
  ClassTrainerFrame.ScrollBox = { ForEachFrame = function(self, fn) for _, b in ipairs(TBTNS) do fn(b) end end }
  FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FLUSH()
  ns.char.professions.Tailoring = { name='Tailoring', skill=170, maxSkill=225, recipes = { [1] = { name="Robe of Power", learned=true, difficulty=2, reagents={} } } }
  FIRE('TRAINER_SHOW'); FLUSH()
  if extra ~= "" then assert(load(extra))() ; FLUSH() end
  FIRE('TRAINER_UPDATE'); FLUSH()
  for i, b in ipairs(TBTNS) do
    local col = '-'
    for c, g in pairs(rawget(b, 'fwGlows') or {}) do if g.pulse:IsPlaying() then col = (c == ns.GLOW_GREEN and 'GREEN') or (c == ns.GLOW_PURPLE and 'PURPLE') or (c == ns.GLOW_GOLD and 'GOLD') or '?' end end
    print(string.format('  %-26s %-11s %s', SERVICES[i][1], SERVICES[i][4], col))
  end
  for _, f in ipairs(ALLFRAMES) do if rawget(f,'l1') then print('  bar 1:', rawget(f.l1,'text') or '') print('  bar 3:', rawget(f.l3,'text') or '') end end
end'''
def run(label, leg="available", vest="available", extra=""):
    L = lupa.LuaRuntime(unpack_returned_tuples=True)
    L.execute(open('stubs.lua').read()); L.execute(STUB)
    L.execute("ns_global = {}")
    ns = L.table()
    for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip","FlightPaths"]:
        L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
    L.execute("_NS = nil")
    L.globals()._NS = ns
    print("=====", label)
    L.execute(SCEN)(ns, leg, vest, extra.replace("NS", "_NS"))
run("before training")
run("after training both Black Mageweave recipes", "used", "used")
run("right-click skip on Leggings", extra="NS:Skip('Black Mageweave Leggings')")
run("green pick turned off", extra="SlashCmdList.WOWFORDUMMIES('ours')")
