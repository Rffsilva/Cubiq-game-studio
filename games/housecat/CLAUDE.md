# Housecat: notes for Claude

One game, made with Cubiq. It lives in the studio repository (see `../../CLAUDE.md`) and may move to one of its own:
keep everything in `games/housecat` and `sources/housecat`.

**Read `../../sources/housecat/DESIGN.md` first**: the whole idea, what this first chapter is, and which choices are only proposals.
The RPG chapters are not to be built before the owner has refined them.

- The house, cast, sounds and screens are built from `../../sources/housecat` (its README has the commands). Change them there.
- The scripts are written here, in `scripts/`. `lamps.luau` is the exception: the house build writes it.

| Script | What |
|---|---|
| `main` | the days, the list of three, saving, the menu, the clock, light and music |
| `cat` | moving, the camera, resting, pouncing, what E does |
| `prey` | flies and mice |
| `him` | the human: his route through the house, his day, what he says |
| `house` | lamps, screens, the bowl, things that fall, the crate, the light over the garden |
| `places` | where everything is; his timetable; the favourite spots |

Slow motion: the engine has none, so the game keeps its own. `U.rate` is 0.25 while a cat focuses. Everything that is not the cat
must count time with `U.now()` (never `game.time()`) and use the `dt` it is given; clips need a `_slow` copy (`cast/build.py`);
bodies that fall are held back in `house.luau` (`H.pace`). New powers cost food: put the cost in `C.COST` and refuse with `too_hungry`.

Look: the cast and the small things are smooth models (`look = "smooth"` in `voxel.project.toml`), the house stays voxels. Voxel limbs
came apart at the joints when they bent. The voxel parts are still there underneath, for hits and for what he carries.

Traps:

- Everything is 4 times real size: the cat is 1 m at the shoulder, he is 7.1 m. He is modelled at 1.78 m and drawn with `scale = 4`.
- The player's own figure is hidden and the cat one sees is an entity that goes with it (`cat.luau`, `body`): the engine turns
  a player's figure with the camera, and a cat should face where it goes. Play clips on `c.body`, never on the player.
- `lighting_set` replaces all of the world's light: send the whole table in `sources/housecat/house/build.py`.
- The sun nap test in `cat.luau` (`in_sun`) uses the sun's path: heading 0, height 44. Change both or neither.
- He does not use the engine's path finder: he walks the points in `places.luau`. New furniture must leave them free.
- A tick may use 50 ms of script; `game.voxel` in a loop over a room does not fit.
- `game.pause` comes 0.2 s after the menu opens. Paused at once, engine 0.9.0 sometimes never shows the menu, and drops the Esc
  that should close it. Keep the delay until the engine is fixed.
