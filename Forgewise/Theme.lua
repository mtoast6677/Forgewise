-- Forgewise: shared look
--
-- Every window, panel, button and label asks this module for its colors, so one
-- choice in Appearance repaints the whole addon live.
--   looks:   Ember (default), Moonwell, Parchment, Blizzard (game art)
--   accent:  the look's own, your class color, or a swatch
--   also:    window opacity, scale, font, reduced motion
local _, ns = ...
local T = {}
ns.Theme = T

local CLEAR = { 0, 0, 0, 0 }

-- Roles: bg (windows), rail (hub sidebar), surface (insets, value boxes), raised
-- (buttons), border, borderHi, text, dim, muted, accent, accentHi, good, bad,
-- warn, hover, selected
T.LOOKS = {
    ember = {
        name = "Ember", desc = "Warm charcoal with a gold accent",
        bg = { 0.078, 0.070, 0.060 }, rail = { 0.058, 0.052, 0.044 }, surface = { 0.115, 0.102, 0.085 },
        raised = { 0.150, 0.133, 0.108 }, border = { 0.235, 0.210, 0.172 }, borderHi = { 0.40, 0.35, 0.27 },
        text = { 0.925, 0.895, 0.835 }, dim = { 0.67, 0.63, 0.56 }, muted = { 0.52, 0.49, 0.43 },
        accent = { 0.831, 0.635, 0.298 }, accentHi = { 1.00, 0.88, 0.62 },
        good = { 0.47, 0.84, 0.45 }, bad = { 0.90, 0.40, 0.36 }, warn = { 0.95, 0.75, 0.35 },
        hover = { 1, 0.95, 0.85, 0.06 }, selected = { 0.831, 0.635, 0.298, 0.16 },
    },
    moonwell = {
        name = "Moonwell", desc = "Night blue with silver-blue accents",
        bg = { 0.060, 0.072, 0.098 }, rail = { 0.044, 0.054, 0.076 }, surface = { 0.090, 0.108, 0.145 },
        raised = { 0.120, 0.142, 0.188 }, border = { 0.190, 0.230, 0.300 }, borderHi = { 0.32, 0.40, 0.52 },
        text = { 0.890, 0.920, 0.960 }, dim = { 0.62, 0.68, 0.77 }, muted = { 0.47, 0.52, 0.61 },
        accent = { 0.553, 0.737, 0.957 }, accentHi = { 0.82, 0.90, 1.00 },
        good = { 0.45, 0.85, 0.62 }, bad = { 0.93, 0.45, 0.48 }, warn = { 0.96, 0.80, 0.42 },
        hover = { 0.85, 0.92, 1, 0.07 }, selected = { 0.553, 0.737, 0.957, 0.18 },
    },
    parchment = {
        name = "Parchment", desc = "Light paper with ink-brown text",
        bg = { 0.905, 0.870, 0.790 }, rail = { 0.860, 0.820, 0.730 }, surface = { 0.955, 0.930, 0.870 },
        raised = { 0.840, 0.795, 0.700 }, border = { 0.690, 0.610, 0.470 }, borderHi = { 0.52, 0.42, 0.28 },
        text = { 0.200, 0.150, 0.090 }, dim = { 0.38, 0.31, 0.22 }, muted = { 0.50, 0.43, 0.33 },
        accent = { 0.600, 0.350, 0.080 }, accentHi = { 0.40, 0.22, 0.04 },
        good = { 0.18, 0.50, 0.16 }, bad = { 0.70, 0.16, 0.12 }, warn = { 0.62, 0.42, 0.05 },
        hover = { 0.40, 0.25, 0.05, 0.08 }, selected = { 0.600, 0.350, 0.080, 0.16 },
        light = true,
    },
    blizzard = {
        name = "Blizzard", desc = "The game's own frame art", art = true,
        bg = { 0.04, 0.04, 0.04 }, rail = { 0.03, 0.03, 0.03 }, surface = { 0.09, 0.08, 0.07 },
        raised = { 0.16, 0.12, 0.06 }, border = { 0.55, 0.46, 0.30 }, borderHi = { 0.85, 0.70, 0.40 },
        text = { 1, 1, 1 }, dim = { 0.78, 0.76, 0.70 }, muted = { 0.60, 0.58, 0.52 },
        accent = { 1.00, 0.82, 0.00 }, accentHi = { 1, 0.95, 0.60 },
        good = { 0.25, 1, 0.25 }, bad = { 1, 0.25, 0.25 }, warn = { 1, 0.75, 0.2 },
        hover = { 1, 1, 1, 0.08 }, selected = { 1, 0.82, 0, 0.15 },
    },
}
T.ORDER = { "ember", "moonwell", "parchment", "blizzard" }

-- Accent swatches (Appearance > Accent)
T.SWATCHES = {
    { key = "look", name = "Look's own" },
    { key = "class", name = "Class color" },
    { key = "gold", name = "Gold", c = { 0.831, 0.635, 0.298 } },
    { key = "amber", name = "Amber", c = { 0.95, 0.55, 0.20 } },
    { key = "ruby", name = "Ruby", c = { 0.88, 0.32, 0.36 } },
    { key = "emerald", name = "Emerald", c = { 0.35, 0.80, 0.50 } },
    { key = "azure", name = "Azure", c = { 0.30, 0.62, 1.00 } },
    { key = "violet", name = "Violet", c = { 0.70, 0.50, 1.00 } },
    { key = "silver", name = "Silver", c = { 0.78, 0.80, 0.84 } },
}

T.FONTS = {
    { key = "game", name = "Game font" },
    { key = "friz", name = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
    { key = "arial", name = "Arial Narrow", path = "Fonts\\ARIALN.TTF" },
}

-- Live color tables: these exact tables are updated in place on every change, so
-- code holding a reference (e.g. local A = ns.Theme.A) always draws the current look.
T.A = { 0.831, 0.635, 0.298 }
T.C = {}
ns.ACCENT = T.A   -- older modules read this; now it follows the theme

local function s() return ns.settings or {} end

function T:Look()
    return T.LOOKS[s().theme or "ember"] or T.LOOKS.ember
end

local function accentColor(look)
    local mode = s().accent or "look"
    if mode == "class" then
        local _, cls = UnitClass("player")
        local c = cls and ((C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(cls))
            or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]))
        if c then return { c.r, c.g, c.b } end
    end
    for _, sw in ipairs(T.SWATCHES) do
        if sw.key == mode and sw.c then return sw.c end
    end
    return look.accent
end

local function rebuild()
    local look = T:Look()
    for k, v in pairs(look) do
        if type(v) == "table" then
            T.C[k] = T.C[k] or {}
            local t = T.C[k]
            t[1], t[2], t[3], t[4] = v[1], v[2], v[3], v[4] or 1
        end
    end
    local a = accentColor(look)
    T.A[1], T.A[2], T.A[3] = a[1], a[2], a[3]
    local ac = T.C.accent; ac[1], ac[2], ac[3] = a[1], a[2], a[3]
    -- a brighter version of a custom accent for highlighted text
    if (s().accent or "look") ~= "look" then
        local hi = T.C.accentHi
        if look.light then hi[1], hi[2], hi[3] = a[1] * 0.6, a[2] * 0.6, a[3] * 0.6
        else hi[1], hi[2], hi[3] = math.min(1, a[1] * 0.5 + 0.5), math.min(1, a[2] * 0.5 + 0.5), math.min(1, a[3] * 0.5 + 0.5) end
    end
end
rebuild()

-- "|cffrrggbb" for a role
function T:Esc(role)
    local c = T.C[role] or T.C.text or { 1, 1, 1 }
    return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end
function T:Color(role) local c = T.C[role] or T.C.text; return c[1], c[2], c[3], c[4] or 1 end
function T:Wrap(role, text) return T:Esc(role) .. tostring(text) .. "|r" end
T.AC = function() return T:Esc("accent") end   -- for strings: T.AC() .. "Label|r"

function T:FontPath()
    local key = s().font or "game"
    for _, f in ipairs(T.FONTS) do if f.key == key and f.path then return f.path end end
    return STANDARD_TEXT_FONT
end

function T:Reduced() return s().reducedMotion == true end
function T:IsLight() return T:Look().light == true end

---------------------------------------------------------------------------
-- Painting + registry (weak tables: frames that go away are forgotten)
---------------------------------------------------------------------------
local painted = setmetatable({}, { __mode = "k" })   -- frame -> kind
local texts = setmetatable({}, { __mode = "k" })     -- fontstring -> { role, size, flags }
local windows = setmetatable({}, { __mode = "k" })   -- top-level frames for scale/opacity
local listeners = {}

local FLAT = { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 }
local ART_WINDOW = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 24,
    insets = { left = 6, right = 6, top = 6, bottom = 6 },
}
local ART_PANEL = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

-- kind -> backdrop + bg role + border role (+ alpha)
local KINDS = {
    window   = { bg = "bg", border = "border", window = true },
    toast    = { bg = "bg", border = "accent", window = true },
    rail     = { bg = "rail", border = nil },
    panel    = { bg = "surface", border = "border" },
    inset    = { bg = "surface", border = nil },
    button   = { bg = "raised", border = "border" },
    primary  = { bg = "raised", border = "accent", tint = true },
    input    = { bg = "surface", border = "borderHi" },
    tab      = { bg = nil, border = nil },
    check    = { bg = "surface", border = "borderHi" },
    chip     = { bg = "surface", border = "border" },
    popup    = { bg = "bg", border = "accent" },
}

function T:Paint(frame, kind, opts)
    if not frame or not frame.SetBackdrop then return frame end
    kind = kind or "panel"
    painted[frame] = kind
    frame.wfdPaintOpts = opts or frame.wfdPaintOpts
    local k = KINDS[kind] or KINDS.panel
    local look = T:Look()
    local art = look.art and (kind == "window" or kind == "toast" or kind == "panel" or kind == "button" or kind == "primary")
    local bd = art and ((kind == "window" or kind == "toast") and ART_WINDOW or ART_PANEL) or FLAT
    if frame.wfdBackdrop ~= bd then frame:SetBackdrop(bd); frame.wfdBackdrop = bd end
    local alpha = 1
    if k.window then alpha = math.max(0.35, math.min(1, s().windowOpacity or 0.96)) end
    if k.bg then
        local c = T.C[k.bg]
        if kind == "primary" then
            local a = T.A
            local base = T.C.raised
            frame:SetBackdropColor(base[1] * 0.55 + a[1] * 0.45 * 0.6, base[2] * 0.55 + a[2] * 0.45 * 0.6, base[3] * 0.55 + a[3] * 0.45 * 0.6, 1)
        else
            frame:SetBackdropColor(c[1], c[2], c[3], (c[4] or 1) * alpha)
        end
    else
        frame:SetBackdropColor(0, 0, 0, 0)
    end
    if k.border then
        local c = T.C[k.border]
        local ba = (kind == "toast") and 0.9 or 1
        if art then frame:SetBackdropBorderColor(1, 1, 1, 1) else frame:SetBackdropBorderColor(c[1], c[2], c[3], ba) end
    else
        frame:SetBackdropBorderColor(0, 0, 0, 0)
    end
    return frame
end

-- New frame with a painted backdrop
function T:Frame(parent, kind, name, frameType)
    local f = CreateFrame(frameType or "Frame", name, parent, "BackdropTemplate")
    T:Paint(f, kind)
    return f
end

-- Fontstring with theme font + role color
function T:Text(parent, size, role, justify, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    T:Style(fs, size, role)
    fs:SetJustifyH(justify or "LEFT"); fs:SetJustifyV("MIDDLE")
    return fs
end

function T:Style(fs, size, role, flags)
    if not fs then return end
    local meta = texts[fs] or {}
    meta.size = size or meta.size or 12
    meta.role = role or meta.role or "text"
    meta.flags = flags or meta.flags or ""
    texts[fs] = meta
    fs:SetFont(T:FontPath(), meta.size, meta.flags)
    if meta.role ~= "none" then fs:SetTextColor(T:Color(meta.role)) end
    return fs
end

-- Top-level windows follow the scale + opacity settings
function T:Window(frame, opts)
    windows[frame] = opts or true
    T:Paint(frame, (opts and opts.kind) or "window")
    frame:SetScale((s().uiScale or 1) * ((opts and opts.scale) or 1))
    return frame
end

function T:OnChange(fn) listeners[#listeners + 1] = fn end

-- Re-read settings and repaint everything
function T:Refresh()
    rebuild()
    for f, kind in pairs(painted) do pcall(T.Paint, T, f, kind) end
    for fs, meta in pairs(texts) do
        pcall(function()
            fs:SetFont(T:FontPath(), meta.size, meta.flags)
            if meta.role ~= "none" then fs:SetTextColor(T:Color(meta.role)) end
        end)
    end
    for f, opts in pairs(windows) do
        pcall(f.SetScale, f, (s().uiScale or 1) * ((type(opts) == "table" and opts.scale) or 1))
    end
    if ns.ShowGlow and ns.RestyleGlows then pcall(ns.RestyleGlows, ns) end
    for _, fn in ipairs(listeners) do pcall(fn) end
end

ns:WhenReady(function() rebuild(); T:Refresh() end)

---------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------
-- Button: kind "button" | "primary" | "ghost"
function T:Button(parent, label, w, kind, h)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w or 110, h or 24)
    kind = kind or "button"
    if kind ~= "ghost" then T:Paint(b, kind) end
    b.t = T:Text(b, 12, kind == "primary" and "accentHi" or "text", "CENTER")
    b.t:SetPoint("CENTER")
    b.t:SetText(label or "")
    b:SetScript("OnEnter", function(self)
        if self.SetBackdropBorderColor and kind ~= "ghost" then self:SetBackdropBorderColor(T:Color("accentHi")) end
        if kind == "ghost" then self.t:SetTextColor(T:Color("accentHi")) end
        if self.tip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        if kind ~= "ghost" then T:Paint(self, kind) else self.t:SetTextColor(T:Color("dim")) end
        if self.tip then GameTooltip:Hide() end
    end)
    if kind == "ghost" then T:Style(b.t, 12, "dim") end
    -- switch look (tabs, toggles): "button" <-> "primary"
    function b:SetKind(k)
        kind = k
        if k ~= "ghost" then T:Paint(self, k) end
        T:Style(self.t, nil, k == "primary" and "accentHi" or (k == "ghost" and "dim" or "text"))
    end
    return b
end

-- Close button (x) in a window's corner
function T:Close(parent, onClick)
    local b = T:Button(parent, "x", 20, "ghost", 20)
    b:SetPoint("TOPRIGHT", -6, -6)
    b:SetScript("OnClick", onClick or function() parent:Hide() end)
    return b
end

-- Title bar: draggable title + optional close; returns title fontstring
function T:TitleBar(frame, title, opts)
    local t = T:Text(frame, (opts and opts.size) or 14, "text")
    t:SetPoint("TOPLEFT", 12, -10)
    t:SetText(title or "")
    frame.title = t
    if not (opts and opts.noClose) then frame.closeBtn = T:Close(frame, opts and opts.onClose) end
    if not (opts and opts.noRule) then
        local rule = frame:CreateTexture(nil, "ARTWORK")
        rule:SetPoint("TOPLEFT", 10, -(opts and opts.ruleY or 32)); rule:SetPoint("TOPRIGHT", -10, -(opts and opts.ruleY or 32))
        rule:SetHeight(1)
        frame.rule = rule
        local function paintRule() local a = T.A; rule:SetColorTexture(a[1], a[2], a[3], 0.35) end
        paintRule(); T:OnChange(paintRule)
    end
    return t
end

-- Checkbox square used in option rows
function T:Check(parent)
    local c = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    c:SetSize(16, 16)
    T:Paint(c, "check")
    c.mark = c:CreateTexture(nil, "OVERLAY")
    c.mark:SetSize(10, 10); c.mark:SetPoint("CENTER")
    function c:Set(on, enabled)
        self.on = on
        local a = T.A
        if on then self.mark:SetColorTexture(a[1], a[2], a[3], enabled == false and 0.35 or 1); self.mark:Show()
        else self.mark:Hide() end
        if enabled == false then self:SetBackdropBorderColor(T.C.border[1], T.C.border[2], T.C.border[3], 0.5)
        elseif on then self:SetBackdropBorderColor(a[1], a[2], a[3], 1)
        else T:Paint(self, "check") end
    end
    return c
end

-- Horizontal rule tinted with the accent
function T:Rule(parent, alpha)
    local r = parent:CreateTexture(nil, "ARTWORK")
    r:SetHeight(1)
    local function paint() local a = T.A; r:SetColorTexture(a[1], a[2], a[3], alpha or 0.3) end
    paint(); T:OnChange(paint)
    return r
end

-- Row highlight texture
function T:Hover(frame)
    local h = frame:CreateTexture(nil, "HIGHLIGHT")
    h:SetAllPoints()
    local function paint() local c = T.C.hover; h:SetColorTexture(c[1], c[2], c[3], c[4] or 0.06) end
    paint(); T:OnChange(paint)
    return h
end

-- Open a popup menu next to its button without going off screen: below the button,
-- lined up with its right edge (side "right") or left edge (side "left"); flips to the
-- other edge or above the button when there's no room, and is clamped to the screen.
function T:PlacePopup(p, anchor, side)
    p:ClearAllPoints()
    p:SetClampedToScreen(true)
    local ui = UIParent:GetEffectiveScale() or 1
    local as = (anchor:GetEffectiveScale() or 1) / ui
    local ps = (p:GetEffectiveScale() or 1) / ui
    local aL, aR, aT, aB = anchor:GetLeft(), anchor:GetRight(), anchor:GetTop(), anchor:GetBottom()
    local W, H = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
    local pw, ph = (p:GetWidth() or 0) * ps, (p:GetHeight() or 0) * ps
    side = side or "right"
    if aL and aR and aT and aB and W > 0 and H > 0 then
        aL, aR, aT, aB = aL * as, aR * as, aT * as, aB * as
        if side == "right" and aR - pw < 0 then side = "left" end
        if side == "left" and aL + pw > W then side = "right" end
        local below = not (aB - 2 - ph < 0 and aT + 2 + ph <= H)
        local h = side == "right" and "RIGHT" or "LEFT"
        if below then p:SetPoint("TOP" .. h, anchor, "BOTTOM" .. h, 0, -2)
        else p:SetPoint("BOTTOM" .. h, anchor, "TOP" .. h, 0, 2) end
        return side, below
    end
    local h = side == "right" and "RIGHT" or "LEFT"
    p:SetPoint("TOP" .. h, anchor, "BOTTOM" .. h, 0, -2)
    return side, true
end
