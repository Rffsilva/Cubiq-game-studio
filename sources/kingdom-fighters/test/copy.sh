#!/bin/sh
# copy.sh NAME : your own copy of the game in /tmp/kf/NAME, made or refreshed (newer files in the game win; saved play state goes).
set -e; here=$(cd "$(dirname "$0")" && pwd); [ -n "$1" ] || { echo "usage: copy.sh NAME"; exit 1; }
mkdir -p "/tmp/kf/$1"; rsync -a --update --exclude .voxel --exclude dist "$here/../../../games/kingdom-fighters/" "/tmp/kf/$1/"; rm -rf "/tmp/kf/$1/.voxel/play"; echo "/tmp/kf/$1"
