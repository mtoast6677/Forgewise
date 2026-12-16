-- Forgewise: small "Loot rolls" window - items being rolled for right now, who needed
--
--   /fw rolls   show or hide it (off by default; once shown it stays up, also after /reload)
--
-- Sources, whichever the client gives:
--   * START_LOOT_ROLL: an item up for rolls, with its timer
--   * the loot history (C_LootHistory): every player's choice and roll for each drop
--   * loot chat lines: "X has selected Need for: [item]", "Need Roll - 87 for [item] by X",
--     "X passed on: [item]", "X won: [item]"
--
--   ns.settings.rollWindow   window shown
--   ns.db.rollWindowPos      { point, x, y }
local _, ns = ...
local RW = {}
ns.RollWatch = RW

RW.KEEP = 300        -- finished rolls stay listed this many seconds
RW.MAX = 5           -- rows shown
local W, ROW = 230, 32

local live = {}      -- list of drops, newest first: { key, link, started, ends, rolls = { [name] = { kind, roll } }, winner, done, doneAt, allPassed }
RW.live = live

local function now() return GetTime() end
local function itemID(link) return link and tonumber(link:match("item:(%d+)")) end
local function short(name) return name and (name:gsub("%-.*$", "")) or name end

-- One row per drop. A drop is reported by up to three sources: the roll frame ("r:"),
-- loot history ("h:") and chat ("c:"). 1.0.98: a report from another source joins the
-- same item's row even after that row finished (history or chat can name the winner
-- first), as long as the row is recent and doesn't already have a report from that
-- source (two of the same item dropping still get two rows).
RW.MERGE = 120
local function source(key) return key and key:match("^(%a):") end
local function find(key, link, wantOpen)
    for _, d in ipairs(live) do if key and (d.key == key or (d.keys and d.keys[key])) then return d end end
    local id = itemID(link)
    if not id then return nil end
    local s, t = source(key), now()
    local best
    for _, d in ipairs(live) do
        if itemID(d.link) == id and t - (d.started or t) <= RW.MERGE and not (s and d.srcs and d.srcs[s]) then
            if not d.done then return d end                    -- open row first
            if not wantOpen and not best then best = d end   -- else the newest finished one
        end
    end
    return best
end

local function add(key, link, secs)
    local d = find(key, link)
    if not d then
        d = { key = key, link = link, started = now(), rolls = {} }
        table.insert(live, 1, d)
    end
    d.keys = d.keys or {}; d.srcs = d.srcs or {}
    d.keys[key] = true
    local s = source(key); if s then d.srcs[s] = true end
    d.link = d.link or link
    if secs and secs > 0 then d.ends = now() + secs end
    return d
end
RW.Add = add

local function prune()
    local t = now()
    for i = #live, 1, -1 do
        local d = live[i]
        if d.ends and not d.done and t > d.ends + 15 then d.done = true; d.doneAt = t end   -- timer ran out, no result seen
        if d.done and t - (d.doneAt or t) > RW.KEEP then table.remove(live, i) end
    end
    while #live > 12 do table.remove(live) end
end

function RW:SetChoice(link, name, kind, roll)
    if not link or not name then return end
    local d = find(nil, link) or add("c:" .. link, link)
    d.srcs = d.srcs or {}; d.srcs.c = true
    name = short(name)
    local r = d.rolls[name] or {}
    d.rolls[name] = r
    if kind then r.kind = kind end
    if roll then r.roll = roll end
    RW:Update()
end

function RW:SetWinner(link, name)
    local d = find(nil, link)
    if not d then d = add("c:" .. tostring(link), link) end
    d.srcs = d.srcs or {}; d.srcs.c = true
    d.winner = name and short(name) or nil
    d.done = true; d.doneAt = now()
    RW:Update()
end

---------------------------------------------------------------------------
-- Loot history: the full picture for a drop
---------------------------------------------------------------------------
local function stateKind(s)
    local E = Enum and Enum.EncounterLootDropRollState or {}
    if s == (E.NeedMainSpec or 0) or s == (E.NeedOffSpec or 1) then return "need" end
    if s == (E.Transmog or 2) or s == (E.Greed or 3) then return "greed" end
    if s == (E.Pass or 5) then return "pass" end
    return nil   -- hasn't chosen yet
end

function RW:FromHistory(enc, list)
    if not (C_LootHistory and C_LootHistory.GetSortedInfoForDrop) then return end
    local ok, info = pcall(C_LootHistory.GetSortedInfoForDrop, enc, list)
    if not ok or type(info) ~= "table" or not info.itemHyperlink then return end
    local link = info.itemHyperlink
    if issecretvalue and issecretvalue(link) then return end
    local secs
    if info.startTime and info.duration and C_LootHistory.GetLootHistoryTime then
        local okT, t = pcall(C_LootHistory.GetLootHistoryTime)
        if okT and t then
            local left = info.startTime + info.duration - t
            if info.duration > 1000 then left = left / 1000 end   -- milliseconds
            secs = left
        end
    end
    local d = add(("h:%s:%s"):format(tostring(enc), tostring(list)), link, secs)
    for _, ri in ipairs(info.rollInfos or {}) do
        local name = ri.isSelf and UnitName("player") or short(ri.playerName)
        if name then
            local r = d.rolls[name] or {}
            d.rolls[name] = r
            r.kind = stateKind(ri.state) or r.kind
            r.roll = ri.roll or r.roll
        end
    end
    if info.winner then
        d.winner = info.winner.isSelf and UnitName("player") or short(info.winner.playerName)
        d.done = true; d.doneAt = d.doneAt or now()
    elseif info.allPassed then
        d.allPassed = true; d.done = true; d.doneAt = d.doneAt or now()
    end
    RW:Update()
end

---------------------------------------------------------------------------
-- Chat lines
---------------------------------------------------------------------------
local PAT
local function patterns()
    if PAT then return PAT end
    local tp = ns.Rolls and ns.Rolls.ToPattern
    if not tp then return nil end
    PAT = { choice = {}, rolled = {} }
    for _, e in ipairs({
        { LOOT_ROLL_NEED_SELF or "You have selected Need for: %s", "need", true },
        { LOOT_ROLL_GREED_SELF or "You have selected Greed for: %s", "greed", true },
        { LOOT_ROLL_DISENCHANT_SELF or "You have selected Disenchant for: %s", "greed", true },
        { LOOT_ROLL_PASSED_SELF or "You passed on: %s", "pass", true },
        { LOOT_ROLL_PASSED_SELF_AUTO or "You automatically passed on: %s because you cannot loot that item.", "pass", true },
        { LOOT_ROLL_NEED or "%s has selected Need for: %s", "need" },
        { LOOT_ROLL_GREED or "%s has selected Greed for: %s", "greed" },
        { LOOT_ROLL_DISENCHANT or "%s has selected Disenchant for: %s", "greed" },
        { LOOT_ROLL_PASSED or "%s passed on: %s", "pass" },
        { LOOT_ROLL_PASSED_AUTO or "%s automatically passed on: %s because he cannot loot that item.", "pass" },
        { LOOT_ROLL_PASSED_AUTO_FEMALE or "%s automatically passed on: %s because she cannot loot that item.", "pass" },
    }) do
        local p = tp(e[1])
        if p then table.insert(PAT.choice, { p, e[2], e[3] }) end
    end
    for G, kind in pairs({ NEED = "need", GREED = "greed", DE = "greed" }) do
        local fmt = _G["LOOT_ROLL_ROLLED_" .. G] or ({ NEED = "Need Roll - %d for %s by %s", GREED = "Greed Roll - %d for %s by %s", DE = "Disenchant Roll - %d for %s by %s" })[G]
        table.insert(PAT.rolled, { tp(fmt), kind })
    end
    PAT.allPassed = tp(LOOT_ROLL_ALL_PASSED or "Everyone passed on: %s")
    PAT.won = tp(LOOT_ROLL_WON or "%s won: %s")
    PAT.youWon = tp(LOOT_ROLL_YOU_WON or "You won: %s")
    return PAT
end

local function split(...)
    local link, name, roll
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if v then
            if v:find("|H", 1, true) then link = v
            elseif v:match("^%d+$") then roll = tonumber(v)
            else name = v end
        end
    end
    return link, name and name:gsub("%s*%+.*$", ""), roll
end

function RW:OnChat(msg)
    if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return end
    local P = patterns()
    if not P then return end
    -- before the choice lines: "%s passed on: %s" would read "Everyone" as a player
    local link = P.allPassed and msg:match(P.allPassed)
    if link then
        local id = itemID(link)
        for _, d in ipairs(live) do
            if itemID(d.link) == id and not d.done then d.allPassed = true; d.done = true; d.doneAt = now(); break end
        end
        RW:Update()
        return
    end
    for _, pk in ipairs(P.choice) do
        local a, b = msg:match(pk[1])
        if a then
            local link, name = split(a, b)
            if pk[3] then name = UnitName("player") end
            if link and link:find("|Hitem:", 1, true) then RW:SetChoice(link, name, pk[2]) end
            return
        end
    end
    for _, pk in ipairs(P.rolled) do
        local a, b, c = msg:match(pk[1])
        if a then
            local link, name, roll = split(a, b, c)
            if link then RW:SetChoice(link, name, pk[2], roll) end
            return
        end
    end
    -- winners: "You won: [x]" / "X won: [x]", maybe with "(Need - 87)" after it
    local core = msg:gsub("%s*|c%x%x%x%x%x%x%x%x%(.-%)|r%s*$", ""):gsub("%s*%(.-%-%s*%d+%)%s*$", "")
    link = P.youWon and core:match(P.youWon)
    if link and link:find("|Hitem:", 1, true) then RW:SetWinner(link, UnitName("player")); return end
    if P.won then
        local x, y = core:match(P.won)
        if x and y then
            local l, n = split(x, y)
            if l and n then RW:SetWinner(l, n) end
        end
    end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local F, ticker
local KIND_COLOR = { need = "|cff59ff73", greed = "|cffffd24d", pass = "|cff888888" }

-- "Need: Ella, Tomas · Greed 2 · Pass 1" (names for Need: that's what matters)
function RW:Line(d)
    local need, greed, pass, waiting = {}, 0, 0, 0
    for name, r in pairs(d.rolls) do
        if r.kind == "need" then need[#need + 1] = name .. (r.roll and (" " .. r.roll) or "")
        elseif r.kind == "greed" then greed = greed + 1
        elseif r.kind == "pass" then pass = pass + 1
        else waiting = waiting + 1 end
    end
    table.sort(need)
    local bits = {}
    if #need > 0 then bits[#bits + 1] = KIND_COLOR.need .. "Need: " .. table.concat(need, ", ") .. "|r"
    else bits[#bits + 1] = "|cff888888No need|r" end
    if greed > 0 then bits[#bits + 1] = KIND_COLOR.greed .. "Greed " .. greed .. "|r" end
    if pass > 0 then bits[#bits + 1] = KIND_COLOR.pass .. "Pass " .. pass .. "|r" end
    return table.concat(bits, "  ")
end

function RW:Status(d)
    if d.allPassed then return "|cff888888Everyone passed|r" end
    if d.winner then return "|cff59ff73" .. d.winner .. "|r" end
    if d.done then return "|cff888888Done|r" end
    if d.ends then return math.max(0, math.ceil(d.ends - now())) .. "s" end
    return "rolling"
end

local function savePos()
    local p, _, _, x, y = F:GetPoint()
    ns.db.rollWindowPos = { p, x, y }
end

local function makeRow(i)
    local Th = ns.Theme
    local r = CreateFrame("Frame", nil, F)
    r:SetSize(W - 12, ROW)
    r:SetPoint("TOPLEFT", 6, -20 - (i - 1) * ROW)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(24, 24); r.icon:SetPoint("LEFT", 0, 0)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.name = Th:Text(r, 11, "text"); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 5, 0); r.name:SetPoint("RIGHT", -54, 0)
    r.name:SetWordWrap(false); r.name:SetJustifyH("LEFT")
    r.status = Th:Text(r, 10, "dim", "RIGHT"); r.status:SetPoint("TOPRIGHT", 0, -1); r.status:SetWidth(52)
    r.line = Th:Text(r, 9, "dim"); r.line:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 5, 0); r.line:SetPoint("RIGHT", 0, 0)
    r.line:SetWordWrap(false); r.line:SetJustifyH("LEFT")
    r:EnableMouse(true)
    -- tooltip only on right-click (hovering shows nothing, so it isn't distracting)
    r:SetScript("OnMouseUp", function(self, btn)
        if btn ~= "RightButton" then return end
        if GameTooltip:IsOwned(self) and GameTooltip:IsShown() then GameTooltip:Hide(); return end
        if self.d and self.d.link then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetHyperlink(self.d.link)
            local names = {}
            for name, x in pairs(self.d.rolls) do
                names[#names + 1] = (KIND_COLOR[x.kind] or "|cffaaaaaa") .. name .. ": " .. (x.kind and (x.kind:gsub("^%l", string.upper)) or "deciding") .. (x.roll and (" " .. x.roll) or "") .. "|r"
            end
            table.sort(names)
            if #names > 0 then GameTooltip:AddLine(" "); for _, s in ipairs(names) do GameTooltip:AddLine(s) end end
            GameTooltip:Show()
        end
    end)
    r:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    -- left-drag on a row still moves the window
    r:RegisterForDrag("LeftButton")
    r:SetScript("OnDragStart", function() F:StartMoving() end)
    r:SetScript("OnDragStop", function() F:StopMovingOrSizing(); savePos() end)
    return r
end

local function build()
    local Th = ns.Theme
    F = CreateFrame("Frame", "ForgewiseRollWatch", UIParent, "BackdropTemplate")
    F:SetSize(W, 40)
    local pos = ns.db.rollWindowPos
    if pos and pos[1] then F:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3])
    else F:SetPoint("RIGHT", UIParent, "RIGHT", -40, -60) end
    F:SetFrameStrata("MEDIUM")
    F:SetMovable(true); F:EnableMouse(true); F:RegisterForDrag("LeftButton"); F:SetClampedToScreen(true)
    F:SetScript("OnDragStart", F.StartMoving)
    F:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos() end)
    Th:Window(F)
    F.title = Th:Text(F, 10, "accentHi"); F.title:SetPoint("TOPLEFT", 8, -6); F.title:SetText("Loot rolls")
    local close = Th:Close(F, function() RW:SetShown(false) end)
    close:SetSize(16, 16); close:ClearAllPoints(); close:SetPoint("TOPRIGHT", -2, -1)
    F.empty = Th:Text(F, 10, "muted"); F.empty:SetPoint("TOPLEFT", 8, -21); F.empty:SetText("Nothing being rolled for.")
    F.rows = {}
    for i = 1, RW.MAX do F.rows[i] = makeRow(i); F.rows[i]:Hide() end
    F:Hide()
end

function RW:Update()
    prune()
    if not F or not F:IsShown() then return end
    local n = math.min(#live, RW.MAX)
    for i = 1, RW.MAX do
        local r, d = F.rows[i], live[i]
        if d and i <= n then
            r.d = d
            local id = itemID(d.link)
            r.icon:SetTexture(id and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.name:SetText(d.link or "?")
            r.status:SetText(RW:Status(d))
            r.line:SetText(RW:Line(d))
            r:SetAlpha(d.done and 0.6 or 1)
            r:Show()
        else
            r.d = nil; r:Hide()
        end
    end
    F.empty:SetShown(n == 0)
    F:SetHeight(n == 0 and 36 or (24 + n * ROW))
end

function RW:Enabled() return ns.settings and ns.settings.rollWindow == true end

function RW:SetShown(on)
    ns.settings.rollWindow = on and true or false
    RW:Apply()
end

function RW:Toggle() RW:SetShown(not RW:Enabled()) end

function RW:Apply()
    if not ns.db then return end
    if RW:Enabled() then
        if not F then build() end
        F:Show(); RW:Update()
        if not ticker and C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(1, function() RW:Update() end) end
    else
        if F then F:Hide() end
        if ticker then ticker:Cancel(); ticker = nil end
    end
end

---------------------------------------------------------------------------
-- Events (collected even while hidden, so the window is current when opened)
---------------------------------------------------------------------------
ns:On("START_LOOT_ROLL", function(rollID, rollTime)
    local link = GetLootRollItemLink and GetLootRollItemLink(rollID)
    if not link or (issecretvalue and issecretvalue(link)) then return end
    add("r:" .. tostring(rollID), link, rollTime and rollTime / 1000)
    RW:Update()
end)
ns:On("CANCEL_LOOT_ROLL", function(rollID)
    for _, d in ipairs(live) do
        if d.key == "r:" .. tostring(rollID) and not d.done and d.ends and now() >= d.ends - 1 then d.done = true; d.doneAt = now() end
    end
    RW:Update()
end)
ns:On("LOOT_HISTORY_UPDATE_DROP", function(enc, list) pcall(RW.FromHistory, RW, enc, list) end)
ns:On("LOOT_HISTORY_UPDATE_ENCOUNTER", function(enc)
    if not (C_LootHistory and C_LootHistory.GetSortedDropsForEncounter) then return end
    local ok, drops = pcall(C_LootHistory.GetSortedDropsForEncounter, enc)
    if ok and type(drops) == "table" then
        for _, d in ipairs(drops) do
            local key = d.lootListKey or d.lootListID
            if key then pcall(RW.FromHistory, RW, enc, key) end
        end
    end
end)
ns:On("CHAT_MSG_LOOT", function(msg) pcall(RW.OnChat, RW, msg) end)
ns:WhenReady(function() RW:Apply() end)
