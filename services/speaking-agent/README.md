# Speaking agent — media plane, disabled by default

Java `services/speaking-service/` owns catalog/versioning, learner ownership, entitlement, sessions, quotas, event receipts and reports. This Node worker owns LiveKit audio + Gemini Live only; it has no DB credentials and does not replace Java business logic.

## Chạy local bằng Docker — không cần cài Node.js trên máy

LiveKit và worker nằm cùng một Docker Compose; **Java Speaking vẫn chạy từ IDE**.
Không dùng launcher trong `%TEMP%` để chạy worker nữa.

Từ thư mục gốc `be-tnenglish`, trong Terminal PowerShell hoặc CMD:

```powershell
# Build image và mở cả LiveKit + worker
.\services\speaking-agent\speaking-docker.cmd up

# Xem trạng thái / log ngắn
.\services\speaking-agent\speaking-docker.cmd status
.\services\speaking-agent\speaking-docker.cmd logs

# Tắt cả hai, không xóa secret hoặc dữ liệu Java
.\services\speaking-agent\speaking-docker.cmd down
```

Docker Desktop phải đang chạy với Linux containers. Sau lần `up` đầu, có thể
Start/Stop cả nhóm **speaking-agent** trong Docker Desktop. Khi sửa source worker,
chạy `up` lại để build image mới; Start trong Docker Desktop không rebuild code.
Không chạy đồng thời worker cũ trên host, tránh hai worker cùng đăng ký agent.

### Cấu hình và secrets

Script chỉ nạp **đường dẫn**, không đọc/in nội dung key. Mặc định dùng thư mục
`.local/secrets/` ngay trong thư mục gốc `be-tnenglish`, gồm:

- `livekit.yaml`: cấu hình LiveKit (`port: 7880`, RTC TCP7881/UDP7882,
  `use_external_ip: false`, `node_ip: 127.0.0.1`).
- `livekit-api-key`, `livekit-api-secret`: phải khớp keys trong `livekit.yaml`.
- `speaking-agent-token`: phải khớp `SPEAKING_AGENT_TOKEN` của Java.
- `gemini-api-key`: Google key được owner cho phép dùng.

Có thể đổi thư mục bằng `TN_SPEAKING_SECRETS_DIR`, hoặc file LiveKit bằng
`TN_LIVEKIT_CONFIG`. `.local/` bị Git bỏ qua; không ghi secret vào source/image/argv.
Compose mounts từng file secret read-only; đây là local file mounts, không phải
kho secrets được mã hóa. Người có quyền Docker vẫn có thể đọc runtime secrets.

Worker chia sẻ network namespace của LiveKit (`network_mode: service:livekit`),
vì cấu hình ICE local quảng bá `127.0.0.1`. Nhờ vậy worker trong Docker và browser
trên host cùng tới được media. Không thay bằng `ws://livekit` trên bridge riêng
mà giữ ICE loopback, vì signaling có thể vào được nhưng media sẽ không kết nối.
Worker không publish cổng riêng. Java trong IDE dùng `ws://localhost:7880`;
worker gọi Java qua `http://host.docker.internal:8086` (Docker Desktop).
Chỉ exception HTTP hostname/port này được opt-in bởi `SPEAKING_ALLOW_DOCKER_HOST`;
những địa chỉ HTTP non-local khác vẫn bị chặn. Không mở firewall ra public.

### Java demo cấu hình trực tiếp trong application.yaml

Theo yêu cầu owner, bản demo hiện điền trực tiếp URL/key/secret/agent token,
model Gemini và cờ realtime/WebRTC/tạo phiên vào
`services/speaking-service/src/main/resources/application.yaml`. Token chủ đề
khớp được điền trong `services/api/src/main/resources/application.yaml`.
Java không còn import `.local/*.properties` hay configtree. Hai file properties
cũ và các `.example` chỉ còn là tham khảo, sửa chúng không đổi cấu hình Java.

**Cảnh báo:** source và JAR Java hiện chứa credential demo thật. Không đăng lên
repo công khai; khi chia sẻ, người nhận dùng chung quota/tài khoản Google.
Đổi/thu hồi key sau demo. Đây không phải cấu hình triển khai production.

Docker vẫn dùng `.local/secrets/` cho LiveKit YAML và worker runtime mounts;
nếu bàn giao demo phải gửi kèm thư mục này qua kênh riêng. Các giá trị LiveKit
key/secret/agent token trong Java phải khớp với Docker.

Sau khi sửa YAML, Build Project và restart API8081 + Speaking8086 trong IDE.
Runtime settings trên Admin vẫn ưu tiên hơn cờ YAML. Reports/turn-based và
provider STT/TTS chưa cấu hình giữ tắt; Topic/Free Talk/rubric số vẫn gated.
API dùng ddl-auto none/init-admin false; Speaking dùng validate.

**Giới hạn:** build container và đăng ký worker không chứng minh audio hai chiều,
Gemini, microphone hay chất lượng đánh giá đã được nghiệm thu. Worker chỉ gọi
Gemini khi nhận một phiên được Java cấp quyền; `up` không tự tạo phiên luyện.
Gemini Free Tier chỉ dùng dữ liệu/giọng dev, không dùng hội thoại learner thật.

## Source layout and pinned dependencies

- `src/agent.ts`: explicitly named dispatch, backend authorization before model use, Gemini session, final transcript delivery, deadline/revocation and cleanup.
- `src/backend.ts`: private HTTP client, per-job worker UUID fencing, bounded in-memory delivery and stable retry payloads.
- Exact direct dependencies: `@livekit/agents@1.10.1`, `@livekit/agents-plugin-google@1.10.1`, `tsx@4.21.0`; commit `package-lock.json`. Browser dependency is `livekit-client@2.25.0` in the existing Angular app.
- Node >=22.16.0. No generated tests or compilation setup was introduced.

Dependencies were installed with owner permission using `npm install --ignore-scripts --no-audit --no-fund`. On local Windows (`node v24.19.0`), native `@livekit/rtc-node` and `@livekit/agents-plugin-google` loaded and connected in a real room job against self-hosted Docker `livekit/livekit-server:v1.9.12` (`docker-compose.livekit.yml`) and `gemini-2.5-flash-native-audio-preview-12-2025`. Local Docker Desktop Linux/amd64 image build and startup were verified on 25/11/2026: native RTC + Google plugin loaded, worker registered with LiveKit, and container → host Java health returned200. This is not a container media-session or production acceptance. Deprecated transitive `fluent-ffmpeg` and `node-domexception` install notices were observed; no npm audit was run.

## Local Docker LiveKit & deployment prerequisites

1. SQL052–056 in `dbchangelog/` have been applied and verified on local dev SQL Server `MyPC_Tu`. For any other environment, review backups and apply sequentially; Hibernate stays `validate`.
2. For local development, `docker-compose.livekit.yml` runs `livekit/livekit-server:v1.9` bound strictly to `127.0.0.1` (`7880` signalling, `7881` ICE/TCP, `7882/udp` ICE/UDP) using a Git-ignored local config (`.local/secrets/livekit.yaml`, overridable via `TN_LIVEKIT_CONFIG`). Java `WebRtcProperties` accepts `ws://localhost` / `ws://127.0.0.1` for local loopback only; all non-loopback deployments require `wss://`, domain TLS, UDP/TURN planning and approved provider project/quotas. Note: Google's Gemini API free tier uses submitted content to improve Google products — use only developer test voice on free tier, never real learner data.
3. Configure the Java service and worker to reach the same LiveKit instance (Docker worker uses loopback in its shared namespace), with matching `LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET`, `SPEAKING_AGENT_NAME` and a dedicated random `SPEAKING_AGENT_TOKEN` of at least32 characters. The agent token is not the general `INTERNAL_API_TOKEN` and is never sent to the learner.
4. Java: `SPEAKING_REALTIME_ENABLED=true`, `SPEAKING_WEBRTC_ENABLED=true`, `SPEAKING_GEMINI_MODEL=<approved Live model>`. New sessions/reports/fallback remain separate explicit flags. Java does not need the long-lived Google key for this media branch.
5. Worker: `SPEAKING_AGENT_ENABLED=true`, `GOOGLE_API_KEY`, and `SPEAKING_SERVICE_URL` pointing directly to private Java8086. HTTPS is required except localhost/127.0.0.1 or the explicitly opted-in Docker Desktop host:8086 described above. Internal APIs must remain inaccessible from the public gateway/network. Load environment with deployment tooling; `.env.example` is not automatically loaded.
6. Configure paid text/STT/TTS separately if fallback/report are enabled. Structured text calls require a chat-completions model supporting `response_format:json_object`. Validate model support before learner use; unsupported schema fails closed, not silently converted to plain text. New Java sessions pin evaluation instructions/model; changing the configured text model blocks their paid text evaluation rather than silently switching providers. Realtime objective progress is not evaluated live by this worker; final assessment stays Java-owned.

Only after explicit spending and startup approval, from this directory:

```cmd
npm start
```

`npm run dev` also starts a paid-capable worker, not a free preview. Do not run either merely to check source. Do not use SDK console/record modes: recording is explicitly disabled in the application session.

## Security and lifecycle

- Join token HS256 is issued by Java with a unique room/identity per connection, microphone publishing only, no publish-data/admin rights, short join expiry and explicit named agent dispatch. Token expiry is **not** a room/session revocation mechanism.
- Worker validates dispatched room binding from `ctx.job.room` before `ctx.connect()`; SDK `ctx.room.name` is undefined before connection. It claims context with a random worker UUID; only that worker may post final evidence/close.
- Browser events are rejected on `livekit-gemini` connections. Only authenticated worker final user/assistant/interrupted-assistant transcript events are accepted. Java validates IDs, sequences, ownership, mode and grace window; retries preserve IDs and text.
- Gemini input/output transcription is enabled; `vad:null` prevents bundled local-inference VAD startup. Provider turn detection remains provider-controlled and needs slow-learner/interruption evaluation.
- Every2 seconds the worker checks Java ownership/active state/config/entitlement/deadline. HTTP timeout1800ms, up to3 attempts with bounded backoff: failure cutoff is **not exactly2 seconds** and provider/SDK teardown may add delay. Deadline is also enforced locally. No strict monetary hard cap is claimed.
- Join wait20seconds; learner-disconnect grace5seconds; disconnect/reconnect and deadline require real-device review. Queue <=100 events, batches<=50, final text<=2000 characters. Overflow/failure stops media and marks partial; queue is not durable across process crash.
- Recording is `false`; application code does not log tokens/transcripts/bodies. Both `npm start` and `npm run dev` pass `--log-level warn` because `@livekit/agents` CLI `dev` defaults to `debug`, at which `@livekit/agents-plugin-google` emits `lk.pii.response` events to stdout. Never run with `debug` logging in environments handling learner speech.
- Stop shares one teardown promise: close provider/session, drain queued transcript, acknowledge completeness, delete room and request job shutdown. Orderly owner session end (`409` from `context` when learner finishes) flushes final events and reports `complete:true` if healthy, letting Java `agentClose` seal `FINISHING` immediately without waiting for recovery grace. Unexpected disconnects/errors mark `PARTIAL`.
- Empty-room guard: in addition to `participantDisconnected`, the 2-second poll verifies `ctx.room.remoteParticipants.has(authorized.participantIdentity)` after session start so a learner who disconnects during worker startup still triggers the 5-second teardown timer.
- On emergency feature disable, context rejects and stops media; authenticated final drain/close remains available while the agent secret is retained. Token rotation removes that grace. Fallback rejects late worker events so they cannot reorder an already-started turn-based answer; the session is marked partial.

## Acceptance boundary

Local handshake verified on self-hosted Docker LiveKit (`1.9.12`) + `gemini-2.5-flash-native-audio-preview-12-2025`: room grant, browser WebRTC connect, named job dispatch, worker context claim/fence, Gemini Live opening reply + `ASSISTANT_TRANSCRIPT_FINAL` persistence in SQL Server, and finish/close room teardown. Live two-way learner microphone speech could not be spoken from Orca's headless browser (`microphone` permission denied); real human mic turn-taking, interruption, NAT/TURN, multi-tab concurrency and report broker E2E remain to be verified. See `../../docs/architecture/speaking-base-webrtc-checkpoint.md`.
