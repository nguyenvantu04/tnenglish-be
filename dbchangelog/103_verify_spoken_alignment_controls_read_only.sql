/*
103 — CHỈ ĐỌC: chụp trạng thái đối chứng sau kiểm tra căn lời đọc offline.
Mục đích: xác minh lesson49 và bốn bài QA vẫn DRAFT; xuất nguyên transcript/mốc từ
để đối chiếu fixture trước đó, không sửa dữ liệu, không phát job/STT/chấm điểm.
Không chạy migration102 trong file này. Không sửa bài đã xuất bản hoặc kết quả học viên.
Rollback: không cần vì chỉ SELECT; các snapshot JSON sinh bên ngoài DB là bằng chứng đọc.
*/
SET NOCOUNT ON;

-- Xác minh trạng thái schema hiện hành mà không tự tạo cột hoặc báo cáo cho bài cũ.
SELECT COL_LENGTH(N'tnenglish_dictation.dbo.dictation_lessons',N'audio_quality_report') AS dictation_report_column,
       COL_LENGTH(N'tnenglish_shadowing.dbo.shadowing_lessons',N'audio_quality_report') AS shadowing_report_column
FOR JSON PATH;

-- Xuất toàn bộ dữ liệu đối chứng Dictation; COUNT kết quả chỉ đọc, không tạo lượt làm bài.
SELECT N'tnenglish_dictation' AS [database],l.id,l.title,l.status,l.youtube_url,l.audio_url,
       JSON_QUERY((SELECT s.id,s.order_index,s.start_time,s.end_time,s.transcript,
                          JSON_QUERY(s.word_timings) AS word_timings
                   FROM tnenglish_dictation.dbo.dictation_sentences s WHERE s.lesson_id=l.id
                   ORDER BY s.order_index FOR JSON PATH)) AS sentences,
       (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_results r
        JOIN tnenglish_dictation.dbo.dictation_sentences s ON s.id=r.sentence_id WHERE s.lesson_id=l.id) AS result_count
FROM tnenglish_dictation.dbo.dictation_lessons l
WHERE (l.id=47 AND l.title=N'QA-SUB-20261128-DICT-YOUTUBE')
   OR (l.id=48 AND l.title=N'QA-SUB-20261128-DICT-AUDIO')
   OR (l.id=49 AND l.title=N'QA-TAIL-20261128-DICT-DAILY3')
ORDER BY l.id FOR JSON PATH;

-- Xuất riêng các câu Shadowing đang có hiệu lực; giữ nguyên cả ID và word_timings.
SELECT N'tnenglish_shadowing' AS [database],l.id,l.title,l.status,l.audio_url,
       JSON_QUERY((SELECT s.id,s.order_index,s.start_time,s.end_time,s.transcript,
                          JSON_QUERY(s.word_timings) AS word_timings
                   FROM tnenglish_shadowing.dbo.shadowing_sentences s
                   WHERE s.lesson_id=l.id AND s.archived=0
                   ORDER BY s.order_index FOR JSON PATH)) AS sentences,
       (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_attempts a WHERE a.lesson_id=l.id) AS result_count
FROM tnenglish_shadowing.dbo.shadowing_lessons l
WHERE (l.id=46 AND l.title=N'QA-SUB-20261128-SHADOW-YOUTUBE')
   OR (l.id=47 AND l.title=N'QA-SUB-20261128-SHADOW-AUDIO')
ORDER BY l.id FOR JSON PATH;
