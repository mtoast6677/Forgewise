-- Forgewise: shared glow effect (pulsing border + light sweep) built from
-- Blizzard's AnimationGroup system. Used on the recipe list, trainer list,
-- hovered gear and tooltips.
local _, ns = ...

ns.GLOW_GREEN = { 0.35, 1.0, 0.45 }  -- best pick / upgrade for your current spec
ns.GLOW_BLUE  = { 0.35, 0.65, 1.0 }  -- upgrade for another role you can play
ns.GLOW_GOLD  = { 1.0, 0.78, 0.30 }
ns.GLOW_PURPLE = { 0.73, 0.45, 1.0 } -- route suggestion
ns.GLOW_PICK = { 0.20, 0.62, 1.0, strong = true } -- the addon's own recipe pick ("Addon pick")
ns.PICK_HEX = "33a0ff"

-- Pulsing border + a light sweep, built from Blizzard's AnimationGroup system.
local function gradient(tex, orientation, a1, a2, GLOW)
    if tex.SetGradient and CreateColor then
        local ok = pcall(tex.SetGradient, tex, orientation,
            CreateColor(GLOW[1], GLOW[2], GLOW[3], a1), CreateColor(GLOW[1], GLOW[2], GLOW[3], a2))
        if ok then return end
    end
    tex:SetVertexColor(GLOW[1], GLOW[2], GLOW[3], (a1 + a2) / 2)
end

function ns:MakeGlow(frame, color, inset)
    local GLOW = color or ns.GLOW_GREEN
    inset = inset or 1
    -- "strong" colors (the Addon pick) get a thicker border, brighter fill and a
    -- pulse that never fades far, so blue reads clearly on the brown UI.
    local strong = GLOW.strong
    local EDGE = strong and 2 or 1
    -- Never become a child of a secure Blizzard frame (bag slots, gear slots, unit
    -- frames): that taints it. Float on UIParent, anchored over the frame instead.
    local secure = frame.IsProtected and frame:IsProtected()
    local g = CreateFrame("Frame", nil, secure and UIParent or frame)
    g:SetPoint("TOPLEFT", frame, "TOPLEFT", -inset, inset); g:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", inset, -inset)
    if secure then
        g:SetFrameStrata(frame:GetFrameStrata() or "MEDIUM")
        g.secureOwner = frame
        -- follow the slot: hide when its bag/character window closes
        g:SetScript("OnUpdate", function(self)
            if not frame:IsVisible() then self:Hide() end
        end)
    end
    g:SetFrameLevel(frame:GetFrameLevel() + 6)
    g:SetClipsChildren(true)

    local function tex(layer)
        local t = g:CreateTexture(nil, layer)
        t:SetTexture("Interface\\Buttons\\WHITE8x8")
        t:SetBlendMode("ADD")
        return t
    end
    -- crisp 1px border
    local edges = {
        { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
        { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil },
    }
    for _, e in ipairs(edges) do
        local t = tex("OVERLAY")
        t:SetPoint(e[1]); t:SetPoint(e[2])
        if e[3] then t:SetWidth(EDGE) else t:SetHeight(EDGE) end
        t:SetVertexColor(GLOW[1], GLOW[2], GLOW[3], strong and 1 or 0.95)
    end
    -- soft inner glow fading in from top and bottom edges
    local inner = strong and 0.75 or 0.45
    local top = tex("ARTWORK"); top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(strong and 10 or 8)
    gradient(top, "VERTICAL", 0, inner, GLOW)
    local bot = tex("ARTWORK"); bot:SetPoint("BOTTOMLEFT"); bot:SetPoint("BOTTOMRIGHT"); bot:SetHeight(strong and 10 or 8)
    gradient(bot, "VERTICAL", inner, 0, GLOW)
    local fill = tex("BACKGROUND"); fill:SetAllPoints(); fill:SetVertexColor(GLOW[1], GLOW[2], GLOW[3], strong and 0.24 or 0.10)
    if strong then
        -- a solid (non-additive) tint so it stays blue over reddish backgrounds
        local tint = g:CreateTexture(nil, "BACKGROUND", nil, -1)
        tint:SetTexture("Interface\\Buttons\\WHITE8x8"); tint:SetAllPoints()
        tint:SetVertexColor(GLOW[1] * 0.5, GLOW[2] * 0.5, GLOW[3] * 0.6, 0.30)
    end

    -- pulse
    local pulse = g:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local a = pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(strong and 0.65 or 0.35); a:SetToAlpha(1); a:SetDuration(0.75); a:SetSmoothing("IN_OUT")
    g.pulse = pulse

    -- sweep: a soft band of light gliding left to right
    local band = CreateFrame("Frame", nil, g)
    band:SetSize(60, 1); band:SetPoint("TOPLEFT", -60, 0); band:SetPoint("BOTTOMLEFT", -60, 0)
    local l = band:CreateTexture(nil, "OVERLAY"); l:SetTexture("Interface\\Buttons\\WHITE8x8"); l:SetBlendMode("ADD")
    l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOM"); l:SetWidth(30); gradient(l, "HORIZONTAL", 0, 0.35, GLOW)
    local r = band:CreateTexture(nil, "OVERLAY"); r:SetTexture("Interface\\Buttons\\WHITE8x8"); r:SetBlendMode("ADD")
    r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOM"); r:SetWidth(30); gradient(r, "HORIZONTAL", 0.35, 0, GLOW)
    local sweep = band:CreateAnimationGroup()
    sweep:SetLooping("REPEAT")
    local move = sweep:CreateAnimation("Translation")
    move:SetDuration(1.6); move:SetSmoothing("IN_OUT")
    local wait = sweep:CreateAnimation("Alpha")
    wait:SetFromAlpha(1); wait:SetToAlpha(1); wait:SetDuration(1.2); wait:SetOrder(2)
    g.sweep, g.move, g.band = sweep, move, band

    function g:Start()
        local w = frame:GetWidth()
        if not w or w <= 0 then w = 260 end
        self.move:SetOffset(w + 60, 0)
        self:Show()
        if ns.Theme and ns.Theme:Reduced() then
            -- reduced motion: a steady glow, no pulse or sweep
            self.pulse:Stop(); self.sweep:Stop()
            if self.band then self.band:Hide() end
            return
        end
        if self.band then self.band:Show() end
        if not self.pulse:IsPlaying() then self.pulse:Play() end
        if not self.sweep:IsPlaying() then self.sweep:Play() end
    end
    function g:Stop()
        self.pulse:Stop(); self.sweep:Stop(); self:Hide()
    end
    g:Hide()
    return g
end


-- Show one glow on a frame (re-uses it; switching colour swaps glows without
-- restarting the animation when the colour is unchanged).
function ns:ShowGlow(frame, color, inset)
    color = color or ns.GLOW_GREEN
    frame.fwGlows = frame.fwGlows or {}
    for c, g in pairs(frame.fwGlows) do
        if c ~= color then g:Stop() end
    end
    local g = frame.fwGlows[color]
    if not g then
        g = ns:MakeGlow(frame, color, inset)
        frame.fwGlows[color] = g
    end
    g:Start()
    return g
end

function ns:HideGlow(frame)
    if frame and frame.fwGlows then
        for _, g in pairs(frame.fwGlows) do g:Stop() end
    end
end
