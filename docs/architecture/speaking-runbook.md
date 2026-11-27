# Speaking — chuẩn bị và chạy thủ công

Cập nhật 2026-11-24. Đây là hướng dẫn chạy, **không phải bằng chứng end-to-end đã hoạt động**. Không chứa secret hoặc SQL. Agent không chạy test/lint/build nghiệm thu; compilation trước đây chỉ để nạp dev preview v1 được duyệt.

> **Cập nhật Base + WebRTC Gemini:** source mới cần review/migration052–054 và restart được owner duyệt riêng trước khi sử dụng. Chưa thực thi các migration hoặc khởi động backend/worker mới. Đọc [checkpoint hiện tại](speaking-base-webrtc-checkpoint.md) và [worker README](../../services/speaking-agent/README.md) trước các lệnh v1 bên dưới. Realtime mục B phía dưới mô tả **legacy direct WSS**; với WebRTC dùng LiveKit named worker và config ở README, không dùng ephemeral-token/resume WSS cho worker. Model text hiện phải hỗ trợ JSON object response. SDK đã cài với lifecycle scripts tắt; chưa xác minh native audio runtime. Frontend source mới xem ở4201 cần đăng nhập hợp lệ riêng;4200 đang hiển thị bản UI cũ. Không coi runbook này là quyền cho agent chạy SQL/provider/restart.

## 1. Trạng thái bàn giao

- Source nối catalog → consent/setup → READY → start → realtime hoặc turn-based → finish/grace → báo cáo bất đồng bộ → history, correction, word capture và learning activity.
- Báo cáo chỉ dựa transcript; không có điểm phát âm, đánh giá fluency từ audio hoặc CEFR/IELTS chính thức.
- Luyện lại ở report là **ghi tối đa20 giây vào bộ nhớ trình duyệt rồi tự nghe**, không STT/upload/chấm điểm, mất khi rời trang. Âm thanh gốc từ cuộc hội thoại không được lưu để replay.
- Local `MyPC_Tu`: migration040–051 đã áp dụng (043 là hướng dẫn rollback). Có một mẫu A2 café PUBLISHED/v1, ID `48ca0000-0000-4000-8000-000000000001`; chưa có phiên luyện khi bàn giao.
- Preview frontend4200 → gateway8080 → speaking8086: catalog bật; tạo phiên/realtime/turn-based/report tắt; Rabbit listener tắt. Đừng nhầm preview này với cấu hình chạy trả phí.
- Chưa chạy microphone/provider/broker/concurrency thật. Không bật rollout chỉ vì startup thành công.

## 2. Những thứ cần chuẩn bị

### Máy và hạ tầng

- JDK21, Maven wrapper của repo; Node/npm tương thích Angular21 (dự án khai báo npm11.12.1).
- SQL Server1433 và quyền đúng database của từng service. Speaking dùng `tnenglish_speaking`, schema validate; **không đổi sang update để giấu lỗi migration**. Database khác giữ cấu hình hiện có.
- Redis6379 cho API; RabbitMQ5672 cho báo cáo. Quyền declare queue `speaking.report`, `speaking.report.dlq`, publish/consume/confirm.
- Quyền ghi thư mục `uploads/speaking/tts` của process Speaking. Đây là cache audio tổng hợp, không phải audio gốc của learner.
- Chrome/Edge phiên bản mới, microphone, tai nghe, localhost hoặc HTTPS secure context. Không dùng HTTP LAN không bảo mật cho microphone.
- Một learner18+ đang active và một admin. Đăng nhập bình thường qua app; không đưa token vào log/chat.

### Provider — phải có quyền chi tiêu riêng

| Chức năng | Chuẩn bị |
|---|---|
| Realtime | Gemini API key của paid project, model **có hỗ trợ Live/audio và ephemeral token trong project đó** |
| Nhận dạng fallback | Groq key có quyền Whisper; code đang dùng `whisper-large-v3-turbo` |
| Trả lời + report | Paid OpenRouter hoặc OpenAI model tương thích chat completions; không dùng model `:free` |
| Audio fallback | ElevenLabs key + voice ID có quyền sử dụng; code dùng `eleven_multilingual_v2` |

Xác nhận model/voice/quota trong dashboard trước khi bật cờ. Đặt ngân sách/alerts/rate limit tại nhà cung cấp; chúng không mặc nhiên là hard cap. Direct browser WSS **không bảo đảm thu hồi tức thời hay chặn chính xác USD**. Giới hạn app hiện đề xuất1800 giây/ngày, tối đa12 provider attempts/phiên (STT, text, TTS và report dùng chung ledger),24 turn records, answer lease90giây, finish grace10giây. Một vòng fallback voice thường tốn3 attempts; dành ít nhất1 attempt cho report. Lượt thất bại vẫn tiêu attempt. Không tự tăng quota để che lỗi.

Không trích OAuth token của Pi. `cpa`/model6.1 là dự phòng **agent coder hết quota**, không phải fallback runtime của Speaking. Allowlist text hiện **không nhận CPA localhost**. Cần thay adapter/cấu hình có review riêng nếu muốn sử dụng endpoint khác.

## 3. Cấu hình process — không commit giá trị bí mật

Đặt bằng IDE Run Configuration hoặc secret/environment store. Các giá trị không tự nạp từ file `.env` nếu chưa có cơ chế tương ứng. Dùng cấu hình riêng cho từng service, tránh đặt một `SERVER_PORT` chung cho tất cả terminal.

### Speaking8086

- `SPEAKING_DB_URL`, `SPEAKING_DB_USER`, `SPEAKING_DB_PASSWORD`: JDBC SQL Server trỏ đúng `tnenglish_speaking`.
- `JWT_SECRET_KEY`: khớp khóa xác minh của auth/gateway; API có cấu hình `jwt.secret-key`, cần kiểm tra cùng khóa thực tế.
- `AUTH_SERVICE_URL=http://localhost:8083`, `INTERNAL_API_TOKEN`: khớp auth internal token.
- `TOPICS_OWNER_URL=http://localhost:8081`, `TOPICS_INTERNAL_TOKEN`: khớp topic owner nếu author nội dung có topic ID. Mẫu café không có topic IDs.
- `SPEAKING_CATALOG_ENABLED=true`.
- `SPEAKING_NEW_SESSIONS_ENABLED=true` **chỉ trong lần chạy đã duyệt**.
- `SPEAKING_TURN_BASED_ENABLED=true` để có fallback; `SPEAKING_REALTIME_ENABLED=true` để phiên mới ưu tiên realtime. Muốn thử turn-based thuần thì realtime=false trước khi tạo phiên.
- `SPEAKING_REPORTS_ENABLED=true` **trước khi finish/seal**. Phiên seal khi reports=false không tự có report sau khi bật lại.
- `GEMINI_API_KEY`, `SPEAKING_GEMINI_MODEL` (model ID không thêm `models/`, adapter tự thêm).
- `GROQ_API_KEY`.
- `SPEAKING_TEXT_BASE_URL`: đúng `https://openrouter.ai/api/v1` hoặc `https://api.openai.com/v1`; `SPEAKING_TEXT_API_KEY`, `SPEAKING_TEXT_MODEL`.
- `ELEVENLABS_API_KEY`, `SPEAKING_ELEVENLABS_VOICE`.
- `RABBITMQ_HOST`, `RABBITMQ_PORT`, `RABBITMQ_USERNAME`, `RABBITMQ_PASSWORD`.
- `SPRING_RABBITMQ_LISTENER_SIMPLE_AUTO_STARTUP=true` cho report; bỏ override false của preview. Nếu dùng direct run thì không tái dùng temp preview runner vì nó cố tình xóa key/tắt cờ.
- `SPEAKING_DAILY_QUOTA_SECONDS` chỉ đổi khi owner quyết định policy.

### API8081 và gateway

- API: đặt `APP_LEARNING_SPEAKING_URL=http://localhost:8086` và **`APP_LEARNING_SPEAKING_TOKEN` khớp `INTERNAL_API_TOKEN` của Speaking**. Chỉ đặt INTERNAL_API_TOKEN mà bỏ APP_LEARNING_SPEAKING_TOKEN không nối được tracker.
- API/auth và Vocabulary: giữ cấu hình SQL/JWT/internal auth hiện tại hợp lệ. Không reset DB, không in cấu hình vì repo có sẵn giá trị nhạy cảm cần quản lý bên ngoài.
- Gateway: `SPEAKING_SERVICE_URL=http://localhost:8086`. Các service URL khác theo cấu hình đang sử dụng.
- Vocabulary8085 cần chạy để lưu từ. Source SPEAKING đã có trong schema/model; chưa có bằng chứng thao tác lưu từ thật từ phiên Speaking.

## 4. Khởi động — mỗi service một terminal

Các lệnh dưới dành cho **owner ngày mai**, không có nghĩa agent đã chạy tất cả. Giữ các process khỏe đang có; không mở bản trùng cổng. Nếu cần restart, xác định đúng PID/cổng trước. Không chạy test; `-Dmaven.test.skip=true` bỏ cả test compilation.

Từ `C:\tnenglish\be-tnenglish`, cài common một lần để module riêng resolve dependency:

```cmd
mvnw.cmd -pl common -am install -Dmaven.test.skip=true
```

Khởi động SQL Server, Redis và RabbitMQ trước. Sau đó, với cấu hình riêng của từng process:

```cmd
mvnw.cmd -pl services/auth-service spring-boot:run -Dmaven.test.skip=true
mvnw.cmd -pl services/api spring-boot:run -Dmaven.test.skip=true
mvnw.cmd -pl services/vocabulary-service spring-boot:run -Dmaven.test.skip=true
mvnw.cmd -pl services/speaking-service spring-boot:run -Dmaven.test.skip=true
mvnw.cmd -pl gateway spring-boot:run -Dmaven.test.skip=true
```

Mỗi dòng là một terminal độc lập, không chờ terminal service trước thoát. Ports: auth8083, API8081, Vocabulary8085, Speaking8086, gateway8080. Những lệnh này có compilation phục vụ startup, không phải acceptance build. Không dùng `-am spring-boot:run` vì common không phải executable app.

Frontend từ `C:\tnenglish\fe-tnenglish`:

```cmd
npm start -- --port 4200
```

Nếu dependency chưa có, owner cài theo lockfile trước; không cần reinstall trong workspace đang chạy. Mở `http://localhost:4200`.

### Các điểm dừng trước khi bật chi phí

1. Speaking log phải startup8086, JPA validate thành công; không chứa key/transcript/token.
2. Đăng nhập app, `/admin/speaking` đọc operations/catalog qua gateway, không502/401.
3. `/speaking/options` chỉ báo tính năng; admin operations chỉ báo cấu hình không chứng minh key hoạt động.
4. Report cần listener thật và queue/broker sẵn sàng; không chỉ đổi cờ mà quên restart.
5. Không bật new sessions trước khi mode/key/report/quota đã chuẩn bị. Bật cờ không xác minh pháp lý/tuổi thay owner.

## 5. Trình tự chạy thủ công có giới hạn

### A. Fallback voice/text trước

1. Cấu hình fallback+report đầy đủ, realtime=false, new sessions=true; restart **Speaking** với listener bật. Không cần restart auth/API đang khỏe trừ khi vừa sửa env của chúng.
2. Mở café → chọn5phút → xác nhận18+ và consent → tạo → READY → Start. Ghi nhận session ID, không ghi token/key.
3. Ghi một câu ngắn → Stop → STT preview. Sửa chữ nếu cần, xác nhận gửi. Transcript lưu USER/VOICE; AI trả lời rồi TTS phát audio tổng hợp. Có thể autoplay bị chặn; nếu lỗi audio, không gửi lại answer chỉ để nghe lại.
4. Thử1 lượt text, phải ghi rõ TEXT, không coi là bằng chứng nói. Để đủ evidence report cần ít nhất3 lượt USER/VOICE hoặc REALTIME có ít nhất2 từ; giới hạn12 attempts cần tính cả report. Ba voice turns+report thường10 attempts nếu không có retry; không chạy thêm tùy tiện.
5. Sửa learner transcript sau gửi: raw vẫn giữ nguyên; bản sửa là annotation, không tự tính lại báo cáo đã chốt.
6. Finish khi đang ghi phải discard bản ghi chưa gửi, không khởi động STT mới. Phòng dừng mic/audio/tracker; FINISHING → sau grace/scheduler → SCORING → COMPLETED hoặc SCORING_FAILED. Refresh tự động có giới hạn; dùng nút cập nhật khi đã dừng.
7. Report: insufficient có lý do; failed chỉ retry khi máy chủ cho phép, không lặp vô hạn. Đọc nhận xét cùng evidence và giới hạn, không tìm điểm phát âm/CEFR.
8. Chọn evidence → ghi lại local → Stop → Listen; không có request STT/TTS/upload cho lần ghi local. Rời trang phải tắt mic.
9. Lưu từ từ transcript/report qua menu sổ từ; xem Wordlist kiểm source SPEAKING. Xem tiến độ hoạt động; chỉ thời gian active/visible/recent interaction được tracker ghi, không phải spoken-duration authoritative.
10. Sau khi giữ bằng chứng không nhạy cảm, mở History, tiếp tục/xem report và cuối cùng xóa phiên. Xóa trước khi xem/lưu sẽ làm nội dung không còn truy cập được.

### B. Realtime và dự phòng cùng phiên

1. Kết thúc phiên fallback trước; bật Gemini+realtime **và giữ turn-based enabled** để có dự phòng, key/voice/report vẫn hợp lệ. Tạo phiên mới5phút.
2. Start → CONNECTING → setup ACK → LIVE; microphone permission. Nói3 lượt ngắn, nghe partner. Mute/unmute, interruption phải dừng audio queue; transcript không mất lượt learner.
3. Thử mất mạng ngắn rồi reconnect; deadline/quota không gia hạn. Resume handle chỉ thuộc connection/session đã xác minh. Khi không resume được, chuyển theo lượt trong **cùng session**; nếu backend từ chối fallback thì hiện lỗi, không giả TURN_BASED hoạt động.
4. Finish và đi tới report/history như A; đảm bảo âm thanh và mic đã dừng. Realtime telemetry từ client là unverified, không phải hóa đơn.
5. Theo dõi dashboard provider sau mỗi phiên. Không tạo song song nhiều session để kiểm quota khi chưa chốt ngân sách.

### C. Tình huống lỗi — owner tự thực hiện khi được phép

- Từ chối microphone: app có lỗi dễ hiểu, không bỏ track đang sống; text chỉ là dự phòng.
- Mở2tab, cả2Start: tab thứ hai phải bị chặn phiên active; hiện có thể tạo nhiều READY, **exclusive slot được áp ở Start**.
- Rớt mạng lúc gửi answer: gửi lại dùng cùng body/key; không tự tạo yêu cầu mới. Bỏ retry không hủy tác vụ server đã nhận. Reload conversation trước khi quyết định gửi lượt mới.
- Mất broker: job có retry hữu hạn; báo cáo không được vô hạn PENDING mà không biết lý do. Không dùng retry liên tục nếu provider/broker lỗi.
- Xóa/history/report404: không được đọc phiên user khác hoặc khôi phục nội dung đã xóa.

## 6. Khi cần dừng và chẩn đoán

| Triệu chứng | Kiểm tra trước |
|---|---|
|502 qua gateway |8086 startup và `SPEAKING_SERVICE_URL` |
|401/403 app | login/JWT đúng khóa, account active, internal token đúng; không đổi sang permit-all |
|ENTITLEMENT/AUTH_UNAVAILABLE | auth8083, INTERNAL_API_TOKEN khớp, không phải chỉ thiếu model |
|Mic unavailable | HTTPS/localhost, permission, thiết bị, MediaRecorder/AudioWorklet/browser hỗ trợ |
|Gemini setup/token lỗi | model Live thật, quyền paid project, schema/endpoint docs; không in grant/token |
|STT/text/TTS401/403/429 | dừng gọi, kiểm dashboard/key/quota; không tự retry mất phí vô hạn |
|Report pending lâu | listener, Rabbit queue/confirm, outbox lease, budget còn; kiểm metadata không lộ transcript |
|Lưu từ lỗi | Vocabulary8085, auth, source SPEAKING và API routing |
|Activity không ghi | API APP_LEARNING_SPEAKING_TOKEN/URL, visible/focused/recent interaction |
|Quota cạn | dừng;12attempts gồm cả lỗi/report. Không chỉnh ledger trực tiếp |

Tắt `SPEAKING_NEW_SESSIONS_ENABLED` để ngừng phiên mới; tắt realtime/fallback/report khi cần, restart đúng process. Token WSS đã cấp không mất hiệu lực tức thì. Không reset DB hoặc sửa applied migration để xử lý lỗi.

## 7. Những điều không được suy ra từ bàn giao

Không có bằng chứng cuộc gọi Gemini/Groq/text/ElevenLabs, concurrency hay broker recovery đã thành công. Report v1 không phải phát âm/CEFR. Policy retention/quota, quy trình xóa cache/backup và age-compliance production cần owner chốt; giá trị retention trong options không tự chứng minh dữ liệu đã được purge. Muốn hard spending/revoke authoritative cần relay và thiết kế khác, không phải đổi một cờ.

## 8. Tài liệu nhà cung cấp đã đối chiếu

Đối chiếu 2026-11-24, docs/model có thể đổi trước khi chạy:

- https://ai.google.dev/gemini-api/docs/ephemeral-tokens
- https://aistudio.google.com/api-reference/generate-content/create-token
- https://aistudio.google.com/api-reference/live

Raw token REST hiện dùng `POST /v1beta/auth_tokens`, `bidiGenerateContentSetup`; không đổi sang alpha từ search snippet cũ. Realtime input dùng `audio`, không dùng `mediaChunks` deprecated; chờ setup ACK trước audio. Không đặt model mới theo suy đoán; owner xác nhận model khả dụng trong project trả phí.
