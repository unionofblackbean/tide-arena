#!/usr/bin/env bash
# 潮汐乱斗 · 服务端一键部署
# 用法：sudo DOMAIN=你的域名 ./deploy.sh [Linux 导出包.zip]
# 域名也可以写在同目录的 deploy.env 里（该文件不进仓库）：DOMAIN=你的域名
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# deploy.env 是本机私有配置，只放域名等部署信息，不会被提交。
if [ -z "${DOMAIN:-}" ] && [ -f "$here/deploy.env" ]; then
  set -a
  # shellcheck disable=SC1090
  . "$here/deploy.env"
  set +a
fi
if [ -z "${DOMAIN:-}" ]; then
  echo "缺少域名：用 DOMAIN=你的域名 ./deploy.sh，或在 $here/deploy.env 里写 DOMAIN=你的域名"
  exit 1
fi

DIR="/opt/tide-arena"
PKG="${1:-}"

sudo mkdir -p "$DIR"
sudo chown "$(id -un)":"$(id -gn)" "$DIR"

if [ -n "$PKG" ]; then
  echo "== 解包 $PKG"
  unzip -o "$PKG" -d "$DIR"
  chmod +x "$DIR"/tide-arena.x86_64 || true
fi

echo "== 安装大厅服务"
install -m 755 "$here/lobby_server.py" "$DIR/lobby_server.py"
sudo install -m 644 "$here/tide-arena-lobby.service" /etc/systemd/system/tide-arena-lobby.service
sudo systemctl daemon-reload
sudo systemctl enable tide-arena-lobby
sudo systemctl restart tide-arena-lobby

echo "== 安装 nginx 反代（域名 $DOMAIN）"
sed "s/__DOMAIN__/$DOMAIN/g" "$here/nginx-lobby.conf" | sudo tee "/etc/nginx/sites-available/tide-arena-$DOMAIN" >/dev/null
sudo ln -sf "/etc/nginx/sites-available/tide-arena-$DOMAIN" "/etc/nginx/sites-enabled/tide-arena-$DOMAIN"
sudo nginx -t && sudo systemctl reload nginx

echo "== 放通端口"
sudo ufw allow 27700:27799/udp || true
sudo ufw allow 443/tcp || true

echo "== 自检"
sleep 2
curl -s "https://$DOMAIN/healthz" || curl -s "http://127.0.0.1:8080/healthz"
echo
curl -s -X POST "https://$DOMAIN/api/rooms" || true
echo
echo "完成。用 journalctl -u tide-arena-lobby -f 看日志。"
echo "证书如果还没签发：sudo certbot --nginx -d $DOMAIN"
