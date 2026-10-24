/* =====================================================================================
   FILE     : 011_seed_vocabulary_core_topic_sets_part2.sql
   MỤC ĐÍCH: Nạp tiếp 120 từ / 6 unit vào cùng bộ từ vựng của file 010.
             Sau khi chạy: 9 unit – 180 từ.
             Dữ liệu biên soạn nội bộ, KHÔNG copy từ nguồn bên ngoài.

   QUAN HỆ VỚI FILE 010:
     - 010 tạo bộ 'core-topics-a2-b2' + category 'tu-vung-nen-tang' + unit order 1,2,3.
     - File này TÁI SỬ DỤNG bộ đó, thêm unit order 4..9.
     - Có guard tạo lại category/set nếu file 010 chưa được chạy => file này độc lập.

   BẢNG BỊ TÁC ĐỘNG: categories, vocabulary_sets, vocabulary_set_categories,
                     word_sets, vocabularies
   RÀNG BUỘC CẦN LƯU Ý:
     uk_word_set_set_and_order(vocabulary_set_id, display_order)
     => trong cùng 1 bộ, display_order phải khác nhau. File này dùng 4..9,
        không đụng 1..3 của file 010.
   BREAKING: KHÔNG. Chỉ thêm dữ liệu, không đổi cấu trúc.
   ===================================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRAN;

/* --- Bảo đảm category + bộ từ vựng tồn tại (idempotent, dùng lại nếu file 010 đã chạy) --- */
DECLARE @categorySlug VARCHAR(100) = 'tu-vung-nen-tang';
DECLARE @setSlug      VARCHAR(200) = 'core-topics-a2-b2';

IF NOT EXISTS (SELECT 1 FROM categories WHERE slug = @categorySlug)
    INSERT INTO categories (name, slug, description, display_order, created_at, updated_at)
    VALUES (N'Từ vựng nền tảng', @categorySlug,
            N'Bộ từ vựng nền tảng theo chủ đề đời sống, công việc và du lịch (A2–B2).',
            0, SYSDATETIME(), SYSDATETIME());

IF NOT EXISTS (SELECT 1 FROM vocabulary_sets WHERE slug = @setSlug)
    INSERT INTO vocabulary_sets (name, slug, description, thumbnail_url, level,
                                 access_level, display_order, is_published, created_at, updated_at)
    VALUES (N'Core Topics A2–B2', @setSlug,
            N'Bộ từ vựng nền tảng theo chủ đề: sinh hoạt, công việc, du lịch, ẩm thực, sức khoẻ, mua sắm, công nghệ, học tập, cảm xúc.',
            NULL, 'B1', 'FREE', 0, 1, SYSDATETIME(), SYSDATETIME());

DECLARE @categoryId BIGINT = (SELECT id FROM categories WHERE slug = @categorySlug);
DECLARE @setId      BIGINT = (SELECT id FROM vocabulary_sets WHERE slug = @setSlug);

IF NOT EXISTS (SELECT 1 FROM vocabulary_set_categories
               WHERE vocabulary_set_id = @setId AND category_id = @categoryId)
    INSERT INTO vocabulary_set_categories (vocabulary_set_id, category_id)
    VALUES (@setId, @categoryId);

/* --- 6 UNIT MỚI (display_order 4..9) --- */
DECLARE @ws4 BIGINT, @ws5 BIGINT, @ws6 BIGINT, @ws7 BIGINT, @ws8 BIGINT, @ws9 BIGINT;

IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 4)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 4 – Food & Cooking', N'Ẩm thực & nấu ăn: nguyên liệu, cách chế biến, khẩu vị.',
            @setId, 4, SYSDATETIME(), SYSDATETIME());

IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 5)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 5 – Health & Body', N'Sức khoẻ: triệu chứng, điều trị, phòng khám.',
            @setId, 5, SYSDATETIME(), SYSDATETIME());

IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 6)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 6 – Shopping & Money', N'Mua sắm & tiền bạc: giá cả, thanh toán, bảo hành.',
            @setId, 6, SYSDATETIME(), SYSDATETIME());

IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 7)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 7 – Technology & Internet', N'Công nghệ & internet: thiết bị, ứng dụng, mạng.',
            @setId, 7, SYSDATETIME(), SYSDATETIME());

IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 8)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 8 – Education & Study', N'Học tập: bài tập, thi cử, trường lớp.',
            @setId, 8, SYSDATETIME(), SYSDATETIME());

IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 9)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 9 – Emotions & Personality', N'Cảm xúc & tính cách: trạng thái, phẩm chất.',
            @setId, 9, SYSDATETIME(), SYSDATETIME());

SELECT @ws4 = id FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 4;
SELECT @ws5 = id FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 5;
SELECT @ws6 = id FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 6;
SELECT @ws7 = id FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 7;
SELECT @ws8 = id FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 8;
SELECT @ws9 = id FROM word_sets WHERE vocabulary_set_id = @setId AND display_order = 9;

/* --- 120 TỪ ---
   part_of_speech: NOUN | VERB | ADJECTIVE | ADVERB | PREPOSITION | CONJUNCTION
                   | PRONOUN | DETERMINER | INTERJECTION | PHRASAL_VERB
   level          : A1 | A2 | B1 | B2 | C1 | C2
   Lưu ý: đã tránh trùng với 60 từ của file 010 (wake up, leftover, budget, deadline, refund...).
   --------------------------------------------------------------------------------- */
DECLARE @words TABLE (
    unit INT, word NVARCHAR(100), meaning NVARCHAR(255), pronunciation NVARCHAR(255),
    example NVARCHAR(1000), pos VARCHAR(20), lvl VARCHAR(20)
);

-- ---------- UNIT 4: Food & Cooking ----------
INSERT INTO @words (unit, word, meaning, pronunciation, example, pos, lvl) VALUES
(4, N'plate',        N'cái đĩa',                      N'/pleɪt/',           N'Put the cake on a plate.',                        'NOUN',         'A1'),
(4, N'boil',         N'luộc, đun sôi',                N'/bɔɪl/',            N'Boil the water before adding the pasta.',         'VERB',         'A2'),
(4, N'fry',          N'chiên, rán',                   N'/fraɪ/',            N'Fry the onions until golden.',                    'VERB',         'A2'),
(4, N'bake',         N'nướng bánh',                   N'/beɪk/',            N'She bakes bread every weekend.',                  'VERB',         'A2'),
(4, N'recipe',       N'công thức nấu ăn',             N'/ˈresəpi/',         N'This recipe needs three eggs.',                   'NOUN',         'A2'),
(4, N'spicy',        N'cay',                          N'/ˈspaɪsi/',         N'The curry is too spicy for me.',                  'ADJECTIVE',    'A2'),
(4, N'sour',         N'chua',                         N'/ˈsaʊə(r)/',        N'The milk tastes sour.',                           'ADJECTIVE',    'A2'),
(4, N'ingredient',   N'nguyên liệu',                  N'/ɪnˈɡriːdiənt/',    N'Mix all the ingredients in a bowl.',              'NOUN',         'B1'),
(4, N'roast',        N'quay, nướng thịt',             N'/rəʊst/',           N'We roasted a chicken for dinner.',                 'VERB',         'B1'),
(4, N'flavour',      N'hương vị',                     N'/ˈfleɪvə(r)/',      N'This soup has a rich flavour.',                   'NOUN',         'B1'),
(4, N'bitter',       N'đắng',                         N'/ˈbɪtə(r)/',        N'Black coffee is bitter.',                         'ADJECTIVE',    'B1'),
(4, N'portion',      N'khẩu phần',                    N'/ˈpɔːʃn/',          N'The portion was too large for me.',               'NOUN',         'B1'),
(4, N'appetizer',    N'món khai vị',                  N'/ˈæpɪtaɪzə(r)/',    N'We shared an appetizer before the main dish.',    'NOUN',         'B1'),
(4, N'tender',       N'mềm (thịt)',                   N'/ˈtendə(r)/',       N'The beef was tender and juicy.',                  'ADJECTIVE',    'B2'),
(4, N'seasoning',    N'gia vị',                       N'/ˈsiːzənɪŋ/',       N'Add seasoning to taste.',                         'NOUN',         'B2'),
(4, N'cutlery',      N'dao thìa dĩa',                 N'/ˈkʌtləri/',        N'Could you bring clean cutlery?',                   'NOUN',         'B2'),
(4, N'nutritious',   N'giàu dinh dưỡng',              N'/njuːˈtrɪʃəs/',     N'Beans are cheap and nutritious.',                  'ADJECTIVE',    'B2'),
(4, N'craving',      N'sự thèm ăn',                   N'/ˈkreɪvɪŋ/',        N'I have a craving for chocolate.',                 'NOUN',         'B2'),
(4, N'simmer',       N'om nhỏ lửa',                   N'/ˈsɪmə(r)/',        N'Let it simmer for twenty minutes.',               'VERB',         'B2'),
(4, N'stale',        N'ôi, cũ (bánh)',                N'/steɪl/',           N'The bread went stale overnight.',                 'ADJECTIVE',    'B2');

-- ---------- UNIT 5: Health & Body ----------
INSERT INTO @words (unit, word, meaning, pronunciation, example, pos, lvl) VALUES
(5, N'health',       N'sức khoẻ',                     N'/helθ/',            N'Exercise is good for your health.',                'NOUN',         'A1'),
(5, N'headache',     N'đau đầu',                      N'/ˈhedeɪk/',         N'I have a bad headache.',                          'NOUN',         'A1'),
(5, N'fever',        N'sốt',                          N'/ˈfiːvə(r)/',       N'She has a high fever.',                            'NOUN',         'A2'),
(5, N'pharmacy',     N'hiệu thuốc',                   N'/ˈfɑːməsi/',        N'The pharmacy is open until nine.',                 'NOUN',         'A2'),
(5, N'appointment',  N'cuộc hẹn',                     N'/əˈpɔɪntmənt/',     N'I have a dentist appointment tomorrow.',           'NOUN',         'A2'),
(5, N'sore',         N'đau, rát',                     N'/sɔː(r)/',          N'I have a sore throat.',                           'ADJECTIVE',    'A2'),
(5, N'checkup',      N'khám sức khoẻ tổng quát',      N'/ˈtʃekʌp/',         N'I go for a checkup once a year.',                  'NOUN',         'A2'),
(5, N'symptom',      N'triệu chứng',                  N'/ˈsɪmptəm/',        N'A cough is a common symptom.',                    'NOUN',         'B1'),
(5, N'prescription', N'đơn thuốc',                    N'/prɪˈskrɪpʃn/',     N'The doctor gave me a prescription.',              'NOUN',         'B1'),
(5, N'allergy',      N'dị ứng',                       N'/ˈælədʒi/',         N'He has an allergy to peanuts.',                   'NOUN',         'B1'),
(5, N'injury',       N'chấn thương',                  N'/ˈɪndʒəri/',        N'The player has a knee injury.',                   'NOUN',         'B1'),
(5, N'recover',      N'hồi phục',                     N'/rɪˈkʌvə(r)/',      N'She is recovering from the flu.',                  'VERB',         'B1'),
(5, N'infection',    N'nhiễm trùng',                  N'/ɪnˈfekʃn/',        N'The wound got an infection.',                     'NOUN',         'B1'),
(5, N'therapy',      N'liệu pháp, trị liệu',          N'/ˈθerəpi/',         N'She is having physical therapy.',                 'NOUN',         'B1'),
(5, N'exhausted',    N'kiệt sức',                     N'/ɪɡˈzɔːstɪd/',      N'I felt exhausted after the night shift.',          'ADJECTIVE',    'B1'),
(5, N'treatment',    N'sự điều trị',                  N'/ˈtriːtmənt/',      N'The treatment lasts six weeks.',                  'NOUN',         'B1'),
(5, N'immune',       N'miễn dịch',                    N'/ɪˈmjuːn/',         N'Good sleep supports your immune system.',         'ADJECTIVE',    'B2'),
(5, N'pulse',        N'mạch',                         N'/pʌls/',            N'The nurse checked my pulse.',                     'NOUN',         'B2'),
(5, N'dosage',       N'liều lượng',                   N'/ˈdəʊsɪdʒ/',        N'Follow the dosage on the label.',                 'NOUN',         'B2'),
(5, N'chronic',      N'mãn tính',                     N'/ˈkrɒnɪk/',         N'He suffers from chronic back pain.',              'ADJECTIVE',    'C1');

-- ---------- UNIT 6: Shopping & Money ----------
INSERT INTO @words (unit, word, meaning, pronunciation, example, pos, lvl) VALUES
(6, N'price',        N'giá',                          N'/praɪs/',           N'The price is too high for me.',                    'NOUN',         'A1'),
(6, N'cash',         N'tiền mặt',                     N'/kæʃ/',             N'I paid in cash.',                                 'NOUN',         'A1'),
(6, N'wallet',       N'cái ví',                       N'/ˈwɒlɪt/',          N'I left my wallet at home.',                       'NOUN',         'A1'),
(6, N'expensive',    N'đắt',                          N'/ɪkˈspensɪv/',      N'This bag is too expensive.',                      'ADJECTIVE',    'A1'),
(6, N'cheap',        N'rẻ',                           N'/tʃiːp/',           N'The market is cheaper than the mall.',            'ADJECTIVE',    'A1'),
(6, N'discount',     N'giảm giá',                     N'/ˈdɪskaʊnt/',       N'They offered a ten percent discount.',            'NOUN',         'A2'),
(6, N'receipt',      N'hoá đơn',                      N'/rɪˈsiːt/',         N'Keep the receipt in case you return it.',         'NOUN',         'A2'),
(6, N'cashier',      N'thu ngân',                     N'/kæˈʃɪə(r)/',       N'Please pay at the cashier.',                      'NOUN',         'A2'),
(6, N'try on',       N'mặc thử, đi thử',              N'/traɪ ɒn/',         N'Can I try on these shoes?',                        'PHRASAL_VERB', 'A2'),
(6, N'change',       N'tiền lẻ trả lại',              N'/tʃeɪndʒ/',         N'Here is your change.',                            'NOUN',         'A2'),
(6, N'bargain',      N'món hời',                      N'/ˈbɑːɡən/',         N'That coat was a real bargain.',                   'NOUN',         'B1'),
(6, N'afford',       N'đủ khả năng chi trả',          N'/əˈfɔːd/',          N'I cannot afford a new car this year.',            'VERB',         'B1'),
(6, N'purchase',     N'mua (trang trọng)',            N'/ˈpɜːtʃəs/',        N'I purchased a new laptop online.',                'VERB',         'B1'),
(6, N'exchange',     N'đổi hàng',                     N'/ɪksˈtʃeɪndʒ/',     N'Can I exchange this shirt for a larger size?',    'VERB',         'B1'),
(6, N'saving',       N'tiền tiết kiệm',               N'/ˈseɪvɪŋ/',         N'I used my savings to pay for the course.',        'NOUN',         'B1'),
(6, N'debt',         N'nợ',                           N'/det/',             N'He is still paying off his debt.',                'NOUN',         'B1'),
(6, N'currency',     N'đơn vị tiền tệ',               N'/ˈkʌrənsi/',        N'The local currency is the dong.',                 'NOUN',         'B1'),
(6, N'browse',       N'xem lướt, dạo hàng',           N'/braʊz/',           N'I browsed the shops for an hour.',                'VERB',         'B1'),
(6, N'installment',  N'trả góp',                      N'/ɪnˈstɔːlmənt/',    N'We paid in monthly installments.',                'NOUN',         'B2'),
(6, N'warranty',     N'bảo hành',                     N'/ˈwɒrənti/',        N'The laptop has a two-year warranty.',             'NOUN',         'B2');

-- ---------- UNIT 7: Technology & Internet ----------
INSERT INTO @words (unit, word, meaning, pronunciation, example, pos, lvl) VALUES
(7, N'account',      N'tài khoản',                    N'/əˈkaʊnt/',         N'Create a new account to continue.',               'NOUN',         'A1'),
(7, N'device',       N'thiết bị',                     N'/dɪˈvaɪs/',         N'This device needs charging.',                     'NOUN',         'A2'),
(7, N'update',       N'cập nhật',                     N'/ʌpˈdeɪt/',         N'Update the app regularly.',                       'VERB',         'A2'),
(7, N'download',     N'tải xuống',                    N'/ˌdaʊnˈləʊd/',      N'I downloaded the file this morning.',             'VERB',         'A2'),
(7, N'upload',       N'tải lên',                      N'/ˌʌpˈləʊd/',        N'Upload your photo here.',                         'VERB',         'A2'),
(7, N'password',     N'mật khẩu',                     N'/ˈpɑːswɜːd/',       N'Choose a strong password.',                       'NOUN',         'A2'),
(7, N'install',      N'cài đặt',                      N'/ɪnˈstɔːl/',        N'Install the software before you restart.',        'VERB',         'A2'),
(7, N'log in',       N'đăng nhập',                    N'/lɒɡ ɪn/',          N'Log in with your email address.',                 'PHRASAL_VERB', 'A2'),
(7, N'backup',       N'bản sao lưu',                  N'/ˈbækʌp/',          N'Always keep a backup of your work.',              'NOUN',         'B1'),
(7, N'crash',        N'bị treo, sập',                 N'/kræʃ/',            N'My laptop crashed twice yesterday.',              'VERB',         'B1'),
(7, N'browser',      N'trình duyệt',                  N'/ˈbraʊzə(r)/',      N'Open a new browser tab.',                         'NOUN',         'B1'),
(7, N'wireless',     N'không dây',                    N'/ˈwaɪələs/',        N'The hotel has wireless internet.',                'ADJECTIVE',    'B1'),
(7, N'streaming',    N'phát trực tuyến',              N'/ˈstriːmɪŋ/',       N'Streaming uses a lot of data.',                   'NOUN',         'B1'),
(7, N'notification', N'thông báo',                    N'/ˌnəʊtɪfɪˈkeɪʃn/',  N'Turn off the notifications at night.',            'NOUN',         'B1'),
(7, N'subscribe',    N'đăng ký theo dõi',             N'/səbˈskraɪb/',      N'I subscribe to three English channels.',          'VERB',         'B1'),
(7, N'glitch',       N'lỗi nhỏ (phần mềm)',           N'/ɡlɪtʃ/',           N'There is a glitch in the app.',                   'NOUN',         'B2'),
(7, N'encryption',   N'mã hoá',                       N'/ɪnˈkrɪpʃn/',       N'The app uses end-to-end encryption.',             'NOUN',         'C1'),
(7, N'bandwidth',    N'băng thông',                   N'/ˈbændwɪdθ/',       N'The video needs more bandwidth.',                 'NOUN',         'C1'),
(7, N'obsolete',     N'lỗi thời',                     N'/ˈɒbsəliːt/',       N'That model is now obsolete.',                     'ADJECTIVE',    'C1'),
(7, N'troubleshoot', N'xử lý sự cố',                  N'/ˈtrʌblʃuːt/',      N'He troubleshot the connection issue quickly.',     'VERB',         'C1');

-- ---------- UNIT 8: Education & Study ----------
INSERT INTO @words (unit, word, meaning, pronunciation, example, pos, lvl) VALUES
(8, N'homework',     N'bài tập về nhà',               N'/ˈhəʊmwɜːk/',       N'I finished my homework before dinner.',            'NOUN',         'A1'),
(8, N'exam',         N'kỳ thi',                       N'/ɪɡˈzæm/',          N'The exam is next Monday.',                        'NOUN',         'A1'),
(8, N'grade',        N'điểm số',                      N'/ɡreɪd/',           N'She got a good grade in maths.',                  'NOUN',         'A2'),
(8, N'effort',       N'nỗ lực',                       N'/ˈefət/',           N'Put more effort into your study.',                'NOUN',         'A2'),
(8, N'progress',     N'sự tiến bộ',                   N'/ˈprəʊɡres/',       N'You are making good progress.',                   'NOUN',         'A2'),
(8, N'memorize',     N'học thuộc lòng',               N'/ˈmeməraɪz/',       N'Do not just memorize the answers.',               'VERB',         'A2'),
(8, N'revision',     N'sự ôn tập',                    N'/rɪˈvɪʒn/',         N'I need more revision time before the test.',      'NOUN',         'B1'),
(8, N'lecturer',     N'giảng viên',                   N'/ˈlektʃərə(r)/',    N'The lecturer explained the topic clearly.',        'NOUN',         'B1'),
(8, N'assignment',   N'bài tập lớn, bài nộp',         N'/əˈsaɪnmənt/',      N'Submit the assignment by Friday.',                'NOUN',         'B1'),
(8, N'scholarship',  N'học bổng',                     N'/ˈskɒləʃɪp/',       N'He won a scholarship to study abroad.',           'NOUN',         'B1'),
(8, N'fluent',       N'trôi chảy',                    N'/ˈfluːənt/',        N'She is fluent in English.',                       'ADJECTIVE',    'B1'),
(8, N'attendance',   N'sự điểm danh, có mặt',         N'/əˈtendəns/',       N'Attendance is compulsory for this course.',        'NOUN',         'B1'),
(8, N'revise',       N'ôn lại',                       N'/rɪˈvaɪz/',         N'I revise vocabulary every night.',                 'VERB',         'B1'),
(8, N'tutor',        N'gia sư',                       N'/ˈtjuːtə(r)/',      N'My tutor helps me with writing.',                 'NOUN',         'B1'),
(8, N'curriculum',   N'chương trình học',             N'/kəˈrɪkjələm/',     N'The curriculum was updated last year.',           'NOUN',         'B2'),
(8, N'comprehension',N'sự đọc hiểu, nghe hiểu',       N'/ˌkɒmprɪˈhenʃn/',   N'Practise listening comprehension daily.',          'NOUN',         'B2'),
(8, N'tuition',      N'học phí',                      N'/tjuˈɪʃn/',         N'Tuition fees rose again this year.',              'NOUN',         'B2'),
(8, N'distraction',  N'sự xao nhãng',                 N'/dɪˈstrækʃn/',      N'The phone is a big distraction.',                 'NOUN',         'B2'),
(8, N'thesis',       N'luận văn',                     N'/ˈθiːsɪs/',         N'She is writing her thesis this semester.',         'NOUN',         'C1'),
(8, N'plagiarism',   N'đạo văn',                      N'/ˈpleɪdʒərɪzəm/',   N'Plagiarism leads to automatic failure.',           'NOUN',         'C1');

-- ---------- UNIT 9: Emotions & Personality ----------
INSERT INTO @words (unit, word, meaning, pronunciation, example, pos, lvl) VALUES
(9, N'happy',        N'vui',                          N'/ˈhæpi/',           N'I am happy to see you again.',                    'ADJECTIVE',    'A1'),
(9, N'angry',        N'tức giận',                     N'/ˈæŋɡri/',          N'He was angry about the delay.',                   'ADJECTIVE',    'A1'),
(9, N'nervous',      N'lo lắng, hồi hộp',             N'/ˈnɜːvəs/',         N'I felt nervous before the test.',                 'ADJECTIVE',    'A2'),
(9, N'proud',        N'tự hào',                       N'/praʊd/',           N'She is proud of her students.',                   'ADJECTIVE',    'A2'),
(9, N'honest',       N'trung thực',                   N'/ˈɒnɪst/',          N'Be honest with yourself.',                        'ADJECTIVE',    'A2'),
(9, N'patient',      N'kiên nhẫn',                    N'/ˈpeɪʃnt/',         N'Please be patient with beginners.',                'ADJECTIVE',    'A2'),
(9, N'mood',         N'tâm trạng',                    N'/muːd/',            N'She is in a good mood today.',                    'NOUN',         'A2'),
(9, N'jealous',      N'ghen tị',                      N'/ˈdʒeləs/',         N'He was jealous of her success.',                  'ADJECTIVE',    'B1'),
(9, N'anxious',      N'bồn chồn, lo âu',              N'/ˈæŋkʃəs/',         N'I get anxious in crowded places.',                'ADJECTIVE',    'B1'),
(9, N'grateful',     N'biết ơn',                      N'/ˈɡreɪtfl/',        N'I am grateful for your help.',                    'ADJECTIVE',    'B1'),
(9, N'confident',    N'tự tin',                       N'/ˈkɒnfɪdənt/',      N'She is confident when speaking English.',          'ADJECTIVE',    'B1'),
(9, N'generous',     N'hào phóng',                    N'/ˈdʒenərəs/',       N'That was a generous gift.',                       'ADJECTIVE',    'B1'),
(9, N'reliable',     N'đáng tin cậy',                 N'/rɪˈlaɪəbl/',       N'He is a reliable friend.',                        'ADJECTIVE',    'B1'),
(9, N'curious',      N'tò mò, hiếu kỳ',               N'/ˈkjʊəriəs/',       N'Children are naturally curious.',                 'ADJECTIVE',    'B1'),
(9, N'sensitive',    N'nhạy cảm',                     N'/ˈsensətɪv/',       N'He is sensitive to criticism.',                   'ADJECTIVE',    'B1'),
(9, N'stubborn',     N'bướng bỉnh',                   N'/ˈstʌbən/',         N'He is too stubborn to listen.',                   'ADJECTIVE',    'B2'),
(9, N'optimistic',   N'lạc quan',                     N'/ˌɒptɪˈmɪstɪk/',    N'She stays optimistic despite setbacks.',           'ADJECTIVE',    'B2'),
(9, N'discouraged',  N'nản chí',                      N'/dɪsˈkʌrɪdʒd/',     N'Do not get discouraged by one bad score.',         'ADJECTIVE',    'B2'),
(9, N'overwhelmed',  N'quá tải, choáng ngợp',         N'/ˌəʊvəˈwelmd/',     N'I felt overwhelmed by the workload.',              'ADJECTIVE',    'B2'),
(9, N'empathy',      N'sự đồng cảm',                  N'/ˈempəθi/',         N'Empathy builds trust between people.',             'NOUN',         'C1');

-- Chèn thật; guard theo (word_set_id, word) => chạy lại không nhân bản.
INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence,
                          audio_url, image_url, part_of_speech, level,
                          word_set_id, created_at, updated_at)
SELECT w.word, w.meaning, w.pronunciation, w.example,
       NULL, NULL, w.pos, w.lvl,
       CASE w.unit WHEN 4 THEN @ws4 WHEN 5 THEN @ws5 WHEN 6 THEN @ws6
                   WHEN 7 THEN @ws7 WHEN 8 THEN @ws8 ELSE @ws9 END,
       SYSDATETIME(), SYSDATETIME()
FROM @words w
WHERE NOT EXISTS (
        SELECT 1 FROM vocabularies x
        WHERE x.word_set_id = CASE w.unit WHEN 4 THEN @ws4 WHEN 5 THEN @ws5 WHEN 6 THEN @ws6
                                          WHEN 7 THEN @ws7 WHEN 8 THEN @ws8 ELSE @ws9 END
          AND x.word = w.word
      );

COMMIT TRAN;

/* =====================================================================================
   XÁC MINH — kỳ vọng: tổng 9 unit / 180 từ (60 từ của file 010 + 120 từ của file này)
   ===================================================================================== */
SELECT ws.display_order, ws.name, COUNT(v.id) AS word_count
FROM word_sets ws
LEFT JOIN vocabularies v ON v.word_set_id = ws.id
WHERE ws.vocabulary_set_id = (SELECT id FROM vocabulary_sets WHERE slug = 'core-topics-a2-b2')
GROUP BY ws.display_order, ws.name
ORDER BY ws.display_order;

-- Tổng theo bộ (kỳ vọng unit_count = 9, word_count = 180)
SELECT vs.name, COUNT(DISTINCT ws.id) AS unit_count, COUNT(v.id) AS word_count
FROM vocabulary_sets vs
LEFT JOIN word_sets    ws ON ws.vocabulary_set_id = vs.id
LEFT JOIN vocabularies v  ON v.word_set_id        = ws.id
WHERE vs.slug = 'core-topics-a2-b2'
GROUP BY vs.name;

-- Dữ liệu bẩn (kỳ vọng 0 dòng): thiếu enum, hoặc trùng từ trong cùng 1 unit
SELECT word, word_set_id, COUNT(*) AS so_lan
FROM vocabularies
GROUP BY word, word_set_id
HAVING COUNT(*) > 1;

/* =====================================================================================
   ROLLBACK — xoá riêng phần của file 011 (giữ nguyên 60 từ của file 010).

   BEGIN TRAN;
   DECLARE @s BIGINT = (SELECT id FROM vocabulary_sets WHERE slug = 'core-topics-a2-b2');

   DELETE v FROM vocabularies v
   JOIN word_sets ws ON ws.id = v.word_set_id
   WHERE ws.vocabulary_set_id = @s AND ws.display_order BETWEEN 4 AND 9;

   DELETE FROM word_sets
   WHERE vocabulary_set_id = @s AND display_order BETWEEN 4 AND 9;

   COMMIT TRAN;
   ===================================================================================== */
