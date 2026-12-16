# Proposal

## Why

安全测试套件中的 AUTH-10、ACL-14 失败源于测试计划断言与已生效的主规格冲突：`backend--user` 明确刷新凭据保持同值、不轮换，`backend--notification` 明确个人删除关系不存在时按幂等成功无操作处理。继续保留这些断言会制造虚假的生产缺陷，需要把安全测试与权威规格对齐，而不修改生产行为。

## What Changes

- 对齐 `SecurityAuthTest#auth10TokenFormatAndRefresh`：验证访问资格异常头、令牌通道不可互换、刷新返回新访问凭据且 `refreshToken` 与登录时同值、同一刷新凭据可重复/并发换取有效新访问凭据、退出后该刷新凭据及新访问凭据全部失效；移除与主规格冲突的刷新令牌轮换、旧刷新凭据重放拒绝、并发刷新至多一个成功的断言。
- 对齐 `SecurityAccessTest#acl14NotificationUnreadDeleteDenied`：验证非收件人 `PUT /api/notifications/{id}/unread` 被拒且不改变 A 的读态/收件关系；非收件人 `DELETE` 按主规格幂等返回成功无操作，不建立 B 的关系、不改变 A 的 `read_at`/`deleted_at`、不删除事件、不泄露通知正文。
- 同步修改 `openspec/changes/add-security-tests/test-plan.md` 中 AUTH-10、ACL-14 的 Assertion scope/Coverage note，并按该计划自身要求先发起新的独立 Anvil 复审；实现完成后更新 `security/security-issues.md` 并重新运行 `security/run-security.sh report` 生成 `security/security-report.md`。

## Capabilities

### New Capabilities

- 无

### Modified Capabilities

- 无（主规格 `backend--user` 与 `backend--notification` 已有明确合同，本变更仅对齐测试与测试文档，不改变系统行为）

## Impact

- 测试代码：`SecurityAuthTest.java`、`SecurityAccessTest.java`。
- 规划/报告文档：`openspec/changes/add-security-tests/test-plan.md`（需新的独立复审）、`security/security-issues.md`、`security/security-report.md`（由既有脱敏脚本从新的 Surefire 结果生成）。
- 不修改生产代码、主规格、数据库迁移、OpenAPI 或外部依赖；其余 4 个失败项由独立修复 Change 处理。
