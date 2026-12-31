# Cubiq Game Studio: notes for Claude

This repository holds the studio's games, all made with
[Cubiq](https://github.com/Rffsilva/Cubiq-Engine). It is also where players
get them: the README is the catalogue, GitHub Releases hold the downloads.

- Loamhold moved to [its own repository](https://github.com/Rffsilva/Loamhold) at 0.19.0.
  Change and release it there; `games/loamhold` and `server/` here are the copies left behind.
- One folder per game in `games/`. Each is a complete Cubiq project with its
  own `README.md` (how to play) and, if needed, `CLAUDE.md`.
- `sources/<name>/` holds what a game is built from when that is more than the
  project itself (Emberwick: map, cast, sounds, AI player). Not shipped to players.
- `tools/cubiq` runs the engine for any game. `workshop/` is this computer's own
  (engine builds, videos) and is never committed.
- We make games, not the engine. An engine problem becomes an issue on
  Rffsilva/Cubiq-Engine with what happened and how to check it.
- Art and sound are our own, made with Clay, Kata and Hum. Anything borrowed
  needs a licence that allows it and a credit in the game.
- Other sessions push here too: fetch first and look at every branch, never
  force-push.
- Every game has its own menu on Esc: `own_menu = true` in **every** `game.set_keys` call,
  `assets/ui/menu.toml` with a button called `close`, and `game.quit`.
- Smooth characters: `tools/smooth GAME OUT` makes a copy whose menu switches between voxel
  and smooth (Emberwick). Moonlit Blade is smooth only, and needs engine 0.15.0 or newer.
- Moonlit Blade's moves are baked from Kata by `sources/moonlit-blade/moves.py`: change the
  `.kata` file and run it, never the clips or `scripts/moves.luau` by hand.
- This repository is public: no private names, addresses or paths.

## Adding a game

1. Put the project in `games/<name>/` with `icon.png`, `package.toml`, `README.md`.
2. `tools/cubiq check games/<name>` must pass its play tests.
3. Add a picture to `media/` and an entry to the README.

## Releasing a game

1. Raise `version` in its `package.toml`, then commit and push.
2. `tools/cubiq package games/<name> --platform mac,windows`
   (this also deletes the zips of the game's older versions from its `dist/`)
3. `tools/release <name> "What is new"` makes the tag `<name>-v<version>` and
   uploads the builds. Update the version in the README's download links.
