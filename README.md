# Pytte Raid Guide

One-minute boss guides for the WoW Forever raids, in the game: Hyjal Summit, Barrow Deeps and Onyxia's Lair.

The same guides are on the web at [raids.axlrod.dk](https://raids.axlrod.dk), with a raid planner whose plans load in the addon.

- **Fight:** a diagram of each stage of the fight on the real boss room seen from above (click a stage and the markers move to it), plus the plan, what each role does, what wipes you, timings, what to bring and which bonus gear works there.
- **Loot:** every drop with its chance, filtered to your class and spec. Hover for the game's tooltip, Shift-click to link it, Ctrl-click to try it on.
- **Raid map:** the whole raid from above, on the game's own map art, with every boss where they stand. Click one to open its guide (`/prg map`).
- **Tier set:** your Tier 1 pieces, set bonuses and where each token drops.
- **Gear check:** a popup when gear in your bags gets a bonus where you stand (Snowy, Haunted...) or against the boss you target (Undead, Beast...), with one click to put it on and, later, to put your old piece back. `/prg gear` turns it off.

**Raid notes:** the Notes tab holds a note per boss, one for the whole raid, and a private one. Write plain lines such as `0:45 every 60 Healers: dispel the roots`: times count down in the fight, and a line lights up for whoever it names (a player, role, class, raid group or marker like `{t2}`). The leader or an assistant saves it and everyone with the addon gets it; people who join late fetch what they miss. `/prg note` shows or hides the note on screen, `/prg note lock` locks or unlocks it.

**Method Raid Tools:** people who have MRT and not this addon get the note for the current boss in MRT, and notes sent from MRT by the leader or an assistant show up here. If MRT isn't installed, `/rt note`, `/rt editnote`, `/rt note set <boss>` and `/rt note timer` work here.

**Raid plan:** the raid leader or an assistant clicks a marker to choose who stands there, and drags anything on the map to move it on any stage: markers, the boss, adds, danger zones, arrows and labels (Reset spots puts them back). Right-click the map to add raid markers, circles, arrows and words. Plans are saved per boss, so you can make them before the raid forms ("People you've raided with" lists recent raiders by role). Everyone in the group with the addon gets the plan and sees the same names and spots; the leader's plan beats an assistant's. The game blocks addon messages during boss fights, so changes made mid-fight go out once it ends. Without a plan, names come from group roles.

The guide switches to the boss you pull. **Post plan to raid** sends a one-line plan to raid chat.

Open it with `/prg` (or `/raidguide`) or the minimap button. `/prg <boss>` opens a boss; `/prg post` posts its plan. `/prg import` loads a raid plan from text, or copies yours.

## Where the guides come from

The tactics, timings and loot come from Warcraft Logs, Wowhead and player write-ups, and get updated as more kills come in. Bosses nobody has killed yet are marked "sealed" and their guides come from game files.

`Data.lua` and `Media/` are generated; don't edit them by hand. Push a `vX.Y.Z` tag to release it to GitHub and CurseForge.
