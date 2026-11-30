# Cache danh sách thư viện backend

## Trạng thái bàn giao

Đã bổ sung source; **chưa build, chưa khởi động lại service và chưa triển khai production**. Chưa có bằng chứng runtime về cache hit/miss, invalidation, Redis outage hoặc mức giảm độ trễ. Không chạy/sửa test theo quy định workspace. Java LSP không khả dụng, do đó chưa xác nhận biên dịch.

Kiểm tra trình duyệt local trên runtime đang có: Home → Dictation → Shadowing → Vocabulary → Home; không thấy Vite overlay hoặc tràn ngang ở các trang thư viện. Dictation/Shadowing hiển thị trạng thái trống (0 bài); Vocabulary hiển thị 8 bộ từ. Đây **không** phải xác minh cache backend mới vì backend chưa được nạp lại. Không mở bài, bắt đầu luyện tập hoặc sửa dữ liệu.

## Phạm vi được cache

Chỉ bật trong Dictation, Shadowing và Vocabulary; TTL khai báo **30 giây**:

- Dictation: danh sách đã xuất bản; chủ đề công khai và bài theo chủ đề; metadata phân loại.
- Shadowing: danh sách learner (`admin=false`); chủ đề công khai; metadata phân loại.
- Vocabulary: danh sách collection công khai qua overload được controller hiện tại gọi (`adminView=false`); chủ đề công khai; metadata phân loại.

Không cache entity JPA, danh sách admin, chi tiết bài, transcript đã mở khóa, quyền truy cập, entitlement, hạn mức, dashboard cá nhân, tiến độ, attempt/session/job/report hoặc phản hồi lỗi. Reading/Writing giữ nguyên vì danh sách hiện chứa trạng thái làm bài riêng từng người. Không thay cache category hiện có của API.

## Cơ chế

- `common/cache/CatalogCached` chỉ đánh dấu DTO độc lập người dùng. Mọi tham số tham gia key JSON có cấu trúc rồi SHA-256; Dictation `Pageable` dùng page, size và sort. Mỗi chữ ký phương thức có key riêng, phân biệt overload. Namespace theo `spring.application.name`, schema `v1`.
- Redis lưu JSON với kiểu DTO trả về khai báo rõ; không Java serialization/default polymorphic typing. Mỗi lần hit deserialize lại, không chia sẻ object mutable trong JVM.
- Lua đọc generation + dữ liệu cùng lúc; Lua ghi kiểm tra generation để request cũ không repopulate sau invalidation. Khi mất key generation, tạo UUID mới thay vì tái sử dụng generation mặc định. Các key dùng cùng hash tag service. Thiết kế hiện dành cho Redis standalone đang dùng trong Compose, không tuyên bố hỗ trợ mọi cấu hình Redis Cluster/ACL.
- `CatalogChanged` bao ngoài transaction: sau lời gọi thành công mới invalidation; nếu có transaction ngoài thì đăng ký `afterCommit`. Rollback không rotate generation. Các phương thức tự gọi nội bộ không qua Spring proxy; các entry point quản trị/background đã được đánh dấu, không dựa vào annotation ở helper nội bộ.
- Sau commit, rotate generation cho toàn bộ catalog của **service đó** (không `KEYS`, `FLUSHDB` hoặc xóa cache service khác). Dữ liệu generation cũ tự hết hạn.
- Nếu request nằm trong transaction sẵn có, bỏ qua cache đọc/ghi để không lưu snapshot chưa commit.
- Không cache null/exception hoặc `ApiResponse.code != 200`; không bắt/retry lỗi nghiệp vụ. Payload vượt 256 KiB không được lưu.
- Thời gian truy vấn/serialize bị trừ khỏi TTL trước khi ghi; request quá chậm không kéo dài thêm thời gian sống dữ liệu cũ.

## Invalidation đã nối

- Dictation: tạo/sửa/xóa, đổi trạng thái, đổi audio/thumbnail bài, completion từ worker, gán chủ đề, apply topic snapshot, sửa phân loại và CRUD danh mục dùng chung.
- Shadowing: save/status, tạo bài processing, completion/failure import, sửa phân loại và CRUD danh mục dùng chung. Thay báo cáo QA riêng không ảnh hưởng trường DTO danh sách.
- Vocabulary: CRUD collection/word-set/word, import từ, publish/unpublish, đổi level/group/order, gán chủ đề, apply topic snapshot, sửa phân loại và CRUD danh mục dùng chung. Preview import không invalidation vì không ghi nội dung.

## Redis lỗi và giới hạn nhất quán

`connect-timeout`/command `timeout` là 150 ms trong ba service (có thể ghi đè bằng cấu hình triển khai). Khi truy cập Redis/serialization lỗi, request đọc DB; JVM đó bỏ qua cache đọc trong 10 giây, log cảnh báo giới hạn theo khoảng này. Invalidation vẫn được thử ngay, kể cả đang cooldown; lỗi cache không làm một giao dịch DB đã commit bị báo thất bại.

Đây là **best-effort catalog cache**, không phải cơ chế phân quyền hay strong consistency:

- DB commit và Redis rotation không nguyên tử. Process chết giữa hai bước, Redis lỗi khi invalidation, hoặc sửa DB ngoài ứng dụng có thể để metadata cũ tồn tại đến khi hết TTL (danh sách 30 giây). Một request đang chạy cũng có thể trả snapshot trước commit.
- Không bảo đảm retry invalidation bền vững. Những trường hợp cần thu hồi quyền tức thì phải tiếp tục kiểm tra DB ở endpoint chi tiết/thực thi, không tin danh sách cache.
- Không L1 để tránh stale giữa replica. TTL ngắn + giới hạn payload giảm footprint nhưng **không phải hard cap tổng bộ nhớ Redis**; cần cấu hình/giám sát maxmemory, key cardinality và request rate khi triển khai. Chưa thêm distributed single-flight; cold miss đồng thời vẫn có thể cùng đọc DB.
- Cache FE riêng vẫn có TTL của nó; thay đổi từ tab/người quản trị khác không đẩy tức thời đến mọi browser.

## Cấu hình và triển khai sau khi được duyệt

- Ba service thêm `spring-boot-starter-data-redis`; common chỉ khai báo `spring-data-redis` optional, không ép client Redis vào mọi service.
- Cờ `CATALOG_CACHE_ENABLED` mặc định `true` trong ba service; đặt `false` để tắt aspect và quay về luồng đọc cũ. Common không tự bật nếu service không cấu hình cờ.
- Compose source đã nối ba service đến `redis:6379` và truyền cờ; **không áp dụng Compose/restart trong phiên này**. Môi trường không dùng Compose cần tự cấu hình `SPRING_DATA_REDIS_HOST`, `SPRING_DATA_REDIS_PORT` và Redis credentials/TLS tương ứng nếu có.
- Deploy lại common + ba service bằng quy trình của chủ dự án; không cần migration DB. Chỉ thay biến môi trường trên service đang chạy không có tác dụng trước khi restart.

## Những việc cần xác minh runtime khi được phép

Chủ dự án cần xác minh cache hit/miss thực sự và giảm truy vấn DB; search/filter/page/sort không dùng nhầm key; admin luôn đọc trực tiếp; người dùng không nhận tiến độ/quyền người khác; commit làm mới danh sách ở replica khác và rollback không làm mới; Redis outage/recovery vẫn đọc DB; các endpoint chi tiết/thực thi vẫn từ chối nội dung bị thu hồi; không có tăng bất thường memory/key count. Chưa thực hiện các thao tác ghi dữ liệu, ngắt Redis hay restart để kiểm tra những tình huống này.
