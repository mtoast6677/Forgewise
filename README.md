# Forgewise

A World of Warcraft (WoW Forever) addon for crafting: profitable crafts from Auctionator prices, cheapest skill-up routes, crafted gear upgrades, recipe vendors, disenchanting, loot sounds/filter and luck tracking.

- Download: [CurseForge](https://www.curseforge.com/wow/addons/forgewise)
- Report a bug: in game type `/fw bug` (copies a ready-made report), then [open an issue](https://github.com/mtoast6677/forgewise/issues/new/choose).

## Layout
- `Forgewise/` – the addon (copy this folder into `Interface/AddOns/`)
- `tests/` – Lua tests run through Python (`pip install lupa luaparser`, then `python3 tests/run_all.py`)
- `tools/build.py` – validates every Lua file and zips `dist/Forgewise-<version>.zip`
- `tools/routes`, `tools/sfx` – scripts that generated the route data and sounds

Licensed GPL-3.0. See CREDITS.txt in the addon folder for third-party data.
