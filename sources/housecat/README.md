# How Housecat is made

`DESIGN.md` is the plan: the whole game, and what this first chapter holds.

| Folder | What | Writes |
|---|---|---|
| `lib/` | `mcp.py` talks to `cubiq mcp` | |
| `house/` | the house and garden, painted with NumPy | the world `house`, materials, light, `scripts/lamps.luau`; `places.json` lists where things are |
| `cast/` | the cat, the human, prey and small things: Clay models (`clay/`), Kata movements (`moves/`), drawn as smooth skins; `shrink.py` makes their pictures smaller | models, rigs, clips |
| `fight/` | the wasp fight and everything somebody touches: the fighting bodies (`clay/`), movements and camera taken over from the trailer's shots (`reel.py`, `touch.py`), looks and backdrops, the storybook light (`light.py`); `play.py`, `film.py` and `tests.py` play the game and take pictures, `dev.luau` adds chat commands for them (copy it into a copy of the game, never ship it) | models, clips, looks, flares, `scripts/reel.luau` |
| `sound/` | every sound and both tunes: `make.py` models how each is made (a throat, a struck mug, moving air, a plucked string) and writes it as Hum in `hum/`; `build.py` renders them at their loudness; `ear.py` asks a sound recognition model what it hears | `assets/sounds` |
| `ui/` | the HUD and the menu | `assets/ui` |

The game's scripts are not here: they are written in `games/housecat/scripts`.

Needs Python 3 with `numpy pillow`, and a `cubiq` newer than 0.12.0 on the PATH (or `CUBIQ=/path/to/cubiq`). From the top of the repository,
one after the other (only one program can write a project at a time):

```sh
python3 sources/housecat/house/build.py games/housecat          # replaces the world
python3 sources/housecat/cast/build.py games/housecat           # all, or names: cat,him/sit
python3 sources/housecat/fight/build.py games/housecat          # fighting bodies, furniture skins, clips, looks, backdrops
python3 sources/housecat/fight/light.py games/housecat          # storybook light; takes the block bowls out of the world
python3 sources/housecat/sound/make.py                          # models to Hum text; all, or names: purr,meow
python3 sources/housecat/sound/build.py games/housecat          # Hum to the game; always after make.py, it sets the gains
python3 sources/housecat/ui/build.py games/housecat
```
