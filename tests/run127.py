# 1.0.94: Heroic Brass tier 1 sound (ElevenLabs layers): in the list, default, one-time switch, hit timing
import lupa, sys, os
src = open('run65.py').read()
head = src.split('res = L.execute')[0]
g = {}
exec(head, g)
L, ns = g['L'], g['ns']
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  local LS = ns.LootSounds
  local found
  for _, c in ipairs(LS.CHOICES) do if c.key == "sig_heroic" then found = c end end
  check("Heroic Brass in the sound list", found and found.file == "fw_t1_heroic.ogg" and found.group == "Addon (signature)")
  check("tier 1 default", ns.defaults.jackpotSoundChoice == "sig_heroic")
  check("switched once on update", ns.settings.jackpotSoundChoice == "sig_heroic" and ns.settings.tier1HeroicV1)
  check("hit timing 0.43s", LS.HIT.sig_heroic == 0.43)
  local played
  local oP = PlaySoundFile
  PlaySoundFile = function(f) played = f; return true end
  LS:PlayJackpotSound()
  check("plays the file", played and played:find("fw_t1_heroic.ogg") ~= nil)
  -- a later pick sticks (the switch runs once)
  LS:Select("tier1", "drop_reveal")
  ns.settings.tier1HeroicV1 = true
  check("later pick sticks", LS:Selected("tier1") == "drop_reveal")
  PlaySoundFile = oP
  return table.concat(out, "\n")
end""")(ns)
print(res)
f = os.path.join(os.path.dirname(os.path.abspath('run65.py')), '..', 'Forgewise', 'Sounds', 'fw_t1_heroic.ogg')
ok = os.path.exists('/home/claude/forgewise/Forgewise/Sounds/fw_t1_heroic.ogg')
print(("ok   " if ok else "FAIL ") + "sound file shipped")
sys.exit(1 if ("FAIL" in res or not ok) else 0)
