# Picks panel: Next / Profit / Upgrades tabs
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
  local H = ns.Highlight
  ns.currentProf = "Blacksmithing"; ns.settings.showPanel = true
  local function e(id, name, extra) local t = { recipeID = id, recipe = { name = name }, learned = true, perPoint = 300, chance = 1, profit = 5000, margin = 0.3, roles = {} }
    for k, v in pairs(extra or {}) do t[k] = v end return t end
  H.picks = { guide = { e(1, "Copper Chain Vest", { guide = { index = 2, total = 9, from = 75, to = 90, src = "K", crafts = 15 } }) },
              skill = { e(2, "Rough Sharpening Stone"), e(3, "Copper Bracers") },
              profit = { e(4, "Heavy Mace"), e(5, "Tower Shield"), e(6, "A"), e(7, "B") }, gear = {} }
  local P = _G.WoWForDummiesPicks
  H:RenderPanel(); P = _G.WoWForDummiesPicks
  local function shown(kind) local n = 0; for _, r in ipairs(P.rows[kind]) do if r.entry then n = n + 1 end end return n end
  check("default tab is Next", (ns.settings.picksTab or "next") == "next" and P.tabs[1].key == "next")
  check("Next: one guide row + one Addon pick row", shown("guide") == 1 and shown("skill") == 1 and shown("profit") == 0)
  -- guide off: only the Addon pick
  ns.settings.guides = false; H:RenderPanel()
  check("guide off: only Addon pick", shown("guide") == 0 and shown("skill") == 1)
  ns.settings.guides = true; ns.settings.ourPicks = false; H:RenderPanel()
  check("Addon pick off: only guide", shown("guide") == 1 and shown("skill") == 0)
  ns.settings.guides = false; H:RenderPanel()
  check("both off: explains how to turn on", P.empty:GetText():find("both off") ~= nil)
  ns.settings.guides = true; ns.settings.ourPicks = true
  -- agree: same recipe -> one row
  H.picks.skill[1] = e(1, "Copper Chain Vest"); H:RenderPanel()
  check("guide and pick agree: merged", shown("guide") == 1 and shown("skill") == 0 and P.sections.guide:GetText():find("agree") ~= nil)
  -- Profit tab: top 3
  P.tabs[2]:GetScript("OnClick")()
  check("Profit tab: top 3 only", ns.settings.picksTab == "profit" and shown("profit") == 3 and shown("guide") == 0)
  check("tab shows count", P.tabs[2].t:GetText():find("3") ~= nil)
  -- Upgrades tab empty
  P.tabs[3]:GetScript("OnClick")()
  check("Upgrades tab: empty message", P.empty:GetText():find("upgrade") ~= nil)
  -- remembered
  check("tab remembered", ns.settings.picksTab == "gear")
  P.tabs[1]:GetScript("OnClick")()
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
