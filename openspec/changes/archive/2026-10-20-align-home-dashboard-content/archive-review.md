# 2026-10-20 归档复核

用户本轮明确要求整理并归档任务进度记录；此前“暂不归档／保留 active”的流程备注作为历史保留，本次授权覆盖该临时安排。

全部实施任务已勾选；归档只整理记录，不代替新的产品验收或认证。

已核对首页、页眉、日历、日志及任务表单主规格。旧 delta 中固定东八区的 upcoming-home 规则已由 backend--task-user「首页公司十大任务按业务时区与截止时间读取」整合并升级为配置业务时区（默认 +08:00）；视觉密度与 24px 顶部规则已整合到 standard--frontend-visual-style。移除的管理端手选配置在主规格中已不存在。不重放旧 delta，防止覆盖后续规则。

使用 `openspec archive align-home-dashboard-content --skip-specs --yes`，因主规格已核对并完成同步，不再次应用历史 delta。已有归档保持原样，不删除证据。
