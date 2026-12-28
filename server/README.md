# The game server

One rented computer that keeps our multiplayer games open all the time. Each
game runs by itself: its own version, port, password, saves and memory limit.

| Game | Port (UDP) |
|---|---|
| loamhold | 7800 |

## Setting it up

1. Rent a server with **Ubuntu 24.04** and an **Intel or AMD** processor (the
   engine has no build for ARM Linux). 4 GB of memory holds about three games.
2. Before creating it, paste this into its *Cloud config* / *user data* field,
   with a password of your own, or `''` for none:

   ```sh
   #!/bin/bash
   curl -fsSL https://raw.githubusercontent.com/Rffsilva/Cubiq-game-studio/main/server/setup.sh | bash -s -- loamhold 'the password'
   ```
   No such field (OVHcloud, for one)? Log in to the new server and run there:

   ```sh
   curl -fsSL https://raw.githubusercontent.com/Rffsilva/Cubiq-game-studio/main/server/setup.sh | sudo bash -s -- loamhold 'the password'
   ```
3. Point `play.cubiqengine.com` at its IPv4 address: a DNS record of type A, in
   Cloudflare set to **DNS only** (the grey cloud: the orange one cannot carry the games).

The games are on a few minutes later. Ubuntu's own firewall is taken care of;
if the host has one of its own in front (a "security group" or "network
firewall"), let the UDP ports of the table in there.

## What it does by itself

- Every hour it looks for new releases here and changes to them when nobody
  is playing. The engine version comes from the game.
- Every day, and before an update, it copies the saves to
  `/srv/games/backups` (the newest 14 of each game stay).
- A game that stops is started again, also after the computer restarts.

## By hand, on the server

`games status`, `games password loamhold 'new one'`, `games update`,
`games backup`, `games add GAME 'password'`; `journalctl -u game@loamhold` is a game's log.

## Hosting another game

1. Make `games/<name>` ready for a server: nobody in it is its owner, and
   there is one world for everybody (Loamhold: `scripts/on_server.luau`).
2. Add `server/games/<name>/port` (a number no other game has) and, in
   `server/games/<name>/scripts/`, the scripts that differ on the server.
3. Its "play online" button joins `play.cubiqengine.com:<port>`; without a
   password the key is the game's folder name.
4. Release it for Windows (the server takes that package), then on the
   server: `games add <name> 'password'`.

Good to know: the engine recognises players by name only, so a password is
what keeps strangers from playing as somebody else.
