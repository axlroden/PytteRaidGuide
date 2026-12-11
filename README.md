# Pytte Raid Guide

One-minute boss guides for the WoW Forever raids, in the game: Hyjal Summit, Barrow Deeps and Onyxia's Lair.

- **Fight:** a diagram of each stage of the fight (click a stage and the markers move to it), plus the plan, what each role does, what wipes you, timings, what to bring and which bonus gear works there.
- **Loot:** every drop with its chance, filtered to your class and spec. Hover for the game's tooltip, Shift-click to link it, Ctrl-click to try it on.
- **Tier set:** your Tier 1 pieces, set bonuses and where each token drops.

**Raid plan:** the raid leader or an assistant clicks a marker to choose who stands there, and drags markers to move them on any stage (Reset spots puts them back). Plans are saved per boss, so you can make them before the raid forms ("People you've raided with" lists recent raiders by role). Everyone in the group with the addon gets the plan and sees the same names and spots; the leader's plan beats an assistant's. The game blocks addon messages during boss fights, so changes made mid-fight go out once it ends. Without a plan, names come from group roles.

The guide switches to the boss you pull. **Post plan to raid** sends a one-line plan to raid chat.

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
