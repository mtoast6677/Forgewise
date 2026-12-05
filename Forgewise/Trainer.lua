-- Forgewise: profession trainer integration
--
--  * BLUE glow (Addon pick): the best skill-up you can learn here right now.
--      1) If the recipe is cached with prices: lowest net cost per skill point.
--      2) Otherwise: the newest recipe you qualify for (its skill requirement is
--         closest to your skill, so it's the most likely to be orange), then cheapest.
--  * GOLD glow: recipes you'll almost certainly want anyway - they make materials
--    for your other recipes (smelting, bolts of cloth, runed rods, cured hides,
--    blasting powder...), detected by name and by your cached recipes.
--  * A bar under the trainer window explains the pick.
--  * /fw trainer prints what it found, for troubleshooting.
local _, ns = ...
local T = {}
ns.Trainer = T

---------------------------------------------------------------------------
-- "Always train" detection
---------------------------------------------------------------------------
local ESSENTIAL_PATTERNS = {
    "^Smelt ",              -- Mining: every smelt
    "^Bolt of .+",          -- Tailoring: Bolt of Linen/Woolen/Silk/Mageweave/Runecloth
    "^Runed .+ Rod$",       -- Enchanting rods
    "^Cured .+ Hide$",      -- Leatherworking hides
    " Leather$",            -- Leatherworking: Light/Medium/Heavy/Thick/Rugged Leather
    "Blasting Powder$",     -- Engineering
    "^.+ Bolt$",            -- Engineering: Bronze/Mithril/Thorium bolts... (filtered below)
    "^.+ Tube$",            -- Engineering: Copper/Bronze/Mithril/Thorium tubes
    "^Enchanted .+ Bar$",   -- Enchanting/Alchemy bars
    "^Imbued Vial$", "^Leaded Vial$", "^Crystal Vial$", "^Empty Vial$",
    "^Spool of .+",         -- Forever-style thread recipes, if present
}
-- " Bolt$" would also hit e.g. "Lightning Bolt" style names in other professions;
-- only accept it for Engineering.
local PATTERN_PROF = { ["^.+ Bolt$"] = "Engineering", ["^.+ Tube$"] = "Engineering", [" Leather$"] = "Leatherworking" }

local function reagentSet(profName)
    local set = {}
    local prof = ns.char.professions[profName]
    for _, r in pairs(prof and prof.recipes or {}) do
        for _, rg in ipairs(r.reagents or {}) do set[rg.id] = true end
    end
    return set
end

local function recipeByName(profName)
    local map = {}
    local prof = ns.char.professions[profName]
    for id, r in pairs(prof and prof.recipes or {}) do
        -- duplicates by name: keep the learned one
        if r.name and (not map[r.name] or (r.learned and not map[r.name].r.learned)) then
            map[r.name] = { id = id, r = r }
        end
    end
    return map
end

local function isEssential(name, profName, cached, reagents)
    for _, p in ipairs(ESSENTIAL_PATTERNS) do
        if name:find(p) and (not PATTERN_PROF[p] or PATTERN_PROF[p] == profName) then return true, "makes a material" end
    end
    local c = cached[name]
    if c and c.r.output and reagents[c.r.output] then return true, "used in your other recipes" end
    return false
end

---------------------------------------------------------------------------
-- Trainer data
---------------------------------------------------------------------------
local function services()
    local list = {}
    if not GetNumTrainerServices then return list end
    for i = 1, GetNumTrainerServices() or 0 do
        local name, category, raw = ns:TrainerServiceInfo(i)
        if name and category ~= "header" then
            local skill, req, hasReq
            if GetTrainerServiceSkillReq then skill, req, hasReq = GetTrainerServiceSkillReq(i) end
            local cost = GetTrainerServiceCost and GetTrainerServiceCost(i) or 0
            table.insert(list, { index = i, name = name, category = category, skill = skill,
                req = tonumber(req) or 0, hasReq = hasReq, cost = cost or 0, raw = raw })
        end
    end
    return list
end

local function currentSkill(profName)
    if GetProfessions and GetProfessionInfo then
        local list = { GetProfessions() }
        for i = 1, 6 do
            local idx = list[i]
            if idx then
                local name, _, rank, maxRank = GetProfessionInfo(idx)
                if name == profName then return rank, maxRank end
            end
        end
    end
    local p = ns.char.professions[profName]
    if p then return p.skill, p.maxSkill end
end

-- Returns: { best = svc, essentials = { svc... }, prof, skill, services, cachedHits }
function T:Analyze()
    local list = services()
    local out = { services = list, essentials = {} }
    local prof
    for _, s in ipairs(list) do if s.skill and s.skill ~= "" then prof = s.skill; break end end
    out.prof = prof
    if not prof then return out end
    local skill = currentSkill(prof) or 0
    out.skill = skill

    local cached = recipeByName(prof)
    local reagents = reagentSet(prof)

    -- Status missing from the client? Infer it: known recipe = used; skill met = available.
    out.inferred = 0
    for _, s in ipairs(list) do
        if not s.category then
            local c = cached[s.name]
            if c and c.r.learned then
                s.category = "used"
            elseif s.hasReq == true or (s.req or 0) <= skill then
                s.category = "available"
            else
                s.category = "unavailable"
            end
            out.inferred = out.inferred + 1
        end
    end

    -- cached cost-per-point, where we have it
    local perPoint = {}
    local saved = ns.settings.includeLearnable
    ns.settings.includeLearnable = true
    local ok, ups = pcall(ns.GetSkillUps, ns, prof)
    ns.settings.includeLearnable = saved
    if ok then for _, e in ipairs(ups) do perPoint[e.recipe.name] = e end end

    local best, bestKey
    out.cachedHits = 0
    for _, s in ipairs(list) do
        if s.category == "available" and not ns:IsSkipped(s.name) then
            local e = perPoint[s.name]
            local c = cached[s.name]
            s.entry = e
            s.essential, s.essentialWhy = isEssential(s.name, prof, cached, reagents)
            if s.essential then table.insert(out.essentials, s) end
            -- Skip things that won't give skill (known gray).
            local gray = c and c.r.difficulty == 3
            if not gray then
                -- tier 1: priced & cached (lower per-point is better)
                -- tier 2: unknown cost: newest requirement first, then cheapest to learn
                local key
                if e then
                    out.cachedHits = out.cachedHits + 1
                    key = { 1, (ns.settings.pickUseful ~= false and not e.useful) and 1 or 0, e.perPoint or 0, s.cost }
                else
                    key = { 2, 0, -(s.req or 0), s.cost }
                end
                local better = not bestKey
                if bestKey then
                    for k = 1, 4 do
                        if key[k] ~= bestKey[k] then better = key[k] < bestKey[k]; break end
                    end
                end
                if better then best, bestKey = s, key end
            end
        end
    end
    -- Only recommend learning something if it beats what you can already craft.
    --  * priced candidate: must be cheaper per skill point than your best known skill-up
    --  * unpriced candidate (judged by requirement): must need more skill than any
    --    recipe you already know from this trainer, and you must not know an orange recipe
    if best then
        local bestKnown
        if ok then
            for _, e in ipairs(ups) do if e.learned then bestKnown = e; break end end
        end
        local maxKnownReq, maxKnownName = 0, nil
        for _, s in ipairs(list) do
            if s.category == "used" and (s.req or 0) > maxKnownReq then
                local c = cached[s.name]
                if not (c and c.r.difficulty == 3) then maxKnownReq, maxKnownName = s.req, s.name end
            end
        end
        local knowsOrange = false
        for _, c in pairs(cached) do
            if c.r.learned and c.r.difficulty == 0 then knowsOrange = true; break end
        end
        local keep
        if bestKey[1] == 1 then
            local function rank(e) return (ns.settings.pickUseful ~= false and not e.useful) and 1 or 0 end
            keep = not bestKnown or rank(best.entry) < rank(bestKnown)
                or (rank(best.entry) == rank(bestKnown) and (best.entry.perPoint or 0) < (bestKnown.perPoint or 0))
        else
            keep = (best.req or 0) > maxKnownReq and not knowsOrange
        end
        if not keep then
            if bestKey[1] == 1 then
                out.alreadyBest = bestKnown and bestKnown.recipe.name or true
            else
                out.alreadyBest = maxKnownName or (bestKnown and bestKnown.recipe.name) or true
            end
            best = nil
        end
    end
    if not ns.settings.ourPicks then best = nil; out.oursOff = true end
    out.best = best

    -- Route: recipes for the current and next step that this trainer teaches
    out.guide, out.guideStep = {}, nil
    if ns.Guides and ns.settings.guides then
        out.guideStep = ns.Guides:Step(prof, skill)
        local want = ns.Guides:Upcoming(prof, skill, 1)
        for _, s in ipairs(list) do
            local st = want[ns.Guides.Norm(s.name)]
            if st and s.category == "available" then
                s.guide = st
                table.insert(out.guide, s)
            end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Finding the list button for a trainer service (several UI layouts)
---------------------------------------------------------------------------
local function serviceIndexOf(btn)
    if btn.GetElementData then
        local ok, d = pcall(btn.GetElementData, btn)
        if ok and type(d) == "table" then
            local data = (d.GetData and d:GetData()) or d
            local idx = data.skillIndex or data.index or data.serviceIndex or data.trainerIndex
            if idx then return idx end
        end
    end
    return btn.skillIndex or btn.index or nil
end

local function textsOf(btn)
    local texts = {}
    local function add(fs)
        if type(fs) ~= "table" or type(fs.GetObjectType) ~= "function" then return end
        local okT, otype = pcall(fs.GetObjectType, fs)
        if okT and otype == "FontString" then
            local ok, t = pcall(fs.GetText, fs)
            if ok and type(t) == "string" and t ~= "" then table.insert(texts, t) end
        end
    end
    for _, key in ipairs({ "name", "Name", "text", "Text", "SkillName", "Label" }) do add(btn[key]) end
    if type(btn.GetRegions) == "function" then for _, r in ipairs({ btn:GetRegions() }) do add(r) end end
    if type(btn.GetChildren) == "function" then
        for _, child in ipairs({ btn:GetChildren() }) do
            if type(child) == "table" and type(child.GetRegions) == "function" then
                for _, r in ipairs({ child:GetRegions() }) do add(r) end
            end
        end
    end
    return texts
end

local function matches(btn, svc)
    if not svc then return false end
    local idx = serviceIndexOf(btn)
    if idx and idx == svc.index then return true end
    for _, t in ipairs(textsOf(btn)) do
        local plain = ns:StripCodes(t)
        if plain == svc.name or plain:find(svc.name, 1, true) == 1 then return true end
    end
    -- classic layout: button IDs are service indices
    local name = type(btn.GetName) == "function" and btn:GetName()
    if not idx and type(name) == "string" and name:find("^ClassTrainerSkill") and btn:GetID() == svc.index then
        return true
    end
    return false
end

local function eachButton(fn)
    local f = ClassTrainerFrame
    if not f then return 0 end
    local n = 0
    local sb = f.ScrollBox
    if type(sb) == "table" and type(sb.ForEachFrame) == "function" then
        -- decorate each row separately so one odd row can't stop the rest
        pcall(sb.ForEachFrame, sb, function(b) n = n + 1; pcall(fn, b) end)
        if n > 0 then return n end
    end
    for i = 1, 40 do
        local b = _G["ClassTrainerSkill" .. i]
        if type(b) == "table" then n = n + 1; pcall(fn, b) end
    end
    return n
end

---------------------------------------------------------------------------
-- Painting
---------------------------------------------------------------------------
local function decorate(btn)
    local a = T.analysis
    if not (a and ns.settings.trainerHighlight ~= false) then ns:HideGlow(btn); return end
    if a.best and matches(btn, a.best) then
        ns:ShowGlow(btn, ns.GLOW_PICK, 1)
        T.matched = (T.matched or 0) + 1
        return
    end
    for _, s in ipairs(a.guide or {}) do
        if matches(btn, s) then
            ns:ShowGlow(btn, ns.GLOW_PURPLE, 1)
            T.matched = (T.matched or 0) + 1
            return
        end
    end
    for _, s in ipairs(a.essentials) do
        if matches(btn, s) then
            ns:ShowGlow(btn, ns.GLOW_GOLD, 1)
            T.matched = (T.matched or 0) + 1
            return
        end
    end
    ns:HideGlow(btn)
end

local hint
local function buildHint()
    local f = ClassTrainerFrame
    if not f or hint then return hint end
    hint = CreateFrame("Frame", nil, f, "BackdropTemplate")
    hint:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -2)
    hint:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -2)
    hint:SetHeight(42)
    ns.Theme:Paint(hint, "window")
    local function line(y)
        local fs = hint:CreateFontString(nil, "OVERLAY")
        ns.Theme:Style(fs, 12, "text")
        fs:SetPoint("TOPLEFT", 10, y); fs:SetPoint("RIGHT", -10, 0)
        fs:SetJustifyH("LEFT"); fs:SetWordWrap(true)
        return fs
    end
    hint.l1, hint.l2, hint.l3 = line(-7), line(-23), line(-39)
    hint:EnableMouse(true)
    hint:SetScript("OnEnter", function(self)
        local a = T.analysis
        if not a then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Forgewise: trainer")
        if a.best then
            GameTooltip:AddLine("Best skill-up: " .. a.best.name, 0.35, 1, 0.45)
            GameTooltip:AddLine("Right-click this bar to skip it.", 0.5, 0.5, 0.5)
        end
        if a.guideStep then
            local st = a.guideStep
            GameTooltip:AddLine(("Route (%d-%d): %s"):format(st.from, st.to, st.recipe or st.note or "?"), 0.73, 0.45, 1)
        end
        if #a.essentials > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Always worth training:", 1, 0.78, 0.3)
            local total = 0
            for _, s in ipairs(a.essentials) do
                GameTooltip:AddDoubleLine("  " .. s.name, ns:Money(s.cost), 1, 1, 1)
                total = total + (s.cost or 0)
            end
            GameTooltip:AddDoubleLine("  Total", ns:Money(total), 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    hint:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hint:SetScript("OnMouseUp", function(_, button)
        local a = T.analysis
        if button == "RightButton" and a and a.best then ns:Skip(a.best.name) end
    end)
    return hint
end

local function bestReason(s)
    local e = s.entry
    if e then
        local per = e.perPoint or 0
        local cost = per <= 0 and ("earns %s/pt"):format(ns:Money(-per, true)) or ("%s/pt"):format(ns:Money(per))
        return ("%.2f pts/craft, %s%s"):format(e.chance or 0, cost, e.useLabel and (", " .. e.useLabel) or "")
    end
    return ("newest you qualify for (needs %d), most likely orange"):format(s.req or 0)
end

function T:Update()
    if not ClassTrainerFrame or not ClassTrainerFrame:IsShown() then return end
    local ok, a = pcall(T.Analyze, T)
    T.analysis = ok and a or nil
    T.matched = 0
    T.buttons = eachButton(decorate)

    local h = buildHint()
    if not h then return end
    if not (T.analysis and ns.settings.trainerHighlight ~= false) or (not T.analysis.best and #T.analysis.essentials == 0 and not T.analysis.guideStep) then
        h:Hide(); return
    end
    a = T.analysis
    if a.best then
        h.l1:SetText(("|cff" .. ns.PICK_HEX .. "Addon pick:|r %s |cff888888(%s · %s)|r"):format(a.best.name, ns:Money(a.best.cost), bestReason(a.best)))
    elseif a.oursOff then
        h.l1:SetText("")
    elseif a.alreadyBest then
        local known = type(a.alreadyBest) == "string" and (" (" .. a.alreadyBest .. ")") or ""
        h.l1:SetText("|cff888888You already know the best skill-up" .. known .. ". Nothing better to learn here.|r")
    else
        h.l1:SetText("|cff888888No new skill-ups to learn here right now.|r")
    end
    if #a.essentials > 0 then
        local names = {}
        for i, s in ipairs(a.essentials) do
            if i > 4 then table.insert(names, ("+%d more"):format(#a.essentials - 4)); break end
            table.insert(names, s.name)
        end
        h.l2:SetText("|cffffc74dAlways train:|r " .. table.concat(names, ", "))
    else
        h.l2:SetText("")
    end
    -- guide line
    local st = a.guideStep
    if st then
        local here = false
        for _, s in ipairs(a.guide or {}) do if s.guide == st or ns.Guides.Norm(s.name) == ns.Guides.Norm(st.recipe) then here = true end end
        local what = st.recipe or st.note or "?"
        local where
        if st.src == "N" then where = ""
        elseif here then where = " |cff888888(learn it here)|r"
        elseif st.src == "V" or st.src == "S" then where = " |cff888888(" .. ns.Guides:SourceText(st) .. ")|r"
        else where = " |cff888888(already known)|r" end
        h.l3:SetText(("|cff%sRoute %d-%d:|r %s%s"):format(ns.Guides.HEX, st.from, st.to, what, where))
    else
        h.l3:SetText("")
    end
    -- stack the lines that have text
    local y = -7
    for _, fs in ipairs({ h.l1, h.l2, h.l3 }) do
        if fs:GetText() and fs:GetText() ~= "" then
            fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", 10, y); fs:SetPoint("RIGHT", -10, 0); fs:Show()
            local hh = fs.GetStringHeight and fs:GetStringHeight() or 14
            if type(hh) ~= "number" or hh <= 0 then hh = 14 end
            y = y - hh - 3
        else
            fs:Hide()
        end
    end
    h:SetHeight(-y + 5)
    h:Show()
end

function T:Debug()
    if not ClassTrainerFrame or not ClassTrainerFrame:IsShown() then
        ns:Print("Open a profession trainer first.")
        return
    end
    T:Update()
    local a = T.analysis or {}
    local avail = 0
    for _, s in ipairs(a.services or {}) do if s.category == "available" then avail = avail + 1 end end
    ns:Print(("Trainer: profession=%s skill=%s services=%d available=%d cachedPriced=%d"):format(
        tostring(a.prof), tostring(a.skill), #(a.services or {}), avail, a.cachedHits or 0))
    local first = a.services and a.services[1]
    if first and first.raw then
        local parts = {}
        for k = 1, math.min(first.raw.n or 0, 8) do table.insert(parts, tostring(first.raw[k])) end
        ns:Print("First service raw: " .. table.concat(parts, ", ") .. (a.inferred and a.inferred > 0 and (" · status inferred for " .. a.inferred) or ""))
    end
    ns:Print(("Best: %s · always-train: %d · list buttons found: %d · highlighted: %d · layout: %s"):format(
        a.best and a.best.name or "none", #(a.essentials or {}), T.buttons or 0, T.matched or 0,
        type(ClassTrainerFrame.ScrollBox) == "table" and "ScrollBox" or (type(_G.ClassTrainerSkill1) == "table" and "ClassTrainerSkill" or "unknown")))
end

local hooked = false
local function hook()
    local f = ClassTrainerFrame
    if hooked or not f then return end
    hooked = true
    local sb = f.ScrollBox
    if type(sb) == "table" and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        pcall(ScrollUtil.AddInitializedFrameCallback, sb, function(_, btn) decorate(btn) end, T, true)
    end
    for _, fnName in ipairs({ "ClassTrainerFrame_Update", "ClassTrainer_SetSelection" }) do
        if type(_G[fnName]) == "function" then
            hooksecurefunc(fnName, function() eachButton(decorate) end)
        end
    end
    -- classic scroll layout
    local sf = _G.ClassTrainerListScrollFrame
    if sf and sf.HookScript then sf:HookScript("OnVerticalScroll", function() C_Timer.After(0, function() eachButton(decorate) end) end) end
end

local function queue()
    ns:Debounce("trainerGlow", 0.4, function() hook(); T:Update() end)
end
ns:On("TRAINER_SHOW", queue)
ns:On("TRAINER_UPDATE", queue)
ns:On("TRAINER_CLOSED", function()
    T.analysis = nil
    if hint then hint:Hide() end
end)
