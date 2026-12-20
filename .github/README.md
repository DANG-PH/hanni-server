# .github: GitHub chạy tự động những gì?

Đây là cấu hình GitHub Actions, không phải code nhận request của API.
Tất cả file workflow ở `workflows/`; sửa file ở local chưa làm GitHub chạy, phải commit/push đúng nhánh hoặc gọi đúng sự kiện.

| File | Khi nào chạy? | Làm gì? | Đăng cần biết |
| --- | --- | --- | --- |
| [deploy.yml](workflows/deploy.yml) | Push/PR vào main; có workflow_dispatch | CI lint/test/build; chỉ push main mới deploy VPS | Đẩy feat/scaling không deploy VPS |
| [do-lab.yml](workflows/do-lab.yml) | Push do-lab | Ba job kt2/kt3/phu, mỗi job dựng lab riêng, gom Artifacts | Lab tự động của bài; chưa có nút Run workflow vì chưa khai workflow_dispatch |
| [quay-demo.yml](workflows/quay-demo.yml) | Push quay-demo | Dựng lab, chạy kịch bản quay và lưu video | Chỉ phục vụ quay demo |
| [backup.yml](workflows/backup.yml) | Lịch 19:00 UTC hoặc gọi tay | Sao lưu CSDL VPS, mã hóa và lưu artifact | Khác CronJob sao lưu trong lab; thuộc vận hành |
| [uptime.yml](workflows/uptime.yml) | Mỗi 15 phút hoặc gọi tay | Kiểm tra API/web thật | Khác Prometheus đang đo lab local |

**Cách đọc một workflow:** `name` là tên trên tab Actions → `on` là điều kiện chạy → `jobs` là nhóm công việc →
`runs-on` là máy thực thi → `steps` chạy lần lượt → `run` gọi lệnh shell hoặc `uses` gọi action có sẵn.
`working-directory: infra` nghĩa là các lệnh tương đối trong bước đó được chạy từ infra.
`${{ secrets.TEN }}` là lấy giá trị từ GitHub Settings, không phải mật khẩu viết trực tiếp trong file.

**Push code đang học:** `git push origin feat/scaling` lưu code nhánh lab lên GitHub.
**Muốn chạy phép đo trên GitHub:** `git push origin HEAD:do-lab` là thao tác riêng, kích hoạt cả bộ đo;
không cần thực hiện khi chỉ nộp thay đổi hoặc demo local.

Đi tiếp: [học cách đọc/sửa code](../infra/DANG-DOC-VA-SUA-CODE.md), [mọi file infra](../infra/BAN-DO-TEP.md),
[bản đồ src](../src/README.md).
