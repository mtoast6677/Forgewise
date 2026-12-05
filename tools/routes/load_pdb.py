# Read LibProfessionDB's WoW Forever data (MIT, (c) 2026 Pimptasty) into Python.
import lupa, glob, os, json
D = '/mnt/user-data/uploads/AddOns/ProfessionDB/Data/Forever'
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(r'''
CAP = { core = {}, names = {}, sources = {}, borrowed = {}, hidden = {}, acquire = {}, other = {} }
local lib = {}
function lib:IsGameVersion(v) return v == "Forever" end
function lib:LoadCore(skill, t) CAP.core[skill] = t end
function lib:LoadNames(skill, t) CAP.names[skill] = t end
function lib:LoadSources(t) for k, v in pairs(t) do local cur = CAP.sources[k] or {}; for kk, vv in pairs(v) do cur[kk] = vv end; CAP.sources[k] = cur end end
function lib:LoadBorrowed(field, from, ids) for _, id in ipairs(ids) do CAP.borrowed[id] = CAP.borrowed[id] or {}; CAP.borrowed[id][field] = from end end
function lib:LoadHiddenRecipes(t) for k, v in pairs(t) do CAP.hidden[k] = v end end
function lib:LoadAcquireMethods(t) for k, v in pairs(t) do CAP.acquire[k] = v end end
setmetatable(lib, { __index = function(t, k) return function(self, ...) CAP.other[k] = true end end })
LibStub = function() return lib end
GetLocale = function() return "enUS" end
''')
for f in sorted(glob.glob(D + '/_core/*.lua')) + sorted(glob.glob(D + '/enUS/*.lua')):
    L.execute(open(f).read())
CAP = L.globals().CAP
def py(t):
    if lupa.lua_type(t) == 'table':
        keys = list(t.keys())
        return {k: py(t[k]) for k in keys}
    return t
out = {k: py(CAP[k]) for k in ['core', 'names', 'sources', 'borrowed', 'hidden', 'acquire', 'other']}
json.dump(out, open('/home/claude/routes/pdb_forever.json', 'w'))
print({k: len(v) for k, v in out.items()}, list(out['other'].keys()))
