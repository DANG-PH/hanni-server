#!/usr/bin/env bash
# Các thao tác thực hành của SV1. Dùng kubectl của riêng lab hanni-lab.
set -Eeuo pipefail
INFRA=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$INFRA"
K="$INFRA/scripts/kubectl"
PY="$INFRA/scripts/dang-helper.py"
RUNS="$INFRA/k6/ket-qua/dang"
UI_STATE="$INFRA/../.cache/dang-giao-dien"

say() { printf '\n%s\n' "$*"; }
die() { printf '\nLỖI: %s\n' "$*" >&2; exit 1; }
trap 'printf "\nKhông hoàn thành bước ở dòng %s. Xem lỗi phía trên; chạy: bash %q doctor\n" "$LINENO" "$INFRA/scripts/dang.sh" >&2' ERR

help_text() {
  cat <<'HELP'
Thực hành phần Phạm Hải Đăng (SV1): API, Kubernetes, HPA, Grafana.
Gọi bằng: bash infra/scripts/dang.sh <lệnh> (từ hanni-server).

KHỞI CHẠY, GIAO DIỆN, TÀI KHOẢN
  doctor               Kiểm tra công cụ, Docker, RAM; không dựng lab
  start                Dựng lần đầu hoặc bật lại lab; chờ API và giám sát
  giao-dien            Bật web học liệu và Swagger; lần đầu chuẩn bị frontend
  open                 Mở 2 dashboard Grafana và trang nguồn đo Prometheus
  tai-khoan            Xem tài khoản/mật khẩu CẢ web demo và Grafana
  password             Chỉ xem tài khoản admin và mật khẩu Grafana
  stop                 Dừng web demo và lab, GIỮ dữ liệu; không phải reset

KIỂM TRA POD, TÌM LỖI
  status               Xem node, pod (NAME/READY/STATUS/RESTARTS), HPA, CPU/RAM
  pod [TÊN_POD]        Không tên: bảng pod API + lý do lỗi; có tên: describe chi tiết
  logs [TÊN_POD]       Log hiện tại: mặc định các pod API, có tên pod ở đầu dòng
  logs-truoc [TÊN_POD] Log container lần trước khi restart; mặc định các pod API
  events [TÊN_POD]     Sự kiện Kubernetes theo thời gian; có tên thì lọc pod đó
  test                 Kiểm tra API, tài khoản giả, Grafana, Prometheus

PHÁT TẢI, ĐỌC SỐ ĐO
  load [RPS] [GIÂY]    Tăng tải đọc tới RPS, giữ đỉnh GIÂY (mặc định 40, 60)
  read                 In số từ Prometheus: số bản, req/s, p95, lỗi, 503, CPU
  watch                Tùy chọn: theo dõi bảng HPA trong terminal; Ctrl+C để thoát

ĐỌC VÀ SỬA CODE
  tim-code [TỪ KHÓA]   In file:dòng:nội dung để mở trong VS Code; KHÔNG sửa/chạy code
  apply                Áp dụng YAML đã sửa; khởi động lại API/worker/media
  rebuild              Build/nạp lại image khi sửa TypeScript; restart API/worker
  help                 Hướng dẫn lệnh

Ví dụ (thêm tiền tố bash infra/scripts/dang.sh trước mỗi lệnh):
  start → giao-dien → tai-khoan → open
  Cửa sổ 1: load 40 60        Cửa sổ 2: read (hoặc watch)
  status → pod TÊN_POD → logs TÊN_POD → logs-truoc TÊN_POD → events TÊN_POD
  tim-code 503 → sửa file → apply nếu YAML / rebuild nếu TypeScript → test

TÊN_POD LẤY Ở ĐÂU?
  Chạy: bash infra/scripts/dang.sh status (hoặc pod).
  Trong bảng pod, chép nguyên tên ở cột NAME, ví dụ tên bắt đầu hanni-api-...
  Thay TÊN_POD bằng tên vừa chép; không gõ nguyên chữ TÊN_POD hay dấu [ ].
  Ví dụ MINH HỌA nếu NAME là hanni-api-abc12-xyz34:
    bash infra/scripts/dang.sh pod hanni-api-abc12-xyz34
    bash infra/scripts/dang.sh logs hanni-api-abc12-xyz34
    bash infra/scripts/dang.sh logs-truoc hanni-api-abc12-xyz34
    bash infra/scripts/dang.sh events hanni-api-abc12-xyz34
  Tên ví dụ không cố định: pod tạo lại sẽ có tên khác, hãy lấy NAME hiện tại.
  [TÊN_POD] nghĩa là có thể bỏ qua. Ví dụ chỉ gõ logs sẽ xem các pod API.

EVENTS LÀ GÌ?
  Là các sự kiện Kubernetes ghi về việc xếp pod lên node, tải image, khởi chạy,
  kiểm tra sức khỏe và khởi động lại container. Khác logs là thông báo từ chương trình.
  Chạy events: xem sự kiện trong namespace hanni; thêm tên: lọc riêng pod đó.
  Đọc TYPE (Normal/Warning), REASON (lý do), OBJECT (đối tượng), MESSAGE (chi tiết).
  Ví dụ: FailedScheduling = chưa xếp được pod (đọc MESSAGE để biết vì sao);
  Unhealthy = probe thất bại; BackOff = đang lùi thời gian thử chạy lại.
  Events chỉ lưu tạm; bảng trống không chứng minh chưa từng có lỗi.

TỪ KHÓA CỦA TIM-CODE (gõ đúng từ bên trái, không gõ chữ TỪ KHÓA):
  503          Điều kiện quá tải, code trả 503, Retry-After và ngưỡng cấu hình
  hpa          Min/max số pod, ngưỡng CPU, requests/limits, probes
  cache        Cache lộ trình 60 giây và cách TtlMemo giữ/tải lại dữ liệu
  learn        Controller /learn/path và service xử lý lộ trình
  pgbouncer    Pool ứng dụng, PgBouncer và các giới hạn kết nối CSDL
  metrics      Code đo request/p95 và nơi Prometheus lấy số đo
  grafana      Dashboard và công thức PromQL tính các ô/biểu đồ
  resources    API danh sách/link học liệu và cấu hình Nginx phát tệp
  worker       Tách API/worker, cron lease và xử lý outbox
  idempotency  Nhận key, unique index và chống lưu hai lần nộp bài
  health       Liveness/readiness và probe kiểm tra API/CSDL
  swagger      Code và biến môi trường bật Swagger
  github       Workflow: sự kiện kích hoạt, nhánh và các bước chạy
  Ví dụ: bash infra/scripts/dang.sh tim-code 503
  Không có từ khóa: in danh sách chủ đề. Có 13 chủ đề gợi ý, không phải mọi câu hỏi.
  Từ khác như MockExamAttempt hay PATH_CONTENT_TTL_MS sẽ tìm theo chữ trong src
  và cấu hình chính. Nó chỉ định vị code, không tự giải thích hay tự sửa.
VS Code: Ctrl+P mở file, Ctrl+G tới dòng; Ctrl+Shift+F tìm toàn repo.

load 40 60: 5 đoạn tăng tải × 30s + GIỮ ĐỈNH 60s = 3p30s; không phải tổng 60s.
RPS là HTTP request/giây, không phải người dùng. Giới hạn: RPS 1–200, GIÂY 1–600.
test kiểm tra chức năng; load kiểm p95 đọc <300ms, lỗi <0,5%, không bỏ lượt.
read dùng cửa sổ 1 phút; dashboard SLO dùng 5 phút. Chưa có mẫu khác 0.
Grafana xem được CPU/HPA theo thời gian; watch là cách đối chiếu tùy chọn.
logs-truoc cần container đã restart trong pod còn tồn tại; pod đã xóa thì tra Events/Loki còn lưu.
Ctrl+C ở watch chỉ dừng theo dõi; ở load dừng phát tải. stop giữ CSDL để bật lại.

Không chạy KT3, failover, xóa dữ liệu hoặc đo video trong bộ lệnh này.
Hướng dẫn từng bước: infra/DANG-THUC-HANH.md
HELP
}

tools_ready() {
  local command_name
  for command_name in docker make curl python3; do
    command -v "$command_name" >/dev/null || die "Thiếu $command_name. Xem DANG-THUC-HANH.md."
  done
  docker compose version >/dev/null
  if ! docker info >/dev/null 2>&1; then
    docker info --format '{{.ServerVersion}}' >&2 || true
    die 'Chưa kết nối được Docker daemon. Mở Docker Desktop/WSL integration; Ubuntu dùng sudo systemctl start docker. Sau đó chạy lại doctor. Không chạy cả script bằng sudo.'
  fi
}

doctor() {
  say 'Kiểm tra máy (không tạo container)'
  for command_name in docker make curl python3; do
    command -v "$command_name" || true
  done
  if [[ -r /proc/meminfo ]]; then
    awk '/MemAvailable/ {printf "RAM khả dụng: %.1f GiB. Lab cần khoảng 3–5 GiB; tải đo còn cần RAM riêng.\n", $2/1048576}' /proc/meminfo
  fi
  df -h "$INFRA"
  tools_ready
  say "Docker server: $(docker version --format '{{.Server.Version}}')"
  docker compose version
  docker compose ps -a
}

lab_ready() {
  tools_ready
  "$K" get nodes >/dev/null 2>&1 || die 'Lab chưa chạy. Chạy lệnh start trước.'
}

wait_url() {
  local host=$1 path=$2 code attempt
  for attempt in {1..90}; do
    code=$(curl --noproxy '*' --resolve "$host:18080:127.0.0.1" -s -o /dev/null \
      --connect-timeout 2 --max-time 5 -w '%{http_code}' "http://$host:18080$path" || true)
    [[ "$code" == 200 ]] && return 0
    sleep 2
  done
  die "Chưa sẵn sàng: http://$host:18080$path. Chạy status hoặc logs để xem nguyên nhân."
}

wait_apps() {
  local service
  for service in hanni-api hanni-worker hanni-media; do
    "$K" -n hanni rollout status "deployment/$service" --timeout=300s
  done
  for service in prometheus grafana; do
    "$K" -n observability rollout status "deployment/$service" --timeout=300s
  done
  wait_url api.hanni.localhost /api/health/ready
  wait_url grafana.hanni.localhost /api/health
  wait_url prometheus.hanni.localhost /-/ready
}

ensure_tokens() {
  local uid job
  mkdir -p "$RUNS"
  uid=$("$K" get namespace kube-system -o jsonpath='{.metadata.uid}')
  if [[ -f "$RUNS/cluster-uid" ]] && [[ "$(cat "$RUNS/cluster-uid")" == "$uid" ]] && \
    python3 "$PY" token-valid "$INFRA/k6/tokens.json"; then
    return
  fi
  say 'Tạo/làm mới phiên đăng nhập cho tài khoản giả; giữ nguyên tài khoản đã có'
  job="hanni-dang-users-$(date +%s)-$RANDOM"
  "$K" create --dry-run=client -f /infra/k8s/app/jobs.yaml -o json |
    python3 "$PY" users-job "$job" |
    "$K" create -f -
  "$K" -n hanni wait --for=condition=complete "job/$job" --timeout=300s
  "$K" -n hanni logs "job/$job" | python3 "$PY" save-tokens "$INFRA/k6/tokens.json"
  printf '%s\n' "$uid" > "$RUNS/cluster-uid"
}

start_lab() {
  tools_ready
  say '1/5 Bật hai node của lab và chuẩn bị học liệu'
  make up
  say '2/5 Chuẩn bị image API/tools'
  if "$K" -n hanni get deployment hanni-api >/dev/null 2>&1; then
    say 'Lab đã có API: dùng image đã nạp. Nếu đã sửa code, dùng rebuild.'
  else
    make images
  fi
  say '3/5 Áp dụng cấu hình và chuẩn bị dữ liệu giả'
  make deploy
  if ! "$K" -n hanni exec statefulset/hanni-postgres -c postgres -- \
    psql -U hanni -d hanni -tAc 'SELECT 1 FROM "Lesson" LIMIT 1' 2>/dev/null | grep -q 1; then
    make seed
  fi
  ensure_tokens
  say '4/5 Bật giám sát và chờ dịch vụ thực sự sẵn sàng'
  make observability
  wait_apps
  say '5/5 Kiểm tra đường gọi API từ máy khách'
  python3 "$PY" test "$INFRA/k6/tokens.json"
  urls
  say 'Đã sẵn sàng. Tiếp theo: password → open → load. Xem DANG-THUC-HANH.md.'
}

urls() {
  cat <<'URLS'

Grafana — Mở rộng: http://grafana.hanni.localhost:18080/d/hanni-scaling?from=now-15m&to=now&refresh=10s
Grafana — SLO:     http://grafana.hanni.localhost:18080/d/hanni-slo?from=now-15m&to=now&refresh=10s
Prometheus:        http://prometheus.hanni.localhost:18080/targets
API readiness:     http://api.hanni.localhost:18080/api/health/ready
URLS
}

status() {
  lab_ready
  "$K" get nodes -o wide
  "$K" -n hanni get pods,hpa,pdb -o wide
  "$K" -n observability get pods
  "$K" -n hanni top pods || say 'Metrics Server chưa có số liệu; đợi khoảng một phút.'
  urls
}

check_pod_name() {
  [[ "$1" =~ ^[a-z0-9][a-z0-9.-]*$ ]] || die 'Tên pod không hợp lệ. Chép tên ở cột NAME trong status.'
}

pod_info() {
  local name=${1:-}
  [[ -z "$name" ]] || check_pod_name "$name"
  lab_ready
  if [[ -n "$name" ]]; then
    "$K" -n hanni describe pod "$name"
  else
    "$K" -n hanni get pods -l app=hanni-api -o wide
    say 'Nguyên nhân container chờ hoặc lần dừng trước (trống nghĩa là chưa ghi nhận):'
    "$K" -n hanni get pods -l app=hanni-api \
      -o 'custom-columns=POD:.metadata.name,WAIT_REASON:.status.containerStatuses[*].state.waiting.reason,STOP_REASON:.status.containerStatuses[*].state.terminated.reason,LAST_REASON:.status.containerStatuses[*].lastState.terminated.reason'
    say 'ReplicaSet giữ số pod mong muốn; để đọc chi tiết, gọi pod kèm tên ở cột NAME:'
    "$K" -n hanni get rs -l app=hanni-api
  fi
}

current_logs() {
  local name=${1:-}
  [[ -z "$name" ]] || check_pod_name "$name"
  lab_ready
  if [[ -n "$name" ]]; then
    "$K" -n hanni logs "$name" --all-containers --prefix --tail=80
  else
    "$K" -n hanni logs -l app=hanni-api --all-containers --prefix --tail=80
  fi
}

previous_logs() {
  local names=${1:-} name statuses container restarts failed=0 found=0
  [[ -z "$names" ]] || check_pod_name "$names"
  lab_ready
  if [[ -z "$names" ]]; then
    names=$("$K" -n hanni get pods -l app=hanni-api -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}')
  fi
  for name in $names; do
    statuses=$("$K" -n hanni get pod "$name" \
      -o jsonpath='{range .status.containerStatuses[*]}{.name}{" "}{.restartCount}{"\n"}{end}')
    while read -r container restarts; do
      if [[ "${restarts:-0}" =~ ^[0-9]+$ ]] && ((restarts > 0)); then
        found=1
        say "Log trước: pod $name, container $container (restart $restarts lần)"
        if ! "$K" -n hanni logs "$name" -c "$container" --previous --prefix --tail=80; then
          failed=1
          say 'Không lấy được log trước; xem lỗi phía trên. Log cũ có thể đã mất, kiểm tra Events/Loki.'
        fi
      fi
    done <<< "$statuses"
  done
  if [[ "$found" == 0 ]]; then
    say 'Các container được chọn chưa restart; chưa có log --previous. Dùng logs để xem lần chạy hiện tại.'
  fi
  return "$failed"
}

pod_events() {
  local name=${1:-}
  [[ -z "$name" ]] || check_pod_name "$name"
  lab_ready
  say 'Events chỉ được giữ tạm; bảng trống không chứng minh chưa từng có lỗi.'
  if [[ -n "$name" ]]; then
    "$K" -n hanni get events --field-selector "involvedObject.kind=Pod,involvedObject.name=$name" \
      --sort-by=.metadata.creationTimestamp
  else
    "$K" -n hanni get events --sort-by=.metadata.creationTimestamp
  fi
}

load() (
  # Subshell giữ trap dọn bộ ghi CPU/RAM trong đúng lệnh load.
  local rate=${1:-40} hold=${2:-60} tag result code sampler=''
  [[ "$rate" =~ ^[1-9][0-9]{0,2}$ ]] && ((rate <= 200)) || die 'RPS phải là số nguyên 1–200.'
  [[ "$hold" =~ ^[1-9][0-9]{0,2}$ ]] && ((hold <= 600)) || die 'Thời gian giữ đỉnh phải là 1–600 giây.'
  lab_ready
  ensure_tokens
  python3 "$PY" test "$INFRA/k6/tokens.json"
  tag="$(date +%Y%m%d-%H%M%S)-$RANDOM"
  result="$RUNS/$tag"
  mkdir -p "$result"
  cleanup() {
    if [[ -n "$sampler" ]]; then
      kill "$sampler" 2>/dev/null || true
      wait "$sampler" 2>/dev/null || true
    fi
  }
  trap cleanup EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  printf 'bat_dau_utc=%s\nmax_request_moi_giay=%s\nstep=30s\nhold=%ss\n' \
    "$(date -u +%FT%TZ)" "$rate" "$hold" > "$result/dieu-kien.txt"
  "$K" -n hanni get hpa hanni-api -o yaml > "$result/hpa-truoc.yaml"
  k6/thu-tai-nguyen.sh "$result/tai-nguyen.csv" > "$result/thu-tai-nguyen.log" 2>&1 &
  sampler=$!
  say "Tăng dần tới $rate HTTP request/giây, giữ ${hold}s. HPA vẫn tự điều chỉnh; Ctrl+C dừng tải."
  say "Mở Grafana và quan sát Số bản API → CPU → p95/lỗi. Kết quả: $result"
  if SUMMARY="dang/$tag/k6" scripts/k6.sh dang-api.js \
    -e BASE_URL=http://api.hanni.localhost:18080 -e MAX_RPS="$rate" -e HOLD="${hold}s" \
    2>&1 | tee "$result/k6.txt"; then
    code=0
  else
    code=$?
  fi
  printf '%s\n' "$code" > "$result/ma-thoat.txt"
  "$K" -n hanni get hpa hanni-api -o yaml > "$result/hpa-sau.yaml" || true
  say "Kết quả đã ghi vào $result (mã thoát: $code)."
  [[ "$code" == 0 ]] || say 'Phép đo chưa đạt ngưỡng hoặc đã bị ngắt. Đọc k6.txt; không kết luận đạt chỉ vì có file kết quả.'
  return "$code"
)

open_pages() {
  lab_ready
  wait_url grafana.hanni.localhost /api/health
  urls
  local url opener=''
  if command -v wslview >/dev/null; then opener=wslview
  elif command -v xdg-open >/dev/null; then opener=xdg-open
  elif command -v open >/dev/null; then opener=open
  fi
  [[ -n "$opener" ]] || { say 'Không có công cụ mở trình duyệt. Bấm các URL phía trên.'; return; }
  for url in \
    'http://grafana.hanni.localhost:18080/d/hanni-scaling?from=now-15m&to=now&refresh=10s' \
    'http://grafana.hanni.localhost:18080/d/hanni-slo?from=now-15m&to=now&refresh=10s' \
    'http://prometheus.hanni.localhost:18080/targets'; do
    "$opener" "$url" || say "Không mở tự động được; mở thủ công: $url"
  done
}

giao_dien() {
  lab_ready
  command -v node >/dev/null || die 'Web cần Node.js >=20.9 trên máy.'
  command -v npm >/dev/null || die 'Web cần npm trên máy.'
  command -v git >/dev/null || die 'Cần git để lấy nhánh frontend feat/hoc-lieu.'
  ensure_tokens
  wait_url api.hanni.localhost /api/health/ready
  local code node_name client web
  code=$(curl --noproxy '*' --resolve api.hanni.localhost:18080:127.0.0.1 \
    -s -o /dev/null --max-time 10 -w '%{http_code}' http://api.hanni.localhost:18080/api/docs || true)
  if [[ "$code" != 200 ]]; then
    say 'Bật Swagger cho lab; API vẫn giữ NODE_ENV=production'
    docker build --target api -t hanni-api:lab "$INFRA/.."
    for node_name in server agent; do
      docker save hanni-api:lab | docker compose exec -T "$node_name" ctr images import -
    done
    make deploy
    "$K" -n hanni rollout restart deployment/hanni-api
    "$K" -n hanni rollout status deployment/hanni-api --timeout=300s
    wait_url api.hanni.localhost /api/docs
  fi
  mkdir -p "$UI_STATE"
  web="$UI_STATE/web"
  client="$(cd "$INFRA/../.." && pwd)/hanni-client"
  if [[ ! -f "$web/package.json" ]]; then
    say 'Chuẩn bị bản frontend riêng của nhánh feat/hoc-lieu'
    if git -C "$client" rev-parse --git-dir >/dev/null 2>&1; then
      if ! git -C "$client" rev-parse --verify origin/feat/hoc-lieu >/dev/null 2>&1; then
        git -C "$client" fetch origin feat/hoc-lieu
      fi
      git -C "$client" worktree add --detach "$web" origin/feat/hoc-lieu
    else
      git clone --depth 1 --branch feat/hoc-lieu https://github.com/DANG-PH/hanni-client.git "$web"
    fi
    # Cho phép browser dùng hanni.localhost khi server chỉ bind 127.0.0.1.
    python3 - "$web/next.config.ts" <<'PY'
from pathlib import Path
import sys
path = Path(sys.argv[1])
text = path.read_text()
if 'allowedDevOrigins' not in text:
    text = text.replace('const nextConfig: NextConfig = {',
                        'const nextConfig: NextConfig = {\n  allowedDevOrigins: ["hanni.localhost"],', 1)
    path.write_text(text)
PY
  fi
  if [[ ! -f "$web/node_modules/next/dist/bin/next" ]] || \
    ! cmp -s "$web/package-lock.json" "$UI_STATE/deps.lock"; then
    say 'Cài thư viện frontend (chỉ lần đầu hoặc khi lockfile đổi)'
    (cd "$web" && npm ci --prefer-offline --no-audit --no-fund)
    cp "$web/package-lock.json" "$UI_STATE/deps.lock"
  fi
  python3 "$INFRA/scripts/dang-web.py" start "$UI_STATE" "$web" "$(command -v node)"
  say 'Chờ biên dịch trang học liệu lần đầu; log ở hanni-server/.cache/dang-giao-dien/web.log'
  python3 - <<'PY'
import subprocess
import sys
import time
for _ in range(30):
    result = subprocess.run([
        'curl', '--noproxy', '*', '--resolve', 'hanni.localhost:3000:127.0.0.1',
        '-s', '-o', '/dev/null', '--max-time', '15', '-w', '%{http_code}',
        'http://hanni.localhost:3000/hoc-lieu'], capture_output=True, text=True)
    if result.returncode == 0 and result.stdout == '200':
        sys.exit(0)
    time.sleep(2)
print('Web chưa sẵn sàng. Xem .cache/dang-giao-dien/web.log.', file=sys.stderr)
sys.exit(1)
PY
  cat <<'WEB'

Đã sẵn sàng cho demo:
  Web:       http://hanni.localhost:3000/
  Học liệu:  http://hanni.localhost:3000/hoc-lieu
  Swagger:   http://api.hanni.localhost:18080/api/docs
  Tài khoản: loadtest-0001@example.test
  Xem mật khẩu: bash infra/scripts/dang.sh tai-khoan
  Tắt web và lab, giữ dữ liệu: bash infra/scripts/dang.sh stop
WEB
}

command_name=${1:-help}
shift || true
case "$command_name" in
  help|-h|--help) help_text ;;
  tim-code) [[ $# -le 1 ]] || die 'Đặt từ khóa nhiều từ trong dấu nháy'; python3 "$PY" find-code "${1:-}" ;;
  doctor) doctor ;;
  start) start_lab ;;
  status) status ;;
  pod) [[ $# -le 1 ]] || die 'Cú pháp: pod [TÊN_POD]'; pod_info "${1:-}" ;;
  logs) [[ $# -le 1 ]] || die 'Cú pháp: logs [TÊN_POD]'; current_logs "${1:-}" ;;
  logs-truoc) [[ $# -le 1 ]] || die 'Cú pháp: logs-truoc [TÊN_POD]'; previous_logs "${1:-}" ;;
  events) [[ $# -le 1 ]] || die 'Cú pháp: events [TÊN_POD]'; pod_events "${1:-}" ;;
  test) lab_ready; ensure_tokens; python3 "$PY" test "$INFRA/k6/tokens.json" ;;
  read) lab_ready; python3 "$PY" read ;;
  load) [[ $# -le 2 ]] || die 'Cú pháp: load [RPS] [GIÂY]'; load "$@" ;;
  watch) lab_ready; "$K" -n hanni get hpa hanni-api -w ;;
  apply)
    lab_ready
    make deploy
    "$K" -n hanni rollout restart deployment/hanni-api deployment/hanni-worker deployment/hanni-media
    wait_apps
    ;;
  rebuild)
    lab_ready
    make images
    "$K" -n hanni rollout restart deployment/hanni-api deployment/hanni-worker
    "$K" -n hanni rollout status deployment/hanni-api --timeout=300s
    "$K" -n hanni rollout status deployment/hanni-worker --timeout=300s
    ;;
  password)
    lab_ready
    printf 'Grafana — tài khoản: admin\nMật khẩu: '
    "$K" -n observability get secret grafana-admin -o jsonpath='{.data.password}' | base64 -d
    printf '\n'
    ;;
  open) open_pages ;;
  giao-dien) giao_dien ;;
  tai-khoan)
    lab_ready
    printf 'WEB — email: loadtest-0001@example.test\nMật khẩu: '
    "$K" -n hanni get secret hanni-secrets -o jsonpath='{.data.LOADTEST_PASSWORD}' | base64 -d
    printf '\n\nGRAFANA — username: admin\nMật khẩu: '
    "$K" -n observability get secret grafana-admin -o jsonpath='{.data.password}' | base64 -d
    printf '\n'
    ;;
  stop)
    python3 "$INFRA/scripts/dang-web.py" stop "$UI_STATE"
    tools_ready
    make stop
    ;;
  *) help_text >&2; die "Không có lệnh: $command_name" ;;
esac
