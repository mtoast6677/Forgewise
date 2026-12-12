# 1.0.88: route finder - Ctrl + right-click the world map; flights, hearth (only off cooldown), boats, teleports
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
  local T = ns.Travel
  check("on by default", ns.settings.travelRoutes ~= false)
  -- a tiny world: two continents, each zone map is a 1000x1000 yd square at an offset
  local ZONES = { [10] = { "Kalimdor", 2, 1, 0, 0, 20000 }, [20] = { "Eastern Kingdoms", 2, 0, 0, 0, 20000 },
                  [11] = { "The Barrens", 3, 1, 0, 0, 1000 }, [12] = { "Durotar", 3, 1, 5000, 0, 1000 },
                  [21] = { "Stranglethorn Vale", 3, 0, 0, 0, 1000 }, [22] = { "Ironforge", 3, 0, 8000, 0, 1000 },
                  [23] = { "Stormwind City", 3, 0, 0, 9000, 1000 }, [24] = { "Wetlands", 3, 0, 8000, 3000, 1000 },
                  [25] = { "Dustwallow Marsh", 3, 1, 9000, 9000, 1000 }, [26] = { "Darkshore", 3, 1, 3000, 9000, 1000 },
                  [27] = { "Teldrassil", 3, 1, 3000, 12000, 1000 }, [28] = { "Tirisfal Glades", 3, 0, 1, 15000, 1000 } }
  local V = function(x, y) return { x = x, y = y, GetXY = function(s) return s.x, s.y end } end
  CreateVector2D = V
  Enum = Enum or {}; Enum.UIMapType = { Continent = 2, Zone = 3 }
  C_Map.GetMapInfo = function(id) local z = ZONES[id]; return z and { mapID = id, name = z[1], mapType = z[2] } end
  C_Map.GetWorldPosFromMapPos = function(id, v) local z = ZONES[id]; if not z then return nil end return z[3], V(z[4] + v.x * z[6], z[5] + v.y * z[6]) end
  C_Map.GetMapPosFromWorldPos = function(c, w, id) local z = ZONES[id]; if not z or z[3] ~= c then return nil end return c, V((w.x - z[4]) / z[6], (w.y - z[5]) / z[6]) end
  local PM = { 11, 0.5, 0.5 }   -- you: middle of The Barrens
  C_Map.GetBestMapForUnit = function() return PM[1] end
  C_Map.GetPlayerMapPosition = function() return V(PM[2], PM[3]) end
  UnitLevel = function() return 60 end
  UnitFactionGroup = function() return "Horde" end
  -- flight masters: one in The Barrens, one in Darkshore (Kalimdor = 10)
  ns.Flight.RawNodesFor = function(_, cont)
    if cont == 10 then return { { nodeID = 1, name = "Crossroads, The Barrens", x = 0.026, y = 0.026 }, { nodeID = 2, name = "Auberdine, Darkshore", x = 0.16, y = 0.46 } } end
    return {}
  end
  ns.Flight.IsKnown = function(_, n) return true end
  -- hearth bound in Ironforge (other continent), off cooldown
  C_Item.GetItemCount = function(id) return id == 6948 and 1 or 0 end
  local CD = { 0, 0 }
  C_Container = C_Container or {}
  C_Container.GetItemCooldown = function() return CD[1], CD[2], 1 end
  GetTime = function() return 1000 end
  GetBindLocation = function() return "Ironforge" end
  -- 1. far walk on the same continent vs flying
  local dest = T.World(26, 0.5, 0.5)   -- middle of Darkshore (Kalimdor)
  local r = T:Route(T:PlayerPos(), dest)
  check("route found", r ~= nil and #r.steps >= 1)
  local hows = {}
  for _, s in ipairs(r.steps) do hows[#hows + 1] = s.how end
  check("flies when it's faster (" .. table.concat(hows, ",") .. ")", table.concat(hows, ","):find("fly") ~= nil)
  -- 2. other continent: hearth to Ironforge when ready
  dest = T.World(22, 0.6, 0.5)
  r = T:Route(T:PlayerPos(), dest)
  check("other continent via hearth", r and r.steps[1].how == "hearth" and r.steps[1].to.label == "Ironforge")
  check("then a short ride", r and r.steps[2] and r.steps[2].how == "ground")
  -- 3. hearth on cooldown: not suggested, says why
  CD = { 900, 3600 }
  local skipped
  r, skipped = T:Route(T:PlayerPos(), dest)
  local usedHearth = false
  for _, s in ipairs(r and r.steps or {}) do if s.how == "hearth" then usedHearth = true end end
  check("hearth on cooldown not used", not usedHearth)
  check("says hearth is on cooldown", skipped and skipped[1] and skipped[1]:find("cooldown") ~= nil)
  -- 4. no hearth: boat/zeppelin instead (Durotar -> Stranglethorn zeppelin for Horde)
  check("crosses by boat or zeppelin", r and (function() for _, s in ipairs(r.steps) do if s.how == "zeppelin" or s.how == "boat" then return true end end end)())
  -- 5. Alliance can't take Horde zeppelins
  UnitFactionGroup = function() return "Alliance" end
  r = T:Route(T:PlayerPos(), T.World(21, 0.3, 0.3))
  local zep = false
  for _, s in ipairs(r and r.steps or {}) do if s.how == "zeppelin" then zep = true end end
  check("Alliance: no zeppelin", not zep)
  UnitFactionGroup = function() return "Horde" end
  CD = { 0, 0 }
  -- 6. mage teleport when known and ready
  UnitClass = function() return "Mage", "MAGE" end
  IsPlayerSpell = function(id) return id == 3562 end   -- Teleport: Ironforge
  C_Spell = C_Spell or {}
  C_Spell.GetSpellCooldown = function() return { startTime = 0, duration = 0 } end
  C_Spell.GetSpellName = function() return "Teleport: Ironforge" end
  GetBindLocation = function() return "Nowhere" end   -- hearth unknown
  ns.char.bind = nil
  r = T:Route(T:PlayerPos(), T.World(22, 0.55, 0.5))
  check("mage teleport used", r and r.steps[1].how == "teleport")
  UnitClass = function() return "Warrior", "WARRIOR" end
  -- 7. hearth recorded when you set it
  GetBindLocation = function() return "Booty Bay" end
  PM = { 21, 0.25, 0.73 }
  ns.char.bind = nil
  local oldAfter = C_Timer.After
  C_Timer.After = function(_, fn) fn() end
  FIRE("HEARTHSTONE_BOUND")
  check("bind spot recorded", ns.char.bind and ns.char.bind.name == "Booty Bay" and ns.char.bind.c == 0)
  local bp = T:BindPos()
  check("bind position used", bp and bp.c == 0)
  -- 8. Ctrl + right-click on the map routes and consumes the click; plain right-click doesn't
  PM = { 11, 0.5, 0.5 }
  WorldMapFrame = WorldMapFrame or CreateFrame("Frame")
  WorldMapFrame.GetMapID = function() return 26 end
  local ctrl = false
  IsControlKeyDown = function() return ctrl end
  check("plain right-click: not ours (map zooms out)", T.OnCanvasClick(WorldMapFrame, "RightButton", 0.5, 0.5) == false)
  ctrl = true
  check("ctrl + left-click: not ours", T.OnCanvasClick(WorldMapFrame, "LeftButton", 0.5, 0.5) == false)
  check("ctrl + right-click: routed and consumed", T.OnCanvasClick(WorldMapFrame, "RightButton", 0.5, 0.5) == true and T.current ~= nil)
  check("step text", T:StepText(T.current.steps[1]) ~= nil)
  -- drawing on the map and the step panel don't error
  local cv = CreateFrame("Frame")
  WorldMapFrame.GetCanvas = function() return cv end
  WorldMapFrame:Show()
  T:RouteTo(26, 0.5, 0.5)
  local okd, errd = pcall(T.Draw, T); check("draws route " .. tostring(errd or ""), okd)
  check("step panel", pcall(T.ShowPanel, T))
  -- 9. arrived clears; /fw route clears
  SlashCmdList.WOWFORDUMMIES("route")
  check("/fw route clears", T.current == nil)
  ns.settings.travelRoutes = false
  check("off: ctrl + right-click ignored", T.OnCanvasClick(WorldMapFrame, "RightButton", 0.5, 0.5) == false)
  ns.settings.travelRoutes = true
  C_Timer.After = oldAfter
  return table.concat(out, "\n")
end""")(ns)
print(res)
sys.exit(1 if "FAIL" in res else 0)
