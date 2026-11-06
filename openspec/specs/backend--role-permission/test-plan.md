# backend--role-permission 测试覆盖

规格：[spec.md](spec.md)


## Current Mapping

### Requirement: 管理端登录不按职位拦截

#### Scenario: 员工以有效凭据登录管理端

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::employeeCanLoginToAdminConsole
  - [ ] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::employeeAdminLoginIsGrantedWithoutPositionGate
- Assertion scope: 旧映射待重新核对断言范围。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 职位变化不使管理端会话失效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::positionChangeDoesNotDenyAdminSession
- Assertion scope: 旧映射待重新核对断言范围。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 凭据错误与停用账号仍被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::credentialFailuresAreIndistinguishable
  - [ ] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::loginFailuresLogoutAndDisabledSessions
- Assertion scope: 旧映射待重新核对断言范围。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 资源权限矩阵保持不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::employeeHierarchyDegeneratesToSelfForEveryRelationship
- Assertion scope: 旧映射待重新核对断言范围。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 评论授权不授予高职位代删

#### Scenario: 本人评论

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::commentsOnlyAuthorMayDeleteEvenForAdministratorsAndFounders
- Assertion scope: 管理员、创始人和普通可见用户均不能删除他人评论；作者重复删除成功。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 标签定义管理与目标标记分别授权

#### Scenario: 管理与选择分离

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::definitionsAreFounderOnlyAndValidated
  - [ ] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::targetResponsesIncludeFreshOrderedTags
- Assertion scope: 非创始人（含管理员）定义管理 403；管理员创建者可为进行中任务增标签；历史/关闭任务写入 409。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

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

### Requirement: Web 准入不赋予额外服务权限

#### Scenario: 员工登录与受限服务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::employeeCanLoginToAdminConsole
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::employeeAdminLoginIsGrantedWithoutPositionGate
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionMysqlTest.java::employeeWebAdmissionDoesNotGrantCompanyGoalWrites
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::普通业务权限不足不触发退出管理端
- Assertion scope: 员工有效凭据登录管理端得到签发会话和 `ADMISSION_GRANTED`；HTTP 返回同样结果；员工调用公司目标写权限被 `403`；前端遇到普通业务 `FORBIDDEN` 不清除管理端会话、不误报准入拒绝。
- Coverage note: `RolePermissionMysqlTest` 受 MySQL 条件启用；没有单个端到端测试同时完成“Web 登录 + 调受限服务 + 断言 403”，现有覆盖由登录、权限矩阵和 UI 三组测试组合。design/proposal 所述 Web 任务导航退役没有对应 delta Scenario，本计划不把它算作已覆盖；现有 admin 路由/导航测试可作为后续核对入口。
