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
-- The vs_ settings are the editor for whichever alert you're changing (editAlert).
DS.FIELDS = { "sound", "color", "glow", "shake", "sparks", "coins", "beam", "rays", "ring", "punch", "flash", "dim", "anim" }
-- anim = "standard": keep the alert's built-in animation (the tier 1 celebration, or the
-- epic/rare popup) exactly, and only change the sound. Otherwise the effects above are used.

-- The alerts you can restyle, and the setting holding each one's style.
--   a preset key, "custom" (built on the Advanced tab) or "standard" (the alert's built-in look;
--   not for valuable drops, which always use a style)
DS.ALERTS = {
    { key = "valuable", label = "Valuable drop", field = "valuableStyle", default = "goldrush",
      desc = "Any tradeable drop worth more than your valuable-drop amount." },
    { key = "tier1", label = "Tier 1 drop", field = "style_tier1", default = "standard",
      desc = "The BoE epics people chase, or any BoE epic worth your tier 1 amount." },
    { key = "epic", label = "Epic drop", field = "style_epic", default = "standard",
      desc = "Epic alerts from the loot filter: BoE epics, upgrades and your wanted items." },
    { key = "rare", label = "Rare drop", field = "style_rare", default = "standard",
      desc = "Rare (blue) alerts from the loot filter." },
}
DS.ALERT = {}
DS.ALERT_OF = {}    -- [setting] = alert key
for _, a in ipairs(DS.ALERTS) do DS.ALERT[a.key] = a; DS.ALERT_OF[a.field] = a.key end
DS.STANDARD_LABEL = { tier1 = "Standard: the tier 1 celebration", epic = "Standard: epic popup", rare = "Standard: rare popup" }

-- What "standard" looks like as effects, so building your own can start from it.
function DS:StandardCfg(alert)
    local LS = ns.LootSounds
    if alert == "tier1" then
        return { sound = LS and LS:Selected("tier1") or "drop_reveal", color = "gold", glow = 3, shake = 1, sparks = 3,
                 beam = true, rays = true, ring = true, flash = true, punch = true, coins = true, anim = "standard" }
    end
    local tier = alert == "rare" and "rare" or "epic"
    return { sound = LS and LS:Selected(tier) or "epic_starfall", color = "item", glow = 1, shake = 0, sparks = 1, punch = true, anim = "standard" }
end

local function customs() ns.settings.customStyles = ns.settings.customStyles or {}; return ns.settings.customStyles end

-- "Also use this alert for": an alert can play another alert exactly (styleLink[alert] = source).
local function links() ns.settings.styleLink = ns.settings.styleLink or {}; return ns.settings.styleLink end
function DS:LinkOf(alert) local l = links()[alert]; return DS.ALERT[l] and l ~= alert and l or nil end
function DS:SetLink(alert, source)
    if not DS.ALERT[alert] then return end
    if source == alert or (source and not DS.ALERT[source]) then source = nil end
    -- no loops: the source must not (in the end) point back here
    if source and DS:Source(source) == alert then
        for a, s2 in pairs(links()) do if s2 == alert then links()[a] = source end end
    end
    links()[alert] = source
    -- anything that followed this alert now follows its new source too
    if source then for a, s2 in pairs(links()) do if s2 == alert then links()[a] = source end end end
end
-- The alert whose look this one plays (itself, unless linked)
function DS:Source(alert)
    local seen, a = {}, alert
    for _ = 1, 5 do
        local nxt = DS:LinkOf(a)
        if not nxt or seen[nxt] then break end
        seen[a] = true
        a = nxt
    end
    return a
end
local function editing() local a = ns.settings.editAlert; return DS.ALERT[a] and a or "valuable" end
DS.Editing = editing

function DS:StyleKey(alert)
    local a = DS.ALERT[alert or "valuable"] or DS.ALERT.valuable
    local k = ns.settings[a.field]
    if k == "custom" or DS.BYKEY[k] then return k end
    -- "Use this style for every big alert" (before 1.0.59): epic alerts use the valuable style
    if a.key == "epic" and ns.settings.styleAllDrops and (k == nil or k == "standard") then return "valuable" end
    if k == "standard" and a.key ~= "valuable" then return k end
    return a.default
end

-- A style's name, for labels
function DS:Label(alert)
    local src = DS:Source(alert)
    if src ~= alert then return "Same as " .. DS.ALERT[src].label:lower() end
    local k = DS:StyleKey(alert)
    if k == "custom" then return "Custom" end
    if k == "standard" then return "Standard" end
    if k == "valuable" then return "Same as valuable drops" end
    return DS.BYKEY[k] and DS.BYKEY[k].label or k
end

-- The effects for an alert: a preset's, your own (Advanced), or nil for "standard".
-- Config("impact") still works: a preset key on its own.
function DS:Config(key, alert)
    if key and DS.ALERT[key] and not alert then alert, key = key, nil end
    alert = alert or "valuable"
    key = key or DS:StyleKey(alert)
    if key == "standard" then return nil end
    if key == "valuable" then return DS:Config(nil, "valuable") end
    if key ~= "custom" then return (DS.BYKEY[key] or DS.BYKEY[DS.DEFAULT]).cfg end
    local saved = customs()[alert]
    if not saved and alert == "valuable" then   -- custom style saved before 1.0.59 lives in vs_*
        saved = {}
        for _, f in ipairs(DS.FIELDS) do saved[f] = ns.settings["vs_" .. f] end
    end
    local base = DS.BYKEY[ns.settings.valuableBase or DS.DEFAULT] or DS.BYKEY[DS.DEFAULT]
    local cfg = {}
    for _, f in ipairs(DS.FIELDS) do
        local v = saved and saved[f]
        if v == nil then v = base.cfg[f] end
        cfg[f] = v
    end
    if alert == "valuable" then cfg.anim = nil end
    return cfg
end

-- Put an alert's effects into the Advanced editor (vs_*).
function DS:LoadEditor(alert)
    alert = alert or editing()
    local cfg = DS:Config(nil, alert) or DS:StandardCfg(alert)
    for _, f in ipairs(DS.FIELDS) do
        local v = cfg[f]
        if v == nil then v = (f == "glow" or f == "shake" or f == "sparks") and 0 or false end
        ns.settings["vs_" .. f] = v
    end
end

-- Pick a style for an alert (a preset, "standard", or "custom"). A preset or standard is
-- copied into the editor, so building your own starts from it.
function DS:Pick(key, alert)
    alert = alert or "valuable"
    local a = DS.ALERT[alert]
    if not a then return end
    if key ~= "custom" and key ~= "standard" and not DS.BYKEY[key] then return end
    if key == "standard" and alert == "valuable" then return end
    ns.settings[a.field] = key
    if alert == "valuable" and DS.BYKEY[key] then ns.settings.valuableBase = key end
    if alert == "epic" then ns.settings.styleAllDrops = nil end
    if key ~= "custom" and alert == editing() then DS:LoadEditor(alert) end
end

-- Put alerts back to their original look: tier 1, epic and rare to Standard, and
-- (all = true) valuable drops back to Gold Rush. Your custom styles are forgotten.
function DS:ResetAlerts(all)
    local c = customs()
    for _, a in ipairs(DS.ALERTS) do
        if a.key ~= "valuable" or all then
            ns.settings[a.field] = a.default
            c[a.key] = nil
        end
    end
    if all then ns.settings.valuableBase = DS.DEFAULT end
    ns.settings.styleAllDrops = nil
    DS:LoadEditor(editing())
end

-- Copy a style (preset or standard) into the alert you're editing and make it your own.
function DS:CopyFrom(key, alert)
    alert = alert or editing()
    local cfg = (key == "standard") and DS:StandardCfg(alert) or (DS.BYKEY[key] and DS.BYKEY[key].cfg)
    if not cfg then return end
    local t = {}
    for _, f in ipairs(DS.FIELDS) do
        local v = cfg[f]
        if v == nil then v = (f == "glow" or f == "shake" or f == "sparks") and 0 or false end
        t[f] = v
    end
    customs()[alert] = t
    ns.settings[DS.ALERT[alert].field] = "custom"
    if alert == "valuable" and DS.BYKEY[key] then ns.settings.valuableBase = key end
    if alert == "epic" then ns.settings.styleAllDrops = nil end
    if alert == editing() then DS:LoadEditor(alert) end
end

-- Any Advanced change makes the alert you're editing your own style.
function DS:Changed(key)
    if type(key) ~= "string" or key:sub(1, 3) ~= "vs_" then return end
    local alert = editing()
    local t = {}
    for _, f in ipairs(DS.FIELDS) do t[f] = ns.settings["vs_" .. f] end
    customs()[alert] = t
    local a = DS.ALERT[alert]
    if ns.settings[a.field] ~= "custom" then
        if alert == "valuable" then ns.settings.valuableBase = DS:StyleKey("valuable") end
        ns.settings[a.field] = "custom"
        if alert == "epic" then ns.settings.styleAllDrops = nil end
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

-- Show a drop in a style: its sound, the popup and the animation.
-- styleKey: a preset key, or nil for the alert's own style (alert defaults to valuable).
function DS:Play(link, title, detail, styleKey, alert)
    local cfg = DS:Config(styleKey, alert or "valuable") or DS:StandardCfg(alert or "epic")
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

-- Preview an alert as it is now (any alert; uses the drop simulator)
function DS:PreviewAlert(alert)
    if ns.LootSounds and ns.LootSounds.Simulate then ns.LootSounds:Simulate(alert or editing()) end
end

-- First run: fill the Advanced editor from the alert being edited.
-- From 1.0.59: a valuable custom style kept in vs_* is saved as that alert's own custom style.
if ns.WhenReady then
    ns:WhenReady(function()
        local c = customs()
        if not c.valuable and ns.settings.valuableStyle == "custom" and ns.settings.vs_sound ~= nil then
            local t = {}
            for _, f in ipairs(DS.FIELDS) do t[f] = ns.settings["vs_" .. f] end
            c.valuable = t
        end
        -- "Use this style for every big alert" becomes the epic alert using the same style
        if ns.settings.styleAllDrops then
            local v = ns.settings.valuableStyle
            if v == "custom" and c.valuable then
                local t = {}
                for k, x in pairs(c.valuable) do t[k] = x end
                c.epic = t
            end
            ns.settings.style_epic = DS.BYKEY[v] and v or (v == "custom" and "custom") or DS.DEFAULT
            ns.settings.styleAllDrops = nil
        end
        -- 1.0.60: tier 1, epic and rare back to their original look once (1.0.59 made them easy
        -- to change by accident); your valuable-drop style is kept
        if not ns.settings.alertsResetV1 then
            DS:ResetAlerts(false)
            ns.settings.editAlert = "valuable"
            ns.settings.alertsResetV1 = true
        end
        if ns.settings.vs_sound == nil or not ns.settings.editAlert then DS:LoadEditor(editing()) end
    end)
end
