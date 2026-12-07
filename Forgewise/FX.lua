-- Forgewise: screen effects for streaks and big drops.
--
-- One driver frame runs every tween and particle, and only while something is
-- playing (no OnUpdate when idle). Everything is drawn on a full-screen layer
-- that never takes the mouse. Textures are Forgewise's own (Media/FX_*.tga).
-- With "reduced motion" on, the flashes stay but particles, shakes and spins don't.
local _, ns = ...
local FX = {}
ns.FX = FX

local MEDIA = (ns.PATH or "Interface\\AddOns\\Forgewise\\") .. "Media\\"
FX.TEX = {
    spark = MEDIA .. "FX_Spark", glow = MEDIA .. "FX_Glow", ring = MEDIA .. "FX_Ring",
    rays = MEDIA .. "FX_Rays", beam = MEDIA .. "FX_Beam", vignette = MEDIA .. "FX_Vignette",
}
local WHITE = "Interface\\Buttons\\WHITE8x8"

local function reduced() return ns.Theme and ns.Theme.Reduced and ns.Theme:Reduced() end
FX.Reduced = reduced

-- easing
local function outCubic(p) p = 1 - p; return 1 - p * p * p end
local function outBack(p) local c = 1.9; p = p - 1; return 1 + (c + 1) * p * p * p + c * p * p end
local function inQuad(p) return p * p end
FX.ease = { outCubic = outCubic, outBack = outBack, inQuad = inQuad }

---------------------------------------------------------------------------
-- Driver: tweens + particles
---------------------------------------------------------------------------
local driver = CreateFrame("Frame")
local tweens, parts = {}, {}
local running = false

local realStep
local function step(self, dt)
    local ok, err = pcall(realStep, self, dt)
    if not ok then
        FX.lastError = tostring(err)
        if ns.LogError then ns:LogError("effects", err) end
        FX:ClearAll()
    end
end
realStep = function(_, dt)
    dt = math.min(dt or 0, 0.05)
    local now = GetTime()
    for i = #tweens, 1, -1 do
        local tw = tweens[i]
        if now >= tw.start then
            local p = (now - tw.start) / tw.dur
            if p >= 1 then
                table.remove(tweens, i)
                pcall(tw.fn, 1)
                if tw.done then pcall(tw.done) end
            else
                pcall(tw.fn, p)
            end
        end
    end
    for i = #parts, 1, -1 do
        local q = parts[i]
        q.age = q.age + dt
        if q.age >= q.life or not q.x or q.x ~= q.x or q.y ~= q.y then   -- done (or broken: drop it)
            q.tex:Hide(); q.free = true
            table.remove(parts, i)
        else
            q.vy = q.vy - q.grav * dt
            q.vx = q.vx * (1 - q.drag * dt); q.vy = q.vy * (1 - q.drag * dt)
            q.x = q.x + q.vx * dt; q.y = q.y + q.vy * dt
            local p = q.age / q.life
            local a = (p < 0.15) and (p / 0.15) or (1 - (p - 0.15) / 0.85)
            q.tex:SetAlpha(math.max(0, a) * q.alpha)
            local s = q.size * (1 + q.grow * p)
            q.tex:SetSize(s, s)
            q.tex:ClearAllPoints()
            q.tex:SetPoint("CENTER", q.layer, "BOTTOMLEFT", q.x, q.y)
            if q.spin ~= 0 then q.rot = q.rot + q.spin * dt; q.tex:SetRotation(q.rot) end
        end
    end
    if #tweens == 0 and #parts == 0 then
        driver:SetScript("OnUpdate", nil); running = false
        if FX.ReleaseShapes then FX.ReleaseShapes() end   -- nothing animating: nothing should be showing
    end
end
local function wake()
    if not running then running = true; driver:SetScript("OnUpdate", step) end
end

-- Run fn(p) with p going 0..1 over dur seconds, starting after delay.
function FX:Tween(dur, fn, done, delay)
    tweens[#tweens + 1] = { start = GetTime() + (delay or 0), dur = math.max(dur, 0.001), fn = fn, done = done }
    wake()
end
function FX:After(delay, fn) FX:Tween(0.001, function() end, fn, delay) end

---------------------------------------------------------------------------
-- Screen layer
---------------------------------------------------------------------------
local screen
local function tex(parent, layer, path, blend, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(path or WHITE)
    if blend then t:SetBlendMode(blend) end
    return t
end
FX.MakeTexture = tex

local function getScreen()
    if screen then return screen end
    screen = CreateFrame("Frame", "ForgewiseFXScreen", UIParent)
    screen:SetAllPoints(UIParent)
    screen:SetFrameStrata("FULLSCREEN_DIALOG")
    screen:EnableMouse(false)
    screen.dim = tex(screen, "BACKGROUND"); screen.dim:SetAllPoints(); screen.dim:SetColorTexture(0, 0, 0, 1); screen.dim:SetAlpha(0)
    screen.flash = tex(screen, "BORDER", nil, "ADD"); screen.flash:SetAllPoints(); screen.flash:SetAlpha(0)
    -- edge glow: one full-screen vignette texture (bright edges, clear middle), tinted with
    -- SetVertexColor and faded with SetAlpha. No gradient API, so nothing can keep it lit.
    screen.vignette = tex(screen, "BORDER", FX.TEX.vignette, "ADD", 1)
    screen.vignette:SetAllPoints(); screen.vignette:SetAlpha(0)
    screen.edges = { screen.vignette }
    screen.pool = {}
    screen:Show()
    return screen
end
FX.Screen = getScreen

-- Backstop that doesn't depend on the OnUpdate driver: once every flash, glow
-- and dim that was started has had its time, force them all off.
FX.quietAt = 0
local function backstop(seconds)
    local untilT = GetTime() + seconds
    if untilT > FX.quietAt then FX.quietAt = untilT end
    if C_Timer and C_Timer.After then
        C_Timer.After(seconds + 0.6, function()
            if GetTime() + 0.05 >= FX.quietAt and screen then
                for _, t in ipairs(screen.edges) do t:SetAlpha(0) end
                screen.flash:SetAlpha(0); screen.dim:SetAlpha(0)
            end
        end)
    end
end

-- Stop everything now: no glow, no flash, no dim, no particles, no pending tweens.
function FX:ClearAll()
    if screen then screen:ClearAllPoints(); screen:SetAllPoints(UIParent) end
    wipe(tweens)
    for _, q in ipairs(parts) do q.tex:Hide(); q.free = true end
    wipe(parts)
    if screen then
        for _, t in ipairs(screen.edges) do t:SetAlpha(0) end
        screen.flash:SetAlpha(0); screen.dim:SetAlpha(0)
        for _, q in ipairs(screen.pool) do q.tex:Hide(); q.free = true end
    end
    if FX.ReleaseShapes then FX.ReleaseShapes() end
    driver:SetScript("OnUpdate", nil); running = false
end

-- Colored glow around the screen edges. pulses = how many beats.
-- Each layer (edge glow, flash, dim) belongs to the newest effect that started on it:
-- an older one that's still running stops touching it, so two can't fight over it
-- (that's what made a stray flash or darkening at the end of an animation).
local owner = { edge = 0, flash = 0, dim = 0 }
local function claim(layer) owner[layer] = owner[layer] + 1; return owner[layer] end
FX.Owner = owner

function FX:EdgeFlash(color, peak, dur, pulses)
    local s = getScreen()
    s.vignette:SetVertexColor(color[1], color[2], color[3])
    pulses = pulses or 1
    backstop(dur)
    local id = claim("edge")
    FX:Tween(dur, function(p)
        if owner.edge ~= id then return end
        local beat = (p * pulses) % 1
        local a = (beat < 0.18) and (beat / 0.18) or (1 - (beat - 0.18) / 0.82)
        a = a * peak * (1 - p * 0.35)
        if p >= 1 then a = 0 end
        s.vignette:SetAlpha(math.max(0, math.min(1, a)))
    end)
end

-- Whole-screen flash (additive), e.g. the white hit of a tier 1 drop.
function FX:ScreenFlash(color, peak, dur)
    local s = getScreen()
    s.flash:SetColorTexture(color[1], color[2], color[3], 1)
    backstop(dur)
    local id = claim("flash")
    FX:Tween(dur, function(p) if owner.flash == id then s.flash:SetAlpha(p >= 1 and 0 or peak * (1 - outCubic(p))) end end)
end

-- Darken the world behind an effect: fade in, hold, fade out.
function FX:Dim(alpha, fadeIn, hold, fadeOut)
    local s = getScreen()
    backstop(fadeIn + hold + fadeOut)
    local id = claim("dim")
    FX:Tween(fadeIn, function(p) if owner.dim == id then s.dim:SetAlpha(alpha * p) end end)
    FX:Tween(fadeOut, function(p) if owner.dim == id then s.dim:SetAlpha(alpha * (1 - p)) end end, nil, fadeIn + hold)
end
function FX:Undim() claim("dim"); local s = getScreen(); s.dim:SetAlpha(0) end
-- Fade the dim out now (and stop any scheduled dim from coming back)
function FX:FadeDim(dur)
    local s = getScreen()
    local id = claim("dim")
    local d0 = s.dim:GetAlpha()
    FX:Tween(dur, function(p) if owner.dim == id then s.dim:SetAlpha(d0 * (1 - p)) end end)
end
-- Fade the edge glow out now
function FX:FadeEdges(dur)
    local s = getScreen()
    local id = claim("edge")
    local a0 = s.vignette:GetAlpha()
    FX:Tween(dur, function(p) if owner.edge == id then s.vignette:SetAlpha(a0 * (1 - p)) end end)
end

---------------------------------------------------------------------------
-- Particles
---------------------------------------------------------------------------
local MAX_PARTS = 160
local function grab(layer)
    local s = getScreen()
    for _, q in ipairs(s.pool) do
        if q.free then q.free = false; return q end
    end
    if #s.pool >= MAX_PARTS then return nil end
    local q = { tex = tex(s, "OVERLAY", FX.TEX.spark, "ADD", 2) }
    s.pool[#s.pool + 1] = q
    return q
end

-- Screen position (in the effect layer's units) of a frame's centre.
function FX:CenterOf(frame)
    local s = getScreen()
    local cx, cy = frame:GetCenter()
    if not cx then return (s:GetWidth() or 0) / 2, (s:GetHeight() or 0) / 2 end
    local k = (frame:GetEffectiveScale() or 1) / (s:GetEffectiveScale() or 1)
    return cx * k, cy * k
end

-- spawn one particle. o: x, y, vx, vy, life, size, color, alpha, grav, drag, grow, spin, tex
function FX:Particle(o)
    if reduced() then return end
    local q = grab()
    if not q then return end
    local s = getScreen()
    q.layer = s
    q.x, q.y, q.vx, q.vy = o.x, o.y, o.vx or 0, o.vy or 0
    q.life, q.age = o.life or 1, 0
    q.size, q.alpha = o.size or 16, o.alpha or 1
    q.grav, q.drag, q.grow = o.grav or 0, o.drag or 0, o.grow or 0
    q.spin, q.rot = o.spin or 0, math.random() * 6.28
    local c = o.color or { 1, 1, 1 }
    q.tex:SetTexture(o.tex or FX.TEX.spark)
    q.tex:SetVertexColor(c[1], c[2], c[3])
    q.tex:SetAlpha(0); q.tex:Show()
    parts[#parts + 1] = q
    wake()
end

-- Burst of sparks from a point. colors: list of {r,g,b}.
function FX:Burst(x, y, n, colors, speed, life, grav, size)
    for _ = 1, n do
        local a = math.random() * 6.283
        local v = (speed or 300) * (0.35 + math.random() * 0.75)
        FX:Particle({ x = x, y = y, vx = math.cos(a) * v, vy = math.sin(a) * v,
            life = (life or 1) * (0.6 + math.random() * 0.6), size = (size or 18) * (0.6 + math.random() * 0.8),
            color = colors[math.random(#colors)], grav = grav or 250, drag = 1.4, grow = -0.4, spin = (math.random() - 0.5) * 6 })
    end
end

-- Sparkles falling over a band of the screen for dur seconds.
function FX:Rain(dur, rate, colors, x0, x1)
    if reduced() then return end
    local s = getScreen()
    local W, H = s:GetWidth(), s:GetHeight()
    x0, x1 = x0 or W * 0.3, x1 or W * 0.7
    local acc = 0
    local last = 0
    FX:Tween(dur, function(p)
        local t = p * dur
        acc = acc + (t - last) * rate; last = t
        while acc >= 1 do
            acc = acc - 1
            FX:Particle({ x = x0 + math.random() * (x1 - x0), y = H + 10, vx = (math.random() - 0.5) * 30, vy = -120 - math.random() * 160,
                life = 2.6 + math.random(), size = 10 + math.random() * 16, color = colors[math.random(#colors)],
                grav = 40, drag = 0.2, grow = -0.3, spin = (math.random() - 0.5) * 4, alpha = 0.9 })
        end
    end)
end

---------------------------------------------------------------------------
-- Shapes: ring shockwave, rays, glow
---------------------------------------------------------------------------
local spare = {}
-- Shapes in use (rings, beams, rays...). Tracked so clearing the screen, or the effects
-- running out, can never leave one on screen.
local live = {}
local function shape(path, layer, sub)
    local s = getScreen()
    local t = table.remove(spare) or tex(s, layer or "ARTWORK", nil, "ADD", sub or 0)
    t:SetTexture(path); t:SetBlendMode("ADD"); t:SetRotation(0)
    t:ClearAllPoints(); t:Show()
    live[t] = true
    return t
end
local function release(t)
    t:Hide()
    if live[t] then live[t] = nil; spare[#spare + 1] = t end
end
local function releaseAllShapes() for t in pairs(live) do release(t) end end
FX.ReleaseShapes = releaseAllShapes
FX.LiveShapes = function() local n = 0; for _ in pairs(live) do n = n + 1 end; return n end

-- Expanding ring from x, y.
function FX:Ring(x, y, color, from, to, dur, alpha)
    if reduced() then return end
    local t = shape(FX.TEX.ring, "ARTWORK", 3)
    t:SetVertexColor(color[1], color[2], color[3])
    t:SetPoint("CENTER", getScreen(), "BOTTOMLEFT", x, y)
    FX:Tween(dur, function(p)
        local e = outCubic(p)
        local sz = from + (to - from) * e
        t:SetSize(sz, sz); t:SetAlpha((alpha or 1) * (1 - p))
    end, function() release(t) end)
end

-- Spinning rays + glow attached to a frame (behind its content). Returns a handle with :Stop(fadeTime).
function FX:Rays(anchor, color, size, alpha, spinSpeed)
    -- one layer per anchor, reused every time (no frames pile up over a session)
    local L = anchor.__fwRays
    if not L then
        -- drawn on its own frame at the anchor's level: put the thing it shines behind on a higher level
        L = CreateFrame("Frame", nil, anchor)
        L:SetAllPoints(anchor)
        L:SetFrameLevel(anchor:GetFrameLevel())
        L.glow = tex(L, "BACKGROUND", FX.TEX.glow, "ADD"); L.glow:SetPoint("CENTER")
        L.rays = tex(L, "BACKGROUND", FX.TEX.rays, "ADD", 1); L.rays:SetPoint("CENTER")
        L.rays2 = tex(L, "BACKGROUND", FX.TEX.rays, "ADD", 1); L.rays2:SetPoint("CENTER")
        anchor.__fwRays = L
    end
    L.glow:SetSize(size * 0.85, size * 0.85); L.glow:SetVertexColor(color[1], color[2], color[3])
    L.rays:SetSize(size, size); L.rays:SetVertexColor(color[1], color[2], color[3])
    L.rays2:SetSize(size * 0.8, size * 0.8); L.rays2:SetVertexColor(1, 1, 1)
    L:Show()
    local h = { layer = L, alive = true, a = 0 }
    local target = alpha or 0.8
    local spin = reduced() and 0 or (spinSpeed or 0.5)
    local rot = 0
    L:SetScript("OnUpdate", function(_, dt)
        rot = rot + spin * dt
        L.rays:SetRotation(rot); L.rays2:SetRotation(-rot * 0.7)
        if h.alive then h.a = math.min(target, h.a + dt * target * 3)
        else h.a = h.a - dt * target / (h.fade or 0.5) end
        if h.a <= 0 and not h.alive then L:SetScript("OnUpdate", nil); L:Hide(); return end
        local pulse = 0.85 + 0.15 * math.sin(GetTime() * 3)
        L.glow:SetAlpha(h.a * 0.9 * pulse); L.rays:SetAlpha(h.a * pulse); L.rays2:SetAlpha(h.a * 0.45)
    end)
    function h:Stop(fade) self.fade = fade; self.alive = false end
    function h:Kill() self.alive = false; if L.h == self then L:SetScript("OnUpdate", nil); L:Hide() end end
    L.h = h
    return h
end

-- Punch a frame's scale: from -> 1 with an overshoot.
function FX:Punch(frame, from, dur)
    if reduced() then return end
    local base = frame:GetScale()
    FX:Tween(dur or 0.35, function(p) frame:SetScale(base * (from + (1 - from) * outBack(p))) end,
        function() frame:SetScale(base) end)
end

-- Shake a frame around its first anchor point.
function FX:Shake(frame, amp, dur)
    if reduced() then return end
    local p1, rel, p2, x, y = frame:GetPoint(1)
    if not p1 then return end
    FX:Tween(dur, function(p)
        local k = amp * (1 - p)
        frame:ClearAllPoints()
        if p >= 1 then frame:SetPoint(p1, rel, p2, x, y) return end
        frame:SetPoint(p1, rel, p2, x + (math.random() * 2 - 1) * k, y + (math.random() * 2 - 1) * k)
    end)
end

-- Shake the effects layer (glow, sparks, flashes). WoW doesn't let addons move the 3D view,
-- so this plus shaking the popup is the screen shake.
function FX:ScreenShake(amp, dur)
    if reduced() then return end
    local s = getScreen()
    FX:Tween(dur, function(p)
        local k = amp * (1 - p)
        local dx, dy = 0, 0
        if p < 1 then dx, dy = (math.random() * 2 - 1) * k, (math.random() * 2 - 1) * k end
        s:ClearAllPoints()
        s:SetPoint("TOPLEFT", UIParent, "TOPLEFT", dx, dy)
        s:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", dx, dy)
    end)
end

-- A vertical pillar of light from the bottom of the screen up to height y at x.
function FX:Beam(x, yTop, color, grow, hold, fade, width)
    if reduced() then return end
    local s = getScreen()
    local t = shape(FX.TEX.beam, "ARTWORK", 1)
    t:SetVertexColor(color[1], color[2], color[3])
    local w = width or 90
    local function set(h, a)
        t:ClearAllPoints()
        t:SetPoint("BOTTOM", s, "BOTTOMLEFT", x, 0)
        t:SetSize(w, math.max(1, h)); t:SetAlpha(a)
    end
    FX:Tween(grow, function(p) set((yTop + 60) * inQuad(p), 0.3 + 0.6 * p) end)
    FX:Tween(fade, function(p) set(yTop + 60, 0.9 * (1 - p)) end, function() release(t) end, grow + hold)
    -- sparks rising along it
    FX:Tween(grow + hold * 0.5, function(p)
        if math.random() < 0.5 then
            FX:Particle({ x = x + (math.random() - 0.5) * w * 0.4, y = math.random() * yTop * 0.6, vx = 0, vy = 260 + math.random() * 200,
                life = 0.8, size = 10 + math.random() * 10, color = color, grav = -60, drag = 0, grow = -0.5 })
        end
    end)
end

FX.COLORS = {
    gold = { 1.0, 0.82, 0.35 }, white = { 1, 1, 1 }, orange = { 1.0, 0.55, 0.15 },
    epic = { 0.64, 0.21, 0.93 }, epicLight = { 0.82, 0.55, 1.0 }, rare = { 0.0, 0.44, 0.87 }, rareLight = { 0.45, 0.75, 1.0 },
    green = { 0.35, 1.0, 0.45 }, red = { 1.0, 0.18, 0.15 }, ember = { 1.0, 0.45, 0.2 }, dark = { 0.45, 0.05, 0.05 },
}

-- Fresh start after a loading screen or /reload.
if ns.On then ns:On("PLAYER_ENTERING_WORLD", function() FX:ClearAll() end) end
