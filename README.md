# Cubiq Game Studio

Games made with [Cubiq](https://github.com/Rffsilva/Cubiq-Engine), our voxel
engine. Pick one, download it, play.

| Game | What | Players |
|---|---|---|
| [Loamhold](#loamhold) | survive, build and break a world of blocks | one or more |
| [Emberwick](#emberwick) | a lighthouse adventure, 30 to 45 minutes | one |
| [Moonlit Blade](#moonlit-blade) | sword duels in a temple at night | one |
| [Housecat](#housecat) | be a house cat; the first chapter, not released yet | one |

Windows may warn about an unknown publisher: choose More info, then Run anyway.

## Loamhold

![A wayfarer on the shore](media/loamhold-shore.jpg)

A survival game in a world of blocks, with far more to do than survive. Dig,
craft, build and farm; run a town of villagers from above; wear twelve suits
that fly, swing, burrow and leap; fight with thirteen class weapons; wake six
bosses; and break five dead cities down to the ground. Alone or together.

| Download | |
|---|---|
| **Mac** | [Loamhold 0.19.0 for Mac](https://github.com/Rffsilva/Loamhold/releases/download/loamhold-v0.19.0/Loamhold-0.19.0-mac.zip): open the zip, then open Loamhold |
| **Windows** | [Loamhold 0.19.0 for Windows](https://github.com/Rffsilva/Loamhold/releases/download/loamhold-v0.19.0/Loamhold-0.19.0-windows.zip): unpack the zip, then run Loamhold |

**[Loamhold has its own website](https://rffsilva.github.io/Loamhold/)** and its own
[repository](https://github.com/Rffsilva/Loamhold), where it is made from now on.
[How to play](https://github.com/Rffsilva/Loamhold/blob/main/game/README.md)

![Harrowgate, one of the dead cities](media/loamhold-harrowgate.jpg)

## Emberwick

![The town of Emberwick](media/emberwick-town.jpg)

The great lamp is out and the dark has come ashore. You are Wick, the
lighthouse's apprentice: bring home three flames, beat four bosses, climb the
tower and light it again.

| Download | |
|---|---|
| **Mac** | [Emberwick 0.3.0 for Mac](https://github.com/Rffsilva/Cubiq-game-studio/releases/download/emberwick-v0.3.0/Emberwick-0.3.0-mac.zip): open the zip, then open Emberwick |
| **Windows** | [Emberwick 0.3.0 for Windows](https://github.com/Rffsilva/Cubiq-game-studio/releases/download/emberwick-v0.3.0/Emberwick-0.3.0-windows.zip): unpack the zip, then run Emberwick |

[How to play](games/emberwick/README.md)

## Moonlit Blade

![The Moon Oni's temple](media/moonlit-blade-temple.jpg)

Ring the bell and the shadows come. A swordswoman, four fighting styles, parries
to the instant, and the Moon Oni at the end of the night.

| Download | |
|---|---|
| **Mac** | [Moonlit Blade 0.4.0 for Mac](https://github.com/Rffsilva/Cubiq-game-studio/releases/download/moonlit-blade-v0.4.0/Moonlit.Blade-0.4.0-mac.zip): open the zip, then open Moonlit Blade |
| **Windows** | [Moonlit Blade 0.3.0 for Windows](https://github.com/Rffsilva/Cubiq-game-studio/releases/download/moonlit-blade-v0.3.0/Moonlit.Blade-0.3.0-windows.zip): unpack the zip, then run Moonlit Blade |

Mac has the new version, with smooth, lifelike fighters and anime moves. Windows
still has the one before it.

[How to play](games/moonlit-blade/README.md)

![A duel](media/moonlit-blade-duel.jpg)

## Housecat

![Breakfast](media/housecat-breakfast.jpg)

You are a cat and you live with your human. Catch flies, creep up on mice, eat, push his mug off the
table and sleep where the sun is. A wasp is a fight, and the whole picture changes with it. He works for somebody odd, and there is a crate in his study that hums at
night. This is the first chapter; there is no download yet, and it needs
engine 0.14.0 or newer.

[How to play](games/housecat/README.md)

![A wasp found the cat](media/housecat-wasp.jpg)

## All downloads

Every version of the other games is under [Releases](https://github.com/Rffsilva/Cubiq-game-studio/releases).

## Working on the games

Each game is a complete Cubiq project in `games/`; `sources/` holds what a game
is built from when that is more than the project itself.

```sh
tools/cubiq play games/emberwick             # play it from source
tools/cubiq edit games/moonlit-blade         # open it in the editor
tools/cubiq check games/moonlit-blade        # run its tests
```

`tools/cubiq` finds the engine, or says how to install it. `CLAUDE.md` says how
to add a game and how to release one. Something broken in the engine itself?
Tell us on [Cubiq-Engine](https://github.com/Rffsilva/Cubiq-Engine/issues).
