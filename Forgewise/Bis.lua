-- Forgewise: BiS glow on drops
--
-- Items on a BiS list for your specs glow on the loot window and the group roll frames,
-- but only when they'd be better than what you're wearing (higher on the same list).
--
--   Main spec (the spec you're in)      Off-spec (your other chosen specs, /fw specs)
--   BiS (rank 1)      orange            pink    + "OS" tag, thinner edge
--   Ranks 2 to 5      purple            teal
--   Ranks 6 to 10     blue              silver
--
-- The lists come from the AtlasLoot Forever "BiS ToolTip" addon (AtlasBIStooltips) when it's
-- installed: read at runtime, nothing copied, like Auctionator prices. Without it, no glow.
-- Its lists rank each slot 1, 2, 3...; the phase is the one picked in that addon (Phase 0 default).
--
--   ns.settings.bisGlow          on/off (on)
--   ns.settings.bisGlowOffspec   off-spec glow too (on)
local _, ns = ...
local B = {}
ns.Bis = B

B.COLORS = {
    main = { bis = { 1.0, 0.50, 0.0, strong = true }, top5 = { 0.64, 0.21, 0.93, strong = true }, top10 = { 0.0, 0.44, 0.87, strong = true } },
    off  = { bis = { 1.0, 0.31, 0.64 }, top5 = { 0.13, 0.79, 0.71 }, top10 = { 0.78, 0.80, 0.84 } },
}
B.HEX = {
    main = { bis = "ff8000", top5 = "a335ee", top10 = "0070dd" },
    off  = { bis = "ff4fa3", top5 = "20c9b5", top10 = "c8cdd6" },
}

-- Forgewise spec name -> the spec name AtlasLoot's lists use (without "_P0")
B.SPEC_MAP = {
    WARRIOR = { Arms = "Arms", Fury = "Fury", Protection = "Prot" },
    PALADIN = { Holy = "Holy", Protection = "Prot", Retribution = "Ret" },
    HUNTER  = { ["Beast Mastery"] = "BM", Marksmanship = "MM", Survival = "Surv" },
    ROGUE   = { Assassination = "Combat", Combat = "Combat", Subtlety = "Combat" },   -- only a Combat list exists
    PRIEST  = { Discipline = "Holy", Holy = "Holy", Shadow = "Shadow" },
    SHAMAN  = { Elemental = "Elemental", Enhancement = "Enhance", Restoration = "Resto" },
    MAGE    = { Arcane = "Arcane", Fire = "Fire", Frost = "Frost" },
    WARLOCK = { Affliction = "Affliction", Demonology = "Demonology", Destruction = "Destruction" },
    DRUID   = { Balance = "Balance", ["Feral (Cat)"] = "Feral", ["Feral (Bear)"] = "Tank", Restoration = "Resto" },
}

local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
B.SLOTS = SLOTS

local function enabled() return ns.settings and ns.settings.bisGlow ~= false end
local function src() local s = rawget(_G, "sliccNote"); return type(s) == "table" and type(s.Items) == "table" and type(s.BIS) == "table" and s or nil end
function B:Available() return src() ~= nil end

local function classToken() return select(2, UnitClass("player")) end
local function className(tok) return tok and (tok:sub(1, 1) .. tok:sub(2):lower()) end

-- The list phase picked in AtlasLoot's BiS addon (0 = "_P0", 1 = no suffix, 2/3 = "_P2"/"_P3")
local function phaseMatches(spec)
    local db = rawget(_G, "slcDB")
    local p = type(db) == "table" and tonumber(db.bisPhase) or 0
    if p == 1 then return not spec:match("_P%d+$") end
    return spec:match("_P" .. p .. "$") ~= nil
end

-- Rank of an item on a spec's list (1 = BiS), or nil
function B:Rank(itemID, atlasSpec)
    local s = src()
    if not s or not itemID or not atlasSpec then return nil end
    local entries = s.Items[tostring(itemID)] or s.Items[tonumber(itemID)]
    if type(entries) ~= "table" then return nil end
    local cls = className(classToken())
    local best
    for key, rank in pairs(entries) do
        local rec = s.BIS[key]
        if type(rec) == "table" and rec.class == cls and type(rec.spec) == "string" and phaseMatches(rec.spec)
            and rec.spec:gsub("_P%d+$", "") == atlasSpec then
            local r = tonumber(rank)
            if r and (not best or r < best) then best = r end
        end
    end
    return best
end

-- Your specs: main = the one you're in, offs = the others you picked in /fw specs
function B:Specs()
    local G = ns.Gear
    local map = B.SPEC_MAP[classToken()] or {}
    local main
    local sel = G and G.SelectedSpecs and G:SelectedSpecs()
    local picked = {}
    for _, s in ipairs(sel or {}) do picked[s.name] = true end
    local active = G and G.ActiveSpec and G:ActiveSpec()
    if active then
        local cands = {}
        for fw, at in pairs(map) do
            local base = fw:gsub("%s*%(.*%)", "")
            if active == fw or active:lower():find(base:lower(), 1, true) then cands[#cands + 1] = { fw = fw, at = at } end
        end
        -- one talent tree, two specs (Feral cat/bear, Disc/Holy): the one you picked, else the first by name
        table.sort(cands, function(a, b)
            if (picked[a.fw] and 1 or 0) ~= (picked[b.fw] and 1 or 0) then return picked[a.fw] ~= nil end
            return a.fw < b.fw
        end)
        main = cands[1]
    end
    local offs = {}
    for _, s in ipairs(sel or {}) do
        local at = map[s.name]
        if at and not (main and main.at == at) then offs[#offs + 1] = { fw = s.name, at = at } end
    end
    return main, offs
end

local function tierOf(rank)
    if not rank then return nil end
    if rank == 1 then return "bis" elseif rank <= 5 then return "top5" elseif rank <= 10 then return "top10" end
end
B.Tier = tierOf

-- The rank you're wearing in that slot on the same list (worst of a pair: rings, trinkets, 1H)
function B:EquippedRank(equipLoc, atlasSpec, itemID)
    local slots = SLOTS[equipLoc]
    if not slots then return nil, true end
    local worst = 0
    for _, slot in ipairs(slots) do
        local id = GetInventoryItemID and GetInventoryItemID("player", slot)
        if id == itemID then return 0 end   -- already wearing it
        local r = id and B:Rank(id, atlasSpec) or 99
        if r > worst then worst = r end
    end
    return worst
end

-- What glow a drop gets: { tier = "bis"|"top5"|"top10", rank, off = bool, spec, color, hex } or nil
function B:ForItem(link)
    if not enabled() or not link or not src() then return nil end
    if issecretvalue and issecretvalue(link) then return nil end
    local itemID, _, _, equipLoc = C_Item.GetItemInfoInstant(link)
    if not itemID or not SLOTS[equipLoc] then return nil end
    local main, offs = B:Specs()
    local function check(spec, off)
        local r = B:Rank(itemID, spec.at)
        local t = tierOf(r)
        if not t then return nil end
        if r >= B:EquippedRank(equipLoc, spec.at, itemID) then return nil end   -- not better than yours
        local k = off and "off" or "main"
        return { tier = t, rank = r, off = off, spec = spec.fw, color = B.COLORS[k][t], hex = B.HEX[k][t] }
    end
    if main then
        local res = check(main, false)
        if res then return res end
    end
    if ns.settings.bisGlowOffspec == false then return nil end
    local best
    for _, s in ipairs(offs) do
        local res = check(s, true)
        if res and (not best or res.rank < best.rank) then best = res end
    end
    return best
end

-- Tag text: "BiS", "#3", "OS BiS", "OS #4"
function B:TagText(res)
    local t = res.rank == 1 and "BiS" or ("#" .. res.rank)
    return res.off and ("OS " .. t) or t
end

---------------------------------------------------------------------------
-- Glow + tag on a Blizzard item box (kept in our own table, never on their frames)
---------------------------------------------------------------------------
local marks = setmetatable({}, { __mode = "k" })   -- frame -> { glows = {color = g}, tag }
local hooked = setmetatable({}, { __mode = "k" })

local function tagFor(frame)
    local m = marks[frame]
    if m.tag then return m.tag end
    local t = CreateFrame("Frame", nil, UIParent)
    t:SetFrameStrata("DIALOG")
    t:SetSize(30, 12)
    t.bg = t:CreateTexture(nil, "BACKGROUND"); t.bg:SetAllPoints(); t.bg:SetTexture("Interface\\Buttons\\WHITE8x8")
    t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    t.text:SetPoint("CENTER", 0, 0)
    t.text:SetTextColor(0.1, 0.08, 0.05)
    t:SetScript("OnUpdate", function(self) if not frame:IsVisible() then self:Hide() end end)
    m.tag = t
    return t
end

function B:Mark(frame, res)
    if not frame then return end
    local m = marks[frame] or { glows = {} }
    marks[frame] = m
    for c, g in pairs(m.glows) do if not res or c ~= res.color then g:Stop() end end
    if not res then
        if m.tag then m.tag:Hide() end
        m.res = nil
        return
    end
    local g = m.glows[res.color]
    if not g then g = ns:MakeGlow(frame, res.color, res.off and 1 or 2); m.glows[res.color] = g end
    g:Start()
    local t = tagFor(frame)
    t:ClearAllPoints(); t:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 4, -6)
    local c = res.color
    t.bg:SetVertexColor(c[1], c[2], c[3], 0.95)
    t.text:SetText(B:TagText(res))
    t:SetWidth(math.max(22, (t.text:GetStringWidth() or 20) + 8))
    t:Show()
    m.res = res
end
function B:MarkOf(frame) return marks[frame] and marks[frame].res end

---------------------------------------------------------------------------
-- Loot window and group roll frames
---------------------------------------------------------------------------
local function lootButtons()
    local out = {}
    local LF = rawget(_G, "LootFrame")
    if LF and LF.ScrollBox and LF.ScrollBox.ForEachFrame then
        pcall(LF.ScrollBox.ForEachFrame, LF.ScrollBox, function(f)
            local d = f.GetElementData and f:GetElementData()
            local slot = (type(d) == "table" and d.slotIndex) or (f.GetSlotIndex and f:GetSlotIndex())
            if slot then out[#out + 1] = { f.Item or f, slot } end
        end)
    end
    for i = 1, 8 do
        local b = rawget(_G, "LootButton" .. i)
        if b and b:IsShown() and b.slot then out[#out + 1] = { b, b.slot } end
    end
    return out
end

function B:PaintLoot()
    for _, e in ipairs(lootButtons()) do
        local link = GetLootSlotLink and GetLootSlotLink(e[2])
        local ok, res = pcall(B.ForItem, B, link)
        B:Mark(e[1], ok and res or nil)
    end
end

function B:PaintRolls()
    for i = 1, (NUM_GROUP_LOOT_FRAMES or 4) do
        local f = rawget(_G, "GroupLootFrame" .. i)
        if f then
            local box = f.IconFrame or f
            local res
            if f:IsShown() and f.rollID and GetLootRollItemLink then
                local ok, r = pcall(B.ForItem, B, GetLootRollItemLink(f.rollID))
                res = ok and r or nil
            end
            B:Mark(box, res)
            if not hooked[f] and f.HookScript then
                hooked[f] = true
                f:HookScript("OnHide", function() B:Mark(box, nil) end)
            end
        end
    end
end

local function soon(fn) if C_Timer and C_Timer.After then C_Timer.After(0.05, fn) else fn() end end
ns:On("LOOT_OPENED", function() soon(function() B:PaintLoot() end) end)
ns:On("LOOT_READY", function() soon(function() B:PaintLoot() end) end)
ns:On("LOOT_SLOT_CLEARED", function() soon(function() B:PaintLoot() end) end)
ns:On("LOOT_CLOSED", function() for _, e in ipairs(lootButtons()) do B:Mark(e[1], nil) end end)
ns:On("START_LOOT_ROLL", function() soon(function() B:PaintRolls() end) end)
ns:On("CANCEL_LOOT_ROLL", function() soon(function() B:PaintRolls() end) end)
