-- Forgewise: the hub
--
-- One window for everything: a left rail of features, each page with its
-- actions on top and one setting per row underneath. Changes apply live; there
-- is no Save button. The search box finds any setting by name or description.
--
--   /fw            open the hub          /fw list   the profession list window
--   /fw options    same as /fw          minimap button, addon compartment, key bindings
local _, ns = ...
local Hub = {}
ns.Hub = Hub

local Th = ns.Theme
local A = Th.A
local W, H, RAIL_W = 800, 540, 184
local MIN_W, MIN_H, MAX_W, MAX_H = 700, 420, 1400, 1000
local CONTENT_W = W - RAIL_W - 36

local F               -- the window
local current = "home"
local lastPage = { info = "home", settings = "general" } -- remembered per section
local query = ""

---------------------------------------------------------------------------
-- Setting helpers
---------------------------------------------------------------------------
-- nil counts as "on" for checkbox settings (matches the setup wizard)
local function getOpt(o)
    if o.perChar then return ns:DEOption(o.key) and true or false end
    return ns.settings[o.key] ~= false
end

local function setOpt(o, on)
    if o.perChar then ns.char[o.key] = on else ns.settings[o.key] = on end; ns.settingsVersion = (ns.settingsVersion or 0) + 1
end

-- parent chain from the setup pages: an option is greyed out when a parent is off
local OPT_BY_KEY = {}
local function parentsOn(o)
    local p = o.parent
    local guard = 0
    while p and guard < 10 do
        guard = guard + 1
        local po = OPT_BY_KEY[p]
        if po then
            if not getOpt(po) then return false end
            p = po.parent
        else
            if ns.settings[p] == false then return false end
            p = nil
        end
    end
    return true
end

-- Push a changed setting out to every feature that reads it
function Hub:Applied(key)
    if ns.DropStyles then
        local DS = ns.DropStyles
        local alert = DS.ALERT_OF[key]
        if alert and ns.settings[key] ~= "custom" then DS:Pick(ns.settings[key], alert) end
        if key == "editAlert" then DS:LoadEditor(ns.settings.editAlert) end
        if key == "copyStyle" then
            local from = ns.settings.copyStyle
            ns.settings.copyStyle = nil
            if from then DS:CopyFrom(from, DS.Editing()) end
        end
        DS:Changed(key)
        if key == "vs_sound" and ns.LootSounds then ns.LootSounds:Preview(ns.settings.vs_sound, true) end
        if ns.LootSounds and (key == ns.LootSounds.FIELD.epic or key == ns.LootSounds.FIELD.rare or key == ns.LootSounds.FIELD.tier1) then
            ns.LootSounds:Preview(ns.settings[key], true)
        end
    end
    ns:RefreshAll()
    if ns.DropsUI then
        pcall(ns.DropsUI.UpdateButton, ns.DropsUI)
        if _G.WoWForDummiesDrops and _G.WoWForDummiesDrops:IsShown() then pcall(ns.DropsUI.Refresh, ns.DropsUI) end
    end
    if ns.LuckMeter and ns.LuckMeter.Render then pcall(ns.LuckMeter.Render, ns.LuckMeter) end
    if ns.Flight and ns.Flight.Refresh then pcall(ns.Flight.Refresh, ns.Flight) end
    if key == "minimap" or key == "minimapAngle" then Hub:UpdateMinimap() end
    if key == "psHideTracker" and ns.Integrations then ns.Integrations:ApplyTracker() end
    if (key == "ahPullMinutes" or key == "ahShare") and ns.PriceShare then ns.PriceShare:Schedule() end
    if key == "friendsShare" and ns.Peers then ns.Peers:Friends(true); ns.Peers:HelloFriends() end
    if key == "rolls" and ns.settings.rolls == false and ns.LuckMeter and ns.LuckMeter:IsShown() then ns.LuckMeter:Hide() end
end

---------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------
-- Each page: { key, title, icon, intro, build = function() return items end }
-- Item types: header, text, check, choice, step, actions, looks, swatches, addon
local function setupOptions(pageKey)
    local out = {}
    for _, p in ipairs((ns.Setup and ns.Setup.PAGES) or {}) do
        if p.key == pageKey then
            for _, o in ipairs(p.options or {}) do
                out[#out + 1] = { t = "check", opt = o, page = pageKey }
            end
        end
    end
    return out
end

local function append(dst, src) for _, v in ipairs(src) do dst[#dst + 1] = v end return dst end
local function gold(c) return ns:Money(math.floor((c or 0) + 0.5), true) end

-- Run something that prints to chat and collect the lines instead.
function Hub:Capture(fn)
    local lines = {}
    local orig = ns.Print
    ns.Print = function(_, ...)
        local parts = {}
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        lines[#lines + 1] = table.concat(parts, " ")
    end
    local ok, err = pcall(fn)
    ns.Print = orig
    if not ok then lines[#lines + 1] = "|cffe05555" .. tostring(err) .. "|r" end
    return lines
end

local function slash(cmd) if SlashCmdList.WOWFORDUMMIES then SlashCmdList.WOWFORDUMMIES(cmd) end end

local function ago(t)
    if not t then return "never" end
    local d = time() - t
    if d < 120 then return "just now" end
    if d < 3600 then return math.floor(d / 60) .. "m ago" end
    if d < 86400 then return math.floor(d / 3600) .. "h ago" end
    return math.floor(d / 86400) .. "d ago"
end

local PAGES
local function openMeter(simpleMode)
    ns.settings.luckSimple = simpleMode
    if ns.LuckMeter then ns.LuckMeter:Show(); ns.settings.luckShown = true; ns.LuckMeter:Render() end
end
local NOTHING_LOOTED = "Nothing looted yet. Loot is recorded from the moment the addon is installed."

PAGES = {
    ---------------------------------------------------------------------
    -- Dashboard: what the addon tracks (opens with /fw)
    ---------------------------------------------------------------------
    { key = "home", section = "info", title = "Dashboard", icon = "Interface\\Icons\\INV_Misc_Book_09",
      intro = "What Forgewise is tracking for you. Click a card for the details; settings are under Settings on the left.",
      build = function()
          return {
              { t = "dash" },
              { t = "header", text = "Open" },
              { t = "actions", buttons = {
                  { "Profession list", function() if ns.UI then ns.UI:Toggle() end end, true },
                  { "Luck meter", function() openMeter(true) end },
                  { "Drops for target", function() if ns.DropsUI then ns.DropsUI:ShowTarget() end end },
              } },
              { t = "text", text = "Left-click the minimap button for this window, right-click it to turn the session loot window and luck meter on or off. " ..
                  Th.AC() .. "/fw help|r lists every chat command." },
          }
      end },
    { key = "loot", section = "info", title = "Loot", icon = "Interface\\Icons\\INV_Misc_Coin_01",
      intro = "Everything you've looted (best first), this session's haul, and what your characters are worth.",
      build = function()
          local tab = Hub.lootTab or "loot"
          local items = {
              { t = "segtabs", key = "lootTab", tabs = { { "loot", "Loot" }, { "session", "Sessions" }, { "players", "Players" }, { "wealth", "Wealth" } } },
          }
          if tab == "players" then
              local R = ns.Rolls
              if not R or ns.settings.luckLootValue == false then
                  items[#items + 1] = { t = "text", text = "Loot value tracking is off. Turn it on under Settings > Roll luck > Track loot value." }
                  return items
              end
              items[#items + 1] = { t = "searchbox", hint = "Search players", qkey = "lootPlayerQuery", noSort = true }
              R:RequestGuild()
              local inGuild = IsInGuild and IsInGuild()
              local show = Hub.lootPlayerShow or "all"
              if show == "guild" and not inGuild then show = "all" end
              local ptabs = { { "all", "All players" }, { "favs", "Favorites (" .. #R:LootPlayers(nil, "favs") .. ")" } }
              if inGuild then
                  local gn = 0
                  for _ in pairs(R:GuildMembers()) do gn = gn + 1 end
                  ptabs[#ptabs + 1] = { "guild", "Guild (" .. gn .. ")" }
              end
              items[#items + 1] = { t = "segtabs", key = "lootPlayerShow", tabs = ptabs }
              local onlyFavs = show == "favs"
              local rows = R:LootPlayers(Hub.lootPlayerQuery, show)
              local total = 0
              for _, r in ipairs(rows) do total = total + r.value end
              items[#items + 1] = { t = "lphead", count = #rows, total = total }
              for i, r in ipairs(rows) do
                  if i > 200 then break end
                  items[#items + 1] = { t = "lprow", r = r, rank = i }
              end
              if #rows == 0 and show == "guild" and (Hub.lootPlayerQuery or "") == "" then
                  items[#items + 1] = { t = "text", text = "Loading your guild roster..." }
              elseif #rows == 0 and onlyFavs and (Hub.lootPlayerQuery or "") == "" then
                  items[#items + 1] = { t = "text", text = "No favorites yet. Click the heart next to a player to add them." }
              elseif #rows == 0 then
                  items[#items + 1] = { t = "text", text = (Hub.lootPlayerQuery or "") ~= "" and ("Nobody matches \"" .. Hub.lootPlayerQuery .. "\".")
                      or "No loot recorded yet. Everyone's loot in your groups is added up as it drops (from 1.0.35 on)." }
              end
              items[#items + 1] = { t = "text", text = "Everything each player looted while grouped with you, across all your characters. Items count at the higher of vendor price and AH value. Hover a player for their best drops. Click the heart to make someone a favorite (favorites are listed first); the x on the right takes a player off the list. Guild shows everyone in your guild, including people you haven't looted with yet." }
              return items
          end
          local LL = ns.LootLog
          if tab == "wealth" then
              if ns.settings.wealth == false or not ns.Wealth then
                  items[#items + 1] = { t = "text", text = "Wealth tracking is off. Turn it on under Settings > Loot & wealth." }
                  return items
              end
              local Wl = ns.Wealth
              if Hub.wealthView then return Hub:WealthItemsPage(items) end
              local acct = Wl:Account()
              items[#items + 1] = { t = "wealth", char = Wl:Summary(), acct = acct }
              items[#items + 1] = { t = "segtabs", key = "wealthScope", tabs = { { "char", "This character" }, { "account", "Account" } } }
              local wc = Hub:WealthChart()
              if wc then items[#items + 1] = wc end
              items[#items + 1] = { t = "header", text = "Characters" }
              items[#items + 1] = { t = "text", text = Th:Wrap("dim", "Click a character (or the cards above) to see every item, most valuable first.") }
              items[#items + 1] = { t = "charhead" }
              for _, c in ipairs(acct.chars) do items[#items + 1] = { t = "charrow", c = c } end
              if acct.warband > 0 then
                  items[#items + 1] = { t = "charrow", c = { name = "Warband bank", gold = 0, bags = 0, bank = acct.warband, total = acct.warband, bankAt = acct.warbandAt, warband = true } }
              end
              items[#items + 1] = { t = "actions", buttons = { { "Rescan bags", function() Wl:ScanBags(); Hub:Render() end } } }
              items[#items + 1] = { t = "text", text = "Items count at their AH value after the cut, or vendor price if that's higher or they're soulbound. Bank totals update when you open your bank, so visit a bank once on each character. Equipped gear isn't counted." }
              return items
          end
          if tab == "session" then
              local D = ns.Drops
              if not D then return items end
              local past = D:Sessions()
              local idx = Hub.lootSessionView
              if idx and past[idx] then return Hub:SessionPage(items, past[idx], idx) end
              Hub.lootSessionView = nil
              items[#items + 1] = { t = "segtabs", key = "sessView", tabs = { { "current", "This session" }, { "past", "Past sessions (" .. #past .. ")" } } }
              if (Hub.sessView or "current") == "past" then
                  if #past == 0 then
                      items[#items + 1] = { t = "text", text = "No past sessions yet. A session is saved here when you reset it, or when a new one starts after 30+ minutes logged out." }
                      return items
                  end
                  items[#items + 1] = { t = "sesshead" }
                  for i = #past, 1, -1 do items[#items + 1] = { t = "sessrow", se = past[i], idx = i } end
                  items[#items + 1] = { t = "text", text = "Click a session to see everything you looted. Values use today's AH prices. The last " .. D.MAX_SESSIONS .. " sessions are kept." }
                  return items
              end
              return Hub:SessionPage(items, D:Session())
          end
          if not LL or ns.settings.lifetimeLoot == false then
              items[#items + 1] = { t = "text", text = "Loot tracking is off. Turn it on under Settings > Loot & wealth." }
              return items
          end
          local scope = Hub.lootScope or "char"
          local view = Hub.lootView or "items"
          local data = LL:Data(scope)
          items[#items + 1] = { t = "lootcards", data = data, scope = scope }
          items[#items + 1] = { t = "segtabs", key = "lootView", tabs = { { "items", "All drops" }, { "mobs", "By mob" } },
              right = { key = "lootScope", tabs = { { "char", "This character" }, { "account", "Account" } } } }
          if view == "mobs" then
              local mobs = {}
              for npcID, m in pairs(data.mobs) do
                  local a, v = LL:Totals(m)
                  if next(m.items) or (m.copper or 0) > 0 then mobs[#mobs + 1] = { npc = npcID, m = m, ah = a, vendor = v } end
              end
              table.sort(mobs, function(x, y) return x.ah > y.ah end)
              for _, e in ipairs(mobs) do items[#items + 1] = { t = "mobpanel", e = e } end
              if #mobs == 0 then items[#items + 1] = { t = "text", text = NOTHING_LOOTED } end
          else
              local rows, grey = LL:Rows(data.items, true)
              items[#items + 1] = { t = "loothead" }
              for _, r in ipairs(rows) do items[#items + 1] = { t = "lootrow", r = r } end
              if grey then items[#items + 1] = { t = "lootrow", grey = grey } end
              if #rows == 0 and not grey then items[#items + 1] = { t = "text", text = NOTHING_LOOTED } end
          end
          return items
      end },
    { key = "auctions", section = "info", title = "Auctions", icon = "Interface\\Icons\\INV_Letter_15",
      intro = "What you have listed on the auction house, what sold, and the gold on its way to your mailbox.",
      build = function() return Hub:AuctionsPage() end },
    { key = "luck", section = "info", title = "Luck", icon = "Interface\\Icons\\INV_Misc_Dice_02",
      intro = "Loot roll luck and Luck MMR for you, your group and everyone you've rolled with.",
      build = function()
          local tab = Hub.luckTab or "overview"
          if tab == "settings" then tab = "overview"; Hub.luckTab = tab end
          local items = {
              { t = "segtabs", key = "luckTab", tabs = { { "overview", "Overview" }, { "group", "Party / Raid" }, { "players", "All players" } } },
          }
          if tab == "overview" then
              items[#items + 1] = { t = "luckcards" }
              local mc = Hub:MMRChart()
              if mc then items[#items + 1] = mc end
              items[#items + 1] = { t = "actions", buttons = {
                  { "Open luck meter", function() openMeter(true) end, true },
                  { "Detailed meter", function() openMeter(false) end },
                  { "Report to group", function() if ns.LuckMeter and ns.LuckMeter.Report then ns.LuckMeter:Report("group") end end },
              } }
              items[#items + 1] = { t = "text", text = "Luck % compares your rolls and contested loot wins to fair dice: 50% is exactly average. " ..
                  "Luck MMR starts at 1500 and follows your recent luck on loot that matters: gear upgrades for your specs (leveling or endgame) and valuable Bind on Equip items (20g+). It's shared with other addon users and shows on player tooltips. " ..
                  "The detailed meter has every view (win %, need vs greed, average roll), character and all-character totals, and the item tracker." }
              return items
          end
          items[#items + 1] = { t = "searchbox", hint = tab == "group" and "Search your group" or "Search players" }
          local rows = Hub:LuckPlayers(tab == "group")
          items[#items + 1] = { t = "phead", count = #rows }
          for _, r in ipairs(rows) do items[#items + 1] = { t = "prow", r = r } end
          if #rows == 0 then
              items[#items + 1] = { t = "text", text = (Hub.luckQuery or "") ~= "" and ("Nobody matches \"" .. Hub.luckQuery .. "\".")
                  or (tab == "group" and "You're not in a group." or "No rolls recorded yet.") }
          end
          if tab == "group" then
              items[#items + 1] = { t = "text", text = "Ratings from addon users are shared automatically; others show an estimate (est.) from the rolls you've seen. Hover a player for details." }
          end
          return items
      end },
    { key = "profs", section = "info", title = "Professions", icon = "Interface\\Icons\\Trade_BlackSmithing",
      intro = "Your professions, the cheapest next skill-ups and the most profitable crafts, from Auctionator prices.",
      build = function()
          local items = {
              { t = "actions", buttons = { { "Open profession list", function() if ns.UI then ns.UI:Toggle() end end, true } } },
          }
          local names = {}
          for name, prof in pairs(ns.char and ns.char.professions or {}) do
              if type(prof) == "table" and prof.recipes and next(prof.recipes) then names[#names + 1] = name end
          end
          table.sort(names)
          for _, name in ipairs(names) do items[#items + 1] = { t = "profpanel", name = name } end
          if #names == 0 then items[#items + 1] = { t = "text", text = "Open each of your professions once so the addon can read your recipes." } end
          return items
      end },
    { key = "gearinfo", section = "info", title = "Gear", icon = "Interface\\Icons\\INV_Chest_Plate06",
      intro = "The specs your upgrades are scored for, and what each one values most.",
      build = function()
          local items = {
              { t = "actions", buttons = { { "Pick my specs", function() Hub:Hide(); if ns.Setup then ns.Setup:Open("specs") end end, true } } },
          }
          local lines = Hub:Capture(function() if ns.Gear then ns.Gear:PrintPriorities() end end)
          items[#items + 1] = { t = "header", text = "Stat priorities" }
          for _, l in ipairs(lines) do items[#items + 1] = { t = "text", text = l, role = "text" } end
          if #lines == 0 then items[#items + 1] = { t = "text", text = "No priorities yet." } end
          if ns.Integrations and ns.Integrations:Has("polestar") and not ns.Integrations:OurUpgrades() then
              items[#items + 1] = { t = "text", text = Th:Wrap("warn", "Polestar is showing upgrade lines on tooltips instead of ours.") .. " Change it under Settings > Integrations." }
          end
          return items
      end },
    ---------------------------------------------------------------------
    -- Settings
    ---------------------------------------------------------------------
    { key = "general", section = "settings", title = "General", icon = "Interface\\Icons\\INV_Misc_Gear_08",
      intro = "How Forgewise looks, setup and backups, and how to open it. Changes show immediately.",
      build = function()
          return {
              { t = "header", text = "Look" },
              { t = "looks" },
              { t = "header", text = "Accent color" },
              { t = "swatches" },
              { t = "header", text = "Windows" },
              { t = "slider", key = "windowOpacity", label = "Window opacity", min = 0.5, max = 1, step = 0.05, pct = true, theme = true },
              { t = "slider", key = "uiScale", label = "Scale", desc = "Size of every Forgewise window. Applies when you let go.", min = 0.7, max = 1.4, step = 0.05, pct = true, theme = true, onRelease = true },
              { t = "choice", key = "font", label = "Font", theme = true, options = (function()
                  local o = {}
                  for _, f in ipairs(Th.FONTS) do o[#o + 1] = { f.key, f.name } end
                  return o
              end)() },
              { t = "check", opt = { key = "reducedMotion", label = "Reduced motion", desc = "No pulsing, sweeping or pop-in animations. Upgrade glows and popups stay, just still.", default = false }, theme = true },
              { t = "header", text = "Compact modes" },
              { t = "check", opt = { key = "compactLuck", label = "Compact luck meter", desc = "Slimmer rows so more players fit.", default = false } },
              { t = "check", opt = { key = "compactDrops", label = "Compact drop window", desc = "Slimmer value boxes and rows.", default = false } },
              { t = "header", text = "Setup and backups" },
              { t = "actions", buttons = {
                  { "Run setup again", function() Hub:Hide(); if ns.Setup then ns.Setup:Open() end end, true },
                  { "Export backup", function() if ns.Backup then ns.Backup:OpenExport() end end },
                  { "Import backup", function() if ns.Backup then ns.Backup:OpenImport() end end },
              } },
              { t = "check", opt = { key = "minimap", label = "Minimap button", desc = "Left-click opens Forgewise. Right-click turns the session loot window and luck meter on or off. Drag it around the minimap." } },
              { t = "check", opt = { key = "setupPreviews", label = "Setup: examples and descriptions", desc = "The setup wizard shows an example of each option." } },
              { t = "header", text = "Key bindings" },
              { t = "text", text = "Under " .. Th.AC() .. "Esc > Options > Keybindings > AddOns > Forgewise|r: open Forgewise, luck meter, drops for target, find an item, profession list. None are bound by default." },
              { t = "header", text = "Found a bug?" },
              { t = "actions", buttons = {
                  { "Report a bug", function() if ns.BugReport then ns.BugReport:Open() end end, true },
              } },
              { t = "text", text = "Builds a report with your description, version, character, settings and any errors Forgewise caught, ready to paste on the issue page. No names are included. Also " .. Th.AC() .. "/fw bug|r." },
          }
      end },
    { key = "lootsounds", section = "settings", title = "Loot alerts", icon = "Interface\\Icons\\INV_Misc_Bell_01",
      intro = "A sound and popup the moment a valuable Bind on Equip item drops.",
      build = function()
          local LS = ns.LootSounds
          local DS = ns.DropStyles
          local tab = Hub.lootSoundsTab or "basic"
          if tab == "advanced" and DS then
              local items = { { t = "segtabs", key = "lootSoundsTab", tabs = { { "basic", "Sounds & styles" }, { "advanced", "Advanced: build your own" } } } }
              local alert = DS.Editing()
              local A = DS.ALERT[alert]
              local linkedTo = DS:LinkOf(alert)
              -- 1. which alert
              items[#items + 1] = { t = "header", text = "1. Alert to change" }
              local aopts = {}
              for _, a in ipairs(DS.ALERTS) do aopts[#aopts + 1] = { a.key, a.label, a.desc .. " Now: " .. DS:Label(a.key) .. "." } end
              items[#items + 1] = { t = "choice", key = "editAlert", label = "Changing", options = aopts }
              if linkedTo then
                  local L = DS.ALERT[linkedTo]
                  items[#items + 1] = { t = "text", text = A.label .. " uses the same alert as " .. Th.AC() .. L.label:lower() .. "|r." }
                  items[#items + 1] = { t = "actions", buttons = {
                      { "Edit " .. L.label:lower(), function() ns.settings.editAlert = linkedTo; Hub:Applied("editAlert"); Hub:Render() end, true },
                      { "Give it its own style", function() DS:SetLink(alert, nil); Hub:Render() end },
                  } }
                  return items
              end
              items[#items + 1] = { t = "text", text = A.label .. " now uses " .. Th.AC() .. DS:Label(alert) .. "|r." ..
                  (DS:StyleKey(alert) == "custom" and " The settings below are yours." or " Change anything below to make your own version of it.") }
              -- also use it for other alerts
              local function linkRows()
                  local rows = {}
                  rows[#rows + 1] = { t = "header", text = "Also use this alert for" }
                  rows[#rows + 1] = { t = "text", text = "Ticked alerts play exactly this " .. A.label:lower() .. " alert (same sound and animation), and follow any change you make here." }
                  for _, b in ipairs(DS.ALERTS) do
                      if b.key ~= alert then
                          rows[#rows + 1] = { t = "check", opt = { key = "styleLink", label = b.label, desc = b.desc,
                              get = function() return DS:LinkOf(b.key) == alert end,
                              set = function(on) DS:SetLink(b.key, on and alert or nil) end } }
                      end
                  end
                  return rows
              end
              -- 2. start from a copy
              items[#items + 1] = { t = "header", text = "2. Start from a copy (optional)" }
              items[#items + 1] = { t = "text", text = "Copies a style's sound and effects into the settings below as a starting point. Your " .. A.label:lower() .. " then uses your copy." }
              local copts = {}
              if alert ~= "valuable" then copts[#copts + 1] = { "standard", "Standard", "The " .. A.label:lower() .. "'s built-in animation, exactly as it is. Then pick your own sound below." } end
              for _, st in ipairs(DS.STYLES) do copts[#copts + 1] = { st.key, st.label, "Like " .. st.from .. "." } end
              items[#items + 1] = { t = "choice", key = "copyStyle", label = "Copy", options = copts }
              -- 3. build it
              items[#items + 1] = { t = "header", text = "3. Sound" }
              local sopts = {}
              for _, c in ipairs(LS.CHOICES) do
                  if c.group == "Addon (game styles)" or c.group == "Addon (signature)" or c.group == "Addon (epic)" or c.group == "Addon (rare)" or c.key == "jackpot" or c.own then
                      sopts[#sopts + 1] = { c.key, c.label }
                  end
              end
              items[#items + 1] = { t = "choice", key = "vs_sound", label = "Sound", options = sopts }
              items[#items + 1] = { t = "header", text = "4. Animation" }
              local builtIn = alert ~= "valuable" and ns.settings.vs_anim == "standard"
              if builtIn then
                  items[#items + 1] = { t = "text", text = "Using the standard " .. A.label:lower() .. " animation, exactly as built in. Only the sound above changes." }
                  local btns = { { "Preview " .. A.label:lower(), function() DS:PreviewAlert(alert) end, true },
                      { "Build my own animation", function() ns.settings.vs_anim = false; Hub:Applied("vs_anim"); Hub:Render() end } }
                  if DS:StyleKey(alert) ~= "standard" then
                      btns[#btns + 1] = { "Back to standard", function() DS:Pick("standard", alert); Hub:Render() end }
                  end
                  items[#items + 1] = { t = "actions", buttons = btns }
                  for _, r in ipairs(linkRows()) do items[#items + 1] = r end
                  return items
              end
              if alert ~= "valuable" then
                  items[#items + 1] = { t = "actions", buttons = {
                      { "Use the standard animation", function() ns.settings.vs_anim = "standard"; Hub:Applied("vs_anim"); Hub:Render() end } } }
              end
              items[#items + 1] = { t = "choice", key = "vs_color", label = "Colour", options = {
                  { "gold", "Gold" }, { "item", "Item quality" }, { "epic", "Purple" }, { "rare", "Blue" }, { "green", "Green" } } }
              local LVL = { [0] = "Off", "Light", "Medium", "Strong" }
              items[#items + 1] = { t = "step", key = "vs_glow", label = "Screen-edge glow", min = 0, max = 3, step = 1, labels = LVL }
              items[#items + 1] = { t = "step", key = "vs_shake", label = "Shake (popup and effects; WoW can't shake the 3D view)", min = 0, max = 3, step = 1, labels = LVL }
              items[#items + 1] = { t = "step", key = "vs_sparks", label = "Spark burst", min = 0, max = 3, step = 1, labels = LVL }
              for _, e in ipairs({ { "vs_coins", "Coin shower", "Gold coins rain down around the popup." },
                                   { "vs_beam", "Light beam", "A pillar of light rises under the popup." },
                                   { "vs_rays", "Spinning rays", "Rays turn behind the item icon." },
                                   { "vs_ring", "Shockwave ring", "A ring bursts out from the icon." },
                                   { "vs_punch", "Popup slam", "The popup lands with a punch." },
                                   { "vs_flash", "Screen flash", "A quick white flash." },
                                   { "vs_dim", "Darken the screen", "The screen dims for a moment so the drop stands out." } }) do
                  items[#items + 1] = { t = "check", opt = { key = e[1], label = e[2], desc = e[3], default = false } }
              end
              local btns = { { "Preview " .. A.label:lower(), function() DS:PreviewAlert(alert) end, true } }
              if alert ~= "valuable" and DS:StyleKey(alert) ~= "standard" then
                  btns[#btns + 1] = { "Back to standard", function() DS:Pick("standard", alert); Hub:Render() end }
              end
              items[#items + 1] = { t = "actions", buttons = btns }
              for _, r in ipairs(linkRows()) do items[#items + 1] = r end
              return items
          end
          local items = {
              { t = "segtabs", key = "lootSoundsTab", tabs = { { "basic", "Sounds & styles" }, { "advanced", "Advanced: build your own" } } },
          }
          -- 1. which drops count
          items[#items + 1] = { t = "header", text = "Which drops" }
          items[#items + 1] = { t = "text", text = "The loot filter decides which drops get a sound and popup (presets by level, your own rules and items)." }
          items[#items + 1] = { t = "actions", buttons = { { "Open loot filter", function() if ns.LootFilter then ns.LootFilter:Open() end end, true } } }
          items[#items + 1] = { t = "slider", key = "dropBigValueMin", label = "Valuable drop (pets, rare items, any quality): worth at least",
              desc = "Any tradeable drop worth this much on the AH gets your drop style, even a white item. Applies in every loot filter preset.",
              values = { 100000, 200000, 300000, 500000, 1000000, 2000000, 5000000, 10000000 },
              fmt = function(v) return ns:Money(v, true) end }
          items[#items + 1] = { t = "slider", key = "jackpotMin", label = "Tier 1: any BoE epic worth at least",
              desc = "Besides the named best-in-slot world epics, any Bind on Equip epic worth at least this at the Auction House gets the tier 1 celebration.",
              values = { 1000000, 2000000, 3000000, 5000000, 10000000, 20000000 },
              fmt = function(v) return ns:Money(v, true) end }
          -- 2. how each alert looks and sounds
          if DS then
              items[#items + 1] = { t = "header", text = "Alert styles" }
              items[#items + 1] = { t = "text", text = "Each alert can use a style (sound and animation together), its standard look, or one you build." }
              for _, a in ipairs(DS.ALERTS) do
                  local opts = {}
                  if a.key ~= "valuable" then opts[#opts + 1] = { "standard", "Standard", DS.STANDARD_LABEL[a.key] .. "." } end
                  for _, st in ipairs(DS.STYLES) do opts[#opts + 1] = { st.key, st.label, "Like " .. st.from .. "." } end
                  if DS:StyleKey(a.key) == "custom" then opts[#opts + 1] = { "custom", "Custom", "Your own (Advanced tab)." } end
                  items[#items + 1] = { t = "choice", key = a.field, label = a.label, desc = a.desc, options = opts }
              end
              items[#items + 1] = { t = "actions", buttons = {
                  { "Build your own", function() Hub.lootSoundsTab = "advanced"; Hub:Render() end, true },
                  { "Reset to defaults", function()
                      local function go(all) DS:ResetAlerts(all); Hub:Render()
                          ns:Print(all and "All alerts are back to their defaults." or "Tier 1, epic and rare alerts are back to their standard look.") end
                      if ns.LuckMeter and ns.LuckMeter.Confirm then
                          ns.LuckMeter:Confirm("Put the alerts back to their original look?\nTier 1, epic and rare go back to Standard. Everything also puts valuable drops back to Gold Rush. Custom styles are deleted.",
                              { { "Tier 1, epic, rare", function() go(false) end }, { "Everything", function() go(true) end }, { "Cancel" } }, _G.WoWForDummiesHub)
                      else go(false) end
                  end },
              } }
          end
          -- 3. sounds for the other alerts
          items[#items + 1] = { t = "header", text = "Sounds" }
          if LS then
              items[#items + 1] = { t = "text", text = "Sounds for alerts on their Standard look (a style or your own build has its own sound). Picking one plays it." }
              local sopts = {}
              for _, c in ipairs(LS.CHOICES) do sopts[#sopts + 1] = { c.key, c.own and c.own or c.label } end
              for _, tr in ipairs({ { "tier1", "Tier 1 drop" }, { "epic", "Epic drop" }, { "rare", "Rare drop" } }) do
                  items[#items + 1] = { t = "choice", key = LS.FIELD[tr[1]], label = tr[2], options = sopts, default = LS:Selected(tr[1]) }
              end
          end
          items[#items + 1] = { t = "actions", buttons = {
              { "Use your own sounds", function() if ns.Setup then ns.Setup:OpenSoundGuide() end end },
          } }
          -- 4. try it
          items[#items + 1] = { t = "header", text = "Try it" }
          items[#items + 1] = { t = "text", text = "Simulate a drop: the full sound, popup and animation you'd get with your settings." }
          items[#items + 1] = { t = "actions", buttons = {
              { "Rare drop", function() if LS then LS:Simulate("rare") end end },
              { "Epic drop", function() if LS then LS:Simulate("epic") end end },
              { "Valuable drop", function() if LS then LS:Simulate("valuable") end end },
              { "Tier 1 drop", function() if LS then LS:Simulate("tier1") end end },
          } }
          -- 5. on/off switches
          items[#items + 1] = { t = "header", text = "Options" }
          append(items, setupOptions("lootsounds"))
          return items
      end },
    { key = "professions", section = "settings", title = "Professions", icon = "Interface\\Icons\\Trade_BlackSmithing",
      intro = "Recommendations in the profession and trainer windows.",
      build = function()
          local items = setupOptions("professions")
          items[#items + 1] = { t = "slider", key = "minProfit", label = "Minimum profit to suggest",
              desc = "Crafts that would make less than this after material costs are left out of the Profit tab and list.",
              values = { 0, 100, 500, 1000, 2500, 5000, 10000, 20000, 50000, 100000 },
              fmt = function(v) return v == 0 and "Any profit" or ns:Money(v, true) end }
          items[#items + 1] = { t = "header", text = "Recipe vendors" }
          append(items, setupOptions("vendors"))
          return items
      end },
    { key = "auction", section = "settings", title = "Auction House", icon = "Interface\\Icons\\INV_Misc_Coin_02",
      intro = "Extras that need Auctionator's price data. The Disenchant options are saved per character.",
      build = function(searching)
          local status = {}
          if not searching and ns.PriceShare and ns.settings.ahShare ~= false then
              local st = ns.PriceShare:Status()
              local PSx = ns.PriceShare
              local fr = PSx.Fresh_DB and PSx:Fresh_DB() or {}
              table.insert(status, 1, { t = "text", text = PSx:RefreshedText() .. Th:Wrap("dim",
                  "   ·   your last scan: " .. (PSx.Ago(fr.scan) or "not yet") ..
                  "   ·   shared prices: " .. (fr.shared and (PSx.Ago(fr.shared) .. (fr.from and (" from " .. fr.from) or "")) or "none yet") ..
                  "   ·   last pull: " .. (PSx.Ago(fr.pull) or "never")) })
              status[2] = { t = "text", text = ("Price sharing: %d prices from other players  ·  %d addon users heard from today  ·  %d messages sent%s"):format(
                  st.items, st.peers, st.sent, st.queued > 0 and ("  ·  " .. st.queued .. " waiting") or "") }
              -- your group: who has Forgewise, and a button to get their prices
              local inGroup = IsInGroup and IsInGroup()
              local mates = {}
              if inGroup and ns.Peers then
                  local db = ns.Peers:DB()
                  local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
                  local raid = IsInRaid and IsInRaid()
                  for i = 1, raid and n or math.max(0, n - 1) do
                      local ok, name = pcall(UnitName, (raid and "raid" or "party") .. i)
                      if ok and name and not (issecretvalue and issecretvalue(name)) and name ~= UnitName("player") then
                          local e = db[name]
                          mates[#mates + 1] = e and (name .. " " .. Th:Wrap("dim", e.v)) or Th:Wrap("muted", name .. " (no reply yet)")
                      end
                  end
              end
              local partyLine = not inGroup and Th:Wrap("dim", "Group up with someone who runs Forgewise to get their prices.")
                  or (IsInInstance and IsInInstance()) and Th:Wrap("warn", "Addons can't trade prices inside a dungeon. Try again outside.")
                  or ("Your group: " .. (#mates > 0 and table.concat(mates, ", ") or Th:Wrap("dim", "nobody else")))
              local partyRow = { t = "text", text = partyLine }
              local partyBtn = { "Get prices from my party", function()
                  local n, why = ns.PriceShare:PullParty()
                  if n > 0 then
                      local pl0 = ns.PriceShare.pulling or {}
                      local wait = 25 + ((pl0.paced and (pl0.parts or 1) > 1) and ((pl0.parts - 1) * ns.PriceShare.OLD_GAP) or 0)
                      ns:Print("Asked your group for " .. n .. " prices. Answers arrive over the next " ..
                          (wait > 60 and (math.ceil(wait / 60) .. " minutes (someone in your group has an older version, which takes requests one at a time).") or "~20 seconds."))
                      C_Timer.After(wait, function()
                          local pl = ns.PriceShare.pulling
                          local who = {}
                          for name in pairs(pl and pl.from or {}) do who[#who + 1] = name end
                          ns:Print(pl and pl.got > 0 and ("Got " .. pl.got .. " prices from " .. table.concat(who, ", ") .. ".")
                              or "No prices came back. Whoever scanned needs Price sharing turned on and a scan from today or yesterday (versions before 1.0.53: from today, and only items their own recipes use).")
                          Hub:Render()
                      end)
                  elseif why == "nogroup" then ns:Print("You're not in a group.")
                  elseif why == "blocked" then ns:Print("Addons can't trade prices inside a dungeon. Try again outside.")
                  elseif why == "cooldown" then ns:Print("You just asked. Try again in 30 seconds.")
                  elseif why == "current" then ns:Print("Your prices are already from today.")
                  end
                  Hub:Render()
              end, inGroup }
              status[#status + 1] = partyRow
              status[4] = { t = "actions", buttons = {
                  partyBtn,
                  { "Pull prices now", function()
                      local n, why = ns.PriceShare:Pull(true)
                      if n > 0 then
                          ns:Print("Asked your guild/group for " .. n .. " prices. Answers arrive over the next ~15 seconds.")
                          C_Timer.After(20, function()
                              local p = ns.PriceShare.pulling
                              local who = 0
                              for _ in pairs(p and p.from or {}) do who = who + 1 end
                              ns:Print(p and p.got > 0 and ("Got " .. p.got .. " prices from " .. who .. (who == 1 and " player." or " players."))
                                  or "No answers yet: nobody online with the addon has scanned those items today.")
                              Hub:Render()
                          end)
                      elseif why == "cooldown" then ns:Print("You just pulled. Try again in a minute.")
                      elseif why == "alone" then ns:Print("Join a guild or group to trade prices with other addon users.")
                      elseif why == "current" then ns:Print("Your prices are already current.")
                      end
                      Hub:Render()
                  end, not inGroup },
                  { "Share my prices now", function()
                      local n = ns.PriceShare:ShareFresh()
                      ns:Print(n > 0 and ("Sharing " .. n .. " prices from today's scan with your guild/group.") or "Nothing fresh to share: run an Auctionator scan first.")
                      Hub:Render()
                  end },
              } }
              status[5] = { t = "slider", key = "ahPullMinutes", label = "Check for new prices every",
                  desc = "How often to ask your guild/group for prices you're missing. Faster doesn't help: the AH only allows a full scan every 15 minutes.",
                  min = 15, max = 120, step = 15, fmt = function(v) return v .. " min" end }
          end
          return append(append({
              { t = "slider", key = "maxPriceAgeDays", label = "Ignore prices older than", desc = "Auctionator prices last seen longer ago than this aren't used for profit, skill-up costs or values.",
                min = 1, max = 30, step = 1, fmt = function(v) return v .. (v == 1 and " day" or " days") end },
          }, setupOptions("auction")), status)
      end },
    { key = "gear", section = "settings", title = "Gear upgrades", icon = "Interface\\Icons\\INV_Chest_Plate06",
      intro = "Is this item better than what you're wearing? Scored for the specs you pick.",
      build = function()
          return append({
              { t = "actions", buttons = { { "Pick my specs", function() Hub:Hide(); if ns.Setup then ns.Setup:Open("specs") end end, true } } },
              { t = "slider", key = "levelLookahead", label = "Show upgrades for future levels", desc = "Also flag items you can't wear yet, up to this many levels above you.",
                min = 0, max = 10, step = 1, fmt = function(v) return v == 0 and "Off" or ("+" .. v .. (v == 1 and " level" or " levels")) end },
          }, setupOptions("gear"))
      end },
    { key = "luckset", section = "settings", title = "Roll luck", icon = "Interface\\Icons\\INV_Misc_Dice_02",
      intro = "The luck meter, streak popups and Luck MMR.",
      build = function()
          local items = { { t = "header", text = "Meter" } }
          append(items, setupOptions("luck"))
          items[#items + 1] = { t = "check", opt = { key = "compactLuck", label = "Compact meter", desc = "Slimmer rows so more players fit.", default = false } }
          items[#items + 1] = { t = "header", text = "Luck MMR" }
          append(items, setupOptions("mmr"))
          items[#items + 1] = { t = "slider", key = "mmrBoeMin", label = "BoE value that counts for MMR",
              desc = "Only loot rolls that matter move Luck MMR: gear that's an upgrade for one of your specs (at any level), and Bind on Equip items worth at least this at the Auction House (with no AH price, BoE blues and purples count). /random rolls and everyday loot still count toward luck % and stats.",
              values = { 50000, 100000, 200000, 500000, 1000000, 2000000 },
              fmt = function(v) return ns:Money(v, true) end }
          items[#items + 1] = { t = "header", text = "Clear luck and loot" }
          items[#items + 1] = { t = "text", text = "The meter's reset only clears the current session. Clear bigger totals here (asks first)." }
          items[#items + 1] = { t = "actions", buttons = {
              { "Clear this character", function() if ns.LuckMeter then ns.LuckMeter:AskWipe("character", _G.WoWForDummiesHub) end end },
              { "Clear all characters", function() if ns.LuckMeter then ns.LuckMeter:AskWipe("lifetime", _G.WoWForDummiesHub) end end },
          } }
          return items
      end },
    { key = "drops", section = "settings", title = "Lookup drops", icon = "Interface\\Icons\\INV_Misc_Bag_10",
      intro = "The drop window: what your target drops and what a kill is worth.",
      build = function()
          local items = { { t = "header", text = "Window" } }
          append(items, setupOptions("drops"))
          items[#items + 1] = { t = "slider", key = "dropMinChance", label = "Hide drops rarer than", desc = "Regular drops below this chance are left out. Rare and world drops always show in their own sections.",
              values = { 0, 0.01, 0.05, 0.1, 0.25, 0.5, 1, 2, 5 }, fmt = function(v) return v == 0 and "Show all" or (v .. "%") end }
          items[#items + 1] = { t = "check", opt = { key = "compactDrops", label = "Compact window", desc = "Slimmer value boxes and rows.", default = false, parent = "dropLookup" } }
          items[#items + 1] = { t = "header", text = "Extras" }
          return append(items, setupOptions("drops2"))
      end },
    { key = "lootset", section = "settings", title = "Loot & wealth", icon = "Interface\\Icons\\INV_Misc_Coin_01",
      intro = "What the Loot page tracks.",
      build = function()
          return {
              { t = "check", opt = { key = "lifetimeLoot", label = "Track loot", desc = "Record everything you loot: items, coins and which mob it came from." } },
              { t = "check", opt = { key = "lootTracker", label = "Session loot window", desc = "A small window showing the gold, AH value and vendor value you've looted this session. Drag to move, right-click to reset. Also /fw tracker.",
                  get = function() return ns.LootTracker and ns.LootTracker:Enabled() end,
                  set = function(v) if ns.LootTracker then ns.LootTracker:SetShown(v) end end } },
              { t = "check", opt = { key = "greensAtVendor", label = "Green gear at vendor price", desc = "Count green (uncommon) weapons and armor at vendor price in AH value: the session window, loot meter, drop values and wealth. Their AH prices swing a lot and most get vendored. Green trade goods keep their AH price.",
                  get = function() return ns.settings.greensAtVendor ~= false end,
                  set = function(v) ns.settings.greensAtVendor = v and true or false; ns.priceVersion = (ns.priceVersion or 0) + 1; if ns.LootTracker then ns.LootTracker:Update() end end } },
              { t = "check", opt = { key = "ahOutlierGuard", label = "Ignore one-off AH price spikes", desc = "When Auctionator's latest price is far above the item's usual price over the past two weeks (for example 3 listings at 11g for something that sells for 30s), use the usual price instead.",
                  get = function() return ns.settings.ahOutlierGuard ~= false end,
                  set = function(v) ns.settings.ahOutlierGuard = v and true or false; ns:ResetPriceCache(); if ns.LootTracker then ns.LootTracker:Update() end end } },
              { t = "check", opt = { key = "bisGlow", label = "Glow BiS drops", desc = "Drops on a BiS list for the spec you're in glow on the loot window and roll frames when they beat what you wear: orange BiS, purple top 5, blue top 10. Needs the AtlasLoot Forever BiS ToolTip addon for the lists." } },
              { t = "check", opt = { key = "bisGlowOffspec", label = "Off-spec BiS too", parent = "bisGlow", desc = "Your other picked specs (/fw specs) glow pink (BiS), teal (top 5) or silver (top 10) with an OS tag." } },
              { t = "check", opt = { key = "ahTracker", label = "Track my auctions", desc = "Keeps a list of what you've listed on the auction house and what sold, and estimates the gold on its way to your mailbox (Auctions page and Dashboard)." } },
              { t = "check", opt = { key = "lootTrackerQuests", label = "Count quest rewards", desc = "Add quest gold and quest reward items to the session's AH and vendor value. Hover the window to see loot and quests apart." } },
              { t = "check", opt = { key = "lifeGreys", label = "Drop window: list grey items", desc = "In the drop window's Lifetime tab, list each grey item on its own row. The Loot page always groups them.", default = false, parent = "lifetimeLoot" } },
              { t = "check", opt = { key = "wealth", label = "Track wealth", desc = "Remember each character's gold, bags and bank." } },
          }
      end },
    { key = "map", section = "settings", title = "World map", icon = "Interface\\Icons\\Ability_Mount_Gryphon_01",
      intro = "Help finding flight paths.",
      build = function() return setupOptions("map") end },
    { key = "integrations", section = "settings", title = "Integrations", icon = "Interface\\Icons\\INV_Misc_Gear_01",
      intro = "Other addons Forgewise works with, and who handles features that overlap.",
      build = function()
          local I = ns.Integrations
          local items = { { t = "header", text = "Detected" } }
          for _, a in ipairs(I and I.ADDONS or {}) do items[#items + 1] = { t = "addon", a = a } end
          items[#items + 1] = { t = "header", text = "Polestar overlap" }
          if not (I and I:Has("polestar")) then
              items[#items + 1] = { t = "text", text = Th:Wrap("dim", "Polestar isn't loaded, so Forgewise handles everything. These choices apply when it is.") }
          end
          items[#items + 1] = { t = "check", opt = { key = "psHideTracker", label = "Hide the game's quest tracker",
              desc = "While Polestar is loaded, hide Blizzard's quest tracker on the right of the screen, since Polestar shows your quests and steps. Turn off to get it back. Does nothing without Polestar." } }
          for _, c in ipairs(I and I.CHOICES or {}) do
              items[#items + 1] = { t = "choice", key = c.key, label = c.label, options = c.options, dimmed = not I:Has(c.needs) }
          end
          -- other players running this addon
          local Pe = ns.Peers
          items[#items + 1] = { t = "header", text = "Other Forgewise users" }
          items[#items + 1] = { t = "check", opt = { key = "versionCheck", label = "Say hello to other users",
              desc = "Tell guild and group members with the addon which version you run, and see theirs. A few bytes at login and when you join a group." } }
          items[#items + 1] = { t = "check", opt = { key = "friendsShare", label = "Include friends", parent = "versionCheck",
              desc = "Also say hello to, and trade prices with, friends on your friends list who have the addon (hidden whispers, max 20 friends)." } }
          if Pe and ns.settings.versionCheck ~= false then
              local s = Pe:Summary()
              local line = s.total == 0 and Th:Wrap("dim", "Nobody seen yet. Press Check now while in a guild or group.")
                  or (Th:Wrap("value", s.total) .. (s.total == 1 and " player" or " players") .. " seen in the last 30 days, " ..
                      Th:Wrap("value", s.recent) .. " in the last hour.  You: " .. Th:Wrap("value", ns.version) ..
                      (s.newer > 0 and ("  " .. Th:Wrap("good", "Newer version out: " .. s.newest)) or ("  " .. Th:Wrap("dim", "You're on the newest version seen."))))
              items[#items + 1] = { t = "text", text = line }
              items[#items + 1] = { t = "actions", buttons = { { "Check now", function()
                  local ok, why = Pe:Check(true)
                  if ok then ns:Print("Asked your guild/group who has Forgewise. Answers arrive over the next ~10 seconds.")
                  elseif why == "cooldown" then ns:Print("You just checked. Try again in a minute.")
                  elseif why == "alone" then ns:Print("Join a guild or group to see other users.")
                  elseif why == "blocked" then ns:Print("Can't send addon messages right now (instance or chat lockdown).") end
                  Hub:Render()
              end, true } } }
              for _, e in ipairs(Pe:List()) do
                  local c = Pe:Compare(e.v, ns.version)
                  local v = c > 0 and Th:Wrap("good", e.v) or c < 0 and Th:Wrap("bad", e.v) or Th:Wrap("value", e.v)
                  items[#items + 1] = { t = "text", text = Th:Wrap("value", e.name) .. "   " .. v .. "   " ..
                      Th:Wrap("dim", (e.chat or ""):lower() .. ", " .. ago(e.seen)) }
              end
          end
          return items
      end },
}
Hub.PAGES = PAGES

-- Luck players: your group (tab "group") or everyone recorded, with MMR and luck.
-- Sorted by MMR, highest first (Hub.luckAsc flips it); filtered by Hub.luckQuery.
function Hub:LuckPlayers(groupOnly)
    local R, MMR = ns.Rolls, ns.MMR
    if not R then return {} end
    local out, seen = {}, {}
    local q = (Hub.luckQuery or ""):lower()
    local function add(name, class, unit)
        if not name or seen[name] then return end
        if q ~= "" and not name:lower():find(q, 1, true) then return end
        seen[name] = true
        local life = R:Scope("lifetime")[name]
        local sess = R:Scope("dungeon")[name]
        local v, src = nil, nil
        if MMR then v, src = MMR:Get(name) end
        local ls = life and R:Summary(life)
        local ss = sess and R:Summary(sess)
        out[#out + 1] = { name = name, class = class or (life and life.class), mmr = v, src = src, unit = unit,
            luck = ls and ls.overallP, n = ls and ls.n or 0, sessLuck = ss and ss.overallP, sessN = ss and ss.n or 0,
            me = name == UnitName("player") }
        if unit and MMR and not v and unit ~= "player" and MMR.Request then pcall(MMR.Request, MMR, ns.Open(GetUnitName and GetUnitName(unit, true)) or name) end
    end
    if groupOnly then
        local set = R:GroupNames()
        if not set then
            if q == "" or (UnitName("player") or ""):lower():find(q, 1, true) then add(UnitName("player"), select(2, UnitClass("player")), "player") end
        else
            for unit, name in pairs(set.units) do add((name or ""):gsub("%-.*$", ""), UnitClass and select(2, UnitClass(unit)), unit) end
        end
    else
        for name, st in pairs(R:Scope("lifetime")) do add(name, st.class) end
        add(UnitName("player"), select(2, UnitClass("player")), "player")
    end
    local asc = Hub.luckAsc
    table.sort(out, function(a, b)
        local x, y = a.mmr or -1, b.mmr or -1
        if (x < 0) ~= (y < 0) then return x >= 0 end -- unrated last either way
        if x ~= y then if asc then return x < y end return x > y end
        return a.name < b.name
    end)
    return out
end

local function pageByKey(key)
    for _, p in ipairs(PAGES) do if p.key == key then return p end end
end

---------------------------------------------------------------------------
-- Widget pools (rows are recycled between pages)
---------------------------------------------------------------------------
local pools = {}
local active = {}
local function acquire(kind, make)
    pools[kind] = pools[kind] or {}
    local w = table.remove(pools[kind])
    if not w then w = make(); w.poolKind = kind end
    w:Show()
    active[#active + 1] = w
    return w
end
local function releaseAll()
    for _, w in ipairs(active) do
        w:Hide(); w:ClearAllPoints()
        table.insert(pools[w.poolKind], w)
    end
    wipe(active)
end

local function estimateHeight(fs, text, width, size)
    local h = fs.GetStringHeight and fs:GetStringHeight()
    if type(h) == "number" and h > 0 then return h end
    -- fallback before the font is measured: ~0.5em per character
    local perLine = math.max(10, math.floor(width / ((size or 11) * 0.5)))
    local plain = ns:StripCodes(text or "")
    return math.max(1, math.ceil(#plain / perLine)) * ((size or 11) + 3)
end

---------------------------------------------------------------------------
-- Row builders: each returns the row and its height
---------------------------------------------------------------------------
local B = {}

function B.header(parent, it)
    local w = acquire("header", function()
        local f = CreateFrame("Frame", nil, parent)
        f.t = Th:Text(f, 11, "accent"); f.t:SetPoint("BOTTOMLEFT", 0, 4)
        f.rule = Th:Rule(f, 0.25); f.rule:SetPoint("BOTTOMLEFT", 0, 0); f.rule:SetPoint("BOTTOMRIGHT", 0, 0)
        return f
    end)
    w:SetParent(parent)
    w.t:SetText((it.text or ""):upper())
    return w, 30
end

function B.text(parent, it)
    local w = acquire("text", function()
        local f = CreateFrame("Frame", nil, parent)
        f.t = Th:Text(f, 11, "dim"); f.t:SetPoint("TOPLEFT", 0, 0); f.t:SetJustifyV("TOP")
        f.t:SetWidth(CONTENT_W - 8); f.t:SetWordWrap(true)
        return f
    end)
    w:SetParent(parent)
    Th:Style(w.t, 11, it.role or "dim")
    w.t:SetText(it.text or "")
    local h = estimateHeight(w.t, it.text, CONTENT_W - 8, 11)
    return w, h + 10
end

function B.check(parent, it)
    local o = it.opt
    local w = acquire("check", function()
        local f = CreateFrame("Button", nil, parent)
        f.hl = Th:Hover(f)
        f.box = Th:Check(f); f.box:SetPoint("TOPLEFT", 4, -6)
        f.label = Th:Text(f, 12, "text"); f.label:SetPoint("TOPLEFT", 30, -6)
        f.tag = Th:Text(f, 10, "muted", "RIGHT"); f.tag:SetPoint("TOPRIGHT", -6, -7)
        -- "Example": opens this option's example beside the window
        f.ex = CreateFrame("Button", nil, f); f.ex:SetSize(60, 16); f.ex:SetPoint("TOPRIGHT", -6, -5)
        f.ex.t = Th:Text(f.ex, 10, "accent", "RIGHT"); f.ex.t:SetAllPoints(); f.ex.t:SetText("Example >")
        f.ex:SetScript("OnEnter", function(self) self.t:SetTextColor(Th:Color("accentHi")) end)
        f.ex:SetScript("OnLeave", function(self) self.t:SetTextColor(Th:Color("accent")) end)
        f.ex:SetScript("OnClick", function(self)
            local opt = self:GetParent().opt
            if ns.Setup and opt then ns.Setup:ShowExample(opt.key, opt.label, opt.desc, _G.WoWForDummiesHub) end
        end)
        f.desc = Th:Text(f, 10, "dim"); f.desc:SetPoint("TOPLEFT", 30, -23); f.desc:SetJustifyV("TOP")
        f.desc:SetWidth(CONTENT_W - 44); f.desc:SetWordWrap(true)
        f:SetScript("OnClick", function(self)
            if self.disabled then return end
            local opt = self.opt
            local on = not self.getter()
            self.setter(on)
            if self.theme then Th:Refresh() end
            Hub:Applied(opt.key)
            Hub:Render() -- children may enable/disable
        end)
        return f
    end)
    w:SetParent(parent)
    w.opt, w.theme = o, it.theme
    -- hub-only options default to their own default when unset
    if o.get then   -- computed option
        w.getter, w.setter = o.get, function(on) o.set(on); ns.settingsVersion = (ns.settingsVersion or 0) + 1 end
    elseif o.default == false then
        w.getter = function() return ns.settings[o.key] == true end
        w.setter = function(on) ns.settings[o.key] = on; ns.settingsVersion = (ns.settingsVersion or 0) + 1 end
    else
        w.getter = function() return getOpt(o) end
        w.setter = function(on) setOpt(o, on) end
    end
    local enabled = parentsOn(o)
    w.disabled = not enabled
    w.box:Set(w.getter(), enabled)
    w.label:SetText(o.label or o.key)
    w.label:SetTextColor(Th:Color(enabled and "text" or "muted"))
    w.tag:SetText(it.tag or (o.perChar and "this character" or ""))
    local hasEx = ns.Setup and ns.Setup.HasExample and ns.Setup:HasExample(o.key)
    w.ex:SetShown(hasEx and true or false)
    w.tag:ClearAllPoints(); w.tag:SetPoint("TOPRIGHT", hasEx and -72 or -6, -7)
    w.desc:SetText(o.desc or "")
    local h = 26 + ((o.desc and o.desc ~= "") and estimateHeight(w.desc, o.desc, CONTENT_W - 44, 10) + 4 or 0)
    return w, math.max(30, h + 4)
end

-- Segmented choice: label on top, one button per option underneath
function B.choice(parent, it)
    local w = acquire("choice", function()
        local f = CreateFrame("Frame", nil, parent)
        f.label = Th:Text(f, 12, "text"); f.label:SetPoint("TOPLEFT", 4, -4)
        f.desc = Th:Text(f, 10, "dim"); f.desc:SetJustifyV("TOP"); f.desc:SetWidth(CONTENT_W - 12); f.desc:SetWordWrap(true)
        f.buttons = {}
        return f
    end)
    w:SetParent(parent)
    w.label:SetText(it.label or it.key)
    w.label:SetTextColor(Th:Color(it.dimmed and "muted" or "text"))
    local cur = ns.settings[it.key]
    if cur == nil and ns.defaults then cur = ns.defaults[it.key] end
    if cur == nil then cur = it.default end
    local x, row = 4, 0
    local curDesc
    for i, opt in ipairs(it.options) do
        local b = w.buttons[i]
        if not b then
            b = Th:Button(w, "", 100, "button", 22)
            w.buttons[i] = b
        end
        b.t:SetText(opt[2])
        local bw = math.max(70, #opt[2] * 7 + 20)
        b:SetWidth(bw)
        if x > 4 and x + bw > CONTENT_W - 8 then x = 4; row = row + 1 end   -- wrap long option lists
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -24 - row * 26)
        x = x + bw + 4
        local on = cur == opt[1]
        b:SetKind(on and "primary" or "button")
        if on then curDesc = opt[3] end
        b.tip = opt[3]
        b:SetScript("OnClick", function()
            ns.settings[it.key] = opt[1]; ns.settingsVersion = (ns.settingsVersion or 0) + 1
            if it.theme then Th:Refresh() end
            Hub:Applied(it.key)
            Hub:Render()
        end)
        b:Show()
    end
    for i = #it.options + 1, #w.buttons do w.buttons[i]:Hide() end
    local h = 50 + row * 26
    w.desc:ClearAllPoints(); w.desc:SetPoint("TOPLEFT", 4, -h)
    if curDesc then
        w.desc:SetText(curDesc)
        h = h + estimateHeight(w.desc, curDesc, CONTENT_W - 12, 10) + 6
    else
        w.desc:SetText("")
    end
    return w, h + 4
end

-- Stepper: label, value, - and + buttons
function B.step(parent, it)
    local w = acquire("step", function()
        local f = CreateFrame("Frame", nil, parent)
        f.label = Th:Text(f, 12, "text"); f.label:SetPoint("LEFT", 4, 0)
        f.plus = Th:Button(f, "+", 26, "button", 22); f.plus:SetPoint("RIGHT", -4, 0)
        f.value = Th:Text(f, 12, "accentHi", "CENTER"); f.value:SetPoint("RIGHT", f.plus, "LEFT", -4, 0); f.value:SetWidth(52)
        f.minus = Th:Button(f, "-", 26, "button", 22); f.minus:SetPoint("RIGHT", f.value, "LEFT", -4, 0)
        return f
    end)
    w:SetParent(parent)
    w.label:SetText(it.label)
    local function cur()
        local v = ns.settings[it.key]
        if v == nil and ns.defaults then v = ns.defaults[it.key] end
        return v or 1
    end
    local function show()
        local v = cur()
        w.value:SetText((it.labels and it.labels[v]) or (it.pct and (math.floor(v * 100 + 0.5) .. "%")) or tostring(v))
    end
    local function nudge(d)
        local v = cur() + d * it.step
        v = math.max(it.min, math.min(it.max, math.floor(v / it.step + 0.5) * it.step))
        ns.settings[it.key] = v; ns.settingsVersion = (ns.settingsVersion or 0) + 1
        if it.theme then Th:Refresh() end
        Hub:Applied(it.key)
        show()
    end
    w.minus:SetScript("OnClick", function() nudge(-1) end)
    w.plus:SetScript("OnClick", function() nudge(1) end)
    show()
    return w, 30
end

-- Slider: label + value on top, [-] track [+] underneath.
--   it = { key, label, desc?, min, max, step, pct?, fmt?, values? (list of allowed values), theme?, onRelease? }
-- onRelease: apply only when the drag ends (scale would otherwise resize the window under the cursor).
local SL_W = CONTENT_W - 4 - 12 - 2 * 26 - 12   -- recalculated when the window is resized
function B.slider(parent, it)
    local w = acquire("slider", function()
        local f = CreateFrame("Frame", nil, parent)
        f.label = Th:Text(f, 12, "text"); f.label:SetPoint("TOPLEFT", 4, -4)
        f.value = Th:Text(f, 12, "accentHi", "RIGHT"); f.value:SetPoint("TOPRIGHT", -6, -4)
        f.desc = Th:Text(f, 10, "dim"); f.desc:SetPoint("TOPLEFT", 4, -20); f.desc:SetWidth(CONTENT_W - 16); f.desc:SetWordWrap(false)
        f.minus = Th:Button(f, "-", 26, "button", 20)
        f.plus = Th:Button(f, "+", 26, "button", 20)
        f.s = CreateFrame("Slider", nil, f)
        f.s:SetOrientation("HORIZONTAL")
        f.s:SetSize(SL_W, 16)
        f.s:EnableMouse(true)
        f.s:SetHitRectInsets(0, 0, -6, -6)
        f.track = f.s:CreateTexture(nil, "BACKGROUND"); f.track:SetHeight(4)
        f.track:SetPoint("LEFT", 0, 0); f.track:SetPoint("RIGHT", 0, 0)
        f.fill = f.s:CreateTexture(nil, "ARTWORK"); f.fill:SetHeight(4); f.fill:SetPoint("LEFT", 0, 0)
        f.thumb = f.s:CreateTexture(nil, "OVERLAY"); f.thumb:SetSize(10, 16)
        f.thumb:SetTexture("Interface\\Buttons\\WHITE8x8")
        f.s:SetThumbTexture(f.thumb)
        f.tickL = Th:Text(f, 9, "muted", "LEFT"); f.tickR = Th:Text(f, 9, "muted", "RIGHT")
        return f
    end)
    w:SetParent(parent)
    local values = it.values
    local function cur()
        local v = ns.settings[it.key]
        if v == nil and ns.defaults then v = ns.defaults[it.key] end
        return v or it.min or (values and values[1]) or 0
    end
    local function fmt(v)
        if it.fmt then return it.fmt(v) end
        if it.pct then return math.floor(v * 100 + 0.5) .. "%" end
        return tostring(v)
    end
    -- slider position <-> setting value (lists use their index)
    local smin, smax, sstep
    if values then smin, smax, sstep = 1, #values, 1 else smin, smax, sstep = it.min, it.max, it.step end
    local function toPos(v)
        if not values then return v end
        local best, bd = 1, math.huge
        for i, x in ipairs(values) do if math.abs(x - v) < bd then best, bd = i, math.abs(x - v) end end
        return best
    end
    local function fromPos(pos)
        if values then return values[math.max(1, math.min(#values, math.floor(pos + 0.5)))] end
        local v = math.floor((pos - smin) / sstep + 0.5) * sstep + smin
        v = math.max(smin, math.min(smax, tonumber(("%.4f"):format(v))))
        if v == math.floor(v) then v = math.floor(v) end -- whole numbers stay whole
        return v
    end
    local hasDesc = it.desc and it.desc ~= ""
    local top = hasDesc and -38 or -24
    w.minus:ClearAllPoints(); w.minus:SetPoint("TOPLEFT", 4, top)
    w.s:ClearAllPoints(); w.s:SetPoint("LEFT", w.minus, "RIGHT", 6, 0)
    w.plus:ClearAllPoints(); w.plus:SetPoint("LEFT", w.s, "RIGHT", 6, 0)
    w.tickL:ClearAllPoints(); w.tickL:SetPoint("TOPLEFT", w.s, "BOTTOMLEFT", 0, -2)
    w.tickR:ClearAllPoints(); w.tickR:SetPoint("TOPRIGHT", w.s, "BOTTOMRIGHT", 0, -2)
    w.label:SetText(it.label)
    w.desc:SetText(hasDesc and it.desc or "")
    w.tickL:SetText(fmt(values and values[1] or smin)); w.tickR:SetText(fmt(values and values[#values] or smax))
    local bc = Th.C.border
    w.track:SetColorTexture(bc[1], bc[2], bc[3], 1)
    w.fill:SetColorTexture(A[1], A[2], A[3], 0.8)
    w.thumb:SetVertexColor(A[1], A[2], A[3], 1)
    local function paint(v)
        w.value:SetText(fmt(v))
        local frac = (toPos(v) - smin) / math.max(1e-9, smax - smin)
        w.fill:SetWidth(math.max(1, SL_W * math.max(0, math.min(1, frac))))
    end
    local function apply(v, final)
        if ns.settings[it.key] == v and not final then return end
        ns.settings[it.key] = v
        if it.theme and (final or not it.onRelease) then Th:Refresh() end
        if final or not it.onRelease then Hub:Applied(it.key) end
    end
    w.s:SetScript("OnValueChanged", nil)
    w.s:SetMinMaxValues(smin, smax)
    w.s:SetValueStep(sstep)
    if w.s.SetObeyStepOnDrag then w.s:SetObeyStepOnDrag(true) end
    w.s:SetValue(toPos(cur()))
    paint(cur())
    w.s:SetScript("OnValueChanged", function(_, pos, user)
        if user == false then return end
        local v = fromPos(pos)
        paint(v)
        if it.onRelease then w.pending = v else apply(v) end
    end)
    w.s:SetScript("OnMouseDown", function() Hub.dragging = true end)
    w.s:SetScript("OnMouseUp", function()
        Hub.dragging = false
        if w.pending ~= nil then local v = w.pending; w.pending = nil; apply(v, true) end
    end)
    local function nudge(d)
        local v
        if values then v = values[math.max(1, math.min(#values, toPos(cur()) + d))]
        else v = fromPos(cur() + d * sstep) end
        w.s:SetValue(toPos(v))
        paint(v)
        apply(v, true)
    end
    w.minus:SetScript("OnClick", function() nudge(-1) end)
    w.plus:SetScript("OnClick", function() nudge(1) end)
    return w, (hasDesc and 72 or 58)
end

function B.actions(parent, it)
    local w = acquire("actions", function()
        local f = CreateFrame("Frame", nil, parent)
        f.buttons = {}
        return f
    end)
    w:SetParent(parent)
    local x, row = 0, 0
    for i, def in ipairs(it.buttons) do
        local b = w.buttons[i]
        if not b then b = Th:Button(w, "", 150, "button", 26); w.buttons[i] = b end
        b.t:SetText(def[1])
        local bw = math.max(120, #def[1] * 7 + 24)
        b:SetWidth(bw)
        b:SetKind(def[3] and "primary" or "button")
        if x > 0 and x + bw > CONTENT_W - 8 then x = 0; row = row + 1 end   -- wrap instead of running off the edge
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -row * 32)
        b:SetScript("OnClick", function() def[2]() end)
        b:Show()
        x = x + bw + 6
    end
    for i = #it.buttons + 1, #w.buttons do w.buttons[i]:Hide() end
    return w, 34 + row * 32
end

-- Detected addon: status dot, name, what it's for
function B.addon(parent, it)
    local w = acquire("addon", function()
        local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        Th:Paint(f, "panel")
        f.dot = f:CreateTexture(nil, "ARTWORK"); f.dot:SetSize(8, 8); f.dot:SetPoint("TOPLEFT", 10, -12)
        f.dot:SetTexture("Interface\\Buttons\\WHITE8x8")
        f.name = Th:Text(f, 12, "text"); f.name:SetPoint("TOPLEFT", 26, -8)
        f.state = Th:Text(f, 10, "dim", "RIGHT"); f.state:SetPoint("TOPRIGHT", -10, -9)
        f.what = Th:Text(f, 10, "dim"); f.what:SetPoint("TOPLEFT", 26, -25); f.what:SetWidth(CONTENT_W - 50)
        f.what:SetJustifyV("TOP"); f.what:SetWordWrap(true)
        return f
    end)
    w:SetParent(parent)
    local on = ns.Integrations and ns.Integrations.IsLoaded(it.a.addon)
    w.dot:SetVertexColor(Th:Color(on and "good" or "muted"))
    w.name:SetText(it.a.name)
    w.state:SetText(on and Th:Wrap("good", "Loaded") or Th:Wrap("muted", "Not installed"))
    w.what:SetText(it.a.what)
    w:SetWidth(CONTENT_W - 4)
    local h = 30 + estimateHeight(w.what, it.a.what, CONTENT_W - 50, 10)
    return w, h + 8
end

local function classColor(cls)
    local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if c then return c.r, c.g, c.b end
    return Th:Color("text")
end

-- Generic stat cards: it.cards = { { label, value, tooltip }, ... } (up to 4)
function B.stats(parent, it)
    local w = acquire("stats", function()
        local f = CreateFrame("Frame", nil, parent)
        f.cards = {}
        local cw = (CONTENT_W - 4 - 30) / 4
        for i = 1, 4 do
            local c = CreateFrame("Frame", nil, f, "BackdropTemplate")
            Th:Paint(c, "panel")
            c:SetSize(cw, 58); c:SetPoint("TOPLEFT", (i - 1) * (cw + 10), 0)
            c.label = Th:Text(c, 10, "muted"); c.label:SetPoint("TOPLEFT", 10, -9)
            c.big = Th:Text(c, 16, i == 1 and "accentHi" or "text"); c.big:SetPoint("TOPLEFT", 10, -26)
            c:EnableMouse(true)
            c:SetScript("OnLeave", function() GameTooltip:Hide() end)
            f.cards[i] = c
        end
        return f
    end)
    w:SetParent(parent)
    for i, c in ipairs(w.cards) do
        local d = it.cards[i]
        if d then
            c.label:SetText(d[1]); c.big:SetText(d[2])
            c:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(d[1]); GameTooltip:AddLine(d[3] or "", 1, 1, 1, true); GameTooltip:Show()
            end)
            c:Show()
        else c:Hide() end
    end
    return w, 66
end

-- Dashboard: one clickable card per tracked feature
local function dashData()
    return Hub:DashData()
end
function Hub:DashData()
    local cards = {}
    -- Loot
    local LL, D = ns.LootLog, ns.Drops
    if LL and ns.settings.lifetimeLoot ~= false then
        local ahT, venT = LL:Totals(LL:Data("char"))
        local se = D and D:Session()
        local sAH = se and LL:Totals({ copper = se.copper, items = se.items }) or 0
        local secs = se and math.max(60, time() - (se.start or time())) or 3600
        cards[#cards + 1] = { page = "loot", tab = { "lootTab", "loot" }, icon = "Interface\\Icons\\INV_Misc_Bag_10", label = "LOOT (AH VALUE)",
            big = gold(ahT), l1 = "Vendor value: " .. gold(venT), l2 = "This session: " .. gold(sAH) .. "  (" .. gold(sAH / secs * 3600) .. "/h)" }
    end
    -- Wealth
    if ns.Wealth and ns.settings.wealth ~= false then
        local ok, ch, ac = pcall(function() return ns.Wealth:Summary(), ns.Wealth:Account() end)
        if ok then
            local d = ns.Wealth:SessionChange()
            cards[#cards + 1] = { page = "loot", tab = { "lootTab", "wealth" }, icon = "Interface\\Icons\\INV_Misc_Coin_01", label = "WEALTH",
                big = gold(ch.total), l1 = "Account: " .. gold(ac.total),
                l2 = "Gold this session: " .. (d == 0 and "--" or (d > 0 and Th:Wrap("good", "+" .. gold(d)) or Th:Wrap("bad", "-" .. gold(-d)))) }
        end
    end
    -- Auctions
    local AU = ns.Auctions
    if AU and ns.settings.ahTracker ~= false then
        local s = AU:Summary()
        local l2
        if s.sold > 0 then l2 = Th:Wrap("good", gold(s.incoming)) .. " arriving" .. (s.nextAt and (" in " .. AU.Until(s.nextAt)) or "")
        elseif s.mail > 0 then l2 = Th:Wrap("good", gold(s.mailGold)) .. " waiting in your mailbox"
        else l2 = "Sold in the last day: " .. s.soldDay end
        cards[#cards + 1] = { page = "auctions", icon = "Interface\\Icons\\INV_Letter_15", label = "AUCTIONS",
            big = s.active .. " listed", l1 = s.active > 0 and ("Worth " .. gold(s.activeValue)) or "Visit the auction house to load your listings",
            l2 = l2 }
    end
    -- Luck
    if ns.Rolls and ns.settings.rolls ~= false then
        local me = UnitName("player")
        local v = ns.MMR and ns.MMR:Get(me)
        local st = ns.Rolls:Scope("dungeon")[me]
        local sm = st and ns.Rolls:Summary(st)
        local tier = v and ns.MMR:Tier(v)
        local grp = ns.Rolls:GroupNames()
        local n = 0
        if grp then for _ in pairs(grp.units) do n = n + 1 end end
        cards[#cards + 1] = { page = "luck", tab = { "luckTab", "overview" }, icon = "Interface\\Icons\\INV_Misc_Dice_02", label = "LUCK MMR",
            big = v and (v .. "  " .. Th:Wrap("dim", tier)) or "--",
            l1 = "This session: " .. ((sm and sm.overallP) and (math.floor(sm.overallP * 100 + 0.5) .. "% (" .. ns.Rolls:Label(sm.overallP) .. ")") or "not enough rolls"),
            l2 = grp and ("Party/raid: " .. n .. " players") or "Not in a group" }
    end
    -- Professions
    local profs = {}
    for name, prof in pairs(ns.char and ns.char.professions or {}) do
        if type(prof) == "table" and prof.skill then profs[#profs + 1] = ("%s %d/%d"):format(name, prof.skill or 0, prof.maxSkill or 0) end
    end
    table.sort(profs)
    cards[#cards + 1] = { page = "profs", icon = "Interface\\Icons\\Trade_BlackSmithing", label = "PROFESSIONS",
        big = #profs > 0 and tostring(#profs) or "--", l1 = (profs[1] and (profs[1] .. (profs[2] and (", " .. profs[2]) or ""))) or "Open a profession once",
        l2 = ns.PriceShare and (ns.PriceShare:RefreshedText(true):gsub("prices ", "Prices ", 1)) or "" }
    -- Gear
    local specs = {}
    if ns.Gear and ns.Gear.SPECS then
        for name, on in pairs(ns.char and type(ns.char.specs) == "table" and ns.char.specs or {}) do if on then specs[#specs + 1] = name end end
    end
    table.sort(specs)
    cards[#cards + 1] = { page = "gearinfo", icon = "Interface\\Icons\\INV_Chest_Plate06", label = "GEAR",
        big = #specs > 0 and tostring(#specs) .. (#specs == 1 and " spec" or " specs") or "All roles", l1 = table.concat(specs, ", "), l2 = "Stat priorities per spec" }
    return cards
end

function B.dash(parent)
    local cards = dashData()
    local w = acquire("dash", function()
        local f = CreateFrame("Frame", nil, parent)
        f.cards = {}
        return f
    end)
    w:SetParent(parent)
    local cw, ch = (CONTENT_W - 4 - 20) / 3, 96
    for i, d in ipairs(cards) do
        local c = w.cards[i]
        if not c then
            c = CreateFrame("Button", nil, w, "BackdropTemplate")
            Th:Paint(c, "panel")
            c:SetSize(cw, ch)
            c.hl = Th:Hover(c)
            c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(20, 20); c.icon:SetPoint("TOPRIGHT", -10, -8)
            c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            c.label = Th:Text(c, 10, "muted"); c.label:SetPoint("TOPLEFT", 12, -10)
            c.big = Th:Text(c, 17, "accentHi"); c.big:SetPoint("TOPLEFT", 12, -28); c.big:SetWidth(cw - 20); c.big:SetWordWrap(false)
            c.l1 = Th:Text(c, 10, "dim"); c.l1:SetPoint("TOPLEFT", 12, -54); c.l1:SetWidth(cw - 20); c.l1:SetWordWrap(false)
            c.l2 = Th:Text(c, 10, "dim"); c.l2:SetPoint("TOPLEFT", 12, -70); c.l2:SetWidth(cw - 20); c.l2:SetWordWrap(false)
            c:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(Th:Color("accent")) end)
            c:SetScript("OnLeave", function(self) Th:Paint(self, "panel") end)
            w.cards[i] = c
        end
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        c:ClearAllPoints(); c:SetPoint("TOPLEFT", col * (cw + 10), -row * (ch + 10))
        c.icon:SetTexture(d.icon); c.label:SetText(d.label); c.big:SetText(d.big or "")
        c.l1:SetText(d.l1 or ""); c.l2:SetText(d.l2 or "")
        c.page = d.page
        c:SetScript("OnClick", function()
            if d.tab then Hub[d.tab[1]] = d.tab[2] end
            Hub:Open(d.page)
        end)
        c:Show()
    end
    for i = #cards + 1, #w.cards do w.cards[i]:Hide() end
    local rows = math.ceil(#cards / 3)
    return w, rows * (ch + 10)
end

-- One profession: skill bar, cheapest next skill-ups, most profitable crafts
function B.profpanel(parent, it)
    local w = acquire("profpanel", function()
        local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        Th:Paint(f, "panel")
        f.title = Th:Text(f, 13, "text"); f.title:SetPoint("TOPLEFT", 12, -10)
        f.skill = Th:Text(f, 11, "dim", "RIGHT"); f.skill:SetPoint("TOPRIGHT", -12, -11)
        f.track = f:CreateTexture(nil, "ARTWORK"); f.track:SetPoint("TOPLEFT", 12, -30); f.track:SetPoint("TOPRIGHT", -12, -30); f.track:SetHeight(4)
        f.fill = f:CreateTexture(nil, "OVERLAY"); f.fill:SetPoint("TOPLEFT", f.track, "TOPLEFT"); f.fill:SetHeight(4)
        local half = (CONTENT_W - 4 - 36) / 2
        f.h1 = Th:Text(f, 10, "muted"); f.h1:SetPoint("TOPLEFT", 12, -42); f.h1:SetText("CHEAPEST SKILL-UPS (per point)")
        f.h2 = Th:Text(f, 10, "muted"); f.h2:SetPoint("TOPLEFT", 24 + half, -42); f.h2:SetText("MOST PROFITABLE")
        f.a, f.b = {}, {}
        for i = 1, 3 do
            local an = Th:Text(f, 11, "text"); an:SetPoint("TOPLEFT", 12, -42 - i * 17); an:SetWidth(half - 70); an:SetWordWrap(false)
            local av = Th:Text(f, 11, "accentHi", "RIGHT"); av:SetPoint("TOPRIGHT", f, "TOPLEFT", 12 + half, -42 - i * 17)
            local bn = Th:Text(f, 11, "text"); bn:SetPoint("TOPLEFT", 24 + half, -42 - i * 17); bn:SetWidth(half - 70); bn:SetWordWrap(false)
            local bv = Th:Text(f, 11, "good", "RIGHT"); bv:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -42 - i * 17)
            f.a[i] = { an, av }; f.b[i] = { bn, bv }
        end
        return f
    end)
    w:SetParent(parent)
    local prof = ns.char.professions[it.name] or {}
    w.title:SetText(it.name)
    w.skill:SetText(("%d / %d"):format(prof.skill or 0, prof.maxSkill or 0))
    local tc = Th.C.border
    w.track:SetColorTexture(tc[1], tc[2], tc[3], 1)
    w.fill:SetColorTexture(A[1], A[2], A[3], 1)
    local frac = (prof.maxSkill or 0) > 0 and math.min(1, (prof.skill or 0) / prof.maxSkill) or 0
    w.fill:SetWidth(math.max(1, (CONTENT_W - 28) * frac))
    local okA, ups = pcall(ns.GetSkillUps, ns, it.name)
    local okB, profit = pcall(ns.GetProfitable, ns, it.name)
    for i = 1, 3 do
        local e = okA and ups and ups[i]
        w.a[i][1]:SetText(e and (e.recipe and e.recipe.name or "?") or (i == 1 and "|cff777777nothing gives skill|r" or ""))
        w.a[i][2]:SetText(e and e.perPoint and gold(e.perPoint) or "")
        local g = okB and profit and profit[i]
        w.b[i][1]:SetText(g and (g.recipe and g.recipe.name or "?") or (i == 1 and "|cff777777no profitable crafts|r" or ""))
        w.b[i][2]:SetText(g and g.profit and ("+" .. gold(g.profit)) or "")
    end
    return w, 42 + 3 * 17 + 14
end

-- Line chart. it = { key = range setting on Hub, series = { { name, color = {r,g,b}, points = { {label, v} } } },
--   fmt = function(v) -> text, stats = "one line under the chart", empty = "no data text" }
local CH_W, CH_H, CH_L = CONTENT_W - 4, 196, 64     -- widget size, left label column
local RANGES = { { "session", "Session" }, { "daily", "Daily" }, { "weekly", "Weekly" } }
function B.chart(parent, it)
    local w = acquire("chart", function()
        local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        Th:Paint(f, "panel")
        f.title = Th:Text(f, 12, "text"); f.title:SetPoint("TOPLEFT", 12, -10)
        f.rb = {}
        for i, r in ipairs(RANGES) do
            local b = Th:Button(f, r[2], 64, "button", 20)
            Th:Style(b.t, 10)
            b:SetPoint("TOPRIGHT", -10 - (#RANGES - i) * 68, -7)
            b.range = r[1]
            f.rb[i] = b
        end
        f.plot = CreateFrame("Frame", nil, f)
        f.plot:SetPoint("TOPLEFT", CH_L, -38); f.plot:SetSize(CH_W - CH_L - 16, CH_H - 38 - 50)
        f.grid, f.ylab = {}, {}
        for i = 1, 3 do
            local g = f.plot:CreateTexture(nil, "BACKGROUND"); g:SetHeight(1)
            f.grid[i] = g
            f.ylab[i] = Th:Text(f, 9, "muted", "RIGHT")
        end
        f.xl = Th:Text(f, 9, "muted", "LEFT"); f.xr = Th:Text(f, 9, "muted", "RIGHT"); f.xm = Th:Text(f, 9, "muted", "CENTER")
        f.legend = Th:Text(f, 10, "dim", "LEFT"); f.legend:SetPoint("BOTTOMLEFT", 12, 26)
        f.stats = Th:Text(f, 11, "text", "LEFT"); f.stats:SetPoint("BOTTOMLEFT", 12, 9); f.stats:SetWidth(CH_W - 24); f.stats:SetWordWrap(false)
        f.empty = Th:Text(f.plot, 11, "muted", "CENTER"); f.empty:SetPoint("CENTER")
        f.lines, f.dots = {}, {}
        return f
    end)
    w:SetParent(parent)
    w.title:SetText(it.title or "")
    local cur = Hub[it.key] or "daily"
    for _, b in ipairs(w.rb) do
        b:SetKind(b.range == cur and "primary" or "button")
        b:SetScript("OnClick", function() Hub[it.key] = b.range; Hub:Render() end)
    end
    local pw, ph = CH_W - CH_L - 16, CH_H - 38 - 50
    -- range of values
    local lo, hi, n = math.huge, -math.huge, 0
    for _, s in ipairs(it.series) do
        for _, p in ipairs(s.points) do lo = math.min(lo, p.v); hi = math.max(hi, p.v); n = math.max(n, #s.points) end
    end
    for _, l in pairs(w.lines) do if l then l:Hide() end end
    for _, d in ipairs(w.dots) do d:Hide() end
    local bc = Th.C.border
    for i, g in ipairs(w.grid) do
        local y = (i - 1) / 2 * ph
        g:ClearAllPoints(); g:SetPoint("BOTTOMLEFT", w.plot, "BOTTOMLEFT", 0, y); g:SetPoint("BOTTOMRIGHT", w.plot, "BOTTOMRIGHT", 0, y)
        g:SetColorTexture(bc[1], bc[2], bc[3], 0.6)
        w.ylab[i]:ClearAllPoints(); w.ylab[i]:SetPoint("RIGHT", w.plot, "BOTTOMLEFT", -6, y)
    end
    if n == 0 then
        w.empty:SetText(it.empty or "No history yet. It fills in as you play.")
        for _, l in ipairs(w.ylab) do l:SetText("") end
        w.xl:SetText(""); w.xr:SetText(""); w.xm:SetText("")
        w.legend:SetText(""); w.stats:SetText(it.stats or "")
        return w, CH_H
    end
    w.empty:SetText("")
    if hi == lo then local pad = math.max(1, math.abs(hi) * 0.05); lo, hi = lo - pad, hi + pad end
    local fmt = it.fmt or tostring
    for i = 1, 3 do w.ylab[i]:SetText(fmt(lo + (hi - lo) * (i - 1) / 2)) end
    -- x labels from the longest series
    local longest = it.series[1].points
    for _, s in ipairs(it.series) do if #s.points > #longest then longest = s.points end end
    w.xl:ClearAllPoints(); w.xl:SetPoint("TOPLEFT", w.plot, "BOTTOMLEFT", 0, -4); w.xl:SetText(longest[1].label or "")
    w.xr:ClearAllPoints(); w.xr:SetPoint("TOPRIGHT", w.plot, "BOTTOMRIGHT", 0, -4); w.xr:SetText(#longest > 1 and longest[#longest].label or "")
    w.xm:ClearAllPoints(); w.xm:SetPoint("TOP", w.plot, "BOTTOM", 0, -4)
    w.xm:SetText(#longest > 2 and longest[math.floor((#longest + 1) / 2)].label or "")
    local li, di = 0, 0
    local legend = {}
    for _, s in ipairs(it.series) do
        local col = s.color or { A[1], A[2], A[3] }
        if #it.series > 1 then legend[#legend + 1] = ("|cff%02x%02x%02x— %s|r"):format(math.floor(col[1] * 255), math.floor(col[2] * 255), math.floor(col[3] * 255), s.name) end
        local pts = s.points
        local m = #pts
        local function xy(i)
            local x = (m == 1) and pw / 2 or (i - 1) / (m - 1) * pw
            return x, (pts[i].v - lo) / (hi - lo) * ph
        end
        for i = 1, m do
            local x, y = xy(i)
            if i > 1 and w.plot.CreateLine then
                li = li + 1
                local l = w.lines[li]
                if not l then l = w.plot:CreateLine(nil, "ARTWORK"); w.lines[li] = l end
                if l then
                    local x0, y0 = xy(i - 1)
                    l:SetThickness(2)
                    l:SetColorTexture(col[1], col[2], col[3], 0.95)
                    l:SetStartPoint("BOTTOMLEFT", w.plot, x0, y0); l:SetEndPoint("BOTTOMLEFT", w.plot, x, y)
                    l:Show()
                else li = li - 1 end
            end
            -- dot + hover target (skip dots on dense session lines except the last)
            if m <= 60 or i == m then
                di = di + 1
                local d = w.dots[di]
                if not d then
                    d = CreateFrame("Frame", nil, w.plot)
                    d:SetSize(12, 12)
                    d.tex = d:CreateTexture(nil, "OVERLAY"); d.tex:SetSize(5, 5); d.tex:SetPoint("CENTER")
                    d.tex:SetTexture("Interface\\Buttons\\WHITE8x8")
                    d:EnableMouse(true)
                    d:SetScript("OnLeave", function() GameTooltip:Hide() end)
                    w.dots[di] = d
                end
                d:ClearAllPoints(); d:SetPoint("CENTER", w.plot, "BOTTOMLEFT", x, y)
                d.tex:SetVertexColor(col[1], col[2], col[3], 1)
                local p = pts[i]
                d:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_TOP")
                    GameTooltip:SetText(p.label or "")
                    GameTooltip:AddDoubleLine(s.name or "", fmt(p.v), col[1], col[2], col[3], 1, 1, 1)
                    GameTooltip:Show()
                end)
                d:Show()
            end
        end
    end
    w.legend:SetText(table.concat(legend, "    "))
    w.stats:SetText(it.stats or "")
    return w, CH_H
end

local function signed(v, fmt)
    if not v then return "--" end
    if v > 0 then return Th:Wrap("good", "+" .. fmt(v)) end
    if v < 0 then return Th:Wrap("bad", "-" .. fmt(-v)) end
    return fmt(0)
end

function Hub:WealthChart()
    local Hi = ns.History
    if not Hi then return nil end
    local range = Hub.wealthRange or "daily"
    local scope = Hub.wealthScope or "char"
    local pts = Hi:Wealth(range, scope)
    local daily = Hi:Wealth("daily", scope)
    local peak
    for _, p in ipairs(daily) do if not peak or p.v > peak then peak = p.v end end
    local sess = Hi:Wealth("session", scope)
    local sChange = #sess >= 2 and (sess[#sess].v - sess[1].v) or nil
    local stats = ("Session %s    Today %s    7 days %s    30 days %s    Peak %s"):format(
        signed(sChange, gold), signed(Hi.Change(daily, 1), gold), signed(Hi.Change(daily, 7), gold),
        signed(Hi.Change(daily, 30), gold), peak and gold(peak) or "--")
    return { t = "chart", key = "wealthRange", title = (scope == "account" and "Account" or (UnitName("player") or "Character")) .. " wealth",
        series = { { name = "Total", points = pts } }, fmt = function(v) return gold(v) end, stats = stats,
        empty = range == "session" and "No changes yet this session." or "History starts today; check back tomorrow for a line." }
end

function Hub:MMRChart()
    local Hi = ns.History
    if not Hi then return nil end
    local range = Hub.mmrRange or "daily"
    local c, a = Hi:MMR(range)
    local series = {}
    local gc = Th.C.good
    if ns.MMR and ns.MMR:Enabled("char") then series[#series + 1] = { name = "Character", points = c } end
    if ns.MMR and ns.MMR:Enabled("account") then series[#series + 1] = { name = "Account", points = a, color = { gc[1], gc[2], gc[3] } } end
    if #series == 0 then return { t = "text", text = "Luck MMR is turned off." } end
    local main = series[1].points
    local dc = (series[1].name == "Character") and select(1, Hi:MMR("daily")) or select(2, Hi:MMR("daily"))
    local peak, low
    for _, p in ipairs(dc) do peak = math.max(peak or p.v, p.v); low = math.min(low or p.v, p.v) end
    local function n(v) return tostring(math.floor(v + 0.5)) end
    local sc, sa = Hi:MMR("session")
    local s1 = (series[1].name == "Character") and sc or sa
    local stats = ("Now %s    Session %s    7 days %s    30 days %s    Peak %s    Low %s"):format(
        main[#main] and n(main[#main].v) or "--", signed(#s1 >= 2 and (s1[#s1].v - s1[1].v) or nil, n),
        signed(Hi.Change(dc, 7), n), signed(Hi.Change(dc, 30), n), peak and n(peak) or "--", low and n(low) or "--")
    return { t = "chart", key = "mmrRange", title = "Luck MMR history", series = series, fmt = n, stats = stats,
        empty = range == "session" and "No rolls yet this session." or "History starts today; check back tomorrow for a line." }
end

-- Loot totals: AH value | Vendor value | Coins | Looted
local function qcolor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end
local function itemIcon(id) return id and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or "Interface\\Icons\\INV_Misc_QuestionMark" end

function B.lootcards(parent, it)
    local w = acquire("lootcards", function()
        local f = CreateFrame("Frame", nil, parent)
        f.cards = {}
        local cw = (CONTENT_W - 4 - 30) / 4
        for i = 1, 4 do
            local c = CreateFrame("Frame", nil, f, "BackdropTemplate")
            Th:Paint(c, "panel")
            c:SetSize(cw, 58); c:SetPoint("TOPLEFT", (i - 1) * (cw + 10), 0)
            c.label = Th:Text(c, 10, "muted"); c.label:SetPoint("TOPLEFT", 10, -9)
            c.big = Th:Text(c, 16, i == 1 and "accentHi" or "text"); c.big:SetPoint("TOPLEFT", 10, -26)
            c:EnableMouse(true)
            f.cards[i] = c
        end
        return f
    end)
    w:SetParent(parent)
    local LL, d = ns.LootLog, it.data
    local ahT, venT = LL:Totals(d)
    local corpses = 0
    for _, m in pairs(d.mobs) do corpses = corpses + (m.k or 0) end
    local vals = {
        { "AH VALUE", gold(ahT), "Every item at its AH price after the cut (vendor price if it can't be sold there), plus coins." },
        { "VENDOR VALUE", gold(venT), "Every item at vendor price, plus coins." },
        { "COINS", gold(d.copper), "Coins looted." },
        { "CORPSES LOOTED", tostring(corpses), "Since " .. date("%b %d, %Y", d.start or time()) .. (it.scope == "account" and ", all characters" or "") },
    }
    for i, c in ipairs(w.cards) do
        c.label:SetText(vals[i][1]); c.big:SetText(vals[i][2])
        c:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText((vals[i][1]:lower():gsub("^%l", string.upper)))
            GameTooltip:AddLine(vals[i][3], 1, 1, 1, true); GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return w, 66
end

local LCOL = { qty = 380, ah = 470, ven = 560 }
function B.loothead(parent)
    local w = acquire("loothead", function()
        local f = CreateFrame("Frame", nil, parent)
        local function h(x, txt, j)
            local t = Th:Text(f, 10, "muted", j or "RIGHT")
            if j == "LEFT" then t:SetPoint("LEFT", x, 0) else t:SetPoint("RIGHT", f, "LEFT", x, 0) end
            t:SetText(txt)
        end
        h(30, "Item", "LEFT"); h(LCOL.qty, "Looted"); h(LCOL.ah, "AH value"); h(LCOL.ven, "Vendor")
        return f
    end)
    w:SetParent(parent)
    return w, 18
end

function B.lootrow(parent, it)
    local w = acquire("lootrow", function()
        local f = CreateFrame("Frame", nil, parent)
        f:EnableMouse(true)
        f.hl = Th:Hover(f)
        f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(20, 20); f.icon:SetPoint("LEFT", 4, 0)
        f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        f.name = Th:Text(f, 12, "none"); f.name:SetPoint("LEFT", 30, 0); f.name:SetWidth(290); f.name:SetWordWrap(false)
        f.qty = Th:Text(f, 11, "dim", "RIGHT"); f.qty:SetPoint("RIGHT", f, "LEFT", LCOL.qty, 0)
        f.ah = Th:Text(f, 12, "accentHi", "RIGHT"); f.ah:SetPoint("RIGHT", f, "LEFT", LCOL.ah, 0)
        f.ven = Th:Text(f, 11, "dim", "RIGHT"); f.ven:SetPoint("RIGHT", f, "LEFT", LCOL.ven, 0)
        return f
    end)
    w:SetParent(parent)
    if it.coins then
        -- Coins: the gold, silver and copper looted (your share in a group)
        local c = it.coins
        w.icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
        w.name:SetText("Coins"); w.name:SetTextColor(1, 0.82, 0)
        w.qty:SetText(""); w.ah:SetText(gold(c)); w.ven:SetText(gold(c))
        w:SetScript("OnMouseUp", nil)
        w:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Coins", 1, 0.82, 0)
            GameTooltip:AddLine("Gold, silver and copper looted from corpses and containers (your share when grouped). Counted the same in AH and vendor value.", 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
    elseif it.grey then
        local g = it.grey
        w.icon:SetTexture(itemIcon(g.best))
        w.name:SetText("Grey items  |cff888888(" .. g.kinds .. " kinds)|r"); w.name:SetTextColor(qcolor(0))
        w.qty:SetText("x" .. g.n); w.ah:SetText(gold(g.value)); w.ven:SetText(gold(g.value))
        w:SetScript("OnMouseUp", nil)
        w:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Grey items", 0.62, 0.62, 0.62)
            GameTooltip:AddDoubleLine(g.n .. " looted", gold(g.value) .. " at vendor", 0.8, 0.8, 0.8, 1, 1, 1)
            for i = 1, math.min(12, #g.list) do
                local e = g.list[i]
                local nm = (ns:ItemInfo(e.id) or {}).name or (ns.Drops and ns.Drops:Item(e.id).name) or ("item:" .. e.id)
                GameTooltip:AddDoubleLine(nm .. " x" .. e.n, gold(e.value), 0.62, 0.62, 0.62, 0.8, 0.8, 0.8)
            end
            if #g.list > 12 then GameTooltip:AddLine("+" .. (#g.list - 12) .. " more", 0.5, 0.5, 0.5) end
            GameTooltip:Show()
        end)
    else
        local r = it.r
        local nm = (ns.Drops and ns.Drops:Item(r.id).name) or ("item:" .. r.id)
        w.icon:SetTexture(itemIcon(r.id))
        w.name:SetText(nm); w.name:SetTextColor(qcolor(r.quality))
        w.qty:SetText("x" .. r.n); w.ah:SetText(gold(r.ah)); w.ven:SetText(gold(r.vendor))
        w:SetScript("OnMouseUp", function() if IsAltKeyDown and IsAltKeyDown() and ns.ShowWowhead then ns.ShowWowhead("item", r.id) end end)
        w:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(r.id)
            GameTooltip:AddLine("Alt-click: Wowhead", 0.55, 0.55, 0.6)
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine("Looted", "x" .. r.n, 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:AddDoubleLine("AH value", gold(r.ah), 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:AddDoubleLine("Vendor value", gold(r.vendor), 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:Show()
        end)
    end
    w:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return w, 26
end

-- One mob: title bar (name x corpses, value) and an icon grid with counts, greys as one icon
local ICON, GAP = 34, 4
function B.mobpanel(parent, it)
    local w = acquire("mobpanel", function()
        local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        Th:Paint(f, "panel")
        f.title = Th:Text(f, 12, "text"); f.title:SetPoint("TOPLEFT", 10, -8)
        f.value = Th:Text(f, 12, "accentHi", "RIGHT"); f.value:SetPoint("TOPRIGHT", -10, -8)
        f.icons = {}
        return f
    end)
    w:SetParent(parent)
    local e, LL = it.e, ns.LootLog
    local name
    if e.npc == LL.OTHER then name = "Other (chests, fishing, containers)"
    else
        local c = ns.Drops and ns.Drops:Classic(e.npc)
        name = (c and c.name) or e.m.name or ("NPC " .. e.npc)
    end
    w.title:SetText(name .. ((e.m.k or 0) > 0 and ("  |cff888888x" .. e.m.k .. "|r") or ""))
    w.value:SetText(gold(e.ah) .. "  |cff999999vendor " .. gold(e.vendor) .. "|r")
    local rows, grey = LL:Rows(e.m.items, true)
    local cells = {}
    for _, r in ipairs(rows) do cells[#cells + 1] = { id = r.id, n = r.n, q = r.quality, ah = r.ah, vendor = r.vendor } end
    if grey then cells[#cells + 1] = { grey = grey, id = grey.best, n = grey.n, q = 0, ah = grey.value, vendor = grey.value } end
    if (e.m.copper or 0) > 0 then cells[#cells + 1] = { coins = e.m.copper } end
    local perRow = math.max(1, math.floor((CONTENT_W - 24) / (ICON + GAP)))
    for i, cell in ipairs(cells) do
        local b = w.icons[i]
        if not b then
            b = CreateFrame("Frame", nil, w, "BackdropTemplate")
            b:SetSize(ICON, ICON)
            b:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
            b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetPoint("TOPLEFT", 1, -1); b.tex:SetPoint("BOTTOMRIGHT", -1, 1)
            b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            b.count = b:CreateFontString(nil, "OVERLAY"); b.count:SetPoint("BOTTOMRIGHT", -2, 2)
            b:EnableMouse(true)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            w.icons[i] = b
        end
        local col, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", 10 + col * (ICON + GAP), -28 - row * (ICON + GAP))
        b.count:SetFont(Th:FontPath(), 10, "OUTLINE")
        if cell.coins then
            b.tex:SetTexture("Interface\\Icons\\INV_Misc_Coin_01"); b:SetBackdropBorderColor(1, 0.82, 0, 1)
            b.count:SetText("")
        else
            b.tex:SetTexture(itemIcon(cell.id))
            local r, g, bb = qcolor(cell.q); b:SetBackdropBorderColor(r, g, bb, 1)
            b.count:SetText(cell.n > 1 and tostring(cell.n) or "")
        end
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if cell.coins then
                GameTooltip:SetText("Coins"); GameTooltip:AddLine(gold(cell.coins), 1, 1, 1)
            elseif cell.grey then
                GameTooltip:SetText("Grey items", 0.62, 0.62, 0.62)
                GameTooltip:AddDoubleLine(cell.n .. " looted", gold(cell.ah) .. " at vendor", 0.8, 0.8, 0.8, 1, 1, 1)
            else
                GameTooltip:SetItemByID(cell.id)
                GameTooltip:AddLine(" ")
                GameTooltip:AddDoubleLine("Looted", "x" .. cell.n, 0.8, 0.8, 0.8, 1, 1, 1)
                GameTooltip:AddDoubleLine("AH value", gold(cell.ah), 0.8, 0.8, 0.8, 1, 1, 1)
                GameTooltip:AddDoubleLine("Vendor value", gold(cell.vendor), 0.8, 0.8, 0.8, 1, 1, 1)
                local k = e.m.k or 0
                if k > 0 and e.npc ~= LL.OTHER then
                    local pct = math.min(1, cell.n / k) * 100
                    GameTooltip:AddDoubleLine("Your rate", ("%.1f%%  (%d in %d corpses)"):format(pct, cell.n, k), 0.8, 0.8, 0.8, 0.4, 1, 0.5)
                    local c = ns.Drops and ns.Drops:Classic(e.npc)
                    local cd = c and c.drops[cell.id]
                    if cd then GameTooltip:AddDoubleLine("Database rate", ("%.2f%%"):format(cd.p * 100), 0.8, 0.8, 0.8, 1, 1, 1) end
                end
            end
            GameTooltip:Show()
        end)
        b:Show()
    end
    for i = #cells + 1, #w.icons do w.icons[i]:Hide() end
    local rowsN = math.max(1, math.ceil(#cells / perRow))
    return w, 34 + rowsN * (ICON + GAP) + 4
end

-- Two summary cards: this character | account
function B.wealth(parent, it)
    local w = acquire("wealth", function()
        local f = CreateFrame("Frame", nil, parent)
        f.cards = {}
        local cw = (CONTENT_W - 4 - 10) / 2
        for i = 1, 2 do
            local c = CreateFrame("Frame", nil, f, "BackdropTemplate")
            Th:Paint(c, "panel")
            c:SetSize(cw, 118); c:SetPoint("TOPLEFT", (i - 1) * (cw + 10), 0)
            c.label = Th:Text(c, 10, "muted"); c.label:SetPoint("TOPLEFT", 12, -10)
            c.total = Th:Text(c, 20, "accentHi"); c.total:SetPoint("TOPLEFT", 12, -26)
            c:EnableMouse(true)
            c.hint = Th:Text(c, 10, "dim", "RIGHT"); c.hint:SetPoint("TOPRIGHT", -12, -10); c.hint:SetText("Items >")
            c:SetScript("OnEnter", function(self) self.hint:SetTextColor(Th:Color("accentHi")) end)
            c:SetScript("OnLeave", function(self) self.hint:SetTextColor(Th:Color("dim")) end)
            c.lines = {}
            for j = 1, 4 do
                local l = Th:Text(c, 11, "dim"); l:SetPoint("TOPLEFT", 12, -52 - (j - 1) * 15)
                local v = Th:Text(c, 11, "text", "RIGHT"); v:SetPoint("TOPRIGHT", -12, -52 - (j - 1) * 15)
                c.lines[j] = { l = l, v = v }
            end
            f.cards[i] = c
        end
        return f
    end)
    w:SetParent(parent)
    local ch, ac = it.char, it.acct
    local function fill(c, label, total, rows)
        c.label:SetText(label:upper())
        c.total:SetText(gold(total))
        for j, ln in ipairs(c.lines) do
            local r = rows[j]
            ln.l:SetText(r and r[1] or ""); ln.v:SetText(r and r[2] or "")
        end
    end
    local delta = ns.Wealth:SessionChange()
    local dtxt = delta == 0 and "--" or ((delta > 0 and Th:Wrap("good", "+" .. gold(delta))) or Th:Wrap("bad", "-" .. gold(-delta)))
    fill(w.cards[1], ch.name or "This character", ch.total, {
        { "Gold", gold(ch.gold) }, { "Bags", gold(ch.bags) },
        { "Bank", ch.bankAt and gold(ch.bank) or Th:Wrap("muted", "visit a bank") },
        { "Gold this session", dtxt },
    })
    w.cards[1]:SetScript("OnMouseUp", function() Hub.wealthView = ch.key; Hub.wealthQuery = ""; Hub:Render() end)
    w.cards[2]:SetScript("OnMouseUp", function() Hub.wealthView = "account"; Hub.wealthQuery = ""; Hub:Render() end)
    fill(w.cards[2], "Account  ·  " .. #ac.chars .. (#ac.chars == 1 and " character" or " characters"), ac.total, {
        { "Gold", gold(ac.gold) }, { "Bags", gold(ac.bags) }, { "Bank", gold(ac.bank) },
        ac.warband > 0 and { "Warband bank", gold(ac.warband) } or nil,
    })
    return w, 124
end

local CH_X = { 0, 200, 290, 380, 470 } -- name, gold, items, total, updated
function B.charhead(parent)
    local w = acquire("charhead", function()
        local f = CreateFrame("Frame", nil, parent)
        f.c = {}
        for i, lbl in ipairs({ "Character", "Gold", "Items", "Total", "Updated" }) do
            local t = Th:Text(f, 10, "muted", i == 1 and "LEFT" or "RIGHT")
            if i == 1 then t:SetPoint("LEFT", 6, 0) else t:SetPoint("RIGHT", f, "LEFT", CH_X[i] + 80, 0) end
            t:SetText(lbl)
            f.c[i] = t
        end
        return f
    end)
    w:SetParent(parent)
    return w, 18
end

function B.charrow(parent, it)
    local w = acquire("charrow", function()
        local f = CreateFrame("Frame", nil, parent)
        f.hl = Th:Hover(f)
        f:EnableMouse(true)
        f.c = {}
        for i = 1, 5 do
            local t = Th:Text(f, 11, i == 5 and "muted" or "text", i == 1 and "LEFT" or "RIGHT")
            if i == 1 then t:SetPoint("LEFT", 6, 0); t:SetWidth(190); t:SetWordWrap(false)
            else t:SetPoint("RIGHT", f, "LEFT", CH_X[i] + 80, 0) end
            f.c[i] = t
        end
        f.me = f:CreateTexture(nil, "ARTWORK"); f.me:SetPoint("TOPLEFT"); f.me:SetPoint("BOTTOMLEFT"); f.me:SetWidth(2)
        return f
    end)
    w:SetParent(parent)
    local c = it.c
    w.c[1]:SetText(c.name or "?"); w.c[1]:SetTextColor(classColor(c.class))
    w.c[2]:SetText(gold(c.gold)); w.c[3]:SetText(gold(c.bags + c.bank)); w.c[4]:SetText(gold(c.total))
    w.c[4]:SetTextColor(Th:Color("accentHi"))
    w.c[5]:SetText(ago(c.at or c.bankAt))
    local me = ns.LootLog and c.key == ns.LootLog.CharKey()
    w.me:SetColorTexture(A[1], A[2], A[3], me and 1 or 0)
    w:SetScript("OnMouseUp", function()
        if c.key then Hub.wealthView = c.key elseif c.warband then Hub.wealthView = "account" end
        Hub.wealthQuery = ""; Hub:Render()
    end)
    w:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(c.name or "?")
        GameTooltip:AddLine("Click to see every item, most valuable first", 0.55, 0.55, 0.6)
        GameTooltip:AddDoubleLine("Gold", gold(c.gold), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("Bags", gold(c.bags), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("Bank", c.bankAt and gold(c.bank) or "not seen yet", 0.8, 0.8, 0.8, 1, 1, 1)
        if c.bankAt then GameTooltip:AddLine("Bank seen " .. ago(c.bankAt), 0.55, 0.55, 0.6) end
        GameTooltip:Show()
    end)
    w:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return w, 22
end

-- Value of a session: AH and vendor (both incl. coins and, when counted, quest rewards)
function Hub:SessionValues(se)
    local LL = ns.LootLog
    local ah, ven, qa, qv = se.copper or 0, se.copper or 0, 0, 0
    if LL then
        ah, ven = LL:Totals({ copper = se.copper or 0, items = se.items or {} })
        qa, qv = LL:Totals({ copper = se.questCopper or 0, items = se.questItems or {} })
    end
    local LT = ns.LootTracker
    local withQ = not LT or LT:QuestsOn()
    if withQ then ah, ven = ah + qa, ven + qv end
    return ah, ven, qa, qv, withQ
end

local function sessLen(secs)
    secs = math.max(0, secs or 0)
    return (secs >= 3600 and (math.floor(secs / 3600) .. "h ") or "") .. math.floor(secs % 3600 / 60) .. "m"
end
local function sessWhen(t) return t and date("%a %b %d, %I:%M %p", t):gsub(" 0", " ") or "?" end
Hub.SessionWhen = sessWhen

-- One session: stat cards, quest line, every item looted. idx = a past session.
function Hub:SessionPage(items, se, idx)
    local LL, D = ns.LootLog, ns.Drops
    local past = idx ~= nil
    if past then
        items[#items + 1] = { t = "actions", buttons = { { "< Back to past sessions", function() Hub.lootSessionView = nil; Hub.sessView = "past"; Hub.sessWho = nil; Hub:Render() end } } }
        items[#items + 1] = { t = "header", text = sessWhen(se.start) .. " to " .. (se.stop and date("%I:%M %p", se.stop):gsub("^0", "") or "?") }
    end
    local secs = math.max(60, (se.stop or time()) - (se.start or time()))
    local sAH, sVen, qAH, qVen, withQ = Hub:SessionValues(se)
    local nq = se.quests or 0
    local corpses = 0
    for _, m in pairs(se.mobs or {}) do corpses = corpses + (m.corpses or 0) end
    local len = sessLen(secs)
    items[#items + 1] = { t = "stats", cards = {
        { "AH VALUE", gold(sAH), "Every item at its AH price after the cut (vendor price if it can't be sold there), plus coins." },
        { "VENDOR VALUE", gold(sVen), "Every item at vendor price, plus coins: what you'd get selling it all to a vendor." },
        { "PER HOUR", gold(sAH / secs * 3600), "AH value per hour over this " .. len .. " session. A new session starts after 30+ minutes logged out." },
        { "CORPSES LOOTED", tostring(corpses), "Corpses you looted this session." },
    } }
    if withQ and nq > 0 then
        items[#items + 1] = { t = "text", text = ("Includes quest rewards: %s AH / %s vendor from %d quest%s (gold and reward items). Turn off under Settings > Loot & wealth.")
            :format(gold(qAH), gold(qVen), nq, nq == 1 and "" or "s") }
    end
    local party = se.party or {}
    local np = 0
    for _ in pairs(party) do np = np + 1 end
    if np > 0 then
        items[#items + 1] = { t = "segtabs", key = "sessWho", tabs = { { "me", "Your loot" }, { "party", "Party loot (" .. np .. (np == 1 and " player)" or " players)") } } }
        if Hub.sessWho == "party" then
            local list = {}
            for name, its in pairs(party) do
                local a, v = 0, 0
                if LL then a, v = LL:Totals({ copper = 0, items = its }) end
                list[#list + 1] = { name = name, items = its, ah = a, ven = v }
            end
            table.sort(list, function(x, y) return x.ah > y.ah end)
            for _, p in ipairs(list) do
                items[#items + 1] = { t = "header", text = ("%s  ·  %s AH  /  %s vendor"):format(p.name, gold(p.ah), gold(p.ven)) }
                items[#items + 1] = { t = "loothead" }
                local prow, pgrey = {}, nil
                if LL then prow, pgrey = LL:Rows(p.items, true) end
                for _, r in ipairs(prow) do items[#items + 1] = { t = "lootrow", r = r } end
                if pgrey then items[#items + 1] = { t = "lootrow", grey = pgrey } end
            end
            items[#items + 1] = { t = "text", text = "What your party members received while you were grouped. It isn't counted in your values above." }
            return items
        end
    end
    items[#items + 1] = { t = "loothead" }
    local rows, grey = {}, nil
    if LL then rows, grey = LL:Rows(se.items or {}, true) end
    if (se.copper or 0) > 0 then items[#items + 1] = { t = "lootrow", coins = se.copper } end
    for _, r in ipairs(rows) do items[#items + 1] = { t = "lootrow", r = r } end
    if grey then items[#items + 1] = { t = "lootrow", grey = grey } end
    if #rows == 0 and not grey and (se.copper or 0) == 0 then items[#items + 1] = { t = "text", text = past and "Nothing looted this session." or "Nothing looted yet this session." } end
    if next(se.questItems or {}) then
        items[#items + 1] = { t = "header", text = "Quest reward items" }
        items[#items + 1] = { t = "loothead" }
        local qrows, qgrey = {}, nil
        if LL then qrows, qgrey = LL:Rows(se.questItems, true) end
        for _, r in ipairs(qrows) do items[#items + 1] = { t = "lootrow", r = r } end
        if qgrey then items[#items + 1] = { t = "lootrow", grey = qgrey } end
    end
    if past then
        items[#items + 1] = { t = "actions", buttons = { { "Delete this session", function() Hub:AskDeleteSession(idx) end } } }
    else
        items[#items + 1] = { t = "actions", buttons = { { "Reset session", function()
                if ns.LootTracker then ns.LootTracker:AskReset() else D:ResetSession(); Hub:Render() end
            end },
            { (ns.LootTracker and ns.LootTracker:Enabled()) and "Hide loot window" or "Show loot window",
              function() if ns.LootTracker then ns.LootTracker:Toggle() end; Hub:Render() end } } }
        items[#items + 1] = { t = "text", text = "Resetting saves this session under Past sessions." }
    end
    return items
end

-- "Delete this session?" Only our own key goes into Blizzard's popup table.
local SPD = _G.StaticPopupDialogs
if SPD then SPD["FORGEWISE_DELETE_SESSION"] = {
    text = "Delete this session?\n\nIts loot record can't be brought back.",
    button1 = YES, button2 = NO,
    OnAccept = function(self, data)
        local i = data or Hub.pendingDeleteSession
        if ns.Drops and i then ns.Drops:DeleteSession(i) end
        Hub.pendingDeleteSession = nil
        Hub.lootSessionView = nil; Hub.sessView = "past"
        if Hub:IsShown() then Hub:Render() end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
} end
function Hub:AskDeleteSession(i)
    Hub.pendingDeleteSession = i
    if SPD and StaticPopup_Show then
        local d = StaticPopup_Show("FORGEWISE_DELETE_SESSION")
        if type(d) == "table" then d.data = i end
    end
end

local SS_X = { 0, 230, 320, 410, 490 }   -- started, length, AH value, vendor, items
function B.sesshead(parent)
    local w = acquire("sesshead", function()
        local f = CreateFrame("Frame", nil, parent)
        for i, lbl in ipairs({ "Started", "Length", "AH value", "Vendor", "Items" }) do
            local t = Th:Text(f, 10, "muted", i == 1 and "LEFT" or "RIGHT")
            if i == 1 then t:SetPoint("LEFT", 6, 0) else t:SetPoint("RIGHT", f, "LEFT", SS_X[i] + 70, 0) end
            t:SetText(lbl)
        end
        return f
    end)
    w:SetParent(parent)
    return w, 18
end

function B.sessrow(parent, it)
    local w = acquire("sessrow", function()
        local f = CreateFrame("Frame", nil, parent)
        f.hl = Th:Hover(f)
        f:EnableMouse(true)
        f.c = {}
        for i = 1, 5 do
            local t = Th:Text(f, 11, i == 2 and "muted" or "text", i == 1 and "LEFT" or "RIGHT")
            if i == 1 then t:SetPoint("LEFT", 6, 0); t:SetWidth(220); t:SetWordWrap(false)
            else t:SetPoint("RIGHT", f, "LEFT", SS_X[i] + 70, 0) end
            f.c[i] = t
        end
        return f
    end)
    w:SetParent(parent)
    local se = it.se
    local ah, ven = Hub:SessionValues(se)
    local n = 0
    for _, q in pairs(se.items or {}) do n = n + q end
    w.c[1]:SetText(sessWhen(se.start))
    w.c[2]:SetText(sessLen((se.stop or time()) - (se.start or time())))
    w.c[3]:SetText(gold(ah)); w.c[3]:SetTextColor(Th:Color("accentHi"))
    w.c[4]:SetText(gold(ven))
    w.c[5]:SetText(tostring(n))
    w:SetScript("OnMouseUp", function() Hub.lootSessionView = it.idx; Hub.sessWho = nil; Hub:Render() end)
    return w, 22
end

-- Auctions page
local function clock(t) return t and (date("%I:%M %p", t):gsub("^0", "")) or "?" end
function Hub:AuctionsPage()
    local AU = ns.Auctions
    local items = {}
    if not AU then return items end
    if ns.settings.ahTracker == false then
        items[#items + 1] = { t = "text", text = "Auction tracking is off. Turn it on under Settings > Loot & wealth." }
        return items
    end
    local now = time()
    local s = AU:Summary(now)
    local g = AU:Groups(now)
    items[#items + 1] = { t = "stats", cards = {
        { "LISTED", tostring(s.active), "Auctions still up. Worth " .. gold(s.activeValue) .. " at your buyout prices." },
        { "ON THE WAY", gold(s.incoming), "Gold from sales that hasn't reached your mailbox yet: the sale price minus the 5% auction house cut. Your deposit comes back on top." },
        { "NEXT DELIVERY", s.nextAt and AU.Until(s.nextAt, now) or "--", s.nextAt and ("Due at " .. clock(s.nextAt) .. ". Auction mail takes 60 minutes in WoW Forever." .. (s.lastAt and s.lastAt ~= s.nextAt and (" All of it by " .. clock(s.lastAt) .. ".") or "")) or "Nothing on the way." },
        { "IN YOUR MAILBOX", gold(s.mailGold), "Gold from sales that should be waiting in your mailbox now." },
    } }
    local function soldRow(e, when)
        return { t = "ahrow", e = e, c2 = (e.qty or 1) > 1 and ("x" .. e.qty) or "",
            c3 = e.unknown and "?" or gold(AU:Net(e.price)), c4 = when, good = true }
    end
    if #g.sold > 0 then
        items[#items + 1] = { t = "header", text = "Sold: on the way to your mailbox" }
        items[#items + 1] = { t = "ahhead", labels = { "Item", "Qty", "You get", "Arrives" } }
        for _, e in ipairs(g.sold) do items[#items + 1] = soldRow(e, "in " .. AU.Until(e.deliverAt, now) .. " (" .. clock(e.deliverAt) .. ")") end
    end
    if #g.mail > 0 then
        items[#items + 1] = { t = "header", text = "Sold: waiting in your mailbox" }
        items[#items + 1] = { t = "ahhead", labels = { "Item", "Qty", "You get", "Arrived" } }
        for _, e in ipairs(g.mail) do items[#items + 1] = soldRow(e, clock(e.arrived or e.deliverAt)) end
    end
    items[#items + 1] = { t = "header", text = "Listed" }
    if #g.active == 0 then
        items[#items + 1] = { t = "text", text = "Nothing listed that Forgewise knows of. Open the auction house once to load your listings; new ones are picked up as you post them." }
    else
        items[#items + 1] = { t = "ahhead", labels = { "Item", "Qty", "Buyout", "Time left" } }
        for _, e in ipairs(g.active) do
            items[#items + 1] = { t = "ahrow", e = e, c2 = (e.qty or 1) > 1 and ("x" .. e.qty) or "",
                c3 = gold((e.buyout and e.buyout > 0) and e.buyout or (e.bid or 0)),
                c4 = e.expires and ("~" .. AU.Until(e.expires, now)) or "?" }
        end
    end
    if #g.history > 0 then
        items[#items + 1] = { t = "header", text = "History" }
        items[#items + 1] = { t = "ahhead", labels = { "Item", "Result", "Got", "When" } }
        local RES = { collected = "Sold", expired = "Expired", canceled = "Cancelled", ended = "Ended" }
        for i = 1, math.min(#g.history, 50) do
            local e = g.history[i]
            local t = e.ended or e.soldAt
            items[#items + 1] = { t = "ahrow", e = e, c2 = RES[e.status] or e.status,
                c3 = e.status == "collected" and (e.unknown and "?" or gold(AU:Net(e.price))) or "--",
                c4 = t and date("%b %d, ", t) .. clock(t) or "", good = e.status == "collected", bad = e.status == "expired" }
        end
        items[#items + 1] = { t = "actions", buttons = { { "Clear history", function() AU:ClearHistory(); Hub:Render() end } } }
    end
    items[#items + 1] = { t = "text", text = "Your listings load whenever you're at the auction house. Sales and expiries are picked up anywhere from the game's messages. Gold shown is the sale price minus the 5% auction house cut. Sold auction mail takes 60 minutes in WoW Forever." }
    return items
end

local AH_R = { nil, -232, -128, -8 }   -- right edges of columns 2-4, from the row's right side
function B.ahhead(parent, it)
    local w = acquire("ahhead", function()
        local f = CreateFrame("Frame", nil, parent)
        f.c = {}
        for i = 1, 4 do
            local t = Th:Text(f, 10, "muted", i == 1 and "LEFT" or "RIGHT")
            if i == 1 then t:SetPoint("LEFT", 30, 0) else t:SetPoint("RIGHT", f, "RIGHT", AH_R[i], 0) end
            f.c[i] = t
        end
        return f
    end)
    w:SetParent(parent)
    for i = 1, 4 do w.c[i]:SetText(it.labels and it.labels[i] or "") end
    return w, 18
end

function B.ahrow(parent, it)
    local w = acquire("ahrow", function()
        local f = CreateFrame("Frame", nil, parent)
        f:EnableMouse(true)
        f.hl = Th:Hover(f)
        f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(20, 20); f.icon:SetPoint("LEFT", 4, 0)
        f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        f.name = Th:Text(f, 12, "none"); f.name:SetPoint("LEFT", 30, 0); f.name:SetPoint("RIGHT", f, "RIGHT", -300, 0); f.name:SetWordWrap(false)
        f.c = {}
        for i = 2, 4 do
            local t = Th:Text(f, i == 3 and 12 or 11, i == 3 and "accentHi" or "dim", "RIGHT")
            t:SetPoint("RIGHT", f, "RIGHT", AH_R[i], 0)
            f.c[i] = t
        end
        return f
    end)
    w:SetParent(parent)
    local e = it.e
    w.icon:SetTexture(e.itemID and itemIcon(e.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
    local q = e.itemID and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(e.itemID)
    w.name:SetText(e.name or (e.itemID and ("item:" .. e.itemID)) or "?"); w.name:SetTextColor(qcolor(q or 1))
    w.c[2]:SetText(it.c2 or ""); w.c[3]:SetText(it.c3 or ""); w.c[4]:SetText(it.c4 or "")
    if it.bad then w.c[2]:SetTextColor(Th:Color("bad")) elseif it.good then w.c[2]:SetTextColor(Th:Color("good")) else w.c[2]:SetTextColor(Th:Color("dim")) end
    w:SetScript("OnEnter", function(self)
        if e.link or e.itemID then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if e.link then GameTooltip:SetHyperlink(e.link) else GameTooltip:SetItemByID(e.itemID) end
            GameTooltip:Show()
        end
    end)
    w:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return w, 22
end

-- Wealth > a character's (or the account's) items, most valuable first, with search
function Hub:WealthItemsPage(items)
    local Wl = ns.Wealth
    local view = Hub.wealthView
    local acct = view == "account"
    local who = view
    for _, c in ipairs(Wl:Account().chars) do if c.key == view then who = c.name or view end end
    items[#items + 1] = { t = "actions", buttons = { { "< Back to wealth", function() Hub.wealthView = nil; Hub.wealthQuery = nil; Hub:Render() end } } }
    items[#items + 1] = { t = "header", text = acct and "Everything on your account" or (who .. "'s items") }
    items[#items + 1] = { t = "searchbox", hint = "Search items", qkey = "wealthQuery", noSort = true }
    local rows = Wl:Items(view, Hub.wealthQuery)
    local total, count = 0, 0
    for _, r in ipairs(rows) do total = total + r.value; count = count + r.n end
    items[#items + 1] = { t = "witemhead", count = #rows, total = total, acct = acct }
    local MAX = 300
    for i = 1, math.min(#rows, MAX) do items[#items + 1] = { t = "witemrow", r = rows[i], acct = acct } end
    if #rows > MAX then items[#items + 1] = { t = "text", text = (#rows - MAX) .. " more. Search to narrow it down." } end
    if #rows == 0 then
        items[#items + 1] = { t = "text", text = (Hub.wealthQuery or "") ~= "" and ("No items match \"" .. Hub.wealthQuery .. "\".")
            or "No items recorded yet. Bags update as you play; open your bank once to add it." }
    end
    items[#items + 1] = { t = "text", text = "Items count at their AH value after the cut, or vendor price if that's higher or they're soulbound. Equipped gear isn't counted." }
    return items
end

local WI_R = { -150, -88, -6 }   -- right edges from the row's right side: qty, each, total
function B.witemhead(parent, it)
    local w = acquire("witemhead", function()
        local f = CreateFrame("Frame", nil, parent)
        f.sum = Th:Text(f, 10, "dim", "LEFT"); f.sum:SetPoint("TOPLEFT", 6, -2)
        f.c = {}
        for i, lbl in ipairs({ "Item", "Qty", "Each", "Value" }) do
            local t = Th:Text(f, 10, "muted", i == 1 and "LEFT" or "RIGHT")
            if i == 1 then t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 30, 2) else t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", WI_R[i - 1], 2) end
            t:SetText(lbl); f.c[i] = t
        end
        return f
    end)
    w:SetParent(parent)
    w.sum:SetText(("%d item%s · %s"):format(it.count, it.count == 1 and "" or "s", gold(it.total)))
    return w, 34
end

function B.witemrow(parent, it)
    local w = acquire("witemrow", function()
        local f = CreateFrame("Frame", nil, parent)
        f:EnableMouse(true)
        f.hl = Th:Hover(f)
        f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(20, 20); f.icon:SetPoint("LEFT", 4, 0)
        f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        f.name = Th:Text(f, 12, "none"); f.name:SetPoint("LEFT", 30, 0); f.name:SetPoint("RIGHT", f, "RIGHT", WI_R[1] - 50, 0); f.name:SetWordWrap(false)
        f.where = Th:Text(f, 9, "muted", "LEFT")
        f.qty = Th:Text(f, 11, "dim", "RIGHT"); f.qty:SetPoint("RIGHT", f, "RIGHT", WI_R[1], 0)
        f.each = Th:Text(f, 11, "dim", "RIGHT"); f.each:SetPoint("RIGHT", f, "RIGHT", WI_R[2], 0)
        f.val = Th:Text(f, 12, "accentHi", "RIGHT"); f.val:SetPoint("RIGHT", f, "RIGHT", WI_R[3], 0)
        return f
    end)
    w:SetParent(parent)
    local r = it.r
    w.icon:SetTexture(itemIcon(r.id))
    local places = {}
    for k, n in pairs(r.where) do places[#places + 1] = k end
    table.sort(places)
    w.name:SetText(r.name .. (r.bound and " |cff777777(soulbound)|r" or ""))
    w.name:SetTextColor(qcolor(r.quality))
    w.qty:SetText("x" .. r.n)
    w.each:SetText(r.unit > 0 and gold(r.unit) or "--")
    w.val:SetText(r.value > 0 and gold(r.value) or Th:Wrap("muted", "no value"))
    w:SetScript("OnMouseUp", function() if IsAltKeyDown and IsAltKeyDown() and ns.ShowWowhead then ns.ShowWowhead("item", r.id) end end)
    w:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(r.id)
        GameTooltip:AddLine(" ")
        for _, k in ipairs(places) do GameTooltip:AddDoubleLine(k, "x" .. r.where[k], 0.8, 0.8, 0.8, 1, 1, 1) end
        GameTooltip:AddDoubleLine(r.bound and "Vendor price (soulbound)" or "Each", gold(r.unit), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("Total", gold(r.value), 0.8, 0.8, 0.8, 1, 0.82, 0.3)
        GameTooltip:AddLine("Alt-click: Wowhead", 0.55, 0.55, 0.6)
        GameTooltip:Show()
    end)
    w:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return w, 26
end

local LP_X = { 42, 330, 400, 450, 540 } -- name, looted, items, runs, last
-- right edges of the number columns, measured from the row's right side (room for the x)
local LP_R = { nil, -244, -186, -136, -26 }
function B.lphead(parent, it)
    local w = acquire("lphead", function()
        local f = CreateFrame("Frame", nil, parent)
        f.c = {}
        for i, lbl in ipairs({ "Player", "Looted", "Items", "Runs", "Last seen" }) do
            local t = Th:Text(f, 10, "muted", i == 1 and "LEFT" or "RIGHT")
            if i == 1 then t:SetPoint("LEFT", LP_X[1], 0) else t:SetPoint("RIGHT", f, "RIGHT", LP_R[i], 0) end
            t:SetText(lbl)
            f.c[i] = t
        end
        f.sum = Th:Text(f, 10, "dim", "LEFT"); f.sum:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -2)
        return f
    end)
    w:SetParent(parent)
    w.sum:SetText(("%d player%s · %s looted in all"):format(it.count, it.count == 1 and "" or "s", gold(it.total)))
    for i = 1, 5 do
        local t = w.c[i]; t:ClearAllPoints()
        if i == 1 then t:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", LP_X[1], 2) else t:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", LP_R[i], 2) end
    end
    return w, 34
end

function B.lprow(parent, it)
    local w = acquire("lprow", function()
        local f = CreateFrame("Frame", nil, parent)
        f.hl = Th:Hover(f)
        f:EnableMouse(true)
        f.rank = Th:Text(f, 10, "muted", "RIGHT"); f.rank:SetPoint("RIGHT", f, "LEFT", LP_X[1] - 23, 0)
        -- favorite heart: grey outline, solid red when favorited
        f.star = CreateFrame("Button", nil, f); f.star:SetSize(18, 18); f.star:SetPoint("RIGHT", f, "LEFT", LP_X[1] - 3, 0)
        f.star.tex = f.star:CreateTexture(nil, "ARTWORK"); f.star.tex:SetAllPoints()
        f.star.paint = function(self, hover)
            if self.on then
                self.tex:SetTexture(ns.PATH .. "Media\\Heart")
                self.tex:SetVertexColor(0.92, 0.16, 0.22, 1)
            else
                self.tex:SetTexture(ns.PATH .. "Media\\" .. (hover and "Heart" or "HeartOutline"))
                if hover then self.tex:SetVertexColor(0.92, 0.16, 0.22, 0.55) else self.tex:SetVertexColor(0.75, 0.75, 0.78, 0.85) end
            end
        end
        f.star:SetScript("OnEnter", function(self)
            self:paint(true)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.on and "Remove from favorites" or "Add to favorites")
            GameTooltip:Show()
        end)
        f.star:SetScript("OnLeave", function(self) self:paint(false); GameTooltip:Hide() end)
        -- remove
        f.del = CreateFrame("Button", nil, f); f.del:SetSize(16, 16); f.del:SetPoint("RIGHT", f, "RIGHT", -4, 0)
        f.del.t = Th:Text(f.del, 12, "muted", "CENTER"); f.del.t:SetAllPoints(); f.del.t:SetText("x")
        f.del:SetScript("OnEnter", function(self)
            self.t:SetTextColor(0.9, 0.35, 0.35)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Remove from this list")
            GameTooltip:AddLine("Clears the loot history kept for this player. Their roll luck stays. They come back if you loot with them again.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        f.del:SetScript("OnLeave", function(self) Th:Style(self.t, nil, "muted"); GameTooltip:Hide() end)
        f.c = {}
        for i = 1, 5 do
            local t = Th:Text(f, 11, i == 5 and "muted" or "text", i == 1 and "LEFT" or "RIGHT")
            if i == 1 then t:SetPoint("LEFT", LP_X[1], 0); t:SetPoint("RIGHT", f, "RIGHT", LP_R[2] - 80, 0); t:SetWordWrap(false)
            else t:SetPoint("RIGHT", f, "RIGHT", LP_R[i], 0) end
            f.c[i] = t
        end
        return f
    end)
    w:SetParent(parent)
    local r = it.r
    local me = r.name == (UnitName and UnitName("player"))
    w.rank:SetText(it.rank .. ".")
    w.star.on = r.fav
    w.star:paint(false)
    w.star:SetScript("OnClick", function()
        ns.Rolls:ToggleFavorite(r.name)
        Hub:Render()
    end)
    w.del:SetScript("OnClick", function()
        local function forget() ns.Rolls:ForgetLoot(r.name); Hub:Render() end
        if ns.LuckMeter and ns.LuckMeter.Confirm then
            ns.LuckMeter:Confirm(("Take |cffffffff%s|r off the list?\nClears the %s of loot history kept for them. Their roll luck stays."):format(r.name, gold(r.value)),
                { { "Remove", forget }, { "Cancel" } }, _G.WoWForDummiesHub)
        else forget() end
    end)
    w.c[1]:SetText(r.name .. (me and " |cff999999(you)|r" or "") .. ((r.guild and Hub.lootPlayerShow ~= "guild") and " |cff40ff40<guild>|r" or ""))
    w.c[1]:SetTextColor(classColor(r.class))
    if r.none then
        w.c[2]:SetText("|cff666666no loot yet|r"); w.c[3]:SetText(""); w.c[4]:SetText(""); w.c[5]:SetText("")
    else
        w.c[2]:SetText(gold(r.value)); w.c[2]:SetTextColor(Th:Color("accentHi"))
        w.c[3]:SetText(tostring(r.items)); w.c[4]:SetText(tostring(math.max(1, r.runs or 0)))
        w.c[5]:SetText(r.last and ago(r.last) or "")
    end
    w.del:SetShown(not r.none)
    w:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(r.name)
        GameTooltip:AddDoubleLine("Looted", gold(r.value), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("Items", tostring(r.items), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("Runs together", tostring(math.max(1, r.runs or 0)), 0.8, 0.8, 0.8, 1, 1, 1)
        if r.first then GameTooltip:AddDoubleLine("First seen", ago(r.first), 0.8, 0.8, 0.8, 1, 1, 1) end
        if r.best and #r.best > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Best drops", Th:Color("accent"))
            for _, b in ipairs(r.best) do
                GameTooltip:AddDoubleLine((b.l or "?") .. ((b.n or 1) > 1 and (" x" .. b.n) or ""), gold(b.v), 1, 1, 1, 1, 1, 1)
            end
        end
        GameTooltip:Show()
    end)
    w:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return w, 22
end

function B.itemrow(parent, it)
    local w = acquire("itemrow", function()
        local f = CreateFrame("Frame", nil, parent)
        f.hl = Th:Hover(f)
        f:EnableMouse(true)
        f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(18, 18); f.icon:SetPoint("LEFT", 4, 0)
        f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        f.name = Th:Text(f, 11, "none"); f.name:SetPoint("LEFT", f.icon, "RIGHT", 6, 0); f.name:SetWidth(260); f.name:SetWordWrap(false)
        f.who = Th:Text(f, 10, "muted"); f.who:SetPoint("LEFT", 300, 0); f.who:SetWidth(150); f.who:SetWordWrap(false)
        f.value = Th:Text(f, 11, "text", "RIGHT"); f.value:SetPoint("RIGHT", -6, 0)
        return f
    end)
    w:SetParent(parent)
    local e = it.e
    local info = ns:ItemInfo(e.id)
    local q = (info and info.quality) or 1
    local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    w.icon:SetTexture(C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
    w.name:SetText(((info and info.name) or ("item:" .. e.id)) .. (e.n > 1 and ("  |cff999999x" .. e.n .. "|r") or ""))
    if qc then w.name:SetTextColor(qc.r, qc.g, qc.b) else w.name:SetTextColor(Th:Color("text")) end
    local names = {}
    for n in pairs(e.who) do names[#names + 1] = n end
    table.sort(names)
    w.who:SetText(table.concat(names, ", ") .. (e.bound and "  (bound)" or ""))
    w.value:SetText(gold(e.value))
    w:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(e.id)
        GameTooltip:AddDoubleLine("Value here", gold(e.value), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:Show()
    end)
    w:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return w, 22
end

-- Segmented page tabs (stored in Hub[it.key])
function B.segtabs(parent, it)
    local w = acquire("segtabs", function()
        local f = CreateFrame("Frame", nil, parent)
        f.b = {}
        return f
    end)
    w:SetParent(parent)
    local cur = Hub[it.key] or it.tabs[1][1]
    local x = 0
    for i, t in ipairs(it.tabs) do
        local b = w.b[i]
        if not b then b = Th:Button(w, "", 100, "button", 24); w.b[i] = b end
        b.t:SetText(t[2])
        local bw = math.max(90, #t[2] * 7 + 26)
        b:SetWidth(bw); b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, 0)
        x = x + bw + 4
        b:SetKind(cur == t[1] and "primary" or "button")
        b:SetScript("OnClick", function()
            Hub[it.key] = t[1]
            Hub.luckQuery = nil
            F.scroll = 0; F.body:ClearAllPoints(); F.body:SetPoint("TOPLEFT", 2, 0)
            Hub:Render()
        end)
        b:Show()
    end
    for i = #it.tabs + 1, #w.b do w.b[i]:Hide() end
    -- optional second group on the right (e.g. scope)
    w.r = w.r or {}
    local rt = it.right
    local rx = CONTENT_W - 4
    for i = (rt and #rt.tabs or 0), 1, -1 do
        local t = rt.tabs[i]
        local b = w.r[i]
        if not b then b = Th:Button(w, "", 100, "button", 22); w.r[i] = b end
        b.t:SetText(t[2])
        local bw = math.max(80, #t[2] * 7 + 20)
        rx = rx - bw
        b:SetWidth(bw); b:ClearAllPoints(); b:SetPoint("TOPLEFT", rx, 0)
        rx = rx - 4
        b:SetKind((Hub[rt.key] or rt.tabs[1][1]) == t[1] and "primary" or "button")
        b:SetScript("OnClick", function() Hub[rt.key] = t[1]; Hub:Render() end)
        b:Show()
    end
    for i = (rt and #rt.tabs or 0) + 1, #w.r do w.r[i]:Hide() end
    return w, 32
end

-- Search box for a list page (keeps focus while you type)
function B.searchbox(parent, it)
    local w = acquire("searchbox", function()
        local f = CreateFrame("Frame", nil, parent)
        f.box = CreateFrame("EditBox", nil, f, "BackdropTemplate")
        f.box:SetPoint("TOPLEFT", 0, 0); f.box:SetSize(260, 22)
        f.box:SetAutoFocus(false)
        Th:Paint(f.box, "input"); Th:Style(f.box, 11, "text"); f.box:SetTextInsets(7, 7, 0, 0)
        f.box.hint = Th:Text(f.box, 11, "muted"); f.box.hint:SetPoint("LEFT", 8, 0)
        f.box:SetScript("OnTextChanged", function(self, user)
            self.hint:SetShown((self:GetText() or "") == "")
            if user == false then return end
            Hub[f.qkey or "luckQuery"] = self:GetText() or ""
            Hub:Render()
            if self.wasFocused ~= false then self:SetFocus() end
        end)
        f.box:SetScript("OnEditFocusGained", function(self) self.wasFocused = true end)
        f.box:SetScript("OnEditFocusLost", function(self) self.wasFocused = false end)
        f.box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
        f.box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        f.sort = Th:Button(f, "", 150, "button", 22); f.sort:SetPoint("LEFT", f.box, "RIGHT", 8, 0)
        f.sort:SetScript("OnClick", function() Hub.luckAsc = not Hub.luckAsc; Hub:Render() end)
        return f
    end)
    w:SetParent(parent)
    w.qkey = it.qkey or "luckQuery"
    local q = Hub[w.qkey] or ""
    if (w.box:GetText() or "") ~= q then w.box:SetText(q) end
    w.box.hint:SetText(it.hint or "Search")
    w.box.hint:SetShown(q == "")
    w.sort:SetShown(not it.noSort)
    w.sort.t:SetText(Hub.luckAsc and "MMR: lowest first" or "MMR: highest first")
    return w, 30
end

local PCOL = { name = 6, mmr = 270, tier = 280, luck = 450, rolls = 540 }
function B.phead(parent, it)
    local w = acquire("phead", function()
        local f = CreateFrame("Frame", nil, parent)
        f.name = Th:Text(f, 10, "muted"); f.name:SetPoint("LEFT", PCOL.name, 0)
        f.mmr = Th:Text(f, 10, "muted", "RIGHT"); f.mmr:SetPoint("RIGHT", f, "LEFT", PCOL.mmr, 0); f.mmr:SetText("Luck MMR")
        f.luck = Th:Text(f, 10, "muted", "RIGHT"); f.luck:SetPoint("RIGHT", f, "LEFT", PCOL.luck, 0); f.luck:SetText("Luck")
        f.rolls = Th:Text(f, 10, "muted", "RIGHT"); f.rolls:SetPoint("RIGHT", f, "LEFT", PCOL.rolls, 0); f.rolls:SetText("Rolls")
        return f
    end)
    w:SetParent(parent)
    w.name:SetText(it.count .. (it.count == 1 and " player" or " players"))
    return w, 18
end

local function pctTxt(p)
    if not p then return "|cff777777--|r" end
    local v = math.floor(p * 100 + 0.5)
    local lab, lc = ns.Rolls:Label(p)
    return ("|cff%02x%02x%02x%d%%|r"):format(math.floor(lc[1] * 255), math.floor(lc[2] * 255), math.floor(lc[3] * 255), math.max(1, math.min(99, v)))
end

function B.prow(parent, it)
    local w = acquire("prow", function()
        local f = CreateFrame("Frame", nil, parent)
        f:EnableMouse(true)
        f.hl = Th:Hover(f)
        f.bar = f:CreateTexture(nil, "BACKGROUND"); f.bar:SetPoint("TOPLEFT"); f.bar:SetPoint("BOTTOMLEFT")
        f.bar:SetTexture("Interface\\Buttons\\WHITE8x8")
        f.me = f:CreateTexture(nil, "ARTWORK"); f.me:SetPoint("TOPLEFT"); f.me:SetPoint("BOTTOMLEFT"); f.me:SetWidth(2)
        f.name = Th:Text(f, 12, "none"); f.name:SetPoint("LEFT", PCOL.name + 4, 0); f.name:SetWidth(200); f.name:SetWordWrap(false)
        f.mmr = Th:Text(f, 13, "text", "RIGHT"); f.mmr:SetPoint("RIGHT", f, "LEFT", PCOL.mmr, 0)
        f.tier = Th:Text(f, 10, "none"); f.tier:SetPoint("LEFT", PCOL.tier, 0); f.tier:SetWidth(110); f.tier:SetWordWrap(false)
        f.luck = Th:Text(f, 11, "text", "RIGHT"); f.luck:SetPoint("RIGHT", f, "LEFT", PCOL.luck, 0)
        f.rolls = Th:Text(f, 11, "dim", "RIGHT"); f.rolls:SetPoint("RIGHT", f, "LEFT", PCOL.rolls, 0)
        return f
    end)
    w:SetParent(parent)
    local r = it.r
    w.name:SetText(r.name .. (r.me and (" " .. Th.AC() .. "(you)|r") or ""))
    w.name:SetTextColor(classColor(r.class))
    w.me:SetColorTexture(A[1], A[2], A[3], r.me and 1 or 0)
    local MMR = ns.MMR
    if r.mmr and MMR then
        local tier, tc = MMR:Tier(r.mmr)
        w.mmr:SetText(tostring(r.mmr)); w.mmr:SetTextColor(tc[1], tc[2], tc[3])
        w.tier:SetText(tier .. (r.src == "seen" and " |cff888888(est.)|r" or "")); w.tier:SetTextColor(tc[1], tc[2], tc[3])
        local frac = math.max(0.02, math.min(1, (r.mmr - 1100) / 800))
        w.bar:SetWidth(math.max(2, (CONTENT_W - 4) * frac)); w.bar:SetVertexColor(tc[1], tc[2], tc[3], 0.14); w.bar:Show()
    else
        w.mmr:SetText("|cff777777--|r"); w.tier:SetText("|cff777777no rating yet|r"); w.bar:Hide()
    end
    w.luck:SetText(pctTxt(r.luck))
    w.rolls:SetText(tostring(r.n or 0))
    w:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(r.name, classColor(r.class))
        if MMR then for _, l in ipairs((MMR:Lines(r.name))) do GameTooltip:AddDoubleLine(l[1], l[2], 0.83, 0.64, 0.30) end end
        if r.luck then GameTooltip:AddDoubleLine("Luck (all time)", pctTxt(r.luck) .. " · " .. (ns.Rolls:Label(r.luck)), 0.8, 0.8, 0.8, 1, 1, 1) end
        if r.sessLuck then GameTooltip:AddDoubleLine("Luck this session", pctTxt(r.sessLuck), 0.8, 0.8, 0.8, 1, 1, 1) end
        GameTooltip:AddDoubleLine("Rolls seen", tostring(r.n or 0), 0.8, 0.8, 0.8, 1, 1, 1)
        if not r.mmr then GameTooltip:AddLine("Needs " .. (ns.Rolls.MIN_ROLLS or 5) .. "+ rolls, or the addon, for a rating.", 0.55, 0.55, 0.6, true) end
        GameTooltip:Show()
    end)
    w:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return w, 24
end

-- Your luck at a glance: MMR, this session, this character
function B.luckcards(parent)
    local w = acquire("luckcards", function()
        local f = CreateFrame("Frame", nil, parent)
        f.cards = {}
        local cw = (CONTENT_W - 4 - 20) / 3
        for i = 1, 3 do
            local c = CreateFrame("Frame", nil, f, "BackdropTemplate")
            Th:Paint(c, "panel")
            c:SetSize(cw, 104); c:SetPoint("TOPLEFT", (i - 1) * (cw + 10), 0)
            c.label = Th:Text(c, 10, "muted"); c.label:SetPoint("TOPLEFT", 12, -10)
            c.big = Th:Text(c, 20, "accentHi"); c.big:SetPoint("TOPLEFT", 12, -26)
            c.tag = Th:Text(c, 11, "none"); c.tag:SetPoint("TOPLEFT", 12, -52)
            c.l1 = Th:Text(c, 10, "dim"); c.l1:SetPoint("TOPLEFT", 12, -70); c.l1:SetWidth(cw - 20); c.l1:SetWordWrap(false)
            c.l2 = Th:Text(c, 10, "dim"); c.l2:SetPoint("TOPLEFT", 12, -84); c.l2:SetWidth(cw - 20); c.l2:SetWordWrap(false)
            f.cards[i] = c
        end
        return f
    end)
    w:SetParent(parent)
    local R, MMR = ns.Rolls, ns.MMR
    local me = UnitName("player")
    -- MMR
    local c = w.cards[1]
    c.label:SetText("LUCK MMR")
    local av = MMR and MMR:Get(me, "account")
    local cv = MMR and MMR:Get(me, "char")
    local v = cv or av
    if v then
        local tier, tc = MMR:Tier(v)
        c.big:SetText(tostring(v)); c.tag:SetText(tier); c.tag:SetTextColor(tc[1], tc[2], tc[3])
    else
        c.big:SetText("--"); c.tag:SetText("turned off"); c.tag:SetTextColor(Th:Color("muted"))
    end
    c.l1:SetText(av and ("Account: " .. av) or "")
    c.l2:SetText(cv and ("This character: " .. cv) or "")
    local function fill(card, label, scope)
        card.label:SetText(label)
        local st = R:Scope(scope)[me]
        local sm = st and R:Summary(st)
        if sm and sm.overallP then
            local lab, lc = R:Label(sm.overallP)
            card.big:SetText(math.max(1, math.min(99, math.floor(sm.overallP * 100 + 0.5))) .. "%")
            card.tag:SetText(lab); card.tag:SetTextColor(lc[1], lc[2], lc[3])
        else
            card.big:SetText("--"); card.tag:SetText(sm and ("needs " .. R.MIN_ROLLS .. "+ rolls") or "no rolls yet"); card.tag:SetTextColor(Th:Color("muted"))
        end
        card.l1:SetText(("%d rolls"):format(sm and sm.n or 0))
        card.l2:SetText(sm and sm.contests > 0 and ("Won %d of %d contested (fair %.1f)"):format(sm.wins, sm.contests, sm.exp) or "")
    end
    fill(w.cards[2], "THIS SESSION", "dungeon")
    fill(w.cards[3], "THIS CHARACTER", "character")
    return w, 110
end

-- Theme cards: a little painted sample of each look
function B.looks(parent)
    local w = acquire("looks", function()
        local f = CreateFrame("Frame", nil, parent)
        f.cards = {}
        local cw = (CONTENT_W - 4 - 3 * 8) / 4
        for i, key in ipairs(Th.ORDER) do
            local c = CreateFrame("Button", nil, f, "BackdropTemplate")
            c:SetSize(cw, 86); c:SetPoint("TOPLEFT", (i - 1) * (cw + 8), 0)
            c:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
            c.bar = c:CreateTexture(nil, "ARTWORK"); c.bar:SetPoint("TOPLEFT", 8, -10); c.bar:SetSize(cw - 16, 3)
            c.l1 = c:CreateTexture(nil, "ARTWORK"); c.l1:SetPoint("TOPLEFT", 8, -20); c.l1:SetSize(cw * 0.6, 4)
            c.l2 = c:CreateTexture(nil, "ARTWORK"); c.l2:SetPoint("TOPLEFT", 8, -29); c.l2:SetSize(cw * 0.4, 4)
            c.name = c:CreateFontString(nil, "OVERLAY"); c.name:SetPoint("BOTTOMLEFT", 8, 22)
            c.desc = c:CreateFontString(nil, "OVERLAY"); c.desc:SetPoint("BOTTOMLEFT", 8, 7); c.desc:SetWidth(cw - 12)
            c.desc:SetJustifyH("LEFT"); c.desc:SetWordWrap(false)
            c.key = key
            c:SetScript("OnClick", function(self)
                ns.settings.theme = self.key
                Th:Refresh(); Hub:Applied("theme"); Hub:Render()
            end)
            f.cards[i] = c
        end
        return f
    end)
    w:SetParent(parent)
    local cur = ns.settings.theme or "ember"
    for _, c in ipairs(w.cards) do
        local L = Th.LOOKS[c.key]
        c:SetBackdropColor(L.bg[1], L.bg[2], L.bg[3], 1)
        local sel = c.key == cur
        local b = sel and L.accent or L.border
        c:SetBackdropBorderColor(b[1], b[2], b[3], 1)
        c.bar:SetColorTexture(L.accent[1], L.accent[2], L.accent[3], 1)
        c.l1:SetColorTexture(L.text[1], L.text[2], L.text[3], 0.8)
        c.l2:SetColorTexture(L.dim[1], L.dim[2], L.dim[3], 0.7)
        c.name:SetFont(Th:FontPath(), 12, ""); c.name:SetTextColor(L.text[1], L.text[2], L.text[3])
        c.name:SetText(L.name .. (sel and "  *" or ""))
        c.desc:SetFont(Th:FontPath(), 9, ""); c.desc:SetTextColor(L.dim[1], L.dim[2], L.dim[3])
        c.desc:SetText(L.desc)
    end
    return w, 94
end

function B.swatches(parent)
    local w = acquire("swatches", function()
        local f = CreateFrame("Frame", nil, parent)
        f.sw = {}
        for i, sw in ipairs(Th.SWATCHES) do
            local b = CreateFrame("Button", nil, f, "BackdropTemplate")
            b:SetSize(30, 30); b:SetPoint("TOPLEFT", (i - 1) * 36, 0)
            b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
            b.key, b.def = sw.key, sw
            b.mark = b:CreateFontString(nil, "OVERLAY"); b.mark:SetPoint("CENTER")
            b:SetScript("OnClick", function(self)
                ns.settings.accent = self.key
                Th:Refresh(); Hub:Applied("accent"); Hub:Render()
            end)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.def.name); GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            f.sw[i] = b
        end
        f.name = Th:Text(f, 11, "dim"); f.name:SetPoint("TOPLEFT", 0, -38)
        return f
    end)
    w:SetParent(parent)
    local cur = ns.settings.accent or "look"
    for _, b in ipairs(w.sw) do
        local c = b.def.c
        if b.key == "look" then c = Th:Look().accent
        elseif b.key == "class" then
            local _, cls = UnitClass("player")
            local cc = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
            c = cc and { cc.r, cc.g, cc.b } or { 0.8, 0.8, 0.8 }
        end
        b:SetBackdropColor(c[1], c[2], c[3], 1)
        local sel = b.key == cur
        local tc = Th.C.text
        if sel then b:SetBackdropBorderColor(tc[1], tc[2], tc[3], 1) else b:SetBackdropBorderColor(0, 0, 0, 0.6) end
        b.mark:SetFont(Th:FontPath(), 10, "OUTLINE")
        b.mark:SetText(b.key == "look" and "L" or (b.key == "class" and "C" or ""))
        b.mark:SetTextColor(1, 1, 1)
    end
    for _, sw in ipairs(Th.SWATCHES) do if sw.key == cur then w.name:SetText("Using: " .. sw.name) end end
    return w, 56
end

---------------------------------------------------------------------------
-- Search
---------------------------------------------------------------------------
local function matches(q, ...)
    for i = 1, select("#", ...) do
        local s = select(i, ...)
        if type(s) == "string" and ns:StripCodes(s):lower():find(q, 1, true) then return true end
    end
    return false
end

function Hub:Search(q)
    q = (q or ""):lower():match("^%s*(.-)%s*$")
    local items = {}
    if q == "" then return items end
    for _, p in ipairs(PAGES) do
        if p.section == "settings" then
            local ok, list = pcall(p.build, true)
            for _, it in ipairs(ok and list or {}) do
                local hit
                if it.t == "check" then hit = matches(q, it.opt.label, it.opt.desc, p.title)
                elseif it.t == "choice" or it.t == "step" or it.t == "slider" then hit = matches(q, it.label, it.desc, p.title)
                elseif it.t == "looks" then hit = matches(q, "theme look color dark light ember moonwell parchment blizzard")
                elseif it.t == "swatches" then hit = matches(q, "accent color colour class")
                end
                if hit then
                    local copy = {}
                    for k, v in pairs(it) do copy[k] = v end
                    copy.tag = p.title
                    items[#items + 1] = copy
                end
            end
        end
    end
    return items
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function navButton(parent, p, i)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(RAIL_W - 16, 26)
    b.section = p.section
    b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetAllPoints()
    b.bar = b:CreateTexture(nil, "ARTWORK"); b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT"); b.bar:SetWidth(2)
    b.hl = Th:Hover(b)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(16, 16); b.icon:SetPoint("LEFT", 9, 0)
    b.icon:SetTexture(p.icon); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.t = Th:Text(b, 12, "dim"); b.t:SetPoint("LEFT", b.icon, "RIGHT", 8, 0); b.t:SetText(p.title)
    b.key = p.key
    b:SetScript("OnClick", function(self) Hub:Open(self.key) end)
    return b
end

local function build()
    F = CreateFrame("Frame", "WoWForDummiesHub", UIParent, "BackdropTemplate")
    F:SetSize(W, H)
    F:SetPoint("CENTER")
    F:SetFrameStrata("DIALOG")
    F:SetToplevel(true)
    F:EnableMouse(true)
    F:SetMovable(true)
    F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving)
    F:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        ns.settings.hubPos = { p, rp, x, y }
    end)
    F:SetClampedToScreen(true)
    Th:Window(F)
    if UISpecialFrames then table.insert(UISpecialFrames, "WoWForDummiesHub") end

    -- rail
    F.rail = CreateFrame("Frame", nil, F, "BackdropTemplate")
    F.rail:SetPoint("TOPLEFT", 1, -1); F.rail:SetPoint("BOTTOMLEFT", 1, 1); F.rail:SetWidth(RAIL_W)
    Th:Paint(F.rail, "rail")
    F.logo = F.rail:CreateTexture(nil, "ARTWORK"); F.logo:SetSize(32, 32); F.logo:SetPoint("TOPLEFT", 10, -9); F.logo:SetTexture(ns.LOGO)
    F.brand = Th:Text(F.rail, 15, "accent"); F.brand:SetPoint("TOPLEFT", 48, -12); F.brand:SetText("Forgewise")
    F.ver = Th:Text(F.rail, 10, "muted"); F.ver:SetPoint("TOPLEFT", F.brand, "BOTTOMLEFT", 0, -3)
    F.ver:SetText("v" .. (ns.version or "") .. "  ·  /fw")

    -- Dashboard | Settings
    F.modes = {}
    local mw = (RAIL_W - 24) / 2
    for i, m in ipairs({ { "info", "Dashboard" }, { "settings", "Settings" } }) do
        local b = Th:Button(F.rail, m[2], mw, "button", 24)
        b:SetPoint("TOPLEFT", 10 + (i - 1) * (mw + 4), -54)
        b.mode = m[1]
        b:SetScript("OnClick", function() Hub:Open(lastPage[m[1]]) end)
        F.modes[i] = b
    end

    F.search = CreateFrame("EditBox", nil, F.rail, "BackdropTemplate")
    F.search:SetSize(RAIL_W - 20, 22); F.search:SetPoint("TOPLEFT", 10, -86)
    F.search:SetAutoFocus(false)
    Th:Paint(F.search, "input")
    Th:Style(F.search, 11, "text"); F.search:SetTextInsets(7, 7, 0, 0)
    F.search.hint = Th:Text(F.search, 11, "muted"); F.search.hint:SetPoint("LEFT", 8, 0); F.search.hint:SetText("Search settings")
    F.search:SetScript("OnTextChanged", function(self)
        query = self:GetText() or ""
        F.search.hint:SetShown(query == "" and not self:HasFocus())
        Hub:Render()
    end)
    F.search:SetScript("OnEditFocusGained", function() F.search.hint:Hide() end)
    F.search:SetScript("OnEditFocusLost", function(self) F.search.hint:SetShown((self:GetText() or "") == "") end)
    F.search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    F.search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    F.nav = {}
    for i, p in ipairs(PAGES) do F.nav[i] = navButton(F.rail, p, i) end
    F.section = Th:Text(F.rail, 10, "muted"); F.section:SetPoint("TOPLEFT", 14, -118)

    F.foot = Th:Text(F.rail, 10, "muted"); F.foot:SetPoint("BOTTOMLEFT", 14, 12); F.foot:SetWidth(RAIL_W - 24)
    F.foot:SetJustifyV("BOTTOM"); F.foot:SetWordWrap(true)
    F.foot:SetText("")

    -- content
    F.close = Th:Close(F)
    F.title = Th:Text(F, 18, "text"); F.title:SetPoint("TOPLEFT", RAIL_W + 20, -16)
    F.intro = Th:Text(F, 11, "dim"); F.intro:SetPoint("TOPLEFT", RAIL_W + 20, -42); F.intro:SetWidth(CONTENT_W)
    F.intro:SetJustifyV("TOP"); F.intro:SetWordWrap(true)
    F.clip = CreateFrame("Frame", nil, F)
    F.clip:SetPoint("TOPLEFT", RAIL_W + 18, -70); F.clip:SetPoint("BOTTOMRIGHT", -12, 30)
    F.clip:SetClipsChildren(true)
    F.body = CreateFrame("Frame", nil, F.clip)
    F.body:SetWidth(CONTENT_W); F.body:SetHeight(10)
    F.body:SetPoint("TOPLEFT", 2, 0)
    F.scroll = 0
    F.clip:EnableMouseWheel(true)
    F.clip:SetScript("OnMouseWheel", function(_, d)
        local maxS = math.max(0, (F.bodyH or 0) - (F.clip:GetHeight() or 0) + 8)
        F.scroll = math.max(0, math.min(maxS, F.scroll - d * 40))
        F.body:ClearAllPoints(); F.body:SetPoint("TOPLEFT", 2, F.scroll)
    end)
    F.empty = Th:Text(F.body, 12, "dim"); F.empty:SetPoint("TOPLEFT", 4, -8)
    F:SetScript("OnShow", function() Hub:Render() end)
    F:Hide()

    -- bottom bar: lock size + resize grip (bottom-right), like most addon windows
    F:SetResizable(true)
    if F.SetResizeBounds then F:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
    elseif F.SetMinResize then F:SetMinResize(MIN_W, MIN_H); F:SetMaxResize(MAX_W, MAX_H) end
    F.grip = CreateFrame("Button", nil, F)
    F.grip:SetSize(16, 16); F.grip:SetPoint("BOTTOMRIGHT", -3, 3)
    F.grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    F.grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    F.grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    F.grip:SetScript("OnMouseDown", function(_, btn)
        if btn == "LeftButton" and not ns.settings.hubLocked then F.sizing = true; F:StartSizing("BOTTOMRIGHT") end
    end)
    F.grip:SetScript("OnMouseUp", function()
        if not F.sizing then return end
        F.sizing = false
        F:StopMovingOrSizing()
        ns.settings.hubSize = { math.floor(F:GetWidth() + 0.5), math.floor(F:GetHeight() + 0.5) }
        local p, _, rp, x, y = F:GetPoint()
        ns.settings.hubPos = { p, rp, x, y }
        Hub:Relayout()
    end)
    F.grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT"); GameTooltip:SetText("Drag to resize"); GameTooltip:Show()
    end)
    F.grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    F:SetScript("OnSizeChanged", function()
        if F.sizing then ns:Debounce("hubResize", 0.15, function() Hub:Relayout() end) end
    end)
    F.lock = Th:Button(F, "", 96, "button", 20)
    F.lock:SetPoint("BOTTOMRIGHT", -24, 4)
    F.lock:SetScript("OnClick", function()
        ns.settings.hubLocked = not ns.settings.hubLocked
        Hub:UpdateLock()
    end)
    F.lock:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:SetText(ns.settings.hubLocked and "Size locked" or "Size unlocked")
        GameTooltip:AddLine("Lock the window's size so it can't be resized by accident. Right-click the button to reset the size.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    F.lock:HookScript("OnLeave", function() GameTooltip:Hide() end)
    F.lock:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    F.lock:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            ns.settings.hubSize = nil
            F:SetSize(W, H)
            Hub:Relayout()
        else
            ns.settings.hubLocked = not ns.settings.hubLocked
            Hub:UpdateLock()
        end
    end)

    local pos = ns.settings.hubPos
    if pos then F:ClearAllPoints(); F:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) end
    local sz = ns.settings.hubSize
    if sz then F:SetSize(math.max(MIN_W, math.min(MAX_W, sz[1])), math.max(MIN_H, math.min(MAX_H, sz[2]))) end
    Hub:Relayout(true)
    Hub:UpdateLock()
end

function Hub:UpdateLock()
    if not F then return end
    local locked = ns.settings.hubLocked
    F.lock.t:SetText(locked and "Size: locked" or "Size: unlocked")
    F.grip:SetShown(not locked)
end

-- New width: widgets are built for a width, so rebuild them for the new one.
function Hub:Relayout(quiet)
    if not F then return end
    CONTENT_W = math.floor(F:GetWidth() - RAIL_W - 36)
    SL_W = CONTENT_W - 4 - 12 - 2 * 26 - 12
    CH_W = CONTENT_W - 4
    F.intro:SetWidth(CONTENT_W)
    F.body:SetWidth(CONTENT_W)
    releaseAll()
    for _, list in pairs(pools) do
        for _, w in ipairs(list) do w:Hide(); w:SetParent(nil) end
        wipe(list)
    end
    F.scroll = 0
    F.body:ClearAllPoints(); F.body:SetPoint("TOPLEFT", 2, 0)
    if not quiet then Hub:Render() end
end

function Hub:Render()
    if not F or not F:IsShown() then return end
    releaseAll()
    local searching = query ~= ""
    -- section: searching always means settings
    local cp = pageByKey(current)
    local section = searching and "settings" or (cp and cp.section) or "info"
    for _, b in ipairs(F.modes) do b:SetKind(b.mode == section and "primary" or "button") end
    F.section:SetText(section == "info" and "TRACKING" or "SETTINGS")
    F.foot:SetText(section == "settings" and "Changes save as you go." or "")
    local slot = 0
    for _, b in ipairs(F.nav) do
        if b.section == section then
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", 8, -134 - slot * 28); b:Show()
            slot = slot + 1
        else
            b:Hide()
        end
    end
    -- rail selection
    for _, b in ipairs(F.nav) do
        local on = not searching and b.key == current
        local sc = Th.C.selected
        b.sel:SetColorTexture(sc[1], sc[2], sc[3], on and (sc[4] or 0.16) or 0)
        b.bar:SetColorTexture(A[1], A[2], A[3], on and 1 or 0)
        Th:Style(b.t, nil, on and "accentHi" or "dim")
    end
    local items, p
    if searching then
        items = Hub:Search(query)
        F.title:SetText("Search")
        F.intro:SetText(#items == 0 and "" or (#items .. (#items == 1 and " setting" or " settings") .. " matching \"" .. query .. "\""))
    else
        p = pageByKey(current) or PAGES[1]
        local ok, list = pcall(p.build)
        items = ok and list or { { t = "text", text = "This page couldn't be built: " .. tostring(list) } }
        F.title:SetText(p.title)
        F.intro:SetText(p.intro or "")
    end
    F.empty:SetText(searching and #items == 0 and ("Nothing matches \"" .. query .. "\". Try a word like sound, tooltip or glow.") or "")
    local y = 0
    for _, it in ipairs(items) do
        local fn = B[it.t]
        if fn then
            local w, h = fn(F.body, it)
            w:ClearAllPoints()
            w:SetPoint("TOPLEFT", F.body, "TOPLEFT", 0, -y)
            w:SetWidth(CONTENT_W - 4)
            w:SetHeight(h)
            y = y + h + 4
        end
    end
    F.bodyH = y
    F.body:SetHeight(math.max(10, y))
    F.items = items
end

function Hub:Current() return current end

function Hub:Open(key)
    if key == "appearance" then key = "general" end -- Appearance now lives at the top of General
    if not F then build() end
    if key and pageByKey(key) then
        if key ~= current then F.scroll = 0; F.body:ClearAllPoints(); F.body:SetPoint("TOPLEFT", 2, 0) end
        current = key
        lastPage[pageByKey(key).section or "info"] = key
        if query ~= "" then F.search:SetText(""); query = "" end
    end
    if F:IsShown() then Hub:Render() else F:Show() end
    F:Raise()
end

function Hub:Hide() if F then F:Hide() end end
function Hub:IsShown() return F and F:IsShown() end
function Hub:Toggle(key)
    if F and F:IsShown() and (not key or key == current) then F:Hide() else Hub:Open(key or "home") end
end
function Hub:Current() return current, query end
function Hub:Widgets() return active end
function Hub:SetQuery(q)
    if not F then build() end
    F.search:SetText(q or "")
    query = q or ""
    if not F:IsShown() then F:Show() end
    Hub:Render()
end

-- keep the open page in step with theme changes
Th:OnChange(function() if F and F:IsShown() and not Hub.dragging then Hub:Render() end end)

ns:WhenReady(function()
    for _, p in ipairs((ns.Setup and ns.Setup.PAGES) or {}) do
        for _, o in ipairs(p.options or {}) do OPT_BY_KEY[o.key] = o end
    end
end)

---------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------
local MB
local function placeMinimap()
    if not MB or not Minimap then return end
    local angle = math.rad(ns.settings.minimapAngle or 200)
    local r = (Minimap:GetWidth() or 140) / 2 + 10
    MB:ClearAllPoints()
    MB:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

function Hub:UpdateMinimap()
    if ns.settings.minimap == false then if MB then MB:Hide() end return end
    if not Minimap then return end
    if not MB then
        MB = CreateFrame("Button", "WoWForDummiesMinimapButton", Minimap)
        MB:SetSize(31, 31)
        MB:SetFrameStrata("MEDIUM"); MB:SetFrameLevel(8)
        MB:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        MB:RegisterForDrag("LeftButton")
        MB:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        local bg = MB:CreateTexture(nil, "BACKGROUND"); bg:SetSize(20, 20); bg:SetPoint("CENTER")
        bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
        MB.icon = MB:CreateTexture(nil, "ARTWORK"); MB.icon:SetSize(18, 18); MB.icon:SetPoint("CENTER")
        MB.icon:SetTexture(ns.ICON); MB.icon:SetSize(21, 21)
        local border = MB:CreateTexture(nil, "OVERLAY"); border:SetSize(53, 53); border:SetPoint("TOPLEFT")
        border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        MB:SetScript("OnClick", function(_, btn)
            if btn == "RightButton" then Hub:MinimapMenu(MB)
            else Hub:Toggle() end
        end)
        MB:SetScript("OnDragStart", function(self)
            self:SetScript("OnUpdate", function()
                local mx, my = Minimap:GetCenter()
                local cx, cy = GetCursorPosition()
                local sc = Minimap:GetEffectiveScale()
                if mx and cx then
                    ns.settings.minimapAngle = math.deg((math.atan2 or math.atan)(cy / sc - my, cx / sc - mx)) % 360
                    placeMinimap()
                end
            end)
        end)
        MB:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
        MB:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText("Forgewise")
            GameTooltip:AddLine("Left-click: open", 1, 1, 1)
            GameTooltip:AddLine("Right-click: session loot / luck meter on or off", 1, 1, 1)
            GameTooltip:AddLine("Drag: move", 0.7, 0.7, 0.7)
            if ns.Wealth and ns.settings.wealth ~= false then
                local ok, ch, ac = pcall(function() return ns.Wealth:Summary(), ns.Wealth:Account() end)
                if ok then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddDoubleLine(ch.name or "Character", gold(ch.total), 0.8, 0.8, 0.8, 1, 1, 1)
                    GameTooltip:AddDoubleLine("Account", gold(ac.total), 0.8, 0.8, 0.8, 1, 0.88, 0.62)
                end
            end
            GameTooltip:Show()
        end)
        MB:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    placeMinimap()
    MB:Show()
end

-- Right-click menu: on/off for the small on-screen windows
Hub.MINIMAP_MENU = {
    { label = "Session loot",
      get = function() return ns.LootTracker and ns.LootTracker:Enabled() end,
      set = function(on) if ns.LootTracker then ns.LootTracker:SetShown(on) end end },
    { label = "Loot rolls",
      get = function() return ns.RollWatch and ns.RollWatch:Enabled() end,
      set = function(on) if ns.RollWatch then ns.RollWatch:SetShown(on) end end },
    { label = "Luck meter",
      get = function() return ns.LuckMeter and ns.LuckMeter:IsShown() and true or false end,
      set = function(on)
          local M = ns.LuckMeter
          if M and (M:IsShown() and true or false) ~= on then M:Toggle() end
      end },
}
local function menuChanged() ns.settingsVersion = (ns.settingsVersion or 0) + 1; if Hub:IsShown() then Hub:Render() end end

local MM   -- fallback menu when the client has no MenuUtil
function Hub:MinimapMenu(owner)
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, root)
            root:CreateTitle("Forgewise")
            for _, it in ipairs(Hub.MINIMAP_MENU) do
                root:CreateCheckbox(it.label, function() return it.get() end, function() it.set(not it.get()); menuChanged() end)
            end
        end)
        return
    end
    if not MM then
        MM = CreateFrame("Frame", "ForgewiseMinimapMenu", UIParent, "BackdropTemplate")
        MM:SetFrameStrata("DIALOG"); MM:SetClampedToScreen(true); MM:EnableMouse(true)
        Th:Window(MM, { kind = "popup" })
        MM.rows = {}
        for i, it in ipairs(Hub.MINIMAP_MENU) do
            local r = CreateFrame("Button", nil, MM)
            r:SetSize(140, 20); r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 20)
            r.box = Th:Check(r); r.box:SetPoint("LEFT", 2, 0)
            r.t = Th:Text(r, 12, "text"); r.t:SetPoint("LEFT", r.box, "RIGHT", 6, 0); r.t:SetText(it.label)
            r:SetScript("OnClick", function() it.set(not it.get()); menuChanged(); Hub:MinimapMenu() end)
            MM.rows[i] = r
        end
        MM:SetSize(152, 12 + #Hub.MINIMAP_MENU * 20)
        MM:SetScript("OnLeave", function(self)
            C_Timer.After(1.5, function() if self:IsShown() and not self:IsMouseOver() then self:Hide() end end)
        end)
    end
    for i, it in ipairs(Hub.MINIMAP_MENU) do
        local r = MM.rows[i]
        if r.box.Set then r.box:Set(it.get() and true or false, true) end
    end
    if owner then MM:ClearAllPoints(); MM:SetPoint("TOPRIGHT", owner, "BOTTOMLEFT", 0, 0) end
    MM:Show()
end

ns:WhenReady(function() Hub:UpdateMinimap() end)

---------------------------------------------------------------------------
-- Key bindings (Bindings.xml calls this)
---------------------------------------------------------------------------
BINDING_HEADER_WOWFORDUMMIES = "Forgewise"
BINDING_NAME_WOWFORDUMMIES_HUB = "Open Forgewise"
BINDING_NAME_WOWFORDUMMIES_LUCK = "Toggle the luck meter"
BINDING_NAME_WOWFORDUMMIES_DROPS = "Drops for your target"
BINDING_NAME_WOWFORDUMMIES_FIND = "Find which mobs drop an item"
BINDING_NAME_WOWFORDUMMIES_LIST = "Profession list"

function WoWForDummies_Bind(what)
    if what == "hub" then Hub:Toggle()
    elseif what == "luck" then if ns.LuckMeter then ns.LuckMeter:Toggle() end
    elseif what == "drops" then if ns.DropsUI then ns.DropsUI:Toggle() end
    elseif what == "find" then if ns.DropsUI then ns.DropsUI:ToggleSearch(true) end
    elseif what == "list" then if ns.UI then ns.UI:Toggle() end
    end
end
