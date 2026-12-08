# Forgewise (WoW: Forever)

Finds profitable crafts, cheap skill-ups, and gear upgrades. Gear is scored separately for DPS, healing and tanking. Prices come from Auctionator.

## Install
Unzip into `World of Warcraft\_forever_\Interface\AddOns\` so you get `AddOns\Forgewise\Forgewise.toc`. **Delete any old `WoWForDummies` folder**, or both will load. Restart the client fully.

Required: **Auctionator** (Forever build).

## Coming from WoW for Dummies?
Forgewise is the same addon under its new name. To keep your settings and history, copy each `WoWForDummies.lua` under `WTF\...\SavedVariables\` (one per account, one per character) to `Forgewise.lua` before logging in, then delete the old `WoWForDummies` addon folder.

## First run
1. Run an Auctionator full scan at the AH. This also lets Forgewise find recipe items listed for sale.
2. Open each of your professions once. Recipe data is only available while the window is open.
3. Optional: visit trainers and recipe vendors so Forgewise learns recipe costs and vendor mat prices.

## The hub (`/fw`)
`/fw`, the minimap button, or the addon compartment opens the hub: features on the left, actions at the top of each page, one setting per row underneath. Changes apply as you click; there's no Save button. The search box finds any setting by name or description (`/fw find <word>` does the same). The profession list window moved to `/fw list` (or the Overview page).

**Appearance:** four looks (Ember by default, Moonwell, Parchment, Blizzard frame art), an accent color (the look's own, your class color, or a swatch), window opacity, scale, font, reduced motion, and compact modes for the luck meter and drop window. Every window repaints immediately.

**Key bindings:** Esc > Options > Keybindings > AddOns > Forgewise has hub, luck meter, drops for target, find item and profession list. None are bound by default.

**Integrations:** shows whether Polestar, Auctionator and TomTom are loaded. With Polestar installed, Forgewise hides its own upgrade lines on item tooltips by default and lets Polestar handle them; you can pick ours or both instead. Disenchant lines show from both by default (Polestar names the materials, ours prices them). You can also turn off our purple route step in favor of Polestar's crafting guide.

## Full list window
Opens on the profession window you have up. Tabs along the top switch between your professions, and **Both** (or **All**, with three or more professions) combines them. Both stays selected until you pick a single profession again. The search box is in the title bar.

## In the profession window
- **Glow**: the best skill-up you already know pulses with a green glow and a light sweep.
- **Tags**: profit and upgrade picks get a PROFIT (gold) or GEAR (green) tag, and `*` marks the #1 pick.
- **Picks panel** (docked right): drag it by the panel itself to move it, and it remembers the spot relative to the profession window. Right-click or `/fw panelreset` puts it back. It shows the top 3 skill-ups, profits and upgrades for this profession. This includes recipes you don't know yet, if they're easy to get:
  - Trainer: cost and required skill
  - Vendor: price seen at the merchant
  - AH: current Auctionator price and how old it is. Recipes above your skill are filtered out.
  Click a known recipe to select it. Click an AH recipe to search for it (if the AH is open).

## Turning off or skipping the green pick
- **Guide-only mode:** click **green: on/off** in the picks panel header, or type `/fw ours`. The addon's own pick disappears everywhere; the purple route and gold always-train recipes stay.
- **Skip one pick:** right-click it in the picks panel's Skill up section, or right-click the bar under the trainer. The next-best option takes its place. `/fw skipped` lists your skips, and `/fw unskip` (or `/fw unskip <recipe>`) restores them.

## Where to buy a recipe (map icon)

When a pick is a recipe you don't know yet and a vendor sells it, the row in the picks panel gets a small map icon. Click it and Forgewise:
- puts a pin on the world map at the nearest vendor for your faction,
- prints the vendor's name, zone and coordinates in chat, with the vendor price and the current auction house price,
- opens a small window listing up to 4 vendors (nearest first), each with **Map** and **Directions** buttons,
- asks whether you want directions. Directions use Polestar's navigation if it's installed, then TomTom, then the game's own map pin.

`/fw buy <recipe name>` does the same from chat.

**At the vendor:** while a vendor window is open, any recipe Forgewise suggests buying (a route step or a top pick you haven't learned) glows purple, and chat lists them in case they're on another page.

Each of these can be turned off under **Settings > Professions**: Where to buy (map icon), Vendor info in chat, Ask about directions, Count vendor recipes, Glow suggested recipes at vendors. All start on. Vendor recipes now count in skill-up picks at their vendor price, so a cheap vendor pattern can beat a pricier one from the auction house.

## Loot filter
`/fw filter` (or Settings → Loot alerts → Loot filter) decides which drops get a sound and popup.

**Presets** (Auto picks by level): **Leveling** below 60, **Endgame** at 60, or **Custom** (your own rules; changing any rule switches to Custom).
- Both presets: an item your class can use (armor type, weapon type, shields and relics, required level) that's an upgrade for one of your specs gets a **Big alert**; an epic that's **20%+ better** gets the full **Tier 1** celebration, soulbound drops included. The popup shows the gain, e.g. "+24% Shadow".
- Leveling: a flat 20g bar until 60. Any BoE epic worth 20g+ gets tier 1, and any tradeable item worth 20g+ alerts. Rare BoEs alert from a minimum that follows your level (about 1g at 20, 4g at 40, up to 5g).
- Endgame: rare BoEs from 5g, tier 1 for chased BiS epics or 300g+, and any tradeable item worth 30g+.

- **Rules:** rare and epic Bind on Equip items, each with its own minimum AH value; tier 1 (the BoE epics people chase, or any BoE epic worth a set amount); and an optional "any tradeable item worth at least X" rule.
- **Valuable drop:** any tradeable item worth **50g+** on the AH, whatever its quality (a pet, a rare world item, even a white item), gets the epic sound and a "Valuable drop!" popup with its value. The bar is your own setting in every preset: change it in the loot filter or under Settings → Loot alerts. Rare and epic Bind on Equip gear keeps its own rules above. Soulbound items have no AH value, so add those under Your items.
- **Your items:** add anything by name or shift-click: a recipe, a mount, a world epic, even soulbound loot. Each one gets an action: **Alert**, **Big alert**, **Tier 1** (the full celebration) or **Ignore** (silence a BoE you don't care about). Your items win over the rules. Test plays exactly what happens when it drops.

## Drop styles (valuable drops)
Valuable drops (the 50g+ rule) play in a **drop style**: a sound and animation combo. Pick one under Settings → Loot alerts and press **Preview style**:
- **Gold Rush** (default): coins rain down, gold glow, shockwave ring and the Jackpot Coins sound. Like slot machines and Diablo's gold pickups.
- **Loot Beam:** a pillar of light under the popup with spinning rays. Like Diablo III and Path of Exile drop beams.
- **Big Impact:** the screen darkens and flashes, then a strong shake, a big spark burst and a shockwave. Like Destiny exotics and Path of Exile's mirror drops.
- **Card Reveal:** darkened screen, rays and a slam. Like opening a card pack.
- **Arcade:** a chiptune jingle with a light shake. **Neon Drop:** purple glow, sparks and rays with a synth hit. **Subtle:** a soft chime and glow.

**Alert styles:** valuable drops, tier 1 drops, epic drops and rare drops each get their own style on the main Loot alerts page: any preset, **Standard** (the alert's built-in look: the tier 1 celebration, or the sound plus the epic/rare popup), or your own.

**Advanced: build your own** works in steps: (1) pick the alert you're changing, (2) optionally copy a preset or **Standard** as your starting point (Standard keeps the alert's built-in animation exactly, the tier 1 celebration or the epic/rare popup, so you can give it your own sound; **Build my own animation** switches to the effects instead), then (3) set the sound and (4) mix the colour, edge glow, shake, sparks, coin shower, light beam, rays, shockwave, popup slam, screen flash and darkening. Under **Also use this alert for**, tick other alerts to have them play exactly the alert you're editing (for example, epic drops getting your tier 1 celebration); they follow any later change. Each alert keeps its own custom style; **Back to standard** undoes it, and **Reset to defaults** on the main page puts tier 1, epic and rare (or everything) back to their original look. WoW doesn't let addons move the 3D view, so the shake moves the popup and the effects layer.

## Celebrations
- **Streaks:** lucky streaks get a brass fanfare, a green glow around the screen edges, a burst of sparks and golden rays spinning behind the star. Unlucky streaks get a heavy "dun, dun, DUNNN", two red heartbeat pulses, a shake and falling embers. Rarer streaks get bigger effects.
- **BoE drops:** the drop popup glows in the item's colour with a burst of sparks; epics also get spinning rays.
- **Tier 1 drops:** the BoE epics people chase in WoW Forever (pre-raid best-in-slot world drops like Mindtear Band and The Lion Horn of Stormwind), any BoE epic worth 300g+ (adjustable), **mounts** (soulbound too, like Deathcharger's Reins) and **legendary** items get their own celebration (mounts and legendaries can each be turned off in the loot filter): its own sound (Card Reveal by default, pick any in the dropdown) with a huge hit and a choir, a pillar of light, a white flash, shockwaves and a shower of sparks. Click to close.
- `/fw fx lucky`, `unlucky`, `rare`, `epic` or `jackpot` previews them. Each can be turned off in Settings (Roll luck and Loot alerts). With reduced motion on, the sparks, shakes and spins are skipped.

## Found a bug?
`/fw bug` (or Settings → General → Report a bug) builds a report with your description, the Forgewise and WoW versions, your level, class, specs and professions, key settings, other addons, and any errors Forgewise caught this session. No character or account names. Copy it and paste it into a new issue at https://github.com/mtoast6677/forgewise/issues (the button in the window shows the link).

## Leveling routes (purple)
Built-in 1–300 routes for Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking, Tailoring, Cooking and First Aid, worked out by Forgewise itself from WoW Forever's own recipe data (skill-up colours from the Forever game files via LibProfessionDB, Forever trainer lists). They use recipes you start with, learn from a regular trainer or buy from a regular recipe vendor (the step says which vendor). At each skill level they pick the recipe that gives the most skill points for the materials: orange always gives a point, yellow falls off toward grey. Learn levels come from Forever's data, trainers seen in game, or where public Forever leveling guides first use a recipe, so a route never sends you to a recipe before you can learn it. Routes don't use live prices, so they sit alongside the addon's own Auctionator-based picks:
- **Green** is the addon's pick: the cheapest skill-up right now, using live prices.
- **Purple** is the route's recipe for your current skill. In the recipe list it glows purple. If both pick the same recipe, it stays green and gets a purple ROUTE tag.
- **Picks panel:** a "Route" section shows the current step and the next one: the skill range, about how many crafts, mats cost per craft and in total (from Auctionator), and where to learn it.
- **Trainer:** recipes for the route's current and next step glow purple, and the bar under the trainer shows the route step.
- **Full list:** the Skill Up tab tags the route's recipe [guide].
- If the game already shows a step's recipe as grey for you, the route moves on to the next step.
- `/fw guide tailoring` (or any profession) prints the route around your skill. `/fw guide` turns route suggestions on or off.

## At the profession trainer
- **Green glow: best skill-up to learn,** but only if it beats what you already know. Once you've trained the best option, nothing glows green; the bar says you already have the best skill-up.
- **Green glow details:** If the recipe's costs are known (cached and priced), it's the lowest cost per skill point. If not, it's the newest recipe you qualify for, which is the most likely to be orange, and the cheaper one breaks ties.
- **Gold glow: always worth training.** These recipes make materials for your other crafts: every smelt, Bolt of … Cloth, runed rods, cured hides and leathers, blasting powder, engineering bolts and tubes, vials. So does any recipe whose output shows up as a reagent in your cached recipes.
- A bar under the trainer shows the pick and the always-train list. Hover it for costs and a total.
- `/fw trainer` explains what it found (profession, skill, matches) if a highlight looks wrong.

## Gear evaluation (any item tooltip)
**Hover an upgrade and it's obvious:** every role line showing a gain gets a soft pulsing bar, and the item's slot glows. The rest of the tooltip doesn't change. Green means an upgrade for your active spec. Blue means an upgrade for another role you can play (marked off-role). `/fw glow` turns this off.

Item tooltips show a gain or loss for each role your class can fill in Forever:
- Warrior: DPS, Tank
- Paladin, Druid, Shaman: DPS, Heal, Tank
- Priest: DPS, Heal
- Rogue, Hunter, Mage, Warlock: DPS

Each line lists the stats driving the change. `*` marks your active spec's role.

- **Tank** = survival + 35% threat (`/fw tankblend`). The tooltip shows both halves, so you can see when an item makes you tankier but costs threat. Defense loses most of its value past 440. 2H weapons are n/a for shield tanks.
- **DPS** picks your variant (e.g. Feral vs Balance) from your spec, or from your current gear if the spec can't be read. Hit loses most of its value at the cap (melee 8%, spell 17%, set with `/fw hitcap`).
- **Spell schools:** damage for one school (e.g. "+13 Frost Spell Damage") only counts if your spells use that school. Shadow Priests count Shadow, Frost Mages count Frost, Elemental Shaman count Nature, and so on. The school weights come from your active spec. If Forgewise can't read your spec, it guesses from the schools on your gear. `/fw casterspec frost` (or fire, arcane, affliction, …, auto) sets it by hand. When an item has school damage you can't use, the tooltip says so.
- Ratings convert to % using the game's own tables, with 10 hit / 14 crit per 1% as a fallback.
- Paired slots (rings, trinkets, dual-wield) compare against your weaker item. 2H weapons compare against main hand + off hand.

`/fw stats` prints your stat priorities for each role.

## Disenchant tab (Auction House)
A **Disenchant** tab sits at the bottom of the AH. Click **Scan AH** to pull every green, blue and purple weapon and armor listing. Each one gets an expected disenchant value, priced from Auctionator and counted after the AH cut. Only listings that cost less than their materials are kept, most profitable first. Click a column header to re-sort. Hover a row for the material odds, and click it to open the listing in Blizzard's Buy view so you can buy it there.

- Yields use the Forever table, which goes by **required level**. Greens give 75/20/5 dust/essence/shard (weapons give mostly essence). Blues give a shard, with a ~0.5% Nexus Crystal chance at 51+. Purples give shards, or a Nexus Crystal at 51+.
- **Skill:** in Forever, Enchanting skill 1 can disenchant anything, so the tab doesn't filter by skill by default. `/fw degate` turns on the classic skill limits in case Blizzard adds them back.
- **Learns from your results:** every disenchant you do is recorded. After about 20 in a bracket, your real results count as much as the table, which helps with Forever's new gear.
- `/fw deminprofit <gold>` hides listings below a profit threshold.

**Tooltip line:** every disenchantable item's tooltip shows **Disenchant** (the expected material value) directly under Auctionator's auction price. Hold **Shift** to see the odds behind it. `/fw detooltip` turns it off.

## Unlearned flight paths (world map)
The world map pins every flight master you haven't learned yet. You only see your own faction's flight masters plus neutral ones, never the other faction's.
- The game only tells addons which flight paths you know while a flight map is open, so **talk to any flight master once per continent** to sync. Until then, pins show a grey **?** (they might already be known). After syncing, unlearned ones show a gold **!**.
- When you discover a flight path, its pin disappears right away.
- Hover a pin for its name. Clicking sets a TomTom waypoint, if TomTom is installed.
- `/fw fp` lists unlearned flight paths on your continent. `/fw fp map` toggles the pins, and `/fw fp neutral` toggles neutral flight masters.

## Roll luck meter (`/luck`)
A damage-meter-style panel that tracks every `/roll` and every Need/Greed loot roll, per player, unluckiest first.
- **Scopes:** **Session** counts everything you're doing now, in dungeons and the open world, and resets when you enter a new instance or after 30+ minutes logged out. **Character** keeps everything recorded while playing this character (saved per character). **All chars** combines every character. `/luck session|character|lifetime` jumps to one.
- **Who's shown:** like a damage meter, you and your current party or raid, with your row marked. The **group · everyone** switch at the bottom shows everyone recorded in that tab. When you're solo it always shows everyone.
- **Default view: You vs group.** Each person's overall luck %, which combines roll luck and loot luck. Their bar grows from a center line at the group average: right and green means luckier, left and red means unluckier. Each row shows how many points above or below the group they are. The footer sums you up, e.g. "You 34% · group avg 52% · #3 of 4".
- **Track an item:** type part of an item's name in the search box (or shift-click its link) and pick it.
  - The meter switches to that item's history for the current tab: how many times it dropped, who rolled, best rolls, who won, and your wins against your fair share. Hover a player to see each of their rolls on it.
  - Click **×** to go back.
  - Click the **star** to watch the item: you'll get a gold popup with sound the moment it drops, even if it has never dropped before.
- **Metrics:** pick from the dropdown in the top-left:
  - **Win % (all / Need / Greed):** contested loot rolls won, highest first, next to your fair share (e.g. "45% (fair 33%)"). Bar color shows whether that's lucky for the field sizes you rolled against.
  - **Roll luck:** how unusual a player's average roll is versus fair dice, as a percentile. More rolls make it more confident, and you need 5+ rolls for a rating.
  - **Loot luck:** loot rolls won versus fair share. With 4 people rolling Need, each expects to win 25% of the time.
  - **Need vs greed:** the share of each player's loot rolls that were Need, neediest first.
  - **Average roll** and **Rolls:** the raw numbers.
- **Uncontested rolls:** if you're the only one rolling in the top tier (the only Need, or the only Greed when nobody Needed), it's an uncontested win. It's tracked, but it isn't a contest and doesn't affect loot luck. Greeding when someone Needed is "outranked" and doesn't count against you either. The roll number itself always counts toward roll luck.
- **Ratings:** Cursed (<5%), Unlucky, Average, Lucky, Blessed (>95%). A skull marks the unluckiest player and a star the luckiest.
- **Hover a row for:** average vs 50.5, best/worst roll, 1s rolled, loot won vs fair share, losses by 3 or less, average winning roll, and the last 10 rolls (color-coded).
- **Streak popups:** a banner slides in with a sound (an epic-loot jingle for lucky, a quest-failed sting for unlucky) when you hit a streak:
  - **Loot streaks** go by real odds, so a run has to be genuinely rare. Two straight wins against 3 others is about 6%; 4 straight 1-on-1 losses is also about 6%. Tiers at 10%, 2% and 0.4%: Lucky streak, On fire, Blessed by RNG, or Unlucky streak, Cursed, The RNG hates you.
  - **Roll streaks:** 3 or more rolls in a row of 76+ or 25 and under.
  - Click a popup to dismiss it. Under **options** on the meter you can turn popups and sound on or off, include your group's streaks, and preview both popups. The slash versions are `/luck popups`, `/luck sound`, `/luck streaks me|group` and `/luck test`.
- **Buttons:** **announce** posts to party/raid, guild or say (see Announce). **reset** clears the current instance (session), after a confirmation, whichever view you are on. Clear this character's or all characters' luck and loot in Settings → Roll luck → Clear luck and loot (also asks first; all characters includes Luck MMR).
- **Players (loot history):** `/fw` → Loot → **Players** (or `/fw loot players`) lists everyone whose loot you've seen in your groups, across all your characters: total value looted, items, runs together and when you last saw them, most loot first, with a search box. Hover a player for their 5 best drops. Tabs above the list: **All players**, **Favorites** and **Guild** (when you're in one). Click the **heart** to make someone a favorite (it turns red): favorites are listed first, and the Favorites tab shows only them. **Guild** shows your whole guild roster: the people you've looted with, by loot value, then everyone else marked "no loot yet". Guild members are tagged <guild> in All players. The **x** at the end of a row takes a player off the list (it clears their loot history after you confirm; their roll luck stays, and they come back if you loot with them again). Clearing all characters' luck and loot (Settings → Roll luck) also clears this.
- **Loot tab:** the meter has **Luck** and **Loot** tabs. Loot value is tracked two ways, and each is its own entry in the title dropdown: **AH value** (each item at its AH price after the cut, or vendor if higher; the default) and **Vendor value** (what a vendor pays). Loot lists each player's total, most first, with the group total underneath; the announce button posts whichever one you're looking at. Vendor totals start with 1.0.55, so loot recorded before that only has an AH value. The Luck tab is unchanged. Loot value is what the announce button posts by default. Turn it off under Settings → Roll luck, which also removes the tabs.
- **Announce:** the **announce** button (on both the simple and detailed meter) posts to party/raid, guild or say, or just your own chat. It remembers your last pick. By default it posts only each player's loot value. Tick more under **Include** in the same menu: luck % and rating, points vs group, average roll, contested wins. Solo, "party/raid" shows it only to you. `/luck announce [party|guild|say|me]` does the same.
- **Commands:** `/luck` toggles the meter. `/luck auto` opens it automatically when your group rolls. `/luck wipe character confirm` clears this character's stats, and `/luck wipe confirm` clears the all-characters total.

## Performance
Prices are cached until Auctionator's data changes, and gear comparisons until your gear or spec changes. Recipe details are read once, and the Auctionator lookup only checks new items, spreading the work under ~2 ms per frame. Picks never recompute in combat. `/fw perf` shows how long each part takes (`/fw perf reset` clears it).

## Commands
`/fw` hub (also `/forgewise`, and the old `/wfd`) · `/fw list` · `/fw options <page>` · `/fw find <word>` · `/fw theme <look>` · `/fw perf` · `/fw trainer` · `/fw fp` · `/fw guide [profession]` · `/fw ours` · `/luck` · `/fw skip/unskip/skipped` · `/fw stats` · `/fw casterspec <spec|auto>` · `/fw tankblend <0-1>` · `/fw hitcap melee|spell <n>` · `/fw lookahead <n>` · `/fw age <days>` · `/fw owned` · `/fw recover` · `/fw tooltip` · `/fw panel` · `/fw highlight` · `/fw degate` · `/fw deminprofit <gold>` · `/fw detooltip` · `/fw glow` · `/fw reset` · `/fw help`

## Luck MMR (v0.10)
- A rating that follows your recent luck on loot that matters. It starts at 1500. Each roll moves it up to ±8, contested loot rolls move it 24 × (won − fair share), and it drifts 1% back toward 1500 on every update.
- **Only these loot rolls move it:** gear that's an upgrade for one of your specs (leveling or endgame), and Bind on Equip items worth 20g+ at the Auction House (with no AH price, BoE blues and purples count). Change the 20g under Settings > Roll luck. `/random` rolls and everyday loot still count toward luck %, wins and streaks, just not MMR.
- Tiers: Cursed <1300 · Unlucky <1450 · Average <1550 · Lucky <1700 · Blessed 1700+.
- **Two ratings**, both on by default and each can be switched off: **Account-wide** (all your characters) and **Character** (this character only). Toggle them in the meter's ⚙ menu or with `/luck mmr account` / `/luck mmr character`.
- **Sharing:** addon users send their ratings to each other over the hidden addon channel (group, guild, and a quiet whisper when you hover someone). Turn it off with `/luck share`.
- **Player tooltips:** hover a player to see their ratings, like GearScore. For players without the addon you get an estimate from rolls you've seen them make, marked "(est.)".
- **Meter:** pick "Luck MMR" in the dropdown. The meter window can be resized from its bottom-right corner (right-click the corner to go back to auto size), scrolls with the mouse wheel, and can be locked (⚙ menu or `/luck lock`).

## Setup
- **First login** opens a short setup with **one checkbox per feature**: Specs, **Loot alerts**, **Professions** (with **Recipe vendors**), **Roll luck** and **Lookup drops**. Each page shows an example of what the feature does; Loot alerts plays a miniature tier 1 celebration with its sound right in the example box.
- A feature's checkbox turns on all of its settings at the recommended values, or turns them all off. Every detail can be fine-tuned later in `/fw settings`, where each option with an example has an **Example >** link.
- **Recommended for a new install:** loot alerts on; professions and recipe vendors on; Auction House price sharing on, Disenchant tab off, disenchant values on tooltips only for enchanters; gear upgrade tooltips off; luck popups and MMR tooltips off (roll luck and Luck MMR are still tracked); drop lookup off (loot tracking, wealth and Luck MMR keep running in the background); world map pins off. Auction House, gear upgrades, Luck MMR, the world map and the drop window's extras have no setup page.
- **Updating keeps your settings:** these defaults only apply to a brand-new install. Anyone who already has Forgewise keeps every setting exactly as it was.
- **Skip setup** keeps the recommended settings.
- **Specs:** pick the specs you play. Gear upgrade lines are then scored per spec. Specs that value gear the same share one line (Arms/Fury). Specs that don't get separate lines (Fire and Frost Mage). Your own school's spell damage counts the same as plain spell damage, so +Shadow is worth the same as +spell damage for a Shadow Priest. Specs are saved per character, and a new character gets just the spec picker.
- `/fw setup` runs setup again. `/fw specs` changes specs only.

## Backup / move between computers (v0.12)
- `/fw export` shows a code, already selected, with your settings, roll history, Luck MMR, tracked items, and the current character's specs and rolls. Copy it and keep it somewhere safe.
- `/fw import` restores from a code. Paste it, check the summary, then choose what to restore. Character data only restores onto the character it came from (log in as them and import there). Window positions stay as they are on this computer.
- `/fw import undo` puts back what you had before the last import.
- Codes are read as data and never run as code, so a code from someone else can only set Forgewise data. Damaged or incomplete codes are rejected and nothing changes.
- Your data already survives addon updates and setup reruns: it lives in `WTF/Account/<account>/SavedVariables/`, not in the addon folder.

## Loot drop sounds (v0.14)
- A sound plays the moment an epic or rare Bind on Equip item drops (loot window or group roll), once per item.
- Pick each tier's sound under Settings → Loot alerts → Sounds. The choices are three original epic sounds (Radiant Bell, Temple Gong, Starfall), three rare ones (Silver Clink, Crystal Chime, Coin Toss), a few WoW sounds, or your own files (`epic.ogg`, `rare.ogg`, `custom1.ogg`, `custom2.ogg`). Add your own `Sounds/epic.ogg` and `Sounds/rare.ogg` to replace them. `Sounds/README.txt` explains how to take them from a NeverSink/FilterBlade Path of Exile loot filter. Fully restart WoW after adding files.
- `/fw sounds` toggles all drop sounds, `/fw sounds epic|rare` toggles one tier, and `/fw sounds test epic|rare` plays one. **Simulate rare / epic / tier 1 drop** (Settings → Loot alerts) or `/fw sounds sim rare|epic|tier1` plays the whole thing a real drop gets with your settings: sound, popup, glow and sparks.

## Lookup drops (v0.17)
- **Bag button** on your target's portrait, or anywhere on screen if you set it to free. Click it for your target's drops, or right-click to search which mobs drop an item. `/drops` and `/drops <item name>` do the same.
- **Dungeon tab** (inside a dungeon or raid, or `/fw dungeon`): every boss with its drops and chances (click a boss for its full loot), then the drops only that dungeon's trash has (blues, plus Bind on Pickup greens), then items new in Forever that you've looted there. The 26 classic dungeons and raids are covered.
- **In dungeons** the game hides which mob you're targeting. Forgewise narrows that dungeon's mobs down by the target's level, elite/boss status and creature type. If only one fits, it's shown as normal. Otherwise the window shows the most common match with a **1 of 3 ›** switcher (hover it for the list). If nothing can be worked out, the button is grey and opens the Dungeon tab (or this session's loot in `/fw loot`).
- **Window:** the mob's level, **how many you've killed** and how many you've looted at the top, then AH value, vendor value and expected value per kill, then tabs for Drops, One-time, Lifetime and Dungeon. The Quest tab is off by default; quest items are listed under Drops in a **Quest items** section (turn the tab back on in Settings). Session loot lives in `/fw loot` > Session.
- **Sort:** the **sort** button at the bottom right cycles **value per kill** (chance x price, the default), **item value** (priciest first) and **chance**. Rare drops stay on top and World drops stay at the bottom whichever you pick.
- **Empty corpses:** solo kills of yours that leave nothing to loot count as corpses with nothing on them, so Forever rates and value per kill include the kills that drop nothing (classic rates already do). The top line shows **killed** and **looted** separately.
- **Data:** rates start from classic WoW's loot tables (CMaNGOS classic-db, GPL v3) as an estimate, then blend into real Forever data from corpses you loot. Items that are new in Forever appear as they drop. Sharing (on by default) swaps drop counts with other addon users in your group and guild.
- **Extras:**
  - **Reverse lookup:** Ctrl-click an item, or search by name, to see which mobs drop it.
  - **Highlights:** marks for gear upgrades (^), recipe reagents (R) and tracked items (*).
  - **Mob tooltips:** value per kill, value per minute once you have a few kills, and a great / good / average / poor rating: the mob's loot value per kill at AH prices (AH after the cut, or vendor if higher) against the median regular mob of its level priced the same way with your AH data. Great is 2x or more, good 1.25x, average 0.75x to 1.25x, poor under 0.75x.
- **License:** because it includes GPL v3 data, Forgewise is released under the GPL v3. See LICENSE.txt and CREDITS.txt.

## Drop window extras (v0.19)
- **Rare drops** (only a handful of mobs drop them, like a dungeon's shared pool or a boss's own loot) are listed first, and **World drops** (Staff of Jordan and friends) last. Both skip the minimum-chance filter because they're worth knowing about even at 0.04%. Rare shows the top 10 and World the top 5 by value; click the section header to show all. Hovering shows how many mobs drop the item (classic data).
- **Icons:** each row keeps its small icon. Hovering an item shows the full item tooltip with a large icon beside it.
- **Lifetime tab:** everything you've actually looted (not just what was on the corpse). The value boxes show **AH value** (after the cut, or vendor price if it can't be sold there), **Vendor value**, and **Coins**. Best loot comes first, and grey items fold into one row with their total vendor value (turn on "Lifetime: list grey items" to list them one by one). Opened from a mob's drops, it shows everything you've looted from that mob and how many you've killed; **< All mobs** goes back to everything. Switch between **Items** and **By mob**; click a mob to see everything you've looted from it. Switch between **Character** and **Account**. The Drops tab footer also shows your own lifetime haul from that mob. `/fw lifetime` opens it.
- **Drop popup:** epic and rare BoE drops now show a popup with the item and its AH value, solo or in a group. The sound also triggers from the "You receive loot" message, so fast auto-loot, roll wins and containers are caught too.

## Wealth (v0.19, now Hub > Loot > Wealth)
`/fw wealth` (or Hub > Wealth). It has a card for this character and a card for the account, showing gold, bags and bank, plus how much gold you've made this session. Below that is a table of every character (gold, items, total, last updated) and the account's most valuable items. **Click a character** (or either card) to see every item it holds, most valuable first, with a search box; hover an item to see how many are in bags and bank (or on which character). Items count at AH value after the cut (or vendor price if higher or soulbound). Banks update when you open them, so visit a bank once on each character. Equipped gear isn't counted. The minimap button's tooltip shows both totals.

## Luck, simplified (v0.20)
- The **luck meter** (`/luck`) now shows just your current group's luck this session (only you when solo), luckiest first. It has no dropdowns, tabs or search. Its **more** button opens the hub.
- **Luck MMR** shows only on player tooltips and in the hub.
- **Hub > Roll luck** has four tabs:
  - **Overview:** your MMR, this session's luck and this character's luck, with buttons for the meter, the detailed meter and reporting to your group.
  - **Party / Raid:** everyone in your group with their Luck MMR, highest first, plus a search box and a sort toggle.
  - **All players:** everyone you've rolled with.
  - **Settings.**
- Nothing was removed. The **Detailed meter** button (or turning off Settings > "Simple meter") brings back every view, the character and all-character tabs, and the item tracker.

## Loot page (v0.21)
**Hub > Loot** (`/fw loot`) works like RuneLite's loot tracker. It has two tabs:
- **Loot:** totals at the top (AH value, vendor value, coins, corpses looted), then every drop the addon has recorded, most valuable first. All greys are one "Grey items" row showing their total vendor value. **By mob** shows a panel per mob with an icon grid and counts; greys are one icon there too, and coins another. You can switch between **This character** and **Account**.
- **Wealth:** gold, bags and bank for this character and the account, plus the characters table (`/fw wealth`).

## Dashboard and Settings (v0.22)
`/fw` opens the **Dashboard**, which shows what the addon is tracking: a card each for Loot, Wealth, Luck MMR, Professions, Gear and Flight paths (click a card for details). The tracking pages are:
- **Loot:** three tabs. **Loot** is everything you've looted, best first, with greys grouped. **Session** is this session's value, per-hour rate and items. **Wealth** shows gold, bags and bank.
- **Luck:** your Luck MMR, Party / Raid, and All players.
- **Professions:** skill, cheapest next skill-ups and most profitable crafts for each profession.
- **Gear:** your specs and stat priorities.
- **Flight paths:** unlearned flight masters on your continent.

**Settings** (the button at the top of the left menu, or `/fw settings`) holds only settings: General, Loot alerts, Professions, Auction House, Gear upgrades, Roll luck, Lookup drops, Loot & wealth, World map, Appearance and Integrations. The search box searches settings.

**Window size:** drag the grip in the bottom-right corner to resize the window (it remembers the size). **Size: unlocked/locked** next to it locks the size so it can't be changed by accident; right-click it to go back to the default size. Loot alerts is laid out as Which drops → Valuable drop style → Sounds → Try it → Options.

## Drop data sources (v0.23)
- Drop rates come only from the bundled databases by default. CMaNGOS classic-db is cross-checked with the VMaNGOS world database: where both list a drop and agree within 2x, the rates are averaged; where they disagree, CMaNGOS is kept. 168 mobs only VMaNGOS has are added.
- The addon no longer blends your kills into the rates. To turn that back on: Settings > Lookup drops > "Blend my own loot into drop rates" (sharing only works with it on).
- **Wowhead:** click **WH** in the drop window's title bar, or Alt-click any row, to get the Wowhead Forever link for that mob or item ready to copy.
- **Your own rates:** in the Lifetime tab (click a mob) and in Loot > By mob, hover an item to see your rate ("30 in 100 corpses") next to the database rate.

## Quest tracker (v0.23.1)
With Polestar installed, the game's quest tracker is hidden by default (Polestar shows your quests). Turn it back on in Settings > Integrations > "Hide the game's quest tracker".

## History charts (v0.24)
- **Loot > Wealth** has a wealth history chart for this character or the whole account. **Luck > Overview** has a Luck MMR history chart (character and account lines).
- Both have **Session**, **Daily** (last 30 days, the default) and **Weekly** (last 26 weeks) ranges. Hover a point for its value. Under each chart is one line of numbers. Wealth: session, today, 7-day and 30-day change, and peak. MMR: now, session change, 7-day and 30-day change, peak and low.
- History is recorded from now on: wealth whenever your gold or bags change, MMR after rolls. Days you don't play carry the last value forward.
- Flight paths are no longer on the Dashboard; the map pins and `/fw fp` still work.
- Loot displays show **vendor value** next to AH value everywhere: the Dashboard card, Loot and Session totals, every item row, and each mob panel.

## Picks panel tabs (v0.25)
The panel beside the profession window opens on **Next**: the Wowhead guide step and the Addon pick (only the ones you have turned on, merged into one row when they agree). **Profit** and **Upgrades** have their own tabs with the top 3 each, and the panel remembers your last tab.

## Shared AH prices (v0.26)
WoW Forever has one auction house per ruleset + faction + region, so your guild and group share your market. After each Auctionator scan, Forgewise sends the fresh prices of items it uses (recipe materials and products, disenchanting materials, your loot) to guildmates and group members who also run it. Theirs fill in prices you are missing or that are older (labelled "shared"). A price from one player is used when you have no price of your own; if you do, it has to be within 2x of yours (two players agreeing always counts). Prices heard from outside your guild are passed on to your guild, so they spread as people group up. Nothing is sent inside instances. Settings > Auction House has the switch, a status line, "Share my prices now" and **Get prices from my party** (`/fw pp`): it asks the people you're grouped with for everything Forgewise prices for you that you haven't scanned today, and they answer from their whole Auctionator scan from today or yesterday, not only items their own recipes use. The page also lists who in your group runs Forgewise and which version. Every version shares with every other: the message format hasn't changed since 1.0.5. Players on versions before 1.0.53 answer only from today's scan and only for items their own recipes use, and they take one request message at a time, so with one of them in your group the rest of a long request goes out 45 seconds apart.
