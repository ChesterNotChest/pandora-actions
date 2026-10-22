# backend--user 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。所有新增/变化行在 apply 前均为待复核，不把旧测试通过当作本轮证据。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 不泄露账号存在性且凭据失败先于准入 | 无枚举入口 | 待复核 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::credentialFailuresAreIndistinguishable<br>[AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::loginFailuresLogoutAndDisabledSessions | 变更覆盖；apply 时运行并核对断言 |
| 不泄露账号存在性且凭据失败先于准入 | 凭据失败先于任何登录规则 | 待复核 | [AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::loginFailuresLogoutAndDisabledSessions | 变更覆盖；apply 时运行并核对断言 |
| 不泄露账号存在性且凭据失败先于准入 | 有效凭据不因职位被额外拒绝 | 待复核 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::employeeCanLoginToAdminConsole<br>[AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::employeeAdminLoginIsGrantedWithoutPositionGate | 变更覆盖；apply 时运行并核对断言 |
| 防护不改变职位、权限矩阵与登录规则 | 矩阵与职位集合不变 | 待复核 | [PermissionEvaluatorTest.java](../../../pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java)::employeeHierarchyDegeneratesToSelfForEveryRelationship | 变更覆盖；apply 时运行并核对断言 |
| 防护不改变职位、权限矩阵与登录规则 | 防护不分职位 | 待复核 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::accountThresholdBlocksCorrectCredentials | 变更覆盖；apply 时运行并核对断言 |
| 首次登录与后续登录使用同一权限来源 | 员工首次登录 | 待复核 | [PermissionEvaluatorTest.java](../../../pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java)::employeeHierarchyDegeneratesToSelfForEveryRelationship | 变更覆盖；apply 时运行并核对断言 |
| 首次登录与后续登录使用同一权限来源 | 伪造客户端职位 | 待复核 | [AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::missingOrForgedCredentialsAreUnauthenticated | 变更覆盖；apply 时运行并核对断言 |

## 最近验证

- 时间：2026-10-22 +08:00（仅记录）；基线 `74f20ca`，工作区含本轮未提交规格/计划改动。
- 命令与结果：本轮未运行新增或变化后的测试；旧行为基线（日期计算 10 条、创建/日期/准入 22 条）由父代理报告通过，不作为本 change 的新增证据。
- 限制：所有行待 apply 按真实测试运行后再更新状态；未运行不写成通过。
