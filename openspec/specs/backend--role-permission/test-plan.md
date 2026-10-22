# backend--role-permission 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。所有新增/变化行在 apply 前均为待复核，不把旧测试通过当作本轮证据。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 管理端登录不按职位拦截 | 员工以有效凭据登录管理端 | 待复核 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::employeeCanLoginToAdminConsole<br>[AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::employeeAdminLoginIsGrantedWithoutPositionGate | 变更覆盖；apply 时运行并核对断言 |
| 管理端登录不按职位拦截 | 职位变化不使管理端会话失效 | 待复核 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::positionChangeDoesNotDenyAdminSession | 变更覆盖；apply 时运行并核对断言 |
| 管理端登录不按职位拦截 | 凭据错误与停用账号仍被拒绝 | 待复核 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::credentialFailuresAreIndistinguishable<br>[AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::loginFailuresLogoutAndDisabledSessions | 变更覆盖；apply 时运行并核对断言 |
| 管理端登录不按职位拦截 | 资源权限矩阵保持不变 | 待复核 | [PermissionEvaluatorTest.java](../../../pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java)::employeeHierarchyDegeneratesToSelfForEveryRelationship | 变更覆盖；apply 时运行并核对断言 |

## 最近验证

- 时间：2026-10-22 +08:00（仅记录）；基线 `74f20ca`，工作区含本轮未提交规格/计划改动。
- 命令与结果：本轮未运行新增或变化后的测试；旧行为基线（日期计算 10 条、创建/日期/准入 22 条）由父代理报告通过，不作为本 change 的新增证据。
- 限制：所有行待 apply 按真实测试运行后再更新状态；未运行不写成通过。
