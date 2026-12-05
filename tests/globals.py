import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
C_AddOns = { IsAddOnLoaded = function() return false end }
function FrameClass:HasFocus() return false end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
C_ChatInfo = { SendAddonMessage = function() end, RegisterAddonMessagePrefix = function() end }
function IsInGuild() return false end
function IsInGroup() return false end
function IsInRaid() return false end
function GetInstanceInfo() return "", "none" end
function UnitName() return "Chris" end
function UnitExists() return false end
BEFORE = {}
for k in pairs(_G) do BEFORE[k] = true end
''')
toc = open('/home/claude/WoWForDummies/WoWForDummies.toc').read().splitlines()
files = [l.strip()[:-4] for l in toc if l.strip().endswith('.lua')]
ns = L.table()
for f in files:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
print(L.execute(r"""return function(ns)
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do pcall(fn, ...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  pcall(function() ns.Setup:Open() end)
  pcall(function() ns.Hub:Open() end)
  local out = {}
  for k in pairs(_G) do if not BEFORE[k] then out[#out+1] = tostring(k) end end
  table.sort(out)
  return table.concat(out, "\n")
end""")(ns))
