# Speaking MVP — Đối chiếu đề xuất với codebase TN English

Ngày rà soát: 24/11/2026. **Đây là audit baseline trước triển khai**, không phải trạng thái source hiện tại.

**Cập nhật quyết định:** chủ dự án đã chọn **Base + WebRTC Gemini** và cho phép cài SDK/update lockfile. Source đã được mở rộng trên Speaking hiện có, chọn LiveKit Agents Node làm media plane, Java vẫn sở hữu nghiệp vụ. Các phương án thu hẹp pilot A1–B2/turn-based-only bên dưới KHÔNG phải scope đã duyệt. Nội dung A1–C2, revision/publication, Admin cha/con, structured evaluation và WebRTC đã được viết nhưng chưa nghiệm thu runtime. Xem `speaking-base-webrtc-checkpoint.md` cho trạng thái thực tế, phần còn thiếu và giới hạn xác minh. SQL052–054 mới chỉ tạo file, chưa chạy. Những bảng “hiện trạng” phía dưới mô tả baseline tại thời điểm audit.

Bổ sung theo yêu cầu bám tài liệu base: `PLAN.md` vẫn là đặc tả sản phẩm gốc; các phương án thu hẹp pilot trong audit là đề xuất chưa duyệt, không thay thế base. Xem [nghiên cứu WebRTC](speaking-webrtc-research.md) để phân biệt base/realtime và các phương án nâng cấp. Đánh số epic E0–E7 theo PLAN; các nhóm kỹ thuật ở mục 6 dưới đây không thay backlog gốc.

## 1. Kết luận

Không tạo module Speaking thứ hai. Tiếp tục phát triển `services/speaking-service/` và frontend `features/speaking/` hiện có.

Ba file đầu vào đã đọc:

- `C:/Users/vantu/Downloads/PLAN.md`: đặc tả sản phẩm; mục 14 yêu cầu audit, mapping, danh sách file và migration plan trước khi triển khai từng epic.
- `C:/Users/vantu/Downloads/preview.html`: prototype localStorage, không thu âm/gọi AI thật. Chỉ tham khảo bố cục và hành trình; không dùng bộ rules nhận diện mục tiêu của demo cho sản phẩm.
- `C:/Users/vantu/Downloads/schema.sql`: PostgreSQL tham khảo, không phù hợp để chạy trực tiếp trên hệ thống SQL Server hiện tại.

Source hiện tại đã có nhiều thành phần nền tảng, nhưng **chưa đáp ứng toàn bộ MVP trong PLAN.md**. Đặc biệt, mục tiêu hiện là danh sách chuỗi, không có đánh giá ngữ nghĩa có cấu trúc; xuất bản chưa có workflow sửa nháp cùng định danh như đề xuất.

Không suy ra rằng luồng thực tế hoạt động đầy đủ chỉ vì có source, migration hoặc checkpoint cũ. Rà soát lần này là đọc source; chưa kiểm tra trình duyệt, microphone, provider, database runtime hay concurrency.

## 2. Kiến trúc thực tế và phần giữ lại

| Thành phần | Source đã đối chiếu | Quyết định |
|---|---|---|
| Speaking service | `services/speaking-service/src/main/resources/application.yaml` | Giữ service riêng port 8086, SQL Server database riêng, Hibernate validate; không chuyển sang modular monolith như gợi ý ban đầu |
| Gateway | `gateway/src/main/java/com/example/tnenglish/gateway/GatewayRoutes.java` | Giữ `/speaking/**`, `/admin/speaking/**`; không tạo gateway/auth khác |
| Auth/RBAC | `speakingservice/security/SpeakingUser.java` | Tái sử dụng JWT `userId`, quyền `ROLE_ADMIN`; quyền chi tiết editor/publisher/ops là phần nâng cấp |
| Catalog | `speakingservice/catalog/CatalogService.java`, `ScenarioEntity.java`, `ScenarioVersionEntity.java` | Dùng scenario như lesson identity; giữ ID và URL hiện có |
| Session | `speakingservice/session/SessionService.java`, `AnswerTransactions.java` | Giữ ownership, start, claim/lease, snapshot, phiên bản hội thoại và recovery; bổ sung có kiểm soát |
| Provider | `speakingservice/integration/ProviderClients.java` | Giữ Groq STT, text adapter, ElevenLabs TTS, Gemini Live; thêm contract có cấu trúc thay vì thay cả stack |
| Quota | `speakingservice/usage/ProviderBudget.java`, reservation/active-slot repositories | Tái sử dụng kiểm soát hiện có; không coi số lần gọi là chi phí tiền thực |
| Report | `speakingservice/assessment/ReportService.java` | Giữ RabbitMQ/outbox/retry; nâng contract báo cáo, không dựng hàng đợi thứ hai |
| Topics | `common/.../topics/TopicOwnerClient.java`, FE `features/admin/services/admin-topics.api.ts` | Ưu tiên chủ đề dùng chung cho phân loại; không tự tạo taxonomy trùng |
| Thời gian học | `services/api/.../learning/LearningActivityController.java`, FE `features/home/services/active-study-tracker.ts` | Giữ ledger/activity hiện có; không cộng thêm thời gian session vào cùng chỉ số |
| Lưu từ | `services/vocabulary-service/.../wordlist/domain/SavedWord.java`, room `WordCaptureDirective` | Giữ nguồn `SPEAKING` và wordlist hiện tại |
| Learner UI | FE `src/app/features/speaking/` | Giữ routes library/detail/room/report/history và sidebar hiện có |
| Admin UI | FE `src/app/features/admin/pages/admin-speaking-page.*` | Nâng từ form đơn giản thành list/editor; giữ admin shell |

Các đường dẫn `speakingservice/...` trong tài liệu này tương đối với `services/speaking-service/src/main/java/com/example/tnenglish/`. FE tương đối với `C:/tnenglish/fe-tnenglish/`.

## 3. Khoảng cách so với PLAN.md

| Yêu cầu | Hiện trạng đọc từ source | Cần bổ sung |
|---|---|---|
| Roleplay MVP | Có tình huống, vai trò, mở đầu; transport REALTIME/TURN_BASED | Chọn turn-based cho pilot; không nhầm transport với mode ROLEPLAY/TOPIC/FREE_TALK |
| Danh mục + filter | Có topic IDs trong draft/version, nhưng learner DTO chưa trả taxonomy; library chưa có search/filter | Dùng shared topics; contract đọc topic metadata và filter search/level/topic |
| CEFR | Catalog và options chỉ A1–B2; schema hiện có cũng giới hạn A1–B2 | Pilot giữ A1–B2; C1/C2 chỉ thêm đồng bộ sau khi có nội dung và quyết định sản phẩm |
| Nội dung bài | Có title/summary/roles/background/opening/goals | Thêm learner brief, thời lượng ước tính, vocab/câu gợi ý, constraints và assessment notes vào cấu hình có version |
| Mục tiêu | `List<String>`; không có stable ID/criteria/required | Thêm objective object và reader tương thích dữ liệu cũ |
| Nháp của bài đã publish | `saveDraft` từ chối PUBLISHED; `clonePublished` tạo ID mới | Sửa nháp cùng scenario ID, learner vẫn đọc published version cũ; clone vẫn là nhân bản bài khác |
| Đồng thời khi publish | Chưa thấy expected draft revision/lock trong CatalogService; version kế tiếp lấy từ publishedVersion | Revision và khóa publish, trả conflict khi editor dùng dữ liệu cũ |
| Ẩn bài | Có archive; chưa có unpublish endpoint | Unpublish chặn phiên mới, không đổi snapshot/phiên cũ |
| Publish validation | Kiểm tra title/opening/level/số goals, chưa bắt buộc đầy đủ vai trò/bối cảnh/criteria | Phân biệt validation lưu nháp với validation publish; kiểm tra shared topics lại khi publish |
| AI trả lời | `converse()` trả plain text giới hạn 500 ký tự | Thêm JSON contract reply/objectiveUpdates/feedback/suggestEnd, validate IDs/evidence/lengths |
| Snapshot | Lưu title/opening/background/learnerRole/goals; goals đang là JSON string nằm trong JSON | Snapshot object đầy đủ; pin partnerRole, objective config, prompt/rubric; legacy reader cho snapshot cũ |
| Vai trò AI | `instruction()` đang đưa learnerRole vào trường `Role`; partnerRole không được pin | Sửa trước pilot để AI đóng đúng vai; không sửa snapshot cũ bằng dữ liệu bài hiện tại |
| STT và retry | `/transcriptions` tách khỏi `/answers`; chỉ answer có durable idempotent claim | Chưa bảo đảm retry STT không gọi lại provider. Cần operation key/hash riêng và provenance liên kết transcript trước khi gọi đó là exactly-once nội bộ |
| Tiến độ mục tiêu | Response answer có assistantText/version, chưa có objective progress | Commit/replay objective updates cùng answer claim, bảo vệ phiên đã kết thúc |
| Final assessment | Feedback plain text; chỉ dùng lượt VOICE/REALTIME; cần ít nhất 3 lượt có từ 2 từ | Structured feedback, insufficient rõ ràng, không suy phát âm từ transcript; không mở điểm rubric trước review giáo viên |
| Quota/usage | Mặc định 1800 giây/ngày; provider ledger cap 12 calls/session | STT + reply + TTS dùng chung cap: thiết kế quota phải tính cả report/retry; chưa phải usage/cost ledger theo stage |
| History/delete | Có history user-scoped và xóa; delete xóa report/outbox và làm rỗng transcript/snapshot | Cần review toàn bộ dữ liệu phụ: claims, cache TTS, resumption handles, backup/provider retention; chưa thể cam kết purge hoàn chỉnh |
| Admin ops | Có trạng thái configured/feature flags; chưa có dashboard usage hay settings write | MVP hiển thị đúng unavailable; thống kê và settings write sau |
| UI nền tảng | Có pages và i18n; library rất tối giản, admin còn native select | Bám DESIGN.md: ng-select, tokens, loading/empty/error/retry, keyboard, mobile; không copy CSS/emoji/orb từ demo |

## 4. Bản cơ bản đề xuất

### Có trong pilot

1. Chỉ Roleplay, turn-based push-to-talk; giữ realtime source nhưng không bật nó cho pilot này.
2. Dùng bài/cấp độ A1–B2 hiện có, shared topics để phân loại. UI dùng từ “Bài luyện nói”; API vẫn `/scenarios` để tương thích.
3. Admin tạo nháp, sửa nháp của bài đã xuất bản, xem trước nội dung, publish/unpublish/archive; revision chống ghi đè.
4. Learner tìm bài, xem nhiệm vụ/vai trò/mục tiêu, đồng ý xử lý dữ liệu/18+, bắt đầu phiên, thu âm, xem transcript, nhận reply và theo dõi mục tiêu.
5. Mục tiêu đánh giá theo ngữ nghĩa và bằng chứng; không dùng keyword match hay so với câu mẫu. Lỗi ngữ pháp nhẹ không tự động làm trượt mục tiêu.
6. Báo cáo cuối phiên có nhận xét dựa trên bằng chứng, lịch sử, retry có giới hạn và xác nhận xóa. Không hiển thị điểm phát âm/CEFR/IELTS hoặc số rubric chưa được kiểm chứng.
7. Tiếp tục dùng activity ledger và wordlist sẵn có. Feature flags các tính năng trả phí giữ tắt cho đến khi được duyệt cấu hình/ngân sách.

### Để giai đoạn sau

Topic Speaking, Free Talk, C1–C2, realtime/interruption nâng cao, chọn nhiều giọng, admin AI sandbox trả phí, rubric số, pronunciation/prosody, phân quyền admin chi tiết, dashboard chi phí, tự cá nhân hóa.

“Xem trước nội dung” không gọi AI và không ghi hoạt động học; không gắn nhãn nó là sandbox hội thoại thật.

### Cấu trúc menu Admin — yêu cầu đã xác nhận

**Chức năng là mục cha**, các phần quản trị thuộc chức năng đó là mục con. Với Speaking, mục cha là **Luyện nói**, không phải “Quản trị nội dung” hoặc “Vận hành”. Tham khảo cách mở/thu gọn và thụt lề trong ảnh chủ dự án cung cấp; không sao chép màu sắc của ảnh, vẫn theo DESIGN.md.

```text
Luyện nói                         ▾
    Bài luyện nói
    Danh mục
    Thống kê
    Cấu hình
```

- **Bài luyện nói:** trang danh sách có tìm kiếm, bộ lọc và trạng thái; từ đây mở tạo mới hoặc editor của từng bài.
- **Thống kê:** trang số liệu tổng hợp, không mặc định cho phép đọc hội thoại riêng tư.
- **Cấu hình:** trang cài đặt và trạng thái vận hành theo quyền; không hiển thị API key.
- **Danh mục:** giữ yêu cầu của base. Phương án reuse shared topics cần được duyệt: mục con có thể mở view dùng chung trong ngữ cảnh Speaking hoặc dẫn tới quản lý chủ đề chung; không tự tạo taxonomy trùng hoặc bỏ yêu cầu danh mục.
- Sơ đồ trên là IA mục tiêu theo base, không khẳng định mọi trang đã có. Thứ tự triển khai theo epic; chưa triển khai thì không làm link rỗng.
- Không đưa “Tạo bài”, “Lưu nháp”, “Xuất bản” thành các mục sidebar: đây là thao tác trong trang danh sách/editor.
- Bấm mục cha để mở/thu gọn. Mỗi mục con tương ứng một trang; trang hiện tại có trạng thái active, khi truy cập trực tiếp trang con thì nhóm cha tự mở. Editor vẫn giữ “Bài luyện nói” active.
- Dùng nút có `aria-expanded` cho mục cha, link có `aria-current="page"` cho mục con; hỗ trợ bàn phím và focus visible. Mục con thụt lề, không thêm tầng menu thứ ba trong MVP.
- MVP chỉ hiện các mục đã có chức năng thực; không hiện Thống kê/Cấu hình như link rỗng hoặc màn giả. Mở rộng từng mục khi epic tương ứng được triển khai.

Đây là đặc tả điều hướng được bổ sung theo yêu cầu, **chưa sửa sidebar hoặc routes hiện có**. Quy tắc chức năng-cha/trang-quản trị-con có thể áp dụng cho các chức năng Admin khác khi được duyệt phạm vi, không tự tái cấu trúc toàn bộ Admin trong công việc Speaking.

## 5. Data và API strategy

### Nguyên tắc tương thích

- Không chạy file PostgreSQL, không rename/drop các bảng hiện hữu, không tạo lại auth/users/progress.
- Giữ `speaking_scenarios`, `speaking_scenario_versions`, `speaking_sessions`, `speaking_turns`, claims/ledger/outbox hiện có.
- Không gộp ROLEPLAY với giá trị transport REALTIME/TURN_BASED. Nếu cần cột business mode, dùng tên riêng và mặc định ROLEPLAY cho nội dung cũ.
- Không FK xuyên database/service tới users hoặc shared topics. Topic IDs do owner xác nhận; session/version phải giữ metadata cần thiết để đọc lịch sử khi topic đổi tên/ẩn.
- Objective cũ dạng chuỗi không có criteria được giáo viên duyệt. Reader vẫn hiển thị được nhưng không tự đánh dấu đã đạt hoặc giả định tiêu chí; yêu cầu admin bổ sung trước khi xuất bản phiên bản hỗ trợ đánh giá mới.
- Với phiên cũ thiếu partnerRole/prompt/rubric: nhận diện legacy/limited evidence; không âm thầm đọc catalog mới để lấp snapshot.

### Các nhóm migration dự kiến — chưa tạo/chạy

Tất cả script thực thi, xác minh và rollback sẽ chỉ nằm trong `dbchangelog/*.sql`, không nằm trong tài liệu Markdown này.

1. **Nội dung/nháp:** thêm cấu hình versioned và draft revision theo thiết kế được duyệt; mở khả năng unpublish mà giữ identity/published version. Chưa cần bảng categories riêng nếu dùng shared topics.
2. **Phiên/mục tiêu:** thêm nơi lưu progress và response feedback có cấu trúc, pin prompt/rubric cần thiết; tương thích snapshot cũ.
3. **Provider operations:** mở rộng operation claim/usage theo stage nếu triển khai STT idempotency và số liệu usage. Không thay cap bằng một con số tùy ý để che thiếu quota design.

Số tiếp theo hiện thấy là 052; phải kiểm tra lại trước khi đặt tên để tránh trùng thay đổi khác. Mỗi script mới cần comment tiếng Việt, guard tồn tại, transaction phù hợp, verification, rollback; không sửa lại 040–051 đã có. Không seed/publish/sửa dữ liệu thật khi chưa có duyệt cụ thể.

### API

- Giữ các endpoint hiện tại trong `SpeakingController` và `AdminSpeakingController`.
- Mở rộng draft DTO với expected revision/config; endpoint publish nhận expected revision; thêm unpublish.
- Mở rộng learner DTO với topic metadata, brief/objectives, vocab, estimated minutes; không trả assessment notes/system constraints không dành cho learner.
- Answer response mở rộng với feedback/progress/suggestEnd; duplicate request phải trả cùng kết quả cấu trúc, không chỉ assistantText.
- Không tạo loạt alias `/lessons`/`assessment` chỉ để giống tài liệu khi FE/BE đã dùng `/scenarios`/`report`.
- Retry STT/TTS là operation riêng; lỗi TTS không rollback reply/goal đã commit. Model output sai schema không được cập nhật goal; cần lưu/hiển thị trạng thái lỗi và retry rõ ràng.

## 6. File dự kiến tác động theo epic

### E1 — Content và publication (ưu tiên đầu tiên)

Backend:
- `catalog/CatalogService.java`, `ScenarioEntity.java`, `ScenarioRepository.java`.
- `catalog/ScenarioVersionEntity.java`, `ScenarioVersionRepository.java`.
- `AdminSpeakingController.java`, `SpeakingController.java`, `SpeakingErrorCode.java`.
- DTO/validator nội dung mới trong `catalog/`, migration mới trong `dbchangelog/`.

Frontend:
- `src/app/features/admin/pages/admin-speaking-page.ts` và `.html` (tách list/editor khi cần, không tách chỉ để đổi tên).
- `src/app/features/admin/services/admin-topics.api.ts` để reuse contract, không sửa module Topics nếu không cần.
- `src/app/features/speaking/speaking.models.ts`, `speaking.api.ts`.
- `src/app/features/speaking/pages/speaking-library-page.*`, `speaking-detail-page.*`.
- Resource Transloco `vi.json`/`en.json` đúng vị trí hiện có.

Exit: lưu nháp không lộ learner; chỉnh nháp không đổi bản published; publish v2 cùng ID; stale revision bị chặn; ẩn bài không xóa history.

### E2 — Một roleplay thật có mục tiêu

Backend: `session/SessionService.java`, `SessionEntity.java`, `AnswerTransactions.java`, `AnswerClaim*`, `TurnEntity.java`, `integration/ProviderClients.java`, validator structured feedback mới; migration phù hợp.

Frontend: `speaking.models.ts`, `speaking.api.ts`, `pages/speaking-room-page.*`; giữ coordinator/audio hiện có, không đổi đường realtime khi chưa cần.

Exit: Ordering coffee chạy được với một transcript không trùng câu mẫu; goal update có evidence; retry không duplicate reply/progress; mất TTS vẫn đọc được reply; kết thúc không nhận commit muộn. Chủ dự án tự viết/chạy kiểm thử; provider walkthrough chỉ khi được duyệt chi phí.

### E3 — Report/history và release gates

Backend: `assessment/ReportService.java`, `ReportEntity.java`, provider usage và deletion/retention theo policy đã duyệt.

Frontend: `pages/speaking-report-page.*`, `speaking-history-page.*`, translations.

Exit: pending/failed/insufficient/ready phân biệt rõ, retry hữu hạn, không chấm phát âm từ text, xóa đúng chính sách. Audit cache/claims/backup phải có kết luận trước khi công bố retention.

## 7. Quyết định cần chủ dự án duyệt

1. **Đã xác nhận trong lượt này:** chủ dự án chọn “Chỉ hoàn thiện tài liệu”. Không triển khai E1–E3, không sửa nghiệp vụ hoặc database. Backlog phía trên dành cho lần duyệt triển khai sau.
2. **Đề xuất cho lần triển khai sau:** giữ Speaking service hiện tại, Roleplay turn-based, A1–B2, taxonomy shared topics, chưa điểm số. Đây là đề xuất chờ duyệt, không phải cấu hình đã áp dụng.
3. Trước pilot thật: xác nhận provider/model/voice, ngân sách được phép, quota và retention; giữ yêu cầu 18+ hiện tại, không tự nới lỏng.
4. Trước mở production: cần human review tiêu chí/feedback, privacy/deletion và nghiệm thu của chủ dự án.

## 8. Giới hạn rà soát và quy trình thực hiện

- Đã gọi GitNexus query trước text search ở cả hai repository. Query rỗng kèm lỗi FTS DLL; index backend chậm 10 commit, frontend chậm 43 commit tại thời điểm xem.
- `context` không tìm thấy CatalogService/AdminSpeakingPage; đã dùng đọc source và reference có phạm vi để đối chiếu, không coi kết quả rỗng là không có caller.
- Khi bắt đầu sửa từng symbol phải chạy impact trong task hiện tại; UNKNOWN cần xác nhận references, HIGH/CRITICAL phải cảnh báo trước khi sửa. Chưa sửa symbol hiện có ở bước E0 này.
- Không tạo/sửa/xóa test; không chạy test, lint, build, không apply SQL, không gọi provider, không khởi động lại dịch vụ.
- Chưa xem UI trong trình duyệt ở lượt audit này. Nhận xét UI là từ template/prototype, không phải bằng chứng responsive/focus hoạt động đúng.
- Không thay thế các runbook/checkpoint cũ bằng tuyên bố đã đạt yêu cầu mới. `speaking-implementation-checkpoint.md` là bàn giao phiên bản trước; tài liệu này xác định delta theo PLAN mới.
