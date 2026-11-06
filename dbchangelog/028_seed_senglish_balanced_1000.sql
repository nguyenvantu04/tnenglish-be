/* =====================================================================================
   FILE     : 028_seed_senglish_balanced_1000.sql
   MỤC ĐÍCH : Nạp 1000 từ vựng cho chức năng luyện từ vựng.
   NGUỒN    :               Dữ liệu xuất từ hệ thống S English theo ủy quyền trực tiếp của chủ sở hữu.
              Chọn đúng 1.000 từ, phân bổ gần đều giữa 6 collection (chênh tối đa 1).
              Ngày tạo dataset: 2026-11-03T18:12:09.053Z

   BẢNG BỊ TÁC ĐỘNG (thứ tự chèn, tôn trọng FK):
     1. categories                – 1 tag phân loại cho mỗi collection
     2. vocabulary_sets           – 1 bộ (sách) cho mỗi collection
     3. vocabulary_set_categories – bảng trung gian M2M
     4. word_sets                 – các unit (tương ứng "set" của nguồn)
     5. vocabularies              – các từ, mỗi từ thuộc 1 word_set

   ĐẶC ĐIỂM:
     - Idempotent: mọi INSERT có guard NOT EXISTS theo slug / (word_set_id, word).
     - KHÔNG đổi schema => không BREAKING.
     - audio_url NULL (FE có fallback TTS); image_url được giữ từ dataset khi nguồn cung cấp.
     - Chạy trong 1 transaction, lỗi tự rollback.
   ===================================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRAN;

/* =================================================================================
   COLLECTION: Oxford 5000 — 167 từ / 9 unit (CEFR: A1)
   ================================================================================= */
DECLARE @catId_senglish_oxford_5000 BIGINT, @setId_senglish_oxford_5000 BIGINT;

-- 1) Category (guard theo slug UNIQUE)
IF NOT EXISTS (SELECT 1 FROM categories WHERE slug = 'tu-vung-senglish-oxford-5000')
BEGIN
    INSERT INTO categories (name, slug, description, display_order, created_at, updated_at)
    VALUES (N'Từ vựng Oxford 5000', 'tu-vung-senglish-oxford-5000',
            N'Bộ từ vựng "Oxford 5000" — 167 từ theo chủ đề (nguồn: senglish.net, bộ FREE).',
            10, SYSDATETIME(), SYSDATETIME());
END
SELECT @catId_senglish_oxford_5000 = id FROM categories WHERE slug = 'tu-vung-senglish-oxford-5000';

-- 2) Vocabulary set (guard theo slug UNIQUE)
IF NOT EXISTS (SELECT 1 FROM vocabulary_sets WHERE slug = 'senglish-oxford-5000')
BEGIN
    INSERT INTO vocabulary_sets (name, slug, description, thumbnail_url, level,
                                 access_level, display_order, is_published, created_at, updated_at)
    VALUES (N'Oxford 5000', 'senglish-oxford-5000',
            N'Oxford 5000 — 5309 từ, các mức CEFR: A1.',
            NULL, 'A1', 'FREE', 10, 1, SYSDATETIME(), SYSDATETIME());
END
SELECT @setId_senglish_oxford_5000 = id FROM vocabulary_sets WHERE slug = 'senglish-oxford-5000';

-- 3) Nối set <-> category
IF NOT EXISTS (SELECT 1 FROM vocabulary_set_categories
               WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND category_id = @catId_senglish_oxford_5000)
    INSERT INTO vocabulary_set_categories (vocabulary_set_id, category_id)
    VALUES (@setId_senglish_oxford_5000, @catId_senglish_oxford_5000);

-- Unit 1: A1 - Part 1 (20 từ, CEFR A1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 1)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 1 – A1 - Part 1', N'A1 - Part 1 — CEFR A1.', @setId_senglish_oxford_5000, 1, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_oxford_5000_1 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 1);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_oxford_5000_1, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'a', N'một', N'/eɪ/', N'I saw a dog in the park this morning.', N'https://assets.silaflow.com/vocab/caee260d-4b5b-4449-93ed-dcd56e017d16.png', 'DETERMINER', 'A1'),
    (N'about', N'khoảng', N'/əˈbaʊt/', N'The bus ride to the beach takes about twenty minutes.', N'https://assets.silaflow.com/vocab/f550fb22-7b96-4175-a5e6-137524f6ef0d-1792733343262.jpg', 'ADVERB', 'A1'),
    (N'above', N'bên trên', N'/əˈbʌv/', N'The clock is above the door in our kitchen.', N'https://assets.silaflow.com/vocab/83f99c24-f7ac-4067-9fc8-1ab24c6fdb52.png', 'PREPOSITION', 'A1'),
    (N'across', N'băng qua', N'/əˈkrɑːs/', N'We walked across the bridge to get to school.', N'https://assets.silaflow.com/vocab/a6d142d7-8d76-4688-8988-b333a627a1b2.png', 'PREPOSITION', 'A1'),
    (N'action', N'hành động', N'/ˈæk.ʃən/', N'We must take action now to protect our local park.', N'https://assets.silaflow.com/vocab/ef6a9217-9a02-4913-bdf8-12c2eadbcff9.png', 'NOUN', 'A1'),
    (N'activity', N'hoạt động', N'/ækˈtɪv.ə.t̬i/', N'Swimming is my favorite outdoor activity on summer weekends.', N'https://assets.silaflow.com/vocab/e14059d9-e6e9-4463-ac87-9936ae4a6f6f.png', 'NOUN', 'A1'),
    (N'actor', N'diễn viên', N'/ˈæk.tɚ/', N'My sister wants to become an actor in the theater.', N'https://assets.silaflow.com/vocab/71c14721-3766-4dca-9c79-61672af9055b.png', 'NOUN', 'A1'),
    (N'actress', N'nữ diễn viên', N'/ˈæk.trəs/', N'My sister wants to become an actress in the theater.', N'https://assets.silaflow.com/vocab/9ffe5a16-bb3e-45fa-926b-9cbac0ef75c4.png', 'NOUN', 'A1'),
    (N'add', N'thêm vào', N'/æd/', N'Next, add the flour to the eggs and mix well.', N'https://assets.silaflow.com/vocab/60c18c3d-ec5c-46bb-bca0-ebb00771d666.png', 'VERB', 'A1'),
    (N'address', N'địa chỉ', N'/ˈæd.res/', N'Please write your home address on the form.', N'https://assets.silaflow.com/vocab/aab347bf-ff44-43a1-8bae-7debde8d9224-1792733343724.jpg', 'NOUN', 'A1'),
    (N'adult', N'người lớn', N'/əˈdʌlt/', N'A child must hold an adult''s hand when crossing the street.', N'https://assets.silaflow.com/vocab/ca276c18-3a6e-4568-84e1-252ee6e37299.png', 'NOUN', 'A1'),
    (N'advice', N'lời khuyên', N'/ədˈvaɪs/', N'My grandmother gave me good advice about school.', N'https://assets.silaflow.com/vocab/863e3c54-75f5-4e84-8ec4-90ac62792120.png', 'NOUN', 'A1'),
    (N'afraid', N'sợ', N'/əˈfreɪd/', N'The little boy is afraid of the dark.', N'https://assets.silaflow.com/vocab/aae93f34-fa62-4932-b752-366713706caa.png', 'ADJECTIVE', 'A1'),
    (N'after', N'sau', N'/ˈæf.tɚ/', N'We usually go for a walk after dinner.', N'https://assets.silaflow.com/vocab/3c728913-fe77-438e-b999-4b10888f9326.png', 'PREPOSITION', 'A1'),
    (N'afternoon', N'buổi chiều', N'/ˌæf.tɚˈnuːn/', N'We often walk in the park on Sunday afternoon.', N'https://assets.silaflow.com/vocab/24a7f8c1-440f-4e67-bb90-2144144c8e6d.png', 'NOUN', 'A1'),
    (N'again', N'lại', N'/əˈɡen/', N'Please read the question again before you answer.', N'https://assets.silaflow.com/vocab/e168702e-137c-4496-8f88-7156e4d25949.png', 'ADVERB', 'A1'),
    (N'age', N'tuổi', N'/eɪdʒ/', N'What is your age, and when is your birthday?', N'https://assets.silaflow.com/vocab/5e31bba7-dc9d-412d-86df-27ea97474799.png', 'NOUN', 'A1'),
    (N'ago', N'cách đây', N'/əˈɡoʊ/', N'I met my best friend two years ago.', N'https://assets.silaflow.com/vocab/cb2ae655-35ba-43eb-a83e-376acaa0ff70-1792733343995.jpg', 'ADVERB', 'A1'),
    (N'agree', N'đồng ý', N'/əˈɡriː/', N'I agree with you about the movie.', N'https://assets.silaflow.com/vocab/f1fd8a18-0634-4fe3-baa3-4f87b2afb451.png', 'VERB', 'A1'),
    (N'air', N'không khí', N'/er/', N'The air in the mountains feels clean and cool.', N'https://assets.silaflow.com/vocab/6fcdefc2-28ff-431c-9541-607fb2809a89.png', 'NOUN', 'A1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_oxford_5000_1 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 2: A1 - Part 2 (20 từ, CEFR A1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 2)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 2 – A1 - Part 2', N'A1 - Part 2 — CEFR A1.', @setId_senglish_oxford_5000, 2, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_oxford_5000_2 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 2);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_oxford_5000_2, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'airport', N'sân bay', N'/ˈerpɔːrt/', N'We arrived at the airport two hours before our flight.', N'https://assets.silaflow.com/vocab/aa689fdd-2d02-4eb4-8f93-f1cef589f93f.png', 'NOUN', 'A1'),
    (N'all', N'tất cả', N'/ɑːl/', N'We bought apples, and all of them were sweet.', N'https://assets.silaflow.com/vocab/21bca8c1-ac6a-402b-af13-c130e8464b54.png', 'PRONOUN', 'A1'),
    (N'also', N'cũng', N'/ˈɑːl.soʊ/', N'My sister likes tea, and she also likes coffee.', N'https://assets.silaflow.com/vocab/0a671f3d-d995-48a5-8a7c-a9b0e0a9dba3.png', 'ADVERB', 'A1'),
    (N'always', N'luôn luôn', N'/ˈɑːl.weɪz/', N'My sister always drinks a glass of water before breakfast.', N'https://assets.silaflow.com/vocab/8b90eaec-d855-48c8-8e0c-0f010d773649.png', 'ADVERB', 'A1'),
    (N'amazing', N'tuyệt vời', N'/əˈmeɪ.zɪŋ/', N'We had an amazing day at the beach.', N'https://assets.silaflow.com/vocab/ce402dd0-286f-45b4-bec9-ccc1433a9b8d.png', 'ADJECTIVE', 'A1'),
    (N'and', N'và', N'/ən/', N'I had bread and eggs for breakfast this morning.', N'https://assets.silaflow.com/vocab/112a71f0-d119-44ae-9939-56e27bb9db0e.png', 'CONJUNCTION', 'A1'),
    (N'angry', N'tức giận', N'/ˈæŋ.ɡri/', N'My brother was angry because I broke his toy.', N'https://assets.silaflow.com/vocab/65f11b2c-c833-414d-a221-66af743249eb.png', 'ADJECTIVE', 'A1'),
    (N'animal', N'động vật', N'/ˈæn.ɪ.məl/', N'We saw many wild animals at the zoo today.', N'https://assets.silaflow.com/vocab/75f2fb0b-562e-4471-b86a-5eb4806f1998.png', 'NOUN', 'A1'),
    (N'another', N'một ... nữa', N'/əˈnʌð.ɚ/', N'Would you like another cup of tea?', N'https://assets.silaflow.com/vocab/f9eefa8d-dceb-4a06-9477-52006b67cca3.png', 'DETERMINER', 'A1'),
    (N'answer', N'câu trả lời', N'/ˈæn.sɚ/', N'I asked a question, but the teacher didn''t give me an answer.', N'https://assets.silaflow.com/vocab/36855441-05de-40b6-b40c-90426d1e55f5-1792733343935.jpg', 'NOUN', 'A1'),
    (N'any', N'bất kỳ, chút nào', N'/ˈen.i/', N'I don''t have any milk in the fridge today.', N'https://assets.silaflow.com/vocab/06869b1b-6c17-4c8d-bd46-f42272b83d65-1792733343952.jpg', 'DETERMINER', 'A1'),
    (N'anyone', N'bất cứ ai', N'/ˈen.i.wʌn/', N'Does anyone here know how to play chess?', N'https://assets.silaflow.com/vocab/1b413727-fa3b-43ac-9ceb-2741879d54cb.png', 'PRONOUN', 'A1'),
    (N'anything', N'bất cứ điều gì', N'/ˈen.i.θɪŋ/', N'I didn''t buy anything at the market today.', N'https://assets.silaflow.com/vocab/3d343aac-938d-4269-be1d-8430d87cd376.png', 'PRONOUN', 'A1'),
    (N'apartment', N'căn hộ', N'/əˈpɑːrt.mənt/', N'She lives in a small apartment near the city center.', N'https://assets.silaflow.com/vocab/a24e7df3-2a01-4424-97d3-0a4e94b17be6.png', 'NOUN', 'A1'),
    (N'apple', N'quả táo', N'/ˈæp.əl/', N'She eats an apple every day after lunch.', N'https://assets.silaflow.com/vocab/5f7d59a7-fdbe-4240-9da1-a1305da33c0a-1792733343930.jpg', 'NOUN', 'A1'),
    (N'April', N'tháng tư', N'/ˈeɪ.prəl/', N'We always take a short family trip in April.', N'https://assets.silaflow.com/vocab/057ddc91-d53c-4696-98ae-3b5fd9d7b7c0.png', 'NOUN', 'A1'),
    (N'area', N'khu vực', N'/ˈer.i.ə/', N'There are many good restaurants in this area of the city.', N'https://assets.silaflow.com/vocab/f7dee2f9-b651-4056-a152-db6c31e50b07.png', 'NOUN', 'A1'),
    (N'arm', N'cánh tay', N'/ɑːrm/', N'She carried the heavy bag under her left arm.', N'https://assets.silaflow.com/vocab/d65a9681-dfa2-4078-b4ff-034a8b127907.png', 'NOUN', 'A1'),
    (N'around', N'khoảng', N'/əˈraʊnd/', N'We usually have dinner around seven o''clock.', N'https://assets.silaflow.com/vocab/bf516d40-0d2d-4bab-b68c-560cdc274078.png', 'PREPOSITION', 'A1'),
    (N'arrive', N'đến', N'/əˈraɪv/', N'The train will arrive at the station at nine o''clock.', N'https://assets.silaflow.com/vocab/05acc158-0ddf-40f1-8dbc-16333b2179a1.png', 'VERB', 'A1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_oxford_5000_2 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 3: A1 - Part 3 (20 từ, CEFR A1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 3)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 3 – A1 - Part 3', N'A1 - Part 3 — CEFR A1.', @setId_senglish_oxford_5000, 3, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_oxford_5000_3 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 3);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_oxford_5000_3, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'art', N'nghệ thuật', N'/ɑːrt/', N'She loves art and often visits the museum on weekends.', N'https://assets.silaflow.com/vocab/fce7359a-4136-4a32-bb07-c3ac65a30b90.png', 'NOUN', 'A1'),
    (N'article', N'bài báo', N'/ˈɑːr.t̬ɪ.kəl/', N'I read an interesting article about healthy food today.', N'https://assets.silaflow.com/vocab/7a9511bc-a0df-4c35-95cd-f05ce32b2825.png', 'NOUN', 'A1'),
    (N'artist', N'họa sĩ', N'/ˈɑːr.t̬ɪst/', N'The artist painted a bright picture of the sea.', N'https://assets.silaflow.com/vocab/6999795a-0332-41cd-9723-c40ec4b1e5e8.png', 'NOUN', 'A1'),
    (N'as', N'như là, với vai trò', N'/əz/', N'My brother worked as a waiter last summer.', N'https://assets.silaflow.com/vocab/3a8bd9fc-1be5-4859-a017-028d3e15574c.png', 'PREPOSITION', 'A1'),
    (N'ask', N'hỏi', N'/æsk/', N'Please ask the teacher if you don''t understand.', N'https://assets.silaflow.com/vocab/6d0fc7b4-df5f-4bcb-bac3-6db6be8093b2-1792733343966.jpg', 'VERB', 'A1'),
    (N'at', N'ở, tại', N'/ət/', N'We wait for the bus at the corner of the street.', N'https://assets.silaflow.com/vocab/d15bc050-dcb2-421c-ab24-773ca24f9462.png', 'PREPOSITION', 'A1'),
    (N'August', N'tháng tám', N'/ˈɑː.ɡəst/', N'We always go to the beach in August.', N'https://assets.silaflow.com/vocab/87ca5aab-105f-4653-9182-4f3daaeb3cfd.png', 'NOUN', 'A1'),
    (N'aunt', N'cô, dì', N'/ænt/', N'My aunt lives in a small house near the sea.', N'https://assets.silaflow.com/vocab/eb9d7a4c-88fd-49e5-87ae-cb12adbb0cb1-1792733343985.jpg', 'NOUN', 'A1'),
    (N'autumn', N'mùa thu', N'/ˈɑː.t̬əm/', N'The leaves turn red and yellow in the autumn.', N'https://assets.silaflow.com/vocab/cfe9b107-776f-428f-b9b2-ffe8bb225418.png', 'NOUN', 'A1'),
    (N'away', N'xa', N'/əˈweɪ/', N'Our hotel is only two miles away from the beach.', N'https://assets.silaflow.com/vocab/7438ac2d-2e94-465f-bf60-40c0b87d89f9.png', 'ADVERB', 'A1'),
    (N'baby', N'đứa bé', N'/ˈbeɪ.bi/', N'The baby sleeps in her small bed every afternoon.', N'https://assets.silaflow.com/vocab/521410be-4101-40f9-8fad-28a795842f47.png', 'NOUN', 'A1'),
    (N'back', N'trở lại', N'/bæk/', N'Please come back home before it gets dark tonight.', N'https://assets.silaflow.com/vocab/7e0f8784-69ff-497a-9c48-9d495526f1a3-1792733343987.jpg', 'ADVERB', 'A1'),
    (N'bad', N'tồi tệ', N'/bæd/', N'I got some bad news about my job today.', N'https://assets.silaflow.com/vocab/2485a9be-c576-4161-ac11-55508ab63325.png', 'ADJECTIVE', 'A1'),
    (N'bag', N'cái túi', N'/bæɡ/', N'She put her books in a blue bag before school.', N'https://assets.silaflow.com/vocab/25776543-db9a-41a8-8f28-0282e2672333.png', 'NOUN', 'A1'),
    (N'ball', N'quả bóng', N'/bɑːl/', N'The children are playing with a red ball in the park.', N'https://assets.silaflow.com/vocab/030fc08d-440b-49f6-93d9-b54fe90d732a.png', 'NOUN', 'A1'),
    (N'banana', N'chuối', N'/bəˈnæn.ə/', N'I eat a banana for breakfast every morning.', N'https://assets.silaflow.com/vocab/d3712d01-dfdb-4824-8689-97afee156bc6.png', 'NOUN', 'A1'),
    (N'band', N'ban nhạc', N'/bænd/', N'My brother plays the drums in a school band.', N'https://assets.silaflow.com/vocab/8f7bf201-1308-4e43-8254-f6cab0670fcd.png', 'NOUN', 'A1'),
    (N'bank', N'ngân hàng', N'/bæŋk/', N'I go to the bank to take out some money.', N'https://assets.silaflow.com/vocab/32cfe041-dea3-4c25-9ec4-1041ffab6c0a.png', 'NOUN', 'A1'),
    (N'bath', N'bồn tắm', N'/bæθ/', N'She likes to relax in a hot bath after work.', N'https://assets.silaflow.com/vocab/f0502842-7fa3-477a-9b20-84a32b120972.png', 'NOUN', 'A1'),
    (N'bathroom', N'phòng tắm', N'/ˈbæθrʊm/', N'Please clean the bathroom before our guests arrive tonight.', N'https://assets.silaflow.com/vocab/bb5864b7-8652-4eb6-a847-87e340fd48dd.png', 'NOUN', 'A1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_oxford_5000_3 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 4: A1 - Part 4 (20 từ, CEFR A1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 4)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 4 – A1 - Part 4', N'A1 - Part 4 — CEFR A1.', @setId_senglish_oxford_5000, 4, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_oxford_5000_4 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 4);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_oxford_5000_4, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'be', N'là', N'/bɪ/', N'My brother is a doctor at the city hospital.', N'https://assets.silaflow.com/vocab/6eee56bb-97d2-4bc0-b308-a097681dae12.png', 'VERB', 'A1'),
    (N'beach', N'bãi biển', N'/biːtʃ/', N'We walked along the beach and looked for shells.', N'https://assets.silaflow.com/vocab/88d1a6de-9bcd-4f27-bc91-8fbfaf1321dc.png', 'NOUN', 'A1'),
    (N'beautiful', N'xinh đẹp', N'/ˈbjuː.t̬ə.fəl/', N'She has a beautiful garden full of colorful flowers.', N'https://assets.silaflow.com/vocab/24d17d26-8aae-4e27-9868-8c6146a35fde.png', 'ADJECTIVE', 'A1'),
    (N'because', N'bởi vì', N'/bɪˈkɑːz/', N'I stayed home today because I was sick.', N'https://assets.silaflow.com/vocab/0582f590-750d-49c7-a2a8-babd66537b58-1792733343989.jpg', 'CONJUNCTION', 'A1'),
    (N'become', N'trở nên', N'/bɪˈkʌm/', N'It became cold quickly after the sun went down.', N'https://assets.silaflow.com/vocab/ac03fc2d-1e49-4a66-9d5d-f68ca359a584.png', 'VERB', 'A1'),
    (N'bed', N'giường', N'/bed/', N'I put clean sheets on my bed every Sunday.', N'https://assets.silaflow.com/vocab/cbab0582-1b67-4da2-99c7-44cfc1b20b0e.png', 'NOUN', 'A1'),
    (N'bedroom', N'phòng ngủ', N'/ˈbed.rʊm/', N'My bedroom has a big window and a small desk.', N'https://assets.silaflow.com/vocab/ec244db7-e865-4f96-a13d-fcbf9d35c863.png', 'NOUN', 'A1'),
    (N'beer', N'bia', N'/bɪr/', N'My father drinks a cold beer after work.', N'https://assets.silaflow.com/vocab/6a0f57f3-88f2-42f3-bdf1-85144c1f0094.png', 'NOUN', 'A1'),
    (N'before', N'trước', N'/bɪˈfɔːr/', N'Please wash your hands before dinner.', N'https://assets.silaflow.com/vocab/83c269ba-503b-4166-848e-947900b7f0bf.png', 'PREPOSITION', 'A1'),
    (N'begin', N'bắt đầu', N'/bɪˈɡɪn/', N'The movie will begin at seven o''clock tonight.', N'https://assets.silaflow.com/vocab/90de747c-a888-48d4-bc22-659827620b24-1792733343980.jpg', 'VERB', 'A1'),
    (N'beginning', N'sự bắt đầu', N'/bɪˈɡɪn.ɪŋ/', N'We missed the beginning of the movie because we were late.', N'https://assets.silaflow.com/vocab/38e05229-a469-4fc6-8e4f-390a8ae82f45.png', 'NOUN', 'A1'),
    (N'behind', N'phía sau', N'/bɪˈhaɪnd/', N'The children hid behind the big tree in the garden.', N'https://assets.silaflow.com/vocab/7536f4fe-0497-474f-b498-9a427585e037.png', 'PREPOSITION', 'A1'),
    (N'believe', N'tin', N'/bɪˈliːv/', N'I don''t believe you, because you said that yesterday too.', N'https://assets.silaflow.com/vocab/0f279641-81fe-4bd6-9585-24fd680eb5f6.png', 'VERB', 'A1'),
    (N'below', N'ở dưới', N'/bɪˈloʊ/', N'Our neighbors live on the floor below.', N'https://assets.silaflow.com/vocab/a9a8deef-f781-453d-8412-f69b4bc34f0b.png', 'ADVERB', 'A1'),
    (N'best', N'tốt nhất', N'/best/', N'This is the best pizza in our town.', N'https://assets.silaflow.com/vocab/1882cc06-bf3d-407e-8dab-653ba873b5d0.png', 'ADJECTIVE', 'A1'),
    (N'better', N'tốt hơn', N'/ˈbet̬.ɚ/', N'The weather is better today, so we can play outside.', N'https://assets.silaflow.com/vocab/1355a2db-4d7d-43df-b0ab-0351e2af13d7.png', 'ADJECTIVE', 'A1'),
    (N'between', N'giữa', N'/bɪˈtwiːn/', N'The cat is sitting between the two chairs.', N'https://assets.silaflow.com/vocab/4909ffbb-ed9d-47ff-99df-88ba8db99285.png', 'PREPOSITION', 'A1'),
    (N'bicycle', N'xe đạp', N'/ˈbaɪ.sə.kəl/', N'She rides her bicycle to school every morning.', N'https://assets.silaflow.com/vocab/7f2f1fcc-a41d-40be-9905-9493a0fe17a4.png', 'NOUN', 'A1'),
    (N'big', N'to lớn', N'/bɪɡ/', N'They live in a big house near the park.', N'https://assets.silaflow.com/vocab/a2e3bc85-94f5-4dff-8efc-f1e52b008c45.png', 'ADJECTIVE', 'A1'),
    (N'bike', N'xe đạp', N'/baɪk/', N'I ride my bike to school every morning.', N'https://assets.silaflow.com/vocab/32e243dc-72fe-4d35-a64b-41786d59f0d9.png', 'NOUN', 'A1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_oxford_5000_4 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 5: A1 - Part 5 (20 từ, CEFR A1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 5)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 5 – A1 - Part 5', N'A1 - Part 5 — CEFR A1.', @setId_senglish_oxford_5000, 5, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_oxford_5000_5 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 5);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_oxford_5000_5, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'bill', N'hóa đơn', N'/bɪl/', N'We pay the electricity bill at the end of every month.', N'https://assets.silaflow.com/vocab/db755e41-1dfc-49a2-a27f-27888560b442.png', 'NOUN', 'A1'),
    (N'bird', N'chim', N'/bɝːd/', N'A small bird sat on the tree outside my window.', N'https://assets.silaflow.com/vocab/d3b5230b-1037-4467-b224-fe335da10a63.png', 'NOUN', 'A1'),
    (N'birthday', N'sinh nhật', N'/ˈbɝːθ.deɪ/', N'We bought a big cake for her birthday.', N'https://assets.silaflow.com/vocab/7e1e5e1b-f508-45f7-85f9-4a6c32397cee.png', 'NOUN', 'A1'),
    (N'black', N'đen', N'/blæk/', N'She wore a black dress to the party.', N'https://assets.silaflow.com/vocab/331114f2-2701-4912-b7b7-a4914b441a86.png', 'ADJECTIVE', 'A1'),
    (N'blog', N'nhật ký trực tuyến', N'/blɑːɡ/', N'She writes a travel blog about her trips.', N'https://assets.silaflow.com/vocab/3be6fb38-fd5b-4b16-aff5-f0b76ffa8f96.png', 'NOUN', 'A1'),
    (N'blonde', N'tóc vàng', N'/blɑːnd/', N'My little sister has long blonde hair and blue eyes.', N'https://assets.silaflow.com/vocab/d7725889-e6e5-4ead-ad78-762c9ef2e483.png', 'ADJECTIVE', 'A1'),
    (N'blue', N'màu xanh da trời', N'/bluː/', N'The little girl has big blue eyes.', N'https://assets.silaflow.com/vocab/80774bd9-98b1-49d4-b038-139de1297b42.png', 'ADJECTIVE', 'A1'),
    (N'boat', N'thuyền', N'/boʊt/', N'We took a small boat across the lake.', N'https://assets.silaflow.com/vocab/dce27115-7d88-45f7-ab5b-6020f1fb5a88.png', 'NOUN', 'A1'),
    (N'body', N'cơ thể', N'/ˈbɑː.di/', N'Swimming is good exercise for your whole body.', N'https://assets.silaflow.com/vocab/f128ce90-b426-4318-820d-04ff40fc85af.png', 'NOUN', 'A1'),
    (N'book', N'sách', N'/bʊk/', N'She reads a book before bed every night.', N'https://assets.silaflow.com/vocab/4e71b44a-ad67-4164-afcf-556d206378ee.png', 'NOUN', 'A1'),
    (N'boot', N'giày bốt', N'/buːt/', N'He put on his boots before walking in the muddy field.', N'https://assets.silaflow.com/vocab/6b174910-1eec-4d4d-a5ac-38a3c0870662.png', 'NOUN', 'A1'),
    (N'bored', N'chán', N'/bɔːrd/', N'The children felt bored during the long car trip.', N'https://assets.silaflow.com/vocab/637f7b30-9de4-424b-907f-d761903a4521.png', 'ADJECTIVE', 'A1'),
    (N'boring', N'chán, tẻ nhạt', N'/ˈbɔː.rɪŋ/', N'The movie was so boring that I fell asleep.', N'https://assets.silaflow.com/vocab/1d5c9959-7772-41c2-ada0-96e37e69a871-1792733343990.jpg', 'ADJECTIVE', 'A1'),
    (N'born', N'được sinh ra', N'/bɔːrn/', N'My little sister was born in a small town.', N'https://assets.silaflow.com/vocab/c267e2fd-09fc-499f-b090-81a3fc4730a8.png', 'ADJECTIVE', 'A1'),
    (N'both', N'cả hai', N'/boʊθ/', N'Both my parents work at the hospital.', N'https://assets.silaflow.com/vocab/37d43817-73fe-41d4-8fa5-d85813a1d370.png', 'DETERMINER', 'A1'),
    (N'bottle', N'cái chai', N'/ˈbɑː.t̬əl/', N'Please put the empty water bottle in the recycling bin.', N'https://assets.silaflow.com/vocab/dc021d13-f6c3-48f9-847b-e404611ca8e2.png', 'NOUN', 'A1'),
    (N'box', N'hộp', N'/bɑːks/', N'She put all the old books into a box.', N'https://assets.silaflow.com/vocab/83ef9d20-4483-4111-8f73-6d876244d9d5.png', 'NOUN', 'A1'),
    (N'boy', N'con trai', N'/bɔɪ/', N'The little boy is playing football in the park.', N'https://assets.silaflow.com/vocab/663ca0f0-0464-49eb-b57c-6540f104bbe4.png', 'NOUN', 'A1'),
    (N'boyfriend', N'bạn trai', N'/ˈbɔɪfrend/', N'Her boyfriend picks her up from work every Friday.', N'https://assets.silaflow.com/vocab/703d9ddf-6de3-4dc2-b7c6-66be827dbc4e.png', 'NOUN', 'A1'),
    (N'bread', N'bánh mỳ', N'/bred/', N'I buy fresh bread from the bakery every morning.', N'https://assets.silaflow.com/vocab/f35fc2e0-c229-41dd-8228-0103913e0e86.png', 'NOUN', 'A1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_oxford_5000_5 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 6: A1 - Part 6 (20 từ, CEFR A1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 6)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 6 – A1 - Part 6', N'A1 - Part 6 — CEFR A1.', @setId_senglish_oxford_5000, 6, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_oxford_5000_6 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 6);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_oxford_5000_6, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'break', N'giờ nghỉ', N'/breɪk/', N'We have a short break at ten o''clock every morning.', N'https://assets.silaflow.com/vocab/f49143e3-5bd6-4678-a834-c25beb5fedae.png', 'NOUN', 'A1'),
    (N'breakfast', N'bữa sáng', N'/ˈbrek.fəst/', N'We usually have breakfast at seven every morning.', N'https://assets.silaflow.com/vocab/014fbd4a-34fe-40ba-9a9b-f2c1641fb1f3.png', 'NOUN', 'A1'),
    (N'bring', N'mang theo', N'/brɪŋ/', N'Please bring your books to class tomorrow.', N'https://assets.silaflow.com/vocab/f7e3d83e-275b-4ba0-88e6-e0e9dc91d5eb.png', 'VERB', 'A1'),
    (N'brother', N'anh trai, em trai', N'/ˈbrʌð.ɚ/', N'My older brother walks to school with me every day.', N'https://assets.silaflow.com/vocab/5e23fd51-f478-43f2-9cc2-c9dca72cce71.png', 'NOUN', 'A1'),
    (N'brown', N'màu nâu', N'/braʊn/', N'My little sister has brown hair and brown eyes.', N'https://assets.silaflow.com/vocab/f78b481a-7a11-42a6-8b50-f9699cfe279c.png', 'ADJECTIVE', 'A1'),
    (N'build', N'xây dựng', N'/bɪld/', N'They want to build a small house near the lake.', N'https://assets.silaflow.com/vocab/fca2f4d1-67d7-4047-844e-5cdc19ae4f66.png', 'VERB', 'A1'),
    (N'building', N'tòa nhà', N'/ˈbɪl.dɪŋ/', N'There is a very tall building next to our school.', N'https://assets.silaflow.com/vocab/5792cab8-751d-49bb-ba91-c7e19ee3ef1f.png', 'NOUN', 'A1'),
    (N'bus', N'xe buýt', N'/bʌs/', N'I take the bus to school every morning.', N'https://assets.silaflow.com/vocab/8b0cffeb-8d9b-4ce4-8be7-512140249460.png', 'NOUN', 'A1'),
    (N'business', N'việc kinh doanh', N'/ˈbɪz.nɪs/', N'My uncle runs a small business selling fresh bread.', N'https://assets.silaflow.com/vocab/12dabf4f-3bfc-437e-8eee-aad89e365c2f.png', 'NOUN', 'A1'),
    (N'busy', N'bận', N'/ˈbɪz.i/', N'My mom is busy cooking dinner in the kitchen.', N'https://assets.silaflow.com/vocab/dab4e01f-722f-4ac9-a265-38b18fe48eb7.png', 'ADJECTIVE', 'A1'),
    (N'but', N'nhưng', N'/bət/', N'I wanted to go out, but it was raining hard.', N'https://assets.silaflow.com/vocab/8805e61f-8340-42b6-9fbb-6bc3da5f08a8-1792733344019.jpg', 'CONJUNCTION', 'A1'),
    (N'butter', N'bơ', N'/ˈbʌt̬.ɚ/', N'Please spread some butter on my warm bread.', N'https://assets.silaflow.com/vocab/06066268-c525-43d0-919f-2847ec690168.png', 'NOUN', 'A1'),
    (N'buy', N'mua', N'/baɪ/', N'I want to buy some fresh bread at the shop.', N'https://assets.silaflow.com/vocab/62374310-c944-4559-8b4e-4fb067b3bfb7.png', 'VERB', 'A1'),
    (N'by', N'bằng', N'/baɪ/', N'We travel to school by bus every morning.', N'https://assets.silaflow.com/vocab/b7a297ee-5bcd-47f1-92b8-adbe15bbbc0d-1792733344056.jpg', 'PREPOSITION', 'A1'),
    (N'bye', N'tạm biệt', N'/baɪ/', N'Bye! I have to go now, see you tomorrow.', N'https://assets.silaflow.com/vocab/f7128c19-a5ee-4e5f-911c-292f1319c584.png', NULL, 'A1'),
    (N'cafe', N'quán cà phê', N'/kæfˈeɪ/', N'We met our friends at a small cafe near the station.', N'https://assets.silaflow.com/vocab/8157b679-4cfc-4566-901e-c80e37c8bff6.png', 'NOUN', 'A1'),
    (N'cake', N'bánh ngọt', N'/keɪk/', N'She baked a chocolate cake for her sister''s birthday.', N'https://assets.silaflow.com/vocab/e3848b19-b4fa-4ebc-b9bf-c637a9eac993.png', 'NOUN', 'A1'),
    (N'call', N'gọi điện thoại', N'/kɑːl/', N'I will call my mother after school today.', N'https://assets.silaflow.com/vocab/0ad3c3fd-6aaa-4d9c-9341-82591ad362eb.png', 'VERB', 'A1'),
    (N'camera', N'máy ảnh', N'/ˈkæm.rə/', N'I take my camera on every trip.', N'https://assets.silaflow.com/vocab/0b7401fc-5e08-47ad-9c3a-180f404dc24c.png', 'NOUN', 'A1'),
    (N'can', N'có thể', N'/kən/', N'My little brother can swim very well.', N'https://assets.silaflow.com/vocab/5462ee2a-cfc1-4197-91ab-9fe8a0022cec.png', 'VERB', 'A1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_oxford_5000_6 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 7: A1 - Part 7 (20 từ, CEFR A1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 7)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 7 – A1 - Part 7', N'A1 - Part 7 — CEFR A1.', @setId_senglish_oxford_5000, 7, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_oxford_5000_7 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 7);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_oxford_5000_7, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'cannot', N'không thể', N'/ˈkæn.ɑːt/', N'I cannot open this door because I lost the key.', N'https://assets.silaflow.com/vocab/8a3160b4-7117-49e9-852d-292ed618918f-1792733344048.jpg', 'VERB', 'A1'),
    (N'capital', N'chữ hoa', N'/ˈkæp.ə.t̬əl/', N'Please write your name with a capital letter at the start.', N'https://assets.silaflow.com/vocab/1d31f375-d115-445a-a1f7-d6dbae7c7468.png', 'NOUN', 'A1'),
    (N'car', N'xe hơi', N'/kɑːr/', N'My father parks his car in front of our house.', N'https://assets.silaflow.com/vocab/71e8305c-f150-4819-b2f0-75d789a2795b.png', 'NOUN', 'A1'),
    (N'card', N'thiệp', N'/kɑːrd/', N'I wrote a birthday card for my best friend.', N'https://assets.silaflow.com/vocab/7375d91f-9f57-4351-b11f-6880477c5212-1792733344039.jpg', 'NOUN', 'A1'),
    (N'career', N'sự nghiệp', N'/kəˈrɪr/', N'She started her career as a teacher in a small town.', N'https://assets.silaflow.com/vocab/d6d14290-ffb1-4613-acbd-008898ed7fb1.png', 'NOUN', 'A1'),
    (N'carrot', N'cà rốt', N'/ˈker.ət/', N'She cuts a carrot into small pieces for the soup.', N'https://assets.silaflow.com/vocab/1b3f0421-3101-4a35-a3d1-3abb4733afe3.png', 'NOUN', 'A1'),
    (N'carry', N'mang', N'/ˈker.i/', N'She carries her books to school in a big bag.', N'https://assets.silaflow.com/vocab/114b8edd-1297-4c1d-b3fb-7311c617ff56.png', 'VERB', 'A1'),
    (N'cat', N'con mèo', N'/kæt/', N'Our cat sleeps on the sofa every afternoon.', N'https://assets.silaflow.com/vocab/11bb33a6-e649-4a34-80fa-7fbbe396255f.png', 'NOUN', 'A1'),
    (N'CD', N'đĩa CD', N'/ˌsiːˈdiː/', N'I bought a new CD at the music shop today.', N'https://assets.silaflow.com/vocab/0aad872f-daf6-471b-a985-7ea8a4bb8a86.png', 'NOUN', 'A1'),
    (N'cent', N'xu', N'/sent/', N'The candy costs fifty cents at the school shop.', N'https://assets.silaflow.com/vocab/3beba22e-2589-4e21-b85e-a84b0084bc31.png', 'NOUN', 'A1'),
    (N'centre', N'trung tâm', N'/ˈsen.t̬ɚ/', N'The teacher put a small table in the centre of the room.', N'https://assets.silaflow.com/vocab/ac511363-5d29-40a3-9ac9-eabdce7d024c.png', 'NOUN', 'A1'),
    (N'century', N'thế kỷ', N'/ˈsen.tʃər.i/', N'My grandmother''s house was built almost a century ago.', N'https://assets.silaflow.com/vocab/1a950a5f-1c37-4f07-a832-6ab73ae0a215.png', 'NOUN', 'A1'),
    (N'chair', N'cái ghế', N'/tʃer/', N'Please sit on the chair next to the window.', N'https://assets.silaflow.com/vocab/c2f70135-7f18-4dae-8c46-9ab22b6ba863.png', 'NOUN', 'A1'),
    (N'change', N'sự thay đổi', N'/tʃeɪndʒ/', N'There will be a change in the weather tomorrow.', N'https://assets.silaflow.com/vocab/b45899bf-da94-439f-98ff-c9fd5894668b.png', 'NOUN', 'A1'),
    (N'chart', N'biểu đồ', N'/tʃɑːrt/', N'The teacher showed us a chart of the weather this week.', N'https://assets.silaflow.com/vocab/3d224b2a-c189-45e2-bd22-bef922a93f00.png', 'NOUN', 'A1'),
    (N'cheap', N'rẻ', N'/tʃiːp/', N'We found a cheap hotel near the beach.', N'https://assets.silaflow.com/vocab/17eab512-ddb8-47b7-930e-519616f3c6cf.png', 'ADJECTIVE', 'A1'),
    (N'check', N'kiểm tra', N'/tʃek/', N'Please check your answers before you give me the test.', N'https://assets.silaflow.com/vocab/2a1dc723-b52b-4b5e-8e92-c5846e84282e.png', 'VERB', 'A1'),
    (N'cheese', N'phô mai', N'/tʃiːz/', N'I put some cheese on my sandwich for lunch.', N'https://assets.silaflow.com/vocab/e996e5d4-55ae-4b85-ae5d-576c703f2d89-1792733344018.jpg', 'NOUN', 'A1'),
    (N'chicken', N'con gà', N'/ˈtʃɪk.ɪn/', N'There are five chickens in the garden behind our house.', N'https://assets.silaflow.com/vocab/34d3adb6-2419-4b05-8af7-98477a88b4c6.png', 'NOUN', 'A1'),
    (N'child', N'đứa trẻ', N'/ˈtʃɪl.drən/', N'The child is playing with colorful blocks on the floor.', N'https://assets.silaflow.com/vocab/f4458989-6d04-4994-8a68-fcebe16e43ce.png', 'NOUN', 'A1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_oxford_5000_7 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 8: A1 - Part 8 (20 từ, CEFR A1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 8)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 8 – A1 - Part 8', N'A1 - Part 8 — CEFR A1.', @setId_senglish_oxford_5000, 8, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_oxford_5000_8 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 8);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_oxford_5000_8, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'chocolate', N'sôcôla', N'/ˈtʃɑːk.lət/', N'I bought a bar of chocolate for my sister.', N'https://assets.silaflow.com/vocab/a140dfd5-ea74-47d8-8885-01591d764cc4.png', 'NOUN', 'A1'),
    (N'choose', N'chọn', N'/tʃuːz/', N'Please choose one shirt from the rack.', N'https://assets.silaflow.com/vocab/47edb2ee-0164-42d3-955b-eefe46f0e713.png', 'VERB', 'A1'),
    (N'cinema', N'rạp chiếu phim', N'/ˈsɪn.ə.mə/', N'We go to the cinema every Saturday night.', N'https://assets.silaflow.com/vocab/973c5318-b1d7-4e4c-9aab-c805675dbead.png', 'NOUN', 'A1'),
    (N'city', N'thành phố', N'/ˈsɪt̬.i/', N'My uncle lives in a big city near the sea.', N'https://assets.silaflow.com/vocab/cfee2625-da04-4033-8d75-2123fe5fbdf9.png', 'NOUN', 'A1'),
    (N'class', N'lớp học', N'/klæs/', N'There are twenty students in my English class this year.', N'https://assets.silaflow.com/vocab/5b2325c5-fe50-4bcc-820f-c1542e717237.png', 'NOUN', 'A1'),
    (N'classroom', N'lớp học', N'/ˈklæsrʊm/', N'The students sit quietly in the classroom and listen to the teacher.', N'https://assets.silaflow.com/vocab/2a4d560a-f6dd-4553-86b0-8e012907fc2b.png', 'NOUN', 'A1'),
    (N'clean', N'sạch', N'/kliːn/', N'Please wash your hands until they are clean.', N'https://assets.silaflow.com/vocab/16dd94cb-8be0-44a9-bee9-2a6fa9273b04.png', 'ADJECTIVE', 'A1'),
    (N'climb', N'leo', N'/klaɪm/', N'The children like to climb the big tree in the park.', N'https://assets.silaflow.com/vocab/38e81b6b-cad3-4bcf-a4b5-14b8489d8aac.png', 'VERB', 'A1'),
    (N'clock', N'cái đồng hồ', N'/klɑːk/', N'There is a big clock on the kitchen wall.', N'https://assets.silaflow.com/vocab/b2f8edc0-945d-4747-b54b-659581fd942c.png', 'NOUN', 'A1'),
    (N'close', N'đóng', N'/kloʊz/', N'Please close the window before you leave the room.', N'https://assets.silaflow.com/vocab/f96179f7-41e8-44fa-867f-bedf63911746.png', 'VERB', 'A1'),
    (N'clothes', N'quần áo', N'/kloʊðz/', N'I put my clothes in the wardrobe every evening.', N'https://assets.silaflow.com/vocab/ab8c3057-67b2-4011-b4a1-544fa52dfb4d.png', 'NOUN', 'A1'),
    (N'club', N'câu lạc bộ', N'/klʌb/', N'My sister joined the school chess club last week.', N'https://assets.silaflow.com/vocab/431f57e1-efb0-4ce3-a162-a11ba7ac8c0f.png', 'NOUN', 'A1'),
    (N'coat', N'áo khoác', N'/koʊt/', N'It is cold outside, so please put on your coat.', N'https://assets.silaflow.com/vocab/c8428965-372d-4e0a-8cd5-ce208803ffcc.png', 'NOUN', 'A1'),
    (N'coffee', N'cà phê', N'/ˈkɑː.fi/', N'I drink a cup of coffee every morning.', N'https://assets.silaflow.com/vocab/7fae2474-92d3-4a1c-beda-30dce2d74b16.png', 'NOUN', 'A1'),
    (N'cold', N'lạnh', N'/koʊld/', N'I''m cold, so please close the window.', N'https://assets.silaflow.com/vocab/5888ac2f-5d17-4c15-8136-4934eb9af7c1.png', 'ADJECTIVE', 'A1'),
    (N'college', N'trường cao đẳng', N'/ˈkɑː.lɪdʒ/', N'My sister goes to college in a big city.', N'https://assets.silaflow.com/vocab/dbe8cb2f-fdfe-46f5-a6ac-c094b31a4456.png', 'NOUN', 'A1'),
    (N'colour', N'màu sắc', N'/ˈkʌl.ɚ/', N'Blue is my favourite colour, so I bought a blue bag.', N'https://assets.silaflow.com/vocab/40ef09ce-ef00-4557-8f12-175ce6bf20f2.png', 'NOUN', 'A1'),
    (N'come', N'đến', N'/kʌm/', N'Please come to my house after school today.', N'https://assets.silaflow.com/vocab/d1dbdd30-dfbd-47c3-b374-e5f7531e9929.png', 'VERB', 'A1'),
    (N'common', N'phổ biến', N'/ˈkɑː.mən/', N'Colds are very common in winter, especially for young children.', N'https://assets.silaflow.com/vocab/24ce580e-a925-47b7-b81d-caf4d48ee978-1792733343703.jpg', 'ADJECTIVE', 'A1'),
    (N'company', N'công ty', N'/ˈkʌm.pə.ni/', N'My sister works for a small computer company in the city.', N'https://assets.silaflow.com/vocab/6df4fece-7824-44b7-b140-89b71d79a1d5.png', 'NOUN', 'A1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_oxford_5000_8 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 9: A1 - Part 9 (7 từ, CEFR A1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 9)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 9 – A1 - Part 9', N'A1 - Part 9 — CEFR A1.', @setId_senglish_oxford_5000, 9, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_oxford_5000_9 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_oxford_5000 AND display_order = 9);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_oxford_5000_9, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'compare', N'so sánh', N'/kəmˈper/', N'Let''s compare the prices in these two shops.', N'https://assets.silaflow.com/vocab/9692a29c-e474-4f17-a4c3-fbd6cc172990.png', 'VERB', 'A1'),
    (N'complete', N'đầy đủ', N'/kəmˈpliːt/', N'I finally have a complete set of these stamps.', N'https://assets.silaflow.com/vocab/067ee2b5-abba-4f99-aec0-c542cf331bc6.png', 'ADJECTIVE', 'A1'),
    (N'computer', N'máy tính', N'/kəmˈpjuː.t̬ɚ/', N'My father uses a computer to work from home.', N'https://assets.silaflow.com/vocab/10837278-e339-4798-922d-e8ad87b8818d.png', 'NOUN', 'A1'),
    (N'concert', N'buổi hòa nhạc', N'/ˈkɑːn.sɚt/', N'We went to a concert with our friends on Saturday.', N'https://assets.silaflow.com/vocab/0189e725-3165-4513-88c4-048750ead155.png', 'NOUN', 'A1'),
    (N'conversation', N'cuộc trò chuyện', N'/ˌkɑːn.vɚˈseɪ.ʃən/', N'I had a long conversation with my mother yesterday.', N'https://assets.silaflow.com/vocab/1fe5a46b-0df8-435c-b39b-cf23e39b2f94.png', 'NOUN', 'A1'),
    (N'cook', N'nấu ăn', N'/kʊk/', N'My brother likes to cook dinner for our family.', N'https://assets.silaflow.com/vocab/758a74c4-0436-4ad1-840e-4726c144c548.png', 'VERB', 'A1'),
    (N'cooking', N'nấu ăn', N'/ˈkʊk.ɪŋ/', N'My mother loves cooking dinner for our family on Sundays.', N'https://assets.silaflow.com/vocab/126d832f-c8ed-40ce-af57-2c66f9066ac9.png', 'NOUN', 'A1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_oxford_5000_9 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

/* =================================================================================
   COLLECTION: Destination B1 — 167 từ / 9 unit (CEFR: B1)
   ================================================================================= */
DECLARE @catId_senglish_destination_b1 BIGINT, @setId_senglish_destination_b1 BIGINT;

-- 1) Category (guard theo slug UNIQUE)
IF NOT EXISTS (SELECT 1 FROM categories WHERE slug = 'tu-vung-senglish-destination-b1')
BEGIN
    INSERT INTO categories (name, slug, description, display_order, created_at, updated_at)
    VALUES (N'Từ vựng Destination B1', 'tu-vung-senglish-destination-b1',
            N'Bộ từ vựng "Destination B1" — 167 từ theo chủ đề (nguồn: senglish.net, bộ FREE).',
            10, SYSDATETIME(), SYSDATETIME());
END
SELECT @catId_senglish_destination_b1 = id FROM categories WHERE slug = 'tu-vung-senglish-destination-b1';

-- 2) Vocabulary set (guard theo slug UNIQUE)
IF NOT EXISTS (SELECT 1 FROM vocabulary_sets WHERE slug = 'senglish-destination-b1')
BEGIN
    INSERT INTO vocabulary_sets (name, slug, description, thumbnail_url, level,
                                 access_level, display_order, is_published, created_at, updated_at)
    VALUES (N'Destination B1', 'senglish-destination-b1',
            N'Destination B1 — 527 từ, các mức CEFR: B1.',
            NULL, 'B1', 'FREE', 10, 1, SYSDATETIME(), SYSDATETIME());
END
SELECT @setId_senglish_destination_b1 = id FROM vocabulary_sets WHERE slug = 'senglish-destination-b1';

-- 3) Nối set <-> category
IF NOT EXISTS (SELECT 1 FROM vocabulary_set_categories
               WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND category_id = @catId_senglish_destination_b1)
    INSERT INTO vocabulary_set_categories (vocabulary_set_id, category_id)
    VALUES (@setId_senglish_destination_b1, @catId_senglish_destination_b1);

-- Unit 1: 03. Fun and games - Part 1 (20 từ, CEFR B1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 1)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 1 – 03. Fun and games - Part 1', N'03. Fun and games - Part 1 — CEFR B1.', @setId_senglish_destination_b1, 1, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b1_1 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 1);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b1_1, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'beat', N'đánh bại', N'/bit/', N'Our team trained hard to beat the champions in the final.', N'https://assets.silaflow.com/vocab/bd510ef3-aaec-47bc-92d6-d8a31d912813-1792745876548.jpg', 'VERB', 'B1'),
    (N'board game', N'trò chơi cờ bàn', N'/bɔrd geɪm/', N'We played a board game together on Sunday afternoon.', N'https://assets.silaflow.com/vocab/687deae6-489c-4428-9be9-1c4c6bcdbe7c.png', 'NOUN', 'B1'),
    (N'captain', N'đội trưởng', N'/ˈkæptən/', N'Our captain gave the team a short speech before the football match.', N'https://assets.silaflow.com/vocab/10278195-edc2-48d3-b205-000edcad5cc5.png', 'NOUN', 'B1'),
    (N'challenge', N'thách đấu', N'/ˈʧælənʤ/', N'My brother challenged me to a chess game after dinner.', N'https://assets.silaflow.com/vocab/90af791f-c942-4f70-b133-a8e9a399f83c-1792745876551.jpg', 'VERB', 'B1'),
    (N'champion', N'nhà vô địch', N'/ˈʧæmpiən/', N'The young swimmer became the school champion after winning every race.', N'https://assets.silaflow.com/vocab/ee62c982-7380-4035-9baa-23d5df560383.png', 'NOUN', 'B1'),
    (N'cheat', N'gian lận', N'/ʧit/', N'He was caught trying to cheat in the card game.', N'https://assets.silaflow.com/vocab/ed6acd29-1a99-4255-be44-bf8a6fb60230.png', 'VERB', 'B1'),
    (N'classical music', N'nhạc cổ điển', N'/ˈklæsɪkəl ˈmjuzɪk/', N'My grandfather listens to classical music while he reads the newspaper.', N'https://assets.silaflow.com/vocab/25ff0b85-2507-4ecb-83de-ef078f24bf49.png', 'NOUN', 'B1'),
    (N'club', N'câu lạc bộ', N'/klʌb/', N'My sister joined the school chess club last month and loves it.', N'https://assets.silaflow.com/vocab/431f57e1-efb0-4ce3-a162-a11ba7ac8c0f.png', 'NOUN', 'B1'),
    (N'coach', N'huấn luyện viên', N'/koʊʧ/', N'Our football coach asked us to practise passing every Saturday morning.', N'https://assets.silaflow.com/vocab/9428dc2d-2d7e-4340-8688-9f295438b154.png', 'NOUN', 'B1'),
    (N'competition', N'cuộc thi', N'/ˌkɑmpəˈtɪʃən/', N'My sister won first prize in the school singing competition last week.', N'https://assets.silaflow.com/vocab/ce986587-5bd0-4c0f-a105-f53ea2b6b655.png', 'NOUN', 'B1'),
    (N'concert', N'buổi hoà nhạc', N'/ˈkɑnsɜrt/', N'We bought tickets for the concert and went with our friends on Saturday.', N'https://assets.silaflow.com/vocab/0189e725-3165-4513-88c4-048750ead155.png', 'NOUN', 'B1'),
    (N'defeat', N'đánh bại', N'/dɪˈfit/', N'Our school team defeated the visitors in the final match.', N'https://assets.silaflow.com/vocab/db3c9f89-84fb-4511-b8b0-1c4518ecff73-1792745876574.jpg', 'VERB', 'B1'),
    (N'entertaining', N'thú vị', N'/ˌɛntərˈteɪnɪŋ/', N'The magician gave a very entertaining show for the children at the party.', N'https://assets.silaflow.com/vocab/bd1c6d1e-8dd0-4cb2-92f5-3d7479bd3bc5.png', 'ADJECTIVE', 'B1'),
    (N'folk music', N'nhạc dân gian', N'/foʊk ˈmjuzɪk/', N'My grandfather plays folk music on his old guitar every Sunday evening.', N'https://assets.silaflow.com/vocab/1e08785d-056d-41f2-b9c9-29c3e767ffd0.png', 'NOUN', 'B1'),
    (N'group', N'ban nhạc', N'/grup/', N'My brother plays the guitar in a rock group at school.', N'https://assets.silaflow.com/vocab/0d1a99f7-b7a3-4a88-9a93-181ac5f3a7e3-1792745876518.jpg', 'NOUN', 'B1'),
    (N'gym', N'phòng tập thể dục', N'/ʤɪm/', N'I go to the gym three times a week after work.', N'https://assets.silaflow.com/vocab/9fee785c-2f63-4dca-a9f4-97b9a307a12d-1792745876567.jpg', 'NOUN', 'B1'),
    (N'have fun', N'vui chơi, giải trí', N'/həv fʌn/', N'The kids always have fun when they play board games together.', N'https://assets.silaflow.com/vocab/690f4839-4c01-45e0-977d-57e716a1029b.png', NULL, 'B1'),
    (N'interest', N'làm cho hứng thú', N'/ˈɪntrəst/', N'Board games have always interested my younger brother and his friends.', N'https://assets.silaflow.com/vocab/eb20a5da-3a53-4526-8323-496b3f6f8f15.png', 'VERB', 'B1'),
    (N'member', N'thành viên', N'/ˈmɛmbər/', N'She became a member of the school chess club last year.', N'https://assets.silaflow.com/vocab/2ec4a823-45cf-4ed1-9fa3-f69cf28727a5-1792745876520.jpg', 'NOUN', 'B1'),
    (N'opponent', N'đối thủ', N'/əˈpoʊnənt/', N'My opponent moved his queen and won the chess game.', N'https://assets.silaflow.com/vocab/d681d510-83cd-4ada-98df-42b16b29084b.png', 'NOUN', 'B1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b1_1 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 2: 03. Fun and games - Part 2 (18 từ, CEFR B1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 2)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 2 – 03. Fun and games - Part 2', N'03. Fun and games - Part 2 — CEFR B1.', @setId_senglish_destination_b1, 2, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b1_2 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 2);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b1_2, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'organize', N'tổ chức', N'/ˈɔrgəˌnaɪz/', N'Our class wants to organize a games night for everyone.', N'https://assets.silaflow.com/vocab/58621d00-9eae-428c-a336-ab176570cd97-1792745876603.jpg', 'VERB', 'B1'),
    (N'pleasure', N'niềm vui', N'/ˈplɛʒər/', N'Reading in the garden gives my grandmother great pleasure.', N'https://assets.silaflow.com/vocab/7fd2259e-80de-4ef9-881b-f6df8f047d13.png', 'NOUN', 'B1'),
    (N'referee', N'trọng tài', N'/ˌrɛfəˈri/', N'The referee stopped the football match because of the heavy rain.', N'https://assets.silaflow.com/vocab/122df3dd-bf3a-4dcc-a6f7-6b5f7f9c1081.png', 'NOUN', 'B1'),
    (N'rhythm', N'nhịp điệu', N'/ˈrɪðəm/', N'The drummer kept a steady rhythm while everyone danced.', N'https://assets.silaflow.com/vocab/f09a109c-e5c3-4c46-9930-3f1b26b76724.png', 'NOUN', 'B1'),
    (N'risk', N'liều, mạo hiểm', N'/rɪsk/', N'Don''t risk your money on a game you don''t understand.', N'https://assets.silaflow.com/vocab/b4f824a6-0ba6-4476-8dcd-ba1d01d77927.png', 'VERB', 'B1'),
    (N'score', N'ghi bàn', N'/skɔr/', N'Our team scored two goals in the last ten minutes.', N'https://assets.silaflow.com/vocab/1b041e89-e210-476f-a0ab-b283b34daabe-1792745876559.jpg', 'VERB', 'B1'),
    (N'support', N'ủng hộ (đội thể thao)', N'/səˈpɔrt/', N'My dad has supported the same football team since he was a boy.', N'https://assets.silaflow.com/vocab/97fe57d1-ea1d-434f-92f8-184dd43d89c0-1792745876552.jpg', 'VERB', 'B1'),
    (N'team', N'đội', N'/tim/', N'Our team won the football match on Saturday afternoon.', N'https://assets.silaflow.com/vocab/b688bf73-13bc-4944-9765-edfb39d36050.png', 'NOUN', 'B1'),
    (N'train', N'tập luyện', N'/treɪn/', N'Our team trains every morning before the big football match.', N'https://assets.silaflow.com/vocab/9ab40ce5-812f-4166-ac87-5e3482d20200-1792745876311.jpg', 'VERB', 'B1'),
    (N'video game', N'trò chơi điện tử', N'/ˈvɪdioʊ geɪm/', N'My brother plays a video game after he finishes his homework.', N'https://assets.silaflow.com/vocab/31678a0b-7056-4410-975b-425bec2d0113.png', 'NOUN', 'B1'),
    (N'carry on', N'tiếp tục', N'/ˈkæri ɑn/', N'We were tired, but we carried on playing the board game.', N'https://assets.silaflow.com/vocab/ca7e91cb-709b-41c4-ab30-381294070dad.png', 'PHRASAL_VERB', 'B1'),
    (N'eat out', N'ăn ngoài', N'/it aʊt/', N'We often eat out on Friday evenings after a long week.', N'https://assets.silaflow.com/vocab/ff89c9da-cc15-47ac-b790-2095b9a4248a.png', 'PHRASAL_VERB', 'B1'),
    (N'give up', N'từ bỏ', N'/gɪv ʌp/', N'Don''t give up when the puzzle gets difficult.', N'https://assets.silaflow.com/vocab/3f4dfb77-b363-4a57-b4c3-805d0352b06c.png', 'PHRASAL_VERB', 'B1'),
    (N'join in', N'tham gia vào', N'/ʤɔɪn ɪn/', N'The children were playing tag, so Tom ran over to join in.', N'https://assets.silaflow.com/vocab/61e5fe71-38da-4162-a5c9-f5e51ec5bfa2.png', 'PHRASAL_VERB', 'B1'),
    (N'send off', N'đuỗi ra khỏi trận đấu', N'/sɛnd ɔf/', N'The referee will send off any player who hits another player.', N'https://assets.silaflow.com/vocab/86a2f3bf-eed6-4f9b-9e7d-120fc424c849.png', 'PHRASAL_VERB', 'B1'),
    (N'take up', N'bắt đầu (một sở thích)', N'/teɪk ʌp/', N'My sister took up painting last year and now she loves it.', N'https://assets.silaflow.com/vocab/bd0705ce-6f4e-4ddd-8cc7-424c77b46daa.png', 'PHRASAL_VERB', 'B1'),
    (N'turn down', N'vặn nhỏ tiếng', N'/tɜrn daʊn/', N'Please turn down the music because the baby is sleeping.', N'https://assets.silaflow.com/vocab/e7103236-baf5-44ed-a28c-f157ab9051fa.png', 'PHRASAL_VERB', 'B1'),
    (N'turn up', N'tăng âm lượng', N'/tɜrn ʌp/', N'Could you turn up the music? I can''t hear it.', N'https://assets.silaflow.com/vocab/e7b8839e-5fc9-4a3c-90e4-00cd37873ff0.png', 'PHRASAL_VERB', 'B1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b1_2 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 3: 06. Learning and doing - Part 1 (20 từ, CEFR B1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 3)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 3 – 06. Learning and doing - Part 1', N'06. Learning and doing - Part 1 — CEFR B1.', @setId_senglish_destination_b1, 3, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b1_3 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 3);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b1_3, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'achieve', N'đạt được, giành được', N'/əˈʧiv/', N'She worked hard to achieve her goal of passing the exam.', N'https://assets.silaflow.com/vocab/7b6bd7f6-bab5-4652-82ae-2dac3ffb7166.png', 'VERB', 'B1'),
    (N'brain', N'não', N'/breɪn/', N'Doctors use a scan to check how the brain is working.', N'https://assets.silaflow.com/vocab/cea6829f-d563-4f67-87db-921ccff1a0bd.png', 'NOUN', 'B1'),
    (N'clever', N'thông minh', N'/ˈklɛvər/', N'She is a clever student who solves hard maths problems quickly.', N'https://assets.silaflow.com/vocab/088f5384-3b00-42fc-bb3c-0418e99e61cd.png', 'ADJECTIVE', 'B1'),
    (N'concentrate', N'tập trung', N'/ˈkɑnsənˌtreɪt/', N'I can''t concentrate when the music is too loud.', N'https://assets.silaflow.com/vocab/e24f7693-6e8d-48bc-961a-72d21d219c93.png', 'VERB', 'B1'),
    (N'consider', N'xem xét', N'/kənˈsɪdər/', N'She is considering studying abroad next year after she finishes school.', N'https://assets.silaflow.com/vocab/e1fa7499-4167-46d4-95cd-a06ebd464926.png', 'VERB', 'B1'),
    (N'course', N'khoá học', N'/kɔrs/', N'She is taking a cooking course at the community center this spring.', N'https://assets.silaflow.com/vocab/3b988c11-3508-4c3c-9199-24f52ed3e6d7.png', 'NOUN', 'B1'),
    (N'degree', N'bằng đại học, học vị', N'/dɪˈgri/', N'After four years of study, she finally got her degree in biology.', N'https://assets.silaflow.com/vocab/3b5e318b-598c-43b9-b205-155054c44969-1792745876609.jpg', 'NOUN', 'B1'),
    (N'experience', N'trải nghiệm', N'/ɪkˈspɪriəns/', N'I''d love to experience living in another country for a year.', N'https://assets.silaflow.com/vocab/c209f503-e493-4e38-84c4-f9594f191855-1792745876628.jpg', 'VERB', 'B1'),
    (N'expert', N'chuyên gia', N'/ˈɛkspərt/', N'My uncle is a computer expert and fixes laptops for the whole family.', N'https://assets.silaflow.com/vocab/6fd1e57d-c713-473d-8745-8367ed4dd980-1792745876627.jpg', 'NOUN', 'B1'),
    (N'fail', N'trượt', N'/feɪl/', N'Many students fail the driving test the first time.', N'https://assets.silaflow.com/vocab/647d9d07-c7b7-4360-bc78-caeb6bfd5648-1792745876656.jpg', 'VERB', 'B1'),
    (N'guess', N'đoán', N'/gɛs/', N'Can you guess what is inside the box?', N'https://assets.silaflow.com/vocab/3fab87ee-4013-4fa9-bd50-142c48652bb9.png', 'VERB', 'B1'),
    (N'hesitate', N'ngập ngừng, do dự', N'/ˈhɛzəˌteɪt/', N'Don''t hesitate to ask me if you need any help.', N'https://assets.silaflow.com/vocab/cf93ef87-deff-4ee3-a566-cd13cc6097ba.png', 'VERB', 'B1'),
    (N'instruction', N'sự hướng dẫn', N'/ɪnˈstrʌkʃən/', N'Please read the instructions carefully before you use the washing machine.', N'https://assets.silaflow.com/vocab/8f9f2ae7-375f-4580-a59e-d37b75950332.png', 'NOUN', 'B1'),
    (N'make progress', N'tiến bộ', N'/meɪk ˈprɑˌgrɛs/', N'If you practise every day, you will make progress in English.', N'https://assets.silaflow.com/vocab/f3bce0d5-aa30-4813-bc21-6694dcab116a.png', NULL, 'B1'),
    (N'make sure', N'đảm bảo, chắc chắn rằng', N'/meɪk ʃʊr/', N'Please make sure you lock the door before you leave.', N'https://assets.silaflow.com/vocab/cf3d6304-6ded-4af5-a42a-bbafed1be32e-1792745876610.jpg', NULL, 'B1'),
    (N'mark', N'chấm điểm', N'/mɑrk/', N'The teacher marks our homework every Friday evening.', N'https://assets.silaflow.com/vocab/3be4390b-ef84-4be8-825a-45a994700d74.png', 'VERB', 'B1'),
    (N'mental', N'thuộc về trí óc', N'/ˈmɛntəl/', N'Doing puzzles every day is good mental exercise for your brain.', N'https://assets.silaflow.com/vocab/7e8b3f8b-9b53-4284-8a30-cd73a12ee524.png', 'ADJECTIVE', 'B1'),
    (N'pass', N'vượt qua, đậu', N'/pæs/', N'If you study hard, you will pass the exam.', N'https://assets.silaflow.com/vocab/41e25fae-662c-4863-9ad9-06344f35732c-1792745876612.jpg', 'VERB', 'B1'),
    (N'qualification', N'chứng chỉ, văn bằng', N'/ˌkwɑləfəˈkeɪʃən/', N'She needs a teaching qualification to work at this school.', N'https://assets.silaflow.com/vocab/7ac56adb-5548-4ee4-b310-3588050bb411.png', 'NOUN', 'B1'),
    (N'remind', N'nhắc', N'/riˈmaɪnd/', N'Please remind me to call the dentist tomorrow morning.', N'https://assets.silaflow.com/vocab/ae10f52a-60a4-4610-876a-70ffcc520342-1792745876672.jpg', 'VERB', 'B1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b1_3 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 4: 06. Learning and doing - Part 2 (18 từ, CEFR B1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 4)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 4 – 06. Learning and doing - Part 2', N'06. Learning and doing - Part 2 — CEFR B1.', @setId_senglish_destination_b1, 4, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b1_4 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 4);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b1_4, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'report', N'bài báo cáo', N'/rɪˈpɔrt/', N'Each student must hand in a short report on the science project.', N'https://assets.silaflow.com/vocab/8bdab50a-c866-438d-b47f-8332ddec7bc3-1792745876634.jpg', 'NOUN', 'B1'),
    (N'revise', N'ôn tập', N'/rɪˈvaɪz/', N'I need to revise my notes tonight before the math exam.', N'https://assets.silaflow.com/vocab/5b030bb3-f49e-4114-8156-94adb30a2070.png', 'VERB', 'B1'),
    (N'search', N'tìm kiếm', N'/sɜrʧ/', N'I searched the whole house for my keys but couldn''t find them.', N'https://assets.silaflow.com/vocab/adbaa2ae-0c76-4b18-9a6b-b608ec9db624.png', 'VERB', 'B1'),
    (N'skill', N'kỹ năng', N'/skɪl/', N'Playing the piano well takes a lot of skill and practice.', N'https://assets.silaflow.com/vocab/2f360714-a480-42d7-9429-407053ba7733.png', 'NOUN', 'B1'),
    (N'smart', N'thông minh', N'/smɑrt/', N'My sister is so smart that she finishes her homework in minutes.', N'https://assets.silaflow.com/vocab/da37a383-ffc7-4616-ae28-a3c94bbe1cc7.png', 'ADJECTIVE', 'B1'),
    (N'subject', N'môn học', N'/ˈsʌbʤɪkt/', N'Maths is my favourite subject at school because the teacher is so kind.', N'https://assets.silaflow.com/vocab/babd1606-e748-44dc-9dd4-cbe7e20df9ea-1792745876737.jpg', 'NOUN', 'B1'),
    (N'take an exam', N'làm bài kiểm tra', N'/teɪk ən ɪgˈzæm/', N'She will take an exam at the end of the school year.', N'https://assets.silaflow.com/vocab/62e9c96d-f6bb-435c-b9f4-ac04494b0a1c.png', NULL, 'B1'),
    (N'talented', N'có tài, có khiếu', N'/ˈtæləntəd/', N'My sister is a talented painter and she sells her pictures.', N'https://assets.silaflow.com/vocab/28183102-fa94-45f4-b5e1-e6b8eed02828.png', 'ADJECTIVE', 'B1'),
    (N'term', N'học kỳ', N'/tɜrm/', N'Our school holidays end next week, and the new term starts on Monday.', N'https://assets.silaflow.com/vocab/f95e8884-40d2-40ab-993d-bf73a6396bbd-1792745876655.jpg', 'NOUN', 'B1'),
    (N'wonder', N'tự hỏi', N'/ˈwʌndər/', N'I wonder what time the museum opens on Sundays.', N'https://assets.silaflow.com/vocab/735d78ed-6055-4496-9d81-d652ef88ac34.png', 'VERB', 'B1'),
    (N'cross out', N'gạch đi', N'/krɔs aʊt/', N'Please cross out any wrong answers and write the correct ones.', N'https://assets.silaflow.com/vocab/a315afac-8742-46c2-98f8-aaa56868ad10.png', 'PHRASAL_VERB', 'B1'),
    (N'look up', N'tra cứu', N'/lʊk ʌp/', N'If you don''t know the word, look it up in a dictionary.', N'https://assets.silaflow.com/vocab/1ac440a3-2499-44bb-b1d3-6f7da83889f9.png', 'PHRASAL_VERB', 'B1'),
    (N'point out', N'chỉ ra', N'/pɔɪnt aʊt/', N'My teacher pointed out a mistake in my homework yesterday.', N'https://assets.silaflow.com/vocab/20bf7c00-0abe-404a-998c-3bbdda2e6f55.png', 'PHRASAL_VERB', 'B1'),
    (N'read out', N'đọc to', N'/rid aʊt/', N'The teacher read out the test results to the whole class.', N'https://assets.silaflow.com/vocab/94129fbc-3a08-43ab-874c-7bfd2e6df229.png', 'PHRASAL_VERB', 'B1'),
    (N'rip up', N'xé', N'/rɪp ʌp/', N'She decided to rip up the old letter and throw it away.', N'https://assets.silaflow.com/vocab/8b0165d8-eef4-498a-9cb2-308c8d19fe46.png', 'PHRASAL_VERB', 'B1'),
    (N'rub out', N'tẩy, xoá', N'/rʌb aʊt/', N'Please rub out the wrong answer and write the correct one.', N'https://assets.silaflow.com/vocab/2a0275aa-b784-40f7-b88f-a5dac86e5bf3.png', 'PHRASAL_VERB', 'B1'),
    (N'turn over', N'lật lại', N'/tɜrn ˈoʊvər/', N'Please turn over the page and read the next question.', N'https://assets.silaflow.com/vocab/de43e4f3-b294-4add-85c0-99c804cb9a09.png', 'PHRASAL_VERB', 'B1'),
    (N'write down', N'viết ra, ghi lại', N'/raɪt daʊn/', N'Please write down the homework before you leave the classroom.', N'https://assets.silaflow.com/vocab/c271220d-7aa2-41d2-a852-410938568a82.png', 'PHRASAL_VERB', 'B1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b1_4 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 5: 09. Coming and going - Part 1 (20 từ, CEFR B1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 5)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 5 – 09. Coming and going - Part 1', N'09. Coming and going - Part 1 — CEFR B1.', @setId_senglish_destination_b1, 5, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b1_5 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 5);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b1_5, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'abroad', N'ở nước ngoài, ra nước ngoài', N'/əˈbrɔd/', N'She wants to study abroad after finishing high school.', N'https://assets.silaflow.com/vocab/6ada5814-c7cb-47e3-a08b-f52aa56031b0.png', 'ADVERB', 'B1'),
    (N'accommodation', N'chỗ ở', N'/əˌkɑməˈdeɪʃən/', N'We booked accommodation near the beach for our week-long holiday.', N'https://assets.silaflow.com/vocab/9f81e009-66cd-4ede-96ea-23ec0f60e0a6-1792745876311.jpg', 'NOUN', 'B1'),
    (N'book', N'đặt trước', N'/bʊk/', N'We need to book a hotel before our trip to Da Nang.', N'https://assets.silaflow.com/vocab/cb310e10-dfc9-4206-8b46-0cfddfdf6649.png', 'VERB', 'B1'),
    (N'break', N'thời gian nghỉ giữa giờ', N'/breɪk/', N'We had a short break for coffee before the next lesson.', N'https://assets.silaflow.com/vocab/f49143e3-5bd6-4678-a834-c25beb5fedae.png', 'NOUN', 'B1'),
    (N'cancel', N'huỷ bỏ', N'/ˈkænsəl/', N'The airline had to cancel our flight because of the storm.', N'https://assets.silaflow.com/vocab/fbb3795d-60a2-410e-86b3-63e4069028a7.png', 'VERB', 'B1'),
    (N'catch', N'bắt (xe, tàu)', N'/kæʧ/', N'We need to catch the bus at eight to get to school.', N'https://assets.silaflow.com/vocab/2a912728-36bd-4be8-9d3c-99ce4351d0ce-1792745876685.jpg', 'VERB', 'B1'),
    (N'coach', N'xe khách', N'/koʊʧ/', N'We took the coach from London to Edinburgh last summer.', N'https://assets.silaflow.com/vocab/e9bd1d3c-9d62-4571-9e3a-af9f5ea69ffb-1792745876676.jpg', 'NOUN', 'B1'),
    (N'convenient', N'thuận tiện', N'/kənˈvinjənt/', N'The bus stop is convenient because it is right near my house.', N'https://assets.silaflow.com/vocab/4aaeba3d-66e5-4d47-a784-af042f31cea9-1792745876675.jpg', 'ADJECTIVE', 'B1'),
    (N'crash', N'đâm vào', N'/kræʃ/', N'The driver lost control and the car crashed into a wall.', N'https://assets.silaflow.com/vocab/f23174e1-c869-4cbc-be28-e0ae206e40ba.png', 'VERB', 'B1'),
    (N'crowded', N'đông đúc', N'/ˈkraʊdəd/', N'The bus was so crowded that we had to stand.', N'https://assets.silaflow.com/vocab/ef781ac1-f100-4ac7-a0fd-0f59f851d05d.png', 'ADJECTIVE', 'B1'),
    (N'cruise', N'chuyến du ngoạn bằng tàu biển', N'/kruz/', N'My parents are going on a cruise around the Mediterranean next summer.', N'https://assets.silaflow.com/vocab/1219a48d-4fa3-4468-b07c-f9c57a1fbc18.png', 'NOUN', 'B1'),
    (N'delay', N'trì hoãn', N'/dɪˈleɪ/', N'Heavy rain delayed our flight by two hours.', N'https://assets.silaflow.com/vocab/39e60754-c8c5-44fa-9a9c-61c08f17b18c-1792745876735.jpg', 'VERB', 'B1'),
    (N'destination', N'nơi đến', N'/ˌdɛstəˈneɪʃən/', N'Our final destination was a quiet beach town by the sea.', N'https://assets.silaflow.com/vocab/a812d77e-f44c-4616-8e05-d291d1300728.png', 'NOUN', 'B1'),
    (N'ferry', N'phà', N'/ˈfɛri/', N'We took the ferry across the river to get to the city.', N'https://assets.silaflow.com/vocab/3fd497a6-76b4-42c1-94c5-c751e4c707a1.png', 'NOUN', 'B1'),
    (N'flight', N'chuyến bay', N'/flaɪt/', N'Our flight to Da Nang leaves at seven tomorrow morning.', N'https://assets.silaflow.com/vocab/66bce195-93ac-4279-ba0e-79576474650a.png', 'NOUN', 'B1'),
    (N'foreign', N'nước ngoài', N'/ˈfɔrən/', N'She wants to work in a foreign country next year.', N'https://assets.silaflow.com/vocab/583bac2e-e510-425d-be46-7a2dba5c264a.png', 'ADJECTIVE', 'B1'),
    (N'harbor', N'bến cảng', N'/ˈhɑrbər/', N'We watched the fishing boats come back to the harbor at sunset.', N'https://assets.silaflow.com/vocab/e8e239cd-2845-48ee-9293-216ccf49fbde.png', 'NOUN', 'B1'),
    (N'journey', N'hành trình', N'/ˈʤɜrni/', N'The journey from Hanoi to Hue by train takes about thirteen hours.', N'https://assets.silaflow.com/vocab/d89f2f8c-f380-420a-976b-c8a4c9793a00.png', 'NOUN', 'B1'),
    (N'luggage', N'hành lý', N'/ˈlʌgəʤ/', N'The airline lost our luggage on the way to Hanoi.', N'https://assets.silaflow.com/vocab/6a275a76-130c-4887-9aed-782a48f90471.png', 'NOUN', 'B1'),
    (N'nearby', N'gần đó', N'/ˈnɪrˈbaɪ/', N'We stopped at a nearby cafe to rest after the long walk.', N'https://assets.silaflow.com/vocab/62ed8011-0532-48e9-8f04-ce7e92c54d0c.png', 'ADJECTIVE', 'B1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b1_5 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 6: 09. Coming and going - Part 2 (18 từ, CEFR B1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 6)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 6 – 09. Coming and going - Part 2', N'09. Coming and going - Part 2 — CEFR B1.', @setId_senglish_destination_b1, 6, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b1_6 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 6);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b1_6, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'pack', N'đóng gói hành lý', N'/pæk/', N'I need to pack my bag before we leave for the airport.', N'https://assets.silaflow.com/vocab/cefaeb4d-b866-4450-a6b4-2275b159a536.png', 'VERB', 'B1'),
    (N'passport', N'hộ chiếu', N'/ˈpæˌspɔrt/', N'Don''t forget to bring your passport to the airport tomorrow morning.', N'https://assets.silaflow.com/vocab/355faab8-4bc8-4ecb-bb8e-70ce28f5f397.png', 'NOUN', 'B1'),
    (N'platform', N'sân ga', N'/ˈplætˌfɔrm/', N'We waited on the platform until the train finally arrived.', N'https://assets.silaflow.com/vocab/3beef5ad-135d-4326-867f-1c89f7ccc35c.png', 'NOUN', 'B1'),
    (N'public transport', N'phương tiện giao thông công cộng', N'/ˈpʌblɪk ˈtrænspɔrt/', N'I take public transport to work because parking in the city is expensive.', N'https://assets.silaflow.com/vocab/23927009-e38d-48ef-9bf7-2962c4ac5e45.png', 'NOUN', 'B1'),
    (N'reach', N'đến, tới nơi', N'/riʧ/', N'We hope to reach the hotel before it gets dark.', N'https://assets.silaflow.com/vocab/b383019d-535f-4a1e-9f99-7d4a8dc148bf-1792745876682.jpg', 'VERB', 'B1'),
    (N'resort', N'khu nghỉ mát', N'/rɪˈzɔrt/', N'We booked a week at a beach resort with a big pool.', N'https://assets.silaflow.com/vocab/d41c0e8d-b9e5-4e31-995c-43754df4c45b.png', 'NOUN', 'B1'),
    (N'souvenir', N'đồ lưu niệm', N'/ˌsuvəˈnɪr/', N'I bought a small souvenir for my mother at the airport shop.', N'https://assets.silaflow.com/vocab/5235f459-e7c5-40e4-ab25-117072466b6a.png', 'NOUN', 'B1'),
    (N'traffic', N'giao thông', N'/ˈtræfɪk/', N'We were late because the traffic was very heavy this morning.', N'https://assets.silaflow.com/vocab/5629617a-9fe0-4bd7-a255-94f211af1900.png', 'NOUN', 'B1'),
    (N'trip', N'chuyến đi', N'/trɪp/', N'We took a short trip to the beach last weekend.', N'https://assets.silaflow.com/vocab/cffcfada-3583-444f-bb77-5f3581b06ff6-1792745876716.jpg', 'NOUN', 'B1'),
    (N'vehicle', N'phương tiện giao thông', N'/ˈvihɪkəl/', N'Only vehicles with a special permit can enter this part of the city.', N'https://assets.silaflow.com/vocab/74ec761d-e90c-4f07-9f5b-ef4a500bae3d.png', 'NOUN', 'B1'),
    (N'get into', N'lên xe', N'/gɛt ˈɪntu/', N'Please get into the car and fasten your seat belt.', N'https://assets.silaflow.com/vocab/1a07d37d-fea8-4970-93db-a95cd8692ed1.png', 'PHRASAL_VERB', 'B1'),
    (N'get off', N'xuống (xe)', N'/gɛt ɔf/', N'Please get off the train at the next station.', N'https://assets.silaflow.com/vocab/4a607bb7-d2a5-45c0-9e61-8e7004def704.png', 'PHRASAL_VERB', 'B1'),
    (N'get on(to)', N'lên xe', N'/gɛt ɑn(tu)/', N'Please get on the bus quickly because it leaves in two minutes.', N'https://assets.silaflow.com/vocab/517766b0-007b-4e2b-b24b-7c5ca90bcf6c.png', 'PHRASAL_VERB', 'B1'),
    (N'get out (of)', N'ra khỏi, rời khỏi', N'/gɛt aʊt (ʌv)/', N'Please get out of the car when we arrive at school.', N'https://assets.silaflow.com/vocab/10e13980-40ce-4fa2-af8b-fb1a565a72b3.png', 'PHRASAL_VERB', 'B1'),
    (N'go away', N'đi chỗ khác', N'/goʊ əˈweɪ/', N'The dog kept barking until the stranger finally went away.', N'https://assets.silaflow.com/vocab/200e9154-540d-4337-95bc-bc9e1639d5bb.png', 'PHRASAL_VERB', 'B1'),
    (N'go back (to)', N'quay lại', N'/goʊ bæk (tu)/', N'We want to go back to the beach next summer.', N'https://assets.silaflow.com/vocab/7ab6a00b-4c5e-45ed-b3f5-7d1b6fea9a8f.png', 'PHRASAL_VERB', 'B1'),
    (N'set off', N'khởi hành', N'/sɛt ɔf/', N'We set off for the beach at seven this morning.', N'https://assets.silaflow.com/vocab/dcd1a76c-ed79-4b54-890f-6a9730ba6401.png', 'PHRASAL_VERB', 'B1'),
    (N'take off', N'cất cánh', N'/teɪk ɔf/', N'Our plane will take off in ten minutes, so please sit down.', N'https://assets.silaflow.com/vocab/c6332cb6-f104-4cc1-9eba-a7020e1d7b99.png', 'PHRASAL_VERB', 'B1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b1_6 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 7: 12. Friends and relations - Part 1 (20 từ, CEFR B1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 7)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 7 – 12. Friends and relations - Part 1', N'12. Friends and relations - Part 1 — CEFR B1.', @setId_senglish_destination_b1, 7, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b1_7 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 7);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b1_7, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'apologize', N'xin lỗi', N'/əˈpɑləˌʤaɪz/', N'He should apologize to his friend for forgetting her birthday.', N'https://assets.silaflow.com/vocab/50eb96dd-d070-491f-b02d-dc5ad2c299d5.png', 'VERB', 'B1'),
    (N'boyfriend', N'bạn trai', N'/ˈbɔɪˌfrɛnd/', N'My sister is having dinner with her boyfriend tonight.', N'https://assets.silaflow.com/vocab/703d9ddf-6de3-4dc2-b7c6-66be827dbc4e.png', 'NOUN', 'B1'),
    (N'close', N'gần gũi, thân thiết', N'/kloʊs/', N'She is very close to her cousins and sees them every week.', N'https://assets.silaflow.com/vocab/e040d55f-ab8a-43e7-ba8b-fc142e74b54e.png', 'ADJECTIVE', 'B1'),
    (N'confident', N'tự tin', N'/ˈkɑnfədənt/', N'She felt confident before her first day at the new school.', N'https://assets.silaflow.com/vocab/7ffcc311-3d8a-4feb-9201-7fb7c9c5c7e2.png', 'ADJECTIVE', 'B1'),
    (N'cool', N'bình tĩnh', N'/kul/', N'Stay cool when your friends argue, and don''t take sides.', N'https://assets.silaflow.com/vocab/4db38b54-454d-4bed-93c9-bdf1f224e3ea-1792745876686.jpg', 'ADJECTIVE', 'B1'),
    (N'couple', N'cặp đôi', N'/ˈkʌpəl/', N'The young couple held hands and walked along the beach.', N'https://assets.silaflow.com/vocab/04bde8ae-3555-456e-a75b-020b6f114e8c-1792745876743.jpg', 'NOUN', 'B1'),
    (N'decorate', N'trang trí', N'/ˈdɛkəˌreɪt/', N'We decorated the living room with balloons for her birthday party.', N'https://assets.silaflow.com/vocab/ab2288f3-d082-4d1f-9479-cb302ad64431.png', 'VERB', 'B1'),
    (N'defend', N'bênh vực', N'/dɪˈfɛnd/', N'She always defends her little brother when other kids tease him.', N'https://assets.silaflow.com/vocab/c5df6935-7723-4a38-92d7-9ad8f07eebd0-1792745876738.jpg', 'VERB', 'B1'),
    (N'divorced', N'đã ly hôn', N'/dɪˈvɔrst/', N'My uncle is divorced and lives alone near the city centre.', N'https://assets.silaflow.com/vocab/0ab773ab-b96e-45f1-953d-a1415560f35f-1792745876730.jpg', 'ADJECTIVE', 'B1'),
    (N'flat', N'căn hộ (chung cư)', N'/flæt/', N'My best friend lives in a small flat near the city center.', N'https://assets.silaflow.com/vocab/c764564d-f70e-43d0-b58d-8cf11d69a704-1792745876309.jpg', 'NOUN', 'B1'),
    (N'generous', N'hào phóng', N'/ˈʤɛnərəs/', N'My uncle is very generous and always buys gifts for everyone.', N'https://assets.silaflow.com/vocab/1fa52ac9-92fd-4922-a1a2-118dc9576458.png', 'ADJECTIVE', 'B1'),
    (N'girlfriend', N'bạn gái', N'/ˈgɜrlˌfrɛnd/', N'He is taking his girlfriend to the cinema tonight.', N'https://assets.silaflow.com/vocab/8ed9ac85-8c80-40dc-a3e4-f77ef02e51dd.png', 'NOUN', 'B1'),
    (N'grateful', N'biết ơn', N'/ˈgreɪtfəl/', N'I''m really grateful to my friends for helping me move house.', N'https://assets.silaflow.com/vocab/49f99479-1d4e-401f-9b57-08e4d79c9932.png', 'ADJECTIVE', 'B1'),
    (N'guest', N'vị khách', N'/gɛst/', N'We invited ten guests to our house for dinner on Saturday.', N'https://assets.silaflow.com/vocab/bacc402f-d8c6-443a-914a-65aae55b36ec.png', 'NOUN', 'B1'),
    (N'independent', N'độc lập, tự lập', N'/ˌɪndɪˈpɛndənt/', N'My sister is very independent and lives on her own.', N'https://assets.silaflow.com/vocab/99bd86e3-9a8b-4798-9969-23af7928eb44-1792745876760.jpg', 'ADJECTIVE', 'B1'),
    (N'introduce', N'giới thiệu', N'/ˌɪntrəˈdus/', N'Let me introduce my sister to my new classmate.', N'https://assets.silaflow.com/vocab/908e9a85-f573-4fe2-b0d1-7ad50d508990.png', 'VERB', 'B1'),
    (N'loving', N'yêu thương, giàu tình cảm', N'/ˈlʌvɪŋ/', N'She grew up in a loving family with two sisters.', N'https://assets.silaflow.com/vocab/e797e128-84e0-413d-b255-3dc80b7757d5.png', 'ADJECTIVE', 'B1'),
    (N'loyal', N'trung thành', N'/ˈlɔɪəl/', N'My best friend stayed loyal to me during difficult times.', N'https://assets.silaflow.com/vocab/c184778a-1433-432b-ae66-de56adeee556.png', 'ADJECTIVE', 'B1'),
    (N'mood', N'tâm trạng', N'/mud/', N'My sister is in a bad mood because she lost her phone.', N'https://assets.silaflow.com/vocab/dda1bf91-7d72-42d3-b62a-427ad99a4e38.png', 'NOUN', 'B1'),
    (N'neighborhood', N'khu phố', N'/ˈneɪbərˌhʊd/', N'Our neighborhood has a small park where children play after school.', N'https://assets.silaflow.com/vocab/31f61243-8ea6-43cd-b191-0dfbece380dc.png', 'NOUN', 'B1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b1_7 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 8: 12. Friends and relations - Part 2 (18 từ, CEFR B1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 8)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 8 – 12. Friends and relations - Part 2', N'12. Friends and relations - Part 2 — CEFR B1.', @setId_senglish_destination_b1, 8, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b1_8 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 8);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b1_8, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'ordinary', N'bình thường', N'/ˈɔrdəˌnɛri/', N'She is just an ordinary girl who loves spending time with her friends.', N'https://assets.silaflow.com/vocab/3e865b62-1204-4103-b4e3-0ca870bd4208.png', 'ADJECTIVE', 'B1'),
    (N'patient', N'kiên nhẫn', N'/ˈpeɪʃənt/', N'Our teacher is always patient when students make mistakes.', N'https://assets.silaflow.com/vocab/19093214-5ca9-4e92-86ad-c11a5cbca34f-1792745876780.jpg', 'ADJECTIVE', 'B1'),
    (N'private', N'riêng tư', N'/ˈpraɪvət/', N'She is a private person and rarely talks about her family.', N'https://assets.silaflow.com/vocab/713fe645-cbd1-4b77-8543-c577baca309e-1792745876768.jpg', 'ADJECTIVE', 'B1'),
    (N'recognize', N'nhận ra', N'/ˈrɛkəgˌnaɪz/', N'I didn''t recognize my old friend with his new haircut.', N'https://assets.silaflow.com/vocab/80a76532-d6aa-4566-978f-98ac0e1505aa.png', 'VERB', 'B1'),
    (N'relation', N'họ hàng', N'/riˈleɪʃən/', N'Many of my relations live in the countryside and visit us every summer.', N'https://assets.silaflow.com/vocab/4b706328-32c0-4698-9e3f-8ac69c92d40d-1792745876783.jpg', 'NOUN', 'B1'),
    (N'rent', N'thuê', N'/rɛnt/', N'My cousin rents a small flat near the city center.', N'https://assets.silaflow.com/vocab/1ba5bea8-e764-4cbe-8422-f7f4586d8ef9.png', 'VERB', 'B1'),
    (N'respect', N'tôn trọng', N'/rɪˈspɛkt/', N'Children should respect their grandparents and listen to their advice.', N'https://assets.silaflow.com/vocab/34a49679-15fe-4b06-9b18-e4391885bef4.png', 'VERB', 'B1'),
    (N'single', N'độc thân', N'/ˈsɪŋgəl/', N'My cousin is still single, but he wants to get married someday.', N'https://assets.silaflow.com/vocab/1852955a-ce05-485f-9323-f983ed0448eb-1792745876790.jpg', 'ADJECTIVE', 'B1'),
    (N'stranger', N'người lạ', N'/ˈstreɪnʤər/', N'My mother told me not to talk to strangers online.', N'https://assets.silaflow.com/vocab/10b4f8b3-1ffa-4583-8cfb-4ed054e0aa87-1792745876788.jpg', 'NOUN', 'B1'),
    (N'trust', N'tin tưởng', N'/trʌst/', N'I trust my best friend because she never breaks a promise.', N'https://assets.silaflow.com/vocab/3b79d79e-bd4f-4b6f-acb3-ef2e3b1de799.png', 'VERB', 'B1'),
    (N'bring up', N'nuôi lớn', N'/brɪŋ ʌp/', N'My grandparents brought up five children in a small village.', N'https://assets.silaflow.com/vocab/868ae9d9-9958-4290-b75c-23ac5f09311a-1792745876798.jpg', 'PHRASAL_VERB', 'B1'),
    (N'fall out (with)', N'cãi nhau, giận nhau', N'/fɔl aʊt (wɪð)/', N'She fell out with her best friend over a silly joke.', N'https://assets.silaflow.com/vocab/d9432a03-ff7e-47ec-aaa2-b3bbae0235db.png', 'PHRASAL_VERB', 'B1'),
    (N'get on (with)', N'hoà đồng', N'/gɛt ɑn (wɪð)/', N'I get on with my new classmates really well.', N'https://assets.silaflow.com/vocab/4e45de22-bff7-46bc-8406-9a8a9986e30f.png', 'PHRASAL_VERB', 'B1'),
    (N'go out with', N'hẹn hò', N'/goʊ aʊt wɪð/', N'She has been going out with Tom for two years.', N'https://assets.silaflow.com/vocab/8b12bab5-e490-4f8b-a5d1-7ee0a7757c15.png', 'PHRASAL_VERB', 'B1'),
    (N'grow up', N'lớn lên', N'/groʊ ʌp/', N'She grew up in a small town near the sea.', N'https://assets.silaflow.com/vocab/5c0698e0-109e-43e5-ad8a-f6cf820e94ab.png', 'PHRASAL_VERB', 'B1'),
    (N'let down', N'làm thất vọng', N'/lɛt daʊn/', N'Please don''t let me down; I''m counting on you to be there.', N'https://assets.silaflow.com/vocab/1399fcc5-20a9-426a-a7a9-a58444716ea1.png', 'PHRASAL_VERB', 'B1'),
    (N'look after', N'chăm sóc', N'/lʊk ˈæftər/', N'My sister looks after her neighbour''s children on Saturday mornings.', N'https://assets.silaflow.com/vocab/68c89c98-faf9-485a-b792-271db6540b52.png', 'PHRASAL_VERB', 'B1'),
    (N'split up', N'chia tay', N'/splɪt ʌp/', N'My cousin and her boyfriend split up after three years together.', N'https://assets.silaflow.com/vocab/96d7ba89-d349-482b-b52f-b55dbee7f870.png', 'PHRASAL_VERB', 'B1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b1_8 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 9: 15. Buying and selling - Part 1 (15 từ, CEFR B1) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 9)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 9 – 15. Buying and selling - Part 1', N'15. Buying and selling - Part 1 — CEFR B1.', @setId_senglish_destination_b1, 9, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b1_9 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b1 AND display_order = 9);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b1_9, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'advertisement', N'quảng cáo', N'/ədˈvɜrtəzmənt/', N'We saw an advertisement for a new phone on TV last night.', N'https://assets.silaflow.com/vocab/da213ea5-eab5-4508-acbc-8e33b1852c2d.png', 'NOUN', 'B1'),
    (N'afford', N'có đủ khả năng chi trả', N'/əˈfɔrd/', N'We can''t afford a new car this year.', N'https://assets.silaflow.com/vocab/9f7a99a9-8a01-4029-8924-8cc25c4c47cd.png', 'VERB', 'B1'),
    (N'bargain', N'món hời', N'/ˈbɑrgən/', N'I found a real bargain at the market: a coat for ten dollars.', N'https://assets.silaflow.com/vocab/1b912844-d2e2-4848-bdc9-65dcd11317cc.png', 'NOUN', 'B1'),
    (N'brand', N'nhãn hiệu', N'/brænd/', N'This shop sells several different brands of coffee at low prices.', N'https://assets.silaflow.com/vocab/b2a9aabd-8c89-4700-bea6-61a036016c1a.png', 'NOUN', 'B1'),
    (N'catalogue', N'ca-ta-lô', N'/ˈkætəˌlɔg/', N'She looked through the catalogue and chose a new lamp for her room.', N'https://assets.silaflow.com/vocab/b68fcff8-add8-4259-b374-8cacff25a2e5.png', 'NOUN', 'B1'),
    (N'change', N'tiền lẻ', N'/ʧeɪnʤ/', N'The cashier gave me my change after I paid for the shirt.', N'https://assets.silaflow.com/vocab/80b4d102-c05a-4602-9277-a351a2cfd573-1792745876804.jpg', 'NOUN', 'B1'),
    (N'coin', N'đồng xu', N'/kɔɪn/', N'I paid for the parking with a coin from my pocket.', N'https://assets.silaflow.com/vocab/6fc0663e-5b42-437f-81b7-bff263f49f42.png', 'NOUN', 'B1'),
    (N'cost', N'có giá', N'/kɑst/', N'A cup of coffee costs about three dollars at this café.', N'https://assets.silaflow.com/vocab/bae459da-f2b2-45fb-8d36-e7b42d7ee3cb.png', 'VERB', 'B1'),
    (N'customer', N'khách hàng', N'/ˈkʌstəmər/', N'The customer paid for the bread and thanked the baker.', N'https://assets.silaflow.com/vocab/9c687d8d-3b47-4278-8c14-532897b7fb30.png', 'NOUN', 'B1'),
    (N'debt', N'khoản nợ', N'/dɛt/', N'After losing his job, he had a large debt to pay.', N'https://assets.silaflow.com/vocab/ba9da4c4-ea83-4c86-bdef-5841bad8b3d2.png', 'NOUN', 'B1'),
    (N'demand', N'yêu cầu, đòi hỏi', N'/dɪˈmænd/', N'The customer demanded a refund because the phone did not work.', N'https://assets.silaflow.com/vocab/9612fbb5-4d41-4835-8507-1253f83e077d.png', 'VERB', 'B1'),
    (N'export', N'xuất khẩu', N'/ˈɛkspɔrt/', N'This company exports fresh fruit to many countries in Asia.', N'https://assets.silaflow.com/vocab/c8c348b7-f555-4d21-8385-84650627772a.png', 'VERB', 'B1'),
    (N'fee', N'tiền phí', N'/fi/', N'You must pay a small fee to enter the museum.', N'https://assets.silaflow.com/vocab/ef2f0fa3-73d8-4368-8ed4-7296f4ba107a.png', 'NOUN', 'B1'),
    (N'fortune', N'khoản tiền lớn', N'/ˈfɔrʧən/', N'She spent a fortune on a new kitchen last year.', N'https://assets.silaflow.com/vocab/6ff7a2de-da1f-472f-b18b-1bb3f920c8fd.png', 'NOUN', 'B1'),
    (N'import', N'nhập khẩu', N'/ˈɪmpɔrt/', N'Many shops import fresh fruit from other countries during the winter.', N'https://assets.silaflow.com/vocab/96fe6ff8-c907-4f1f-a3dd-ce7c9441ced2.png', 'VERB', 'B1')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b1_9 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

/* =================================================================================
   COLLECTION: Destination B2 — 167 từ / 10 unit (CEFR: B2)
   ================================================================================= */
DECLARE @catId_senglish_destination_b2 BIGINT, @setId_senglish_destination_b2 BIGINT;

-- 1) Category (guard theo slug UNIQUE)
IF NOT EXISTS (SELECT 1 FROM categories WHERE slug = 'tu-vung-senglish-destination-b2')
BEGIN
    INSERT INTO categories (name, slug, description, display_order, created_at, updated_at)
    VALUES (N'Từ vựng Destination B2', 'tu-vung-senglish-destination-b2',
            N'Bộ từ vựng "Destination B2" — 167 từ theo chủ đề (nguồn: senglish.net, bộ FREE).',
            10, SYSDATETIME(), SYSDATETIME());
END
SELECT @catId_senglish_destination_b2 = id FROM categories WHERE slug = 'tu-vung-senglish-destination-b2';

-- 2) Vocabulary set (guard theo slug UNIQUE)
IF NOT EXISTS (SELECT 1 FROM vocabulary_sets WHERE slug = 'senglish-destination-b2')
BEGIN
    INSERT INTO vocabulary_sets (name, slug, description, thumbnail_url, level,
                                 access_level, display_order, is_published, created_at, updated_at)
    VALUES (N'Destination B2', 'senglish-destination-b2',
            N'Destination B2 — 592 từ, các mức CEFR: B2.',
            NULL, 'B2', 'FREE', 10, 1, SYSDATETIME(), SYSDATETIME());
END
SELECT @setId_senglish_destination_b2 = id FROM vocabulary_sets WHERE slug = 'senglish-destination-b2';

-- 3) Nối set <-> category
IF NOT EXISTS (SELECT 1 FROM vocabulary_set_categories
               WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND category_id = @catId_senglish_destination_b2)
    INSERT INTO vocabulary_set_categories (vocabulary_set_id, category_id)
    VALUES (@setId_senglish_destination_b2, @catId_senglish_destination_b2);

-- Unit 1: 02. Travel and transport - Part 1 (20 từ, CEFR B2) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 1)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 1 – 02. Travel and transport - Part 1', N'02. Travel and transport - Part 1 — CEFR B2.', @setId_senglish_destination_b2, 1, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b2_1 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 1);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b2_1, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'voyage', N'chuyến đi biển dài ngày', N'/ˈvɔɪəʤ/', N'The voyage across the Atlantic took two weeks, but we enjoyed every day.', N'https://assets.silaflow.com/vocab/1991df54-1063-4476-b412-1b9a9651dd2f.png', 'NOUN', 'B2'),
    (N'travel', N'du lịch', N'/ˈtrævəl/', N'Air travel has become much cheaper than it was years ago.', N'https://assets.silaflow.com/vocab/f575cb0b-59c0-4279-b118-76f8258b82be.png', 'NOUN', 'B2'),
    (N'excursion', N'chuyến tham quan', N'/ɪkˈskɜrʒən/', N'On the last day, we went on an excursion to a nearby island.', N'https://assets.silaflow.com/vocab/e30ad3f1-63c4-405b-99b7-2bfd41eab2bd.png', 'NOUN', 'B2'),
    (N'view', N'quang cảnh', N'/vju/', N'The hotel room has a lovely view of the sea.', N'https://assets.silaflow.com/vocab/f6fe6833-d441-461c-a259-ddb495eb3f15.png', 'NOUN', 'B2'),
    (N'sight', N'cảnh tượng', N'/saɪt/', N'Windmills are a common sight in the Dutch countryside.', N'https://assets.silaflow.com/vocab/d239d4f9-e997-46dc-a56d-b641f45e1f00-1792745889304.jpg', 'NOUN', 'B2'),
    (N'world', N'thế giới', N'/wɜrld/', N'She dreams of traveling around the world and visiting every continent.', N'https://assets.silaflow.com/vocab/3c2670a4-d9bd-4fd5-b61b-85c9ee205734.png', 'NOUN', 'B2'),
    (N'earth', N'mặt đất', N'/ɜrθ/', N'They felt the earth shake during the small earthquake.', N'https://assets.silaflow.com/vocab/629a9baa-31a7-4993-bb43-46f8bc94a164-1792745889303.jpg', 'NOUN', 'B2'),
    (N'area', N'vùng', N'/ˈɛriə/', N'Many people in this rural area travel to town by bus.', N'https://assets.silaflow.com/vocab/f7dee2f9-b651-4056-a152-db6c31e50b07.png', 'NOUN', 'B2'),
    (N'territory', N'lãnh thổ', N'/ˈtɛrɪˌtɔri/', N'The plane flew over foreign territory before it landed at the airport.', N'https://assets.silaflow.com/vocab/ab7743bf-7c2f-4d0d-9190-51d2ba1556be-1792745889319.jpg', 'NOUN', 'B2'),
    (N'season', N'mùa', N'/ˈsizən/', N'Summer is the busiest tourist season at the beach.', N'https://assets.silaflow.com/vocab/a6cbb0bc-a43a-4b2e-8af4-3161f97db720.png', 'NOUN', 'B2'),
    (N'period', N'khoảng thời gian', N'/ˈpɪriəd/', N'Hotel prices rise during the holiday period in summer.', N'https://assets.silaflow.com/vocab/8e793237-5f6a-421f-b63e-d947d0241b66-1792745889378.jpg', 'NOUN', 'B2'),
    (N'fare', N'giá vé', N'/fɛr/', N'The bus fare to the city centre is two pounds.', N'https://assets.silaflow.com/vocab/45984566-9252-4a83-9954-aa132f0d0847.png', 'NOUN', 'B2'),
    (N'ticket', N'vé', N'/ˈtɪkət/', N'I booked two train tickets for our trip to the coast.', N'https://assets.silaflow.com/vocab/56e8c289-4857-4b92-9124-35b81daddff6.png', 'NOUN', 'B2'),
    (N'fee', N'tiền phí', N'/fi/', N'You must pay a small fee to enter the museum.', N'https://assets.silaflow.com/vocab/ef2f0fa3-73d8-4368-8ed4-7296f4ba107a.png', 'NOUN', 'B2'),
    (N'miss', N'bỏ lỡ', N'/mɪs/', N'We missed the last bus, so we walked home.', N'https://assets.silaflow.com/vocab/2c374b09-2247-4628-9a04-1734167b62e7.png', 'VERB', 'B2'),
    (N'lose', N'làm mất', N'/luz/', N'Don''t lose your passport at the airport.', N'https://assets.silaflow.com/vocab/bc0511a5-5653-4434-867c-ba92dd59375a.png', 'VERB', 'B2'),
    (N'take', N'đưa, dẫn', N'/teɪk/', N'I take my little brother to school by bus every morning.', N'https://assets.silaflow.com/vocab/4c549373-eae3-4710-affb-9c562c31b34c-1792745889331.jpg', 'VERB', 'B2'),
    (N'bring', N'mang theo', N'/brɪŋ/', N'Please bring your passport and ticket to the airport tomorrow morning.', N'https://assets.silaflow.com/vocab/f7e3d83e-275b-4ba0-88e6-e0e9dc91d5eb.png', 'VERB', 'B2'),
    (N'go', N'đi', N'/goʊ/', N'Many families go to the beach by train in summer.', N'https://assets.silaflow.com/vocab/f0a08fe9-6f19-4a34-b98c-f81e83d82c61-1792745889349.jpg', 'VERB', 'B2'),
    (N'keep', N'giữ lại', N'/kip/', N'I will keep my old suitcase because it still works well.', N'https://assets.silaflow.com/vocab/351c6bcb-4f36-4bd7-89cd-5d801265aefb.png', 'VERB', 'B2')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b2_1 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 2: 02. Travel and transport - Part 2 (20 từ, CEFR B2) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 2)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 2 – 02. Travel and transport - Part 2', N'02. Travel and transport - Part 2 — CEFR B2.', @setId_senglish_destination_b2, 2, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b2_2 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 2);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b2_2, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'arrive', N'đến', N'/əˈraɪv/', N'We arrived at the airport two hours before our flight.', N'https://assets.silaflow.com/vocab/05acc158-0ddf-40f1-8dbc-16333b2179a1.png', 'VERB', 'B2'),
    (N'live', N'sinh sống, ở', N'/lɪv/', N'Many people want to live near the airport because of their jobs.', N'https://assets.silaflow.com/vocab/d65ae6c2-71bf-46c3-a252-d5edf0a79ca2.png', 'VERB', 'B2'),
    (N'stay', N'ở lại', N'/steɪ/', N'We plan to stay in a small hotel near the beach.', N'https://assets.silaflow.com/vocab/a1a89f70-8496-4efa-af91-a61bed21e7e4.png', 'VERB', 'B2'),
    (N'border', N'biên giới', N'/ˈbɔrdər/', N'We showed our passports at the border before entering the country.', N'https://assets.silaflow.com/vocab/8253aef3-0c99-441c-852e-729b119a77f6.png', 'NOUN', 'B2'),
    (N'edge', N'mép, rìa', N'/ɛʤ/', N'Please don''t put your bag on the edge of the table.', N'https://assets.silaflow.com/vocab/4f1ed840-20d9-4659-898f-684d3f0545a1.png', 'NOUN', 'B2'),
    (N'line', N'tuyến (tàu, xe)', N'/laɪn/', N'The train line to the airport is closed this weekend.', N'https://assets.silaflow.com/vocab/926b4660-9811-4bf1-ab87-8204ac7e9c24-1792745889328.jpg', 'NOUN', 'B2'),
    (N'length', N'chiều dài', N'/lɛŋkθ/', N'The length of the new ferry is about forty meters.', N'https://assets.silaflow.com/vocab/0754d81d-0573-45c2-b767-b52f0ca48f5d.png', 'NOUN', 'B2'),
    (N'distance', N'khoảng cách', N'/ˈdɪstəns/', N'The distance from the hotel to the beach is about two kilometres.', N'https://assets.silaflow.com/vocab/a5a6bddb-1aaf-4821-b772-3551504532f6.png', 'NOUN', 'B2'),
    (N'guide', N'hướng dẫn, dẫn đường', N'/gaɪd/', N'A local man guided us through the old town yesterday.', N'https://assets.silaflow.com/vocab/9d92aa0d-d8c4-4215-808f-105fcb5b2c8a.png', 'VERB', 'B2'),
    (N'lead', N'dẫn', N'/lid/', N'The guide will lead us along the path to the old castle.', N'https://assets.silaflow.com/vocab/10dd18b1-765f-49ee-bbfc-0d6297b4c0d0-1792745889343.jpg', 'VERB', 'B2'),
    (N'native', N'bản địa, bản xứ', N'/ˈneɪtɪv/', N'She is a native Londoner, so she knows the city very well.', N'https://assets.silaflow.com/vocab/2f7a72dd-15b3-4a3e-b557-5283e545cc8c.png', 'ADJECTIVE', 'B2'),
    (N'home (town)', N'quê hương', N'/hoʊm (taʊn)/', N'She still visits her home town every summer to see her grandparents.', N'https://assets.silaflow.com/vocab/994974fb-d62a-4452-9501-5a9c3ad93400.png', 'NOUN', 'B2'),
    (N'catch up with', N'bắt kịp', N'/kæʧ ʌp wɪð/', N'He walked quickly to catch up with his friends at the station.', N'https://assets.silaflow.com/vocab/45ae0d63-3cfd-46e6-8e85-440ea36591f9.png', 'PHRASAL_VERB', 'B2'),
    (N'check in', N'làm thủ tục nhận phòng, đăng ký chuyến bay', N'/ʧɛk ɪn/', N'We need to check in at the airport two hours before the flight.', N'https://assets.silaflow.com/vocab/81021426-f3b9-4527-9e10-328580eea0b7.png', 'PHRASAL_VERB', 'B2'),
    (N'check out', N'trả phòng', N'/ʧɛk aʊt/', N'We need to check out of the hotel before eleven tomorrow morning.', N'https://assets.silaflow.com/vocab/bff56d7b-591b-464f-9f67-969be35a30a0.png', 'PHRASAL_VERB', 'B2'),
    (N'get back', N'trở lại', N'/gɛt bæk/', N'We usually get back from our trip late on Sunday night.', N'https://assets.silaflow.com/vocab/3457420d-8b14-4927-baaa-c65f19361ec8.png', 'PHRASAL_VERB', 'B2'),
    (N'go away', N'đi nghỉ xa nhà', N'/goʊ əˈweɪ/', N'We like to go away for a few days every spring.', N'https://assets.silaflow.com/vocab/762a58bb-e0fd-4800-a6b8-8a24438fcf29.png', 'PHRASAL_VERB', 'B2'),
    (N'keep up with', N'theo kịp', N'/kip ʌp wɪð/', N'I walked so fast that my little brother couldn''t keep up with me.', N'https://assets.silaflow.com/vocab/2c5fa625-e39e-4099-bbb1-a7cc8d18924c.png', 'PHRASAL_VERB', 'B2'),
    (N'make/head for', N'đi về phía', N'/meɪk/hɛd fɔr/', N'After the concert, we headed for the station to catch the last train.', N'https://assets.silaflow.com/vocab/f3b07f6c-965f-407d-8e68-fb05c9735b69.png', 'PHRASAL_VERB', 'B2'),
    (N'pick up', N'đón', N'/pɪk ʌp/', N'Dad will pick you up from the airport at six o''clock.', N'https://assets.silaflow.com/vocab/b6298484-e52b-4d62-9cd4-31ae061f56fb-1792745889306.jpg', 'PHRASAL_VERB', 'B2')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b2_2 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 3: 02. Travel and transport - Part 3 (5 từ, CEFR B2) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 3)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 3 – 02. Travel and transport - Part 3', N'02. Travel and transport - Part 3 — CEFR B2.', @setId_senglish_destination_b2, 3, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b2_3 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 3);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b2_3, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'pull in', N'tấp xe vào lề', N'/pʊl ɪn/', N'Please pull in at the next petrol station so we can get some water.', N'https://assets.silaflow.com/vocab/684324a4-a258-46a8-a7d9-8ea0246e0abe-1792745889396.jpg', 'PHRASAL_VERB', 'B2'),
    (N'run over', N'đâm phải, cán qua', N'/rʌn ˈoʊvər/', N'The driver didn''t see the dog and almost ran over it.', N'https://assets.silaflow.com/vocab/155d88ae-0dc8-4310-b0a1-99aceb14abeb.png', 'PHRASAL_VERB', 'B2'),
    (N'see off', N'tiễn', N'/si ɔf/', N'Our whole family went to the airport to see Dad off.', N'https://assets.silaflow.com/vocab/ca092c20-d2cc-40f5-8049-eae0891ce235.png', 'PHRASAL_VERB', 'B2'),
    (N'set out/off', N'bắt đầu (chuyến đi)', N'/sɛt aʊt/ɔf/', N'We set off early to avoid the heavy morning traffic.', N'https://assets.silaflow.com/vocab/b1ea2678-4e4a-41a0-8c10-dae0f6f333ab.png', 'PHRASAL_VERB', 'B2'),
    (N'turn round', N'quay lại', N'/tɜrn raʊnd/', N'We missed the exit, so Dad decided to turn round at the next junction.', N'https://assets.silaflow.com/vocab/85b17ea1-5d68-4968-bd9f-c31f0ce9f4c7.png', 'PHRASAL_VERB', 'B2')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b2_3 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 4: 04. Hobbies,sport and games - Part 1 (20 từ, CEFR B2) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 4)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 4 – 04. Hobbies,sport and games - Part 1', N'04. Hobbies,sport and games - Part 1 — CEFR B2.', @setId_senglish_destination_b2, 4, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b2_4 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 4);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b2_4, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'pitch', N'sân thể thao (bóng đá)', N'/pɪʧ/', N'The players walked onto the pitch before the match began.', N'https://assets.silaflow.com/vocab/b460abc3-fbad-4639-bb49-696ce0b6bc6a.png', 'NOUN', 'B2'),
    (N'track', N'đường đua', N'/træk/', N'The runners warmed up on the track before the big race.', N'https://assets.silaflow.com/vocab/b189ad1d-d7a4-47c1-8855-1f900ddb5f51-1792745889433.jpg', 'NOUN', 'B2'),
    (N'court', N'sân thể thao (tennis, bóng rổ)', N'/kɔrt/', N'After school, we practice basketball on the court near our house.', N'https://assets.silaflow.com/vocab/717c25d7-9a61-43b2-afbf-723ff28d03ad-1792745889355.jpg', 'NOUN', 'B2'),
    (N'course', N'sân golf', N'/kɔrs/', N'We played on a beautiful golf course near the lake.', N'https://assets.silaflow.com/vocab/dabfa558-e2c3-4a9e-b3c1-2744ba2c47d1-1792745889356.jpg', 'NOUN', 'B2'),
    (N'ring', N'sàn đấu', N'/rɪŋ/', N'The two boxers climbed into the ring and waited for the bell.', N'https://assets.silaflow.com/vocab/50836c2e-8422-41fd-b613-19db9aa38acc-1792745889376.jpg', 'NOUN', 'B2'),
    (N'rink', N'sân băng', N'/rɪŋk/', N'We went to the ice rink to skate on Saturday.', N'https://assets.silaflow.com/vocab/da5bb72d-83e1-436e-96aa-01d5a3d7473c.png', 'NOUN', 'B2'),
    (N'win', N'thắng', N'/wɪn/', N'Our team hopes to win the match on Saturday.', N'https://assets.silaflow.com/vocab/86cd72e9-1b9d-4944-a7f5-0eb98f1d1e31.png', 'VERB', 'B2'),
    (N'play', N'vở kịch', N'/pleɪ/', N'Our class is going to see a play at the theatre on Friday.', N'https://assets.silaflow.com/vocab/b96a4e6d-8c76-464e-9796-e406b95b2624.png', 'NOUN', 'B2'),
    (N'game', N'trò chơi', N'/geɪm/', N'We played a board game together after dinner last night.', N'https://assets.silaflow.com/vocab/4a9bca41-ac3e-4606-9f1c-6b0b57942a9a-1792745889065.jpg', 'NOUN', 'B2'),
    (N'spectator', N'khán giả', N'/ˈspɛkteɪtər/', N'Thousands of spectators filled the stadium to watch the football match.', N'https://assets.silaflow.com/vocab/af331a83-0c70-4950-95f7-baa713e72ad0.png', 'NOUN', 'B2'),
    (N'umpire', N'trọng tài', N'/ˈʌmˌpaɪər/', N'The umpire stopped the tennis match because it started to rain heavily.', N'https://assets.silaflow.com/vocab/84a7bd94-e7d2-46af-bdaa-d822a0f610de.png', 'NOUN', 'B2'),
    (N'final', N'trận chung kết', N'/ˈfaɪnəl/', N'Our school team reached the final of the football tournament last year.', N'https://assets.silaflow.com/vocab/1465376a-afa7-48fd-897f-fc870c8e1e19-1792745889363.jpg', 'NOUN', 'B2'),
    (N'finale', N'phần kết màn trình diễn', N'/fəˈnæli/', N'The whole cast came on stage and sang together for the finale.', N'https://assets.silaflow.com/vocab/d182fdae-1b8c-4b50-b91f-13b01342fe3a.png', 'NOUN', 'B2'),
    (N'end', N'phần cuối, kết thúc', N'/ɛnd/', N'Our team was winning until the very end of the match.', N'https://assets.silaflow.com/vocab/23647d6e-9316-48a7-9271-ad8d4323b5a6-1792745889404.jpg', 'NOUN', 'B2'),
    (N'ending', N'cái kết', N'/ˈɛndɪŋ/', N'Many people enjoy films with a surprising ending, so we stayed until the credits.', N'https://assets.silaflow.com/vocab/4333e20d-5749-4420-882d-079b20d3a013.png', 'NOUN', 'B2'),
    (N'bat', N'gậy đánh bóng', N'/bæt/', N'He bought a new bat before the baseball season started.', N'https://assets.silaflow.com/vocab/07114ccf-0b38-43f2-902f-aa978fe3653a.png', 'NOUN', 'B2'),
    (N'stick', N'gậy (hockey)', N'/stɪk/', N'He broke his hockey stick during the last game of the season.', N'https://assets.silaflow.com/vocab/a7c32eeb-4668-4052-a1b8-0d7a5c7e621f-1792745889421.jpg', 'NOUN', 'B2'),
    (N'rod', N'cần câu', N'/rɑd/', N'He sat by the lake and held his fishing rod patiently.', N'https://assets.silaflow.com/vocab/471a5e5d-2ae9-4f6e-8776-7541619f308f.png', 'NOUN', 'B2'),
    (N'racket', N'vợt (tennis)', N'/ˈrækɪt/', N'I forgot my racket, so I borrowed one for the tennis match.', N'https://assets.silaflow.com/vocab/e218d10e-0270-45f0-a99c-b4c13546ec7f.png', 'NOUN', 'B2'),
    (N'amateur', N'nghiệp dư, không chuyên', N'/ˈæməˌtɜr/', N'My brother plays in an amateur football team on Sunday mornings.', N'https://assets.silaflow.com/vocab/cd444982-ea37-4fef-89f9-8b5a9cf9d4ea.png', 'ADJECTIVE', 'B2')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b2_4 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 5: 04. Hobbies,sport and games - Part 2 (19 từ, CEFR B2) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 5)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 5 – 04. Hobbies,sport and games - Part 2', N'04. Hobbies,sport and games - Part 2 — CEFR B2.', @setId_senglish_destination_b2, 5, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b2_5 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 5);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b2_5, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'professional', N'chuyên nghiệp', N'/prəˈfɛʃənəl/', N'She dreams of becoming a professional tennis player one day.', N'https://assets.silaflow.com/vocab/fab4161e-7510-494a-98b5-b88da51a0015-1792745889427.jpg', 'ADJECTIVE', 'B2'),
    (N'sport', N'thể thao', N'/spɔrt/', N'Playing sport after school helps students stay healthy and make new friends.', N'https://assets.silaflow.com/vocab/76f2b8ff-9f6f-40f7-87c6-551b9ead711f.png', 'NOUN', 'B2'),
    (N'athletics', N'điền kinh', N'/æˈθlɛtɪks/', N'She trains every morning at the stadium because she wants to compete in athletics.', N'https://assets.silaflow.com/vocab/257909f6-00cd-4934-9422-ad1e2db8397c.png', 'NOUN', 'B2'),
    (N'interval', N'giờ nghỉ giải lao', N'/ˈɪntərvəl/', N'We bought ice cream during the interval of the school play.', N'https://assets.silaflow.com/vocab/9d831739-bc32-41bb-bf57-61fdd5a56c51-1792745889411.jpg', 'NOUN', 'B2'),
    (N'half time', N'giờ nghỉ giữa hiệp', N'/hæf taɪm/', N'The players drank water and rested on the bench at half time.', N'https://assets.silaflow.com/vocab/08cc554b-2dd2-49ef-9810-b7dabacbf5dd.png', 'NOUN', 'B2'),
    (N'draw', N'hòa', N'/drɔ/', N'The two teams drew after ninety minutes of exciting football.', N'https://assets.silaflow.com/vocab/97cf49bc-1c24-47f3-a0e8-d087de9b8c54-1792745889428.jpg', 'VERB', 'B2'),
    (N'equal', N'đạt ngang bằng', N'/ˈikwəl/', N'She equaled the world record in the 100 metres race yesterday.', N'https://assets.silaflow.com/vocab/83d50e21-7f5b-4aeb-8321-591ce5bfd8a1-1792745889482.jpg', 'VERB', 'B2'),
    (N'competitor', N'người dự thi, vận động viên tham gia', N'/kəmˈpɛtətər/', N'Every competitor in the race received a medal at the end.', N'https://assets.silaflow.com/vocab/5e68292e-ca41-4744-b552-855de7bc2784.png', 'NOUN', 'B2'),
    (N'bring forward', N'dời lên sớm hơn', N'/brɪŋ ˈfɔrwərd/', N'The coach decided to bring forward Saturday''s football match to Friday evening.', N'https://assets.silaflow.com/vocab/4a89c4d4-6ba1-4a26-a6a0-a36a6c686d11.png', 'PHRASAL_VERB', 'B2'),
    (N'carry on', N'tiếp tục', N'/ˈkæri ɑn/', N'Please carry on practising the piano while I make some tea.', N'https://assets.silaflow.com/vocab/96d8dff4-71ce-49d3-8be5-c5fd4f05b1c8-1792745889463.jpg', 'PHRASAL_VERB', 'B2'),
    (N'get round to', N'có thời gian làm (việc đã định)', N'/gɛt raʊnd tʊ/', N'I hope I get round to painting my bedroom this weekend.', N'https://assets.silaflow.com/vocab/a89730d2-2905-4470-a997-c41bd5cfd2e1.png', 'PHRASAL_VERB', 'B2'),
    (N'get up to', N'nghịch ngợm làm (điều không nên)', N'/gɛt ʌp tʊ/', N'The kids always get up to something silly when we leave them alone.', N'https://assets.silaflow.com/vocab/00020c5e-7666-40f8-a591-9e4976fad135-1792745889460.jpg', 'PHRASAL_VERB', 'B2'),
    (N'go in for', N'đăng ký tham gia (cuộc thi)', N'/goʊ ɪn fɔr/', N'My sister wants to go in for the school singing competition this spring.', N'https://assets.silaflow.com/vocab/d1a6779f-2529-488d-8ee9-34e8619b317a-1792747814004.jpg', 'PHRASAL_VERB', 'B2'),
    (N'join in', N'tham gia', N'/ʤɔɪn ɪn/', N'We were playing cards, so Mia sat down and joined in.', N'https://assets.silaflow.com/vocab/0e591676-5278-41fc-b2bc-da83b808efac.png', 'PHRASAL_VERB', 'B2'),
    (N'knock out', N'loại khỏi giải đấu', N'/nɑk aʊt/', N'Our school team was knocked out of the football cup in the second round.', N'https://assets.silaflow.com/vocab/4ba02594-84c6-42b7-b5d6-b795218e1b3c.png', 'PHRASAL_VERB', 'B2'),
    (N'look out', N'cẩn thận, coi chừng', N'/lʊk aʊt/', N'Look out! The ball is going to hit the window!', N'https://assets.silaflow.com/vocab/cd984e1c-5fe9-43bf-9586-78df7c7fccf3-1792745889542.jpg', 'PHRASAL_VERB', 'B2'),
    (N'pull out', N'rút khỏi', N'/pʊl aʊt/', N'The tennis player had to pull out of the tournament because of an injury.', N'https://assets.silaflow.com/vocab/a5353000-8792-4bc1-834a-d9fe664e1f9e-1792745889464.jpg', 'PHRASAL_VERB', 'B2'),
    (N'put up with', N'chịu đựng', N'/pʊt ʌp wɪð/', N'I can''t put up with the noise from the stadium any longer.', N'https://assets.silaflow.com/vocab/708bca01-42bd-4761-bb75-b34cc4aeef58.png', 'PHRASAL_VERB', 'B2'),
    (N'take up', N'bắt đầu (một sở thích, môn thể thao)', N'/teɪk ʌp/', N'After retiring, my uncle decided to take up painting.', N'https://assets.silaflow.com/vocab/683455e8-1c08-47e5-9623-2f42f4365d04.png', 'PHRASAL_VERB', 'B2')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b2_5 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 6: 06. Science and technology - Part 1 (20 từ, CEFR B2) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 6)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 6 – 06. Science and technology - Part 1', N'06. Science and technology - Part 1 — CEFR B2.', @setId_senglish_destination_b2, 6, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b2_6 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 6);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b2_6, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'false', N'giả', N'/fɔls/', N'The thief wore a false beard to hide his face.', N'https://assets.silaflow.com/vocab/0012fbd1-ac98-4314-9abe-4c460c37a8dc-1792745889484.jpg', 'ADJECTIVE', 'B2'),
    (N'natural', N'tự nhiên', N'/ˈnæʧərəl/', N'Scientists study how natural materials like wood and cotton can replace plastic.', N'https://assets.silaflow.com/vocab/4e429815-f632-4f18-be47-ed3edfffd7b3.png', 'ADJECTIVE', 'B2'),
    (N'physical', N'hữu hình, vật chất', N'/ˈfɪzɪkəl/', N'The police found no physical evidence at the scene of the crime.', N'https://assets.silaflow.com/vocab/0eac4e18-7ff2-4e0f-98e3-cf3770cccd5a-1792745889486.jpg', 'ADJECTIVE', 'B2'),
    (N'true', N'có thật', N'/tru/', N'Scientists wanted to know if the story about the new discovery was true.', N'https://assets.silaflow.com/vocab/da71a84a-c55a-4b6f-a14d-c45cc9e30eac-1792745889067.jpg', 'ADJECTIVE', 'B2'),
    (N'accurate', N'chính xác', N'/ˈækjərət/', N'The scientist used a special tool to take an accurate measurement.', N'https://assets.silaflow.com/vocab/c239903e-9aa4-4488-9190-a4221c7ade39-1792745889545.jpg', 'ADJECTIVE', 'B2'),
    (N'method', N'phương pháp', N'/ˈmɛθəd/', N'Scientists tested a new method for cleaning dirty river water.', N'https://assets.silaflow.com/vocab/0a96f1e5-f1d6-407e-af30-687a13dee8f2-1792745889487.jpg', 'NOUN', 'B2'),
    (N'way', N'cách', N'/weɪ/', N'Scientists are finding new ways to store solar energy at home.', N'https://assets.silaflow.com/vocab/58518c5c-5bb1-40c0-86e7-7881c80babf0-1792745889490.jpg', 'NOUN', 'B2'),
    (N'engine', N'động cơ', N'/ˈɛnʤən/', N'The mechanic checked the car engine and found a problem with the oil.', N'https://assets.silaflow.com/vocab/8bc7760f-d451-41c2-8be4-5554ac812505.png', 'NOUN', 'B2'),
    (N'machine', N'máy móc', N'/məˈʃin/', N'The new machine in the factory can pack hundreds of boxes every hour.', N'https://assets.silaflow.com/vocab/15b1ae6f-97e2-4aa6-9f48-526f20a1e354.png', 'NOUN', 'B2'),
    (N'motor', N'động cơ', N'/ˈmoʊtər/', N'The washing machine stopped working because its electric motor broke.', N'https://assets.silaflow.com/vocab/89ecd6cd-f850-4c45-9ff3-5d43c5e9915c.png', 'NOUN', 'B2'),
    (N'aim', N'mục tiêu', N'/eɪm/', N'The main aim of the science project is to reduce waste.', N'https://assets.silaflow.com/vocab/e9d4f0fe-a132-41af-b0d9-f8d511bcdf05-1792745889615.jpg', 'NOUN', 'B2'),
    (N'cause', N'nguyên nhân', N'/kɑz/', N'Scientists are still studying the cause of the strange signal from space.', N'https://assets.silaflow.com/vocab/2b6a23cc-a5a0-4e29-a18a-8869ce717e68-1792745889548.jpg', 'NOUN', 'B2'),
    (N'reason', N'lý do', N'/ˈrizən/', N'Scientists are still looking for the reason why the experiment failed.', N'https://assets.silaflow.com/vocab/9b7e71e7-3b50-48ee-936d-aa1a2fb161e3-1792745889516.jpg', 'NOUN', 'B2'),
    (N'calculate', N'tính toán', N'/ˈkælkjəˌleɪt/', N'Engineers calculate how much weight the bridge can safely hold.', N'https://assets.silaflow.com/vocab/34d035b8-295e-4389-afcc-c26adb04aad7.png', 'VERB', 'B2'),
    (N'electric', N'chạy bằng điện', N'/ɪˈlɛktrɪk/', N'My brother bought an electric car to save money on fuel.', N'https://assets.silaflow.com/vocab/0bf84b99-eec3-4e83-b5bc-5ecf7646e4f0.png', 'ADJECTIVE', 'B2'),
    (N'electronic', N'(thuộc) điện tử', N'/ɪˌlɛkˈtrɑnɪk/', N'You can buy electronic devices like phones and laptops at that store.', N'https://assets.silaflow.com/vocab/6f6fe380-f3ba-4d40-b825-4babe702d76e.png', 'ADJECTIVE', 'B2'),
    (N'progress', N'sự tiến bộ', N'/ˈprɑˌgrɛs/', N'Scientists have made great progress in developing clean energy.', N'https://assets.silaflow.com/vocab/ce34f2ca-8a84-46c0-a29d-f8979cf85055.png', 'NOUN', 'B2'),
    (N'development', N'sự phát triển', N'/dɪˈvɛləpmənt/', N'The development of new technology has changed how people communicate with each other.', N'https://assets.silaflow.com/vocab/2d902080-0e84-4dc4-b142-882e712a961f-1792745889549.jpg', 'NOUN', 'B2'),
    (N'modern', N'hiện đại', N'/ˈmɑdərn/', N'Modern technology helps doctors find illnesses much faster than before.', N'https://assets.silaflow.com/vocab/e738406a-a8c4-4621-8694-993f767e3b7b.png', 'ADJECTIVE', 'B2'),
    (N'new', N'mới', N'/nu/', N'The company showed a new phone with a much better camera.', N'https://assets.silaflow.com/vocab/f63653fe-d254-406d-b222-2318f04c99af.png', 'ADJECTIVE', 'B2')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b2_6 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 7: 06. Science and technology - Part 2 (19 từ, CEFR B2) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 7)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 7 – 06. Science and technology - Part 2', N'06. Science and technology - Part 2 — CEFR B2.', @setId_senglish_destination_b2, 7, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b2_7 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 7);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b2_7, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'factory', N'nhà máy', N'/ˈfæktəri/', N'The new car factory hired five hundred workers last year.', N'https://assets.silaflow.com/vocab/2249d0ba-eccf-4a47-9e0f-5d52269f8300.png', 'NOUN', 'B2'),
    (N'award', N'giải thưởng', N'/əˈwɔrd/', N'The young scientist received an award for her new solar energy project.', N'https://assets.silaflow.com/vocab/0e66b815-bbf4-46b7-90f3-e53ce98dd801.png', 'NOUN', 'B2'),
    (N'reward', N'phần thưởng', N'/rɪˈwɔrd/', N'The scientist received a big reward for her important discovery.', N'https://assets.silaflow.com/vocab/abd24f49-94b4-4f41-b4c3-f5a16d983f2c.png', 'NOUN', 'B2'),
    (N'take place', N'diễn ra', N'/teɪk pleɪs/', N'The science fair will take place in the school hall next week.', N'https://assets.silaflow.com/vocab/a8a92d58-9066-4686-a59d-15597910e59c-1792745889631.jpg', NULL, 'B2'),
    (N'occur', N'xảy ra', N'/əˈkɜr/', N'Most car accidents occur when drivers are tired or not paying attention.', N'https://assets.silaflow.com/vocab/24669b71-fb10-4ff0-ad2d-796071cfc866-1792747814006.jpg', 'VERB', 'B2'),
    (N'break down', N'bị chết máy, bị hỏng', N'/breɪk daʊn/', N'Our car broke down on the highway, so we called a mechanic.', N'https://assets.silaflow.com/vocab/e3e707cb-44ca-4a6a-93e1-ecdfb193bf0e.png', 'PHRASAL_VERB', 'B2'),
    (N'carry out', N'thực hiện', N'/ˈkæri aʊt/', N'The scientists will carry out another experiment in the lab tomorrow morning.', N'https://assets.silaflow.com/vocab/339d6201-b6d1-40ab-991f-e8f9c758c0ba.png', 'PHRASAL_VERB', 'B2'),
    (N'come off', N'thành công', N'/kʌm ɔf/', N'The experiment was risky, but it came off perfectly in the end.', N'https://assets.silaflow.com/vocab/fd3c66ab-0923-4d79-9f0b-6077ac505bb7-1792745889572.jpg', 'PHRASAL_VERB', 'B2'),
    (N'come on', N'tiến bộ', N'/kʌm ɑn/', N'Your English is really coming on since you started the course.', N'https://assets.silaflow.com/vocab/80c23651-d0ba-4fc8-824e-3f9dcb8b43ac.png', 'PHRASAL_VERB', 'B2'),
    (N'come up with', N'nghĩ ra', N'/kʌm ʌp wɪð/', N'The engineers finally came up with a way to make the battery last longer.', N'https://assets.silaflow.com/vocab/a2e03613-9ae4-49e7-9a70-0faedeb7371b.png', 'PHRASAL_VERB', 'B2'),
    (N'cut off', N'bị cô lập', N'/kʌt ɔf/', N'Heavy snow cut off the village from the rest of the region.', N'https://assets.silaflow.com/vocab/47c68d76-bc01-41d5-8a11-252c0ae4ef7f.png', 'PHRASAL_VERB', 'B2'),
    (N'find out', N'tìm ra', N'/faɪnd aʊt/', N'Scientists are still trying to find out what causes this strange signal.', N'https://assets.silaflow.com/vocab/6df7ef91-0de7-4c5b-9e01-044b84d21446.png', 'PHRASAL_VERB', 'B2'),
    (N'give off', N'tỏa ra (nhiệt, mùi)', N'/gɪv ɔf/', N'The old heater gives off a lot of heat in winter.', N'https://assets.silaflow.com/vocab/0641fb06-8c6a-4941-a1de-b7f050d039c3.png', 'PHRASAL_VERB', 'B2'),
    (N'narrow down', N'thu hẹp', N'/ˈnɛroʊ daʊn/', N'We narrowed down the list of possible causes after the first experiment.', N'https://assets.silaflow.com/vocab/59a9b2fb-02dc-4729-a263-4bd16fec4355.png', 'PHRASAL_VERB', 'B2'),
    (N'plug in', N'cắm điện', N'/plʌg ɪn/', N'Please plug in the laptop before the battery runs out.', N'https://assets.silaflow.com/vocab/b0c1deb8-0263-4bdb-9b46-7f430aa65ebd.png', 'PHRASAL_VERB', 'B2'),
    (N'put through', N'nối máy', N'/pʊt θru/', N'Please wait a moment, and I''ll put you through to the manager.', N'https://assets.silaflow.com/vocab/b67ba560-5b01-481f-9131-3f81c83a99c7.png', 'PHRASAL_VERB', 'B2'),
    (N'turn into', N'biến thành', N'/tɜrn ˈɪntu/', N'The caterpillar will soon turn into a beautiful butterfly.', N'https://assets.silaflow.com/vocab/ae065e15-7133-4b9b-b481-87e78c77ff0c-1792745889574.jpg', 'PHRASAL_VERB', 'B2'),
    (N'turn off', N'tắt', N'/tɜrn ɔf/', N'Please turn off the TV before you go to bed.', N'https://assets.silaflow.com/vocab/822f4cef-7add-4284-a32e-3b53b988e790.png', 'PHRASAL_VERB', 'B2'),
    (N'work out', N'tìm ra giải pháp', N'/wɜrk aʊt/', N'It took me an hour to work out the answer to the puzzle.', N'https://assets.silaflow.com/vocab/e907bb11-e7d1-4edb-842a-a220e1c4a464.png', 'PHRASAL_VERB', 'B2')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b2_7 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 8: 08. The media - Part 1 (19 từ, CEFR B2) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 8)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 8 – 08. The media - Part 1', N'08. The media - Part 1 — CEFR B2.', @setId_senglish_destination_b2, 8, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b2_8 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 8);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b2_8, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'agree', N'đồng ý', N'/əˈgri/', N'I agree with the reporter that the news story was unfair.', N'https://assets.silaflow.com/vocab/f1fd8a18-0634-4fe3-baa3-4f87b2afb451.png', 'VERB', 'B2'),
    (N'accept', N'chấp nhận', N'/ækˈsɛpt/', N'Many readers accept that news websites sometimes make mistakes.', N'https://assets.silaflow.com/vocab/9af4825d-7c53-4e4d-afad-7526e37937e2-1792745889576.jpg', 'VERB', 'B2'),
    (N'headline', N'tiêu đề báo', N'/ˈhɛˌdlaɪn/', N'The headline on the front page caught my eye this morning.', N'https://assets.silaflow.com/vocab/f4e809c6-0cfa-43bf-90bd-53f98c560fd4-1792745889575.jpg', 'NOUN', 'B2'),
    (N'heading', N'tiêu đề', N'/ˈhɛdɪŋ/', N'The heading above each paragraph helps readers find the information they need quickly.', N'https://assets.silaflow.com/vocab/47a22d1b-1389-4b44-815f-0a07175edab5-1792745889608.jpg', 'NOUN', 'B2'),
    (N'feature', N'bài đặc biệt', N'/ˈfiʧər/', N'The magazine has a feature about local farmers in this month''s issue.', N'https://assets.silaflow.com/vocab/d809bf8e-66e0-42a8-a31c-79222feda675-1792745889598.jpg', 'NOUN', 'B2'),
    (N'article', N'bài báo', N'/ˈɑrtəkəl/', N'I read an interesting article about climate change in the newspaper today.', N'https://assets.silaflow.com/vocab/7a9511bc-a0df-4c35-95cd-f05ce32b2825.png', 'NOUN', 'B2'),
    (N'talk show', N'chương trình trò chuyện', N'/tɔk ʃoʊ/', N'My mother never misses her favorite talk show on Friday evenings.', N'https://assets.silaflow.com/vocab/037a0ce9-2ca7-49d2-b892-524905cfd6cb.png', 'NOUN', 'B2'),
    (N'quiz show', N'chương trình giải đố', N'/kwɪz ʃoʊ/', N'My grandmother watches a quiz show on television every evening after dinner.', N'https://assets.silaflow.com/vocab/075937bf-1a46-4dcf-9186-3042420cec4d.png', 'NOUN', 'B2'),
    (N'game show', N'trò chơi truyền hình', N'/geɪm ʃoʊ/', N'My grandparents love watching a game show every evening after dinner.', N'https://assets.silaflow.com/vocab/c887d67f-0f1c-43e5-a6dd-675f5427351c.png', 'NOUN', 'B2'),
    (N'announcer', N'phát thanh viên', N'/əˈnaʊnsər/', N'The radio announcer said the concert would start an hour late tonight.', N'https://assets.silaflow.com/vocab/68fc60e6-5db6-44d7-ad87-1e8c9e2dbf5b.png', 'NOUN', 'B2'),
    (N'commentator', N'bình luận viên', N'/ˈkɑmənˌteɪtər/', N'The football commentator got very excited when our team scored in the last minute.', N'https://assets.silaflow.com/vocab/eafd4758-22ac-4fc4-ac04-9e54697d1260.png', 'NOUN', 'B2'),
    (N'tabloid', N'báo lá cải', N'/ˈtæblɔɪd/', N'My neighbour reads a tabloid every morning to find out about celebrity gossip.', N'https://assets.silaflow.com/vocab/ad60a50d-4bb4-4e00-87a2-ff2e19caa8d2-1792745889605.jpg', 'NOUN', 'B2'),
    (N'broadsheet', N'báo khổ rộng', N'/broadsheet/', N'My father reads a broadsheet at breakfast to follow serious national and world news.', N'https://assets.silaflow.com/vocab/857be03a-e0f8-403d-8654-2db9feedd6fb-1792745889067.jpg', 'NOUN', 'B2'),
    (N'journalist', N'nhà báo', N'/ˈʤɜrnələst/', N'The journalist interviewed the mayor about the new city park.', N'https://assets.silaflow.com/vocab/6bb5fcbb-d79b-456b-96e7-f51e6519e72d.png', 'NOUN', 'B2'),
    (N'columnist', N'người viết chuyên mục', N'/ˈkɑləmnəst/', N'My aunt is a columnist and writes a weekly article about food for the local newspaper.', N'https://assets.silaflow.com/vocab/86475a70-242d-41ce-9524-72a3b40aed63-1792745889657.jpg', 'NOUN', 'B2'),
    (N'press', N'báo chí', N'/prɛs/', N'The mayor refused to talk to the press about the new road.', N'https://assets.silaflow.com/vocab/13fefb51-5cba-4dab-9e57-3a648f707a72.png', 'NOUN', 'B2'),
    (N'program', N'chương trình', N'/ˈproʊˌgræm/', N'My family watches a cooking program on television every Sunday evening.', N'https://assets.silaflow.com/vocab/17f67d67-44e0-4af1-978e-f5b5be8a2cd9-1792745889624.jpg', 'NOUN', 'B2'),
    (N'bulletin', N'bản tin', N'/ˈbʊlɪtən/', N'We listened to the weather bulletin on the radio before leaving home.', N'https://assets.silaflow.com/vocab/0d9cb845-101d-4be0-a1e7-e439c660a5f9.png', 'NOUN', 'B2'),
    (N'newsflash', N'tin khẩn', N'/ˈnusflæʃ/', N'A newsflash about the storm appeared on the TV screen during our movie.', N'https://assets.silaflow.com/vocab/e1ac451f-107a-4750-8eea-d31a9c181eb5.png', 'NOUN', 'B2')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b2_8 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 9: 08. The media - Part 2 (10 từ, CEFR B2) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 9)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 9 – 08. The media - Part 2', N'08. The media - Part 2 — CEFR B2.', @setId_senglish_destination_b2, 9, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b2_9 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 9);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b2_9, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'come out', N'xuất bản', N'/kʌm aʊt/', N'Her new novel comes out next month, and everyone is excited.', N'https://assets.silaflow.com/vocab/932068bc-bee6-4d70-85cb-1172d6d52a46.png', 'PHRASAL_VERB', 'B2'),
    (N'fill in', N'điền vào', N'/fɪl ɪn/', N'Please fill in the form with your name and address.', N'https://assets.silaflow.com/vocab/fbce84e0-f971-48f2-b674-d06995a0b254.png', 'PHRASAL_VERB', 'B2'),
    (N'flick through', N'đọc lướt, xem lướt', N'/flɪk θru/', N'She likes to flick through a magazine while she waits at the dentist.', N'https://assets.silaflow.com/vocab/5ac363ca-cff2-42b3-89f4-44e51d78afc0.png', 'PHRASAL_VERB', 'B2'),
    (N'go into', N'đi sâu vào, bàn chi tiết', N'/goʊ ˈɪntu/', N'I don''t want to go into the details of the story now.', N'https://assets.silaflow.com/vocab/63edf6cd-8823-47f4-a049-809d6015f23a.png', 'PHRASAL_VERB', 'B2'),
    (N'hand out', N'phát', N'/hænd aʊt/', N'The journalist handed out free copies of the newspaper outside the station.', N'https://assets.silaflow.com/vocab/86076bfe-52a7-44ae-85bb-4bf5828d5540.png', 'PHRASAL_VERB', 'B2'),
    (N'look up', N'tra cứu', N'/lʊk ʌp/', N'If you don''t know the word, look it up in a dictionary.', N'https://assets.silaflow.com/vocab/149cd5d5-ec0f-4632-ace6-c6b1b3041261.png', 'PHRASAL_VERB', 'B2'),
    (N'put forward', N'đề xuất', N'/pʊt ˈfɔrwərd/', N'She put forward a new plan to improve the school newspaper.', N'https://assets.silaflow.com/vocab/710299c5-4015-4efb-89e2-f7e8baa4a63c.png', 'PHRASAL_VERB', 'B2'),
    (N'stand out', N'nổi bật', N'/stænd aʊt/', N'Her yellow coat made her stand out in the grey crowd.', N'https://assets.silaflow.com/vocab/7c14c1e5-fa40-4ba4-b98a-986d57acf1d9.png', 'PHRASAL_VERB', 'B2'),
    (N'turn over', N'lật sang trang', N'/tɜrn ˈoʊvər/', N'Please turn over the page and read the next question carefully.', N'https://assets.silaflow.com/vocab/b49344e2-af87-4278-aad9-4ab3d032333d.png', 'PHRASAL_VERB', 'B2'),
    (N'see through', N'nhìn thấu', N'/si θru/', N'Most readers can see through fake news stories that try to trick them.', N'https://assets.silaflow.com/vocab/80a72085-3265-4bcc-bb4d-e421f6e554e9-1792745889622.jpg', 'PHRASAL_VERB', 'B2')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b2_9 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 10: 10. People and society - Part 1 (15 từ, CEFR B2) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 10)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 10 – 10. People and society - Part 1', N'10. People and society - Part 1 — CEFR B2.', @setId_senglish_destination_b2, 10, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_destination_b2_10 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_destination_b2 AND display_order = 10);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_destination_b2_10, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'relationship', N'mối quan hệ', N'/riˈleɪʃənˌʃɪp/', N'She has a close relationship with her grandmother and visits her often.', N'https://assets.silaflow.com/vocab/ecccdc93-f4be-4cb5-9071-da57878099fe.png', 'NOUN', 'B2'),
    (N'connection', N'mối liên hệ', N'/kəˈnɛkʃən/', N'Police found a connection between the two robberies in the city.', N'https://assets.silaflow.com/vocab/3802f26e-4819-4b0a-aa3e-550991f1825f.png', 'NOUN', 'B2'),
    (N'blame', N'sự đổ lỗi, trách nhiệm về lỗi', N'/bleɪm/', N'The manager took the blame when the project failed.', N'https://assets.silaflow.com/vocab/795687ce-fdee-4d35-88ad-8d6b334e1bab.png', 'NOUN', 'B2'),
    (N'fault', N'lỗi, trách nhiệm', N'/fɔlt/', N'The accident was my fault because I was not paying attention.', N'https://assets.silaflow.com/vocab/88bc6682-84a2-43ce-9bbe-8af2c559f29a.png', 'NOUN', 'B2'),
    (N'old', N'cũ, lâu năm', N'/oʊld/', N'I''m meeting an old friend for lunch near my office today.', N'https://assets.silaflow.com/vocab/03341ecf-a845-49c9-b7e1-428a3b98c09e-1792745889623.jpg', 'ADJECTIVE', 'B2'),
    (N'ancient', N'cổ đại, cổ xưa', N'/ˈeɪnʧənt/', N'Tourists visited the ancient temple to learn about life thousands of years ago.', N'https://assets.silaflow.com/vocab/931a7906-956a-4a7c-a621-96efc67b0fe7.png', 'ADJECTIVE', 'B2'),
    (N'crowd', N'đám đông', N'/kraʊd/', N'A huge crowd waited outside the stadium before the football match.', N'https://assets.silaflow.com/vocab/7a4ee1bd-64db-4c9d-b0e0-fb6b5bb6ca51.png', 'NOUN', 'B2'),
    (N'audience', N'khán giả', N'/ˈɑdiəns/', N'The audience clapped loudly when the singer walked onto the stage.', N'https://assets.silaflow.com/vocab/9a615825-6a1c-44a5-b2da-31d135a3f148.png', 'NOUN', 'B2'),
    (N'enjoy', N'thích thú, tận hưởng', N'/ɛnˈʤɔɪ/', N'My grandparents enjoy walking in the park every morning.', N'https://assets.silaflow.com/vocab/326914a0-cced-4fe3-a88a-27682bea4355.png', 'VERB', 'B2'),
    (N'please', N'làm hài lòng', N'/pliz/', N'She always tries to please her parents by working hard at school.', N'https://assets.silaflow.com/vocab/0114c659-a47a-4607-b8cd-7dde137554d0.png', 'VERB', 'B2'),
    (N'support', N'nuôi, chu cấp', N'/səˈpɔrt/', N'He works two jobs to support his family.', N'https://assets.silaflow.com/vocab/04986178-a9a5-4429-aa23-90c02368f03c-1792745889674.jpg', 'VERB', 'B2'),
    (N'assist', N'hỗ trợ', N'/əˈsɪst/', N'Volunteers assist elderly neighbours with their shopping every Saturday morning.', N'https://assets.silaflow.com/vocab/65ba8f27-40ca-46e9-bbdd-13afc18ba92c.png', 'VERB', 'B2'),
    (N'kind', N'tốt bụng', N'/kaɪnd/', N'A kind neighbour helped me carry my heavy shopping bags upstairs.', N'https://assets.silaflow.com/vocab/3b346166-5d58-42cf-8cc0-fd582b11de76-1792745889663.jpg', 'ADJECTIVE', 'B2'),
    (N'sympathetic', N'thông cảm, đồng cảm', N'/ˌsɪmpəˈθɛtɪk/', N'My teacher was very sympathetic when I told her about my problems.', N'https://assets.silaflow.com/vocab/2a44f2da-5c97-43e7-9dfe-5e119d77466e.png', 'ADJECTIVE', 'B2'),
    (N'likeable', N'dễ mến, dễ gần', N'/ˈlaɪkəbəl/', N'Everyone in our class thinks Tom is a very likeable boy.', N'https://assets.silaflow.com/vocab/6340fe76-2146-4112-8085-6d55a4b4f1cf.png', 'ADJECTIVE', 'B2')
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_destination_b2_10 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

/* =================================================================================
   COLLECTION: 600 Essential Words for the TOEIC — 167 từ / 14 unit (CEFR: không rõ)
   ================================================================================= */
DECLARE @catId_senglish_toeic_600_essential_words BIGINT, @setId_senglish_toeic_600_essential_words BIGINT;

-- 1) Category (guard theo slug UNIQUE)
IF NOT EXISTS (SELECT 1 FROM categories WHERE slug = 'tu-vung-senglish-toeic-600-essential-words')
BEGIN
    INSERT INTO categories (name, slug, description, display_order, created_at, updated_at)
    VALUES (N'Từ vựng 600 Essential Words for the TOEIC', 'tu-vung-senglish-toeic-600-essential-words',
            N'Bộ từ vựng "600 Essential Words for the TOEIC" — 167 từ theo chủ đề (nguồn: senglish.net, bộ FREE).',
            10, SYSDATETIME(), SYSDATETIME());
END
SELECT @catId_senglish_toeic_600_essential_words = id FROM categories WHERE slug = 'tu-vung-senglish-toeic-600-essential-words';

-- 2) Vocabulary set (guard theo slug UNIQUE)
IF NOT EXISTS (SELECT 1 FROM vocabulary_sets WHERE slug = 'senglish-toeic-600-essential-words')
BEGIN
    INSERT INTO vocabulary_sets (name, slug, description, thumbnail_url, level,
                                 access_level, display_order, is_published, created_at, updated_at)
    VALUES (N'600 Essential Words for the TOEIC', 'senglish-toeic-600-essential-words',
            N'600 Essential Words for the TOEIC — 622 từ, các mức CEFR: không rõ.',
            NULL, 'B1', 'FREE', 10, 1, SYSDATETIME(), SYSDATETIME());
END
SELECT @setId_senglish_toeic_600_essential_words = id FROM vocabulary_sets WHERE slug = 'senglish-toeic-600-essential-words';

-- 3) Nối set <-> category
IF NOT EXISTS (SELECT 1 FROM vocabulary_set_categories
               WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND category_id = @catId_senglish_toeic_600_essential_words)
    INSERT INTO vocabulary_set_categories (vocabulary_set_id, category_id)
    VALUES (@setId_senglish_toeic_600_essential_words, @catId_senglish_toeic_600_essential_words);

-- Unit 1: 01. Contract (15 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 1)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 1 – 01. Contract', N'01. Contract — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 1, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_1 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 1);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_1, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'abide by', N'tuân theo', N'/əˈbaid bai/', N'All employees must abide by the rules stated in the contract.', N'https://assets.silaflow.com/vocab/19bf7832-2311-43dc-b1b5-9717cea112ae.png', 'PHRASAL_VERB', NULL),
    (N'agree', N'đồng ý', N'/əˈɡriː/', N'After a long talk, both companies agreed to sign the contract.', N'https://assets.silaflow.com/vocab/f1fd8a18-0634-4fe3-baa3-4f87b2afb451.png', 'VERB', NULL),
    (N'agreement', N'thỏa thuận', N'/əˈɡriːmənt/', N'Both companies signed the agreement after a long meeting on Monday.', N'https://assets.silaflow.com/vocab/0da0b5ff-4a58-48f8-814c-f5ff63cae906.png', 'NOUN', NULL),
    (N'assurance', N'lời cam đoan', N'/ə''ʃʊ(ə)rəns/', N'The manager gave us his assurance that the contract would be ready on Friday.', N'https://assets.silaflow.com/vocab/9be34a54-b1f8-4358-ab28-50bfe06dcd74.png', 'NOUN', NULL),
    (N'cancellation', N'sự hủy bỏ', N'/kæn.səl''eiʃən/', N'The cancellation of the contract surprised everyone in the office.', N'https://assets.silaflow.com/vocab/80d19f77-6644-4e5d-914a-85d172b23660.png', 'NOUN', NULL),
    (N'determine', N'xác định', N'/dɪˈtɜːmɪn/', N'We need to check the contract to determine who is responsible for the delay.', N'https://assets.silaflow.com/vocab/3d24eab5-c170-46f4-a560-6e8d0519fac6.png', 'VERB', NULL),
    (N'engage', N'thuê, tuyển dụng', N'/ɪnˈɡeɪdʒ/', N'The company plans to engage a lawyer to review the contract.', N'https://assets.silaflow.com/vocab/4303e944-5ece-4071-9d8c-068770f78909-1792749830044.jpg', 'VERB', NULL),
    (N'establish', N'thành lập', N'/ɪˈstæblɪʃ/', N'The two companies want to establish a long-term business relationship.', N'https://assets.silaflow.com/vocab/ad1dbc23-4aa1-48c3-9204-a94dcb36a1ef.png', 'VERB', NULL),
    (N'obligate', N'bắt buộc', N'/ˈɒblɪɡeɪt/', N'The contract obligates the company to pay workers every two weeks.', N'https://assets.silaflow.com/vocab/b00b3fc9-02fa-40dc-982a-6a3d793b9cbc.png', 'VERB', NULL),
    (N'obligation', N'nghĩa vụ, bổn phận', N'/ˌɒblɪˈɡeɪʃn̩/', N'Both companies must meet their obligations under the signed contract.', N'https://assets.silaflow.com/vocab/48874d20-11b0-4b37-a481-334e127c6198-1792749830010.jpg', 'NOUN', NULL),
    (N'party', N'bên (trong hợp đồng)', N'/ˈpɑːti/', N'Both parties must sign the contract before the deal becomes official.', N'https://assets.silaflow.com/vocab/7b837e16-d0db-4868-bc8e-218c682285b5-1792749830021.jpg', 'NOUN', NULL),
    (N'provision', N'điều khoản', N'/prəˈvɪʒn̩/', N'The contract includes a provision that allows either side to cancel with notice.', N'https://assets.silaflow.com/vocab/9841a602-7f03-4c64-a356-0ffb4e343719-1792749830026.jpg', 'NOUN', NULL),
    (N'resolve', N'giải quyết', N'/rɪˈzɒlv/', N'The two companies met to resolve their dispute over the contract.', N'https://assets.silaflow.com/vocab/ff4955e9-e9b2-41a1-a868-ae680b614d1e.png', 'VERB', NULL),
    (N'specific', N'cụ thể', N'/spi''sifik/', N'The contract lists specific dates for each payment.', N'https://assets.silaflow.com/vocab/8e42ad83-79b4-4630-aecf-76a3daae3a5c.png', 'ADJECTIVE', NULL),
    (N'engagement', N'lịch hẹn (công việc)', N'/in''geidʒmənt/', N'She has a speaking engagement at the business conference on Friday.', N'https://assets.silaflow.com/vocab/d4129059-552f-43e9-a13f-abecbac87c5f-1792749829983.jpg', 'NOUN', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_1 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 2: 02. Marketing (13 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 2)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 2 – 02. Marketing', N'02. Marketing — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 2, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_2 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 2);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_2, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'attract', N'thu hút', N'/əˈtrækt/', N'A big sale in the window will attract more customers to our store.', N'https://assets.silaflow.com/vocab/25e8b7b3-da85-410f-9190-338ff0547195-1792749829990.jpg', 'VERB', NULL),
    (N'compare', N'so sánh, đối chiếu', N'/kəmˈpeə/', N'Before buying a phone, I always compare prices in different online shops.', N'https://assets.silaflow.com/vocab/9692a29c-e474-4f17-a4c3-fbd6cc172990.png', 'VERB', NULL),
    (N'competition', N'sự cạnh tranh', N'/UK ​ /kɒmpəˈtɪʃən/ US ​ /kɑːmpəˈtɪʃən/', N'Our company faces strong competition from several new online stores this year.', N'https://assets.silaflow.com/vocab/ee52fd39-bb1c-4365-b28a-c3d07594053d-1792749829999.jpg', 'NOUN', NULL),
    (N'consume', N'tiêu thụ', N'/kənˈsjuːm/', N'This old factory consumes a lot of energy every month.', N'https://assets.silaflow.com/vocab/57770441-3a07-4468-86fc-3a22eed1e09f.png', 'VERB', NULL),
    (N'consumer', N'người tiêu dùng, người tiêu thụ', N'/kənˈsjuːmə/', N'Most consumers compare prices online before they buy a new phone.', N'https://assets.silaflow.com/vocab/37f199c8-6f1a-45c3-a99c-f4fd8cf08ea1.png', 'NOUN', NULL),
    (N'productive', N'hiệu quả, năng suất', N'/prəˈdʌktɪv/', N'Our marketing team had a very productive meeting about the new campaign.', N'https://assets.silaflow.com/vocab/c90d85fd-dc82-4322-9279-f00b2256d36b-1792749830058.jpg', 'ADJECTIVE', NULL),
    (N'convince', N'thuyết phục', N'/kənˈvɪns/', N'The sales team convinced the store owner to try their new product.', N'https://assets.silaflow.com/vocab/fe43404c-39ac-4083-871e-24bed9509ae7.png', 'VERB', NULL),
    (N'currently', N'hiện thời, hiện nay', N'/''kʌrəntli/', N'Our marketing team is currently working on a new advertising campaign.', N'https://assets.silaflow.com/vocab/b2f7ec56-bb6c-4fed-a11f-1b7c7725ce5a.png', 'ADVERB', NULL),
    (N'fad', N'mốt nhất thời', N'/fæd/', N'Those colorful rubber bracelets were just a fad, and nobody wears them now.', N'https://assets.silaflow.com/vocab/26e1a180-88b7-4401-98dd-08938745cae8-1792749830059.jpg', 'NOUN', NULL),
    (N'inspiration', N'nguồn cảm hứng', N'/ˌɪnspəˈreɪʃən/', N'The beautiful garden was the inspiration for her new advertising campaign.', N'https://assets.silaflow.com/vocab/e50e89e0-d35d-4094-89f8-3bf421774393.png', 'NOUN', NULL),
    (N'market', N'thị trường', N'/ˈmɑːkɪt/', N'The company wants to enter the Asian market with its new phone.', N'https://assets.silaflow.com/vocab/12d9b864-9e66-48f1-8d7e-61552b0dd4f2-1792749829615.jpg', 'NOUN', NULL),
    (N'persuasion', N'sự thuyết phục', N'/pə''sweiʤn/', N'With a little persuasion, she agreed to try the new product.', N'https://assets.silaflow.com/vocab/0c603a4f-692c-4c78-8cd4-096d01d06de3.png', 'NOUN', NULL),
    (N'satisfaction', N'sự hài lòng', N'/,sætis''fækʃn/', N'Customer satisfaction is the main goal of our marketing team.', N'https://assets.silaflow.com/vocab/3a4ae3dd-081c-4d5a-99ea-35db4b27513f.png', 'NOUN', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_2 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 3: 03. Warranties (14 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 3)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 3 – 03. Warranties', N'03. Warranties — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 3, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_3 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 3);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_3, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'characteristic', N'đặc trưng', N'/ˌkærəktəˈrɪstɪk/', N'The warm color is characteristic of products made by this company.', N'https://assets.silaflow.com/vocab/83bd5c8a-98cd-4068-a45e-e72511d1e6bb-1792749830056.jpg', 'ADJECTIVE', NULL),
    (N'consequence', N'hậu quả', N'/ˈkɒnsɪkwəns/', N'If you ignore the warranty rules, the consequence may be a very expensive repair.', N'https://assets.silaflow.com/vocab/1105e20f-c1c1-4ff8-a1b6-12635e1b2229.png', 'NOUN', NULL),
    (N'consider', N'cân nhắc', N'/kənˈsɪdə/', N'We are considering a longer warranty before we buy the new laptop.', N'https://assets.silaflow.com/vocab/e1fa7499-4167-46d4-95cd-a06ebd464926.png', 'VERB', NULL),
    (N'cover', N'chi trả, bao gồm (bảo hành)', N'/ˈkʌvə/', N'The warranty will cover repairs if the laptop breaks within two years.', N'https://assets.silaflow.com/vocab/0bcbbb78-da02-4154-a66b-2dc56b6df1be-1792749831464.jpg', 'VERB', NULL),
    (N'expiration', N'sự hết hạn', N'/ɪkˈspaɪə/', N'The expiration of our warranty is next month, so call the store soon.', N'https://assets.silaflow.com/vocab/ee0cd45a-b29e-473a-8877-c738bebe7834-1792749830101.jpg', 'NOUN', NULL),
    (N'frequently', N'thường xuyên', N'/ˈfriːkwəntli/', N'Buses frequently stop here during the busy morning hours.', N'https://assets.silaflow.com/vocab/a0184291-2bf3-4383-9367-e221f85b2dc5.png', 'ADVERB', NULL),
    (N'imply', N'ngụ ý', N'/ɪmˈplaɪ/', N'The warranty card seems to imply that repairs are free for one year.', N'https://assets.silaflow.com/vocab/25f47218-0163-4775-be3f-83e30a893be1-1792749830119.jpg', 'VERB', NULL),
    (N'promise', N'lời hứa', N'/ˈprɒmɪs/', N'The company made a promise to repair any broken product for free.', N'https://assets.silaflow.com/vocab/1294b8fe-8c66-4fba-853f-37a077ac1303.png', 'NOUN', NULL),
    (N'protect', N'bảo vệ', N'/prəˈtekt/', N'This warranty will protect you if the product breaks within one year.', N'https://assets.silaflow.com/vocab/f1ac153c-2a57-4464-93da-debaf5f492d8.png', 'VERB', NULL),
    (N'reputation', N'danh tiếng', N'/ˌrepjʊˈteɪʃn̩/', N'This company has a good reputation for fast and friendly customer service.', N'https://assets.silaflow.com/vocab/b3fe5d18-9f40-46b1-b14b-19c0c465846a.png', 'NOUN', NULL),
    (N'require', N'đòi hỏi, yêu cầu', N'/rɪˈkwaɪə/', N'The warranty requires you to keep the receipt as proof of purchase.', N'https://assets.silaflow.com/vocab/072836e6-3be3-4932-afed-c817f765a459-1792749830082.jpg', 'VERB', NULL),
    (N'variety', N'sự đa dạng', N'/və''raiəti/', N'The store offers a variety of warranty plans for new laptops.', N'https://assets.silaflow.com/vocab/9fa03997-2cdf-438c-8136-8f51efe9969b.png', 'NOUN', NULL),
    (N'coverage', N'phạm vi bảo hiểm', N'/ˈkʌv(ə)rɪdʒ/', N'Does your travel insurance include coverage for lost luggage?', N'https://assets.silaflow.com/vocab/18488098-bc49-4795-bb9f-da88b822a655-1792749830107.jpg', 'NOUN', NULL),
    (N'warranty', N'giấy bảo hành, sự bảo hành', N'/''wɔrənti/', N'The phone is still under warranty, so the repair is free.', N'https://assets.silaflow.com/vocab/2db4164b-7748-4980-af3f-f1c5ea562016.png', 'NOUN', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_3 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 4: 04. Business Planning (12 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 4)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 4 – 04. Business Planning', N'04. Business Planning — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 4, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_4 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 4);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_4, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'address', N'bài diễn văn', N'/əˈdres/', N'The CEO gave an address to all the staff about next year''s plans.', N'https://assets.silaflow.com/vocab/8d544544-4e06-407e-b395-63b34eff3c31-1792749830099.jpg', 'NOUN', NULL),
    (N'avoid', N'tránh', N'/əˈvɔɪd/', N'We should avoid spending too much money on advertising this year.', N'https://assets.silaflow.com/vocab/6752166b-a3e7-4d79-a1e1-25a8386c9112.png', 'VERB', NULL),
    (N'demonstrate', N'chứng minh, cho thấy', N'/ˈdemənstreɪt/', N'The sales results demonstrate that our new marketing plan is working well.', N'https://assets.silaflow.com/vocab/5068dddc-b128-4e2b-93a3-f9cc25786385-1792749830083.jpg', 'VERB', NULL),
    (N'develop', N'phát triển', N'/dɪˈveləp/', N'She plans to develop her idea into a full business plan this month.', N'https://assets.silaflow.com/vocab/4bffa8b3-d199-4ec6-b98c-6890b2656689-1792749830138.jpg', 'VERB', NULL),
    (N'evaluate', N'đánh giá', N'/ɪˈvæljʊeɪt/', N'We need to evaluate the results before we change our sales plan.', N'https://assets.silaflow.com/vocab/6d336660-1474-4c75-85e1-234f18277e75.png', 'VERB', NULL),
    (N'gather', N'thu thập', N'/ˈɡæðə/', N'We need to gather more data before we finish the business plan.', N'https://assets.silaflow.com/vocab/2caf9f8a-5641-407b-878b-c392617f88a6-1792749830111.jpg', 'VERB', NULL),
    (N'offer', N'đề nghị, đưa ra', N'/ˈɒfə/', N'The company offered Maria a better job in the marketing department.', N'https://assets.silaflow.com/vocab/e3c9ca68-266f-4684-a997-00b78690d7ec.png', 'VERB', NULL),
    (N'primarily', N'chủ yếu', N'/prai''merəli/', N'Our company is primarily focused on selling software to small businesses.', N'https://assets.silaflow.com/vocab/c7c6b374-fca7-44e7-b7cf-5e62a751b6c0-1792749829997.jpg', 'ADVERB', NULL),
    (N'risk', N'rủi ro', N'/rɪsk/', N'Investing all our money in one project is a serious risk.', N'https://assets.silaflow.com/vocab/b4f824a6-0ba6-4476-8dcd-ba1d01d77927.png', 'NOUN', NULL),
    (N'strategy', N'chiến lược', N'/ˈstrætədʒi/', N'Our marketing team created a new strategy to attract more customers.', N'https://assets.silaflow.com/vocab/e6709a8b-5321-4d82-ad14-9b6771e58932-1792749830123.jpg', 'NOUN', NULL),
    (N'strong', N'vững chắc', N'/strɒŋ/', N'The company has a strong plan for growing its business next year.', N'https://assets.silaflow.com/vocab/58af4342-ad2a-4c56-a817-84da9e24eaed-1792749829614.jpg', 'ADJECTIVE', NULL),
    (N'substitution', N'sự thay thế', N'/,sʌsti''tjʊ:ʃn/', N'The coach made a substitution late in the game to give the team fresh energy.', N'https://assets.silaflow.com/vocab/96cac833-e40e-4099-a37b-81deedb8491d-1792749830142.jpg', 'NOUN', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_4 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 5: 05. Conferences (13 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 5)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 5 – 05. Conferences', N'05. Conferences — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 5, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_5 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 5);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_5, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'conference', N'hội nghị', N'/ˈkɑn·fər·əns, -frəns/', N'Many teachers travel to the city each year to attend the education conference.', N'https://assets.silaflow.com/vocab/95cafa4d-fd43-4c1e-a990-df7abea00fda.png', 'NOUN', NULL),
    (N'accommodate', N'chứa được, cung cấp chỗ ở', N'/əˈkɒmədeɪt/', N'The hotel can accommodate up to three hundred guests for the conference.', N'https://assets.silaflow.com/vocab/cc463c46-ab7f-45ce-b40f-51c5b5ef9301-1792749830154.jpg', 'VERB', NULL),
    (N'arrangement', N'sự sắp xếp, sự chuẩn bị', N'/əˈreɪndʒmənt/', N'We made all the arrangements for the conference hotel and meals last week.', N'https://assets.silaflow.com/vocab/a0a7ddb1-84bb-421a-a154-922159e14842.png', 'NOUN', NULL),
    (N'association', N'hiệp hội', N'/əˌsəʊʃiˈeɪʃn̩/', N'She joined the national teachers'' association to meet others at its yearly conference.', N'https://assets.silaflow.com/vocab/1185b2b8-ac49-4eb2-a85a-9323f12a77ea.png', 'NOUN', NULL),
    (N'attend', N'tham dự', N'/əˈtend/', N'Over two hundred people will attend the marketing conference next week.', N'https://assets.silaflow.com/vocab/b185aff5-e115-4e40-80e7-1df77eeb190d-1792749830158.jpg', 'VERB', NULL),
    (N'get in touch', N'liên lạc với', N'/ˈɡet ɪn tʌtʃ/', N'Please get in touch with the conference organizer before Friday to confirm your seat.', N'https://assets.silaflow.com/vocab/f68973d7-dae3-4be3-8b8e-133a8b169ca6.png', NULL, NULL),
    (N'hold', N'chứa được', N'/həʊld/', N'This conference hall can hold up to 200 people.', N'https://assets.silaflow.com/vocab/e5cd27ef-ecc5-4a9d-bf73-9bd341388da7-1792749830162.jpg', 'VERB', NULL),
    (N'location', N'địa điểm', N'/ləʊˈkeɪʃn̩/', N'The location of the conference was changed to a hotel near the airport.', N'https://assets.silaflow.com/vocab/45a3516f-29d1-4c97-a7ba-7099df760c61.png', 'NOUN', NULL),
    (N'overcrowded', N'quá đông, chật ních', N'/ˌəʊvəˈkraʊdɪd/', N'The conference hall was overcrowded, so some people had to stand at the back.', N'https://assets.silaflow.com/vocab/1cfdabf6-1914-4639-8a63-0e9f0debe89f-1792749829937.jpg', 'ADJECTIVE', NULL),
    (N'register', N'đăng ký', N'/ˈredʒɪstə/', N'Please register online before the conference starts on Monday morning.', N'https://assets.silaflow.com/vocab/64c78ef7-3bee-47a3-b149-ad5df3c1d447.png', 'VERB', NULL),
    (N'select', N'chọn, lựa chọn', N'/səˈlekt/', N'Please select a seat for the conference from the list.', N'https://assets.silaflow.com/vocab/24bdba5e-0f37-4d49-8990-8c4f40905807.png', 'VERB', NULL),
    (N'session', N'phiên họp', N'/ˈseʃn/', N'I signed up for the afternoon session at the marketing conference.', N'https://assets.silaflow.com/vocab/5c233cc5-7a71-448b-8245-a394ef5e4998.png', 'NOUN', NULL),
    (N'take part in', N'tham gia, tham dự', N'/teɪk pɑːt ɪn/', N'Many students want to take part in the conference next week.', N'https://assets.silaflow.com/vocab/dc1718c7-47d3-412b-8f33-f8a81b64cf8a.png', 'PHRASAL_VERB', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_5 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 6: 06. Computers and Internet (12 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 6)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 6 – 06. Computers and Internet', N'06. Computers and Internet — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 6, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_6 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 6);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_6, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'access', N'quyền truy cập', N'/ˈækses/', N'Only staff with a password can get access to the company''s files.', N'https://assets.silaflow.com/vocab/2c2a3e6d-48b7-489f-8e2a-c52f9a483ea9.png', 'NOUN', NULL),
    (N'allocate', N'phân bổ', N'/ˈæləkeɪt/', N'The company will allocate more money to its new computer network this year.', N'https://assets.silaflow.com/vocab/3a69ef4d-0cd9-4b12-aec9-bcd858c72aa7-1792749830151.jpg', 'VERB', NULL),
    (N'compatible', N'tương thích', N'/kəmˈpætəbl̩/', N'This printer is not compatible with older versions of the computer software.', N'https://assets.silaflow.com/vocab/fa190c84-ff27-499d-8842-f80412da904a.png', 'ADJECTIVE', NULL),
    (N'delete', N'xóa', N'/dɪˈliːt/', N'Please delete the old files from your computer before you leave today.', N'https://assets.silaflow.com/vocab/ae9d1851-5fb2-48c0-9921-6d77ae96ce24-1792749830175.jpg', 'VERB', NULL),
    (N'display', N'màn hình hiển thị', N'/dɪˈspleɪ/', N'The display on my laptop is bright and very clear.', N'https://assets.silaflow.com/vocab/028bfc5b-38e8-4662-add0-d25e37022cec-1792749830195.jpg', 'NOUN', NULL),
    (N'duplicate', N'sao chép', N'/ˈdjuːplɪkeɪt/', N'Please duplicate this file before you edit it on the computer.', N'https://assets.silaflow.com/vocab/fec7c01e-a53d-4a86-9772-c3cdfa484db4.png', 'VERB', NULL),
    (N'figure out', N'tìm ra, hiểu ra', N'/ˈfɪɡə aʊt/', N'The technician figured out why the computer kept shutting down.', N'https://assets.silaflow.com/vocab/34cc37f2-5c33-4caa-9fe1-7d0451f3bf2e.png', 'PHRASAL_VERB', NULL),
    (N'ignore', N'bỏ qua, phớt lờ', N'/ɪɡˈnɔː/', N'Please do not ignore the warning message on your computer screen.', N'https://assets.silaflow.com/vocab/5729341d-97ac-4717-95c0-3a6afe0070ce.png', 'VERB', NULL),
    (N'search', N'tìm kiếm', N'/sɜːtʃ/', N'I often search the internet for cheap flights before I travel.', N'https://assets.silaflow.com/vocab/644ae2d9-d01e-470a-8c1a-aa109ef107a2-1792749831484.jpg', 'VERB', NULL),
    (N'shut down', N'tắt (máy)', N'/ʃʌt daʊn/', N'Please shut down your computer before you leave the office tonight.', N'https://assets.silaflow.com/vocab/0dd7afbc-1166-412a-adc1-d65835494b49.png', 'PHRASAL_VERB', NULL),
    (N'warning', N'lời cảnh báo', N'/''wɔ:niŋ/', N'The computer showed a warning when the battery was almost empty.', N'https://assets.silaflow.com/vocab/18c2a91d-a92c-4c7d-ae7f-899330f33595.png', 'NOUN', NULL),
    (N'failure', N'sự cố, hỏng hóc', N'/''feiljə/', N'A power failure shut down all the computers in the office.', N'https://assets.silaflow.com/vocab/6008338a-73de-46c2-b767-93528dd1491a-1792749830215.jpg', 'NOUN', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_6 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 7: 07. Office Technology (13 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 7)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 7 – 07. Office Technology', N'07. Office Technology — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 7, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_7 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 7);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_7, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'affordable', N'giá phải chăng', N'/əˈfɔːdəbl̩/', N'The office bought an affordable printer that fit our small budget.', N'https://assets.silaflow.com/vocab/e09fa8e7-fc1e-4c52-8175-7da095c99f98-1792749830210.jpg', 'ADJECTIVE', NULL),
    (N'as needed', N'khi cần thiết', N'/əz ˈniːdɪd/', N'You can print extra copies of the report as needed during the meeting.', N'https://assets.silaflow.com/vocab/4e2d3a8b-886f-4751-ab40-f09daf97f4bf-1792749830179.jpg', NULL, NULL),
    (N'be in charge of', N'phụ trách, chịu trách nhiệm về', N'/bi ɪn tʃɑːdʒ ɒv/', N'Maria will be in charge of ordering new printers for the office.', N'https://assets.silaflow.com/vocab/2fbe456f-45b3-4ce5-aa83-6afc156e11c5.png', NULL, NULL),
    (N'capacity', N'sức chứa', N'/kəˈpæsɪti/', N'The new meeting room has a capacity of fifty people.', N'https://assets.silaflow.com/vocab/a073ff8f-ca83-4697-ac16-2e78d23aa379.png', 'NOUN', NULL),
    (N'durable', N'lâu bền', N'/ˈdjʊərəbl̩/', N'This printer is durable, so we can use it in the office for years.', N'https://assets.silaflow.com/vocab/7f1596bd-86a8-42ee-aff5-f2c115c23841-1792749830293.jpg', 'ADJECTIVE', NULL),
    (N'initiative', N'tính chủ động', N'/ɪˈnɪʃətɪv/', N'Lisa showed initiative at work by fixing the printer problem herself.', N'https://assets.silaflow.com/vocab/98886b3d-d4e4-4551-bfc7-b190c006d7bf.png', 'NOUN', NULL),
    (N'initiate', N'khởi động', N'/ɪˈnɪʃɪeɪt/', N'Press this button to initiate the software update on your computer.', N'https://assets.silaflow.com/vocab/02a54de9-7149-451a-aa67-6f0f68296c6b.png', 'VERB', NULL),
    (N'physically', N'về thể chất', N'/''fizikli:/', N'Working long hours at a desk can make you physically tired.', N'https://assets.silaflow.com/vocab/86b0e816-b296-4d2a-9be1-3073e3491390.png', 'ADVERB', NULL),
    (N'provider', N'nhà cung cấp', N'/prəˈvaɪdə/', N'Our internet provider fixed the connection problem at the office this morning.', N'https://assets.silaflow.com/vocab/24041b66-8641-4ce0-ab21-fdbeb4a0fa20.png', 'NOUN', NULL),
    (N'recur', N'tái diễn, lặp lại', N'/rɪˈkɜː/', N'The printer error keeps recurring, so we need to call technical support.', N'https://assets.silaflow.com/vocab/b1abb9a1-505f-4ed3-9856-d6e55bd1d0f9-1792749830230.jpg', 'VERB', NULL),
    (N'reduction', N'sự giảm giá, sự cắt giảm', N'/rɪˈdʌkʃn̩/', N'The store announced a ten percent reduction in the price of printers.', N'https://assets.silaflow.com/vocab/79f54813-296c-4c0d-b3d9-f819c00a6827.png', 'NOUN', NULL),
    (N'stay on top of', N'nắm bắt kịp thời', N'/steɪ ɒn tɒp ɒv/', N'She uses a task app to stay on top of her daily work.', N'https://assets.silaflow.com/vocab/f6bba043-1f77-4242-9c30-f20a083bec23-1792749830219.jpg', 'PHRASAL_VERB', NULL),
    (N'stock', N'trữ hàng, bổ sung hàng', N'/stɒk/', N'Workers stock the office supply cabinet with paper and printer ink every Monday.', N'https://assets.silaflow.com/vocab/cf63e1c4-8820-4362-8ba7-c84d333ce9f5.png', 'VERB', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_7 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 8: 08. Office Procedures (12 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 8)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 8 – 08. Office Procedures', N'08. Office Procedures — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 8, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_8 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 8);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_8, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'appreciate', N'cảm kích', N'/əˈpriːʃieɪt/', N'I really appreciate your help with the report this morning.', N'https://assets.silaflow.com/vocab/4daf2bee-4c55-4ae9-a1f3-519c944ec3f8-1792749829614.jpg', 'VERB', NULL),
    (N'expose', N'cho tiếp xúc với', N'/bi ɪkˈspəʊzd tuː/', N'The training program will expose new employees to different office procedures.', N'https://assets.silaflow.com/vocab/1e7c45d7-317d-4851-9d7a-c877ccfd1d49-1792749830225.jpg', 'VERB', NULL),
    (N'bring in', N'thuê, mời (người từ bên ngoài)', N'/brɪŋ ɪn/', N'We brought in an outside expert to help with the new project.', N'https://assets.silaflow.com/vocab/81173164-7c59-4173-b1cb-649770bcca19.png', 'PHRASAL_VERB', NULL),
    (N'casual', N'thoải mái, không trang trọng', N'/ˈkæʒʊəl/', N'Our office has a casual dress code on Fridays, so jeans are fine.', N'https://assets.silaflow.com/vocab/23dfb261-4c6c-467d-97bc-1d2eac94d104.png', 'ADJECTIVE', NULL),
    (N'code', N'quy tắc ứng xử', N'/kəʊd/', N'Employees must follow the company''s code of conduct at all times.', N'https://assets.silaflow.com/vocab/0d0682e4-92eb-41f1-959d-386ee6b354ee-1792749830251.jpg', 'NOUN', NULL),
    (N'glimpse', N'cái nhìn thoáng qua', N'/ɡlɪmps/', N'She caught a glimpse of the new manager in the office hallway.', N'https://assets.silaflow.com/vocab/634abe39-d3d6-40c4-a952-051d8cad98e4.png', 'NOUN', NULL),
    (N'made of', N'được làm từ', N'/ˈmeɪd ɒv/', N'The new office desks are made of strong, recycled wood.', N'https://assets.silaflow.com/vocab/7696c871-d83c-4a95-bcee-8a136d450bf3.png', NULL, NULL),
    (N'out of', N'hết', N'/aʊt ɒv/', N'We are out of printer paper, so please order more today.', N'https://assets.silaflow.com/vocab/fd0e94f7-75f1-4c20-ba7b-5f91df9ba933.png', 'PREPOSITION', NULL),
    (N'outdated', N'lỗi thời', N'/aʊtˈdeɪtɪd/', N'Our office still uses an outdated filing system that wastes a lot of time.', N'https://assets.silaflow.com/vocab/c8b54669-6449-4dfa-9f07-66a40ebc8a4d.png', 'ADJECTIVE', NULL),
    (N'practice', N'luyện tập', N'/ˈpræktɪs/', N'I practice speaking English with my friend every evening after work.', N'https://assets.silaflow.com/vocab/c362c9eb-f83b-4aae-8e07-b8031ccb5d8d.png', 'VERB', NULL),
    (N'reinforce', N'củng cố', N'/ˌriːɪnˈfɔːs/', N'Regular practice will reinforce what employees learn in training.', N'https://assets.silaflow.com/vocab/92064567-5c00-4c78-9c07-a5db604ff9d4-1792749830310.jpg', 'VERB', NULL),
    (N'verbally', N'bằng lời nói', N'/''vɜ:bəli/', N'The manager verbally agreed to the plan, but she has not signed anything yet.', N'https://assets.silaflow.com/vocab/bc22115a-7dc0-41b3-8cd1-a834c147b346-1792749830275.jpg', 'ADVERB', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_8 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 9: 09. Electronics (12 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 9)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 9 – 09. Electronics', N'09. Electronics — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 9, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_9 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 9);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_9, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'disk', N'đĩa (máy tính)', N'/dɪsk/', N'I saved all my work files on a disk before leaving the office.', N'https://assets.silaflow.com/vocab/23dcb22c-b1a5-4eec-b497-899263d27609-1792749830263.jpg', 'NOUN', NULL),
    (N'facilitate', N'làm cho dễ dàng, làm cho thuận tiện', N'/fəˈsɪlɪteɪt/', N'New software can facilitate communication between teams in different offices.', N'https://assets.silaflow.com/vocab/1e59057f-b747-4789-9257-fd0f67aa5365-1792749830260.jpg', 'VERB', NULL),
    (N'network', N'mạng máy tính', N'/ˈnetwɜːk/', N'The office network was down, so nobody could share files.', N'https://assets.silaflow.com/vocab/4f6c1bf0-54d6-464a-9235-04d8525cfb2a-1792749830365.jpg', 'NOUN', NULL),
    (N'popularity', N'sự phổ biến', N'/ˌpɒpjʊˈlærɪti/', N'The popularity of electric bikes has grown quickly in our city.', N'https://assets.silaflow.com/vocab/e2cf957d-37b8-4d0f-9dc3-6996acae6500.png', 'NOUN', NULL),
    (N'process', N'xử lý', N'/ˈprəʊses/', N'The bank will process your loan application within three working days.', N'https://assets.silaflow.com/vocab/e3093c2c-9bee-40b1-8174-55f969262ad3-1792749830235.jpg', 'VERB', NULL),
    (N'replace', N'thay thế', N'/rɪˈpleɪs/', N'You should replace the old battery before your laptop stops working.', N'https://assets.silaflow.com/vocab/50a45d88-9e39-4449-b410-a3563b992975-1792749830237.jpg', 'VERB', NULL),
    (N'revolution', N'cuộc cách mạng', N'/ˌrevəˈluːʃn̩/', N'The smartphone started a revolution in the way people shop and communicate.', N'https://assets.silaflow.com/vocab/c7e556f5-500a-47d0-b3d3-fadf21fb4415-1792749830331.jpg', 'NOUN', NULL),
    (N'sharp', N'đột ngột, mạnh', N'/ʃɑːp/', N'There was a sharp drop in laptop prices after the new model came out.', N'https://assets.silaflow.com/vocab/53014d2a-b4a5-4096-8ad3-e69cc199905c.png', 'ADJECTIVE', NULL),
    (N'skill', N'kỹ năng', N'/skɪlz/', N'Good computer skills help you find a job in an electronics company.', N'https://assets.silaflow.com/vocab/2f360714-a480-42d7-9429-407053ba7733.png', 'NOUN', NULL),
    (N'software', N'phần mềm', N'/ˈsɒftweə/', N'The office updated its accounting software to make reports faster to create.', N'https://assets.silaflow.com/vocab/d4b8bb8d-425a-4091-b694-3dd82c06da05.png', 'NOUN', NULL),
    (N'store', N'lưu trữ', N'/stɔːr/', N'This small device can store thousands of photos and music files.', N'https://assets.silaflow.com/vocab/94e5005b-2bfb-4385-924b-1792787b974d-1792749829615.jpg', 'VERB', NULL),
    (N'technical', N'kỹ thuật', N'/ˈteknɪkl̩/', N'Our technical team fixed the computer problem in less than an hour.', N'https://assets.silaflow.com/vocab/32003835-7080-4bbb-84d9-5897e4e58a8e.png', 'ADJECTIVE', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_9 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 10: 10. Correspondence (13 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 10)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 10 – 10. Correspondence', N'10. Correspondence — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 10, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_10 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 10);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_10, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'assemble', N'thu thập, tập hợp', N'/əˈsembl̩/', N'Please assemble all the documents before you send the letter to the client.', N'https://assets.silaflow.com/vocab/58daa764-1eae-47de-8b22-b361a68ce45f-1792749830315.jpg', 'VERB', NULL),
    (N'beforehand', N'trước, từ trước', N'/bɪˈfɔːhænd/', N'Please send the documents to our office a day beforehand so we can review them.', N'https://assets.silaflow.com/vocab/3bd2858b-a1a8-48f2-80c7-eb6b2908edc1.png', 'ADVERB', NULL),
    (N'complicated', N'phức tạp', N'/ˈkɒmplɪkeɪtɪd/', N'The instructions in this email were too complicated for me to follow.', N'https://assets.silaflow.com/vocab/61e20c78-93cd-4f25-8299-23d380c45114.png', 'ADJECTIVE', NULL),
    (N'courier', N'người chuyển phát', N'/ˈkʊrɪə/', N'The office sent the signed contract to the client by courier.', N'https://assets.silaflow.com/vocab/2fbc2e13-8225-462c-85a3-679541d02d02.png', 'NOUN', NULL),
    (N'express', N'chuyển phát nhanh', N'/ɪkˈspres/', N'Please send this contract by express mail so it arrives tomorrow.', N'https://assets.silaflow.com/vocab/5606535d-38b4-4f20-bb17-ab70e073dbba-1792749830279.jpg', 'ADJECTIVE', NULL),
    (N'fold', N'gấp lại', N'/fəʊld/', N'Please fold the letter in half before you put it in the envelope.', N'https://assets.silaflow.com/vocab/79a4745c-9edf-470b-9d39-1e7855c3411b.png', 'VERB', NULL),
    (N'layout', N'cách trình bày, bố cục', N'/ˈleɪaʊt/', N'The designer changed the layout of the letter to make it easier to read.', N'https://assets.silaflow.com/vocab/431ca7eb-d9f8-4060-a4a3-e91c9e5d3ac6-1792749830294.jpg', 'NOUN', NULL),
    (N'mention', N'đề cập đến', N'/ˈmenʃn̩/', N'She forgot to mention the meeting time in her email.', N'https://assets.silaflow.com/vocab/eaff36c8-81aa-47b6-bb11-437cbe5469c8.png', 'VERB', NULL),
    (N'petition', N'kiến nghị, thỉnh cầu', N'/pəˈtɪʃn̩/', N'Residents petitioned the city council to build a new park near their homes.', N'https://assets.silaflow.com/vocab/45fdbe76-eae1-49f5-8d9d-ec94bdb6cb43.png', 'VERB', NULL),
    (N'proof', N'hiệu đính, soát lỗi', N'/pruːf/', N'Please proof the letter carefully before you send it to the client.', N'https://assets.silaflow.com/vocab/56361691-fc1a-4caf-9b3e-4a889604ab0d-1792749830308.jpg', 'VERB', NULL),
    (N'registered', N'bảo đảm (thư)', N'/ˈredʒɪstəd/', N'I sent the contract by registered mail so it would not get lost.', N'https://assets.silaflow.com/vocab/454fcb31-70cb-4b76-b55f-9f208ca52a95-1792749830349.jpg', 'ADJECTIVE', NULL),
    (N'revise', N'sửa đổi, chỉnh sửa', N'/rɪˈvaɪz/', N'We need to revise the letter before we send it to the client.', N'https://assets.silaflow.com/vocab/0881ec11-f09f-48dc-aace-3a3475b86d40-1792749830316.jpg', 'VERB', NULL),
    (N'failure', N'sự thất bại', N'/ˈfeɪljər/', N'The failure of the project made the whole team feel disappointed.', N'https://assets.silaflow.com/vocab/7551ec5c-79e0-471b-98d8-6d44bb5ac4e6.png', 'NOUN', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_10 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 11: 11. Job Advertising and Recruiting (12 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 11)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 11 – 11. Job Advertising and Recruiting', N'11. Job Advertising and Recruiting — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 11, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_11 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 11);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_11, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'abundant', N'dồi dào', N'/əˈbʌndənt/', N'The company offers abundant opportunities for new graduates to grow their careers.', N'https://assets.silaflow.com/vocab/e3ae5967-3456-4ed0-a76c-1ce8839075a3.png', 'ADJECTIVE', NULL),
    (N'accomplishment', N'thành tựu', N'/əˈkʌmplɪʃmənt/', N'Winning the sales award was her proudest accomplishment this year.', N'https://assets.silaflow.com/vocab/d828f5bb-3ea1-45a8-8b6e-b97c281514f3.png', 'NOUN', NULL),
    (N'bring together', N'tập hợp', N'/brɪŋ təˈɡeðə/', N'The manager wants to bring together a strong team for the new project.', N'https://assets.silaflow.com/vocab/2a4803b3-d7f9-43d6-a6ee-f3f90d83f67f.png', 'PHRASAL_VERB', NULL),
    (N'candidate', N'ứng viên', N'/ˈkændɪdət/', N'The company received over fifty strong candidates for the manager job.', N'https://assets.silaflow.com/vocab/023d8289-a0cc-4814-919e-f16328457581.png', 'NOUN', NULL),
    (N'come up with', N'nghĩ ra', N'/kʌm ʌp wɪð/', N'Our team needs to come up with a new plan for hiring staff.', N'https://assets.silaflow.com/vocab/a2e03613-9ae4-49e7-9a70-0faedeb7371b.png', 'PHRASAL_VERB', NULL),
    (N'commensurate', N'tương xứng', N'/kəˈmenʃərət/', N'The company offers a salary commensurate with your skills and experience.', N'https://assets.silaflow.com/vocab/654da02a-7b1a-476d-b4ba-5f423d4fc60c.png', 'ADJECTIVE', NULL),
    (N'match', N'phù hợp với', N'/mætʃ/', N'Her skills and experience match the requirements of the job very well.', N'https://assets.silaflow.com/vocab/0e7a7bf8-e29c-4f63-90a1-2f8cfe23ecca-1792749830359.jpg', 'VERB', NULL),
    (N'profile', N'hồ sơ năng lực', N'/ˈprəʊfaɪl/', N'The company posted a job ad describing the ideal candidate''s profile.', N'https://assets.silaflow.com/vocab/cecf996b-2f9f-4152-a95d-8eb528d7d43d-1792749829613.jpg', 'NOUN', NULL),
    (N'qualification', N'bằng cấp, chứng chỉ', N'/ˌkwɒlɪfɪˈkeɪʃn̩z/', N'She has the right qualifications for the job, so the company invited her to interview.', N'https://assets.silaflow.com/vocab/7ac56adb-5548-4ee4-b310-3588050bb411.png', 'NOUN', NULL),
    (N'recruit', N'tuyển dụng', N'/rɪˈkruːt/', N'The company plans to recruit ten new sales staff this month.', N'https://assets.silaflow.com/vocab/fdfefa39-e63e-4066-ab4d-da418e83d823-1792749830335.jpg', 'VERB', NULL),
    (N'submit', N'nộp', N'/səbˈmɪt/', N'You must submit your application before the end of this month.', N'https://assets.silaflow.com/vocab/7bbbeb4c-9e6c-4bd9-83f7-a939eed0d794.png', 'VERB', NULL),
    (N'time-consuming', N'tốn nhiều thời gian', N'/ˈtaɪmkənˈsjuːmɪŋ/', N'Reviewing hundreds of job applications is a time-consuming task for our small team.', N'https://assets.silaflow.com/vocab/bbc821c5-f252-49f8-8ce1-445acb78c1df.png', 'ADJECTIVE', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_11 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 12: 12. Applying and Interviewing (13 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 12)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 12 – 12. Applying and Interviewing', N'12. Applying and Interviewing — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 12, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_12 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 12);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_12, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'ability', N'khả năng, năng lực', N'/əˈbɪləti/', N'Her ability to speak three languages impressed the interviewer.', N'https://assets.silaflow.com/vocab/e292b267-a5ff-40af-bfd1-3dd45f88b569.png', 'NOUN', NULL),
    (N'apply', N'nộp đơn, ứng tuyển', N'/əˈplaɪ/', N'He decided to apply for a job at the new bakery.', N'https://assets.silaflow.com/vocab/e16b1573-6e21-416b-8502-85dd58ba6dc3.png', 'VERB', NULL),
    (N'background', N'lý lịch, trình độ chuyên môn', N'/ˈbækɡraʊnd/', N'Her background in nursing made her a strong candidate for the job.', N'https://assets.silaflow.com/vocab/0b4cdb0e-62d5-4345-983b-7e8a97ff7711-1792749830414.jpg', 'NOUN', NULL),
    (N'be ready for', N'sẵn sàng cho…', N'/bi ˈredi fɔː/', N'She studied hard to be ready for the job interview tomorrow.', N'https://assets.silaflow.com/vocab/093dc4bc-60c9-4be0-9cbc-2d4ae844d233.png', NULL, NULL),
    (N'call in', N'gọi điện đến', N'/kɔːl ɪn/', N'Please call in before nine if you cannot come to the interview.', N'https://assets.silaflow.com/vocab/c43df079-7d9a-4457-aeea-eef655e62f43.png', 'PHRASAL_VERB', NULL),
    (N'confidence', N'sự tự tin', N'/ˈkɒnfɪdəns/', N'Good applicants show confidence during a job interview.', N'https://assets.silaflow.com/vocab/ea909950-9f3c-4f10-8184-f1e3fcdb4ed8.png', 'NOUN', NULL),
    (N'constantly', N'liên tục', N'/ˈkɒnstəntli/', N'The company is constantly looking for talented people to join its team.', N'https://assets.silaflow.com/vocab/eeca3f14-c0f4-4994-b148-f560e4cae0f8.png', 'ADVERB', NULL),
    (N'expert', N'chuyên gia', N'/ˈekspɜːt/', N'The company hired an expert in marketing to lead the new project.', N'https://assets.silaflow.com/vocab/34e5b89c-3cb1-4a44-ae7c-cd92b369e11d-1792749830376.jpg', 'NOUN', NULL),
    (N'follow up', N'liên hệ lại', N'/ˈfɒləʊ ʌp/', N'Please follow up with the manager after your job interview.', N'https://assets.silaflow.com/vocab/f4bd3610-2014-48e1-9452-4142389853d5.png', 'PHRASAL_VERB', NULL),
    (N'hesitate', N'do dự, lưỡng lự', N'/ˈhezɪteɪt/', N'Don''t hesitate to ask questions during your job interview.', N'https://assets.silaflow.com/vocab/cf93ef87-deff-4ee3-a566-cd13cc6097ba.png', 'VERB', NULL),
    (N'present', N'trình bày', N'/prɪˈzent/', N'She will present her ideas to the hiring team tomorrow.', N'https://assets.silaflow.com/vocab/04da0869-61ff-44de-9276-16f210f7140f.png', 'VERB', NULL),
    (N'presentation', N'bài thuyết trình', N'/ˌpreznˈteɪʃn̩/', N'She gave a clear presentation about the new project to her team.', N'https://assets.silaflow.com/vocab/c5a372f5-2724-4c31-9736-23d1803377a0.png', 'NOUN', NULL),
    (N'weakness', N'điểm yếu', N'/ˈwiːknəs/', N'In the interview, she said her biggest weakness was speaking in public.', N'https://assets.silaflow.com/vocab/7e752d66-0669-4112-84aa-2ad1af94004a-1792749830385.jpg', 'NOUN', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_12 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 13: 13. Hiring and Training (12 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 13)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 13 – 13. Hiring and Training', N'13. Hiring and Training — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 13, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_13 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 13);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_13, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'conduct', N'tiến hành', N'/kənˈdʌkt/', N'The company will conduct interviews for the new manager job next week.', N'https://assets.silaflow.com/vocab/0bf1ce8a-2416-4409-acd4-dff4de382e80.png', 'VERB', NULL),
    (N'generate', N'tạo ra, gây ra', N'/ˈdʒenəreɪt/', N'The job fair should generate interest in our company among new graduates.', N'https://assets.silaflow.com/vocab/9a473c18-d445-4c8d-96d2-53891a12527d-1792749829615.jpg', 'VERB', NULL),
    (N'hire', N'thuê (nhân viên)', N'/ˈhaɪə/', N'The company plans to hire two new engineers next month.', N'https://assets.silaflow.com/vocab/ccd33cc8-1500-4000-9094-75f41d80af9d-1792749830355.jpg', 'VERB', NULL),
    (N'keep up with', N'theo kịp', N'/kiːp ʌp wɪð/', N'Employees take training courses to keep up with new technology at work.', N'https://assets.silaflow.com/vocab/2c5fa625-e39e-4099-bbb1-a7cc8d18924c-1792749830361.jpg', 'PHRASAL_VERB', NULL),
    (N'look up to', N'ngưỡng mộ, kính trọng', N'/lʊk ʌp tuː/', N'New employees often look up to their manager because she trains them so patiently.', N'https://assets.silaflow.com/vocab/e4044592-1417-4c4c-8812-bde561ef6ac6.png', 'PHRASAL_VERB', NULL),
    (N'mentor', N'người cố vấn', N'/ˈmentɔː/', N'My mentor at work gives me useful advice about my career.', N'https://assets.silaflow.com/vocab/34d2588c-545f-4af2-b385-af73a388e179.png', 'NOUN', NULL),
    (N'on track', N'đúng tiến độ', N'/ɒn træk/', N'Our hiring plan is on track, so the new staff will start Monday.', N'https://assets.silaflow.com/vocab/42ff1b4b-4a7a-4c66-8ba2-e713e5e3a553-1792749830475.jpg', NULL, NULL),
    (N'reject', N'từ chối', N'/rɪˈdʒekt/', N'The company decided to reject his job application last week.', N'https://assets.silaflow.com/vocab/381b4586-4e05-4924-896e-613540f1516f.png', 'VERB', NULL),
    (N'set up', N'sắp xếp, bố trí', N'/set ʌp/', N'Please set up a meeting with the new employees for Monday morning.', N'https://assets.silaflow.com/vocab/5a81b58f-0687-46be-995d-719eb568314f-1792749830464.jpg', 'PHRASAL_VERB', NULL),
    (N'success', N'thành công', N'/səkˈses/', N'Good training was the key to the new team''s success.', N'https://assets.silaflow.com/vocab/e7aa6312-98c5-47d4-8cc2-70e93d3f2083.png', 'NOUN', NULL),
    (N'training', N'sự đào tạo', N'/ˈtreɪnɪŋ/', N'All new employees receive training before they start working with customers.', N'https://assets.silaflow.com/vocab/df20b805-aeb8-4d73-b8ce-5a4a0425942b.png', 'NOUN', NULL),
    (N'update', N'cập nhật thông tin', N'/ˌʌpˈdeɪt/', N'Please update me on the new training schedule by Friday.', N'https://assets.silaflow.com/vocab/20c92bc7-2f94-4111-871e-a1e1c6d8c89c-1792749830416.jpg', 'VERB', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_13 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 14: 14. Salaries and Benefits (1 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 14)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 14 – 14. Salaries and Benefits', N'14. Salaries and Benefits — CEFR n/a.', @setId_senglish_toeic_600_essential_words, 14, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_toeic_600_essential_words_14 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_toeic_600_essential_words AND display_order = 14);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_toeic_600_essential_words_14, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'aware', N'nhận thức được, biết', N'/əˈweə/', N'Employees should be aware of all the benefits their company offers.', N'https://assets.silaflow.com/vocab/d61f2782-543e-40ab-8489-ca52a20eb0fd.png', 'ADJECTIVE', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_toeic_600_essential_words_14 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

/* =================================================================================
   COLLECTION: IELTS Cambridge 11 — 166 từ / 9 unit (CEFR: không rõ)
   ================================================================================= */
DECLARE @catId_senglish_ielts_cambridge_11 BIGINT, @setId_senglish_ielts_cambridge_11 BIGINT;

-- 1) Category (guard theo slug UNIQUE)
IF NOT EXISTS (SELECT 1 FROM categories WHERE slug = 'tu-vung-senglish-ielts-cambridge-11')
BEGIN
    INSERT INTO categories (name, slug, description, display_order, created_at, updated_at)
    VALUES (N'Từ vựng IELTS Cambridge 11', 'tu-vung-senglish-ielts-cambridge-11',
            N'Bộ từ vựng "IELTS Cambridge 11" — 166 từ theo chủ đề (nguồn: senglish.net, bộ FREE).',
            10, SYSDATETIME(), SYSDATETIME());
END
SELECT @catId_senglish_ielts_cambridge_11 = id FROM categories WHERE slug = 'tu-vung-senglish-ielts-cambridge-11';

-- 2) Vocabulary set (guard theo slug UNIQUE)
IF NOT EXISTS (SELECT 1 FROM vocabulary_sets WHERE slug = 'senglish-ielts-cambridge-11')
BEGIN
    INSERT INTO vocabulary_sets (name, slug, description, thumbnail_url, level,
                                 access_level, display_order, is_published, created_at, updated_at)
    VALUES (N'IELTS Cambridge 11', 'senglish-ielts-cambridge-11',
            N'IELTS Cambridge 11 — 416 từ, các mức CEFR: không rõ.',
            NULL, 'B1', 'FREE', 10, 1, SYSDATETIME(), SYSDATETIME());
END
SELECT @setId_senglish_ielts_cambridge_11 = id FROM vocabulary_sets WHERE slug = 'senglish-ielts-cambridge-11';

-- 3) Nối set <-> category
IF NOT EXISTS (SELECT 1 FROM vocabulary_set_categories
               WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND category_id = @catId_senglish_ielts_cambridge_11)
    INSERT INTO vocabulary_set_categories (vocabulary_set_id, category_id)
    VALUES (@setId_senglish_ielts_cambridge_11, @catId_senglish_ielts_cambridge_11);

-- Unit 1: Part 1 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 1)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 1 – Part 1', N'Part 1 — CEFR n/a.', @setId_senglish_ielts_cambridge_11, 1, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_11_1 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 1);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_11_1, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'vogue', N'mốt, sự thịnh hành', N'/vəʊɡ/', N'Short hair for women was in vogue during the 1920s.', N'https://assets.silaflow.com/vocab/048dd044-2756-4a7f-a988-d56f73df2d06.png', 'NOUN', NULL),
    (N'grid', N'mạng lưới điện', N'/ɡrɪd/', N'Solar panels on the roof send extra power into the national electricity grid.', N'https://assets.silaflow.com/vocab/232506dc-f712-4d55-9069-16589b82edbf.png', 'NOUN', NULL),
    (N'generation', N'sự phát điện', N'/ˌdʒenəˈreɪʃn/', N'Solar panels are a clean way to support the generation of electricity at home.', N'https://assets.silaflow.com/vocab/5327d2fa-098a-4777-bb81-3f10bf5fb883.png', 'NOUN', NULL),
    (N'compost', N'ủ phân', N'/ˈkɒmpɒst/', N'We compost vegetable scraps in a wooden box at the back of our garden.', N'https://assets.silaflow.com/vocab/4b95956a-a2bd-45dc-9552-d6bdac624fdc.png', 'VERB', NULL),
    (N'edible', N'ăn được', N'/ˈedəbl/', N'These wild berries are not poisonous, so they are perfectly edible.', N'https://assets.silaflow.com/vocab/32f235a0-ddee-4e38-9913-f2eed0a6eae0.png', 'ADJECTIVE', NULL),
    (N'renewal', N'sự gia hạn', N'/rɪˈnjuːəl/', N'Please send in your passport renewal form before the end of the month.', N'https://assets.silaflow.com/vocab/dc2f51ed-3d4e-4f98-86e3-ccd798db78cd.png', 'NOUN', NULL),
    (N'sustainable', N'bền vững', N'/səˈsteɪnəbl/', N'Solar power is a more sustainable way to produce energy for our town.', N'https://assets.silaflow.com/vocab/200506a0-309f-4227-a0f4-c86bd8fddf5c.png', 'ADJECTIVE', NULL),
    (N'varied', N'đa dạng', N'/ˈveərid/', N'The restaurant offers a varied menu with dishes from many different countries.', N'https://assets.silaflow.com/vocab/43ccbec0-71be-4638-af35-e1db079e6bec.png', 'ADJECTIVE', NULL),
    (N'hurricane', N'bão lớn', N'/ˈhʌrɪkən/', N'The hurricane forced thousands of people to leave their homes near the coast.', N'https://assets.silaflow.com/vocab/0a16e26e-22b3-47a7-a07a-fbb4abe30cb8.png', 'NOUN', NULL),
    (N'herbicide', N'thuốc diệt cỏ', N'/ˈhɜːbɪsaɪd/', N'The farmer sprayed herbicide on the field to kill the weeds growing between his crops.', N'https://assets.silaflow.com/vocab/e49ac391-bdcc-432e-aac6-7ebd0d6bbd01.png', 'NOUN', NULL),
    (N'pesticide', N'thuốc trừ sâu', N'/ˈpestɪsaɪd/', N'The farmer wore a mask when he sprayed pesticide on the vegetables.', N'https://assets.silaflow.com/vocab/c5da2584-7377-45eb-91f0-27be044c2450.png', 'NOUN', NULL),
    (N'infectious', N'truyền nhiễm', N'/ɪnˈfekʃəs/', N'Measles is a highly infectious disease, so sick children should stay home from school.', N'https://assets.silaflow.com/vocab/6f79cc5e-41ff-4925-8345-c19d12aae695.png', 'ADJECTIVE', NULL),
    (N'accommodate', N'chứa được, đựng được', N'/əˈkɒmədeɪt/', N'The new school hall can accommodate more than five hundred students.', N'https://assets.silaflow.com/vocab/ad0d9a25-c0e8-48ab-8fc5-e3cc1581bf1c.png', 'VERB', NULL),
    (N'drastically', N'một cách mạnh mẽ, đột ngột', N'/ˈdræstɪkli/', N'The company drastically cut its prices after sales fell last winter.', N'https://assets.silaflow.com/vocab/abe979ee-ef60-4282-a03b-16c3b831f485.png', 'ADVERB', NULL),
    (N'proponent', N'người ủng hộ', N'/prəˈpəʊnənt/', N'As a strong proponent of recycling, she asked everyone in the office to sort their rubbish.', N'https://assets.silaflow.com/vocab/3e72e43a-1dba-4d67-a486-5a3976d1150b.png', 'NOUN', NULL),
    (N'sacrifice', N'hy sinh', N'/ˈsækrɪfaɪs/', N'Many parents sacrifice their free time to help their children succeed at school.', N'https://assets.silaflow.com/vocab/cd33dfaf-54ec-48fb-9021-063765726131.png', 'VERB', NULL),
    (N'horizontal', N'theo phương ngang', N'/ˌhɒrɪˈzɒntl/', N'The graph has a horizontal axis showing the months of the year.', N'https://assets.silaflow.com/vocab/764748cd-fccc-47ec-9bbf-a91b7acce1f6.png', 'ADJECTIVE', NULL),
    (N'take something for granted', N'coi là đương nhiên, không trân trọng', N'/teɪk fə(r) ˈɡrɑːntɪd/', N'Don''t take your parents for granted, because they do so much for you.', N'https://assets.silaflow.com/vocab/0376f412-6272-4ce2-9f5d-852ff76afa20.png', NULL, NULL),
    (N'despoil', N'cướp bóc, tước đoạt', N'/dɪˈspɔɪl/', N'Soldiers despoiled the ancient temple of its gold and precious statues during the war.', N'https://assets.silaflow.com/vocab/e4792b7b-153d-4ec5-bff5-3ff9e76a98d5.png', 'VERB', NULL),
    (N'verdant', N'xanh tươi', N'/ˈvɜːdnt/', N'After the spring rains, the verdant hills around the village looked beautiful.', N'https://assets.silaflow.com/vocab/c93b82a5-9f80-4166-99f7-04d047290128.png', 'ADJECTIVE', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_11_1 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 2: Part 2 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 2)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 2 – Part 2', N'Part 2 — CEFR n/a.', @setId_senglish_ielts_cambridge_11, 2, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_11_2 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 2);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_11_2, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'rigour', N'sự khắc nghiệt', N'/ˈrɪɡə(r)/', N'The young plants could not survive the rigours of a cold mountain winter.', N'https://assets.silaflow.com/vocab/7f5953b9-12c1-4c80-bd36-f612c28a9459.png', 'NOUN', NULL),
    (N'optimum', N'tối ưu', N'/ˈɑːptɪməm/', N'Plants grow best at the optimum temperature, with enough light and water.', N'https://assets.silaflow.com/vocab/fae26221-5c65-4eb8-9b0a-d136c5087fca.png', 'ADJECTIVE', NULL),
    (N'prohibitively', N'quá đắt đỏ đến mức không thể chi trả', N'/prəˈhɪbətɪvli/', N'Renting a flat in the city centre is prohibitively expensive for students.', N'https://assets.silaflow.com/vocab/b61ea707-c1a6-41ff-a524-288d8bbd3003.png', 'ADVERB', NULL),
    (N'navigability', N'khả năng đi lại của tàu thuyền', N'/ˌnævɪɡəˈbɪləti/', N'Heavy rain and mud reduced the navigability of the river for small boats.', N'https://assets.silaflow.com/vocab/6fdaa0aa-36e7-4a2c-8d1f-4a0e5290a315.png', 'NOUN', NULL),
    (N'eventual', N'cuối cùng', N'/ɪˈventʃuəl/', N'Careful planning will help us reach our eventual goal of opening a small cafe.', N'https://assets.silaflow.com/vocab/ce5c87ba-4c2c-4c36-80b2-5e1f75d9661f.png', 'ADJECTIVE', NULL),
    (N'notably', N'đặc biệt, nhất là', N'/ˈnəʊtəbli/', N'Several students struggled with the exam, notably those who had missed the earlier classes.', N'https://assets.silaflow.com/vocab/c4a31218-469c-4fed-b583-29814f4495fe.png', 'ADVERB', NULL),
    (N'assemble', N'lắp ráp', N'/əˈsembl/', N'It took us an hour to assemble the new bookcase.', N'https://assets.silaflow.com/vocab/d141ac90-b40d-41ed-90eb-fb8948313689.png', 'VERB', NULL),
    (N'bolt', N'bắt bu lông', N'/bəʊlt/', N'Workers bolted the metal frame to the floor before building the machine.', N'https://assets.silaflow.com/vocab/b469d83e-920c-48fc-bc1f-181247907e2a.png', 'VERB', NULL),
    (N'owing to', N'bởi vì', N'/ˈəʊɪŋ tə/', N'Our flight was delayed for two hours owing to heavy fog this morning.', N'https://assets.silaflow.com/vocab/0176452f-e426-4f81-a40d-c23942e32b8a.png', 'PREPOSITION', NULL),
    (N'enclose', N'vây quanh, rào quanh', N'/ɪnˈkləʊz/', N'A high stone wall encloses the garden behind the old house.', N'https://assets.silaflow.com/vocab/e115a9d8-3a93-4c4c-af55-e681751c6f19.png', 'VERB', NULL),
    (N'lower', N'hạ xuống', N'/ˈləʊə(r)/', N'Please lower the flag slowly when the ceremony ends.', N'https://assets.silaflow.com/vocab/fe00822b-8b99-4ba9-899d-628373803ffd.png', 'VERB', NULL),
    (N'dismantle', N'tháo gỡ', N'/dɪsˈmæntl/', N'The workers dismantled the old stage after the concert ended last night.', N'https://assets.silaflow.com/vocab/77f47fcc-7b3c-4b7c-a573-82d635dd6d4e.png', 'VERB', NULL),
    (N'commemoration', N'lễ tưởng niệm', N'/kəˌmeməˈreɪʃn/', N'The town held a commemoration for the soldiers who died in the war.', N'https://assets.silaflow.com/vocab/972eacb2-a588-4452-a557-f54300329a2b.png', 'NOUN', NULL),
    (N'submit', N'nộp', N'/səbˈmɪt/', N'Students must submit their final essays to the teacher by Friday afternoon.', N'https://assets.silaflow.com/vocab/7bbbeb4c-9e6c-4bd9-83f7-a939eed0d794.png', 'VERB', NULL),
    (N'painstakingly', N'một cách tỉ mỉ, công phu', N'/ˈpeɪnzteɪkɪŋli/', N'She painstakingly painted every tiny flower on the small wooden box.', N'https://assets.silaflow.com/vocab/4a0f2bdb-8a26-4126-9f1e-c259d9f999f4.png', 'ADVERB', NULL),
    (N'immense', N'rộng lớn, khổng lồ', N'/ɪˈmens/', N'The students felt immense pressure before their final exams this year.', N'https://assets.silaflow.com/vocab/a762e6f6-7fbe-4447-a2c8-43f0e18e1ba1.png', 'ADJECTIVE', NULL),
    (N'opposing', N'đối lập nhau', N'/əˈpəʊzɪŋ/', N'The two teams had opposing views about how to spend the money.', N'https://assets.silaflow.com/vocab/bbaea890-a001-4dac-9b98-d727cb9a2e7d.png', 'ADJECTIVE', NULL),
    (N'displacement', N'sự di dời', N'/dɪsˈpleɪsmənt/', N'The war caused the displacement of thousands of families from their homes.', N'https://assets.silaflow.com/vocab/b38c1870-492e-432c-a2f6-6b3be8ce0eeb.png', 'NOUN', NULL),
    (N'the stratosphere', N'tầng bình lưu', N'/ðə ˈstrætəsfɪə(r)/', N'Weather balloons can rise into the stratosphere, far above the clouds where planes fly.', N'https://assets.silaflow.com/vocab/4c23100f-d476-4e13-a0ec-a69f0aacd5c5.png', 'NOUN', NULL),
    (N'localise', N'khoanh vùng', N'/ˈləʊkəlaɪz/', N'The engineers used a special device to localise the fault in the power line.', N'https://assets.silaflow.com/vocab/0f95c7e2-fb1b-4a8a-88ac-b79f57c6d3eb.png', 'VERB', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_11_2 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 3: Part 3 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 3)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 3 – Part 3', N'Part 3 — CEFR n/a.', @setId_senglish_ielts_cambridge_11, 3, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_11_3 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 3);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_11_3, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'deposit', N'lắng đọng', N'/dɪˈpɒzɪt/', N'Over thousands of years, the river deposited a thick layer of mud on the plain.', N'https://assets.silaflow.com/vocab/90c95dfc-e0fa-48bf-8a61-5ba9b02b45de.png', 'VERB', NULL),
    (N'intentional', N'cố ý, có chủ tâm', N'/ɪnˈtenʃənl/', N'The teacher said the mistake was not intentional, so nobody was punished.', N'https://assets.silaflow.com/vocab/f7b2b1ef-8e0c-4f2e-b25e-da46870b5fd5.png', 'ADJECTIVE', NULL),
    (N'orbit', N'quỹ đạo', N'/ˈɔːbɪt/', N'The satellite stays in orbit around the Earth and sends weather pictures every day.', N'https://assets.silaflow.com/vocab/d2eccf3a-f3a9-4556-a60a-ede14c3df507.png', 'NOUN', NULL),
    (N'refract', N'khúc xạ', N'/rɪˈfrækt/', N'A glass prism can refract sunlight into many different colors.', N'https://assets.silaflow.com/vocab/ac2ae60a-ff14-4654-b226-daab71238db4.png', 'VERB', NULL),
    (N'algae', N'tảo', N'/ˈælɡiː/', N'The pond looked green because algae were growing on the water.', N'https://assets.silaflow.com/vocab/b6822e69-cf88-45bc-8c9f-f3f55811da07.png', 'NOUN', NULL),
    (N'radiation', N'phóng xạ', N'/ˌreɪdiˈeɪʃn/', N'Doctors limit your exposure to radiation when they take X-rays of your chest.', N'https://assets.silaflow.com/vocab/13920eb0-ab84-4601-a018-7b5b78cbb383.png', 'NOUN', NULL),
    (N'shed', N'giảm (cân)', N'/ʃed/', N'He wants to shed a few kilos before the summer holiday.', N'https://assets.silaflow.com/vocab/ea17cece-a128-49d2-97cd-400965358e5c.png', 'VERB', NULL),
    (N'inevitable', N'không thể tránh khỏi', N'/ɪnˈevɪtəbl/', N'With so much snow on the roads, delays seemed inevitable to everyone.', N'https://assets.silaflow.com/vocab/321cc6e8-7b71-47e1-85b5-615f77650283.png', 'ADJECTIVE', NULL),
    (N'stride', N'bước tiến', N'/straɪd/', N'The company has made great strides in reducing plastic waste this year.', N'https://assets.silaflow.com/vocab/083fc60f-ccd7-4aed-aa71-20e2c01e9fd6.png', 'NOUN', NULL),
    (N'equivalent', N'vật tương đương', N'/ɪˈkwɪvələnt/', N'In Vietnam, a teacher''s job has no exact equivalent in some other countries.', N'https://assets.silaflow.com/vocab/491266d1-d59e-473d-9cab-97666e1d4968.png', 'NOUN', NULL),
    (N'generator', N'nguồn tạo ra', N'/ˈdʒenəreɪtər/', N'Tourism is the biggest generator of jobs in this small coastal town.', N'https://assets.silaflow.com/vocab/a6132caf-1a73-4874-ba64-17b4cecd5546.png', 'NOUN', NULL),
    (N'grand', N'hoành tráng', N'/ɡrænd/', N'They stayed in a grand hotel with a huge marble staircase.', N'https://assets.silaflow.com/vocab/5c1632f7-93b4-438a-bb6b-e1443862fc97.png', 'ADJECTIVE', NULL),
    (N'eye-catching', N'bắt mắt', N'/ˈaɪ kætʃɪŋ/', N'The shop used an eye-catching poster to attract customers walking past the window.', N'https://assets.silaflow.com/vocab/94965261-c0f0-4ae1-b092-5d4b9762a009.png', 'ADJECTIVE', NULL),
    (N'replenish', N'đổ đầy lại', N'/rɪˈplenɪʃ/', N'The waiter came to replenish our water glasses during the meal.', N'https://assets.silaflow.com/vocab/b5f30520-3add-48d0-92d2-e051854e3413.png', 'VERB', NULL),
    (N'latitude', N'vĩ độ', N'/ˈlætɪtuːd/', N'Countries at high latitudes have very long days in summer and short days in winter.', N'https://assets.silaflow.com/vocab/e82653b4-7325-474b-bf24-d633f6db0f24.png', 'NOUN', NULL),
    (N'scrutinise', N'xem xét kỹ lưỡng', N'/ˈskruːtənaɪz/', N'The inspector scrutinised every page of the report for mistakes.', N'https://assets.silaflow.com/vocab/5648118d-e54f-4acf-a0d1-2d212bfe5eb5.png', 'VERB', NULL),
    (N'cautious', N'thận trọng', N'/ˈkɔːʃəs/', N'Be cautious when you walk on the wet floor near the pool.', N'https://assets.silaflow.com/vocab/1ad9f063-4065-41e1-b4c9-b47ff39b525a.png', 'ADJECTIVE', NULL),
    (N'inject', N'thổi vào, thêm vào', N'/ɪnˈdʒekt/', N'The new manager hopes to inject some fresh energy into the team.', N'https://assets.silaflow.com/vocab/d84f73f4-2e5c-4e20-849f-65113cb810c1.png', 'VERB', NULL),
    (N'rainfall', N'lượng mưa', N'/ˈreɪnfɔːl/', N'The region gets very little rainfall during the summer months.', N'https://assets.silaflow.com/vocab/f2a72025-6b02-42c4-b3d4-2fea9a28f049.png', 'NOUN', NULL),
    (N'precipitation', N'lượng mưa', N'/prɪˌsɪpɪˈteɪʃn/', N'Annual precipitation in this region is much higher than in the desert areas.', N'https://assets.silaflow.com/vocab/58abefa5-7a0b-43dc-853a-078c45a74266.png', 'NOUN', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_11_3 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 4: Part 4 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 4)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 4 – Part 4', N'Part 4 — CEFR n/a.', @setId_senglish_ielts_cambridge_11, 4, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_11_4 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 4);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_11_4, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'politician', N'chính trị gia', N'/ˌpɒləˈtɪʃn/', N'The politician promised to build more schools and improve public transport in our city.', N'https://assets.silaflow.com/vocab/9af9f8c8-e202-401e-a24e-230457725525.png', 'NOUN', NULL),
    (N'mishandle', N'xử lý sai, xử lý tồi', N'/ˌmɪsˈhændl/', N'The manager mishandled the complaint, and the customer left feeling even more upset.', N'https://assets.silaflow.com/vocab/df005ef0-f5a5-4593-9102-4937f9db46a5.png', 'VERB', NULL),
    (N'undisciplined', N'vô kỷ luật', N'/ˌʌnˈdɪsəplɪnd/', N'The undisciplined students ran around the classroom and ignored the teacher''s instructions.', N'https://assets.silaflow.com/vocab/5f059269-8b30-4221-bbcb-7f1c82a63adb.png', 'ADJECTIVE', NULL),
    (N'in conjunction with somebody/something', N'cùng với, kết hợp với', N'/ɪn kənˈdʒʌŋkʃn wɪð/', N'The medicine works best in conjunction with a healthy diet and regular exercise.', N'https://assets.silaflow.com/vocab/d88ea840-4f9e-4f3f-a274-1418220c6fe1.png', NULL, NULL),
    (N'intermittently', N'không liên tục, từng hồi', N'/ˌɪntərˈmɪtəntli/', N'It rained intermittently during our picnic, so we kept moving our blanket.', N'https://assets.silaflow.com/vocab/6699e8ce-42fc-44ed-a923-6bd2074c93bd.png', 'ADVERB', NULL),
    (N'feasible', N'khả thi', N'/ˈfiːzəbl/', N'The engineers decided that building a bridge across the river was feasible.', N'https://assets.silaflow.com/vocab/cfb17ec5-96d0-40b9-89b8-4f0631e5fbcb.png', 'ADJECTIVE', NULL),
    (N'by chance', N'tình cờ', N'/baɪ tʃɑːns/', N'I found my old friend by chance at the supermarket yesterday.', N'https://assets.silaflow.com/vocab/64469804-fe66-4b0b-a709-f15ab9b5256b.png', NULL, NULL),
    (N'obstruction', N'vật cản', N'/əbˈstrʌkʃn/', N'The fire inspector removed every obstruction from the hallway before the event started.', N'https://assets.silaflow.com/vocab/9f70ccc7-1709-49d2-81cd-cd3e6802c293.png', 'NOUN', NULL),
    (N'lift', N'nâng lên', N'/lɪft/', N'Please lift the heavy box onto the table carefully, so it does not fall.', N'https://assets.silaflow.com/vocab/a65a05b0-4b11-4d5a-8787-b6927b2b37b9.png', 'VERB', NULL),
    (N'suck', N'hút xuống', N'/sʌk/', N'The strong current sucked the small boat down into the whirlpool.', N'https://assets.silaflow.com/vocab/02a4292c-218a-48e9-ab68-58aa4913f34d.png', 'VERB', NULL),
    (N'the seabed', N'đáy biển', N'/ðə ˈsiːbed/', N'Divers found an old wooden boat on the seabed near the island.', N'https://assets.silaflow.com/vocab/404bf0a8-ae63-4942-accb-9f7cc7c87b1b.png', 'NOUN', NULL),
    (N'transfer', N'chuyển', N'/trænsˈfɜː(r)/', N'The company will transfer some workers to its new office next month.', N'https://assets.silaflow.com/vocab/36bb6d16-2b0b-4f00-8abb-6e6e774e5d33.png', 'VERB', NULL),
    (N'current', N'dòng điện', N'/ˈkɜːrənt/', N'Be careful, because a strong electric current can pass through this thin wire.', N'https://assets.silaflow.com/vocab/d1d4ee8e-7230-42df-9b2d-28724c81b527.png', 'NOUN', NULL),
    (N'unsatisfactory', N'không đạt yêu cầu', N'/ˌʌnˌsætɪsˈfæktəri/', N'The teacher said my essay was unsatisfactory and asked me to rewrite it.', N'https://assets.silaflow.com/vocab/24d95350-8b84-472e-9cf9-ac1996fad293.png', 'ADJECTIVE', NULL),
    (N'salvage', N'cứu vãn', N'/ˈsælvɪdʒ/', N'The team worked all night to salvage their project before the deadline.', N'https://assets.silaflow.com/vocab/207a98a0-8395-4c40-b6b2-04a46496c24d.png', 'VERB', NULL),
    (N'stranded', N'bị mắc kẹt', N'/ˈstræn.dɪd/', N'We were stranded at the airport when all the flights were cancelled.', N'https://assets.silaflow.com/vocab/69478b51-66af-4734-8cb7-9e001ce06cbb.png', 'ADJECTIVE', NULL),
    (N'extraterrestrial', N'sinh vật ngoài trái đất', N'/ˌekstrətəˈrestriəl/', N'The children dressed up as an extraterrestrial for the school science fiction party.', N'https://assets.silaflow.com/vocab/04425d17-e004-4d31-a5de-d254f46b1f5b.png', 'NOUN', NULL),
    (N'folklore', N'văn hóa dân gian', N'/ˈfəʊklɔː(r)/', N'Many old stories about ghosts and heroes are part of local folklore.', N'https://assets.silaflow.com/vocab/951f062d-7945-45a8-9292-3273dda7bc97.png', 'NOUN', NULL),
    (N'ancestor', N'tổ tiên', N'/ˈænsestə(r)/', N'Her ancestors came from a small village in Italy hundreds of years ago.', N'https://assets.silaflow.com/vocab/f6ee9b66-6b2f-4418-8442-f881d51bb47e.png', 'NOUN', NULL),
    (N'lush', N'tươi tốt, sum sê', N'/lʌʃ/', N'After the heavy rain, the hills turned lush and green again.', N'https://assets.silaflow.com/vocab/c9a61881-f86e-4eca-ab61-654ebefa828b.png', 'ADJECTIVE', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_11_4 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 5: Part 5 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 5)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 5 – Part 5', N'Part 5 — CEFR n/a.', @setId_senglish_ielts_cambridge_11, 5, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_11_5 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 5);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_11_5, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'descendant', N'hậu duệ', N'/dɪˈsendənt/', N'She is a descendant of a famous family of farmers in this village.', N'https://assets.silaflow.com/vocab/e9bf0b81-2984-4cfa-abce-742d65eea9c6.png', 'NOUN', NULL),
    (N'civil war', N'nội chiến', N'/ˌsɪvl ˈwɔː(r)/', N'Many families left the country during the civil war in the 1990s.', N'https://assets.silaflow.com/vocab/9be167fb-edaf-4190-a9fa-eb98e5fc3b36.png', 'NOUN', NULL),
    (N'cannibalism', N'tục ăn thịt người', N'/ˈkænɪbəlɪzəm/', N'Historians found evidence of cannibalism among people who were starving during the long winter.', N'https://assets.silaflow.com/vocab/b6c95907-ddba-4c9c-89b6-323a92179eab.png', 'NOUN', NULL),
    (N'assert', N'khẳng định', N'/əˈsɜːt/', N'The manager asserted that the new schedule would save everyone time.', N'https://assets.silaflow.com/vocab/f4d56f83-2101-47a5-a328-5f42f7eff92c.png', 'VERB', NULL),
    (N'topple', N'lật đổ', N'/ˈtɒpl/', N'Angry crowds gathered in the capital to topple the corrupt government.', N'https://assets.silaflow.com/vocab/6a8b87c1-bde7-4f9e-b9d6-b48d1787b307.png', 'VERB', NULL),
    (N'infertile', N'cằn cỗi, bạc màu', N'/ɪnˈfɜːtaɪl/', N'Nothing grows well in the infertile soil near the desert.', N'https://assets.silaflow.com/vocab/ac50de4b-0805-4819-9088-e74489d55aac.png', 'ADJECTIVE', NULL),
    (N'doomed', N'tiêu vong, định sẵn thất bại', N'/duːmd/', N'Everyone knew the doomed project would fail before it even started.', N'https://assets.silaflow.com/vocab/7125ca3a-9e4f-4c9c-8153-afc985b24667.png', 'ADJECTIVE', NULL),
    (N'decimate', N'tàn phá phần lớn', N'/ˈdesɪmeɪt/', N'The disease decimated the rabbit population on the island, leaving only a few survivors.', N'https://assets.silaflow.com/vocab/6aaf8fcf-9e2d-475e-9a57-ada4046f968d.png', 'VERB', NULL),
    (N'shrivel', N'khô héo, teo lại', N'/ˈʃrɪvl/', N'Without water, the flowers began to shrivel in the hot sun.', N'https://assets.silaflow.com/vocab/d0ba65cc-9e2f-43cb-a977-c6a12ed7f646.png', 'VERB', NULL),
    (N'steward', N'người quản lý, người bảo vệ', N'/ˈstjuːəd/', N'Local farmers act as stewards of the land and protect it for future generations.', N'https://assets.silaflow.com/vocab/ea0e1d8b-0640-4087-a536-921ea3a8c3e4.png', 'NOUN', NULL),
    (N'abject', N'cùng cực, tồi tệ', N'/ˈæbdʒekt/', N'Many families in the region were living in abject poverty after the floods.', N'https://assets.silaflow.com/vocab/ab817dcf-9f0c-43b5-91ae-ec488004bfca.png', 'ADJECTIVE', NULL),
    (N'upright', N'thẳng đứng', N'/ˈʌpraɪt/', N'Sit in an upright position so your back does not hurt.', N'https://assets.silaflow.com/vocab/2f8fc93d-0740-47f5-bad0-eecba5ab3d68.png', 'ADJECTIVE', NULL),
    (N'ethnographer', N'nhà dân tộc học', N'/eθˈnɒɡrəfə(r)/', N'The ethnographer lived in the village for a year to study local customs.', N'https://assets.silaflow.com/vocab/d57b01fc-78b3-4859-9050-b5b6c9282ec2.png', 'NOUN', NULL),
    (N'linguistic', N'liên quan đến ngôn ngữ', N'/lɪŋˈɡwɪstɪk/', N'Reading aloud every day can improve a child''s linguistic skills.', N'https://assets.silaflow.com/vocab/a84d4ed5-aad5-4c6c-8bc9-09a2f03f6e0b.png', 'ADJECTIVE', NULL),
    (N'perceptual', N'thuộc về nhận thức qua giác quan', N'/pə''septjuəl/', N'Good perceptual skills help children notice small differences between shapes and colors.', N'https://assets.silaflow.com/vocab/863d1f53-dbfb-465a-b133-9d70ff2b0ae8.png', 'ADJECTIVE', NULL),
    (N'representational', N'mang tính tả thực', N'/rep.rɪ.zenˈteɪ.ʃən.əl/', N'He prefers representational painting, such as a bowl of fruit that looks real.', N'https://assets.silaflow.com/vocab/a47192eb-dff1-4748-b9e5-af243d59f461.png', 'ADJECTIVE', NULL),
    (N'neuroaesthetics', N'thẩm mỹ học thần kinh', N'/njʊə.rəʊ-iːs''θetɪks/', N'Neuroaesthetics studies how the human brain reacts when we look at paintings or listen to music.', N'https://assets.silaflow.com/vocab/0b165473-1427-4fa0-8c04-a847aef6a52f.png', 'NOUN', NULL),
    (N'amygdala', N'hạch hạnh nhân', N'/əˈmɪɡ.də.lə/', N'Scientists found that the amygdala becomes active when we feel afraid or stressed.', N'https://assets.silaflow.com/vocab/06858111-d9e7-4789-946b-a4aaac0dd84f.png', 'NOUN', NULL),
    (N'geometric', N'có hình học', N'/dʒiːəˈmetrɪk/', N'The artist painted the wall with bright geometric patterns.', N'https://assets.silaflow.com/vocab/171954fd-848b-4e5a-a77b-b24ed3d15583.png', 'ADJECTIVE', NULL),
    (N'haphazard', N'bừa bãi, thiếu kế hoạch', N'/hæpˈhæzəd/', N'The files were stored in a haphazard way, so nothing was easy to find.', N'https://assets.silaflow.com/vocab/5b344f4e-4758-48a8-94c4-37235666e930.png', 'ADJECTIVE', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_11_5 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 6: Part 6 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 6)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 6 – Part 6', N'Part 6 — CEFR n/a.', @setId_senglish_ielts_cambridge_11, 6, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_11_6 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 6);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_11_6, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'inclination', N'khuynh hướng', N'/ɪŋkləˈneɪʃən/', N'Many people have an inclination to trust what their friends recommend online.', N'https://assets.silaflow.com/vocab/8d1ede5f-8f51-4f8a-ae77-4adaec6b80dc.png', 'NOUN', NULL),
    (N'creation', N'tác phẩm, vật được sáng tạo ra', N'/kriˈeɪʃən/', N'The museum displays the creations of many young local artists.', N'https://assets.silaflow.com/vocab/e941290b-6832-482a-87f6-8bb6841998e2.png', 'NOUN', NULL),
    (N'doodle', N'bức vẽ nguệch ngoạc', N'/ˈduː.dəl/', N'She left a funny doodle in the margin of her notebook.', N'https://assets.silaflow.com/vocab/5f799374-330f-41bd-ae2c-a91371075622.png', 'NOUN', NULL),
    (N'acclaimed', N'được ca ngợi', N'/əˈkleɪmd/', N'The acclaimed director won several awards for her latest film about family life.', N'https://assets.silaflow.com/vocab/0214434b-e66c-4de3-8892-f40ba88a390c.png', 'ADJECTIVE', NULL),
    (N'renowned', N'nổi tiếng, trứ danh', N'/rɪˈnaʊnd/', N'The museum showed paintings by a renowned artist from our city.', N'https://assets.silaflow.com/vocab/22d6740c-dd85-4075-bfa9-1d608d98986f.png', 'ADJECTIVE', NULL),
    (N'exclusively', N'chỉ riêng, dành riêng', N'/ɪkˈskluːsɪvli/', N'This hotel pool is used exclusively by guests staying in the hotel.', N'https://assets.silaflow.com/vocab/028f6ca3-5c41-4493-b14f-b8db16a79a60.png', 'ADVERB', NULL),
    (N'flit', N'bay vụt qua, lượn nhanh', N'/flɪt/', N'Small butterflies flit from flower to flower in the garden.', N'https://assets.silaflow.com/vocab/b7ee1a0c-708a-44c1-8232-0ffc663b44bd.png', 'VERB', NULL),
    (N'activation', N'sự kích hoạt', N'/æktəˈveɪʃən/', N'The activation of the fire alarm made everyone leave the building quickly.', N'https://assets.silaflow.com/vocab/5ad36180-d2b3-4eec-86b8-79a82ce60795.png', 'NOUN', NULL),
    (N'intriguing', N'hấp dẫn, gợi tò mò', N'/ɪnˈtriːɡɪŋ/', N'The old map had an intriguing symbol that nobody in class could explain.', N'https://assets.silaflow.com/vocab/87f77f8a-276f-4877-9b77-23fa176fab25.png', 'ADJECTIVE', NULL),
    (N'handwritten', N'viết bằng tay (thay vì đánh máy)', N'/hændˈrɪtn/', N'She sent him a handwritten note to thank him for the gift.', N'https://assets.silaflow.com/vocab/bca66cbf-bbdf-4799-84f1-7e5fef223ddd.png', 'ADJECTIVE', NULL),
    (N'longevity', N'tuổi thọ', N'/lɒnˈdʒevəti/', N'Tortoises are famous for their longevity, and some live for over a hundred years.', N'https://assets.silaflow.com/vocab/8a6db3d0-cc85-40ed-a4fd-1b8e24d6faf3.png', 'NOUN', NULL),
    (N'rotate', N'xoay, quay', N'/rəʊˈteɪt/', N'The helicopter''s blades rotate quickly above the small landing field.', N'https://assets.silaflow.com/vocab/cec0ea2b-2186-49c6-8863-ec5e2a2207b6.png', 'VERB', NULL),
    (N'appreciation', N'sự thưởng thức', N'/əˌpriː.ʃiˈeɪ.ʃən/', N'Her appreciation of classical music grew after she joined the school orchestra.', N'https://assets.silaflow.com/vocab/323818f1-11c9-49fb-bcdb-d06d16df2b80.png', 'NOUN', NULL),
    (N'favour', N'ưa chuộng', N'/ˈfeɪ.vər/', N'Many young people favour online shopping because it is quick and convenient.', N'https://assets.silaflow.com/vocab/d14d7614-2d50-4917-acba-ea363fa2150f.png', 'VERB', NULL),
    (N'work of art', N'tác phẩm nghệ thuật', N'/wɜːk əv ɑːt/', N'The museum bought a famous work of art for its main hall.', N'https://assets.silaflow.com/vocab/5be499ee-9724-4c7a-858a-62bf4906fb2e.png', 'NOUN', NULL),
    (N'mislead', N'gây hiểu nhầm', N'/mɪsˈliːd/', N'The advertisement was designed to mislead customers about the real price of the product.', N'https://assets.silaflow.com/vocab/986de80f-68db-4c1c-9169-c3c5f7742342.png', 'VERB', NULL),
    (N'satisfying', N'thỏa mãn, mãn nguyện', N'/ˈsætəsfaɪ-ɪŋ/', N'Finishing a long project at work is a very satisfying feeling.', N'https://assets.silaflow.com/vocab/1e684e35-1f52-49b1-86dc-4beef841b9c2.png', 'ADJECTIVE', NULL),
    (N'decipher', N'giải mã', N'/dɪˈsaɪ.fər/', N'It took me an hour to decipher the doctor''s messy handwriting on the note.', N'https://assets.silaflow.com/vocab/26dfda1c-3ae4-4092-b56a-3182494d667e.png', 'VERB', NULL),
    (N'deceptively', N'một cách đánh lừa (trông có vẻ)', N'/dɪˈseptɪvli/', N'The math problem looked deceptively simple, but nobody in the class could solve it.', N'https://assets.silaflow.com/vocab/48ff1cfe-dd89-4a5f-8aa6-ca3bc4e9610a.png', 'ADVERB', NULL),
    (N'eye-tracking', N'theo dõi chuyển động mắt', N'/aɪ ˈtrækɪŋ//', N'The eye-tracking software showed which parts of the website people looked at first.', N'https://assets.silaflow.com/vocab/41b3b080-87b9-4d41-be95-30d5b99ffbfc.png', 'ADJECTIVE', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_11_6 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 7: Part 7 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 7)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 7 – Part 7', N'Part 7 — CEFR n/a.', @setId_senglish_ielts_cambridge_11, 7, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_11_7 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 7);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_11_7, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'meticulously', N'một cách kĩ càng, tỉ mỉ', N'/məˈtɪkjələs/', N'She meticulously checked every answer before handing in her exam paper.', N'https://assets.silaflow.com/vocab/bab693e5-fa34-4f5c-ac2a-118cde35d208.png', 'ADVERB', NULL),
    (N'radically', N'hoàn toàn, triệt để', N'/ˈrædɪkli/', N'Working from home has radically changed the way many people live and work.', N'https://assets.silaflow.com/vocab/beb77693-0fcd-4db9-9a9b-816a3e19027f.png', 'ADVERB', NULL),
    (N'impressionist', N'thuộc trường phái Ấn tượng', N'/ɪmˈpreʃənɪst/', N'The museum has a large collection of impressionist paintings by French artists.', N'https://assets.silaflow.com/vocab/08446ad8-2604-444c-a920-770057b01814.png', 'ADJECTIVE', NULL),
    (N'neurological', N'thuộc thần kinh', N'/ˌnʊrəˈlɑːdʒɪkl/', N'The doctor ordered tests to check for a neurological problem in the patient.', N'https://assets.silaflow.com/vocab/e4ba5e10-fbff-4f42-a8b3-bbf882f2752e.png', 'ADJECTIVE', NULL),
    (N'pleasing', N'dễ chịu, vừa ý', N'/ˈpliːzɪŋ/', N'The soft colors of the room were very pleasing to everyone who visited.', N'https://assets.silaflow.com/vocab/a93ee68e-260c-4fd0-a5fc-7e33bdb2e132.png', 'ADJECTIVE', NULL),
    (N'repeated', N'lặp đi lặp lại', N'/rɪˈpiːtɪd/', N'Repeated warnings about the storm did not stop some people from going out.', N'https://assets.silaflow.com/vocab/f3180908-90f3-42df-abd6-5409fc4bd603.png', 'ADJECTIVE', NULL),
    (N'motif', N'họa tiết', N'/məʊˈtiːf/', N'The curtains have a flower motif repeated across the whole fabric.', N'https://assets.silaflow.com/vocab/9243de18-b90b-46a0-8bc5-10225f1c3383.png', 'NOUN', NULL),
    (N'verification', N'sự xác minh', N'/ver.ɪ.fɪˈkeɪ.ʃən/', N'The bank asked for verification of my address before opening the account.', N'https://assets.silaflow.com/vocab/499e9970-3f52-40e8-9384-aa9c6c7d5e9c.png', 'NOUN', NULL),
    (N'linger', N'còn vương lại', N'/ˈlɪŋ.ɡər/', N'The smell of fresh coffee lingered in the kitchen all morning.', N'https://assets.silaflow.com/vocab/6ef5176c-b9d3-4a93-8188-0e34e6e47c51.png', 'VERB', NULL),
    (N'foolish', N'dại dột, thiếu khôn ngoan', N'/ˈfuː.lɪʃ/', N'It was foolish to leave your bike unlocked outside the station.', N'https://assets.silaflow.com/vocab/3abb5639-ea28-400a-b596-b8ea62eaa37d.png', 'ADJECTIVE', NULL),
    (N'subtitle', N'tiêu đề phụ', N'/ˈsʌbtaɪtl/', N'The subtitle of her new book explains the story in more detail.', N'https://assets.silaflow.com/vocab/ac69a61c-463c-46a6-86cc-07f51fbbfba3.png', 'NOUN', NULL),
    (N'protective', N'để bảo vệ, có tính bảo vệ', N'/prəˈtektɪv/', N'Workers must wear protective gloves and glasses when they use this machine.', N'https://assets.silaflow.com/vocab/c2f8fc71-4b54-428f-af02-e21d83c834d0.png', 'ADJECTIVE', NULL),
    (N'insect', N'sâu bọ, côn trùng', N'/ˈɪnsekt/', N'A small insect landed on the flower and walked across the petal.', N'https://assets.silaflow.com/vocab/c669584b-ca5d-49fb-8b6a-728a8eb67ce3.png', 'NOUN', NULL),
    (N'diplomatic', N'có tính chất ngoại giao', N'/dɪpləˈmætɪk/', N'The two countries held diplomatic talks to improve their relationship after the dispute.', N'https://assets.silaflow.com/vocab/238e2559-0077-401d-b456-c201ef119f7b.png', 'ADJECTIVE', NULL),
    (N'merchandise', N'hàng hoá', N'/ˈmɜːtʃəndaɪz/', N'The museum shop sells a wide range of merchandise, including mugs and posters.', N'https://assets.silaflow.com/vocab/6d0b0577-ba57-4028-869c-c1b037ec6dc4.png', 'NOUN', NULL),
    (N'downfall', N'sự sụp đổ', N'/ˈdaʊnfɔːl/', N'Greed and poor planning led to the company''s downfall after only two years.', N'https://assets.silaflow.com/vocab/bf3f0c81-78ff-4678-ad04-1611c9d2215b.png', 'NOUN', NULL),
    (N'cultivation', N'sự trồng trọt', N'/kʌltəˈveɪʃən/', N'Rice cultivation in this region depends heavily on regular rainfall and good irrigation.', N'https://assets.silaflow.com/vocab/9b6198a1-2404-43c1-8cc6-bc6373767141.png', 'NOUN', NULL),
    (N'stifle', N'kìm hãm, bóp nghẹt', N'/ˈstaɪ.fəl/', N'Too many strict rules can stifle creativity in young students at school.', N'https://assets.silaflow.com/vocab/8380d141-3f5b-4034-ae35-98b7e5f00e0b.png', 'VERB', NULL),
    (N'caste', N'đẳng cấp (Ấn Độ)', N'/kɑːst/', N'In some societies, the caste you are born into decides your job and marriage.', N'https://assets.silaflow.com/vocab/8ceea5ea-0744-4c7e-bbfa-84eb8dc9bda9.png', 'NOUN', NULL),
    (N'rule', N'cai trị', N'/ruːl/', N'The queen ruled the country wisely for more than forty years.', N'https://assets.silaflow.com/vocab/e1057a2d-2951-411a-95a1-d682c0300b0a.png', 'VERB', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_11_7 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 8: Part 8 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 8)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 8 – Part 8', N'Part 8 — CEFR n/a.', @setId_senglish_ielts_cambridge_11, 8, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_11_8 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 8);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_11_8, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'esteemed', N'đáng kính, đáng ngưỡng mộ', N'/ɪˈstimd/', N'The esteemed professor received a warm welcome from all the students.', N'https://assets.silaflow.com/vocab/6bf70b7f-5e31-4b68-8a4a-fd96cdcc41c5.png', 'ADJECTIVE', NULL),
    (N'fall into', N'ngã vào', N'/fɔːl ˈɪntə/', N'The little boy slipped and fell into the muddy pond behind the house.', N'https://assets.silaflow.com/vocab/f822eb02-545f-4aba-ae33-8c0534d50aa0.png', 'PHRASAL_VERB', NULL),
    (N'land in', N'rơi vào (rắc rối)', N'/lænd ɪn/', N'If you keep driving that fast, you will land in serious trouble.', N'https://assets.silaflow.com/vocab/f3d09db1-b436-4332-9a52-0c60d0400945.png', 'PHRASAL_VERB', NULL),
    (N'fine', N'mảnh, mịn', N'/faɪn/', N'She used a fine brush to paint the tiny flowers.', N'https://assets.silaflow.com/vocab/0851ac21-6290-4339-8b94-00346c40edbb.png', 'ADJECTIVE', NULL),
    (N'thread', N'sợi chỉ', N'/θred/', N'She used a needle and red thread to fix the button on her coat.', N'https://assets.silaflow.com/vocab/9098034a-7706-43d8-a302-a51aa4ec8f8b.png', 'NOUN', NULL),
    (N'cocoon', N'kén tằm', N'/kə''ku:n/', N'The caterpillar spun a silk cocoon and slept inside it for weeks.', N'https://assets.silaflow.com/vocab/9d3e42d4-2d4b-4cd2-a57e-2d450fd6f42f.png', 'NOUN', NULL),
    (N'emperor', N'hoàng đế', N'/ˈempərə/', N'The emperor ruled a huge empire from his palace in the capital.', N'https://assets.silaflow.com/vocab/218bce4b-fbeb-477a-9402-5e521ea6a961.png', 'NOUN', NULL),
    (N'silkworm', N'con tằm', N'/ˈsɪlkwɜːm/', N'The farmer feeds fresh mulberry leaves to the silkworms every morning.', N'https://assets.silaflow.com/vocab/fefac60d-2fa0-4f8b-93ae-e1abb9e79007.png', 'NOUN', NULL),
    (N'tradesman', N'thợ thủ công', N'/ˈtreɪdzmən/', N'We hired a tradesman to fix the broken pipes in our kitchen.', N'https://assets.silaflow.com/vocab/27ac729c-5fa6-4423-afa4-feb1825b24df.png', 'NOUN', NULL),
    (N'middlemen', N'người trung gian', N'/ˈmɪdlmæn/', N'Farmers earn more when they sell directly and cut out the middlemen.', N'https://assets.silaflow.com/vocab/c41accc4-9dec-4db4-9e73-be56ff6e793d.png', 'NOUN', NULL),
    (N'secretive', N'giấu giếm', N'/ˈsiːkrətɪv/', N'He became very secretive about his phone and never let anyone see it.', N'https://assets.silaflow.com/vocab/27a2847a-f061-4003-a644-bd93a6202d3d.png', 'ADJECTIVE', NULL),
    (N'yarn', N'sợi len', N'/jɑːn/', N'She bought a ball of blue yarn to knit a warm scarf.', N'https://assets.silaflow.com/vocab/30de70d1-b3bc-4d82-841c-6374d18a99a5.png', 'NOUN', NULL),
    (N'make up', N'chiếm, cấu thành', N'/meɪk/', N'Students make up about half of the people who use this library.', N'https://assets.silaflow.com/vocab/752250b2-fb46-4685-a454-51d5e4c7f291.png', 'PHRASAL_VERB', NULL),
    (N'recapture', N'giành lại', N'/riːˈkæptʃə/', N'The team hopes to recapture the national title it lost last year.', N'https://assets.silaflow.com/vocab/03357e6f-3aa0-4165-8012-1183c68cf02b.png', 'VERB', NULL),
    (N'pull out', N'kéo ra', N'/pʊl aʊt/', N'She had to pull out a long thread from the old sweater.', N'https://assets.silaflow.com/vocab/9bf38a85-c9c5-4f2d-92e5-801ad1c4d967.png', 'PHRASAL_VERB', NULL),
    (N'reel', N'cuộn chỉ', N'/ri:l/', N'She put a new reel of thread into the sewing machine.', N'https://assets.silaflow.com/vocab/27c4dd20-ecf7-4e11-b62e-69d19688e9e1.png', 'NOUN', NULL),
    (N'draw', N'hút', N'/drɔ:/', N'Tall trees draw water from deep under the ground during dry summers.', N'https://assets.silaflow.com/vocab/974cbd64-a99a-4d0d-b443-e12b68f0d759.png', 'VERB', NULL),
    (N'weave', N'dệt, đan', N'/wi:v/', N'In this village, many women still weave baskets by hand to sell at the market.', N'https://assets.silaflow.com/vocab/8170f7cb-4592-4ca4-94c3-8b51c3d06afe.png', 'VERB', NULL),
    (N'entitle', N'cho quyền (làm gì...)', N'/ɪnˈtaɪtl/', N'This ticket entitles you to a free drink at the cafe.', N'https://assets.silaflow.com/vocab/a34093e1-d7d2-414e-8d25-4a5c9ea32308.png', 'VERB', NULL),
    (N'prized', N'quý giá, được trân trọng', N'/praɪzd/', N'Her grandfather''s old watch is her most prized possession.', N'https://assets.silaflow.com/vocab/5cbfdee8-990a-44e7-b49d-cb525c3a035a.png', 'ADJECTIVE', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_11_8 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 9: Part 9 (6 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 9)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 9 – Part 9', N'Part 9 — CEFR n/a.', @setId_senglish_ielts_cambridge_11, 9, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_11_9 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_11 AND display_order = 9);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_11_9, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'unit of currency', N'đơn vị tiền tệ', N'/ˈjuːnɪt əv ˈkʌrənsi/', N'The euro is the unit of currency in many European countries.', N'https://assets.silaflow.com/vocab/01a0c23b-3ccc-42ce-9f3d-b1e26ee7c28b.png', 'NOUN', NULL),
    (N'partly', N'một phần', N'/ˈpɑːtli/', N'The delay was partly caused by heavy rain on the motorway this morning.', N'https://assets.silaflow.com/vocab/606ffb7c-e964-481d-9de3-7ebe24ad8d96.png', 'ADVERB', NULL),
    (N'cane', N'gậy chống, ba toong', N'/keɪn/', N'My grandfather uses a wooden cane when he walks to the park.', N'https://assets.silaflow.com/vocab/a5295d61-01b2-4bf4-87a2-7b587c32c05f.png', 'NOUN', NULL),
    (N'conceal', N'giấu, che giấu', N'/kənˈsiːl/', N'He tried to conceal the gift behind his back before his mother came in.', N'https://assets.silaflow.com/vocab/b250f3fb-0a85-48e0-b9de-820eadce51cf.png', 'VERB', NULL),
    (N'hollow', N'rỗng', N'/ˈhɒləʊ/', N'The hollow tree trunk was a perfect home for a small squirrel.', N'https://assets.silaflow.com/vocab/75565f69-00b0-48de-a77a-3ba84e05acca.png', 'ADJECTIVE', NULL),
    (N'manmade', N'nhân tạo', N'/mænˈmeɪd/', N'The city built a manmade island to create more space for parks.', N'https://assets.silaflow.com/vocab/b9cf92ed-97b2-4672-bff2-f8676a193f7e.png', 'ADJECTIVE', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_11_9 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

/* =================================================================================
   COLLECTION: IELTS Cambridge 10 — 166 từ / 9 unit (CEFR: không rõ)
   ================================================================================= */
DECLARE @catId_senglish_ielts_cambridge_10 BIGINT, @setId_senglish_ielts_cambridge_10 BIGINT;

-- 1) Category (guard theo slug UNIQUE)
IF NOT EXISTS (SELECT 1 FROM categories WHERE slug = 'tu-vung-senglish-ielts-cambridge-10')
BEGIN
    INSERT INTO categories (name, slug, description, display_order, created_at, updated_at)
    VALUES (N'Từ vựng IELTS Cambridge 10', 'tu-vung-senglish-ielts-cambridge-10',
            N'Bộ từ vựng "IELTS Cambridge 10" — 166 từ theo chủ đề (nguồn: senglish.net, bộ FREE).',
            10, SYSDATETIME(), SYSDATETIME());
END
SELECT @catId_senglish_ielts_cambridge_10 = id FROM categories WHERE slug = 'tu-vung-senglish-ielts-cambridge-10';

-- 2) Vocabulary set (guard theo slug UNIQUE)
IF NOT EXISTS (SELECT 1 FROM vocabulary_sets WHERE slug = 'senglish-ielts-cambridge-10')
BEGIN
    INSERT INTO vocabulary_sets (name, slug, description, thumbnail_url, level,
                                 access_level, display_order, is_published, created_at, updated_at)
    VALUES (N'IELTS Cambridge 10', 'senglish-ielts-cambridge-10',
            N'IELTS Cambridge 10 — 343 từ, các mức CEFR: không rõ.',
            NULL, 'B1', 'FREE', 10, 1, SYSDATETIME(), SYSDATETIME());
END
SELECT @setId_senglish_ielts_cambridge_10 = id FROM vocabulary_sets WHERE slug = 'senglish-ielts-cambridge-10';

-- 3) Nối set <-> category
IF NOT EXISTS (SELECT 1 FROM vocabulary_set_categories
               WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND category_id = @catId_senglish_ielts_cambridge_10)
    INSERT INTO vocabulary_set_categories (vocabulary_set_id, category_id)
    VALUES (@setId_senglish_ielts_cambridge_10, @catId_senglish_ielts_cambridge_10);

-- Unit 1: Part 1 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 1)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 1 – Part 1', N'Part 1 — CEFR n/a.', @setId_senglish_ielts_cambridge_10, 1, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_10_1 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 1);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_10_1, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'heyday', N'thời hoàng kim', N'/ˈheɪdeɪ/', N'In its heyday, the small seaside town attracted thousands of visitors every summer.', N'https://assets.silaflow.com/vocab/717f6c2b-af86-446a-a965-3f8459b566ee.png', 'NOUN', NULL),
    (N'gathering', N'buổi họp mặt', N'/ˈɡæðərɪŋ/', N'We''re having a family gathering at my grandmother''s house this Sunday.', N'https://assets.silaflow.com/vocab/348267d0-f776-45c7-9155-04c935380ed8.png', 'NOUN', NULL),
    (N'class', N'giai cấp, tầng lớp', N'/klɑːs/', N'In the past, people from the working class had fewer chances to study.', N'https://assets.silaflow.com/vocab/5b2325c5-fe50-4bcc-820f-c1542e717237.png', 'NOUN', NULL),
    (N'dot', N'rải rác', N'/dɒt/', N'Small coffee shops are dotted along the river in our town.', N'https://assets.silaflow.com/vocab/6dfe7540-8ffd-4bae-b534-885ebcab1af4.png', 'VERB', NULL),
    (N'pavilion', N'chòi nghỉ, đình nghỉ mát', N'/pəˈvɪliən/', N'We sat in the pavilion in the park and watched the rain fall.', N'https://assets.silaflow.com/vocab/e83bf8b2-4e0a-4afe-9443-177b4dee9798.png', 'NOUN', NULL),
    (N'relentless', N'không ngừng, bền bỉ', N'/rɪˈlentləs/', N'The runner kept up a relentless pace all the way up the hill.', N'https://assets.silaflow.com/vocab/37eb33bb-6f53-46b1-a33c-6e469229bac9.png', 'ADJECTIVE', NULL),
    (N'climatic', N'thuộc khí hậu', N'/klaɪˈmætɪk/', N'Scientists study climatic changes that affect farms and cities around the world.', N'https://assets.silaflow.com/vocab/f4868fc3-c97d-43de-9f68-f06808690161.png', 'ADJECTIVE', NULL),
    (N'spell', N'đợt (thời tiết)', N'/spel/', N'After a cold spell in January, the weather finally became warm again.', N'https://assets.silaflow.com/vocab/8d9e20e2-c4db-49cd-9173-e9492bcc8322.png', 'NOUN', NULL),
    (N'gaze', N'nhìn chằm chằm', N'/ɡeɪz/', N'The children gazed at the fireworks in the night sky.', N'https://assets.silaflow.com/vocab/3a922ed1-ed08-45a2-84b3-e2e56748c14e.png', 'VERB', NULL),
    (N'far-flung', N'xa, xa xôi', N'/ˌfɑː ˈflʌŋ/', N'Her job as a photographer takes her to far-flung villages around the world.', N'https://assets.silaflow.com/vocab/641015fd-f5d9-4434-9043-ff9197598136.png', 'ADJECTIVE', NULL),
    (N'formation', N'sự hình thành', N'/fɔːˈmeɪʃn/', N'Scientists study the formation of rocks and mountains over millions of years.', N'https://assets.silaflow.com/vocab/3c1c1a4e-17e2-442c-b550-405202660c72.png', 'NOUN', NULL),
    (N'veranda', N'hiên nhà', N'/vəˈrændə/', N'On warm evenings, we often drink tea on the veranda and watch the garden.', N'https://assets.silaflow.com/vocab/271a5e4b-d8cf-4cda-8725-450b41cb4ad3.png', 'NOUN', NULL),
    (N'pillar', N'cột trụ', N'/ˈpɪlər/', N'Four tall stone pillars stand at the front of the old library building.', N'https://assets.silaflow.com/vocab/f1815999-f898-40c8-95ba-8f5d0248baa8.png', 'NOUN', NULL),
    (N'storey', N'tầng lầu', N'/ˈstɔːri/', N'Their new office building has twelve storeys and a glass front.', N'https://assets.silaflow.com/vocab/7a2a965f-cb06-4dbb-bbe8-61f35aea91bd.png', 'NOUN', NULL),
    (N'bygone', N'xưa cũ', N'/ˈbaɪɡɒn/', N'My grandfather often tells stories about the bygone days of his village.', N'https://assets.silaflow.com/vocab/9a8ff874-eea2-474b-8561-30ec11166ceb.png', 'ADJECTIVE', NULL),
    (N'disuse', N'sự không dùng đến', N'/dɪsˈjuːs/', N'The old railway station fell into disuse after the new line opened.', N'https://assets.silaflow.com/vocab/e550e5ec-d842-470d-ac15-ac326128e023.png', 'NOUN', NULL),
    (N'devastating', N'tàn khốc, gây thiệt hại nặng nề', N'/ˈdevəsteɪtɪŋ/', N'The earthquake had a devastating effect on the small coastal town.', N'https://assets.silaflow.com/vocab/0b08d832-44e4-49b6-8c8a-796ea9e3825e.png', 'ADJECTIVE', NULL),
    (N'utilitarian', N'thực dụng, tiện dụng', N'/ˌjuːtɪlɪˈteəriən/', N'The office furniture was plain and utilitarian, with no decoration at all.', N'https://assets.silaflow.com/vocab/698d7968-9431-428e-9c6e-e2a6c30e17a8.png', 'ADJECTIVE', NULL),
    (N'aquifer', N'tầng chứa nước', N'/ˈækwɪfər/', N'The town gets its drinking water from a large aquifer deep underground.', N'https://assets.silaflow.com/vocab/b0d37ad9-8afc-475a-8cf3-ec065b0fe601.png', 'NOUN', NULL),
    (N'recede', N'rút xuống', N'/rɪˈsiːd/', N'After the storm, the flood water slowly began to recede from the streets.', N'https://assets.silaflow.com/vocab/0f90b798-a15c-47b6-a1c4-60c7a3f4ab8c.png', 'VERB', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_10_1 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 2: Part 2 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 2)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 2 – Part 2', N'Part 2 — CEFR n/a.', @setId_senglish_ielts_cambridge_10, 2, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_10_2 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 2);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_10_2, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'crater', N'hố (do bom, thiên thạch)', N'/ˈkreɪtər/', N'The bomb left a huge crater in the middle of the field.', N'https://assets.silaflow.com/vocab/294b3f25-67f7-4478-b813-24b3777786da.png', 'NOUN', NULL),
    (N'embellish', N'làm đẹp, tô điểm', N'/ɪmˈbelɪʃ/', N'She embellished the birthday cake with sugar flowers and little green leaves.', N'https://assets.silaflow.com/vocab/57503566-ae53-4623-b6a4-5f2b9a6e63fd.png', 'VERB', NULL),
    (N'derelict', N'bỏ hoang, đổ nát', N'/ˈderəlɪkt/', N'The derelict factory near the river has been empty for many years.', N'https://assets.silaflow.com/vocab/a5debc39-6155-464c-858b-433b953201a7.png', 'ADJECTIVE', NULL),
    (N'pristine', N'như mới, nguyên vẹn', N'/ˈprɪstiːn/', N'Although the house is fifty years old, its garden is still in pristine condition.', N'https://assets.silaflow.com/vocab/c36e1eb3-9cdb-43f2-b22a-0fe42bffb182.png', 'ADJECTIVE', NULL),
    (N'incarnation', N'phiên bản', N'/ˌɪnkɑːrˈneɪʃn/', N'This new game is the latest incarnation of a hit series from the 1990s.', N'https://assets.silaflow.com/vocab/f756e77d-515a-46ae-8c7c-865b86e4c603.png', 'NOUN', NULL),
    (N'incredibly', N'cực kỳ', N'/ɪnˈkredəbli/', N'The hike up the mountain was incredibly tiring, even for the guide.', N'https://assets.silaflow.com/vocab/e5e6d924-c933-4321-b5a7-ea3365c382d5.png', 'ADVERB', NULL),
    (N'hallmark', N'nét đặc trưng, dấu hiệu tiêu biểu', N'/ˈhɔːlmɑːk/', N'Careful planning is the hallmark of a good teacher.', N'https://assets.silaflow.com/vocab/9daedf22-3e7f-4701-aa62-d0f615a87621.png', 'NOUN', NULL),
    (N'aesthetically', N'về mặt thẩm mỹ', N'/esˈθetɪkli/', N'The new library is aesthetically pleasing, with its curved walls and large windows.', N'https://assets.silaflow.com/vocab/0e423306-cd19-4a20-ab9f-06beb73ecb39.png', 'ADVERB', NULL),
    (N'vigorous', N'mạnh mẽ, đầy năng lượng', N'/ˈvɪɡərəs/', N'The coach gave a vigorous speech before the final match began.', N'https://assets.silaflow.com/vocab/05d0b45a-933d-4c59-a604-c4a857f6b2a7.png', 'ADJECTIVE', NULL),
    (N'frontier', N'lĩnh vực mới (chưa khám phá)', N'/ˈfrʌntɪər/', N'Space travel is still a new frontier for science.', N'https://assets.silaflow.com/vocab/3cd5000b-92e0-4507-9610-f70308a85fca.png', 'NOUN', NULL),
    (N'labour-intensive', N'đòi hỏi nhiều nhân công', N'/ˌleɪbər ɪnˈtensɪv/', N'Picking tea leaves by hand is very labour-intensive work on this farm.', N'https://assets.silaflow.com/vocab/3935eb82-72d0-4ac1-b58e-75a71a9e362f.png', 'ADJECTIVE', NULL),
    (N'relocation', N'sự chuyển chỗ ở', N'/ˌriːləʊˈkeɪʃn/', N'The company paid for our family''s relocation to another city last year.', N'https://assets.silaflow.com/vocab/7b081d42-de9b-49e0-b816-7a7ad8c02ed6.png', 'NOUN', NULL),
    (N'await', N'chờ đợi', N'/əˈweɪt/', N'Passengers are awaiting news about their delayed flight at the airport.', N'https://assets.silaflow.com/vocab/42a793d7-a0bd-48ed-b27a-c5ca0325b8d1.png', 'VERB', NULL),
    (N'haulage', N'vận tải hàng hóa', N'/ˈhɔːlɪdʒ/', N'His family has worked in road haulage for over thirty years.', N'https://assets.silaflow.com/vocab/983bf915-8afe-4498-9186-139a08404967.png', 'NOUN', NULL),
    (N'distribution', N'sự phân bổ', N'/ˌdɪstrɪˈbjuːʃn/', N'The map shows the distribution of schools across the whole country.', N'https://assets.silaflow.com/vocab/2fa3fa2b-8532-4516-ab0a-91f66f7f615f.png', 'NOUN', NULL),
    (N'in favour of', N'ủng hộ, tán thành', N'/ɪn ˈfeɪvər əv/', N'Most students were in favour of starting school later in the morning.', N'https://assets.silaflow.com/vocab/cfbd8f1d-80de-4632-b7a9-0b4e1148e3e1.png', NULL, NULL),
    (N'imperative', N'cấp bách, khẩn thiết', N'/ɪmˈperətɪv/', N'It is imperative that we finish the report before the meeting tomorrow morning.', N'https://assets.silaflow.com/vocab/176695e4-ab02-430f-bc20-66b9973b75ff.png', 'ADJECTIVE', NULL),
    (N'policy', N'chính sách', N'/ˈpɒləsi/', N'The school has a strict policy against using phones during lessons.', N'https://assets.silaflow.com/vocab/a13ad482-954f-4fcf-9550-976b5c3276ec.png', 'NOUN', NULL),
    (N'integrate', N'tích hợp', N'/ˈɪntɪɡreɪt/', N'The company plans to integrate the new software into its existing system.', N'https://assets.silaflow.com/vocab/ff49a0ee-4bb9-4dd4-a669-c56d2995ce3c.png', 'VERB', NULL),
    (N'culprit', N'thủ phạm', N'/ˈkʌlprɪt/', N'The police finally found the culprit who broke the shop window.', N'https://assets.silaflow.com/vocab/4e0a9ed9-39b3-4b30-991d-c619b43641da.png', 'NOUN', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_10_2 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 3: Part 3 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 3)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 3 – Part 3', N'Part 3 — CEFR n/a.', @setId_senglish_ielts_cambridge_10, 3, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_10_3 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 3);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_10_3, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'ecological', N'thuộc sinh thái', N'/ˌiːkəˈlɒdʒɪkl/', N'Pollution from the factory caused serious ecological damage to the river and its wildlife.', N'https://assets.silaflow.com/vocab/57aec23a-922e-4ea9-9e6f-f6e94caa42a1.png', 'ADJECTIVE', NULL),
    (N'attributable', N'có thể quy cho, do', N'/əˈtrɪbjətəbl/', N'Most of the increase in sales is attributable to the new advertising campaign.', N'https://assets.silaflow.com/vocab/ca98eb4c-b266-4023-9515-a233a091efb4.png', 'ADJECTIVE', NULL),
    (N'complementary', N'bổ trợ, bổ sung', N'/ˌkɒmplɪˈmentri/', N'The two teaching methods are complementary, so students learn better when schools use both.', N'https://assets.silaflow.com/vocab/642f7011-dd6e-433b-a837-30d01a39c578.png', 'ADJECTIVE', NULL),
    (N'revitalize', N'hồi sinh, làm sống lại', N'/ˌriːˈvaɪtəlaɪz/', N'The new park helped revitalize the old neighborhood and brought people back.', N'https://assets.silaflow.com/vocab/d2e5df39-2bb5-418a-80b9-4bf733537238.png', 'VERB', NULL),
    (N'curb', N'kiềm chế, hạn chế', N'/kɜːb/', N'The government wants to curb the rising number of cars in the city center.', N'https://assets.silaflow.com/vocab/a03c8f41-bdc9-4b35-971d-c3ad7dec3275.png', 'VERB', NULL),
    (N'ratio', N'tỷ lệ', N'/ˈreɪʃiəʊ/', N'The ratio of boys to girls in our class is two to one.', N'https://assets.silaflow.com/vocab/3eada8c9-ebbf-4f5f-8ae6-7dc6fdfa9a55.png', 'NOUN', NULL),
    (N'occupancy', N'tỷ lệ lấp đầy', N'/ˈɒkjəpənsi/', N'Hotel occupancy is usually highest in the summer holidays.', N'https://assets.silaflow.com/vocab/01b4b068-6441-4974-bf4e-599c360f851c.png', 'NOUN', NULL),
    (N'pricing', N'sự định giá', N'/ˈpraɪsɪŋ/', N'The company changed its pricing to attract more customers to the new phone plan.', N'https://assets.silaflow.com/vocab/e4a26a58-f704-4d74-b064-cc5e9937bf69.png', 'NOUN', NULL),
    (N'cohesion', N'sự gắn kết', N'/kəʊˈhiːʒn/', N'Team activities help build cohesion among students in a new class.', N'https://assets.silaflow.com/vocab/dd4027b3-05a9-4af7-bbe7-819f7563f603.png', 'NOUN', NULL),
    (N'saturate', N'làm tràn ngập', N'/ˈsætʃəreɪt/', N'Cheap online ads have saturated the market, so shoppers now ignore most of them.', N'https://assets.silaflow.com/vocab/650b569b-111e-47e7-abf4-42e9cb0ebc61.png', 'VERB', NULL),
    (N'artery', N'tuyến giao thông chính', N'/ˈɑːtəri/', N'The river is the main artery for moving goods through the city.', N'https://assets.silaflow.com/vocab/de818121-c27a-4ae1-bd1b-3c56bc90d1f0.png', 'NOUN', NULL),
    (N'marked', N'rõ rệt', N'/mɑːkt/', N'There has been a marked improvement in her English this year.', N'https://assets.silaflow.com/vocab/046cf504-937a-4896-a6e7-e7120158a3ed.png', 'ADJECTIVE', NULL),
    (N'deterioration', N'sự xấu đi, sự suy giảm', N'/dɪˌtɪəriəˈreɪʃn/', N'Doctors are worried about the rapid deterioration of his health this winter.', N'https://assets.silaflow.com/vocab/ad329ce6-0e95-4504-9b99-70219b878fa0.png', 'NOUN', NULL),
    (N'instinctively', N'bằng trực giác', N'/ɪnˈstɪŋktɪvli/', N'When the ball flew toward her, she instinctively raised her hands to catch it.', N'https://assets.silaflow.com/vocab/f65dffef-99ed-4cb2-afe6-c2df83dc5576.png', 'ADVERB', NULL),
    (N'ambition', N'tham vọng', N'/æmˈbɪʃn/', N'Her biggest ambition is to become a doctor and help people in her village.', N'https://assets.silaflow.com/vocab/bd8bd871-a85c-486b-8b94-8c4e63144f4d.png', 'NOUN', NULL),
    (N'underline', N'nhấn mạnh', N'/ˌʌndəˈlaɪn/', N'The teacher''s comments underline how important it is to practise speaking every day.', N'https://assets.silaflow.com/vocab/67adbd50-f818-4524-a83d-bc362d92f258.png', 'VERB', NULL),
    (N'outperform', N'làm tốt hơn, vượt trội hơn', N'/ˌaʊtpərˈfɔːrm/', N'Our team outperformed every other group in the final science project.', N'https://assets.silaflow.com/vocab/12110cf3-6565-49ed-b0b2-29ac865ce869.png', 'VERB', NULL),
    (N'joint', N'chung', N'/dʒɔɪnt/', N'They opened a joint bank account to save money for their wedding.', N'https://assets.silaflow.com/vocab/d5d307ea-c1f4-4300-a232-d8704259bcc7.png', 'ADJECTIVE', NULL),
    (N'partnership', N'quan hệ hợp tác', N'/ˈpɑːtnəʃɪp/', N'The school built a partnership with a local company to train students.', N'https://assets.silaflow.com/vocab/7f1f27f0-14cd-4790-9f69-656a57eb30b0.png', 'NOUN', NULL),
    (N'co-worker', N'đồng nghiệp', N'/ˈkəʊ wɜːkər/', N'My co-worker brought cake to the office for her birthday.', N'https://assets.silaflow.com/vocab/8966a339-a3cd-48c6-8d11-541b8c85281c.png', 'NOUN', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_10_3 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 4: Part 4 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 4)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 4 – Part 4', N'Part 4 — CEFR n/a.', @setId_senglish_ielts_cambridge_10, 4, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_10_4 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 4);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_10_4, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'invariably', N'luôn luôn', N'/ɪnˈveəriəbli/', N'When I travel in summer, the trains are invariably full of tourists.', N'https://assets.silaflow.com/vocab/6fe8f5ab-84ea-49b1-9ffe-8440303d5185.png', 'ADVERB', NULL),
    (N'liable', N'dễ bị, có khả năng (xấu)', N'/ˈlaɪəbl/', N'People are liable to make mistakes when they are very tired.', N'https://assets.silaflow.com/vocab/15afe79a-de7c-4b1b-9aeb-c4e968dd58ab.png', 'ADJECTIVE', NULL),
    (N'overbearing', N'độc đoán', N'/ˌəʊvəˈbeərɪŋ/', N'My overbearing boss checks every small detail and never lets us decide anything.', N'https://assets.silaflow.com/vocab/babba5ab-ec40-46a2-adc4-3285f995ba0f.png', 'ADJECTIVE', NULL),
    (N'regrettable', N'đáng tiếc, đáng hối tiếc', N'/rɪˈɡretəbl/', N'It is regrettable that so many young people cannot find work in the city.', N'https://assets.silaflow.com/vocab/09609848-f861-4a58-8278-b551c5f7e031.png', 'ADJECTIVE', NULL),
    (N'interchange', N'sự trao đổi', N'/ˈɪntətʃeɪndʒ/', N'The workshop encourages a free interchange of ideas between students and teachers from different countries.', N'https://assets.silaflow.com/vocab/97f2c2be-0f8e-4e69-95b0-620905aaecd3.png', 'NOUN', NULL),
    (N'surroundings', N'không gian xung quanh', N'/səˈraʊndɪŋz/', N'The hotel is quiet, and guests enjoy the beautiful natural surroundings of the lake.', N'https://assets.silaflow.com/vocab/e31f4705-c053-4150-ae88-697a12582464.png', 'NOUN', NULL),
    (N'luxurious', N'sang trọng', N'/lʌɡˈʒʊəriəs/', N'We stayed in a luxurious hotel with a beautiful view of the sea.', N'https://assets.silaflow.com/vocab/2f14ca3b-c88f-4928-9f1c-0fb3a1dbb7c0.png', 'ADJECTIVE', NULL),
    (N'state-of-the-art', N'tiên tiến, hiện đại', N'/ˌsteɪt əv ði ˈɑːt/', N'The hospital bought state-of-the-art equipment to improve its care for patients.', N'https://assets.silaflow.com/vocab/638805a5-bac9-407b-97ef-c79e6897f4d0.png', 'ADJECTIVE', NULL),
    (N'peer', N'bạn đồng trang lứa', N'/pɪər/', N'Teenagers often feel pressure to dress like their peers at school.', N'https://assets.silaflow.com/vocab/739802fe-f405-4a52-a707-18c4cd3d8e49.png', 'NOUN', NULL),
    (N'revolutionise', N'cách mạng hóa', N'/ˌrevəˈluːʃənaɪz/', N'The internet has revolutionised the way people learn new languages around the world.', N'https://assets.silaflow.com/vocab/5299a4d9-0ac2-481f-99b3-1b3de7a58302.png', 'VERB', NULL),
    (N'conflicting', N'đối lập, mâu thuẫn', N'/kənˈflɪktɪŋ/', N'The two reports gave conflicting information about the new road project.', N'https://assets.silaflow.com/vocab/bca120b9-4064-488a-88e8-cdb046b64378.png', 'ADJECTIVE', NULL),
    (N'veteran', N'người kỳ cựu', N'/ˈvetərən/', N'The veteran teacher gave useful advice to the new staff at the school.', N'https://assets.silaflow.com/vocab/168ee950-7635-423c-a12b-372733fe5e87.png', 'NOUN', NULL),
    (N'inhibit', N'ức chế, kìm hãm', N'/ɪnˈhɪbɪt/', N'Cold weather can inhibit the growth of many garden plants.', N'https://assets.silaflow.com/vocab/46829c2e-3b8b-434d-a8ca-90fb2751cbcb.png', 'VERB', NULL),
    (N'pervasive', N'lan tràn khắp nơi', N'/pəˈveɪsɪv/', N'The pervasive influence of social media can be seen in almost every part of modern life.', N'https://assets.silaflow.com/vocab/455c9543-035f-4bdf-a2e0-151509d36bee.png', 'ADJECTIVE', NULL),
    (N'resist', N'chống lại, cưỡng lại', N'/rɪˈzɪst/', N'It is hard to resist eating cake when you feel hungry.', N'https://assets.silaflow.com/vocab/fe4a7522-58b8-47e8-a193-dcccb6cca8a2.png', 'VERB', NULL),
    (N'passivity', N'tính thụ động', N'/pæˈsɪvəti/', N'His passivity in meetings meant that his good ideas were never heard by the team.', N'https://assets.silaflow.com/vocab/7f73638e-0af5-4fe0-a421-c920bbd53a66.png', 'NOUN', NULL),
    (N'formula', N'công thức', N'/ˈfɔːmjələ/', N'There is no simple formula for learning a language quickly and easily.', N'https://assets.silaflow.com/vocab/94df3729-a0a6-4b94-b353-f75a93c74b0a.png', 'NOUN', NULL),
    (N'enigma', N'bí ẩn', N'/ɪˈnɪɡmə/', N'The old painter''s disappearance remained an enigma to everyone in the small town.', N'https://assets.silaflow.com/vocab/44942248-9b24-4c98-ae84-bbd263e28052.png', 'NOUN', NULL),
    (N'wrestle', N'vật lộn (với vấn đề)', N'/ˈresl/', N'Many students wrestle with difficult grammar rules when they first learn English.', N'https://assets.silaflow.com/vocab/6ef7e49d-4657-48f2-8e89-25d49b7df9e0.png', 'VERB', NULL),
    (N'anthropological', N'thuộc nhân chủng học', N'/ˌænθrəpəˈlɒdʒɪkl/', N'The museum has an anthropological collection of tools from many ancient cultures.', N'https://assets.silaflow.com/vocab/fc8fc515-9006-4ec6-a640-07d182de48b0.png', 'ADJECTIVE', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_10_4 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 5: Part 5 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 5)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 5 – Part 5', N'Part 5 — CEFR n/a.', @setId_senglish_ielts_cambridge_10, 5, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_10_5 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 5);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_10_5, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'affluent', N'giàu có', N'/ˈæfluənt/', N'They live in an affluent neighborhood with big houses and quiet, tree-lined streets.', N'https://assets.silaflow.com/vocab/57064fa0-cb6b-439d-86c1-19d2afd26791.png', 'ADJECTIVE', NULL),
    (N'middle-class', N'trung lưu', N'/ˌmɪdl ˈklɑːs/', N'They live in a middle-class neighborhood with good schools and quiet streets.', N'https://assets.silaflow.com/vocab/aaac1340-653c-4995-9d08-dc2eb976b384.png', 'ADJECTIVE', NULL),
    (N'political', N'mang tính chính trị', N'/pəˈlɪtɪkl/', N'Many young people are losing interest in political debates on television.', N'https://assets.silaflow.com/vocab/89b7a29c-3944-47cb-9f64-8336ef14ad4d.png', 'ADJECTIVE', NULL),
    (N'antiseptic', N'thuốc sát trùng', N'/ˌæntiˈseptɪk/', N'The nurse cleaned the small cut with antiseptic before putting on a bandage.', N'https://assets.silaflow.com/vocab/7707e1a0-62b9-44b6-ae13-b9ee98bdf109.png', 'NOUN', NULL),
    (N'property', N'thuộc tính, tính chất', N'/ˈprɒpəti/', N'Scientists tested the chemical properties of the new metal before using it.', N'https://assets.silaflow.com/vocab/affad39c-5d0e-45a8-b792-ecf1daadab75.png', 'NOUN', NULL),
    (N'dysentery', N'kiết lị', N'/ˈdɪsəntri/', N'Dirty drinking water can cause dysentery, especially in places without proper sanitation.', N'https://assets.silaflow.com/vocab/8dce3776-b094-4464-b9f6-447dcc00ca7e.png', 'NOUN', NULL),
    (N'deduction', N'sự suy diễn, sự suy luận', N'/dɪˈdʌkʃn/', N'Her quick deduction from the muddy footprints helped the police find the thief.', N'https://assets.silaflow.com/vocab/dac7cfe2-0e36-4bed-a0c6-e2c421ed065b.png', 'NOUN', NULL),
    (N'wary', N'cẩn trọng', N'/ˈweəri/', N'After the scam, she became wary of emails asking for her bank details.', N'https://assets.silaflow.com/vocab/ea847acd-7246-4be9-8898-037fb649d881.png', 'ADJECTIVE', NULL),
    (N'favourable', N'thuận lợi', N'/ˈfeɪvərəbl/', N'The weather was favourable for sailing, so we left the harbour early.', N'https://assets.silaflow.com/vocab/7c3db47e-fb0e-486e-b0fd-bf4e74041301.png', 'ADJECTIVE', NULL),
    (N'scepticism', N'sự hoài nghi', N'/ˈskeptɪsɪzəm/', N'Many scientists greeted the new diet claims with scepticism and asked for more evidence.', N'https://assets.silaflow.com/vocab/f4f2fcb7-6192-4bef-9081-b34549091a7a.png', 'NOUN', NULL),
    (N'admiration', N'sự khâm phục, sự ngưỡng mộ', N'/ˌædməˈreɪʃn/', N'She looked at the old teacher with deep admiration after his speech.', N'https://assets.silaflow.com/vocab/eda8498a-298b-4f3b-ab29-f6f747fbdeb2.png', 'NOUN', NULL),
    (N'burst', N'tràng, loạt (đột ngột)', N'/bɜːst/', N'The comedian''s joke caused a sudden burst of laughter from the audience.', N'https://assets.silaflow.com/vocab/82620e47-4992-43a1-9c8f-763631432167.png', 'NOUN', NULL),
    (N'infant', N'trẻ sơ sinh', N'/ˈɪnfənt/', N'The nurse gently picked up the sleeping infant from the small bed.', N'https://assets.silaflow.com/vocab/6d83e5bc-2d2e-473e-b018-5f48fe23dfc4.png', 'NOUN', NULL),
    (N'halve', N'giảm một nửa', N'/hɑːv/', N'The company hopes to halve its energy costs by next year.', N'https://assets.silaflow.com/vocab/ff351911-68c1-49e3-8b33-ebedddcd2832.png', 'VERB', NULL),
    (N'alight on', N'tình cờ nghĩ ra', N'/əˈlaɪt ɒn/', N'After many meetings, the team finally alighted on a clever name for the product.', N'https://assets.silaflow.com/vocab/6282a5be-e383-4f09-91ac-c2f10a701ac3.png', 'PHRASAL_VERB', NULL),
    (N'static', N'không thay đổi, ổn định', N'/ˈstætɪk/', N'House prices stayed static for several years before they started to rise.', N'https://assets.silaflow.com/vocab/e285d680-e2c6-4e7f-8421-58b2c5788ec1.png', 'ADJECTIVE', NULL),
    (N'sanitation', N'hệ thống vệ sinh', N'/ˌsænɪˈteɪʃn/', N'Poor sanitation in the crowded town caused many people to get sick.', N'https://assets.silaflow.com/vocab/6e9a68ac-01f7-4498-874f-4255501d77fd.png', 'NOUN', NULL),
    (N'deduce', N'suy luận', N'/dɪˈdjuːs/', N'From the muddy footprints, we could deduce that someone had come in.', N'https://assets.silaflow.com/vocab/70ebdff4-58fb-4f13-b435-e55cc8fc405a.png', 'VERB', NULL),
    (N'prevalence', N'sự phổ biến', N'/ˈprevələns/', N'Doctors are worried about the growing prevalence of diabetes among young people in the city.', N'https://assets.silaflow.com/vocab/c7d08b98-ff41-429a-b92c-877bf66b25bc.png', 'NOUN', NULL),
    (N'indirectly', N'gián tiếp', N'/ˌɪndəˈrektli/', N'She learned about the job offer indirectly, through a friend of her sister.', N'https://assets.silaflow.com/vocab/d5a2e5f3-374b-4e2a-8674-8e5e29c34fd1.png', 'ADVERB', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_10_5 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 6: Part 6 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 6)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 6 – Part 6', N'Part 6 — CEFR n/a.', @setId_senglish_ielts_cambridge_10, 6, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_10_6 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 6);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_10_6, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'gifted', N'có khiếu', N'/ˈɡɪftɪd/', N'She is a gifted pianist who started performing at the age of eight.', N'https://assets.silaflow.com/vocab/52154697-1a12-4b46-9e8b-f78bf62c1908.png', 'ADJECTIVE', NULL),
    (N'verbal', N'bằng lời nói', N'/ˈvɜːrbl/', N'She gave a verbal warning before sending the written notice.', N'https://assets.silaflow.com/vocab/07998991-da18-4ded-896a-1df892d02e8e.png', 'ADJECTIVE', NULL),
    (N'conversely', N'ngược lại', N'/ˈkɑːnvɜːrsli/', N'Some people work best in the morning; conversely, others prefer to study late at night.', N'https://assets.silaflow.com/vocab/8424303c-7aaa-4825-8bce-5e7a97c79985.png', 'ADVERB', NULL),
    (N'anxiety', N'sự lo âu', N'/æŋˈzaɪəti/', N'Many students feel anxiety before an important exam, especially when they have not slept well.', N'https://assets.silaflow.com/vocab/e657b22e-0827-4975-8b46-721846d6f802.png', 'NOUN', NULL),
    (N'curiosity', N'sự tò mò', N'/ˌkjʊriˈɑːsəti/', N'The little boy looked at the butterfly with great curiosity.', N'https://assets.silaflow.com/vocab/6092f9b6-9804-48d2-a081-0ecd83edd699.png', 'NOUN', NULL),
    (N'deprived', N'thiếu thốn, nghèo khó', N'/dɪˈpraɪvd/', N'Many children from deprived areas do not have enough books or healthy food.', N'https://assets.silaflow.com/vocab/4b3683c7-fe4c-4db3-a9fa-779b70a8b409.png', 'ADJECTIVE', NULL),
    (N'succinctly', N'một cách súc tích', N'/səkˈsɪŋktli/', N'She explained the new rules succinctly, so everyone understood them quickly.', N'https://assets.silaflow.com/vocab/d0efb922-2d65-4c47-9e21-37e473b03425.png', 'ADVERB', NULL),
    (N'self-reliance', N'sự tự lực', N'/ˌself rɪˈlaɪəns/', N'Living alone at university taught him self-reliance and helped him manage his own money.', N'https://assets.silaflow.com/vocab/6ed1c673-18b7-4d27-915b-ea5f17420dbb.png', 'NOUN', NULL),
    (N'availability', N'sự có mặt, lịch rảnh', N'/əˌveɪləˈbɪləti/', N'Please check your availability for next Friday before we book the meeting room.', N'https://assets.silaflow.com/vocab/1bf19799-b96b-4c7b-a034-519db0ec2633.png', 'NOUN', NULL),
    (N'qualitative', N'thiên về chất lượng', N'/ˈkwɒlɪtətɪv/', N'The study used qualitative research, such as interviews, to understand how students feel about homework.', N'https://assets.silaflow.com/vocab/4cd1c538-26c6-452a-86d8-9894bbbfd782.png', 'ADJECTIVE', NULL),
    (N'mainly', N'chủ yếu', N'/ˈmeɪnli/', N'The students in this class are mainly from Asian countries.', N'https://assets.silaflow.com/vocab/8740b00e-3fe1-41ad-ba44-74e4776a0187.png', 'ADVERB', NULL),
    (N'apprentice', N'người học việc', N'/əˈprentɪs/', N'The young apprentice learned to bake bread from the head baker.', N'https://assets.silaflow.com/vocab/65747508-aa6c-4680-b9dd-611d86bbf1a3.png', 'NOUN', NULL),
    (N'reproduction', N'bản sao chép', N'/ˌriːprəˈdʌkʃn/', N'The museum shop sells a high-quality reproduction of this famous painting.', N'https://assets.silaflow.com/vocab/a9f5f1b2-16b0-4cae-86f7-e9037c39b1ba.png', 'NOUN', NULL),
    (N'replication', N'bản sao', N'/ˌreplɪˈkeɪʃn/', N'The museum built a perfect replication of the ancient temple for visitors to explore.', N'https://assets.silaflow.com/vocab/5bd33433-f46d-4d1b-8917-d5a30af49d0d.png', 'NOUN', NULL),
    (N'duplication', N'sự trùng lặp', N'/ˌdjuːplɪˈkeɪʃn/', N'Sharing files helps our team avoid duplication of work and saves a lot of time.', N'https://assets.silaflow.com/vocab/a1fb650e-01c3-4871-8320-5925b8cc9f15.png', 'NOUN', NULL),
    (N'worthlessness', N'cảm giác vô dụng', N'/ˈwɜːθləsnəs/', N'After losing his job, he struggled with deep feelings of worthlessness.', N'https://assets.silaflow.com/vocab/a431f185-4cd6-4c7d-bbe3-8e0d181a9c28.png', 'NOUN', NULL),
    (N'self-reliant', N'tự lực, tự lập', N'/ˌself rɪˈlaɪənt/', N'Living alone abroad made her more confident and self-reliant.', N'https://assets.silaflow.com/vocab/05c524c3-72af-4d4e-a396-21a29d9e547c.png', 'ADJECTIVE', NULL),
    (N'sheer', N'khổng lồ (nhấn mạnh mức độ)', N'/ʃɪə(r)/', N'The sheer size of the crowd at the festival surprised everyone.', N'https://assets.silaflow.com/vocab/d99c4e8b-73d1-4737-93a2-bb9d88eaa7b7.png', 'ADJECTIVE', NULL),
    (N'harmony', N'sự hài hòa', N'/ˈhɑːməni/', N'The painter chose soft colors to create harmony in the whole room.', N'https://assets.silaflow.com/vocab/1495981a-c8c6-47f3-88ec-7c15ce3d6d76.png', 'NOUN', NULL),
    (N'render', N'làm cho (trở nên)', N'/ˈrendə(r)/', N'The heavy storm rendered the old bridge unsafe for cars and trucks.', N'https://assets.silaflow.com/vocab/eb5e05b5-058e-4454-b25a-b3d66ba78069.png', 'VERB', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_10_6 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 7: Part 7 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 7)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 7 – Part 7', N'Part 7 — CEFR n/a.', @setId_senglish_ielts_cambridge_10, 7, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_10_7 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 7);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_10_7, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'incomparably', N'vượt xa, hơn hẳn', N'/ɪnˈkɒmprəbli/', N'This new phone is incomparably faster than my old one.', N'https://assets.silaflow.com/vocab/362e582f-0148-44ef-ab39-971946a250ef.png', 'ADVERB', NULL),
    (N'monetary', N'thuộc tiền tệ', N'/ˈmʌnɪtri/', N'The central bank changed its monetary policy to control rising prices across the country.', N'https://assets.silaflow.com/vocab/af0ed343-11e2-41af-aa6e-5048287fca40.png', 'ADJECTIVE', NULL),
    (N'distressing', N'gây đau buồn', N'/dɪˈstresɪŋ/', N'It was distressing to watch the old dog struggle to walk.', N'https://assets.silaflow.com/vocab/cc2bbf00-d382-4dc7-8f2b-6537f4cbe07f.png', 'ADJECTIVE', NULL),
    (N'facsimile', N'bản sao y nguyên', N'/fækˈsɪməli/', N'The museum sells a facsimile of the original medieval manuscript in its gift shop.', N'https://assets.silaflow.com/vocab/683a7dba-3b64-4a47-8fab-c0f6741a0525.png', 'NOUN', NULL),
    (N'in awe of', N'kính nể, kính phục', N'/ɪn ɔː əv/', N'The young students were in awe of their famous science teacher.', N'https://assets.silaflow.com/vocab/d7f8bca5-353f-4bba-90ff-31e7e6ee0109.png', NULL, NULL),
    (N'distinctly', N'rõ rệt', N'/dɪˈstɪŋktli/', N'The two brothers have distinctly different personalities, even though they look alike.', N'https://assets.silaflow.com/vocab/6eea3320-8c5b-4548-8631-9ce5048f97b3.png', 'ADVERB', NULL),
    (N'entity', N'thực thể', N'/ˈentəti/', N'The two small banks merged to create one large legal entity.', N'https://assets.silaflow.com/vocab/76005913-4c78-4063-8021-07e81746d31f.png', 'NOUN', NULL),
    (N'output', N'sản lượng', N'/ˈaʊtpʊt/', N'The factory increased its output by ten percent after buying new machines.', N'https://assets.silaflow.com/vocab/1d22cb11-8ecc-4858-ad57-a807f2780397.png', 'NOUN', NULL),
    (N'fragmentation', N'sự phân mảnh', N'/ˌfræɡmenˈteɪʃn/', N'Experts warn that the fragmentation of society is making it harder for people to agree.', N'https://assets.silaflow.com/vocab/e8a9ff3a-915e-4548-ad1c-6bcb841be5b1.png', 'NOUN', NULL),
    (N'accommodation', N'chỗ ở', N'/əˌkɒməˈdeɪʃn/', N'The university helps international students find cheap accommodation near the campus.', N'https://assets.silaflow.com/vocab/2a00bbbe-df7a-4be9-af28-ca947401f78b.png', 'NOUN', NULL),
    (N'facility', N'cơ sở vật chất', N'/fəˈsɪləti/', N'The hotel has excellent facilities, including a swimming pool and a gym.', N'https://assets.silaflow.com/vocab/829948da-e56d-474a-bd52-0e85051bda7d.png', 'NOUN', NULL),
    (N'enterprise', N'doanh nghiệp', N'/ˈentəpraɪz/', N'She started a small enterprise selling handmade soap online with her sister.', N'https://assets.silaflow.com/vocab/79c7d925-2f35-4909-9bcf-05ef240baa3e.png', 'NOUN', NULL),
    (N'amorphous', N'mơ hồ, không rõ ràng', N'/əˈmɔːfəs/', N'The manager''s amorphous plan left the team unsure what to do next.', N'https://assets.silaflow.com/vocab/56a81a9c-4b39-45dc-b938-c24173c5ac73.png', 'ADJECTIVE', NULL),
    (N'credible', N'đáng tin cậy', N'/ˈkredəbl/', N'The witness gave a credible account of what happened that night.', N'https://assets.silaflow.com/vocab/ad9f3775-09d3-4fa1-9057-0357815ea683.png', 'ADJECTIVE', NULL),
    (N'institutionalise', N'thể chế hoá', N'/ˌɪnstɪˈtjuːʃənəlaɪz/', N'The company decided to institutionalise its safety rules so every new worker must follow them.', N'https://assets.silaflow.com/vocab/30ba9eee-6034-4dc4-bb6b-a438713c99dc.png', 'VERB', NULL),
    (N'scope', N'cơ hội, khả năng', N'/skəʊp/', N'There is plenty of scope for growth in this small company.', N'https://assets.silaflow.com/vocab/f98a5fdc-2645-43c5-bdab-d4fd60595a9a.png', 'NOUN', NULL),
    (N'religious', N'sùng đạo', N'/rɪˈlɪdʒəs/', N'My grandmother is very religious and goes to church every Sunday morning.', N'https://assets.silaflow.com/vocab/12c0ebd3-4780-40b0-8b0d-83a78fc7e5d7.png', 'ADJECTIVE', NULL),
    (N'gain', N'lợi ích', N'/ɡeɪn/', N'The company reported big gains in sales after launching its new website.', N'https://assets.silaflow.com/vocab/17403e9f-9b02-495f-88b7-2879509e03a5.png', 'NOUN', NULL),
    (N'aristocrat', N'quý tộc', N'/ˈærɪstəkræt/', N'The aristocrat lived in a huge country house with beautiful gardens and many servants.', N'https://assets.silaflow.com/vocab/65d51398-6930-48dd-8bd3-2218eba2c062.png', 'NOUN', NULL),
    (N'pigment', N'sắc tố', N'/ˈpɪɡmənt/', N'Melanin is the dark pigment that gives human skin its color.', N'https://assets.silaflow.com/vocab/a2d047f2-8945-4d0d-93b7-39bd10da15dd.png', 'NOUN', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_10_7 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 8: Part 8 (20 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 8)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 8 – Part 8', N'Part 8 — CEFR n/a.', @setId_senglish_ielts_cambridge_10, 8, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_10_8 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 8);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_10_8, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'photosynthesis', N'sự quang hợp', N'/ˌfəʊtəʊˈsɪnθəsɪs/', N'Plants use sunlight for photosynthesis to make food from water and air.', N'https://assets.silaflow.com/vocab/aaaa96c9-250f-468d-b249-dc0148e6b913.png', 'NOUN', NULL),
    (N'convert', N'chuyển đổi', N'/kənˈvɜːt/', N'They plan to convert the old barn into a family home.', N'https://assets.silaflow.com/vocab/c65e8c5f-1844-43cf-9f0d-c57be4e87d97.png', 'VERB', NULL),
    (N'warning', N'cảnh báo', N'/ˈwɔːnɪŋ/', N'The sign gave a clear warning about the strong waves at the beach.', N'https://assets.silaflow.com/vocab/18c2a91d-a92c-4c7d-ae7f-899330f33595.png', 'NOUN', NULL),
    (N'herbivorous', N'ăn cỏ', N'/hɜːˈbɪvərəs/', N'Cows and sheep are herbivorous animals that eat grass all day.', N'https://assets.silaflow.com/vocab/3a610b5f-2279-446c-825d-f9a720904ba1.png', 'ADJECTIVE', NULL),
    (N'mount', N'tổ chức, phát động', N'/maʊnt/', N'Local students mounted a campaign to protect the old park from developers.', N'https://assets.silaflow.com/vocab/788de525-7c6b-42d6-9fd1-0c2f045bfe17.png', 'VERB', NULL),
    (N'infestation', N'sự tràn ngập (sâu bọ, chuột)', N'/ˌɪnfeˈsteɪʃn/', N'The restaurant was closed because of a serious rat infestation in the kitchen.', N'https://assets.silaflow.com/vocab/ae2a53ff-3cae-4f78-9566-0a31dcfc2380.png', 'NOUN', NULL),
    (N'freezing', N'rất lạnh, lạnh buốt', N'/ˈfriːzɪŋ/', N'Put on your coat, because it is freezing outside today.', N'https://assets.silaflow.com/vocab/32bb3aac-5ca7-484a-92db-ad79e49c44c4.png', 'ADJECTIVE', NULL),
    (N'paradoxical', N'nghịch lý', N'/ˌpærəˈdɒksɪkl/', N'It is paradoxical that the busiest city has some of the loneliest people.', N'https://assets.silaflow.com/vocab/3dd9afa9-d158-4a2d-8e85-8c3864671863.png', 'ADJECTIVE', NULL),
    (N'supreme', N'tối cao, cao nhất', N'/suˈpriːm/', N'The team showed supreme confidence before the final match of the season.', N'https://assets.silaflow.com/vocab/bd21747c-9cb8-47d9-84e6-1b53d3e1fc37.png', 'ADJECTIVE', NULL),
    (N'hue', N'sắc thái màu', N'/hjuː/', N'The sunset painted the sky in warm hues of orange and pink.', N'https://assets.silaflow.com/vocab/2ed61370-0eba-4b13-933a-0b53b6f529f4.png', 'NOUN', NULL),
    (N'overexposure', N'sự tiếp xúc quá mức', N'/ˌəʊvərɪkˈspəʊʒə(r)/', N'Overexposure to strong sunlight can damage your skin and eyes.', N'https://assets.silaflow.com/vocab/697afecf-a624-4289-a48b-a18960ca9c5c.png', 'NOUN', NULL),
    (N'lay', N'đẻ (trứng)', N'/leɪ/', N'Hens usually lay one egg every day on the farm.', N'https://assets.silaflow.com/vocab/ae1ffd2e-23ff-4075-8d33-45ba3c0157c3.png', 'VERB', NULL),
    (N'captivating', N'làm say đắm, quyến rũ', N'/ˈkæptɪveɪtɪŋ/', N'Her captivating voice made everyone in the room stop and listen.', N'https://assets.silaflow.com/vocab/28987790-d5c4-4b93-b6c8-6a9a1f7f883a.png', 'ADJECTIVE', NULL),
    (N'puzzle', N'làm bối rối', N'/ˈpʌzl/', N'The strange noise from the engine puzzled the mechanic for several hours.', N'https://assets.silaflow.com/vocab/678bc0d7-5d2a-44bb-9b75-32e104e75149.png', 'VERB', NULL),
    (N'scramble', N'tranh cướp, tranh giành', N'/ˈskræmbl/', N'Fans scrambled to get the last tickets before the concert sold out.', N'https://assets.silaflow.com/vocab/920ec284-d3a2-4b55-8c7f-4104e96ede74.png', 'VERB', NULL),
    (N'withdraw', N'rút lại', N'/wɪθˈdrɔː/', N'The company decided to withdraw its offer after the public complained.', N'https://assets.silaflow.com/vocab/38f55ad8-ccb2-44d2-9891-2a58a9a99da6.png', 'VERB', NULL),
    (N'ascertain', N'xác định, xác minh', N'/ˌæsəˈteɪn/', N'The police are trying to ascertain the cause of the fire.', N'https://assets.silaflow.com/vocab/08e1cba2-bfc0-4213-81ab-a82138a79140.png', 'VERB', NULL),
    (N'exquisitely', N'một cách tinh xảo, tuyệt đẹp', N'/ˈekskwɪzɪtli/', N'The tiny wedding cake was exquisitely decorated with sugar flowers and gold ribbon.', N'https://assets.silaflow.com/vocab/1a064c4f-a659-48ba-858e-66ae3196bbdb.png', 'ADVERB', NULL),
    (N'deficiency', N'sự thiếu hụt', N'/dɪˈfɪʃnsi/', N'The doctor said her tiredness was caused by an iron deficiency.', N'https://assets.silaflow.com/vocab/e7e94f63-0cf9-4052-9890-435ad57b6bd4.png', 'NOUN', NULL),
    (N'acute', N'nghiêm trọng, gay gắt', N'/əˈkjuːt/', N'The city has an acute shortage of clean water this summer.', N'https://assets.silaflow.com/vocab/b78062b6-77f2-43ec-831e-6af2e3ccf09d.png', 'ADJECTIVE', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_10_8 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

-- Unit 9: Part 9 (6 từ, CEFR ?) 
IF NOT EXISTS (SELECT 1 FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 9)
    INSERT INTO word_sets (name, description, vocabulary_set_id, display_order, created_at, updated_at)
    VALUES (N'Unit 9 – Part 9', N'Part 9 — CEFR n/a.', @setId_senglish_ielts_cambridge_10, 9, SYSDATETIME(), SYSDATETIME());
DECLARE @ws_senglish_ielts_cambridge_10_9 BIGINT = (SELECT id FROM word_sets WHERE vocabulary_set_id = @setId_senglish_ielts_cambridge_10 AND display_order = 9);

INSERT INTO vocabularies (word, meaning, pronunciation, example_sentence, audio_url, image_url,
                          part_of_speech, level, word_set_id, created_at, updated_at)
SELECT v.word, v.meaning, v.pron, v.example, NULL, v.img, v.pos, v.lvl, @ws_senglish_ielts_cambridge_10_9, SYSDATETIME(), SYSDATETIME()
FROM (VALUES
    (N'unstable', N'không ổn định', N'/ʌnˈsteɪbl/', N'The country became politically unstable after the president resigned last year.', N'https://assets.silaflow.com/vocab/3f83e97b-0e9e-4626-882f-ab47fde4b29e.png', 'ADJECTIVE', NULL),
    (N'burial ground', N'nơi chôn cất, nghĩa trang', N'/ˈberiəl ɡraʊnd/', N'Archaeologists found an ancient burial ground beneath the old field near the village.', N'https://assets.silaflow.com/vocab/df59f9fd-c0fe-44d3-a699-fab473cf213f.png', 'NOUN', NULL),
    (N'grave', N'mộ', N'/ɡreɪv/', N'She put fresh flowers on her grandfather''s grave.', N'https://assets.silaflow.com/vocab/2ea26e30-21c6-428d-94f7-844dc71289b7.png', 'NOUN', NULL),
    (N'remains', N'tàn tích', N'/rɪˈmeɪnz/', N'Archaeologists found the remains of an ancient city under the sand.', N'https://assets.silaflow.com/vocab/96986f9a-63c6-42d7-be9f-a83a1b5c89a7.png', 'NOUN', NULL),
    (N'conclusively', N'một cách dứt khoát', N'/kənˈkluːsɪvli/', N'The tests proved conclusively that the new medicine was safe for children.', N'https://assets.silaflow.com/vocab/56d351fb-eac2-499f-8511-4ae21cb304a6.png', 'ADVERB', NULL),
    (N'stubborn', N'bướng bỉnh, cứng đầu', N'/ˈstʌbən/', N'My grandfather is too stubborn to ask anyone for help with his phone.', N'https://assets.silaflow.com/vocab/293b7452-bce9-4a66-a7f0-a5d9f9e4d3bc.png', 'ADJECTIVE', NULL)
) v(word, meaning, pron, example, img, pos, lvl)
WHERE v.word IS NOT NULL AND v.meaning IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM vocabularies vv WHERE vv.word_set_id = @ws_senglish_ielts_cambridge_10_9 AND vv.word = v.word COLLATE DATABASE_DEFAULT);

/* ------------------------------- VERIFICATION ------------------------------- */
-- Kiểm tra số liệu sau khi seed:
SELECT vs.slug AS set_slug, COUNT(DISTINCT ws.id) AS unit_count, COUNT(v.id) AS word_count
FROM vocabulary_sets vs
LEFT JOIN word_sets ws ON ws.vocabulary_set_id = vs.id
LEFT JOIN vocabularies v ON v.word_set_id = ws.id
WHERE vs.slug IN ('senglish-oxford-5000', 'senglish-destination-b1', 'senglish-destination-b2', 'senglish-toeic-600-essential-words', 'senglish-ielts-cambridge-11', 'senglish-ielts-cambridge-10')
GROUP BY vs.slug ORDER BY vs.slug;

-- Không được có unit trùng display_order trong cùng 1 bộ:
SELECT vocabulary_set_id, display_order, COUNT(*) c FROM word_sets
GROUP BY vocabulary_set_id, display_order HAVING COUNT(*) > 1;

COMMIT TRAN;
-- ROLLBACK TRAN;  -- nếu cần hoàn tác khi chạy thử (chỉ rollback phần chưa COMMIT)

/* =====================================================================================
   ROLLBACK (hoàn tác toàn bộ dữ liệu đã seed của file này — KHÔNG đụng schema):

   BEGIN TRAN;
     DELETE v FROM vocabularies v
       JOIN word_sets ws ON ws.id = v.word_set_id
       JOIN vocabulary_sets vs ON vs.id = ws.vocabulary_set_id
      WHERE vs.slug IN ('senglish-oxford-5000', 'senglish-destination-b1', 'senglish-destination-b2', 'senglish-toeic-600-essential-words', 'senglish-ielts-cambridge-11', 'senglish-ielts-cambridge-10');
     DELETE ws FROM word_sets ws
       JOIN vocabulary_sets vs ON vs.id = ws.vocabulary_set_id
      WHERE vs.slug IN ('senglish-oxford-5000', 'senglish-destination-b1', 'senglish-destination-b2', 'senglish-toeic-600-essential-words', 'senglish-ielts-cambridge-11', 'senglish-ielts-cambridge-10');
     DELETE vsc FROM vocabulary_set_categories vsc
       JOIN vocabulary_sets vs ON vs.id = vsc.vocabulary_set_id
      WHERE vs.slug IN ('senglish-oxford-5000', 'senglish-destination-b1', 'senglish-destination-b2', 'senglish-toeic-600-essential-words', 'senglish-ielts-cambridge-11', 'senglish-ielts-cambridge-10');
     DELETE FROM vocabulary_sets WHERE slug IN ('senglish-oxford-5000', 'senglish-destination-b1', 'senglish-destination-b2', 'senglish-toeic-600-essential-words', 'senglish-ielts-cambridge-11', 'senglish-ielts-cambridge-10');
     DELETE FROM categories WHERE slug IN ('tu-vung-senglish-oxford-5000', 'tu-vung-senglish-destination-b1', 'tu-vung-senglish-destination-b2', 'tu-vung-senglish-toeic-600-essential-words', 'tu-vung-senglish-ielts-cambridge-11', 'tu-vung-senglish-ielts-cambridge-10');
   COMMIT TRAN;
   ===================================================================================== */