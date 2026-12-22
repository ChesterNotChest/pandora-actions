# Plan Review

## Review Record

- Change: trigger-contract-expiry-admin-reminders
- Reviewer: 独立新上下文审查者（只读）
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/backend--employee-contract/spec.md, design.md, test-plan.md
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

None.

## Verdict

VERDICT: APPROVE

---

# 本次修订记录（待独立复核）

本次修订因公共发送接口对齐而改变了 requirement、scenario、design decision、scenario mapping、test/check locator 与 Assertion scope：保留 `@Component EmployeeContractExpiryReminderSender` 与原 `Reminder` 字段，构造器注入 `services.shared.messaging.MessageDelivery`，`sendSms`/`sendEmail` 业务签名返回公共 `MessageDelivery.SendResult`，内部模板委托公共发送能力；短信/邮件分别独立触发，单渠道 `FAILED` 不阻断另一渠道与下一收件人；测试仅以 Mockito mock 公共发送 bean，真实协议测试由 `add-textbelt-smtp-delivery` 覆盖。既有 `VERDICT: APPROVE` 仅针对修订前计划，不适用于本次修订；本次未给出审查结论，需独立 fresh-context 审查者复核对齐后的 plan 并填写新的 verdict。

---

# Plan Review（修订后复核）

## Review Record

- Change: trigger-contract-expiry-admin-reminders
- Reviewer: 独立 fresh-context 审查者（只读）
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/backend--employee-contract/spec.md, design.md, test-plan.md
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

- `design.md:31`、`design.md:35`、`proposal.md:13`、`specs/backend--employee-contract/spec.md:50`、`tasks.md:10`：当前计划分支源码尚无 `EmployeeContractExpiryReminderSender`，本变更也尚未实施，计划以“保留”描述该组件的 `@Component`、`Reminder` 字段与原业务签名。建议实施任务明确为按原计划字段与两个业务签名新建该组件并接入 `MessageDelivery`，避免实施者查找不存在的现有类；现有任务已完整给出目标字段、签名与委托行为，实施路径仍清晰可执行。

## Verdict

VERDICT: APPROVE


## 2026-12-20 聚合提醒与管理员网站登录触发修订

- 用户确认：每轮聚合发送；每日北京时间09:00及管理员每次成功登录网站分别触发；登录触发面向本次登录管理员。项目沿用单管理员设计。
- 日期候选仍为T/T+30/T+60，复用已有管理端与APP不同登录入口；登录后通过现有TaskScheduler后台执行。
- proposal、delta spec、design及test-plan已同步；原APPROVE适用旧版计划，本次修订待独立复审。既有tasks将在复审通过后按新映射更新，实施勾选保持未完成。

---

# Plan Review（聚合提醒与管理员网站登录触发独立复审）

## Review Record

- Change: trigger-contract-expiry-admin-reminders
- Reviewer: 独立 fresh-context 审查者（只读）
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/backend--employee-contract/spec.md, design.md, test-plan.md
- Code checked: `AuthController`、`UserModule.AuthOperations`、`AuthService`、`Position`、`AuthDtos`、`EmployeeContractOperations`、`EmployeeContractRepository`、`UserRepository`、`BusinessDate`、`HolidayRemoteSourceConfig`、`OssStorageConfiguration`、相关现有测试与配置
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.
- Sync note: 首次 `git fetch --all --prune`（NO PROXY）因工作区 Windows 权限问题被沙箱阻断（`SetNamedSecurityInfoW failed (Win32 5): grantWrite(E:\AI\pandora-actions)`），且无可用提权审批通道；本次结论基于当前工作区只读代码与计划。

## Findings

### Blocking

1. **登录触发条件使用了错误的职位字符串，按设计实现会导致管理员网站登录永远不触发提醒。**
   `design.md:29` 写明按 `user.position == "ADMIN"` 判断本次登录管理员。但 `AuthOperations` 返回的 `AuthDtos.LoginResult.user.position` 来自 `Position.label()`，而 `Position.ADMIN` 的标签是 `"管理员"`，不是 `"ADMIN"`（现有测试 `AuthServiceTest` 已断言员工职位返回 `"员工"`）。因此该条件恒为 false，直接违反“管理员每次成功登录网站都触发”的要求。
   最小修正：将 design 决策 2 改为按服务端职位标签比较，例如 `Position.ADMIN.label().equals(result.user().position())`（即 `"管理员"`），并在测试断言中使用真实 `loginAdminConsole` 结果验证 ADMIN 登录确实投递任务；不要比较不存在的 `"ADMIN"` 字符串。

2. **“TaskScheduler 由既有 Spring 调度配置提供”在 test profile 不成立，计划扩展的 Spring 测试上下文无法装配新提醒门户。**
   当前代码中，显式 `TaskScheduler` bean 仅存在于 `HolidayRemoteSourceConfig`，且受 `@ConditionalOnProperty(pandora.holiday.remote.enabled=true)` 限制；`application-test.yml` 将其设为 `false`。同时 `@EnableScheduling` 只在 `HolidayRemoteSourceConfig`（被关闭）和 `OssStorageConfiguration`（`@Profile("!test")`，测试排除）上声明。因此 test profile 的 `@SpringBootTest` 测试上下文（test-plan 明确扩展的 `EmployeeContractBusinessDateTest` 等）没有既有调度装配可注入；新增 `@Service EmployeeContractExpiryReminderService` 构造注入 `TaskScheduler` 后，这些测试上下文会因缺少 bean 启动失败，测试与后台投递路径不可执行。
   最小修正：design 决策 1 明确生产环境复用现有 Spring 调度装配，同时在 test profile 的既有测试配置中提供确定性的测试 `TaskScheduler`（或添加测试用调度配置并保留任务捕获），并让 test-plan 的 Spring 测试场景按该测试装配验证；不要新增生产专用调度器。

### Non-blocking

- `design.md:33` 计划新增 `UserRepository.findByIdIn(Collection<Long>)` 并在内存过滤 `ENABLED`，但现有 `UserRepository.findByIdInAndStatus(Collection<Long>, AccountStatus)` 已被 `EmployeeContractOperations.reminders` 复用且正好一次批量读取在职用户。建议直接复用 `findByIdInAndStatus(..., AccountStatus.ENABLED)`，减少不必要的新仓储方法与实现分叉；不改变用户要求，不作为阻塞项。
- `tasks.md` 仍为旧版 8 条任务，尚未映射本次聚合提醒与登录触发修订。按 Anvil 流程，tasks 应在本次计划复审通过后由父代理重写；本次不以旧 tasks 未同步提出阻塞，仅记录待同步。

## Verdict

VERDICT: REVISE

---

# Plan Review（最小修正后复核）

## Review Record

- Change: trigger-contract-expiry-admin-reminders
- Reviewer: 独立 fresh-context 审查者（只读）
- Access: read-only; this file is the only write
- Reviewed diff: `design.md` 决策 1、2、4；`test-plan.md` 员工批量读取、管理员网站登录成功场景与新增映射
- Sync note: 父代理已在本轮成功 fetch 全部远端并对齐 `origin/dev`，本轮无需重复 fetch；仅核对上一轮三项修正是否闭合。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

None. 上一轮提到的仓库复用建议已闭合；`tasks.md` 仍待本轮 APPROVE 后由父代理按新计划映射重写，按约定不作为缺口。

## Verification of prior findings

1. **管理员职位标签**：已闭合。`design.md:29` 改为 `Position.ADMIN.label().equals(result.user().position())`；`test-plan.md:56` 要求使用真实 `loginAdminConsole` 成功结果并断言 `user.position` 为 `Position.ADMIN.label()`（管理员），与 `Position.ADMIN("管理员")`、`AuthOperations` 返回标签的现有代码一致。
2. **test profile 调度装配**：已闭合。`design.md:27` 明确生产复用既有 Spring 调度配置及生命周期，test profile 在既有 `tests/shared/ModuleTestConfiguration` 提供可控测试 `TaskScheduler`，受影响 SpringBootTest 引入、直接构造测试注入同类调度器并由测试显式执行捕获任务；`test-plan.md:55` 新增 `EmployeeContractBusinessDateTest::reminderPortalUsesControlledSchedulerInTestProfile` 映射，断言覆盖关闭假日远程源与生产 OSS 装配时门户仍可装配。
3. **复用员工批量查询**：已闭合。`design.md:33` 与 `test-plan.md:32` 均复用现有 `UserRepository.findByIdInAndStatus(ids, AccountStatus.ENABLED)`，不再新增无状态过滤的 `findByIdIn`。

## Verdict

VERDICT: APPROVE


## ???????2026-12-22?

- PR #158 ?????? dev???????? merge ???????????? dev?
- ???? Maven ???? 81 ????????????????????????? EmployeeContractBusinessDateTest ? 3 ? MySQL ????? 84 ???????????????? 0?
- MySQL ?????? Spring ??????????????? 09:00 ?????????????? MySQL ????????????
- backend--employee-contract ??? strict ??? git diff --check ????????????????????????????????
