# src: tìm code theo câu hỏi của thầy

`src` là code TypeScript chạy bên trong API/worker. File YAML ở `infra/` quyết định chạy code đó thế nào.
`src/infra/` là code tích hợp metrics/Redis, khác thư mục `infra/` ở gốc repo.

**Bắt đầu từ hai file:** [main.ts](main.ts) khởi động HTTP, middleware, cookie, CORS, Swagger;
[app.module.ts](app.module.ts) ghép module, guard, Redis và bật/tắt scheduler theo APP_ROLE.
app.module.ts đã có khối **MỤC LỤC SERVER** liệt kê các nhóm URL và nơi xử lý.

| Kiểu file | Đọc để biết gì? | Ví dụ |
| --- | --- | --- |
| `*.controller.ts` | URL, GET/POST, tham số đầu vào, hàm được gọi | [resources.controller.ts](modules/resources/resources.controller.ts) |
| `*.service.ts` | Logic xử lý, truy vấn CSDL, cache | [learn.service.ts](modules/learn/learn.service.ts) |
| `*.module.ts` | Nhóm controller/service/entity nào được kết nối | [resources.module.ts](modules/resources/resources.module.ts) |
| `dto/*.ts` | Hình dạng và kiểm tra dữ liệu gửi lên | [submit-mock-exam.dto.ts](modules/mock-exams/dto/submit-mock-exam.dto.ts) |
| `database/entities/*.entity.ts` | Bảng/cột và quan hệ của TypeORM | [mock-exam-attempt.entity.ts](database/entities/mock-exam-attempt.entity.ts) |
| `database/migrations/*.ts` | Thay đổi cấu trúc CSDL | [ScalingFoundations](database/migrations/1792730000000-ScalingFoundations.ts) |
| `database/seed/*.ts` | Tạo nội dung mẫu ban đầu | [seed/index.ts](database/seed/index.ts) |
| `*.spec.ts` | Kiểm thử tự động, ví dụ đầu vào và kết quả mong đợi | [metrics.service.spec.ts](infra/metrics/metrics.service.spec.ts) |
| `common/guards/`, decorators | Quyền truy cập, giới hạn request, lấy người dùng | [user-throttler.guard.ts](common/guards/user-throttler.guard.ts) |
| `*.listener.ts`, `events/` | Việc được gọi qua sự kiện nội bộ | [events.ts](events/events.ts) |

**Cách tìm từ URL:** bỏ tiền tố `/api` (được đặt ở main.ts). Tìm `@Controller('nhóm')`, rồi tìm `@Get/@Post('đường-con')`.
Đọc hàm controller gọi `this.tenService.tenHam(...)`, F12/Ctrl+click để tới service. Đừng đoán rằng tên URL luôn trùng thư mục.

Ví dụ `GET /api/learn/path?level=1`:

```text
main.ts đặt /api
→ modules/learn/learn.controller.ts: @Controller('learn'), @Get('path')
→ LearnService.path()
→ pathContent.get(lvl, () => loadPathContent(lvl))
→ nội dung chung lấy từ cache, hết hạn thì truy vấn lại
→ tiến độ người học được truy vấn riêng
```

**Các file trọng tâm SV1:**

| Thầy hỏi | File/hàm tìm | Giải thích |
| --- | --- | --- |
| Sao trả 503? | [MetricsService](infra/metrics/metrics.service.ts): overloaded, shed | Pool waiting hoặc event loop trễ → từ chối GET trước controller |
| Sao read có số? | MetricsService.observe, [metrics.controller.ts](infra/metrics/metrics.controller.ts) | Request được ghi vào histogram; Prometheus lấy /api/metrics |
| Cache 60 giây đâu? | [LearnService](modules/learn/learn.service.ts): PATH_CONTENT_TTL_MS, path | Cache khung nội dung theo cấp, không dùng chung tiến độ cá nhân |
| Cache làm việc thế nào? | [ttl-memo.ts](common/ttl-memo.ts): get | TTL và gộp các lần tải trùng đang thực hiện |
| API học liệu đâu? | [resources.controller.ts](modules/resources/resources.controller.ts), [resources.service.ts](modules/resources/resources.service.ts) | Danh sách và link có hạn; tệp được Nginx phục vụ |
| Giới hạn kết nối đâu? | [database.config.ts](database/database.config.ts): extra.max | DB_POOL_MAX là pool mỗi tiến trình, không phải pool phía Postgres của PgBouncer |
| Đọc bản sao đâu? | [replica.util.ts](database/replica.util.ts): onReplica; [leaderboard.service.ts](modules/leaderboard/leaderboard.service.ts) | Mặc định về bản chính, chỉ luồng chấp nhận dữ liệu trễ mới chọn replica |
| Tại sao cùng IP không chặn cả lớp? | [user-throttler.guard.ts](common/guards/user-throttler.guard.ts), [redis-throttler.storage.ts](infra/redis/redis-throttler.storage.ts) | Nhận diện người dùng, đếm dùng chung qua Redis |
| API/worker khác nhau đâu? | app.module.ts: APP_ROLE, ScheduleModule | api tắt scheduler, worker chạy lịch; hạ tầng có Deployment riêng |
| Chống cron trùng? | [cron-lease.service.ts](infra/redis/cron-lease.service.ts): take | Các bản worker tranh quyền làm một chu kỳ |
| Chống nộp bài trùng? | [mock-exams.service.ts](modules/mock-exams/mock-exams.service.ts): submit; ScalingFoundations | Unique userId+idempotencyKey và insert bỏ qua xung đột |
| Outbox đâu? | [exam-outbox.relay.ts](modules/mock-exams/exam-outbox.relay.ts): drainBatch | Worker lấy các dòng chưa xử lý, dùng SKIP LOCKED |
| Readiness/liveness khác gì? | [health.controller.ts](health/health.controller.ts): ready/live | ready thử CSDL; live chỉ kiểm tiến trình còn trả lời |
| Swagger bật ở đâu? | main.ts, [env.validation.ts](config/env.validation.ts): SWAGGER_ENABLED | Lab bật docs bằng cờ riêng, API vẫn NODE_ENV=production |

Các module nghiệp vụ còn lại, Đăng chỉ cần tra khi thầy chỉ đúng URL:

| URL | Thư mục trong modules/ |
| --- | --- |
| /auth | auth |
| /users | users |
| /words, /dictionary, /levels | vocabulary |
| /learn | learn |
| /study | srs |
| /streak, /achievements, /quiz | gamification |
| /mock-exams | mock-exams |
| /grammar, /pinyin, /practice, /videos | grammar, pinyin, practice, videos |
| /leaderboard, /quests, /minigame | leaderboard, quests, minigame |
| /progress, /insights, /onboarding | progress, insights, onboarding |
| /classrooms, /partners | classrooms, partners |
| /assistant, /roleplay, /ai, /scan | assistant, roleplay, ai-tools, scan |
| /payments, /premium | payments, premium |
| /push, /notifications, /mail, /referrals | push, notifications, mail, referrals |
| /resources | resources |
| /health, /metrics | health/ ở gốc src; infra/metrics/ ở trong src |

**Phím VS Code:** Ctrl+P tìm file → Ctrl+F tìm tên hàm trong file → Ctrl+Shift+F tìm cả repo →
F12/Ctrl+click tới định nghĩa → Alt+Left quay lại. Mở repo hanni-server trước để kết quả không lẫn các repo khác.

Xem [các bài sửa trực tiếp và lệnh kiểm tra](../infra/DANG-DOC-VA-SUA-CODE.md).
