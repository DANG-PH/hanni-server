# Kịch bản demo Phạm Hải Đăng — SV1 (khoảng 5–7 phút)

Thầy hỏi đọc/sửa code: [bảng tra theo câu hỏi](DANG-DOC-VA-SUA-CODE.md).
Ví dụ `bash infra/scripts/dang.sh tim-code 503` in đúng file/dòng để mở.
Thầy hỏi truy pod lỗi: dùng status → pod TÊN_POD → logs TÊN_POD → logs-truoc TÊN_POD → events TÊN_POD
(mỗi lệnh có tiền tố `bash infra/scripts/dang.sh`; thay TÊN_POD bằng tên thật).

**Chuẩn bị trước khi vào thi.** Mở terminal, chạy từng dòng rồi chờ start báo sẵn sàng:

```bash
cd /home/haidang/projects/HanNi/hanni-server
bash infra/scripts/dang.sh start
bash infra/scripts/dang.sh password
bash infra/scripts/dang.sh open
```

Đăng nhập Grafana: username **admin**, password lấy từ lệnh password. Chọn **Last 15 minutes**, refresh **10s**.
Mở sẵn VS Code ở thư mục hanni-server và một terminal thứ hai cũng ở thư mục này.

Nếu cần trình bày thêm web và thử API trên Swagger, chạy `bash infra/scripts/dang.sh giao-dien`;
xem tài khoản bằng `bash infra/scripts/dang.sh tai-khoan`. Web: http://hanni.localhost:3000/hoc-lieu;
Swagger: http://api.hanni.localhost:18080/api/docs. Lần đầu chuẩn bị trước khi vào thi vì cần cài thư viện.

**1. Giới thiệu kiến trúc (30 giây).** Mở hình:

`/home/haidang/projects/HanNi/tai-lieu-RIPT1304/ho-so-nop/so-do-va-bang/kien-truc-dich.png`

Nói: “Em phụ trách kiến trúc, tính tài nguyên, lab, API và giám sát. Hệ thống chia ba tầng: biên, ứng dụng,
dữ liệu. API và worker tách vai trò. API kiểm quyền và cấp link; trình duyệt tải học liệu trực tiếp từ Nginx.
Tiến độ nằm ở PostgreSQL, nên có thể thêm bản API.”

**2. Cho thấy hệ thống thực sự hoạt động (30 giây).** Chạy:

```bash
bash infra/scripts/dang.sh test
bash infra/scripts/dang.sh status
```

Nhìn: các dòng **ĐẠT**; hai node **Ready**; pod API **READY 1/1**; HPA có min/max.

Nói: “Đây là lab k3s hai node trong Docker, dùng dữ liệu giả. Hai node cùng một máy vật lý nên chưa chứng minh
chịu lỗi phần cứng thật. HPA được cấu hình từ 2 tới 6 bản API.”

**3. Bắt đầu tải và mở Grafana (để tải chạy trong khi làm bước 4).** Terminal thứ hai:

```bash
bash infra/scripts/dang.sh load 40 60
```

Nhìn **Hanni: Mở rộng**:
http://grafana.hanni.localhost:18080/d/hanni-scaling

Nói: “Kịch bản tăng dần tới 40 HTTP request mỗi giây, giữ đỉnh 60 giây. Mỗi lượt phát một GET đọc lộ trình
hoặc tra từ. Em quan sát CPU, số bản API, hàng chờ CSDL và độ trễ.”

**4. Giải thích cấu hình và cải tiến trong lúc tải chạy (1–2 phút).** Trong VS Code, Ctrl+P để tìm file,
Ctrl+G để tới dòng:

| Mở file | Nhìn chỗ nào | Nói với thầy |
| --- | --- | --- |
| `infra/k8s/app/api.yaml`, dòng 142 | minReplicas 2, maxReplicas 6; dòng 150 target 65 | “HPA tự điều chỉnh số bản theo CPU. 65% tính theo CPU request 250m, tức khoảng 162,5m mỗi pod trung bình.” |
| `src/modules/learn/learn.service.ts`, dòng 18 | `PATH_CONTENT_TTL_MS = 60_000` | “Cache khung nội dung chung 60 giây để giảm đọc lặp CSDL; tiến độ riêng vẫn lấy riêng.” |
| `src/infra/metrics/metrics.service.ts`, dòng 98–120 | overloaded và shed, trả 503 | “Quá tải theo hàng chờ hoặc event loop thì từ chối sớm lượt GET, kèm Retry-After 2 giây.” |
| `infra/k8s/app/config.yaml`, dòng 32–34 | SHED_POOL_WAITING 8, SHED_LOOP_LAG_MS 250 | “Đây là ngưỡng cấu hình cho từng bản API; tránh để mọi lượt đọc cùng xếp hàng dài.” |
| `infra/k8s/app/api.yaml`, dòng 74–88 | readinessProbe, livenessProbe | “Readiness quyết định nhận tải; liveness phát hiện cần restart. Chờ đủ lâu để không giết nhầm tiến trình đang bận.” |

Các đường dẫn trên tính từ hanni-server. Chỉ đọc code trong bước này, chưa cần sửa.

**5. Quay lại biểu đồ, kết luận bằng số đang thấy (1 phút).**

Nhìn **Hanni: Mở rộng**: CPU từng bản → Số bản API theo thời gian → Request chờ kết nối CSDL.
Nhìn **Hanni: SLO và tín hiệu vàng**: Lưu lượng → Đọc p95 → Tỉ lệ lỗi → Lưu lượng theo mã trả về.

http://grafana.hanni.localhost:18080/d/hanni-slo

Nếu cần đối chiếu trong terminal:

```bash
bash infra/scripts/dang.sh read
```

Nói theo số thực tế: “Ở mức tải hiện tại, p95 đọc là … ms, lỗi …%, API có … bản. Mục tiêu là p95 đọc
dưới 300ms, lỗi dưới 0,5%. Em đọc đồng thời độ trễ và lỗi vì trả 503 nhanh có thể khiến p95 thấp.”

Nếu số bản tăng: chỉ hai đường **HPA muốn / đang chạy**. Nếu không tăng: “Tải này chưa đủ làm CPU trung bình
vượt ngưỡng trên máy hiện tại.” Không nói đã scale khi biểu đồ không thể hiện. Có thể thử load 80 60 nếu máy còn tài nguyên.
Ghi p95 có thể No data vì buổi này chỉ phát tải đọc. No data khác 0.

**6. Kết phần trình bày (20 giây).**

Nói: “Theo số đo đã lưu trong báo cáo, mức cao nhất còn đạt tăng từ 157 lên 190 request/giây, khoảng 21%.
Các cải tiến là cache nội dung chung, từ chối quá tải và chỉnh health probe. Lượt demo hôm nay dùng để quan sát
hành vi; số trên máy này có thể khác lần đo chính thức.”

**Nếu thầy yêu cầu sửa trực tiếp.** Mở `infra/k8s/app/api.yaml`, đổi minReplicas **2→3**, maxReplicas **6→4**,
lưu rồi chạy khi lượt phát tải trước đã kết thúc:

```bash
bash infra/scripts/dang.sh apply
bash infra/scripts/dang.sh status
```

Chỉ HPA có **MINPODS 3 / MAXPODS 4**. Nói: “Em đã đổi giới hạn; số thực tế vẫn do HPA điều chỉnh trong khoảng này.
Việc giảm có cửa sổ chờ 300 giây.” apply có restart các dịch vụ để nạp cấu hình; đợi xong mới đo tiếp.
Sau demo đổi lại 2/6 và chạy apply. Sửa TypeScript thì dùng **rebuild**, sau đó **test**; không chỉ apply.

**Nếu thầy hỏi bảng tài nguyên.** Mở file:

`/home/haidang/projects/HanNi/tai-lieu-RIPT1304/ho-so-nop/so-do-va-bang/bang-tai-nguyen-ip-quyen.xlsx`

Tab **Tính tài nguyên**: B6 là tổng tài khoản; B15/B17 là tần suất API/âm thanh; C57 là băng thông lớp xem video;
C58:C62 là các loại request. Nói: “1.000 tài khoản không phải 1.000 người cùng lúc. Nhóm giả định 300 người cùng
lúc ở buổi xem video, 270 người xem. Băng thông một người 2,528Mbps; cộng các lượt không video và dự phòng 30%
thành khoảng 888Mbps. Tổng 56,25 request/s gồm API 7,5, âm thanh 3,75 và đoạn video 45; không phải riêng API.”
Nếu được yêu cầu đổi đầu vào, dùng bản sao hoặc hoàn tác sau khi minh họa; không sửa dữ liệu đo gốc.

**Ba câu trả lời nhanh.**

- **Vì sao pod và container?** Container chạy ứng dụng; pod gom các container cần đi cùng nhau để Kubernetes
  xếp cùng node, dùng chung mạng/IP và có thể gắn cùng volume. API có một container/pod; PostgreSQL có hai:
  CSDL + exporter. READY 2/2 là hai container sẵn sàng, không phải hai bản CSDL. HPA nhân bản pod API.
- **Chống nộp trùng?** Cùng user và Idempotency-Key thì unique index trong CSDL ngăn tạo bài thứ hai;
  retry phải dùng cùng key và cùng nội dung. Việc này bảo đảm tính đúng, không làm tải biến mất.
- **PgBouncer sửa gì?** Gom và tái sử dụng kết nối CSDL; không tự làm truy vấn nặng trở nên nhẹ. Cache giảm
  công việc lặp, shedding giảm hàng chờ, probe phù hợp tránh restart nhầm.

**Hết buổi:** `bash infra/scripts/dang.sh stop` (giữ dữ liệu). Quên lệnh: `bash infra/scripts/dang.sh help`.
