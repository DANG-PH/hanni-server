# Khi thầy yêu cầu đọc/sửa code — Phạm Hải Đăng

**Không cần học thuộc cả repo.** Đầu tiên xác định thầy hỏi code xử lý (`src`), cách triển khai (`infra`) hay chạy tự động (`.github`).
Nhiều controller và script đã có chú thích đầu file; chưa phải mọi file/mọi dòng đều có giải thích.
[Mục lục từng file infra](BAN-DO-TEP.md), [GitHub Actions](../.github/README.md), [src](../src/README.md).

**Tìm nhanh trong terminal (không cần Docker đang chạy):**

```bash
cd /data/projects/HanNi/hanni-server
bash infra/scripts/dang.sh tim-code 503
bash infra/scripts/dang.sh tim-code hpa
bash infra/scripts/dang.sh tim-code cache
bash infra/scripts/dang.sh tim-code pgbouncer
```

Kết quả dạng `file:dòng: nội dung`. Mở file trong VS Code: Ctrl+P gõ đường dẫn → Ctrl+G gõ số dòng.
Không truyền chủ đề sẽ in các chủ đề có sẵn. Từ khóa khác như `PATH_CONTENT_TTL_MS` cũng tìm được.
File/hàm là mốc chính; số dòng trong PDF có thể lệch khi code có thêm chú thích.

**Bảng trả lời ngay khi thầy hỏi:**

| Thầy hỏi | Tìm bằng tim-code | Mở và chỉ gì? | Nói ngắn |
| --- | --- | --- | --- |
| Số bản API, HPA? | `hpa` | infra/k8s/app/api.yaml: minReplicas/maxReplicas/averageUtilization | “HPA thay đổi số pod theo CPU trung bình so với CPU request.” |
| CPU/RAM mỗi pod? | `hpa` | Cùng file: resources.requests/limits | “250m là CPU request; 1 lõi là limit. Ngưỡng 65% áp vào request.” |
| Code trả 503? | `503` | src/infra/metrics/metrics.service.ts: overloaded, shed; main.ts: app.use(...shed) | “Middleware từ chối GET sớm khi bản API quá tải; không phải lỗi riêng một controller.” |
| Đổi ngưỡng 503? | `503` | infra/k8s/app/config.yaml: SHED_POOL_WAITING/SHED_LOOP_LAG_MS | “Ngưỡng 8 request chờ hoặc 250ms event loop, theo từng bản.” |
| Cache giảm truy vấn ở đâu? | `cache` | src/modules/learn/learn.service.ts: PATH_CONTENT_TTL_MS, pathContent.get | “Khung nội dung chung cache 60s theo cấp; tiến độ vẫn lấy theo người.” |
| Prometheus lấy gì? | `metrics` | MetricsService.observe, metrics.controller.ts; infra/observability/prometheus.yaml | “API ghi histogram, Prometheus scrape số đo, Grafana truy vấn để vẽ.” |
| Biểu đồ này tính thế nào? | `grafana` | infra/observability/dashboards/*.json: title/targets.expr | “expr là PromQL, title là tên ô; nguồn đo được cấu hình trong prometheus.yaml.” |
| Vì sao 8 kết nối? | `pgbouncer` | k8s/data/pgbouncer.yaml, src/database/database.config.ts | “Pool ứng dụng nối PgBouncer; PgBouncer dùng lại kết nối thật tới Postgres. Ô Postgres đếm phía CSDL.” |
| Link học liệu, video/PDF? | `resources` | resources.controller.ts → resources.service.ts; k8s/app/media.yaml | “API kiểm quyền/cấp link, Nginx đọc tệp và phát trực tiếp.” |
| Worker khác API? | `worker` | src/app.module.ts: APP_ROLE, ScheduleModule; k8s/app/worker.yaml | “API không chạy lịch; worker có lịch/outbox, có cơ chế tránh làm trùng.” |
| Nộp trùng không tạo hai bài? | `idempotency` | mock-exams.service.ts: submit; migration ScalingFoundations | “Cùng user/key bị unique index chặn; trả attemptId đã lưu.” |
| Khỏe/sẵn sàng khác gì? | `health` | src/health/health.controller.ts: live/ready; api.yaml: probes | “live kiểm tiến trình; ready hỏi CSDL để quyết định nhận request.” |
| Swagger ở đâu? | `swagger` | src/main.ts, config/env.validation.ts, k8s/app/config.yaml | “Cờ SWAGGER_ENABLED cho phép lab bật docs mà giữ production.” |
| GitHub tự chạy ở đâu? | `github` | .github/workflows/*.yml: on/jobs/steps | “Push đúng nhánh kích hoạt workflow, runner chạy các script infra/ci.” |

**Đọc một API từ đầu đến cuối.** Ví dụ thầy chỉ `GET /api/learn/path?level=1`:

1. `/api` là prefix ở src/main.ts.
2. Mở src/modules/learn/learn.controller.ts: tìm `@Controller('learn')`, `@Get('path')`.
3. Nhìn handler gọi service nào, F12 vào hàm đó: LearnService.path.
4. Chỉ `pathContent.get` cho nội dung chung; chỉ truy vấn `wordProgress` cho tiến độ riêng.
5. Nếu hỏi bảng/cột, F12 vào entity trong src/database/entities.

Lưu ý: 503 của shedding xuất hiện ở middleware trước controller. 503 readiness lại do HealthController.ready khi CSDL không trả lời.

**Đọc cú pháp đủ dùng:** `@Get/@Post` khai route; `@Param/@Body` lấy dữ liệu; `@CurrentUser` lấy người dùng;
`if/return` là điều kiện/kết quả; `await` đợi tác vụ; `repository.find/queryBuilder` truy vấn CSDL;
`@Cron/@Interval` là lịch của NestJS. HPA/Deployment/Service là Kubernetes, không phải class trong src.

**Bài sửa A — tối đa bốn bản API.**

Mở infra/k8s/app/api.yaml; đổi maxReplicas 6→4, giữ minReplicas≤maxReplicas. Lưu rồi chạy:

```bash
bash infra/scripts/dang.sh apply
bash infra/scripts/dang.sh status
```

Chỉ cột MAXPODS 4. Chờ cửa sổ giảm tải nếu số pod chưa giảm ngay. Chạy load và nhìn Grafana để kiểm hành vi.

**Bài sửa B — ngưỡng quá tải.**

Mở infra/k8s/app/config.yaml; ví dụ SHED_POOL_WAITING "8"→"6". apply rồi test, sau đó load:

```bash
bash infra/scripts/dang.sh apply
bash infra/scripts/dang.sh test
bash infra/scripts/dang.sh load 80 60
```

Ngưỡng pool thấp hơn chỉ tác động khi có hàng chờ pool. Nếu nghẽn do CPU thì tín hiệu event loop mới quan trọng;
không hứa chắc có 503 ở cùng một mức tải trên mọi máy. Nhìn đồng thời p95, lỗi, hàng chờ, CPU.

**Bài sửa C — cache 60s thành 30s.**

Mở src/modules/learn/learn.service.ts; đổi PATH_CONTENT_TTL_MS từ 60_000→30_000. Đơn vị là mili giây.

```bash
bash infra/scripts/dang.sh rebuild
bash infra/scripts/dang.sh test
bash infra/scripts/dang.sh load 40 60
```

Nói: “Cache hết hạn sớm hơn, dữ liệu nội dung mới được thấy nhanh hơn, đổi lại có thể phải đọc CSDL thường hơn.”
Không kết luận “nhanh gấp đôi” hay dự đoán số p95 khi chưa đo. Tính đúng của TTL/gộp tải có test ở src/common/ttl-memo.spec.ts.

**Bài sửa D — yêu cầu thầy thay logic 503.**

Mở src/infra/metrics/metrics.service.ts: `overloaded()` tạo điều kiện; `shed` chọn request GET và trả response.
Thay đúng điều kiện/thông báo được yêu cầu; không xóa nhầm nhánh health/metrics. Sau khi sửa:

```bash
npx jest src/infra/metrics/metrics.service.spec.ts --runInBand
bash infra/scripts/dang.sh rebuild
bash infra/scripts/dang.sh test
```

Sửa ngưỡng cấu hình thì dùng bài B, không cần đổi TypeScript. Retry-After 2 chỉ hướng dẫn phía khách, không tự retry.

**Quy tắc áp dụng:** YAML → apply; TypeScript → rebuild; script shell/Python → lưu rồi gọi lại;
workflow → commit/push đúng nhánh; sửa database migration cần quy trình riêng, rebuild không tự migrate.
apply có restart ứng dụng, nên chờ xong mới đo. Chạy script phải đứng ở hanni-server như ví dụ.

**Trước khi sửa và khi sửa sai:**

```bash
git status
git diff -- infra/k8s/app/api.yaml
git diff -- src/modules/learn/learn.service.ts
```

Ghi lại giá trị gốc, sửa một thứ mỗi lần, đọc lỗi từ trên xuống. Khi cần hoàn tác buổi tập, đổi lại giá trị gốc
và apply/rebuild tương ứng. `git restore file` bỏ mọi thay đổi chưa commit trong file đó, nên chỉ dùng khi chắc
không còn sửa khác cần giữ. Không cần push sau mỗi lần đổi minh họa; local đã áp dụng được.

**Câu mở đầu lúc đọc code:** “Em sẽ đi từ URL vào controller, tới service xử lý, rồi chỉ cấu hình hoặc truy vấn liên quan.
Sau khi sửa em áp dụng đúng loại thay đổi và kiểm tra lại bằng test cùng số đo.”
