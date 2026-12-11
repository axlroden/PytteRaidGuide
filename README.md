# Pytte Raid Guide

One-minute boss guides for the WoW Forever raids, in the game: Hyjal Summit, Barrow Deeps and Onyxia's Lair.

- **Fight:** a diagram of each stage of the fight, with your raid's names on the markers (Play steps through them), plus the plan, what each role does, what wipes you, timings, what to bring and which bonus gear works there.
- **Loot:** every drop with its chance, filtered to your class and spec. Hover for the game's tooltip, Shift-click to link it, Ctrl-click to try it on.
- **Tier set:** your Tier 1 pieces, set bonuses and where each token drops.

The guide jumps to the boss you pull. **Post plan to raid** sends a one-line plan to raid chat.

Open it with `/prg` (or `/raidguide`) or the minimap button. `/prg <boss>` opens a boss; `/prg post` posts its plan.

## Where the guides come from

The text, diagrams and loot are built from the Forever raid guides website (Warcraft Logs, Wowhead and player write-ups), so the addon gets a new version when the guides change. Bosses nobody has killed yet are marked "sealed" and their guides come from game files.

## Building it

`Data.lua` and `Media/` are generated; don't edit them by hand. From the website's folder:

```
node tools/build_addon.mjs      # Data.lua + the pages to draw
python tools/render_addon.py    # Media/ (draws the changed pages with Edge)
python -I tools/test_addon.py   # runs the addon against a stub of the game's API
```

Push a `vX.Y.Z` tag to release it to GitHub and CurseForge.
