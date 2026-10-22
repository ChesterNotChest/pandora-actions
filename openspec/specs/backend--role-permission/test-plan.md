# backend--role-permission 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。新增/变化行已复核实际断言与本轮运行结果。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 管理端登录不按职位拦截 | 员工以有效凭据登录管理端 | 已覆盖 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::employeeCanLoginToAdminConsole<br>[AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::employeeAdminLoginIsGrantedWithoutPositionGate | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端登录不按职位拦截 | 职位变化不使管理端会话失效 | 已覆盖 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::positionChangeDoesNotDenyAdminSession | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端登录不按职位拦截 | 凭据错误与停用账号仍被拒绝 | 已覆盖 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::credentialFailuresAreIndistinguishable<br>[AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::loginFailuresLogoutAndDisabledSessions | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端登录不按职位拦截 | 资源权限矩阵保持不变 | 已覆盖 | [PermissionEvaluatorTest.java](../../../pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java)::employeeHierarchyDegeneratesToSelfForEveryRelationship | 已复核断言并运行；本轮结果与边界见下方验证记录。 |

## 最近验证

- 时间：2026-10-22 +08:00；交付实现 `68d4f35`、`a07569b`、`88319b2`、`eb930f2`。
- 主 spec SHA256：`f3b29461e38781c925d14a55086fbb1bcc0430f094f09536ac4e24a3e2e51298`。
- 前端：`flutter test --no-pub --reporter expanded` → 2316 通过、0 失败、0 跳过；进程内清空 HTTP(S) 代理，`NO_PROXY=localhost,127.0.0.1,::1`。
- 后端对应认证/权限：`mvnw.cmd -q -Dtest=AuthServiceTest,AuthControllerTest,PermissionEvaluatorTest test` → 23 通过、0 失败、0 跳过。仅对应本轮后端行；不代表数据库或外部模型全套通过。
- 构建：`flutter build web --no-pub -t lib/main_admin.dart --base-href=/admins/` 成功；静态分析无问题。
- 后端全套真实 MySQL：`mvnw.cmd test`，`PANDORA_MYSQL_TEST=true`、`AI_REAL_MODEL_TEST=false` → 778 项中 777 通过、0 失败/错误、1 外部模型人工验收跳过；隔离库与账号已清理。
- 范围：本轮只更新上述变化场景；未受影响的既有条目与有效历史记录保留。完整验证及限制见 [verify.md](../../changes/refine-calendar-time-admin-scope/verify.md)。
