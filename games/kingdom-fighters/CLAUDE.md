# Kingdom Fighters: notes for Claude

- `sources/kingdom-fighters/DESIGN.md` is the contract: who owns which script, what each offers, the map, sizes and names. Read it first.
- `scripts/d_*.luau`, `quests_data.luau`, `sound_data.luau` and everything in `assets/` are made by `sources/kingdom-fighters`: change it there, then build that part again.
- The fight follows the original's rules at 30 ticks a second. Numbers of the data are in the original's 60ths and pixels; `units.luau` turns them.
- All scripts together have 50 ms a tick. A model shown for the first time costs 8 to 25 ms: spread them.
- The player's own engine figure is hidden; `f.body` is the figure one sees.
- Work in a copy: `sources/kingdom-fighters/test/copy.sh NAME`.
