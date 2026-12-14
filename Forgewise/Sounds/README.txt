Forgewise - loot drop sounds
==================================

The addon comes with its own drop sounds, made from scratch for it:

  epic_radiant.ogg   Radiant Bell  (default for rare / blue BoEs)
  epic_gong.ogg      Temple Gong
  epic_starfall.ogg  Starfall      (default for epic / purple BoEs)
  rare_silver.ogg    Silver Clink
  rare_crystal.ogg   Crystal Chime
  rare_coin.ogg      Coin Toss
  jackpot.ogg        Tier 1 Fanfare
  drop_beam.ogg      Loot Beam (ARPG style)
  drop_reveal.ogg    Card Reveal (card game style)
  drop_star.ogg      Shooting Star (gacha style)
  drop_chip.ogg      Chiptune Treasure (retro console style)
  drop_coins.ogg     Jackpot Coins (slot machine style)
  drop_synth.ogg     Synth Drop (looter-shooter style)
  fw_bellstrike.ogg       Bell Strike (tier 1): thump + bell, a fifth above resolves it
  fw_bellstrike_rise.ogg  Bell Strike + swell (tier 1): same, with a short rising swell first
  fw_arpeggio.ogg         Rising Arpeggio (epic): three quick notes up a major chord
  fw_chime.ogg            Clean Chime (rare): one short bell note
  fw_t1_heroic.ogg        Heroic Brass (default for tier 1 drops): shimmer build-up, brass
                          hit, sparkle tail. Layers made with ElevenLabs sound effects
                          (paid plan) and mixed for Forgewise.
  streak_lucky.ogg   Lucky streak fanfare
  streak_unlucky.ogg Unlucky streak "dun, dun, DUNNN"

Pick which sound each tier plays in /fw setup > Loot sounds (dropdowns).
Any sound can be used for either tier.

To use your own sounds, add files with these names; they appear in the
dropdowns as "Your own: ..." (WoW can't list folder contents, so the names are fixed):

  epic.ogg   rare.ogg   tier1.ogg   custom1.ogg   custom2.ogg

  tier1.ogg is offered in the Tier 1 drop dropdown. Files you add yourself stay on
  your computer; only use sounds you have the rights to.

Rules (from WoW, not the addon):
  - Ogg Vorbis (.ogg) files. Convert MP3s with a free tool such as Audacity
    (File > Export > Export as OGG).
  - Exact names, lowercase: epic.ogg and rare.ogg
  - FULLY restart WoW after adding or replacing a file. /reload is not enough.

Using your Path of Exile loot filter sounds (NeverSink / FilterBlade):
  1. Open your PoE filter folder: Documents/My Games/Path of Exile
  2. Open your .filter file in a text editor and search for "Divine Orb".
     That block's CustomAlertSound line names the sound file it plays.
     Do the same for "Chaos Orb".
  3. Copy those files from the same folder, convert them to .ogg, and save
     them here as epic.ogg (Divine) and rare.ogg (Chaos).
  4. Fully restart WoW, then pick them in the dropdowns.
  If a block uses PlayAlertSound with a number instead of CustomAlertSound,
  that sound is built into PoE and isn't a separate file you can copy.

In game, /fw sounds help shows these steps for Windows and Mac.
Test in game:  /fw sounds test epic   or   /fw sounds test rare
If neither file can be found, WoW's own loot sound plays instead.
