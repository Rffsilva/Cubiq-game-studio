# Emberwick, smooth characters

The same game with smooth people and monsters. The main version has voxel ones.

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

It needs an engine newer than 0.7.0, with [pull request 113](https://github.com/Rffsilva/Cubiq-Engine/pull/113) (smooth Clay models).

| Do this | Command |
|---|---|
| Play it | `cubiq play .` |
| Build it by hand (the editor) | `cubiq edit .` |
| Build it with Claude | open Claude Code in this folder (see `CLAUDE.md`) |
| Make a Mac app for players | `cubiq package .` (the app lands in `dist/`) |
| Also make a Windows build | `cubiq package . --platform mac,windows` |
| Host a multiplayer game | `cubiq serve . --port 7800` |

Install or update the engine:

```sh
curl -fsSL https://github.com/Rffsilva/Cubiq-Engine/releases/latest/download/install.sh | sh
```
