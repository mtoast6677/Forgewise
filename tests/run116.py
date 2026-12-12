# 1.0.82: /fw rolls - small window with items being rolled for and who needed; off by default, stays up once shown
import lupa, sys
src = open('run65.py').read()
head = src.split('res = L.execute')[0]
g = {}
exec(head, g)
L, ns = g['L'], g['ns']
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local RW = ns.RollWatch
  local T = 100
  GetTime = function() return T end
  check("off by default", RW:Enabled() == false and _G.ForgewiseRollWatch == nil)
  FrameClass.SetShown = FrameClass.SetShown or function(self, v) if v then self:Show() else self:Hide() end end
  local oldSize = FrameClass.SetSize
  FrameClass.SetSize = function(self, x, y) rawset(self, "w", x); rawset(self, "h", y); if oldSize then return oldSize(self, x, y) end end
  SlashCmdList.WOWFORDUMMIES("rolls")
  local F = _G.ForgewiseRollWatch
  check("/fw rolls shows it", RW:Enabled() and F and F:IsShown())
  check("remembered (stays up after reload)", ns.settings.rollWindow == true)
  check("small (" .. tostring(rawget(F, "w")) .. " wide)", (rawget(F, "w") or 999) <= 240)
  check("empty text", F.empty:IsShown())
  -- an item comes up for rolls
  local SWORD = "|cff0070dd|Hitem:13041::|h[Guardian Blade]|h|r"
  GetLootRollItemLink = function(id) return id == 7 and SWORD or nil end
  FIRE("START_LOOT_ROLL", 7, 60000)
  check("item listed with 60s timer", F.rows[1]:IsShown() and tostring(F.rows[1].status.text):find("60s"))
  -- choices from chat
  FIRE("CHAT_MSG_LOOT", "Ella Brightwood has selected Need for: " .. SWORD)
  FIRE("CHAT_MSG_LOOT", "Tomas Reed has selected Greed for: " .. SWORD)
  FIRE("CHAT_MSG_LOOT", "You passed on: " .. SWORD)
  local line = tostring(F.rows[1].line.text)
  check("Need names shown (" .. line .. ")", line:find("Need: Ella Brightwood") ~= nil)
  check("greed and pass counted", line:find("Greed 1") and line:find("Pass 1"))
  T = T + 20
  RW:Update()
  check("timer counts down", tostring(F.rows[1].status.text):find("40s") ~= nil)
  FIRE("CHAT_MSG_LOOT", "Need Roll - 87 for " .. SWORD .. " by Ella Brightwood")
  check("roll number shown", tostring(F.rows[1].line.text):find("Ella Brightwood 87") ~= nil)
  FIRE("CHAT_MSG_LOOT", "Ella Brightwood won: " .. SWORD)
  check("winner shown", tostring(F.rows[1].status.text):find("Ella Brightwood") ~= nil)
  -- a second item: nobody needs it
  local CLOTH = "|cff1eff00|Hitem:10215::|h[Grimy Gloves]|h|r"
  GetLootRollItemLink = function(id) return id == 8 and CLOTH or nil end
  FIRE("START_LOOT_ROLL", 8, 60000)
  FIRE("CHAT_MSG_LOOT", "Tomas Reed has selected Greed for: " .. CLOTH)
  check("newest on top", F.rows[1].d.link == CLOTH and F.rows[2].d.link == SWORD)
  check("no need shown", tostring(F.rows[1].line.text):find("No need") ~= nil)
  FIRE("CHAT_MSG_LOOT", "Everyone passed on: " .. CLOTH)
  check("everyone passed", tostring(F.rows[1].status.text):find("Everyone passed") ~= nil)
  -- loot history (modern client): rolls for a drop
  local HELM = "|cffa335ee|Hitem:16921::|h[Halo of Transcendence]|h|r"
  Enum = Enum or {}
  Enum.EncounterLootDropRollState = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }
  C_LootHistory = {
    GetLootHistoryTime = function() return 5000 end,
    GetSortedInfoForDrop = function() return { itemHyperlink = HELM, startTime = 0, duration = 60000,
      rollInfos = { { playerName = "Ella Brightwood", state = 0, roll = 55 }, { playerName = "Tomas Reed", state = 4 }, { isSelf = true, playerName = "Me", state = 5 } } } end,
  }
  FIRE("LOOT_HISTORY_UPDATE_DROP", 1, 2)
  check("history item listed", F.rows[1].d.link == HELM)
  check("history time left 55s", tostring(F.rows[1].status.text):find("55s") ~= nil)
  local hl = tostring(F.rows[1].line.text)
  check("history need + pass (" .. hl .. ")", hl:find("Need: Ella Brightwood 55") and hl:find("Pass 1") and not hl:find("Greed"))
  -- tooltip lists everyone
  -- 1.0.84: no tooltip on hover, right-click shows it
  check("no hover tooltip", F.rows[1]:GetScript("OnEnter") == nil)
  local shownTip = 0
  local oldShow = GameTooltip.Show
  GameTooltip.Show = function() shownTip = shownTip + 1 end
  F.rows[1]:GetScript("OnMouseUp")(F.rows[1], "LeftButton")
  check("left-click: no tooltip", shownTip == 0)
  F.rows[1]:GetScript("OnMouseUp")(F.rows[1], "RightButton")
  GameTooltip.Show = oldShow
  check("right-click: tooltip", shownTip == 1)
  -- shows at most 5, finished ones drop off after 5 minutes
  for i = 1, 6 do
    GetLootRollItemLink = function() return "|cffffffff|Hitem:" .. (2000 + i) .. "::|h[Thing " .. i .. "]|h|r" end
    FIRE("START_LOOT_ROLL", 100 + i, 30000)
  end
  local shown = 0
  for i = 1, RW.MAX do if F.rows[i]:IsShown() then shown = shown + 1 end end
  check("at most 5 rows", shown == 5 and RW.MAX == 5)
  T = T + 400
  RW:Update()
  local left = 0
  for _, d in ipairs(RW.live) do if d.link == SWORD then left = left + 1 end end
  check("old finished rolls cleared", left == 0)
  -- close keeps it closed; /fw rolls again brings it back
  RW:SetShown(false)
  check("closed", not F:IsShown() and ns.settings.rollWindow == false)
  SlashCmdList.WOWFORDUMMIES("rolls")
  check("back", F:IsShown())
  -- minimap menu entry
  local found
  for _, it in ipairs(ns.Hub.MINIMAP_MENU) do if it.label == "Loot rolls" then found = it end end
  check("minimap menu entry", found and found.get() == true)
  found.set(false)
  check("menu turns it off", not F:IsShown())
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
