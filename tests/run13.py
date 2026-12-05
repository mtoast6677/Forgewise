import lupa
def run(layout):
    L = lupa.LuaRuntime(unpack_returned_tuples=True)
    L.execute(open('stubs.lua').read())
    L.execute('''
    QUEUE = {}
    C_Timer = { After = function(d, fn) table.insert(QUEUE, fn) end }
    function FLUSH() for _ = 1, 5 do local q = QUEUE; QUEUE = {}; for _, f in ipairs(q) do f() end end end
    function hooksecurefunc(t, name, fn) if type(t)=="string" then return end local o = t[name]; t[name] = function(...) local r = {o(...)}; fn(...); return table.unpack(r) end end
    function FrameClass:GetObjectType() return rawget(self, "otype") or "Frame" end
    function FrameClass:GetRegions() return table.unpack(rawget(self, "regions") or {}) end
    function FrameClass:GetChildren() return end
    function FrameClass:GetID() return rawget(self, "id") or 0 end
    function FrameClass:GetName() return rawget(self, "fname") end
    function GetProfessions() return 1, 2 end
    function GetProfessionInfo(i) if i == 1 then return "Tailoring", 1, 140, 150, 0, 0, 197 end return "Enchanting", 1, 185, 225, 0, 0, 333 end
    -- Tailoring cache: only known recipes (unlearned ones not exposed by the client)
    -- Trainer list
    SERVICES = {
      {"Bolt of Silk Cloth","available",1000,125},
      {"Azure Silk Pants","available",1500,140},
      {"Green Linen Shirt","used",50,40},
      {"Small Silk Pack","available",1200,135},
      {"Bolt of Woolen Cloth","used",200,75},
      {"Silk Headband","available",900,120},
      {"Mageweave Bag","unavailable",5000,160},
    }
    function GetNumTrainerServices() return #SERVICES end
    function GetTrainerServiceInfo(i) return SERVICES[i][1], nil, SERVICES[i][2] end
    function GetTrainerServiceCost(i) return SERVICES[i][3] end
    function GetTrainerServiceSkillReq(i) return "Tailoring", SERVICES[i][4], true end
    BTNS = {}
    local function fontString(t) local fs = CreateFrame(); rawset(fs, "otype", "FontString"); rawset(fs, "text", t); return fs end
    ClassTrainerFrame = CreateFrame(); ClassTrainerFrame.shown = true
    ''')
    if layout == "scrollbox":
        L.execute('''
        for i, s in ipairs(SERVICES) do
          local b = CreateFrame(); rawset(b, "regions", { (function() local fs = CreateFrame(); rawset(fs,"otype","FontString"); rawset(fs,"text","|cffffffff"..s[1].."|r"); return fs end)() })
          b.GetElementData = function() return { someOtherField = true } end   -- no index exposed
          BTNS[i] = b
        end
        ClassTrainerFrame.ScrollBox = { ForEachFrame = function(self, fn) for _, b in ipairs(BTNS) do fn(b) end end }
        ''')
    else:
        L.execute('''
        for i, s in ipairs(SERVICES) do
          local b = CreateFrame(); rawset(b, "id", i); rawset(b, "fname", "ClassTrainerSkill"..i)
          _G["ClassTrainerSkill"..i] = b; BTNS[i] = b
        end
        ''')
    ns = L.table()
    for f in ["Core","Theme","Integrations","Pricing","RecipeMarket","Scanner","Analysis","Guides","Gear","Glow","UI","Highlight","Trainer","Disenchant","Tooltip"]:
        L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
    print("=====", layout)
    L.execute("""return function(ns)
      FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
      FIRE('ADDON_LOADED','WoWForDummies')
      ns.char.professions.Tailoring = { name='Tailoring', skill=140, maxSkill=150, recipes = {
        [1] = { name='Green Linen Shirt', learned=true, difficulty=3, output=900, reagents={{id=2,qty=3}} },
        [2] = { name='Spider Silk Slippers', learned=true, difficulty=2, output=901, reagents={{id=4305,qty=4}} },   -- 4305 = Bolt of Silk Cloth
      } }
      FIRE('TRAINER_SHOW'); FLUSH()
      for i, b in ipairs(BTNS) do
        local col = '-'
        for c, g in pairs(rawget(b, 'fwGlows') or {}) do if g.pulse:IsPlaying() then col = (c == ns.GLOW_GREEN) and 'GREEN' or ((c == ns.GLOW_GOLD) and 'GOLD' or 'other') end end
        print(string.format('  %-22s %-11s req %3d   %s', SERVICES[i][1], SERVICES[i][2], SERVICES[i][4], col))
      end
      SlashCmdList.WOWFORDUMMIES('trainer')
    end""")(ns)
run("scrollbox"); run("classic")
