#!/bin/sh
# make-smooth.sh OUT : the game with the smooth cast, in a new folder: games/emberwick with smooth/ laid over it.
set -e; here=$(cd "$(dirname "$0")" && pwd); [ -n "$1" ] && [ ! -e "$1" ] || { echo "usage: make-smooth.sh NEW_FOLDER"; exit 1; }
cp -R "$here/../../games/emberwick" "$1"; cp -R "$here/smooth/." "$1/"; echo "made $1"
