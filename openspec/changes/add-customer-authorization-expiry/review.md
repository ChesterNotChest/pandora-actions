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

## 实现走审（2026-12-05）

- 审查提交：`da8fc561b2ed20aebfce805adb21b7ead0bf0fc4`，PR #124。
- 依据：本 change 的全部规格增量、design.md D-C1～D-C10、tasks.md 和 test-plan.md。PR 描述中的“只含后端”没有完成计划要求的契约与 APP 交付。
- 实现结论：**Request changes，暂不合入 dev。**

### [P1] APP 新增授权仍调用旧 PUT，现有入口已与后端断开

后端 `CustomerController.java:109` 已新增创建 POST，并把 PUT 改成只更新现存行；`CustomerUserService.java:175` 对缺失关系返回 404。APP 的 `customer_user_access_section.dart` 新增和编辑仍共同进入 `_AccessDialog._save`，`customer_api_repository.dart:266` 的 `setCustomerUser` 只调用生成 PUT，生成契约也没有同步创建、重授和新字段。因此从人员目录添加尚无关系的员工会返回 404；撤销后再次选择该员工仍走 PUT，不能恢复授权。

修正依据：`backend--customer-user/spec.md` →「创建、更新与重授分离」、design D-C5，以及 tasks 3.3、3.4、5.1。导出真实 OpenAPI、再生成客户端，新增走生成 POST，已有行编辑走生成 PUT，恢复走独立 regrant；补 `CustomerUserWritePatch` 与真实请求体三态测试，不增加 raw HTTP 旁路，不恢复旧 upsert。使用 MockClient 分别断言三个动作实际调用的方法、路径及缺键／显式 null／非空 UTC 请求体。

### [P2] 授权维护界面缺少收回时间和三态管理

`customer_models.dart` 的 `CustomerUser` 仍只有 userId、name 和四项开关；`listCustomerUsers` 没有 includeInactive 参数。`customer_user_access_section.dart` 表单只有四个开关，未显示创建时刻、收回时刻和撤销状态，也没有时间 picker、清空长期有效、三态分组或对应错误提示。创始人无法在产品入口设置、延期、清空授权期限，也无法找到隐藏的撤销／到期待清理记录进行维护。

修正依据：`frontend--field-customer-detail/spec.md` →「授权维护显示收回时间与状态分组」全部五个 Scenario、design D-C4/D-C5、tasks 5.1～5.2。补齐模型和 includeInactive 维护名单；展示状态和时间，picker 按 createdAt 的精确值向上取整到分钟，允许同日合法过去时刻并提示立即收回；清空显示长期有效且不恢复人工撤销。按既定场景补 widget 测试及 400/404/409 的交互断言，不另拟一份前端规格。

### [P2] 对已到期待清理的关系人工撤销仍会改写撤销事实

`CustomerUserService.java:276` 的 remove 只用 `relation.isActive()`，该方法仅检查 disabledAt 为空，不检查 revokeAt。关系已到期但尚未清理时，DELETE 仍会写 disabledAt 和成功撤销审计；该行从“自动到期待清理”变成“人工撤销”。

修正依据：design D-C5 的 DELETE 合同及 D-C6 明确要求已撤销、已到期或缺失均幂等无操作。锁后取一次毫秒 now，用 `isActiveAt(now)` 决定是否撤销，并复用同一 now 写首次 disabledAt。补“已到期且 disabledAt 为空时重复 DELETE”的断言：关系保留、disabledAt 不变、不新增成功撤销审计，随后仍可由自动清理删除。清理用例中的“已人工撤销且到期”夹具应先撤销再安排到期，确保真正覆盖该状态。

### [P2] 同一次任务客户集合读取使用多个 now，边界时会返回 500

`CustomerTaskOperations.java:198`、`:201`、`:207` 分别为 total、客户分页、授权投影调用 now()。授权在分页之后、投影之前到期时，客户已进入 rows，但不再进入 grants，随后 `requireGrant` 在 `:340` 抛 IllegalStateException，整个请求成为服务器错误。候选接口也在 count/page 分别采时，可能得到非零 total 和空页。

修正依据：design D-C2、tasks 2.1～2.3 要求同一次查询使用同一 Clock 毫秒时刻。每个集合读取入口先取一个 now，并传给 count、分页和批量投影；写命令的锁后权限复核仍按操作时刻执行。补可推进 Clock 的到期边界场景，断言集合、total 和投影一致，单次请求不因内部采时差异报 500。

### [P2] 三态维护名单重新引入逐人姓名查询

`CustomerUserService.java:79–86` 的 includeInactive 分支先分页取关系，再对每行调用 name(relation)；后者单独执行 `findRowByCustomerIdAndUserId`。一页 N 人变成 count、分页加 N 次姓名查询。既有 `CustomerUserQueryCountTest` 只测 includeInactive=false，未覆盖新增分支。

修正依据：`backend--customer-user/spec.md` →「显式授权与四项查看范围」要求响应批量投影 app_user.real_name，停用用户也保留姓名。为三态名单使用带姓名的批量分页投影，维持相同排序和 total；扩展查询次数测试覆盖 includeInactive=true、停用用户和缺失引用。编辑已撤销／已到期行后的返回也应使用任意状态姓名投影，当前 update 仍查有效行而丢失其姓名。

### [P1] 同步 dev 后须消除 V62 迁移版本冲突

本轮 PR #120 已合入 dev，带入 `V62__single_admin_account.sql`；本分支仍使用 `V62__customer_user_revoke_at.sql`。两个迁移合入同一应用后，Flyway 会因重复版本拒绝启动。

修正依据：design D-C8 和 tasks 1.1 已要求迁移序号取当前 head 的下一个可用值。同步最新 dev，为本变更采用未占用的下一版本，保留单管理员迁移；用合并后的实际迁移集合验证启动，不删除另一能力的 SQL、不屏蔽 Flyway 校验。

### 本轮验证

- 后端打包成功；按仓库既有离线准备流程，在独立 MySQL 8.4 测试库完成全部迁移。
- `CustomerUserWriteSerializationTest`、`CustomerUserRevokeAtMysqlTest`、`CustomerUserRevokeAtHttpTest`、`CustomerUserExpiryCleanupMysqlTest`、`CustomerUserRevokeAtConcurrencyMysqlTest`、`CustomerUserQueryCountTest`、`CustomerTaskMysqlTest`、`TaskCreateCustomerTransactionMysqlTest`：39 项通过，0 失败、0 错误、0 跳过。
- APP `customer_user_access_test.dart`、`customer_api_repository_test.dart`：现有 11 项通过。新计划的到期 picker、三态维护与新接口请求体用例尚未实现，需随上述修正补齐。
- 本轮仅追加本文件的实现审查记录；上方 VERDICT 保持为原计划审查结论。
