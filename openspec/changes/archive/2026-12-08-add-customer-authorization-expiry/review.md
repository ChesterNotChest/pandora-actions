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

## ?????????????

本轮结论：**Request changes，请继续在 `add-customer-authorization-expiry` 上完成剩余工作。**

本次一并同步用户新确认的收回规则和已完成的前端接入。人工收回与定时收回统一结束授权关系：人工立即物理删除；定时到期即时失权，由后台物理删除；名单只展示当前有效关系。此前要求的保留撤销行、三态维护名单及独立重授，由本次修订正式替换，请以同分支 `openspec/changes/add-customer-authorization-expiry/` 的最新规格和 design D-C1～D-C5 为准。这些决定与本轮审查同时交付。

已接好的部分：客户授权表单已复用 `showPaperDateTimePicker`，日期和时分在同一弹窗确认；原有日期框及两个时分下拉已删除。共用组件增加可选 `minimumDateTime`，非法日期置灰禁点，非法时分置灰且不能滚动选择；创建时刻向上取整分钟，取消保持原值，只改小时保留原日期。请直接沿用这次代码，不重复实现选择器。tasks 3.1、3.2 已完成；其余任务按实际完成情况继续勾选。

前一轮新增 POST／生成客户端接线、单次 now、批量姓名投影及 V63 版本避让的修正已经进入当前分支；请保留成果。本轮剩余意见如下：

### [P1] 人工收回仍保留关系，需要落实统一物理删除

当前 `CustomerUserService.remove` 仍在 `relation.isActiveAt(now)` 为 false 时直接返回，否则调用 `relation.disable(now)`；`CustomerUser`、仓储谓词和 V63 SQL 仍保留 `disabled_at`。因此人工收回后关系仍在，已到期待清理行也无法通过人工收回删除。

按 `specs/backend--customer-user/spec.md` 的「显式授权与四项查看范围／人工收回立即删除」及「自动到期清理的窄删除」、`specs/standard--backend-data-model-common/spec.md`、design D-C1～D-C3 和 tasks 1.1、1.3、1.4 实施：DELETE 按客户＋人员组合删除现存关系，包含已到期待清理行；缺失幂等成功，重复删除不新增成功审计，审计失败与删除同事务回滚。移除 disabled_at、disable/regrant 旧状态能力及审计快照残留。后台仍按关系 id 与到期条件窄删除，不能误删再次新建的关系，也不能删除客户、会员、任务关联或通知。不增加旧库兼容、历史表或备份。

### [P1] 创建和编辑仍允许旧状态语义，需保证到期旧行不阻挡再次授权

当前 `CustomerUserService.create` 遇到任意现存行都返回冲突；`update` 锁到行后直接修改，没有先拒绝已到期关系。到期但未清理时，新建仍失败，旧编辑清空期限却能恢复已收回授权。

按 `specs/backend--customer-user/spec.md` 的「创建、编辑与收回分离」三个 Scenario，design D-C2、D-C3 和 tasks 1.3、1.4 实施：有效同组合 POST 返回409；已到期旧行在锁后同事务删除再新建，生成新 id、createdAt 和 grantedBy，失败整单回滚。PUT 仅编辑有效现存行，缺失／已到期返回404，不能插入或恢复。保持创建省略／NULL为长期有效、编辑省略保持／显式NULL清空／非空设置的请求体语义。人工收回、后台清理、迟到编辑及再次创建之间按规格处理竞争。

### [P2] 有效读取及生成契约仍暴露旧状态能力，需一起清理

当前 `CustomerController` 仍提供 `/regrant` 和 `includeInactive`；实体、DTO、OpenAPI、Dart模型及仓储仍包含 disabledAt、派生 active 或人工撤销判断。

按 `specs/backend--customer-user/spec.md` 的「共用有效授权谓词」及其三个 Scenario，design D-C1、D-C2、D-C5 和 tasks 1.2、2.1 实施：统一以关系存在且 `revoke_at IS NULL OR now < revoke_at` 判断有效。客户目录／搜索／详情、任务客户候选／绑定／创建、会员读取和授权名单都应用同一规则，count、分页和姓名批量投影共用入口一次 now，查询不写库。仅创始人可维护并查看按客户限定的授权名单，普通员工和管理员不得借名单接口列举他人授权。移除重授端点、includeInactive、disabledAt 和 active 等旧字段；从真实后端重新导出 OpenAPI 并生成客户端，保留 CustomerUserWritePatch 三态，不添加 raw HTTP 旁路。

### [P2] 授权名单和错误交互仍是三态／重授，需要接完有效名单流程

当前 `customer_user_access_section.dart` 仍请求 `includeInactive: true`，渲染人工撤销／到期待清理分组并支持 `_AccessMode.regrant`；400、404、409均保留原编辑表单。

按 `specs/frontend--field-customer-detail/spec.md` 的「授权维护显示收回时刻并只展示有效关系」全部 Scenario、design D-C4 和 tasks 2.2、2.3 实施：只保留有效名单与新增／编辑／收回，按钮文案统一“收回”；人工收回后刷新消失，到期刷新也消失，再次授权调用创建。404关闭失效编辑、刷新并提示“授权已收回，请重新添加”；409刷新并提示“已有授权，请编辑现有记录”；400保留草稿展示错误。本人失权继续走 handleFailure 清草稿和关闭可操作内容。直接保留本轮接好的紧凑时间字段、清空图标和共用选择器。

### [P2] 测试仍把旧合同作为成功，需要替换断言并完成场景映射

当前 widget 测试仍断言“三态分组显示状态与时间”“撤销行走独立重授”，后端也保留人工撤销行／重授相关用例。这些断言应随本次合同替换。

按 tasks 4.1～4.3 和最新版 test-plan.md 逐 Scenario 落实实际业务测试：人工删除及重复删除、审计回滚、到期即时失权与后台删除、到期未清理同组合再次新建、迟到PUT返回404、并发不误删新关系、有效名单与受控姓名投影、全部资源读取入口的一致性、三态请求体、404／409／400交互。保留本轮新增的共用选择器与原日期保留测试，并补齐仍缺的跨小时／跨日分钟下界和新名单行为。删除本轮已明确、不再需要决策的 QUESTIONS 条目并同步原有计数，保留其余问题的原格式。更新任务勾选、test-plan 的实际测试定位和 review.md，完成实际测试后再申请复审；不增加针对规格本身的检查器。

本轮实际验证：主工作区运行 `flutter test --no-pub --concurrency=1 test/core/ui/paper_date_time_field_test.dart test/field/customers/customer_user_access_test.dart`，22项通过。该次运行包含仍待替换的旧状态测试；已完成的选择器交互测试与剩余收回流程工作如上分别列明。后端未在本轮重跑，待上述实现修正后按现有计划执行。


## 实现方完成说明（2026-12-06，针对本轮五条意见）

以下为被审查方逐项回应，请审查方复核后更新结论。

### 逐项落实情况

1. **人工收回物理删除**：`CustomerUserService.remove` 改为按客户＋人员组合调用 `CustomerUserRepository.deleteByCustomerIdAndUserId` 物理删除现存关系（含已到期待清理行），缺失幂等成功，成功审计与删除同事务（审计失败回滚删除），重复删除不再新增成功审计。`CustomerUser` 实体移除 `disabledAt`/`disable`/`regrant`，`isActiveAt(now)` 改为纯 `revoke_at` 判断；V63 SQL 改为 `ADD revoke_at`＋`ADD idx_customer_user_revoke`＋`DROP idx_customer_user_user_status`＋`DROP COLUMN disabled_at`（idx_customer_user_user 复用 V58）。审计快照移除 disabled 事实。

2. **创建与编辑**：`create` 遇有效同组合返回 409；遇已到期旧行在锁后同事务删除再新建（新 id/createdAt/grantedBy），失败整单回滚。`update` 锁行后用 `isActiveAt(now)` 复核，缺失或已到期返回 404，不插入恢复。请求体三态语义保留（创建省略/NULL 长期有效；编辑缺键保持、显式 NULL 清空、非空 UTC 设置）。

3. **读取与契约**：移除 `/regrant` 端点与 `includeInactive` 分页参数；`CustomerController` 仅保留 GET/POST `/api/customers/{id}/users` 与 PUT/DELETE `/api/customers/{id}/users/{userId}`；仓储全部有效谓词统一为 `revoke_at IS NULL OR now < revoke_at`（CustomerUserRepository 与 CustomerRepository 各 6 处），count/分页/姓名批量投影共用入口一次 now，查询无写入。已从新 V63 库重导出 OpenAPI 两快照并再生成 Dart 客户端（`CustomerUserWritePatch` 保留三态），`disabledAt`/`active` 仅剩 EmployeeContract 合法字段。

4. **前端有效名单流程**：`customer_user_access_section.dart` 只加载与展示有效关系，按钮统一"收回"；人工收回后行消失，再次添加走创建 POST。404 弹窗提示"授权已收回，请重新添加"后刷新，409 提示"已有授权，请编辑现有记录"后刷新，400 保留草稿展示"收回时间无效"。本人失权走 `handleFailure` 清草稿。沿用已接好的 `showPaperDateTimePicker`（`minimumDateTime`、分钟取整），未重复实现选择器。

5. **测试与工件**：后端 CustomerUserMysqlTest(7)、RevokeAtMysqlTest(8)、ExpiryCleanup(2)、Concurrency(3)、RevokeAtConcurrency(3)、QueryCount(2)、AccessHttp(2)、RevokeAtHttp(2)、InvalidIdHttp(1)、WriteSerialization(4) 共 34 例全绿；CustomerTask/Membership/Foundation/Permission 等回归 81 例全绿（含 `TEST_DB_NAME=pandora_test_migration` 迁移库验证）。前端 `customer_api_repository_test`、`customer_user_access_test`（含新增"本人失权"用例）、`customer_api_contract_test`、`customer_visual_preview_test` 全部改写并通过，`dart analyze` 无 error/warning（仅剩共用选择器文件既有 info）。tasks.md 已按实际完成勾选 1.1～1.4、2.1～2.3、4.1～4.2、4.3（3.3 渲染截图确认仍待批准）；test-plan.md 已逐 Scenario 修正映射到实际测试方法名并勾选（任务候选场景修正为 `CustomerTaskMysqlTest` 三个用例）；`openspec validate --strict` 通过；QUESTIONS.md 无本变更遗留条目（计数全为 0）。

### 待审查方确认的差异点

- test-plan「受控名单姓名与访问边界」Assertion scope 中"停用姓名保留"在统一物理删除合同下已无停用语义（名单仅含有效行，姓名仍批量投影、缺失为空）；该 scope 文字未改动，请审查方裁定是否随规格修订。
- tasks 3.3（渲染截图批准）未完成，不阻塞代码复审但阻塞最终合入，请确认后续流程。

## Verdict（复审申请）

以上五条意见已全部按最新规格、design D-C1～D-C5 与 tasks 落实并附实际测试证据，请复审。

## 第二轮合并阻塞处理（2026-12-07）

### [P1] 旧已收回授权升级后复活

- `V64__customer_user_revoke_at.sql`（由 V63 改名）在删除 `disabled_at` 之前先执行 `DELETE FROM customer_user WHERE disabled_at IS NOT NULL`：旧已收回关系被物理删除，升级后仍失权；旧有效关系保留为 `revoke_at` 为 NULL 的长期有效。
- 新增 `CustomerUserRevokeAtMigrationMysqlTest`：在真实 MySQL 上从 V62 旧结构（含 `disabled_at`、无 `revoke_at`）写入一条有效授权和一条已收回授权，执行到最新迁移后断言——已收回行物理消失、有效行保留且 `revoke_at` 为 NULL、`disabled_at` 列已删除、`idx_customer_user_revoke` 就位、`idx_customer_user_user_status` 已移除。已实际通过。
- 同时更新 `CustomerLiaisonHttpTest` 的旧 `disabled_at` 断言为物理删除语义。

### [P1] 与 dev（PR #125/#126）的迁移与 DTO 冲突

- 已合并 `origin/dev`（`736b89a8`）：`CustomerDtos.java` 冲突保留双方——dev 的 `LiaisonItem` 对接记录 DTO 与本 PR 的 `CustomerUserWrite` 三态请求体；客户授权迁移改为当前可用下一版本 `V64__customer_user_revoke_at.sql`，dev 的 `V63__customer_liaison.sql` 保留。
- 合并后生成客户端与两份 `openapi.json` 自动合并成功，`/api/customers/{id}/users`（POST/PUT/DELETE）、`/api/customers/{id}/liaisons` 同时存在；`dart analyze` 无 error/warning。
- 按 CI 流程（`prepare_database`：baseline→preflight→migrate）在隔离 `pandora_test` 从 dev V63 实测升级到 V64 成功。
- 对接记录到期联验：`CustomerLiaisonHttpTest::revokedGrantIsRejectedImmediately` 改为真实 `revoke_at` 语义——到期前可读（200），把收回时刻设为创建时刻后立即 403（无需等待清理，关系行仍在），响应不泄漏正文；5 例全绿。
- 客户/会员/权限回归（CustomerUser 12 类、CustomerLiaison 2 类、CustomerTest、CustomerTask、CustomerMembership、Membership、RolePermission 等）已重跑，结果见本次验证。

### 本轮验证结果

- `CustomerUserRevokeAtMigrationMysqlTest`：1 例通过（V62→V64 真实升级）。
- `CustomerLiaisonHttpTest`：5 例通过（含到期即时拒绝联验）；`CustomerLiaisonMysqlTest`：4 例通过。
- CustomerUser 12 类与客户/会员/权限回归结果见 PR 评论。

## tasks 3.3 渲染验收（2026-12-07）

- 可复现截图测试：`pandora_actions/test/field/customers/customer_user_access_preview_test.dart`（明暗两主题各一个 testWidgets，2 例通过）。
- 输出目录：`.cache/ui-audit/add-customer-authorization-expiry/`（按 `.gitignore` 不入库），共 6 张：
  - `01-access-create-form-light/dark.png`：新增授权紧凑表单——标题、人员与创建时刻、四项权限开关、收回时刻只读框（长期有效）、清空/日历图标、取消/保存。
  - `02-access-edit-form-light/dark.png`：编辑授权——标题"编辑授权"、开关按现有权限回显（联系方式与会员权益为开）、收回时刻 `2027.01.15 18:30` 完整显示、清空图标位于字段标题右侧。
  - `03-access-date-time-picker-light/dark.png`：共用日历时分弹窗——顶部选中 `1月15日周五 18:30`、日历定位 `2027年1月` 并选中 15 日、小时/分钟滚轮选中 18:30、取消/确定；更早日期按 `minimumDateTime` 灰显禁用。
- 明暗两主题下弹窗、文字、开关、滚轮与按钮对比度正常，无白色残留、文字不可见或布局截断。
- 结论：渲染符合任务描述，等待审查方查看截图后批准 tasks 3.3。

VERDICT: REVISE

## 最终对接审查与归档（2026-12-08）

- 审查者：Codex 主代理；实现基线 `9e87536a`，对照 dev `736b89a8`。本节是当前结论，前述 REVISE 及待确认项保留为历史记录。
- PR #124 已按仓库 PR 模板重写标题和正文，描述当前前后端完整实现；移除已经撤回的重授、失效名单、保留撤销行及“仅后端”说明。
- 对接核对：V63 客户对接记录迁移保留，授权迁移为 V64；请求 DTO、两份 OpenAPI 与生成客户端同时保留对接记录和授权创建、编辑、收回入口。PUT 缺键／NULL／非空三态沿生成客户端传递。客户对接读取复用到期授权判断，不等待清理。
- 沿用用户此前确认的紧凑授权表单和共用日历时分交互，复跑新增、编辑、明暗主题渲染并逐张查看：已有日期与时分完整显示、清空动作在字段标题旁、下界在选择器内禁用；本轮没有追加产品界面设计。任务 3.3 完成。
- “停用姓名保留”指账号已停用但仍存在有效客户授权时保留真实姓名，不是保留已收回的授权。已在映射中写清此区别，保留批量姓名与访问边界断言。
- 实际验证：`paper_date_time_field_test`、`customer_api_repository_test`、`customer_api_contract_test`、`customer_user_access_test`、`customer_user_access_preview_test`、`customer_visual_preview_test` 共 43 项通过。截图位于忽略目录 `.cache/pr124-review/pandora_actions/.cache/ui-audit/add-customer-authorization-expiry/`，不提交 PNG。
- 后端源码编译完成；本轮 Maven 复跑因本机 MySQL 未运行而在应用启动时报连接拒绝，数据库用例未完成。此前独立复审已批准 `53adb574`，记录了旧收回关系清除、V63/V64 对接及提交方 132 项后端回归；最新 `9e87536a` 仅新增渲染测试和审查记录，无产品代码变化。本轮不为重复验证启动额外 SQL 或 Jenkins。
- 未发现剩余产品对接问题。按用户本轮授权同步三项主规格及对应 test-plan、归档现有 change 后合入 dev。

VERDICT: APPROVE
