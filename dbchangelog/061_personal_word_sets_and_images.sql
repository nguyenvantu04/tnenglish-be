-- 061: Ảnh minh họa và bộ từ cá nhân có link chia sẻ (bổ sung, không đổi lịch SRS).
-- Chạy trên database Vocabulary trước khi khởi động phiên bản ứng dụng mới.
-- Các tùy chọn SQL Server bắt buộc để tạo filtered index an toàn từ sqlcmd/IDE.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
-- Từ chối chạy nhầm DB hoặc thiếu schema nền; không tự tạo bảng cũ.
IF DB_NAME() <> N'tnenglish_vocabulary' OR OBJECT_ID(N'dbo.user_saved_words', N'U') IS NULL
    THROW 51610, N'Chạy trên tnenglish_vocabulary sau migration032.', 1;
BEGIN TRY
    BEGIN TRAN;
    -- Ảnh thuộc từ đã lưu, không sửa bảng từ điển hoặc tiến độ của thư viện.
    IF COL_LENGTH(N'dbo.user_saved_words', N'image_url') IS NULL
        ALTER TABLE dbo.user_saved_words ADD image_url NVARCHAR(500) NULL;
    -- Khóa ghép cho phép membership ràng buộc cùng chủ sở hữu ở cấp CSDL.
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.user_saved_words') AND name = N'UK_usw_owner_id')
        CREATE UNIQUE INDEX UK_usw_owner_id ON dbo.user_saved_words(user_id, id);
    -- Bộ riêng: share_token NULL mặc định; request_id chống tạo trùng khi gửi lại yêu cầu.
    IF OBJECT_ID(N'dbo.user_word_sets', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.user_word_sets (
            id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_user_word_sets PRIMARY KEY,
            user_id NVARCHAR(36) NOT NULL,
            request_id UNIQUEIDENTIFIER NOT NULL,
            name NVARCHAR(100) NOT NULL,
            description NVARCHAR(500) NULL,
            share_token NVARCHAR(64) NULL,
            created_at DATETIMEOFFSET(6) NOT NULL,
            updated_at DATETIMEOFFSET(6) NOT NULL,
            CONSTRAINT UK_uws_owner_id UNIQUE(user_id, id),
            CONSTRAINT UK_uws_owner_request UNIQUE(user_id, request_id)
        );
        -- Link không chứa ID tài khoản; token ngẫu nhiên và có thể thu hồi/đổi.
        CREATE UNIQUE INDEX UK_uws_share_token ON dbo.user_word_sets(share_token) WHERE share_token IS NOT NULL;
        CREATE INDEX IX_uws_owner_updated ON dbo.user_word_sets(user_id, updated_at DESC);
    END;
    -- Một từ có thể thuộc nhiều bộ nhưng chỉ có một bản ghi tiến độ của người học.
    IF OBJECT_ID(N'dbo.user_word_set_members', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.user_word_set_members (
            set_id BIGINT NOT NULL,
            word_id BIGINT NOT NULL,
            user_id NVARCHAR(36) NOT NULL,
            CONSTRAINT PK_user_word_set_members PRIMARY KEY(set_id, word_id),
            CONSTRAINT FK_uwsm_set FOREIGN KEY(user_id, set_id)
                REFERENCES dbo.user_word_sets(user_id, id) ON DELETE CASCADE,
            CONSTRAINT FK_uwsm_word FOREIGN KEY(user_id, word_id)
                REFERENCES dbo.user_saved_words(user_id, id) ON DELETE CASCADE
        );
        CREATE INDEX IX_uwsm_word ON dbo.user_word_set_members(user_id, word_id);
    END;
    COMMIT TRAN;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    THROW;
END CATCH;
-- Xác minh cột ảnh và hai bảng mới; không xuất token chia sẻ hoặc nội dung riêng.
SELECT name, max_length, is_nullable FROM sys.columns
WHERE object_id = OBJECT_ID(N'dbo.user_saved_words') AND name = N'image_url';
SELECT name FROM sys.tables WHERE name IN (N'user_word_sets', N'user_word_set_members');
SELECT name, is_disabled, is_not_trusted FROM sys.foreign_keys
WHERE parent_object_id = OBJECT_ID(N'dbo.user_word_set_members');
-- ROLLBACK (có mất dữ liệu mới): dừng phiên bản mới và sao lưu toàn bộ 3 bảng trước.
-- Không chạy tự động. Các từ/tiến độ cũ không bị xóa, nhưng ảnh và cách nhóm sẽ mất.
-- BEGIN TRAN;
-- IF OBJECT_ID(N'dbo.user_word_set_members', N'U') IS NOT NULL DROP TABLE dbo.user_word_set_members;
-- IF OBJECT_ID(N'dbo.user_word_sets', N'U') IS NOT NULL DROP TABLE dbo.user_word_sets;
-- IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.user_saved_words') AND name=N'UK_usw_owner_id')
--     DROP INDEX UK_usw_owner_id ON dbo.user_saved_words;
-- IF COL_LENGTH(N'dbo.user_saved_words', N'image_url') IS NOT NULL ALTER TABLE dbo.user_saved_words DROP COLUMN image_url;
-- COMMIT TRAN;
-- SELECT COL_LENGTH(N'dbo.user_saved_words', N'image_url') AS should_be_null;
