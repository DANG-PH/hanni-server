#!/usr/bin/env python3
"""Giữ PID/session của riêng web demo để stop không đụng dự án khác."""
import json
import os
from pathlib import Path
import signal
import socket
import subprocess
import sys
import time


def identity(pid):
    try:
        # starttime của tiến trình: tránh dừng nhầm nếu hệ điều hành tái dùng PID.
        return Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[19]
    except (OSError, IndexError):
        return None


def owned(state):
    try:
        value = json.loads(state.read_text())
        pid = int(value["pid"])
        if pid > 1 and identity(pid) == value["identity"] and value["identity"] is not None:
            return pid
    except (OSError, ValueError, KeyError, TypeError):
        pass
    return None


def stop(state):
    pid = owned(state)
    if pid is None:
        print("Web demo không chạy hoặc PID cũ đã hết hiệu lực.")
        state.unlink(missing_ok=True)
        return
    if os.getpgid(pid) != pid:
        raise RuntimeError("Session web không khớp; không dừng tiến trình chưa xác định.")
    os.killpg(pid, signal.SIGTERM)
    for _ in range(100):
        if owned(state) is None:
            state.unlink(missing_ok=True)
            print("Đã dừng web demo; giữ mã nguồn và dữ liệu.")
            return
        time.sleep(0.2)
    raise RuntimeError("Web chưa dừng sau 20 giây. Kiểm tra web.log trước khi thử lại.")


def start(state, directory, node):
    if owned(state):
        print("Web demo đã chạy, dùng lại tiến trình hiện tại.")
        return
    with socket.socket() as probe:
        if probe.connect_ex(("127.0.0.1", 3000)) == 0:
            raise RuntimeError("Cổng 3000 đang có dịch vụ khác. Không tự tắt tiến trình đó.")
    env = os.environ.copy()
    env.update({"NEXT_PUBLIC_API_URL": "http://api.hanni.localhost:18080/api",
                "NEXT_TELEMETRY_DISABLED": "1", "NODE_ENV": "development",
                "NODE_OPTIONS": "--max-old-space-size=768"})
    with (state.parent / "web.log").open("ab") as log:
        process = subprocess.Popen(
            [node, str(directory / "node_modules/next/dist/bin/next"), "dev", "--webpack",
             "--hostname", "127.0.0.1", "--port", "3000"],
            cwd=directory, env=env, stdin=subprocess.DEVNULL, stdout=log, stderr=log,
            start_new_session=True,
        )
    value = {"pid": process.pid, "identity": identity(process.pid)}
    if value["identity"] is None:
        raise RuntimeError("Không ghi nhận được tiến trình web. Xem web.log.")
    state.write_text(json.dumps(value))
    print(f"Đã bật web demo (PID {process.pid}). Log: {state.parent / 'web.log'}")


if __name__ == "__main__":
    try:
        state = Path(sys.argv[2]) / "web-process.json"
        state.parent.mkdir(parents=True, exist_ok=True)
        if sys.argv[1] == "start":
            start(state, Path(sys.argv[3]), sys.argv[4])
        elif sys.argv[1] == "stop":
            stop(state)
        else:
            raise ValueError("Lệnh không hợp lệ")
    except (OSError, RuntimeError, ValueError) as error:
        print(f"LỖI: {error}", file=sys.stderr)
        sys.exit(1)
