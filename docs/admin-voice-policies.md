# Chính sách giọng quản trị

## Phạm vi

Tab **Giọng nói** nằm trong Quản lý AI, không thêm trang quản trị riêng. Ba tác vụ có chính sách độc lập: hội thoại Gemini Live, nghe thử Gemini TTS, đọc câu trả lời ElevenLabs. Danh mục TTS không chứng minh tương thích Live.

Chưa lưu policy: giữ danh sách và mặc định cũ. Không tự gán kết nối, không tự bật giọng, không seed policy hoặc gọi tạo audio khi mở màn hình. Các mẫu nghe thử provider phải được yêu cầu rõ ràng qua hộp xác nhận có thông báo chi phí. Không dùng giọng của trình duyệt để che lỗi provider.

## Nguồn cấu hình

- Connection ID bất biến xác định provider/endpoint/key/model. Không lưu credential trong policy hay audit.
- Policy theo tác vụ chứa tối đa 24 Voice ID, tên hiển thị, ngôn ngữ và một mặc định thuộc danh sách.
- Mọi giọng phải có audio đã tạo thành công với đúng connection trước khi lưu. Metadata/candidate không được coi là xác minh.
- Đổi binding khiến policy cũ không còn hợp lệ. Backend chặn dùng policy lệch connection; admin phải xác minh/lưu lại. Không tự dùng voice khác.
- Khi Live đã có policy, cấu hình mặc định ở Speaking trở thành chỉ đọc; connection voice cũ chỉ còn phục vụ luồng chưa có policy. Policy TTS là nguồn mặc định cho phiên mới.
- Live sample được tạo bằng giao thức Live thật; không dùng TTS để xác minh Live.

## Phiên đang tồn tại

Giọng Live và giọng đọc câu trả lời được chụp vào session. Thay policy không đổi snapshot của phiên cũ. Turn TTS sử dụng voice trong snapshot cùng các kiểm tra connection/model hiện hữu, không so với mặc định vừa đổi. Phiên legacy không có conversationPolicy giữ cơ chế hiện hữu.

Người học nhận metadata hiển thị, không nhận key/model/Voice ID ở nhãn lựa chọn. Mẫu của policy Live được lấy qua Speaking → API owner với module token; không có truy cập chéo DB từ Speaking. Policy Gemini TTS chỉ cung cấp mẫu đã duyệt cho các giọng trong lựa chọn Speaking legacy; không tự mở rộng danh sách Live.

## Bảo vệ

- ADMIN-only endpoint `/admin/ai-voices/{task}`; cache no-store.
- Internal policy/sample endpoint xác thực token của module Speaking, không đi qua public gateway.
- Save dùng optimistic revision + registry mutex và audit pre-image/next-image.
- Mẫu gắn connection+Voice ID phân biệt hoa/thường, giới hạn 2 MiB; không chứa provider error body trong lỗi trả về.
- Generation có giới hạn đồng thời và chặn hai yêu cầu cùng mẫu đang tạo; không tự retry/fallback.
- Catalog có phân trang/search/ngôn ngữ; danh sách lớn không nhồi vào dropdown.
- Tạo audio là thao tác có thể tính phí. Việc triển khai hoặc kiểm tra UI không đồng nghĩa đã chạy provider.

## DB và rollout

Scripts thực thi nằm trong `dbchangelog/138_backup_before_voice_policies.sql`, `139_admin_voice_policies.sql`, `140_voice_sample_case_sensitive_ids.sql`. Migration thêm bảng, không sửa connection/binding/session. Script có kiểm tra, xác minh và hướng dẫn rollback; không chép SQL vào tài liệu này.

Trình tự: backup có CHECKSUM/VERIFYONLY → migration → package API/Speaking bỏ qua biên dịch/chạy test → kiểm tra drain/queue và cấu hình launch → API owner trước, Speaking sau → quan sát startup và UI. Không restart các consumer không liên quan hay Speaking worker chỉ để đổi policy.

Rollback ứng dụng chỉ sau drain; giữ các bảng additive. Nếu đã có policy mới cần đánh giá cấu hình trước khi quay binary cũ (binary cũ không thực thi allowlist mới). Không xóa mẫu/policy hoặc restore toàn DB để sửa một lỗi UI. Docker dùng SQL volume riêng, không coi migration local là migration container.

## Giới hạn xác minh

Compilation, startup, API validation, UI, catalog và audio/Live thực tế là các mức độc lập. Không tuyên bố provider tương thích dựa trên metadata hoặc endpoint trả 400. Không tự chạy test suite; chủ dự án chịu trách nhiệm test.

### Sửa lỗi nghe thử trả 500 (2026-11-30)

Log admin preview ghi nhận VOICE_UNAVAILABLE (503), nhưng catch-all RuntimeException chung đổi thành 500. Thêm advice chỉ dành cho AdminAiVoicesController để giữ HTTP status/mã cố định, không thay handler của service khác. Generation có mã an toàn cho timeout, quyền, hạn mức, request không hỗ trợ, transport và audio không hợp lệ; không ghi provider body/key/URL. Bộ đọc Gemini xử lý MIME không phân biệt hoa/thường, snake_case/camelCase và WAV có header hợp lệ hoặc PCM24kHz. Đây là sửa code, không chứng minh nguyên nhân provider của các lần lỗi trước (exception cũ đã bị xóa).

API-only package BUILD SUCCESS 21,515 giây, tests skipped; restart 24640 → 40184, marker Started tại logs .local/api-model-catalog-20261130-043519. Browser authenticated gửi invalid voice + generate=false trả 400 VOICE_INVALID, không gọi provider. Kiểm tra ánh xạ lỗi trong giao diện bằng dữ liệu cục bộ, không tạo audio. Chưa replay tạo mẫu thật; cần người dùng thử lại một lần để có mã chẩn đoán hoặc xác nhận audio. Không đổi DB/binding/model/key.

### Quan sát local ngày 2026-11-30

- Backup 138 đã VERIFYONLY thành công; 139/140 áp dụng. Script chỉ đọc 141 xác nhận policy/sample/audit đều 0, hai connection và hai binding revision 1 giữ nguyên.
- Package cuối BUILD SUCCESS 7,020 giây, bỏ biên dịch/chạy test; API PID 24640 và Speaking PID 23024 có marker Started. Giữ nguyên arguments/environment/cwd, các consumer khác không restart. PID chỉ là quan sát tại thời điểm bàn giao.
- Xem trực tiếp ba tác vụ trong Quản lý AI: Live/ElevenLabs chưa gán; Gemini TTS có kết nối hiện hữu. Thêm Kore vào bản nháp, nút lưu bị khóa khi chưa xác minh; mở cảnh báo chi phí rồi Escape, hủy rời tab giữ bản nháp, bỏ thay đổi đưa danh sách về rỗng. Không lưu policy, fetch catalog hoặc tạo audio thật.
- Xem giao diện desktop và mobile 375×812, VI/EN; thao tác dropdown bằng bàn phím, popup xác nhận, không tràn chiều ngang. Sửa thanh tab tránh thanh cuộn dọc ngoài ý muốn.
- Thư viện Speaking và form trò chuyện tự do tải được; dropdown vẫn đúng năm giọng Aoede/Charon/Fenrir/Kore/Puck. Cài đặt Speaking vẫn tải được với Aoede/hạn mức cũ; không lưu cài đặt hay tạo phiên.
- Không thực hiện luồng save thành công, nghe audio thật, phiên hội thoại thật, đổi binding/model trên dữ liệu đang dùng hoặc mô phỏng phiên đang chạy. Do đó đây không phải bằng chứng end-to-end hay bảo đảm không có hồi quy.
- GitNexus không tìm thấy các symbol liên quan, impact UNKNOWN; rà soát references/source thủ công. PDG chưa có. LSP frontend lượt cuối 2 file clean/2 inconclusive; Java dựa vào Maven compilation, không dựa vào LSP silent. Không chạy lint hoặc production frontend build.
