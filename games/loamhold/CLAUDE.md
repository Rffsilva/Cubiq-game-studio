# Loamhold: notes for Claude

This folder is one game, made with Cubiq, the voxel engine. You build the game; the owner directs. Explain in plain language, recommend,
and build. When you need a decision from them, offer two to four concrete
options with one recommended, never an open question.

This game lives in the studio repository (see `../../CLAUDE.md`). Its name is
Loamhold everywhere: files, commits, releases. Everything in it is our own:
models in Clay, movement in Kata, sounds in Hum. No borrowed look-alikes.

## Check the setup first

1. `../../tools/cubiq --version` works. It finds the engine by itself, or
   says how to install it.
2. The `voxel` MCP server is connected (its tools are named
   `mcp__voxel__*`). It comes from `.mcp.json` in this folder and serves
   this project. If the tools are missing, the person must restart Claude
   Code in this folder and approve the server.
3. Call `engine_info` and `project_info`. If `engine_info` says rendering
   is unavailable and you are on Linux, install a software GPU
   (`sudo apt-get install -y mesa-vulkan-drivers`) and restart the server.
4. Read the MCP resource `voxel://guide` (also at
   `~/.voxel/docs/agent-guide.md`) before building anything. Read
   `script_reference` before writing scripts.

## How a game gets built here

Work in small loops, and look at your work after every step:

1. **Plan** the next piece in one or two sentences (a level layout, a rule,
   a character).
2. **Build** it with MCP tools: `world_describe` and `ground_height` to
   look, `edit` batches to shape the world, prefabs for repeated things,
   `entity_place` for spawn points, triggers and props, `script_write` for
   rules (then `script_check`).
3. **Look**: `render_view` / `render_views` / `render_map` after every
   change you can see. Never claim something looks right without a picture.
4. **Playtest** with bots: `play_start`, `play_step`, `play_state`,
   `play_expect`, `play_view`, `play_stop`. Save what must keep working as
   tests (`play_test_save`, `test_save`) and run them all
   (`play_test_run`, `test_run`) before you call a milestone done.
5. **Commit** with git after each working step, with a plain message.
6. **Show the owner**: tell them to run `../../tools/cubiq play .` (or `../../tools/cubiq edit .`
   to look around), and attach a picture from `render_view`.

If the engine has the game kit (`kit_list`, `template_list` tools), start
from a template (`template_apply`) and kit behaviours instead of writing
everything by hand.

## Commands the owner (or you) can run

| Command | What it does |
|---|---|
| `../../tools/cubiq play .` | Plays the game the way players will (Esc pauses, Esc again quits) |
| `../../tools/cubiq edit .` | The editor. Add `--mcp-port 7801` to let you build in the same window while they watch |
| `../../tools/cubiq serve . --port 7800` | A multiplayer server; others join from the editor (Play > Join) |
| `../../tools/cubiq package .` | A Mac app for players, in `dist/` |
| `../../tools/cubiq selftest` | Checks the engine and GPU on this machine |

Only one program can write the project at a time. If the owner has
`../../tools/cubiq edit .` open, the MCP server opens the project read-only: ask them
to start the editor with `--mcp-port 7801` and connect to
`http://127.0.0.1:7801/mcp` instead, or to close the editor.

## Files

| Path | What |
|---|---|
| `voxel.project.toml` | Project name and default world |
| `worlds/<name>/` | A level: generator settings, `journal.jsonl` (every edit), entities, lighting |
| `scripts/*.luau` | Game rules (Luau) |
| `prefabs/`, `assets/` | Models, sounds, effects, screens, cutscenes |
| `.voxel/` | Local state (locks, play copies, renders). Not committed |
| `dist/` | Packaged apps. Not committed |

Never edit `journal.jsonl` or other engine files by hand: use the MCP
tools, which check and undo. Text files you write (scripts) are fine.

## Shipping to players

`../../tools/cubiq package .` makes `dist/<Name>.app` and a zip. `--platform
mac,windows` also makes a Windows build (`dist/<Name>/` and a zip); on a
Mac the first one downloads the matching Windows engine from the engine's
GitHub release. Optional defaults go in `package.toml` here (`name`, `id`,
`version`, `icon`, `platforms = ["mac", "windows"]`). On a Mac set up with
the owner's Apple Developer ID the app is signed and notarized by itself;
otherwise players see a warning and must allow it in System Settings >
Privacy & Security. The engine's `docs/shipping.md` has the one-time setup.

## Running in a cloud container

On a Linux machine without a screen (a cloud session), the MCP server
works and renders in software (slower), but windows (`edit`, `play`) need
the owner's Mac. Push the game to GitHub; the owner pulls it on the Mac
and runs `../../tools/cubiq play .`.

## Sound and aim: two rules

- Never call `game.sound` or `game.sound_to`: use `scripts/sound.luau` (`at`, `to`,
  `music`), which applies each player's master, music, effects and nature levels.
  What the engine plays by itself (`step`, `jump`, `land`, `hurt`, `impact`) is a silent
  file on purpose; the script plays `foot`, `leap`, `touch`, `pain`, `thump` instead.
- Never call `game.aim`: use `aim.of(p)` from `scripts/aim.luau`. In third person it
  finds what is under the crosshair first. Cameras for bodies of another size are in its `FIT`.
- A new move needs a clip on the body (seen by others and from behind), not only on the
  first person arm. Look at it from behind and beside, standing and running.

## Friends and helpers

- `scripts/friends.luau` is the page "Play with friends". The game number is the host's
  address in digits; no password means the fixed key `loamhold`. Changing either breaks
  joining between versions.
- Summoned helpers (`scripts/companion.luau`) fight every kind in `combat.FOES`: add a new
  kind of foe there and nowhere else. They walk with `walk.luau`; the engine's walkers do not
  find a way over a step of a whole block.

## Worlds, heroes and the menus

- The engine has one map. A "world" is a far-off part of it that `scripts/lands.luau`
  finds, with its own save in `scripts/saves.luau`; `scripts/worlds.luau` opens and
  shuts them. Read and write saved values through `saves.data` / `saves.set_data`,
  never `game.data`, or worlds will share them.
- What builds things in the land has `place` / `clear`, called by `build_world`
  and `clear_world` in `main.luau`.
- A new character goes in `scripts/heroes.luau`, with a rig that has all the
  clips of `player`. New clips in `assets/rigs/player.toml` go in all `hero_*` rigs too.
- `scripts/title.luau` and `assets/ui/title*.glass`, `pause.glass`: the menus.
  `scripts/dev.luau`: the developer menu (F3).
- A play test starts on the main menu: wait 30 ticks, each bot clicks `t_play`,
  wait 56 ticks.
- `scripts/foes.luau`: how foes strike. A blow is wound up (`foes.blow`, `foes.draw`) and
  only hurts when it lands. The kit's own touch damage is off (`reach = 0`, `attack = "none"`),
  except for the puffcap.
- `scripts/feel.luau`: all feedback to one player: being hit, hitting, digging, drops.
  `scripts/guide.luau`: the three quests and the line at the top left (screen value `goal`).
  Town and oath steps are kept in one saved value (`saves.add_step`).
- Villagers' work: table `WORK` in `scripts/town.luau` (clip, tool `tl_*`, when it lands).
  Clips from `assets/motions/<rig>/*.kata`; loads on the back are `ld_*`.
