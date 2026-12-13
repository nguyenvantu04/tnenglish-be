/* 210 - Xác minh CHỈ ĐỌC sau migration199 trên DB hiện hữu.
Không dùng fresh seed-count verifier207 cho DB đã có lịch sử. Không xuất nội dung user/secret.
Rollback: không cần, chỉ SELECT. Không tự refund, grant, retry provider hoặc sửa coverage. */
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
USE [tnenglish_vocabulary];
GO
-- Mốc coverage phải giữ chính xác do199 tạo, không giả lịch sử RAM bằng0.
SELECT complete_from,installed_at FROM dbo.word_lookup_tracking WHERE id=1;
SELECT state,COUNT_BIG(*) AS lookup_operations FROM dbo.word_lookup_usage GROUP BY state;
GO
USE [tnenglish_listening];
GO
-- Consumption không phụ thuộc DELETE attempt; đối chiếu các attempt còn tồn tại.
SELECT source,COUNT_BIG(*) AS scoring_operations FROM shadowing.scoring_usage GROUP BY source;
SELECT COUNT_BIG(*) AS missing_catalog FROM shadowing.shadowing_attempts a
 WHERE NOT EXISTS(SELECT 1 FROM shadowing.scoring_usage u WHERE u.user_id=a.user_id AND u.source='CATALOG' AND u.operation_id=CONVERT(varchar(100),a.id));
SELECT COUNT_BIG(*) AS missing_personal FROM shadowing.personal_media_attempts a WHERE a.mode='SHADOWING'
 AND NOT EXISTS(SELECT 1 FROM shadowing.scoring_usage u WHERE u.user_id=a.user_id AND u.source='PERSONAL' AND u.operation_id=CONVERT(varchar(100),a.id));
GO
USE [tnenglish_auth];
GO
-- Receipt chưa có phải hiển thị0 đúng bảng rỗng, không gọi grant để sinh bằng chứng giả.
SELECT COUNT_BIG(*) AS premium_grant_receipts FROM dbo.premium_grant_receipts;
GO
USE [tnenglish];
GO
-- Hai đơn legacy giữ nguyên; không điền snapshot thương mại hồi tố để vượt guard.
SELECT name,TYPE_NAME(user_type_id) AS type_name,max_length FROM sys.columns
 WHERE object_id=OBJECT_ID(N'dbo.premium_payments') AND name IN(N'catalog_version',N'entitlement_snapshot');
SELECT status,COUNT_BIG(*) AS order_count,
 SUM(CASE WHEN catalog_version IS NULL OR entitlement_snapshot IS NULL THEN 1 ELSE 0 END) AS legacy_orders
 FROM dbo.premium_payments GROUP BY status;
GO
