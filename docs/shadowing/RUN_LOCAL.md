# Hướng dẫn chạy local TnEnglish backend (máy 8GB RAM)

> Tài liệu gốc của shadowing-service; nay mở rộng cho TOÀN BỘ hệ thống sau khi tách auth-service (xem mục 8).

Chức năng **Shadowing**: nghe câu gốc (bài dictation đã publish) → ghi âm giọng mình → chấm điểm phát âm (Azure nếu có key, fallback Groq Whisper) → xem điểm chi tiết từng từ/phoneme, nghe so sánh A/B, xem lịch sử.

## 1. Kiến trúc

```
FE :4200 ──► Gateway :8080 ──┬── /shadowing/**, /ws-shadow/** ──► shadowing-service :8082 (MỚI)
                            └── /** (còn lại) ────────────────► api :8081
                                                       api ◄── GET /dictation-lessons/sentences/{id} (lấy đề bài)
shadowing-service: RabbitMQ exchange shadowing.exchange (tự publish → tự consume),
                   bảng shadowing_attempts (không FK chéo), uploads/shadowing/, STOMP /ws-shadow
```

## 2. Yêu cầu sẵn có

- SQL Server, Redis, RabbitMQ đang chạy (như khi chạy api).
- `ffmpeg` có trên PATH (hoặc set `FFMPEG_PATH`). Dùng chung ffmpeg với dictation-service.
- Chạy script CSDL: `dbchangelog/010_create_shadowing_attempts.sql` rồi `dbchangelog/017_extract_shadowing_service.sql` (idempotent, chạy nhiều lần được). 017 tạo DB riêng `tnenglish_shadowing`, copy dữ liệu và rename bảng cũ trong `tnenglish` thành `zz_migrated_shadowing_attempts_backup`.
  > `ddl-auto: update` cũng tự tạo bảng, nhưng theo chính sách DB của repo thì bảng PHẢI được tạo bằng script changelog.

## 3. Biến môi trường (tùy chọn)

| Biến | Mặc định | Ý nghĩa |
|---|---|---|
| `AZURE_SPEECH_KEY` | (rỗng) | Key Azure Speech. **Có key** → chấm chuẩn pronunciation assessment (điểm từng từ + từng phoneme, fluency/completeness/prosody). **Rỗng** → tự fallback Groq Whisper (chỉ so khớp từ). Tạo free: portal.azure.com → Create resource → Speech → tier F0 (5h audio/tháng free). |
| `AZURE_SPEECH_REGION` | `southeastasia` | Region của resource Azure Speech. |
| `GROQ_API_KEY` | key hiện có | Whisper fallback (dùng chung key dictation). |
| `SHADOWING_UPLOAD_ROOT` | `./uploads` (tương đối thư mục `be-tnenglish/`) | Gốc thư mục lưu ghi âm (service ghi vào `{root}/shadowing`). Chạy các service từ thư mục `be-tnenglish/` để path tương đối luôn đúng — set biến này thành path tuyệt đối nếu cần vị trí khác. |
| `JWT_SECRET_KEY` | giống api | Secret HS512 — phải trùng api thì FE mới gọi được. |

## 3.1. Code dùng chung từ module `common`

Shadowing-service KHÔNG tự viết Security/WebSocket/exception handler — mọi thứ đến từ
thư viện `tnenglish-common` (module `be-tnenglish/common/`) qua **Spring Boot
auto-configuration**, bật bằng yaml:

```yaml
tnenglish:
  jwt:
    secret-key: ${JWT_SECRET_KEY:...}     # trùng api
  security:
    enabled: true                          # stateless JWT HS512 + permit lists
    permit-all: /error,/ws-shadow,/ws-shadow/**
    permit-get: /shadowing/audio/**
  websocket:
    enabled: true                          # STOMP broker + JWT handshake
    endpoint: /ws-shadow
  exception-handler:
    enabled: true                          # AppException/validation/catch-all chuẩn
```

**Service mới muốn dùng chung chỉ cần**: thêm dependency `com.example:tnenglish-common`
vào pom + vài dòng yaml trên (đổi endpoint/permit theo service) — không viết lại
SecurityConfig/WebSocketConfig nữa. Muốn tự chủ thì bỏ cờ `enabled`, hoặc tự khai báo
bean `SecurityFilterChain` (thư viện tự nhường nhờ `@ConditionalOnMissingBean`).
Lưu ý khi chạy lẻ module bằng `-pl`: install common trước (`./mvnw install -pl common -DskipTests`)
hoặc chạy kèm `-am`.


## 4. Khởi động từng service (có cap heap cho máy 8GB)

Giữ nguyên thứ tự; các lệnh Git Bash từ thư mục `be-tnenglish/`:

```bash
# 1) Gateway (~450MB RSS)
MAVEN_OPTS="-Xmx320m" ./mvnw spring-boot:run -pl gateway

# 2) Api (~800MB RSS)
MAVEN_OPTS="-Xmx640m" ./mvnw spring-boot:run -pl services/api

# 3) Shadowing service (~500MB RSS) — service MỚI, port 8082
MAVEN_OPTS="-Xmx384m" ./mvnw spring-boot:run -pl services/shadowing-service
#   (muốn chấm phoneme bằng Azure: set AZURE_SPEECH_KEY + AZURE_SPEECH_REGION trước lệnh)

# 4) Frontend (~1.2GB)
cd ../fe-tnenglish && npm start
```

**dictation-service KHÔNG cần chạy** trừ khi test import video mới — job shadowing không liên quan worker này. Tắt nó tiết kiệm ~600MB; job video nằm yên trong queue, bật lại xử lý tiếp.

### Gợi ý cap SQL Server (chống ăn RAM)

```sql
EXEC sys.sp_configure 'show advanced options', 1; RECONFIGURE;
EXEC sys.sp_configure 'max server memory (MB)', 1024; RECONFIGURE;
```

### Ngân sách RAM ước tính (8GB)

| Tiến trình | RAM |
|---|---|
| Windows + apps nền | ~2.5-3GB |
| SQL Server (đã cap) | ~1.1GB |
| RabbitMQ + Erlang | ~0.25GB |
| Redis | ~0.05GB |
| gateway (-Xmx320m) | ~0.45GB |
| api (-Xmx640m) | ~0.8GB |
| shadowing-service (-Xmx384m) | ~0.5GB |
| ng serve | ~1.2GB |
| **Tổng** | **≈ 7-7.5GB** ✅ |

## 5. Kiểm thử nhanh (checklist chạy tay)

1. Mở `http://localhost:4200/home/shadowing` → thấy danh sách bài (cùng nguồn với dictation).
2. Chọn bài → trang practice: rail câu, audio player gốc (Space phát), transcript đầy đủ.
3. **R** hoặc nút "Bắt đầu ghi" → level meter nhấp nháy theo giọng nói → dừng.
4. "Gửi chấm điểm" → vài giây sau panel điểm tự cập nhật (qua `/ws-shadow`):
   - Có Azure key: 4 điểm số + word chips + phoneme cho từ yếu.
   - Không key: điểm F1 + chips đúng/thiếu/sai/thừa + dòng "Hệ thống nghe được".
5. Lịch sử bên dưới: phát lại từng bản ghi (A/B với nút "Phát câu"), xóa được.
6. Tắt shadowing-service giữa chừng → submit mới vẫn trả 201 nhưng job nằm queue; bật lại → job được xử lý và FE nhận thông báo (nếu còn mở trang).
7. Queue kiểm tra: `http://localhost:15672` (guest/guest) — exchange `shadowing.exchange`, DLQ `shadowing.scoring.dlq` khi retry 3 lần vẫn lỗi.

## 6. Chạy test

```bash
# Backend (theo chuẩn AGENTS.md + 2 module mới)
cd be-tnenglish
./mvnw test -pl services/api
./mvnw test -pl common
./mvnw test -pl services/shadowing-service

# Frontend
cd fe-tnenglish
npm test -- --watch=false && npm run build
```

## 7. Ghi chú production

- `getUserMedia` (ghi âm mic) **bắt buộc HTTPS** ngoài localhost — khi deploy thật phải có TLS.
- File ghi âm serve công khai qua tên UUID khó đoán (`/shadowing/audio/{uuid}.mp3`) — nhất quán cách `/uploads/**` của api đang dùng. Nâng cấp sau này: chuyển sang endpoint authenticated stream.
- Job dọn dẹp hằng ngày 03:00: xóa bản ghi cũ > 30 ngày, giữ 10 bản mới nhất mỗi câu (config `app.shadowing.retention-days`, `keep-per-sentence`).
- Giới hạn chống lạm dụng: tối đa 120s/bản ghi, 100 bản ghi/user/ngày (`app.shadowing.max-duration-seconds`, `daily-attempt-cap`).
- Token JWT dùng chung secret với api qua env `JWT_SECRET_KEY` — khi rotate key phải đổi cả 2 service.


## 8. AUTH-SERVICE (mới — identity microservice, port 8083)

Tách toàn bộ auth + users sang service riêng (dbchangelog `011_extract_auth_service.sql`, BREAKING):
- DB riêng `tnenglish_auth`: bảng `users` + `refresh_token` (dữ liệu đã dời; bảng cũ trong tnenglish được rename `zz_migrated_*_backup`).
- Cấp JWT HS512 (secret dùng chung mọi service qua `JWT_SECRET_KEY`); OAuth2 Google dời sang đây (redirect qua gateway như cũ).
- api giờ KHÔNG còn bảng users: các bảng domain chỉ giữ cột `user_id`; premium/leaderboard/vocab-gate/admin-stats gọi internal API `http://localhost:8083/internal/users/**` kèm header `X-Internal-Token` (env `INTERNAL_API_TOKEN`, cache 30s phía api).

**Gateway route**: `/auth/**`, `/oauth2/**`, `/login/oauth2/**`, `/users/**`, `/admin/users/**` → :8083 (FE không đổi URL nào).

### Chạy thêm service này

```bash
# 4) Auth service (~500MB RSS) — BẮT BUỘC phải chạy trước khi login
MAVEN_OPTS="-Xmx384m" ./mvnw spring-boot:run -pl services/auth-service
```

Thứ tự đầy đủ: SQL → RabbitMQ/Redis → gateway → api → **auth-service** → shadowing → FE.
Login admin mặc định: `admin@tnenglish.com / Admin123456@`.

### RAM 8GB khi chạy đủ 6 tiến trình

Rất chật. Nguyên tắc: chỉ boot thứ cần dùng —
- Test FE flow thường (login + học): gateway + api + auth + FE (shadowing/dictation tắt được).
- Test shadowing: gateway + api + auth + shadowing + FE (dictation-service tắt).
- Tăng cap SQL Server `max server memory` = 1024MB như mục 7.

### Đã smoke test xác thực (2026-10-25)

Login admin qua gateway :8080 → 200 + JWT (sub/role/tokenType) ✓
GET /users/me (auth) với token → 200 profile ✓
GET /me/leaderboard/weekly (api) → 200, enrich userName từ auth internal API ✓
GET /admin/users với token ADMIN → 200 ✓
Internal API sai X-Internal-Token → 401 ✓


## 9. DICTATION-SERVICE nâng cấp full service (port 8084, DB riêng tnenglish_dictation)

Tách nốt domain dictation khỏi api (dbchangelog `012_extract_dictation_service.sql`, BREAKING):
- **Web + worker chung một JVM** (pattern shadowing): REST `/dictation-lessons/**`, `/admin/dictation-lessons/**` + STOMP `/ws` (FE video-notification giữ nguyên URL) + RabbitMQ consumer tự publish → tự consume.
- DB riêng `tnenglish_dictation`: `dictation_lessons` (category_id giờ là tham chiếu thuần — categories vẫn thuộc api), `dictation_sentences`, `dictation_results`. Bảng cũ trong tnenglish đã rename `zz_migrated_dictation_*_backup`.
- api không còn code dictation; **shadowing-service lấy đề bài từ :8084** (env `DICTATION_SERVICE_URL` — đổi từ api sang dictation-service).
- Gateway: `/dictation-lessons/**`, `/admin/dictation-lessons/**`, `/ws` → :8084.

### Chạy

```bash
MAVEN_OPTS="-Xmx448m" ./mvnw spring-boot:run -pl services/dictation-service
```

### Sơ đồ hệ thống sau tách (7 module)

```
FE :4200 → Gateway :8080
  ├─ /auth/** /oauth2/** /users/** /admin/users/** ....... → auth-service :8083 (DB tnenglish_auth)
  ├─ /dictation-lessons/** /admin/dictation-lessons/** /ws → dictation-service :8084 (DB tnenglish_dictation)
  ├─ /shadowing/** /ws-shadow/** ........................ → shadowing-service :8082 (DB tnenglish_shadowing)
  └─ /** (vocab, premium, categories, activity, admin...) → api :8081 (DB tnenglish)
Service↔Service: api →auth (internal REST + X-Internal-Token); shadowing →dictation (REST public);
             dictation tự publish/consume RabbitMQ; mọi service verify JWT HS512 dùng chung.
```

### Smoke đã verify (2026-10-25)

GET /dictation-lessons qua gateway → 200 (dữ liệu từ DB mới) ✓
GET /dictation-lessons/41/shadowing-content + token → 200 transcript đầy đủ ✓
POST /sentences/337/submit + token → 200 "Chấm điểm thành công" (LCS diff) ✓

> **Lưu ý RAM**: chạy đủ 6 tiến trình backend rất chật trên 8GB — chỉ boot service đang test
> (mục 8). api giờ nhẹ hơn nhiều sau 2 lần tách (không còn users + dictation).


## 10. SHADOWING-SERVICE tách DB riêng (port 8082, DB tnenglish_shadowing)

Hoàn tất bước cuối đã tuyên bố trong `010_create_shadowing_attempts.sql` (dbchangelog `017_extract_shadowing_service.sql`, BREAKING):
- DB riêng `tnenglish_shadowing`, chỉ chứa `shadowing_attempts` (không FK chéo service như trước).
- Bảng cũ trong `tnenglish` đã rename `zz_migrated_shadowing_attempts_backup`, giữ 1 bản để đối chiếu/rollback.
- `application.yaml` của shadowing-service trỏ `databaseName=tnenglish_shadowing`; gateway/route không đổi.
- Sau khi tách: 4 service / 4 DB (api, auth, dictation, shadowing); gateway không có datasource.

### Chạy / kiểm tra

```bash
MAVEN_OPTS="-Xmx384m" ./mvnw spring-boot:run -pl services/shadowing-service
```

- UI shadowing: mở `/home/shadowing`, ghi âm, chấm điểm → ghi vào `tnenglish_shadowing`.
- SQL kiểm tra nhanh:
  ```sql
  SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_attempts;
  SELECT COUNT(*) FROM tnenglish.dbo.zz_migrated_shadowing_attempts_backup;
  ```
- Rollback: dừng shadowing-service → chạy khối rollback ở cuối file `017`, trả `databaseName` về `tnenglish`.

