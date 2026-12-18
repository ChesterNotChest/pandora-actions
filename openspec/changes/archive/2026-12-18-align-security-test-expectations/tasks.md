# Tasks

## 1. 更新安全测试计划并完成独立复审

- [x] 1.1 更新 `openspec/changes/add-security-tests/test-plan.md` 中 AUTH-10、ACL-14 的 Assertion scope 与 Coverage note，使其对齐主规格 `backend--user` 刷新同值与 `backend--notification` 个人删除幂等；保留 `- [ ] <路径>::<方法>` 定位符格式和 `Assertion scope: AUTH-10`/`ACL-14` 前缀，核对 `add-security-tests/design.md` 旧的“刷新重放/刷新轮换”措辞并按需修订；按该计划要求发起新的独立 Anvil 复审并在 `add-security-tests/review.md` 追加记录取得 `VERDICT: APPROVE`；验证 `openspec validate add-security-tests --strict` 通过。未取得 APPROVE 前不进入 1.2。
- [x] 1.2 改写 `SecurityAuthTest#auth10TokenFormatAndRefresh` 断言，覆盖 `align-security-test-expectations/test-plan.md` 的 SecurityAuthTest 检查范围：畸形头拒绝、令牌通道隔离、串行刷新返回新访问令牌且 `refreshToken` 同值、两次并发刷新均 200 且各自返回同值 refreshToken 与可用新访问令牌、记录全部访问令牌、置出后逐枚 401 且刷新 401；运行 `PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityAuthTest#auth10TokenFormatAndRefresh test` 通过。
- [x] 1.3 改写 `SecurityAccessTest#acl14NotificationUnreadDeleteDenied` 断言，覆盖 `align-security-test-expectations/test-plan.md` 的 SecurityAccessTest 检查范围：删除前后通知事件行与全部 `notification_user` 行快照不变、两个响应不泄露正文、B 未读拒绝、删除幂等 200、A 详情/列表/未读数保持；运行 `PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityAccessTest#acl14NotificationUnreadDeleteDenied test` 通过。

## 2. 套件回归与文档收尾

- [x] 2.1 在隔离 MySQL 测试库按最新验证要求执行定向复测（`SecurityAuthTest`、`SecurityAccessTest`、`SecurityFileTest` 复用 Jenkins #158 未受影响类结果；`SecuritySqlInjectionTest` 受影响方法 SQL-10/12/13 及新增精确断言方法在独立隔离库 `pandora_test_pr150_cleanup` 定向执行），核对受影响安全方法均通过且 FILE-09、FILE-11 仍失败；运行 `bash security/run-security.sh report` 核对退出码 0、报告 56 条为 54 通过/2 失败/0 阻塞且 AUTH-10/ACL-14/SQL-12/SQL-13/SQL-09 为“通过”，仅 FILE-09、FILE-11 为“失败”。
- [x] 2.2 人工更新 `security/security-issues.md`：将 AUTH-10、ACL-14、SQL-12、SQL-13 与 SQL-10 分页修正对齐记录移入已解决事项，更新汇总为 54 通过/2 失败/0 阻塞，保留 FILE-09、FILE-11 仍失败记录与 SQL-09 已解决记录；核对 `git diff` 仅包含本变更相关测试/计划/报告改动；运行 `openspec validate align-security-test-expectations --strict` 与 `openspec validate add-security-tests --strict` 通过。

## Workflow follow-up

- 按官方 `openspec-verify-change` 流程核对实现完成度、正确性与计划一致性。
- 在相关测试与报告经确认后，按仓库流程同步/归档 `align-security-test-expectations`，并保留重新复审后的 `add-security-tests` 计划记录。
- 不修改生产代码；SQL-12、SQL-13、FILE-09、FILE-11 由对应修复 Change 处理。
