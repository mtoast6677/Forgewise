# Notes for agents working on Forgewise

- Client: WoW Forever on the Midnight client, `## Interface: 16001`. Lua 5.1.
- Never assign Blizzard globals (e.g. `StaticPopupDialogs = StaticPopupDialogs or {}`); only add our own keys. That causes "action only available to the Blizzard UI" taint. run66 checks this.
- Run tests: `pip install lupa luaparser && python3 tests/run_all.py` (all must pass). Add a new `tests/runNN.py` for each fix; copy the header of run65 for a full addon load with stubs.
- Build: `python3 tools/build.py` → `dist/Forgewise-<ver>.zip`.
- Version lives in `Forgewise/Core.lua` (`ns.version`) and `Forgewise/Forgewise.toc`; bump the patch number (1.0.x) for every release.
- Player names in WoW Forever always have a first and last name.

## Weekly bug triage
Read issues opened or updated in the last 7 days (label `bug`). For each: restate the problem, check the attached report (version, error log), try to reproduce with a test, and draft a fix on a branch `fix/issue-<n>` with a test. Do not merge, release or comment publicly without the owner's OK. Finish with a short summary: new issues, likely cause, fix status, anything that needs the owner.
