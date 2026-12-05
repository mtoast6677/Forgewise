# luck meter: announce button (simple + detailed), channel picker, fallbacks
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  CHAT, PRINTED, BLOCK = {}, {}, false; INGROUP = false
  C_ChatInfo.SendChatMessage = function(m, ch) if BLOCK then error("blocked") end table.insert(CHAT, { m = m, ch = ch }) end
  local oldPrint = ns.Print
  ns.Print = function(self, ...) local t = {} for i = 1, select('#', ...) do t[#t+1] = tostring(select(i, ...)) end table.insert(PRINTED, table.concat(t, " ")) end
  local M = ns.LuckMeter
  M:Show(); ns.settings.luckSimple = true; M:Render()
  check("simple meter shows an announce button", M.simpleAnnounce:IsShown())
  check("detailed announce button hidden in simple mode", not M.reportBtn:IsShown())
  M:Report("say")
  check("nothing to announce with no rolls", #CHAT == 0 and (PRINTED[#PRINTED] or ""):find("Nothing to announce", 1, true))
  for _, r in ipairs({88, 92, 75, 97, 81, 90}) do FIRE('CHAT_MSG_SYSTEM', ('Chris rolls %d (1-100)'):format(r)) end
  -- default: loot value only, so rolls alone announce nothing
  M:Report("say")
  check("default: rolls but no loot -> nothing sent", #CHAT == 0 and (PRINTED[#PRINTED] or ""):find("no loot recorded", 1, true))
  ns.settings.rolls = true
  FIRE("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:1520::::::::60:::::|h[Troll Sweat]|h|rx10.")
  M:Report("say")
  check("default: loot value only " .. tostring(CHAT[1] and CHAT[1].m), CHAT[1] and CHAT[1].m:find("My loot", 1, true) and CHAT[1].m:find("7s 10c", 1, true) and not CHAT[1].m:find("luck,", 1, true))
  CHAT = {}
  -- opt in to more detail from the menu
  local function tick(key) for _, c in ipairs(M.announceMenu.checks) do if c.key == key then c:GetScript("OnClick")(c) end end end
  tick("luck"); tick("rolls")
  check("menu ticks saved", M:AnnouncePart("luck") and M:AnnouncePart("rolls") and M:AnnouncePart("value"))
  tick("value")
  M.simpleAnnounce:GetScript("OnClick")(M.simpleAnnounce)
  check("click opens the channel menu", M.announceMenu:IsShown())
  M.announceMenu.items[3]:GetScript("OnClick")(M.announceMenu.items[3])  -- Say
  local last = CHAT[#CHAT]
  check("say: one line to SAY", #CHAT == 1 and last.ch == "SAY")
  check("say: solo line is my luck " .. (last and last.m or ""), last and last.m:find("^%[Forgewise%] My luck") and last.m:find("over 6", 1, true) and not last.m:find("7s", 1, true))
  check("menu closes and pick is remembered", not M.announceMenu:IsShown() and ns.settings.luckAnnounceTo == "say")
  M:Report("guild")
  check("guild goes to GUILD", CHAT[#CHAT].ch == "GUILD")
  GUILD = false; local n = #CHAT; M:Report("guild")
  check("not in a guild: prints locally with a note", #CHAT == n and (PRINTED[#PRINTED] or ""):find("not in a guild", 1, true))
  GUILD = true
  n = #CHAT; M:Report("group")
  check("solo + group: prints locally and says why", #CHAT == n and (PRINTED[#PRINTED] or ""):find("not in a group", 1, true))
  n = #CHAT; M:Report("self")
  check("just me: no chat sent", #CHAT == n)
  BLOCK = true; M:Report("say"); BLOCK = false
  check("blocked by the game: falls back to local print", (table.concat(PRINTED, "\n")):find("blocked the message", 1, true))
  n = #CHAT; SlashCmdList.WOWFORDUMMIES("luck announce guild")
  check("/luck announce guild", #CHAT == n + 1 and CHAT[#CHAT].ch == "GUILD")
  ns.settings.luckSimple = false; M:Render()
  check("detailed meter: announce button shown", M.reportBtn:IsShown() and not M.simpleAnnounce:IsShown())
  check("detailed button is labelled announce", M.reportBtn.t:GetText() == "announce")
  n = #CHAT; M:Report("say")
  check("detailed announce: roll luck header", #CHAT > n and CHAT[n + 1].m:find("luck", 1, true))
  ns.settings.luckSimple = true; INGROUP = true; M:Render()
  n = #CHAT; M:Report("group")
  check("in a group: posts to PARTY with group header " .. tostring(CHAT[n + 1] and CHAT[n + 1].m), CHAT[n + 1] and CHAT[n + 1].ch == "PARTY" and CHAT[n + 1].m:find("Group luck", 1, true))
  ns.Print = oldPrint
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
