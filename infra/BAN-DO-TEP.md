# Mục lục từng file infra

Mỗi đường dẫn dưới tính từ `infra/`. Đây là bảng giải thích từng file được quản lý trong repo và bộ script SV1,
không phải giải thích từng dòng. Các file code/cấu hình trọng tâm cũng đã có comment ngay trong file.
File tự sinh như token, kết quả tải, media/out và cache web không đưa lên GitHub.

**Điều phối và tài liệu**

| File | Tác dụng |
| --- | --- |
| `README.md` | Điểm vào: dựng lab và các lệnh chung |
| `DANG-THUC-HANH.md` | Thực hành từng bước, tài khoản, web, Grafana |
| `DANG-KICH-BAN-DEMO.md` | Thứ tự thao tác và câu nói lúc bảo vệ |
| `DANG-DOC-VA-SUA-CODE.md` | Thầy hỏi gì, tìm/sửa code ở đâu, áp dụng và kiểm tra thế nào |
| `BAN-DO-TEP.md` | Mục lục này |
| `Makefile` | Gom các bước thành make up/images/deploy/seed/observability/stop |
| `compose.yaml` | Hai node k3s trong Docker, IP/giới hạn RAM/cổng 18080 và volume |

**Kubernetes — Đăng ưu tiên đọc nhóm này**

| File | Tác dụng |
| --- | --- |
| `k8s/kustomization.yaml` | Danh sách cấu hình được nạp khi make deploy; ghép ConfigMap từ file |
| `k8s/namespace.yaml` | Namespace hanni để nhóm tài nguyên lab |
| `k8s/app/api.yaml` | Deployment API, Service, HPA, probes, CPU/RAM, PDB |
| `k8s/app/config.yaml` | Biến môi trường dùng chung, ngưỡng 503, pool, cookie, Swagger |
| `k8s/app/ingress.yaml` | Traefik định tuyến tên miền API/media tới Service; chặn metrics từ ngoài |
| `k8s/app/worker.yaml` | Hai worker chạy lịch và outbox, APP_ROLE=worker |
| `k8s/app/jobs.yaml` | Ba Job: migrate bảng, seed nội dung, tạo người dùng giả |
| `k8s/app/media.yaml` | Nginx: kiểm link, alias tới kho tệp, Deployment và Service học liệu |
| `k8s/media-manifest.json` | Danh mục video/PDF/MP3, đường dẫn và requiresLogin |
| `k8s/data/postgres.yaml` | PostgreSQL chính, PVC, WAL, exporter, giới hạn kết nối |
| `k8s/data/postgres-replica.yaml` | PostgreSQL bản sao, exporter và PgBouncer đọc |
| `k8s/data/pgbouncer.yaml` | PgBouncer ghi: transaction pooling, pool 20, tối đa client 500 |
| `k8s/data/redis.yaml` | Redis và exporter, dùng chung bộ đếm/khóa giữa các bản ứng dụng |
| `k8s/policy/network-policy.yaml` | Chặn kết nối mặc định, chỉ mở các đường cần thiết |
| `k8s/backup/cronjob.yaml` | Lịch sao lưu lab, cấu hình lưu giữ và volume sao lưu |
| `k8s/backup/backup.sh` | Việc Job sao lưu thực hiện: CSDL, học liệu, kiểm tra và giữ bản |

**Giám sát — từ nguồn đo tới biểu đồ**

| File | Tác dụng |
| --- | --- |
| `observability/namespace.yaml` | Namespace observability |
| `observability/kustomization.yaml` | Gom cấu hình giám sát, dashboards và luật |
| `observability/prometheus.yaml` | Scrape mỗi 15s: API/exporter, cAdvisor, blackbox, kube-state-metrics; lưu chuỗi số đo |
| `observability/grafana.yaml` | Grafana, mật khẩu từ Secret, kết nối Prometheus/Loki/Jaeger và nạp dashboard |
| `observability/dashboards/scaling.json` | Dashboard Mở rộng: HPA, CPU/RAM, pool waiting, event loop |
| `observability/dashboards/slo.json` | Dashboard SLO: p95, request/s, lỗi, mã HTTP, log |
| `observability/dashboards/du-lieu.json` | Dashboard dữ liệu: Postgres/Redis, bản sao, outbox, sao lưu |
| `observability/rules/hanni-slo.yml` | Công thức ghi sẵn và điều kiện/thời gian chờ cảnh báo |
| `observability/alertmanager.yaml` | Nhận, nhóm và quản lý cảnh báo từ Prometheus |
| `observability/blackbox.yaml` | Probe gọi API qua ingress để kiểm tra đường vào |
| `observability/kube-state-metrics.yaml` | Xuất trạng thái pod, số bản HPA, lịch sao lưu |
| `observability/loki.yaml` | Lưu và truy vấn log |
| `observability/alloy.yaml` | Thu log pod và gửi tới Loki |
| `observability/jaeger.yaml` | Nhận và xem trace của request |
| `observability/ingress.yaml` | Đưa Grafana/Prometheus/Alertmanager/Jaeger ra các tên miền .localhost |
| `otel/package.json` | Thư viện OpenTelemetry được cài vào image |
| `otel/tracing.js` | Gắn tracing HTTP/CSDL/Redis và gửi trace sang Jaeger |

**Kịch bản phát tải**

| File | Tác dụng |
| --- | --- |
| `k6/lib.js` | HTTP helper, phiên giả, địa chỉ API, ngưỡng SLO chung |
| `k6/dang-api.js` | Demo SV1: một lượt một GET, tăng tải năm đoạn 30s rồi giữ đỉnh |
| `k6/tang-dan.js` | Kịch bản cũ tìm tải cao: mỗi lượt hai GET, STEP/HOLD tùy chọn |
| `k6/kb1-tu-hoc.js` | Mô hình tự học: một lượt có năm GET; RATE là lượt/giây |
| `k6/kb1-dong.js` | Mô hình đóng, VU chờ lượt trước xong rồi làm tiếp để đối chiếu |
| `k6/kb2-video.js` | Tải các đoạn HLS từ Nginx, đo lưu lượng video |
| `k6/kb3-thi-thu.js` | Mở đề/nộp bài đồng loạt, gửi lại cùng idempotency key |
| `k6/dang-nhap.js` | Đăng nhập đồng loạt |
| `k6/ghi-lien-tuc.js` | Ghi và ghi nhận lượt được xác nhận để đối chiếu khi failover |
| `k6/thu-tai-nguyen.sh` | Lấy CPU/RAM từng pod và số bản API mỗi 5s vào CSV |

**Các lệnh tiện ích và kiểm thử**

| File | Tác dụng |
| --- | --- |
| `scripts/dang.sh` | Lệnh SV1: start/test/load/read, web/tài khoản, tim-code, status/pod/logs/logs-truoc/events, apply/rebuild/stop; help có toàn bộ cú pháp |
| `scripts/dang-helper.py` | Kiểm tra API, làm mới/lưu token, truy vấn số đo và tìm code |
| `scripts/dang-web.py` | Khởi chạy và dừng đúng session web demo theo PID/starttime |
| `scripts/kubectl` | Chạy kubectl trong node lab, không dùng kubeconfig cụm khác |
| `scripts/secrets.sh` | Sinh Secret lab nếu chưa có; giữ mật khẩu khi chạy lại |
| `scripts/k6.sh` | Chạy k6 bằng Docker, mount kịch bản/token và ghi JSON tổng kết |
| `scripts/cho-du-node.sh` | Chờ hai node Ready trước khi nạp image |
| `scripts/cho-du-ban.sh` | Chờ đủ số bản API sẵn sàng trước phép đo cố định |
| `scripts/chay-kt2.sh` | Làm nóng rồi đo nhiều mức/lần; cố định bản API, ghi điều kiện và swap |
| `scripts/chon-muc.py` | Dùng kết quả thăm dò để chọn ba mức KT2 |
| `scripts/xuat-chi-so.py` | Xuất chuỗi số đo Prometheus theo thời gian vào CSV |
| `scripts/kt1.sh` | Tải các tệp học liệu và đối chiếu mã băm với bản gốc |
| `scripts/kiem-quyen.sh` | Kiểm tra quyền truy cập API và các đường mạng cho phép/chặn |
| `scripts/kt3-dung-dich-vu.sh` | Dừng/bật API, đo gián đoạn/cảnh báo, kiểm tra lại học liệu |
| `scripts/kt3-mat-du-lieu.sh` | Ca cố ý mất CSDL/tệp trong lab rồi khôi phục, tính RPO/RTO |
| `scripts/do-gian-doan.sh` | Dò dịch vụ theo giây và ghi các khoảng không trả lời |
| `scripts/chaos.sh` | Cố ý dừng thành phần lab: api/redis/db/node |
| `scripts/restore.sh` | Khôi phục bản sao lưu vào CSDL kiểm tra và đối chiếu |
| `scripts/chep-sao-luu.sh` | Chép sao lưu ra ngoài cụm lab |
| `scripts/loi-sao-luu.sh` | Mô phỏng lỗi đường sao lưu để kiểm cách phát hiện |
| `scripts/so-sanh-sao-luu.sh` | Đo/so sánh hai cách sao lưu và phục hồi |
| `scripts/pitr.sh` | Diễn tập khôi phục về thời điểm từ bản sao vật lý và WAL |
| `scripts/failover.sh` | Đưa replica lên làm leader rồi đổi đường PgBouncer; thay đổi trạng thái lab |
| `scripts/doi-chieu-ghi.sh` | Đối chiếu lượt đã xác nhận với dữ liệu trên leader mới |
| `scripts/do-phan-manh.sh` | Tạo dữ liệu giả, đo truy vấn trước/sau partition |
| `scripts/so-sanh-video.cjs` | Dùng trình duyệt đo HLS so với MP4 |
| `scripts/quay-demo.cjs` | Tự động thao tác trình duyệt và quay demo |

**Điều phối trên GitHub Actions**

| File | Tác dụng |
| --- | --- |
| `ci/chung.sh` | Hàm chung: ghi điều kiện, mã thoát, cố định HPA, xuất số đo, dựng web |
| `ci/kt2.sh` | Thăm dò, đo KT2 trước/sau và tăng tải |
| `ci/kt3.sh` | Chạy KT1/KT3/quyền/sao lưu/sự cố và tổng hợp |
| `ci/phu.sh` | Đăng nhập, thi thử, HPA, replica, video và các phép đo phụ |
| `ci/quay-demo.sh` | Dựng web, quay/ghép video và lấy ảnh minh chứng |

**Học liệu và dữ liệu thử**

| File | Tác dụng |
| --- | --- |
| `media/make-sample.sh` | Tạo video HLS, MP3, chép PDF, sinh manifest và mã băm |
| `media/nguon/bang-phien-am.pdf` | PDF nguồn được chép vào kho phục vụ |
| `media/nguon/slide-1.png` | Slide nguồn đầu bài giảng mẫu |
| `media/nguon/slide-2.png` | Slide nguồn thanh điệu thứ nhất |
| `media/nguon/slide-3.png` | Slide nguồn thanh điệu thứ hai |
| `media/nguon/slide-4.png` | Slide nguồn thanh điệu thứ ba |
| `media/nguon/slide-5.png` | Slide nguồn thanh điệu thứ tư |
| `media/nguon/slide-6.png` | Slide nguồn tổng kết |
| `sql/sinh-review-log.sql` | Sinh nhật ký ôn tập giả để đo truy vấn |
| `sql/chia-review-log.sql` | Chia bảng nhật ký theo tháng cho ca thử |

File tự sinh: `media/out/` là kho tệp phục vụ; `k6/tokens.json` là phiên giả;
`k6/ket-qua/` là kết quả; `../.cache/dang-giao-dien/` là bản frontend, log và PID của web demo.
Không sửa tay dữ liệu đo gốc để tạo kết quả mong muốn.

`.github` có [mục lục riêng](../.github/README.md). `src` có [bản đồ route và kiểu file](../src/README.md).
