/*
095 — Chạy lại đúng 4 bản nháp QA để xác minh sub/biên âm thanh bản local mới nhất.
Chủ dự án cho phép riêng ngày 2026-11-28: package skipTests, restart 8084/8082 và
chạy lại đúng Dictation 47/48, Shadowing 46/47; không tạo thêm bài, không xuất bản.
KHÔNG sửa schema, không sửa bài học đã tồn tại trước đợt QA, không tạo result/attempt.

Điều kiện vận hành trước khi chạy:
- Hai dịch vụ không có job PROCESSING/PENDING; input/completion queue rỗng.
- Pre-image JSON bài/câu và toàn bộ media QA đã sao lưu tại:
  %TEMP%/tnenglish-qa-subtitle-preimage-20261128/ (không được ghi đè bản sao này).
- Sao chép uploads/dictation/41/full.mp3 vào qa-source-20261128.mp3 trong đúng
  uploads/dictation/48 và uploads/shadowing/catalog/lesson-47; không đổi media nguồn.
- Worker phải dùng JAR mới và spring.jpa.hibernate.ddl-auto=none; không đổi provider/key.

Sau COMMIT, công cụ vận hành gửi MỘT message/lesson vào exchange hiện có:
  dictation.exchange / dictation.video-download.external: 47 YouTube, 48 audio staging;
  shadowing.exchange / shadowing.import: 46 YouTube, 47 audio staging.
Đây là phát lại worker có kiểm soát vì ứng dụng chưa có API reprocess; không phải
một lượt tạo bài mới qua UI. Không phát message hai lần khi response không rõ ràng:
kiểm tra queue/worker/status trước, dừng nếu chưa xác minh được.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Khoá và kiểm tra đồng thời cả bốn bản nháp; thiếu DB/bảng thì dừng trước khi ghi.
IF DB_ID(N'tnenglish_dictation') IS NULL OR DB_ID(N'tnenglish_shadowing') IS NULL
    THROW 51000, N'Thiếu database; không được chạy lại QA.', 1;
IF OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lessons',N'U') IS NULL
OR OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_lessons',N'U') IS NULL
    THROW 51000, N'Thiếu bảng bài học; không được chạy lại QA.', 1;

BEGIN TRAN;

-- Chỉ chấp nhận đúng ID+tên+trạng thái DRAFT, tránh tác động nhầm bài hoặc chạy lần hai.
IF (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_lessons WITH(UPDLOCK,HOLDLOCK)
    WHERE status=N'DRAFT' AND ((id=47 AND title=N'QA-SUB-20261128-DICT-YOUTUBE')
    OR (id=48 AND title=N'QA-SUB-20261128-DICT-AUDIO'))) <> 2
    THROW 51001, N'Dictation không khớp pre-image DRAFT.', 1;
IF (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_lessons WITH(UPDLOCK,HOLDLOCK)
    WHERE status=N'DRAFT' AND ((id=46 AND title=N'QA-SUB-20261128-SHADOW-YOUTUBE')
    OR (id=47 AND title=N'QA-SUB-20261128-SHADOW-AUDIO'))) <> 2
    THROW 51002, N'Shadowing không khớp pre-image DRAFT.', 1;

-- Nếu đã có người luyện bài QA thì không thay câu: giữ nguyên mọi kết quả/attempt.
IF EXISTS (SELECT 1 FROM tnenglish_dictation.dbo.dictation_results r
    JOIN tnenglish_dictation.dbo.dictation_sentences s ON s.id=r.sentence_id WHERE s.lesson_id IN(47,48))
    THROW 51003, N'Bài QA Dictation đã có kết quả luyện; dừng.', 1;
IF EXISTS (SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_attempts WHERE lesson_id IN(46,47))
    THROW 51004, N'Bài QA Shadowing đã có attempt; dừng.', 1;

-- Chỉ đổi trạng thái để completion worker có thể lưu lại chính các bản nháp QA.
UPDATE tnenglish_dictation.dbo.dictation_lessons SET status=N'PROCESSING' WHERE id IN(47,48);
UPDATE tnenglish_shadowing.dbo.shadowing_lessons SET status=N'PROCESSING',error_message=NULL WHERE id IN(46,47);
COMMIT TRAN;

-- Verification: phải thấy đủ 4 PROCESSING; câu cũ chưa bị script này sửa/xoá.
SELECT N'Dictation' AS module,id,title,status FROM tnenglish_dictation.dbo.dictation_lessons WHERE id IN(47,48);
SELECT N'Shadowing' AS module,id,title,status FROM tnenglish_shadowing.dbo.shadowing_lessons WHERE id IN(46,47);

/* ROLLBACK:
1. Nếu chưa gửi message và queue vẫn rỗng: khoá đúng 4 hàng bằng transaction,
   xác minh tên như trên, chỉ đổi PROCESSING về DRAFT. Không đổi trạng thái bài khác.
2. Nếu worker đã nhận: không rollback giữa lúc chạy. Đợi terminal DRAFT/FAILED;
   đối chiếu pre-image trước mọi khôi phục. Không phát lại khi còn job chưa ack.
3. Nếu cần khôi phục nội dung trước rerun: sao lưu post-image trước, xác minh không có
   result/attempt QA, dùng transaction khôi phục đúng hàng từ JSON pre-image.
   Dictation có thể đã thay sentence ID: chỉ khôi phục identity cũ khi xác minh không
   xung đột và không có tham chiếu mới; không reseed identity hoặc chạm bài khác.
   Shadowing giữ câu cũ archived: khôi phục cờ archived theo pre-image, lưu trữ riêng
   các câu mới của đúng lesson QA nếu chủ dự án yêu cầu, không xoá câu đã có attempt.
4. Khôi phục media chỉ từ thư mục backup đúng module-ID, sau khi worker dừng ghi.
5. Chạy lại SELECT verification của 094; kiểm tra bài published và result/attempt gốc.
Không có lệnh rollback tự chạy: tránh vô tình xoá/ghi đè dữ liệu hoạt động.
*/
