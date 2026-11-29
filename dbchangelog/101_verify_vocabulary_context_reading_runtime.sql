-- 101: Kiểm tra chỉ đọc kết quả kích hoạt Vocabulary context-reading trên local.
-- Không xuất secret, snapshot từ điển, đáp án hoặc định danh người học. Rollback: không cần.
USE [tnenglish_vocabulary];
SET NOCOUNT ON;
-- Xác minh metadata cấu hình, không trả URL/key và không sửa cấu hình Speaking.
SELECT id,enabled,model,source,credential_source,
       CASE WHEN LEN(api_key)>0 THEN 1 ELSE 0 END AS has_key,updated_at
FROM dbo.vocabulary_context_reading_settings WHERE id=1;
-- Xác minh job gần đây, điểm/revision và cấu trúc đoạn (không xuất bài làm).
SELECT TOP(5) id,word_set_id,status,failure_code,created_at,updated_at,revision,
       JSON_VALUE(exercise_json,'$.model') AS used_model,
       JSON_VALUE(exercise_json,'$.wordCount') AS word_count,
       JSON_VALUE(state_json,'$.firstScore') AS first_score,
       JSON_VALUE(state_json,'$.latestScore') AS latest_score,
       JSON_VALUE(state_json,'$.revealed') AS revealed
FROM dbo.vocabulary_context_reading ORDER BY created_at DESC;
-- Cấu hình nguồn Speaking phải giữ nguyên version 24 sau việc copy; không trả key/URL.
SELECT id,text_model,row_version,updated_at
FROM tnenglish_speaking.dbo.speaking_runtime_settings WHERE id=1;
