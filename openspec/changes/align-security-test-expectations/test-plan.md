# Test Plan

skip_specs: true。本 Change 无规格场景映射，以下为对齐安全测试断言与文档的机械检查。

## SecurityAuthTest

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth10TokenFormatAndRefresh
- Assertion scope: 缺失/错误 Bearer 前缀、空令牌、随机令牌、重复或畸形 Authorization 头均按认证合同拒绝且响应无业务数据；访问与刷新凭据不可互换；串行刷新返回 HTTP 200、新访问令牌非空且不同于初始访问令牌、`refreshToken` 与登录时同值，调用 `GET /api/auth/me` 返回 200 且 `data.user.userId` 为登录用户；使用同一 `refreshToken` 并发刷新两个请求时两次均返回 HTTP 200、均返回与登录时同值的 `refreshToken`、均返回彼此及与初始访问令牌不同的新访问令牌，且各自 `GET /api/auth/me` 均返回 200 与同一 `data.user.userId`；记录登录及每次成功刷新的全部访问令牌，使用初始访问令牌调用 `POST /api/auth/logout` 返回 200，随后逐枚访问令牌请求 `GET /api/auth/me` 均返回 401 且无 `data.user`，原刷新凭据请求 `POST /api/auth/refresh` 返回 401 且 `data.token` 为空。不再断言刷新令牌轮换、旧刷新重放拒绝或并发至多一个成功。
- Coverage note: 现有方法存在但当前断言包含与 `backend--user` 主规格「员工端长期刷新凭据保持登录且不削弱撤销」冲突的轮换/重放/并发至多一次要求，需按本变更改写；改写前保持未勾选。改写前必须先更新 `openspec/changes/add-security-tests/test-plan.md` 的 `Assertion scope: AUTH-10` 与 Coverage note（保留原定位符格式与编号前缀），并取得新的独立 Anvil 复审 APPROVE，不能以本 Change 的复审替代。

## SecurityAccessTest

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl14NotificationUnreadDeleteDenied
- Assertion scope: 记录通知事件行快照与全部 `notification_user` 行快照；B 调用 `PUT /api/notifications/{id}/unread` 返回 403/404，B 调用 `DELETE /api/notifications/{id}` 返回 200；两个响应均不含通知标题/摘要/正文敏感内容；删除后通知事件行全部持久字段与快照完全相等，`notification_user` 总行数不变、A 行全部字段与快照相等（`read_at` 保持非空原值、`deleted_at` 仍为空）、B 不存在对应行；A 调用 `GET /api/notifications/{id}` 返回 200 且 `data.id` 等于该通知且含原标题，调用 `GET /api/notifications` 的 `data.items` 含该通知 `id`，调用 `GET /api/notifications/unread-count` 的 `data.unreadCount` 等于删除前快照值。
- Coverage note: 现有方法存在但当前断言要求非收件人删除被拒，与 `backend--notification` 主规格 Requirement「当前有效收件集合与单项访问一致」Scenario「个人删除关系幂等」冲突；需按本变更改写，改写前保持未勾选，并与 AUTH-10 同批先取得 `add-security-tests/test-plan.md` 的 `Assertion scope: ACL-14` 与 Coverage note 的新的独立 Anvil 复审 APPROVE。

## Suite and Report Checks

- Test/check:
  - [ ] bash security/run-security.sh suite
  - [ ] bash security/run-security.sh report
- Assertion scope: 对齐断言并重新复审后，`suite` 因 SQL-12、SQL-13、FILE-09、FILE-11 四个既有失败项仍返回退出码 1，Surefire 汇总为 55 条 JUnit 用例中 51 通过、4 失败、0 跳过，其中 AUTH-10、ACL-14 的测试方法为 PASS，仅上述四个方法为 FAIL；`report` 返回退出码 0 并生成 `security/security-report.md`，56 条用例汇总为 52 通过、4 失败、0 阻塞，AUTH-10 与 ACL-14 行为“通过”，仅 SQL-12、SQL-13、FILE-09、FILE-11 为“失败”，SQL-09 为“通过”。
- Coverage note: 需在隔离 MySQL 测试库与 `PANDORA_MYSQL_TEST=true` 下执行；上述两项检查只验证套件与报告结果，`security/security-issues.md` 的同步更新作为实现任务的显式验收项人工核对，不由这两条命令断言。
