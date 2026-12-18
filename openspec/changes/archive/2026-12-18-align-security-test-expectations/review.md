# Plan Review

## Review Record

- Change: align-security-test-expectations
- Reviewer: 独立 fresh-context 复审子代理（未参与计划编写，使用全新上下文）
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md、design.md、test-plan.md、.openspec.yaml（`skip_specs: true`，无 delta specs）；只读参考了 `openspec/specs/backend--user/spec.md`、`openspec/specs/backend--notification/spec.md`、`openspec/changes/add-security-tests/test-plan.md`、`openspec/changes/add-security-tests/{design.md,review.md}`、`SecurityAuthTest.java`、`SecurityAccessTest.java`、`SyntheticSecuritySupport.java`、`AuthSessionOperations.java`、`NotificationOperations.java`、`AuthSessionRefreshMysqlTest.java`、`RefreshTransactionMysqlTest.java`、`security/report.py`、`security/run-security.sh`、`security/security-report.md`、`security/security-issues.md`、`security/evidence/sqlmap/summary.json`
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- `test-plan.md:16` 的 ACL-14 Assertion scope 末尾要求 `GET /api/notifications/unread-count` 的 `data.unreadCount`“等于删除前快照值”，但前半句列出的删除前快照仅包含通知事件行与全部 `notification_user` 行，未明确把删除前未读数查询列入快照步骤；`design.md:40` 也只写“与删除前值一致”。建议在 Assertion scope 中显式写明在发送 B 的请求前调用 `GET /api/notifications/unread-count` 记录 `data.unreadCount` 基线，使该断言来源可机械落实。

- `design.md:52` 的并发风险缓解写“使用 H2/MockMvc 同步执行时若并发调度存在不确定性”，但 `SecurityAuthTest` 实际通过 `@DynamicPropertySource` 连接隔离 MySQL 测试库并使用 MockMvc（`SecurityAuthTest.java:53-77`），并未使用 H2。建议改为“MySQL/MockMvc”或删除 H2，以免实现阶段误判测试夹具；确定性的双线程屏障方案本身与现有夹具兼容。

- `design.md:30-31` 与 `test-plan.md:9` 的细节未完全一一对应：设计中刷新后受保护接口写为“`/api/notifications` 或 `/api/auth/me`”，并单独描述“同一 `refreshToken` 可再次刷新”；test-plan 已将接口固定为 `GET /api/auth/me` 并断言 `data.user.userId`，但“串行刷新”未写明是否要求连续两次串行刷新。建议将设计的接口表述收敛为 `/api/auth/me`，并在 test-plan 的 Assertion scope 中明确串行刷新次数/顺序，避免实现与任务验收口径不一致。

## Verdict

VERDICT: APPROVE

# Plan Review — 2026-12-17（fresh-context 独立复审）

## Review Record

- Change: align-security-test-expectations
- Reviewer: 全新上下文独立计划复审员（未参与计划编写；基于 PR147 HEAD `fcfd6179`、基线 `origin/dev` `b127171d` 审查，并以只读 `git show origin/feat-change:<path>` 核对 PR146 资产，未 checkout）
- Access: read-only；本次仅追加本文件，未修改任何其他文件
- Reviewed plan: proposal.md、design.md、test-plan.md、.openspec.yaml（`skip_specs: true`，无 delta specs）；只读核对了主规格 `backend--user`、`backend--notification`、现有生产实现与 `origin/feat-change` 上的安全测试/脚本/报告资产
- Invalidation scope: 任何对需求、场景、设计决策、场景映射、test/check locator、Assertion scope 或 Coverage note 的语义修改都会使本结论失效。在断言未变化时重新计算复选框，或仅外部运行/日志变化，不使本复审失效。
- Scope limit: 仅审查计划。实现、任务完成、测试执行与归档准备不在审查范围内；所有 `[ ]` 均为尚未实施/核对的规划项，实施进度见 tasks.md。

## Findings

### Blocking

None.

### Non-blocking

- `test-plan.md:16`：ACL-14 Assertion scope 要求 `GET /api/notifications/unread-count` 的 `data.unreadCount` 等于“删除前快照值”，但前半句列出的删除前快照只明确包含通知事件行与全部 `notification_user` 行，未明确把删除前未读数查询列入快照步骤（`design.md:40` 也只写“删除前值”）。建议显式写明在发送 B 的请求前调用 `GET /api/notifications/unread-count` 记录基线，使断言来源可机械落实。

- `design.md:52`：并发刷新风险缓解写“使用 H2/MockMvc 同步执行时若并发调度存在不确定性”，但 `SecurityAuthTest` 在 `origin/feat-change` 中通过 `@DynamicPropertySource` 连接隔离 MySQL 测试库并使用 MockMvc，并未使用 H2。建议改为“MySQL/MockMvc”或删除 H2，以免实现阶段误判测试夹具。

- `design.md:30-31` 与 `test-plan.md:9`：设计写刷新后可访问“`/api/notifications` 或 `/api/auth/me`”，并单独描述“验证同一 `refreshToken` 可再次刷新”；test-plan 已将受保护接口固定为 `GET /api/auth/me` 且断言 `data.user.userId`，但“串行刷新”未明确是单次还是连续两次串行刷新（并发刷新部分另行验证同一 refreshToken 可重复使用）。建议将设计接口表述收敛为 `/api/auth/me`，并明确串行刷新次数/顺序，避免实现与任务验收口径不一致。

- 依赖同步核验（不阻塞）：`SecurityAuthTest`、`SecurityAccessTest`、`security/run-security.sh`、`security/report.py`、`security/security-issues.md`、`security/security-report.md` 与 `openspec/changes/add-security-tests/test-plan.md` 均位于 `origin/feat-change`（PR146），当前 `origin/dev` 基线尚不存在。PR146 合入并同步后、以及后续 PR146 实现修复落库时，实施前需核验这些接口/定位符与 `report.py` 解析格式（`- [ ] <路径>::<方法>`、`Assertion scope: AUTH-10/ACL-14` 前缀）仍兼容，核验 `add-security-tests/test-plan.md` 可按任务 1.1 修订并复审；本计划按已明确的 PR146 接口准备，不因 PR146 未合入而阻塞。

- 顺序说明（非阻塞）：`test-plan.md:24` 与 `tasks.md:11` 的“suite 退出码 1、55 条 51 通过/4 失败、report 56 条 52 通过/4 失败”是假设 `fix-security-http-boundaries`、`fix-security-file-boundaries` 尚未实施时的基线结果。若 align 变更在两项修复之后实施，实际条数/失败项会变化；届时如需调整 Assertion scope 或 Coverage note，应按 Anvil 失效规则重新发起独立复审，不得静默放宽或改写既有断言。

## Verdict

VERDICT: APPROVE

## 实现复审（2026-12-18，基于 `2f60f96d`）

**REQUEST_CHANGES。** DSH 完成全 PR 调用链复审后，父代理核对了以下代码和测试；请按现有 SPEC 与任务清单整体收尾。

1. **归档任务列表漏接偏移校验。** `pandora_server/src/com/pandora/server/services/TaskModule/TaskOperations.java:420-456` 的 `archived` 在既有权限和筛选校验后直接使用 `PageRequest.of(page,size)`。管理员传入 `page=2147483647&size=20` 时仍会进入分页仓储。依照 `fix-security-http-boundaries/specs/standard--backend-api-contract/spec.md` 的 Scenario「其余整型分页入口拒绝溢出偏移」及 design/tasks 1.2，在分页查询前接入 `Paging.requireSafeOffset(page,size)`，返回 400、`VALIDATION_FAILED` 和 `fields.page`。补齐归档入口的精确回归断言。

2. **补齐已规划的入口回归并据实勾选。** `fix-security-http-boundaries` 的 test-plan/tasks 中，候选任务、人员列表、员工合同、归档任务、任务历史的溢出分页回归仍缺失。DepartmentServiceTest、TeamServiceTest、OrganizationArchiveReadServiceTest 的现有溢出用例还需按各自 Assertion scope 断言 `VALIDATION_FAILED` 与 `fields.page`。`sql12OversizedTaskPageRejected` 还需按计划核对原任务字段保持不变。请沿 tasks 1.2、1.3、2.2、2.3 核对调用入口与实际断言，同步完成情况；不新增计划外规则。

3. **更新修复后的安全执行记录。** `security/security-report.md` 仍以 `64fe6bbc` 记录 SQL-12、SQL-13 失败；`align-security-test-expectations` 的 2.1/2.2 与 fix change 的收尾任务尚未关闭。按原计划在隔离库运行受影响回归及安全 suite/report，更新实际结果、问题清单和任务勾选，保留仍未解决项。

前次的共享校验顺序问题已修复，`fields.page` 路径及相应 Core 测试已接通；媒体类型统一 400、长偏移空页 `last=true`、AUTH-10/ACL-14 的主规格对齐也已核对通过。前次冲突已解除，当前复审集中于上面三项。

本轮核对源码及现有记录，未重跑该 PR 的测试。

## 实现收尾记录（2026-12-18，基于 `17a4b320` 工作树）

- AUTH-10、ACL-14 断言已按主规格对齐并在 Jenkins #158 未受影响类结果中通过；本次未重跑这两个类。
- 安全报告证据按最新验证要求组合：复用 Jenkins #158 的 `SecurityAuthTest`、`SecurityAccessTest`、`SecurityFileTest`（保留 FILE-09、FILE-11 失败）结果；在隔离库 `pandora_test_pr150_cleanup` 定向复测 `SecuritySqlInjectionTest` 受影响方法 SQL-10、SQL-12、SQL-13 与新增精确断言方法，全部通过；其余未受影响 SQL 方法复用 Jenkins #158 结果。使用既有 `security/report.py` 生成报告（56 条：54 通过、2 失败、0 阻塞），同步 `security/security-issues.md`，并更新本 change 的 test-plan 预期与 tasks 2.1/2.2。
- 说明：本变更为实施收尾记录；test-plan 的预期结果随真实复测更新，最终复审结论由父代理复核后追加。
