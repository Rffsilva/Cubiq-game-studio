# Emberwick

A lighthouse adventure for one player, 30 to 45 minutes. You are Wick, apprentice to the lighthouse of Emberwick: bring home three flames, beat four bosses, climb the tower and light the lamp. Made start to finish by AI with [Cubiq](https://github.com/Rffsilva/Cubiq-Engine).

![The town](pictures/town.jpg)

## Play

Download it from the [front page](../../README.md#emberwick), or play it from source:

```sh
../../tools/cubiq play project   # finds the engine, or says how to install it
```

It needs engine **0.7.0 or newer**; from the release after 0.7.0 on, the towns are drawn in full detail. [project/README.md](project/README.md) lists the keys, and how to edit the game and package it for Mac and Windows.

## What is here

| Folder | What |
|---|---|
| `project/` | the game, ready to play. Voxel characters: this is the main version |
| `source/` | what the game is built from: design, map, cast, sounds, scripts, AI player. Start with [source/README.md](source/README.md) |
| `smooth/` | the files that differ for smooth characters, the second look |

## The smooth version

`./make-smooth.sh /tmp/emberwick-smooth` copies the game and lays the smooth cast over it. It needs an engine with [Cubiq-Engine PR 113](https://github.com/Rffsilva/Cubiq-Engine/pull/113), which was not merged on 2026-12-23, so 0.7.0 cannot draw it. World, scripts and sounds are the same in both.

## Known gaps

- Characters never break apart, by design. World and props stay voxel in both looks.
- In the engine: `play_view` pictures have no HUD, the path finder takes 15 to 30 s in a few places and gives up on very far goals, nothing plans routes for gliding or updrafts, and `play_start` takes about 16 s on this world.
- Report engine problems as issues on [Rffsilva/Cubiq-Engine](https://github.com/Rffsilva/Cubiq-Engine/issues).
