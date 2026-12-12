-- Forgewise: fastest route to a spot on the world map
--
-- Ctrl + right-click anywhere on the world map: Forgewise works out the quickest way there
-- from where you stand and draws it on the map with a step list and estimated minutes.
--
-- It can use:
--   * running/riding (straight line, with a little extra for terrain)
--   * flight paths you know (learned ones only; Forgewise learns them when you open a flight map)
--   * your hearthstone, only when it's off cooldown and Forgewise knows where you're bound
--     (recorded when you set your hearth; until then matched by the inn's town/city name)
--   * boats, zeppelins and the Deeprun Tram (both ends must be on the route's continents)
--   * class teleports you know and that are off cooldown (Mage, Druid Moonglade, Shaman Astral Recall)
--
-- Estimates are rough: straight lines ignore mountains and water, and flight times assume
-- a direct flight between learned flight masters.
--
--   ns.settings.travelRoutes   on/off (on)
--   ns.char.bind               { name, c, x, y } where your hearthstone goes
local _, ns = ...
local T = {}
ns.Travel = T

T.RUN, T.RIDE = 7.0, 11.2        -- yards per second (normal run, 60% mount)
T.TERRAIN = 1.25                 -- straight lines are shorter than real paths
T.FLY, T.FLY_DETOUR, T.FLY_EXTRA = 30, 1.2, 15
T.CAST = 30                      -- hearth / teleport: cast + loading screen
T.HEARTH = 6948

-- Boats, zeppelins and the tram: zone name, x, y on that zone's map (approximate docks),
-- seconds including an average wait, and who can use it ("A" Alliance, "H" Horde, nil both)
T.TRANSPORTS = {
    { "Boat", "Wetlands", 0.051, 0.634, "Dustwallow Marsh", 0.718, 0.565, 240 },          -- Menethil - Theramore
    { "Boat", "Wetlands", 0.046, 0.571, "Darkshore", 0.324, 0.436, 240 },                 -- Menethil - Auberdine
    { "Boat", "Darkshore", 0.331, 0.399, "Teldrassil", 0.552, 0.898, 180 },               -- Auberdine - Rut'theran
    { "Boat", "Stranglethorn Vale", 0.257, 0.731, "The Barrens", 0.636, 0.385, 240 },     -- Booty Bay - Ratchet
    { "Zeppelin", "Durotar", 0.509, 0.137, "Tirisfal Glades", 0.606, 0.587, 240, "H" },   -- Orgrimmar - Undercity
    { "Zeppelin", "Durotar", 0.506, 0.126, "Stranglethorn Vale", 0.316, 0.290, 240, "H" },-- Orgrimmar - Grom'gol
    { "Zeppelin", "Tirisfal Glades", 0.620, 0.596, "Stranglethorn Vale", 0.316, 0.290, 240, "H" }, -- Undercity - Grom'gol
    { "Tram", "Stormwind City", 0.660, 0.340, "Ironforge", 0.766, 0.512, 150, "A" },      -- Deeprun Tram
}
-- Teleports: spellID, where it goes (zone name; nil = your hearth), class token
T.TELEPORTS = {
    { 3561, "Stormwind City", "MAGE" }, { 3562, "Ironforge", "MAGE" }, { 3565, "Darnassus", "MAGE" },
    { 3567, "Orgrimmar", "MAGE" }, { 3563, "Undercity", "MAGE" }, { 3566, "Thunder Bluff", "MAGE" },
    { 18960, "Moonglade", "DRUID" }, { 556, nil, "SHAMAN" },   -- Astral Recall: to your hearth
}

local function enabled() return ns.settings and ns.settings.travelRoutes ~= false end

---------------------------------------------------------------------------
-- Positions: { c = continent, x, y } in world yards
---------------------------------------------------------------------------
local function world(mapID, x, y)
    if not (mapID and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, c, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
    if not ok or not c or not pos then return nil end
    local wx, wy = pos.x, pos.y
    if pos.GetXY then wx, wy = pos:GetXY() end
    if not wx then return nil end
    return { c = c, x = wx, y = wy }
end
T.World = world

local function dist(a, b)
    if not a or not b or a.c ~= b.c then return nil end
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end
T.Dist = dist

function T:PlayerPos()
    local mapID = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local p = mapID and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
    if not p then return nil end
    local x, y = p.x, p.y
    if p.GetXY then x, y = p:GetXY() end
    if not x or (issecretvalue and issecretvalue(x)) then return nil end
    return world(mapID, x, y), mapID
end

-- Zone name -> uiMapID (built once by walking the map tree)
local byName
function T:MapByName(name)
    if not byName then
        byName = {}
        local Z = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
        for id = 1, 3000 do
            local info = C_Map.GetMapInfo and C_Map.GetMapInfo(id)
            if info and info.name and (info.mapType == Z or info.mapType == (Z + 1)) and not byName[info.name] then byName[info.name] = id end
        end
    end
    return byName[name]
end
function T:ZonePos(name, x, y)
    local id = T:MapByName(name)
    return id and world(id, x or 0.5, y or 0.5)
end

---------------------------------------------------------------------------
-- Hearthstone
---------------------------------------------------------------------------
local function cdLeft(start, duration)
    if not start or start == 0 or not duration then return 0 end
    return math.max(0, start + duration - GetTime())
end

function T:HearthReady()
    local n = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(T.HEARTH)) or (GetItemCount and GetItemCount(T.HEARTH)) or 0
    if n <= 0 then return false, "no hearthstone" end
    local s, d
    if C_Container and C_Container.GetItemCooldown then s, d = C_Container.GetItemCooldown(T.HEARTH)
    elseif GetItemCooldown then s, d = GetItemCooldown(T.HEARTH) end
    local left = cdLeft(s, d)
    if left > 1 then return false, ("on cooldown (%dm left)"):format(math.ceil(left / 60)) end
    return true
end

-- Where your hearth goes: recorded when you set it, else matched by name
function T:BindPos()
    local name = GetBindLocation and GetBindLocation()
    local b = ns.char and ns.char.bind
    if b and b.c and (not name or b.name == name) then return { c = b.c, x = b.x, y = b.y }, name end
    if not name then return nil end
    local p = T:ZonePos(name)          -- a city or zone named like the inn's town
    if p then return p, name end
    local FP = ns.Flight               -- a flight master named after the town ("Southshore, Hillsbrad")
    if FP and FP.RawNodesFor then
        for _, cont in ipairs(T:Continents()) do
            for _, n in ipairs(FP:RawNodesFor(cont)) do
                if n.name and n.name:sub(1, #name) == name then return world(cont, n.x, n.y), name end
            end
        end
    end
    return nil, name
end

local function recordBind()
    local p = T:PlayerPos()
    if p and ns.char then
        ns.char.bind = { name = GetBindLocation and GetBindLocation(), c = p.c, x = p.x, y = p.y }
    end
end
ns:On("HEARTHSTONE_BOUND", function() C_Timer.After(0.5, recordBind) end)
ns:On("PLAYER_BIND_CHANGED", function() C_Timer.After(0.5, recordBind) end)

function T:Continents()
    local out = {}
    local C = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
    for _, name in ipairs({ "Kalimdor", "Eastern Kingdoms" }) do
        for id = 1, 3000 do
            local info = C_Map.GetMapInfo and C_Map.GetMapInfo(id)
            if info and info.name == name and info.mapType == C then out[#out + 1] = id; break end
        end
    end
    T.Continents = function() return out end   -- cache
    return out
end

---------------------------------------------------------------------------
-- Route search (Dijkstra over a small graph)
---------------------------------------------------------------------------
local function speed()
    local lvl = UnitLevel and UnitLevel("player") or 1
    return (lvl >= 40) and T.RIDE or T.RUN
end

-- Build the graph: start, dest and every useful stop. Each node = { pos, label, kind }
function T:Graph(start, dest)
    local nodes = { { pos = start, label = "you", kind = "start" }, { pos = dest, label = "destination", kind = "dest" } }
    local special = {}   -- extra edges: { from, to, secs, how }
    local skipped = {}
    -- flight masters you know
    local FP = ns.Flight
    local flights = {}
    if FP and FP.RawNodesFor and FP.IsKnown then
        for _, cont in ipairs(T:Continents()) do
            for _, n in ipairs(FP:RawNodesFor(cont)) do
                if FP:IsKnown(n) == true then
                    local p = world(cont, n.x, n.y)
                    if p then
                        nodes[#nodes + 1] = { pos = p, label = (n.name or "flight master"):gsub(",.*$", ""), kind = "flight" }
                        flights[#flights + 1] = #nodes
                    end
                end
            end
        end
    end
    for i = 1, #flights do
        for j = i + 1, #flights do
            local a, b = nodes[flights[i]], nodes[flights[j]]
            local d = dist(a.pos, b.pos)
            if d then
                local secs = d * T.FLY_DETOUR / T.FLY + T.FLY_EXTRA
                special[#special + 1] = { flights[i], flights[j], secs, "fly" }
                special[#special + 1] = { flights[j], flights[i], secs, "fly" }
            end
        end
    end
    -- boats, zeppelins, tram
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local fcode = faction == "Alliance" and "A" or (faction == "Horde" and "H" or nil)
    for _, tr in ipairs(T.TRANSPORTS) do
        if not tr[9] or tr[9] == fcode then
            local a, b = T:ZonePos(tr[2], tr[3], tr[4]), T:ZonePos(tr[5], tr[6], tr[7])
            if a and b then
                nodes[#nodes + 1] = { pos = a, label = tr[2], kind = "dock", via = tr[1] }
                local ia = #nodes
                nodes[#nodes + 1] = { pos = b, label = tr[5], kind = "dock", via = tr[1] }
                local ib = #nodes
                special[#special + 1] = { ia, ib, tr[8], tr[1]:lower() }
                special[#special + 1] = { ib, ia, tr[8], tr[1]:lower() }
            end
        end
    end
    -- hearthstone (from where you stand)
    local ready, why = T:HearthReady()
    local bind, bindName = T:BindPos()
    if ready and bind then
        nodes[#nodes + 1] = { pos = bind, label = bindName or "your hearth", kind = "hearth" }
        special[#special + 1] = { 1, #nodes, T.CAST, "hearth" }
    elseif not ready then skipped[#skipped + 1] = "Hearthstone " .. why
    elseif not bind then skipped[#skipped + 1] = "Hearthstone: set your hearth once so Forgewise knows where it goes" end
    -- class teleports
    local _, cls = UnitClass("player")
    for _, tp in ipairs(T.TELEPORTS) do
        if tp[3] == cls then
            local known = (IsPlayerSpell and IsPlayerSpell(tp[1])) or (IsSpellKnown and IsSpellKnown(tp[1]))
            if known then
                local s, d
                if C_Spell and C_Spell.GetSpellCooldown then
                    local cd = C_Spell.GetSpellCooldown(tp[1])
                    if type(cd) == "table" then s, d = cd.startTime, cd.duration end
                elseif GetSpellCooldown then s, d = GetSpellCooldown(tp[1]) end
                if cdLeft(s, d) <= 1.5 then
                    local p, label
                    if tp[2] then p, label = T:ZonePos(tp[2]), tp[2] else p, label = bind, bindName or "your hearth" end
                    if p then
                        local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(tp[1])) or (GetSpellInfo and GetSpellInfo(tp[1])) or "Teleport"
                        nodes[#nodes + 1] = { pos = p, label = label, kind = "teleport", spell = name }
                        special[#special + 1] = { 1, #nodes, T.CAST, "teleport" }
                    end
                end
            end
        end
    end
    return nodes, special, skipped
end

function T:Route(start, dest)
    local nodes, special, skipped = T:Graph(start, dest)
    local n = #nodes
    local sp = speed()
    local adj = {}
    for i = 1, n do adj[i] = {} end
    -- travel on foot / mount between any two points on the same continent
    for i = 1, n do
        for j = 1, n do
            if i ~= j and j ~= 1 and i ~= 2 then
                local d = dist(nodes[i].pos, nodes[j].pos)
                if d then adj[i][#adj[i] + 1] = { j, d * T.TERRAIN / sp, "ground", d } end
            end
        end
    end
    for _, e in ipairs(special) do adj[e[1]][#adj[e[1]] + 1] = { e[2], e[3], e[4] } end
    -- Dijkstra
    local best, prev, how, done = { [1] = 0 }, {}, {}, {}
    for _ = 1, n do
        local u, bu
        for i = 1, n do if not done[i] and best[i] and (not bu or best[i] < bu) then u, bu = i, best[i] end end
        if not u or u == 2 then break end
        done[u] = true
        for _, e in ipairs(adj[u]) do
            local v, c = e[1], bu + e[2]
            if not best[v] or c < best[v] then best[v], prev[v], how[v] = c, u, e end
        end
    end
    if not best[2] then return nil, skipped end
    local steps = {}
    local v = 2
    while prev[v] do
        local e = how[v]
        table.insert(steps, 1, { from = nodes[prev[v]], to = nodes[v], secs = e[2], how = e[3], yards = e[4] })
        v = prev[v]
    end
    return { steps = steps, total = best[2], dest = dest, start = start }, skipped
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
local function mins(secs)
    secs = math.floor(secs + 0.5)
    if secs < 60 then return secs .. "s" end
    return ("%d:%02d"):format(math.floor(secs / 60), secs % 60)
end
T.Mins = mins

function T:StepText(s)
    if s.how == "ground" then
        local verb = speed() == T.RIDE and "Ride" or "Run"
        local to = s.to.kind == "dest" and "your destination" or s.to.label
        return ("%s %d yd to %s"):format(verb, math.floor((s.yards or 0) + 0.5), to)
    elseif s.how == "fly" then return ("Fly %s to %s"):format(s.from.label, s.to.label)
    elseif s.how == "hearth" then return "Hearthstone to " .. s.to.label
    elseif s.how == "teleport" then return (s.to.spell or "Teleport") .. " to " .. s.to.label
    else return ("Take the %s from %s to %s"):format(s.how, s.from.label, s.to.label) end
end

---------------------------------------------------------------------------
-- Map drawing + step panel
---------------------------------------------------------------------------
local overlay, panel, lines = nil, nil, {}
T.current = nil

local function canvas() return WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas() end

local function mapXY(pos, mapID)
    if not (pos and mapID and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
    local ok, _, p = pcall(C_Map.GetMapPosFromWorldPos, pos.c, CreateVector2D(pos.x, pos.y), mapID)
    if not ok or not p then return nil end
    local x, y = p.x, p.y
    if p.GetXY then x, y = p:GetXY() end
    return x, y
end

local COLORS = { ground = { 0.95, 0.85, 0.4 }, fly = { 0.35, 0.75, 1.0 }, hearth = { 0.4, 1.0, 0.5 },
                 teleport = { 0.8, 0.5, 1.0 }, boat = { 0.3, 0.9, 0.9 }, zeppelin = { 0.3, 0.9, 0.9 }, tram = { 0.3, 0.9, 0.9 } }

function T:Draw()
    local cv = canvas()
    if not cv then return end
    if not overlay then
        overlay = CreateFrame("Frame", nil, cv)
        overlay:SetAllPoints(cv)
        overlay:SetFrameLevel((cv:GetFrameLevel() or 1) + 50)
    end
    for _, l in ipairs(lines) do l:Hide() end
    local r = T.current
    if not r or not WorldMapFrame:IsShown() then overlay:Hide(); return end
    overlay:Show()
    local mapID = WorldMapFrame:GetMapID()
    local w, h = cv:GetWidth(), cv:GetHeight()
    local sc = WorldMapFrame.ScrollContainer
    local scale = (type(sc) == "table" and sc.GetCanvasScale and sc:GetCanvasScale()) or 1
    local k = 0
    for _, s in ipairs(r.steps) do
        if s.how ~= "hearth" and s.how ~= "teleport" then   -- these jump: no line
            local x1, y1 = mapXY(s.from.pos, mapID)
            local x2, y2 = mapXY(s.to.pos, mapID)
            if x1 and x2 then
                k = k + 1
                local l = lines[k]
                if not l and overlay.CreateLine then l = overlay:CreateLine(nil, "OVERLAY"); lines[k] = l end
                if not l then return end
                local c = COLORS[s.how] or COLORS.ground
                l:SetColorTexture(c[1], c[2], c[3], 0.9)
                l:SetThickness(5 / math.max(0.2, scale))
                l:SetStartPoint("TOPLEFT", overlay, x1 * w, -y1 * h)
                l:SetEndPoint("TOPLEFT", overlay, x2 * w, -y2 * h)
                l:Show()
            end
        end
    end
end

local function buildPanel()
    local Th = ns.Theme
    panel = CreateFrame("Frame", "ForgewiseRoutePanel", UIParent, "BackdropTemplate")
    panel:SetSize(300, 60)
    panel:SetFrameStrata("FULLSCREEN_DIALOG")
    Th:Window(panel)
    panel.title = Th:Text(panel, 11, "accentHi"); panel.title:SetPoint("TOPLEFT", 8, -6)
    local close = Th:Close(panel, function() T:Clear() end)
    close:SetSize(16, 16); close:ClearAllPoints(); close:SetPoint("TOPRIGHT", -2, -1)
    panel.body = Th:Text(panel, 11, "text"); panel.body:SetPoint("TOPLEFT", 8, -22); panel.body:SetPoint("RIGHT", -8, 0)
    panel.body:SetJustifyH("LEFT"); panel.body:SetSpacing(3)
    panel:SetScript("OnUpdate", function(self) if not (WorldMapFrame and WorldMapFrame:IsVisible()) then self:Hide() end end)
end

function T:ShowPanel()
    local r = T.current
    if not r or not (WorldMapFrame and WorldMapFrame:IsShown()) then if panel then panel:Hide() end return end
    if not panel then buildPanel() end
    panel:ClearAllPoints()
    local anchor = type(WorldMapFrame.ScrollContainer) == "table" and WorldMapFrame.ScrollContainer or WorldMapFrame
    panel:SetPoint("TOPLEFT", anchor, "TOPLEFT", 8, -8)
    panel.title:SetText(("Route  ·  about %s"):format(mins(r.total)))
    local t = {}
    for i, s in ipairs(r.steps) do t[#t + 1] = ("%d. %s  |cff999999%s|r"):format(i, T:StepText(s), mins(s.secs)) end
    for _, s in ipairs(r.skipped or {}) do t[#t + 1] = "|cff888888" .. s .. "|r" end
    t[#t + 1] = "|cff888888Ctrl + right-click elsewhere for a new route. x clears it.|r"
    panel.body:SetText(table.concat(t, "\n"))
    panel:SetHeight(34 + (panel.body:GetStringHeight() or (#t * 14)))
    panel:Show()
end

function T:Clear()
    local api = T.polestar and T:PolestarAPI()
    if api and api.Cancel then pcall(api.Cancel, "Forgewise") end
    T.polestar = nil
    T.current = nil
    pcall(T.Draw, T)
    if panel then panel:Hide() end
end

-- Polestar's arrow (real walking paths, its own flight/hearth planner) when installed
function T:PolestarAPI()
    if ns.settings.travelPolestar == false then return nil end
    local P = rawget(_G, "Polestar")
    local api = type(P) == "table" and type(P.Nav) == "table" and P.Nav.API
    if type(api) == "table" and type(api.Navigate) == "function" then return api end
    return nil
end

local function placeName(mapID, x, y)
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return ("%s %.1f, %.1f"):format(info and info.name or "Map", x * 100, y * 100)
end

-- Pick a destination on the shown map (normalized x, y)
function T:RouteTo(mapID, x, y)
    local api = T:PolestarAPI()
    if api then
        local title = placeName(mapID, x, y)
        local ok, done = pcall(api.Navigate, "Forgewise", mapID, x, y, title)
        if ok and done then
            T.current = nil
            pcall(T.Draw, T)
            if panel then panel:Hide() end
            T.polestar = true
            local secs = api.Estimate and select(2, pcall(api.Estimate, nil, nil, nil, mapID, x, y))
            ns:Print(("Polestar's arrow is taking you to %s%s."):format(title, type(secs) == "number" and (", about " .. mins(secs)) or ""))
            return
        end
    end
    local dest = world(mapID, x, y)
    local start = T:PlayerPos()
    if not start then ns:Print("Can't find your position here (inside an instance?)."); return end
    if not dest then ns:Print("That spot can't be routed to."); return end
    local r, skipped = T:Route(start, dest)
    if not r then
        ns:Print("No route found to there from where you are" .. ((skipped and #skipped > 0) and (" (" .. table.concat(skipped, "; ") .. ")") or "") .. ".")
        return
    end
    r.skipped = skipped
    T.current = r
    pcall(T.Draw, T); pcall(T.ShowPanel, T)
    local parts = {}
    for _, s in ipairs(r.steps) do parts[#parts + 1] = T:StepText(s) end
    ns:Print(("Route, about %s: %s"):format(mins(r.total), table.concat(parts, ", then ")))
end

-- Ctrl + right-click on the world map (Blizzard's canvas click hook: returning true
-- stops the map from also zooming out)
local function onCanvasClick(...)
    if not enabled() or not IsControlKeyDown or not IsControlKeyDown() then return false end
    local button, cx, cy
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "string" and not button then button = v
        elseif type(v) == "number" then if not cx then cx = v elseif not cy then cy = v end end
    end
    if button ~= "RightButton" or not cx or not cy then return false end
    local mapID = WorldMapFrame:GetMapID()
    pcall(T.RouteTo, T, mapID, cx, cy)
    return true
end
T.OnCanvasClick = onCanvasClick

local hooked
function T:Hook()
    if hooked or not WorldMapFrame or not WorldMapFrame.AddCanvasClickHandler then return end
    hooked = true
    WorldMapFrame:AddCanvasClickHandler(onCanvasClick, 100)
    if hooksecurefunc then
        hooksecurefunc(WorldMapFrame, "OnMapChanged", function() pcall(T.Draw, T); pcall(T.ShowPanel, T) end)
        if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() pcall(T.Draw, T) end) end
    end
    if WorldMapFrame.HookScript then WorldMapFrame:HookScript("OnShow", function() pcall(T.Draw, T); pcall(T.ShowPanel, T) end) end
end
ns:WhenReady(function() T:Hook() end)
ns:On("ADDON_LOADED", function(name) if name == "Blizzard_WorldMap" then T:Hook() end end)

-- Arrived: clear the route when you're within 40 yd of the destination
ns:WhenReady(function()
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(3, function()
            local r = T.current
            if not r then return end
            local p = T:PlayerPos()
            local d = p and dist(p, r.dest)
            if d and d < 40 then ns:Print("You've arrived."); T:Clear() end
        end)
    end
end)
