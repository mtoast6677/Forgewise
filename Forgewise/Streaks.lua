-- Forgewise: lucky / unlucky streak popups
--
-- Loot streaks are judged by real odds, not a fixed count: each contested roll
-- multiplies the run's probability by your chance of that result (win = 1/k,
-- loss = 1 - 1/k). Crossing 10% / 2% / 0.4% raises the tier.
--   e.g. 2 wins in a row vs 3 others   = 6%   -> "Lucky streak"
--        4 straight 1-v-1 losses        = 6%   -> "Unlucky streak"
-- Roll streaks: 3+ rolls in a row of 76+ (hot); each extra roll raises the tier.
-- Unlucky streaks come only from items actually lost, never from low numbers alone.
--
-- Options (meter "options" menu or /luck ...): popups on/off, sound on/off,
-- you only vs your whole group.
local _, ns = ...
local S = {}
ns.Streaks = S
local R = ns.Rolls

local LOOT_TIERS = { 0.10, 0.02, 0.004 }
local ROLL_TIERS = { 3, 4, 5 }
local TITLES = {
    lucky = { "Lucky streak", "On fire", "Blessed by RNG" },
    unlucky = { "Unlucky streak", "Cursed", "The RNG hates you" },
}

local runs = {} -- [name] = { loot = {kind, n, p, tier, rollType}, roll = {kind, n, tier} }

local function track(name)
    if name == UnitName("player") then return true end
    if ns.settings.streakWho ~= "group" then return false end
    return R:GroupUnit(R:GroupNames(), name) and true or false
end

local function pctText(p)
    if p < 0.001 then return "<0.1%" end
    if p < 0.01 then return ("%.1f%%"):format(p * 100) end
    return ("%d%%"):format(math.floor(p * 100 + 0.5))
end

---------------------------------------------------------------------------
-- Streak detection
---------------------------------------------------------------------------
function R:OnContestEvent(name, won, pWin, kind)
    if not ns.settings.streakPopups then return end
    runs[name] = runs[name] or {}
    local run = runs[name].loot
    local want = won and "lucky" or "unlucky"
    local p = won and pWin or (1 - pWin)
    if run and run.kind == want then
        run.n, run.p = run.n + 1, run.p * p
        if run.lootKind ~= kind then run.lootKind = "loot" end
    else
        run = { kind = want, n = 1, p = p, tier = 0, lootKind = kind }
        runs[name].loot = run
    end
    local tier = 0
    for i, t in ipairs(LOOT_TIERS) do if run.n >= 2 and run.p <= t then tier = i end end
    if tier > run.tier then
        run.tier = tier
        if track(name) then
            local what = run.lootKind == "need" and "Need rolls" or (run.lootKind == "greed" and "Greed rolls" or "loot rolls")
            S:Show(want, tier, name, ("%d contested %s %s in a row · %s chance"):format(run.n, what,
                won and "won" or "lost", pctText(run.p)))
        end
    end
end

function R:OnRollEvent(name, u)
    if not ns.settings.streakPopups then return end
    runs[name] = runs[name] or {}
    -- low numbers alone don't make an unlucky streak: only lost items do (OnContestEvent)
    local kind = (u >= 0.75 and "lucky") or nil
    local run = runs[name].roll
    if not kind then runs[name].roll = nil; return end
    if run and run.kind == kind then
        run.n = run.n + 1
    else
        run = { kind = kind, n = 1, tier = 0 }
        runs[name].roll = run
    end
    local tier = 0
    for i, t in ipairs(ROLL_TIERS) do if run.n >= t then tier = i end end
    if tier > run.tier then
        run.tier = tier
        if track(name) then
            S:Show(kind, tier, name, ("%d rolls in a row %s · %s chance"):format(run.n,
                kind == "lucky" and "of 76+" or "of 25 or less", pctText(0.25 ^ run.n)))
        end
    end
end

---------------------------------------------------------------------------
-- Sound
---------------------------------------------------------------------------
-- Forgewise's own fanfares first (Sounds/streak_*.ogg), WoW sounds as a fallback.
local DIR = (ns.PATH or "Interface\\AddOns\\Forgewise\\") .. "Sounds\\"
local FILES = { lucky = "streak_lucky.ogg", unlucky = "streak_unlucky.ogg" }
local SOUNDS = {
    lucky = { "UI_EPICLOOT_TOAST", "UI_LEGENDARY_LOOT_TOAST", 31578, 888 },
    unlucky = { "IG_QUEST_FAILED", 847, 8959 },
}
local function playSound(kind)
    if not ns.settings.streakSound or not SOUNDS[kind] then return end
    if FILES[kind] and PlaySoundFile then
        local ok, willPlay = pcall(PlaySoundFile, DIR .. FILES[kind], "Master")
        if ok and willPlay then return end
    end
    if not PlaySound then return end
    for _, s in ipairs(SOUNDS[kind]) do
        local id = type(s) == "string" and SOUNDKIT and SOUNDKIT[s] or (type(s) == "number" and s or nil)
        if id then
            local ok, willPlay = pcall(PlaySound, id, "Master")
            if ok and willPlay ~= false then return end
        end
    end
end

---------------------------------------------------------------------------
-- Popup (toast that slides in at the top of the screen)
---------------------------------------------------------------------------
local A = ns.ACCENT
local COLORS = { lucky = { 0.35, 1.0, 0.45 }, unlucky = { 1.0, 0.30, 0.30 } }
local ICONS = {
    lucky = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1",   -- star
    unlucky = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8", -- skull
}

local toast
local function buildToast()
    if toast then return toast end
    toast = CreateFrame("Frame", "WoWForDummiesStreakToast", UIParent, "BackdropTemplate")
    toast:SetSize(340, 64)
    toast:SetPoint("TOP", UIParent, "TOP", 0, -150)
    toast:SetFrameStrata("HIGH")
    ns.Theme:Paint(toast, "toast")
    toast:Hide()

    toast.bar = toast:CreateTexture(nil, "ARTWORK")
    toast.bar:SetPoint("TOPLEFT", 1, -1); toast.bar:SetPoint("BOTTOMLEFT", 1, 1); toast.bar:SetWidth(3)

    -- rays shine on their own layer between the toast and the icon
    toast.rayHolder = CreateFrame("Frame", nil, toast)
    toast.rayHolder:SetSize(40, 40); toast.rayHolder:SetPoint("LEFT", 14, 0)
    toast.rayHolder:SetFrameLevel(toast:GetFrameLevel() + 1)
    toast.iconFrame = CreateFrame("Frame", nil, toast)
    toast.iconFrame:SetSize(40, 40); toast.iconFrame:SetPoint("CENTER", toast.rayHolder)  -- sized, so a scale punch shows
    toast.iconFrame:SetFrameLevel(toast:GetFrameLevel() + 3)
    toast.icon = toast.iconFrame:CreateTexture(nil, "ARTWORK")
    toast.icon:SetAllPoints()

    toast.title = toast:CreateFontString(nil, "OVERLAY")
    ns.Theme:Style(toast.title, 17, "none", "OUTLINE")
    toast.title:SetPoint("TOPLEFT", toast.icon, "TOPRIGHT", 12, -1); toast.title:SetPoint("RIGHT", -10, 0)
    toast.title:SetJustifyH("LEFT")

    toast.sub = toast:CreateFontString(nil, "OVERLAY")
    ns.Theme:Style(toast.sub, 11, "dim")
    toast.sub:SetPoint("BOTTOMLEFT", toast.icon, "BOTTOMRIGHT", 12, 1); toast.sub:SetPoint("RIGHT", -10, 0)
    toast.sub:SetJustifyH("LEFT"); toast.sub:SetWordWrap(true)

    toast.brand = toast:CreateFontString(nil, "OVERLAY")
    ns.Theme:Style(toast.brand, 9, "accent")
    toast.brand:SetPoint("TOPRIGHT", -6, -4)
    toast.brand:SetText("Forgewise")

    -- slide down + fade in
    toast.intro = toast:CreateAnimationGroup()
    local fade = toast.intro:CreateAnimation("Alpha"); fade:SetFromAlpha(0); fade:SetToAlpha(1); fade:SetDuration(0.25)
    local slide = toast.intro:CreateAnimation("Translation"); slide:SetOffset(0, -24); slide:SetDuration(0.3); slide:SetSmoothing("OUT")
    toast.intro:SetScript("OnPlay", function() toast:SetAlpha(1) end)

    -- icon pop (on the icon only)
    toast.pop = toast.icon:CreateAnimationGroup()
    local grow = toast.pop:CreateAnimation("Scale"); grow:SetScale(1.3, 1.3); grow:SetDuration(0.15); grow:SetOrder(1)
    local shrink = toast.pop:CreateAnimation("Scale"); shrink:SetScale(1 / 1.3, 1 / 1.3); shrink:SetDuration(0.15); shrink:SetOrder(2)

    -- fade out
    toast.outro = toast:CreateAnimationGroup()
    local out = toast.outro:CreateAnimation("Alpha"); out:SetFromAlpha(1); out:SetToAlpha(0); out:SetDuration(0.6)
    toast.outro:SetScript("OnPlay", function() if toast.rays then toast.rays:Stop(0.5); toast.rays = nil end end)
    toast.outro:SetScript("OnFinished", function()
        if toast.rays then toast.rays:Stop(0.2); toast.rays = nil end
        toast:Hide()
        ns:HideGlow(toast)
        S:Next()
    end)

    toast:EnableMouse(true)
    toast:SetScript("OnMouseUp", function() toast.outro:Play() end) -- click to dismiss
    return toast
end

local queue, showing = {}, false
local gen = 0   -- bumps on Interrupt, so an old popup's timer can't close the new one

function S:Show(kind, tier, name, detail)
    if not ns.settings.streakPopups then return end
    table.insert(queue, { kind = kind, tier = tier, name = name, detail = detail })
    if not showing then S:Next() end
end

-- Any other popup (e.g. "tracked item dropped"): title, detail, colour, icon, sound kind,
-- and fx: "epic" / "rare" for the drop celebration (nil = plain popup).
function S:Notify(title, detail, color, icon, soundKind, fx)
    table.insert(queue, { custom = true, title = title, detail = detail, color = color, icon = icon, soundKind = soundKind, tier = 1, fx = fx })
    if not showing then S:Next() end
end

function S:Next()
    local item = table.remove(queue, 1)
    if not item then showing = false; return end
    showing = true
    local myGen = gen
    local t = buildToast()
    local c = item.color or COLORS[item.kind]
    t:SetBackdropBorderColor(c[1], c[2], c[3], 0.9)
    t.bar:SetColorTexture(c[1], c[2], c[3], 1)
    t.icon:SetTexture(item.icon or ICONS[item.kind])
    local title = item.title
    if not item.custom then
        title = TITLES[item.kind][item.tier] or TITLES[item.kind][1]
        if item.name ~= UnitName("player") then title = item.name .. ": " .. title end
    end
    t.title:SetText(title)
    t.title:SetTextColor(c[1], c[2], c[3])
    t.sub:SetText(item.detail)
    ns.Theme:Paint(t, "toast")
    t:SetBackdropBorderColor(c[1], c[2], c[3], 0.9)
    if ns.Theme:Reduced() then
        t:SetAlpha(1); t:Show()   -- reduced motion: appear without sliding or popping
    else
        t:SetAlpha(0)
        t:Show()
        t.intro:Play()
        t.pop:Play()
    end
    ns:ShowGlow(t, c, 2)
    playSound(item.soundKind or item.kind)
    S:Celebrate(t, item)
    local hold = 3.5 + item.tier * 0.5
    C_Timer.After(hold, function()
        if myGen ~= gen then return end
        if t:IsShown() and not t.outro:IsPlaying() then
            if ns.Theme:Reduced() then
                if t.rays then t.rays:Stop(0.1); t.rays = nil end
                t:Hide(); ns:HideGlow(t); S:Next()
            else t.outro:Play() end
        end
    end)
end

-- Drop everything: queued popups and the one on screen, at once (drop simulator spam).
function S:Interrupt()
    wipe(queue)
    gen = gen + 1
    showing = false
    if not toast then return end
    toast.intro:Stop(); toast.pop:Stop(); toast.outro:Stop()
    if toast.rays then if toast.rays.Kill then toast.rays:Kill() else toast.rays:Stop(0.01) end; toast.rays = nil end
    toast:Hide(); toast:SetAlpha(1); toast:SetScale(1)
    if toast.iconFrame then toast.iconFrame:SetScale(1) end
    toast:ClearAllPoints(); toast:SetPoint("TOP", UIParent, "TOP", 0, -150)   -- undo a half-done shake
    ns:HideGlow(toast)
end

-- The show around the popup: screen-edge glow, sparks, rays, punch or shake.
-- Bigger for rarer streaks (tier 1-3) and for epic drops.
function S:Celebrate(t, item)
    local FX = ns.FX
    if not FX or ns.settings.streakFx == false then return end
    local C = FX.COLORS
    if type(item.fx) == "table" and item.fx.style then   -- a drop style (DropStyles.lua)
        local ok = pcall(ns.DropStyles.Animate, ns.DropStyles, t, item.fx.style, item.fx.link)
        if not ok and ns.settings.luckDebug then ns:Print("|cff888888[fx] drop style failed|r") end
        return
    end
    local kind = item.fx or (not item.custom and item.kind) or nil
    if not kind then return end
    local tier = math.max(1, math.min(3, item.tier or 1))
    local ok = pcall(function()
        local x, y = FX:CenterOf(t.iconFrame)
        if kind == "lucky" then
            FX:EdgeFlash(C.green, 0.30 + 0.12 * tier, 1.5, 1)
            FX:Punch(t, 1.25 + 0.08 * tier, 0.4)
            FX:Burst(x, y, 22 + 12 * tier, { C.gold, C.green, C.white, C.gold }, 420 + 60 * tier, 1.2, 380, 20)
            FX:Ring(x, y, C.gold, 30, 260 + 60 * tier, 0.7, 0.9)
            t.rays = FX:Rays(t.rayHolder, C.gold, 120 + 20 * tier, 0.85, 0.6)
            if tier >= 2 then FX:After(0.25, function() FX:Burst(x, y, 16, { C.gold, C.white }, 300, 1.0, 200, 16) end) end
        elseif kind == "unlucky" then
            FX:EdgeFlash(C.red, 0.40 + 0.12 * tier, 1.9, 2)          -- two heavy heartbeats
            FX:Shake(t, 9 + 3 * tier, 0.65)
            FX:Punch(t.iconFrame, 2.2, 0.35)                           -- the skull slams in
            for i = 1, 14 + 6 * tier do                                -- embers drifting down
                FX:Particle({ x = x + (math.random() - 0.2) * 300, y = y + math.random() * 20, vx = (math.random() - 0.5) * 60,
                    vy = -40 - math.random() * 90, life = 1.4 + math.random(), size = 8 + math.random() * 12,
                    color = (i % 3 == 0) and C.ember or C.red, grav = 60, drag = 0.3, grow = -0.4, alpha = 0.9 })
            end
            t.rays = FX:Rays(t.rayHolder, C.dark, 110, 0.7, -0.25)
        elseif kind == "epic" then
            FX:EdgeFlash(C.epic, 0.42, 1.6, 1)
            FX:Punch(t, 1.3, 0.4)
            FX:Burst(x, y, 40, { C.epic, C.epicLight, C.white, C.gold }, 480, 1.3, 320, 22)
            FX:Ring(x, y, C.epicLight, 30, 320, 0.75, 0.9)
            t.rays = FX:Rays(t.rayHolder, C.epicLight, 140, 0.9, 0.5)
        elseif kind == "rare" then
            FX:EdgeFlash(C.rare, 0.22, 1.2, 1)
            FX:Punch(t, 1.15, 0.35)
            FX:Burst(x, y, 18, { C.rare, C.rareLight, C.white }, 320, 1.0, 260, 16)
            FX:Ring(x, y, C.rareLight, 26, 200, 0.6, 0.7)
        end
    end)
    if not ok and ns.settings.luckDebug then ns:Print("|cff888888[fx] celebration failed|r") end
end

-- Preview from the options menu / slash command.
function S:Test(kind, tier)
    tier = tier or 2
    if kind == "unlucky" then
        S:Show("unlucky", tier, UnitName("player"), "5 contested Need rolls lost in a row · 3% chance")
    else
        S:Show("lucky", tier, UnitName("player"), "3 contested loot rolls won in a row · 1.6% chance")
    end
end

-- New dungeon: streaks start fresh.
function S:Reset() wipe(runs) end
ns:On("PLAYER_ENTERING_WORLD", function() S:Reset() end)
