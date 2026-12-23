#!/usr/bin/env python3
"""潮汐乱斗 · 房间大厅服务（只依赖 Python 3 标准库）

职责：
  1. 对外提供 HTTP 接口，客户端点「在线房间」时向它申请一个房间；
  2. 每个房间拉起一个独立的 Godot 独立服（headless，--dedicated），占用一个 UDP 端口；
  3. 客户端拿到端口后，用 ENet 直连 域名:端口 进房，红蓝分队与空位换位在房内完成。

环境变量：
  ROOM_PORT_BASE   起始 UDP 端口（默认 27700）
  ROOM_MAX         同时存在的房间上限（默认 24）
  ROOM_IDLE        空房多久回收，秒（默认 900）
  ROOM_AUTO        满几人自动开打（默认 6）
  GAME_BIN         独立服可执行文件
  GAME_DIR         独立服工作目录（导出包解压位置，含 game.pck）
  BIND             监听地址，默认 127.0.0.1（由 nginx 反代）
  LISTEN_PORT      HTTP 端口，默认 8080

接口：
  POST /api/rooms            创建房间 -> {"code","port","players"}
  GET  /api/rooms            房间列表
  POST /api/rooms/<code>/touch   心跳续期
  DELETE /api/rooms/<code>   主动销毁
  GET  /healthz              健康检查
"""
import json
import os
import shlex
import signal
import socket
import subprocess
import threading
import time
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

BASE_PORT = int(os.environ.get("ROOM_PORT_BASE", "27700"))
ROOM_MAX = int(os.environ.get("ROOM_MAX", "24"))
IDLE = float(os.environ.get("ROOM_IDLE", "900"))
AUTO = os.environ.get("ROOM_AUTO", "6")
GAME_BIN = os.environ.get("GAME_BIN", "/opt/tide-arena/tide-arena.x86_64")
GAME_DIR = os.environ.get("GAME_DIR", "/opt/tide-arena")
# 额外启动参数，例如开发机上是 --path D:\...\Arena；线上留空
GAME_ARGS = os.environ.get("GAME_ARGS", "")
LOG_DIR = os.environ.get("ROOM_LOG_DIR", "/tmp")
os.makedirs(LOG_DIR, exist_ok=True)
BIND = os.environ.get("BIND", "127.0.0.1")
LISTEN_PORT = int(os.environ.get("LISTEN_PORT", "8080"))

ROOMS = {}
LOCK = threading.Lock()


def udp_free(port):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.bind(("0.0.0.0", port))
        return True
    except OSError:
        return False
    finally:
        s.close()


def port_in_use(port):
    return any(r["port"] == port for r in ROOMS.values())


def pick_port():
    for port in range(BASE_PORT, BASE_PORT + ROOM_MAX + 8):
        if not port_in_use(port) and udp_free(port):
            return port
    return None


def spawn(port):
    args = [GAME_BIN] + shlex.split(GAME_ARGS) + [
        "--headless", "--",
        "--dedicated", "--host", "--port", str(port), "--auto", str(AUTO),
    ]
    log_path = os.path.join(LOG_DIR, "tide-room-%d.log" % port)
    log = open(log_path, "ab", buffering=0)
    proc = subprocess.Popen(args, cwd=GAME_DIR, stdout=log, stderr=log, start_new_session=True)
    return proc, log_path


def reap():
    while True:
        time.sleep(10)
        now = time.time()
        dead = []
        with LOCK:
            for code, room in list(ROOMS.items()):
                proc = room["proc"]
                if proc.poll() is not None or now - room["seen"] > IDLE:
                    dead.append(code)
            for code in dead:
                room = ROOMS.pop(code)
                try:
                    room["proc"].terminate()
                except OSError:
                    pass
        if dead:
            print("回收房间", dead, flush=True)


def create_room():
    with LOCK:
        if len(ROOMS) >= ROOM_MAX:
            return None
        port = pick_port()
        if port is None:
            return None
        proc, log_path = spawn(port)
        code = uuid.uuid4().hex[:6].upper()
        ROOMS[code] = {
            "code": code, "port": port, "proc": proc,
            "born": time.time(), "seen": time.time(), "log": log_path,
        }
        # 给独立服一点启动时间，客户端连上来时端口已经在监听。
        time.sleep(0.8)
        if proc.poll() is not None:
            ROOMS.pop(code, None)
            return None
        return ROOMS[code]


def touch(code):
    with LOCK:
        room = ROOMS.get(code)
        if room:
            room["seen"] = time.time()
        return room


def destroy(code):
    with LOCK:
        room = ROOMS.pop(code, None)
    if not room:
        return False
    try:
        room["proc"].terminate()
    except OSError:
        pass
    return True


def public(room):
    return {"code": room["code"], "port": room["port"], "born": int(room["born"])}


class Handler(BaseHTTPRequestHandler):
    server_version = "TideLobby/1.0"
    protocol_version = "HTTP/1.1"

    def _send(self, payload, status=200):
        body = json.dumps(payload, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET,POST,DELETE,OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")
        self.end_headers()
        self.wfile.write(body)

    def _drain(self):
        length = int(self.headers.get("Content-Length") or 0)
        if length:
            self.rfile.read(length)

    def do_OPTIONS(self):
        self._drain()
        self._send({})

    def do_GET(self):
        if self.path.startswith("/healthz"):
            with LOCK:
                self._send({"ok": True, "rooms": len(ROOMS)})
            return
        if self.path.startswith("/api/rooms"):
            with LOCK:
                self._send({"rooms": [public(r) for r in ROOMS.values()]})
            return
        self._send({"error": "not_found"}, 404)

    def do_POST(self):
        self._drain()
        if self.path.startswith("/api/rooms/") and self.path.endswith("/touch"):
            code = self.path.split("/")[3]
            room = touch(code)
            self._send({"ok": bool(room)}, 200 if room else 404)
            return
        if self.path.startswith("/api/rooms"):
            room = create_room()
            if not room:
                self._send({"error": "busy"}, 503)
            else:
                print("新房间", room["code"], "端口", room["port"], flush=True)
                self._send(public(room))
            return
        self._send({"error": "not_found"}, 404)

    def do_DELETE(self):
        self._drain()
        if self.path.startswith("/api/rooms/"):
            code = self.path.split("/")[3]
            self._send({"ok": destroy(code)})
            return
        self._send({"error": "not_found"}, 404)

    def log_message(self, fmt, *args):
        print("%s - %s" % (self.address_string(), fmt % args), flush=True)


def main():
    threading.Thread(target=reap, daemon=True).start()
    httpd = ThreadingHTTPServer((BIND, LISTEN_PORT), Handler)

    def bye(*_):
        for code in list(ROOMS):
            destroy(code)
        # 在 serve_forever 所在主线程里直接 SystemExit：会走它的 finally 清理，不会像 shutdown() 那样自锁。
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, bye)
    signal.signal(signal.SIGINT, bye)
    # Windows 下 Ctrl+Break 走的是 SIGBREAK，也当成停止处理
    if hasattr(signal, "SIGBREAK"):
        signal.signal(signal.SIGBREAK, bye)
    print("大厅服务已启动 %s:%d，端口池 %d-%d" % (BIND, LISTEN_PORT, BASE_PORT, BASE_PORT + ROOM_MAX), flush=True)
    print("-" * 58, flush=True)
    print("  游戏内「联机服务器」填：  http://127.0.0.1:%d" % LISTEN_PORT, flush=True)
    if BIND not in ("127.0.0.1", "localhost", "::1"):
        print("  局域网其他电脑填：        http://<本机IP>:%d   （ipconfig 查看本机 IP）" % LISTEN_PORT, flush=True)
    print("  健康检查：                http://127.0.0.1:%d/healthz" % LISTEN_PORT, flush=True)
    print("  按 Ctrl+C 停止大厅（同时关闭已开房间与独立服）", flush=True)
    print("-" * 58, flush=True)
    httpd.serve_forever()


if __name__ == "__main__":
    main()
