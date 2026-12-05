# Plan Review

## Review Record

- Change: single-admin-web-and-task-creation
- Reviewer: independent fresh-context Anvil reviewer
- Access: read-only, with review.md as the only write
- Reviewed plan: proposal.md, specs/**/spec.md, design.md, test-plan.md
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

- design.md:15 specifies status-query retry, a status response limited to pending or ready, and login-attempt protection for registration. Add concrete check locators for these design behaviors or record the remaining coverage gaps.
- test-plan.md:235 and test-plan.md:245 should specify a valid customer payload so POST /api/customers reaches the intended authorization check.
- specs/backend--user/spec.md:47 and specs/backend--user/spec.md:51 retain scenario titles from the old deployment workflow. The current scenario bodies express the new behavior. Align the titles and mappings when updating the plan again.

## Verdict

VERDICT: APPROVE

## 实现走审（2026-12-05）

- 审查提交：`df3d8eb8467d32d1f8de6d38095fcb8b16932e7b`，PR #120。
- 依据：本 change 的五份规格、design.md、tasks.md、test-plan.md，以及主规格既有资源权限边界。
- 实现结论：**LGTM，允许合入 dev。**

逐项核对了 Web 登录、会话恢复和受保护请求的管理员准入；账号口令与在职状态校验先于准入判断，既有资源权限继续生效。管理员创建任务沿用部门、关联人和客户绑定校验，仅创建动作即时通过，后续编辑、重提、验收仍采用当前审核规则；创建结果沿用现有通知事务。

核对了首次注册状态查询、固定配置码校验、事务内锁定、旧管理员会话撤销和降为员工、唯一新管理员约束，以及失败回滚和并发注册处理。Web 已接入注册表单、失败保留输入、成功返回登录；本人改密成功后清除原会话并重新登录。没有发现需要阻止合入的规格偏差。

验证结果：

- 后端 `AuthServiceTest`、`AuthControllerTest`、`AdminSetupFixedCodeTest`、`PermissionEvaluatorTest`、`TaskServiceTest`、`TaskCloseReviewTest`：94 项通过。
- 真实 MySQL `SingleAdminMigrationMysqlTest`：5 项通过，覆盖旧管理员替换、注册失败保留原状态、并发注册、第二管理员约束和空库注册；测试数据库已由用例清除。
- Web 管理员准入、认证适配、会话保护和登出测试：45 项通过；`single_admin_web_test.dart` 的注册入口、失败重试与改密交互：3 项通过。

本轮仅向本文件追加实现审查记录，保留上方计划审查的范围与结论。
