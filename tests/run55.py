# Settings sliders
import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
C_AddOns = { IsAddOnLoaded = function() return false end }
function FrameClass:HasFocus() return false end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
function FrameClass:SetValue(v) rawset(self, "val", v) end
function FrameClass:GetValue() return rawget(self, "val") end
C_ChatInfo = { SendAddonMessage = function() end, RegisterAddonMessagePrefix = function() end }
function IsInGuild() return false end
function IsInGroup() return false end
function IsInRaid() return false end
function GetInstanceInfo() return "", "none" end
function UnitName() return "Chris" end
function UnitExists() return false end
function date() return "Dec 01, 2026" end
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
  local Hub = ns.Hub
  local function slider(label)
    for _, w in ipairs(Hub:Widgets()) do if w.poolKind == "slider" and w.label:GetText() == label then return w end end
  end
  Hub:Open("general")
  local op = slider("Window opacity")
  check("opacity slider", op and op.value:GetText() == "96%")
  -- drag: live apply
  op.s:GetScript("OnMouseDown")(op.s)
  op.s:GetScript("OnValueChanged")(op.s, 0.7, true)
  check("drag applies live", math.abs(ns.settings.windowOpacity - 0.7) < 1e-9 and op.value:GetText() == "70%")
  check("page not redrawn mid-drag", slider("Window opacity") == op)
  op.s:GetScript("OnMouseUp")(op.s)
  -- scale: only on release
  local sc = slider("Scale")
  sc.s:GetScript("OnMouseDown")(sc.s)
  sc.s:GetScript("OnValueChanged")(sc.s, 1.2, true)
  check("scale waits for release", ns.settings.uiScale == 1 and sc.value:GetText() == "120%")
  sc.s:GetScript("OnMouseUp")(sc.s)
  check("scale applied on release", math.abs(ns.settings.uiScale - 1.2) < 1e-9)
  -- snaps to step and clamps
  sc = slider("Scale")
  sc.s:GetScript("OnValueChanged")(sc.s, 1.234, true); sc.s:GetScript("OnMouseUp")(sc.s)
  check("snaps to 5% steps", math.abs(ns.settings.uiScale - 1.25) < 1e-9)
  sc = slider("Scale")
  for i = 1, 10 do sc.plus:GetScript("OnClick")() end
  check("+ clamps at max", math.abs(ns.settings.uiScale - 1.4) < 1e-9)
  ns.settings.uiScale = 1; ns.Theme:Refresh()
  -- list slider: drop chance
  Hub:Open("drops")
  local dc = slider("Hide drops rarer than")
  check("drop chance slider shows 0.1%", dc and dc.value:GetText() == "0.1%")
  dc.minus:GetScript("OnClick")(); dc.minus:GetScript("OnClick")(); dc.minus:GetScript("OnClick")()
  check("steps down the list to Show all", ns.settings.dropMinChance == 0 and dc.value:GetText() == "Show all")
  dc.s:GetScript("OnValueChanged")(dc.s, 9, true)
  check("drag to the end = 5%", ns.settings.dropMinChance == 5)
  ns.settings.dropMinChance = 0.1
  -- days + levels
  Hub:Open("auction")
  check("price age slider", slider("Ignore prices older than").value:GetText() == "14 days")
  Hub:Open("gear")
  local lv = slider("Show upgrades for future levels")
  check("level lookahead Off", lv.value:GetText() == "Off")
  lv.plus:GetScript("OnClick")()
  check("+1 level (" .. tostring(ns.settings.levelLookahead) .. " / " .. lv.value:GetText() .. ")", ns.settings.levelLookahead == 1 and lv.value:GetText() == "+1 level")
  -- search finds sliders
  Hub:SetQuery("scale")
  check("search finds Scale slider", Hub:Current() and _G.WoWForDummiesHub.items[1] and _G.WoWForDummiesHub.items[1].t == "slider")
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
