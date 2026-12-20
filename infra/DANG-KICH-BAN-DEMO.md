# Kịch bản mang đi thi — Phạm Hải Đăng (SV1)

Phần chính khoảng **5–7 phút**; dựng lab trước khi tới lượt. Các nhánh hỏi thêm bên dưới chỉ làm khi thầy yêu cầu.
Mọi lệnh chạy từ `hanni-server`. Mở hai terminal A/B ở cùng thư mục và VS Code; Ctrl+P mở file, Ctrl+G tới dòng.

**0. Chuẩn bị trước khi vào thi.** Terminal A, chạy từng dòng, đợi start báo sẵn sàng:

```bash
cd /data/projects/HanNi/hanni-server
bash infra/scripts/dang.sh start
bash infra/scripts/dang.sh giao-dien
bash infra/scripts/dang.sh tai-khoan
bash infra/scripts/dang.sh open
```

Đăng nhập Grafana bằng **admin**, web bằng **loadtest-0001@example.test**; mật khẩu lấy từ tai-khoan.
Grafana chọn **Last 15 minutes / refresh 10s**. Web: http://hanni.localhost:3000/hoc-lieu;
Swagger: http://api.hanni.localhost:18080/api/docs. Lần đầu giao-dien cài thư viện nên chuẩn bị trước.

**1. Giới thiệu phần việc và kiến trúc — 30 giây.**

Mở hình `/data/projects/HanNi/tai-lieu-RIPT1304/ho-so-nop/so-do-va-bang/kien-truc-dich.png`.
Nói: “Em phụ trách kiến trúc, tính tài nguyên, lab, API và giám sát. Hệ thống có tầng biên, ứng dụng và dữ liệu.
API kiểm quyền/cấp link, Nginx phát học liệu trực tiếp. Tiến độ giữ ở PostgreSQL; API có thể chạy nhiều bản.”

**2. Chứng minh lab đang chạy — 30 giây.** Terminal A:

```bash
bash infra/scripts/dang.sh test
bash infra/scripts/dang.sh status
```

Nhìn **ĐẠT**, hai node **Ready**, pod API **1/1**, cột **RESTARTS**, HPA min/max.
Mở `infra/k8s/app/api.yaml`, tìm `minReplicas`, `maxReplicas`.
Nói: “Lab có hai node trong Docker trên cùng một máy, dùng dữ liệu giả. API mặc định từ 2 tới 6 pod;
mỗi pod API hiện có một container. Đây chưa phải phép thử chịu lỗi hai máy vật lý.”

**3. Phát tải — cho chạy trong khi đọc code ở bước 4.** Terminal B:

```bash
cd /data/projects/HanNi/hanni-server
bash infra/scripts/dang.sh load 40 60
```

Mở **Hanni: Mở rộng**: http://grafana.hanni.localhost:18080/d/hanni-scaling.
Nhìn **CPU từng bản API**, **Số bản API theo thời gian**, **Request chờ kết nối CSDL**.
Nói: “Em tăng tới 40 HTTP request mỗi giây, giữ đỉnh 60 giây. Năm đoạn tăng tải, mỗi đoạn 30 giây,
cộng giữ đỉnh nên tổng 3 phút 30 giây. Đây là tải tăng dần, chưa có warm-up riêng bị loại khỏi số đo.”

**4. Chỉ cấu hình và code trong lúc tải chạy — 1–2 phút.** Terminal A:

```bash
bash infra/scripts/dang.sh tim-code hpa
bash infra/scripts/dang.sh tim-code cache
bash infra/scripts/dang.sh tim-code 503
```

Kết quả có `file:dòng:nội dung`; mở đúng file trong VS Code:

| Mở file, tìm | Nhìn / nói với thầy |
| --- | --- |
| `infra/k8s/app/api.yaml`: `averageUtilization`, `requests.cpu` | “HPA tăng theo CPU, không đếm request/s. 65% của request 250m là 162,5m CPU trung bình mỗi pod.” |
| `src/modules/learn/learn.service.ts`: `PATH_CONTENT_TTL_MS`, `pathContent.get` | “Cache khung nội dung chung 60 giây để giảm truy vấn lặp; tiến độ cá nhân lấy riêng.” |
| `src/infra/metrics/metrics.service.ts`: `overloaded`, `shed` | “Load shedding trả 503 sớm cho GET khi quá tải, tránh hàng chờ kéo dài.” |
| `infra/k8s/app/config.yaml`: `SHED_POOL_WAITING`, `SHED_LOOP_LAG_MS` | “Ngưỡng mỗi bản là 8 request chờ pool hoặc event loop trễ 250ms. Retry-After 2 hướng dẫn thử lại; trình duyệt không tự retry chỉ vì header.” |

**5. Đọc kết quả đang chạy và kết phần chính — 1 phút.** Terminal A:

```bash
bash infra/scripts/dang.sh read
```

Nhìn **Hanni: SLO và tín hiệu vàng**: http://grafana.hanni.localhost:18080/d/hanni-slo.
Chỉ **Lưu lượng → Đọc p95 → Tỉ lệ lỗi → Lưu lượng theo mã trả về**; quay bảng Mở rộng chỉ số bản/CPU.
Nói theo số thật: “Hiện khoảng … req/s, … bản API, HPA muốn … bản; p95 đọc … ms, lỗi …%.
Mục tiêu p95 đọc dưới 300ms và lỗi dưới 0,5%. Em xem đồng thời độ trễ và lỗi vì 503 trả nhanh có thể làm p95 thấp.”
Chỉ nói đã tăng bản nếu biểu đồ thể hiện; nếu chưa tăng, đọc CPU/trần HPA để giải thích theo dữ liệu.
read dùng cửa sổ 1 phút, dashboard SLO dùng 5 phút; No data khác 0. Ghi p95 có thể trống vì lượt này chỉ đọc.
Kết: “Số đo trước/sau đã lưu trong báo cáo là 157→190 req/s còn đạt, tăng khoảng 21%.
Ba cải tiến là cache, từ chối quá tải và chỉnh probe; lượt demo này minh họa hành vi, số có thể khác lần đo chính thức.”

**Nếu thầy yêu cầu sửa — chỉ chọn đúng nhánh được hỏi.** Đợi lượt tải trước kết thúc rồi mới áp dụng:

| Yêu cầu | Mở/sửa | Lệnh chạy sau khi lưu | Nhìn / nói |
| --- | --- | --- | --- |
| Đổi số bản | `infra/k8s/app/api.yaml`: min 2→3, max 6→4 | `bash infra/scripts/dang.sh apply`, rồi `bash infra/scripts/dang.sh status` | HPA MINPODS 3/MAXPODS 4. “Số thực tế do HPA điều chỉnh; giảm tải có cửa sổ chờ 300s.” |
| Đổi cache | `src/modules/learn/learn.service.ts`: `60_000`→`30_000` | `bash infra/scripts/dang.sh rebuild`, rồi `bash infra/scripts/dang.sh test` | “Hết hạn sớm hơn, nội dung mới được thấy sớm hơn; đổi lại có thể đọc CSDL thường hơn.” |

Đổi lại giá trị gốc sau minh họa và apply/rebuild tương ứng. Sửa YAML dùng apply, sửa TypeScript dùng rebuild.
Nếu hỏi probe: `tim-code health` → `src/health/health.controller.ts` và `infra/k8s/app/api.yaml`;
nói “ready thử CSDL để quyết định nhận tải; live kiểm tiến trình; chờ đủ lâu để tránh restart nhầm khi bận”.

**Nếu thầy hỏi pod nào lỗi.** Chạy status, chép tên thật từ cột NAME, thay TÊN_POD dưới đây (không gõ nguyên chữ):

```bash
bash infra/scripts/dang.sh pod TEN_POD
bash infra/scripts/dang.sh logs TEN_POD
bash infra/scripts/dang.sh logs-truoc TEN_POD
bash infra/scripts/dang.sh events TEN_POD
```

Nhìn **State/Last State/Reason/Events** và tên ReplicaSet; RESTARTS tăng thì xem logs-truoc.
Nói: “ReplicaSet giữ đủ pod; kubelet restart container khi crash. Em truy tên pod, nguyên nhân và log.
Events là sự kiện Kubernetes, logs là thông báo ứng dụng. Pod đã xóa thì cần Events/Loki còn lưu.”
Không có tên vẫn chạy được để xem các pod API; events không tên xem namespace hanni. Chưa restart thì chưa có log trước.

**Nếu thầy muốn thấy quá tải/503.** Sau lượt trước, chạy `bash infra/scripts/dang.sh load 200 120`.
Nhìn SLO **p95/lỗi/mã 503**, Mở rộng **CPU/chạm trần HPA/pool waiting/event loop**; đối chiếu read.
Nói: “503 là từ chối có kiểm soát; lỗi/độ trễ có thể vượt mục tiêu trước khi xuất hiện 503.” Không hứa máy nào cũng ra 503.
Lượt này kéo dài 4p30s, chỉ chạy khi có thời gian; watch là tùy chọn vì Grafana đã có biểu đồ HPA.

**Nếu hỏi tính tài nguyên.** Mở `/data/projects/HanNi/tai-lieu-RIPT1304/ho-so-nop/so-do-va-bang/bang-tai-nguyen-ip-quyen.xlsx`,
tab **Tính tài nguyên**. Chỉ B6 (1.000 tài khoản), B15/B17 (tần suất), C57 (băng thông), C58:C62 (request).
Nói: “Giả định 300 người cùng lúc, 270 người xem video; 2,528Mbps/người, cộng phần không video và dự phòng 30%
ra khoảng 888Mbps. 56,25 req/s là tổng: API 7,5 + âm thanh 3,75 + đoạn video 45; không phải riêng API.”

**Hết buổi:** `bash infra/scripts/dang.sh stop` dừng web/lab, giữ dữ liệu. Quên lệnh: `bash infra/scripts/dang.sh help`.
Đọc/sửa sâu hơn: [bảng tra theo câu hỏi](DANG-DOC-VA-SUA-CODE.md). tim-code chỉ tìm vị trí, không tự sửa hay giải thích.
