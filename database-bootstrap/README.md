# Khởi tạo đầy đủ database TNEnglish trên máy mới

Thư mục này dành cho người **pull code và dựng dữ liệu lần đầu**, không phải công cụ nâng cấp hay khôi phục đè database đang sử dụng.

> **Docker hiện hành:** xem [DOCKER.md](DOCKER.md). Điểm vào `docker/sqlserver/init-databases.sql` dùng snapshot v6 đủ **6 DB theo service** (mới chỉ kiểm tra tĩnh/hash, chưa thực thi SQL), Listening có schema dictation/shadowing và Literacy có schema reading/writing. Nội dung bên dưới mô tả **gói legacy 28/11/2026 và `install.py` sáu DB**, không phải trạng thái Docker hiện tại. Không dùng gói cũ để khôi phục bài Dictation/Shadowing đã xóa. Biên nhận `verification.json` chỉ thuộc gói cũ, không chứng nhận bộ Docker mới.

## Có gì trong gói?

Ảnh chụp catalog ngày **28/11/2026**, gồm **6 database, 88 bảng nghiệp vụ / 787 cột** với kiểu dữ liệu, PK/FK, index, default, CHECK và collation hiện tại. Các bảng người dùng/lịch sử vẫn có đầy đủ cấu trúc nhưng bắt đầu rỗng.

| Database | Nội dung đi kèm |
|---|---|
| `tnenglish` | Danh mục và chủ đề dùng chung |
| `tnenglish_auth` | Schema tài khoản và refresh token; **không có tài khoản thật** |
| `tnenglish_dictation` | 4 bài, 92 câu và metadata phân loại |
| `tnenglish_shadowing` | 3 bài, 45 câu và metadata phân loại |
| `tnenglish_speaking` | 8 kịch bản cùng 8 phiên bản đã xuất bản, chủ đề và phân loại |
| `tnenglish_vocabulary` | **8 bộ / 443 unit / 8.223 mục từ**, đủ nghĩa, IPA, từ loại, ví dụ, bản dịch ví dụ và URL ảnh theo dữ liệu hiện tại |

- Chống trùng từ **trong cùng unit**; cùng từ ở unit hoặc bộ khác vẫn là mục hợp lệ.
- Có **19 file** audio/thumbnail bài học và giọng mẫu công khai, khoảng **11,1 MB**, được chép đúng vị trí trong `uploads` khi cài.
- Ảnh từ vựng/bìa và một số nội dung dùng URL bên ngoài: cần Internet; gói không tải toàn bộ media từ nhà cung cấp. Không tự bổ sung audio/định nghĩa khi nguồn không có.
- Destination C1 & C2 gồm 7 phần đang truy cập được của *Thinking and Learning*, không phải toàn bộ sách. Phần nguồn bị khóa không nằm trong gói.
- Không chứa users/password hash thật, refresh token, thanh toán, tiến độ, từ đã lưu/bộ cá nhân, ghi âm người học, hội thoại/báo cáo, log/audit người dùng, API key, cookie, proxy hay bảng backup/rollback của máy nguồn.
- Các thiết lập provider được khởi tạo sạch; khóa/địa chỉ provider riêng phải được người cài cấu hình lại.

### Bố trí file

```text
be-tnenglish/
├── database-bootstrap/
│   ├── README.md
│   ├── install.py
│   ├── install.cmd
│   ├── manifest.json
│   ├── application-bootstrap.example.properties
│   └── media/                     chỉ media catalog/giọng mẫu đã chọn
└── dbchangelog/
    └── bootstrap_20261128/
        ├── 085_bootstrap_tnenglish.sql
        ├── 086_bootstrap_tnenglish_auth.sql
        ├── 087_bootstrap_tnenglish_dictation.sql
        ├── 088_bootstrap_tnenglish_shadowing.sql
        ├── 089_bootstrap_tnenglish_speaking.sql
        └── 090_bootstrap_tnenglish_vocabulary.sql
```

SQL được giữ trong `dbchangelog/` theo quy định dự án. `manifest.json` có SHA256 từng SQL/media, danh sách bảng/cột, số dòng và hash dữ liệu sạch để đối chiếu. Hai thư mục có `.gitattributes`: SQL giữ CRLF theo đúng byte gói đã băm, manifest/script dùng LF và media không bị chuyển đổi. Nhờ đó hash vẫn khớp khi clone trên Windows.

**Phải đưa cả `database-bootstrap/` và `dbchangelog/bootstrap_20261128/` vào cùng commit.** Không chỉ commit script Python hoặc chỉ SQL. Không cần thư mục `tools/vocab_harvest`, `.local`, SQL backup hay token S English trên máy nhận.

## 1. Chuẩn bị máy

- **SQL Server 2022 trở lên**, Developer / Express / Standard / Enterprise, đang chạy. Gói không nhắm Azure SQL Database.
- **Microsoft `sqlcmd`**, bản hỗ trợ các cờ ODBC `-E`, `-C`, `-b`, `-u`, `-y`, `-x`, `-f`. Lệnh `sqlcmd` phải có trong PATH.
- **Python 3.10+**, không cần cài pip package. Trên Windows dùng `python`; Linux/macOS có thể dùng `python3`.
- Tài khoản cài đặt có quyền tạo database và tạo bảng/constraint/index. App nên dùng SQL login riêng với quyền phù hợp trên 6 DB; **không** mang login `sa`/mật khẩu của tác giả sang máy khác. Bộ cài không tạo SQL Server login.
- Để chạy ứng dụng còn cần Java 21, Maven wrapper, Node/npm theo frontend, Redis và RabbitMQ. LiveKit/speaking-agent và các provider AI/STT cần cấu hình riêng cho chức năng tương ứng.

## 2. Cài trên máy mới bằng một lệnh

Mở terminal tại thư mục **`be-tnenglish`**. Với Windows Authentication:

```powershell
python -X utf8 database-bootstrap/install.py --server localhost
```

Hoặc trên Windows:

```powershell
.\database-bootstrap\install.cmd --server localhost
```

Với instance có tên, truyền đúng tên của bạn, ví dụ `--server "localhost\SQLEXPRESS"`; SQL Server qua TCP có thể dùng `--server "localhost,1433"`.

Nếu dùng SQL Authentication, **không truyền mật khẩu bằng `-P`/command argument**. Trong PowerShell:

```powershell
$credential = Get-Credential -Message 'SQL login có quyền tạo database'
$env:SQLCMDPASSWORD = $credential.GetNetworkCredential().Password
try {
    python -X utf8 database-bootstrap/install.py --server localhost --user $credential.UserName
} finally {
    Remove-Item Env:SQLCMDPASSWORD -ErrorAction SilentlyContinue
    $credential = $null
}
```

Trình cài sẽ:

1. Kiểm tra hash toàn bộ SQL/media và kiểm tra **cả 6 DB đích trước khi ghi**.
2. Từ chối DB đã tồn tại mà không có marker đúng của gói; không DROP/TRUNCATE/restore đè DB của bạn.
3. Tạo đủ schema và nạp nội dung theo thứ tự phụ thuộc, giữ ID catalog và khóa ngoại hoạt động.
4. Đối chiếu số bảng/cột, kiểu/default, số dòng, nội dung, FK/index/CHECK và trùng từ trong unit. Bỏ qua mã số nội bộ `column_id` và tên constraint do SQL Server tự sinh; vẫn so sánh thứ tự cột, toàn bộ định nghĩa và tên constraint được đặt rõ ràng. Hash nội dung coi cặp xuống dòng CRLF/LF là tương đương do cách `sqlcmd` xử lý chuỗi SQL nhiều dòng; mọi trường/giá trị/khoảng trắng khác vẫn được giữ nguyên. Hash file SQL/media luôn là hash byte chính xác.
5. Chép media vào `be-tnenglish/uploads`, không ghi đè file khác nội dung.

**Không chạy nối tiếp toàn bộ SQL 001–090.** Các changelog cũ mô tả lịch sử, có script xóa/cutover và guard riêng cho máy tác giả. Bộ bootstrap đã là ảnh chụp trạng thái hiện tại, không phụ thuộc việc chạy lại 082/083/084.

## 3. Nối app vào 6 database

> **Hướng dẫn lịch sử của gói 28/11/2026, không chạy với host gộp hiện hành.** Các đường dẫn/lệnh bên dưới được giữ để giải thích bản cũ. Source hiện tại đã chuyển Identity/Platform và gộp Listening/Literacy; xem [DEV-SETUP.md](../DEV-SETUP.md) và [service-consolidation-plan.md](../docs/architecture/service-consolidation-plan.md). Host gộp từ chối `SPRING_CONFIG_*`/`SPRING_DATASOURCE_*` dùng chung, chỉ nhận datasource cấp service `LISTENING_*`/`LITERACY_*` và DB canonical trên đúng instance. Không dùng mẹo đổi prefix/clone của bộ cài cũ để chạy host gộp. Shared-practice hiện dùng schema trong Listening, không còn tên cross-DB cũ.

Copy `database-bootstrap/application-bootstrap.example.properties` sang **`.local/bootstrap.properties`**, thay mọi `CHANGE_ME` bằng cấu hình mới của máy bạn. `.local/` đã bị Git bỏ qua. Không commit bản đã điền mật khẩu/key.

File mẫu không tự được Spring đọc. Trong **mỗi terminal service**, khai báo đường dẫn tuyệt đối của file cấu hình, ví dụ:

```powershell
$env:SPRING_CONFIG_ADDITIONAL_LOCATION = 'file:C:/work/be-tnenglish/.local/bootstrap.properties'
```

Đặt datasource **riêng theo từng service**, không dùng chung một DB cho mọi terminal:

| Module chạy | Cổng mặc định | `databaseName` |
|---|---:|---|
| `services/api` | 8081 | `tnenglish` |
| `services/auth-service` | 8083 | `tnenglish_auth` |
| `services/dictation-service` | 8084 | `tnenglish_dictation` |
| `services/shadowing-service` | 8082 | `tnenglish_shadowing` |
| `services/vocabulary-service` | 8085 | `tnenglish_vocabulary` |
| `services/speaking-service` | 8086 | `tnenglish_speaking` |
| `gateway` | 8080 | Không có datasource |

Ví dụ trong terminal chạy **Auth**:

```powershell
$env:SPRING_DATASOURCE_URL = 'jdbc:sqlserver://localhost:1433;databaseName=tnenglish_auth;encrypt=true;trustServerCertificate=true'
.\mvnw.cmd -pl services/auth-service spring-boot:run
```

Các terminal khác dùng cùng mẫu nhưng đổi module và `databaseName` đúng bảng trên. Nếu dùng named instance/port khác, thay URL phù hợp. Các lệnh chạy app cần các dependency Maven đã được chuẩn bị theo môi trường dev của repo; bộ database này không build các module thay bạn.

- Auth khởi tạo **admin mới** từ `app.admin.email` và `app.admin.password` của máy bạn. Đổi mật khẩu sau đăng nhập; không dùng mật khẩu mặc định có sẵn trong cấu hình cũ.
- JWT secret phải giống nhau giữa API/Auth và các service học; dùng secret mới, tối thiểu 64 ký tự. Internal token cũng phải đồng nhất giữa các service/agent sử dụng nó.
- Chạy các service từ `be-tnenglish` hoặc đặt uploads root tuyệt đối, khớp thư mục bộ cài đã chép.
- Redis/RabbitMQ, thông tin OAuth, thanh toán, key Azure/Groq/AI, LiveKit/agent và provider riêng **không được đóng gói từ máy tác giả**. Không có key thì xem catalog/nội dung được, nhưng không thể mặc định coi AI, ghi âm/chấm điểm hoặc thanh toán đã sẵn sàng.
- Khởi động backend, gateway và frontend theo workflow dev của project; trang `/vocab` sẽ có đủ 8 bộ nêu trên. Giọng US/UK trên UI không có nghĩa nguồn đã cung cấp file audio cho mọi từ.

## 4. Xác minh và cài ở DB tạm

Đối chiếu chỉ đọc, ngay sau cài và **trước khi app tạo admin/tiến độ**:

```powershell
python -X utf8 database-bootstrap/install.py --server localhost --verify-only
```

Đối chiếu này cố ý nghiêm ngặt: sau khi app tạo user, ghi lịch sử, đồng bộ metadata hoặc sửa nội dung, khác ảnh chụp là bình thường. Lệnh sẽ báo khác biệt và **không reset dữ liệu**.

Dựng riêng một bộ DB tạm, không trùng tên app đang chạy:

```powershell
python -X utf8 database-bootstrap/install.py --server localhost --prefix tnenglish_scratch --uploads-root .local/bootstrap-scratch-uploads
```

Lệnh tạo `tnenglish_scratch`, `tnenglish_scratch_auth`, …, `tnenglish_scratch_vocabulary` để xác minh **bộ cài legacy**. Không nối host gộp hiện hành vào bộ đổi prefix này; host yêu cầu DB canonical và module schema hiện hành. Muốn khởi động source hiện hành, dùng SQL instance tạm riêng có đủ sáu DB canonical v6 theo [DOCKER.md](DOCKER.md). Dùng cùng `--prefix`/`--uploads-root` khi chạy `--verify-only` của gói legacy.

`--skip-media` chỉ dùng khi chủ động cấp media bằng cách khác; bỏ qua thì bài nghe có thể không phát được. Mặc định **không bỏ media**.

## 5. Chạy lại, lỗi và khôi phục

- Chạy lại trên bộ DB sạch đã cài đúng gói: chỉ đối chiếu, không nạp thêm từ, không tăng version.
- DB bất kỳ đã có trước: bộ cài từ chối toàn bộ trước khi ghi; dùng SQL instance khác hoặc prefix mới. Không dùng bootstrap để update DB hiện tại.
- Một lần cài có thể hoàn tất vài DB rồi thất bại ở DB kế tiếp; **không có transaction chung xuyên 6 DB**. Các DB hoàn tất có marker `READY`; DB đang lỗi có thể mang marker `INSTALLING`. Các bước schema/seed của từng DB nằm trong transaction.
- Trình cài không tự xóa DB lỗi. Đọc lỗi SQL, dừng service liên quan và xử lý thủ công theo mục rollback ở đầu SQL tương ứng. Không xóa database chỉ vì thấy tên giống; kiểm tra chính xác tên/marker và bảo đảm chưa có dữ liệu mới cần giữ.
- File media đã tồn tại khác hash: không ghi đè. Dùng `--uploads-root` khác hoặc xử lý file đó có sao lưu.
- Sau khi đã dùng app, cần chuyển máy nguyên trạng thì làm **backup riêng**, không phải chạy lại gói seed sạch này.

## 6. Kết quả xác minh gói này

Ngày 28/11/2026 đã thực thi trên SQL Server 2022 local, Windows Authentication:

- Cài sạch bằng một lệnh vào **6 DB mới có prefix riêng**, sau đó chạy `--verify-only`: cả hai lượt kết thúc mã **0**.
- Đối chiếu đầy đủ **88 bảng / 787 cột**, dữ liệu từng bảng, PK/UNIQUE/index, FK và hành vi tham chiếu, CHECK/default/identity/collation: không còn chênh lệch.
- Vocabulary có đúng **8.223 mục / 443 unit / 8 bộ**, không trùng từ trong cùng unit.
- **19 file media** đã chép vào uploads riêng và khớp SHA256; chạy lại bộ cài không nạp trùng hay tạo lại DB đã nhận diện.
- Đối chiếu 42 bảng catalog nguồn không đổi; không thay kết nối ứng dụng đang chạy và không ghi đè DB nguồn.

Biên nhận ngắn nằm ở `verification.json`. Đây là xác minh **cài DB và media**, không phải tuyên bố mọi chức năng app đã chạy end-to-end. Không chạy unit/integration/e2e, lint hay build. Chưa xác minh SQL Authentication, máy/OS khác hoặc khởi động toàn bộ service trên bộ DB mới; người nhận vẫn phải cấu hình kết nối, tài khoản admin mới, hạ tầng và provider riêng.

## 7. Giới hạn và quyền nội dung

- Đây là **snapshot có phiên bản**, không tự cập nhật khi DB của tác giả thay đổi. Lần bổ sung sau cần migration/gói snapshot mới; không sửa SQL đã phát hành để giả làm phiên bản cũ.
- Nguồn S English/YouTube/CDN và việc đang truy cập được **không tự chứng minh quyền tái phân phối**. Chủ repo phải bảo đảm quyền chia sẻ cho người nhận, không mặc định public repo tương đương có giấy phép. Bộ cài không thu thập thêm nội dung, không yêu cầu token S English và không vượt khóa nguồn.
- Không khẳng định đã biên tập/kiểm chứng từng nghĩa, ví dụ hoặc độ đúng của mọi ảnh. URL ngoài có thể thay đổi/hết hiệu lực.
- Người pull phải nhận **phiên bản code tương ứng** với schema snapshot, bao gồm những thay đổi backend/frontend đi cùng catalog hiện tại. Folder này chưa tự commit/push các file đang sửa trong repo.
