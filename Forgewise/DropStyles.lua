-- Forgewise: drop styles. Sound + animation combos for valuable drops, modelled on how
-- other games celebrate loot. Pick one in Settings > Loot sounds; Advanced builds your own.
local _, ns = ...
local DS = {}
ns.DropStyles = DS

-- Effects a style can use (all optional):
--   sound   a loot sound key (LootSounds.CHOICES)
--   color   "gold" | "item" (the item's quality colour) | "epic" | "rare" | "green"
--   glow    screen-edge glow: 0 off, 1 light, 2 medium, 3 strong
--   shake   0-3: shakes the popup and the glow layer (WoW doesn't let addons move the 3D view)
--   sparks  0-3: a burst of sparks from the item icon
--   coins   gold coins raining down          beam  a pillar of light under the popup
--   rays    spinning rays behind the icon    ring  a shockwave ring from the icon
--   punch   the popup slams in               flash a white screen flash
--   dim     the screen darkens for a moment
DS.STYLES = {
    { key = "goldrush", label = "Gold Rush", from = "Slot machines and Diablo's gold pickups",
      cfg = { sound = "drop_coins", color = "gold", glow = 2, shake = 0, sparks = 2, coins = true, ring = true, punch = true } },
    { key = "beam", label = "Loot Beam", from = "Diablo III and Path of Exile drop beams",
      cfg = { sound = "drop_beam", color = "item", glow = 1, shake = 0, sparks = 1, beam = true, rays = true, punch = true } },
    { key = "impact", label = "Big Impact", from = "Destiny exotics and Path of Exile's mirror drops",
      cfg = { sound = "drop_star", color = "item", glow = 3, shake = 3, sparks = 3, flash = true, dim = true, ring = true, punch = true } },
    { key = "reveal", label = "Card Reveal", from = "Card-pack openings",
      cfg = { sound = "drop_reveal", color = "item", glow = 2, shake = 1, sparks = 2, rays = true, ring = true, punch = true, dim = true } },
    { key = "arcade", label = "Arcade", from = "Retro treasure chests",
      cfg = { sound = "drop_chip", color = "gold", glow = 1, shake = 1, sparks = 2, punch = true } },
    { key = "neon", label = "Neon Drop", from = "Borderlands-style shooter loot",
      cfg = { sound = "drop_synth", color = "epic", glow = 2, shake = 1, sparks = 3, ring = true, rays = true, punch = true } },
    { key = "subtle", label = "Subtle", from = "A quiet chime and a soft glow",
      cfg = { sound = "rare_crystal", color = "item", glow = 1, shake = 0, sparks = 0, punch = false } },
}
DS.BYKEY = {}
for _, s in ipairs(DS.STYLES) do DS.BYKEY[s.key] = s end
DS.DEFAULT = "goldrush"

-- Advanced: each effect has its own setting (vs_<field>), so it shows on the Advanced page.
DS.FIELDS = { "sound", "color", "glow", "shake", "sparks", "coins", "beam", "rays", "ring", "punch", "flash", "dim" }

function DS:StyleKey()
    local k = ns.settings.valuableStyle
    if k == "custom" or DS.BYKEY[k] then return k end
    return DS.DEFAULT
end

-- The effects in use right now: a preset's, or your own (Advanced)
function DS:Config(key)
    key = key or DS:StyleKey()
    if key ~= "custom" then return DS.BYKEY[key].cfg end
    local base = DS.BYKEY[ns.settings.valuableBase or DS.DEFAULT] or DS.BYKEY[DS.DEFAULT]
    local cfg = {}
    for _, f in ipairs(DS.FIELDS) do
        local v = ns.settings["vs_" .. f]
        if v == nil then v = base.cfg[f] end
        cfg[f] = v
    end
    return cfg
end

-- Picking a preset copies its effects into the Advanced settings, so tweaking starts from it.
function DS:Pick(key)
    if not DS.BYKEY[key] then return end
    ns.settings.valuableStyle = key
    ns.settings.valuableBase = key
    for _, f in ipairs(DS.FIELDS) do
        local v = DS.BYKEY[key].cfg[f]
        if v == nil then v = (f == "glow" or f == "shake" or f == "sparks") and 0 or false end
        ns.settings["vs_" .. f] = v
    end
end

-- Any Advanced change makes it your own style.
function DS:Changed(key)
    if type(key) == "string" and key:sub(1, 3) == "vs_" and ns.settings.valuableStyle ~= "custom" then
        ns.settings.valuableBase = DS:StyleKey()
        ns.settings.valuableStyle = "custom"
    end
end

local function colorFor(cfg, link)
    local C = ns.FX and ns.FX.COLORS or {}
    if cfg.color == "item" and link then
        local q = select(3, C_Item.GetItemInfo(link))
        if q and q >= 4 then return C.epic, C.epicLight end
        if q == 3 then return C.rare, C.rareLight end
        return C.gold, C.white
    end
    if cfg.color == "epic" then return C.epic, C.epicLight end
    if cfg.color == "rare" then return C.rare, C.rareLight end
    if cfg.color == "green" then return C.green, C.white end
    return C.gold, C.white
end
DS.ColorFor = colorFor

-- The animation, run by the popup (Streaks:Celebrate) once it's on screen.
function DS:Animate(t, cfg, link)
    local FX = ns.FX
    if not FX then return end
    local C = FX.COLORS
    local main, light = colorFor(cfg, link)
    local x, y = FX:CenterOf(t.iconFrame)
    local glow = tonumber(cfg.glow) or 0
    local shake = tonumber(cfg.shake) or 0
    local sparks = tonumber(cfg.sparks) or 0
    if cfg.dim then FX:Dim(0.35, 0.12, 0.5, 0.6) end
    if cfg.flash then FX:ScreenFlash(C.white, 0.45, 0.35) end
    if glow > 0 then FX:EdgeFlash(main, 0.15 + 0.12 * glow, 1.1 + 0.25 * glow, glow >= 3 and 2 or 1) end
    if cfg.punch then FX:Punch(t, 1.15 + 0.07 * math.max(1, shake), 0.4) end
    if shake > 0 then
        FX:Shake(t, 4 + 4 * shake, 0.35 + 0.12 * shake)
        if FX.ScreenShake then FX:ScreenShake(3 + 4 * shake, 0.3 + 0.12 * shake) end
    end
    if sparks > 0 then
        FX:Burst(x, y, 10 + 14 * sparks, { main, light, C.white, C.gold }, 260 + 80 * sparks, 1.1, 300, 14 + 3 * sparks)
    end
    if cfg.ring then FX:Ring(x, y, light, 28, 200 + 60 * math.max(1, glow), 0.7, 0.85) end
    if cfg.rays then t.rays = FX:Rays(t.rayHolder, light, 130, 0.85, 0.5) end
    if cfg.beam and FX.Beam then FX:Beam(x, y, light, 0.35, 0.8, 0.8, 70) end
    if cfg.coins and FX.Rain then
        local w = (UIParent and UIParent:GetWidth()) or 1600
        FX:Rain(1.4, 26, { C.gold, { 1.0, 0.9, 0.55 }, C.white }, x - math.min(420, w / 3), x + math.min(420, w / 3))
    end
end

-- Show a valuable drop in the chosen style: its sound, the popup and the animation.
function DS:Play(link, title, detail, styleKey)
    local cfg = DS:Config(styleKey)
    local LS = ns.LootSounds
    if LS and ns.settings.dropSounds ~= false and cfg.sound then LS:Preview(cfg.sound, true) end
    if ns.settings.dropToast == false or not ns.Streaks then return end
    local itemID = link and C_Item.GetItemInfoInstant(link)
    local icon = itemID and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)
    local main = colorFor(cfg, link)
    ns.Streaks:Notify(title or "Valuable drop!", detail or link or "", main, icon, "none", { style = cfg, link = link })
end

-- Settings > Loot sounds > Preview: a pretend valuable drop in the current (or given) style
DS.SAMPLE = "|cffffffff|Hitem:8485::::::::60:::::|h[Cat Carrier (Bombay)]|h|r"
function DS:Preview(styleKey)
    if ns.LootSounds and ns.LootSounds.StopShow then ns.LootSounds:StopShow() end
    DS:Play(DS.SAMPLE, "Valuable drop! |cff999999(test)|r", DS.SAMPLE .. "  ·  ~65g", styleKey)
end

-- First run: fill the Advanced settings from the chosen style so they show its effects
if ns.WhenReady then
    ns:WhenReady(function()
        if ns.settings.vs_sound == nil and ns.settings.valuableStyle ~= "custom" then DS:Pick(DS:StyleKey()) end
    end)
end
