# Design

## Context

`security/security-issues.md` 记录的 AUTH-10 与 ACL-14 是测试计划与现行主规格之间的契约差异：

- `openspec/specs/backend--user/spec.md` 的 Requirement「员工端长期刷新凭据保持登录且不削弱撤销」及其 Scenario「员工端长期关闭后刷新」「刷新不复活旧访问凭据」「撤销后刷新被拒」「并发撤销与同毫秒并列」明确：刷新只签发新的访问记录，刷新凭据本身保持同值并继续有效直到显式退出/改密/重置/停用等安全撤销；退出时同一刷新凭据下全部访问记录一并撤销。`backend--user` 测试计划与既有 `AuthSessionRefreshMysqlTest`、`RefreshTransactionMysqlTest` 断言 `assertEquals(initial.refreshToken(), refreshed.refreshToken())`；`AuthSessionOperations.refresh`（`services/UserModule/AuthSessionOperations.java:144-171`）只新增访问记录、不消费刷新摘要，未撤销时并发刷新均成功。当前 `SecurityAuthTest#auth10TokenFormatAndRefresh` 仍断言刷新后 refreshToken 不同、旧刷新凭据重放 401、并发刷新至多一个成功，因此失败。
- `openspec/specs/backend--notification/spec.md` 的 Requirement「当前有效收件集合与单项访问一致」中 Scenario「个人删除关系幂等」明确：关系存在时写入本人 `deletedAt`，关系不存在时按幂等成功处理，不报错、不建立关系、不修改通知事件或其他收件人关系；Requirement「个人通知软删除与设为未读」中 Scenario「标为未读与访问隔离」明确设未读须拒绝操作他人或已删除通知且不改变任何关系。当前 `SecurityAccessTest#acl14NotificationUnreadDeleteDenied` 断言非收件人 DELETE 应被拒，因此失败。

这两个失败项没有生产安全缺陷需要修复；修复应落在测试断言和已批准测试计划文档，并保留真实生产合同的回归验证。

## Goals / Non-Goals

**Goals:**

- 让 AUTH-10、ACL-14 测试断言与主规格及既有实现/测试完全一致，同时继续覆盖认证/通知权限边界与数据不变性。
- 保持测试方法名和既有 `add-security-tests/test-plan.md` 定位符稳定，仅修订 Assertion scope/Coverage note。
- 重新运行安全套件并刷新问题清单与报告，确保不再把两项列为产品缺陷。

**Non-Goals:**

- 不改变 `AuthSessionService` 刷新凭据轮换语义，不改 `NotificationOperations.delete` 幂等语义或任何生产代码。
- 不修改 `backend--user`、`backend--notification` 主规格及既有主测试计划。
- 不处理 SQL-12、SQL-13、FILE-09、FILE-11（由 `fix-security-http-boundaries`、`fix-security-file-boundaries` 负责）。

## Decisions

1. **AUTH-10 测试按主规格改写为“刷新保持长期会话、不轮换”的验证。**
   - 保留现有畸形头/缺失令牌/随机令牌拒绝断言和访问/刷新通道互换拒绝断言。
   - 刷新成功后断言：新访问令牌非空且不同于原访问令牌；`refreshToken` 与登录返回值相同；新访问令牌可访问受保护接口 `/api/notifications` 或 `/api/auth/me` 返回 200。
   - 验证同一 `refreshToken` 可再次刷新（不产生 401/轮换），返回同一 `refreshToken` 与新的可用访问令牌；这覆盖主规格“刷新凭据保持同值并有效至显式撤销”。
   - 并发刷新使用同一 `refreshToken` 发起两个并发请求；两次都必须返回 HTTP 200，均返回与登录时同值的 `refreshToken`、非空且彼此/与初始访问令牌不同的新访问令牌；对每个新访问令牌调用 `GET /api/auth/me` 均返回 200 且 `data.user.userId` 等于登录用户；不得出现 5xx 或 401，以捕获任何一次性消费/并发轮换回归。
   - 记录登录与所有成功刷新返回的每一枚访问令牌；使用初始登录访问令牌调用 `POST /api/auth/logout` 并断言 200；随后逐枚访问令牌调用 `GET /api/auth/me` 均返回 401（无用户数据），并用原刷新凭据调用 `POST /api/auth/refresh` 断言 401 且不签发新令牌，覆盖主规格“同一刷新凭据下全部访问记录一并撤销”。
   - 断言依据均为现行主规格和 `AuthSessionRefreshMysqlTest`/`RefreshTransactionMysqlTest` 既有覆盖；不引入生产改动。

2. **ACL-14 测试按主规格改写为“未读拒绝 + 删除幂等无操作”的验证。**
   - 保留 B 调用 `PUT /api/notifications/{id}/unread` 被拒（403/404）的断言，并核对 A 的 `notification_user.read_at` 不变、关系数量不变。
   - B 调用 `PUT /api/notifications/{id}/unread` 与 `DELETE /api/notifications/{id}` 两个响应均断言不含通知标题/正文/摘要敏感内容；删除请求期望 HTTP 200。
   - 删除前快照 `notification` 事件行（含标题、摘要、目标快照、处理状态、处理人/时间、创建时间等持久字段）与全部 `notification_user` 行；删除后断言事件行字段完全不变、`notification_user` 总行数与 A 行全部字段不变（`read_at` 原值保持、`deleted_at` 仍为空）、B 无对应收件行。
   - A 随后读取 `GET /api/notifications/{id}` 返回 200 且含原通知标识/标题、`GET /api/notifications` 列表含该通知标识、`GET /api/notifications/unread-count` 与删除前值一致。
   - 删除“非收件人删除必须被拒”的断言；不修改通知服务实现与主规格。

3. **测试计划同步与 Anvil 流程约束。**
   - `openspec/changes/add-security-tests/test-plan.md` 的覆盖说明明确要求：修改 locator、Assertion scope 或 Coverage note 须先重新发起独立 Anvil 复审；因此实现阶段必须先提交修订后的 test-plan、取得新的独立复审 `VERDICT: APPROVE`，再修改测试断言并执行套件。
   - 更新 `add-security-tests/test-plan.md` 时必须保留 `- [ ] <路径>::<方法>` 定位符格式及 `Assertion scope: AUTH-10`/`ACL-14` 前缀，因为 `security/report.py` 依赖这些格式解析编号与定位；同时在 `add-security-tests` 的重新复审范围内核对 `design.md` 中旧的“刷新重放/刷新轮换”非规范性措辞，必要时同步修订并记录复审结论。
   - 本 Change 自身也按 Anvil 流程完成独立 review 后生成 tasks；不把本 Change 的 review 当作 `add-security-tests` 测试计划的重新复审。
   - 实现后运行 `bash security/run-security.sh suite` 生成新的 Surefire 结果，再 `bash security/run-security.sh report` 刷新 `security/security-report.md`，同步更新 `security/security-issues.md`，保留 6 个原始失败项中的 4 项与已解决的 2 项说明。

## Risks / Trade-offs

- 放松 AUTH-10 轮换断言和 ACL-14 删除拒绝断言可能被误读为降低安全性；缓解：测试计划/设计明确引用主规格条款与既有一致性测试，并保留更关键的认证拒绝、数据不变、不泄露正文断言；原安全问题记录作为历史保留在 `security/security-issues.md` 的已解决章节。
- 并发刷新结果依赖数据库并发调度；按主规格与 `AuthSessionOperations.refresh` 实现，两个并发刷新都不得被拒绝，测试断言二者均 200 且各自签发可用访问令牌，从而能发现刷新摘要被消费或并发轮换的错误实现；使用 H2/MockMvc 同步执行时若并发调度存在不确定性，可在实现阶段用确定性线程屏障仅保证两个请求同时发起，不改变期望结果。
- 修改 `add-security-tests/test-plan.md` 会使其既有 review 失效；通过任务前置新的独立复审，避免绕过 Anvil 计划失效规则。
