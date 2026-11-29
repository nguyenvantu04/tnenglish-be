/*
094 — Kiểm tra luồng tạo phụ đề tự động Dictation và Shadowing tại local (2026-11-28).
KHÔNG đổi schema, KHÔNG tự chèn dữ liệu khi chạy file này.
Chủ dự án cho phép tạo tối đa 4 bài NHÁP riêng qua giao diện Admin:
  QA-SUB-20261128-DICT-YOUTUBE, QA-SUB-20261128-DICT-AUDIO,
  QA-SUB-20261128-SHADOW-YOUTUBE, QA-SUB-20261128-SHADOW-AUDIO.
Nguồn: video đã có trong kho local https://www.youtube.com/watch?v=1SEp8N_5i3A
và uploads/dictation/41/full.mp3; chỉ tái dùng cho kiểm tra local, không xuất bản lại.
Thao tác ứng dụng: Admin tạo -> RabbitMQ nhận -> STT/căn chỉnh -> lưu DRAFT hoặc FAILED.
Không ghi đè bài đã có, không xuất bản các bài QA, không đổi cấu hình/provider/key.

Pre-image chỉ đọc trước kiểm tra:
  tnenglish_dictation: bài 41,43,44,46 đều PUBLISHED; 92 câu, 5 kết quả.
  tnenglish_shadowing: bài 41,43,44 đều PUBLISHED; 45 câu, 19 attempt.
Các thay đổi của phiên khác trong thời gian kiểm tra phải được giữ nguyên.
Kết quả lần đầu (tất cả DRAFT, không xuất bản):
  Dictation YouTube ID 47: 20 câu; audio ID 48: 20 câu.
  Shadowing YouTube ID 46: 16 đoạn; audio ID 47: 15 đoạn; error_message NULL.
  Cả 4 cùng toàn văn 147 từ, SHA-256 toàn văn ghép bằng một dấu cách:
    86de938faca15dcc3fdd7e43bd378a61d14287b81a31a456c507fc525be9585e.
  Kiểm tra toàn bộ mốc: số từ khớp word_timings, hữu hạn, start < end,
  không chồng câu/từ và không có từ nằm ngoài biên câu; không phát hiện lỗi cấu trúc.
  Media CBR MP3 96 kbps, duration 73.116750 s, audio gateway readyState=4.
  Đã bấm nghe thử đoạn thứ 2 của cả 4 bài; Shadowing audio dừng ở 16.54117 s
  so với mốc 16.525 s. Dictation learner 41 phát audio và dừng câu đầu ở 10.37 s.
  CHƯA đạt yêu cầu âm học chỉ từ các kiểm tra trên: CTC kết thúc "do." ở 35.803 s
  khi PCM còn tiếng tới khoảng 36.01 s, "I" bắt đầu ở 38.665 s trong khi âm đã
  bắt đầu khoảng 38.50 s (nguồn YouTube); bản audio tương ứng lệch khoảng +0.04 s.
  Silero không tách khoảng lặng trong vùng 34.208–40.128 s; cần sửa chốt biên PCM.
  Lần đầu Dictation chạy JAR cũ không có ai-core; không dùng kết quả này để khẳng
  định source refactor mới nhất đã hoạt động. Chủ dự án cho phép package skipTests
  và restart riêng 8084/8082 để kiểm tra lại; không cho chạy bài chấm điểm.
  Không tạo result/attempt mới, không đổi bài published/config/provider/key.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Xác minh Dictation: chỉ đọc bài có đúng nhãn QA và số câu được worker tạo.
IF DB_ID(N'tnenglish_dictation') IS NOT NULL
AND OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lessons', N'U') IS NOT NULL
BEGIN
    SELECT l.id, l.title, l.status, l.audio_url,
           (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences s WHERE s.lesson_id=l.id) AS sentence_count
    FROM tnenglish_dictation.dbo.dictation_lessons l
    WHERE l.title IN (N'QA-SUB-20261128-DICT-YOUTUBE', N'QA-SUB-20261128-DICT-AUDIO');
END;

-- Xác minh Shadowing: đối chiếu trạng thái, lỗi nhập và số câu đang hoạt động của riêng bài QA.
IF DB_ID(N'tnenglish_shadowing') IS NOT NULL
AND OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_lessons', N'U') IS NOT NULL
BEGIN
    SELECT l.id, l.title, l.status, l.error_message, l.audio_url,
           (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences s WHERE s.lesson_id=l.id AND s.archived=0) AS sentence_count
    FROM tnenglish_shadowing.dbo.shadowing_lessons l
    WHERE l.title IN (N'QA-SUB-20261128-SHADOW-YOUTUBE', N'QA-SUB-20261128-SHADOW-AUDIO');
END;

/* ROLLBACK (chỉ thực hiện riêng khi chủ dự án yêu cầu dọn dữ liệu QA):
1. Đợi cả 4 job kết thúc; tuyệt đối không xoá khi PROCESSING vì worker có thể còn ghi file/DB.
2. Xác minh ID, tên chính xác ở hai SELECT phía trên; KHÔNG dùng LIKE hoặc khoảng ID.
3. Nếu có kết quả luyện/attempt phát sinh ở bài QA, dừng và xin xác nhận trước khi xoá.
4. Sao lưu riêng các hàng QA (bài/câu/liên kết phân loại/catalog audit) ra tệp bảo mật.
5. Trong từng database, BEGIN TRAN; khoá đúng hàng bài QA WITH (UPDLOCK,HOLDLOCK),
   kiểm tra tên+ID+trạng thái DRAFT/FAILED và không còn job; DELETE các liên kết của đúng
   content ID trong content_learning_goals/content_classifications/content_classification_audit,
   dictation_lesson_topics hoặc shadowing_catalog_audit, rồi câu QA, rồi bài QA; COMMIT TRAN.
   Nếu điều kiện bảo vệ không khớp thì ROLLBACK TRAN và không chạm dữ liệu khác.
6. Xoá chỉ thư mục media ứng với ID QA đã xác minh sau khi transaction thành công;
   không xoá uploads/dictation/41 hoặc bất kỳ media nguồn/bài đang dùng nào.
7. Chạy lại SELECT xác minh ở trên và kiểm tra các ID bài gốc, sentence/result/attempt
   của các bài gốc không đổi. Không reseed identity, không reset sequence.
Hướng dẫn rollback không chạy tự động trong file để tránh xoá nhầm bằng một lần execute.
*/
