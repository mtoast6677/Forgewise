# 1.0.64: Wealth > click a character (or a card) to see every item, most valuable first, with search
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  FrameClass.SetShown = function(self, v) if v then self:Show() else self:Hide() end end
  local W, Hub = ns.Wealth, ns.Hub
  ns.settings.wealth = true
  local me = ns.LootLog.CharKey()
  local c = W:Char(me)
  c.name = "Huge Chuck"
  c.bags = { [4306] = 20, [2589] = 40 }
  c.bank = { [4306] = 5 }
  c.bagsBound = { [6948] = 1 }
  local alt = W:Char("Alt-Realm"); alt.name = "Alty Altson"; alt.bags = { [4306] = 3 }
  AH[4306] = { 2000, 0 }; AH[2589] = { 100, 0 }
  local rows = W:Items(me)
  check("most valuable first", rows[1].id == 4306 and rows[1].n == 25)
  check("where: bags and bank", rows[1].where.Bags == 20 and rows[1].where.Bank == 5)
  local last = rows[#rows]
  check("all items listed (" .. #rows .. ")", #rows == 3)
  check("soulbound counted at vendor", (function() for _, r in ipairs(rows) do if r.id == 6948 then return r.bound end end end)())
  local f = W:Items(me, "SILK")
  check("search by name, any case (" .. #f .. ")", #f == 1 and f[1].id == 4306)
  local a = W:Items("account")
  check("account adds every character", a[1].id == 4306 and a[1].n == 28 and a[1].where["Alty Altson"] == 3)
  check("this character only", W:Items(me)[1].n == 25)
  -- page
  Hub.lootTab = "wealth"; Hub:Open("loot")
  Hub.wealthView = me; Hub.wealthQuery = ""
  local ok, e = pcall(function() Hub:Render() end); check("items page renders " .. tostring(e or ""), ok)
  Hub.wealthQuery = "linen"; ok, e = pcall(function() Hub:Render() end); check("search renders " .. tostring(e or ""), ok)
  Hub.wealthQuery = "zzz"; ok, e = pcall(function() Hub:Render() end); check("no matches renders " .. tostring(e or ""), ok)
  Hub.wealthView = "account"; Hub.wealthQuery = ""
  ok, e = pcall(function() Hub:Render() end); check("account items render " .. tostring(e or ""), ok)
  Hub.wealthView = nil
  ok, e = pcall(function() Hub:Render() end); check("wealth page renders " .. tostring(e or ""), ok)
  check("looking up a page doesn't add characters", (function() local n = 0; for _ in pairs(ns.db.wealth and ns.db.wealth.chars or W:Account().chars) do n = n + 1 end; return #W:Account().chars == 2 end)())
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
