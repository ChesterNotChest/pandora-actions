-- V44：系统日志从“结构化详情列表”改为“操作前/操作后 JSON 快照”。
--
-- 每条记录显式保存 before_json 与 after_json：
--   * before_json 为操作前状态；创建操作保存空对象 {}；
--   * after_json 为操作后状态；为空表示触发式操作（没有可观察的新业务状态）。
--
-- 历史记录的 details 是 [{key,value}] 数组，这里按原顺序折成 JSON 对象写入
-- after_json，避免已发生的操作审计在升级后凭空丢失；before_json 统一补空对象。
-- 随后删除 details / details_truncated 两列。
ALTER TABLE business_audit_log
    ADD COLUMN before_json TEXT NULL AFTER error_reason,
    ADD COLUMN after_json TEXT NULL AFTER before_json,
    ADD COLUMN before_truncated BOOLEAN NOT NULL DEFAULT FALSE AFTER after_json,
    ADD COLUMN after_truncated BOOLEAN NOT NULL DEFAULT FALSE AFTER before_truncated;

UPDATE business_audit_log
   SET before_json = '{}'
 WHERE before_json IS NULL;

UPDATE business_audit_log
   SET after_json = (
       SELECT JSON_OBJECTAGG(legacy_entry.field_key, legacy_entry.field_value)
         FROM JSON_TABLE(details, '$[*]' COLUMNS (
                  field_key VARCHAR(64) PATH '$.key',
                  field_value JSON PATH '$.value'
              )) AS legacy_entry
        WHERE legacy_entry.field_key IS NOT NULL
   )
 WHERE details IS NOT NULL
   AND JSON_VALID(details)
   AND JSON_TYPE(details) = 'ARRAY';

-- 保留记录级和条目级截断事实，不能把历史不完整数据标为完整。
UPDATE business_audit_log
   SET after_truncated = COALESCE(details_truncated, FALSE) OR EXISTS (
       SELECT 1 FROM JSON_TABLE(
           CASE WHEN JSON_VALID(details) THEN details ELSE '[]' END,
           '$[*]' COLUMNS (
               was_truncated BOOLEAN PATH '$.truncated'
                   DEFAULT 'false' ON EMPTY DEFAULT 'false' ON ERROR
           )) AS legacy_flags
       WHERE legacy_flags.was_truncated = TRUE
   );

ALTER TABLE business_audit_log
    MODIFY COLUMN before_json TEXT NOT NULL;

ALTER TABLE business_audit_log
    DROP COLUMN details,
    DROP COLUMN details_truncated;

ALTER TABLE business_audit_log
    ADD CONSTRAINT ck_business_audit_before_json CHECK (JSON_VALID(before_json)),
    ADD CONSTRAINT ck_business_audit_after_json
        CHECK (after_json IS NULL OR JSON_VALID(after_json));
