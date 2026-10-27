-- V36 给任务加「对外截止时刻」排序键。
--
-- 依据：对外呈现的截止时刻对全天任务按业务日末尾归整，而列表、首页与个人关联都在
-- SQL 内完成排序与分页。若仍按原始 end_time 排序，混合全天与普通任务时顺序与对外
-- 截止时间不一致，且跨分页后客户端无法纠正。这里把归整结果物化成一列，只用于排序
-- 与首页「未过期」过滤，不替代 end_time 作为业务输入。
--
-- 回填必须写成 UTC：end_time 列存的是 UTC 瞬时，业务日末却是业务时区的墙钟。
-- 先加 8 小时取业务日（UTC 的 09:00 对应业务 17:00），算出该业务日的日末后
-- 再减回 8 小时。漏掉最后一步会让存量全天任务的排序键比服务层
-- BusinessTime.effectiveEnd() 晚 8 小时：它会排到次日凌晨的普通任务之后，
-- 次日凌晨仍被首页「未过期」选中，重新编辑后排序又突然变化。
--
-- 回填按默认业务时区 +08:00 计算。BUSINESS_ZONE 改为其它固定偏移的部署，需要在
-- 迁移后按同一口径重算一次：迁移脚本读不到运行时配置。
ALTER TABLE task
    ADD COLUMN effective_end_time DATETIME(3) NOT NULL DEFAULT '1970-01-01 00:00:00.000'
        COMMENT '对外截止时刻（UTC）：全天任务为结束业务日末，否则等于 end_time'
        AFTER end_time;

UPDATE task SET effective_end_time = end_time WHERE all_day = 0;

UPDATE task
SET effective_end_time =
        DATE_SUB(DATE_ADD(DATE(DATE_ADD(end_time, INTERVAL 8 HOUR)), INTERVAL 1 DAY),
                 INTERVAL 8 HOUR) - INTERVAL 1000 MICROSECOND
WHERE all_day = 1;
