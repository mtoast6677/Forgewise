# meter reset: clears the current instance (session) only, any scope
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  ns.settings.rolls = true
  FrameClass.SetShown = function(self, v) if v then self:Show() else self:Hide() end end
  local R, M = ns.Rolls, ns.LuckMeter
  for _, r in ipairs({40, 60, 80}) do FIRE('CHAT_MSG_SYSTEM', ('Chris rolls %d (1-100)'):format(r)) end
  FIRE("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:1520::::::::60:::::|h[Troll Sweat]|h|r.")
  local me = UnitName("player")
  check("session has rolls and loot", (R:Scope("dungeon")[me] or {}).n == 3 and (R:Scope("dungeon")[me] or {}).lootValue == 71)
  local before = R:SessionLabel()
  M:Show(); ns.settings.luckSimple = false; ns.settings.luckScope = "character"; M:Render()
  local btn
  for _, f in ipairs(ALLFRAMES) do if f.t and f.t.GetText and f.t:GetText() == "reset" then btn = f end end
  btn:GetScript("OnClick")(btn)
  local C = M.resetConfirm
  check("reset asks first", C:IsShown())
  check("nothing cleared yet", (R:Scope("dungeon")[me] or {}).n == 3)
  check("meter only offers the session (character view too)", C.btns[1].t:GetText() == "Clear session" and C.btns[2].t:GetText() == "Cancel" and not C.btns[3]:IsShown())
  C.btns[2]:GetScript("OnClick")(C.btns[2])
  check("cancel keeps everything", not C:IsShown() and (R:Scope("dungeon")[me] or {}).n == 3)
  btn:GetScript("OnClick")(btn)
  C.btns[1]:GetScript("OnClick")(C.btns[1])
  check("clears the session only", next(R:Scope("dungeon")) == nil and (R:Scope("character")[me] or {}).n == 3)
  check("meter switches to the Session view so the clear shows", ns.settings.luckScope == "dungeon")
  check("same session label after reset", R:SessionLabel() == before)
  -- settings page buttons
  ns.Hub:Open("luckset")
  local function hubBtn(label) for _, f in ipairs(ALLFRAMES) do local t = f.t or f.text; if type(t) == "table" and t.GetText and t:GetText() == label and f:GetScript("OnClick") then return f end end end
  local bc = hubBtn("Clear this character")
  check("settings has Clear this character", bc ~= nil)
  bc:GetScript("OnClick")(bc)
  check("asks before clearing the character", C:IsShown() and C.btns[1].t:GetText() == "Clear character")
  C.btns[1]:GetScript("OnClick")(C.btns[1])
  check("character cleared", next(R:Scope("character")) == nil and (R:Scope("lifetime")[me] or {}).n == 3)
  local ba = hubBtn("Clear all characters")
  ba:GetScript("OnClick")(ba)
  C.btns[1]:GetScript("OnClick")(C.btns[1])
  check("all characters cleared", next(R:Scope("lifetime")) == nil)
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
