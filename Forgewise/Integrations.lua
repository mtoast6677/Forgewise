-- Forgewise: other addons
--
-- Polestar Guides overlaps with a few of our features. When it's loaded the
-- user picks who handles each one (Hub > Integrations); by default we defer to
-- Polestar for upgrade lines on item tooltips and keep both disenchant lines
-- (theirs names the materials, ours prices them).
local _, ns = ...
local I = {}
ns.Integrations = I

local function loaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) and true or false end
    if IsAddOnLoaded then return IsAddOnLoaded(name) and true or false end
    return false
end
I.IsLoaded = loaded

I.ADDONS = {
    { key = "polestar", name = "Polestar", addon = "Polestar", what = "Leveling guides, gear advice and quality-of-life tooltips." },
    { key = "auctionator", name = "Auctionator", addon = "Auctionator", what = "Auction prices. Profit, skill-up cost, disenchant and drop values all come from it." },
    { key = "tomtom", name = "TomTom", addon = "TomTom", what = "Waypoint arrow. Flight path pins add a waypoint on click when it's loaded." },
}

-- Choices shown on the Integrations page. value = settings key, options = { value, label, desc }
I.CHOICES = {
    { key = "psUpgrades", label = "Upgrade lines on item tooltips", needs = "polestar", options = {
        { "polestar", "Polestar", "Hide our DPS/Heal/Tank lines and the upgrade glow. Polestar's gear advice shows instead." },
        { "ours", "Forgewise", "Show our lines (scored for the specs you picked). Polestar's lines still show unless you turn them off there." },
        { "both", "Both", "Show ours alongside Polestar's." },
    } },
    { key = "psDisenchant", label = "Disenchant on tooltips", needs = "polestar", options = {
        { "both", "Both", "Polestar names the materials; ours adds what they're worth at the Auction House." },
        { "ours", "Forgewise", "Only our value line." },
        { "polestar", "Polestar", "Hide our value line." },
    } },
    { key = "psGuides", label = "Profession guide (purple)", needs = "polestar", options = {
        { "ours", "Keep ours", "The purple route step stays in the profession window." },
        { "off", "Turn ours off", "Use Polestar's crafting guide instead. The blue Addon pick is unaffected." },
    } },
}

function I:Has(key)
    for _, a in ipairs(I.ADDONS) do if a.key == key then return loaded(a.addon) end end
    return false
end

-- Should our upgrade lines show?
function I:OurUpgrades()
    if not I:Has("polestar") then return true end
    return (ns.settings.psUpgrades or "polestar") ~= "polestar"
end

function I:OurDisenchant()
    if not I:Has("polestar") then return true end
    return (ns.settings.psDisenchant or "both") ~= "polestar"
end

function I:OurGuides()
    if not I:Has("polestar") then return true end
    return (ns.settings.psGuides or "ours") ~= "off"
end

---------------------------------------------------------------------------
-- Hide the game's quest tracker while Polestar (which has its own guide) is loaded.
-- Same approach as Polestar's and Questie's option: hide it, and hide it again
-- whenever the game shows it. Turning it off hands the frame back to the game.
-- Never in combat if something made the tracker protected, and not with the
-- gamepad interface (its HUD navigation starts at the tracker).
---------------------------------------------------------------------------
local trackerHidden, trackerHooked, trackerQueued = false, false, false

function I:WantTrackerHidden()
    return I:Has("polestar") and ns.settings.psHideTracker ~= false
        and not (C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("GamePadEnable") == "1")
end

local function applyTracker()
    local f = ObjectiveTrackerFrame
    if not (f and f.Hide) then return end
    if I:WantTrackerHidden() then
        if not trackerHooked then
            trackerHooked = true
            f:HookScript("OnShow", function() if trackerHidden then I:ApplyTracker() end end)
        end
        trackerHidden = true
        if f:IsShown() then f:Hide() end
    elseif trackerHidden then
        trackerHidden = false
        if f.Update then pcall(f.Update, f) else f:Show() end
    end
end

function I:ApplyTracker()
    local f = ObjectiveTrackerFrame
    if f and f.IsProtected and f:IsProtected() and InCombatLockdown() then
        trackerQueued = true   -- wait for the end of combat
        return
    end
    applyTracker()
end

function I:TrackerHidden() return trackerHidden end

ns:On("PLAYER_REGEN_ENABLED", function()
    if trackerQueued then trackerQueued = false; I:ApplyTracker() end
end)
ns:On("PLAYER_ENTERING_WORLD", function()
    if ns.db then C_Timer.After(1, function() I:ApplyTracker() end) end
end)
if EventUtil and EventUtil.ContinueOnAddOnLoaded then
    EventUtil.ContinueOnAddOnLoaded("Blizzard_ObjectiveTracker", function() if ns.db then I:ApplyTracker() end end)
end

-- One-time note the first time we notice Polestar
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if not (isLogin or isReload) or not ns.db or ns.db.psNoted then return end
    C_Timer.After(6, function()
        if I:Has("polestar") and not ns.db.psNoted then
            ns.db.psNoted = true
            ns:Print("Polestar found: its upgrade lines show on item tooltips instead of ours, and the game's quest tracker is hidden. Change either in " .. ns.Theme.AC() .. "/fw settings|r > Integrations.")
        end
    end)
end)
