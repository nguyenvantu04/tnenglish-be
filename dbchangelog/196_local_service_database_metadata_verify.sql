/* 196 - Metadata verifier CHỈ dùng trong transaction195 trên MyPC_Tu.
Biến thể mới của191, không sửa file đã phát hành. So cột/default/index/PK/UQ/FK/CHECK
của63bảng nghiệp vụ bằng allowlist195. Archive nguồn083/115 giữ nguyên ngoài target.
Chỉ cho2trigger Writing đã biết, so definition chuẩn hóa schema và trạng thái bật.
Không UPDATE/DELETE dữ liệu nghiệp vụ, chỉ temp tables. Lỗi rollback transaction195.
Rollback riêng không cần, không coi rỗng/UNKNOWN hoặc counts là toàn bộ integrity.
*/
IF @@TRANCOUNT=0 OR OBJECT_ID(N'tempdb..#local_migration_tables') IS NULL THROW 51195,N'Verifier196 phải chạy trong transaction195.',1;
GO
CREATE TABLE #db6_metadata(side char(1) NOT NULL,kind varchar(20) NOT NULL,table_name sysname NOT NULL,object_name sysname NOT NULL,definition nvarchar(max) NOT NULL);
DECLARE @source sysname,@target sysname,@schema sysname,@db sysname,@side char(1),@actualSchema sysname,@sql nvarchar(max),@normal nvarchar(max);
DECLARE modules CURSOR LOCAL FAST_FORWARD FOR
 SELECT * FROM (VALUES(N'tnenglish_dictation',N'tnenglish_listening',N'dictation'),(N'tnenglish_shadowing',N'tnenglish_listening',N'shadowing'),(N'tnenglish_reading',N'tnenglish_literacy',N'reading'),(N'tnenglish_writing',N'tnenglish_literacy',N'writing')) m(source_db,target_db,module_schema);
OPEN modules;FETCH NEXT FROM modules INTO @source,@target,@schema;
WHILE @@FETCH_STATUS=0
BEGIN
 TRUNCATE TABLE #db6_metadata;
 SET @side='S';
 WHILE @side IN('S','T')
 BEGIN
  SET @db=CASE WHEN @side='S' THEN @source ELSE @target END;
  SET @actualSchema=CASE WHEN @side='S' THEN N'dbo' ELSE @schema END;
  -- Object không thuộc snapshot hỗ trợ phải được inventory/migration riêng, không bỏ qua im lặng.
  SET @sql=N'USE '+QUOTENAME(@db)+N';
  -- Literacy được đọc cả khi đối chiếu Reading, nên nhận diện trigger theo DB/parent, không theo lượt module.
  IF EXISTS(SELECT 1 FROM sys.triggers WHERE is_ms_shipped=0 AND NOT(
    DB_NAME() IN(N''tnenglish_writing'',N''tnenglish_literacy'') AND is_disabled=0
    AND ((name=N''writing_submission_immutable'' AND parent_id=OBJECT_ID(CASE WHEN DB_NAME()=N''tnenglish_writing'' THEN N''dbo.writing_submissions'' ELSE N''writing.writing_submissions'' END))
      OR (name=N''writing_version_immutable'' AND parent_id=OBJECT_ID(CASE WHEN DB_NAME()=N''tnenglish_writing'' THEN N''dbo.writing_lesson_versions'' ELSE N''writing.writing_lesson_versions'' END)))))
   OR EXISTS(SELECT 1 FROM sys.types WHERE is_user_defined=1)
   OR EXISTS(SELECT 1 FROM sys.security_policies)
   OR EXISTS(SELECT 1 FROM sys.fulltext_indexes)
   OR EXISTS(SELECT 1 FROM sys.tables WHERE is_ms_shipped=0 AND (is_memory_optimized=1 OR temporal_type<>0 OR is_filetable=1))
   OR EXISTS(SELECT 1 FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND (c.is_computed=1 OR c.system_type_id=189 OR c.encryption_type IS NOT NULL OR c.is_filestream=1 OR c.is_sparse=1 OR c.is_column_set=1 OR c.is_hidden=1 OR c.generated_always_type<>0))
   OR EXISTS(SELECT 1 FROM sys.indexes i JOIN sys.tables t ON t.object_id=i.object_id WHERE t.is_ms_shipped=0 AND (i.type NOT IN(0,1,2) OR i.is_disabled=1 OR i.is_hypothetical=1))
   OR EXISTS(SELECT 1 FROM sys.partitions p JOIN sys.tables t ON t.object_id=p.object_id WHERE t.is_ms_shipped=0 AND (p.partition_number<>1 OR p.data_compression<>0))
   THROW 51195,N''Có object/kiểu lưu trữ không được migration182 hỗ trợ.'',1;
  IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)
   OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
   THROW 51195,N''Nguồn/đích có constraint disabled hoặc chưa trusted.'',1;
  -- Metadata cột và identity, không so last_value vì target chưa copy.
  INSERT #db6_metadata
  SELECT @side,''COLUMN'',t.name,c.name,
   CONCAT(c.column_id,''|'',ty.name,''|'',c.max_length,''|'',c.precision,''|'',c.scale,''|'',c.is_nullable,''|'',c.is_identity,''|'',COALESCE(c.collation_name,N''''),''|'',c.is_ansi_padded,''|'',c.is_rowguidcol,''|'',CONVERT(nvarchar(50),ic.seed_value),''|'',CONVERT(nvarchar(50),ic.increment_value),''|'',COALESCE(ic.is_not_for_replication,0))
  FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id JOIN sys.columns c ON c.object_id=t.object_id JOIN sys.types ty ON ty.user_type_id=c.user_type_id
   LEFT JOIN sys.identity_columns ic ON ic.object_id=c.object_id AND ic.column_id=c.column_id
  WHERE s.name=@schema AND t.name IN(SELECT table_name FROM #local_migration_tables WHERE module_schema=@module) AND t.is_ms_shipped=0 AND t.name<>N''bootstrap_installation'';
  -- Tên default hệ thống có thể thay khi tạo lại, so theo cột và definition.
  INSERT #db6_metadata SELECT @side,''DEFAULT'',t.name,c.name,d.definition
  FROM sys.default_constraints d JOIN sys.tables t ON t.object_id=d.parent_object_id JOIN sys.schemas s ON s.schema_id=t.schema_id JOIN sys.columns c ON c.object_id=t.object_id AND c.column_id=d.parent_column_id WHERE s.name=@schema AND t.name IN(SELECT table_name FROM #local_migration_tables WHERE module_schema=@module) AND t.name<>N''bootstrap_installation'';
  INSERT #db6_metadata SELECT @side,''CHECK'',t.name,CASE WHEN c.is_system_named=1 THEN N''<system>'' ELSE c.name END,CONCAT(c.parent_column_id,''|'',c.is_not_for_replication,''|'',c.definition)
  FROM sys.check_constraints c JOIN sys.tables t ON t.object_id=c.parent_object_id JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=@schema AND t.name IN(SELECT table_name FROM #local_migration_tables WHERE module_schema=@module) AND t.name<>N''bootstrap_installation'';
  -- PK/UQ/index: so khóa theo thứ tự, include và filter, không phụ thuộc object_id.
  INSERT #db6_metadata SELECT @side,''INDEX'',t.name,CASE WHEN i.is_primary_key=1 THEN N''<primary>'' WHEN k.is_system_named=1 THEN N''<system-unique>'' ELSE i.name END,
  CONCAT(i.type,''|'',i.is_unique,''|'',i.is_primary_key,''|'',i.is_unique_constraint,''|'',i.has_filter,''|'',COALESCE(i.filter_definition,N''''),''|'',i.fill_factor,''|'',i.is_padded,''|'',i.ignore_dup_key,''|'',i.allow_row_locks,''|'',i.allow_page_locks,''|'',
   (SELECT STRING_AGG(CONVERT(nvarchar(max),CONCAT(x.index_column_id,'':'',c.name,'':'',x.key_ordinal,'':'',x.is_descending_key,'':'',x.is_included_column)),N'';'') WITHIN GROUP(ORDER BY x.index_column_id) FROM sys.index_columns x JOIN sys.columns c ON c.object_id=x.object_id AND c.column_id=x.column_id WHERE x.object_id=t.object_id AND x.index_id=i.index_id))
  FROM sys.indexes i JOIN sys.tables t ON t.object_id=i.object_id JOIN sys.schemas s ON s.schema_id=t.schema_id LEFT JOIN sys.key_constraints k ON k.parent_object_id=t.object_id AND k.unique_index_id=i.index_id WHERE s.name=@schema AND t.name IN(SELECT table_name FROM #local_migration_tables WHERE module_schema=@module) AND t.name<>N''bootstrap_installation'' AND i.index_id>0;
  -- FK: giữ tên/khóa/rule DELETE UPDATE, chỉ chuẩn hóa dbo thành module ở phía nguồn.
  INSERT #db6_metadata SELECT @side,''FK'',t.name,CASE WHEN f.is_system_named=1 THEN N''<system>'' ELSE f.name END,
   CONCAT(CASE WHEN rs.name=@schema THEN N''<module>'' ELSE rs.name END,''.'',rt.name,''|'',f.delete_referential_action,''|'',f.update_referential_action,''|'',f.is_not_for_replication,''|'',
    (SELECT STRING_AGG(CONVERT(nvarchar(max),CONCAT(fc.constraint_column_id,'':'',pc.name,'':'',rc.name)),N'';'') WITHIN GROUP(ORDER BY fc.constraint_column_id) FROM sys.foreign_key_columns fc JOIN sys.columns pc ON pc.object_id=fc.parent_object_id AND pc.column_id=fc.parent_column_id JOIN sys.columns rc ON rc.object_id=fc.referenced_object_id AND rc.column_id=fc.referenced_column_id WHERE fc.constraint_object_id=f.object_id))
  FROM sys.foreign_keys f JOIN sys.tables t ON t.object_id=f.parent_object_id JOIN sys.schemas s ON s.schema_id=t.schema_id JOIN sys.tables rt ON rt.object_id=f.referenced_object_id JOIN sys.schemas rs ON rs.schema_id=rt.schema_id WHERE s.name=@schema AND t.name IN(SELECT table_name FROM #local_migration_tables WHERE module_schema=@module) AND t.name<>N''bootstrap_installation'';';
  SET @sql+=N'
  -- So trigger body, parent/state và event semantics, chỉ chuẩn hóa layout SMO và schema.
  INSERT #db6_metadata SELECT @side,''TRIGGER'',t.name,tr.name,
   CONCAT(tr.is_disabled,''|'',tr.is_instead_of_trigger,''|'',
   REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(SUBSTRING(sm.definition,CHARINDEX(N''CREATE'',sm.definition),LEN(sm.definition)),CHAR(13),N''''),CHAR(10),N''''),CHAR(9),N''''),N'' '',N''''),N''['',N''''),N'']'',N''''),N''dbo.'',N''<module>.''),N''writing.'',N''<module>.''),N''CREATEORALTER'',N''CREATE''))
  FROM sys.triggers tr JOIN sys.tables t ON t.object_id=tr.parent_id JOIN sys.schemas s ON s.schema_id=t.schema_id JOIN sys.sql_modules sm ON sm.object_id=tr.object_id
  WHERE s.name=@schema AND t.name IN(SELECT table_name FROM #local_migration_tables WHERE module_schema=@module) AND tr.is_ms_shipped=0;';
  EXEC sys.sp_executesql @sql,N'@side char(1),@schema sysname,@module sysname',@side=@side,@schema=@actualSchema,@module=@schema;
  SET @side=CASE WHEN @side='S' THEN 'T' ELSE 'X' END;
 END;
 -- Chuẩn hóa qualifier trong CHECK/default/filter nếu có, không thay giá trị dữ liệu.
 UPDATE #db6_metadata SET definition=REPLACE(REPLACE(definition,N'[dbo].',N'[<module>].'),QUOTENAME(@schema)+N'.',N'[<module>].');
 IF EXISTS(SELECT kind,table_name,object_name,definition FROM #db6_metadata WHERE side='S' EXCEPT SELECT kind,table_name,object_name,definition FROM #db6_metadata WHERE side='T')
  OR EXISTS(SELECT kind,table_name,object_name,definition FROM #db6_metadata WHERE side='T' EXCEPT SELECT kind,table_name,object_name,definition FROM #db6_metadata WHERE side='S')
  THROW 51195,N'Metadata schema nguồn/đích khác baseline, dừng để viết migration riêng.',1;
 SELECT @source AS source_database,@target AS target_database,@schema AS target_schema,COUNT(*)/2 AS compared_metadata_rows FROM #db6_metadata;
 FETCH NEXT FROM modules INTO @source,@target,@schema;
END;
CLOSE modules;DEALLOCATE modules;
DROP TABLE #db6_metadata;
GO
