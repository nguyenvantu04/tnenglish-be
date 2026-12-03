# Usage và Premium — bàn giao nguồn 04/12/2026

## Phạm vi và trạng thái

**Mốc SOURCE ONLY trong tài liệu này là lịch sử trước rollout.** Sau đó owner duyệt chạy local:
backend/FE đã build, sáu DB đã backup/VERIFYONLY, migration199 đã áp dụng và bảy JAR mới đang chạy.
Kết quả API/UI thực tế và giới hạn xem tại [rollout local](usage-and-premium-runtime-20261204.md).
Fresh bootstrap v6 vẫn chưa được thực thi; các mục “chưa chạy” bên dưới mô tả đúng giai đoạn source-only.
Không đổi giá, số hạn mức hoặc kỳ hạn hiện hành. Không áp dụng quota thương mại tháng mới.
Các kỳ Premium vẫn là 1/3/12 tháng theo lịch và dùng giá cấu hình hiện hữu.
Không đổi model, key, assignment, worker hoặc hành vi fallback của registry.

## Thay đổi nguồn

- Word Lookup dùng SQL ledger thay counter RAM, khóa ngắn trong transaction; không giữ khóa qua lời gọi AI.
  Header tùy chọn `Idempotency-Key` là UUID; một key phải đi cùng cùng input. Thành công replay kết quả đã lưu,
  không dispatch lại. Client cũ không gửi key được sinh key mới, không có bảo đảm chống retry.
  Trạng thái dispatch không rõ vẫn tính lượt; lỗi trước dispatch được giải phóng. Payload replay được dọn
  sau bảy ngày khi nhận reservation; bằng chứng consumption vẫn giữ. Đây chưa phải job dọn dữ liệu định kỳ.
- Hai luồng chấm Shadowing dùng chung ledger độc lập lịch sử; xóa lịch sử không hoàn lượt.
  Catalog giữ cửa sổ 24 giờ trượt và cap cấu hình; personal giữ ngày UTC/cap100.
  Cả hai cửa sổ đều đếm cả hai nguồn. DICTATION personal không tính vào lượt chấm phát âm.
- Platform trả `GET /premium/catalog` và `GET /premium/usage`, cần đăng nhập, no-store.
  Usage chỉ của tài khoản JWT hiện tại; không nhận user-id và không đọc audit quản trị.
  Giá/daily benefits lấy từ nguồn đang cấu hình. Thiếu consumption/baseline không được giả là 0 hoặc vô hạn.
- Checkout gửi `catalogVersion`; thiếu hoặc cũ trả409 trước tạo link thanh toán. Đơn mới lưu version và
  snapshot catalog, đơn cũ để null. Snapshot là mô tả khi mua, chưa phải enforcement grandfathering.
- Identity ghi receipt theo ID đơn Platform cùng transaction gia hạn user. Mất response HTTP không được
  coi là grant thành công; retry cùng key không gia hạn lần hai. Transport grant có timeout hữu hạn.
  Việc cấp Premium trực tiếp của admin vẫn giữ luồng cũ.
- FE có `/home/plan-usage`, menu, năm thẻ usage, đơn vị, reset/timezone, bonus/block/unknown;
  số đã dùng và giữ chỗ trình bày kết hợp, không tuyên bố là chi phí provider. Premium lấy giá server,
  khóa checkout nếu catalog không có; bỏ lời hứa AI không giới hạn/kích hoạt tức thì.

## Giới hạn của read model

Năm thẻ là Speaking, Writing, Reading explanation, Context Reading và Word Lookup.
Shadowing assessment, transcript cá nhân, storage, STT/TTS/Live/LiveKit và billing token không được
coi là đã tập trung toàn bộ vào năm thẻ. Không có dịch vụ Usage/Billing mới hoặc token wallet.
Quy tắc nhận job/lỗi/retry của các module khác không được thiết kế lại trong đợt này.

## Operator trước khi kích hoạt

1. Backup và xác minh bản sao bốn DB bị tác động, chuẩn bị rollback; dừng/drain writers và webhook liên quan.
2. Đối soát đơn PENDING cũ: Identity có thể đã gia hạn nhưng Platform mất response. Receipt mới không
   chứng minh trạng thái grant trước cutover. Không tự retry hoặc suy luận chỉ từ ngày hết hạn.
3. DB hiện hữu dùng `dbchangelog/199_durable_usage_and_premium_grants.sql`, không dùng bootstrap.
   SQLCMD yêu cầu `ExpectedServer`, `BackupVerified=YES`, `WritersStopped=YES`,
   `CanonicalCutoverVerified=YES`. Có thể giữ DB nguồn kỹ năng cũ để rollback; không cần DROP chúng.
4. Triển khai Identity/Platform/Vocabulary/Listening và FE đồng bộ. Không xử lý webhook với Platform cũ
   và Identity mới. Client checkout cũ không có catalog version sẽ bị từ chối, cần cập nhật/reload FE.
5. Existing Word Lookup tạm unavailable đến ngày UTC kế tiếp theo coverage marker; không phục dựng RAM
   usage bằng số0. Shadowing chỉ backfill được lịch sử còn tồn tại; không khôi phục lịch sử đã xóa.
6. Fresh DB dùng dispatcher206, snapshot `bootstrap_20261203_v6`, verifier207 trước writers.
   Đây là đường cho DB mới/rỗng, không phải công cụ nâng cấp hoặc reset DB đang dùng.

Các câu lệnh DDL/data/verification và rollback chỉ nằm trong các file SQL, không chép vào tài liệu này.
Giữ ledger và receipt khi rollback nguồn. Không DROP/DELETE chúng để hoàn quota hoặc giảm expiry tự động.

## Những gì đã quan sát

- Kiểm tra tĩnh package v6: sáu SQL khớp SHA-256, 143 bảng / 1.218 cột / 8.889 seed.
  Giữ 8.888 allowlisted catalog/background rows của v5, thêm một coverage marker không phải dữ liệu user.
  Chưa thực thi SQL; metadata/hash/inventory không chứng minh bootstrap chạy được trên SQL Server mới.
- Sáu hash SQL v5 vẫn khớp manifest cũ; toàn bộ8.888 business INSERTs được giữ ở v6,
  chỉ đổi installation marker và thêm coverage marker sạch. Include paths init/dispatcher tồn tại,
  sáu SQL v6 giữ CRLF. Đây chỉ là kiểm tra file tĩnh, không kết nối DB.
- VI/EN JSON parse được, phần `planUsage` và `premium` khớp tập key.
- Browser localhost4200: trang usage ở desktop và375px hiện unavailable rõ ràng, không dựng số0;
  Retry bằng Enter trả focus về nút và Tab chuyển tiếp với focus-visible.
  Premium ở desktop/mobile hiện giá `—`, thông báo catalog lỗi và checkout disabled; VI/EN đã quan sát.
  375px không thấy horizontal overflow ở hai trạng thái lỗi đã xem.
- Chưa xem năm thẻ với dữ liệu backend mới thực, giá server thành công, thay đổi catalog409 thực,
  concurrency/restart/delete/retry, rollover, provider uncertainty hoặc payment lost-response.
- Java primary language server không phản hồi: nguồn Java chưa được xác nhận biên dịch.
  Chẩn đoán FE có các auxiliary style/security-pattern findings; không phải build/test/lint pass.
  Batch FE9file có3clean và6file với45auxiliary findings (import style, class hints,
  assertion/redirect pattern...); không phải45lỗi compiler. Non-null assertion mới đã bỏ sau batch.
  Cảnh báo redirect pattern cần đọc cùng allowlist HTTPS `pay.payos.vn` đã có, không bỏ validator.
- GitNexus `detect_changes(all)` toàn workspace: backend163symbol/69flow/45file, risk CRITICAL;
  frontend48symbol/0flow/63file, risk LOW. Bao gồm nhiều thay đổi đã có trước đợt này; index FE
  chậm53commit và không liệt kê các ledger/controller mới chưa index/untracked. Không có field
  partial/truncated được trả về; đây vẫn không phải chứng nhận an toàn cho toàn bộ nguồn mới.
- Orca desktop viewport yêu cầu1440px nhưng `innerWidth` quan sát1800px ở lượt cuối (zoom harness);
  đạt phạm vi desktop>=1280 nhưng không coi là kiểm tra chính xác1440CSSpx. Mobile đã đo375CSSpx.

Đối chiếu git status cùng chế độ untracked=all:62dòng test-status backend không đổi;
frontend không có thay đổi test-status. Không coi status comparison là byte-hash proof.

Không tạo/sửa/xóa test, không chạy test/build/lint, không restart, không SQL/bootstrap,
không tạo checkout/thanh toán, không gọi provider trả phí, không upload/mic/session và không commit.
Các test hiện hữu của owner dùng grant hai tham số/checkout không version cần owner tự cập nhật theo
contract mới, cùng kiểm chứng fault/retry/transaction; agent không chỉnh hoặc chạy các file đó.
