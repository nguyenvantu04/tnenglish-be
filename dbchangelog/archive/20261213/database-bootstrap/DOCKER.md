# Bootstrap Docker hiện hành: sáu database

Docker đi qua `docker/sqlserver/init-databases.sql` tới
`dbchangelog/237_docker_bootstrap_current.sql`, rồi snapshot
`dbchangelog/bootstrap_20261210_v8/` và verifier238. Gói
`tnenglish-clean-20261210_v8` có **143 bảng nghiệp vụ, 1.218 cột, 9.233 dòng seed**.
V8 giữ schema, policy Premium và catalog sạch của v7; bổ sung chín cặp bài
Daily Dictation A1 (video 2–10), 144 câu mỗi module, hai danh mục và liên kết nội dung.
Không đưa bài số 1 đã có ở DB local vào gói hoặc thay đổi bài đó.
Đây là bộ cài sạch, không phải backup dữ liệu người dùng hoặc công cụ cutover.

| Service | DB canonical | Schema nghiệp vụ |
| --- | --- | --- |
| Platform | `tnenglish` | `dbo` |
| Identity | `tnenglish_auth` | `dbo` |
| Listening | `tnenglish_listening` | `dictation`, `shadowing` |
| Vocabulary | `tnenglish_vocabulary` | `dbo` |
| Speaking | `tnenglish_speaking` | `dbo` |
| Literacy | `tnenglish_literacy` | `reading`, `writing` |

## Nội dung và quyền riêng tư

V8 kế thừa v7 bất biến (policy Premium); v7 kế thừa v6. V6 kế thừa v5,
bổ sung schema ledger lookup/scoring, mốc coverage,
biên nhận grant và hai cột snapshot đơn hàng theo migration199. Ledger/receipt khởi tạo rỗng.
V5 trước đó lấy schema/catalog từ v4, chuyển bốn DB kỹ năng thành bốn schema của hai DB service. Không gộp các bảng trùng tên, không đổi ID nội
dung hoặc hồi sinh bài Dictation/Shadowing đã xóa. Bảng tài khoản, lịch sử,
refresh token, thanh toán, bài làm, ghi âm cá nhân và audit có cấu trúc nhưng
không seed dữ liệu cá nhân. Không mang secret/provider connection/binding.
Policy/mutex nền được giữ dạng đã làm sạch. Cấp admin, secrets và AI riêng.

Catalog giữ Vocabulary8bộ/443unit/8.223mục từ, Speaking8kịch bản/8phiên bản,
Reading12bài/14phiên bản, Writing12bài/15phiên bản/4dạng bài. Dictation/Shadowing
nay có chín bài mới mỗi module, không mang bài số 1 của DB local. Media không đi kèm SQL.
`media-manifest.json` liệt kê 45 tài sản và SHA256: 18 audio module, 18 ảnh bìa,
chín audio kho nội dung chung. Cấp riêng đúng đường dẫn; không sao chép toàn bộ
uploads chứa file cá nhân. Owner xác nhận có phép riêng sau khi được thông báo
nguồn cấm reupload; chưa cung cấp văn bản để xác minh độc lập. Không suy từ công khai/miễn phí ra giấy phép.
Manifest/hash không chứng nhận chất lượng media hoặc quyền phân phối.
Hồ sơ duyệt trên DB local ghi rõ agent đối chiếu ASR/audio PCM, không phải người nghe duyệt.
Bootstrap giữ trạng thái catalog thực tế nhưng không seed tài khoản hay lịch sử duyệt;
16 bản vẫn có cảnh báo căn âm, nên lần biên tập/xuất bản lại cần kiểm định và duyệt mới.
Câu cuối video 5, 9 và biểu thức MP3 có giới hạn mốc từng từ; không gọi là căn từ hoàn chỉnh.
Chín phiên bản shared-content là bản bất biến ở thời điểm chia sẻ ban đầu, không phải bản
sao đồng bộ sau mỗi lần biên tập. Hai cặp video 5/9 đã sửa mốc cuối trong catalog độc lập;
payload shared cũ được giữ đúng lịch sử, không sửa fingerprint hoặc giả là phiên bản mới.
Không dùng lại payload cũ để ghi đè mốc đã sửa; thao tác dùng chung nội dung mới cần kiểm
fingerprint hiện tại và quy trình duyệt lại trước khi xuất bản.

## Guard cài mới và xác minh

Dispatcher kiểm tra sáu target trước khi tạo DB. Nó từ chối instance còn bốn
DB kỹ năng legacy để tránh vô tình bootstrap bên cạnh dữ liệu cũ thay vì
migration. Mỗi target chỉ được vắng mặt, rỗng, hoặc có marker READY đúng v8.
READY gói cũ hoặc DB đang dùng phải nâng cấp bằng migration tăng dần phù hợp;
không đổi marker của DB đang dùng để vượt guard. Từng DB có transaction schema/
seed/constraint verification riêng, **không có transaction chung cả sáu DB**.
Nếu lỗi, giữ log/instance, không DROP/reset. Chạy lại đúng gói bỏ qua READY,
không reset nội dung đã dùng. Marker READY không chứng minh dữ liệu hiện tại
còn giống snapshot sau khi ứng dụng đã ghi.

Kiểm tra tĩnh, không kết nối DB:

```powershell
python database-bootstrap/check-package.py dbchangelog/bootstrap_20261210_v8/manifest.json
```

Verifier `dbchangelog/238_bootstrap_v8_verify_readonly.sql` chỉ dành cho fresh
install **trước khi bật writers**. Nó kiểm tra marker, bảng/cột, số seed từng
bảng và metadata constraint/index. Không dùng seed-count verifier sau khi đã
sử dụng ứng dụng rồi kết luận dữ liệu phát sinh là lỗi hoặc tự xóa chúng.

**V8 chỉ được kiểm tra tĩnh inventory/hash; chưa thực thi bootstrap trên SQL Server mới.**
DB local hiện hữu đã nhập và xuất bản chín cặp bài qua Admin API, không chạy bootstrap v8 lên DB này.
Catalog có phạm vi được lưu tại migration230; SQL228/229 là backup và danh mục của lượt nhập.
Nội dung, guard, SELECT xác minh và rollback chỉ nằm trong các file `.sql` tương ứng.
Các bằng chứng dưới đây thuộc gói cũ, không chứng nhận v8.
Bằng chứng thực thi v3/v4 là lịch sử của các instance tám DB, không tự chuyển thành bằng chứng v5/v6. V4 đã được cài/xác minh riêng02/12 trên SQL mới, xem
[bàn giao có ngày](../docs/architecture/all-services-isolated-startup-20261202.md).
V5 đã thực thi trên SQL2022 mới `tnenglish-db6-20261203-sql`: precheck0userDB,
bootstrap/verifier exit0, đúng6DB/139bảng/1196cột/8888seed. Dispatcher v5 khi đó
đã chạy lại và bỏ qua cả6READY, verifier riêng sau đó vẫn exit0 trước khi bật
writers. Thay đổi dispatcher sau lượt đầu chỉ tách seed-count verifier ra khỏi
nhánh chạy lại READY trên DB đã sử dụng, không sửa snapshot. Trạng thái kiểm
chứng ứng dụng được cập nhật tại
[nghiệm thu](../docs/architecture/service-consolidation-acceptance.md).
Owner cho phép build bỏ qua biên dịch/chạy test và bootstrap/startup stack mới
trong lượt03/12. Không cho chạy test, gọi AI trả phí hoặc sửa DB/container cũ.

## DB đang dùng: migration và cutover riêng

Không dùng bootstrap v8 để nâng cấp DB cũ. Với sáu DB đã consolidation, migration199
bổ sung usage/payment schema; yêu cầu backup, quiesce, đối soát đơn PENDING cũ và rollout
Identity/Platform/Vocabulary/Listening đồng bộ. Word Lookup cần chờ mốc coverage ngày UTC kế tiếp;
Migration199 yêu cầu `ExpectedServer`, `BackupVerified=YES`, `WritersStopped=YES`,
`CanonicalCutoverVerified=YES`; được giữ bốn DB nguồn cũ làm rollback, không yêu cầu DROP chúng.
Chi tiết/câu lệnh xác minh/rollback chỉ nằm trong file SQL. Không tự thực thi trong lượt thay đổi nguồn.
Migration182, metadata verifier191 và schema includes192/193 nằm trong
`dbchangelog/`. Script yêu cầu operator cấp SQLCMD variables
`ExpectedServer`, `BackupVerified=YES`, `WritersStopped=YES`, đúng quyền và
đúng instance. Chi tiết câu lệnh, guard, SELECT kiểm chứng và rollback nằm
trong các file SQL, không chép script SQL vào Markdown.

Migration tạo/copy `tnenglish_listening` và `tnenglish_literacy` từ bốn DB
nguồn, không UPDATE/DROP/RENAME nguồn. Target phải rỗng, metadata nguồn phải
đúng cấu trúc được hỗ trợ. Nó khóa nguồn, copy đầy đủ catalog/lịch sử với ID
và identity high-water, đối chiếu hai chiều, kiểm FK/CHECK rồi commit hai
target trong cùng transaction. Marker migration khác marker bootstrap sạch.
Đây không phải phép cho chạy trên production hoặc dữ liệu owner ngay bây giờ.

Trước cutover cần backup CHECKSUM đã xác minh và diễn tập restore phù hợp,
drain mọi writer/poller/worker/session, inventory dữ liệu/grants/secret/media,
đủ dung lượng, đối soát sau copy và chuẩn bị image/config tương thích. Bốn
DB còn lại không được script182 nâng cấp schema thay operator. Identity cũ
chưa có `security_version` vẫn cần migration169 riêng. Không chạy image mới
trên DB thiếu schema bảo mật. Tài khoản ứng dụng nên có quyền theo service,
không mặc định dùng sa production.

Giữ nguồn để rollback trước cutover. Sau khi target có dữ liệu mới, không
đơn giản trỏ về nguồn cũ: phải dừng writers, backup hai phía và reconcile
phần phát sinh bằng kế hoạch riêng. Không tự động xóa target, source, backup
hoặc media. Migration dữ liệu đang dùng và production cutover chưa được
thực hiện trong lượt stack mới này.

## Đồng bộ về sau

1. Tạo migration số mới cho schema/dữ liệu nền, giữ SQL đã phát hành bất biến.
2. Xuất snapshot version mới bằng `export-current.ps1` đã hỗ trợ sáu DB và
   schema module. Exporter chỉ SELECT catalog allowlist, default bảng khác
   rỗng, credentials lấy từ môi trường, không đưa vào argv. Nó không phải
   backup nhất quán khi catalog đang sửa, cần freeze hoặc snapshot nhất quán.
3. Rà schema mới, allowlist, secrets/PII, metadata và media. Không export dữ
   liệu không rõ quyền hoặc bỏ qua view/procedure/function/sequence im lặng.
4. Đồng bộ dispatcher mới, init pointer, manifest/hash, verifier và tài liệu
   trong cùng thay đổi. Không sửa gói cũ để giả thành version mới.
5. Báo riêng kiểm tra tĩnh, thực thi fresh SQL, copy dữ liệu, startup, nghiệp
   vụ và restore. Không coi build/health/hash hay VERIFYONLY là acceptance.

Không chạy `docker compose down -v`, Docker prune hoặc reset DB để chữa lỗi.
