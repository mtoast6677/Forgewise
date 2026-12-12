-- Forgewise: Luck MMR - sharing + player tooltips
--
-- Every addon user computes their *own* Luck MMR from their own rolls (see
-- Rolls.lua) and shares it over the hidden addon channel (prefix WFDLUCK) with
-- their group and guild. Hovering a player shows:
--   * their shared MMR, if they run the addon            -> "1623 · Lucky"
--   * otherwise an estimate from rolls you've seen them   -> "1490 · Average (est.)"
-- If neither exists yet, a quiet request is whispered (addon channel, invisible)
-- at most once per 10 minutes per player.
--
-- Two ratings (each can be switched off; both on by default):
--   account   - all your characters' rolls combined
--   character - just this character
--
-- Wire format (v2):  M:2:<account>:<character>:<rolls>:<contests>:<wins>   (0 = not shared)
--                    Q:2                                                   request
-- v1 (M:1:<mmr>:...) is still understood as an account rating.
local _, ns = ...
local MMR = {}
ns.MMR = MMR
local R = ns.Rolls

local PREFIX = "WFDLUCK"
local VERSION = 2

MMR.TIERS = {
    { 1300, "Cursed",  { 0.85, 0.22, 0.22 } },
    { 1450, "Unlucky", { 0.90, 0.48, 0.25 } },
    { 1550, "Average", { 0.85, 0.78, 0.35 } },
    { 1700, "Lucky",   { 0.45, 0.85, 0.40 } },
    { 99999, "Blessed", { 0.30, 0.90, 0.75 } },
}
function MMR:Tier(v)
    for _, t in ipairs(MMR.TIERS) do if v < t[1] then return t[2], t[3] end end
end

local function short(name)
    if not name then return nil end
    return Ambiguate and Ambiguate(name, "none") or name:gsub("%-.*$", "")
end

local function cache()
    ns.db.rolls = ns.db.rolls or {}
    ns.db.rolls.mmrCache = ns.db.rolls.mmrCache or {}
    return ns.db.rolls.mmrCache
end

---------------------------------------------------------------------------
-- Lookup
---------------------------------------------------------------------------
local function round(v) return math.floor(v + 0.5) end

function MMR:Enabled(kind)
    if kind == "account" then return ns.settings.mmrAccount ~= false end
    if kind == "char" then return ns.settings.mmrChar ~= false end
    return ns.settings.mmrAccount ~= false or ns.settings.mmrChar ~= false
end

-- kind: "account" | "char" | nil (character if enabled, else account)
-- Returns mmr, source ("you" | "shared" | "seen"), rolls
function MMR:Get(name, kind)
    name = short(name)
    if not name or not ns.db then return nil end
    if not kind then
        if MMR:Enabled("char") then
            local v, src, n = MMR:Get(name, "char")
            if v or not MMR:Enabled("account") then return v, src, n end
        end
        if MMR:Enabled("account") then return MMR:Get(name, "account") end
        return nil
    end
    if not MMR:Enabled(kind) then return nil end
    local me = UnitName("player")
    if name == me then
        if kind == "account" then
            local a = R:MyAccount()
            return round(a.mmr or R.MMR_START), "you", a.n or 0
        end
        local s = R:Scope("character")[me]
        return round(s and s.mmr or R.MMR_START), "you", s and s.n or 0
    end
    local c = cache()[name]
    local v = c and (kind == "account" and c.acct or c.char)
    if v and v > 0 then return v, "shared", c.n end
    -- not an addon user: we only ever see this one character, so estimate the character rating
    if kind == "char" then
        local s = R:Scope("lifetime")[name]
        if s and s.mmr and (s.n or 0) >= R.MIN_ROLLS then return round(s.mmr), "seen", s.n end
    end
    return nil
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------
local lastSend = {}
local function send(text, channel, target)
    if text:sub(1, 1) == "M" and (not ns.settings.mmrShare or not MMR:Enabled() or ns.settings.rolls == false) then return end
    if InCombatLockdown() then return end
    local key = channel .. (target or "")
    if lastSend[key] and GetTime() - lastSend[key] < 15 then return end
    lastSend[key] = GetTime()
    local fn = C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    if fn then pcall(fn, PREFIX, text, channel, target) end
end

local function myPayload()
    local me = UnitName("player")
    local a = R:MyAccount()
    local c = R:Scope("character")[me]
    local acct = MMR:Enabled("account") and round(a.mmr or R.MMR_START) or 0
    local char = MMR:Enabled("char") and round(c and c.mmr or R.MMR_START) or 0
    return ("M:%d:%d:%d:%d:%d:%d"):format(VERSION, acct, char, a.n or 0, a.contests or 0, a.wins or 0)
end

local function groupChannel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
end

function MMR:Broadcast()
    local ch = groupChannel()
    if ch then send(myPayload(), ch) end
    if IsInGuild and IsInGuild() then send(myPayload(), "GUILD") end
end

local lastAsk = {}
function MMR:Request(fullName)
    if not fullName or InCombatLockdown() then return end
    local n = short(fullName)
    local now = GetTime()
    if lastAsk[n] and now - lastAsk[n] < 600 then return end
    if MMR.lastAnyAsk and now - MMR.lastAnyAsk < 3 then return end -- busy cities: one ask per 3s
    MMR.lastAnyAsk = now
    lastAsk[n] = now
    send(("Q:%d"):format(VERSION), "WHISPER", fullName)
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
ns:OnAddon(PREFIX, function(prefix, text, channel, sender)
    if prefix ~= PREFIX or type(text) ~= "string" then return end
    local who = short(sender)
    if not who or who == UnitName("player") then return end
    local kind, ver, a, b, c, d, e = strsplit(":", text)
    ver = tonumber(ver)
    if kind == "M" and ver then
        local acct, char, n, contests, wins
        if ver == 1 then acct, n, contests, wins = tonumber(a), tonumber(b), tonumber(c), tonumber(d)
        else acct, char, n, contests, wins = tonumber(a), tonumber(b), tonumber(c), tonumber(d), tonumber(e) end
        local function ok(v) return v and v > 0 and v < 5000 and math.floor(v) or nil end
        acct, char = ok(acct), ok(char)
        if acct or char then
            cache()[who] = { acct = acct, char = char, n = n or 0, contests = contests or 0, wins = wins or 0, t = time() }
            if GameTooltip:IsShown() and UnitExists("mouseover") and R:UnitKey("mouseover") == who then
                GameTooltip:SetUnit("mouseover")
            end
            if R.Changed then R:Changed() end
        end
    elseif kind == "Q" and ns.settings.mmrShare then
        send(myPayload(), "WHISPER", sender)
    end
end)

-- Share on login, when the group changes, after your stats change, and every 10 min to guild.
ns:On("GROUP_ROSTER_UPDATE", function() ns:Debounce("mmrRoster", 5, function() MMR:Broadcast() end) end)
ns:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(10, function() MMR:Broadcast() end) end)
ns:WhenReady(function()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    elseif RegisterAddonMessagePrefix then pcall(RegisterAddonMessagePrefix, PREFIX) end
    if C_Timer.NewTicker then C_Timer.NewTicker(600, function() MMR:Broadcast() end) end
    local prev = R.OnChanged
    R.OnChanged = function(...)
        if prev then prev(...) end
        ns:Debounce("mmrOwn", 20, function() MMR:Broadcast() end)
    end
end)

---------------------------------------------------------------------------
-- Player tooltip line (like GearScore)
---------------------------------------------------------------------------
function MMR:Format(v, source)
    local tier, c = MMR:Tier(v)
    local hex = ("%02x%02x%02x"):format(math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
    return ("|cff%s%d · %s|r%s"):format(hex, v, tier, source == "seen" and " |cff888888(est.)|r" or "")
end

-- Lines for a player: { {label, text}, ... } (account first, then character)
function MMR:Lines(name)
    local out = {}
    local both = MMR:Enabled("account") and MMR:Enabled("char")
    local av, asrc = MMR:Get(name, "account")
    local cv, csrc = MMR:Get(name, "char")
    if av then out[#out + 1] = { both and "Luck MMR (account)" or "Luck MMR", MMR:Format(av, asrc) } end
    if cv then out[#out + 1] = { (both and av) and "Luck MMR (character)" or "Luck MMR", MMR:Format(cv, csrc) } end
    return out, (av or cv) and true or false
end

local function onUnitTooltip(tt)
    if tt ~= GameTooltip or not ns.settings.mmrTooltip or not MMR:Enabled() or ns.settings.rolls == false or InCombatLockdown() then return end
    local ok, _, unit = pcall(tt.GetUnit, tt)
    unit = ok and ns.Open(unit) or nil
    if not unit or not UnitIsPlayer(unit) then return end
    local name = R:UnitKey(unit) or ns.Open(UnitName(unit))
    if not name then return end   -- hidden in instances
    local lines, any = MMR:Lines(name)
    if name ~= UnitName("player") and not (cache()[short(name)]) and UnitFactionGroup(unit) == UnitFactionGroup("player") then
        MMR:Request(ns.Open(GetUnitName and GetUnitName(unit, true)) or name)
    end
    if not any then return end
    for _, l in ipairs(lines) do tt:AddDoubleLine((ns.Theme.AC()) .. l[1] .. "|r", l[2]) end
end

ns:On("PLAYER_ENTERING_WORLD", function()
    if MMR.hooked or not (TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit) then return end
    MMR.hooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) ns:Timed("tip:unit mmr", pcall, onUnitTooltip, tt) end)
end)
