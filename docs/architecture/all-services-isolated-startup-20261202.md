# Build và startup cô lập toàn bộ service, 2026-12-02

## Quyền thực hiện và ranh giới

Sau checkpoint source-only16:15Z, owner chọn **build và chạy cô lập**. Lượt này compile/package production source, build image, khởi tạo tám DB mới và khởi động stack riêng. Không chuyển traffic, thay container cũ, dùng DB/media cũ hoặc triển khai production.

- Prefix tài nguyên mới: `tnenglish-single-20261202`.
- Nhãn sở hữu: `tnenglish.task=service-consolidation-smoke` và `tnenglish.run=all-services-20261202T1803`. Nhãn task chung không cho phép sửa tài nguyên lịch sử.
- SQL, Redis, Rabbit, media/private-media và LiveKit đều riêng. Backend nối mạng Docker `internal`, không có provider egress trực tiếp. Gateway có ingress riêng, chỉ publish host loopback `127.0.0.1:19080`.
- Secret của lượt mới sinh riêng, lưu trong bằng chứng private/ignored, không đưa vào tài liệu. AI lookup/Context/Reading/Writing và tạo phiên Speaking được tắt bằng cấu hình của lượt này. Không tuyên bố mọi scheduler hoặc business write đã bị tắt: poller vẫn chạy trên DB mới không có job. Không tạo account, login, browser preview, phiên Live, job/media/scoring hoặc inference.
- Maven dùng `-Dmaven.test.skip=true`: **không biên dịch hoặc chạy test**. Không tạo/sửa/xóa test. Image worker đóng gói thành công, không tuyên bố đã typecheck TypeScript hoặc chạy test worker.
- Không build lại JAR `target` đang chạy trên Windows. Artifact được tạo trong Docker với tag theo attempt, giữ image/container/log lỗi.

## Build và startup thực sự đã hoàn thành

Build đầu `bcee8bc70` exit0, đủ tám image. Lượt startup `b2989638e` exit1 sau khi Redis/Rabbit/LiveKit/Identity/Platform lên, Listening dừng vì `BeanDefinitionOverrideException`: tên configuration `listeningSecurity` trùng tên bean filter-chain. Không bật bean overriding hoặc bỏ lớp bảo mật để vượt lỗi.

Sửa duy nhất trong production source của lượt build/startup: đặt `@Bean("listeningSecurityFilterChain")` cho method hiện có trong `ListeningSecurity.java`, giữ nguyên method và logic phân quyền. GitNexus không biết class mới, kết quả impact UNKNOWN đã được đối chiếu source và các tham chiếu động/bean-name. Listening rebuild `b275e7533` exit0, tag attempt02.

Container lỗi đầu tiên được giữ tại `tnenglish-single-20261202-listening-failed-startup-01`, không restart. Continuation `b7d954d74` exit0, kết thúc **18:21:44Z ngày02/12**. Chỉ thay Listening mới đã lỗi, không restart năm dependency/application đã lên. Các application còn ở trạng thái `created` được start lần đầu.

| Thành phần | Tag đang dùng trong lượt này | Cổng HTTP trong network |
|---|---|---:|
| Identity | `tnenglish-single-identity:20261202-01` | 8083 |
| Platform | `tnenglish-single-platform:20261202-01` | 8081 |
| Listening (Dictation + Shadowing) | `tnenglish-single-listening:20261202-02` | 8084 |
| Vocabulary | `tnenglish-single-vocabulary:20261202-01` | 8085 |
| Literacy (Reading + Writing) | `tnenglish-single-literacy:20261202-01` | 8087 |
| Speaking | `tnenglish-single-speaking:20261202-01` | 8086 |
| Gateway | `tnenglish-single-gateway:20261202-01` | 8080, host19080 |
| Speaking worker | `tnenglish-single-worker:20261202-01` | worker riêng, không public HTTP |

Bảy Java image dùng UID/GID10001:10001, worker dùng user `node`. Image ID, Dockerfile hash, thời gian và log build nằm trong receipt private. Listening image sửa có ID `sha256:a772bf2c9e3be9d903b5932c41d165914e80a4154b01543d1d73cc8352bf2798`.

Tại snapshot cuối continuation, 11 container ứng dụng/hạ tầng bổ sung đều running/noOOM, bên cạnh SQL mới đã chạy. Log xác nhận Spring application startup của sáu service và Gateway, worker có `worker_module_ready`. Listening và Literacy mỗi service ghi nhận **một** dòng Tomcat started tại8084/8087, `/actuator/health` và `/internal/runtime/health` đều UP. Đây là bằng chứng startup có phạm vi, không cam kết uptime hoặc chứng minh mọi bean/nghiệp vụ được gọi đúng.

## Kiểm tra vận hành bổ sung

Inspector chỉ đọc `ba6370c9c` exit0, receipt `operational-inspection-01.json` lúc18:30:18-18:30:22Z:

- Listening, Literacy, Vocabulary, Speaking và Gateway trả `/actuator/health`200/UP. Gateway được gọi từ host tại `http://127.0.0.1:19080`.
- Listening/Literacy mỗi container có một Java process, một dòng Spring application started và một Tomcat started. `/proc/net/tcp*` ghi cổng8084/8087, ngoài ra có socket DNS Docker tại127.0.0.11, không phải listener module thứ hai. Kết nối tới cổng cũ Shadowing8082 và Writing8088 bị từ chối trong đúng namespace/container mới.
- Log khởi tạo đủ `dictation-pool`/`shadowing-pool` và hai persistence unit tương ứng. `reading-pool`/`writing-pool` cũng khởi tạo. SQL mới có session tới đủ tám DB canonical. Những quan sát này không chứng minh transaction rollback, mọi query/permission hoặc ownership của mọi thao tác nghiệp vụ.
- 11 container được kiểm tra đều running/unpaused/noOOM tại snapshot, không có fatal-startup marker trong log đã đọc. Backend internal-only, Gateway là container duy nhất của mạng ingress, publish đúng loopback19080. Worker chỉ dùng namespace của LiveKit mới.
- Probe health không xác thực riêng của Identity/Platform trả401, được giữ trong `identity-platform-health-01.json`. Không tạo account/JWT hoặc nới cấu hình bảo vệ để đổi thành200. Hai service này có startup log, process/listener và session DB, **chưa có health UP đã xác thực**. Body Platform lưu qua console Windows có lỗi decoding, không dùng phần chữ đó để suy code/contract; HTTP401 không đổi.

## Tám database mới

SQL `tnenglish-single-20261202-sql`, SQL Server16.0.4325.4, có volume mới và không publish SQL host port. Precheck trước bootstrap xác nhận **0 user database**. Điểm vào Docker init hiện hành gọi dispatcher178 và snapshot v4, sau đó chạy verifier179 chỉ đọc. Cả bootstrap và verifier exit0.

Kết quả trên instance mới: **8 DB READY v4,139 bảng,1196 cột,8888 dòng seed**, không có FK/CHECK/index lỗi ở các kiểm tra metadata đã thực hiện. Không phải bootstrap trên DB cũ, migration dữ liệu đang dùng, đối soát mọi dữ liệu hoặc diễn tập restore. Không sửa snapshot/migration SQL đã phát hành và không có schema/catalog change mới trong lượt này.

Module DB vẫn riêng: Platform `tnenglish`, Identity `tnenglish_auth`, Dictation `tnenglish_dictation`, Shadowing `tnenglish_shadowing`, Vocabulary `tnenglish_vocabulary`, Reading `tnenglish_reading`, Writing `tnenglish_writing`, Speaking `tnenglish_speaking`.

## Worker đăng ký và idle

Quan sát chỉ đọc lúc18:36:34Z: log LiveKit server ghi một worker registered, worker có module-ready, namespace đúng container LiveKit mới và chỉ nối network internal. Gọi ListRooms của đúng LiveKit mới trả200, **0 room/0 participant**. Không dispatch job hoặc tạo phiên, không yêu cầu inference. Kiểm tra các biến credential provider được liệt kê trong helper không có giá trị. Đây là idle tại thời điểm quan sát, không phải bằng chứng media/job/provider hoặc E2E. Receipt riêng: `idle-worker-inspection-01.json`.

## Bảo toàn và bằng chứng

Checkpoint trước lượt này giữ1025 file source/config,88 hash test và45 container có từ trước. Audit sau rebuild lúc18:21:48Z xác nhận88 test0 thiếu/0 đổi,45 container cũ không đổi ID/image/starttime/running/paused, bootstrap file hash không đổi. Tại mốc đó chỉ một production source thay đổi là tên bean Listening nêu trên. Các cập nhật tài liệu bàn giao diễn ra sau đó, không thay logic application.

Stack mới được để chạy riêng sau bàn giao, không có automatic restart policy, không chuyển traffic từ stack cũ. Không chạy lại prepare/bootstrap/finalizer hoặc dùng `down -v` để dọn, không dùng nhãn task chung để stop/remove tài nguyên lịch sử. Muốn dừng lượt mới phải đối chiếu prefix, run label, ID và mount theo receipt trước.

Private evidence nằm trong `.local/all-services-20261202T1803/`, gồm checkpoint/source archive, `build-images-01.json`, `build-images-02.json`, `startup-01.json`, `startup-02.json`, `fresh-v4-bootstrap.json`, `verify-fresh-v4.log`, `operational-inspection-01.json`, `idle-worker-inspection-01.json`, `preservation-final.json`, `all-services-handoff-20261202.json`, log failure và các audit riêng. Không commit/publish thư mục này, env, Docker inspect, JWT/cookie hoặc credential. Checkpoint source-only và bằng chứng dual-context trước đó giữ nguyên, không viết lại thành single-context acceptance.

## Chưa được chứng minh

- Đây không phải full E2E. Chưa xem UI hoặc chạy lại auth/admin/learner CRUD, JPA/JDBC rollback, cache, STOMP cross-endpoint/revocation, multipart/chunked limit, publication/audio quality, Rabbit delivery/drain hoặc các nhánh business của ba bản sửa Speaking/Context trước đó.
- Đăng ký/idle của worker đã có quan sát riêng phía trên. Startup marker và ListRooms rỗng không chứng minh dispatch, media, model/provider, reconnect hoặc report hoạt động.
- Không đóng Identity outage/races, concurrency, active-job recovery, actual DB/media restore, OAuth/email/payment/Premium-sync hoặc fair same-load resource gates. Không công bố phần trăm tiết kiệm RAM.
- Context Reading chưa có exercise hợp lệ từ lượt provider lịch sử. Live lịch sử PARTIAL và cap đã hết, không reset/retry provider hoặc chi thêm ngân sách ở lượt startup này.
- Không có test PASS. Java LSP cho bản sửa Listening không có primary server trả lời trong budget, vẫn inconclusive. Compiler/image/startup evidence tách biệt với LSP và test suite. Whole-worktree GitNexus change analysis ghi125 symbol/57 process/50 file, risk CRITICAL, bao gồm nhiều source owner từ trước, index cũ bỏ sót class mới/untracked và không có PDG. Không có partial/truncated field được báo, cũng không coi kết quả này là clearance. Các diagnostic phụ trên tài liệu chủ yếu là bộ typos tiếng Anh đọc sai từ tiếng Việt, không phải lỗi compiler.
- Stack cũ dual-context còn nguyên. Stack mới phục vụ kiểm tra startup riêng, không là production, không cutover và không có production approval.
