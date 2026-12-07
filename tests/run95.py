# 1.0.56: Loot > Players — favorite players (listed first, Favorites filter) and remove a player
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
  local R = ns.Rolls
  local function L(id, name) return "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r" end
  AH[4306] = { 2000, 0 }
  FIRE("CHAT_MSG_LOOT", "Frank Tuddrussel receives loot: " .. L(4306, "Silk Cloth") .. "x5.")
  FIRE("CHAT_MSG_LOOT", "Ada Brightwater receives loot: " .. L(1520, "Troll Sweat") .. ".")
  -- a roll for Ada so we can check roll luck survives removal
  local lt = R:Scope("lifetime")["Ada Brightwater"]
  lt.n = 3
  local rows = R:LootPlayers()
  check("most loot first", rows[1].name == "Frank Tuddrussel")
  check("star Ada", R:ToggleFavorite("Ada Brightwater") == true and R:IsFavorite("Ada Brightwater"))
  rows = R:LootPlayers()
  check("favorites listed first", rows[1].name == "Ada Brightwater" and rows[1].fav)
  local favs = R:LootPlayers(nil, true)
  check("favorites filter", #favs == 1 and favs[1].name == "Ada Brightwater")
  check("unstar", R:ToggleFavorite("Ada Brightwater") == false and not R:IsFavorite("Ada Brightwater"))
  R:ToggleFavorite("Ada Brightwater")
  -- remove
  check("remove Ada", R:ForgetLoot("Ada Brightwater"))
  rows = R:LootPlayers()
  check("Ada gone from the list", #rows == 1 and rows[1].name == "Frank Tuddrussel")
  check("her roll luck kept", R:Scope("lifetime")["Ada Brightwater"] and R:Scope("lifetime")["Ada Brightwater"].n == 3)
  check("favorite cleared", not R:IsFavorite("Ada Brightwater"))
  FIRE("CHAT_MSG_LOOT", "Ada Brightwater receives loot: " .. L(1520, "Troll Sweat") .. ".")
  check("comes back if you loot with her again", #R:LootPlayers() == 2)
  -- saved in the account db
  R:ToggleFavorite("Frank Tuddrussel")
  check("favorites saved account-wide", ns.db.rolls.lootFavs["Frank Tuddrussel"] == true)
  -- hub page renders with both filters
  local Hub = ns.Hub
  Hub.lootTab = "players"; Hub:Open("loot")
  check("players page renders", true)
  Hub.lootPlayerShow = "favs"; Hub:Render()
  check("favorites view renders", true)
  Hub.lootPlayerShow = "all"; Hub:Render()
  return table.concat(out, "\n")
end""")(ns)
print(res)
print("FAILS:", res.count("FAIL "))
