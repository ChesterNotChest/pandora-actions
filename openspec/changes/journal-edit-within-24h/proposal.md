# Proposal

## Why

日志的可编辑性目前完全由业务日期决定：只有今天可新建或更新，D-1/D-2 只在缺失时补写一次，补写成功后永久只读。用户在前一天深夜写完日志、或补写完成后发现错别字，只能再写一条重复日志，日志与业务日期的对应关系反而被破坏。日志已有服务端时钟与创建时刻这一事实来源，可编辑性可以用「新建后 24 小时」一条时间戳规则表达。

## What Changes

- BREAKING：移除「补写成功后永久只读」「D-1/D-2 已有日志只读」与「仅当天可编辑」，已有日志改按 `当前瞬时 - created_at < 24 小时` 判定正文、引用与普通标签的可编辑性。
- 新增 `journal.created_at`（UTC，服务端时钟写入，此后不变）；历史行按业务日零点反推，早于当前业务日的行落在窗口外，当前业务日的行回填为当日零点、升级后仍可编辑。
- 创建窗口不变：今天可新建；D-1/D-2 仅在该日缺失时补写一次；D-3 及更早、未来日期仍拒绝。
- 补写创建仍受 `(creator_id, business_date)` 唯一约束与事务内跨日复核保护；更新在事务内复核 24 小时窗口，跨过业务日界本身不再回滚。
- 日志视图新增 `createdAt` 字段，OpenAPI 契约与 Flutter 生成客户端同步。
- 客户端：补写确认与成功文案改为「保存后 24 小时内仍可编辑」，成功后按创建时刻判定编辑入口；今天编辑器跨日仍拒绝保存并提示载入今天；编辑器提供今天/昨天/前天切换。
- 客户端在服务端未回传创建时刻时回退到「今天可编辑」的兼容判断（历史日期因此只读）。

## Capabilities

### New Capabilities

- 无新增能力；本次只改写既有两个能力的既有要求。

### Modified Capabilities

- `backend--journal`：日志身份增加创建时刻；业务异常映射中的 `STATE_CONFLICT` 触发条件改为窗口外改写；补写窗口与仅当天编辑改为创建窗口 + 建后 24 小时编辑窗口；并发/跨日复核、附属写入与标签资格、初始标签合同随之改写。
- `frontend--field-journal`：保存入口启用条件、评论入口文案、标签入口、按月历史入口、保存/报告状态文案统一改为按创建时刻判定；补写确认与成功后的只读要求被取代；跨日规则保留今天页拒绝；新增编辑器三日切换。

## Impact

- 数据库：`journals.created_at`（Flyway `V39__journal_created_at.sql`），历史行回填，列保留 `DEFAULT CURRENT_TIMESTAMP(3)` 兜底直接 SQL 写入。
- 服务端：`Journal`、`JournalView`、`JournalRepository`、`JournalAccess`、`JournalWriter`、`BusinessDate`、`TargetAccess`、`TagProjection`。
- 契约：`pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 与 `openapi.swagger*.dart`。
- 客户端：`JournalEntry`、`journal_api_repository.dart`、`journal_editor_controller.dart`、`field_journal_page.dart`、`journal_calendar_page.dart`。
- 测试：`JournalRecentEditTest`、`JournalWritePolicyMysqlTest`、`JournalCrossDayPolicyTest`、`AnnotationMysqlTest`、`AuditTrailMysqlTest`、`JournalMysqlTest`、`JournalWriteConcurrencyMysqlTest`、`JournalInitialTagMysqlTest`，以及 `pandora_actions/test/field/journal` 下的补写、跨日与标签用例。
