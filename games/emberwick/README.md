# Emberwick

A game made with [Cubiq](https://github.com/Rffsilva/Cubiq-Engine), the voxel engine.

You are Wick, apprentice to the lighthouse of Emberwick. The lamp is out, the dark has come ashore,
and somebody has to go up and light it. One player, 30 to 45 minutes. The game saves at every lamp.

| Key | What it does |
|---|---|
| W A S D, Shift, Space | walk, run, jump (hold Space to glide once you have the gale flame) |
| Left mouse | swing the pole |
| Right mouse | fire the lantern's flame |
| 1 2 3 4 | choose a flame: ember, tide, blast, gale |
| 5 | eat a bun |
| Q | dodge |
| E | use, talk, light a lamp |
| I | journal, and the way back to the last lamp if you are stuck |
| Esc | the menu: keys, journal, the way back to the last lamp, save and quit |

It needs engine 0.7.0 or newer; the release after 0.7.0 draws the towns in full detail.

## Working on it

From the top of this repository:

```sh
tools/cubiq play games/emberwick       # play it from source
tools/cubiq edit games/emberwick       # the editor
tools/cubiq package games/emberwick --platform mac,windows
```

The island, cast, sounds and scripts are made from [sources/emberwick](../../sources/emberwick/README.md),
which also holds an AI player that tests the game and the files for a second look with smooth characters.
