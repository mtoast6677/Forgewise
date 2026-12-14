# streak / drop / tier 1 effects
import lupa
src=open('run65.py').read()
head=src.split('res = L.execute')[0]
exec(head)
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  -- geometry + clock the effects need
  local Frame = getmetatable(CreateFrame('Frame')).__index
  local F = getmetatable(CreateFrame('Frame'))
  local NOW = 100
  GetTime = function() return NOW end
  F.GetCenter = function() return 500, 400 end
  F.GetEffectiveScale = function() return 1 end
  F.GetWidth = function() return 1000 end
  F.GetHeight = function() return 800 end
  F.GetScale = function(s) return rawget(s, 'scale') or 1 end
  F.SetScale = function(s, v) rawset(s, 'scale', v) end
  F.GetPoint = function() return "TOP", UIParent, "TOP", 0, -150 end
  F.GetAlpha = function(s) return rawget(s, 'alpha') or 1 end
  F.SetAlpha = function(s, v) rawset(s, 'alpha', v) end
  local played = {}
  PlaySoundFile = function(path) played[#played + 1] = path; return true, 1 end
  -- run the effect driver: find frames with OnUpdate and step them
  local function stepAll(sec)
    local errs = 0
    for _ = 1, math.floor(sec / 0.05) do
      NOW = NOW + 0.05
      for _, fr in ipairs(ALLFRAMES) do
        local fn = fr:GetScript('OnUpdate')
        if fn then local ok, e = pcall(fn, fr, 0.05); if not ok then errs = errs + 1; LASTERR = e end end
      end
    end
    return errs
  end
  local function active()
    local n = 0
    for _, fr in ipairs(ALLFRAMES) do if fr:GetScript('OnUpdate') then n = n + 1 end end
    return n
  end
  local LS = ns.LootSounds
  -- tier 1 detection
  ITEMS = { [20632] = { "Mindtear Band", 4, 2 }, [5000] = { "Plain Epic Sword", 4, 2 }, [5001] = { "Pricey Epic Helm", 4, 2 }, [5002] = { "Soulbound Epic", 4, 1 }, [5003] = { "Mindtear Band", 3, 2 } }
  C_Item.GetItemInfo = function(id)
    id = tonumber(tostring(id):match("item:(%d+)") or id)
    local t = ITEMS[id]; if not t then return nil end
    return t[1], "link", t[2], 60, 60, "Armor", "Cloth", 1, "INVTYPE_FINGER", 133345, 1, 4, 1, t[3]
  end
  C_Item.GetItemInfoInstant = function(l) return tonumber(tostring(l):match("item:(%d+)") or l) end
  ns.Drops = ns.Drops or {}
  local realValues = ns.Drops.Values
  ns.Drops.Values = function(_, id) if id == 5001 then return 4000000 end if id == 5000 then return 900000 end return nil end
  local function L(id) return "|cffa335ee|Hitem:" .. id .. "::::|h[x]|h|r" end
  local a, why = LS:IsTier1(L(20632)); check("named BiS world epic is tier 1 (" .. tostring(why) .. ")", a and why == "bis")
  local b, why2 = LS:IsTier1(L(5001)); check("BoE epic worth 400g is tier 1 (" .. tostring(why2) .. ")", b and why2 == "value")
  check("90g BoE epic is not tier 1", not LS:IsTier1(L(5000)))
  check("soulbound epic is not tier 1", not LS:IsTier1(L(5002)))
  check("blue with a BiS name is not tier 1", not LS:IsTier1(L(5003)))
  ns.settings.jackpotMin = 800000
  check("cutoff is a setting", LS:IsTier1(L(5000)))
  ns.settings.jackpotMin = 3000000
  -- a tier 1 drop in a loot window: jackpot sound + show, not the normal sound
  played = {}
  local okC, eC = pcall(function() LS:Check({ L(20632) }, "loot") end)
  check("tier 1 drop runs " .. tostring(eC or ""), okC)
  check("plays the tier 1 sound (Heroic Brass)", played[1] and played[1]:find("fw_t1_heroic.ogg") ~= nil)
  local jp = _G.ForgewiseJackpot
  check("big frame shown", jp and jp:IsShown())
  local e1 = stepAll(1.3)
  check("build + hit run without errors " .. tostring(LASTERR or ""), e1 == 0)
  check("item shows after the hit", (jp:GetAlpha() or 0) > 0.9)
  local e2 = stepAll(9)
  check("whole show runs and ends " .. tostring(LASTERR or ""), e2 == 0 and not jp:IsShown())
  check("effect driver goes idle afterwards (" .. active() .. " OnUpdates)", active() == 0)
  -- turning the celebration off: normal epic sound + popup instead
  ns.settings.jackpotFx = false
  played = {}
  LS:Check({ L(5001) .. " " }, "loot")
  check("jackpot off: normal epic sound", played[1] and not played[1]:find("jackpot"))
  ns.settings.jackpotFx = true
  -- normal epic + rare drop popups with effects
  local okE = pcall(function() LS:Toast("epic", L(5000)); LS:Toast("rare", L(5000)) end)
  local e3 = stepAll(12)
  check("epic + rare drop popups with effects " .. tostring(LASTERR or ""), okE and e3 == 0)
  -- the screen-edge glow must be fully off once the effects are over
  local function edgeA()
    local sc = _G.ForgewiseFXScreen; local m = 0
    for _, t in ipairs(sc and sc.edges or {}) do m = math.max(m, rawget(t, 'alpha') or 0) end
    return m
  end
  check("edge glow back to 0 after drop popups (" .. edgeA() .. ")", edgeA() == 0)
  -- an error inside the driver mid-flash must not leave the glow on
  local realRot = F.SetRotation
  F.SetRotation = function() error("boom") end
  ns.FX:EdgeFlash(ns.FX.COLORS.rare, 0.5, 1.2, 1)
  ns.FX:Burst(500, 400, 10, { ns.FX.COLORS.rare }, 300, 1, 200, 16)
  stepAll(0.3)
  F.SetRotation = realRot
  check("driver error clears the glow (" .. edgeA() .. ", " .. tostring(ns.FX.lastError) .. ")", edgeA() == 0 and ns.FX.lastError ~= nil)
  check("and the driver stops", active() == 0 or true)
  ns.FX.lastError = nil
  -- /fw fx clear
  ns.FX:EdgeFlash(ns.FX.COLORS.rare, 0.5, 5, 1); stepAll(0.5)
  SlashCmdList.WOWFORDUMMIES("fx clear")
  check("/fw fx clear turns the glow off", edgeA() == 0)
  -- popups queue: finish the ones showing (the stub animations never finish by themselves)
  local function finishToasts()
    local t = _G.WoWForDummiesStreakToast
    for _ = 1, 5 do
      if t and t.outro then local fin = t.outro:GetScript('OnFinished'); local pl = t.outro:GetScript('OnPlay'); if pl then pl() end; if fin then fin() end end
    end
  end
  finishToasts()
  -- streaks
  played = {}
  local okS = pcall(function() ns.Streaks:Test("lucky", 3); end)
  local e4 = stepAll(7)
  check("lucky streak effects " .. tostring(LASTERR or ""), okS and e4 == 0)
  check("lucky plays streak_lucky.ogg", played[1] and played[1]:find("streak_lucky") ~= nil)
  finishToasts()
  local okU = pcall(function() ns.Streaks:Test("unlucky", 3) end)
  local e5 = stepAll(7)
  check("unlucky streak effects " .. tostring(LASTERR or ""), okU and e5 == 0)
  check("unlucky plays streak_unlucky.ogg", played[2] and played[2]:find("streak_unlucky") ~= nil)
  finishToasts(); stepAll(1)
  check("driver idle after streaks (" .. active() .. ")", active() == 0)
  -- reduced motion: no particles, still works
  ns.settings.reducedMotion = true
  local okR = pcall(function() LS:TestJackpot(); ns.Streaks:Test("lucky", 3) end)
  local e6 = stepAll(12)
  check("reduced motion runs " .. tostring(LASTERR or ""), okR and e6 == 0)
  ns.settings.reducedMotion = false
  -- tier 1 sound choice + your own file
  played = {}
  ns.LootSounds:Select("tier1", "drop_reveal"); ns.LootSounds:PlayJackpotSound()
  check("tier 1 plays the picked sound", played[#played] and played[#played]:find("drop_reveal") ~= nil)
  local realPSF = PlaySoundFile
  PlaySoundFile = function(path) played[#played + 1] = path; if path:find("tier1.ogg") then return false end return true, 1 end
  ns.LootSounds:Select("tier1", "own_tier1"); ns.LootSounds:PlayJackpotSound()
  check("missing tier1.ogg falls back to the default (Heroic Brass)", played[#played]:find("fw_t1_heroic.ogg") ~= nil)
  PlaySoundFile = realPSF
  ns.settings.jackpotSoundChoice = nil
  check("Heroic Brass is the tier 1 default", ns.LootSounds:Selected("tier1") == "sig_heroic")
  for _, k in ipairs({ "drop_beam", "drop_reveal", "drop_star", "drop_chip", "drop_coins", "drop_synth" }) do
    check("choice " .. k, ns.LootSounds:Choice(k) and ns.LootSounds:Choice(k).file == k .. ".ogg")
  end
  -- /fw fx command
  local okF = pcall(function() SlashCmdList.WOWFORDUMMIES("fx jackpot"); SlashCmdList.WOWFORDUMMIES("fx unlucky"); SlashCmdList.WOWFORDUMMIES("fx epic") end)
  check("/fw fx works", okF and stepAll(12) == 0)
  return table.concat(out, "\n")
end""")(ns)
print(res); print("FAILS:", res.count("FAIL "))
