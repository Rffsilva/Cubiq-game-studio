#!/bin/bash
# Looks after the always-on game servers of one computer (see server/README.md).
#   games add GAME [PASSWORD]   start hosting a game of this repository
#   games password GAME [NEW]   change its password (none: open to everyone)
#   games update                put in place what has been released since (runs by itself every hour)
#   games backup                copy every game's saves (runs by itself every day)
#   games status
#   games run GAME              what systemd starts
set -euo pipefail
ROOT=${GAMES_ROOT:-/srv/games}
REPO=Rffsilva/Cubiq-game-studio
ENGINE=Rffsilva/Cubiq-Engine
BRANCH=${GAMES_BRANCH:-main}

die() { echo "games: $*" >&2; exit 1; }
name_ok() { [[ $1 =~ ^[a-z0-9-]+$ ]] || die "not a game's folder name: $1"; }
fetch() { curl -fsSL --retry 3 -o "$2" "$1"; }
ctl() { if [ -n "${GAMES_NO_SYSTEMD:-}" ]; then echo "(systemctl $*)"; else systemctl "$@"; fi; }

# The newest release of a game: "VERSION URL-OF-THE-WINDOWS-ZIP" (its game folder is the same on every system).
newest() {
  local all
  all=$(curl -fsSL --retry 3 "https://api.github.com/repos/$REPO/releases?per_page=100")
  jq -r --arg g "$1" '[.[] | select(.draft or .prerelease | not) | select(.tag_name | startswith($g + "-v"))
    | {v: (.tag_name | ltrimstr($g + "-v")), u: ([.assets[] | select(.name | endswith("-windows.zip")) | .browser_download_url][0])}
    | select(.u != null)] | sort_by(.v | split(".") | map(tonumber? // 0)) | last | select(. != null) | "\(.v) \(.u)"' <<<"$all"
}

# The engine a game was made with, from the engine's own releases, checked against its checksums.
engine() {
  local v=$1 dir="$ROOT/engine/$1" f="cubiq-v$1-linux-x86_64.tar.gz" tmp
  [ -x "$dir/bin/cubiq" ] && return
  tmp=$(mktemp -d -p "$ROOT")
  fetch "https://github.com/$ENGINE/releases/download/v$v/$f" "$tmp/$f"
  fetch "https://github.com/$ENGINE/releases/download/v$v/SHA256SUMS" "$tmp/SHA256SUMS"
  (cd "$tmp" && grep -F "$f" SHA256SUMS | sha256sum -c --quiet -) || { rm -rf "$tmp"; die "the engine $v did not arrive whole"; }
  mkdir -p "$tmp/x" "$ROOT/engine"
  tar xzf "$tmp/$f" -C "$tmp/x" --strip-components=1
  chmod 755 "$tmp/x"
  mv "$tmp/x" "$dir"
  rm -rf "$tmp"
}

# Put version $2 of game $1 in place, from $3. Does not start it.
install_game() {
  local g=$1 v=$2 url=$3 at="$ROOT/$1" tmp made ev
  tmp=$(mktemp -d -p "$ROOT")
  fetch "$url" "$tmp/game.zip"
  unzip -q "$tmp/game.zip" -d "$tmp/zip"
  made=$(find "$tmp/zip" -name voxel.project.toml -path '*/game/*' -printf '%h\n' | head -1)
  [ -n "$made" ] || { rm -rf "$tmp"; die "$url holds no game"; }
  # what only the server's copy has (server/games/GAME in the repository)
  fetch "https://codeload.github.com/$REPO/tar.gz/refs/heads/$BRANCH" "$tmp/repo.tgz"
  mkdir "$tmp/repo"
  tar xzf "$tmp/repo.tgz" -C "$tmp/repo" --strip-components=1 --wildcards "*/server/games/$g/*" 2>/dev/null || true
  if [ -d "$tmp/repo/server/games/$g/scripts" ]; then cp -r "$tmp/repo/server/games/$g/scripts/." "$made/scripts/"; fi
  ev=$(sed -n 's/^engine = "\(.*\)"/\1/p' "$made/voxel.project.toml" | head -1)
  [ -n "$ev" ] || { rm -rf "$tmp"; die "the game does not say which engine it needs"; }
  engine "$ev"
  # The engine plays a copy of its own (in HOME, where the saves stay too) and makes it anew
  # when this stamp changes: so it must change with the server's part as well.
  if [ -f "$made/.voxel-package.toml" ]; then
    echo "# server $(cd "$made/scripts" && find . -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-16)" >> "$made/.voxel-package.toml"
  fi
  mkdir -p "$at/home"
  rm -rf "${at:?}/$v"
  mv "$made" "$at/$v"
  chmod -R u+rwX "$at/$v"
  echo "$ev" > "$at/$v/.engine"
  ln -sfn "$v" "$at/current"
  rm -rf "$tmp"
  [ -n "${GAMES_NO_SYSTEMD:-}" ] || chown -R gameserver:gameserver "$at"
}

port_of() {
  local f="$ROOT/$1/port"
  [ -f "$f" ] && cat "$f" || die "no port for $1"
}

# Some hosts deliver Ubuntu with its firewall on: let the game's port in.
open_port() {
  if command -v ufw >/dev/null && ufw status | grep -q '^Status: active'; then ufw allow "$1/udp"; fi
}

# How many play right now, from the server's own log (0 when it cannot be told).
playing() {
  [ -n "${GAMES_NO_SYSTEMD:-}" ] && { echo 0; return; }
  journalctl -u "game@$1" -n 60 -o cat --no-pager 2>/dev/null | sed -n 's/^tick .*players \([0-9]*\).*/\1/p' | tail -1 | grep . || echo 0
}

games_here() { local d; for d in "$ROOT"/*/current; do [ -e "$d" ] && basename "$(dirname "$d")"; done; true; }

write_password() { (umask 077; printf '%s' "$2" | tr '[:upper:]' '[:lower:]' > "$ROOT/$1/password"); [ -n "${GAMES_NO_SYSTEMD:-}" ] || chown gameserver:gameserver "$ROOT/$1/password"; }

case ${1:-} in
add)
  g=${2:?which game}; name_ok "$g"
  read -r v url <<<"$(newest "$g")" || true
  [ -n "${v:-}" ] || die "no release of $g to host"
  mkdir -p "$ROOT/$g"
  fetch "https://raw.githubusercontent.com/$REPO/$BRANCH/server/games/$g/port" "$ROOT/$g/port" || die "server/games/$g/port is missing: is $g set up for the server?"
  install_game "$g" "$v" "$url"
  write_password "$g" "${3:-}"
  open_port "$(port_of "$g")"
  ctl enable "game@$g"
  ctl restart "game@$g"
  echo "$g $v is on, port $(port_of "$g")"
  ;;
password)
  g=${2:?which game}; name_ok "$g"; [ -d "$ROOT/$g" ] || die "$g is not hosted here"
  write_password "$g" "${3:-}"
  ctl restart "game@$g"
  ;;
update)
  for g in $(games_here); do
    read -r v url <<<"$(newest "$g")" || true
    now=$(readlink "$ROOT/$g/current")
    if [ -z "${v:-}" ] || [ "$v" = "$now" ]; then continue; fi
    if [ "$(playing "$g")" != 0 ]; then echo "$g $v waits: somebody is playing"; continue; fi
    "$0" backup "$g"
    install_game "$g" "$v" "$url"
    ctl restart "game@$g"
    find "$ROOT/$g" -mindepth 1 -maxdepth 1 -type d -name '[0-9]*' ! -name "$v" -exec rm -rf {} +
    echo "$g is now $v (was $now)"
  done
  ;;
backup)
  mkdir -p "$ROOT/backups"
  for g in ${2:-$(games_here)}; do
    name_ok "$g"
    p=$(find "$ROOT/$g/home" -type d -path '*/.voxel/serve/server/saves' -prune | head -1)
    if [ -z "$p" ]; then echo "$g: nobody has saved anything yet"; continue; fi
    tar czf "$ROOT/backups/$g-$(date +%Y%m%d-%H%M%S).tgz" -C "$(dirname "$p")" saves
    ls -1t "$ROOT/backups/$g-"[0-9]*.tgz | tail -n +15 | xargs -r rm --
  done
  ;;
status)
  for g in $(games_here); do
    echo "$g $(readlink "$ROOT/$g/current"), port $(port_of "$g"), $(playing "$g") playing, $(ctl is-active "game@$g" || true)"
  done
  ;;
run)
  g=${2:?which game}; name_ok "$g"
  at=$(readlink -f "$ROOT/$g/current")
  # without a password the key is the name of the game, as its Play online button sends
  key=$(cat "$ROOT/$g/password" 2>/dev/null || true)
  export HOME="$ROOT/$g/home"
  export XDG_DATA_HOME="$HOME/data"
  exec "$ROOT/engine/$(cat "$at/.engine")/bin/cubiq" serve "$at" --port "$(port_of "$g")" --key "${key:-$g}" --no-telemetry
  ;;
*) sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
