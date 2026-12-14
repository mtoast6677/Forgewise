-- Forgewise: loot drop sounds
--
-- Plays a sound the moment an epic or rare Bind-on-Equip item drops: when it
-- shows up in a loot window or comes up for a group roll, before anyone wins it.
-- Each tier plays the sound picked in its dropdown (/fw setup > Loot sounds):
-- one of the addon's own sounds (made for it), a built-in WoW sound, or a file
-- you add yourself. One sound per drop event; the best item decides which.
local _, ns = ...
local LS = {}
ns.LootSounds = LS

local DIR = (ns.PATH or "Interface\\AddOns\\Forgewise\\") .. "Sounds\\"
local BIND_ON_EQUIP = 2
local TIERS = {
    epic = { quality = 4, default = "epic_starfall", own = "epic.ogg" },
    rare = { quality = 3, default = "epic_radiant", own = "rare.ogg" },
    tier1 = { default = "sig_heroic", own = "tier1.ogg" },
}
local FIELD = { epic = "dropSoundEpicChoice", rare = "dropSoundRareChoice", tier1 = "jackpotSoundChoice" }
LS.FIELD = FIELD

-- Everything the dropdowns offer. Either tier can use any entry.
--   file    - a sound shipped with the addon (made for it)
--   own     - a file you add to the Sounds folder yourself
--   kit     - a built-in WoW sound (SOUNDKIT name, numeric fallback)
LS.CHOICES = {
    { key = "epic_radiant",  label = "Radiant Bell",  group = "Addon (epic)", file = "epic_radiant.ogg" },
    { key = "epic_gong",     label = "Temple Gong",   group = "Addon (epic)", file = "epic_gong.ogg" },
    { key = "epic_starfall", label = "Starfall",      group = "Addon (epic)", file = "epic_starfall.ogg" },
    { key = "rare_silver",   label = "Silver Clink",  group = "Addon (rare)", file = "rare_silver.ogg" },
    { key = "rare_crystal",  label = "Crystal Chime", group = "Addon (rare)", file = "rare_crystal.ogg" },
    { key = "rare_coin",     label = "Coin Toss",     group = "Addon (rare)", file = "rare_coin.ogg" },
    -- one per audio approach games use for big loot (all made for Forgewise)
    { key = "drop_beam",     label = "Loot Beam (ARPG)",      group = "Addon (game styles)", file = "drop_beam.ogg" },
    { key = "drop_reveal",   label = "Card Reveal",           group = "Addon (game styles)", file = "drop_reveal.ogg" },
    { key = "drop_star",     label = "Shooting Star (gacha)", group = "Addon (game styles)", file = "drop_star.ogg" },
    { key = "drop_chip",     label = "Chiptune Treasure",     group = "Addon (game styles)", file = "drop_chip.ogg" },
    { key = "drop_coins",    label = "Jackpot Coins",         group = "Addon (game styles)", file = "drop_coins.ogg" },
    { key = "drop_synth",    label = "Synth Drop (shooter)",  group = "Addon (game styles)", file = "drop_synth.ogg" },
    { key = "jackpot",       label = "Tier 1 Fanfare",        group = "Addon (tier 1)", file = "jackpot.ogg" },
    -- 1.0.69: one signature per tier, built on what makes drops feel meaningful
    -- (rare, recognizable, rising + consonant, bigger drop = bigger sound)
    { key = "sig_bell",      label = "Bell Strike (tier 1)",          group = "Addon (signature)", file = "fw_bellstrike.ogg" },
    { key = "sig_bellrise",  label = "Bell Strike + swell (tier 1)",  group = "Addon (signature)", file = "fw_bellstrike_rise.ogg" },
    { key = "sig_arpeggio",  label = "Rising Arpeggio (epic)",        group = "Addon (signature)", file = "fw_arpeggio.ogg" },
    { key = "sig_chime",     label = "Clean Chime (rare)",            group = "Addon (signature)", file = "fw_chime.ogg" },
    -- 1.0.94: shimmer build-up, brass hit, sparkle tail (hit at 0.43s)
    { key = "sig_heroic",    label = "Heroic Brass (tier 1)",         group = "Addon (signature)", file = "fw_t1_heroic.ogg" },
    { key = "wow_epic",      label = "Epic loot toast", group = "WoW", kit = { "UI_EPICLOOT_TOAST", 31578 } },
    { key = "wow_levelup",   label = "Level up",      group = "WoW", kit = { "LEVELUP", 888 } },
    { key = "wow_ready",     label = "Ready check",   group = "WoW", kit = { "READY_CHECK", 8960 } },
    { key = "own_epic",      label = "epic.ogg",      group = "Your own", own = "epic.ogg" },
    { key = "own_rare",      label = "rare.ogg",      group = "Your own", own = "rare.ogg" },
    { key = "own_tier1",     label = "tier1.ogg",     group = "Your own", own = "tier1.ogg" },
    { key = "own_custom1",   label = "custom1.ogg",   group = "Your own", own = "custom1.ogg" },
    { key = "own_custom2",   label = "custom2.ogg",   group = "Your own", own = "custom2.ogg" },
}
local BYKEY = {}
for _, c in ipairs(LS.CHOICES) do BYKEY[c.key] = c end
function LS:Choice(key) return BYKEY[key] end

function LS:Selected(tier)
    local key = ns.settings[FIELD[tier] or FIELD.rare]
    return BYKEY[key] and key or TIERS[tier].default
end
function LS:Select(tier, key)
    if not BYKEY[key] then return end
    ns.settings[FIELD[tier] or FIELD.rare] = key
end
function LS:Label(key)
    local c = BYKEY[key]
    if not c then return "?" end
    if c.own then return "Your own: " .. c.own end
    if c.kit then return "WoW: " .. c.label end
    return c.label
end

local function enabled(tier)
    if ns.settings.dropSounds == false then return false end
    if tier == "epic" then return ns.settings.dropSoundEpic ~= false end
    if tier == "rare" then return ns.settings.dropSoundRare ~= false end
end

-- Play a choice by key. Returns "addon" | "own" | "wow" | "missing" (your file wasn't found).
local handles = {}   -- sounds playing now, so the drop simulator can cut them off
local function keep(h) if h then handles[#handles + 1] = h; if #handles > 8 then table.remove(handles, 1) end end end
local function playKey(key)
    local c = BYKEY[key]
    if not c then return nil end
    if c.kit then
        local ok, _, h = pcall(PlaySound, (SOUNDKIT and SOUNDKIT[c.kit[1]]) or c.kit[2], "Master")
        if ok then keep(h) end
        return "wow"
    end
    local ok, willPlay, h = pcall(PlaySoundFile, DIR .. (c.file or c.own), "Master")
    if ok and willPlay then keep(h); return c.own and "own" or "addon" end
    return "missing"
end
function LS:StopSounds()
    for _, h in ipairs(handles) do if StopSound then pcall(StopSound, h, 150) end end
    wipe(handles)
end
LS.PlayKey = playKey

-- Play the sound picked for a tier. If your own file is missing, the tier's
-- addon sound plays instead (and, if even that is missing, WoW's epic toast).
function LS:Play(tier)
    if not TIERS[tier] then return end
    local key = LS:Selected(tier)
    local how = playKey(key)
    if how == "missing" then
        local back = playKey(TIERS[tier].default)
        if back == "missing" then playKey("wow_epic") end
    end
    return how, key
end

-- Which tier (if any) an item link earns. nil until the item's data is loaded.
local function tierFor(link)
    if not link then return nil end
    local itemID = C_Item.GetItemInfoInstant(link)
    if not itemID then return nil end
    local info = ns:ItemInfo(itemID)
    if not info then return nil, true end -- not cached yet
    if info.bindType ~= BIND_ON_EQUIP then return nil end
    if (info.quality or 0) >= TIERS.epic.quality then return "epic" end
    if info.quality == TIERS.rare.quality then return "rare" end
end
LS.TierFor = tierFor

-- Don't replay for the same drop (reopening a loot window, roll + loot window).
local recent = {}
local function fresh(key)
    local now = GetTime()
    if recent[key] and now - recent[key] < 60 then return false end
    recent[key] = now
    return true
end

-- Look at a batch of links from one drop event; play the best one once.
-- The loot filter (LootFilter.lua) decides what each item does.
function LS:Check(links, source, retried)
    if ns.settings.dropSounds == false then return end
    local LF = ns.LootFilter
    local best, bestLink, bestWhy, bestValue, bestDetail, pending = nil, nil, nil, nil, nil, false
    for _, link in ipairs(links) do
        local action, why, value, notLoaded, detail = LF:Classify(link)
        if notLoaded then pending = true end
        local better = action and (not best or LF.RANK[action] > LF.RANK[best]
            or (LF.RANK[action] == LF.RANK[best] and why == "list" and bestWhy ~= "list"))   -- your items win ties
        if better and fresh(link) then
            best, bestLink, bestWhy, bestValue, bestDetail = action, link, why, value, detail
        end
    end
    if best then
        LS:Fire(best, bestLink, bestWhy, bestValue, bestDetail)
    elseif pending and not retried then
        -- item data arrives a moment later the first time an item is seen
        C_Timer.After(0.4, function() LS:Check(links, source, true) end)
        return
    end
    if best and ns.settings.luckDebug then ns:Print("|cff888888[loot filter]|r", best, bestWhy, source) end
end

-- Which alert a drop is: valuable, tier1, epic or rare
function LS:AlertOf(action, why)
    if action == "tier1" then return "tier1" end
    if why == "bigworth" then return "valuable" end
    return action == "rare" and "rare" or "epic"
end

-- Play a drop's alert in the style picked for it (Settings > Loot sounds), or the
-- standard look: tier 1 celebration, or the sound + epic/rare popup.
function LS:Fire(action, link, why, value, extra, test)
    local alert = LS:AlertOf(action, why)
    local DS = ns.DropStyles
    local src = DS and DS:Source(alert) or alert   -- "Also use this alert for": play another alert's look
    local styled = DS and DS:Config(nil, src)
    local tag = test and " |cff999999(test)|r" or ""
    -- your own sound on the built-in animation
    local sound
    if styled and styled.anim == "standard" and src ~= "valuable" then sound, styled = styled.sound, nil end
    if styled then
        local title = (why == "list" and "Wanted drop!") or (why == "upgrade" and "Upgrade!")
            or (alert == "valuable" and "Valuable drop!") or (alert == "tier1" and "Tier 1 drop!")
            or (alert == "rare" and "Rare drop!") or "Epic drop!"
        local detail = link
        if value and value > 0 then detail = detail .. "  ·  ~" .. ns:Money(value, true) end
        if extra then detail = detail .. "  ·  |cff59ff73" .. extra .. "|r" end
        DS:Play(link, title .. tag, detail, nil, src)
    elseif src == "tier1" then
        if ns.settings.dropSounds ~= false then
            if sound and LS:Preview(sound, true) ~= "missing" then LS.lastJackpotKey = sound   -- the hit lands with this sound
            else LS:PlayJackpotSound() end
        end
        local banner = (alert ~= "tier1") and ((why == "list" and "WANTED DROP") or (why == "upgrade" and "UPGRADE")
            or (alert == "valuable" and "VALUABLE DROP") or (alert == "rare" and "RARE DROP") or "EPIC DROP") or nil
        LS:Jackpot(link, why, value, extra, banner)
    else
        local tier = src == "rare" and "rare" or "epic"
        if ns.settings.dropSounds ~= false then
            if not (sound and LS:Preview(sound, true) ~= "missing") then LS:Play(tier) end
        end
        local title = (why == "list" and "Wanted drop!") or ((why == "worth" or why == "bigworth") and "Valuable drop!") or (why == "upgrade" and "Upgrade!") or nil
        if why == "bigworth" and value and not extra then extra = "worth " .. ns:Money(value, true) .. " on the AH" end
        if test then title = (title or (tier == "epic" and "Epic drop!" or "Rare drop!")) .. tag end
        LS:Toast(tier, link, title, extra)
    end
end

-- Popup for the drop (same toast as streaks; the drop sound already played)
local TOAST_COLOR = { epic = { 0.64, 0.21, 0.93 }, rare = { 0.0, 0.44, 0.87 } }
function LS:Toast(tier, link, title, extra)
    if ns.settings.dropToast == false or not ns.Streaks or not link then return end
    local itemID = C_Item.GetItemInfoInstant(link)
    local icon = itemID and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)
    local detail = link
    if ns.Drops and itemID then
        local ah = ns.Drops:Values(itemID)
        if ah and ah > 0 then detail = link .. "  ·  ~" .. ns:Money(ah, true) end
    end
    if extra then detail = detail .. "  ·  |cff59ff73" .. extra .. "|r" end
    ns.Streaks:Notify(title or (tier == "epic" and "Epic drop!" or "Rare drop!"), detail, TOAST_COLOR[tier], icon, "none", tier)
end

-- Loot window (you or your group's loot)
ns:On("LOOT_READY", function()
    local links = {}
    for i = 1, (GetNumLootItems and GetNumLootItems() or 0) do
        local l = GetLootSlotLink(i)
        if l then links[#links + 1] = l end
    end
    if #links > 0 then LS:Check(links, "loot") end
end)

-- Group roll starts (Need/Greed window)
ns:On("START_LOOT_ROLL", function(rollID)
    local l = rollID and GetLootRollItemLink and GetLootRollItemLink(rollID)
    if l then LS:Check({ l }, "roll") end
end)

-- Loot history (modern client): a drop appears for the group
ns:On("LOOT_HISTORY_UPDATE_DROP", function(encounterID, lootListID)
    if not (C_LootHistory and C_LootHistory.GetSortedInfoForDrop) then return end
    local ok, info = pcall(C_LootHistory.GetSortedInfoForDrop, encounterID, lootListID)
    if ok and type(info) == "table" and info.itemHyperlink and not (issecretvalue and issecretvalue(info.itemHyperlink)) then
        LS:Check({ info.itemHyperlink }, "roll")
    end
end)

-- Preview a choice (dropdowns) or the current pick for a tier (/fw sounds test).
function LS:Preview(key, quiet)
    local how = playKey(key)
    local c = BYKEY[key]
    if how == "missing" then
        if not quiet then
            ns:Print(("|cffe05555Sounds/%s not found.|r Add it to the addon's Sounds folder and fully restart WoW (/fw sounds help)."):format(c.own or c.file or "?"))
        end
    end
    return how
end

function LS:Test(tier)
    if tier == "tier1" or tier == "jackpot" then LS:PlayJackpotSound(); ns:Print("Tier 1 sound: |cffffd100" .. LS:Label(LS:Selected("tier1")) .. "|r"); return end
    tier = (tier == "rare") and "rare" or "epic"
    local how, key = LS:Play(tier)
    if how == "missing" then
        ns:Print(("%s sound is set to |cffffd100%s|r, but that file wasn't found; played the addon's sound instead. Add the file and fully restart WoW (/fw sounds help)."):format(tier == "epic" and "Epic" or "Rare", LS:Label(key)))
    else
        ns:Print(("%s sound: |cffffd100%s|r"):format(tier == "epic" and "Epic" or "Rare", LS:Label(key)))
    end
end

---------------------------------------------------------------------------
-- Tier 1 drops: the jackpot
---------------------------------------------------------------------------
-- Bind-on-Equip epics WoW Forever players chase: world drops on Forever's pre-raid
-- best-in-slot lists (Dec 2026). Matched by name, so they work whatever the item ID.
-- Any BoE epic worth at least ns.settings.jackpotMin at the AH counts too.
LS.TIER1 = {
    ["Mindtear Band"] = true, ["The Lion Horn of Stormwind"] = true, ["Precisely Calibrated Boomstick"] = true,
    ["Hammer of Bestial Fury"] = true, ["Stockade Pauldrons"] = true, ["Jeweled Amulet of Cainwyn"] = true,
    ["Libram of Fervor"] = true, ["Shadowblade"] = true, ["Teebu's Blazing Longsword"] = true,
    ["Hand of Edward the Odd"] = true, ["Glowing Brightwood Staff"] = true, ["Ring of Entropy"] = true,
    ["Elemental Mage Staff"] = true,
}

-- Is this a tier 1 drop? Returns true, why ("bis" | "value"), AH value.
function LS:IsTier1(link, minValue)
    if not link then return false end
    local itemID = C_Item.GetItemInfoInstant(link)
    local info = itemID and ns:ItemInfo(itemID)
    if not info or info.bindType ~= BIND_ON_EQUIP or (info.quality or 0) < 4 then return false end
    local ah = ns.Drops and ns.Drops:Values(itemID)
    if LS.TIER1[info.name] then return true, "bis", ah end
    if ah and ah >= (minValue or ns.settings.jackpotMin or 3000000) then return true, "value", ah end
    return false, nil, ah
end

-- When each sound's big hit lands (seconds), so the flash and shockwave land with it.
LS.HIT = { sig_heroic = 0.43, jackpot = 1.15, drop_reveal = 0.82, drop_star = 0.6, drop_synth = 0.25, epic_radiant = 0.26, epic_gong = 0.18, epic_starfall = 0.32 }

-- The tier 1 sound picked in its dropdown (Card Reveal by default, or your own tier1.ogg).
-- Returns the key that played, for the timing above.
function LS:PlayJackpotSound()
    local key = LS:Selected("tier1")
    if playKey(key) == "missing" then
        key = TIERS.tier1.default
        if playKey(key) == "missing" then playKey("wow_epic"); key = "wow_epic" end
    end
    LS.lastJackpotKey = key
    return key
end

local jp
local function buildJackpot()
    if jp then return jp end
    local Th = ns.Theme
    jp = CreateFrame("Button", "ForgewiseJackpot", UIParent)
    jp:SetSize(560, 210)
    jp:SetPoint("CENTER", UIParent, "CENTER", 0, 150)
    jp:SetFrameStrata("FULLSCREEN_DIALOG")
    jp:SetFrameLevel(60)
    jp:Hide()
    jp.holder = CreateFrame("Frame", nil, jp)          -- rays live here, behind the icon
    jp.holder:SetSize(76, 76); jp.holder:SetPoint("TOP", 0, -6)
    jp.holder:SetFrameLevel(jp:GetFrameLevel() + 1)
    jp.iconFrame = CreateFrame("Frame", nil, jp, "BackdropTemplate")
    jp.iconFrame:SetSize(76, 76); jp.iconFrame:SetPoint("CENTER", jp.holder)
    jp.iconFrame:SetFrameLevel(jp:GetFrameLevel() + 5)
    if jp.iconFrame.SetBackdrop then
        jp.iconFrame:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 3 })
    end
    jp.icon = jp.iconFrame:CreateTexture(nil, "ARTWORK")
    jp.icon:SetPoint("TOPLEFT", 3, -3); jp.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    jp.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local textFrame = CreateFrame("Frame", nil, jp)
    textFrame:SetAllPoints(); textFrame:SetFrameLevel(jp:GetFrameLevel() + 6)
    -- soft dark oval behind the words so the rays never wash them out
    jp.textBack = textFrame:CreateTexture(nil, "BACKGROUND")
    jp.textBack:SetTexture(ns.FX and ns.FX.TEX.glow or "Interface\\Buttons\\WHITE8x8")
    jp.textBack:SetVertexColor(0, 0, 0); jp.textBack:SetAlpha(0.85)
    jp.textBack:SetSize(640, 190); jp.textBack:SetPoint("TOP", jp.holder, "BOTTOM", 0, 26)
    jp.banner = textFrame:CreateFontString(nil, "OVERLAY")
    Th:Style(jp.banner, 15, "none", "OUTLINE")
    jp.banner:SetPoint("TOP", jp.holder, "BOTTOM", 0, -14)
    jp.name = textFrame:CreateFontString(nil, "OVERLAY")
    Th:Style(jp.name, 28, "none", "THICKOUTLINE")
    jp.name:SetPoint("TOP", jp.banner, "BOTTOM", 0, -6)
    jp.sub = textFrame:CreateFontString(nil, "OVERLAY")
    Th:Style(jp.sub, 13, "none", "OUTLINE")
    jp.sub:SetPoint("TOP", jp.name, "BOTTOM", 0, -8)
    jp.hint = textFrame:CreateFontString(nil, "OVERLAY")
    Th:Style(jp.hint, 9, "dim")
    jp.hint:SetPoint("TOP", jp.sub, "BOTTOM", 0, -6)
    jp.hint:SetText("Forgewise · click to close")
    jp:RegisterForClicks("AnyUp")
    jp:SetScript("OnClick", function() LS:EndJackpot(0.4) end)
    jp:SetScript("OnEnter", function(self)
        if self.link then GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); pcall(GameTooltip.SetHyperlink, GameTooltip, self.link); GameTooltip:Show() end
    end)
    jp:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return jp
end

local run = 0
function LS:EndJackpot(fade)
    if not jp or not jp:IsShown() then return end
    run = run + 1
    local FX = ns.FX
    if jp.rays then jp.rays:Stop(fade); jp.rays = nil end
    local a0 = jp:GetAlpha()
    FX:Tween(fade, function(p) jp:SetAlpha(a0 * (1 - p)) end, function() jp:Hide(); jp:SetAlpha(1) end)
    FX:FadeDim(fade)       -- takes the dim over, so its own scheduled fade can't darken the screen again
    FX:FadeEdges(fade)
end

-- The full show. why/value only change the line under the name.
function LS:Jackpot(link, why, value, extra, banner)
    local FX = ns.FX
    if not FX or not link then return end
    if why == nil then local _, w, v = LS:IsTier1(link); why, value = w, v end
    local f = buildJackpot()
    run = run + 1
    local myRun = run
    if f.rays then f.rays:Stop(0.1); f.rays = nil end
    local itemID = C_Item.GetItemInfoInstant(link)
    local info = itemID and ns:ItemInfo(itemID)
    f.link = link
    f.icon:SetTexture((info and info.icon) or (itemID and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)) or 134400)
    local qc = { 0.64, 0.21, 0.93 }
    if f.iconFrame.SetBackdropBorderColor then f.iconFrame:SetBackdropBorderColor(qc[1], qc[2], qc[3], 1) end
    f.banner:SetText("|cffffd257" .. ((banner or "TIER 1 DROP"):gsub("(.)", "%1 "):gsub(" $", "")) .. "|r")
    f.name:SetText(link)
    local bits = {}
    if why == "bis" then bits[#bits + 1] = "Pre-raid best in slot" end
    if why == "mount" then bits[#bits + 1] = "Mount!" end
    if why == "chase" then bits[#bits + 1] = "Chase drop: " .. (extra or "rare epic") end
    if why == "legendary" then bits[#bits + 1] = "Legendary" end
    if why == "list" then bits[#bits + 1] = "On your loot filter" end
    if why == "upgrade" then bits[#bits + 1] = "Big upgrade: " .. (extra or "for your spec") end
    if value and value > 0 and why ~= "upgrade" and why ~= "chase" then bits[#bits + 1] = "~" .. ns:Money(value, true) .. " at the AH" end
    if #bits == 0 then bits[1] = "A rare Bind on Equip epic" end
    f.sub:SetText("|cffffe6a0" .. table.concat(bits, "  ·  ") .. "|r")

    local C = FX.COLORS
    local reduced = FX.Reduced()
    f:SetAlpha(0); f:Show()
    f.iconFrame:SetScale(1)
    local x, y = FX:CenterOf(f.iconFrame)
    local BUILD = LS.HIT[LS.lastJackpotKey or LS:Selected("tier1")] or 0.5   -- the sound's hit lands here
    LS.lastJackpotKey = nil
    FX:Dim(0.55, 0.9, 6.6, 1.2)
    if not reduced then
        FX:Beam(x, y, { 1.0, 0.9, 0.6 }, math.max(BUILD, 0.35), 1.4, 1.2, 120)
        FX:EdgeFlash(C.gold, 0.25, BUILD + 0.2, 1)
    end
    FX:After(BUILD, function()
        if myRun ~= run then return end
        f:SetAlpha(1)
        if not reduced then
            FX:ScreenFlash(C.white, 0.7, 0.8)
            FX:Ring(x, y, C.gold, 40, 1100, 1.0, 1)
            FX:Ring(x, y, C.white, 20, 700, 0.7, 0.9)
            FX:Burst(x, y, 80, { C.gold, C.white, C.orange, C.epicLight, C.gold }, 720, 1.7, 320, 28)
            FX:EdgeFlash(C.gold, 0.7, 2.4, 1)
            FX:Punch(f.iconFrame, 2.6, 0.45)
            f.rays = FX:Rays(f.holder, C.gold, 460, 1.0, 0.3)
            FX:Rain(5.4, 26, { C.gold, C.white, C.epicLight }, FX.Screen():GetWidth() * 0.25, FX.Screen():GetWidth() * 0.75)
        end
    end)
    FX:After(BUILD + 0.62, function()   -- the second, higher bell
        if myRun ~= run or reduced then return end
        FX:Ring(x, y, C.epicLight, 30, 820, 0.9, 0.9)
        FX:Burst(x, y, 34, { C.white, C.gold, C.epicLight }, 520, 1.4, 260, 20)
    end)
    FX:After(BUILD + 6.4, function() if myRun == run then LS:EndJackpot(1.2) end end)
end

-- Drop simulator (Loot sounds page, /fw sounds sim rare|epic|tier1): the whole show a
-- real drop gets with your current settings: sound, popup, screen glow and sparks.
LS.SIM_ITEMS = {
    rare = "|cff0070dd|Hitem:1482::::::::60:::::::|h[Shadowfang]|h|r",
    epic = "|cffa335ee|Hitem:7960::::::::60:::::::|h[Truesilver Champion]|h|r",
}
-- Clicking again restarts the show: whatever is playing or queued is dropped first.
function LS:StopShow()
    if ns.Streaks and ns.Streaks.Interrupt then ns.Streaks:Interrupt() end
    if jp and jp:IsShown() then
        run = run + 1
        if jp.rays then if jp.rays.Kill then jp.rays:Kill() else jp.rays:Stop(0.01) end; jp.rays = nil end
        jp:Hide(); jp:SetAlpha(1)
        if jp.iconFrame then jp.iconFrame:SetScale(1) end
    end
    if ns.FX then ns.FX:ClearAll() end
    LS:StopSounds()
end

-- A pretend drop of each alert, as it would look with your settings.
function LS:Simulate(tier)
    LS:StopShow()
    if tier == "tier1" or tier == "jackpot" then return LS:TestJackpot() end
    if tier == "valuable" then
        if ns.DropStyles then return ns.DropStyles:Preview() end
        return
    end
    tier = (tier == "rare") and "rare" or "epic"
    if ns.settings.dropToast == false and ns.settings.dropSounds ~= false and not (ns.DropStyles and ns.DropStyles:Config(nil, tier)) then
        LS:Play(tier)
        ns:Print("Drop popup is off (Settings > Loot alerts), so the simulated drop only played its sound.")
        return
    end
    LS:Fire(tier, LS.SIM_ITEMS[tier], "boe", nil, nil, true)
end

-- /fw fx jackpot: a pretend drop of the most wanted world epic.
function LS:TestJackpot()
    local link = "|cffa335ee|Hitem:20632::::::::60:::::::|h[Mindtear Band]|h|r"
    LS:Fire("tier1", link, "bis", 5200000)
end
