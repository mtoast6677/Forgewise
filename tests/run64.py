import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(open('run47.py').read().split("L.execute(r'''")[1].split("''')")[0])
L.execute('function UnitClass() return "Priest","PRIEST" end function GetSpecialization() return 3 end function GetSpecializationInfo() return 258,"Shadow","",0,"DAMAGER" end')
toc = open('/home/claude/WoWForDummies/Forgewise.toc').read().splitlines()
files = [l.strip()[:-4] for l in toc if l.strip().endswith('.lua')]
ns = L.table()
for f in files:
    L.execute("return function(src, ns, n) local fn = assert(load(src, n)); fn('WoWForDummies', ns) end")(open(f"/home/claude/WoWForDummies/{f}.lua").read(), ns, f)
print(L.execute(r"""return function(ns)
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local out = {}
  for _, cfg in ipairs({ {prev=nil}, {prev=false} }) do
    ns.settings.setupPreviews = cfg.prev
    for n = 1, 2 do
      local ok, e = pcall(function() ns.Setup:Open("specs") end)
      local F = _G.WoWForDummiesSetup
      out[#out+1] = ("prev=%s open%d ok=%s err=%s shown=%s"):format(tostring(cfg.prev), n, tostring(ok), tostring(e), tostring(F and F:IsShown()))
      if F then F:Hide() end
    end
  end
  return table.concat(out, "\n")
end""")(ns))
