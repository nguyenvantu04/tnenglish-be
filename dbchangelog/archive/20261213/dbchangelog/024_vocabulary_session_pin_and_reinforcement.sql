-- ====================================================================================================
-- DATABASE CHANGELOG: 024_vocabulary_session_pin_and_reinforcement.sql
-- Mục đích: cột additive cho snapshot lịch SRS đã pin và số lần reinforcement.
--          022 đã khai báo prompt media, premium/published và summary_json cho bảng tạo mới.
--          File này không sửa 022. Nếu bảng đã tạo mà thiếu cột snapshot thì bổ sung an toàn.
--          Không chạy writer. Không copy dữ liệu. Không đụng database api.
-- Ngày: 2026-11-01
-- Chưa thực thi.
-- ====================================================================================================

IF DB_ID(N'tnenglish_vocabulary') IS NULL
BEGIN
    THROW 51041, N'[BLOCKER] Chưa có tnenglish_vocabulary. Chạy 019 và 022 trước. Không thêm cột vào DB api.', 1;
END;
GO

USE tnenglish_vocabulary;
GO

BEGIN TRANSACTION;
BEGIN TRY
    IF OBJECT_ID(N'dbo.vocabulary_practice_sessions', N'U') IS NULL
        THROW 51042, N'[BLOCKER] Chưa có vocabulary_practice_sessions. Chạy 022 trước.', 1;

    IF COL_LENGTH(N'dbo.vocabulary_practice_sessions', N'summary_json') IS NULL
    BEGIN
        -- 022 tạo mới đã có cột này. Bản vá chỉ thêm khi bảng cũ thiếu.
        PRINT N'[THEM COT] vocabulary_practice_sessions.summary_json — tóm tắt đếm, không chứa plaintext từ.';
        ALTER TABLE dbo.vocabulary_practice_sessions ADD summary_json NVARCHAR(MAX) NULL;
    END;

    IF COL_LENGTH(N'dbo.vocabulary_practice_sessions', N'reinforcement_count') IS NULL
    BEGIN
        PRINT N'[THEM COT] reinforcement_count — số lần AGAIN hết hạn mức, cộng dồn, không reset khi refresh.';
        ALTER TABLE dbo.vocabulary_practice_sessions ADD reinforcement_count INT NOT NULL
            CONSTRAINT DF_vps_reinforcement DEFAULT (0);
    END;

    IF OBJECT_ID(N'dbo.vocabulary_session_items', N'U') IS NULL
        THROW 51043, N'[BLOCKER] Chưa có vocabulary_session_items. Chạy 022 trước.', 1;

    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'prompt_example') IS NULL
    BEGIN
        PRINT N'[THEM COT] prompt_example — snapshot ví dụ tại lúc tạo occurrence. Quyền live vẫn là nguồn sự thật.';
        ALTER TABLE dbo.vocabulary_session_items ADD prompt_example NVARCHAR(1000) NULL;
    END;
    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'prompt_image') IS NULL
    BEGIN
        PRINT N'[THEM COT] prompt_image — snapshot ảnh.';
        ALTER TABLE dbo.vocabulary_session_items ADD prompt_image NVARCHAR(500) NULL;
    END;
    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'prompt_audio') IS NULL
    BEGIN
        PRINT N'[THEM COT] prompt_audio — snapshot audio.';
        ALTER TABLE dbo.vocabulary_session_items ADD prompt_audio NVARCHAR(500) NULL;
    END;
    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'premium') IS NULL
    BEGIN
        PRINT N'[THEM COT] premium — cờ snapshot, không dùng để cấp quyền.';
        ALTER TABLE dbo.vocabulary_session_items ADD premium BIT NOT NULL CONSTRAINT DF_vsi_premium_024 DEFAULT (0);
    END;
    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'published') IS NULL
    BEGIN
        PRINT N'[THEM COT] published — cờ snapshot, không dùng để cấp quyền.';
        ALTER TABLE dbo.vocabulary_session_items ADD published BIT NOT NULL CONSTRAINT DF_vsi_published_024 DEFAULT (1);
    END;
    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'pinned_ease_factor') IS NULL
    BEGIN
        PRINT N'[THEM COT] pinned_ease_factor — ease đã pin theo occurrence, preview không dùng progress mới.';
        ALTER TABLE dbo.vocabulary_session_items ADD pinned_ease_factor FLOAT(53) NOT NULL
            CONSTRAINT DF_vsi_pinned_ease DEFAULT (2.5);
    END;
    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'pinned_interval_days') IS NULL
    BEGIN
        PRINT N'[THEM COT] pinned_interval_days — interval đã pin.';
        ALTER TABLE dbo.vocabulary_session_items ADD pinned_interval_days INT NOT NULL
            CONSTRAINT DF_vsi_pinned_interval DEFAULT (0);
    END;
    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'pinned_repetitions') IS NULL
    BEGIN
        PRINT N'[THEM COT] pinned_repetitions — repetitions đã pin.';
        ALTER TABLE dbo.vocabulary_session_items ADD pinned_repetitions INT NOT NULL
            CONSTRAINT DF_vsi_pinned_reps DEFAULT (0);
    END;
    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'pinned_status') IS NULL
    BEGIN
        PRINT N'[THEM COT] pinned_status — status đã pin.';
        ALTER TABLE dbo.vocabulary_session_items ADD pinned_status NVARCHAR(20) NOT NULL
            CONSTRAINT DF_vsi_pinned_status DEFAULT (N'NEW');
    END;
    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'pinned_next_review_at') IS NULL
    BEGIN
        PRINT N'[THEM COT] pinned_next_review_at — next review của progress lúc pin, có thể null với từ mới.';
        ALTER TABLE dbo.vocabulary_session_items ADD pinned_next_review_at DATETIMEOFFSET(6) NULL;
    END;
    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'preview_as_of') IS NULL
    BEGIN
        PRINT N'[THEM COT] preview_as_of — mốc acceptedAt lúc REVEAL. GET sau đó không dịch timestamp.';
        ALTER TABLE dbo.vocabulary_session_items ADD preview_as_of DATETIMEOFFSET(6) NULL;
    END;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

PRINT N'[XAC MINH] Cột pin và reinforcement phải có sau khi chạy:';
SELECT
    COL_LENGTH(N'dbo.vocabulary_practice_sessions', N'reinforcement_count') AS reinforcement_count_len,
    COL_LENGTH(N'dbo.vocabulary_session_items', N'pinned_ease_factor') AS pinned_ease_len,
    COL_LENGTH(N'dbo.vocabulary_session_items', N'preview_as_of') AS preview_as_of_len,
    COL_LENGTH(N'dbo.vocabulary_session_items', N'prompt_example') AS prompt_example_len;
GO

-- ROLLBACK: chỉ bỏ cột additive của 024. Không DROP bảng 022. Không xóa dữ liệu học khác.
-- Chạy thủ công khi cần hoàn tác, sau khi xác nhận không còn writer dùng các cột này.
-- ALTER TABLE dbo.vocabulary_session_items DROP CONSTRAINT DF_vsi_pinned_ease, DF_vsi_pinned_interval, DF_vsi_pinned_reps, DF_vsi_pinned_status;
-- ALTER TABLE dbo.vocabulary_session_items DROP COLUMN pinned_ease_factor, pinned_interval_days, pinned_repetitions, pinned_status, pinned_next_review_at, preview_as_of;
-- ALTER TABLE dbo.vocabulary_practice_sessions DROP CONSTRAINT DF_vps_reinforcement;
-- ALTER TABLE dbo.vocabulary_practice_sessions DROP COLUMN reinforcement_count;
-- Không DROP prompt_example/image/audio/premium/published/summary_json nếu 022 đã tạo chúng cho bản cài mới.
PRINT N'[ROLLBACK] 024 không tự xóa. Dùng các lệnh ALTER DROP COLUMN trong comment khi hoàn tác có kiểm soát.';
GO
