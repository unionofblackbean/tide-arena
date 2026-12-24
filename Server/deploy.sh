#!/usr/bin/env bash
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dir=/opt/tide-arena
package="${1:-}"

if [[ -f "$here/deploy.env" ]]; then
  set -a
  . "$here/deploy.env"
  set +a
fi
if ! id tide >/dev/null 2>&1; then
  sudo useradd --system --home-dir "$dir" --shell /usr/sbin/nologin tide
fi
sudo install -d -o tide -g tide "$dir"
if [[ -n "$package" ]]; then
  sudo unzip -o "$package" -d "$dir"
  sudo chmod +x "$dir/tide-arena.x86_64"
fi
if [[ ! -x "${GAME_BIN:-$dir/tide-arena.x86_64}" ]]; then
  echo "请提供 Linux Godot 导出包或在本机 deploy.env 设置 GAME_BIN"
  exit 1
fi
sudo install -m 755 "$here/lobby_server.py" "$dir/lobby_server.py"
if [[ -f "$here/deploy.env" && "$here" != "$dir" ]]; then
  sudo install -m 600 "$here/deploy.env" "$dir/deploy.env"
fi
sudo install -m 644 "$here/tide-arena-lobby.service" /etc/systemd/system/tide-arena-lobby.service
sudo systemctl daemon-reload
sudo systemctl enable tide-arena-lobby

if command -v ufw >/dev/null; then
  sudo ufw allow "${LISTEN_PORT:-8080}/tcp"
  base="${ROOM_PORT_BASE:-27700}"
  end=$((base + ${ROOM_MAX:-24} + 7))
  sudo ufw allow "$base:$end/udp"
fi
sudo systemctl restart tide-arena-lobby
for ((attempt=0; attempt<5; attempt++)); do
  if python3 "$dir/lobby_server.py" --probe 127.0.0.1 "${LISTEN_PORT:-8080}" 2>/dev/null; then
    exit 0
  fi
  sleep 1
done
python3 "$dir/lobby_server.py" --probe 127.0.0.1 "${LISTEN_PORT:-8080}"
