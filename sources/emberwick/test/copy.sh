#!/bin/sh
# copy.sh OUT : a copy of the game for tests, with the chat commands of cheat.luau (tp, flame, flag, god). Never add those to games/emberwick itself.
set -e; here=$(cd "$(dirname "$0")" && pwd); [ -n "$1" ] && [ ! -e "$1" ] || { echo "usage: copy.sh NEW_FOLDER"; exit 1; }
cp -R "$here/../../../games/emberwick" "$1"; cp "$here/cheat.luau" "$1/scripts/"; echo "$1"
