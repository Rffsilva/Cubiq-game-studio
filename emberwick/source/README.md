# How Emberwick is made

Everything in `../project` comes from the text and Python in this folder. `DESIGN.md` is the contract every part follows: map, scale, colours, cast, clips, sounds.

| Folder | What | Writes |
|---|---|---|
| `lib/` | `mcp.py` talks to `cubiq mcp`; `canvas.py` paints voxels with numpy; `mats.py`, `pieces.py` | |
| `land/` | the island, one Python file a place | voxels in `out/*.pkl` (not committed), things in `out/places_*.json` |
| `cast/` | people and monsters: Clay models (`clay/`), Kata movements (`moves/`), clip tables | rigs, models, clips |
| `cast/smooth/`, `folk.py`, `skins.py` | the smooth look of the same cast | `../smooth` |
| `sound/` | Hum source of every sound and tune | `assets/sounds` |
| `game/` | scripts (Luau), words, quests, screens, scenes, light | the rest |
| `test/` | an AI player that finishes the game, and the film maker | |

Needs Python 3 with `numpy scipy pillow`, and `cubiq` on the PATH (or `CUBIQ=/path/to/cubiq`). Runs on Linux and Mac.

## Change something small

The scripts, words and sounds can be changed in `source/` and sent again. Work in `source/`, or in `project/` through the engine's tools, but carry changes made in `project/` back here: `game/build.py` overwrites the scripts, words, quests, screens and light in the project.

```sh
python3 game/build.py ../project         # scripts, words, quests, screens, light
python3 cast/people.py bake wick:swing_1 # a movement again from its Kata text (uses the project in $PROJECT)
```

## Rebuild the island

```sh
cd land
for p in village lowwick mine cliffs tower; do python3 $p.py; done   # about 2 minutes each at most
python3 nature.py                                                    # last: it grows around the others
for p in nature village lowwick mine cliffs tower; do python3 places.py $p; done
python3 island.py ../../project          # sends only what changed; --fresh sends everything
```

## Rebuild sounds and cast

```sh
python3 sound/build.py ../project
python3 sound/loops.py ../project/assets/sounds     # joins the parts of each tune
python3 cast/recast.py ../project                   # takes the old cast's colours out first
PROJECT=../project python3 cast/people.py
python3 -c "import sys; sys.path[:0]=['cast','lib']; import monsters; from mcp import Mcp; m=Mcp('../project'); monsters.build(m, force=True); m.close()"
```

**Trap:** a project has 3840 material ids and never uses one twice. Rebuilding the cast many times uses them up, and a project past id 4095 cannot be opened. After several rebuilds start from a new project. Never free ids by editing files by hand.

`sound/gen/` holds the programs that composed the tunes. The `.hum` files are the source; you need `gen/` only to compose new ones, with the engine's `hum` example (`HUM=/path/to/hum`).

## Test

```sh
test/copy.sh /tmp/emberwick-test                         # a copy with test commands in it
python3 test/full.py /tmp/emberwick-test                 # the whole game, start to end
python3 test/p2.py /tmp/emberwick-test tower -v          # one stage
python3 test/bosses.py /tmp/emberwick-test               # the four bosses
python3 test/film.py /tmp/emberwick-test town /tmp/film  # pictures of a scene, 15 a second
```

`test/run-voxel.txt` and `test/run-smooth.txt` are full runs from 2026-12-23: 1138 s of game time, no deaths, 26 of 32 lamps. They used an engine with the fix from [Cubiq-Engine PR 115](https://github.com/Rffsilva/Cubiq-Engine/pull/115) (`go_to` notices a missed leap), which came after 0.7.0.
On plain 0.7.0 `full.py` plays up to the end of the mine and then gets stuck at a jump on the way out; use `p2.py` for the later stages, or a newer engine. The jump itself can be made: `run-voxel.txt` gets through it.
