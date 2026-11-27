# Speaking — nghiên cứu WebRTC trên nền đặc tả base

Ngày nghiên cứu: 24/11/2026. **Bản nghiên cứu baseline; các câu “chưa phê duyệt/chưa triển khai” phía dưới mô tả thời điểm nghiên cứu, không phải quyết định hiện tại.**

**Quyết định cập nhật:** chủ dự án chọn **Base + WebRTC Gemini**, triển khai phương án C với **LiveKit Agents Node**, giữ Java Speaking làm business owner. Đã cho phép cài SDK/update lockfiles; chưa cho phép worker/provider trả phí, SQL052–054 hay restart backend mới. Source đã viết nhưng chưa xác minh media runtime. Xem `speaking-base-webrtc-checkpoint.md` và `../../services/speaking-agent/README.md`. Tài liệu này giữ các so sánh/lý do lựa chọn, không thay thế PLAN.md hoặc coi nghiên cứu là nghiệm thu.

## 1. Thứ tự ưu tiên tài liệu

1. `C:/Users/vantu/Downloads/PLAN.md` phiên bản 1.0 là đặc tả sản phẩm base. `preview.html` minh họa UX; `schema.sql` là tham khảo PostgreSQL, không phải migration áp dụng cho dự án.
2. Yêu cầu Admin bổ sung: **chức năng là mục cha**, các trang quản trị là mục con. Với tính năng này, mục cha là **Luyện nói**.
3. `speaking-mvp-codebase-audit.md` ghi hiện trạng và phương án thích nghi source. Các đề xuất A1–B2/shared topics/hoãn dashboard trong audit không tự thay thế yêu cầu base hoặc được coi là đã duyệt.
4. Tài liệu này nghiên cứu transport WebRTC như phương án nâng cấp. Base mục 1 ghi realtime WebRTC/ngắt lời ngoài MVP; mục 10 chọn MediaRecorder/push-to-talk trước. Yêu cầu nghiên cứu chưa đồng nghĩa đưa WebRTC vào MVP.

Giữ đánh số epic **E0–E7 theo PLAN.md** trong lần triển khai sau; các nhóm triển khai gộp trong audit chỉ là cách chia công việc kỹ thuật, không thay backlog gốc.

### Điều cần giữ đúng base

- Roleplay P0; Topic Speaking và Free Talk P1, chưa mở khi pipeline chưa sẵn sàng.
- Lesson identity → draft → immutable published version → session snapshot → turns → assessment.
- Mục tiêu có ID/criteria/required, đánh giá ngữ nghĩa và bằng chứng; không keyword-match như demo.
- Admin tạo bài không phải sửa code; sửa nháp không thay bản learner đang thấy.
- Ownership/RBAC/idempotency/quota/privacy và reuse activity/wordlist không phụ thuộc transport.
- Base mô tả cấp độ A1–C2; source hiện hỗ trợ A1–B2. Đây là khoảng cách cần xử lý hoặc xin duyệt phạm vi pilot, không âm thầm sửa base thành A1–B2.
- Base có danh mục, editor, thống kê và cấu hình. Có thể reuse shared topics làm danh mục nếu semantics/quyền/trạng thái đáp ứng, nhưng phải duyệt mapping; không tự xóa yêu cầu danh mục.
- Rubric là yêu cầu thiết kế; điểm số chỉ mở sau human review theo chính base. WebRTC không tạo ra điểm phát âm hoặc chứng nhận CEFR.

## 2. WebRTC giúp gì cho luyện nói AI?

WebRTC là tập API/protocol truyền media thời gian thực, **không phải AI, STT hay hệ thống chấm nói**. Đầu bên kia có thể là provider hoặc agent server, không bắt buộc là người học khác. Chức năng hiện tại chỉ cần audio; không xin quyền camera hoặc thêm phòng video.

| Khía cạnh | Base nói theo lượt | Hội thoại streaming qua WebSocket | Hội thoại audio qua WebRTC |
|---|---|---|---|
| Hành động | Bấm ghi → dừng → gửi → nghe | Có thể mic liên tục và nhận audio từng phần | Có thể mic liên tục và nghe–nói hai chiều |
| Truyền audio | Upload file/chunk theo lượt | Application đóng gói/đệm PCM hoặc format provider yêu cầu | Media track, codec và RTP do WebRTC stack xử lý |
| Xử lý mất gói/jitter | Tải file/retry; chờ lượt hoàn thành | Application/provider phải phối hợp buffer; TCP có head-of-line blocking | Có cơ chế media thích nghi, jitter buffer và thống kê; không bảo đảm hết lag |
| Ngắt lời | Thường chưa cần | Có thể hỗ trợ nếu provider và application có interruption protocol | Cũng cần VAD/turn detection/cancel/playback sync; WebRTC không tự làm nghiệp vụ này |
| Lưu lượt/mục tiêu | Dễ xác định mốc commit | Phải xử lý partial/final/interrupted | Phải xử lý partial/final/interrupted tương tự |
| Hạ tầng | HTTP + service/provider hiện có | WSS, reconnect, buffer | Signaling + ICE; có thể cần TURN hoặc media platform |

WebRTC có giá trị khi cần trải nghiệm gần cuộc gọi và chất lượng media trên mạng biến động. Không có bằng chứng trong dự án rằng đổi transport sẽ giảm latency tới một con số cụ thể. Model inference, turn detection, STT/TTS, khoảng cách region và moderation đều góp phần vào độ trễ.

## 3. Source hiện có: realtime nhưng chưa WebRTC

Đã gọi GitNexus query ở BE/FE trước khi text search. Query rỗng kèm lỗi FTS DLL/index stale; dùng đọc source có phạm vi thay thế, không coi rỗng là không có luồng.

Các file đã đọc:

- FE `src/app/features/speaking/audio/gemini-live-transport.ts`: `new WebSocket(...)`; gửi `realtimeInput.audio`, PCM16 16 kHz dạng base64; nhận transcript, audio và interruption/resumption events.
- FE `src/app/features/speaking/speaking-session.coordinator.ts`: getUserMedia, AudioWorklet, downsample, phát PCM 24 kHz, reconnect/fallback/heartbeat và sync events về backend.
- BE `services/speaking-service/src/main/java/com/example/tnenglish/speakingservice/integration/ProviderClients.java`: cấp ephemeral token Gemini và trả endpoint WSS/setup.
- BE/FE controllers/API/session đã đối chiếu trong audit: session và catalog tách transport ở một mức nhất định, nhưng field mode hiện là REALTIME/TURN_BASED, chưa phải business mode ROLEPLAY/TOPIC/FREE_TALK.

**Kết luận source:** tuyến audio realtime được xem là browser ↔ Gemini qua WSS, không phải RTCPeerConnection. Không thể chỉ đổi class hoặc URL để biến nó thành WebRTC. Khả năng source có handler interruption cũng không chứng minh barge-in thực tế đã hoạt động đúng.

Đặc biệt, transcript do browser gửi lại backend là dữ liệu client chưa đáng tin cho quyết định quota/đạt mục tiêu. Khi nâng realtime, cần server quan sát provider/agent events độc lập, không chỉ thêm WebRTC vào FE.

## 4. Những điều xác nhận từ tài liệu chính thức

### 4.1. Gemini Live dùng WebSocket

Google mô tả protocol là stateful WSS; audio input PCM16 16 kHz, output PCM16 24 kHz. Có kết nối client trực tiếp bằng ephemeral token hoặc server-to-server. Google giới thiệu partner integrations để dùng WebRTC như LiveKit/Pipecat. [S1, S2]

Vì vậy, “Gemini hỗ trợ trải nghiệm WebRTC qua partner” **không có nghĩa endpoint Gemini Live hiện là WebRTC native**.

### 4.2. OpenAI có WebRTC trực tiếp

Tài liệu OpenAI mô tả browser RTCPeerConnection, audio media track và data channel JSON cho events. Có lựa chọn backend trao đổi SDP bằng project key hoặc cấp client secret tạm thời; API key dài hạn giữ trên server. Server-side sideband có thể theo dõi/điều khiển phiên cùng với audio WebRTC. [S3, S4]

Lưu ý tài liệu công khai đang chứa các nhánh API Live và Realtime với endpoint/lifecycle khác nhau. Không trộn `live/sessions` với `realtime/calls`, không copy model ID từ ví dụ rồi coi là đã được cấp quyền. Nếu chọn provider này, pin đúng API family/SDK/model của tài khoản và xác minh lifecycle, close/hangup, transcript/usage events trước khi code.

OpenAI là **phương án thay provider được nghiên cứu**, không phải quyết định thay Gemini hoặc sử dụng route/model của công cụ coding agent cho ứng dụng.

### 4.3. LiveKit và Pipecat là các cách nối browser với agent

- LiveKit Agents đưa Python/Node.js agent vào room; có Gemini plugin. Browser dùng media transport của LiveKit, agent kết nối Gemini; application vẫn phải quản lý business state. [S5, S6]
- Pipecat có pipeline Gemini Live: client ↔ server bằng WebRTC, server duy trì kết nối Gemini Live. SmallWebRTC là P2P browser ↔ bot server, vẫn cần signaling và cấu hình NAT traversal ở production. “Serverless” trong mô tả transport không có nghĩa ứng dụng AI không cần bot server hoặc không tốn vận hành. [S7, S8]

Không cần dùng đồng thời LiveKit Agents và Pipecat nếu một framework đã đáp ứng pipeline. Không tự thêm cả hai chỉ vì cùng hỗ trợ WebRTC.

### 4.4. ICE, STUN, TURN và bảo mật

- SDP mô tả media/codec; signaling trao đổi offer/answer và ICE theo protocol lựa chọn, có thể dùng HTTP/WSS. [S9, S10]
- STUN hỗ trợ khám phá địa chỉ; TURN relay khi direct path không dùng được. STUN không thay thế TURN trên mọi mạng. [S9]
- Với provider/platform managed, đánh giá hạ tầng ICE/TURN do họ cung cấp trước; **không mặc định phải tự cài coturn**. Nếu tự host P2P, phải có kế hoạch TURN, credentials ngắn hạn, bandwidth và mạng chặn UDP.
- getUserMedia cần secure context và permission. Triển khai production bằng HTTPS; handle permission denied/no device/autoplay. [S11]
- Mã hóa transport không có nghĩa AI provider không nhận nội dung. Với agent xử lý audio, agent/provider phải truy cập được media theo kiến trúc; không quảng cáo E2EE khiến server không đọc được audio khi pipeline thực tế cần đọc nó.

## 5. Ba phương án phù hợp TN English

### A. Base: MediaRecorder + STT → LLM → TTS

```text
Angular mic → HTTPS → Speaking service
                         ├─ STT
                         ├─ LLM + structured feedback validator
                         ├─ TTS (lỗi thì fallback text)
                         └─ SQL Server: turn/progress/usage
```

**Khuyến nghị cho MVP base.** Không thay đổi đề xuất sản phẩm để chạy theo công nghệ. Hoàn thiện versioning/objectives/idempotency trước; đo latency từng stage. Có thể tối ưu streaming từng stage sau, chưa cần WebRTC.

### B. WebRTC trực tiếp tới provider + backend control channel

```text
Angular ───── audio WebRTC ───── provider hỗ trợ native WebRTC
   │                                   │
   └─ HTTPS ─ Speaking service ─ sideband/events
                   │
                SQL Server
```

Phù hợp khi chấp nhận chọn provider native WebRTC và muốn giảm tự quản media infrastructure. Backend giữ quyền tạo session, snapshot, entitlement, quota và xử lý evidence; sideband gắn với provider session do server tạo/kiểm chứng.

Không nhận một provider call ID bất kỳ từ client rồi gắn vào user; phải xác minh association. Không coi token ngắn hạn là cơ chế thu hồi ngay hoặc chặn chi phí tuyệt đối. Phải kiểm tra quyền client được sửa cấu hình và cách server kết thúc phiên của API đã chọn. Backend control không tự đảm bảo từng đoạn âm thanh được kiểm duyệt trước khi user nghe. [S3, S4]

### C. WebRTC tới agent server, giữ Gemini phía sau

```text
Angular ─ WebRTC ─ Media/Agent layer ─ WSS ─ Gemini Live
   │                      │
   └─ HTTPS ─ Speaking service ← authenticated final events
                   │
          SQL Server / quota / report
```

**Phương án ưu tiên nghiên cứu sâu nếu muốn giữ Gemini và đưa WebRTC vào bản nâng cấp.** Dùng LiveKit Agents (Node/Python) hoặc Pipecat (Python) làm media layer; Java Speaking vẫn sở hữu nghiệp vụ, không chuyển DB/auth sang agent.

Đề xuất so sánh thử nghiệm có phạm vi: LiveKit khi muốn managed rooms/media/observability; Pipecat SmallWebRTC khi ưu tiên P2P audio 1:1 và chấp nhận tự vận hành worker/signaling/TURN. Chưa đủ dữ liệu traffic/ngân sách/vùng triển khai để chốt một framework.

Agent lấy lesson snapshot đã pin qua internal authenticated API, không truy cập DB trực tiếp. Event server-to-server phải có token/mTLS hoặc chữ ký, chống replay và ràng buộc session/connection/turn. Quota enforcement và ngắt provider nằm ở server; vẫn có độ trễ settlement và provider billing, không hứa cap USD chính xác.

### So sánh quyết định

| Tiêu chí | A: base HTTP | B: provider WebRTC | C: WebRTC + agent + Gemini |
|---|---|---|---|
| Bám scope MVP gốc | Cao nhất | Thay đổi phạm vi | Thay đổi phạm vi |
| Giữ pipeline theo lượt hiện có | Có | Cần adapter/provider mới | Giữ business, thêm agent |
| Giữ Gemini Live | Không cần realtime; có thể giữ tắt | Không nếu provider khác | Có |
| Hạ tầng mới | Ít | Ít media infra tự host, thêm control lifecycle | Nhiều hơn: agent/media/TURN tùy platform |
| Server thấy transcript đáng tin hơn client echo | Qua pipeline server | Khi sideband/integration được xác minh | Qua agent events được xác thực |
| Provider portability | Tách STT/LLM/TTS | Phụ thuộc protocol provider | Tốt hơn qua adapter, nhưng framework vẫn có chi phí đổi |
| Kết luận | Làm base trước | Chọn nếu duyệt đổi provider | Ưu tiên khi giữ Gemini và thật sự cần WebRTC |

## 6. Contract nghiệp vụ phải giữ khi đổi transport

### Tách ba khái niệm

- `businessMode`: ROLEPLAY / TOPIC / FREE_TALK.
- `interactionMode`: TURN_BASED / LIVE.
- `transport`: HTTP_UPLOAD / PROVIDER_WSS / WEBRTC_DIRECT / WEBRTC_AGENT.

Đây là mô hình logic đề xuất, chưa phải lệnh thêm cột hoặc thay API. Không ghi đè field mode hiện có mà không có kế hoạch tương thích.

### Invariants

1. Backend pin version/nhiệm vụ/roles/objective IDs/prompt/rubric; provider không tự sửa dữ liệu bài.
2. Caption delta chỉ dùng hiển thị. Chỉ final turn được xác thực mới là đầu vào đánh giá và commit progress.
3. Event có sessionId/connection generation/provider item ID/revision/dedupe key. Chọn một writer cho persistence, không để browser và sideband cùng tạo turn.
4. Audio media và data events không mặc định đồng bộ đúng thứ tự. Transcript complete không đồng nghĩa user nghe hết AI.
5. Interrupted assistant turn lưu trạng thái một phần; dừng audio cũ, hủy/ignore job cũ theo generation và đồng bộ context provider theo API cụ thể. Không tính lời AI chưa phát hết như user đã nghe.
6. Goal evaluation có thể chạy tách khỏi fast speech path để không bắt người học chờ một bài phân tích sau mỗi câu; tiến độ UI phải ghi pending trước khi backend xác nhận.
7. Evidence phải gắn turn/transcript revision; uncertainty/silence không sinh achievement. Learner sửa transcript là annotation/provenance riêng.
8. Finish qua backend: ngăn phát sinh work mới, settle/cancel in-flight có kiểm soát, đợi final events trong timeout hữu hạn, đánh dấu partial khi thiếu; không gửi lại toàn bộ đoạn mic sau reconnect vì có thể duplicate và phát sinh chi phí.
9. Fallback LIVE → TURN_BASED phải được backend ACK, tắt mic/media cũ và vô hiệu hóa late events trước khi gửi lượt mới. Không tạo session mới âm thầm hoặc đánh mất history.
10. Study active time, recorded duration, voiced duration, connection duration và provider billable usage là các chỉ số khác nhau. Không dùng getStats audio bytes hay socket uptime thay thế activity ledger.

## 7. Trải nghiệm UI khi có bản realtime sau này

Base vẫn giữ nút ghi/dừng và trạng thái processing/playback. Bản nâng cấp có thể thêm lựa chọn “Hội thoại trực tiếp” chỉ khi backend capability cho phép; không bắt learner hiểu thuật ngữ WebRTC.

- Trạng thái: kiểm tra mic → đang kết nối → đang nghe → AI đang nói → kết nối lại → chuyển sang nói theo lượt hoặc kết thúc.
- Có tắt mic, kết thúc phiên, trạng thái mạng và nút bật âm thanh nếu autoplay bị chặn. Chỉ bật micro liên tục sau consent/start rõ ràng.
- VAD/end-of-turn cần phù hợp người học A1/A2 nói chậm, có khoảng ngập ngừng; không đặt silence threshold quá ngắn chỉ để latency nhìn đẹp. Cho manual push-to-talk khi VAD không phù hợp.
- Transcript phân biệt đang nhận và đã lưu; trạng thái mục tiêu chờ xác nhận/đã đạt, không chạy phần trăm giả.
- Giữ nút mic/kết thúc nhìn thấy ở mobile, bàn phím và screen reader dùng được; không thông báo từng transcript token qua live region.
- Rời trang/kết thúc phải dọn tracks, peer/data channel, playback, timers và audio buffers. Nếu finalization lỗi phải nói rõ dữ liệu nào chưa xác nhận.

### Menu Admin bám base và yêu cầu mục cha

```text
Luyện nói                         ▾
    Bài luyện nói
    Danh mục
    Thống kê
    Cấu hình
```

Đây là IA mục tiêu theo base, không phải khẳng định cả bốn trang đã có. Nếu Danh mục reuse shared topics, quyết định rõ mục con mở một view dùng chung trong ngữ cảnh Speaking hoặc link tới quản lý chung; không dựng taxonomy khác. Các mục chưa triển khai không làm link rỗng.

Trong Cấu hình, WebRTC chỉ là cấu hình vận hành được phân quyền (capabilities/provider/transport/voice/limits/health), không phải mục cha mới hoặc lựa chọn tùy ý của content editor. Không hiện secrets; thay provider phải có audit và không âm thầm đổi phiên đang chạy.

## 8. Lộ trình theo base, không thay bằng project realtime mới

1. **E0:** giữ audit đã có; duyệt khác biệt A1–C2, taxonomy, policies và contract snapshot.
2. **E1–E2:** immutable content/version và một Roleplay theo lượt thật; structured goals/feedback, retry, quota và giữ transcript khi provider lỗi.
3. **E3–E5:** Admin theo IA base, report/history/delete, shared activity và usage/ops; không tạo auth/progress mới.
4. **E6:** chủ dự án nghiệm thu chất lượng, an toàn, UI/thiết bị và chi phí trước pilot.
5. **Sau base, epic realtime riêng:** nếu duyệt thì so sánh B/C, chọn provider/framework, làm prototype audio-only feature-flagged với ngân sách giới hạn. Không gộp vào E7 Topic/Free Talk một cách ngầm định; có thể nâng transport cho Roleplay mà chưa mở thêm business mode.

Prototype chỉ được xem đủ điều kiện đề xuất pilot khi đã có bằng chứng về: join/first audio/response latency, mic permission/autoplay, Wi-Fi/4G và mạng chặn UDP/TURN, người học nói chậm, ngắt lời, headset/Bluetooth, reconnect/two tabs, quota cutoff, late events, finish/report và deletion. Đây là checklist cho lần xác minh được duyệt, không phải các kiểm tra đã chạy.

Đo p50/p95 riêng cho setup, end-of-user-speech → first audible reply, STT/LLM/TTS nếu dùng pipeline, interruption stop latency và report; đo connection failure/fallback, packet loss/jitter/RTT từ `getStats()` khi có, provider usage và media/agent/TURN egress. [S12] Client stats hỗ trợ vận hành, không là nguồn billing đáng tin.

## 9. Chi phí và giới hạn chưa chốt

- Không có benchmark thực hoặc báo giá cho workload TN English trong lượt nghiên cứu này.
- Tổng chi phí phương án C gồm provider + agent compute + media minutes/bandwidth + TURN/egress + quan sát/log storage; phương án B vẫn có provider audio/context usage và backend control/assessment.
- Không mặc định WebRTC rẻ hơn WSS/HTTP. Không tính chi phí bằng phút luyện hiển thị mà bỏ qua silence, context growth, retry/report hoặc provider rounding.
- Cần duyệt region, concurrent sessions, thời lượng, budget, data processing/retention và API/model availability trước khi chọn nhà cung cấp.
- Research không cấp quyền gọi API trả phí, cài framework, tạo service mới, mở port TURN hoặc đổi feature flags.

## 10. Nguồn và giới hạn xác minh

Các nguồn dưới đây là tài liệu công khai chính thức đã truy xuất trong lượt nghiên cứu. Tính năng/model/SDK/endpoint có thể thay đổi; xác minh lại ngay trước triển khai, không coi model ví dụ là lựa chọn đã duyệt.

- **S1 — Google, Live API overview:** https://ai.google.dev/gemini-api/docs/live — protocol WSS, media specs, deployment approaches và partner integrations.
- **S2 — Google, Ephemeral tokens:** https://ai.google.dev/gemini-api/docs/ephemeral-tokens — token cho client-to-server WSS, thời hạn và constraints.
- **S3 — OpenAI, WebRTC:** https://developers.openai.com/api/docs/guides/voice-webrtc?api=realtime — audio tracks, data channel, SDP và credential flows. Trang có nội dung Live/Realtime; phải pin nhánh API đúng khi triển khai.
- **S4 — OpenAI, Server-side controls:** https://platform.openai.com/docs/guides/realtime-server-controls — sideband và giữ business/tool logic ở server; không đồng nghĩa tự động chặn playback.
- **S5 — LiveKit Agents overview:** https://docs.livekit.io/agents/ — agent participants, Python/Node.js, cloud hoặc custom deployment.
- **S6 — LiveKit Gemini integration:** https://docs.livekit.io/agents/models/realtime/plugins/gemini/ — Gemini Live adapter, khác biệt plugin/inference và billing credentials.
- **S7 — Pipecat, Gemini Live:** https://docs.pipecat.ai/guides/features/gemini-live — client WebRTC, server kết nối Gemini.
- **S8 — Pipecat, SmallWebRTC:** https://docs.pipecat.ai/server/services/transport/small-webrtc — P2P tới bot, signaling và ICE/TURN requirements.
- **S9 — MDN, Protocols:** https://developer.mozilla.org/en-US/docs/Web/API/WebRTC_API/Protocols — ICE/STUN/TURN/SDP.
- **S10 — MDN, Connectivity:** https://developer.mozilla.org/en-US/docs/Web/API/WebRTC_API/Connectivity — offer/answer và network candidates.
- **S11 — MDN, getUserMedia:** https://developer.mozilla.org/en-US/docs/Web/API/MediaDevices/getUserMedia — secure context, permission và device failures.
- **S12 — MDN, getStats:** https://developer.mozilla.org/en-US/docs/Web/API/RTCPeerConnection/getStats — connection diagnostics API.

Chỉ đọc source và tài liệu web; chưa chạy UI, microphone, mạng WebRTC, provider, test/lint/build hoặc migration. Không sửa code/runtime. Không suy ra chất lượng AI, latency, độ chính xác mục tiêu hoặc production readiness từ tài liệu của nhà cung cấp.
