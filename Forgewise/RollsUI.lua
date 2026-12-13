-- Forgewise: luck meter (damage-meter style)
--   Simple (default): your current group's luck this session, nothing else.
--   Detailed (Hub > Roll luck > Detailed meter): the views, scopes and item tracker below.
--   Luck MMR lives on player tooltips and in the hub, not here.
--   Title       dropdown: Roll luck / Loot luck / Need vs greed / Average roll / Rolls
--   Scope       Session | Character | All chars
--   Rows        you + your current group (toggle: everyone); luck views unluckiest
--               first, win-% views highest first; bar colour = luck percentile
--   Hover       full breakdown; skull marks the unluckiest, star the luckiest
local _, ns = ...
local R = ns.Rolls
local A = ns.ACCENT

local W, ROW_FULL, MAX_ROWS = 300, 22, 12
local ROW_H = ROW_FULL -- 17 in compact mode (Appearance > Compact luck meter)
local LIST_FULL, LIST_SIMPLE = 74, 30
local LIST_TOP = LIST_FULL -- header + scope tabs + item search (30 in the simple meter)
local function simple() return ns.settings.luckSimple ~= false end
-- Two views: luck (the usual meter) and loot (each player's total loot value, most first)
local function lootView() return ns.settings.luckView == "loot" and ns.settings.luckLootValue ~= false end
-- loot value is tracked two ways: AH value (or vendor if higher) and vendor value
local function lootMetric() return ns.settings.lootValueKind == "vendor" and "vendor" or "value" end
local VALUE = { value = true, vendor = true }
local METRICS = { "vsgroup", "value", "vendor", "luck", "loot", "winall", "winneed", "wingreed", "need", "avg", "count" }
local METRIC_TITLE = { vsgroup = "You vs group", mmr = "Luck MMR", luck = "Roll luck", loot = "Loot luck", winall = "Win % (all)", winneed = "Win % (Need)",
    wingreed = "Win % (Greed)", need = "Need vs greed", avg = "Average roll", count = "Rolls", value = "AH value", vendor = "Vendor value" }
local WIN_FIELD = { winall = "winAll", winneed = "winNeed", wingreed = "winGreed" }

local Th = ns.Theme
local function txt(parent, size, justify, flags, role)
    local f = parent:CreateFontString(nil, "OVERLAY")
    Th:Style(f, size, role or "text", flags)
    f:SetJustifyH(justify or "LEFT"); f:SetWordWrap(false)
    return f
end
-- accent-colored texture that follows the theme
local function acc(tex, a, vertex)
    local function p()
        if vertex then tex:SetVertexColor(A[1], A[2], A[3], a or 1) else tex:SetColorTexture(A[1], A[2], A[3], a or 1) end
    end
    p(); Th:OnChange(p)
end
local function roleTex(tex, role, a)
    local function p() local c = Th.C[role]; tex:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1) end
    p(); Th:OnChange(p)
end

-- red (0) -> amber (0.5) -> green (1)
local function luckColor(p)
    p = math.max(0, math.min(1, p or 0.5))
    if p < 0.5 then
        local t = p / 0.5
        return 0.85, 0.25 + 0.5 * t, 0.22 + 0.08 * t
    end
    local t = (p - 0.5) / 0.5
    return 0.85 - 0.5 * t, 0.75 + 0.12 * t, 0.30 + 0.12 * t
end

local function classColor(class)
    local c = class and (RAID_CLASS_COLORS or {})[class]
    if c then return c.r, c.g, c.b end
    return 0.85, 0.85, 0.85
end

local function textButton(parent, label, w)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 50, 18)
    b.t = txt(b, 11, "CENTER"); b.t:SetAllPoints(); b.t:SetText(label)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetPoint("BOTTOMLEFT", 4, 0); b.line:SetPoint("BOTTOMRIGHT", -4, 0); b.line:SetHeight(1)
    acc(b.line, 1); b.line:Hide()
    b:SetScript("OnEnter", function(self) if not self.active then self.t:SetTextColor(Th:Color("text")) end end)
    b:SetScript("OnLeave", function(self) if not self.active then self.t:SetTextColor(Th:Color("muted")) end end)
    Th:OnChange(function() if b.SetActive then b:SetActive(b.active) end end)
    function b:SetActive(on)
        self.active = on
        self.line:SetShown(on)
        if on then self.t:SetTextColor(Th:Color("accentHi")) else self.t:SetTextColor(Th:Color("muted")) end
    end
    b:SetActive(false)
    return b
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------
local M = CreateFrame("Frame", "WoWForDummiesLuck", UIParent, "BackdropTemplate")
ns.LuckMeter = M
M:SetSize(W, 120)
M:SetPoint("RIGHT", UIParent, "RIGHT", -60, 0)
M:SetFrameStrata("MEDIUM")
M:SetMovable(true); M:EnableMouse(true); M:SetClampedToScreen(true)
M:RegisterForDrag("LeftButton")
M:SetScript("OnDragStart", function(self) if not ns.settings.luckLocked then self:StartMoving() end end)
M:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.settings.luckPos = { p, rp, x, y }
end)
Th:Window(M)
M:Hide()

local accent = M:CreateTexture(nil, "ARTWORK")
acc(accent, 1)
accent:SetPoint("TOPLEFT", 1, -1); accent:SetPoint("TOPRIGHT", -1, -1); accent:SetHeight(2)

M.LootMetric = lootMetric

-- metric dropdown (the title)
local METRIC_DESC = {
    vsgroup = "Overall luck % next to your group's",
    mmr = "Rating that tracks recent luck, shared",
    luck = "Average roll vs fair dice",
    loot = "Contested loot won vs fair share",
    need = "Share of loot rolls that were Need",
    winall = "Contested loot rolls won, vs fair share",
    winneed = "Contested Need rolls won, vs fair share",
    wingreed = "Contested Greed rolls won, vs fair share",
    avg = "Raw average roll (1-100)",
    count = "How many rolls",
    value = "Loot at AH prices (vendor if higher)",
    vendor = "Loot at vendor prices",
}

local title = CreateFrame("Button", nil, M, "BackdropTemplate")
title:SetPoint("TOPLEFT", 5, -5); title:SetSize(136, 20)
Th:Paint(title, "chip")
title.t = txt(title, 12); title.t:SetPoint("LEFT", 7, 0); title.t:SetPoint("RIGHT", -18, 0)
title.arrow = txt(title, 10, "CENTER"); title.arrow:SetPoint("RIGHT", -6, 0); title.arrow:SetText("v")
Th:Style(title.arrow, nil, "accent")
title:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(A[1], A[2], A[3], 1) end)
title:SetScript("OnLeave", function(self)
    if not (M.menu and M.menu:IsShown()) then Th:Paint(self, "chip") end
end)

local menu = CreateFrame("Frame", nil, M, "BackdropTemplate")
M.menu = menu
menu:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
menu:SetWidth(210)
menu:SetFrameStrata("DIALOG")
Th:Paint(menu, "popup")
menu:EnableMouse(true)
menu:Hide()
menu.items = {}
local ITEM_H = 34
for i, key in ipairs(METRICS) do
    local it = CreateFrame("Button", nil, menu)
    it:SetHeight(ITEM_H)
    it:SetPoint("TOPLEFT", 1, -1 - (i - 1) * ITEM_H); it:SetPoint("TOPRIGHT", -1, -1 - (i - 1) * ITEM_H)
    it.hl = it:CreateTexture(nil, "HIGHLIGHT"); it.hl:SetAllPoints(); acc(it.hl, 0.12)
    it.sel = it:CreateTexture(nil, "ARTWORK")
    it.sel:SetPoint("TOPLEFT", 0, -4); it.sel:SetPoint("BOTTOMLEFT", 0, 4); it.sel:SetWidth(2)
    acc(it.sel, 1)
    it.name = txt(it, 12); it.name:SetPoint("TOPLEFT", 10, -5); it.name:SetText(METRIC_TITLE[key])
    it.desc = txt(it, 10); it.desc:SetPoint("BOTTOMLEFT", 10, 5); it.desc:SetText(METRIC_DESC[key])
    Th:Style(it.desc, nil, "muted")
    it.check = txt(it, 12, "RIGHT"); it.check:SetPoint("RIGHT", -8, 0); it.check:SetText((ns.Theme.AC() .. "*|r"))
    it:SetScript("OnClick", function()
        -- "AH value" / "Vendor value" are the Loot tab; anything else is a luck view
        if VALUE[key] then ns.settings.luckView = "loot"; ns.settings.lootValueKind = (key == "vendor") and "vendor" or "ah"
        else ns.settings.luckView = "luck"; ns.settings.luckMetric = key end
        ns.settings.luckItem = nil -- picking a view leaves item mode
        menu:Hide()
        M:Render()
    end)
    it.key = key
    menu.items[i] = it
end
menu:SetHeight(#METRICS * ITEM_H + 2)

function menu:Sync()
    local cur = lootView() and lootMetric() or (ns.settings.luckMetric or "luck")
    local n = 0
    for _, it in ipairs(self.items) do
        local show = not VALUE[it.key] or ns.settings.luckLootValue ~= false
        it:SetShown(show)
        if show then
            it:ClearAllPoints()
            it:SetPoint("TOPLEFT", 1, -1 - n * ITEM_H); it:SetPoint("TOPRIGHT", -1, -1 - n * ITEM_H)
            n = n + 1
        end
    end
    self:SetHeight(n * ITEM_H + 2)
    for _, it in ipairs(self.items) do
        local on = it.key == cur
        it.sel:SetShown(on); it.check:SetShown(on)
        if on then it.name:SetTextColor(Th:Color("accentHi")) else it.name:SetTextColor(Th:Color("text")) end
    end
end

-- close on any click outside the menu
menu:SetScript("OnShow", function(self)
    self:Sync()
    title.arrow:SetText("^")
    self:RegisterEvent("GLOBAL_MOUSE_DOWN")
end)
menu:SetScript("OnHide", function(self)
    title.arrow:SetText("v")
    Th:Paint(title, "chip")
    self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
end)
menu:SetScript("OnEvent", function(self)
    if not self:IsMouseOver() and not title:IsMouseOver() then self:Hide() end
end)

title:SetScript("OnClick", function()
    if menu:IsShown() then menu:Hide() else menu:Show(); Th:PlacePopup(menu, title, "left") end
end)
M:HookScript("OnHide", function() menu:Hide() end)

local close = textButton(M, "x", 18)
close:SetPoint("TOPRIGHT", -4, -5)
close:SetScript("OnClick", function() M:Hide(); ns.settings.luckShown = false end)

local moreBtn = textButton(M, "more", 38)
moreBtn:SetPoint("RIGHT", close, "LEFT", -2, 0)
moreBtn:SetScript("OnClick", function() if ns.Hub then ns.Hub:Open("luck") end end)
moreBtn:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("More luck")
    GameTooltip:AddLine("Luck MMR, your party/raid, every player you've rolled with, the detailed meter and settings.", 1, 1, 1, true)
    GameTooltip:Show()
end)
moreBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

-- Luck | Loot tabs
local viewTabs = {}
for i, v in ipairs({ { "luck", "Luck" }, { "loot", "Loot" } }) do
    local b = textButton(M, v[2], 38)
    b.view = v[1]
    b:SetScript("OnClick", function(self)
        ns.settings.luckView = self.view
        M.offset = 0
        M:Render()
    end)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if self.view == "loot" then
            GameTooltip:SetText("Loot value")
            GameTooltip:AddLine("What each player has looted, most first. Pick AH value or Vendor value from the title dropdown: AH value counts each item at its AH price after the cut (vendor if higher), Vendor value at what a vendor pays.", 1, 1, 1, true)
        else
            GameTooltip:SetText("Luck")
            GameTooltip:AddLine("Roll luck, loot won and the other luck stats.", 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    viewTabs[i] = b
end
viewTabs[2]:SetPoint("LEFT", viewTabs[1], "RIGHT", 0, 0)
M.viewTabs = viewTabs

local resetBtn = textButton(M, "reset", 38)
resetBtn:SetPoint("RIGHT", close, "LEFT", -2, 0)
-- reset: clears what you're looking at, after a confirmation
local confirm = CreateFrame("Frame", nil, M, "BackdropTemplate")
M.resetConfirm = confirm
confirm:SetFrameStrata("DIALOG"); confirm:SetToplevel(true)
Th:Paint(confirm, "popup")
confirm:EnableMouse(true); confirm:Hide()
confirm:SetPoint("TOP", M, "TOP", 0, -26); confirm:SetWidth(270)
confirm.text = txt(confirm, 11, "CENTER"); confirm.text:SetPoint("TOPLEFT", 10, -10); confirm.text:SetPoint("TOPRIGHT", -10, -10)
confirm.btns = {}
for i = 1, 3 do
    local b = textButton(confirm, "", 80)
    b:SetHeight(20)
    confirm.btns[i] = b
end
local function wipeScope(what)
    if what == "character" then
        R:WipeCharacter()
    elseif what == "lifetime" then
        ns.db.rolls.lifetime = {}
    end
    R:ResetSession()   -- the session is part of every larger total, so it goes too
    R:Changed()
end
-- Generic confirm box on the meter (or the screen centre when the meter is hidden).
-- opts = { { label, fn }, ..., { "Cancel" } }
function M:Confirm(text, opts, anchor)
    confirm:SetParent(anchor or (M:IsShown() and M) or UIParent)
    confirm:ClearAllPoints()
    if anchor then confirm:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    elseif M:IsShown() then confirm:SetPoint("TOP", M, "TOP", 0, -26)
    else confirm:SetPoint("CENTER", UIParent, "CENTER", 0, 80) end
    confirm:SetFrameStrata("FULLSCREEN_DIALOG")
    confirm.text:SetText(text)
    local n = #opts
    local w = (confirm:GetWidth() - 12 - (n - 1) * 4) / n
    for i, b in ipairs(confirm.btns) do
        local o = opts[i]
        b:SetShown(o ~= nil)
        if o then
            b.t:SetText(o[1]); b:SetWidth(w)
            b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 6 + (i - 1) * (w + 4), 8)
            b:SetActive(i == 1)
            b:SetScript("OnClick", function() confirm:Hide(); if o[2] then o[2]() end end)
        end
    end
    confirm:SetHeight((confirm.text:GetStringHeight() or 28) + 48)
    confirm:Show(); confirm:Raise()
end

-- meter reset: only ever the current instance/session
function M:AskReset()
    local label = R:SessionLabel()
    M:Confirm(("Clear this session's luck and loot (|cffffffff%s|r)?\nCharacter and all-character totals are kept. Clear those in Settings > Roll luck."):format(label), {
        { "Clear session", function()
            wipeScope("dungeon")
            -- show what was cleared: the Character / All chars views add up every session
            local switched = not simple() and (ns.settings.luckScope or "dungeon") ~= "dungeon"
            if switched then ns.settings.luckScope = "dungeon" end
            ns:Print(("Cleared this session's luck and loot (%s).%s"):format(label,
                switched and " Showing Session now; Character and All chars keep their totals (clear them in Settings > Roll luck)." or ""))
            M:Render()
        end },
        { "Cancel" },
    })
end

-- Settings > Roll luck: clear this character's or every character's luck and loot
function M:AskWipe(what, anchor)
    if what == "character" then
        M:Confirm(("Clear all luck and loot for |cffffffff%s|r?\nThis can't be undone."):format(UnitName("player") or "this character"), {
            { "Clear character", function() wipeScope("character"); ns:Print("Cleared this character's luck and loot."); if M:IsShown() then M:Render() end end },
            { "Cancel" },
        }, anchor)
    else
        M:Confirm("Clear luck and loot for |cffffffffall characters|r, including Luck MMR?\nThis can't be undone.", {
            { "Clear all", function() wipeScope("lifetime"); ns:Print("Cleared luck and loot for all characters."); if M:IsShown() then M:Render() end end },
            { "Cancel" },
        }, anchor)
    end
end
M:HookScript("OnHide", function() if confirm:GetParent() == M then confirm:Hide() end end)
resetBtn:SetScript("OnClick", function() if confirm:IsShown() then confirm:Hide() else M:AskReset() end end)
resetBtn:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Reset this session")
    GameTooltip:AddLine("Clears the current instance's (session's) luck and loot, after you confirm. Character and all-character totals are cleared in Settings > Roll luck.", 1, 1, 1, true)
    GameTooltip:Show()
end)
resetBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

local report = textButton(M, "announce", 58)
report:SetPoint("RIGHT", resetBtn, "LEFT", -2, 0)

-- announce menu: where to post (group / guild / say / just me); the pick is remembered
-- What goes in an announcement. Only loot value by default; the rest is opt-in from the
-- announce menu ("Include").
M.ANNOUNCE_PARTS = {
    { key = "value",   label = "Loot value",        default = true },
    { key = "luck",    label = "Luck % and rating" },
    { key = "vsgroup", label = "Points vs group" },
    { key = "rolls",   label = "Average roll" },
    { key = "wins",    label = "Contested wins" },
}
function M:AnnouncePart(key)
    local t = ns.settings and ns.settings.announceParts
    if type(t) == "table" and t[key] ~= nil then return t[key] end
    for _, p in ipairs(M.ANNOUNCE_PARTS) do if p.key == key then return p.default or false end end
    return false
end
function M:SetAnnouncePart(key, on)
    if type(ns.settings.announceParts) ~= "table" then ns.settings.announceParts = {} end
    ns.settings.announceParts[key] = on and true or false
end

local ANNOUNCE = {
    { key = "group", label = "Party / raid" },
    { key = "guild", label = "Guild" },
    { key = "say",   label = "Say" },
    { key = "self",  label = "Just me (chat window)" },
}
local amenu = CreateFrame("Frame", nil, M, "BackdropTemplate")
M.announceMenu = amenu
amenu:SetWidth(170); amenu:SetFrameStrata("DIALOG")
Th:Paint(amenu, "popup")
amenu:EnableMouse(true); amenu:Hide()
amenu.items = {}
for i, o in ipairs(ANNOUNCE) do
    local it = CreateFrame("Button", nil, amenu)
    it:SetHeight(20)
    it:SetPoint("TOPLEFT", 4, -2 - (i - 1) * 20); it:SetPoint("TOPRIGHT", -4, -2 - (i - 1) * 20)
    it.t = txt(it, 11, "LEFT"); it.t:SetPoint("LEFT", 6, 0); it.t:SetText(o.label)
    it:SetScript("OnEnter", function(self) self.t:SetTextColor(Th:Color("text")) end)
    it:SetScript("OnLeave", function(self) self.t:SetTextColor(Th:Color("muted")) end)
    it.t:SetTextColor(Th:Color("muted"))
    it:SetScript("OnClick", function()
        ns.settings.luckAnnounceTo = o.key
        amenu:Hide()
        M:Report(o.key)
    end)
    amenu.items[i] = it
end
local y = -2 - #ANNOUNCE * 20 - 4
local inc = txt(amenu, 10, "LEFT"); inc:SetPoint("TOPLEFT", 10, y); inc:SetText("Include")
inc:SetTextColor(Th:Color("dim"))
y = y - 16
amenu.checks = {}
for _, o in ipairs(M.ANNOUNCE_PARTS) do
    local it = CreateFrame("Button", nil, amenu)
    it:SetHeight(18)
    it:SetPoint("TOPLEFT", 4, y); it:SetPoint("TOPRIGHT", -4, y)
    it.box = txt(it, 11, "LEFT"); it.box:SetPoint("LEFT", 6, 0); it.box:SetWidth(14)
    it.t = txt(it, 11, "LEFT"); it.t:SetPoint("LEFT", 22, 0); it.t:SetText(o.label)
    it.key = o.key
    function it:Sync()
        local on = M:AnnouncePart(self.key)
        self.box:SetText(on and "|cff59ff73x|r" or "|cff666666-|r")
        self.t:SetTextColor(Th:Color(on and "text" or "muted"))
    end
    it:SetScript("OnClick", function(self) M:SetAnnouncePart(self.key, not M:AnnouncePart(self.key)); self:Sync() end)
    amenu.checks[#amenu.checks + 1] = it
    y = y - 18
end
amenu:SetHeight(-y + 4)
amenu:SetScript("OnShow", function(self)
    self:RegisterEvent("GLOBAL_MOUSE_DOWN")
    for _, c in ipairs(self.checks or {}) do c:Sync() end
end)
amenu:SetScript("OnHide", function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
M:HookScript("OnHide", function() amenu:Hide() end)
local function openAnnounce(btn)
    if amenu:IsShown() and amenu.owner == btn then amenu:Hide(); return end
    amenu.owner = btn
    amenu:Show()
    Th:PlacePopup(amenu, btn, "right")
end
amenu:SetScript("OnEvent", function(self)
    if not self:IsMouseOver() and not (self.owner and self.owner:IsMouseOver()) then self:Hide() end
end)
report:SetScript("OnClick", function(self) openAnnounce(self) end)
local function announceTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Announce luck")
    GameTooltip:AddLine("Post each player's loot value to party/raid, guild or say. Tick more under \"Include\" (luck %, points vs group, average roll, contested wins).", 1, 1, 1, true)
    GameTooltip:Show()
end
report:HookScript("OnEnter", announceTip)
report:HookScript("OnLeave", function() GameTooltip:Hide() end)

-- the simple meter gets its own announce button (left of "more")
local simpleAnnounce = textButton(M, "announce", 58)
simpleAnnounce:SetPoint("RIGHT", moreBtn, "LEFT", -2, 0)
simpleAnnounce:SetScript("OnClick", function(self) openAnnounce(self) end)
simpleAnnounce:HookScript("OnEnter", announceTip)
simpleAnnounce:HookScript("OnLeave", function() GameTooltip:Hide() end)
M.simpleAnnounce = simpleAnnounce
M.reportBtn = report

-- options menu (streak popups, sound, whose streaks, previews)
local optsBtn = textButton(M, "options", 48)
optsBtn:SetPoint("RIGHT", report, "LEFT", -2, 0)
local opts = CreateFrame("Frame", nil, M, "BackdropTemplate")
M.opts = opts
M.opts = opts
opts:SetPoint("TOPRIGHT", optsBtn, "BOTTOMRIGHT", 0, -2)
opts:SetWidth(250)
opts:SetFrameStrata("DIALOG")
Th:Paint(opts, "popup")
opts:EnableMouse(true)
opts:Hide()
local OPTS = {
    { label = "Streak popups", get = function() return ns.settings.streakPopups end,
      set = function() ns.settings.streakPopups = not ns.settings.streakPopups end },
    { label = "Popup sound", get = function() return ns.settings.streakSound end,
      set = function() ns.settings.streakSound = not ns.settings.streakSound end },
    { label = "Include group members' streaks", get = function() return ns.settings.streakWho == "group" end,
      set = function() ns.settings.streakWho = (ns.settings.streakWho == "group") and "me" or "group" end },
    { label = "Open meter when my group rolls", get = function() return ns.settings.luckAutoShow end,
      set = function() ns.settings.luckAutoShow = not ns.settings.luckAutoShow end },
    { label = "Alert when a tracked item drops", get = function() return ns.settings.watchAlerts end,
      set = function() ns.settings.watchAlerts = not ns.settings.watchAlerts end },
    { label = "Lock window (no move/resize)", get = function() return ns.settings.luckLocked end,
      set = function() M:SetLocked(not ns.settings.luckLocked) end },
    { label = "Sound when an epic BoE drops", get = function() return ns.settings.dropSounds ~= false and ns.settings.dropSoundEpic ~= false end,
      set = function()
          local on = not (ns.settings.dropSounds ~= false and ns.settings.dropSoundEpic ~= false)
          ns.settings.dropSoundEpic = on; if on then ns.settings.dropSounds = true end
      end },
    { label = "Sound when a rare BoE drops", get = function() return ns.settings.dropSounds ~= false and ns.settings.dropSoundRare ~= false end,
      set = function()
          local on = not (ns.settings.dropSounds ~= false and ns.settings.dropSoundRare ~= false)
          ns.settings.dropSoundRare = on; if on then ns.settings.dropSounds = true end
      end },
    { label = "Back to the simple meter", action = function() ns.settings.luckSimple = true; M.opts:Hide(); M:Render() end },
    { label = "Luck MMR and more (hub)", action = function() M.opts:Hide(); if ns.Hub then ns.Hub:Open("luck") end end },
    { label = "Preview lucky popup", action = function() ns.Streaks:Test("lucky") end },
    { label = "Preview unlucky popup", action = function() ns.Streaks:Test("unlucky") end },
    { label = "Play epic BoE sound", action = function() ns.LootSounds:Test("epic") end },
    { label = "Play rare BoE sound", action = function() ns.LootSounds:Test("rare") end },
    { label = "Preview tier 1 drop", action = function() ns.LootSounds:TestJackpot() end },
    { label = "Use your own sounds (how-to)", action = function() ns.Setup:OpenSoundGuide() end },
}
opts.items = {}
for i, o in ipairs(OPTS) do
    local it = CreateFrame("Button", nil, opts)
    it:SetHeight(22)
    it:SetPoint("TOPLEFT", 1, -1 - (i - 1) * 22); it:SetPoint("TOPRIGHT", -1, -1 - (i - 1) * 22)
    it.hl = it:CreateTexture(nil, "HIGHLIGHT"); it.hl:SetAllPoints(); acc(it.hl, 0.12)
    it.box = CreateFrame("Frame", nil, it, "BackdropTemplate")
    it.box:SetSize(12, 12); it.box:SetPoint("LEFT", 8, 0)
    Th:Paint(it.box, "check")
    it.fill = it.box:CreateTexture(nil, "ARTWORK"); it.fill:SetPoint("TOPLEFT", 2, -2); it.fill:SetPoint("BOTTOMRIGHT", -2, 2)
    acc(it.fill, 1)
    it.t = txt(it, 11); it.t:SetPoint("LEFT", 26, 0); it.t:SetText(o.label)
    if o.action then
        it.box:Hide()
        it.t:SetPoint("LEFT", 10, 0)
        Th:Style(it.t, nil, "accent")
        if not OPTS[i - 1].action then
            it.sep = it:CreateTexture(nil, "ARTWORK"); roleTex(it.sep, "border", 1)
            it.sep:SetPoint("TOPLEFT", 6, 0); it.sep:SetPoint("TOPRIGHT", -6, 0); it.sep:SetHeight(1)
        end
    end
    it:SetScript("OnClick", function()
        if o.action then o.action() else o.set(); opts:Sync() end
    end)
    it.o = o
    opts.items[i] = it
end
opts:SetHeight(#OPTS * 22 + 2)
function opts:Sync()
    for _, it in ipairs(self.items) do
        if it.o.get then it.fill:SetShown(it.o.get() and true or false) end
    end
end
opts:SetScript("OnShow", function(self) self:Sync(); self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
opts:SetScript("OnHide", function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
opts:SetScript("OnEvent", function(self)
    if not self:IsMouseOver() and not optsBtn:IsMouseOver() then self:Hide() end
end)
local function openOpts(anchor)
    if opts:IsShown() then opts:Hide() else opts:Show(); Th:PlacePopup(opts, anchor, "right") end
end
optsBtn:SetScript("OnClick", function() openOpts(optsBtn) end)
M:HookScript("OnHide", function() opts:Hide() end)

-- Narrow meter: "options / announce / reset" fold into one "..." button so nothing overlaps
local kebab = textButton(M, "...", 24)
kebab:SetPoint("RIGHT", close, "LEFT", -2, 0)
kebab:Hide()
M.kebab = kebab
local cmenu = CreateFrame("Frame", nil, M, "BackdropTemplate")
M.cmenu = cmenu
cmenu:SetSize(110, 3 * 22 + 6)
cmenu:SetFrameStrata("DIALOG")
Th:Paint(cmenu, "popup")
cmenu:EnableMouse(true)
cmenu:Hide()
cmenu.items = {}
for i, it in ipairs({
    { "Options", function() openOpts(kebab) end },
    { "Announce", function() openAnnounce(kebab) end },
    { "Reset session", function() M:AskReset() end },
}) do
    local b = textButton(cmenu, it[1], 104)
    b:SetHeight(22)
    b.t:ClearAllPoints(); b.t:SetPoint("LEFT", 8, 0); b.t:SetJustifyH("LEFT")
    b:SetPoint("TOPLEFT", 3, -3 - (i - 1) * 22)
    b:SetScript("OnClick", function() cmenu:Hide(); it[2]() end)
    cmenu.items[i] = b
end
cmenu:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
cmenu:SetScript("OnHide", function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
cmenu:SetScript("OnEvent", function(self)
    if not self:IsMouseOver() and not kebab:IsMouseOver() then self:Hide() end
end)
kebab:SetScript("OnClick", function()
    if cmenu:IsShown() then cmenu:Hide() else cmenu:Show(); Th:PlacePopup(cmenu, kebab, "right") end
end)
kebab:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Options, announce, reset")
    GameTooltip:Show()
end)
kebab:HookScript("OnLeave", function() GameTooltip:Hide() end)
M:HookScript("OnHide", function() cmenu:Hide() end)

-- How narrow the meter is: header links fold below HEADER_FULL, footer shortens below FOOT_FULL
M.HEADER_FULL, M.FOOT_FULL = 330, 300
function M:IsNarrow() return (self:GetWidth() or 999) < M.FOOT_FULL end
function M:ApplyHeader(simp)
    local w = self:GetWidth() or 999
    local fold = not simp and w < M.HEADER_FULL
    self.compactHeader = fold
    for _, b in ipairs({ optsBtn, report, resetBtn }) do if not simp and not fold then b:Show() else b:Hide() end end
    if fold then kebab:Show() else kebab:Hide() end
    if not fold then cmenu:Hide() end
    -- the title chip gives up width before anything overlaps it
    local room = fold and (w - 5 - 24 - 18 - 10) or (w - 5 - 48 - 58 - 38 - 18 - 14)
    title:SetWidth(math.max(70, math.min(136, room)))
end

-- scope tabs
local scopeBar = CreateFrame("Frame", nil, M)
scopeBar:SetPoint("TOPLEFT", 4, -28); scopeBar:SetSize(186, 18)
local scopes = {}
local SCOPE_LABEL = { dungeon = "Session", character = "Character", lifetime = "All chars" }
local SCOPE_W = { dungeon = 56, character = 62, lifetime = 60 }
local sx = 0
for _, key in ipairs({ "dungeon", "character", "lifetime" }) do
    local b = textButton(scopeBar, SCOPE_LABEL[key], SCOPE_W[key])
    b:SetPoint("LEFT", sx, 0)
    sx = sx + SCOPE_W[key] + 2
    b:SetScript("OnClick", function() ns.settings.luckScope = key; M:Render() end)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(SCOPE_LABEL[key])
        GameTooltip:AddLine(({
            dungeon = "This instance only. Resets when you enter a new one.",
            character = "Everything recorded while playing this character.",
            lifetime = "Everything, across all your characters.",
        })[key], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    scopes[key] = b
end
local where = txt(M, 10, "RIGHT")
where:SetPoint("TOPRIGHT", -8, -31); where:SetPoint("LEFT", scopeBar, "RIGHT", 4, 0)
Th:Style(where, nil, "muted")

-- item search: track one piece of gear
local search = CreateFrame("EditBox", nil, M, "BackdropTemplate")
search:SetHeight(20)
search:SetPoint("TOPLEFT", 6, -50); search:SetPoint("TOPRIGHT", -48, -50)
Th:Paint(search, "input")
Th:Style(search, 11, "text")
search:SetTextInsets(22, 6, 0, 0)
search:SetAutoFocus(false)
search.icon = search:CreateTexture(nil, "OVERLAY")
search.icon:SetSize(14, 14); search.icon:SetPoint("LEFT", 4, 0)
search.icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
search.icon:SetVertexColor(Th:Color("dim")); Th:OnChange(function() search.icon:SetVertexColor(Th:Color("dim")) end)
search.hint = txt(search, 11, nil, nil, "muted"); search.hint:SetPoint("LEFT", 22, 0)
search.hint:SetText("Track an item: type or shift-click")
M.search = search

local clearBtn = textButton(M, "x", 18)
clearBtn:SetPoint("LEFT", search, "RIGHT", 2, 0)
local watchBtn = CreateFrame("Button", nil, M)
watchBtn:SetSize(20, 20); watchBtn:SetPoint("LEFT", clearBtn, "RIGHT", 2, 0)
watchBtn.t = txt(watchBtn, 13, "CENTER"); watchBtn.t:SetAllPoints()
watchBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Watch this item")
    GameTooltip:AddLine("Get a popup (with sound) the moment it drops.", 1, 1, 1, true)
    GameTooltip:Show()
end)
watchBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

local sugg = CreateFrame("Frame", nil, M, "BackdropTemplate")
sugg:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -2); sugg:SetPoint("TOPRIGHT", search, "BOTTOMRIGHT", 0, -2)
sugg:SetFrameStrata("DIALOG")
Th:Paint(sugg, "popup")
sugg:EnableMouse(true)
sugg:Hide()
sugg.items = {}
for i = 1, 7 do
    local it = CreateFrame("Button", nil, sugg)
    it:SetHeight(20)
    it:SetPoint("TOPLEFT", 1, -1 - (i - 1) * 20); it:SetPoint("TOPRIGHT", -1, -1 - (i - 1) * 20)
    it.hl = it:CreateTexture(nil, "HIGHLIGHT"); it.hl:SetAllPoints(); acc(it.hl, 0.12)
    it.t = txt(it, 11); it.t:SetPoint("LEFT", 8, 0); it.t:SetPoint("RIGHT", -40, 0)
    it.n = txt(it, 10, "RIGHT", nil, "muted"); it.n:SetPoint("RIGHT", -6, 0)
    sugg.items[i] = it
end

local function selectItem(sel)
    ns.settings.luckItem = sel
    search:SetText("")
    search:ClearFocus()
    sugg:Hide()
    M:Render()
end
M.SelectItem = function(_, sel) selectItem(sel) end

local function refreshSuggestions()
    local text = search:GetText() or ""
    local list = R:ItemSuggestions(text, 6)
    local entries = {}
    local exact = false
    for _, s in ipairs(list) do
        if s.name:lower() == text:lower() then exact = true end
        table.insert(entries, { label = s.link or s.name, right = s.drops .. "x", sel = { id = s.id, name = s.name } })
    end
    if text ~= "" and not exact then
        -- real matches first (Enter picks the top one); free-text tracking last
        table.insert(entries, { label = (("Track " .. ns.Theme.AC() .. "\"%s\"|r (not seen yet)")):format(text), right = "", sel = { name = text } })
    end
    sugg.entries = entries
    for i, it in ipairs(sugg.items) do
        local e = entries[i]
        it:SetShown(e ~= nil)
        if e then
            it.t:SetText(e.label); it.n:SetText(e.right)
            it:SetScript("OnClick", function() selectItem(e.sel) end)
        end
    end
    local n = math.min(#entries, #sugg.items)
    sugg:SetHeight(n * 20 + 2)
    sugg:SetShown(n > 0 and search:HasFocus())
end

search:SetScript("OnTextChanged", function(self, user)
    self.hint:SetShown(self:GetText() == "" and not ns.settings.luckItem)
    if user then refreshSuggestions() end
end)
search:SetScript("OnEditFocusGained", function(self) self.hint:Hide(); refreshSuggestions() end)
search:SetScript("OnEditFocusLost", function(self)
    self.hint:SetShown(self:GetText() == "" and not ns.settings.luckItem)
end)
search:SetScript("OnEscapePressed", function(self) self:ClearFocus(); sugg:Hide() end)
search:SetScript("OnEnterPressed", function(self)
    local e = sugg.entries and sugg.entries[1]
    if e then selectItem(e.sel) else self:ClearFocus() end
end)
sugg:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
sugg:SetScript("OnHide", function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
sugg:SetScript("OnEvent", function(self)
    if not self:IsMouseOver() and not search:IsMouseOver() then self:Hide() end
end)
clearBtn:SetScript("OnClick", function()
    ns.settings.luckItem = nil
    search:SetText(""); search:ClearFocus(); sugg:Hide()
    M:Render()
end)
watchBtn:SetScript("OnClick", function()
    local sel = ns.settings.luckItem
    if not sel then ns:Print("Pick an item first, then star it to get an alert when it drops."); return end
    local on = R:ToggleWatch(sel)
    ns:Print(on and ("Watching |cffffffff%s|r. You'll get a popup when it drops."):format(sel.name)
        or ("Stopped watching %s."):format(sel.name))
    M:Render()
end)
M:HookScript("OnHide", function() sugg:Hide() end)

-- shift-click an item link while the search box has focus
local function onInsertLink(link)
    if type(link) ~= "string" or not search:HasFocus() then return end
    local id, name = link:match("item:(%d+)"), link:match("%[(.-)%]")
    if id and name then selectItem({ id = tonumber(id), name = name }) end
end
if type(ChatEdit_InsertLink) == "function" then hooksecurefunc("ChatEdit_InsertLink", onInsertLink) end
if ChatFrameUtil and type(ChatFrameUtil.InsertLink) == "function" then hooksecurefunc(ChatFrameUtil, "InsertLink", onInsertLink) end

-- rows
M.rows = {}
local function makeRow(i)
    local row = CreateFrame("Button", nil, M)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", 4, -LIST_TOP - (i - 1) * (ROW_H + 2))
    row:SetPoint("TOPRIGHT", -4, -LIST_TOP - (i - 1) * (ROW_H + 2))
    row.mid = row:CreateTexture(nil, "ARTWORK") -- centre line for "You vs group"
    row.mid:SetPoint("TOP"); row.mid:SetPoint("BOTTOM"); row.mid:SetWidth(1)
    roleTex(row.mid, "borderHi", 0.8); row.mid:Hide()
    row.bg = row:CreateTexture(nil, "BACKGROUND"); row.bg:SetAllPoints(); roleTex(row.bg, "surface", 0.9)
    row.fill = row:CreateTexture(nil, "BORDER")
    row.fill:SetPoint("TOPLEFT"); row.fill:SetPoint("BOTTOMLEFT")
    row.fill:SetTexture("Interface\\Buttons\\WHITE8x8")
    row.rank = txt(row, 11, "RIGHT", nil, "dim"); row.rank:SetPoint("LEFT", 2, 0); row.rank:SetWidth(16)
    row.icon = row:CreateTexture(nil, "OVERLAY"); row.icon:SetSize(13, 13); row.icon:SetPoint("LEFT", row.rank, "RIGHT", 4, 0)
    row.name = txt(row, 12, "LEFT", "OUTLINE"); row.name:SetPoint("LEFT", row.icon, "RIGHT", 3, 0)
    row.label = txt(row, 10, "LEFT"); row.label:SetPoint("LEFT", row.name, "RIGHT", 6, 0)
    row.value = txt(row, 12, "RIGHT", "OUTLINE"); row.value:SetPoint("RIGHT", -6, 0)
    row.hl = Th:Hover(row)
    row.me = row:CreateTexture(nil, "OVERLAY")
    row.me:SetPoint("TOPLEFT"); row.me:SetPoint("BOTTOMLEFT"); row.me:SetWidth(2)
    acc(row.me, 1); row.me:Hide()
    row:SetScript("OnEnter", function(self) M:Tooltip(self) end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    M.rows[i] = row
    return row
end
for i = 1, MAX_ROWS do makeRow(i) end

-- How many rows fit: auto (up to MAX_ROWS) unless the user resized the window.
function M:VisibleRows(total)
    local size = ns.settings.luckSize
    if not size then return math.min(total, MAX_ROWS) end
    local fit = math.max(1, math.floor((size[2] - LIST_TOP - 22) / (ROW_H + 2)))
    for i = #self.rows + 1, fit do makeRow(i) end
    return math.min(total, fit), fit
end

M.offset = 0
M:EnableMouseWheel(true)
M:SetScript("OnMouseWheel", function(self, delta)
    self.offset = math.max(0, (self.offset or 0) - delta)
    self:Render()
end)

local filterBtn = CreateFrame("Button", nil, M)
filterBtn:SetSize(110, 16)
filterBtn.t = txt(filterBtn, 10, "RIGHT"); filterBtn.t:SetAllPoints()
filterBtn:SetScript("OnClick", function()
    ns.settings.luckGroupOnly = not (ns.settings.luckGroupOnly ~= false)
    M:Render()
end)
filterBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Who to show")
    GameTooltip:AddLine("group: you and your current party/raid", 1, 1, 1)
    GameTooltip:AddLine("everyone: all players recorded in this tab", 1, 1, 1)
    GameTooltip:Show()
end)
filterBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
M.filterBtn = filterBtn

local footer = txt(M, 10, "LEFT")
M.footer = footer
Th:Style(footer, nil, "muted")
local empty = txt(M, 11, "CENTER")
M.empty = empty
M.scrollHint = txt(M, 9, "RIGHT")
M.scrollHint:SetPoint("BOTTOMRIGHT", -20, 4)
Th:Style(M.scrollHint, nil, "muted")
M.scrollHint:Hide()
Th:Style(empty, nil, "muted")
empty:SetPoint("TOP", 0, -LIST_TOP - 12); empty:SetWidth(W - 30); empty:SetWordWrap(true)

---------------------------------------------------------------------------
-- Resize + lock
---------------------------------------------------------------------------
M:SetResizable(true)
if M.SetResizeBounds then M:SetResizeBounds(240, 120, 700, 900)
elseif M.SetMinResize then M:SetMinResize(240, 120); M:SetMaxResize(700, 900) end

local grip = CreateFrame("Button", nil, M)
grip:SetSize(14, 14)
grip:SetPoint("BOTTOMRIGHT", -2, 2)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
grip:SetScript("OnMouseDown", function()
    if ns.settings.luckLocked then return end
    M.sizing = true
    M:StartSizing("BOTTOMRIGHT")
end)
grip:SetScript("OnMouseUp", function()
    if not M.sizing then return end
    M.sizing = false
    M:StopMovingOrSizing()
    ns.settings.luckSize = { math.floor(M:GetWidth() + 0.5), math.floor(M:GetHeight() + 0.5) }
    local p, _, rp, x, y = M:GetPoint()
    ns.settings.luckPos = { p, rp, x, y }
    M:Render()
end)
grip:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Drag to resize")
    GameTooltip:AddLine("Right-click: back to automatic size", 1, 1, 1)
    GameTooltip:Show()
end)
grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
grip:RegisterForClicks("RightButtonUp")
grip:SetScript("OnClick", function()
    ns.settings.luckSize = nil
    M:SetWidth(W)
    M:Render()
end)
M.grip = grip

-- Height: fixed when the user sized the window, otherwise fit the rows.
function M:ApplySize(autoHeight, hiddenRows)
    local size = ns.settings.luckSize
    if self.sizing then return end
    if size then
        self:SetSize(size[1], size[2])
    else
        self:SetHeight(autoHeight)
    end
    self.grip:SetShown(not ns.settings.luckLocked)
    if self.scrollHint then
        self.scrollHint:SetShown((hiddenRows or 0) > 0)
        self.scrollHint:SetText(("%d more, scroll"):format(hiddenRows or 0))
    end
end

function M:SetLocked(on)
    ns.settings.luckLocked = on and true or false
    self.grip:SetShown(not on)
    ns:Print(on and "Luck meter locked." or "Luck meter unlocked.")
end

M:HookScript("OnSizeChanged", function(self)
    if self.sizing then
        ns.settings.luckSize = { math.floor(self:GetWidth() + 0.5), math.floor(self:GetHeight() + 0.5) }
        self:Render()
    end
end)

---------------------------------------------------------------------------
-- Rendering
---------------------------------------------------------------------------
local function pct(p)
    local v = math.floor(p * 100 + 0.5)
    if v < 1 then return "<1%" end
    if v > 99 then return ">99%" end
    return v .. "%"
end

-- Short money for meter rows: 1.2k g / 85g / 40s / 12c
local function shortMoney(c)
    c = math.floor((c or 0) + 0.5)
    if c >= 10000000 then return ("%.1fk|cffd4a24cg|r"):format(c / 10000000) end
    if c >= 10000 then return ("%d|cffd4a24cg|r"):format(math.floor(c / 10000)) end
    if c >= 100 then return ("%d|cffb0b0b0s|r"):format(math.floor(c / 100)) end
    return ("%d|cffb87333c|r"):format(c)
end
M.ShortMoney = shortMoney

local function metricValue(metric, r, maxN, groupAvg, maxV)
    if metric == "mmr" then
        local v, source = ns.MMR and ns.MMR:Get(r.name)
        if not v then return 0.5, "|cff777777--|r", false end
        local frac = math.max(0, math.min(1, (v - 1100) / 800))
        return frac, v .. (source == "seen" and " |cff777777est.|r" or ""), true, frac
    end
    if VALUE[metric] then
        local v = r.lootValue or 0
        if v <= 0 then return 0, "|cff777777nothing yet|r", false end
        return v / math.max(1, maxV or v), ns:Money(v, true) .. ((r.lootItems or 0) > 0 and (" |cff999999(%d)|r"):format(r.lootItems) or ""), true
    end
    if r.empty then return 0, "|cff777777no rolls yet|r", false end
    if metric == "vsgroup" then
        if not r.overallP then return 0.5, ("|cff777777%d rolls|r"):format(r.n), false end
        local pts = math.floor((r.overallP - (groupAvg or 0.5)) * 100 + 0.5)
        local sign = pts > 0 and "+" or (pts < 0 and "-" or "±")
        return r.overallP, ("%s |cff999999%s%d pts|r"):format(pct(r.overallP), sign, math.abs(pts)), true
    end
    if metric == "luck" then
        if not r.rated then return 0.5, ("|cff777777%d rolls|r"):format(r.n), false end
        return r.rollP, pct(r.rollP), true
    elseif metric == "loot" then
        if r.contests == 0 then return 0.5, "|cff777777no contests|r", false end
        return r.lootP or 0.5, ("%d/%d |cff999999(exp %.1f)|r"):format(r.wins, r.contests, r.exp), true
    elseif WIN_FIELD[metric] then
        local w = r[WIN_FIELD[metric]]
        if not w then return 0, "|cff777777no contests|r", false end
        return w.rate, ("%d%% |cff999999(fair %d%% · %d/%d)|r"):format(math.floor(w.rate * 100 + 0.5),
            math.floor(w.fair * 100 + 0.5), w.wins, w.contests), true, w.p
    elseif metric == "need" then
        if not r.needShare then return 0, "|cff777777no loot rolls|r", false end
        return r.needShare, ("%d%% need |cff999999(%d/%d)|r"):format(math.floor(r.needShare * 100 + 0.5), r.needRolls, r.lootRolls), true
    elseif metric == "avg" then
        if r.n == 0 then return 0.5, "|cff777777--|r", false end
        return (r.avg100 - 1) / 99, ("%.1f"):format(r.avg100), r.rated
    else
        return (r.n or 0) / math.max(1, maxN), tostring(r.n or 0), true
    end
end

-- "group · everyone" toggle; narrow meters show just the current choice
function M:SetFilterText(group, groupOnly)
    local AC = ns.Theme.AC()
    local narrow = self:IsNarrow()
    self.filterBtn:SetWidth(narrow and 58 or 110)
    if not group then self.filterBtn.t:SetText(narrow and "|cff777777solo|r" or "|cff777777solo: everyone|r")
    elseif narrow then self.filterBtn.t:SetText(AC .. (groupOnly and "group" or "everyone") .. "|r")
    else self.filterBtn.t:SetText(groupOnly and (AC .. "group|r · everyone") or ("group · " .. AC .. "everyone|r")) end
end

-- Show/hide the detailed meter's controls
function M:ApplyMode()
    local simp = simple()
    local detailed = { scopeBar, search, watchBtn, optsBtn, report, resetBtn, self.filterBtn }
    for _, w in ipairs(detailed) do if simp then w:Hide() else w:Show() end end
    if simp then clearBtn:Hide(); sugg:Hide(); menu:Hide(); self.opts:Hide() end
    if simp then moreBtn:Show(); simpleAnnounce:Show() else moreBtn:Hide(); simpleAnnounce:Hide() end
    self:ApplyHeader(simp)
    local tabsOn = ns.settings.luckLootValue ~= false
    local loot = lootView()
    for _, b in ipairs(viewTabs) do b:SetShown(tabsOn); b:SetActive(tabsOn and ((b.view == "loot") == loot)) end
    title.arrow:SetShown(not simp)
    title:EnableMouse(not simp)
    viewTabs[1]:ClearAllPoints()
    where:ClearAllPoints()
    if simp then
        -- the tabs take the title's place; without them the title says whose luck it is
        title:SetShown(not tabsOn)
        viewTabs[1]:SetPoint("TOPLEFT", 4, -6)
        where:SetPoint("LEFT", tabsOn and viewTabs[2] or title, "RIGHT", 6, 0); where:SetPoint("RIGHT", simpleAnnounce, "LEFT", -4, 0)
        where:Show()
    else
        title:Show()
        viewTabs[1]:SetPoint("LEFT", scopeBar, "RIGHT", 4, 0)
        where:SetPoint("TOPRIGHT", -8, -31); where:SetPoint("LEFT", tabsOn and viewTabs[2] or scopeBar, "RIGHT", 4, 0)
    end
    return simp
end

function M:Render()
    if not self:IsShown() or not ns.db then return end
    local simp = self:ApplyMode()
    local want = ns.settings.compactLuck and 17 or ROW_FULL
    local wantTop = simp and LIST_SIMPLE or LIST_FULL
    if want ~= ROW_H or wantTop ~= LIST_TOP then
        ROW_H, LIST_TOP = want, wantTop
        empty:ClearAllPoints(); empty:SetPoint("TOP", 0, -LIST_TOP - 12)
        for i, row in ipairs(self.rows) do
            row:SetHeight(ROW_H); row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 4, -LIST_TOP - (i - 1) * (ROW_H + 2))
            row:SetPoint("TOPRIGHT", -4, -LIST_TOP - (i - 1) * (ROW_H + 2))
        end
    end
    if simp then return self:RenderSimple() end
    local sel = ns.settings.luckItem
    -- item header
    if sel then
        local id, it = R:FindItem(sel)
        search.hint:SetShown(not search:HasFocus())
        search.hint:SetText(((it and it.link) or ("|cffffffff" .. sel.name .. "|r")) .. "  |cff777777(tracking)|r")
        clearBtn:Show()
    else
        search.hint:SetText("Track an item: type or shift-click")
        search.hint:SetShown(search:GetText() == "" and not search:HasFocus())
        clearBtn:Hide()
    end
    local watched = sel and R:IsWatched(sel.name)
    watchBtn.t:SetText(watched and "|cffffd100*|r" or "|cff666666*|r")
    if sel then return self:RenderItem(sel) end
    local scope = ns.settings.luckScope or "dungeon"
    local metric = ns.settings.luckMetric or "vsgroup"
    if VALUE[metric] then ns.settings.luckView = "loot"; metric = "vsgroup"; ns.settings.luckMetric = metric end
    if metric == "mmr" or not METRIC_TITLE[metric] then metric = "vsgroup"; ns.settings.luckMetric = metric end
    if lootView() then metric = lootMetric() end
    self:RenderRows(scope, metric, (ns.settings.luckGroupOnly ~= false and R:GroupNames()) or nil)
end

-- Simple meter: your group (or just you) this session, luckiest first
function M:RenderSimple()
    title.t:SetText((ns.Theme.AC() .. ((IsInGroup and IsInGroup()) and "Group luck" or "Your luck") .. "|r"))
    where:SetText(R:SessionLabel())
    self:RenderRows("dungeon", lootView() and lootMetric() or "vsgroup", R:GroupOrSelf(), true)
end

function M:RenderRows(scope, metric, onlyNames, simp)
    if not simp then
    title.t:SetText(((ns.Theme.AC() .. "%s|r")):format(METRIC_TITLE[metric]))
    if menu:IsShown() then menu:Sync() end
    for key, b in pairs(scopes) do b:SetActive(key == scope) end
    local whereText
    if scope == "dungeon" then whereText = R:SessionLabel()
    elseif scope == "character" then whereText = UnitName("player") or ""
    else whereText = "account" end
    where:SetText(whereText)
    end

    local group = R:GroupNames()
    local groupOnly = ns.settings.luckGroupOnly ~= false
    local rows = R:Rows(scope, metric, onlyNames)
    self:SetFilterText(group, groupOnly)
    local maxN, maxV = 1, 1
    for _, r in ipairs(rows) do if r.n > maxN then maxN = r.n end; if (r.lootValue or 0) > maxV then maxV = r.lootValue end end
    -- group average overall luck (rated players shown)
    local gSum, gN = 0, 0
    for _, r in ipairs(rows) do if r.overallP then gSum, gN = gSum + r.overallP, gN + 1 end end
    local groupAvg = gN > 0 and gSum / gN or 0.5

    -- unluckiest / luckiest markers (rated players only)
    local worst, best
    for _, r in ipairs(rows) do
        if r.rated then
            if not worst or r.rollP < worst.rollP then worst = r end
            if not best or r.rollP > best.rollP then best = r end
        end
    end

    local w = self:GetWidth() - 8
    local visible = self:VisibleRows(#rows)
    self.offset = math.max(0, math.min(self.offset or 0, #rows - visible))
    for i, row in ipairs(self.rows) do
        local r = (i <= visible) and rows[i + self.offset] or nil
        row.data = r
        row:SetShown(r ~= nil)
        if r then
            local frac, valueText, colored, luckP = metricValue(metric, r, maxN, groupAvg, maxV)
            local cr, cg, cb = luckColor(luckP or frac)
            if metric == "count" then cr, cg, cb = A[1], A[2], A[3] end
            if metric == "value" then cr, cg, cb = 0.83, 0.64, 0.30 end
            if metric == "vendor" then cr, cg, cb = 0.70, 0.70, 0.72 end
            if metric == "need" then cr, cg, cb = 0.85, 0.45, 0.30 end
            if not colored then cr, cg, cb = 0.35, 0.35, 0.38 end
            row.fill:ClearAllPoints()
            if metric == "vsgroup" and colored then
                -- diverging bar from the centre (group average): right = luckier, left = unluckier
                local delta = r.overallP - groupAvg
                local half = w / 2
                local len = math.max(2, half * math.min(1, math.abs(delta) / 0.5))
                if delta >= 0 then
                    row.fill:SetPoint("TOPLEFT", row, "TOP", 0, 0); row.fill:SetPoint("BOTTOMLEFT", row, "BOTTOM", 0, 0)
                else
                    row.fill:SetPoint("TOPRIGHT", row, "TOP", 0, 0); row.fill:SetPoint("BOTTOMRIGHT", row, "BOTTOM", 0, 0)
                end
                row.fill:SetWidth(len)
                cr, cg, cb = luckColor(0.5 + delta)
                row.mid:Show()
            else
                row.fill:SetPoint("TOPLEFT"); row.fill:SetPoint("BOTTOMLEFT")
                row.fill:SetWidth(math.max(2, w * math.max(0.02, math.min(1, frac))))
                row.mid:SetShown(metric == "vsgroup")
            end
            row.fill:SetVertexColor(cr, cg, cb, 0.55)
            if row.fill.SetGradient and CreateColor then
                pcall(row.fill.SetGradient, row.fill, "HORIZONTAL",
                    CreateColor(cr * 0.55, cg * 0.55, cb * 0.55, 0.65), CreateColor(cr, cg, cb, 0.75))
            end
            row.rank:SetText((i + self.offset) .. ".")
            local me = r.name == UnitName("player")
            row.name:SetText(me and (r.name .. (" " .. ns.Theme.AC() .. "(you)|r")) or (r.name:gsub("%-.*$", "")))
            row.me:SetShown(me)
            row.name:SetTextColor(classColor(r.stats.class))
            -- rating label follows the metric: loot luck in Loot mode, roll luck otherwise
            local p
            if metric == "mmr" then
                local v = ns.MMR and ns.MMR:Get(r.name)
                if v then
                    local tier, tc = ns.MMR:Tier(v)
                    row.label:SetText(tier); row.label:SetTextColor(tc[1], tc[2], tc[3])
                else
                    row.label:SetText("")
                end
            elseif metric == "vsgroup" then p = r.overallP
            elseif WIN_FIELD[metric] then p = r[WIN_FIELD[metric]] and r[WIN_FIELD[metric]].p
            elseif metric == "loot" then p = r.lootP
            elseif VALUE[metric] then p = nil
            else p = r.rated and r.rollP or nil end
            if metric == "mmr" then
                -- label set above
            elseif p and metric ~= "count" and metric ~= "need" then
                local lab, lc = R:Label(p)
                row.label:SetText(lab)
                row.label:SetTextColor(lc[1], lc[2], lc[3])
            else
                row.label:SetText("")
            end
            row.value:SetText(valueText)
            if VALUE[metric] then
                row.icon:Hide()
            elseif worst and r == worst and worst ~= best and worst.rollP < 0.25 then
                row.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"); row.icon:Show()
            elseif best and r == best and best ~= worst and best.rollP > 0.75 then
                row.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"); row.icon:Show()
            else
                row.icon:Hide()
            end
            if not row.icon:IsShown() then
                row.name:ClearAllPoints(); row.name:SetPoint("LEFT", row.rank, "RIGHT", 6, 0)
            else
                row.name:ClearAllPoints(); row.name:SetPoint("LEFT", row.icon, "RIGHT", 3, 0)
            end
        end
    end

    local shown = math.min(#rows, visible)
    empty:SetShown(#rows == 0)
    empty:SetText(VALUE[metric] and "Nothing looted yet.\nEveryone's loot is added up as it drops."
        or (simp and "No rolls yet this session.\nLoot rolls and /roll are tracked automatically."
        or "No rolls yet.\nLoot rolls and /roll are tracked automatically."))

    -- footer: group average + unluckiest
    local totalN, totalU = 0, 0
    for _, r in ipairs(rows) do totalN = totalN + r.n; totalU = totalU + (r.stats.sumU or 0) end
    local foot = ""
    if metric == "vsgroup" then
        local me = UnitName("player")
        local myRow, rank, rated = nil, 0, 0
        for _, r in ipairs(rows) do
            if r.overallP then
                rated = rated + 1
                if r.name == me then myRow, rank = r, rated end
            end
        end
        if myRow then
            local pts = math.floor((myRow.overallP - groupAvg) * 100 + 0.5)
            local col = pts >= 0 and "59ff73" or "e05555"
            foot = ("You |cff%s%s|r · group avg %s · %s of %d"):format(col, pct(myRow.overallP), pct(groupAvg),
                rank == 1 and "luckiest" or (rank == rated and "unluckiest" or ("#" .. rank)), rated)
        elseif totalN > 0 then
            foot = ("You need %d+ rolls to be compared · group avg %s"):format(R.MIN_ROLLS, pct(groupAvg))
        end
    elseif totalN > 0 then
        foot = ("%d rolls · group avg %.1f"):format(totalN, 1 + (totalU / totalN) * 99)
        if worst and worst.rollP < 0.25 then foot = foot .. (" · unluckiest: |cffe05555%s|r"):format(worst.name) end
    end
    local lootTotal = 0
    for _, r in ipairs(rows) do lootTotal = lootTotal + (r.lootValue or 0) end
    if VALUE[metric] then
        if lootTotal <= 0 then foot = ""
        elseif self:IsNarrow() then foot = "Total " .. shortMoney(lootTotal)
        else foot = "Group total " .. ns:Money(lootTotal, true) .. (metric == "vendor" and " at vendor" or " at AH") end
    end
    footer:SetText(foot)
    local listH = (#rows == 0) and 44 or shown * (ROW_H + 2)
    footer:ClearAllPoints()
    footer:SetPoint("TOPLEFT", 8, -LIST_TOP - listH - 4)
    if simp then footer:SetPoint("RIGHT", self, "RIGHT", -8, 0) else footer:SetPoint("RIGHT", filterBtn, "LEFT", -6, 0) end
    filterBtn:ClearAllPoints()
    filterBtn:SetPoint("TOPRIGHT", self, "TOPRIGHT", -8, -LIST_TOP - listH - 3)
    self:ApplySize(LIST_TOP + listH + 22, #rows - shown)
end

-- One item's roll history, per player.
function M:RenderItem(sel)
    local scope = ns.settings.luckScope or "dungeon"
    title.t:SetText((ns.Theme.AC() .. "Item tracker|r"))
    for key, b in pairs(scopes) do b:SetActive(key == scope) end
    where:SetText(scope == "dungeon" and (R:SessionLabel()) or (scope == "character" and (UnitName("player") or "") or "account"))
    local group = R:GroupNames()
    local groupOnly = ns.settings.luckGroupOnly ~= false
    self:SetFilterText(group, groupOnly)
    local rows, sum = R:ItemRows(sel, scope, (groupOnly and group) or nil)
    local w = self:GetWidth() - 8
    local me = UnitName("player")
    local visible = self:VisibleRows(#rows)
    self.offset = math.max(0, math.min(self.offset or 0, #rows - visible))
    for i, row in ipairs(self.rows) do
        local p = (i <= visible) and rows[i + self.offset] or nil
        row.data = p and { item = true, p = p } or nil
        row:SetShown(p ~= nil)
        row.mid:Hide()
        if p then
            local frac = p.best / 100
            local cr, cg, cb = luckColor(frac)
            row.fill:ClearAllPoints(); row.fill:SetPoint("TOPLEFT"); row.fill:SetPoint("BOTTOMLEFT")
            row.fill:SetWidth(math.max(2, w * frac))
            row.fill:SetVertexColor(cr, cg, cb, 0.55)
            if row.fill.SetGradient and CreateColor then
                pcall(row.fill.SetGradient, row.fill, "HORIZONTAL", CreateColor(cr * 0.55, cg * 0.55, cb * 0.55, 0.65), CreateColor(cr, cg, cb, 0.75))
            end
            row.rank:SetText((i + self.offset) .. ".")
            row.icon:Hide()
            row.name:ClearAllPoints(); row.name:SetPoint("LEFT", row.rank, "RIGHT", 6, 0)
            row.name:SetText(p.name == me and (p.name .. (" " .. ns.Theme.AC() .. "(you)|r")) or (p.name:gsub("%-.*$", "")))
            row.name:SetTextColor(classColor(p.stats.class))
            row.me:SetShown(p.name == me)
            row.label:SetText(p.wins > 0 and ("|cff59ff73won %d|r"):format(p.wins) or "")
            row.value:SetText(("best %d |cff999999· %d roll%s|r"):format(p.best, p.rolls, p.rolls == 1 and "" or "s"))
        end
    end
    local shown = math.min(#rows, visible)
    empty:SetShown(#rows == 0)
    if #rows == 0 then
        local w2 = R:IsWatched(sel.name) and " You're watching it and will get a popup when it drops." or " Star it to get a popup when it drops."
        empty:SetText(("No rolls on %s in this tab yet.%s"):format(sel.name, w2))
    end
    local foot = ""
    if sum.drops > 0 then
        foot = ("Dropped %dx"):format(sum.drops)
        local m = sum.mine
        if m then
            foot = foot .. (" · you rolled %d, won %d"):format(m.rolls, m.wins)
            if m.contests > 0 then foot = foot .. (" of %d (fair %.1f)"):format(m.contests, m.fair) end
        else
            foot = foot .. " · you haven't rolled"
        end
    end
    footer:SetText(foot)
    local listH = (#rows == 0) and 56 or shown * (ROW_H + 2)
    footer:ClearAllPoints()
    footer:SetPoint("TOPLEFT", 8, -LIST_TOP - listH - 4); footer:SetPoint("RIGHT", self.filterBtn, "LEFT", -6, 0)
    self.filterBtn:ClearAllPoints()
    self.filterBtn:SetPoint("TOPRIGHT", self, "TOPRIGHT", -8, -LIST_TOP - listH - 3)
    self:ApplySize(LIST_TOP + listH + 22, #rows - shown)
end

function M:Tooltip(row)
    local r = row.data
    if not r then return end
    if r.item then
        local p = r.p
        GameTooltip:SetOwner(row, "ANCHOR_LEFT")
        GameTooltip:SetText(p.name, classColor(p.stats.class))
        GameTooltip:AddDoubleLine("Rolls on this item", tostring(p.rolls), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("Average / best", ("%.0f / %d"):format(p.avg, p.best), 0.8, 0.8, 0.8, 1, 1, 1)
        if p.contests > 0 then
            GameTooltip:AddDoubleLine("Won (contested)", ("%d of %d · fair %.1f"):format(p.wins, p.contests, p.fair), 0.8, 0.8, 0.8, 1, 1, 1)
        elseif p.wins > 0 then
            GameTooltip:AddDoubleLine("Won", tostring(p.wins), 0.8, 0.8, 0.8, 1, 1, 1)
        end
        GameTooltip:AddLine(" ")
        for i = #p.history, math.max(1, #p.history - 7), -1 do
            local h = p.history[i]
            GameTooltip:AddDoubleLine(("%s %d%s"):format(h.kind == "need" and "|cffe07a4dNeed|r" or "|cff59a5ffGreed|r", h.roll,
                h.won and " |cff59ff73won|r" or ""), (h.where or "") .. " " .. (date and date("%m/%d", h.t) or ""), 0.85, 0.85, 0.85, 0.5, 0.5, 0.55)
        end
        GameTooltip:Show()
        return
    end
    local s = r.stats
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip:SetText(r.name, classColor(s.class))
    if r.rated then
        local lab, lc = R:Label(r.rollP)
        GameTooltip:AddLine(("%s · rolled better than %s of fair dice would"):format(lab, pct(r.rollP)), lc[1], lc[2], lc[3])
    elseif r.n > 0 then
        GameTooltip:AddLine(("Needs %d+ rolls for a rating"):format(R.MIN_ROLLS), 0.6, 0.6, 0.6)
    end
    GameTooltip:AddLine(" ")
    if r.n > 0 then
        GameTooltip:AddDoubleLine("Rolls", tostring(r.n), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("Average roll", ("%.1f  |cff888888(fair: 50.5)|r"):format(r.avg100), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("Best / worst", ("%d / %d"):format(math.floor((s.max or 0) + 0.5), math.floor((s.min or 0) + 0.5)), 0.8, 0.8, 0.8, 1, 1, 1)
        if s.ones > 0 then GameTooltip:AddDoubleLine("Rolled a 1", tostring(s.ones), 0.8, 0.8, 0.8, 1, 0.4, 0.4) end
        if s.tops > 0 then GameTooltip:AddDoubleLine("Rolled max", tostring(s.tops), 0.8, 0.8, 0.8, 0.4, 1, 0.5) end
    end
    if r.contests > 0 or (r.uncontested or 0) > 0 or (r.outranked or 0) > 0 then
        GameTooltip:AddLine(" ")
        if r.contests > 0 then
            local lp = r.lootP and ("  |cff888888(%s)|r"):format((R:Label(r.lootP))) or ""
            GameTooltip:AddDoubleLine("Contested loot won", ("%d of %d%s"):format(r.wins, r.contests, lp), 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:AddDoubleLine("Fair share", ("%.1f wins"):format(r.exp), 0.8, 0.8, 0.8, 1, 1, 1)
            if s.nearMiss > 0 then GameTooltip:AddDoubleLine("Lost by 3 or less", tostring(s.nearMiss), 0.8, 0.8, 0.8, 1, 0.6, 0.3) end
            if r.wins > 0 then GameTooltip:AddDoubleLine("Avg winning roll", ("%.0f"):format(s.winRollSum / r.wins), 0.8, 0.8, 0.8, 1, 1, 1) end
        end
        if (r.uncontested or 0) > 0 then
            GameTooltip:AddDoubleLine("Uncontested (only roller)", tostring(r.uncontested), 0.8, 0.8, 0.8, 0.7, 0.7, 0.7)
        end
        if (r.outranked or 0) > 0 then
            GameTooltip:AddDoubleLine("Greeded vs someone's Need", tostring(r.outranked), 0.8, 0.8, 0.8, 0.7, 0.7, 0.7)
        end
    end
    if (r.lootRolls or 0) > 0 then
        GameTooltip:AddLine(" ")
        for _, kind in ipairs({ "need", "greed" }) do
            local bk = s.byKind[kind]
            if bk.rolls > 0 then
                local avg = 1 + (bk.sumU / bk.rolls) * 99
                local won = bk.contests > 0 and (" · won %d%% of %d (fair %d%%)"):format(math.floor(bk.wins / bk.contests * 100 + 0.5),
                    bk.contests, math.floor(bk.expWins / bk.contests * 100 + 0.5)) or ""
                local unc = bk.uncontested > 0 and (" · %d uncontested"):format(bk.uncontested) or ""
                GameTooltip:AddLine(("%s: %d rolls · avg %.0f%s%s"):format(kind == "need" and "|cffe07a4dNeed|r" or "|cff59a5ffGreed|r",
                    bk.rolls, avg, won, unc), 0.85, 0.85, 0.85)
            end
        end
    end
    if #s.recent > 0 then
        local parts = {}
        for i = math.max(1, #s.recent - 9), #s.recent do
            local v = s.recent[i]
            local cr, cg, cb = luckColor((v - 1) / 99)
            table.insert(parts, ("|cff%02x%02x%02x%d|r"):format(math.floor(cr * 255), math.floor(cg * 255), math.floor(cb * 255), v))
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Last rolls: " .. table.concat(parts, " "), 1, 1, 1)
    end
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Report to group chat
---------------------------------------------------------------------------
-- Where an announcement goes. Returns channel (nil = print to your own chat) and a note.
local function announceChannel(to)
    to = to or ns.settings.luckAnnounceTo or "group"
    if to == "self" then return nil end
    if to == "guild" then
        if IsInGuild and IsInGuild() then return "GUILD" end
        return nil, "You're not in a guild, so this is just in your chat."
    end
    if to == "say" then return "SAY" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil, "You're not in a group, so this is just in your chat. Pick Guild or Say in the announce menu to post it."
end
M.AnnounceChannel = announceChannel

-- The lines the meter would announce right now (simple meter: you vs group; detailed: roll luck, unluckiest first).
function M:AnnounceLines()
    local lines = {}
    local part = function(k) return M:AnnouncePart(k) end
    local wantValue = part("value") and ns.settings.luckLootValue ~= false
    local wantLuck, wantVs, wantRolls, wantWins = part("luck"), part("vsgroup"), part("rolls"), part("wins")
    if not (wantValue or wantLuck or wantVs or wantRolls or wantWins) then return lines end
    local scope = simple() and "dungeon" or (ns.settings.luckScope or "dungeon")
    local group = R:GroupNames()
    local only = simple() and R:GroupOrSelf() or ((ns.settings.luckGroupOnly ~= false and group) or nil)
    local rows = {}
    for _, r in ipairs(R:Rows(scope, "vsgroup", only)) do if not r.empty then rows[#rows + 1] = r end end
    if lootMetric() == "vendor" then for _, r in ipairs(rows) do r.lootValue = r.lootVendor or 0 end end
    if #rows == 0 then return lines end
    -- group average for "vs group"
    local sum, nP = 0, 0
    for _, r in ipairs(rows) do if r.overallP then sum = sum + r.overallP; nP = nP + 1 end end
    local avg = nP > 0 and sum / nP or 0.5
    local onlyValue = wantValue and not (wantLuck or wantVs or wantRolls or wantWins)
    if onlyValue then
        local any = false
        for _, r in ipairs(rows) do if (r.lootValue or 0) > 0 then any = true end end
        if not any then return lines end
    end
    local function one(r)
        local bits = {}
        if wantValue then bits[#bits + 1] = ((r.lootValue or 0) > 0) and ns:Money(r.lootValue, true) or "nothing yet" end
        if wantLuck then
            bits[#bits + 1] = r.overallP and ("%s luck, %s"):format(pct(r.overallP), (R:Label(r.overallP)) or "") or "too few rolls to rate"
        end
        if wantVs and r.overallP and group and nP > 1 then
            local pts = math.floor((r.overallP - avg) * 100 + 0.5)
            bits[#bits + 1] = ("%s%d vs group"):format(pts >= 0 and "+" or "-", math.abs(pts))
        end
        if wantRolls and (r.n or 0) > 0 then bits[#bits + 1] = ("avg roll %.1f over %d"):format(r.avg100 or 0, r.n) end
        if wantWins and r.winAll then
            bits[#bits + 1] = ("won %d%% of %d contested (fair %d%%)"):format(math.floor(r.winAll.rate * 100 + 0.5),
                r.contests, math.floor(r.winAll.fair * 100 + 0.5))
        end
        return table.concat(bits, ", ")
    end
    local label = scope == "dungeon" and R:SessionLabel()
        or (scope == "character" and ("as " .. (UnitName("player") or "this character")) or "all characters")
    local what = onlyValue and (lootMetric() == "vendor" and "loot (vendor value)" or "loot (AH value)") or "luck"
    if not group then
        lines[1] = ("My %s (%s): %s"):format(what, label, one(rows[1]))
        return lines
    end
    if onlyValue then
        table.sort(rows, function(x, y) return (x.lootValue or 0) > (y.lootValue or 0) end)
        lines[1] = ("Group loot at %s (%s), most first:"):format(lootMetric() == "vendor" and "vendor value" or "AH value", label)
    else
        table.sort(rows, function(x, y) return (x.overallP or -1) > (y.overallP or -1) end)
        lines[1] = ("Group luck (%s), luckiest first:"):format(label)
    end
    for i = 1, math.min(5, #rows) do lines[#lines + 1] = ("%d. %s: %s"):format(i, rows[i].name, one(rows[i])) end
    return lines
end

-- to: "group" | "guild" | "say" | "self" (nil = last pick, default group)
function M:Report(to)
    local lines = self:AnnounceLines()
    if #lines == 0 then
        ns:Print("Nothing to announce yet" .. ((M:AnnouncePart("value") and ns.settings.luckLootValue ~= false) and ": no loot recorded this session." or ": no rolls recorded this session.")
            .. " Pick what to include from the announce menu.")
        return
    end
    local channel, note = announceChannel(to)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    local failed = false
    for _, l in ipairs(lines) do
        if channel and send then
            local ok = pcall(send, "[Forgewise] " .. l, channel)
            if not ok then failed = true end
        else
            ns:Print(l)
        end
    end
    if failed then
        ns:Print("The game blocked the message (chat is restricted here, for example during a boss). Here it is instead:")
        for _, l in ipairs(lines) do ns:Print(l) end
    elseif note then
        ns:Print(note)
    end
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
M:SetScript("OnShow", function(self) self:Render() end)
R.OnChanged = function()
    if M:IsShown() then M:Render()
    elseif ns.settings.luckAutoShow and IsInGroup and IsInGroup() then
        M:Show(); ns.settings.luckShown = true
    end
end

function M:Toggle()
    if self:IsShown() then self:Hide(); ns.settings.luckShown = false
    else self:Show(); ns.settings.luckShown = true end
end

ns:WhenReady(function()
    local pos = ns.settings.luckPos
    if pos then M:ClearAllPoints(); M:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) end
    if ns.settings.luckSize then M:SetSize(ns.settings.luckSize[1], ns.settings.luckSize[2]) end
    M.grip:SetShown(not ns.settings.luckLocked)
    if ns.settings.luckShown then M:Show() end
end)
