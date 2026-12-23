# Cubiq Game Studio

Games made with [Cubiq](https://github.com/Rffsilva/Cubiq-Engine), our voxel
engine. Pick one, download it, play.

## Loamhold

![A wayfarer on the shore](media/loamhold-shore.jpg)

A survival game in a world of blocks, with far more to do than survive. Dig,
craft, build and farm; run a town of villagers from above; wear twelve suits
that fly, swing, burrow and leap; fight with thirteen class weapons; wake six
bosses; and break five dead cities down to the ground. Alone or together.

| Download | |
|---|---|
| **Mac** | [Loamhold 0.12.0 for Mac](https://github.com/Rffsilva/Cubiq-game-studio/releases/download/loamhold-v0.12.0/Loamhold-0.12.0-mac.zip): open the zip, then open Loamhold |
| **Windows** | [Loamhold 0.12.0 for Windows](https://github.com/Rffsilva/Cubiq-game-studio/releases/download/loamhold-v0.12.0/Loamhold-0.12.0-windows.zip): unpack the zip, then run Loamhold. Windows may warn about an unknown publisher |

[How to play](games/loamhold/README.md)

![Harrowgate, one of the dead cities](media/loamhold-harrowgate.jpg)

## Emberwick

![The town of Emberwick at night](media/emberwick-town.jpg)

A lighthouse adventure for one player, 30 to 45 minutes. The great lamp is out
and the dark has come ashore. You are Wick, the apprentice: bring home three
flames, beat four bosses, climb the tower and light it again.

No download yet: play it from source with `tools/cubiq play games/emberwick`.

[How to play](games/emberwick/README.md)

## All downloads

Every version of every game is under [Releases](https://github.com/Rffsilva/Cubiq-game-studio/releases).

## Working on the games

Each game is a complete Cubiq project in `games/`.

```sh
tools/cubiq play games/loamhold      # play it from source
tools/cubiq edit games/loamhold      # open it in the editor
tools/cubiq check games/loamhold     # run its tests
```

`tools/cubiq` finds the engine, or says how to install it. `CLAUDE.md` says how
to add a game and how to release one.
