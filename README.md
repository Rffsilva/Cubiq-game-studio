# Cubiq Game Studio

Games made with [Cubiq](https://github.com/Rffsilva/Cubiq-Engine), our voxel
engine. Pick one, download it, play.

| Game | What | Players |
|---|---|---|
| [Loamhold](#loamhold) | survive, build and break a world of blocks | one or more |
| [Emberwick](#emberwick) | a lighthouse adventure, 30 to 45 minutes | one |
| [Moonlit Blade](#moonlit-blade) | sword duels in a temple at night | one |
| [Kingdom Fighters](#kingdom-fighters) | raise a family of fighters and a Kingdom (from source for now) | one; friends for now only through the editor |

Windows may warn about an unknown publisher: choose More info, then Run anyway.

## Loamhold

![A wayfarer on the shore](media/loamhold-shore.jpg)

A survival game in a world of blocks, with far more to do than survive. Dig,
craft, build and farm; run a town of villagers from above; wear twelve suits
that fly, swing, burrow and leap; fight with thirteen class weapons; wake six
bosses; and break five dead cities down to the ground. Alone or together.

| Download | |
|---|---|
| **Mac** | [Loamhold 0.13.0 for Mac](https://github.com/Rffsilva/Cubiq-game-studio/releases/download/loamhold-v0.13.0/Loamhold-0.13.0-mac.zip): open the zip, then open Loamhold |
| **Windows** | [Loamhold 0.13.0 for Windows](https://github.com/Rffsilva/Cubiq-game-studio/releases/download/loamhold-v0.13.0/Loamhold-0.13.0-windows.zip): unpack the zip, then run Loamhold |

[How to play](games/loamhold/README.md)

![Harrowgate, one of the dead cities](media/loamhold-harrowgate.jpg)

## Emberwick

![The town of Emberwick](media/emberwick-town.jpg)

The great lamp is out and the dark has come ashore. You are Wick, the
lighthouse's apprentice: bring home three flames, beat four bosses, climb the
tower and light it again.

| Download | |
|---|---|
| **Mac** | [Emberwick 0.2.0 for Mac](https://github.com/Rffsilva/Cubiq-game-studio/releases/download/emberwick-v0.2.0/Emberwick-0.2.0-mac.zip): open the zip, then open Emberwick |
| **Windows** | [Emberwick 0.2.0 for Windows](https://github.com/Rffsilva/Cubiq-game-studio/releases/download/emberwick-v0.2.0/Emberwick-0.2.0-windows.zip): unpack the zip, then run Emberwick |

[How to play](games/emberwick/README.md)

## Moonlit Blade

![The Moon Oni's temple](media/moonlit-blade-temple.jpg)

Ring the bell and the shadows come. A swordswoman, four fighting styles, parries
to the instant, and the Moon Oni at the end of the night.

| Download | |
|---|---|
| **Mac** | [Moonlit Blade 0.2.0 for Mac](https://github.com/Rffsilva/Cubiq-game-studio/releases/download/moonlit-blade-v0.2.0/Moonlit.Blade-0.2.0-mac.zip): open the zip, then open Moonlit Blade |
| **Windows** | [Moonlit Blade 0.2.0 for Windows](https://github.com/Rffsilva/Cubiq-game-studio/releases/download/moonlit-blade-v0.2.0/Moonlit.Blade-0.2.0-windows.zip): unpack the zip, then run Moonlit Blade |

[How to play](games/moonlit-blade/README.md)

![A duel](media/moonlit-blade-duel.jpg)

## Kingdom Fighters

![A fight in the Crypt](media/kingdom-fighters-crypt.jpg)

A Kingdom you build with your friends. Name a family of fighters in ten classes
and lead them from level 1 to 30: six dungeons and the Deep below them, six open
lands with field bosses and a god each, a horde to survive, sieges with your own
army. What you bring home raises the castle everybody shares.

No download yet: it needs Cubiq 0.9.0, and runs from source with
`tools/cubiq play games/kingdom-fighters`.

[How to play](games/kingdom-fighters/README.md)

![The castle](media/kingdom-fighters-castle.jpg)

## All downloads

Every version of every game is under [Releases](https://github.com/Rffsilva/Cubiq-game-studio/releases).

## Working on the games

Each game is a complete Cubiq project in `games/`; `sources/` holds what a game
is built from when that is more than the project itself.

```sh
tools/cubiq play games/loamhold              # play it from source
tools/cubiq play games/emberwick
tools/cubiq play games/kingdom-fighters
tools/cubiq edit games/moonlit-blade         # open it in the editor
tools/cubiq check games/loamhold             # run its tests
```

`tools/cubiq` finds the engine, or says how to install it. `CLAUDE.md` says how
to add a game and how to release one. Something broken in the engine itself?
Tell us on [Cubiq-Engine](https://github.com/Rffsilva/Cubiq-Engine/issues).
