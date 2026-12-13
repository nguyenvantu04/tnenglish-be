/*
097 — Kết quả xác minh lại 4 luồng sub tự động và biên âm thanh local (2026-11-28).
CHỈ ĐỌC: không đổi schema/dữ liệu, không phát lại job, không tạo/xuất bản bài học.
Liên quan: 094 (tạo 4 draft qua UI), 095 (chủ dự án cho phép rerun đúng 4 draft).
Không sửa các changelog đã hoàn tất hoặc thay đổi 096 của công việc khác.

Bản chạy:
- Maven package -Dmaven.test.skip=true hoàn tất; không compile/chạy test source.
- 8084 PID 40320, 8082 PID 33056 chạy JAR mới; cả hai có ai-core và cùng media-core.
- SHA-256 media-core đóng gói:
  0e535451416c31624af73fa417c2aa336ec610317a33c8794e9ec205c84f6658.
- Khởi động với spring.jpa.hibernate.ddl-auto=none, spring.sql.init.mode=never.
- Rerun phát đúng một message/lesson, không tạo bài mới, userId notification Dictation
  để null có chủ ý; cảnh báo bỏ notification không phải lỗi worker/persistence.
- Worker/forced alignment hoàn tất: mỗi nguồn đủ 147 từ, 3 khối; không có ERROR log.
- Các input/completion/import queue đều ready=0, unacked=0 sau khi hoàn tất.
  shadowing.scoring.dlq có sẵn 1 message từ trước: không đọc nội dung, không replay/xoá.

Kết quả cuối (giữ DRAFT):
  Dictation 47 YouTube: 20 câu; Dictation 48 audio: 20 câu.
  Shadowing 46 YouTube: 16 đoạn; Shadowing 47 audio: 15 đoạn; error_message NULL.
  Toàn văn giống nhau, 147 từ, SHA-256 (các transcript ghép bằng 1 dấu cách):
    86de938faca15dcc3fdd7e43bd378a61d14287b81a31a456c507fc525be9585e.
  Không có mốc không hữu hạn, đảo/chồng câu/từ, thiếu word_timings hoặc từ ngoài câu.
  Độ dài cả 4 media: 73.116750 s, CBR 96 kbps, seek từ timeline 0.

Biên nguồn YouTube được sửa (giây):
  Đuôi "do.": 35.803 -> 36.048.
  Đuôi "picnics.": 38.165 -> 38.370.
  Đầu "I think...": Shadowing 38.665 -> 38.446; Dictation 38.505 -> 38.446.
  Đuôi "around.": 52.705 -> 52.938.
  Đuôi câu cuối: 66.440 -> 66.530.
  Nguồn audio tương ứng: do 36.085; picnics 38.410; I 38.486; around 52.978;
  câu cuối 66.570. Khác biệt nguồn là độ trễ mã hoá nhỏ, không phải trôi tăng dần.
  Quét RMS khung 20 ms tại tất cả điểm đầu/cuối 71 đoạn: không biên nào trên -40 dBFS,
  biên lớn nhất khoảng -47.2 dBFS. Đây là bằng chứng âm học cho mẫu này, không phải
  bảo đảm nhận dạng đúng tuyệt đối với tiếng ồn/nhạc nền, ngôn ngữ hoặc mọi video khác.
  So envelope audio gốc với bản mã hoá tại đầu/giữa/cuối: YouTube lag -0.010 s,
  audio lag +0.025 s ổn định; correlation khoảng 0.997 và 0.9999, không thấy trôi tích luỹ.

Giao diện Admin http://localhost:4200:
- Cả 4 media readyState=4, không MediaError/alert ở lần kiểm tra.
- Đã bấm nghe thử câu đầu, đoạn có "do.", "I think...", và câu cuối cho cả 4 draft.
- Ví dụ stop thực tế đoạn do: Dict47 36.081787 (mốc36.048), Dict48 36.110961
  (mốc36.085), Shadow46 36.049387 (mốc36.048), Shadow47 36.114562 (mốc36.085).
- Stop câu cuối: Dict47 66.566611, Dict48 66.605690, Shadow46 66.535398,
  Shadow47 66.605268; trễ khoảng 1–37 ms so với mốc đặt trong khoảng lặng.
- Không xuất bản draft để vào learner route; chưa xác minh chính xác mọi biên khi
  phát YouTube iframe trên mọi trình duyệt/thiết bị. Không gửi đáp án hoặc chấm mic.
- Chỉ sửa SilenceSnapper.java trong đợt sửa biên; không thay UI/test/provider/key.

Bảo toàn:
- Toàn bộ hàng bài published Dictation 41/43/44/46 và Shadowing 41/43/44 khớp
  JSON pre-image theo so sánh Unicode; 92/45 câu gốc, 5 kết quả/19 attempt không đổi.
- Nguồn uploads/dictation/41/full.mp3 giữ SHA-256:
  95488613ed3a210918670771b449d0b62bb6833097a5ebb5eb81967bf5403ff7.
- Không có result/attempt QA. Dictation thay 40 câu QA theo worker; Shadowing
  archive 31 câu QA cũ và tạo 31 câu mới, theo hành vi versioning hiện có.
- Đã xoá riêng qa-source-20261128.mp3 của Dict48 sau khi guard DRAFT + hash nguồn;
  Shadow47 tự xoá staging. Không xoá full.mp3, bài QA hoặc media bài gốc.
- Pre-image: %TEMP%/tnenglish-qa-subtitle-preimage-20261128/.
- Bằng chứng JSON kết quả/âm học: %TEMP%/tnenglish-qa-sub-20261128-rerun-results.json
  và tnenglish-qa-sub-20261128-rerun-acoustic.json.
- Ảnh cuối: C:/tnenglish/docs/previews/automatic-subtitles-20261128/.

Giới hạn phân tích code:
- GitNexus snap/SilenceSnapper không có trong index cũ, risk UNKNOWN; đã đọc trực
  tiếp MediaAudioPipeline và facade/caller Dictation trước sửa, không coi UNKNOWN là an toàn.
- detect_changes toàn workspace báo CRITICAL (46 symbols/33 files/18 flows), bao gồm
  nhiều thay đổi đồng thời không thuộc đợt này và không bao phủ đầy đủ media-core mới.
- LSP không trả diagnostic nhưng coverage unconfirmed; Maven compile thành công không
  thay thế kiểm tra chất lượng âm thanh hoặc hồi quy trên nguồn đa dạng.

ROLLBACK:
File này chỉ SELECT nên không cần rollback DB. Nếu cần hoàn tác rerun, dùng hướng
 dẫn/pre-image trong 095; nếu cần dọn 4 draft, dùng guard trong 094 và xin xác nhận.
Không phục hồi toàn DB, không thay bài published, không reset identity.
*/
SET NOCOUNT ON;

-- Xác minh trạng thái và số câu của đúng bốn bài QA, không quét/đổi bài đang học.
IF OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lessons',N'U') IS NOT NULL
BEGIN
    SELECT N'Dictation' AS module,l.id,l.title,l.status,
           (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences s WHERE s.lesson_id=l.id) AS sentence_count
    FROM tnenglish_dictation.dbo.dictation_lessons l
    WHERE (l.id=47 AND l.title=N'QA-SUB-20261128-DICT-YOUTUBE')
       OR (l.id=48 AND l.title=N'QA-SUB-20261128-DICT-AUDIO');
END;
IF OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_lessons',N'U') IS NOT NULL
BEGIN
    SELECT N'Shadowing' AS module,l.id,l.title,l.status,l.error_message,
           (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences s WHERE s.lesson_id=l.id AND s.archived=0) AS active_sentence_count
    FROM tnenglish_shadowing.dbo.shadowing_lessons l
    WHERE (l.id=46 AND l.title=N'QA-SUB-20261128-SHADOW-YOUTUBE')
       OR (l.id=47 AND l.title=N'QA-SUB-20261128-SHADOW-AUDIO');
END;

-- Đối chiếu biên cần quan tâm ở bản nháp mới; không dùng mốc ký tự CTC làm ground truth âm thanh.
IF OBJECT_ID(N'tnenglish_dictation.dbo.dictation_sentences',N'U') IS NOT NULL
BEGIN
    SELECT lesson_id,order_index,start_time,end_time,transcript
    FROM tnenglish_dictation.dbo.dictation_sentences
    WHERE lesson_id IN(47,48) AND (start_time BETWEEN 34 AND 39 OR end_time>65 OR end_time BETWEEN 52 AND 53)
    ORDER BY lesson_id,order_index;
END;
IF OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_sentences',N'U') IS NOT NULL
BEGIN
    SELECT lesson_id,order_index,start_time,end_time,transcript
    FROM tnenglish_shadowing.dbo.shadowing_sentences
    WHERE lesson_id IN(46,47) AND archived=0 AND (start_time BETWEEN 34 AND 39 OR end_time>65 OR end_time BETWEEN 52 AND 53)
    ORDER BY lesson_id,order_index;
END;
