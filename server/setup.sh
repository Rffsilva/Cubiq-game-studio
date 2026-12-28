#!/bin/bash
# Turns a new Ubuntu computer into our game server: run once, as root.
#   setup.sh [GAME] [PASSWORD]      (loamhold and no password when left out)
set -euo pipefail
game=${1:-loamhold}; password=${2:-}
BRANCH=${GAMES_BRANCH:-main}
[ "$(id -u)" = 0 ] || { echo "run it as root" >&2; exit 1; }
[ "$(uname -m)" = x86_64 ] || { echo "the engine needs an Intel or AMD computer (x86_64), this is $(uname -m)" >&2; exit 1; }
export DEBIAN_FRONTEND=noninteractive
# (a new computer may still be busy updating itself)
for try in $(seq 30); do
  apt-get update -q && break
  [ "$try" -lt 30 ] || exit 1
  sleep 10
done
apt-get -o DPkg::Lock::Timeout=600 install -yq curl jq unzip ca-certificates unattended-upgrades libstdc++6

getent group gameserver >/dev/null || groupadd --system gameserver
id gameserver >/dev/null 2>&1 || useradd --system --gid gameserver --home-dir /srv/games --shell /usr/sbin/nologin gameserver
mkdir -p /srv/games

# Room for the moments when a game needs more memory than there is.
if [ ! -f /swapfile ] && [ -z "$(swapon --noheadings 2>/dev/null)" ]; then
  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap -q /swapfile && swapon /swapfile && echo '/swapfile none swap sw 0 0' >> /etc/fstab || rm -f /swapfile
fi

curl -fsSL --retry 3 -o /usr/local/bin/games "https://raw.githubusercontent.com/Rffsilva/Cubiq-game-studio/$BRANCH/server/games.sh"
chmod 755 /usr/local/bin/games

cat > /etc/systemd/system/game@.service <<'U'
[Unit]
Description=Game server: %i
After=network-online.target
Wants=network-online.target

[Service]
User=gameserver
Group=gameserver
ExecStart=/usr/local/bin/games run %i
Restart=always
RestartSec=5
MemoryMax=2500M
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true
PrivateDevices=true
ReadWritePaths=/srv/games/%i

[Install]
WantedBy=multi-user.target
U
for job in "update:hourly:Put in place new versions of the games" "backup:daily:Copy the saves of the games"; do
  IFS=: read -r what when about <<<"$job"
  printf '[Unit]\nDescription=%s\n\n[Service]\nType=oneshot\nExecStart=/usr/local/bin/games %s\n' "$about" "$what" > "/etc/systemd/system/games-$what.service"
  printf '[Unit]\nDescription=%s\n\n[Timer]\nOnCalendar=%s\nRandomizedDelaySec=300\nPersistent=true\n\n[Install]\nWantedBy=timers.target\n' "$about" "$when" > "/etc/systemd/system/games-$what.timer"
done
systemctl daemon-reload
systemctl enable --now games-update.timer games-backup.timer
games add "$game" "$password"
