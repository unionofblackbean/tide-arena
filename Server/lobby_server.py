#!/usr/bin/env python3
"""Tide Arena room allocator. TCP requests use the TAL v1 game protocol."""
import os
import shlex
import signal
import socket
import socketserver
import struct
import subprocess
import sys
import threading
import time
import uuid

BASE_PORT = int(os.environ.get("ROOM_PORT_BASE", "27700"))
ROOM_MAX = int(os.environ.get("ROOM_MAX", "24"))
IDLE = float(os.environ.get("ROOM_IDLE", "900"))
GAME_BIN = os.environ.get("GAME_BIN", "/opt/tide-arena/tide-arena.x86_64")
GAME_DIR = os.environ.get("GAME_DIR", "/opt/tide-arena")
# 额外启动参数，例如开发机上是 --path D:\...\Arena；线上留空
GAME_ARGS = os.environ.get("GAME_ARGS", "")
LOG_DIR = os.environ.get("ROOM_LOG_DIR", "/tmp")
os.makedirs(LOG_DIR, exist_ok=True)
BIND = os.environ.get("BIND", "0.0.0.0")
LISTEN_PORT = int(os.environ.get("LISTEN_PORT", "8080"))

MAGIC = b"TAL\x01"
CREATE, JOIN, HEALTH = 1, 2, 3
OK, NOT_FOUND, BUSY, INVALID = 0, 1, 2, 3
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


def spawn(port, code):
    args = [GAME_BIN] + shlex.split(GAME_ARGS) + [
        "--headless", "--",
        "--dedicated", "--host", "--port", str(port), "--room-code", code, "--idle", str(IDLE),
    ]
    log_path = os.path.join(LOG_DIR, "tide-room-%d.log" % port)
    extra = {}
    if os.name == "nt":
        extra["creationflags"] = getattr(subprocess, "CREATE_NEW_PROCESS_GROUP", 0)
    else:
        extra["start_new_session"] = True
    with open(log_path, "wb", buffering=0) as log:
        proc = subprocess.Popen(args, cwd=GAME_DIR, stdout=log, stderr=log, **extra)
    return proc, log_path


def reap():
    while True:
        time.sleep(4)
        with LOCK:
            for code, room in list(ROOMS.items()):
                if room["proc"].poll() is not None:
                    ROOMS.pop(code)


def create_room():
    with LOCK:
        if len(ROOMS) >= ROOM_MAX:
            return None
        port = pick_port()
        if port is None:
            return None
        code = uuid.uuid4().hex[:6].upper()
        while code in ROOMS:
            code = uuid.uuid4().hex[:6].upper()
        proc, log_path = spawn(port, code)
        room = {"code": code, "port": port, "proc": proc, "ready": False}
        ROOMS[code] = room
    deadline = time.monotonic() + 5
    ready_line = f"TAL_READY {code}".encode("ascii")
    with open(log_path, "rb") as log:
        while time.monotonic() < deadline and proc.poll() is None:
            log.seek(0)
            if ready_line in log.read().splitlines():
                with LOCK:
                    room["ready"] = True
                print(f"新房间 {code} UDP {port}", flush=True)
                return room
            time.sleep(0.05)
    print(f"独立服未就绪: {log_path}", file=sys.stderr, flush=True)
    destroy(code)
    return None


def lookup(code):
    with LOCK:
        room = ROOMS.get(code)
        if room and room["ready"] and room["proc"].poll() is None:
            return room
        return None


def destroy(code):
    with LOCK:
        room = ROOMS.pop(code, None)
    if room:
        proc = room["proc"]
        try:
            proc.terminate()
            proc.wait(timeout=2)
        except subprocess.TimeoutExpired:
            proc.kill()
        except OSError:
            pass


class LobbyHandler(socketserver.StreamRequestHandler):
    timeout = 3

    def reply(self, status, room=None):
        code = room["code"].encode("ascii") if room else bytes(6)
        port = room["port"] if room else 0
        self.wfile.write(struct.pack("!4sB6sH", MAGIC, status, code, port))

    def handle(self):
        try:
            header = self.rfile.read(5)
            if len(header) != 5 or header[:4] != MAGIC:
                return
            operation = header[4]
            if operation == CREATE:
                try:
                    room = create_room()
                except OSError as exc:
                    print(f"无法启动独立服: {exc}", file=sys.stderr, flush=True)
                    room = None
                self.reply(OK if room else BUSY, room)
            elif operation == JOIN:
                raw = self.rfile.read(6)
                if len(raw) != 6 or any(c not in b"0123456789ABCDEF" for c in raw):
                    self.reply(INVALID)
                    return
                room = lookup(raw.decode("ascii"))
                self.reply(OK if room else NOT_FOUND, room)
            elif operation == HEALTH:
                self.reply(OK)
            else:
                self.reply(INVALID)
        except (ConnectionError, TimeoutError):
            return


class LobbyServer(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True
    request_queue_size = 32


def probe(host, port):
    with socket.create_connection((host, port), timeout=3) as client:
        client.sendall(MAGIC + bytes([HEALTH]))
        with client.makefile("rb") as stream:
            data = stream.read(13)
    if len(data) != 13 or data[:5] != MAGIC + bytes([OK]):
        raise SystemExit("大厅协议自检失败")
    print("TAL v1 lobby OK")


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--probe":
        probe(sys.argv[2], int(sys.argv[3]))
        return

    def bye(*_):
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, bye)
    signal.signal(signal.SIGINT, bye)
    if hasattr(signal, "SIGBREAK"):
        signal.signal(signal.SIGBREAK, bye)
    with LobbyServer((BIND, LISTEN_PORT), LobbyHandler) as server:
        threading.Thread(target=reap, daemon=True).start()
        print(f"TAL v1 大厅 TCP {BIND}:{LISTEN_PORT}，对局 ENet UDP {BASE_PORT}-{BASE_PORT+ROOM_MAX+7}", flush=True)
        try:
            server.serve_forever()
        finally:
            with LOCK:
                codes = list(ROOMS)
            for code in codes:
                destroy(code)


if __name__ == "__main__":
    main()
