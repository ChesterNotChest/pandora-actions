# Plan Review

## Review Record

- Change: add-customer-authorization-expiry
- Reviewer: 独立全新上下文评审者（Plan Review），未参与本计划作者工作；按当前工作区实际内容独立复审，未以作者说明替代阅读。
- Access: read-only; this file is the only write.
- Reviewed plan: proposal.md, specs/backend--customer-user/spec.md, specs/frontend--field-customer-detail/spec.md, design.md, test-plan.md。
- Read-only context（只核对定位可行性，不判断实现完成度）：
  - `pandora_server/src/com/pandora/server/schema/CustomerUser.java`（`uk_customer_user_pair` 唯一键、`disable/regrant/isActive`）
  - `pandora_server/src/com/pandora/server/services/CustomerUserService.java`（`set`：`requireManagement` → `customers.lockById`（PESSIMISTIC_WRITE）→ 锁后 `findByCustomerIdAndUserIdAndUserIdForUpdate` 当前读 → grant/regrant，本轮逐行复核）
  - `pandora_server/src/com/pandora/server/requests/CustomerDtos.java`（`CustomerUserView` 于 224-227 行已含 `createdAt`，本轮实测确认）
  - `pandora_server/src/com/pandora/server/services/EmployeeContractCleanupService.java`（定时 + 游标分批 + 每批独立事务惯例）
  - `pandora_actions/lib/core/ui/paper_date_time_field.dart`（73 行 `firstDate` 参数、262-263 行 `_canSelectDate` 按日粒度禁用早于下界的日期，本轮实测确认）
  - `pandora_actions/lib/field/features/customer/widgets/customer_user_access_section.dart`（`_AccessDialog`、新增走 `showPeoplePicker` 单选、已分配条目点按即编辑）
  - `pandora_actions/lib/field/features/customer/customer_models.dart`（79 行 `CustomerUser` typedef 现无 createdAt/revokeAt，扩展列入 design D1）
  - 既有测试锚点：`CustomerUserMysqlTest.java`、`CustomerUserConcurrencyMysqlTest.java`、`customer_user_access_test.dart` 均存在；grep 确认计划中的新测试方法名与 `revokeAt/revoke_at/ExpiryCleanup` 均未在任何源码或测试中出现，全部为新计划测试；Flyway 最新迁移为 V61，`V62__customer_user_revoke_at.sql` 编号正确。
  - 主规格：`openspec/specs/backend--customer-user/spec.md`、`openspec/specs/frontend--field-customer-detail/spec.md`。
- Scope limit: planning only。实现、任务完成度、测试执行与归档就绪度不在本次范围；不评审相邻 change。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.

## Findings

### 第一轮（REQUEST_CHANGES：2 Blocking + 4 Non-blocking）发现与处置

- B1（后端 `重复分配只能编辑` 的 THEN 与断言同锁后串行实现矛盾）：原文宣称并发下"仅一行成功、失败方可重试"，与 `CustomerUserService.set` 客户行锁 + 锁后当前读的串行化机制矛盾（后到者必然按 regrant 编辑成功）。处置：已修复。spec THEN（specs/backend--customer-user/spec.md:22）现明确"两个请求在客户行锁上串行执行且均成功：后到者按编辑复用同一关系行"，唯一键仅作绕过服务路径的兜底、不作并发断言；test-plan.md:28 Assertion scope 同步改为"两个请求均成功且后到者按编辑复用同一行"，与锁序实现一致，与既有 `CustomerUserConcurrencyMysqlTest` 双连接串行惯例吻合。
- B2（到期销毁场景 Assertion scope 弱于 THEN 且缺口未声明）：原文缺失"本人不再可见该客户"与重授"按新开关与收回时间生效"两点。处置：已修复。test-plan.md:20 Assertion scope 现包含"该用户按客户可见范围查询不再返回该客户"与"创始人重授仍复用原行并按新四项开关与新收回时间生效"，Coverage note（test-plan.md:21）显式声明两处扩展断言随新测试一并实现，与 THEN 全量等宽。
- N1（design 误称 CustomerUserView 需新增 createdAt；前端 CustomerUser 模型扩展未列入）：处置：已修复。design.md D1 现写明"`CustomerUserView` 已含 `createdAt`（CustomerDtos.java:224-227），无需改动"，实测该文件 224-227 行确含 `createdAt`；同句明确前端 `customer_models.dart` 的 `CustomerUser` 模型需同步扩展 `createdAt` 与 `revokeAt`，与实测（typedef 现无两字段）一致。残留：design.md:39 Risks 末条仍写"`CustomerUserView` 新增字段"，措辞沿旧（该视图本 change 实际新增的是 `revokeAt`，"旧客户端忽略新字段不受影响"对 `revokeAt` 成立，对作为下界依据的 `createdAt` 不成立），不影响任何决策与测试映射，见第二轮 N-残留 1。
- N2（design D4 冗余 firstSelectable 参数提议）：处置：已修复。design.md D4 现写明"已支持 `firstDate` 下界并禁用早于下界的日期（paper_date_time_field.dart:73、262-263），本 change 不新增参数"，实测两个行号定位准确；D4 补充的两件事（不可选提示文案、弹窗内静态校验）是真实缺口。
- N3（"已分配只能编辑"子句无 scenario 覆盖）：处置：已修复。specs/frontend--field-customer-detail/spec.md:19-22 新增场景 `已分配用户只能编辑`，test-plan.md:49-53 一一映射（`customer_user_access_test.dart::已分配条目无新增入口且回显编辑`）；后端 `重复分配只能编辑` 场景同时保留并覆盖 spec 末句。
- N4（后端 Scenario 3 缺 Coverage note）：处置：已修复。test-plan.md:29 已补 Coverage note（两个定位均为计划中的新测试方法，尚未创建），与其余映射行格式一致。

### 第二轮复审（本轮）

#### Blocking

None.

#### Non-blocking

- N-残留 1（design.md:39 Risks 末条措辞）："`CustomerUserView` 新增字段"沿第一轮前的旧表述；准确说法是视图本 change 新增 `revokeAt` 字段、`createdAt` 本已存在（D1 已改正，Risks 未同步）。纯措辞问题，不改变任何设计决策、场景或测试映射，不阻塞进入 tasks，可在实现时顺手修正。

#### 肯定正确的部分

- 场景到 test-plan 映射完整等宽：后端 3 个场景、前端 3 个场景均有一一对应的映射条目，无遗漏、无多映射；每个映射行均给出具体测试文件与测试名。
- 全部 Test/check 均为 `[ ]`，Coverage note 全部声明"尚未创建"，grep 实测计划测试名与 `revokeAt/ExpiryCleanup` 在源码与测试中均不存在，未宣称任何测试已存在或已通过。
- Assertion scope 与 THEN 等宽且不强于将断言范围：后端 S1（拒绝且行不变 / 保存返回过去值 / 清空为空 / 仅一行）、S2（物理删除 + 审计 + 名单与按客户查询不含 + 本人不可见 + 豁免行保留 + 重授按新开关与收回时间生效）、S3（两请求均成功 + 后到者编辑复用 + 仅一行 + 唯一键仅兜底）、前端三场景（禁用态 + 提示 + 过去时刻可确认；拦截无请求 + 回显 + 清空闭环；无新增入口 + 回显四项开关与收回时间 + 复用原关系）逐点核对均覆盖 THEN 全部可观察结果，Coverage note 无未声明缺口。
- 引用锚点真实可行：`CustomerUserService.set` 锁序（requireManagement → customers.lockById PESSIMISTIC_WRITE → findByCustomerIdAndUserIdForUpdate）、`CustomerUserView` 已含 createdAt、`PaperDateTimeField` 的 firstDate/_canSelectDate、`_AccessDialog` 与 `showPeoplePicker`、清理服务惯例、Flyway V61 → V62 编号，全部实测属实。
- 语义在 proposal / spec / design / test-plan 间一致：下界为该行 created_at（等于可、早于拒）、允许早于当前时刻（保存即视为到期、统一由清理任务删除）、null 表清空、已逻辑撤销行豁免自动销毁、审计逐行记录、前端静态校验失败不发请求。
- Proposal 的 Capabilities（`backend--customer-user`、`frontend--field-customer-detail`）与 delta 文件路径一一对应，均为 Modified Capabilities 且 delta 文件存在。
- 格式合规：requirement 文本远小于 500 字符（后端约 275、前端约 193）；每个 requirement 至少一个 scenario；scenario 均为四个 `#`、requirement 为三个 `#`，与主规格一致。
- design 决策与规格一致：D1 字段/迁移、D2 校验语义（既有非法请求路径拒绝、保存不联动删除）、D3 条件删除原子复查且不持客户行锁、D4 复用 firstDate 仅补提示与静态校验、D5 等导出后再接 UI，均与 spec 场景无冲突。

## Verdict

VERDICT: APPROVE

第一轮 2 项 Blocking（B1 并发语义与锁序矛盾、B2 Assertion scope 缺口）与 4 项 Non-blocking（N1-N4）全部核对已正确修复；anvil 检查项（映射完整、全 `[ ]` 新计划测试、Assertion scope 与 Coverage note 合计等宽覆盖 THEN、不宣称测试已存在、格式合规、Capabilities 与 delta 路径一致、design 与规格一致）全部通过，可进入 tasks 阶段。残留仅 1 条非阻塞措辞问题（design.md:39 Risks 中"`CustomerUserView` 新增字段"未与 D1 的更正同步），建议实现时顺手修正，不构成阻塞。
