-- Forgewise: core (namespace, events, saved variables, helpers)
local ADDON, ns = ...
ns.name = ADDON
ns.version = "1.0.94"
ns.PATH = "Interface\\AddOns\\" .. ADDON .. "\\"   -- works whatever the folder is called
ns.ICON = ns.PATH .. "Media\\Icon"   -- 64x64, round, for small spots (minimap, addon list)
ns.LOGO = ns.PATH .. "Media\\Logo"   -- 256x256 ringed logo

---------------------------------------------------------------------------
-- Event bus
---------------------------------------------------------------------------
local bus = CreateFrame("Frame")
ns.handlers = {}

-- Events addons may not register in the current client: registering them is
-- blocked outright ("blocked from an action only available to the Blizzard UI").
local RESTRICTED = { COMBAT_LOG_EVENT_UNFILTERED = true, COMBAT_LOG_EVENT = true }
function ns:On(event, fn)
    if RESTRICTED[event] then return end
    if not self.handlers[event] then
        -- Unknown events throw on modern clients; don't let one break the addon.
        if not pcall(bus.RegisterEvent, bus, event) then return end
        self.handlers[event] = {}
    end
    table.insert(self.handlers[event], fn)
end

local evClock = debugprofilestop
ns.evPerf = {}
ns.perf = ns.perf or {}
bus:SetScript("OnEvent", function(_, event, ...)
    local list = ns.handlers[event]
    if not list then return end
    local t0 = evClock and evClock()
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then geterrorhandler()(err) end
    end
    if t0 then
        local dt = evClock() - t0
        local p = ns.evPerf[event]
        if not p then p = { n = 0, total = 0, max = 0 }; ns.evPerf[event] = p end
        p.n, p.total = p.n + 1, p.total + dt
        if dt > p.max then p.max = dt end
    end
end)

-- Events for one unit only (UNIT_HEALTH for "target", not every nameplate and raid member)
function ns:OnUnit(event, unit, fn)
    local f = CreateFrame("Frame")
    if not pcall(f.RegisterUnitEvent, f, event, unit) then return end
    f:SetScript("OnEvent", function(_, _, ...)
        local ok, err = pcall(fn, ...)
        if not ok then geterrorhandler()(err) end
    end)
end

-- Addon messages: one listener, routed by prefix (other addons' traffic costs one table lookup)
local routes = {}
function ns:OnAddon(prefix, fn)
    if routes[prefix] then
        local prev = routes[prefix]
        routes[prefix] = function(...) prev(...); fn(...) end
    else routes[prefix] = fn end
end
ns:On("CHAT_MSG_ADDON", function(prefix, ...)
    if issecretvalue and issecretvalue(prefix) then return end
    local fn = routes[prefix]
    if fn then fn(prefix, ...) end
end)

-- Collapse bursts of events into a single call.
local pending = {}
-- A value the game hides from addons (names/GUIDs in instances) becomes nil: comparing,
-- indexing or concatenating a hidden value is an error.
-- For companion addons (plugins that extend Forgewise)
ForgewiseAPI = ns

function ns.Open(v)
    if v ~= nil and issecretvalue and issecretvalue(v) then return nil end
    return v
end

function ns:Debounce(key, delay, fn)
    if pending[key] then return end
    pending[key] = true
    C_Timer.After(delay, function()
        pending[key] = nil
        local t0 = evClock and evClock()
        local ok, err = pcall(fn)
        if not ok then geterrorhandler()(err) end
        if t0 and ns.perfNote then ns.perfNote("job:" .. key, evClock() - t0) end
    end)
end

function ns:MemoryKB()
    local upd = (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage) or UpdateAddOnMemoryUsage
    local get = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or GetAddOnMemoryUsage
    if not (upd and get) then return nil end
    pcall(upd)
    local ok, kb = pcall(get, "Forgewise")
    return ok and kb or nil
end

-- Loading screens: how long each took and how much of it was Forgewise's event handlers
ns.loadScreens = { n = 0, total = 0, fw = 0, fwMax = 0 }
local lsStart, lsFw
local function evTotal() local t = 0; for _, p in pairs(ns.evPerf) do t = t + p.total end; return t end
local lsFrame = CreateFrame("Frame")
pcall(lsFrame.RegisterEvent, lsFrame, "LOADING_SCREEN_ENABLED")
pcall(lsFrame.RegisterEvent, lsFrame, "LOADING_SCREEN_DISABLED")
lsFrame:SetScript("OnEvent", function(_, ev)
    if not evClock then return end
    if ev == "LOADING_SCREEN_ENABLED" then
        lsStart, lsFw = evClock(), evTotal()
    elseif lsStart then
        local ls = ns.loadScreens
        local fw = evTotal() - lsFw
        ls.n, ls.total, ls.fw = ls.n + 1, ls.total + (evClock() - lsStart), ls.fw + fw
        if fw > ls.fwMax then ls.fwMax = fw end
        lsStart = nil
    end
end)

-- Saved for the developer: the last session's timings (top 15 each), memory and loading screens
local function snapshotPerf()
    if not ns.db then return end
    local function top(t, n)
        local l = {}
        for k, p in pairs(t) do l[#l + 1] = { k, p.n, math.floor(p.total + 0.5), math.floor(p.max * 10 + 0.5) / 10 } end
        table.sort(l, function(a, b) return a[3] > b[3] end)
        local out = {}
        for i = 1, math.min(n, #l) do out[i] = ("%s n=%d total=%dms max=%.1fms"):format(l[i][1], l[i][2], l[i][3], l[i][4]) end
        return out
    end
    ns.db.perfLog = { v = ns.version, t = time(), mem = ns:MemoryKB(), loading = ns.loadScreens,
        events = top(ns.evPerf, 15), funcs = top(ns.perf, 15) }
end
ns:On("PLAYER_LOGOUT", snapshotPerf)

-- record a timing under a name (/fw perf), from code that isn't wrapped in ns:Timed
function ns.perfNote(name, dt)
    local p = ns.perf and ns.perf[name]
    if not ns.perf then return end
    if not p then p = { n = 0, total = 0, max = 0 }; ns.perf[name] = p end
    p.n, p.total = p.n + 1, p.total + dt
    if dt > p.max then p.max = dt end
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------
ns.readyFns = {}
function ns:WhenReady(fn) table.insert(self.readyFns, fn) end

ns.defaults = {
    ahCut = 0.05,             -- auction house cut on sales
    includeLearnable = true,  -- include trainer/vendor recipes you don't know yet
    ownedMatsFree = false,    -- treat mats in your bags as free (sunk cost)
    recoverValue = true,      -- skill-up cost nets out what the crafted item sells for
    maxPriceAgeDays = 14,     -- ignore Auctionator prices older than this
    ahShare = true,           -- share Auctionator prices with guild/group/friend addon users (same AH)
    ahPullMinutes = 30,       -- ask for missing/old prices this often (min 15: AH full-scan limit)
    versionCheck = true,      -- hello other addon users (version + name)
    friendsShare = true,      -- also hello/share with friends-list friends who have the addon (hidden whispers)
    levelLookahead = 0,       -- upgrades: allow items up to N levels above you
    -- Expected skill points per craft, by difficulty
    -- (0 = orange/optimal, 1 = yellow/medium, 2 = green/easy, 3 = gray/trivial)
    skillChance = { [0] = 1.0, [1] = 0.75, [2] = 0.25, [3] = 0 },
    -- Gear evaluation
    tooltipRoles = true,      -- DPS/Heal/Tank upgrade lines on item tooltips
    tankBlend = 0.35,         -- how much threat counts vs survival for tank scoring
    meleeHitCap = 8,          -- % hit where melee/ranged hit loses most value
    spellHitCap = 17,         -- % hit where spell hit loses most value
    defenseCap = 440,         -- defense where crit immunity is reached
    -- Profession window
    highlight = true,         -- mark recommended recipes in the recipe list
    trainerHighlight = true,  -- mark recommended recipes at profession trainers
    deTab = nil,              -- per character (ns.char.deTab); default: on if you have Enchanting
    setupPreviews = true,     -- setup wizard: show examples + descriptions
    showPanel = true,         -- "Forgewise picks" panel beside the profession window
    picksPerSection = 3,
    picksTab = "next",        -- picks panel tab: "next" (guide + Addon pick) | "profit" | "gear"
    listScope = "current",    -- full list: "current" profession or "all" combined
    -- Disenchant tab
    deSkillGate = false,      -- Forever: any skill can disenchant anything. Turn on to apply classic skill limits.
    deMinProfit = 0,          -- hide listings below this profit (copper)
    deValueAfterCut = true,   -- value materials after the 5% AH cut
    tooltipDE = nil,          -- per character (ns.char.tooltipDE); default: on if you have Enchanting
    upgradeGlow = true,
    minProfit = 500,          -- copper: profit picks below this are left out (default 5s)
    vendorMapButton = true,   -- map icon on picks for recipes a vendor sells
    vendorChatInfo = true,    -- chat line: vendor price, AH price, where
    vendorAskDirections = true, -- "Get directions?" prompt after the map icon
    vendorRecipePicks = true, -- count vendor recipes (at vendor price) in suggestions
    merchantGlow = true,      -- purple glow on suggested recipes while a vendor is open
    guides = true,            -- Forgewise route suggestions (purple)
    ourPicks = true,          -- the Addon pick: price-based skill-up suggestion (blue)
    pickUseful = true,        -- Addon pick favors commonly used crafts over slow-selling gear
    pickDisenchant = true,
    dropSounds = true,        -- sound when an epic/rare Bind-on-Equip item drops
    dropSoundEpic = true,
    dropSoundRare = true,
    -- Lookup drops
    dropLookup = true,        -- the whole feature (learning + window)
    dropButton = true,        -- on-screen button
    dropButtonAttach = true,  -- button sits on the target frame (off = free, draggable)
    dropShowAH = true, dropShowVendor = true, dropShowEV = true, -- value boxes
    dropQuestTab = false,     -- quest items tab (off = listed under Drops)
    dropOneTimeTab = true,    -- one-time drops, e.g. quest starters (off = hidden entirely)
    dropSessionTab = true,    -- (unused: session loot lives in /fw loot)
    dropDungeonTab = true,    -- Dungeon tab: bosses and dungeon-only drops (in instances)
    dropHighlight = true,     -- mark upgrades, recipe reagents, tracked items
    dropTooltip = true,       -- value per kill + worth-killing rating on mob tooltips
    dropBlend = false,        -- blend your own (and shared) loot into drop rates; off = bundled data only
    dropShare = true,         -- swap Forever drop counts with other addon users
    dropMinChance = 0.1,      -- hide drops rarer than this (%)
    dropFollowTarget = true,  -- the open window follows your target
    dropToast = true,         -- popup with the item when an epic/rare BoE drops
    dropSections = true,      -- drop window: rare drops on top, world drops at the bottom
    lifetimeLoot = true,      -- record everything you loot (Lifetime tab)
    travelRoutes = true,
    travelPolestar = true,    -- with Polestar installed, its arrow walks you there
    ahOutlierGuard = true,    -- ignore one-off overpriced AH listings      -- Ctrl + right-click the world map: fastest route there
    greensAtVendor = true,    -- green weapons/armor count at vendor price in AH value
    bisGlow = true,           -- BiS drops glow on the loot window / roll frames (needs AtlasLoot BiS ToolTip)
    bisGlowOffspec = true,    -- off-spec BiS drops glow too (pink / teal / silver)
    rollWindow = false,       -- small loot rolls window (/fw rolls); stays up once shown
    ahTracker = true,         -- Auctions page: your listings, sales, gold on the way
    lootTrackerQuests = true, -- session totals include quest gold + reward items
    lootTracker = false,      -- small on-screen window: AH and vendor value looted this session (minimap right-click or Settings)
    lifeGreys = false,        -- Lifetime tab: list grey items one by one (off = one "Grey items" row)
    wealth = true,            -- track gold, bags and bank for the Wealth page
    dropSoundEpicChoice = "epic_starfall", -- see LootSounds.CHOICES
    dropSoundRareChoice = "epic_radiant",
    jackpotSoundChoice = "sig_heroic",    -- tier 1 drop sound (see LootSounds.CHOICES)
    -- Roll luck meter
    rolls = true,             -- track /roll and loot rolls
    luckShown = false,
    luckSimple = true,        -- simple meter: current group's session luck only (detailed view in the hub)
    luckScope = "dungeon",    -- "dungeon" | "lifetime"
    luckMetric = "vsgroup",   -- default view: your luck % compared to your group
    luckAutoShow = false,     -- pop the meter open when someone rolls in a group
    luckLootValue = true,     -- luck meter: add up each player's looted item value
    luckGroupOnly = true,     -- show only you + your current party/raid
    streakPopups = true,      -- lucky / unlucky streak popups
    streakSound = true,       -- play a sound with them
    streakFx = true,          -- screen glow, sparks, rays / red pulse, shake, embers with them
    jackpotFx = true,         -- full-screen celebration + its own sound for tier 1 BoE epics
    jackpotMin = 3000000,     -- copper: any BoE epic worth this much at the AH counts as tier 1 (300g)
    dropRareMin = 0,          -- loot filter: rare BoEs alert from this AH value (0 = any)
    dropEpicMin = 0,          -- loot filter: epic BoEs alert from this AH value (0 = any)
    valuableStyle = "goldrush", -- drop style for valuable drops (DropStyles.lua); "custom" = Advanced
    styleAllDrops = false,    -- (before 1.0.59) use the drop style for epic alerts too; now style_epic
    style_tier1 = "standard", -- tier 1 alert: "standard" (the celebration), a drop style, or "custom"
    style_epic = "standard",  -- epic alert: "standard" (sound + epic popup), a drop style, or "custom"
    style_rare = "standard",  -- rare alert
    editAlert = "valuable",   -- the alert the Advanced tab is building
    dropBigValue = true,      -- loot filter: big alert for any tradeable drop (pets, rare items, any quality)
    dropBigValueMin = 500000, --   worth at least 50g (your own bar in every preset)
    dropValuable = false,     -- loot filter: alert for any tradeable item worth dropValuableMin
    dropValuableMin = 200000,
    lootPreset = "auto",      -- loot filter preset: auto (Leveling below 60, Endgame at 60) | leveling | endgame | custom
    dropUpgrades = true,      -- loot filter: usable upgrades for your specs alert (Big alert)
    bigUpgradeTier1 = true,   -- ...and big epic upgrades get the Tier 1 effect
    bigUpgradePct = 0.20,     -- what counts as big (20% better for one of your specs)
    streakWho = "me",         -- "me" | "group"
    watchAlerts = true,       -- popup when a tracked item drops
    mmrAccount = true,        -- account-wide Luck MMR (all your characters)
    mmrChar = true,           -- character Luck MMR (this character)
    mmrTooltip = true,        -- Luck MMR line on player tooltips
    mmrShare = true,          -- share my Luck MMR with other addon users (group/guild)
    mmrBoeMin = 200000,       -- copper: BoE loot rolls move Luck MMR from this AH value (20g)
    luckLocked = false,       -- lock the luck meter (no move/resize)
    -- Flight paths
    flightPins = true,        -- world map pins for unlearned flight paths
    flightNeutral = true,     -- include neutral flight masters (usable by both factions)
    -- Appearance (Theme.lua)
    theme = "ember",          -- "ember" | "moonwell" | "parchment" | "blizzard"
    accent = "look",          -- "look" = the theme's own, or a swatch key / "class"
    windowOpacity = 0.96,
    uiScale = 1,
    font = "game",
    reducedMotion = false,    -- no pulses, sweeps or pop-ins
    compactLuck = false,      -- luck meter: tighter rows
    compactDrops = false,     -- drop window: hide value boxes header text, tighter rows
    -- Hub + launcher
    minimap = true,           -- minimap button
    minimapAngle = 200,       -- degrees around the minimap
    -- Other addons (Integrations.lua)
    psUpgrades = "polestar",  -- Polestar installed: "polestar" (hide ours) | "ours" | "both"
    psDisenchant = "both",    -- "both" | "ours" | "polestar"
    psHideTracker = true,     -- Polestar installed: hide the game's quest tracker
    psGuides = "ours",        -- purple guide step in the profession window: "ours" | "off"       -- glow the upgrade % line (and item slot) when hovering gear
}

-- Disenchant options are per character: on by default only with Enchanting.
function ns:HasEnchanting()
    if GetProfessions and GetProfessionInfo then
        local p = { GetProfessions() }
        for i = 1, 6 do
            if p[i] then
                local name, _, _, _, _, _, skillLine = GetProfessionInfo(p[i])
                if skillLine == 333 or name == (C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName and C_TradeSkillUI.GetTradeSkillDisplayName(333)) or name == "Enchanting" then return true end
            end
        end
    end
    if ns.char and ns.char.professions then
        for name in pairs(ns.char.professions) do if tostring(name):find("Enchanting") then return true end end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            if GetSkillLineInfo(i) == "Enchanting" then return true end
        end
    end
    return false
end
function ns:DEOption(key)
    local v = ns.char and ns.char[key]
    if v ~= nil then return v end
    -- new installs: the Disenchant tab stays off for everyone until turned on in Settings
    if key == "deTab" and ns.settings.deTabAll == false then return false end
    if ns.settings[key] == false then return false end -- turned off account-wide before
    return ns:HasEnchanting()
end

-- Recommended settings for a brand-new install (1.0.65). Existing players keep theirs.
ns.FRESH_DEFAULTS = {
    deTabAll = false,          -- Disenchant tab on the Auction House: off for every character
    tooltipRoles = false,      -- gear upgrade lines on item tooltips: off
    upgradeGlow = false,
    streakPopups = false,      -- the luck meter's popups: off (roll tracking and Luck MMR keep running)
    watchAlerts = false,
    mmrTooltip = false,
    dropLookup = false,        -- drop window, bag button and mob ratings: off (loot tracking keeps running)
    dropDungeonTab = false,
    flightPins = false,        -- world map flight path pins: off
}

local function applyDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            applyDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

ns:On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    ForgewiseDB = ForgewiseDB or {}
    ForgewiseCharDB = ForgewiseCharDB or {}
    local db = ForgewiseDB
    -- A first install gets the simpler recommended setup (1.0.65). Anyone who already has
    -- saved settings keeps them exactly: defaults only fill settings that don't exist yet.
    local fresh = db.settings == nil or next(db.settings) == nil
    db.settings = db.settings or {}
    if fresh then
        for k, v in pairs(ns.FRESH_DEFAULTS) do db.settings[k] = v end
        db.settings.freshV2 = true
    end
    applyDefaults(db.settings, ns.defaults)
    ns.freshInstall = fresh
    db.trainer = db.trainer or {}            -- [recipeName] = { cost, req, skill, seen }
    db.vendorRecipes = db.vendorRecipes or {} -- [recipeName] = { cost, itemID, seen }
    db.vendorItems = db.vendorItems or {}     -- [itemID] = per-unit buy price at a merchant
    db.recipeItems = db.recipeItems or {}     -- [recipeName] = { id, itemName, req, observed, seen }
    db.deObs = db.deObs or {}                 -- ["band:quality:class"] = { n, mats = { [itemID] = qty } }
    ForgewiseCharDB.professions = ForgewiseCharDB.professions or {}
    ForgewiseCharDB.skipped = ForgewiseCharDB.skipped or {}   -- [normalized recipe name] = original name
    ns.db, ns.char, ns.settings = db, ForgewiseCharDB, db.settings
    if not db.settings.questTabV2 then        -- 1.0.50: Quest tab off by default; quest items fold into Drops
        db.settings.dropQuestTab = false
        db.settings.questTabV2 = true
    end
    if not db.settings.luckDefaultV2 then
        db.settings.luckMetric = "vsgroup"
        db.settings.luckDefaultV2 = true
    end
    -- v0.16.1 defaults: Starfall for epics, Radiant Bell for rares (only replaces the old untouched defaults)
    if not db.settings.soundDefaultsV2 then
        if db.settings.dropSoundEpicChoice == nil or db.settings.dropSoundEpicChoice == "epic_radiant" then db.settings.dropSoundEpicChoice = "epic_starfall" end
        if db.settings.dropSoundRareChoice == nil or db.settings.dropSoundRareChoice == "rare_silver" then db.settings.dropSoundRareChoice = "epic_radiant" end
        -- 1.0.24: Card Reveal became the tier 1 default (once; a later pick of the Fanfare sticks)
        if not db.settings.tier1RevealDefault then
            if db.settings.jackpotSoundChoice == nil or db.settings.jackpotSoundChoice == "jackpot" then db.settings.jackpotSoundChoice = "drop_reveal" end
            db.settings.tier1RevealDefault = true
        end
        db.settings.soundDefaultsV2 = true
    end
    -- 1.0.94: Heroic Brass becomes the tier 1 sound (once; picking another afterwards sticks)
    if not db.settings.tier1HeroicV1 then
        db.settings.jackpotSoundChoice = "sig_heroic"
        db.settings.tier1HeroicV1 = true
    end
    for _, fn in ipairs(ns.readyFns) do
        local ok, err = pcall(fn)
        if not ok then geterrorhandler()(err) end
    end
end)

---------------------------------------------------------------------------
-- Lightweight profiler (/fw perf): total/max ms per tracked function
---------------------------------------------------------------------------
ns.perf = ns.perf or {}
local clock = debugprofilestop or function() return GetTime() * 1000 end
function ns:Timed(name, fn, ...)
    local t0 = clock()
    local r1, r2, r3, r4 = fn(...)
    local dt = clock() - t0
    local p = ns.perf[name]
    if not p then p = { n = 0, total = 0, max = 0 }; ns.perf[name] = p end
    p.n, p.total = p.n + 1, p.total + dt
    if dt > p.max then p.max = dt end
    return r1, r2, r3, r4
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
ns.ACCENT = { 0.83, 0.64, 0.30 } -- muted gold

function ns:Print(...)
    print((ns.Theme.AC() .. "Forgewise|r:"), ...)
end

-- Compact money string: 12g 34s 5c, colored, with sign.
function ns:Money(copper, noColor)
    if copper == nil then return "|cff666666--|r" end
    local neg = copper < 0
    copper = math.floor(math.abs(copper) + 0.5)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local parts = {}
    if g > 0 then table.insert(parts, (noColor and "%dg" or "%d|cffd4a24cg|r"):format(g)) end
    if s > 0 or (g > 0 and c > 0) then table.insert(parts, (noColor and "%ds" or "%d|cffb0b0b0s|r"):format(s)) end
    if g == 0 and (c > 0 or #parts == 0) then table.insert(parts, (noColor and "%dc" or "%d|cffb87333c|r"):format(c)) end
    local out = table.concat(parts, " ")
    if neg then out = (noColor and "-" or "|cffe05555-|r") .. out end
    return out
end

-- Skipped recommendations (per character)
local function skipKey(name) return name and name:lower():gsub("[^%w]", "") end
function ns:IsSkipped(name) return name and ns.char and ns.char.skipped[skipKey(name)] ~= nil end
function ns:Skip(name)
    if not name then return end
    ns.char.skipped[skipKey(name)] = name
    ns:Print(("Skipped |cffffffff%s|r. It won't be recommended again (/fw unskip to undo)."):format(name))
    ns:RefreshAll()
end
function ns:RefreshAll()
    if ns.Highlight then ns.Highlight:Update(true) end
    if ns.Trainer and ns.Trainer.Update then ns.Trainer:Update() end
    if ns.UI and ns.UI:IsShown() then ns.UI:Refresh() end
end

function ns:StripCodes(text)
    if not text then return "" end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|n", " ")
    return text
end

local itemMemo = {}
function ns:ItemInfo(itemID)
    if not itemID then return end
    local memo = itemMemo[itemID]
    if memo then return memo end
    local name, link, quality, ilvl, reqLevel, _, _, _, equipLoc, icon, sellPrice, classID, subClassID, bindType =
        C_Item.GetItemInfo(itemID)
    if not name then
        ns.itemWaiting[itemID] = true
        C_Item.RequestLoadItemDataByID(itemID)
        return nil
    end
    memo = {
        name = name, link = link, quality = quality, ilvl = ilvl, reqLevel = reqLevel,
        equipLoc = equipLoc, icon = icon, sellPrice = sellPrice, classID = classID,
        subClassID = subClassID, bindType = bindType,
    }
    itemMemo[itemID] = memo -- item data is static for the session
    return memo
end

-- Item data arrives async; refresh the UI once things settle.
-- Only items Forgewise asked for count: other addons (and the AH) can fire this tens of
-- thousands of times a session.
ns.itemWaiting = {}
ns.itemVersion = 0
local arrivedFns = {}
function ns:OnItemArrived(fn) arrivedFns[#arrivedFns + 1] = fn end
ns:On("GET_ITEM_INFO_RECEIVED", function(itemID)
    if not (itemID and ns.itemWaiting[itemID]) then return end
    ns.itemWaiting[itemID] = nil
    ns.itemVersion = ns.itemVersion + 1
    ns:Debounce("iteminfo", 1.0, function()
        if ns.UI and ns.UI:IsShown() then ns.UI:Refresh() end
    end)
    for i = 1, #arrivedFns do arrivedFns[i](itemID) end
end)

---------------------------------------------------------------------------
-- Slash command + addon compartment
---------------------------------------------------------------------------
SLASH_WOWFORDUMMIES1 = "/fw"
SLASH_WOWFORDUMMIES2 = "/forgewise"
SLASH_WOWFORDUMMIES3 = "/wfd"   -- old name, kept so muscle memory still works
SLASH_WOWFORDUMMIESLUCK1 = "/luck"
SLASH_WOWFORDUMMIESDROPS1 = "/drops"
SlashCmdList.WOWFORDUMMIESDROPS = function(msg)
    SlashCmdList.WOWFORDUMMIES("drops " .. (msg or ""))
end
SlashCmdList.WOWFORDUMMIESLUCK = function(msg)
    SlashCmdList.WOWFORDUMMIES("luck " .. (msg or ""))
end
SlashCmdList.WOWFORDUMMIES = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    local cmd, arg = msg:match("^(%S+)%s*(.*)$")
    local s = ns.settings
    if cmd == "buy" or cmd == "vendor" then
        if not arg or arg == "" then ns:Print("/fw buy <recipe name> — where to buy it, prices and directions"); return end
        if ns.RecipeVendors then ns.RecipeVendors:Show(arg) end
        return
    elseif cmd == "dropcheck" then
        if ns.DropsUI and ns.DropsUI.Diagnose then ns.DropsUI:Diagnose() end
        return
    elseif cmd == "route" then
        if ns.Travel then ns.Travel:Clear(); ns:Print("Route cleared. Ctrl + right-click the world map for a new one.") end
        return
    elseif cmd == "rolls" then
        if ns.RollWatch then
            ns.RollWatch:Toggle()
            ns:Print("Loot rolls window " .. (ns.RollWatch:Enabled() and "shown. It stays up until you close it or type /fw rolls again." or "hidden."))
        end
        return
    elseif cmd == "perf" then
        ns:PerfReport(tonumber(arg) or 10)
        return
    elseif cmd == "ahlog" then
        if ns.Auctions then ns.Auctions:PrintLog(tonumber(arg) or 25) end
        return
    elseif cmd == "tracker" or cmd == "session" then
        if ns.LootTracker then
            ns.LootTracker:Toggle()
            ns:Print("Session loot window " .. (ns.LootTracker:Enabled() and "shown." or "hidden. /fw tracker brings it back."))
        end
        return
    elseif cmd == "partyprices" or cmd == "pp" then
        if ns.Hub then ns.Hub:Open("auction") end
        if ns.PriceShare then
            local n, why = ns.PriceShare:PullParty()
            if n > 0 then ns:Print("Asked your group for " .. n .. " prices.")
            elseif why == "nogroup" then ns:Print("You're not in a group.")
            elseif why == "blocked" then ns:Print("Addons can't trade prices inside a dungeon.")
            elseif why == "current" then ns:Print("Your prices are already from today.")
            elseif why == "cooldown" then ns:Print("You just asked. Try again in 30 seconds.") end
        end
    elseif cmd == "dungeon" or cmd == "dungeons" then
        if ns.DropsUI.DungeonLoot() then ns.DropsUI:OpenTab("dungeon")
        else ns:Print("You're not in a dungeon or raid Forgewise knows. The Dungeon tab appears in the drop window when you're inside one.") end
    elseif cmd == "drops" or cmd == "drop" then
        if arg and arg ~= "" then
            ns.DropsUI:ToggleSearch(true)
            local F = _G.WoWForDummiesDrops
            if F then F.search:SetText(arg); ns.DropsUI:Refresh() end
        else
            ns.DropsUI:Toggle()
        end
    elseif cmd == "bug" or cmd == "report" then
        ns.BugReport:Open()
    elseif cmd == "filter" or cmd == "lootfilter" then
        ns.LootFilter:Toggle()
    elseif cmd == "fx" then
        local which = (arg or ""):lower()
        if which == "unlucky" then ns.Streaks:Test("unlucky", 3)
        elseif which == "lucky" then ns.Streaks:Test("lucky", 3)
        elseif which == "epic" or which == "rare" then
            local link = which == "epic" and "|cffa335ee|Hitem:810::::::::60:::::::|h[Hammer of the Northern Wind]|h|r"
                or "|cff0070dd|Hitem:2879::::::::30:::::::|h[Antipodean Rod]|h|r"
            ns.LootSounds:Play(which); ns.LootSounds:Toast(which, link)
        elseif which == "jackpot" or which == "tier1" then ns.LootSounds:TestJackpot()
        elseif which == "clear" or which == "stop" then
            ns.FX:ClearAll(); if ns.LootSounds.EndJackpot then ns.LootSounds:EndJackpot(0.1) end
            ns:Print("Effects cleared.")
        elseif which == "status" then
            ns:Print("Last effect error:", ns.FX.lastError or "none")
        else ns:Print("/fw fx lucky | unlucky | rare | epic | jackpot  - preview the effects;  /fw fx clear - stop them;  /fw fx status - last error") end
    elseif cmd == "sounds" then
        local sub, which = (arg or ""):match("^(%S*)%s*(%S*)")
        if sub == "test" and (which == "jackpot" or which == "tier1") then ns.LootSounds:Test("tier1")
        elseif sub == "test" then ns.LootSounds:Test(which)
        elseif sub == "sim" or sub == "simulate" then ns.LootSounds:Simulate(which ~= "" and which or "epic")
        elseif sub == "help" or sub == "custom" then ns.Setup:OpenSoundGuide()
        elseif sub == "epic" then s.dropSoundEpic = not (s.dropSoundEpic ~= false); ns:Print("Epic BoE drop sound:", tostring(s.dropSoundEpic))
        elseif sub == "rare" then s.dropSoundRare = not (s.dropSoundRare ~= false); ns:Print("Rare BoE drop sound:", tostring(s.dropSoundRare))
        else s.dropSounds = not (s.dropSounds ~= false); ns:Print("BoE drop sounds:", tostring(s.dropSounds)) end
    elseif cmd == "export" then
        ns.Backup:OpenExport()
    elseif cmd == "import" then
        if arg == "undo" then ns.Backup:Undo() else ns.Backup:OpenImport() end
    elseif cmd == "setup" then
        ns.Setup:Open()
    elseif cmd == "specs" then
        ns.Setup:Open("specs")
    elseif cmd == "detab" then
        if arg == "on" or arg == "off" then ns.char.deTab = (arg == "on") end
        ns:Print("Disenchant tab (this character):", tostring(ns:DEOption("deTab")), "· Enchanting:", tostring(ns:HasEnchanting()))
        ns:Print("Status:", ns.Disenchant and ns.Disenchant.tabStatus or "?")
    elseif cmd == "lookahead" and tonumber(arg) then
        s.levelLookahead = tonumber(arg); ns:Print("Upgrade level lookahead:", s.levelLookahead)
    elseif cmd == "age" and tonumber(arg) then
        s.maxPriceAgeDays = tonumber(arg); ns:Print("Max price age (days):", s.maxPriceAgeDays)
        if ns.ResetPriceCache then ns:ResetPriceCache() end
    elseif cmd == "owned" then
        s.ownedMatsFree = not s.ownedMatsFree; ns:Print("Owned mats count as free:", tostring(s.ownedMatsFree))
    elseif cmd == "recover" then
        s.recoverValue = not s.recoverValue; ns:Print("Skill-up cost nets resale value:", tostring(s.recoverValue))
    elseif cmd == "tankblend" and tonumber(arg) then
        s.tankBlend = math.max(0, math.min(1, tonumber(arg))); ns:Print("Tank threat weight:", s.tankBlend)
    elseif cmd == "hitcap" then
        local kind, n = arg:match("^(%a+)%s+(%d+%.?%d*)$")
        if kind == "melee" then s.meleeHitCap = tonumber(n) elseif kind == "spell" then s.spellHitCap = tonumber(n) end
        ns:Print(("Hit caps: melee %s%%, spell %s%%"):format(s.meleeHitCap, s.spellHitCap))
    elseif cmd == "casterspec" then
        if arg == "" or arg == "auto" then s.casterSpec = nil else s.casterSpec = arg end
        if ns.Gear and ns.Gear.Invalidate then ns.Gear.Invalidate() end
        local _, name = ns.Gear:DPSSchools()
        ns:Print("Spell schools scored for:", name or "auto", s.casterSpec and "(manual)" or "(auto)")
    elseif cmd == "stats" then
        if ns.Gear then ns.Gear:PrintPriorities() end
        return
    elseif cmd == "tooltip" then
        s.tooltipRoles = not s.tooltipRoles; ns:Print("Role lines on tooltips:", tostring(s.tooltipRoles))
    elseif cmd == "panel" then
        s.showPanel = not s.showPanel; ns:Print("Picks panel:", tostring(s.showPanel))
        if ns.Highlight then ns.Highlight:Update(true) end
    elseif cmd == "panelreset" then
        s.picksOffset = nil; ns:Print("Picks panel position reset.")
        if ns.Highlight then ns.Highlight:PlacePanel() end
    elseif cmd == "highlight" then
        s.highlight = not s.highlight; ns:Print("Recipe highlighting:", tostring(s.highlight))
        if ns.Highlight then ns.Highlight:Update(true) end
    elseif cmd == "degate" then
        s.deSkillGate = not s.deSkillGate; ns:Print("Disenchant skill gate (classic limits):", tostring(s.deSkillGate))
        if ns.Disenchant and ns.Disenchant.panel and ns.Disenchant.panel:IsShown() then ns.Disenchant.panel:Render() end
    elseif cmd == "glow" then
        s.upgradeGlow = not s.upgradeGlow; ns:Print("Upgrade glow on hover:", tostring(s.upgradeGlow))
    elseif cmd == "detooltip" then
        ns.char.tooltipDE = not ns:DEOption("tooltipDE"); ns:Print("Disenchant value on tooltips (this character):", tostring(ns.char.tooltipDE))
    elseif cmd == "minprofit" then
        local g, s = (arg or ""):match("^(%d*%.?%d*)g?%s*(%d*)s?$")
        local copper = tonumber(arg or "") and tonumber(arg) * 100 or nil   -- plain number = silver
        if not copper and arg and arg:find("g") then copper = math.floor((tonumber(g) or 0) * 10000 + (tonumber(s) or 0) * 100) end
        if not copper and arg and arg:find("s") then copper = (tonumber(arg:match("(%d+)")) or 0) * 100 end
        if copper then ns.settings.minProfit = copper; ns:RefreshAll() end
        ns:Print("Minimum profit to suggest: " .. ((ns.settings.minProfit or 500) == 0 and "any" or ns:Money(ns.settings.minProfit or 500, true)) .. "  (/fw minprofit 5s, 1g, 2g50s)")
        return
    elseif cmd == "deminprofit" and tonumber(arg) then
        s.deMinProfit = math.floor(tonumber(arg) * 10000); ns:Print("Disenchant min profit:", ns:Money(s.deMinProfit))
    elseif cmd == "reset" then
        wipe(ns.char.professions); ns:Print("Cleared cached recipes for this character. Open your professions to rescan.")
    elseif cmd == "luck" then
        local M = ns.LuckMeter
        if arg == "auto" then
            s.luckAutoShow = not s.luckAutoShow; ns:Print("Luck meter opens automatically on group rolls:", tostring(s.luckAutoShow))
        elseif arg == "reset" then
            ns.Rolls:ResetDungeon(ns.Rolls:DungeonName(), nil); ns:Print("Session roll tally reset.")
        elseif arg == "wipe confirm" then
            ns.db.rolls.lifetime = {}; ns.Rolls:Changed(); ns:Print("All-character roll stats wiped.")
        elseif arg == "wipe character confirm" then
            ns.Rolls:WipeCharacter(); ns:Print("This character's roll stats wiped.")
        elseif arg == "session" or arg == "dungeon" or arg == "character" or arg == "lifetime" then
            s.luckScope = (arg == "session") and "dungeon" or arg
            if M then M:Show(); s.luckShown = true; M:Render() end
        elseif arg == "popups" then
            s.streakPopups = not s.streakPopups; ns:Print("Streak popups:", s.streakPopups and "on" or "off")
        elseif arg == "sound" then
            s.streakSound = not s.streakSound; ns:Print("Streak popup sound:", s.streakSound and "on" or "off")
        elseif arg == "streaks group" or arg == "streaks me" then
            s.streakWho = arg:match("(%a+)$"); ns:Print("Streak popups for:", s.streakWho == "group" and "you and your group" or "you only")
        elseif arg == "test" or arg == "test lucky" or arg == "test unlucky" then
            ns.Streaks:Test(arg:find("unlucky") and "unlucky" or "lucky")
        elseif arg == "names" then
            -- show how the client names your group in each place, to check matching
            local units = { "player" }
            for i = 1, 4 do if UnitExists("party" .. i) then units[#units + 1] = "party" .. i end end
            for _, u in ipairs(units) do
                ns:Print(("%s: UnitName=%s  full=%s"):format(u, tostring(UnitName(u)), tostring(GetUnitName and GetUnitName(u, true))))
            end
            local seen = {}
            for n in pairs(ns.Rolls:Scope("dungeon")) do seen[#seen + 1] = n end
            ns:Print("Names recorded this session: " .. (#seen > 0 and table.concat(seen, ", ") or "none"))
        elseif arg == "debug" then
            s.luckDebug = not s.luckDebug
            ns:Print("Luck debug (prints what each loot line was counted as):", tostring(s.luckDebug))
        elseif arg == "lock" then
            if M then M:SetLocked(not s.luckLocked) end
        elseif arg == "mmr" or arg:match("^mmr ") then
            local which = arg:match("^mmr (%a+)")
            if which == "account" then s.mmrAccount = (s.mmrAccount == false); ns:Print("Account-wide Luck MMR:", tostring(s.mmrAccount))
            elseif which == "character" or which == "char" then s.mmrChar = (s.mmrChar == false); ns:Print("Character Luck MMR:", tostring(s.mmrChar))
            else
                local me = UnitName("player")
                local lines = ns.MMR:Lines(me)
                if #lines == 0 then ns:Print("Luck MMR is off. /luck mmr account · /luck mmr character to turn on.") end
                for _, l in ipairs(lines) do ns:Print(l[1] .. ": " .. l[2]) end
            end
            if M then M:Render() end
        elseif arg == "share" then
            s.mmrShare = not s.mmrShare; ns:Print("Share Luck MMR with other addon users:", tostring(s.mmrShare))
        elseif arg == "report" or arg == "announce" or (arg or ""):match("^announce ") or (arg or ""):match("^report ") then
            local to = (arg or ""):match("^%a+%s+(%a+)")
            local map = { party = "group", raid = "group", group = "group", guild = "guild", say = "say", me = "self", self = "self" }
            if M then M:Report(to and map[to:lower()] or nil) end
        elseif M then
            M:Toggle()
        end
        return
    elseif cmd == "why" then
        if ns.Highlight then ns.Highlight:Explain() end
        return
    elseif cmd == "ours" then
        s.ourPicks = not s.ourPicks
        ns:Print("Addon pick (blue):", s.ourPicks and "on" or "off (guide only)")
        ns:RefreshAll()
        return
    elseif cmd == "skip" and arg ~= "" then
        ns:Skip(arg)
        return
    elseif cmd == "unskip" then
        local n = 0
        for k, name in pairs(ns.char.skipped) do
            if arg == "" or arg == "all" or k == arg:gsub("[^%w]", "") then ns.char.skipped[k] = nil; n = n + 1 end
        end
        ns:Print(("Restored %d skipped recommendation(s)."):format(n))
        ns:RefreshAll()
        return
    elseif cmd == "skipped" then
        local names = {}
        for _, name in pairs(ns.char.skipped) do table.insert(names, name) end
        table.sort(names)
        ns:Print(#names == 0 and "Nothing skipped." or ("Skipped: " .. table.concat(names, ", ")))
        return
    elseif cmd == "guide" then
        if arg == "" then
            s.guides = not s.guides; ns:Print("Route suggestions:", tostring(s.guides))
            if ns.Highlight then ns.Highlight:Update(true) end
        else
            -- /fw guide <profession>: print the route around your skill
            local prof
            for name in pairs(ns.Guides.ROUTES) do if name:lower() == arg then prof = name end end
            local p = prof and ns.char.professions[prof]
            local skill = p and p.skill or 1
            if not prof then ns:Print("Guides: Alchemy, Blacksmithing, Cooking, Enchanting, Engineering, First Aid, Leatherworking, Tailoring"); return end
            ns:Print(("%s (skill %d) — %s"):format(prof, skill, ns.Guides.SOURCE))
            for k = 0, 3 do
                local st = ns.Guides:Step(prof, skill, k)
                if st then
                    ns:Print(("  %s%d-%d: %s%s|r  |cff888888%s|r"):format(k == 0 and "|cffba73ff> " or "  ", st.from, st.to,
                        st.recipe or st.note, st.crafts and (" x" .. st.crafts) or "", ns.Guides:SourceText(st)))
                end
            end
        end
        return
    elseif cmd == "fp" then
        if arg == "map" then
            s.flightPins = not s.flightPins; ns:Print("Unlearned flight path pins:", tostring(s.flightPins))
        elseif arg == "neutral" then
            s.flightNeutral = not s.flightNeutral; ns:Print("Include neutral flight masters:", tostring(s.flightNeutral))
        elseif ns.Flight then
            ns.Flight:Print()
        end
        if ns.Flight then ns.Flight:Refresh() end
        return
    elseif cmd == "trainer" then
        if ns.Trainer then ns.Trainer:Debug() end
        return
    elseif cmd == "perf" then
        local list = {}
        for k, p in pairs(ns.perf) do table.insert(list, { k, p }) end
        table.sort(list, function(a, b) return a[2].total > b[2].total end)
        if #list == 0 then ns:Print("No timings yet.") end
        for _, e in ipairs(list) do
            local p = e[2]
            ns:Print(("%-18s %5d calls · avg %.2f ms · max %.1f ms · total %.0f ms"):format(e[1], p.n, p.total / p.n, p.max, p.total))
        end
        local ev = {}
        for k, p in pairs(ns.evPerf or {}) do table.insert(ev, { k, p }) end
        table.sort(ev, function(a, b) return a[2].total > b[2].total end)
        if #ev > 0 then ns:Print("Events (all Forgewise handlers together), busiest first:") end
        for i = 1, math.min(8, #ev) do
            local p = ev[i][2]
            ns:Print(("  %-28s %6d · avg %.3f ms · max %.1f ms · total %.0f ms"):format(ev[i][1], p.n, p.total / p.n, p.max, p.total))
        end
        local mem = ns:MemoryKB()
        if mem then ns:Print(("Memory: %.1f MB"):format(mem / 1024)) end
        local ls = ns.loadScreens
        if ls and ls.n > 0 then
            ns:Print(("Loading screens: %d · Forgewise's share avg %.0f ms, max %.0f ms (whole screen avg %.1f s)"):format(ls.n, ls.fw / ls.n, ls.fwMax, ls.total / ls.n / 1000))
        end
        if arg == "reset" then wipe(ns.perf); wipe(ns.evPerf); ns.loadScreens = { n = 0, total = 0, fw = 0, fwMax = 0 }; ns:Print("Timings reset.") end
        return
    elseif cmd == "help" then
        ns:Print("/fw — dashboard (loot, wealth, luck, professions, gear, flight paths) · /fw settings — all settings · /fw list — profession list")
        ns:Print("/fw loot — everything you've looted, best first · /fw wealth — gold and item value · /fw lifetime — loot in the drop window")
        ns:Print("/fw tracker — show or hide the small session loot window (gold, AH and vendor value)")
        ns:Print("/fw perf — how much of each frame every addon takes")
        ns:Print("/fw rolls — show or hide the small loot rolls window (what's being rolled for, who needed)")
        ns:Print("Ctrl + right-click the world map — fastest route there (/fw route clears it)")
        ns:Print("/fw peers — other addon users and their versions · /fw peers check — ask your guild/group")
        ns:Print("/fw find <word> — search settings · /fw theme <look> — ember, moonwell, parchment, blizzard")
        ns:Print("/fw setup — run the setup again · /fw specs — pick the specs upgrades are scored for")
        ns:Print("/fw drops — lookup drops for your target · /fw drops <item> — which mobs drop it")
        ns:Print("/fw sounds [epic|rare] — toggle BoE drop sounds · /fw sounds test epic|rare — hear them · /fw sounds help — use your own")
        ns:Print("/fw export — backup code for your settings and history · /fw import [undo] — restore one")
        ns:Print("/fw lookahead <n> — show upgrades up to n levels above you")
        ns:Print("/fw age <days> — ignore Auctionator prices older than this")
        ns:Print("/fw owned — toggle treating bag mats as free")
        ns:Print("/fw recover — toggle netting resale value out of skill-up cost")
        ns:Print("/fw stats — your stat priorities per role")
        ns:Print("/fw casterspec fire|frost|arcane|affliction|demonology|destruction|elemental|auto — which spell schools count")
        ns:Print("/fw tankblend <0-1> — how much threat counts in tank scoring (default 0.35)")
        ns:Print("/fw hitcap melee|spell <n> — hit % where hit loses value")
        ns:Print("/fw tooltip | panel | highlight — toggle those features")
        ns:Print("/fw panelreset — move the picks panel back to its default spot")
        ns:Print("/fw degate — toggle classic skill limits on the Disenchant tab")
        ns:Print("/fw buy <recipe> — where to buy a recipe, vendor and AH price, directions")
        ns:Print("/fw minprofit <5s|1g> — smallest profit worth suggesting for crafts")
        ns:Print("/fw deminprofit <gold> — hide disenchant listings below this profit")
        ns:Print("/luck — roll luck meter · /luck dungeon|character|lifetime · /luck auto | reset | report")
        ns:Print("/luck wipe character confirm · /luck wipe confirm (all characters)")
        ns:Print("/luck popups | sound | streaks me|group | test [lucky|unlucky] — streak popups")
        ns:Print("/luck lock · /luck mmr [account|character] · /luck share — lock, MMR (toggle each), sharing")
        ns:Print("/luck debug — show how loot rolls are being read · /luck names — how your group's names are matched")
        ns:Print("/fw why — explain what's highlighted in the open profession window")
        ns:Print("/fw ours — turn the Addon pick (blue) on/off (guide-only mode)")
        ns:Print("/fw skip <recipe> · /fw unskip [recipe|all] · /fw skipped — manage skipped picks (or right-click a pick)")
        ns:Print("/fw guide — toggle route suggestions; /fw guide tailoring — show the route at your skill")
        ns:Print("/fw fp — list unlearned flight paths on this continent (fp map / fp neutral to toggle)")
        ns:Print("/fw trainer — explain what the trainer highlight found (open a trainer first)")
        ns:Print("/fw glow — toggle the upgrade glow when hovering gear")
        ns:Print("/fw detooltip — toggle the Disenchant value line on tooltips (hold Shift for odds)")
        ns:Print("/fw reset — clear cached recipes")
        return
    elseif cmd == "wealth" or cmd == "gold" then
        if ns.Hub then ns.Hub.lootTab = "wealth"; ns.Hub:Open("loot") end
        return
    elseif cmd == "peers" or cmd == "users" or cmd == "version" then
        if not ns.Peers then return end
        if arg == "check" then
            local ok, why = ns.Peers:Check(true)
            ns:Print(ok and "Asked your guild/group. Run /fw peers again in ~10 seconds." or ("Can't check: " .. tostring(why)))
        else ns.Peers:PrintList() end
        return
    elseif cmd == "loot" then
        if ns.Hub then ns.Hub.lootTab = (arg == "players" and "players") or "loot"; ns.Hub:Open("loot") end
        return
    elseif cmd == "lifetime" or cmd == "life" then
        if ns.DropsUI then ns.DropsUI.lifeAll, ns.DropsUI.lifeMob = true, nil; ns.DropsUI:OpenTab("life") end
        return
    elseif cmd == "list" then
        if ns.UI then ns.UI:Toggle() end
        return
    elseif cmd == "options" or cmd == "config" or cmd == "settings" then
        if ns.Hub then ns.Hub:Open(arg ~= "" and arg or "general") end
        return
    elseif cmd == "hub" or cmd == "dashboard" then
        if ns.Hub then ns.Hub:Open("home") end
        return
    elseif cmd == "find" or cmd == "search" then
        if ns.Hub then ns.Hub:SetQuery(arg) end
        return
    elseif cmd == "theme" then
        local key = arg ~= "" and arg or nil
        if key and ns.Theme.LOOKS[key] then ns.settings.theme = key; ns.Theme:Refresh(); ns:Print("Look: " .. ns.Theme.LOOKS[key].name)
        else ns:Print("/fw theme ember | moonwell | parchment | blizzard") end
        return
    else
        if ns.Hub then ns.Hub:Toggle() elseif ns.UI then ns.UI:Toggle() end
        return
    end
    if ns.UI and ns.UI:IsShown() then ns.UI:Refresh() end
end

function WoWForDummies_OnCompartmentClick()
    if ns.Hub then ns.Hub:Toggle() elseif ns.UI then ns.UI:Toggle() end
end

-- /fw perf: how much of each frame your addons take (the game's own addon profiler)
function ns:PerfReport(top)
    local P = C_AddOnProfiler
    if not (P and P.GetAddOnMetric) or (P.IsEnabled and not P.IsEnabled()) then
        ns:Print("The game's addon profiler isn't available on this client.")
        return
    end
    local M = Enum and Enum.AddOnProfilerMetric or {}
    local RECENT, PEAK = M.RecentAverageTime or 1, M.PeakTime or 4
    local app = P.GetApplicationMetric and P.GetApplicationMetric(RECENT) or 0
    local all = P.GetOverallMetric and P.GetOverallMetric(RECENT) or 0
    local rows = {}
    local n = (C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns()) or 0
    for i = 1, n do
        local name = C_AddOns.GetAddOnInfo(i)
        if name and C_AddOns.IsAddOnLoaded(name) then
            local ok, v = pcall(P.GetAddOnMetric, name, RECENT)
            local ok2, pk = pcall(P.GetAddOnMetric, name, PEAK)
            if ok and v then rows[#rows + 1] = { name, v, ok2 and pk or 0 } end
        end
    end
    table.sort(rows, function(a, b) return a[2] > b[2] end)
    local fps = app > 0 and (" (about %d fps)"):format(math.floor(1000 / app + 0.5)) or ""
    ns:Print(("Frame time %.1f ms%s. All addons: %.2f ms per frame (%d%%)."):format(app, fps, all, app > 0 and math.floor(all / app * 100 + 0.5) or 0))
    for i = 1, math.min(top or 10, #rows) do
        local r = rows[i]
        ns:Print(("  %-26s %.2f ms per frame, worst spike %.0f ms"):format(r[1], r[2], r[3]))
    end
end
