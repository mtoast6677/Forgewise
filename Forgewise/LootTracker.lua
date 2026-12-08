-- Forgewise: small on-screen loot tracker
--
-- Shows what you've looted this session: AH value and vendor value (both include coins),
-- with gold per hour. Reads the same session as Loot > Session in /fw, so it resets after
-- 30+ minutes logged out, or with a right-click.
--
--   ns.settings.lootTracker   show the window (off by default: minimap right-click or Settings)
--   ns.db.lootTrackerPos      { point, x, y } where you dragged it
local _, ns = ...
local LT = {}
ns.LootTracker = LT

local F, ticker
local W = 150

local function duration(secs)
    secs = math.max(0, secs or 0)
    local h, m = math.floor(secs / 3600), math.floor(secs % 3600 / 60)
    if h > 0 then return h .. "h " .. m .. "m" end
    return m .. "m"
end

-- Session totals: copper, AH value, vendor value (both incl. coins), seconds, items looted
function LT:Totals()
    local D, LL = ns.Drops, ns.LootLog
    if not D then return 0, 0, 0, 0, 0 end
    local se = D:Session()
    local ah, ven = se.copper or 0, se.copper or 0
    if LL then ah, ven = LL:Totals({ copper = se.copper, items = se.items }) end
    local n = 0
    for _, q in pairs(se.items or {}) do n = n + q end
    return se.copper or 0, ah, ven, time() - (se.start or time()), n
end

local function row(parent, y, label)
    local l = ns.Theme:Text(parent, 10, "dim")
    l:SetPoint("TOPLEFT", 8, y); l:SetText(label)
    local v = ns.Theme:Text(parent, 11, "text", "RIGHT")
    v:SetPoint("TOPRIGHT", -8, y)
    return v
end

local function savePos()
    local p, _, _, x, y = F:GetPoint()
    ns.db.lootTrackerPos = { p, x, y }
end

local function build()
    local Th = ns.Theme
    F = CreateFrame("Frame", "ForgewiseLootTracker", UIParent, "BackdropTemplate")
    F:SetSize(W, 66)
    local pos = ns.db.lootTrackerPos
    if pos and pos[1] then F:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3])
    else F:SetPoint("TOP", UIParent, "TOP", 0, -24) end
    F:SetFrameStrata("MEDIUM")
    F:SetMovable(true); F:EnableMouse(true); F:RegisterForDrag("LeftButton")
    F:SetClampedToScreen(true)
    F:SetScript("OnDragStart", F.StartMoving)
    F:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos() end)
    Th:Window(F)
    F.title = Th:Text(F, 10, "accentHi"); F.title:SetPoint("TOPLEFT", 8, -6); F.title:SetText("Session loot")
    F.time = Th:Text(F, 10, "dim", "RIGHT"); F.time:SetPoint("TOPRIGHT", -22, -6)
    local close = Th:Close(F, function() LT:SetShown(false) end)
    close:SetSize(16, 16); close:ClearAllPoints(); close:SetPoint("TOPRIGHT", -2, -1)
    F.ah = row(F, -20, "AH value")
    F.ven = row(F, -33, "Vendor value")
    F.rate = Th:Text(F, 9, "dim"); F.rate:SetPoint("BOTTOMLEFT", 8, 7); F.rate:SetPoint("RIGHT", -34, 0)
    F.more = Th:Button(F, "List", 28, "ghost", 14)
    F.more:SetPoint("BOTTOMRIGHT", -4, 4)
    Th:Style(F.more.t, 9)
    F.more.tip = "Every item looted this session (Loot > Session in /fw)"
    F.more:SetScript("OnClick", function() LT:OpenDetails() end)
    F:SetScript("OnMouseUp", function(_, btn)
        if btn == "RightButton" then
            if ns.Drops then ns.Drops:ResetSession() end
            LT:Update()
        end
    end)
    F:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Session loot", 1, 1, 1)
        GameTooltip:AddLine("AH value: items at their AH price after the cut (vendor price if they can't be sold there), plus coins.", 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine("Vendor value: everything sold to a vendor, plus coins.", 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine("Drag to move · Right-click to reset · Turn off from the minimap button's right-click menu", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    F:SetScript("OnLeave", function() GameTooltip:Hide() end)
    F:SetScript("OnShow", function() LT:Update() end)
    F:Hide()
end

function LT:OpenDetails()
    if ns.Hub then ns.Hub.lootTab = "session"; ns.Hub:Open("loot") end
end

function LT:Update()
    if not F or not F:IsShown() then return end
    local copper, ah, ven, secs, n = LT:Totals()
    local hours = math.max(secs, 60) / 3600
    F.time:SetText(duration(secs))
    F.ah:SetText(ns:Money(ah))
    F.ven:SetText(ns:Money(ven))
    F.rate:SetText(n .. " item" .. (n == 1 and "" or "s") .. " · " .. ns:Money(ah / hours, true) .. "/h AH")
end

function LT:Enabled() return ns.settings and ns.settings.lootTracker ~= false end

-- Show or hide the window and remember the choice
function LT:SetShown(on)
    ns.settings.lootTracker = on and true or false
    LT:Apply()
end

function LT:Toggle() LT:SetShown(not LT:Enabled()) end

function LT:Apply()
    if not ns.db then return end
    if LT:Enabled() then
        if not F then build() end
        F:Show(); LT:Update()
        if not ticker and C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(5, function() LT:Update() end) end
    else
        if F then F:Hide() end
        if ticker then ticker:Cancel(); ticker = nil end
    end
end

ns:WhenReady(function()
    -- 1.0.67 showed the window for everyone; it's opt-in from 1.0.68, back at the top of the screen
    if not ns.settings.lootTrackerV2 then
        ns.settings.lootTrackerV2 = true
        ns.settings.lootTracker = false
        ns.db.lootTrackerPos = nil
    end
    LT:Apply()
end)

-- Refresh right after loot lands (session totals change on the loot window)
local function soon() if F and F:IsShown() and C_Timer then C_Timer.After(0.3, function() LT:Update() end) end end
ns:On("LOOT_CLOSED", soon)
ns:On("CHAT_MSG_MONEY", soon)
ns:On("CHAT_MSG_LOOT", soon)
