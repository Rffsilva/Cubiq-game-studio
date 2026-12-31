# Akari and Toru

The two fighters of the engine team's battle film, the two rivals of
Moonlit Blade since 0.5.0. The game has its own copy of what it needs in
`games/moonlit-blade/assets/`; the shouting faces stay here.

![Akari cuts at Toru](pictures/slash-wide.jpg)

| | Akari | Toru |
|---|---|---|
| Who | a swordswoman of fire, 1.70 m | a storm fist fighter, 1.86 m |
| Holds | a long sword, right hand | nothing: bandaged fists |
| Close up | [picture](pictures/stance-akari-close.jpg) | [picture](pictures/stance-toru-close.jpg) |

| Folder | What |
|---|---|
| `models/` | the finished Clay text. `_shout` is the same person with an open mouth. `sword` is Akari's; `fist` is a roll of bandage in Toru's hands that makes the fingers close |
| `bodies/` | the Python that writes both bodies: `face.py` (the anime face, hair locks), `akari.py`, `toru.py`. Change a fighter here, then run `python3 bodies/build.py` |
| `moves/` | the choreography of the film as Kata text, one file a fighter, 46 seconds |
| `put.py` | puts all of it into a Cubiq project |
| `pictures/` | how they looked on the film's stage |

## Put them into a project

```sh
sources/moonlit-blade/fighters/put.py path/to/project          # about 2 minutes
sources/moonlit-blade/fighters/put.py path/to/project moves    # only the moves again
```

It needs Python 3.11 and the engine, found as `tools/cubiq` finds it. Tried with
0.15.0 in an empty project, not in Moonlit Blade. It writes the people `akari`,
`akari_shout`, `toru` and `toru_shout`, about 8 MB each once built.

## The duel

Each file in `moves/` is one long clip, `duel`, that carries the body by itself,
so the two only meet when they start together, 14 metres apart, face to face:

```lua
local a = game.spawn({kind = "npc", name = "akari", rig = "akari", pos = {x = -7, y = 0, z = 0}, yaw = 0, size = {x = 0.6, y = 1.8, z = 0.6}})
local t = game.spawn({kind = "npc", name = "toru", rig = "toru", pos = {x = 7, y = 0, z = 0}, yaw = 180, size = {x = 0.6, y = 1.8, z = 0.6}})
game.play(a, "duel", {fade = 0})
game.play(t, "duel", {fade = 0})
```

For a game, cut single moves out of the text: the poses are named by part
(`p1_` to `p6_`), and `event` lines say when a blow lands. The walls do not stop
a body that a clip carries. Other Kata moves work on both rigs too.

## Not here

The film, its sounds, its effects and its arena stayed with the engine team. The
effects may be asked for.
