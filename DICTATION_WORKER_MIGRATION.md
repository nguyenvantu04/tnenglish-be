# Tách media worker cho Dictation (Phase 1)

## 1. Mục tiêu

Phase đầu tiên tách phần xử lý nặng và độc lập nhất của backend thành một process riêng:

- `yt-dlp` tải audio/thumbnail/subtitle.
- `ffmpeg` cắt audio theo từng câu.
- Parser VTT/SRT và heuristic gom subtitle thành sentence.

Monolith vẫn giữ quyền sở hữu:

- API `/dictation-lessons` và `/admin/dictation-lessons`.
- Bảng `dictation_lessons`, `dictation_sentences`, `dictation_results`.
- Transaction ghi lesson/sentence.
- WebSocket `/ws` và notification tới frontend.
- Auth/JWT/User.

Không có database migration trong phase này. Không có endpoint frontend nào đổi URL.

## 2. Những gì đã thay đổi

### Trong monolith

- Thêm mode `legacy`/`external` tại `services/api/src/main/resources/application.yaml`.
- Mode mặc định là `legacy`; nếu không đặt biến môi trường, behavior cũ giữ nguyên.
- Thêm routing key/queue riêng cho worker tại:
  - `services/api/src/main/java/com/example/tnenglish/rabbitmq/constant/RabbitMqConstants.java`
  - `services/api/src/main/java/com/example/tnenglish/config/RabbitMqConfig.java`
- Publisher chọn routing key theo mode tại:
  - `services/api/src/main/java/com/example/tnenglish/rabbitmq/publisher/DictationVideoDownloadPublisher.java`
- Khi chạy `external`, job chỉ được publish sau khi transaction tạo lesson commit thành công.
- Monolith nhận completion event và tạo JPA entity ở phía monolith tại:
  - `services/api/src/main/java/com/example/tnenglish/rabbitmq/consumer/DictationProcessingCompletedConsumer.java`
  - `services/api/src/main/java/com/example/tnenglish/rabbitmq/message/DictationProcessingCompletedMessage.java`
  - `services/api/src/main/java/com/example/tnenglish/rabbitmq/message/DictationSentencePayload.java`
  - `services/api/src/main/java/com/example/tnenglish/service/impl/DictationProcessingImplement.java`
- Sửa lỗi kiểm tra submission khi admin update lesson: trước đây truyền `null` userId vào count query; hiện dùng `countBySentenceLessonId(...)` tại `DictationResultRepository.java`.

### Service mới

Thư mục `services/dictation-service/` là một Spring Boot application độc lập, không có JPA và không kết nối SQL Server:

- `services/dictation-service/pom.xml`
- `services/dictation-service/src/main/java/com/example/tnenglish/dictationworker/DictationWorkerApplication.java`
- `services/dictation-service/src/main/java/com/example/tnenglish/dictationworker/consumer/DictationVideoDownloadConsumer.java`
- `services/dictation-service/src/main/java/com/example/tnenglish/dictationworker/service/MediaProcessingService.java`
- `services/dictation-service/src/main/java/com/example/tnenglish/dictationworker/message/*`
- `services/dictation-service/src/main/resources/application.yaml`

Worker chỉ trao đổi DTO JSON thuần qua RabbitMQ. Không truyền `User`, `DictationLesson` hoặc `DictationSentence` entity qua message.

## 3. Message flow

```text
Admin/API monolith
    |
    | transaction tạo DictationLesson(PROCESSING)
    | commit thành công
    v
RabbitMQ: dictation.video-download.external.queue
    |
    v
Dictation worker
    | yt-dlp + ffmpeg + VTT/SRT parser
    v
RabbitMQ: dictation.processing.completed
    |
    v
Monolith completion consumer
    | transaction tạo/update sentence và lesson
    v
DictationLesson -> DRAFT
    |
    v
WebSocket notification cho user tạo lesson
```

Contract input:

```json
{
  "lessonId": 123,
  "userId": "user-id",
  "youtubeUrl": "https://www.youtube.com/watch?v=xxxxxxxxxxx"
}
```

Contract completion thành công:

```json
{
  "lessonId": 123,
  "userId": "user-id",
  "status": "COMPLETED",
  "audioUrl": "dictation/123/full.mp3",
  "thumbnailUrl": "dictation/123/thumbnail.jpg",
  "subtitlesAvailable": true,
  "sentences": [
    {
      "orderIndex": 1,
      "startTime": 0.88,
      "endTime": 4.23,
      "audioUrl": "dictation/123/sentence-01.mp3",
      "transcript": "Hi, I'm Ben."
    }
  ],
  "errorMessage": null
}
```

Contract completion thất bại:

```json
{
  "lessonId": 123,
  "userId": "user-id",
  "status": "FAILED",
  "audioUrl": null,
  "thumbnailUrl": null,
  "subtitlesAvailable": false,
  "sentences": [],
  "errorMessage": "..."
}
```

## 4. Cách chạy an toàn

### Bước 1: Chạy như cũ (rollback/default)

Không cần đổi gì:

```powershell
cd C:\tnenglish\be-tnenglish
$env:DICTATION_WORKER_MODE = "legacy"
.\mvnw.cmd test
.\mvnw.cmd -pl services\api spring-boot:run
```

Monolith lúc này tiếp tục dùng queue cũ `dictation.video-download.queue` và consumer cũ.

### Bước 2: Build worker

```powershell
cd C:\tnenglish\be-tnenglish
.\mvnw.cmd -f services\dictation-service\pom.xml test
.\mvnw.cmd -f services\dictation-service\pom.xml package
```

### Bước 3: Chuẩn bị thư mục media dùng chung

Phase này vẫn dùng filesystem, chưa phải object storage. Vì API và worker phải nhìn thấy cùng file, `DICTATION_UPLOAD_DIR` phải trỏ tới cùng một thư mục:

```powershell
$env:DICTATION_UPLOAD_DIR = "C:\tnenglish\be-tnenglish\uploads\dictation"
```

Khi chạy trên hai máy/container khác nhau, phải mount cùng persistent volume. Không dùng hai thư mục local riêng.

### Bước 4: Chạy worker

Mở terminal riêng:

```powershell
cd C:\tnenglish\be-tnenglish\services\dictation-service
$env:RABBITMQ_HOST = "localhost"
$env:RABBITMQ_PORT = "5672"
$env:RABBITMQ_USERNAME = "guest"
$env:RABBITMQ_PASSWORD = "guest"
$env:DICTATION_UPLOAD_DIR = "C:\tnenglish\be-tnenglish\uploads\dictation"
$env:YT_DLP_PATH = "yt-dlp"
$env:FFMPEG_PATH = "ffmpeg"
..\..\mvnw.cmd spring-boot:run
```

Sau đó khởi động API ở terminal khác với:

```powershell
cd C:\tnenglish\be-tnenglish
$env:DICTATION_WORKER_MODE = "external"
$env:DICTATION_UPLOAD_DIR = "C:\tnenglish\be-tnenglish\uploads\dictation"
.\mvnw.cmd -pl services\api spring-boot:run
```

Chỉ request auto-create mới đi qua worker. Các route public/admin vẫn nằm ở monolith.

## 5. Rollback

Nếu worker lỗi hoặc muốn quay lại implementation cũ:

1. Dừng API và worker.
2. Đặt `DICTATION_WORKER_MODE=legacy`.
3. Khởi động lại monolith.
4. Kiểm tra queue cũ `dictation.video-download.queue`.
5. Không xóa các file trong `uploads/dictation`.

Code cũ và queue cũ không bị xóa. Vì vậy rollback không cần restore database.

Lưu ý: job đang nằm trong queue external sẽ không tự chạy bằng legacy consumer vì hai queue dùng routing key khác nhau. Khi rollback, cần replay các message external chưa hoàn tất hoặc tạo lại lesson auto-create. Không xóa queue trước khi kiểm tra.

## 6. Verification đã chạy

Baseline trước thay đổi:

- Monolith `mvnw.cmd test`: **26 tests passed, 0 failures, 0 errors**.

Sau thay đổi:

- Monolith `mvnw.cmd test`: **26 tests passed, 0 failures, 0 errors**.
- Worker `mvnw.cmd -f services/dictation-service/pom.xml test`: **BUILD SUCCESS**.

Các warning hiện hữu không phải failure của phase này gồm Mockito dynamic-agent warning, mapper unmapped-property warning và SpringDoc/open-in-view warning.

## 7. Giới hạn có chủ ý của Phase 1

Phase này là bước tách process an toàn, chưa phải database-per-service hoàn chỉnh:

- Vẫn dùng shared filesystem; phase kế tiếp cần object storage.
- Chưa có transactional outbox. `afterCommit` đã tránh race đọc lesson trước commit nhưng process crash sau commit trước khi publish vẫn có thể làm mất job.
- Completion queue cần thêm inbox/idempotency store nếu chạy nhiều worker hoặc replay thường xuyên.
- WebSocket vẫn do monolith sở hữu; worker không truy cập WebSocket.
- RabbitMQ vẫn dùng JSON contract; trước production nên thêm version/schema validation và correlation ID.
- Không nên scale worker trên nhiều host nếu chưa có shared volume/object storage.
- Không nên xóa consumer cũ cho tới khi có parity test, replay test và reconciliation.

## 8. Bước tiếp theo nên làm

1. Thêm transactional outbox cho `DictationVideoDownloadMessage`.
2. Thêm idempotency table theo `lessonId` + event type.
3. Thêm integration test RabbitMQ cho retry, ACK/NACK, DLQ và duplicate completion.
4. Chuyển media sang S3/MinIO/Azure Blob hoặc storage tương đương.
5. Thêm health/readiness và correlation ID.
6. Sau khi parity ổn định mới tách Billing/PayOS.
