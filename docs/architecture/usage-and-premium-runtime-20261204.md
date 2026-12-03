# Usage/Premium — rollout local 04/12/2026

## Phê duyệt và phạm vi

Owner yêu cầu “chạy toàn bộ đi chứ” sau bàn giao source-only. Lượt này được thực hiện trên
SQL Server Windows `MyPC_Tu` và Java local, không chuyển sang Docker database sạch.
Không reset DB, không sửa test/chạy test, không tạo checkout/thanh toán hoặc gọi AI trả phí.
Worker Speaking Cloud, Redis, RabbitMQ và các container CPA được giữ nguyên.

## Tiền kiểm đã quan sát

- Bảy JVM local do IntelliJ khởi chạy, cổng8080/8081/8083–8087; frontend dev4200 đang chạy.
- Sáu DB canonical ONLINE. Bốn DB kỹ năng cũ được giữ nguyên theo consolidation195.
- Không có HELD Speaking, job Context Reading QUEUED/RUNNING, Writing đang xử lý hoặc
  personal-media job/attempt đang chạy tại thời điểm tiền kiểm.
- RabbitMQ các hàng đợi thực thi TNEnglish trống. Một message Shadowing scoring DLQ được giữ
  nguyên, không requeue hoặc purge.
- Có hai đơn Premium PENDING cũ đã hết hạn, không có paid_at. Chưa đủ bằng chứng xác nhận
  Identity từng cấp hay chưa; không thay status, expiry hoặc bổ sung snapshot hồi tố.
  Source mới từ chối tự cấp các đơn PENDING thiếu catalog snapshot để giữ an toàn khi restart.

## Build đã hoàn tất

- Backend reactor11module `package`, exit0; bỏ cả biên dịch và chạy test bằng Maven flags.
  Có cảnh báo mapping Dictation và API deprecated/unchecked; không phải test PASS.
- Frontend production `npm run build`, exit0. Hai cảnh báo optional-chain trang Admin Dashboard,
  initial bundle1,06MB vượt budget1MB khoảng62,53KB. Không tự sửa ngoài phạm vi.
- Platform đóng gói lại riêng sau guard legacy, exit0; JAR mới chứa nguồn guard cập nhật.

## Vận hành local đã hoàn tất

Bảy JVM IntelliJ đã đóng listener bằng Spring Admin JMX shutdown đúng PID/main đã chụp;
không force kill IDE hoặc process khác.

- Backup209 exit0: sáu DB canonical COPY_ONLY/CHECKSUM, cả sáu VERIFYONLY valid,
  tổng81.675.264byte (~81,7MB). File giữ tại backup directory SQL Server, không đưa Git.
- Migration199 exit0 và verifier210 exit0 trên `MyPC_Tu`. Ledger Lookup rỗng, coverage
  `2026-12-04` UTC (07:00VN cùng ngày); không sửa marker để kích hoạt sớm.
- Shadowing ledger backfill1PERSONAL, missing_catalog0/missing_personal0. Receipt grant0.
- Hai cột snapshot tồn tại; hai đơn PENDING legacy giữ nguyên, snapshot vẫn null.
- Bảy JAR mới đã khởi động tuần tự, helper exit0; SHA256/JAR/PID ghi riêng trong
  `.local/usage-rollout-20261204/started-services.json`. Các JVM chạy độc lập, không còn là
  IntelliJ Run đang attach: nếu chạy lại từ IntelliJ cần dừng đúng JVM cổng hiện hữu trước,
  tránh trùng cổng. Helper `stop` lịch sử chỉ nhận PID/main ban đầu, không dùng lại mù.

Quy trình đã dùng:

1. Dừng graceful các JVM đúng PID/main đã chụp; không tắt IDE hoặc kill process khác.
2. Chạy backup209: sáu DB canonical COPY_ONLY/CHECKSUM, VERIFYONLY; giữ file riêng tư trong
   backup directory SQL Server. VERIFYONLY không thay thế restore rehearsal.
3. Chạy migration199 với guard đúng instance/backup/writers/cutover, rồi verifier210 chỉ đọc.
4. Khởi động bảy JAR mới bằng cấu hình application mặc định, không đổi provider hoặc quota.
5. Quan sát catalog/usage thật và bố cục mobile/desktop trong trình duyệt; không phát sinh AI/payments.

## Startup và màn hình thực tế

| Service | Port | PID lượt khởi động | Bằng chứng |
| --- | --- | --- | --- |
| Identity | 8083 | 27980 | Spring Started + TCP; health401 có bảo vệ |
| Platform | 8081 | 29672 | Spring Started + TCP; health401 có bảo vệ |
| Listening | 8084 | 30380 | health200UP |
| Vocabulary | 8085 | 31712 | health200UP |
| Speaking | 8086 | 33964 | health200UP |
| Literacy | 8087 | 22704 | health200UP |
| Gateway | 8080 | 24148 | health200UP |

Kiểm tra health lần nữa sau browser vẫn đúng như bảng. Các log riêng đã xem không có dòng
ERROR; có WARN framework Open-in-view, BeanPostProcessor, SpringDoc, Hibernate incubating/
deprecation và backoff. Không xuất nguyên log có thể chứa thông tin nhạy cảm.
Verifier210 sau startup vẫn exit0, Lookup chưa phát sinh operation, grant receipt0,
Shadowing PERSONAL1, hai PENDING legacy vẫn null snapshot/không đổi status.

- `GET /premium/catalog` và `/premium/usage` được browser session thật gọi qua Gateway,
  HTTP200. Không tạo token giả hoặc sửa body response. Network trace có giới hạn/truncated,
  chỉ dùng làm bằng chứng hai GET quan sát được, không tuyên bố kiểm toán toàn bộ traffic.
- Usage: năm thẻ đúng feature, thời gian Speaking53phút20giây=3200giây/ngày;
  Reading30, Context5, Writing5, Lookup20. Bốn feature có consumption0 trong kỳ hiện tại;
  Word Lookup used/remaining là dấu — và cảnh báo chưa đủ dữ liệu, không fabricated zero.
- Premium: giá từ server50.000/120.000/365.000VND, thời hạn1/3/12tháng lịch; Free/Premium
  daily benefit giữ nguyên, không launch monthly quota. Chọn12tháng bằng Enter có aria-pressed,
  rồi khôi phục3tháng; không nhấn checkout hoặc mởPayOS.
- Quan sát VI/EN của Usage và Premium ở375CSSpx và desktop>=1280 (thực đo1717/1800CSSpx,
  không tuyên bố chính xác1440). Cards375px xếp một cột343px, desktop hai cột; không đo thấy
  horizontal overflow trên hai màn hình này. Chụp thêm phần daily benefits mobile và nhìn ảnh.
- Usage refresh đã phát hiện native disabled làm rơi keyboard focus; sửa nhỏ dùng aria-disabled
  và click guard trong lúc loading. Đã kiểm Enter: giữ focus-visible, sau đó Tab tới Premium,
  Enter điều hướng thành công. Menu mobile mở bằng Enter, Escape trả focus-visible về Mở menu.
- Premium→Usage cũng điều hướng bằng Enter thành công. Các click bằng ref đôi lúc báo unchanged
  trong harness; không suy từ thông báo đó rằng app route đã đổi. Dùng Enter và URL thực để xác nhận.
- Browser cuối cùng trả về `/home/plan-usage`, ngôn ngữVI, desktop.

Ảnh cục bộ đã xem: Usage desktopVI `f5f73134…`, mobileVI `e66e22f2…`, mobileEN `3c559f44…`,
desktopEN `8d47c9bd…`; Premium desktopVI `64d9c4f0…`, mobileVI `d93b33be…`, mobileEN
`f60ea3b7…`, benefits mobileEN `49922bd1…`, desktopEN `589f189a…` trong thư mục
`C:/Users/vantu/AppData/Local/Temp/orca-browser-screenshots/`. Ảnh có session thông tin cá nhân,
không đưa vào Git hoặc coi là dữ liệu công khai.

## Giới hạn còn lại

Word Lookup trên DB hiện hữu chờ coverage `2026-12-04T00:00Z` = 07:00VN ngày04/12;
không đổi marker để coi RAM usage cũ bằng0. Chưa quan sát thực tế sau mốc này.
Hai đơn PENDING cũ cần owner đối soát thủ công, không tự cấp hoặc đổi snapshot để vượt guard.
Chưa chứng nhận concurrency, retry/fault grant, provider uncertainty, rollover, ghi usage khi AI
thực chạy, xóa lịch sử không hoàn quota bằng thao tác thực tế hoặc fresh bootstrap v6.
Không chạy tests/lint; package build không phải test PASS. Chẩn đoán LSP HTML lượt cuối timeout,
không coi0findings là clean. FE GitNexus all-workspace48symbols/0flows/63files/LOW, index stale
và không nhận class PlanUsagePage mới (impactUNKNOWN); đã xác nhận route import bằng text fallback.
Không coi graphLOW là chứng nhận cho file mới chưa index hoặc toàn bộ thay đổi trước đó.
Frontend sau focus fix đã package lại exit0 (task `b151ae10c`); output
`C:/tnenglish/fe-tnenglish/dist/fe-tnenglish`. Vẫn hai cảnh báo NG8107 Admin Dashboard và
initial bundle1,06MB vượt budget1MB khoảng62,55KB; không có lỗi chặn build.
Browser quan sát qua devserver4200 hiện hữu; không coi production build là đã chuyển server4200
sang static production hosting. Tất cả bước rollout local trong phạm vi đã hoàn tất.

SQL chỉ nằm trong `dbchangelog/199`, `208`, `209`, `210`; không chép SQL vào Markdown.
Receipt/log runtime riêng tư nằm trong `.local/usage-rollout-20261204/`, không đưa secret vào Git.
