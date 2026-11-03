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

| 评论授权不授予高职位代删 | 本人评论 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::commentsOnlyAuthorMayDeleteEvenForAdministratorsAndFounders | 管理员、创始人和普通可见用户均不能删除他人评论；作者重复删除成功。 |
| 标签定义管理与目标标记分别授权 | 管理与选择分离 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::definitionsAreFounderOnlyAndValidated<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::targetResponsesIncludeFreshOrderedTags | 非创始人（含管理员）定义管理 403；管理员创建者可为进行中任务增标签；历史/关闭任务写入 409。 |

## Current Mapping

### Requirement: 资源后缀覆盖八类资源

#### Scenario: 后缀取值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::parsesEightResourceSuffixes
- Assertion scope: 八个后缀均可解析，audt 仅用于审计读取。

#### Scenario: 既有后缀含义不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::existingResourceMeaningsUnchanged
- Assertion scope: 原七类资源解析/种子不变。

#### Scenario: 审计后缀可解析

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::auditSuffixParsesAndSeedsAdminOnly
- Assertion scope: mng:view:audt 为管理员放行，其他四职位 stp。

### Requirement: 操作审计资源只读且仅管理员可查看

#### Scenario: 管理员读取审计

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::adminUsesMngViewAudt
- Assertion scope: 管理员通过 mng:view:audt 读取；接口日期/分页约束仍执行。

#### Scenario: 非管理员被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::founderAndOtherRolesDeniedByAudt
- Assertion scope: 创始、老总、队长、员工均 403，无行/总数。

#### Scenario: 无审计写入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::audtHasNoWriteResource
- Assertion scope: 只存在 view；无写端点，edit 缺省拦截。

## 组织范围下级定义回归（2026-11-02）

下级定义以 `backend--role-permission` 为准；不再使用职位较低本身作为跨组织授权证据。生产组织查询与任务、日志及附属目标授权由 `OrganizationSubordinateSqliteTest` 覆盖本人负责团队/部门、同部门其他团队与跨部门拒绝、直属员工、多组织并集、组织/关系/账号失效及负责人变更；本人有效任务关联仍保留，不能据此获得审核权。具体测试方法、命令、执行结果和未完成的 MySQL 集成验证见 `openspec/changes/archive/2026-11-02-scope-subordinates-to-owned-organizations/evidence/department-tree-permissions-20261102.md`。历史通过记录不替代本次结果，SQLite 不证明 MySQL 方言或并发锁行为。
