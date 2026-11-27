-- ============================================================================
-- File: 060_speaking_full_catalog_and_modes.sql
-- Mục đích:
--   1. Bổ sung các danh mục nội dung dùng chung trong tnenglish.dbo.topics
--      (Đời sống, Công việc, Sức khỏe, Công nghệ & Xã hội) bên cạnh Du lịch.
--   2. Bật đầy đủ các chế độ luyện nói trong tnenglish_speaking.dbo.speaking_runtime_settings:
--      topic_speaking_enabled = 1, free_talk_enabled = 1, turn_based_enabled = 1,
--      reports_enabled = 1, numeric_rubric_enabled = 1, live_objective_eval_enabled = 1.
--   3. Làm giàu content_json có cấu trúc cho bài mẫu Ordering at a café (A2)
--      và seed thêm 7 bài luyện nói đã xuất bản phủ đủ CEFR A1–C1 cho cả
--      ROLEPLAY (5 bài) và TOPIC SPEAKING (3 bài), gắn đúng topic_ids_json.
-- Ghi chú an toàn:
--   - KHÔNG thay đổi schema (không BREAKING).
--   - Thực thi idempotent theo slug/id; bọc trong TRANSACTION.
--   - Chạy với UTF-8: sqlcmd -S MyPC_Tu -f 65001 -i dbchangelog\060_speaking_full_catalog_and_modes.sql
-- ============================================================================

SET XACT_ABORT ON;
GO

-- ============================================================================
-- PHẦN 1: Bổ sung danh mục dùng chung trong CSDL tnenglish (dbo.topics)
-- ============================================================================
USE tnenglish;
GO

BEGIN TRAN;

IF NOT EXISTS (SELECT 1 FROM dbo.topics WHERE slug = N'doi-song')
BEGIN
    INSERT INTO dbo.topics (name, name_en, slug, description, is_active, topic_version, created_at)
    VALUES (N'Đời sống', N'Daily Life', N'doi-song', N'Các tình huống giao tiếp hằng ngày: quán cà phê, mua sắm, sinh hoạt.', 1, 1, SYSDATETIMEOFFSET());
END

IF NOT EXISTS (SELECT 1 FROM dbo.topics WHERE slug = N'cong-viec')
BEGIN
    INSERT INTO dbo.topics (name, name_en, slug, description, is_active, topic_version, created_at)
    VALUES (N'Công việc', N'Work & Career', N'cong-viec', N'Phỏng vấn xin việc, họp nhóm, thuyết trình và cân bằng công việc.', 1, 1, SYSDATETIMEOFFSET());
END

IF NOT EXISTS (SELECT 1 FROM dbo.topics WHERE slug = N'suc-khoe')
BEGIN
    INSERT INTO dbo.topics (name, name_en, slug, description, is_active, topic_version, created_at)
    VALUES (N'Sức khỏe', N'Health', N'suc-khoe', N'Khám bệnh, hiệu thuốc, lối sống lành mạnh và thể chất.', 1, 1, SYSDATETIMEOFFSET());
END

IF NOT EXISTS (SELECT 1 FROM dbo.topics WHERE slug = N'cong-nghe')
BEGIN
    INSERT INTO dbo.topics (name, name_en, slug, description, is_active, topic_version, created_at)
    VALUES (N'Công nghệ & Xã hội', N'Technology & Society', N'cong-nghe', N'Trí tuệ nhân tạo, làm việc số và các thảo luận chuyên sâu.', 1, 1, SYSDATETIMEOFFSET());
END

COMMIT TRAN;
GO

-- ============================================================================
-- PHẦN 2: Bật full chế độ & Seed danh mục bài luyện nói trong tnenglish_speaking
-- ============================================================================
USE tnenglish_speaking;
GO

BEGIN TRAN;

-- 2.1. Lấy ID thực tế các danh mục vừa bảo đảm tồn tại trong tnenglish.dbo.topics
DECLARE @topicTravel  BIGINT = (SELECT TOP 1 id FROM tnenglish.dbo.topics WHERE name_en = N'Travel' OR slug LIKE N'du-lich%' ORDER BY id);
DECLARE @topicDaily   BIGINT = (SELECT TOP 1 id FROM tnenglish.dbo.topics WHERE slug = N'doi-song' ORDER BY id);
DECLARE @topicWork    BIGINT = (SELECT TOP 1 id FROM tnenglish.dbo.topics WHERE slug = N'cong-viec' ORDER BY id);
DECLARE @topicHealth  BIGINT = (SELECT TOP 1 id FROM tnenglish.dbo.topics WHERE slug = N'suc-khoe' ORDER BY id);
DECLARE @topicTech    BIGINT = (SELECT TOP 1 id FROM tnenglish.dbo.topics WHERE slug = N'cong-nghe' ORDER BY id);

DECLARE @jsonDaily  NVARCHAR(500) = CASE WHEN @topicDaily  IS NOT NULL THEN N'[' + CAST(@topicDaily  AS NVARCHAR(20)) + N']' ELSE N'[]' END;
DECLARE @jsonTravel NVARCHAR(500) = CASE WHEN @topicTravel IS NOT NULL THEN N'[' + CAST(@topicTravel AS NVARCHAR(20)) + N']' ELSE N'[]' END;
DECLARE @jsonWork   NVARCHAR(500) = CASE WHEN @topicWork   IS NOT NULL THEN N'[' + CAST(@topicWork   AS NVARCHAR(20)) + N']' ELSE N'[]' END;
DECLARE @jsonHealth NVARCHAR(500) = CASE WHEN @topicHealth IS NOT NULL THEN N'[' + CAST(@topicHealth AS NVARCHAR(20)) + N']' ELSE N'[]' END;
DECLARE @jsonTech   NVARCHAR(500) = CASE WHEN @topicTech   IS NOT NULL THEN N'[' + CAST(@topicTech   AS NVARCHAR(20)) + N']' ELSE N'[]' END;

-- 2.2. Bật đầy đủ các chế độ luyện nói & đánh giá trên cấu hình vận hành (id = 1)
IF EXISTS (SELECT 1 FROM dbo.speaking_runtime_settings WHERE id = 1)
BEGIN
    UPDATE dbo.speaking_runtime_settings
    SET catalog_enabled             = 1,
        new_sessions_enabled        = 1,
        realtime_enabled            = 1,
        webrtc_enabled              = 1,
        turn_based_enabled          = 1,
        reports_enabled             = 1,
        topic_speaking_enabled      = 1,
        free_talk_enabled           = 1,
        numeric_rubric_enabled      = 1,
        live_objective_eval_enabled = 1,
        updated_at                  = SYSUTCDATETIME(),
        row_version                 = row_version + 1
    WHERE id = 1;
END

-- 2.3. Làm giàu bài mẫu có sẵn: Ordering at a café (A2 · ROLEPLAY)
DECLARE @cafeId UNIQUEIDENTIFIER = '48CA0000-0000-4000-8000-000000000001';
DECLARE @cafeContent NVARCHAR(MAX) = N'{
  "learnerBrief": "Bạn đang ghé một quán cà phê nhỏ vào buổi sáng. Hãy gọi đồ uống yêu thích, chọn kích cỡ hoặc tùy chọn phù hợp, hỏi giá tiền và cảm ơn nhân viên một cách lịch sự.",
  "estimatedMinutes": 5,
  "objectives": [
    {"id": "order_drink", "title": "Order a drink politely", "criteria": "Learner clearly requests a specific drink using polite phrasing or clear intent.", "required": true},
    {"id": "ask_price", "title": "Ask the price", "criteria": "Learner asks how much their order costs or checks the total price.", "required": true},
    {"id": "thank_server", "title": "Thank the café server", "criteria": "Learner expresses thanks politely before finishing the transaction.", "required": true}
  ],
  "vocabulary": ["iced latte", "americano", "oat milk", "medium", "large", "for here", "to go", "croissant"],
  "samplePhrases": ["Could I have a medium iced latte, please?", "How much is the total?", "Thank you so much, have a great day!"],
  "constraints": ["Ask one short question at a time", "Keep sentences natural and friendly at A2 level", "Offer a small snack or size option naturally"],
  "assessmentNotes": "Accept any natural polite drink request. Minor grammar or ASR near-misses should be coached gently without failing a clearly understood goal.",
  "questions": []
}';

IF EXISTS (SELECT 1 FROM dbo.speaking_scenarios WHERE id = @cafeId)
BEGIN
    UPDATE dbo.speaking_scenarios
    SET title          = N'Ordering at a café',
        topic_ids_json = @jsonDaily,
        content_json   = @cafeContent,
        updated_at     = SYSUTCDATETIME()
    WHERE id = @cafeId;

    UPDATE dbo.speaking_scenario_versions
    SET title          = N'Ordering at a café',
        topic_ids_json = @jsonDaily,
        content_json   = @cafeContent
    WHERE scenario_id = @cafeId AND version_no = 1;
END

-- ============================================================================
-- 2.4. Seed 4 tình huống ROLEPLAY mới (A2, B1, B2, C1)
-- ============================================================================

-- (1) Hotel Check-in (A2 · ROLEPLAY · Travel)
DECLARE @hotelId UNIQUEIDENTIFIER = '48CA0000-0000-4000-8000-000000000002';
DECLARE @hotelContent NVARCHAR(MAX) = N'{
  "learnerBrief": "Bạn vừa đến khách sạn sau chuyến bay dài. Hãy xác nhận đặt phòng, hỏi mật khẩu Wi-Fi hoặc giờ ăn sáng và đề nghị một phòng yên tĩnh nếu có thể.",
  "estimatedMinutes": 5,
  "objectives": [
    {"id": "confirm_booking", "title": "Confirm your reservation details", "criteria": "Learner provides their name or booking details to check in.", "required": true},
    {"id": "room_preference", "title": "Request a room preference", "criteria": "Learner politely asks for a quiet room, high floor, or specific preference.", "required": true},
    {"id": "ask_amenity", "title": "Ask about breakfast or Wi-Fi", "criteria": "Learner asks about breakfast hours, Wi-Fi access, or check-out time.", "required": true}
  ],
  "vocabulary": ["reservation", "check-in", "quiet room", "key card", "breakfast buffet", "Wi-Fi password", "check-out"],
  "samplePhrases": ["Hi, I have a reservation under the name...", "Would it be possible to get a quiet room?", "What time is breakfast served?"],
  "constraints": ["Be welcoming and concise at A2 level", "Ask one check-in question at a time", "Confirm room number and breakfast hours clearly"],
  "assessmentNotes": "Focus on polite requests and clear communication of travel needs.",
  "questions": []
}';

IF NOT EXISTS (SELECT 1 FROM dbo.speaking_scenarios WHERE id = @hotelId)
BEGIN
    INSERT INTO dbo.speaking_scenarios (
        id, slug, status, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, published_version, created_at, updated_at, content_json,
        draft_revision, published_revision, lesson_mode
    ) VALUES (
        @hotelId, N'hotel-check-in', N'PUBLISHED', N'A2',
        N'Hotel Check-in',
        N'Confirm your reservation, request a quiet room, and ask about hotel amenities.',
        N'Hotel guest', N'Hotel receptionist',
        N'You have just arrived at Riverside Boutique Hotel in the afternoon. Your reservation is for two nights in a standard double room. Breakfast is served from 7:00 to 10:00 AM.',
        N'Good afternoon! Welcome to Riverside Hotel. How may I help you today?',
        N'["Confirm your reservation details","Request a room preference","Ask about breakfast or Wi-Fi"]',
        @jsonTravel, 1, SYSUTCDATETIME(), SYSUTCDATETIME(), @hotelContent, 1, 1, N'ROLEPLAY'
    );

    INSERT INTO dbo.speaking_scenario_versions (
        scenario_id, version_no, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, prompt_version, published_at, content_json, lesson_mode
    ) VALUES (
        @hotelId, 1, N'A2',
        N'Hotel Check-in',
        N'Confirm your reservation, request a quiet room, and ask about hotel amenities.',
        N'Hotel guest', N'Hotel receptionist',
        N'You have just arrived at Riverside Boutique Hotel in the afternoon. Your reservation is for two nights in a standard double room. Breakfast is served from 7:00 to 10:00 AM.',
        N'Good afternoon! Welcome to Riverside Hotel. How may I help you today?',
        N'["Confirm your reservation details","Request a room preference","Ask about breakfast or Wi-Fi"]',
        @jsonTravel, N'speaking-conversation-v1', SYSUTCDATETIME(), @hotelContent, N'ROLEPLAY'
    );
END

-- (2) Doctor's Appointment (B1 · ROLEPLAY · Health)
DECLARE @doctorId UNIQUEIDENTIFIER = '48CA0000-0000-4000-8000-000000000003';
DECLARE @doctorContent NVARCHAR(MAX) = N'{
  "learnerBrief": "Bạn đi khám vì bị đau họng và hơi sốt vài ngày gần đây. Hãy mô tả triệu chứng, trả lời câu hỏi của bác sĩ về thời gian và dị ứng, sau đó hỏi cách uống thuốc và nghỉ ngơi.",
  "estimatedMinutes": 8,
  "objectives": [
    {"id": "describe_symptoms", "title": "Describe your symptoms clearly", "criteria": "Learner describes at least two symptoms or clearly explains how they feel.", "required": true},
    {"id": "explain_duration", "title": "Explain when symptoms started", "criteria": "Learner states how long they have had the symptoms or how they progressed.", "required": true},
    {"id": "ask_treatment", "title": "Ask about medicine or recovery advice", "criteria": "Learner asks how to take prescribed medicine or what to do to recover.", "required": true}
  ],
  "vocabulary": ["sore throat", "mild fever", "cough", "allergy", "prescription", "dosage", "rest", "side effects"],
  "samplePhrases": ["I have had a sore throat and a mild fever for three days.", "I am not allergic to any medication.", "How many times a day should I take this?"],
  "constraints": ["Stay empathetic, calm, and clear at B1 level", "Ask one follow-up medical question at a time", "Keep advice safe and generic for roleplay practice"],
  "assessmentNotes": "Reward accurate present perfect / past time expressions for symptom duration and clear clarifying questions.",
  "questions": []
}';

IF NOT EXISTS (SELECT 1 FROM dbo.speaking_scenarios WHERE id = @doctorId)
BEGIN
    INSERT INTO dbo.speaking_scenarios (
        id, slug, status, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, published_version, created_at, updated_at, content_json,
        draft_revision, published_revision, lesson_mode
    ) VALUES (
        @doctorId, N'doctors-appointment', N'PUBLISHED', N'B1',
        N'At the Doctor''s Clinic',
        N'Explain your symptoms, answer follow-up health questions, and confirm treatment instructions.',
        N'Patient', N'General practitioner',
        N'You are visiting a neighborhood clinic because you have not felt well for a few days. The doctor needs to understand your symptoms, duration, and any medication allergies before recommending rest and treatment.',
        N'Hello! Please have a seat. What brings you into the clinic today?',
        N'["Describe your symptoms clearly","Explain when symptoms started","Ask about medicine or recovery advice"]',
        @jsonHealth, 1, SYSUTCDATETIME(), SYSUTCDATETIME(), @doctorContent, 1, 1, N'ROLEPLAY'
    );

    INSERT INTO dbo.speaking_scenario_versions (
        scenario_id, version_no, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, prompt_version, published_at, content_json, lesson_mode
    ) VALUES (
        @doctorId, 1, N'B1',
        N'At the Doctor''s Clinic',
        N'Explain your symptoms, answer follow-up health questions, and confirm treatment instructions.',
        N'Patient', N'General practitioner',
        N'You are visiting a neighborhood clinic because you have not felt well for a few days. The doctor needs to understand your symptoms, duration, and any medication allergies before recommending rest and treatment.',
        N'Hello! Please have a seat. What brings you into the clinic today?',
        N'["Describe your symptoms clearly","Explain when symptoms started","Ask about medicine or recovery advice"]',
        @jsonHealth, N'speaking-conversation-v1', SYSUTCDATETIME(), @doctorContent, N'ROLEPLAY'
    );
END

-- (3) Job Interview: Product & Engineering Role (B2 · ROLEPLAY · Work & Career)
DECLARE @interviewId UNIQUEIDENTIFIER = '48CA0000-0000-4000-8000-000000000004';
DECLARE @interviewContent NVARCHAR(MAX) = N'{
  "learnerBrief": "Bạn đang tham gia vòng phỏng vấn với Quản lý tuyển dụng. Hãy giới thiệu ngắn gọn kinh nghiệm, chia sẻ một thử thách thực tế bạn từng giải quyết theo hướng kết quả và đặt một câu hỏi thông minh về đội nhóm.",
  "estimatedMinutes": 10,
  "objectives": [
    {"id": "intro_background", "title": "Summarize your relevant experience", "criteria": "Learner introduces their background, key skills, or recent role clearly.", "required": true},
    {"id": "share_challenge", "title": "Describe a problem you solved", "criteria": "Learner explains a concrete project challenge, their action, and the outcome.", "required": true},
    {"id": "ask_interviewer", "title": "Ask a thoughtful question about the role", "criteria": "Learner asks a meaningful question about team culture, priorities, or expectations.", "required": true}
  ],
  "vocabulary": ["cross-functional", "ownership", "trade-off", "deliverable", "deadline", "scalable", "collaboration", "impact"],
  "samplePhrases": ["In my previous role, I focused primarily on...", "One challenging situation was when...", "What does success look like in the first 90 days?"],
  "constraints": ["Conduct a realistic, professional B2 interview", "Ask one focused behavioral question at a time", "Probe briefly for concrete outcomes without lecturing"],
  "assessmentNotes": "Evaluate structure, clarity, professional register, and tense consistency when recounting past achievements.",
  "questions": []
}';

IF NOT EXISTS (SELECT 1 FROM dbo.speaking_scenarios WHERE id = @interviewId)
BEGIN
    INSERT INTO dbo.speaking_scenarios (
        id, slug, status, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, published_version, created_at, updated_at, content_json,
        draft_revision, published_revision, lesson_mode
    ) VALUES (
        @interviewId, N'job-interview-practice', N'PUBLISHED', N'B2',
        N'Job Interview: Hiring Manager Round',
        N'Introduce your experience, explain how you solved a real challenge, and ask insightful questions.',
        N'Job candidate', N'Hiring manager',
        N'You are interviewing for a mid-level specialist role at an international tech company. The hiring manager wants to understand your background, problem-solving style, and curiosity about the team.',
        N'Thanks for joining today! To kick things off, could you walk me through your background and what drew you to this role?',
        N'["Summarize your relevant experience","Describe a problem you solved","Ask a thoughtful question about the role"]',
        @jsonWork, 1, SYSUTCDATETIME(), SYSUTCDATETIME(), @interviewContent, 1, 1, N'ROLEPLAY'
    );

    INSERT INTO dbo.speaking_scenario_versions (
        scenario_id, version_no, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, prompt_version, published_at, content_json, lesson_mode
    ) VALUES (
        @interviewId, 1, N'B2',
        N'Job Interview: Hiring Manager Round',
        N'Introduce your experience, explain how you solved a real challenge, and ask insightful questions.',
        N'Job candidate', N'Hiring manager',
        N'You are interviewing for a mid-level specialist role at an international tech company. The hiring manager wants to understand your background, problem-solving style, and curiosity about the team.',
        N'Thanks for joining today! To kick things off, could you walk me through your background and what drew you to this role?',
        N'["Summarize your relevant experience","Describe a problem you solved","Ask a thoughtful question about the role"]',
        @jsonWork, N'speaking-conversation-v1', SYSUTCDATETIME(), @interviewContent, N'ROLEPLAY'
    );
END

-- (4) Pitching an AI Feature to Stakeholders (C1 · ROLEPLAY · Technology & Society)
DECLARE @pitchId UNIQUEIDENTIFIER = '48CA0000-0000-4000-8000-000000000005';
DECLARE @pitchContent NVARCHAR(MAX) = N'{
  "learnerBrief": "Bạn là người đề xuất tích hợp tính năng AI vào sản phẩm học tập. Hãy trình bày giá trị cốt lõi cho người dùng, giải đáp phản biện về chi phí/rủi ro từ Giám đốc sản phẩm và đề xuất kế hoạch thử nghiệm (pilot) có thể đo lường.",
  "estimatedMinutes": 10,
  "objectives": [
    {"id": "articulate_value", "title": "Articulate clear user value", "criteria": "Learner clearly explains the problem solved and value created for users.", "required": true},
    {"id": "address_tradeoffs", "title": "Address cost or risk pushback", "criteria": "Learner responds constructively to concerns about cost, accuracy, or privacy.", "required": true},
    {"id": "propose_pilot", "title": "Propose a measurable pilot plan", "criteria": "Learner outlines a bounded rollout or concrete success metric to validate the feature.", "required": true}
  ],
  "vocabulary": ["value proposition", "guardrails", "latency", "unit economics", "phased rollout", "retention", "trade-off", "benchmark"],
  "samplePhrases": ["The core problem we are solving is...", "To keep operating costs predictable, we can...", "I propose running a two-week pilot with a clear retention metric."],
  "constraints": ["Play a sharp but constructive VP of Product at C1 level", "Challenge one assumption at a time (cost, quality, or privacy)", "Keep turns concise so the learner does most of the speaking"],
  "assessmentNotes": "Expect nuanced hedging, persuasive signposting, and precise vocabulary appropriate for executive C1 communication.",
  "questions": []
}';

IF NOT EXISTS (SELECT 1 FROM dbo.speaking_scenarios WHERE id = @pitchId)
BEGIN
    INSERT INTO dbo.speaking_scenarios (
        id, slug, status, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, published_version, created_at, updated_at, content_json,
        draft_revision, published_revision, lesson_mode
    ) VALUES (
        @pitchId, N'pitching-ai-feature', N'PUBLISHED', N'C1',
        N'Pitching an AI Feature to Stakeholders',
        N'Present a product proposal, handle tough cost and quality pushback, and align on a pilot.',
        N'Product lead', N'VP of Product',
        N'You are pitching a new AI coaching feature during a quarterly roadmap review. The VP of Product is interested in learner outcomes but cautious about inference cost, latency, and hallucination risks.',
        N'I saw your proposal for adding live AI coaching to the roadmap. Give me the short version: why should we prioritize this quarter over core reliability work?',
        N'["Articulate clear user value","Address cost or risk pushback","Propose a measurable pilot plan"]',
        @jsonTech, 1, SYSUTCDATETIME(), SYSUTCDATETIME(), @pitchContent, 1, 1, N'ROLEPLAY'
    );

    INSERT INTO dbo.speaking_scenario_versions (
        scenario_id, version_no, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, prompt_version, published_at, content_json, lesson_mode
    ) VALUES (
        @pitchId, 1, N'C1',
        N'Pitching an AI Feature to Stakeholders',
        N'Present a product proposal, handle tough cost and quality pushback, and align on a pilot.',
        N'Product lead', N'VP of Product',
        N'You are pitching a new AI coaching feature during a quarterly roadmap review. The VP of Product is interested in learner outcomes but cautious about inference cost, latency, and hallucination risks.',
        N'I saw your proposal for adding live AI coaching to the roadmap. Give me the short version: why should we prioritize this quarter over core reliability work?',
        N'["Articulate clear user value","Address cost or risk pushback","Propose a measurable pilot plan"]',
        @jsonTech, N'speaking-conversation-v1', SYSUTCDATETIME(), @pitchContent, N'ROLEPLAY'
    );
END

-- ============================================================================
-- 2.5. Seed 3 bài NÓI THEO CHỦ ĐỀ (TOPIC SPEAKING: A1, B1, B2)
-- ============================================================================

-- (5) My Daily Routine (A1 · TOPIC · Daily Life)
DECLARE @topicRoutineId UNIQUEIDENTIFIER = '48CA0000-0000-4000-8000-000000000006';
DECLARE @topicRoutineContent NVARCHAR(MAX) = N'{
  "learnerBrief": "Trả lời lần lượt 3 câu hỏi ngắn về thói quen sinh hoạt mỗi ngày của bạn. Nói tự nhiên bằng thì hiện tại đơn và chuyển sang câu tiếp theo khi bạn đã trả lời xong.",
  "estimatedMinutes": 5,
  "objectives": [
    {"id": "morning_habit", "title": "Share your morning routine", "criteria": "Learner states what time they wake up or mentions at least one morning activity.", "required": true},
    {"id": "daytime_activity", "title": "Describe your work or study day", "criteria": "Learner describes what they usually do during the day.", "required": true},
    {"id": "evening_unwind", "title": "Talk about how you relax in the evening", "criteria": "Learner mentions an evening habit or bedtime routine.", "required": true}
  ],
  "vocabulary": ["wake up", "brush my teeth", "commute", "have lunch", "go for a walk", "cook dinner", "go to bed"],
  "samplePhrases": ["I usually wake up around 7 a.m.", "During the day, I work at my computer.", "In the evening, I like to read or watch a short show."],
  "constraints": ["Use warm, simple A1 English", "Stay strictly on the current question and ask at most one gentle follow-up", "Never jump ahead to future topic questions"],
  "assessmentNotes": "Encourage basic present simple sentences and time expressions (at 7 a.m., in the morning, usually).",
  "questions": [
    {"id": "q1", "prompt": "What time do you usually wake up, and what is the first thing you do in the morning?", "followUps": ["Do you drink coffee or tea in the morning?"], "targetSeconds": 60},
    {"id": "q2", "prompt": "What do you normally do during the daytime on weekdays?", "followUps": ["What part of your day is the busiest?"], "targetSeconds": 60},
    {"id": "q3", "prompt": "How do you like to relax in the evening before going to sleep?", "followUps": ["What time do you usually go to bed?"], "targetSeconds": 60}
  ]
}';

IF NOT EXISTS (SELECT 1 FROM dbo.speaking_scenarios WHERE id = @topicRoutineId)
BEGIN
    INSERT INTO dbo.speaking_scenarios (
        id, slug, status, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, published_version, created_at, updated_at, content_json,
        draft_revision, published_revision, lesson_mode
    ) VALUES (
        @topicRoutineId, N'my-daily-routine', N'PUBLISHED', N'A1',
        N'My Daily Routine',
        N'Answer 3 guided questions about your morning, daytime, and evening habits.',
        N'Speaker', N'Speaking coach',
        N'A beginner-friendly Topic Speaking practice about everyday habits, schedules, and simple free-time activities.',
        N'What time do you usually wake up, and what is the first thing you do in the morning?',
        N'["Share your morning routine","Describe your work or study day","Talk about how you relax in the evening"]',
        @jsonDaily, 1, SYSUTCDATETIME(), SYSUTCDATETIME(), @topicRoutineContent, 1, 1, N'TOPIC'
    );

    INSERT INTO dbo.speaking_scenario_versions (
        scenario_id, version_no, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, prompt_version, published_at, content_json, lesson_mode
    ) VALUES (
        @topicRoutineId, 1, N'A1',
        N'My Daily Routine',
        N'Answer 3 guided questions about your morning, daytime, and evening habits.',
        N'Speaker', N'Speaking coach',
        N'A beginner-friendly Topic Speaking practice about everyday habits, schedules, and simple free-time activities.',
        N'What time do you usually wake up, and what is the first thing you do in the morning?',
        N'["Share your morning routine","Describe your work or study day","Talk about how you relax in the evening"]',
        @jsonDaily, N'speaking-conversation-v1', SYSUTCDATETIME(), @topicRoutineContent, N'TOPIC'
    );
END

-- (6) Memorable Travel Experiences (B1 · TOPIC · Travel)
DECLARE @topicTravelId UNIQUEIDENTIFIER = '48CA0000-0000-4000-8000-000000000007';
DECLARE @topicTravelContent NVARCHAR(MAX) = N'{
  "learnerBrief": "Luyện kể chuyện và nêu cảm nhận qua 3 câu hỏi nối tiếp về du lịch: chuyến đi đáng nhớ nhất, một sự cố bất ngờ và điểm đến mơ ước tiếp theo của bạn.",
  "estimatedMinutes": 8,
  "objectives": [
    {"id": "describe_trip", "title": "Describe a memorable past trip", "criteria": "Learner names a destination and explains what made the trip memorable using past tense.", "required": true},
    {"id": "handle_challenge", "title": "Explain a travel challenge or surprise", "criteria": "Learner recounts a small problem, surprise, or lesson learned while traveling.", "required": true},
    {"id": "future_destination", "title": "Share a future dream destination", "criteria": "Learner describes a place they want to visit next and gives at least one reason why.", "required": true}
  ],
  "vocabulary": ["itinerary", "scenery", "local cuisine", "delayed flight", "unforgettable", "off the beaten path", "souvenir"],
  "samplePhrases": ["One of the most memorable trips I ever took was to...", "What surprised me most was...", "If I had the chance, I would love to visit..."],
  "constraints": ["Keep follow-up questions engaging at B1 level", "Stay on the current topic question until the server advances", "Respond briefly so the learner practices extended answers"],
  "assessmentNotes": "Check past tense storytelling, descriptive adjectives, and clear cause-and-effect linking words.",
  "questions": [
    {"id": "q1", "prompt": "Tell me about one of the most memorable trips you have ever taken. Where did you go and who were you with?", "followUps": ["What was your favorite moment from that trip?"], "targetSeconds": 90},
    {"id": "q2", "prompt": "Have you ever faced an unexpected challenge or funny surprise while traveling? How did you handle it?", "followUps": ["What did you learn from that experience?"], "targetSeconds": 90},
    {"id": "q3", "prompt": "Which destination is at the top of your bucket list right now, and why do you want to visit it?", "followUps": ["What is the first thing you would do once you arrive?"], "targetSeconds": 90}
  ]
}';

IF NOT EXISTS (SELECT 1 FROM dbo.speaking_scenarios WHERE id = @topicTravelId)
BEGIN
    INSERT INTO dbo.speaking_scenarios (
        id, slug, status, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, published_version, created_at, updated_at, content_json,
        draft_revision, published_revision, lesson_mode
    ) VALUES (
        @topicTravelId, N'memorable-travel-experiences', N'PUBLISHED', N'B1',
        N'Memorable Travel Experiences',
        N'Practise storytelling across 3 topic questions about past trips, surprises, and dream destinations.',
        N'Speaker', N'Speaking examiner',
        N'A B1 Topic Speaking session focused on narrating past travel experiences, explaining challenges, and expressing future plans.',
        N'Tell me about one of the most memorable trips you have ever taken. Where did you go and who were you with?',
        N'["Describe a memorable past trip","Explain a travel challenge or surprise","Share a future dream destination"]',
        @jsonTravel, 1, SYSUTCDATETIME(), SYSUTCDATETIME(), @topicTravelContent, 1, 1, N'TOPIC'
    );

    INSERT INTO dbo.speaking_scenario_versions (
        scenario_id, version_no, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, prompt_version, published_at, content_json, lesson_mode
    ) VALUES (
        @topicTravelId, 1, N'B1',
        N'Memorable Travel Experiences',
        N'Practise storytelling across 3 topic questions about past trips, surprises, and dream destinations.',
        N'Speaker', N'Speaking examiner',
        N'A B1 Topic Speaking session focused on narrating past travel experiences, explaining challenges, and expressing future plans.',
        N'Tell me about one of the most memorable trips you have ever taken. Where did you go and who were you with?',
        N'["Describe a memorable past trip","Explain a travel challenge or surprise","Share a future dream destination"]',
        @jsonTravel, N'speaking-conversation-v1', SYSUTCDATETIME(), @topicTravelContent, N'TOPIC'
    );
END

-- (7) Remote Work & Work-Life Balance (B2 · TOPIC · Work & Career)
DECLARE @topicRemoteId UNIQUEIDENTIFIER = '48CA0000-0000-4000-8000-000000000008';
DECLARE @topicRemoteContent NVARCHAR(MAX) = N'{
  "learnerBrief": "Thảo luận chuyên sâu qua 3 câu hỏi chủ đề về làm việc từ xa và cân bằng cuộc sống: trình bày quan điểm cá nhân, nêu ưu/nhược điểm và dự đoán xu hướng tương lai.",
  "estimatedMinutes": 10,
  "objectives": [
    {"id": "compare_work_styles", "title": "Compare remote and office work", "criteria": "Learner compares at least one advantage and one drawback of remote or hybrid work.", "required": true},
    {"id": "share_boundaries", "title": "Explain how to protect work-life balance", "criteria": "Learner gives concrete habits or boundaries that help stay productive without burnout.", "required": true},
    {"id": "predict_future", "title": "Express a reasoned opinion about the future", "criteria": "Learner states a clear opinion about how workplaces will evolve with supporting reasoning.", "required": true}
  ],
  "vocabulary": ["hybrid model", "deep focus", "burnout", "commute", "async communication", "boundaries", "flexibility", "team cohesion"],
  "samplePhrases": ["On the one hand, remote work saves hours of commuting...", "To avoid burnout, I make a point of...", "In the long run, I believe hybrid schedules will..."],
  "constraints": ["Facilitate a natural B2 discussion", "Stay on the active question and ask at most one probing follow-up", "Avoid giving long speeches yourself"],
  "assessmentNotes": "Assess opinion framing, contrast connectors (however, on the other hand, whereas), and precise workplace vocabulary.",
  "questions": [
    {"id": "q1", "prompt": "Do you prefer working remotely, in an office, or in a hybrid setup? What are the main pros and cons for you?", "followUps": ["Has your preference changed over the past few years?"], "targetSeconds": 120},
    {"id": "q2", "prompt": "What habits or boundaries help people stay productive without burning out when working from home?", "followUps": ["What is the biggest distraction you personally have to manage?"], "targetSeconds": 120},
    {"id": "q3", "prompt": "How do you think company culture and office spaces will evolve over the next five years?", "followUps": ["Do you think junior employees need more in-person mentoring?"], "targetSeconds": 120}
  ]
}';

IF NOT EXISTS (SELECT 1 FROM dbo.speaking_scenarios WHERE id = @topicRemoteId)
BEGIN
    INSERT INTO dbo.speaking_scenarios (
        id, slug, status, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, published_version, created_at, updated_at, content_json,
        draft_revision, published_revision, lesson_mode
    ) VALUES (
        @topicRemoteId, N'remote-work-life-balance', N'PUBLISHED', N'B2',
        N'Remote Work & Work-Life Balance',
        N'Discuss pros and cons of hybrid work, healthy boundaries, and the future of workplaces.',
        N'Speaker', N'Discussion facilitator',
        N'A B2 Topic Speaking module focused on structured argumentation, balanced comparisons, and workplace vocabulary.',
        N'Do you prefer working remotely, in an office, or in a hybrid setup? What are the main pros and cons for you?',
        N'["Compare remote and office work","Explain how to protect work-life balance","Express a reasoned opinion about the future"]',
        @jsonWork, 1, SYSUTCDATETIME(), SYSUTCDATETIME(), @topicRemoteContent, 1, 1, N'TOPIC'
    );

    INSERT INTO dbo.speaking_scenario_versions (
        scenario_id, version_no, level, title, summary, learner_role, partner_role, background, opening,
        goals_json, topic_ids_json, prompt_version, published_at, content_json, lesson_mode
    ) VALUES (
        @topicRemoteId, 1, N'B2',
        N'Remote Work & Work-Life Balance',
        N'Discuss pros and cons of hybrid work, healthy boundaries, and the future of workplaces.',
        N'Speaker', N'Discussion facilitator',
        N'A B2 Topic Speaking module focused on structured argumentation, balanced comparisons, and workplace vocabulary.',
        N'Do you prefer working remotely, in an office, or in a hybrid setup? What are the main pros and cons for you?',
        N'["Compare remote and office work","Explain how to protect work-life balance","Express a reasoned opinion about the future"]',
        @jsonWork, N'speaking-conversation-v1', SYSUTCDATETIME(), @topicRemoteContent, N'TOPIC'
    );
END

COMMIT TRAN;
GO

-- ============================================================================
-- PHẦN 3: VERIFICATION QUERIES (Kiểm tra kết quả sau khi chạy)
-- ============================================================================
SELECT id, name, name_en, slug, is_active FROM tnenglish.dbo.topics ORDER BY id;
SELECT id, slug, level, lesson_mode, status, published_version, topic_ids_json, title
FROM tnenglish_speaking.dbo.speaking_scenarios ORDER BY lesson_mode, level, slug;
SELECT id, catalog_enabled, new_sessions_enabled, realtime_enabled, webrtc_enabled,
       turn_based_enabled, reports_enabled, topic_speaking_enabled, free_talk_enabled,
       numeric_rubric_enabled, live_objective_eval_enabled, row_version
FROM tnenglish_speaking.dbo.speaking_runtime_settings WHERE id = 1;
GO

-- ============================================================================
-- PHẦN 4: KỊCH BẢN ROLLBACK (Chỉ chạy thủ công khi cần hoàn tác)
-- ============================================================================
/*
USE tnenglish_speaking;
BEGIN TRAN;
DELETE FROM dbo.speaking_scenario_versions
WHERE scenario_id IN (
    '48CA0000-0000-4000-8000-000000000002',
    '48CA0000-0000-4000-8000-000000000003',
    '48CA0000-0000-4000-8000-000000000004',
    '48CA0000-0000-4000-8000-000000000005',
    '48CA0000-0000-4000-8000-000000000006',
    '48CA0000-0000-4000-8000-000000000007',
    '48CA0000-0000-4000-8000-000000000008'
);
DELETE FROM dbo.speaking_scenarios
WHERE id IN (
    '48CA0000-0000-4000-8000-000000000002',
    '48CA0000-0000-4000-8000-000000000003',
    '48CA0000-0000-4000-8000-000000000004',
    '48CA0000-0000-4000-8000-000000000005',
    '48CA0000-0000-4000-8000-000000000006',
    '48CA0000-0000-4000-8000-000000000007',
    '48CA0000-0000-4000-8000-000000000008'
);
UPDATE dbo.speaking_runtime_settings
SET topic_speaking_enabled = 0, free_talk_enabled = 0, turn_based_enabled = 0, row_version = row_version + 1
WHERE id = 1;
COMMIT TRAN;

USE tnenglish;
BEGIN TRAN;
DELETE FROM dbo.topics WHERE slug IN (N'doi-song', N'cong-viec', N'suc-khoe', N'cong-nghe');
COMMIT TRAN;
*/
