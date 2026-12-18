# Test Plan

skip_specs: true。本 Change 无规格场景映射，以下为对齐安全测试断言与文档的机械检查。

## SecurityAuthTest

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth10TokenFormatAndRefresh
- Assertion scope: 缺失/错误 Bearer 前缀、空令牌、随机令牌、重复或畸形 Authorization 头均按认证合同拒绝且响应无业务数据；访问与刷新凭据不可互换；串行刷新返回 HTTP 200、新访问令牌非空且不同于初始访问令牌、`refreshToken` 与登录时同值，调用 `GET /api/auth/me` 返回 200 且 `data.user.userId` 为登录用户；使用同一 `refreshToken` 并发刷新两个请求时两次均返回 HTTP 200、均返回与登录时同值的 `refreshToken`、均返回彼此及与初始访问令牌不同的新访问令牌，且各自 `GET /api/auth/me` 均返回 200 与同一 `data.user.userId`；记录登录及每次成功刷新的全部访问令牌，使用初始访问令牌调用 `POST /api/auth/logout` 返回 200，随后逐枚访问令牌请求 `GET /api/auth/me` 均返回 401 且无 `data.user`，原刷新凭据请求 `POST /api/auth/refresh` 返回 401 且 `data.token` 为空。不再断言刷新令牌轮换、旧刷新重放拒绝或并发至多一个成功。
- Coverage note: 已按 `backend--user` 主规格与新的独立 Anvil 复审记录改写并核对实际断言与勾选；复用 Jenkins #158 结果为通过。

## SecurityAccessTest

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl14NotificationUnreadDeleteDenied
- Assertion scope: 记录通知事件行快照与全部 `notification_user` 行快照；B 调用 `PUT /api/notifications/{id}/unread` 返回 403/404，B 调用 `DELETE /api/notifications/{id}` 返回 200；两个响应均不含通知标题/摘要/正文敏感内容；删除后通知事件行全部持久字段与快照完全相等，`notification_user` 总行数不变、A 行全部字段与快照相等（`read_at` 保持非空原值、`deleted_at` 仍为空）、B 不存在对应行；A 调用 `GET /api/notifications/{id}` 返回 200 且 `data.id` 等于该通知且含原标题，调用 `GET /api/notifications` 的 `data.items` 含该通知 `id`，调用 `GET /api/notifications/unread-count` 的 `data.unreadCount` 等于删除前快照值。
- Coverage note: 已按 `backend--notification` 主规格与新的独立 Anvil 复审记录改写并核对实际断言与勾选；复用 Jenkins #158 结果为通过。

## Suite and Report Checks

- Test/check:
  - [X] bash security/run-security.sh suite
  - [X] bash security/run-security.sh report
- Assertion scope: 对齐断言并重新复审后，结合 Jenkins #158 未受影响类 Surefire 结果与本次受影响用例（SQL-10/12/13）在隔离 MySQL 库的定向复测结果，`suite` 在 FILE-09、FILE-11 两个既有文件基线失败项仍存在时返回退出码 1，受影响安全方法 AUTH-10、ACL-14、SQL-10、SQL-12、SQL-13 为 PASS；`report` 返回退出码 0 并生成 `security/security-report.md`，56 条用例汇总为 54 通过、2 失败、0 阻塞，AUTH-10、ACL-14、SQL-12、SQL-13、SQL-09 为“通过”，仅 FILE-09、FILE-11 为“失败”。
- Coverage note: 需在隔离 MySQL 测试库与 `PANDORA_MYSQL_TEST=true` 下执行；按最新验证要求仅重跑新增/受影响用例，既有成功且未受影响的类复用 Jenkins #158 结果，`security/security-issues.md` 已同步更新并人工核对；报告明确标注证据来源，未将未复测的旧失败改写为通过。
