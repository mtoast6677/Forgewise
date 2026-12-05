-- Forgewise: bug reports
--
-- WoW addons can't reach the internet, so "Report a bug" builds a ready-to-paste
-- report (your description + version, character, settings, other addons, and any
-- errors Forgewise caught) and points you to the issue page. No names are included.
-- /fw bug opens it; it's also under Settings > General.
local _, ns = ...
local BR = {}
ns.BugReport = BR

-- Where reports go (set to the project's GitHub "new issue" page).
BR.URL = "https://github.com/mtoast6677/forgewise/issues/new/choose"

---------------------------------------------------------------------------
-- Error log: the last 20 problems Forgewise noticed (kept for this session)
---------------------------------------------------------------------------
local log = {}
function ns:LogError(where, err)
    local line = ("%s  %s: %s"):format(date("%H:%M:%S"), tostring(where), tostring(err):gsub("\n.*", ""))
    log[#log + 1] = line
    if #log > 20 then table.remove(log, 1) end
end
function BR:Errors() return log end

-- "Interface action failed because of an AddOn" blamed on Forgewise
local ADDON = ...
for _, ev in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
    ns:On(ev, function(addon, func)
        if addon == ADDON or addon == "Forgewise" then ns:LogError(ev, tostring(func)) end
    end)
end

---------------------------------------------------------------------------
-- The report
---------------------------------------------------------------------------
local function addons()
    local out = {}
    local n = (C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns()) or (GetNumAddOns and GetNumAddOns()) or 0
    for i = 1, n do
        local name = (C_AddOns and C_AddOns.GetAddOnInfo and C_AddOns.GetAddOnInfo(i)) or (GetAddOnInfo and GetAddOnInfo(i))
        local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(i)) or (IsAddOnLoaded and IsAddOnLoaded(i))
        if name and loaded and name ~= ADDON and not name:find("^Blizzard_") then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end

local function professions()
    local out = {}
    for name, p in pairs((ns.char and ns.char.professions) or {}) do
        if type(p) == "table" then out[#out + 1] = ("%s %d"):format(name, p.skill or 0) end
    end
    table.sort(out)
    return #out > 0 and table.concat(out, ", ") or "none scanned"
end

function BR:Build(description)
    local s = ns.settings
    local _, class = UnitClass("player")
    local version, build = GetBuildInfo()
    local specs = {}
    if ns.Gear and ns.Gear.Roles then
        for _, role in ipairs(ns.Gear:Roles()) do specs[#specs + 1] = (ns.Gear.RoleLabel and ns.Gear:RoleLabel(role)) or role end
    end
    local preset = ns.LootFilter and select(1, ns.LootFilter:Mode()) or "?"
    local lines = {
        "**What happened**",
        (description and description ~= "") and description or "(describe what you did, what you expected, and what happened)",
        "",
        "**Details** (filled in by Forgewise)",
        ("- Forgewise %s · WoW %s (%s) · %s"):format(ns.version or "?", tostring(version), tostring(build), GetLocale and GetLocale() or "?"),
        ("- Level %d %s · specs: %s"):format(UnitLevel("player") or 0, tostring(class), #specs > 0 and table.concat(specs, ", ") or "none picked"),
        "- Professions: " .. professions(),
        ("- Loot filter: %s (%s) · reduced motion %s · theme %s · UI scale %s"):format(tostring(s.lootPreset or "auto"), tostring(preset),
            tostring(s.reducedMotion == true), tostring(s.theme or "default"), tostring(s.uiScale or 1)),
        "- Other addons: " .. table.concat(addons(), ", "),
    }
    local errs = BR:Errors()
    if ns.FX and ns.FX.lastError then errs = { unpack(errs) }; errs[#errs + 1] = "effects: " .. ns.FX.lastError end
    lines[#lines + 1] = "- Errors this session: " .. (#errs == 0 and "none" or "")
    for _, e in ipairs(errs) do lines[#lines + 1] = "  - `" .. e .. "`" end
    local diag = ns.DropsUI and ns.DropsUI.DiagLines and ns.DropsUI.DiagLines() or {}
    if #diag > 0 then
        lines[#lines + 1] = "- Recent dungeon targets (drop lookup):"
        for _, l in ipairs(diag) do lines[#lines + 1] = "  - " .. l end
    end
    return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local F
local function box(parent, h, readOnly)
    local Th = ns.Theme
    local sf = CreateFrame("ScrollFrame", nil, parent, "BackdropTemplate")
    Th:Paint(sf, "input")
    sf:SetHeight(h)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true); eb:SetAutoFocus(false); eb:SetMaxLetters(4000)
    Th:Style(eb, 11, "text")
    eb:SetTextInsets(6, 6, 6, 6)
    eb:SetWidth(470)
    sf:SetScrollChild(eb)
    sf:EnableMouse(true)
    sf:SetScript("OnMouseDown", function() eb:SetFocus() end)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnCursorChanged", function(self, _, y, _, ch)
        local top = sf:GetVerticalScroll()
        if -y < top then sf:SetVerticalScroll(-y) elseif -y + ch > top + sf:GetHeight() - 12 then sf:SetVerticalScroll(-y + ch - sf:GetHeight() + 12) end
    end)
    if readOnly then
        eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        eb:SetScript("OnTextChanged", function(self, user) if user and F and F.report == self then self:SetText(F.reportText or ""); self:HighlightText() end end)
    end
    sf.eb = eb
    return sf, eb
end

local function build()
    local Th = ns.Theme
    F = CreateFrame("Frame", "ForgewiseBugReport", UIParent, "BackdropTemplate")
    F:SetSize(510, 520); F:SetPoint("CENTER", 0, 40); F:SetFrameStrata("DIALOG")
    F:SetMovable(true); F:EnableMouse(true); F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving); F:SetScript("OnDragStop", F.StopMovingOrSizing)
    F:SetClampedToScreen(true)
    Th:Window(F)
    if UISpecialFrames then tinsert(UISpecialFrames, "ForgewiseBugReport") end
    Th:TitleBar(F, "Report a bug")
    local s1 = Th:Text(F, 12, "accent"); s1:SetPoint("TOPLEFT", 12, -42); s1:SetText("1. What happened?")
    local h1 = Th:Text(F, 10, "dim"); h1:SetPoint("LEFT", s1, "RIGHT", 8, 0); h1:SetText("what you did, what you expected, what you saw")
    F.descBox, F.desc = box(F, 110)
    F.descBox:SetPoint("TOPLEFT", 12, -60); F.descBox:SetPoint("RIGHT", -12, 0)
    F.desc:SetScript("OnTextChanged", function() if F.report then BR:Refresh() end end)
    local s2 = Th:Text(F, 12, "accent"); s2:SetPoint("TOPLEFT", 12, -182); s2:SetText("2. Copy the report")
    local h2 = Th:Text(F, 10, "dim"); h2:SetPoint("LEFT", s2, "RIGHT", 8, 0); h2:SetText("click it, then Ctrl+C (Cmd+C on a Mac)")
    F.reportBox, F.report = box(F, 200, true)
    F.reportBox:SetPoint("TOPLEFT", 12, -200); F.reportBox:SetPoint("RIGHT", -12, 0)
    local s3 = Th:Text(F, 12, "accent"); s3:SetPoint("TOPLEFT", 12, -412); s3:SetText("3. Paste it as a new issue at")
    F.url = CreateFrame("EditBox", nil, F, "BackdropTemplate")
    Th:Paint(F.url, "input"); Th:Style(F.url, 11, "accentHi")
    F.url:SetTextInsets(6, 6, 0, 0); F.url:SetAutoFocus(false); F.url:SetHeight(22)
    F.url:SetPoint("TOPLEFT", 12, -430); F.url:SetPoint("RIGHT", -12, 0)
    F.url:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    F.url:SetScript("OnTextChanged", function(self, user) if user then self:SetText(BR.URL); self:HighlightText() end end)
    F.url:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    local note = Th:Text(F, 10, "muted"); note:SetPoint("TOPLEFT", 12, -458); note:SetPoint("RIGHT", -12, 0); note:SetWordWrap(true)
    note:SetText("WoW can't open web pages or send anything itself: copy the link into your browser. The report has no character or account names.")
    local copy = Th:Button(F, "Select report", 120, "primary", 24); copy:SetPoint("BOTTOMLEFT", 12, 12)
    copy:SetScript("OnClick", function() F.report:SetFocus(); F.report:HighlightText() end)
    local link = Th:Button(F, "Select link", 100, "button", 24); link:SetPoint("LEFT", copy, "RIGHT", 6, 0)
    link:SetScript("OnClick", function() F.url:SetFocus(); F.url:HighlightText() end)
    local close = Th:Button(F, "Close", 80, "button", 24); close:SetPoint("BOTTOMRIGHT", -12, 12)
    close:SetScript("OnClick", function() F:Hide() end)
end

function BR:Refresh()
    if not F then return end
    F.reportText = BR:Build(F.desc:GetText())
    F.report:SetText(F.reportText)
    F.url:SetText(BR.URL)
end

function BR:Open()
    if not F then build() end
    F:Show(); BR:Refresh()
    F.desc:SetFocus()
end
