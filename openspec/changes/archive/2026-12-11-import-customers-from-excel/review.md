# Plan Review

## Review Record

- Change: import-customers-from-excel
- Reviewer: 独立 Anvil 复审子代理，复核 A 验收前的本地阶段和与上次获批计划的衔接。
- Access: 只读计划，唯一写入为本文件。
- Reviewed plan: proposal.md、specs/**/spec.md、design.md、test-plan.md。另读 tasks.md 以核对阶段边界。
- Review basis: 六份 delta 的 34 个场景保持不变。新测试定位保留原六列映射断言，并覆盖创始人入口、只读草稿、无预览或提交请求，以及退出或权限变化丢弃结果。A 单独验收，正式导入和列表集成随后进行，共享规格在 A 同步后处理。
- Validation: `openspec validate import-customers-from-excel --type change --strict --no-interactive` 通过。
- Invalidation scope: requirement、scenario、设计决策、场景映射、测试定位、Assertion scope 或 Coverage note 的语义变动须复审。断言未变时重算复选框或外部运行与日志变化不影响本结论。
- Scope limit: 仅审核计划。实现、任务完成、测试执行及归档就绪性均不在本次范围。

## Findings

### Blocking

None.

### Non-blocking

None.

## Verdict

VERDICT: APPROVE

## 实现走审：PR #130（2026-12-10）

- 审查对象：`e7468655a3759e3a109529d7f29ee597ca207c08`，基线 `dev` 的 `1dc8a7b3`。
- 审查依据：本 change 的六份正式 delta、design、tasks、test-plan，以及服务分层和提交规范；上文 APPROVE 是计划审查结论。本节为实现走审，结论为 **REQUEST_CHANGES**。
- 已检查解析、文件内选新、草稿交互、API 适配、后端预览/提交/事务/审计、V66、客户投影、生成契约及新增测试。按现有正式计划修正，不另提规格，不扩展会员状态展示、订单、导入任务或兼容功能。

### 1. [P1] 排除最新行后会回退导入较早行

`pandora_actions/lib/field/features/customer/customer_import_page.dart:194-198` 先从 `_rows` 过滤 `_excluded`，再调用 `selectCustomerImportRows`。同名 A（较新）和 B（较旧）原本只选 A；点击 A 的 X 后，B 变成剩余组的胜出行并进入下一次预览/提交，而不是继续跳过。现有 `默认included与X排除` 用例只有一行。

依据：`specs/frontend--field-customer-list/spec.md`「同名判新与行级冲突」及「默认 included 与 X 排除」明确禁止排除后回退较早行；`test-plan.md` 同场景亦有该断言。修正文件内选新与排除的先后关系：排除胜出行不能提升较早快照；同键冲突仍允许通过排除其中一行解除。补同名新旧两行排除/恢复及同键冲突排除的业务用例，核对实际发送行。

### 2. [P2] 编辑一个单元格会丢失既有客户类型和备注回填

`customer_import_page.dart:105-108,295-309` 的编辑操作调用 `_invalidate()`，清空 `_preview`；但 `:464-470,528` 又只从 `_preview.existing` 取得未主动编辑的类型和备注。预览命中企业客户及原备注后，修改到期日、金额或其他格，未编辑的类型就显示成普通、备注显示为空，匹配底色也消失。后端省略字段保留原值的实现不解决这处草稿显示偏差。

依据：`specs/frontend--field-customer-list/spec.md`「紧凑草稿与客户匹配状态／单元格编辑与默认值」及 design D5 要求既有类型/备注回填、点击单元格只改该格。保留按客户名称匹配得到的展示资料，同时使旧的可提交预览失效；客户名称或目标变化时再清退相应资料。补“预览企业客户后只改金额/日期，其他回填保持且需重新预览”的用例。

### 3. [P2] 预览既有判新键和提交跳过原因没有展示

`customer_import_page.dart:464-470` 只使用 existing 的类型/备注，表格展示的是导入行日期/时间，没有展示库内 `existing.membershipExpiresOn/sourceOrderAt`。`:145-157` 成功后只拼 created/updated/skipped 数量，随后清空草稿，返回的 `skippedRows` 完全未读取，OLDER/UNCHANGED 对应的行和原因没有显示。

依据：`specs/frontend--field-customer-list/spec.md`「预览提交与创建/更新/跳过恢复」及「创建、更新、跳过摘要」，design D7 和相应 Assertion scope。展示预览的既有判新键，并保留成功摘要中的逐行跳过原因，复用当前响应，不新增接口或批次存储；测试同时包含新建、更新、较旧跳过及同内容跳过，断言用户实际看到的信息。

### 4. [P2] 预览失效返回了未约定的错误码

`pandora_server/src/com/pandora/server/services/CustomerModule/CustomerImportService.java:100-103,206-210` 把预览目标 ID/updatedAt 变化和内容冲突统一交给 `rowFailure`，409 固定返回 `STATE_CONFLICT`。

依据：`specs/backend--customer-import/spec.md`「导入全有或全无／任一失败整单回滚」要求 `VALIDATION_FAILED` 或 `IMPORT_PREVIEW_STALE`。按正式契约区分字段/内容错误与预览失效，后者返回 `IMPORT_PREVIEW_STALE`，保留原 Excel 行号定位、整单回滚和失败审计；补 HTTP 层错误码及字段路径断言，不只断言 409。

### 5. [P2] 新控制器直接进入 Module 包，绕过既定服务门面布局

`CustomerImportController.java:5,17-21` 直接依赖 `services.CustomerModule.CustomerImportService`，事务入口也放在 `CustomerModule/CustomerImportService.java`。新增的 `backend--customer-import` 能力没有遵循服务根部暴露 Service 门面的约定。

依据：`openspec/specs/standard--backend-server-foundation/spec.md`「服务层分为门面与模块／门面是 controller 的唯一入口」及 `standard--code-style` 的领域目录对应。采用最小调整即可：把现有 `CustomerImportService` 作为 `services/` 根部的门面保留现有事务和实现，调整 package/import；逻辑不复杂时不必再拆实现文件，不新增导入仓储或汇总 Module。

### 6. [P2] 交付混入生成缓存及导入范围外的内容

本 PR 新跟踪了 `pandora_actions/.cache/ui-audit/` 下 21 张 PNG，其中 19 张来自既有客户页面；这些是渲染输出，不是本次业务测试输入。还混入了 `fix-home-empty-hint-and-frontend-ci` 计划、`accounts.md` 和两份根目录 PDF。

按本计划范围与用户的产物要求，将生成截图从版本控制移除，并补足嵌套缓存目录忽略规则，避免改成未跟踪残留；无关计划和文档另行保留交付，不丢弃贡献。Excel 模板属于本功能来源资料，不与生成 PNG 一并清理。两个实现提交的信息还需按 `standard--code-style` 的 `- NEW/AMEND/FIX 中文短句` 规范整理，保留原作者及提交时间。

### 计划内验证与归档条件

- 本轮实际执行 `flutter test --no-pub test/field/customers/customer_import_test.dart`：10 项通过，工作区未产生额外修改。
- 当前 tasks 为 9/18 完成。后端实际新增 4 项 MySQL 测试和 2 项 HTTP 测试；同名排除不回退、预览失效错误码、预览只读、多种失败整单回滚、审计安全摘要及草稿交互的计划断言尚需逐项落实。沿用现有 scenario 映射补业务输入，不新增 SPEC 检查器。
- 完成 tasks 4.1 的真实 MySQL 完整服务端回归，收集整轮结果后集中修复；已有的通过结果保留。按当前 V65/V66 阶段验证迁移和契约，确认 test-plan 的 locator 与实际断言对应后再勾选，不能只凭用例总数补勾。
- 修正后复审；本轮不执行主规格同步、归档或合入。

实现结论：REQUEST_CHANGES。

## 实现复核与接管收尾（2026-12-11）

- 对象：`053af68e`，随后同步 `origin/dev`；协同 DSH 独立复核六项原走审问题，父代理逐项检查当前源代码，六项均已修复。
- 原问题 1–6：选新先于排除；匹配资料与可提交预览分离；库内判新键及逐行跳过原因已展示；失效错误码为 `IMPORT_PREVIEW_STALE`；服务根门面已落地；PNG、账号/PDF/无关计划已移出差异，嵌套缓存已忽略，提交信息已整理。
- 接管补齐计划 3.6 的真实 HTTP 适配测试时发现：Web 审计适配器把成功 `CUSTOMER_IMPORT + CUSTOMER + targetId=null` 错判为损坏响应。提交 `27e78b7a` 仅放行正式契约允许的组合，并补 `admin_audit_controller_test.dart::批量导入动作筛选与空目标展示`。DSH 再次只读复核该修复。
- 父代理实际运行：导入文件 14 项通过；审计目标文件 11 项通过；客户与审计目录合计 127 项通过；修复两文件 Dart analyze 无问题。
- 当前仍需完成：既定 scenario 中缺失的业务断言及准确 test-plan 映射、完整 MySQL 服务端回归、正式主规格同步与归档。未据已有测试数量补勾这些任务；收尾与回归完成后再给最终 LGTM。

## 最终实现复核（2026-12-11）

- DSH 独立复核会话 `39b1d832-d343-46ef-83d1-b4b4d41cda83` 确认原六项问题及审计适配修复已闭合，当前实现可 LGTM；父代理检查了新增测试与实际源实现。
- 补齐原计划的库内判新、空日期与源时间排序、新客户默认、V66 字段及审计 CHECK、普通 PATCH 拒写元数据、草稿默认/浅绿/图标语义与迟到 preview/commit 测试。审计计数按操作者隔离，浅绿为精确颜色断言，测试没有扩大产品范围。
- 父代理复跑当前导入与审计目标共 29 项通过；前一轮客户与审计目录 127 项通过、全量 Dart analyze 无问题。真实 MySQL 的完整运行交由现有 dev Jenkins，4.1 仍未勾选；运行后再核对任务与归档。
- 原计划的 34 个场景保持，test-plan 使用真实测试定位；少量视觉子句由现有页面/图标代码核对，下单时间无编辑回调、无会员绑定列及其它页眉图标样式未被改变。

实现结论：LGTM。完整 CI/CD、主规格同步与归档继续执行。

## 交付验证与归档复核（2026-12-11）

- PR #130 已 APPROVE 并合入 dev，合并提交 `a5a5d057`；接管收尾提交保留在 dev。
- Jenkins #149 完整后端：2,247 条，0 失败、0 错误、4 跳过；其中 CustomerImportMysqlTest 8/8、CustomerImportHttpTest 2/2、审计成功与失败测试 24/24 通过。首次运行发现 MySQL CHECK 返回 3819 时 Spring 使用 UncategorizedSQLException，现断言数据库错误码和具体约束名，仍严格验证非法空目标被拒绝。
- 客户与审计目标 127 项、补齐后的导入与审计目标 29 项已通过；全量前端回归发现的风格清单、纯文字面包屑定位及登录基线差异已对齐。三份导航文件 69 项、风格清单和 Windows classic 基线目标通过，完整前端再由 dev Jenkins 验证。
- 用户明确确认新版登录密码显隐图标无常驻小字；保持产品代码，更新主规格与 Windows/Linux 两组已确认基线，不提高图像差异容忍度。
- 六份主规格与场景映射已同步；DSH 独立复核确认原 requirement、scenario 和未涉及的测试定位保留。严格校验通过。sourceOrderAt 普通写入拒绝、V66 字段和审计 CHECK、导入原子性与只读预览均有实际测试证据。
- 开发 APK 已构建，实际 DEX 中 8 个原生插件校验通过。CI/CD 后续继续使用现有 dev Jenkins 与实际部署通路。

实现结论：LGTM。任务已完成，可正式归档；dev CI/CD 继续验证最终收尾提交。
