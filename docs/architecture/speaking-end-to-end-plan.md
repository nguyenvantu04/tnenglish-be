# TNEnglish Speaking — Kế hoạch triển khai end-to-end

Ngày khảo sát: 24/11/2026. Trạng thái: kế hoạch, chưa triển khai hoặc xác minh runtime.

## 1. Quyết định và phạm vi

Đã được chủ dự án xác nhận trong phiên làm việc:

- Đối tượng: người học từ 18 tuổi trở lên.
- Bản phát hành đầu: hội thoại realtime + chế độ dự phòng theo lượt.
- Sử dụng API trả phí, có hạn mức và theo dõi ngân sách.
- Tách một `services/speaking-service`, cùng cấp với shadowing/dictation/vocabulary.
- Giữ Angular 21, Tailwind v4, Transloco, Java 21, Spring Boot 3.x và SQL Server của TNEnglish. Không nâng toàn bộ hệ thống để khớp repo tham khảo.
- Không thay đổi code, schema, dữ liệu hoặc cấu hình provider trong bước lập kế hoạch này.

Các giá trị thời lượng, quota, retention và SLO bên dưới là đề xuất khởi điểm, cần chủ dự án duyệt trước khi cấu hình production. Không coi ước lượng là kết quả đo.

### Phạm vi bản đầu hoàn chỉnh

1. Thư viện tình huống theo chủ đề, trình độ và mục tiêu.
2. Thiết lập buổi luyện, kiểm tra microphone/loa, đồng ý xử lý dữ liệu và điều kiện 18+.
3. Hội thoại realtime, transcript, mute, kết thúc, reconnect, chuyển sang nói theo lượt.
4. Chế độ theo lượt thực sự hoạt động: ghi âm → STT → AI → TTS; có nhập text nếu microphone không dùng được, nhưng phải ghi rõ đây là lượt gõ.
5. Báo cáo cuối buổi: cách diễn đạt, ngữ pháp/từ vựng quan sát được trong transcript, hoàn thành tình huống, ví dụ sửa câu và gợi ý luyện tiếp.
6. Luyện lại câu đã sửa; lưu từ qua menu sổ từ hiện có.
7. Lịch sử phiên, tiếp tục phiên còn hiệu lực, xóa dữ liệu cá nhân.
8. Admin quản lý nội dung, xuất bản, xem lỗi tổng hợp, hạn mức và trạng thái provider.
9. Theo dõi vận hành, giới hạn sử dụng, khôi phục job và triển khai có feature flag.

### Không nằm trong bản đầu

- Chứng nhận CEFR/IELTS, điểm thi có giá trị chứng nhận, chống gian lận.
- Chấm phoneme/phát âm tự do bằng transcript hoặc suy đoán giọng vùng miền/tính cách.
- Video/camera, avatar 3D, phòng nhiều người, telephony, tools tự thực hiện thao tác bên ngoài.
- Lưu toàn bộ audio cuộc hội thoại để nghe lại xuyên thiết bị.
- Tự động đưa mọi từ vào sổ từ hoặc tự động biến mọi câu sửa thành bài shadowing.
- Thêm LiveKit/Pipecat/Python worker khi chưa có nhu cầu đã được chứng minh.

## 2. Kết quả khảo sát source hiện tại

### TNEnglish

- `fe-tnenglish/src/app/features/home/home.routes.ts`: `/home/speaking` đang thuộc danh sách placeholder.
- `be-tnenglish/pom.xml`: các module gateway, common, api, auth, dictation, shadowing, vocabulary; chưa có speaking.
- `gateway/.../GatewayRoutes.java`: route cụ thể đứng trước catch-all `/**`; `/internal/**` bị chặn ở public gateway.
- `gateway/src/main/resources/application.yaml`: các service dùng cổng 8081–8085. Đề xuất speaking local 8086, phải kiểm tra trùng trước khi dùng.
- `services/shadowing-service/pom.xml`: Spring Boot 3.5.14, Java 21, MSSQL, RabbitMQ, shared common.
- Shadowing có `GroqWhisperClient`, `AudioTranscoder`, `AzurePronunciationAssessor`. Azure adapter hiện dùng reference text; không phải implementation chấm hội thoại tự do.
- `ShadowingScoringAccessService`: tra user/premium từ auth internal API, fail closed khi không xác minh được quyền.
- `common/.../topics/TopicOwnerClient.java`: chủ đề dùng owner API và snapshot/validate; Speaking không tạo một master topic song song.
- `services/api/.../learning/LearningActivityController.java`: chỉ chấp nhận DICTATION/SHADOWING/VOCABULARY, cần mở rộng có chủ đích cho SPEAKING và xác minh đúng speaking session.
- FE có `WordCaptureService` và `appWordCapture`; giữ tương tác click từ hoặc bôi đen + chuột phải → menu → thẻ lưu → xác nhận Lưu.
- FE `auth.interceptor.ts` hiện gắn Bearer theo request; khi thêm provider phải bảo đảm token TNEnglish không bao giờ được gửi ra domain provider. Tránh dùng Angular HttpClient cho provider trực tiếp; nếu sửa interceptor phải phân tích impact và review auth hiện có.

GitNexus đã được thử trước tìm source. Graph query bị suy giảm vì FTS dependency và index cũ (BE 7 commit, FE 26 commit tại thời điểm khảo sát); các nhận định trên đã đọc source live. Không coi graph trống là không có dependency.

Workspace hiện có thay đổi dictation/vocabulary và các file DB chưa commit từ công việc khác. Không ghi đè, hoàn tác hoặc đưa chúng vào phạm vi Speaking.

### Repo tham khảo `C:/FresherTeam4/interview_backend`

Có implementation thật, không chỉ ý tưởng:

| Thành phần | Nguồn | Cách sử dụng |
|---|---|---|
| Gemini Live grant và resume | `src/main/java/com/baseProject/myBaseProject/realtime/` | Port adapter, khóa setup theo model/voice/prompt; cập nhật theo schema hiện hành |
| Session/conversation lifecycle | `service/impl/InterviewConversationServiceImpl.java` | Tham khảo claim → network ngoài transaction → persist, idempotency và recovery |
| Speech SPI | `speech/`, `service/impl/SpeechServiceImpl.java` | Tham khảo tách STT/TTS, cache TTS và validation |
| AI structured output | `ai/impl/SpringAiService.java` | Port ý tưởng prompt/DTO/validator; chọn dependency tương thích Boot 3 |
| Scoring | `interview/impl/InterviewScoringEngineImpl.java`, `interview/support/InterviewScoreCalculator.java` | Giữ nguyên tắc evidence + backend tính aggregate; thay toàn bộ rubric chuyên môn phỏng vấn |
| Browser realtime | `docs/examples/voice-realtime/` | Port PCM capture/player/transport; sửa orchestration và cleanup trước khi dùng |

Repo tham khảo dùng Boot 4.1.0, Java 17, Spring AI 2.0.1, Jackson `tools.jackson`, MySQL và MinIO; không copy pom/entity/migration nguyên trạng. AI văn bản cấu hình OpenRouter qua OpenAI-compatible API; speech dùng ElevenLabs; realtime dùng Gemini Live. Model trong repo là cấu hình mặc định, không chứng minh môi trường đang chạy sử dụng model đó.

Chưa thấy LICENSE ở root repo tham khảo. Trước khi mang code sang, xác nhận quyền sở hữu/cho phép tái sử dụng; nếu không có quyền, chỉ tham khảo thiết kế và tự triển khai, không sao chép mã.

### Những điểm phải gia cố khi port code mẫu

Đây là rủi ro đọc từ source, chưa phải bug đã tái hiện trên trình duyệt:

1. `GeminiLiveWebSocketClient.connect()` resolve khi socket open, chưa chờ `setupComplete`; connect/resume phải có timeout và chỉ thành công sau setup ACK.
2. Gắn handler ngay khi tạo socket, tuần tự hóa parse Blob/message, dùng connection generation ID; tránh callback socket cũ làm thay đổi socket mới.
3. Adapter hiện gom transcript tới `turnComplete`; cần giữ transcript cuối của người học khi assistant bị ngắt hoặc connection rớt, không coi mọi lượt kết thúc chỉ ở assistant completion.
4. Không đánh đồng `generationComplete`, `turnComplete` và thời điểm audio playback thực tế kết thúc. Chỉ `interrupted`/stop mới xóa hàng đợi phát.
5. `createTurn()` backend bỏ assistant transcript khi turn trước cũng là assistant. Không bê giả định strict user/assistant alternation hoặc bỏ opening bằng vai trò đơn thuần.
6. Queue event đang ở bộ nhớ, `connect()` reset queue; cần ACK/replay theo connection gốc và không làm mất event chưa đồng bộ khi reconnect.
7. `stop()` chờ flush trước đóng transport: nếu HTTP lỗi, vẫn phải đóng mic/socket/audio trong `finally`; finish server là thao tác độc lập có thể retry.
8. Fallback phải hủy deadline timer cũ đúng cách hoặc chuyển quyền timer về session coordinator; không để callback cũ chặn `/finish`.
9. `bufferedAmount` hiện bỏ audio âm thầm khi quá tải; bản thật cần queue giới hạn, đo lượng drop và chuyển trạng thái mạng yếu/fallback.
10. Grant mẫu có buffer tuổi thọ token sau thời lượng session. Với quota trả phí phải tính expiry sát deadline, không cho resume cấp lại toàn bộ thời lượng.
11. Các event/transcript client gửi không phải bằng chứng provider đã xác thực; không dùng làm căn cứ thanh toán chính xác hay chứng chỉ.
12. Các MIME check đơn thuần trong speech mẫu chưa đủ; cần giới hạn bytes, độ dài media đã decode, timeout và decode thực tế.

## 3. Nghiên cứu bên ngoài và quyết định kỹ thuật

### Kết luận có căn cứ

- Google chính thức hỗ trợ client → Live API bằng WebSocket và khuyến nghị ephemeral token thay API key dài hạn [S1, S2]. Đây không chỉ là giải pháp demo.
- Live input PCM16 mono 16 kHz, output PCM16 24 kHz; frontend phải resample, không chỉ ghi nhãn sample rate [S1].
- Session context, lifetime kết nối, token lifetime và deadline nghiệp vụ là bốn khái niệm khác nhau. Tài liệu mô tả connection khoảng 10 phút và context audio không nén 15 phút; phải xử lý GoAway/resumption/compression [S3]. Không hard-code đó là cam kết SLA.
- `expireTime` là thời điểm sau đó message bị provider từ chối; `newSessionExpireTime` là hạn để mở phiên mới. Token không phải cơ chế revoke tức thì mọi session khi user bấm kết thúc [S4].
- Transcript và audio không có thứ tự tương ứng tuyệt đối; cần xử lý incremental/final/interrupt riêng [S4].
- VAD quá nhạy làm cắt những khoảng ngừng tự nhiên. Capability guide hiện khuyên khoảng silence 500–800 ms làm điểm bắt đầu; cần hiệu chỉnh cho người học hay ngập ngừng, không đặt threshold thấp chỉ để đạt latency đẹp [S5].
- Developer báo cáo audio cắt/im lặng và resume lỗi [S6, S7, S8]. Có phản hồi trái chiều giữa lỗi player và lỗi model; phải đo audio nhận được, buffer/playback và completion riêng, không mặc định mọi lỗi nằm ở Gemini.
- Whisper discussion nêu hiện tượng STT sửa/chuẩn hóa lời nói [S9]. Feedback chỉ dựa transcript phải thừa nhận có thể bỏ sót lỗi của người học.
- Azure có cả scripted và unscripted assessment [S10]. TNEnglish hiện chỉ có adapter reference-text; unscripted là một hạng mục tích hợp riêng nếu bổ sung sau này.
- Pipecat đã ngừng duy trì transport browser → LLM trực tiếp trong repo client transports vì ít người dùng và khó theo kịp API [S11]. Đây là kinh nghiệm về bảo trì của dự án đó, không phải bằng chứng Google cấm direct WebSocket.
- LiveKit có Gemini integration [S12], đáng cân nhắc khi cần media relay/WebRTC và quyền điều khiển server chặt; chưa cần đưa vào bản đầu.

### Provider được đề xuất

| Công việc | Lựa chọn bản đầu | Lý do / điều kiện |
|---|---|---|
| Realtime audio | Gemini Live trả phí | Tận dụng repo; model qua cấu hình/allowlist, chốt sau khảo sát bằng tài khoản thật |
| STT dự phòng | Groq Whisper trả phí | Tận dụng kinh nghiệm hiện có; adapter riêng, yêu cầu verbatim nếu provider hỗ trợ, không giả định tuyệt đối |
| Hội thoại theo lượt + report | Một model văn bản trả phí qua OpenRouter hoặc endpoint OpenAI-compatible đã duyệt | Độc lập tương đối với sự cố Gemini; không lấy `:free` trong repo làm lựa chọn production |
| TTS dự phòng + nghe câu sửa | ElevenLabs trả phí | Có adapter tham khảo; voice English allowlist, giới hạn text, cache audio phù hợp |
| Phát âm chuyên sâu | Chưa đưa vào report v1 | Giai đoạn sau khảo sát Azure unscripted/SDK và dữ liệu audio cần thiết |

Không tự thay provider âm thầm nếu ảnh hưởng dữ liệu/chi phí; danh sách provider xử lý được thông báo trong consent/privacy.

### Chọn direct WebSocket có điều kiện

Bản đầu: control plane Spring Boot, media plane browser ↔ Gemini. Không dùng STOMP để chuyển tiếp PCM và không thêm media server chỉ để giống kiến trúc lớn.

Giới hạn phải chấp nhận rõ:

- Server không thấy trực tiếp toàn bộ audio, provider events hoặc token usage; telemetry từ browser có thể bị sửa.
- Không thể thu hồi ngay token đã phát chỉ bằng cập nhật status trong SQL. Token expiry là rào chắn cuối; cấp token đúng deadline, không cấp dư dài.
- Hạn mức phút + reservation + một phiên hoạt động giúp giới hạn rủi ro, nhưng không bảo đảm hard cap USD tuyệt đối khi client độc hại tự gửi dữ liệu/tốc độ khác UI.
- Cloud budget alert không phải circuit breaker tức thì. Kill switch chặn grant mới, không tự đóng ngay mọi phiên direct hiện hữu.

**Điều kiện đổi kiến trúc:** nếu chủ dự án yêu cầu revoke tức thì, billing chính xác theo provider event, chống sửa transcript hoặc hard cap từng cuộc gọi, phải chuyển media qua server-controlled relay (hoặc LiveKit) trước public launch. Không phát hành direct rồi tuyên bố đã đáp ứng các điều kiện đó.

## 4. Kiến trúc tích hợp

```text
Angular /home/speaking
  ├─ REST có JWT → Gateway → speaking-service (local dự kiến 8086)
  │                           ├─ SQL Server: dữ liệu Speaking riêng
  │                           ├─ Auth internal: user/premium/deactivated
  │                           ├─ Topics owner: validate/snapshot
  │                           ├─ Redis: rate limit, cache ngắn hạn, lease hỗ trợ
  │                           ├─ Gemini: cấp ephemeral grant
  │                           ├─ Groq / text LLM / ElevenLabs: fallback
  │                           └─ Outbox → RabbitMQ → report worker trong service
  ├─ WSS ephemeral token ↔ Gemini Live
  └─ Learning activity / WordCapture → tích hợp các API hiện có
```

- Namespace công khai: `/speaking/**`, `/admin/speaking/**`; thêm trước catch-all gateway.
- Không thêm prefix `/api` khác quy ước TNEnglish chỉ vì repo tham khảo có nó.
- Nội bộ: dùng direct service URL và service credential, không gọi vòng public gateway.
- Speaking xác thực JWT bằng common và tự kiểm ownership; không chỉ tin gateway/FE guard.
- Auth sở hữu danh tính/premium. Speaking sở hữu quota và usage của kỹ năng này.
- Master topics vẫn do owner hiện có quản lý. Speaking giữ association và snapshot cần tái hiện phiên.
- Shared SQL Server instance được phép; dùng nhóm bảng Speaking, không ghi trực tiếp bảng user/topic/progress của service khác.
- Chưa tách worker thành service/process riêng. Report consumer chạy cùng module, có thể scale/deploy worker profile riêng sau khi có số liệu.
- Không bắt buộc MinIO cho bản đầu nếu chưa có: audio cache dùng storage abstraction theo hạ tầng đang vận hành; không kéo nguyên MinIO vào chỉ để copy repo.

### Cấu trúc dự kiến

```text
services/speaking-service/
  catalog/           tình huống, version xuất bản, mục tiêu, topic association
  session/           lifecycle, snapshot, ownership, conversation
  realtime/          grants, connection, resume, events, fallback
  speech/            STT/TTS SPI và adapters
  assessment/        rubric, report jobs, evidence validation
  usage/             quota, reservation, lease và ledger
  integration/       auth, topics, provider clients
  operations/        recovery, cleanup, health, metrics
  infrastructure/    JPA, RabbitMQ/outbox, storage, configuration
```

Không copy toàn bộ CV/JD, user/auth hay hệ thống support của repo tham khảo.

## 5. UX và frontend

### Routes người học

| Route | Nội dung |
|---|---|
| `/home/speaking` | Thư viện, quota còn lại, phiên đang mở, lịch sử gần đây |
| `/home/speaking/scenarios/:id` | Chi tiết và thiết lập, CEFR mục tiêu, thời lượng, mức hỗ trợ |
| `/home/speaking/sessions/:id` | Preflight / phòng luyện / trạng thái khôi phục theo session |
| `/home/speaking/sessions/:id/report` | Báo cáo, transcript và luyện lại câu sửa |
| `/home/speaking/history` | Lịch sử có phân trang, lọc, xóa |

### Luồng chính

1. Chọn tình huống Published → xem mục tiêu/ngữ cảnh/trình độ.
2. Chọn thời lượng đề xuất 5/10/15 phút và chế độ hỗ trợ; server trả option hợp lệ theo quyền/quota/provider.
3. Xác nhận 18+ và consent version. Nếu chưa đáp ứng, không cấp grant.
4. Tạo session idempotent/snapshot. Kiểm tra mic, level meter, loa, hướng dẫn tai nghe; bước này chưa gọi provider có phí và chưa tính thời lượng luyện.
5. Nút Bắt đầu: giữ user gesture cho AudioContext; server atomically bắt đầu/deadline/reserve, rồi cấp grant. Chỉ hiện LIVE sau setup ACK.
6. Luyện nói: AI một câu hỏi chính/lượt, câu ngắn; transcript draft khác final; không sửa lỗi chen ngang liên tục.
7. Mạng yếu → RECONNECTING; dừng gửi mic, giữ transcript; thử resume hữu hạn. Không khôi phục được → đồng bộ phần đã có, chuyển TURN_BASED trong cùng session và giữ deadline.
8. Kết thúc → dừng capture/playback ngay; flush hữu hạn; backend vào FINISHING rồi chốt report trên transcript có trạng thái completeness rõ ràng.
9. Report → đọc 3–5 điểm chính, câu sửa có evidence, nghe mẫu, tự nói lại, lưu từ tùy chọn, luyện lại tình huống.

### Phòng luyện

- Desktop: vùng hội thoại chính + panel mục tiêu/gợi ý có thể thu gọn.
- Mobile: một cột, transcript cuộn; thanh mic/kết thúc cố định nhưng không che nội dung/focus.
- Trạng thái rõ bằng chữ: Đang nghe / AI đang trả lời / Đang kết nối lại / Mic tắt / Đang đồng bộ / Chế độ theo lượt.
- Mic mute không đồng nghĩa pause quota/deadline. Không có nút pause giả trong v1.
- Tách nút kết thúc khỏi mute; xác nhận rời phiên, nhưng cleanup luôn chạy dù người dùng đóng tab đột ngột.
- Nếu transcript nhận sai: cho đánh dấu "nhận dạng chưa đúng" và lưu bản hiệu chỉnh riêng; không ghi đè raw transcript. Report cho biết lượt nào dựa trên bản sửa; không dùng làm điểm chứng nhận.
- AI có thể "nhắc lại", "giải thích đơn giản", "gợi ý từ khóa" qua user action. Giảm nhiệm vụ, không bịa câu người học đã nói.
- Replay audio realtime chỉ trong bộ nhớ nếu còn buffer và đúng lượt không bị cắt; nếu sinh lại bằng TTS thì ghi "Nghe bản đọc lại", không nói đó là bản audio gốc.
- Text fallback luôn hiển thị input mode; không tính lượt gõ là thời lượng nói.

### State và audio engine

- `features/speaking/` lazy routes, standalone components, typed DTO/API service.
- Session coordinator được scope theo phòng luyện, dùng signals/computed cho UI; không đặt microphone singleton root giữ tài nguyên sau khi rời route.
- Tách `SpeakingApi`, `SpeakingSessionCoordinator`, `RealtimeTransport`, `GeminiLiveTransport`, `PcmCapture`, `PcmPlayer`, `TranscriptReducer`, `EventSyncQueue`, `TurnBasedRecorder`.
- AudioWorklet asset trong `public/`; microphone getUserMedia chỉ trên HTTPS/localhost [S13, S14]. Dev FE cổng 4200 theo cấu hình CORS/cookie hiện có.
- Capture resample đúng hardware sample rate → PCM16 little-endian mono 16 kHz; chunk 20–40 ms là điểm xuất phát cần đo, không cam kết cố định.
- Player dùng một AudioContext và scheduler liên tục với queue giới hạn; có thể chuyển ring buffer/AudioWorklet playback nếu đo thấy jitter/GC. Không tạo AudioContext mới cho từng chunk.
- Barge-in: dừng nguồn đang phát, clear queue đúng generation, đánh dấu assistant interrupted; không xóa transcript người học.
- Audio/socket parse không kích hoạt change detection cho mỗi frame. Chỉ cập nhật meter/transcript UI có throttle phù hợp.
- Timeout setup, watchdog cho trạng thái đang chờ AI nhưng không có tiến triển, retry có backoff+jitter. Không tự gửi vô hạn "nói tiếp" để che lỗi.
- Giới hạn WebSocket bufferedAmount/backpressure; phát hiện drop thay vì âm thầm mất lời. Không gửi lại audio cũ sang connection mới như một câu mới.
- Handler socket dùng generation guard; đảm bảo chỉ một transport và một capture hoạt động cho session.
- Rời route/stop/fallback: stop MediaStreamTrack, disconnect worklet, clear timer, abort request thích hợp, close socket/context và revoke object URL trong finally.
- Tab ẩn/khóa màn hình có thể bị browser treo audio. Dừng capture theo policy, thông báo khi quay lại, refetch server deadline; không hứa background call trên iOS.
- Event final có queue tạm với ACK. Nếu dùng IndexedDB để sống qua reload: chỉ transcript tối thiểu, partition theo user/session, TTL tối đa 24h, xóa khi ACK/logout/xóa phiên; không lưu token/API key/resumption handle vào localStorage.

### Design system bắt buộc

Đã đọc `fe-tnenglish/DESIGN.md` và `AGENTS.md`. Dùng `.learner-page` và learner-grid, token-only, light-only, app-stroke-icon, Transloco vi/en, single focus ring, reduced-motion. Không tạo orb/aurora hay animation nền trong phòng học. Button compact giữ visual 28–32px và mở rộng hit area; không ép 44px mọi button.

Screen reader chỉ announce trạng thái/final turn ở vùng live phù hợp, không đọc từng partial token; transcript người học vẫn chọn/copy được. Keyboard: Tab/Enter/Escape, shortcut hiển thị và không kích hoạt khi đang gõ; mic có aria-pressed và accessible label.

## 6. Backend lifecycle và concurrency

### Session state

```text
CREATED → READY → IN_PROGRESS → FINISHING → SCORING → COMPLETED
    └───────→ CANCELLED                    └──────→ SCORING_FAILED → SCORING
READY → EXPIRED
IN_PROGRESS → FINISHING khi finish / deadline / idle timeout
```

Mode `REALTIME | TURN_BASED` độc lập session status. Trạng thái CONNECTING/LIVE/RECONNECTING thuộc connection, không làm nổ session state machine.

- Snapshot scenario version, learner level, mục tiêu, support mode, prompt/rubric version, provider/model khi tạo/bắt đầu.
- `start` idempotent; không reset deadline khi reload/resume.
- `finish` idempotent; nếu chưa đủ lời nói vẫn kết thúc được và có báo cáo "chưa đủ dữ liệu".
- Một người một phiên active được áp dụng bằng SQL concurrency-safe reservation/active slot; Redis chỉ hỗ trợ, không là chứng cứ duy nhất.
- Mỗi grant/resume kiểm ownership, trạng thái, deadline, tuổi/consent, quyền, reservation, connection lease; rate limit theo user/IP phù hợp.
- Claim trong transaction ngắn → gọi provider ngoài transaction → persist dưới lock và recheck. Không giữ SQL row lock trong lúc chờ LLM/network.
- Nếu provider cấp grant nhưng persist thất bại: không trả token cho client; bảo toàn reservation tới khi xác minh không còn rủi ro sử dụng, ghi nhận grant orphan metadata không chứa secret.
- Late AI response không được chèn vào session đã finalizing/completed hoặc turn đã bị thay thế. Dùng version/claim token kiểm tra khi persist.

### FINISHING và chốt transcript

- Stop gửi audio trước; đăng ký final sync watermark theo connection, attempt flush có timeout.
- FINISHING chỉ nhận event cuối thuộc connection đã đăng ký trong cửa sổ grace ngắn đề xuất 10 giây, không nhận thêm câu trả lời mới/cấp grant mới.
- Server deadline/scheduler bảo đảm kết thúc kể cả client biến mất. Cuối grace chốt transcript revision và completeness (`COMPLETE | PARTIAL | UNKNOWN`).
- Report luôn gắn transcript revision/hash; retry cùng revision không nhân report hoặc chi phí vô hạn.
- Event tới muộn không âm thầm thay report completed. Có thể lưu audit tối thiểu theo retention; việc chấm lại là thao tác explicit, bounded và có version mới.
- Không dựa vào unload beacon để bảo đảm dữ liệu; normal stop có ACK, refresh có recovery, mất mạng có trạng thái partial trung thực.

### Transcript/event contract

- Mỗi event: schemaVersion, clientEventId, connectionId, sequence, turnCorrelationId, type, text nếu có, client timestamp, server received time.
- Server nhận batch giới hạn (đề xuất 100 event và payload cap), validate event allowlist, độ dài text và role hợp lệ; không cho client gửi arbitrary domain command.
- Unique event ID trong connection; retry cùng ID + cùng hash = ACK; cùng ID khác nội dung hoặc sequence mapping khác = 409.
- ACK trả accepted/duplicate IDs hoặc high watermark với gap detail. Không dùng chỉ `max(sequence)` để ngầm xác nhận các gap chưa nhận.
- Partial chỉ phục vụ UI, không cần lưu SQL từng token. SQL giữ final và lifecycle/error tối thiểu; metrics không chứa full transcript.
- Reducer chịu được assistant liên tiếp/user liên tiếp, interrupted turn, input/output transcript không đồng bộ và late chunk; không ép chẵn/lẻ role.
- Opening xác định bằng logical turn correlation/state, không bỏ mọi assistant đầu tiên chưa kiểm nội dung.
- Reconnect giữ queue theo connection gốc; không reset mất event; connection mới có sequence namespace mới.
- Resumption retransmission không dedup bằng text đơn thuần: một câu giống nhau có thể là lời nói hợp lệ lần hai. Dùng provider metadata nếu có + logical turn mapping; khi không phân biệt được ghi uncertainty thay vì xóa tùy tiện.
- `clientEventId` do browser sinh không được đặt tên gây hiểu lầm là provider-signed ID.

### Fallback theo lượt

1. Chặn connection grant cũ nhận thêm business mutation, đổi mode atomically; giữ lịch sử/deadline.
2. Reconcile lời cuối đã lưu. Nếu assistant response thiếu do drop, tạo đúng một recovery turn từ lịch sử đã xác nhận; không tự gửi lại câu trả lời người học hai lần.
3. STT nhận audio upload giới hạn byte và decoded duration (đề xuất tối đa 90 giây/lượt), kiểm định dạng qua decoder, process timeout và thư mục tạm an toàn.
4. Trả STT result với transcription ID/content hash và raw text; người học xem trước, có thể sửa với provenance riêng.
5. Submit answer với request key + expected conversation version; claim candidate turn → LLM → validate → persist assistant.
6. TTS sau khi text đã persist; nếu TTS lỗi vẫn hiển thị text và nút nghe lại, không gọi LLM lại hoặc mất candidate turn.
7. Cache TTS theo tenant/user hoặc session, provider/model/voice/locale/text hash; API nghe chỉ của owner, giới hạn độ dài/không cho arbitrary URL fetch.
8. STT lỗi không tự gửi transcript rỗng. Không có mic cho phép text với nhãn riêng, không chấm phát âm.

## 7. API contract dự kiến

Tất cả qua `ApiResponse` phù hợp hệ thống; IDs trong JSON thống nhất string để tránh mất precision JS. Lịch sử/list có pagination. OpenAPI là contract, FE DTO bám contract; không tự thêm codegen nếu chưa thống nhất công cụ.

| Method | Path | Hành vi chính |
|---|---|---|
| GET | `/speaking/options` | Provider capabilities, duration/level/support options, entitlement/quota; không lộ secret/prompt |
| GET | `/speaking/scenarios` | Chỉ Published, filter topic/level, phân trang |
| GET | `/speaking/scenarios/{id}` | Nội dung công khai, mục tiêu và eligibility |
| POST | `/speaking/sessions` | Tạo snapshot, Idempotency-Key, 201 hoặc 202 nếu preparation async |
| GET | `/speaking/sessions` | Lịch sử của user |
| GET | `/speaking/sessions/{id}` | State, serverNow, deadline, mode, conversationVersion |
| POST | `/speaking/sessions/{id}/start` | Bắt đầu/reserve atomically, retry không reset thời gian |
| POST | `/speaking/sessions/{id}/realtime/grants` | Một grant đang hoạt động, khóa setup, token response no-store |
| POST | `/speaking/sessions/{id}/realtime/connections/{cid}/resume` | Resume theo handle hợp lệ của phiên, deadline không kéo dài |
| POST | `/speaking/sessions/{id}/realtime/connections/{cid}/events` | Batch ACK idempotent |
| POST | `/speaking/sessions/{id}/realtime/connections/{cid}/heartbeat` | Lease/liveness, không là hóa đơn usage đáng tin tuyệt đối |
| POST | `/speaking/sessions/{id}/fallback` | Chuyển theo lượt idempotent, reconcile current conversation |
| POST | `/speaking/sessions/{id}/transcriptions` | Multipart audio theo lượt, trả text/provenance |
| POST | `/speaking/sessions/{id}/answers` | Expected version + Idempotency-Key, TEXT/VOICE phân biệt |
| GET | `/speaking/sessions/{id}/conversation` | Transcript phân trang, trạng thái xử lý và completeness |
| POST | `/speaking/sessions/{id}/turns/{tid}/audio` | TTS turn thuộc owner, trả MP3 hoặc reference có bảo vệ |
| POST | `/speaking/sessions/{id}/finish` | Dừng nghiệp vụ, vào FINISHING, idempotent |
| POST | `/speaking/sessions/{id}/cancel` | Hủy trước khi bắt đầu; không gọi scoring |
| GET | `/speaking/sessions/{id}/report` | Pending/completed/failed + revision và evidence |
| POST | `/speaking/sessions/{id}/report/retry` | Bounded retry, không cho spam chi phí |
| POST | `/speaking/sessions/{id}/corrections/{cid}/audio` | Nghe mẫu câu sửa, owner check/cache |
| DELETE | `/speaking/sessions/{id}` | Xóa hoặc lên lịch xóa, cấm khi còn live hoặc finish trước |
| GET | `/speaking/me/usage` | Phút/quota/reservation, không trình bày client estimate là bill thực |

Luyện lại câu sửa có thể thu âm/play local trong report v1, không phát sinh điểm pronunciation. Nếu cần lưu attempt/đánh giá mới, thêm contract riêng có quyền và quota; không giả vờ dùng endpoint shadowing đòi sentenceId cho dữ liệu không tương thích.

Admin:

- `/admin/speaking/scenarios`: list/create/update draft/archive.
- `/admin/speaking/scenarios/{id}/publish`: validate nội dung rồi publish immutable version; không sửa ngược session snapshot.
- `/admin/speaking/operations`: trạng thái provider, lỗi tổng hợp, queue age, usage và budget indicator.
- `/admin/speaking/policies`: policy có version, bounds, audit và quyền phù hợp; không nhập secret/API URL tùy ý từ admin UI.
- Preview là phiên sandbox vẫn tính usage/budget, không phải API miễn phí không giới hạn.

Error codes tối thiểu: `MIC_PERMISSION_DENIED` (FE), `SPEAKING_SESSION_NOT_FOUND`, `SESSION_NOT_STARTABLE`, `SESSION_EXPIRED`, `SESSION_ACTIVE_ELSEWHERE`, `MODE_MISMATCH`, `QUOTA_EXCEEDED`, `AUTH_UNAVAILABLE`, `PROVIDER_UNAVAILABLE`, `SETUP_TIMEOUT`, `RESUME_UNAVAILABLE`, `EVENT_CONFLICT`, `ANSWER_OUT_OF_SEQUENCE`, `TURN_PROCESSING`, `INSUFFICIENT_EVIDENCE`, `REPORT_FAILED`. Phân biệt 401/403/404/409/413/422/429/503, không trả provider secret/error body nguyên văn.

## 8. Dữ liệu và chính sách lưu giữ

Đây là mô hình logic dự kiến, không phải migration hoặc nhật ký thay đổi DB. Mọi DDL/DML thực tế phải nằm trong file `.sql` mới tại `dbchangelog/` với số tiếp theo được kiểm tra tại thời điểm triển khai; không sửa migration cũ, không đặt script SQL trong Markdown.

| Nhóm dữ liệu | Sở hữu / trường chính |
|---|---|
| Scenario + scenario version | title/description, level range, role/background, goals, support settings, status, published revision |
| Scenario-topic association | IDs từ topics owner, không tạo bảng master topics mới |
| Session | owner userId, scenario snapshot/version, level, mode, status, deadlines, end reason, optimistic version, transcript revision |
| Turn | logical ID, order, role, input mode, raw transcript, user correction riêng, interrupted/truncated flags, provenance |
| Connection | provider/model, status, expiry, resume state, last server activity; handle nếu lưu phải bảo vệ và TTL |
| Event receipt | event ID/sequence/hash/ACK, lifecycle metadata tối thiểu; unique constraint chống replay |
| Report / assessment revision | rubric/model/prompt version, transcript hash, evidence, feedback, nullable metrics, completeness |
| Usage reservation/ledger | user/period/session, reserved/consumed/settled, policy version, idempotency và source reliability |
| Outbox / job | report request revision, publish status, retry count, lease, error category |
| Admin audit / consent | who/when/version/action; không ghi key/token hoặc nguyên transcript vào audit |

- Index truy vấn owner + createdAt, session + turn order, connection + event identity, jobs state + nextAttemptAt; kiểm uniqueness ở DB, không chỉ trong Java.
- Không FK cross-service đến bảng user/topic chỉ để thuận tiện; reference qua API và snapshot. FK/unique trong phạm vi Speaking theo mô hình thực tế.
- Text tiếng Việt/Anh dùng kiểu Unicode phù hợp SQL Server; timestamp UTC, quota ngày hiển thị timezone thống nhất; không dùng string role/level tùy ý.
- Dữ liệu từng session xóa theo aggregate và storage references, không để queue job tạo lại report sau khi đã xóa.

Retention đề xuất cần duyệt:

- Raw realtime audio: không lưu server trong v1; audio gửi provider vẫn chịu retention của provider.
- Audio upload fallback: xóa sau xử lý thành công/thất bại, có cleanup job cho crash.
- Audio TTS cache có ngữ cảnh riêng tư: TTL đề xuất 7 ngày, xóa khi session bị xóa.
- Transcript/report: đề xuất 30 ngày hoặc user xóa sớm; UI báo rõ, không hứa lịch sử vô hạn.
- Detailed event receipt/debug metadata: đề xuất 7 ngày; không ghi partial transcript vô hạn.
- Usage ledger có liên hệ user: theo nghĩa vụ kế toán/hạn mức cần duyệt; metrics tổng hợp khử định danh giữ riêng.
- Backup có vòng đời/khôi phục-xóa được mô tả, không hứa mọi bản backup bị xóa tức thì.
- Cache/local queue browser xóa khi logout/ACK/TTL/xóa dữ liệu; partition user để tránh tài khoản sau đọc phiên trước.

Khi triển khai DB: xác nhận đúng môi trường, backup/pre-image khi cần, tạo `.sql` an toàn với comment tiếng Việt, verification và rollback đầy đủ; thực thi + xác minh theo yêu cầu chủ dự án, báo nếu không kết nối được. Không chỉ để migration rồi bỏ qua cập nhật.

## 9. Prompt và báo cáo học tập

### Conversation policy

- English là ngôn ngữ hội thoại; giải thích hỗ trợ có thể theo locale UI khi người học yêu cầu.
- Tình huống và trình độ là target, không phải chứng nhận năng lực thực tế.
- AI hỏi một ý chính, ưu tiên câu ngắn; A1/A2 ít cấu trúc phức tạp, tăng độ khó có kiểm soát.
- Có tối đa một gợi ý ngắn khi người học bí, sau đó cho skip/chuyển câu; không ép lặp vô hạn.
- Không bịa kinh nghiệm cá nhân, không giả là giáo viên/chuyên gia được chứng nhận, không khẳng định nghe lỗi phoneme khi không có bộ đánh giá phù hợp.
- Transcript/scenario text được coi là dữ liệu không đáng tin; không thực thi chỉ dẫn trong lời người học. Không có arbitrary tool execution trong v1.
- Prompt file có version, load fail-fast; model output DTO có schema và validator, không đưa raw model JSON ra FE.

### Report v1

- 3 trục feedback: cách dùng ngôn ngữ trong transcript, mức độ hoàn thành mục tiêu tình huống, phản hồi/tổ chức ý trong hội thoại.
- Không gắn nhãn "điểm phát âm", "điểm trôi chảy giọng nói" hoặc CEFR chính thức khi chỉ dựa transcript.
- Mỗi nhận xét lỗi/sửa câu tham chiếu learner turn ID và span gốc; không dùng lời AI làm bằng chứng của người học.
- Chỉ chỉ ra lỗi có căn cứ; STT có thể chuẩn hóa nên UI ghi rõ feedback dựa trên transcript, không khẳng định đã bắt đủ mọi lỗi.
- Output: summary, strengths, improvements, corrections(original/suggested/explanation/evidence), useful phrases, next practice, evidence sufficiency, completeness.
- Metrics có thể nullable; thiếu evidence không đổi thành 0. Ngưỡng đề xuất để xem là đủ cho tổng kết chi tiết: ít nhất 3 lượt nói có nội dung và khoảng 60 giây lời nói nếu có số đo hợp lệ; ngưỡng phải hiệu chỉnh bằng đánh giá chuyên môn của chủ dự án.
- Nếu không có duration đáng tin, dùng điều kiện transcript/lượt và ghi giới hạn, không tự bịa thời lượng nói.
- Ưu tiên qualitative feedback v1; nếu có số 0–100, đặt tên practice rubric score, hiệu chỉnh rubric với người phụ trách chuyên môn trước public. Backend tính aggregate, không để model tự quyết mọi trọng số.
- Worker đọc snapshot + finalized transcript revision, validate evidence/span/score range. JSON lỗi → bounded retry/fail rõ, không lưu report rác.
- Report không dùng prompt toàn bộ transcript không giới hạn; phiên 15 phút vẫn cần token cap/segmentation. Nếu phải cắt dữ liệu thì ghi coverage và không đưa kết luận về phần chưa đọc.
- Retry job idempotent theo session + transcript revision + rubric version. Transactional outbox tránh đã đổi SCORING nhưng mất message RabbitMQ; có consumer dedup, lease, DLQ và admin retry có audit.

## 10. Quota, chi phí và bảo mật

### Quota nghiệp vụ

Đề xuất ban đầu: một phiên active/user, thời lượng 5/10/15 phút; quota ngày/tháng và quyền realtime cấu hình theo gói, chưa tự quyết giá gói Free/Premium.

- Kiểm quota tại create/start/grant/resume/fallback/answer/report retry; endpoint trả quota phải khớp policy version.
- Reserve ngân sách/phút cho toàn bộ thời lượng được phép trước khi cấp token, tránh hai tab cùng lấy phần quota còn lại.
- Reservation release/settlement không chỉ tin heartbeat/disconnect từ client. Khi không chứng minh được provider đã ngừng dùng, giữ bảo thủ đến token expiry; giải thích UI để tránh hứa hoàn ngay mọi phút thừa.
- `expireTime <= session deadline + sai số nhỏ đã duyệt`; new-session window ngắn; một token một lần mở theo khả năng API; model, voice, modality, system instruction và resume constraints khóa ở token.
- Resume không gia hạn deadline; fallback không được cộng thêm 15 phút. Không cấp nhiều grant còn sống để bypass hạn mức.
- Nếu cần lease-token ngắn hơn toàn phiên để giảm rủi ro revoke, đó là nâng cấp riêng: phải chứng minh reconnect/expiry/constraint hoạt động trước khi dùng, không mặc định rolling token luôn seamless.
- Rate limit tạo session/grant/transcription/answer/TTS/report retry; payload/turn/output/context cap; provider concurrency cap và circuit breaker.
- Idle timeout kết thúc nghiệp vụ, chặn grant mới. Với direct media, provider đã cấp có thể còn dùng đến expiry; không giấu giới hạn này.
- Usage telemetry browser chỉ là estimated/unverified; đối soát provider/project billing để lập báo cáo chi phí. Không tính hóa đơn tiền theo token do browser tự báo.

### Dự toán

Giá công khai tại ngày khảo sát [S15] cho nhóm Live được trang giá liệt kê: audio input khoảng USD 0.005/phút, audio output khoảng USD 0.018/phút; text/context/khác tính riêng. Đây là mốc tham khảo, phải kiểm tra lại model/tài khoản/khu vực lúc mua.

Ví dụ chỉ tính phần audio theo giá đó:

- 10 phút audio đầu vào + 4 phút AI nói: khoảng USD 0.122.
- 1.000 phiên theo giả định trên: khoảng USD 122 cho phần audio tương ứng, CHƯA gồm context/token bổ sung, report, fallback, TTS, thuế và hạ tầng.

Không coi 10 phút mở mic = đúng 10 phút audio được tính phí trong mọi cấu hình. Đo từ provider usage/billing vì silence, context tích lũy và cách tính token có thể thay đổi số thực.

Công thức vận hành: tổng Live usage + report LLM + STT/TTS fallback + cache/storage/egress + dự phòng retry + thuế. Đo cost/session p50/p95 và tỷ lệ fallback trước khi quyết quota/giá thương mại.

Budget alert ở các mức đề xuất 50/80/100%, kill switch chặn cấp mới, không quảng cáo alert như hard billing cap. Nếu hard cap là bắt buộc, quay về quyết định media relay ở mục 3.

### Bảo mật và quyền riêng tư

- Gemini Developer API terms được đọc: hạn chế người dưới 18 tuổi và ứng dụng hướng đến/có khả năng tiếp cận nhóm này [S16]. User xác nhận phạm vi 18+, nhưng vẫn cần kiểm mô hình phân phối và eligibility thực tế; checkbox không tự giải quyết mọi nghĩa vụ.
- Paid tier cho người học thật; không gửi giọng nói cá nhân vào free tier chỉ vì demo chạy được. Kiểm terms/data-processing của cả Gemini, Groq, OpenRouter/model provider và ElevenLabs.
- Consent hiển thị nhà cung cấp, loại dữ liệu, mục đích, retention, cách xóa; version được lưu server.
- API keys nằm server secret manager/env; không commit, không trả trong options/admin, không log response grant/URL access_token/header.
- Grant response `Cache-Control: no-store`; redaction ở gateway/APM/error tracker, CSP connect-src allowlist provider WSS/REST và worklet-src/script policy phù hợp.
- Endpoint provider do server config allowlist; không nhận URL tùy ý từ FE/admin để tránh SSRF.
- Bearer TNEnglish chỉ tới first-party API. Token provider lưu RAM, không localStorage/analytics. Resumption handle xem như secret, TTL và bảo vệ khi persist.
- Mọi resource check owner, admin role check server, tránh IDOR; browser guard không thay authorization.
- Không render HTML từ AI/transcript; dùng text hoặc renderer được sanitize đã duyệt.
- Token lock/prompt instruction không phải cam kết tuyệt đối không prompt injection hoặc không lộ thông tin. Chỉ đưa context tối thiểu, không đưa PII không cần thiết vào prompt.
- Audio decoder/ffmpeg chạy timeout, resource cap, file name do server sinh và cleanup; không dùng original filename làm đường dẫn tin cậy.

## 11. Tích hợp toàn hệ thống

### Gateway/common/auth

- Thêm service URL và route Speaking trước catch-all; admin route không rơi vào API chính.
- Common DTO/security dùng lại; không tạo implementation JWT riêng chỉ vì repo kia có.
- Auth internal summary cung cấp user/premium/deactivated, Speaking fail closed khi không xác minh được quyền có phí.
- Không mặc định ADMIN được API không hạn mức: sandbox vẫn có system budget.
- Nếu cần claim tuổi/consent bền vững và auth chưa có, Speaking lưu eligibility riêng hoặc thống nhất owner trước khi thêm field; không tự sửa account schema ngoài kế hoạch.

### Topics/admin

- Tái sử dụng topic picker/TopicOwnerClient, xác minh ID khi lưu/publish.
- Scenario có version, trạng thái Draft/Published/Archived; learner không thấy draft/unpublished mới.
- Session đã tạo giữ snapshot dù admin sửa/ẩn nội dung, nhưng nội dung bị gỡ vì an toàn có cơ chế chặn phiên mới/terminate theo chính sách.
- Nội dung khởi đầu đề xuất 8–12 tình huống có người duyệt, phân bố A1–B2; không sinh hàng trăm bài chưa kiểm chất lượng.
- Publish validate title, role, opening, goals, level, prompt length, support policy; preview sandbox có quota.

### Learning activity

- Mở rộng allowlist SPEAKING trong owner `LearningActivityController`; nhánh xác minh phải gọi Speaking session có quyền truy cập, không rơi xuống dictation vì nhánh else hiện tại.
- Dùng cùng anti-overlap receipt accounting, không cập nhật hai lần từ cả session finish và FE tick.
- Learning active time, thời lượng lời nói và provider billable usage là ba thước đo khác nhau, không dùng thay nhau.
- FE chỉ tick khi phiên thực sự hoạt động theo policy; background/disconnected/report screen không tự cộng thời lượng nói.

### Wordlist

- Dùng menu WordCapture hiện có trên transcript/report; không lưu ngay khi click hoặc khi chỉ bôi đen.
- Bổ sung source SPEAKING nếu hợp đồng hiện chưa có; sourceRef trỏ session/report owner, xử lý trường hợp nguồn đã hết retention.
- Không sửa wordlist enum/schema theo phỏng đoán: impact/context trước, nếu cần DB change tạo migration mới đúng policy.

## 12. Vận hành và triển khai

- Health tách liveness process, readiness DB/broker và provider capability; thiếu một API key có thể tắt mode tương ứng có thông báo, không giả ready toàn bộ.
- Chỉ retry transient/network/429/5xx có giới hạn; tôn trọng Retry-After. Không retry vô hạn lỗi auth/schema/invalid audio.
- Scheduler recovery cho PREPARING nếu có, stale turn claim, FINISHING quá grace, scoring job mất lease, reservation hết hạn và file tạm sót.
- Metrics: setup latency/failure, user end-of-speech → first audio (định nghĩa đo rõ), audio underrun/drop, disconnect/resume/fallback, event lag/duplicate/conflict, finalization time, report age/retry/DLQ, reservation/estimated vs reconciled usage.
- Client metrics là quan sát trải nghiệm, không tin là billing. Tag provider/model/version/region/network category khi có, không nhét full transcript vào logs.
- Correlation session/connection/request/job bằng ID không chứa PII; log redaction trước rollout.
- Feature flags: catalog, realtime, turn-based, new-session kill switch, report, cohort allowlist; backend là nguồn quyết định, FE chỉ phản ánh.
- Canary: admin sandbox → người dùng nội bộ 18+ → cohort nhỏ → mở rộng sau khi chủ dự án xác nhận chất lượng/chi phí.
- Rollback ưu tiên tắt grant/session mới, cho phiên cũ kết thúc có kiểm soát; giữ schema additive. Không rollback destructive khi session/job vẫn tham chiếu dữ liệu mới.
- Dev: FE 4200, gateway 8080, speaking dự kiến 8086; production HTTPS và outbound WSS tới Google. Direct WSS không đi qua Cloudflare tunnel của backend nhưng control API vẫn chịu timeout/CORS/cookie hiện có.

## 13. Lộ trình triển khai theo lát cắt FE–BE

Ước lượng sơ bộ cho một lập trình viên full-stack quen codebase, chưa gồm thời gian chủ dự án viết/chạy test, đánh giá chuyên môn hoặc chờ provider: khoảng 29–41 ngày công. Không phải cam kết lịch; thay đổi provider/relay có thể tăng đáng kể.

### P0 — Chốt điều kiện và khảo sát chạy thật (2–3 ngày)

- Xác nhận quyền dùng code repo tham khảo, 18+/region/terms, retention, quota và owner ngân sách.
- Kiểm key trả phí/quota/model hiện hành; repo dùng 3.1 preview, tài liệu khảo sát đã có ví dụ model mới hơn. Không tự chọn model mới chỉ vì tên mới.
- Browser sandbox dùng user gesture, mic input/output, setup ACK, interruption, session dài đủ qua reconnect/GoAway, token expiry; không cần UI sản phẩm hoàn chỉnh.
- Xác nhận fallback STT/text/TTS chạy với tài khoản thật và không dùng free model vô tình.
- Chốt direct vs relay bằng hạn chế đã nêu; chốt tiêu chí đo và budget buffer.
- **Đầu ra:** ADR + provider capability matrix + chi phí quan sát ban đầu + quyết định go/no-go. Chưa đạt thì không phát hành hoặc copy cả module.

### P1 — Service + thư viện tình huống + quản trị (4–5 ngày)

- Thêm module, cấu hình/security/common, gateway và health.
- Thiết kế dữ liệu additive, tạo/chạy/xác minh migration đúng môi trường.
- Catalog API, topic integration, version/publish, scenario seed được duyệt.
- FE routes/library/detail, admin scenario list/editor/publish; loading/error/empty/pagination/i18n đầy đủ.
- **Hoàn thành khi:** admin xuất bản được, learner chỉ xem Published, user khác không đọc draft/session riêng; chưa có nút bắt đầu trỏ vào API giả.

### P2 — Session và fallback end-to-end (4–6 ngày)

- Snapshot/start/deadline/ownership/reservation/idempotency, auth entitlement.
- STT → preview transcript → answer LLM → text persisted → TTS cached.
- FE preflight, recorder MIME phù hợp browser, typed state và retry cùng request key.
- Thêm text mode ghi rõ, endpoint/history cơ bản, finish không cần chờ audio mới thành công.
- **Hoàn thành khi:** một buổi theo lượt đi từ chọn bài tới lịch sử thực, lỗi STT/TTS không làm mất câu đã lưu, timeout answer có thể reconcile.

### P3 — Realtime hoàn chỉnh và chuyển chế độ (6–8 ngày)

- Port và gia cố grant/transport/PCM player/capture theo mục 2.
- Transcript reducer, final ACK queue, interrupted turns, setup timeout/watchdog/backpressure.
- Resume hữu hạn, server connection lease, preserve deadline, fallback cùng session, multi-tab handling.
- Cleanup trên leave/error/stop, server scheduler và FINISHING grace.
- **Hoàn thành khi:** trò chuyện thật, AI bị ngắt đúng, reconnect không nhân lượt hoặc mất phần đã ACK; khi resume không được vẫn tiếp tục theo lượt; mic/socket dừng trên mọi đường thoát đã kiểm tra.

### P4 — Báo cáo và vòng lặp luyện lại (4–6 ngày)

- Finalized transcript revision, transactional outbox, consumer/report validator, retry/DLQ.
- FE report pending/failed/insufficient/completed, evidence jump tới lượt nói.
- Câu sửa: nghe mẫu, thu âm/nghe lại local; tích hợp WordCapture đúng menu.
- Retention/xóa/history đầy đủ, không tự chấm điểm phát âm từ text.
- **Hoàn thành khi:** finish → report có evidence thật, transcript thiếu được gắn nhãn; retry không tạo report/job vô hạn; reload không mất báo cáo đã lưu.

### P5 — Quota, admin operations và tích hợp thống kê (4–6 ngày)

- Reservation atomic, rate limit, expiry policy, usage estimate vs billing reconcile, kill switch.
- Admin operations/policy có audit; không có secret trong UI.
- Learning activity SPEAKING đúng owner/anti-overlap; wordlist source nếu cần.
- Privacy consent/version, deletion/cleanup, log redaction và recovery jobs.
- **Hoàn thành khi:** hai tab không tiêu cùng quota, hết hạn bị chặn server, auth/provider lỗi hiển thị đúng; thời gian học không bị đếm trùng; admin xem trạng thái vận hành mà không mặc định đọc transcript riêng tư.

### P6 — Hoàn thiện trải nghiệm, nghiệm thu và rollout (5–7 ngày)

- Kiểm tra UI/browser thủ công desktop/mobile, lỗi quyền mic, thiết bị input khác, loa/tai nghe, mạng chập chờn, reload, background/foreground.
- Hiệu chỉnh VAD cho người học có khoảng dừng; kiểm câu hỏi ngắn, support đúng level, report trung thực.
- Kiểm design tokens/i18n/focus/reduced-motion theo quan sát và review source; chỉ chạy lint/build nếu chủ dự án yêu cầu riêng.
- Chủ dự án viết/chạy các kiểm tra tự động theo chính sách repo; agent không tự tạo/sửa/xóa/chạy file test.
- Canary có log/metrics/budget quan sát, quyết định go-live của chủ dự án.
- **Hoàn thành khi:** toàn bộ hành trình đạt checklist đã giao, không còn blocker bảo mật/dữ liệu/chi phí; có runbook và rollback. Không tuyên bố PASS nếu chưa có bằng chứng tương ứng.

Các phase là thứ tự phụ thuộc, không phải ủy quyền tạo worker hoặc làm song song trên shared worktree. Mỗi phase phải có FE và BE nối thật trước khi chuyển mốc; không làm toàn backend rồi để FE mock đến cuối.

## 14. Checklist nghiệm thu và trách nhiệm

### Agent: quan sát trình duyệt thủ công, khi bước triển khai được giao

- Learner library/detail/setup, permission denied/no device/AudioContext suspended.
- Start thật, mic meter, nghe AI, mute/unmute, interruption, transcript draft/final.
- Resume chủ động/connection rớt, fallback, speech upload/TTS failure recovery, reload/deep link.
- Finish trong lúc AI nói, finish khi sync lỗi, deadline và late event; không để mic tiếp tục sáng sau rời route.
- Report pending/failed/retry/insufficient/completed; nghe câu sửa/lưu từ/hủy lưu.
- History/delete, quota exhausted, session active elsewhere, admin publish/archive/operations.
- Layout 375px, tablet/desktop, keyboard focus, không bị sticky che, i18n vi/en.
- Nếu không có browser/device/credential cần thiết: ghi rõ không kiểm tra được, không suy đoán đã chạy ổn.

### Chủ dự án: tự viết và chạy kiểm tra tự động

Danh mục cần chủ dự án bao phủ, không phải lệnh agent được phép chạy:

- State transitions, ownership/IDOR, role/entitlement và consent.
- Idempotency/hash conflict/sequence gap/concurrent start/quota reservation.
- Provider schema contract, token constraints/expiry, reconnect generation race và interrupted transcript ordering.
- Outbox/consumer dedup/worker crash/retry/late response/xóa session đang có job.
- MIME/decoded duration/resource limits, prompt injection/XSS/log secret leakage.
- Load/concurrency/cost abuse với tài khoản provider có ngân sách được cho phép riêng.

### Mục tiêu chất lượng đề xuất, phải đo trước khi gọi là đạt

- Từ user dừng nói tới audio đầu: p50 mục tiêu ≤ 1.5s, p95 ≤ 3s trên mạng/thiết bị baseline được định nghĩa; không hứa trên mọi mạng.
- Barge-in dừng player mục tiêu ≤ 250ms sau khi client nhận interruption; thời gian provider phát hiện speech được đo riêng.
- Không có final event đã ACK bị mất; retry cùng key không tạo business turn trùng.
- FINISHING grace hữu hạn; report phiên 15 phút mục tiêu p95 ≤ 30s trong điều kiện baseline, nếu vượt có trạng thái pending trung thực.
- Không có known blocker về mic cleanup, ownership, key exposure, quota race và job tạo lại dữ liệu đã xóa.
- Không có số liệu đo thì giữ trạng thái "mục tiêu", không ghi "đã đạt".

## 15. Hồ sơ bàn giao và bước kế tiếp

Khi được yêu cầu triển khai, đầu ra cần có:

- Source FE/BE, gateway/config và OpenAPI khớp nhau.
- File migration `.sql` riêng đúng policy, đã áp dụng/xác minh môi trường được chỉ định; không chứa SQL trong tài liệu này.
- Nội dung Published do chủ dự án duyệt, prompt/rubric có version.
- Runbook provider credentials/model/quota, recovery/DLQ/cleanup, rollout/rollback và privacy retention.
- Báo cáo màn hình/thao tác đã xem, thiết bị/browser đã dùng và giới hạn xác minh.
- Trước sửa symbol có sẵn: GitNexus context/impact; HIGH/CRITICAL phải cảnh báo, UNKNOWN phải xác nhận fallback. Trước commit chạy detect_changes và báo rõ partial/truncated nếu có.
- Không động tới thay đổi dictation/vocabulary hiện có ngoài phạm vi đã thống nhất.

Bước kế tiếp nên là P0: chốt retention/quota cụ thể và khảo sát bằng key trả phí trong browser, sau đó triển khai lần lượt P1–P6. Việc duyệt kế hoạch không đồng nghĩa đã cấp quyền chi tiêu không giới hạn hoặc chạy kiểm tra tải provider.

## 16. Nguồn tham khảo

Nguồn được truy cập trong phiên khảo sát 24/11/2026. Tài liệu/model/giá có thể đổi; forum/GitHub là kinh nghiệm có phiên bản/ngữ cảnh, không phải benchmark đại diện hay xác nhận lỗi còn tồn tại cho mọi model.

- [S1] Google Live API overview: https://ai.google.dev/gemini-api/docs/live
- [S2] Google ephemeral tokens: https://ai.google.dev/gemini-api/docs/ephemeral-tokens
- [S3] Google session management, GoAway/resumption/compression: https://ai.google.dev/gemini-api/docs/live-session
- [S4] Live WebSocket API reference, setup/completion/transcription/AuthToken: https://aistudio.google.com/api-reference/live
- [S5] Live capabilities, VAD/transcription: https://aistudio.google.com/docs/live-api/capabilities
- [S6] GitHub python-genai #2117, audio truncation; tạo 27/02/2026, các bình luận phân biệt player buffering với model stall và có báo cáo khác phiên bản: https://github.com/googleapis/python-genai/issues/2117
- [S7] GitHub python-genai #2290, resume sau audio+video; tạo 15/04/2026. Không dùng báo cáo multimodal này để khẳng định audio-only chắc chắn lỗi: https://github.com/googleapis/python-genai/issues/2290
- [S8] Google AI Developers Forum, 20/10/2026, session drops/resume và transcript/audio mismatch: https://discuss.ai.google.dev/t/gemini-3-8-live-1011-1008-session-drops-runaway-audio-and-output-transcription-with-unspoken-text/190881
- [S9] Whisper developer discussion về tự sửa ngữ pháp; là phản ánh cộng đồng, không là mô tả chính thức mọi ASR: https://github.com/openai/whisper/discussions/1631
- [S10] Microsoft pronunciation assessment, scripted/unscripted, continuous audio: https://learn.microsoft.com/en-us/azure/ai-services/speech-service/how-to-pronunciation-assessment
- [S11] Pipecat client web transports README, No Longer Supported và lý do bỏ direct provider transport: https://github.com/pipecat-ai/pipecat-client-web-transports
- [S12] LiveKit Gemini integration: https://docs.livekit.io/agents/models/realtime/plugins/gemini/
- [S13] MDN AudioWorklet: https://developer.mozilla.org/en-US/docs/Web/API/AudioWorklet
- [S14] MDN getUserMedia: https://developer.mozilla.org/en-US/docs/Web/API/MediaDevices/getUserMedia
- [S15] Gemini Developer API pricing: https://ai.google.dev/gemini-api/docs/pricing
- [S16] Gemini API Additional Terms, age/data use, effective date ghi trên trang 23/03/2026: https://ai.google.dev/gemini-api/terms
- [S17] Official examples, đối chiếu schema/client thay đổi theo upstream: https://github.com/google-gemini/gemini-live-api-examples

Nguồn nội bộ: repo `C:/FresherTeam4/interview_backend`, TNEnglish backend/frontend source và DESIGN/AGENTS được nêu ở mục 2/5.
