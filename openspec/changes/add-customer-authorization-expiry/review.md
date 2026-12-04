# Plan Review

## Review Record

- Change: add-customer-authorization-expiry
- Reviewer: Codex 父代理，独立审查 DSH 计划。
- Access: read-only；仅写本 review.md。
- Reviewed plan: proposal.md、全部规格增量、design.md、test-plan.md；对照现有客户授权、客户范围、会员/任务客户读取及清理事务模式。
- Invalidation scope: 规格、设计、测试映射的语义变化需重审。
- Scope limit: 计划审查；用户已确认空值表示长期有效。

## Findings

### 核对结果

- 用户确认收回时间为空表示长期有效。创建省略或 NULL 保存 NULL；编辑省略保持，显式 NULL 清空；不改写人工撤销事实。proposal、全部规格、设计与测试映射已统一。
- 后端复用 CustomerDtos.UpdateRequest 的 JsonSetter/presence 模式，Dart 复用 customer_update_patch.dart 的生成类型窄子类；真实 JSON、toJson 与 MockClient 请求体覆盖省略、清空、设置三态，继续调用生成端点。
- 收回时间不得早于创建时间，可以早于编辑时刻；picker 按精确 createdAt 禁用非法区间，支持清空。到期即通过共用有效谓词失权，查询无写入副作用。
- 同一客户和用户唯一。创建、编辑和显式重授分离；编辑缺失返回 404，不插入；重授到期现存行须同时给未来时间或显式 NULL，省略不恢复到期授权。
- 自动清理仅物理删除到期 customer_user 行，包含已人工撤销的到期行；逐行独立事务、锁后复核、keyset 推进及失败隔离已明确，延期与删除竞争不会重建或误删。
- 创始人维护名单区分有效、人工撤销与到期待清理；普通读取不扩权。客户、任务候选/绑定/创建及当前会员读取共用有效授权谓词。
- test-plan 覆盖空值、边界、并发、清理与实际序列化；不引入备份、旧库兼容或其它实体清理。

无阻断项。可依据本计划生成 tasks；本结论为计划审查通过。

## Verdict

VERDICT: APPROVE
