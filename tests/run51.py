# Hide the game's quest tracker when Polestar is loaded
import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
LOADED = { Polestar = true }
C_AddOns = { IsAddOnLoaded = function(n) return LOADED[n] or false end }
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
COMBAT = false
function InCombatLockdown() return COMBAT end
ObjectiveTrackerFrame = CreateFrame()
ObjectiveTrackerFrame.shown = true
ObjectiveTrackerFrame.updates = 0
function ObjectiveTrackerFrame:Update() self.updates = self.updates + 1; self:Show() end
function ObjectiveTrackerFrame:HookScript(k, fn) local old = self:GetScript(k); self:SetScript(k, function(...) if old then old(...) end fn(...) end) end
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
  local T, I = ObjectiveTrackerFrame, ns.Integrations
  check("default on", ns.settings.psHideTracker == true)
  check("hidden with Polestar", not T:IsShown() and I:TrackerHidden())
  T:Show()
  check("re-hidden when the game shows it", not T:IsShown())
  -- turn off from the hub
  ns.Hub:Open("integrations")
  local row
  for _, w in ipairs(ns.Hub:Widgets()) do if w.opt and w.opt.key == "psHideTracker" then row = w end end
  check("setting on Integrations page", row ~= nil)
  row:GetScript("OnClick")(row)
  check("off: tracker handed back", ns.settings.psHideTracker == false and T:IsShown() and T.updates >= 1)
  T:Hide(); T:Show()
  check("off: stays visible", T:IsShown())
  for _, w in ipairs(ns.Hub:Widgets()) do if w.opt and w.opt.key == "psHideTracker" then row = w end end
  row:GetScript("OnClick")(row)
  check("on again: hidden", not T:IsShown())
  -- protected + in combat: waits
  ns.settings.psHideTracker = false; I:ApplyTracker()
  T.IsProtected = function() return true end
  COMBAT = true; ns.settings.psHideTracker = true; I:ApplyTracker()
  check("in combat on a protected tracker: waits", T:IsShown())
  COMBAT = false; FIRE("PLAYER_REGEN_ENABLED")
  check("after combat: hidden", not T:IsShown())
  T.IsProtected = nil
  -- no Polestar: never touched
  LOADED.Polestar = false; I:ApplyTracker()
  check("without Polestar: shown", T:IsShown())
  -- searchable
  ns.Hub:SetQuery("quest tracker")
  check("settings search finds it", ns.Hub:Current() and _G.WoWForDummiesHub.items[1] and _G.WoWForDummiesHub.items[1].opt.key == "psHideTracker")
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
