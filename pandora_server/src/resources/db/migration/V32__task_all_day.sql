-- V32 给任务加全天标记：只多存一个布尔，不改既有时刻列。
--
-- 依据：本轮需求「创建任务可设为全天任务；前端不展示时分，时间戳照常传，
-- 后端照常存，只是额外存全天的布尔字段」。因此：
--   * 已有的 start_time / end_time 不改类型、不改精度、不回填；
--   * all_day 非空、默认 0，存量任务一律视为非全天；
--   * 全天任务的时刻不做写时归整，读取时再按业务日覆盖整天。
ALTER TABLE task
    ADD COLUMN all_day TINYINT(1) NOT NULL DEFAULT 0
        COMMENT '全天任务：读取时按业务日覆盖整天，存储时刻保持提交值'
        AFTER status;
