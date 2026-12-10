# Plan Review

## 当前修订状态

2026-12-10 按用户确认，将服务端从完整响应后置哈希改为先检查事务性修订依赖、无变化提前返回 304；同步更新 proposal、服务端 requirement/scenario、design、test-plan 与 tasks。以下 APPROVE 是对原计划的历史审查结论，已因本次语义修订失效；修订后的计划待独立复审，尚未开展实现。

## Review Record

- Change: optimize-app-polling-conditional-get
- Reviewer: Codex 父代理；未编写本计划，按用户“DSH 做、父代理审”独立检查 DSH 交付。
- Access: read-only；本文件为唯一写入。
- Reviewed plan: proposal.md、specs/standard--conditional-read/spec.md、specs/frontend--field-calendar/spec.md、design.md、test-plan.md；对照 BackendApi、FieldCalendarRepository、CalendarApiRepository、CalendarController、LoadCoordinator、月视图定时器及所列现有测试。
- Invalidation scope: requirement、scenario、设计决策、测试定位、Assertion scope 或 Coverage note 的语义变化均使结论失效；核对原断言后的勾选变化或外部运行记录不使结论失效。
- Scope limit: 仅审查计划、实现可行性和场景映射，不评判实现、测试执行或归档就绪。

## Findings

### Blocking

无。

### 修订核对

- 只对实际 APP 轮询发送条件头；普通进入、返回与主动刷新保持完整 GET，并播种同一查询缓存。
- 服务端在完整授权响应后计算 ETag；相同表示返回无正文 304，不新增数据库派生字段。
- 缓存自身复核会话/请求代次；当前代次缺缓存才重试，旧代次响应丢弃且不重试。
- 多页逐页处理 200/304；全 304 返回 LoadNoChange，保留原范围对象，不发布新任务范围或刷新指示；主动完整读取不被在途轮询吞掉。
- 错误通过既有 CalendarFailure/会话语义收束；后台承载与令牌所有权留给 Android change。
- 每个新增场景有未勾选映射；既有映射已对照源断言，未声称新增测试已执行。
- 补充对接复核已完成：D7 明确 FieldApi 新端口由 BackendApiFieldApi 同源透传，日历/通知仓储不下转型、不建第二份 HTTP；生产实现、九个测试替身与真实桥接调用的适配已纳入设计、test-plan 和 tasks。

## Verdict

VERDICT: APPROVE
