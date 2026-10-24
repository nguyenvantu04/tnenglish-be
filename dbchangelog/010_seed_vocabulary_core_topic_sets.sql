/* =====================================================================================
   FILE     : 010_seed_vocabulary_core_topic_sets.sql
   MỤC ĐÍCH: Nạp bộ từ vựng nền tảng đầu tiên (60 từ / 3 unit) cho chức năng luyện từ vựng.
             Đây là dữ liệu KHỞI TẠO (seed) nội bộ, biên soạn mới — không copy từ nguồn nào.

   BẢNG BỊ TÁC ĐỘNG (theo thứ tự chèn, tôn trọng FK):
     1. categories                – thêm 1 tag phân loại "Từ vựng nền tảng"
     2. vocabulary_sets           – thêm 1 bộ từ vựng (sách) "Core Topics A2–B2"
     3. vocabulary_set_categories – nối bộ từ vựng với tag (bảng trung gian M2M)
     4. word_sets                 – thêm 3 unit (Daily Routines / Work & Office / Travel)
     5. vocabularies              – thêm 60 từ, mỗi từ thuộc 1 word_set

   ĐẶC ĐIỂM
     - Idempotent: chạy lại nhiều lần không sinh dữ liệu trùng (mọi INSERT đều có guard
       NOT EXISTS theo slug / theo (word_set_id, word)).
     - KHÔNG thay đổi schema => không phải BREAKING, không cần migrate cấu trúc.
     - audio_url để NULL có chủ đích: FE (flashcard-practice) đã có fallback TTS khi
       audioUrl rỗng -> playAudio(null, word). Không cần file audio thật cho bản seed này.
     - image_url để NULL: ảnh sẽ do bước riêng bổ sung (xem ghi chú cuối file).

   LƯU Ý KHI CHẠY: chạy trên database của tnenglish, KHÔNG chạy trên môi trường production
   nếu chưa backup. Toàn bộ nằm trong 1 transaction, lỗi sẽ tự rollback.
   ===================================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;   -- lỗi runtime -> rollback toàn bộ, không để dữ liệu nửa vời

BEGIN TRAN;

/* ---------------------------------------------------------------------------------
   BƯỚC 1 — CATEGORY (tag phân loại để FE filter)
   Dùng slug làm khoá tự nhiên: slug là UNIQUE nên guard theo slug là an toàn.
   --------------------------------------------------------------------------------- */
DECLARE @categoryId BIGINT;
DECLARE @categorySlug VARCHAR(100) = 'tu-vung-nen-tang';

IF NOT EXISTS (SELECT 1 FROM categories WHERE slug = @categorySlug)
BEGIN
    INSERT INTO categories (name, slug, description, display_order, created_at, updated_at)
    VALUES (N'Từ vựng nền tảng',
            @categorySlug,
            N'Bộ từ vựng nền tảng theo chủ đề đời sống, công việc và du lịch (A2–B2).',
            0,
            SYSDATETIME(), SYSDATETIME());
END

SELECT @categoryId = id FROM categories WHERE slug = @categorySlug;

/* ---------------------------------------------------------------------------------
   BƯỚC 2 — VOCABULARY_SET (một "bộ từ vựng" / sách)
   access_level = 'FREE' để mọi user truy cập được ngay (Plan enum: FREE | PREMIUM).
   is_published = 1 để hiển thị trên UI (chưa publish thì bị ẩn).
   --------------------------------------------------------------------------------- */
DECLARE @setId BIGINT;
DECLARE @setSlug VARCHAR(200) = 'core-topics-a2-b2';

IF NOT EXISTS (SELECT 1 FROM vocabulary_sets WHERE slug = @setSlug)
BEGIN
    INSERT INTO vocabulary_sets (name, slug, description, thumbnail_url, level,
                                 access_level, display_order, is_published, created_at, updated_at)
    VALUES (N'Core Topics A2–B2',
            @setSlug,
            N'Bộ từ vựng nền tảng gồm 3 unit theo chủ đề: sinh hoạt hằng ngày, công việc & văn phòng, du lịch & di chuyển.',
            NULL,
            'B1',
            'FREE',
            0,
            1,
            SYSDATETIME(), SYSDATETIME());
END

SELECT @setId = id FROM vocabulary_sets WHERE slug = @setSlug;

/* ---------------------------------------------------------------------------------
   BƯỚC 3 — NỐI SET <-> CATEGORY (bảng trung gian vocabulary_set_categories)
   --------------------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM vocabulary_set_categories
               WHERE vocabulary_set_id = @setId AND category_id = @categoryId)
BEGIN
    INSERT INTO vocabulary_set_categories (vocabulary_set_id, category_id)
    VALUES (@setId, @categoryId);
END

/* ---------------------------------------------------------------------------------
   BƯỚC 4 — WORD_SETS (3 unit)
   Ràng buộc uk_word_set_set_and_order(vocabulary_set_id, display_order):
   display_order phải khác nhau trong cùng 1 vocabulary_set -> dùng 1, 2, 3.
   --------------------------------------------------------------------------------- */
DECLARE @ws1 BIGINT, @ws2 BIGINT, @ws3 BIGINT;

IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 1)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 1 – Daily Routines', N'Sinh hoạt hằng ngày: thức dậy, việc nhà, thói quen.',
            @setId, 1, SYSDATETIME(), SYSDATETIME());

IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 2)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 2 – Work & Office', N'Công việc & văn phòng: họp, hạn chót, đồng nghiệp.',
            @setId, 2, SYSDATETIME(), SYSDATETIME());

IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 3)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 3 – Travel & Transport', N'Du lịch & di chuyển: sân bay, hành lý, chuyến đi.',
            @setId, 3, SYSDATETIME(), SYSDATETIME());

SELECT @ws1 = id FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 1;
SELECT @ws2 = id FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 2;
SELECT @ws3 = id FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 3;

/* ---------------------------------------------------------------------------------
   BƯỚC 5 — VOCABULARIES (60 từ)
   Dùng table variable để chèn 1 lượt, gọn và dễ soát hơn 60 câu INSERT rời.
   Cột `unit` chỉ dùng nội bộ để map sang word_set id, KHÔNG được chèn vào bảng.

   part_of_speech phải khớp enum PartOfSpeech:
     NOUN | VERB | ADJECTIVE | ADVERB | PREPOSITION | CONJUNCTION
     | PRONOUN | DETERMINER | INTERJECTION | PHRASAL_VERB
   level phải khớp enum Level: A1 | A2 | B1 | B2 | C1 | C2
   --------------------------------------------------------------------------------- */
DECLARE @words TABLE (
    unit          INT,
    word          NVARCHAR(100),
    meaning       NVARCHAR(255),
    pronunciation NVARCHAR(255),
    example       NVARCHAR(1000),
    pos           VARCHAR(20),
    lvl           VARCHAR(20)
);

-- ---------- UNIT 1: Daily Routines (20 từ) ----------
INSERT INTO @words (unit, word, meaning, pronunciation, example, pos, lvl) VALUES
(1, N'wake up',     N'thức dậy',                          N'/weɪk ʌp/',        N'I wake up at six every morning.',                        'PHRASAL_VERB', 'A1'),
(1, N'breakfast',   N'bữa sáng',                          N'/ˈbrekfəst/',      N'She has breakfast with her family.',                     'NOUN',         'A1'),
(1, N'shower',      N'vòi sen; việc tắm',                 N'/ˈʃaʊə(r)/',       N'I take a shower before breakfast.',                      'NOUN',         'A1'),
(1, N'bedtime',     N'giờ đi ngủ',                        N'/ˈbedtaɪm/',       N'The children''s bedtime is at nine.',                    'NOUN',         'A1'),
(1, N'breakfast',   NULL, NULL, NULL, NULL, NULL),        -- dòng chống lệch: bị loại ở WHERE bên dưới
(1, N'routine',     N'thói quen, nếp sinh hoạt',          N'/ruːˈtiːn/',       N'Exercise is part of my daily routine.',                   'NOUN',         'A2'),
(1, N'alarm',       N'đồng hồ báo thức',                  N'/əˈlɑːm/',         N'My alarm goes off at half past five.',                    'NOUN',         'A2'),
(1, N'laundry',     N'quần áo giặt; việc giặt giũ',       N'/ˈlɔːndri/',       N'I do the laundry every Sunday.',                          'NOUN',         'A2'),
(1, N'grocery',     N'hàng tạp hoá',                      N'/ˈɡrəʊsəri/',      N'I need to buy some groceries.',                           'NOUN',         'A2'),
(1, N'nap',         N'giấc ngủ ngắn',                     N'/næp/',            N'He takes a short nap after lunch.',                       'NOUN',         'A2'),
(1, N'tidy up',     N'dọn dẹp gọn gàng',                  N'/ˈtaɪdi ʌp/',      N'Please tidy up your desk before you leave.',              'PHRASAL_VERB', 'A2'),
(1, N'dishwasher',  N'máy rửa bát',                       N'/ˈdɪʃwɒʃə(r)/',    N'Load the dishwasher, please.',                            'NOUN',         'A2'),
(1, N'commute',     N'đi lại giữa nhà và nơi làm',        N'/kəˈmjuːt/',       N'I commute to work by bus.',                               'VERB',         'B1'),
(1, N'chore',       N'việc nhà',                          N'/tʃɔː(r)/',        N'Washing dishes is my least favourite chore.',             'NOUN',         'B1'),
(1, N'schedule',    N'lịch trình, thời gian biểu',        N'/ˈskedʒuːl/',      N'My schedule is quite tight this week.',                  'NOUN',         'B1'),
(1, N'leftover',    N'đồ ăn thừa',                        N'/ˈleftəʊvə(r)/',   N'We had leftovers for dinner.',                            'NOUN',         'B1'),
(1, N'snooze',      N'nướng thêm (nhấn nút ngủ tiếp)',    N'/snuːz/',          N'I hit snooze three times this morning.',                  'VERB',         'B1'),
(1, N'errand',      N'việc lặt vặt phải ra ngoài làm',    N'/ˈerənd/',         N'I have a few errands to run this afternoon.',             'NOUN',         'B2'),
(1, N'unwind',      N'thư giãn, xả hơi',                  N'/ˌʌnˈwaɪnd/',      N'I read a book to unwind after work.',                     'VERB',         'B2'),
(1, N'refresh',     N'làm tỉnh táo, sảng khoái lại',      N'/rɪˈfreʃ/',        N'A short walk refreshed me.',                              'VERB',         'B2'),
(1, N'punctual',    N'đúng giờ',                          N'/ˈpʌŋktʃuəl/',     N'She is always punctual for meetings.',                    'ADJECTIVE',    'B2');

-- ---------- UNIT 2: Work & Office (20 từ) ----------
INSERT INTO @words (unit, word, meaning, pronunciation, example, pos, lvl) VALUES
(2, N'meeting',      N'cuộc họp',                          N'/ˈmiːtɪŋ/',        N'The meeting starts at ten.',                              'NOUN',         'A2'),
(2, N'deadline',     N'hạn chót',                          N'/ˈdedlaɪn/',       N'We must meet the deadline on Friday.',                    'NOUN',         'B1'),
(2, N'colleague',    N'đồng nghiệp',                       N'/ˈkɒliːɡ/',        N'My colleague helped me with the report.',                 'NOUN',         'B1'),
(2, N'promotion',    N'sự thăng chức',                     N'/prəˈməʊʃn/',      N'He got a promotion last month.',                          'NOUN',         'B1'),
(2, N'overtime',     N'giờ làm thêm',                      N'/ˈəʊvətaɪm/',      N'I worked overtime three days this week.',                 'NOUN',         'B1'),
(2, N'feedback',     N'phản hồi, góp ý',                   N'/ˈfiːdbæk/',       N'The client gave us useful feedback.',                     'NOUN',         'B1'),
(2, N'budget',       N'ngân sách',                         N'/ˈbʌdʒɪt/',        N'We are over budget this quarter.',                        'NOUN',         'B1'),
(2, N'agenda',       N'chương trình nghị sự',              N'/əˈdʒendə/',       N'Please read the agenda before the meeting.',              'NOUN',         'B2'),
(2, N'invoice',      N'hoá đơn',                           N'/ˈɪnvɔɪs/',        N'Please send the invoice by Friday.',                      'NOUN',         'B2'),
(2, N'workload',     N'khối lượng công việc',              N'/ˈwɜːkləʊd/',      N'My workload increases at the end of the month.',          'NOUN',         'B2'),
(2, N'negotiate',    N'đàm phán, thương lượng',            N'/nɪˈɡəʊʃieɪt/',    N'They negotiated a better price.',                         'VERB',         'B2'),
(2, N'supervise',    N'giám sát',                          N'/ˈsuːpəvaɪz/',     N'She supervises a team of five.',                          'VERB',         'B2'),
(2, N'delegate',     N'giao việc, uỷ quyền',               N'/ˈdelɪɡeɪt/',      N'Good managers delegate tasks to their team.',             'VERB',         'B2'),
(2, N'resign',       N'từ chức',                           N'/rɪˈzaɪn/',        N'She resigned from her job last spring.',                  'VERB',         'B2'),
(2, N'recruit',      N'tuyển dụng',                        N'/rɪˈkruːt/',       N'The company is recruiting engineers.',                    'VERB',         'B2'),
(2, N'turnover',     N'doanh thu',                         N'/ˈtɜːnəʊvə(r)/',   N'The company''s annual turnover increased.',               'NOUN',         'C1'),
(2, N'appraisal',    N'đánh giá nhân viên',                N'/əˈpreɪzl/',       N'My annual appraisal is next week.',                       'NOUN',         'C1'),
(2, N'stakeholder',  N'bên liên quan',                     N'/ˈsteɪkhəʊldə(r)/',N'We informed all stakeholders about the change.',          'NOUN',         'C1'),
(2, N'streamline',   N'tinh gọn, hợp lý hoá',              N'/ˈstriːmlaɪn/',    N'We streamlined the approval process.',                    'VERB',         'C1'),
(2, N'probation',    N'thời gian thử việc',                N'/prəˈbeɪʃn/',      N'New staff are on probation for two months.',              'NOUN',         'C1');

-- ---------- UNIT 3: Travel & Transport (20 từ) ----------
INSERT INTO @words (unit, word, meaning, pronunciation, example, pos, lvl) VALUES
(3, N'luggage',       N'hành lý',                          N'/ˈlʌɡɪdʒ/',        N'My luggage was too heavy.',                               'NOUN',         'A2'),
(3, N'boarding pass', N'thẻ lên máy bay',                  N'/ˈbɔːdɪŋ pɑːs/',   N'Show your boarding pass at the gate.',                    'NOUN',         'A2'),
(3, N'departure',     N'sự khởi hành',                     N'/dɪˈpɑːtʃə(r)/',   N'The departure time is six p.m.',                          'NOUN',         'A2'),
(3, N'arrival',       N'sự đến',                           N'/əˈraɪvl/',        N'Our arrival was delayed by an hour.',                     'NOUN',         'A2'),
(3, N'book',          N'đặt trước',                        N'/bʊk/',            N'I booked a hotel near the beach.',                        'VERB',         'A2'),
(3, N'sightseeing',   N'việc đi tham quan',                N'/ˈsaɪtsiːɪŋ/',     N'We went sightseeing all day.',                            'NOUN',         'A2'),
(3, N'souvenir',      N'quà lưu niệm',                     N'/ˌsuːvəˈnɪə(r)/',  N'I bought a souvenir for my sister.',                      'NOUN',         'A2'),
(3, N'destination',   N'điểm đến',                         N'/ˌdestɪˈneɪʃn/',   N'Da Nang is our final destination.',                       'NOUN',         'A2'),
(3, N'backpack',      N'ba lô',                            N'/ˈbækpæk/',        N'She packed everything into a backpack.',                  'NOUN',         'A2'),
(3, N'journey',       N'hành trình',                       N'/ˈdʒɜːni/',        N'The journey took eight hours.',                           'NOUN',         'A2'),
(3, N'visa',          N'thị thực',                         N'/ˈviːzə/',         N'You need a visa for this country.',                       'NOUN',         'A2'),
(3, N'delay',         N'hoãn, trì hoãn',                   N'/dɪˈleɪ/',         N'The flight was delayed by two hours.',                    'VERB',         'B1'),
(3, N'accommodation', N'chỗ ở',                            N'/əˌkɒməˈdeɪʃn/',   N'The accommodation was clean and cheap.',                  'NOUN',         'B1'),
(3, N'fare',          N'tiền vé tàu xe',                   N'/feə(r)/',         N'The bus fare is two dollars.',                            'NOUN',         'B1'),
(3, N'customs',       N'hải quan',                         N'/ˈkʌstəmz/',       N'We went through customs quickly.',                        'NOUN',         'B1'),
(3, N'transfer',      N'chuyển tuyến, chuyển xe',          N'/ˈtrænsfɜː(r)/',   N'We transferred at the central station.',                  'VERB',         'B1'),
(3, N'jet lag',       N'mệt mỏi do lệch múi giờ',          N'/ˈdʒet læɡ/',      N'Jet lag made me sleepy for two days.',                    'NOUN',         'B1'),
(3, N'landmark',      N'địa danh nổi tiếng',               N'/ˈlændmɑːk/',      N'The tower is a famous landmark.',                         'NOUN',         'B1'),
(3, N'itinerary',     N'lịch trình chuyến đi',             N'/aɪˈtɪnərəri/',    N'Our itinerary includes three cities.',                    'NOUN',         'B2'),
(3, N'refund',        N'tiền hoàn lại',                    N'/ˈriːfʌnd/',       N'I asked for a refund because the tour was cancelled.',    'NOUN',         'B2');

-- Chèn vào bảng thật. Guard theo (word_set_id, word) => chạy lại không nhân bản dữ liệu.
-- Điều kiện word IS NOT NULL loại bỏ dòng placeholder chống lệch.
INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence,
                          audio_url, image_url, part_of_speech, level,
                          word_set_id, created_at, updated_at)
SELECT w.word, w.meaning, w.pronunciation, w.example,
       NULL,          -- audio_url: để FE tự sinh TTS (xem ghi chú đầu file)
       NULL,          -- image_url: bổ sung ở bước riêng
       w.pos, w.lvl,
       CASE w.unit WHEN 1 THEN @ws1 WHEN 2 THEN @ws2 ELSE @ws3 END,
       SYSDATETIME(), SYSDATETIME()
FROM @words w
WHERE w.word IS NOT NULL
  AND w.meaning IS NOT NULL
  AND NOT EXISTS (
        SELECT 1
        FROM vocabularies x
        WHERE x.word_set_id = CASE w.unit WHEN 1 THEN @ws1 WHEN 2 THEN @ws2 ELSE @ws3 END
          AND x.word = w.word
  );

COMMIT TRAN;

/* =====================================================================================
   SCRIPT XÁC MINH (VERIFICATION) — chạy sau khi commit, kỳ vọng:
     set_count = 1 | unit_count = 3 | word_count = 60
     và không có từ nào thiếu part_of_speech / level.
   ===================================================================================== */
SELECT
    vs.name                                                   AS set_name,
    vs.level                                                  AS set_level,
    vs.access_level                                           AS access_level,
    COUNT(DISTINCT ws.id)                                     AS unit_count,
    COUNT(v.id)                                               AS word_count
FROM vocabulary_sets vs
LEFT JOIN word_sets    ws ON ws.vocabulary_set_id = vs.id
LEFT JOIN vocabularies v  ON v.word_set_id        = ws.id
WHERE vs.slug = 'core-topics-a2-b2'
GROUP BY vs.name, vs.level, vs.access_level;

-- Kiểm tra từng unit và số từ
SELECT ws.display_order, ws.name, COUNT(v.id) AS word_count
FROM word_sets ws
LEFT JOIN vocabularies v ON v.word_set_id = ws.id
WHERE ws.vocabulary_set_id = (SELECT id FROM vocabulary_sets WHERE slug = 'core-topics-a2-b2')
GROUP BY ws.display_order, ws.name
ORDER BY ws.display_order;

-- Kiểm tra dữ liệu bẩn: từ thiếu enum bắt buộc (kỳ vọng 0 dòng)
SELECT v.id, v.word, v.part_of_speech, v.level
FROM vocabularies v
JOIN word_sets ws ON ws.id = v.word_set_id
JOIN vocabulary_sets vs ON vs.id = ws.vocabulary_set_id
WHERE vs.slug = 'core-topics-a2-b2'
  AND (v.part_of_speech IS NULL OR v.level IS NULL);

-- Kiểm tra tag đã nối chưa (kỳ vọng 1 dòng)
SELECT vs.slug, c.name AS category
FROM vocabulary_sets vs
JOIN vocabulary_set_categories vsc ON vsc.vocabulary_set_id = vs.id
JOIN categories c ON c.id = vsc.category_id
WHERE vs.slug = 'core-topics-a2-b2';

/* =====================================================================================
   ROLLBACK — chạy khối này nếu cần hoàn tác hoàn toàn bộ seed.
   Thứ tự xoá ngược với thứ tự chèn để không vi phạm khoá ngoại.

   BEGIN TRAN;

   DECLARE @rollbackSetId BIGINT =
       (SELECT id FROM vocabulary_sets WHERE slug = 'core-topics-a2-b2');

   -- 1) Xoá từ vựng thuộc các word_set của bộ từ vựng này
   DELETE v
   FROM vocabularies v
   JOIN word_sets ws ON ws.id = v.word_set_id
   WHERE ws.vocabulary_set_id = @rollbackSetId;

   -- 2) Xoá luôn tiến độ học của user gắn với các từ đó (nếu có)
   --    (bỏ comment nếu bảng user_vocabulary_progress tồn tại trong schema của bạn)
   -- DELETE p FROM user_vocabulary_progress p
   -- JOIN vocabularies v ON v.id = p.vocabulary_id
   -- JOIN word_sets ws ON ws.id = v.word_set_id
   -- WHERE ws.vocabulary_set_id = @rollbackSetId;

   -- 3) Xoá word_sets
   DELETE FROM word_sets WHERE vocabulary_set_id = @rollbackSetId;

   -- 4) Xoá dòng nối category
   DELETE FROM vocabulary_set_categories WHERE vocabulary_set_id = @rollbackSetId;

   -- 5) Xoá bộ từ vựng
   DELETE FROM vocabulary_sets WHERE id = @rollbackSetId;

   -- 6) Xoá category (chỉ khi không còn bộ từ vựng nào dùng)
   DELETE FROM categories
   WHERE slug = 'tu-vung-nen-tang'
     AND NOT EXISTS (SELECT 1 FROM vocabulary_set_categories vsc WHERE vsc.category_id = categories.id);

   COMMIT TRAN;
   ===================================================================================== */

/* =====================================================================================
   GHI CHÚ VỀ ẢNH (image_url) — bước tiếp theo, KHÔNG làm trong file SQL này

   Cột vocabularies.image_url hiện KHÔNG khai báo length => mặc định NVARCHAR(255).
   URL ảnh từ Wikimedia Commons / Openverse thường dài 120–260 ký tự => có rủi ro bị
   cắt/insert lỗi. Nếu chọn nguồn ảnh online, cần 1 file .sql riêng để nới cột:
       ALTER TABLE vocabularies ALTER COLUMN image_url NVARCHAR(1000) NULL;

   Nguồn ảnh hợp lệ (có giấy phép rõ ràng, ghi nguồn được):
     - Wikimedia Commons  (CC BY-SA / CC0 / Public Domain) — có API, trả cả license + author
     - Openverse          (tổng hợp CC0 / CC BY)
     - Pexels / Unsplash  (license riêng, cho phép dùng thương mại, không cần ghi nguồn)

   KHÔNG nên trỏ image_url trực tiếp vào ảnh của một website khác: vừa vi phạm bản quyền,
   vừa dễ chết link (hotlink). Nên tải về storage của mình rồi lưu URL nội bộ.
   ===================================================================================== */
