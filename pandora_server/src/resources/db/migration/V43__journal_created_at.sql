-- V43 日志增加创建时刻，编辑窗口改为「新建后 24 小时内」。
--
-- 背景：原先日志可编辑性只看业务日期是否为当天，补写成功后立即只读。
-- 新规则只做时间戳减法：24 小时 < 当前时刻 - 创建时刻 时不可编辑。
--
-- 历史行没有创建时刻，按业务日 00:00（部署业务时区，默认 +08:00）反推：
-- 业务日 D 的 00:00（+08:00）等于 UTC 前一日 16:00，即 UTC 瞬时比朴素业务日零点早 8 小时。
-- 历史日志的写入发生在该业务日或之后，用业务日零点反推只会让它们比真实创建时刻更早，
-- 即历史日志在升级后一律不可编辑。若部署改用其他偏移，回填需按同一偏移推导。
--
-- 回填完成后保留 `DEFAULT CURRENT_TIMESTAMP(3)`：服务端写入路径由实体显式赋值，
-- 默认值只兜底不经过实体的直接 SQL 写入（迁移脚本、数据修复与测试夹具），
-- 避免这些写入因缺少 NOT NULL 列而失败。

ALTER TABLE journal
    ADD COLUMN created_at DATETIME(3) NULL COMMENT 'UTC 创建时刻：服务端时钟写入，此后不再改变';

UPDATE journal
SET created_at = TIMESTAMP(business_date) - INTERVAL 8 HOUR;

ALTER TABLE journal
    MODIFY COLUMN created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
        COMMENT 'UTC 创建时刻：服务端时钟写入，此后不再改变';
