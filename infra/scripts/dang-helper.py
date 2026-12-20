#!/usr/bin/env python3
"""Đọc phiên giả, kiểm tra API và đọc số đo; chỉ dùng thư viện chuẩn Python."""
import base64
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
import time


def tokens(path):
    value = json.loads(Path(path).read_text())
    if not isinstance(value, list) or not value or not all(isinstance(t, str) for t in value):
        raise ValueError("File phiên phải là danh sách token không rỗng")
    return value


def token_valid(path):
    try:
        # Chỉ đọc thời điểm hết hạn để biết cần làm mới. API vẫn xác thực chữ ký.
        for token in tokens(path):
            segment = token.split(".")[1]
            payload = json.loads(base64.urlsafe_b64decode(segment + "=" * (-len(segment) % 4)))
            if float(payload["exp"]) <= time.time() + 900:
                return False
        return True
    except (OSError, ValueError, KeyError, IndexError, TypeError):
        return False


def http(host, path, token=None, query=None):
    # Cố định localhost của lab, bỏ proxy và không phụ thuộc DNS *.localhost.
    args = ["curl", "--noproxy", "*", "--resolve", f"{host}:18080:127.0.0.1",
            "--fail-with-body", "--silent", "--show-error", "--connect-timeout", "3",
            "--max-time", "15", f"http://{host}:18080{path}"]
    # Token qua stdin, không nằm trong argv/ps hoặc được in ra terminal.
    config = ""
    if token:
        if any(c in token for c in '\r\n"\\'):
            raise ValueError("Token có ký tự không hợp lệ")
        args += ["--config", "-"]
        config = f'header = "Cookie: hanni_access={token}"\n'
    if query is not None:
        args += ["--get", "--data-urlencode", f"query={query}"]
    result = subprocess.run(args, input=config, capture_output=True, text=True, check=False)
    if result.returncode:
        raise RuntimeError(f"Không gọi được {host}{path}: {result.stderr.strip() or 'HTTP lỗi'}")
    return json.loads(result.stdout)


def smoke(path):
    token = tokens(path)[0]
    checks = [
        ("API sẵn sàng, kết nối được CSDL", "api.hanni.localhost", "/api/health/ready", None),
        ("Phiên tài khoản giả được API chấp nhận", "api.hanni.localhost", "/api/streak", token),
        ("Đọc lộ trình HSK 1", "api.hanni.localhost", "/api/learn/path?level=1", token),
        ("Tra từ", "api.hanni.localhost", "/api/words?q=hoc&pageSize=10", token),
        ("Grafana hoạt động", "grafana.hanni.localhost", "/api/health", None),
        ("Prometheus truy vấn được", "prometheus.hanni.localhost", "/api/v1/query?query=1", None),
    ]
    for label, host, route, auth in checks:
        result = http(host, route, auth)
        if host.startswith("prometheus") and result.get("status") != "success":
            raise RuntimeError("Prometheus báo lỗi truy vấn")
        if host.startswith("grafana") and result.get("database") != "ok":
            raise RuntimeError("Grafana chưa kết nối được kho cấu hình")
        print(f"ĐẠT: {label}", flush=True)
    print("Đây là kiểm tra chức năng nhanh, chưa phải kết luận đạt SLO khi có tải.")


METRICS = [
    ("Bản API hiện tại", 'kube_horizontalpodautoscaler_status_current_replicas{horizontalpodautoscaler="hanni-api"}', "bản"),
    ("Bản API HPA muốn", 'kube_horizontalpodautoscaler_status_desired_replicas{horizontalpodautoscaler="hanni-api"}', "bản"),
    ("Request API", 'sum(rate(http_server_duration_seconds_count{app="hanni-api"}[1m]))', "req/s"),
    ("Đọc p95", 'histogram_quantile(0.95,sum by(le)(rate(http_server_duration_seconds_bucket{app="hanni-api",method="GET"}[1m]))) * 1000', "ms (mục tiêu <300)"),
    ("Lỗi 5xx", '(sum(rate(http_server_duration_seconds_count{app="hanni-api",status=~"5.."}[1m])) or vector(0))/sum(rate(http_server_duration_seconds_count{app="hanni-api"}[1m])) * 100', "% (mục tiêu <0,5)"),
    ("Phản hồi 503", 'sum(rate(http_server_duration_seconds_count{app="hanni-api",status="503"}[1m])) or vector(0)', "req/s"),
    ("Chờ kết nối CSDL", 'sum(db_pool_connections{app="hanni-api",state="waiting"})', "request"),
    ("Event loop p99", 'max(nodejs_eventloop_lag_p99_seconds{app="hanni-api"}) * 1000', "ms"),
    ("CPU tổng API", 'sum(rate(container_cpu_usage_seconds_total{namespace="hanni",container="api"}[1m]))', "lõi"),
]


def read_metrics():
    no_samples = False
    for label, expr, unit in METRICS:
        data = http("prometheus.hanni.localhost", "/api/v1/query", query=expr)
        if data.get("status") != "success":
            raise RuntimeError(f"Truy vấn {label} thất bại")
        rows = data.get("data", {}).get("result", [])
        value = float(rows[0]["value"][1]) if rows else float("nan")
        if not math.isfinite(value):
            no_samples = True
            print(f"{label:24} chưa có mẫu (không phải 0)")
        else:
            print(f"{label:24} {value:10.3f} {unit}")
    print("Cửa sổ tốc độ/p95: 1 phút; Grafana SLO dùng 5 phút nên có thể khác.")
    if no_samples:
        print("Chạy load, chờ 30–60 giây; kiểm tra Prometheus /targets nếu vẫn chưa có mẫu.")


# Tên chủ đề → file trọng tâm và các dòng để bắt đầu đọc (không cần Docker).
CODE_TOPICS = {
    "503": (["src/infra/metrics/metrics.service.ts", "src/main.ts", "infra/k8s/app/config.yaml"],
            r"overloaded|shed|SHED_|503|Retry-After|waiting"),
    "hpa": (["infra/k8s/app/api.yaml"],
            r"kind:|resources:|requests:|limits:|cpu:|memory:|minReplicas|maxReplicas|averageUtilization|Probe:"),
    "cache": (["src/modules/learn/learn.service.ts", "src/common/ttl-memo.ts"],
              r"PATH_CONTENT_TTL_MS|pathContent|loadPathContent|async path|progressRows|class TtlMemo|ttl|expires|get\("),
    "learn": (["src/modules/learn/learn.controller.ts", "src/modules/learn/learn.service.ts"],
              r"Controller\(|Get\('path|path\(|PATH_CONTENT_TTL_MS|pathContent|loadPathContent|progressRows"),
    "pgbouncer": (["infra/k8s/data/pgbouncer.yaml", "src/database/database.config.ts", "infra/k8s/app/config.yaml"],
                  r"DB_HOST|POOL_MODE|MAX_CLIENT_CONN|DEFAULT_POOL_SIZE|QUERY_WAIT_TIMEOUT|transaction|value:|DB_POOL_MAX|extra:|max:"),
    "metrics": (["src/infra/metrics/metrics.service.ts", "src/infra/metrics/metrics.controller.ts", "infra/observability/prometheus.yaml"],
                r"Histogram|Gauge|name:|observe|duration|registry|Get\(|scrape_interval|metrics_path|job_name"),
    "grafana": (["infra/observability/grafana.yaml", "infra/observability/dashboards/scaling.json", "infra/observability/dashboards/slo.json"],
                r"title|expr|datasource|Prometheus|Loki|Jaeger"),
    "resources": (["src/modules/resources/resources.controller.ts", "src/modules/resources/resources.service.ts", "infra/k8s/app/media.yaml"],
                  r"Controller\(|Get\(|Post\(|list\(|link\(|requiresLogin|RESOURCE_|expires|secure_link|alias |hostPath|mountPath"),
    "worker": (["src/app.module.ts", "infra/k8s/app/worker.yaml", "src/infra/redis/cron-lease.service.ts", "src/modules/mock-exams/exam-outbox.relay.ts"],
               r"APP_ROLE|ScheduleModule|replicas:|worker|CRON_LEASE|take\(|@Cron|@Interval|SKIP LOCKED"),
    "idempotency": (["src/modules/mock-exams/mock-exams.controller.ts", "src/modules/mock-exams/mock-exams.service.ts", "src/database/migrations/1792730000000-ScalingFoundations.ts"],
                    r"idempotency|Idempotency|orIgnore|fresh|attemptId|findOneByOrFail|UNIQUE INDEX"),
    "health": (["src/health/health.controller.ts", "infra/k8s/app/api.yaml"],
               r"Get\(|live\(|ready\(|SELECT 1|ServiceUnavailable|Probe:|health/|timeoutSeconds|failureThreshold"),
    "swagger": (["src/main.ts", "src/config/env.validation.ts", "infra/k8s/app/config.yaml"],
                r"Swagger|SWAGGER|NODE_ENV|docs|default\('false'"),
    "github": ([".github/workflows/do-lab.yml", ".github/workflows/deploy.yml", ".github/workflows/quay-demo.yml", ".github/workflows/backup.yml", ".github/workflows/uptime.yml"],
               r"^name:|^on:|branches:|schedule:|workflow_dispatch|^jobs:|working-directory:|matrix:|^      - name:"),
}


def find_code(keyword):
    root = Path(__file__).resolve().parents[2]
    if not keyword:
        print("Chủ đề: " + ", ".join(CODE_TOPICS))
        print("Ví dụ: bash infra/scripts/dang.sh tim-code 503")
        return
    key = keyword.lower().strip()
    if key in CODE_TOPICS:
        files, pattern = CODE_TOPICS[key]
        paths = [root / name for name in files]
        regex = re.compile(pattern, re.IGNORECASE)
    else:
        paths = []
        for folder in ("src", ".github/workflows", "infra/k8s", "infra/observability", "infra/k6"):
            for path in (root / folder).rglob("*"):
                if path.name == "tokens.json" or "ket-qua" in path.parts:
                    continue
                if path.suffix in {".ts", ".yaml", ".yml", ".json", ".js"} and path.is_file():
                    paths.append(path)
        regex = re.compile(re.escape(keyword), re.IGNORECASE)
    count = 0
    for path in paths:
        for number, line in enumerate(path.read_text().splitlines(), 1):
            if regex.search(line):
                text = line.strip()
                print(f"{path.relative_to(root)}:{number}: {text[:220]}{'…' if len(text) > 220 else ''}")
                count += 1
                if count >= 60:
                    print("Đã hiện 60 dòng đầu. Mở file trong VS Code để đọc các nhánh xung quanh.")
                    return
    if not count:
        print("Chưa thấy từ khóa. Thử chủ đề có sẵn hoặc Ctrl+Shift+F trong VS Code.")


def main():
    command = sys.argv[1]
    if command == "token-valid":
        return 0 if token_valid(sys.argv[2]) else 1
    if command == "users-job":
        # kubectl create -f nhiều tài liệu có thể in nhiều JSON object nối tiếp,
        # không nhất thiết bọc trong kind: List.
        remaining = sys.stdin.read().strip()
        decoder = json.JSONDecoder()
        items = []
        while remaining:
            data, end = decoder.raw_decode(remaining)
            items.extend(data.get("items", [data]))
            remaining = remaining[end:].lstrip()
        job = next(item for item in items if item.get("metadata", {}).get("name") == "hanni-users")
        job["metadata"]["name"] = sys.argv[2]
        print(json.dumps(job))
    elif command == "save-tokens":
        rows = [line[7:].strip() for line in sys.stdin if line.startswith("TOKENS=")]
        if len(rows) != 1:
            raise ValueError("Job không trả đúng một danh sách phiên")
        value = json.loads(rows[0])
        if not isinstance(value, list) or not value or not all(isinstance(t, str) for t in value):
            raise ValueError("Danh sách phiên không hợp lệ")
        path = Path(sys.argv[2])
        temp = path.with_suffix(".tmp")
        fd = os.open(temp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w") as stream:
            json.dump(value, stream)
        temp.replace(path)
        path.chmod(0o600)
        print(f"Đã lưu {len(value)} phiên giả (không in token).")
    elif command == "test":
        smoke(sys.argv[2])
    elif command == "read":
        read_metrics()
    elif command == "find-code":
        find_code(sys.argv[2] if len(sys.argv) > 2 else "")
    else:
        raise ValueError("Lệnh helper không hợp lệ")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, RuntimeError, KeyError, StopIteration) as exc:
        print(f"LỖI: {exc}", file=sys.stderr)
        sys.exit(1)
