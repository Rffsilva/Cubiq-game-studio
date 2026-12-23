# How Kingdom Fighters is made

The game is the Cubiq rebuild of our own Godot game of the same name. The rules, numbers, words, icons and
sounds come from a clone of that game; the figures, castle, dungeons and lands are new, painted here in voxels.
`DESIGN.md` is the contract every part follows.

| Folder | What |
|---|---|
| `lib/` | `mcp.py` talks to `cubiq mcp`; `canvas.py` paints voxels with numpy |
| `data/` | turns the original's data files into `scripts/d_*.luau` |
| `heroes/`, `beasts1/`, `beasts2/` | the ten classes with armour and weapons; goblins, skeletons, orcs; trolls, demons, dragonkin; bosses and gods |
| `effects/`, `foes/`, `sheet/`, `modes/` | looks of Skills, props of bosses, drops, props of the modes |
| `castle/`, `lands/`, `dungeon/`, `world/` | the places |
| `ui/`, `sound/` | icons, screens, glossary; sounds and music |
| `fight/`, `skills/` and every `test.py` | tests in a running game |
| `film/` | `film.py` films the real game window without a screen or a fast computer (needs ffmpeg, xvfb, a C compiler) |
| `test/` | `copy.sh` makes a copy to work in, `pt.py` drives a bot |

Needs Python 3 with `numpy scipy pillow`, `cubiq` on the PATH (or `CUBIQ=/path/to/cubiq`), and `KF=/path/to/the/original`.

```sh
python3 data/convert.py $KF ../../games/kingdom-fighters/scripts   # the numbers, only when the originals change
python3 build.py ../../games/kingdom-fighters            # everything else, about 45 minutes
python3 build.py ../../games/kingdom-fighters castle ui  # some parts
```
