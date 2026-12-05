-- Forgewise: unlearned flight paths on the world map
--
-- Shows a pin for every flight master you haven't learned yet, for your faction
-- (plus neutral ones, which both factions use). Opposite-faction flight masters
-- are never shown.
--
-- How "learned" is known: the game only exposes it while the flight map is open,
-- so each time you talk to a flight master we record which nodes you have, per
-- character. Discovering a new flight path removes its pin immediately.
-- Until you've talked to a flight master on a continent, pins there may include
-- ones you already know (the pin tooltip says so).
local _, ns = ...
local FP = {}
ns.Flight = FP

local TEMPLATE = "WoWForDummiesFlightPinTemplate"

local function factionCode()
    local f = UnitFactionGroup("player")
    local E = Enum and Enum.FlightPathFaction
    if f == "Alliance" then return (E and E.Alliance) or 2 end
    if f == "Horde" then return (E and E.Horde) or 1 end
end
local NEUTRAL = (Enum and Enum.FlightPathFaction and Enum.FlightPathFaction.Neutral) or 0

local function store()
    ns.char.flight = ns.char.flight or { known = {}, knownNames = {}, nodes = {}, synced = {} }
    return ns.char.flight
end

local function continentOf(mapID)
    local info = mapID and C_Map.GetMapInfo(mapID)
    local guard = 0
    while info and info.mapType and Enum.UIMapType and info.mapType > Enum.UIMapType.Continent and info.parentMapID and guard < 10 do
        info = C_Map.GetMapInfo(info.parentMapID)
        guard = guard + 1
    end
    return info and info.mapID
end

---------------------------------------------------------------------------
-- Recording what you know (flight map open)
---------------------------------------------------------------------------
local function isUndiscovered(n)
    if n.isUndiscovered ~= nil then return n.isUndiscovered end
    local S = Enum and Enum.FlightPathState
    return S and n.state == S.Unreachable
end

local function recordTaxiMap()
    local s = store()
    local mapID = GetTaxiMapID and GetTaxiMapID()
    local got = false
    if mapID and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes then
        local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
        if ok and nodes and #nodes > 0 then
            got = true
            for _, n in ipairs(nodes) do
                local known = not isUndiscovered(n)
                if n.nodeID then s.known[n.nodeID] = known end
                if n.name then s.knownNames[n.name] = known end
                if n.nodeID and n.position then
                    local x, y = n.position.x, n.position.y
                    if n.position.GetXY then x, y = n.position:GetXY() end
                    s.nodes[n.nodeID] = { name = n.name, map = mapID, x = x, y = y }
                end
            end
            s.synced[continentOf(mapID) or mapID] = time()
        end
    end
    -- Older taxi API: names only
    if not got and NumTaxiNodes and TaxiNodeName and TaxiNodeGetType then
        for i = 1, NumTaxiNodes() or 0 do
            local name, kind = TaxiNodeName(i), TaxiNodeGetType(i)
            if name then s.knownNames[name] = (kind ~= "NONE" and kind ~= "DISTANT") end
        end
        if mapID then s.synced[continentOf(mapID) or mapID] = time() end
    end
    FP:Refresh()
end
ns:On("TAXIMAP_OPENED", function() C_Timer.After(0.1, recordTaxiMap) end)

-- "New flight path discovered!" -> mark the nearest flight master in this zone as known.
ns:On("UI_INFO_MESSAGE", function(_, msg)
    if not ERR_NEWTAXIPATH or msg ~= ERR_NEWTAXIPATH then return end
    local mapID = C_Map.GetBestMapForUnit("player")
    local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos then return end
    local px, py = pos:GetXY()
    local best, bestD
    for _, n in ipairs(FP:RawNodesFor(mapID)) do
        local d = (n.x - px) ^ 2 + (n.y - py) ^ 2
        if not bestD or d < bestD then best, bestD = n, d end
    end
    if best then
        local s = store()
        if best.nodeID then s.known[best.nodeID] = true end
        if best.name then s.knownNames[best.name] = true end
        FP:Refresh()
    end
end)

---------------------------------------------------------------------------
-- Which nodes to show on a map
---------------------------------------------------------------------------
local function convert(fromMap, x, y, toMap)
    if fromMap == toMap then return x, y end
    if not (C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
    local ok, cont, world = pcall(C_Map.GetWorldPosFromMapPos, fromMap, CreateVector2D(x, y))
    if not ok or not world then return end
    local ok2, _, pos = pcall(C_Map.GetMapPosFromWorldPos, cont, world, toMap)
    if not ok2 or not pos then return end
    local px, py = pos:GetXY()
    if px >= 0 and px <= 1 and py >= 0 and py <= 1 then return px, py end
end

-- All faction-appropriate flight masters on a map (known or not).
function FP:RawNodesFor(mapID)
    local out = {}
    local mine = factionCode()
    local includeNeutral = ns.settings.flightNeutral
    if C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap then
        local ok, nodes = pcall(C_TaxiMap.GetTaxiNodesForMap, mapID)
        if ok and nodes then
            for _, n in ipairs(nodes) do
                local f = n.faction
                if f == mine or (includeNeutral and f == NEUTRAL) then
                    local x, y = n.position.x, n.position.y
                    if n.position.GetXY then x, y = n.position:GetXY() end
                    table.insert(out, { nodeID = n.nodeID, name = n.name, x = x, y = y, faction = f })
                end
            end
        end
    end
    -- Fallback: nodes we've seen on a flight map (already your faction), placed on this map.
    if #out == 0 then
        for id, n in pairs(store().nodes) do
            local x, y = convert(n.map, n.x, n.y, mapID)
            if x then table.insert(out, { nodeID = id, name = n.name, x = x, y = y }) end
        end
    end
    return out
end

function FP:IsKnown(n)
    local s = store()
    if n.nodeID and s.known[n.nodeID] ~= nil then return s.known[n.nodeID] end
    if n.name and s.knownNames[n.name] ~= nil then return s.knownNames[n.name] end
    return nil -- never synced
end

-- Unlearned (or not yet confirmed) flight masters for a map.
function FP:NodesFor(mapID)
    local out = {}
    local synced = store().synced[continentOf(mapID) or -1]
    for _, n in ipairs(FP:RawNodesFor(mapID)) do
        local known = FP:IsKnown(n)
        if known == false or (known == nil and not synced) then
            n.unconfirmed = (known == nil)
            table.insert(out, n)
        elseif known == nil and synced then
            -- synced but this node never appeared on the flight map: not reachable yet = unlearned
            n.unconfirmed = false
            table.insert(out, n)
        end
    end
    return out
end

---------------------------------------------------------------------------
-- World map pins (MapCanvas data provider + XML pin template)
---------------------------------------------------------------------------
WoWForDummiesFlightPinMixin = CreateFromMixins and CreateFromMixins(MapCanvasPinMixin or {}) or {}

-- The map canvas calls SetPassThroughButtons on every pin it acquires. That
-- function is restricted to Blizzard's own code, so on an addon pin it trips
-- "blocked from an action only available to the Blizzard UI". Pins from addons
-- (HandyNotes, TomTom...) stub it out; the only cost is that right-clicking
-- exactly on a pin doesn't zoom the map out.
function WoWForDummiesFlightPinMixin:SetPassThroughButtons() end
function WoWForDummiesFlightPinMixin:CheckMouseButtonPassthrough() end

function WoWForDummiesFlightPinMixin:OnLoad()
    if self.UseFrameLevelType then pcall(self.UseFrameLevelType, self, "PIN_FRAME_LEVEL_FLIGHT_POINT") end
    if self.SetScalingLimits then self:SetScalingLimits(1, 1.0, 1.25) end
end

function WoWForDummiesFlightPinMixin:OnAcquired(node)
    self.node = node
    self:SetPosition(node.x, node.y)
    local f = UnitFactionGroup("player")
    local atlas = (node.faction == NEUTRAL) and "TaxiNode_Neutral" or (f == "Horde" and "TaxiNode_Horde" or "TaxiNode_Alliance")
    if not (self.Icon.SetAtlas and pcall(self.Icon.SetAtlas, self.Icon, atlas)) then
        self.Icon:SetTexture("Interface\\TaxiFrame\\UI-Taxi-Icon-Green")
    end
    self.Mark:SetText(node.unconfirmed and "|cffbbbbbb?|r" or "|cffffd100!|r")
    if self.Pulse and not self.Pulse:IsPlaying() then self.Pulse:Play() end
end

function WoWForDummiesFlightPinMixin:OnReleased()
    if self.Pulse then self.Pulse:Stop() end
end

function WoWForDummiesFlightPinMixin:OnMouseEnter()
    local n = self.node
    if not n then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(n.name or "Flight Master")
    if n.unconfirmed then
        GameTooltip:AddLine("May already be known. Talk to any flight master on this continent to sync.", 0.7, 0.7, 0.7, true)
    else
        GameTooltip:AddLine("Flight path not learned yet", 1, 0.82, 0)
    end
    if TomTom and TomTom.AddWaypoint then GameTooltip:AddLine("Click: set a TomTom waypoint", 0.5, 0.5, 0.5) end
    GameTooltip:AddLine("Forgewise", 0.83, 0.64, 0.30)
    GameTooltip:Show()
end

function WoWForDummiesFlightPinMixin:OnMouseLeave()
    GameTooltip:Hide()
end

function WoWForDummiesFlightPinMixin:OnClick()
    local n = self.node
    local map = self:GetMap()
    if n and TomTom and TomTom.AddWaypoint and map then
        pcall(TomTom.AddWaypoint, TomTom, map:GetMapID(), n.x, n.y, { title = n.name, from = "Forgewise" })
    end
end

local provider
function FP:Refresh()
    if provider and provider.GetMap and provider:GetMap() then provider:RefreshAllData() end
end

local function installProvider()
    if provider or not WorldMapFrame or not WorldMapFrame.AddDataProvider or not MapCanvasDataProviderMixin then return end
    provider = CreateFromMixins(MapCanvasDataProviderMixin)
    function provider:RemoveAllData()
        self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
    end
    function provider:RefreshAllData()
        self:RemoveAllData()
        if not ns.settings.flightPins then return end
        local mapID = self:GetMap():GetMapID()
        if not mapID then return end
        local ok, nodes = pcall(FP.NodesFor, FP, mapID)
        if not ok then return end
        for _, n in ipairs(nodes) do self:GetMap():AcquirePin(TEMPLATE, n) end
    end
    function provider:OnMapChanged() self:RefreshAllData() end
    WorldMapFrame:AddDataProvider(provider)
end

ns:WhenReady(function()
    if WorldMapFrame then installProvider() end
    if EventUtil and EventUtil.ContinueOnAddOnLoaded then
        EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", installProvider)
    end
end)

---------------------------------------------------------------------------
-- /fw fp : list unlearned flight paths on this continent
---------------------------------------------------------------------------
-- For the dashboard: unlearned nodes on your continent (sorted), continent name, synced?
function FP:Unlearned()
    local zone = C_Map.GetBestMapForUnit("player")
    local cont = continentOf(zone)
    if not cont then return nil end
    local list = FP:NodesFor(cont)
    table.sort(list, function(a, b) return (a.name or "") < (b.name or "") end)
    return list, (C_Map.GetMapInfo(cont) or {}).name, store().synced[cont] and true or false
end

function FP:Print()
    local zone = C_Map.GetBestMapForUnit("player")
    local cont = continentOf(zone)
    if not cont then ns:Print("Can't tell where you are."); return end
    local list = FP:NodesFor(cont)
    local s = store()
    if not s.synced[cont] then
        ns:Print("Talk to any flight master on this continent first so I know which flight paths you have.")
    end
    if #list == 0 then ns:Print("No unlearned flight paths on this continent."); return end
    table.sort(list, function(a, b) return (a.name or "") < (b.name or "") end)
    ns:Print(("%d unlearned flight path(s) on %s:"):format(#list, (C_Map.GetMapInfo(cont) or {}).name or "this continent"))
    for _, n in ipairs(list) do ns:Print("  " .. (n.name or "?") .. (n.unconfirmed and " |cff888888(unconfirmed)|r" or "")) end
end
