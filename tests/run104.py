# 1.0.69: signature drop sounds (Bell Strike, Bell Strike + swell, Rising Arpeggio, Clean Chime)
import lupa, sys, os, subprocess
src = open('run65.py').read()
head = src.split('res = L.execute')[0]
g = {}
exec(head, g)
L, ns = g['L'], g['ns']
ADDON = '/home/claude/WoWForDummies'
res = L.execute(r"""return function(ns)
  local out = {}
  local function check(name, ok) out[#out+1] = (ok and "ok   " or "FAIL ") .. name end
  local FIRE = function(ev, ...) for _,fn in ipairs(ns.handlers[ev] or {}) do fn(...) end end
  FIRE('ADDON_LOADED','WoWForDummies'); FIRE('PLAYER_ENTERING_WORLD', true, false)
  PLAYED = {}
  PlaySoundFile = function(path) PLAYED[#PLAYED + 1] = path; return true, #PLAYED end
  local LS = ns.LootSounds
  local keys = { sig_bell = "fw_bellstrike.ogg", sig_bellrise = "fw_bellstrike_rise.ogg", sig_arpeggio = "fw_arpeggio.ogg", sig_chime = "fw_chime.ogg" }
  local n = 0
  for k, file in pairs(keys) do
    local c = LS:Choice(k)
    check(k .. " registered", c ~= nil and c.file == file and c.group == "Addon (signature)")
    n = n + 1
  end
  check("Bell Strike labelled for tier 1", LS:Label("sig_bell") == "Bell Strike (tier 1)")
  -- each tier can pick them
  LS:Select("epic", "sig_arpeggio"); check("epic can use Rising Arpeggio", LS:Selected("epic") == "sig_arpeggio")
  LS:Select("rare", "sig_chime"); check("rare can use Clean Chime", LS:Selected("rare") == "sig_chime")
  -- defaults untouched
  check("defaults unchanged", ns.defaults.jackpotSoundChoice == "drop_reveal" and ns.defaults.dropSoundEpicChoice == "epic_starfall")
  -- group order: signature right after tier 1
  local order = {}
  for _, c in ipairs(LS.CHOICES) do if order[#order] ~= c.group then order[#order + 1] = c.group end end
  local s = table.concat(order, "|")
  check("signature group listed after tier 1 (" .. s .. ")", s:find("Addon %(tier 1%)|Addon %(signature%)") ~= nil)
  return table.concat(out, "\n")
end""")(ns)
lines = [res]
# the files exist, decode, and are about as loud as the other addon sounds
for f, lo, hi in [("fw_bellstrike.ogg", 3.0, 4.0), ("fw_bellstrike_rise.ogg", 3.3, 4.3), ("fw_arpeggio.ogg", 1.2, 2.0), ("fw_chime.ogg", 0.4, 1.0)]:
    p = os.path.join(ADDON, 'Sounds', f)
    ok = os.path.exists(p)
    dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", p], capture_output=True, text=True).stdout or 0) if ok else 0
    lines.append(("ok   " if ok and lo <= dur <= hi else "FAIL ") + f"{f} exists, {dur:.2f}s")
    if ok:
        vd = subprocess.run(["ffmpeg", "-i", p, "-af", "volumedetect", "-f", "null", "-"], capture_output=True, text=True).stderr
        mean = float(vd.split("mean_volume:")[1].split("dB")[0]); peak = float(vd.split("max_volume:")[1].split("dB")[0])
        lines.append(("ok   " if -22 <= mean <= -14 and peak <= -0.3 else "FAIL ") + f"{f} level mean {mean} dB, peak {peak} dB (no clipping)")
out = "\n".join(lines)
print(out)
sys.exit(1 if "FAIL" in out else 0)
