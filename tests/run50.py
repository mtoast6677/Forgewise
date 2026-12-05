# Bundled-only drop rates (default), VMaNGOS merge, Wowhead link popup, your-rate tooltips
import lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.execute(open('stubs.lua').read())
L.execute(r'''
C_AddOns = { IsAddOnLoaded = function() return false end }
function FrameClass:HasFocus() return rawget(self, "focus") end
function FrameClass:SetFocus() rawset(self, "focus", true) end
function FrameClass:SetText(t) rawset(self, "text", t) end
function FrameClass:GetText() return rawget(self, "text") or "" end
SENT = {}
C_ChatInfo = { SendAddonMessage = function(p, t) table.insert(SENT, t) end, RegisterAddonMessagePrefix = function() end }
function IsInGuild() return true end
function IsInGroup() return false end
function IsInRaid() return false end
function GetInstanceInfo() return "", "none" end
function UnitName(u) if u == "player" then return "Chris" end end
function UnitExists(u) return u == "player" end
function UnitGUID() return nil end
function GetRealmName() return "Forever" end
function strsplit(sep, s) local t = {} for p in (s .. sep):gmatch('(.-)' .. sep:gsub('%p','%%%0')) do t[#t+1] = p end return table.unpack(t) end
function date() return "Dec 01, 2026" end
ALT = false
function IsAltKeyDown() return ALT end
function IsControlKeyDown() return false end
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
  local D, UI = ns.Drops, ns.DropsUI
  check("blending off by default", ns.settings.dropBlend == false and not D:Blending())
  check("data credits VMaNGOS", ns.DropData.source:find("VMaNGOS") ~= nil)
  -- fake heavy observations for Defias Pillager (589): linen at 100%
  ns.db.drops.own[589] = { k = 200, c = 0, i = { [2589] = 200, [99999] = 50 }, kills = 200, ttk = 2000, ttkN = 200 }
  local base
  local c = D:Classic(589)
  local res = D:Lookup(589)
  local linen
  for _, r in ipairs(res.rows) do if r.id == 2589 then linen = r end end
  check("bundled-only: linen rate is the database rate", linen and math.abs(linen.p - c.drops[2589].p) < 1e-9)
  check("bundled-only: source classic, no Forever-only rows", res.source == "classic" and (function() for _, r in ipairs(res.rows) do if r.id == 99999 then return false end end return true end)())
  check("kills and kill time still yours", res.kills == 200 and res.ttk == 10)
  -- who drops: no observation-only entries
  local w = D:WhoDrops(99999, 5)
  check("who-drops ignores observations", #w == 0)
  -- sharing silent
  SENT = {}; D:Flush()
  check("no sharing when not blending", #SENT == 0)
  -- opt in
  ns.settings.dropBlend = true
  res = D:Lookup(589)
  for _, r in ipairs(res.rows) do if r.id == 2589 then linen = r end end
  check("blend on: rate moves toward observations", linen.p > c.drops[2589].p and res.source ~= "classic")
  ns.settings.dropBlend = false
  -- a mob only VMaNGOS has
  local vm = D:Classic(1060) or D:Classic(482)
  check("VMaNGOS-only mob present (Marshal Dughan or similar)", ns.DropData.npc[482] ~= nil or ns.DropData.npc[1060] ~= nil)
  -- Wowhead popup
  UI:ShowLink("item", 9424)
  local LF = _G.WoWForDummiesLink
  check("wowhead item url", LF and LF.box:GetText() == "https://www.wowhead.com/forever/item=9424")
  check("popup focused", LF.box:HasFocus())
  UI:ShowLink("npc", 639)
  check("wowhead npc url + name", LF.box:GetText() == "https://www.wowhead.com/forever/npc=639" and LF.title:GetText():find("Edwin VanCleef") ~= nil)
  -- edits snap back
  LF.box:SetText("garbage"); LF.box:GetScript("OnTextChanged")(LF.box, true)
  check("link can't be edited", LF.box:GetText() == "https://www.wowhead.com/forever/npc=639")
  -- alt-click a drop row
  UI:Show(639, "Edwin VanCleef")
  local F = _G.WoWForDummiesDrops
  local row
  for i = 1, 13 do if F.rows[i].data and F.rows[i].data.id then row = F.rows[i]; break end end
  ALT = true; UI:RowClick(row, "LeftButton"); ALT = false
  check("alt-click row opens item link", LF.box:GetText() == "https://www.wowhead.com/forever/item=" .. row.data.id)
  -- WH button on the title bar
  F.wh:GetScript("OnClick")()
  check("WH button opens the mob", LF.box:GetText() == "https://www.wowhead.com/forever/npc=639")
  -- your rate vs database rate in the lifetime drill-in
  local t = ns.LootLog:Store()
  t.items[2589] = 30
  t.mobs[589] = { k = 100, copper = 0, items = { [2589] = 30 } }
  UI:OpenTab("life"); UI.lifeView = "mobs"; UI.lifeMob = 589; UI:Refresh()
  local r
  for i = 1, 13 do if F.rows[i].data and F.rows[i].data.id == 2589 then r = F.rows[i] end end
  GameTooltip.lines = {}
  UI:RowTooltip(r)
  local yours, db = false, false
  for _, l in ipairs(GameTooltip.lines) do
    if tostring(l):find("Your rate") and tostring(l):find("30 in 100") then yours = true end
    if tostring(l):find("Database rate") then db = true end
  end
  check("your rate shown", yours)
  check("database rate shown beside it", db)
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
