/*
098 — Kiểm tra một import Admin mới và âm cuối theo yêu cầu chủ dự án (2026-11-28).
CHỈ ĐỌC khi thực thi file: không đổi schema, không phát job, không sửa/xoá bài cũ.

Phạm vi được phép: tạo đúng một bài DRAFT mới qua UI Admin Dictation /auto,
URL https://www.youtube.com/watch?v=pae_jccWYnA, tiêu đề duy nhất bên dưới.
Một lượt STT mới được chủ dự án yêu cầu; không publish, không gửi đáp án/chấm điểm.
Bài 44 chỉ là tham chiếu nguồn sẵn có; tuyệt đối không sửa hàng hoặc media của bài đó.

Kết quả thực tế và phép đo được lưu riêng dưới %TEMP%/tnenglish-single-tail-20261128/.
Không coi timestamp hợp lệ về cấu trúc là bằng chứng chắc chắn âm cuối được giữ trọn.
Không suy kết quả một nguồn thành bảo đảm mọi video/nhạc/nhiễu.

ROLLBACK / DỌN BÀI:
File này chỉ SELECT nên không cần rollback. Nếu muốn dọn bài QA tạo qua UI,
phải xin xác nhận trước, sao lưu đầy đủ lesson/sentences/media, xác minh đúng ID +
tiêu đề QA-TAIL-20261128-DICT-DAILY3, status=DRAFT, không có dictation_results,
không có job PROCESSING, sau đó dùng nút Xoá của Admin cho DUY NHẤT bài đó.
Không xoá bài 44, không phục hồi toàn DB, không reset identity, không đổi published.
*/
SET NOCOUNT ON;

-- Xác minh duy nhất bài được phép tạo; trả thêm số câu mà không chỉnh dữ liệu.
IF OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lessons',N'U') IS NOT NULL
   AND OBJECT_ID(N'tnenglish_dictation.dbo.dictation_sentences',N'U') IS NOT NULL
BEGIN
    SELECT l.id,l.title,l.status,l.youtube_url,l.audio_url,
           (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences s WHERE s.lesson_id=l.id) AS sentence_count
    FROM tnenglish_dictation.dbo.dictation_lessons l
    WHERE l.title=N'QA-TAIL-20261128-DICT-DAILY3';

    -- Đối chiếu transcript và mốc câu của riêng bài mới để kiểm tra âm cuối trên audio.
    SELECT s.order_index,s.start_time,s.end_time,s.transcript,s.word_timings
    FROM tnenglish_dictation.dbo.dictation_sentences s
    JOIN tnenglish_dictation.dbo.dictation_lessons l ON l.id=s.lesson_id
    WHERE l.title=N'QA-TAIL-20261128-DICT-DAILY3'
    ORDER BY s.order_index;
END;

-- Xác minh không phát sinh lượt làm bài cho bài QA mới; không đụng tiến độ đã có.
IF OBJECT_ID(N'tnenglish_dictation.dbo.dictation_results',N'U') IS NOT NULL
   AND OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lessons',N'U') IS NOT NULL
BEGIN
    SELECT COUNT(*) AS qa_result_count
    FROM tnenglish_dictation.dbo.dictation_results r
    JOIN tnenglish_dictation.dbo.dictation_sentences s ON s.id=r.sentence_id
    JOIN tnenglish_dictation.dbo.dictation_lessons l ON l.id=s.lesson_id
    WHERE l.title=N'QA-TAIL-20261128-DICT-DAILY3';
END;
