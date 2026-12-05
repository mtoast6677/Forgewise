-- Forgewise: item tooltip lines + upgrade highlight
--   Disenchant value  -> directly under Auctionator's "Auction" price
--   DPS/Heal/Tank     -> below that
--   Upgrade?          -> every role line with a % gain gets a soft pulsing bar
--                        (only that bar animates); the hovered item slot glows too.
--
-- Lines are added synchronously (no flicker on tooltip refresh). Post-call is
-- registered after all addons load so it runs after Auctionator's.
local _, ns = ...

---------------------------------------------------------------------------
-- Upgrade highlight: glows just the role line with the % gain
---------------------------------------------------------------------------
-- A contained highlight bar behind one tooltip line. Normal alpha blending
-- (no additive glow), and the pulse animates only this bar, so the rest of the
-- tooltip keeps its normal colours and doesn't move.
local LINE_COLOR = { 0.35, 1.0, 0.45 }
local bars = {} -- [tooltip] = { bar, bar, ... }

local function barFor(tt, i)
    bars[tt] = bars[tt] or {}
    local b = bars[tt][i]
    if b then return b end
    b = CreateFrame("Frame", nil, tt)
    b:SetFrameLevel(tt:GetFrameLevel() + 1)
    local c = LINE_COLOR
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(c[1], c[2], c[3], 0.14)
    b.edge = b:CreateTexture(nil, "BORDER")
    b.edge:SetPoint("TOPLEFT"); b.edge:SetPoint("BOTTOMLEFT"); b.edge:SetWidth(2)
    b.edge:SetColorTexture(c[1], c[2], c[3], 0.9)
    b.top = b:CreateTexture(nil, "BORDER")
    b.top:SetPoint("TOPLEFT"); b.top:SetPoint("TOPRIGHT"); b.top:SetHeight(1)
    b.top:SetColorTexture(c[1], c[2], c[3], 0.45)
    b.bot = b:CreateTexture(nil, "BORDER")
    b.bot:SetPoint("BOTTOMLEFT"); b.bot:SetPoint("BOTTOMRIGHT"); b.bot:SetHeight(1)
    b.bot:SetColorTexture(c[1], c[2], c[3], 0.45)
    b.pulse = b:CreateAnimationGroup()
    b.pulse:SetLooping("BOUNCE")
    local a = b.pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(0.45); a:SetToAlpha(1); a:SetDuration(0.8); a:SetSmoothing("IN_OUT")
    b:Hide()
    bars[tt][i] = b
    return b
end

local function hideBars(tt)
    for _, b in ipairs(bars[tt] or {}) do b.pulse:Stop(); b:Hide() end
end

local function showBars(tt, lines)
    local name = tt:GetName()
    local used = 0
    for _, line in ipairs(lines or {}) do
        local left = name and _G[name .. "TextLeft" .. line]
        if left then
            used = used + 1
            local b = barFor(tt, used)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", left, "TOPLEFT", -5, 2)
            b:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", -5, -2)
            b:SetPoint("RIGHT", tt, "RIGHT", -4, 0)
            b:Show()
            if ns.Theme and ns.Theme:Reduced() then b.pulse:Stop()
            elseif not b.pulse:IsPlaying() then b.pulse:Play() end
        end
    end
    for i = used + 1, #(bars[tt] or {}) do bars[tt][i].pulse:Stop(); bars[tt][i]:Hide() end
end

local active = {} -- [tooltip] = owner frame we glowed (or true)

local function showUpgrade(tt, best)
    local color = best.spec and ns.GLOW_GREEN or ns.GLOW_BLUE
    showBars(tt, best.lines or { best.line })

    -- glow the item slot being hovered (bag slot, loot button, vendor item...)
    local owner = tt.GetOwner and tt:GetOwner()
    local prev = active[tt]
    if prev and prev ~= true and prev ~= owner then ns:HideGlow(prev) end
    if owner and owner.IsObjectType and owner:IsObjectType("Button") then
        local w, hh = owner:GetWidth() or 0, owner:GetHeight() or 0
        if w > 0 and w <= 64 and hh <= 64 then
            ns:ShowGlow(owner, color, 2)
            active[tt] = owner
            return
        end
    end
    active[tt] = true
end

local function clearUpgrade(tt)
    local prev = active[tt]
    if prev and prev ~= true then ns:HideGlow(prev) end
    active[tt] = nil
    hideBars(tt)
end

---------------------------------------------------------------------------
-- Tooltip post-call
---------------------------------------------------------------------------
local function addLines(tt)
    if tt ~= GameTooltip and tt ~= ItemRefTooltip then return end
    if tt.fwSkip then return end
    local ok, _, link = pcall(tt.GetItem, tt)
    if not ok or type(link) ~= "string" then return end
    local I = ns.Integrations
    if ns.Disenchant and ns:DEOption("tooltipDE") and (not I or I:OurDisenchant()) then
        pcall(ns.Disenchant.AddTooltipLine, ns.Disenchant, tt, link)
    end
    local best
    if ns.settings.tooltipRoles and ns.Gear and not InCombatLockdown() and (not I or I:OurUpgrades()) then
        local ok2, res = pcall(ns.Gear.AddLines, ns.Gear, tt, link)
        if ok2 then best = res end
    end
    tt.fwUpgrade = best and true or false
    if best and ns.settings.upgradeGlow then showUpgrade(tt, best) end
end

local hookedTips = {}
local function hookTooltip(tt)
    if hookedTips[tt] then return end
    hookedTips[tt] = true
    -- Tooltips get cleared and refilled several times a second. Only drop the
    -- highlight if the refill didn't bring it back (checked next frame), so the
    -- animation runs smoothly instead of restarting.
    local function recheck() if not tt.fwUpgrade then clearUpgrade(tt) end end
    tt:HookScript("OnTooltipCleared", function(self)
        self.fwUpgrade = false
        if active[self] then C_Timer.After(0, recheck) end -- only when a highlight is showing
    end)
    tt:HookScript("OnHide", function(self) self.fwUpgrade = false; clearUpgrade(self) end)
end

local registered = false
local function register()
    if registered or not (TooltipDataProcessor and Enum and Enum.TooltipDataType) then return end
    registered = true
    hookTooltip(GameTooltip)
    if ItemRefTooltip then hookTooltip(ItemRefTooltip) end
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
        ns:Timed("tooltip", addLines, tt, data)
    end)
end

-- After PLAYER_ENTERING_WORLD every addon (Auctionator included) has registered its hooks.
ns:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(1, register) end)

-- Shift toggles the disenchant breakdown: refresh the hovered tooltip once.
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if (key ~= "LSHIFT" and key ~= "RSHIFT") or not GameTooltip:IsShown() then return end
    local ok, _, link = pcall(GameTooltip.GetItem, GameTooltip)
    if not ok or not link then return end
    local owner = GameTooltip:GetOwner()
    local onEnter = owner and owner.GetScript and owner:GetScript("OnEnter")
    if onEnter then pcall(onEnter, owner) end
end)
