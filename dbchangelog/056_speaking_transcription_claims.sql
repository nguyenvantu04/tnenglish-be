-- 056: Lưu operation STT bền vững, chống gọi provider trùng và chứng thực transcript VOICE.
-- Database SQL Server tnenglish_speaking; không lưu audio gốc, không sửa migration đã hoàn tất.
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
-- Cần bảng phiên để gắn ownership qua session; không tự tạo schema nền.
IF OBJECT_ID(N'dbo.speaking_sessions',N'U') IS NULL THROW 51056,N'Chưa có schema Speaking.',1;
IF OBJECT_ID(N'dbo.speaking_transcriptions',N'U') IS NULL
BEGIN
    -- Hash gồm MIME và audio; token/lease ngăn process cũ commit sau timeout.
    CREATE TABLE dbo.speaking_transcriptions (
        id uniqueidentifier NOT NULL CONSTRAINT PK_speaking_transcriptions PRIMARY KEY,
        session_id uniqueidentifier NOT NULL,
        request_key nvarchar(80) NOT NULL,
        body_hash nvarchar(64) NOT NULL,
        status nvarchar(20) NOT NULL,
        claim_token uniqueidentifier NOT NULL,
        lease_until datetime2 NOT NULL,
        transcript nvarchar(500) NULL,
        consumed_key nvarchar(80) NULL,
        created_at datetime2 NOT NULL,
        CONSTRAINT FK_speaking_transcriptions_session FOREIGN KEY(session_id) REFERENCES dbo.speaking_sessions(id),
        CONSTRAINT CK_speaking_transcriptions_status CHECK(status IN(N'PROCESSING',N'SUCCEEDED',N'FAILED')),
        CONSTRAINT CK_speaking_transcriptions_text CHECK(status<>N'SUCCEEDED' OR (transcript IS NOT NULL AND LEN(transcript)>0))
    );
    -- Một operation key chỉ gắn một payload trong một phiên; replay không gọi STT lần nữa.
    CREATE UNIQUE INDEX UQ_speaking_transcriptions_key ON dbo.speaking_transcriptions(session_id,request_key);
END;
COMMIT TRAN;
GO
-- Xác minh cấu trúc/index/constraint, không in transcript người học.
SELECT name,TYPE_NAME(user_type_id) AS type_name,is_nullable FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.speaking_transcriptions');
SELECT name,is_disabled,is_not_trusted FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.speaking_transcriptions');
SELECT name,is_unique FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.speaking_transcriptions');
GO
-- ROLLBACK: ưu tiên rollback application và giữ bảng additive, không mất provenance/replay.
-- BREAKING nếu DROP: dừng Speaking/worker, backup bảng cùng session IDs, xác nhận không còn STT PROCESSING.
-- Sau phê duyệt mất dữ liệu riêng, có thể DROP TABLE dbo.speaking_transcriptions trong transaction.
-- Xác minh OBJECT_ID và session counts sau rollback; không tự động thực thi DROP ở đây.
