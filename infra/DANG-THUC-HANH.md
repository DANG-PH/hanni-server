# Thực hành phần Phạm Hải Đăng — SV1

Đọc/sửa theo câu hỏi của thầy: [DANG-DOC-VA-SUA-CODE.md](DANG-DOC-VA-SUA-CODE.md).
Mục lục: [mọi file infra](BAN-DO-TEP.md), [.github](../.github/README.md), [src](../src/README.md).

Bộ lệnh này phục vụ: khởi chạy API lab, Kubernetes, HPA, đọc Grafana, sửa YAML và chạy lại code API.
Các dịch vụ nền chung vẫn được dựng vì API cần chúng. Lệnh start không khởi chạy Next.js; dùng lệnh giao-dien
bên dưới khi cần web và Swagger. Bộ lệnh không chạy bộ KT1/KT2/KT3,
đo video, failover hay xóa dữ liệu. Không cần clone frontend để học phần này.

## 1. Bắt đầu

Trên máy hiện tại:

```bash
cd /home/haidang/projects/HanNi/hanni-server
bash infra/scripts/dang.sh doctor
bash infra/scripts/dang.sh start
```

Trên máy khác: clone nhánh `feat/scaling` của backend rồi chạy cùng lệnh từ thư mục `hanni-server`.
Script tự tìm thư mục infra nên cũng có thể gọi bằng đường dẫn tuyệt đối từ thư mục bất kỳ.

Cần Docker daemon đang hoạt động, Docker Compose, make, curl, Python 3, Bash. Kịch bản không cần Node/npm
trên máy vì API và k6 chạy trong container. Chừa khoảng 3–5 GiB RAM cho lab, thêm dung lượng khi phát tải;
máy 8 GB RAM khá sát. Windows dùng Ubuntu WSL2 với Docker Desktop và WSL integration.

Nếu `doctor` báo Docker chưa chạy:

- Ubuntu chạy `sudo systemctl start docker`, sau đó `docker info`.
- Windows/macOS mở Docker Desktop; Windows bật WSL integration cho Ubuntu.
- Nếu `permission denied` khi truy cập socket: kiểm tra quyền dùng Docker của tài khoản; đăng nhập lại
  sau khi được thêm vào nhóm docker. Không chạy cả bộ script bằng sudo.
- Nếu terminal báo hệ thống không dùng systemd/PID 1 không phải systemd: lệnh systemctl không khởi động
  được Docker ở đó. Cần dùng terminal của máy/WSL có Docker hoặc cấp Docker socket cho môi trường này.

`start` lần đầu chuẩn bị học liệu, build/nạp image, dựng dữ liệu giả và giám sát. Những lần sau giữ dữ liệu
và làm mới phiên giả khi gần hết hạn. Nếu một bước thất bại, script dừng và in lỗi, không báo đã chạy xong.
Không sửa/xóa dữ liệu của ca kiểm thử cũ.

## 2. Sáu lệnh dùng thường xuyên

Các lệnh dưới gõ từ `hanni-server`:

| Lệnh | Dùng lúc nào | Thấy gì là đúng |
| --- | --- | --- |
| `bash infra/scripts/dang.sh start` | Bắt đầu hoặc bật lại buổi tập | Các kiểm tra API/Grafana/Prometheus báo ĐẠT |
| `bash infra/scripts/dang.sh password` | Lấy mật khẩu Grafana | Tài khoản admin và mật khẩu của lab |
| `bash infra/scripts/dang.sh open` | Mở hai dashboard và trang nguồn đo | Trình duyệt hiện các trang dưới đây |
| `bash infra/scripts/dang.sh test` | Kiểm tra nhanh sau khi sửa | API, phiên giả, lộ trình, tra từ và giám sát hoạt động |
| `bash infra/scripts/dang.sh load 40 60` | Tạo tải để nhìn biểu đồ | Tăng dần tới 40 HTTP request/s, giữ đỉnh 60s |
| `bash infra/scripts/dang.sh stop` | Hết buổi | Hai container node dừng; dữ liệu vẫn còn |

`open` cần công cụ mở trình duyệt (xdg-open, wslview hoặc open). Nếu không có, bấm URL script in ra.

**Tìm pod lỗi bằng lệnh ngắn:**

```bash
bash infra/scripts/dang.sh pod
bash infra/scripts/dang.sh logs
bash infra/scripts/dang.sh logs-truoc
bash infra/scripts/dang.sh events
```

Không truyền tên: pod/logs/logs-truoc chọn các pod API; events xem namespace hanni. Muốn chỉ một pod,
thêm tên thật vào cuối, ví dụ `bash infra/scripts/dang.sh pod hanni-api-xxxxx-yyyyy` (thay bằng NAME đang thấy).
TÊN_POD là chỗ điền: chép nguyên chuỗi ở cột NAME trong bảng pod của status, không gõ nguyên chữ TÊN_POD
hay dấu ngoặc vuông. Pod được tạo lại có tên khác nên luôn lấy tên từ status hiện tại.
pod kèm tên hiện describe: State/Last State/Reason/Events và ReplicaSet quản lý pod đó.
logs-truoc chỉ đọc container đã restart, còn giữ pod; nếu chưa restart sẽ báo chưa có log lần trước.
Events có thời hạn lưu; khi pod bị xóa cần đối chiếu Events còn lưu và log tập trung trong Loki nếu đã thu.
Events là thông báo hoạt động của Kubernetes (xếp node, tải image, khởi chạy, probe lỗi), còn logs là thông báo
do ứng dụng/container ghi ra. Đọc TYPE Normal/Warning, REASON, OBJECT và MESSAGE để biết chuyện gì xảy ra.

`watch` chỉ là bảng HPA cập nhật trong terminal, dùng tùy chọn; Grafana đã có biểu đồ lịch sử HPA/CPU.
`tim-code` tìm vị trí file/dòng, không giải thích hay sửa code tự động. Nó có 13 chủ đề soạn sẵn và hỗ trợ
tìm từ khóa bất kỳ trong src/các cấu hình chính. Xem toàn bộ cách dùng và ví dụ bằng lệnh help.
Help liệt kê ý nghĩa từng chủ đề: 503, hpa, cache, learn, pgbouncer, metrics, grafana, resources, worker,
idempotency, health, swagger, github. Ví dụ `tim-code cache` tìm code cache; `tim-code MockExamAttempt`
tìm theo chữ, không bị giới hạn chỉ 13 chủ đề này. TỪ KHÓA là chỗ để điền, không gõ nguyên chữ TỪ KHÓA.

Địa chỉ:

- Mở rộng: http://grafana.hanni.localhost:18080/d/hanni-scaling?from=now-15m&to=now&refresh=10s
- SLO: http://grafana.hanni.localhost:18080/d/hanni-slo?from=now-15m&to=now&refresh=10s
- Nguồn số liệu: http://prometheus.hanni.localhost:18080/targets
- API sẵn sàng: http://api.hanni.localhost:18080/api/health/ready

Đăng nhập Grafana bằng `admin` và mật khẩu từ lệnh password. Đây là mật khẩu lab, không phải mật khẩu tài khoản web.

**Bật thêm giao diện web và Swagger:**

```bash
bash infra/scripts/dang.sh giao-dien
bash infra/scripts/dang.sh tai-khoan
```

Lệnh giao-dien cần Node.js/npm/Git trên máy. Lần đầu nó chuẩn bị nhánh frontend feat/hoc-lieu trong
`hanni-server/.cache/dang-giao-dien/web`, cài thư viện, chạy Next.js và chờ trang học liệu sẵn sàng.
Nếu API đang dùng image cũ chưa hỗ trợ Swagger, lệnh sẽ build/nạp lại image API một lần.

- Web: http://hanni.localhost:3000/
- Học liệu: http://hanni.localhost:3000/hoc-lieu
- Swagger: http://api.hanni.localhost:18080/api/docs
- Web đăng nhập bằng `loadtest-0001@example.test`; mật khẩu xem ở lệnh tai-khoan.
- API vẫn giữ NODE_ENV=production; cờ SWAGGER_ENABLED=true chỉ bật tài liệu trong cấu hình lab.
- Log web: `hanni-server/.cache/dang-giao-dien/web.log`.

`stop` dừng đúng tiến trình web này và hai node lab, giữ CSDL/ổ đĩa. Giống tắt rồi bật lại, không phải mới cài đặt.
Lần sau chạy start rồi giao-dien. Không dừng các dự án Docker khác trên máy. Chạy Next.js trên cùng máy
cũng dùng CPU/RAM, nên ghi rõ điều kiện này nếu so số đo tải giữa các lượt.

## 3. Buổi tập đầu tiên: mở → nhìn số ban đầu → tăng tải → giải thích

1. Chạy `start`, `password`, `open`. Chọn Last 15 minutes và refresh 10s trên Grafana.
2. Mở terminal A, chạy `bash infra/scripts/dang.sh status`.
   Kiểm tra hai node Ready, pod API Running và READY 1/1, HPA có MINPODS/MAXPODS theo file YAML.
   Pod PostgreSQL có READY 2/2 vì có hai container: postgres và exporter; không phải hai bản CSDL.
3. Mở terminal B, chạy `bash infra/scripts/dang.sh load 40 60`.
   Phép chạy tăng tải qua năm giai đoạn, mỗi giai đoạn 30s, rồi giữ đỉnh 60s: tổng khoảng 3,5 phút.
   Mỗi lượt kịch bản mới gửi đúng một GET, chọn giữa lộ trình và tra từ. RPS ở đây là HTTP request/s,
   khác `RATE` trong một số kịch bản cũ có nhiều request mỗi lượt.
4. Trong terminal A, chạy `bash infra/scripts/dang.sh watch` hoặc nhìn Grafana.
   Ctrl+C trong cửa sổ watch chỉ dừng theo dõi; Ctrl+C trong cửa sổ load dừng phát tải.
5. Quan sát theo thứ tự: lưu lượng tăng → CPU trung bình tăng → HPA muốn thêm bản → số bản đang chạy tăng
   → xem p95 và lỗi có còn trong mục tiêu không. Không bắt buộc mọi máy đều tăng đúng 2→3→6.
6. Chạy `bash infra/scripts/dang.sh read` để xem các số tương ứng ngay trong terminal.
   Lệnh này dùng cửa sổ 1 phút, trong khi ô SLO trên Grafana dùng 5 phút, nên số không nhất thiết giống nhau.
7. Sau khi dừng tải, HPA chưa giảm ngay vì có cửa sổ ổn định giảm tải 300s. Đó là hành vi được cấu hình.

Nếu tải 40 quá nhẹ để HPA thêm bản, thử 80 sau khi kiểm tra RAM/CPU. Nếu máy đã swap, nhiều pod Pending
hoặc tiến trình bị OOM thì giảm tải và ghi rõ giới hạn máy; không kết luận đó là sức chịu tải production.

`test` chỉ kiểm tra chức năng. `load` mới kiểm tra p95 đọc <300ms, lỗi <0,5%, checks thành công 100%
và không bỏ lượt phát tải. Vượt ngưỡng thì k6 trả mã khác 0. Đây là buổi thực hành tải tăng dần; phân vị
tổng cả lượt chạy chưa chứng minh rằng riêng mức đỉnh có thể duy trì lâu dài. Không thay cho phép đo KT2
chính thức có làm nóng, cố định điều kiện, chạy lặp và so trước/sau.

Kết quả mỗi lần ở `infra/k6/ket-qua/dang/<thời-gian>-<số>/`:

- `k6.txt`, `k6.json`: tổng kết request, thời gian, mã HTTP và ngưỡng đạt.
- `ma-thoat.txt`: 0 là các ngưỡng của lượt chạy đạt; khác 0 là chưa đạt hoặc bị ngắt.
- `tai-nguyen.csv`: CPU/RAM từng pod và số bản API theo thời gian.
- `thu-tai-nguyen.log`: lỗi của bộ ghi tài nguyên nếu Metrics Server chưa có số liệu.
- `hpa-truoc.yaml`, `hpa-sau.yaml`, `dieu-kien.txt`: cấu hình HPA và điều kiện phát tải.

K6 trả mã ngắt khác 0 nếu Ctrl+C; có thể không kịp xuất đủ tệp tổng kết khi bị ngắt mạnh.

## 4. Đọc hai bảng Grafana của Đăng

**Hanni: Mở rộng** (cấu hình: `observability/dashboards/scaling.json`):

| Ô/biểu đồ | Nghĩa và cách đọc |
| --- | --- |
| Số bản API / Trần HPA | Đang có bao nhiêu bản / được phép có tối đa bao nhiêu |
| Số bản API theo thời gian | HPA muốn và số hiện tại có thể lệch trong lúc pod mới khởi động |
| CPU từng bản API | Đơn vị lõi; 0,25 = 250m. Mục tiêu HPA 65% × request 250m = 0,1625 lõi trung bình mỗi pod |
| Request chờ kết nối CSDL | Request chờ mượn kết nối trong pool ứng dụng; tăng kéo dài cần điều tra truy vấn/pool |
| Event loop trễ p99 | Độ trễ vòng xử lý Node; 0,2s = 200ms; đối chiếu CPU và tải |
| CPU bị bóp | Pod chạm giới hạn CPU, cần xem đồng thời mức CPU và tài nguyên node |
| RAM từng pod | So với giới hạn RAM của pod; RESTARTS tăng thì đọc nguyên nhân OOMKilled/liveness |

Đường 0,1625 của dashboard đang khớp CPU request 250m và target 65%. Nếu sửa hai thông số này,
đường tham chiếu trên dashboard không tự đổi theo: đối chiếu HPA/kubectl hoặc cập nhật dashboard tương ứng.

**Hanni: SLO và tín hiệu vàng** (cấu hình: `observability/dashboards/slo.json`):

| Ô/biểu đồ | Cách giải thích |
| --- | --- |
| Lưu lượng | HTTP request/s tới ứng dụng; không phải Mbps video |
| Đọc p95 | Khoảng 95% lượt GET nhanh hơn giá trị này; mục tiêu dưới 300ms |
| Ghi p95 | Mục tiêu dưới 500ms; buổi load này chỉ đọc nên có thể chưa có dữ liệu ghi |
| Tỉ lệ lỗi | Mục tiêu dưới 0,5%; 503 cũng là lỗi phục vụ |
| Lưu lượng theo mã | 200 là đọc thành công; 503 là từ chối quá tải; 429 là giới hạn tần suất |
| 10 route chậm nhất | Khoanh vùng endpoint cần đọc code/truy vấn |
| Dò từ ngoài | 1 là probe gọi API qua ingress thành công; 0 là không thành công |

Không kết luận hệ thống tốt chỉ vì p95 giảm: nhiều request nhận 503 rất nhanh cũng làm p95 thấp.
Phải đọc đồng thời p95, tỉ lệ lỗi, request thành công và dropped_iterations của k6.

No data khác 0. Lúc mới chạy chưa đủ mẫu rate/histogram: phát tải, chờ 30–60s. Nếu vẫn trống, xem
Prometheus /targets (các nguồn cần thiết phải UP), `status` và `logs`. Health check không được đưa vào
histogram API nên chỉ mở /health sẽ không làm biểu đồ lưu lượng có dữ liệu.

**Hanni: Dữ liệu** chỉ cần biết sơ bộ: Postgres/Redis còn hoạt động, pool/kết nối, replica lag và outbox.
Chưa cần chạy phần sao lưu hay sự cố của Đức trong buổi này.

## 5. Sửa cấu hình rồi demo lại

Mở `infra/k8s/app/api.yaml`, đổi ví dụ minReplicas 2→3 và maxReplicas 6→4. Lưu rồi chạy:

```bash
bash infra/scripts/dang.sh apply
bash infra/scripts/dang.sh status
```

HPA phải hiện min 3, max 4. Khi cần giảm số pod, phải chờ cửa sổ giảm tải. apply cũng khởi động lại
API/worker/media để cấu hình môi trường và template Nginx được nạp lại. Sau đó chạy test và load.

| Muốn đổi | File | Lệnh |
| --- | --- | --- |
| Min/max số bản, ngưỡng CPU, CPU/RAM | `infra/k8s/app/api.yaml` | apply |
| Ngưỡng 503, giới hạn request | `infra/k8s/app/config.yaml` | apply |
| Cache khung lộ trình 60s | `src/modules/learn/learn.service.ts` | rebuild |
| Điều kiện từ chối quá tải | `src/infra/metrics/metrics.service.ts` | rebuild |

Khi sửa TypeScript, chạy `bash infra/scripts/dang.sh rebuild` rồi test/load.
rebuild không tự migrate CSDL. Bộ lệnh này dành cho thay đổi code/API/config như bảng trên.

Để về cấu hình cũ: sửa lại đúng các giá trị đã đổi và chạy apply. Không dùng git restore toàn repo
nếu còn thay đổi khác cần giữ. `stop` giữ dữ liệu; bộ lệnh không cung cấp reset/xóa lab.

## 6. Ba khái niệm để trình bày

**Pod và container:** container chạy một tiến trình/ứng dụng cô lập. Pod là nhóm nhỏ nhất Kubernetes
xếp lên node, có một hoặc vài container dùng chung mạng (IP/localhost), và có thể gắn cùng volume.
Filesystem riêng của từng container không tự thành một. Pod API hiện có một container; pod PostgreSQL
có postgres + exporter. Sáu bản API là sáu pod, không nhét sáu bản vào một pod.

**Idempotency-Key:** client giữ một mã cho một lượt nộp, retry phải gửi lại cùng mã và cùng nội dung.
Backend có unique index `(userId,idempotencyKey)` và INSERT ... ON CONFLICT DO NOTHING; nếu trùng thì
trả attemptId đã lưu, không tạo thêm outbox của lần nộp đó. Đổi key nghĩa là lượt nộp mới; không gửi key
thì không có bảo vệ chống trùng này. Đây là tính đúng dữ liệu; không làm máy chịu được tải vô hạn.
Code: `src/modules/mock-exams/mock-exams.service.ts`, migration `1792730000000-ScalingFoundations.ts`.

**0,25 và 0,125:** là giả định tần suất theo người trong bảng tính, không phải con số Kubernetes đo được.
Một request API mỗi 4s → 1/4 = 0,25 req/s; một tệp âm thanh mỗi 8s → 1/8 = 0,125 req/s.
Trong tình huống lớp học có 300 người, 270 đang xem video, còn 30 người thuộc nhóm không video:
API = 30×0,25=7,5; âm thanh = 30×0,125=3,75; HLS mỗi người một đoạn/6s =270/6=45 req/s.
Tổng 56,25 gồm cả ba loại, không phải riêng API. Đó là tốc độ trung bình của mô hình; lúc bắt đầu
đồng loạt hoặc trình phát tải trước nhiều đoạn, nhịp request thực tế có thể dồn hơn.
