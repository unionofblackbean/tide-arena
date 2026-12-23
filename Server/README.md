# 潮汐乱斗 · 配套服务端

本目录是房间大厅服务与部署文件，会随每个版本一起提交到仓库，并打包成 `TideArena-Server.zip` 附在 Release 里。

**仓库里不含任何真实域名**：域名只在部署时用 `DOMAIN=` 或同目录的 `deploy.env`（该文件被 `.gitignore` 排除）提供，`nginx-lobby.conf` 用 `__DOMAIN__` 占位。

## 组成

| 文件 | 作用 |
| --- | --- |
| `lobby_server.py` | 房间大厅服务（纯 Python 3 标准库，无第三方依赖）。`POST /api/rooms` 分配房间并拉起一个独立服 |
| `tide-arena-lobby.service` | systemd 单元，开机自启大厅服务 |
| `nginx-lobby.conf` | nginx 反代模板，把 `https://<你的域名>/api/*` 转给大厅服务 |
| `deploy.sh` | 一键部署脚本（装服务、写 nginx、开端口、自检） |
| `deploy.env.example` | 本地私有配置样例：复制成 `deploy.env` 再填域名 |
| `start-windows.bat` | Windows 一键启动大厅：双击找 Python/Godot 并起服务（见下） |

## 架构

```
客户端 ──HTTPS──> nginx ──> lobby_server.py ──(spawn)──> Godot 独立服 :27700+  <──UDP/ENet── 客户端
```

- 大厅服务只负责分配端口，真正的对局由每房一个 `--dedicated` Godot 进程权威模拟；
- 客户端拿到端口后直接用 ENet 连 `<你的域名>:端口`，不需要 NAT 打洞，房主也不用开端口；
- 红蓝分队、点击空位「换位」、AI 补位开关与房间名单全部在独立服里完成（`main.gd` 的 `publish_room` / `move_peer_to` / `switch_team`）。

## 端口

| 端口 | 协议 | 用途 |
| --- | --- | --- |
| 443 | TCP | nginx，`/api/*` 反代大厅 |
| 8080 | TCP | 大厅服务（只监听 127.0.0.1） |
| 27700-27799 | **UDP** | 房间独立服，必须对公网开放 |

## 部署步骤（Ubuntu 22.04+）

```bash
# 0. 域名（deploy.env 不进仓库）
cp deploy.env.example deploy.env && echo "DOMAIN=你的域名" > deploy.env

# 1. 目录
sudo mkdir -p /opt/tide-arena && sudo chown $USER /opt/tide-arena

# 2. 独立服要一个 Linux 导出包（在开发机上导出 Linux 后传上来）
./deploy.sh tide-arena-linux.zip

#    或者服务器上直接装 Godot，用 --path 跑工程目录：
#    GAME_BIN=/usr/bin/godot4  GAME_ARGS="--path /opt/tide-arena/Arena --headless"

# 3. 只装大厅（不传导出包时）
./deploy.sh

# 4. 自检
curl -s https://你的域名/healthz
curl -s -X POST https://你的域名/api/rooms
```

`POST /api/rooms` 正常会返回：

```json
{"code": "5CD054", "port": 27700, "born": 1730000000}
```

## Windows 一键启动（本机当大厅）

双击仓库里的 `Server\start-windows.bat` 即可，不用装任何依赖：

- 自动找 Python 3（`py -3` 或 `python`）和本机 Godot（环境变量 `GODOT_BIN` → 仓库本地 `git config --local godot.bin` → PATH 里的 `godot4` / `godot`）；
- 大厅监听 `0.0.0.0:8080`，新房间自动用 Godot 拉起独立服（UDP 27700 起，`--dedicated --host --port <端口> --auto <人数>`）；
- 游戏内「联机服务器」填 `http://127.0.0.1:8080`；同局域网其他电脑填 `http://<本机IP>:8080`（`ipconfig` 查看），首次运行要允许 Windows 防火墙放行 Python 与 UDP 27700-27724；
- 想 2 人入座就自动开局（空位 AI 补齐）：`start-windows.bat 2`（默认 6 人）；
- 关窗或 Ctrl+C 停止大厅，同时关闭已开房间与独立服；房间日志在 `%TEMP%\tide-arena-lobby\tide-room-<端口>.log`；
- 没找到 Godot 时，先在仓库根目录执行一次 `git config --local godot.bin "D:\路径\Godot_v4.7.2-stable_win64_console.exe"`，或设环境变量 `GODOT_BIN`；
- 可用环境变量覆盖：`LISTEN_PORT` `BIND` `ROOM_PORT_BASE` `ROOM_MAX` `ROOM_AUTO` `ROOM_LOG_DIR` `GODOT_BIN`。

> `.bat` 文件保持纯 ASCII（中文提示由 `lobby_server.py` 自己打印），否则 cmd 在 UTF-8/GBK 代码页下会把多字节行解析错位。

## 客户端怎么用

1. 第一次启动游戏会强制进「玩家档案」，填 ID、选头像；
2. 同一页下方填联机服务器地址（只存在这台机器的 `user://profile.cfg`，不进仓库）；
3. 主菜单点「在线房间」→ 申请房间 → 直接进入红/蓝分队面板；
4. 点击空席位下方的「换位」按钮调整红蓝席位；房主可用「AI补位」切换空位是否由机器人补齐（关闭后需六名真人满员才可开始），房主点「开始对战」，独立服满 6 人也会自动开打。

## 运维

```bash
journalctl -u tide-arena-lobby -f          # 大厅日志
ls -lt /tmp/tide-room-*.log | head         # 每个房间的独立服日志
systemctl restart tide-arena-lobby         # 重启（会先杀掉所有房间进程）
```

房间回收策略：进程退出或 15 分钟无人续期（`ROOM_IDLE`）后自动回收；一局打完后独立服会自己清空席位，重新等下一批玩家。

## 可调环境变量

`ROOM_PORT_BASE` `ROOM_MAX` `ROOM_IDLE` `ROOM_AUTO` `GAME_BIN` `GAME_DIR` `BIND` `LISTEN_PORT` `ROOM_LOG_DIR`，写在 systemd 单元的 `Environment=` 里。
