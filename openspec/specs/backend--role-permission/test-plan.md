# backend--role-permission Test Plan
Spec: [spec.md](spec.md)
## Current Mapping

### Requirement: 职位权限关系记录两端名称

#### Scenario: 配置记录可解释
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionMysqlTest.java::authoritativeMatrixHasExactlySeventyFiveActiveCellsAndReadOnlyAuditResource
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::替身逐格镜像种子中的任务与团队两列
- Assertion scope: 从 `role_permission` 按 role×operation×resource 读出准则并与期望表逐格比对（有效行数恰 75）；种子 SQL 行解析出的操作段与列值一致，记录可还原为「职位 + 准则/操作/资源」。

#### Scenario: 矩阵格展开为关系记录
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionMysqlTest.java::authoritativeMatrixHasExactlySeventyFiveActiveCellsAndReadOnlyAuditResource
  - [ ] 覆盖缺口：未断言「管理员、用户、看」这条记录的实体字符串恰为 `mng:view:user`（只比对 criterion 枚举与三列取值）
- Assertion scope: `criterion(ADMIN, view, user)` 返回 `mng`，且全矩阵 75 行一一对应，说明每格展开为一条关系记录而非另建表。

### Requirement: 权限实体由三段组成

#### Scenario: 解析一条权限实体
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::parsesOnlyExactActiveTriples
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::既有后缀含义不变
- Assertion scope: criterion×operation×resource 全组合拼接后 `PermissionRule.parse(name).entityName()` 回读相等；非法串（`jrpc`、`delete`、大写、前后空白、缺段、空串、null）一律抛 `IllegalArgumentException`。

### Requirement: 放行准则的语义

#### Scenario: 拦截准则
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::拦截准则：即便是自己的任务或已关联的任务也拒绝
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::criterionSeparatesDirectAndAssociatedUsers
- Assertion scope: 准则为 `stp` 时本人创建的任务与已关联任务均不放行；`allows(employee, stp, ownedBy(employee))` 为 false，关系不改变结论。

#### Scenario: 资源本身关联人准则
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::创建者准则：只认创建者，关联人不因 crt 放行
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::修改部门：部门老总改自己负责的部门被放行
- Assertion scope: `crt` 在 `ownedBy(employee)` 为 true、在仅「关联人」事实上为 false；部门以负责人事实满足 `crt:edit:dept` 时修改放行。

### Requirement: 操作类别只有查看与增改

#### Scenario: 删除是逻辑删除
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::authorizedDeletionRemovesTaskFromDetailAndCollectionWithoutCompletingIt
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::删除团队：置为停用，不做物理删除
- Assertion scope: 删除后实体 `isDisabled()` 为 true、状态与完成时间未被改写，详情转 NOT_FOUND 且集合为空；团队删除同样只置停用，记录仍在库中。

### Requirement: 资源后缀覆盖八类资源

#### Scenario: 后缀取值
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::八个资源后缀均可解析，audt 仅用于审计读取
- Assertion scope: `PermissionResource` 恰为 8 个枚举（含 `audt`），逐值 `parse("stp:view:<suffix>")` 回读 resource 且 operation 为 `view`。

#### Scenario: 既有后缀含义不变
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::既有后缀含义不变
- Assertion scope: `parse("hie:edit:task")` 与 `parse("slf:edit:jrnl")` 等于对应三段 `PermissionRule`，`entityName` 归一后不变。

#### Scenario: 审计后缀可解析
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::audt 种子只让管理员完全放行
- Assertion scope: `parse("mng:view:audt")` 得到 `mng`/`view`/`audt`；`V33__audit_permission.sql` 的种子行全部为 `audt`+`view`，且仅 ADMIN 取 `mng`。

### Requirement: 无下级时「自己或下级」退化为「自己」

#### Scenario: 员工行的退化
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::employeeHierarchyDegeneratesToSelfForEveryRelationship
- Assertion scope: 对 `ownedBy(employee)`、`ownedBy(peer)`、`lead+[employee]`、`null+[peer]` 四组事实，员工的 `hie` 结果与 `slf` 逐一相等。

### Requirement: 权限配置以职位与权限实体的对应关系存储

#### Scenario: 权限来源唯一
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskMergeCompositionMysqlTest.java::外部授权表失权：API 读前按当前用户重算，关系置失效并清顺序；恢复权限不自动复活
- Assertion scope: 直接改 `role_permission` 即改变判定：无权关系被置失效并清顺序，恢复权限不自动复活，放行结论来自配置表而非代码分支。

### Requirement: 权限矩阵决定放行结果

#### Scenario: 权限配置保留权威矩阵
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionMysqlTest.java::authoritativeMatrixHasExactlySeventyFiveActiveCellsAndReadOnlyAuditResource
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::替身逐格镜像种子中的任务与团队两列
  - [ ] 覆盖缺口：替身矩阵只比对 task/team 两列，`user`/`jrnl`/`dept`/`airp`/`goal`/`audt` 六列与种子漂移无断言
- Assertion scope: 全 40 格（5 职位×8 资源×2 操作）准则逐格等于权威表，有效行数为 75；替身仅对 task/team 共 20 格与 V2 种子对齐。

#### Scenario: 员工修改他人创建的任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::创建者准则：只认创建者，关联人不因 crt 放行
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::employeeCannotDeleteAnotherCreatorsTask
- Assertion scope: 员工对他人创建的任务 `crt` 判定为 false（被关联也不放行）；删除他人任务得 FORBIDDEN 且记录未停用。

#### Scenario: 管理端可增改部门
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::创建部门：管理员放行，并返回负责人姓名
  - [ ] 覆盖缺口：无「管理员修改部门成功」用例，修改路径只有 修改部门：管理员遇不存在部门返回 404 的失败断言
- Assertion scope: 新增路径断言管理员放行并回传负责人姓名；修改路径未断言管理员 200 与落库效果，矩阵 `mng:edit:dept` 的「改」侧无正向证据。

#### Scenario: 员工不能增改团队
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：员工被拦截
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：员工基准无权时先 FORBIDDEN，不读部门
- Assertion scope: 员工创建/修改团队均在读取部门或团队之前返回 FORBIDDEN（矩阵 `stp`），目标仓储零调用。

### Requirement: 校验顺序为字段、基准资格、目标引用

#### Scenario: 字段非法与无权并存
- Test/check:
  - [ ] 覆盖缺口：VALIDATION_FAILED 用例（TeamServiceTest.java::创建团队：缺少所属部门时拒绝，并指明字段、UserDepartmentServiceTest.java::新增：缺少标识时指明字段，不写入）均由有权操作者提交，缺「无权操作者 + 字段非法 ⇒ 400 且不读目标」的组合断言
- Assertion scope: 现有断言只证明字段校验先于目标读取，未证明字段校验先于基准授权，`VALIDATION_FAILED` 优先于 `FORBIDDEN` 的顺序无直接证据。

#### Scenario: 基准无权且目标不存在
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：员工基准无权时先 FORBIDDEN，不读部门
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::团队长遇不存在团队先 FORBIDDEN，不泄露 404
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::修改部门：部门老总遇不存在部门先 FORBIDDEN
- Assertion scope: 上述用例对不存在的目标返回 FORBIDDEN（而非 404），并断言未发起目标查询，目标存在性不泄露。

#### Scenario: 管理员目标不存在
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::修改部门：管理员遇不存在部门返回 404
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::管理员遇不存在团队返回 NOT_FOUND
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::missingTaskIsNotReportedAsSuccessfulDeletion
- Assertion scope: 无条件授权成立时缺失目标返回 404/NOT_FOUND，且不产生任何写入。

### Requirement: 同一职位资源操作只对应一个准则

#### Scenario: 重复配置
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionMysqlTest.java::repeatedConfigurationIsIdempotentAndConflictingCriterionCannotOverwrite
- Assertion scope: 对 ADMIN `mng:view:goal` 连续两次 `configure` 后该行 id 不变、实体名仍为 `mng:view:goal`，只保留一条关系。

#### Scenario: 冲突配置
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionMysqlTest.java::repeatedConfigurationIsIdempotentAndConflictingCriterionCannotOverwrite
- Assertion scope: 再配 `stp:view:goal` 抛 409 `STATE_CONFLICT`，原行 id 与 `permission_entity_name` 均未被覆盖。

### Requirement: 权限判定使用调用模块提供的资源事实

#### Scenario: 任务关联参与本人判定
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::slf 的关联人一侧只认自己，同级或他人的关联不放行
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::失效关联不参与任何放行：disabled 的关系等同不存在
- Assertion scope: `slf` 仅当关联事实包含本人时放行，同级或他人的关联不放行；`disabled` 关系等同不存在；`crt` 仍只比较任务创建者。

#### Scenario: 部门老总修改本部门
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::修改部门：部门老总改自己负责的部门被放行
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::创建部门：部门老总即便有增改准则也不被放行
- Assertion scope: 同一 `crt:edit:dept` 配置下，负责人改本部门放行、创建部门仍被拒，业务前提不被合并的 `edit` 绕过。

### Requirement: 权限不足的拒绝不通过错误细节枚举无权对象

#### Scenario: 无权不枚举对象
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::无权查看他人任务：与不存在区分，且文案不透露任务内容
  - [X] pandora_server/src/com/pandora/server/tests/AuditFailureMysqlTest.java::failureReasonsAreStableAndSafe
  - [ ] 覆盖缺口：无「对多个对象逐个提交同一无权操作、断言返回完全一致」的枚举断言
- Assertion scope: 单对象处 FORBIDDEN 与 NOT_FOUND 不同且 message 不含任务名；失败审计 reason 固定为「无权限执行此操作」，不含异常或 SQL 细节。

#### Scenario: 认证与授权可区分
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionMysqlTest.java::defaultIdentityAdapterRejectsProtectedHttpEvenWithClaimedIdentity
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::无权限：403 且 code 为 FORBIDDEN，与不存在可区分
  - [ ] 覆盖缺口：两个 code 分散在不同用例，没有同一操作下「无效凭据 vs 有效凭据无权」的成对断言
- Assertion scope: 伪造 Bearer/X-Role 头访问受保护路径得 401 `UNAUTHENTICATED`；有效凭据但无权得 403 `FORBIDDEN`，两者 code 不同且与不存在可区分。

#### Scenario: 集合只含放行对象
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::集合读取：无权对象不入集合，总数按收窄后的范围给出
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：任务列表、详情与审核按组织范围放行或拒绝
- Assertion scope: 列表 items 只含放行对象且 total 按收窄范围给出；端到端用例将实际 id 集合与预期 creator 集合整体比对，未逐对象返回错误明细。

### Requirement: 下级依职位层级判定

#### Scenario: 职位较低且不在同一团队
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::departmentIncludesDirectAndBothTeamMembersButNotOtherDepartment
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：生产 UserFactsAdapter 精确解析三类组织范围
- Assertion scope: 部门老总 `subordinateIds` 含直属与两队成员 `{4,5,6,7,8}`，排除他部门 `9`，并对这些目标逐个验证 view/审核/日历范围；生产适配器解析结果一致。

#### Scenario: 团队长只管理本人团队员工
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::teamLeadExcludesOtherTeamEvenInSameDepartment
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：生产 UserFactsAdapter 精确解析三类组织范围
- Assertion scope: 团队长下级集合恰为 `{5}`，同部门他团队 `7` 不可查看、不可审核；职位较低本身与同部门归属均不产生授权。

#### Scenario: 多组织与失效关系
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::multipleDepartmentsAreUnionAndRevokedRelationsDoNotAuthorize
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::leadershipMembershipAndStatusChangesRevokeImmediately
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：组织外关联或撤销关系时详情可读但 reviewEligible=false
- Assertion scope: 负责多部门时下级取并集，成员停用、用户停用、团队停用、换负责人后立即失去下级资格；端到端撤关系后详情可读但 `reviewEligible=false`。

#### Scenario: 同级不算下级
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::hierarchyRequiresScopedFactsAndDoesNotIncludePeers
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：任务列表、详情与审核按组织范围放行或拒绝
- Assertion scope: `strictlyHigher` 全职位组合中 ADMIN 与 FOUNDER 互不为 true；端到端 founder 审 admin 任务、admin 审 founder 任务均被拒。

### Requirement: 组织归属不得包含高于组织层级的人员

#### Scenario: 部门老总不能成为团队成员或负责人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::团队成员职位上限为团队长：高位目标400且零写，低职位允许
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
- Assertion scope: 把高位目标加为团队成员返回 400 且零写入（低职位允许）；把非团队长（含部门老总）任命为负责人被拒并零写。

#### Scenario: 创始人不能被纳入部门
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentServiceTest.java::新增：部门成员职位上限为部门老总，高位目标400且零写，低职位允许
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::highLevelTargetsReturn400AndDepartmentHeadKeepsOwnScope
- Assertion scope: 管理员/创始人作为部门成员目标返回 400 且零写；集成测试确认高位目标 400 后部门老总负责范围不变，全局权限不构成合法归属。

#### Scenario: 部门负责人职位必须对应
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::创建部门：非部门老总不能作为负责人，失败零写
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::修改部门：非部门老总不能作为负责人，失败零写
- Assertion scope: 创建与修改把团队长/员工/管理员设为部门负责人均返回 400 且负责人字段不写入，空负责人仍允许。

#### Scenario: 团队负责人职位必须对应
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：非团队长不能作为负责人，失败零写
- Assertion scope: 创建/修改指定员工、部门老总或管理员为团队负责人均 400 且零写入，只有团队长可担任。

#### Scenario: 合法层级仍须有操作权限
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::团队长不能维护其他负责人所负责的团队，即使同部门
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长不能修改其他团队
- Assertion scope: 目标人员层级合法（员工）时，团队长对被他人负责的团队仍得 FORBIDDEN，组织范围独立于层级上限。

### Requirement: 用户权限不约束系统报告生成

#### Scenario: 系统自动生成
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalReportBoundaryTest.java::saveReturnsBeforeModelAndOriginalIsAlreadyCommitted
  - [X] pandora_server/src/com/pandora/server/tests/JournalReportBoundaryTest.java::submitRunsOutsideOriginalTransactionAndFailureIsContained
- Assertion scope: 员工保存日志得 200、`saved=true`、`generation.accepted=true` 且原文已提交；生成在事务外投递，抛异常或队列拒绝仍保持原文落库。

#### Scenario: 用户直接增改
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/InsightServiceTest.java::报告只能由系统生成：写入只经端口，接口层没有通用增改入口
  - [X] pandora_server/src/com/pandora/server/tests/AIReportControllerTest.java::重试端点没有持有者或日期参数，查询参数不能改写目标
  - [ ] 覆盖缺口：无「用户自行指定报告内容增改报告被 airp edit=stp 拒绝并返回 FORBIDDEN」的断言
- Assertion scope: 结构层断言报告写入只经端口、Controller 无通用增改入口，重试端点不接受可改写目标的参数；`airp` 的 `stp` 仅在种子层被断言。

### Requirement: 任务审核资格独立核验上级关系

#### Scenario: 队长审核员工任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：任务列表、详情与审核按组织范围放行或拒绝
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::teamLeadExcludesOtherTeamEvenInSameDepartment
- Assertion scope: teamLead1 对本人团队成员创建的任务审核放行；teamLead2 对他团队成员任务及 teamLead1 对他队任务均 403，关联与编辑权不绕过。

#### Scenario: 部门老总只审核本部门下级任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：任务列表、详情与审核按组织范围放行或拒绝
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：组织外关联或撤销关系时详情可读但 reviewEligible=false
- Assertion scope: deptHead1 审本部门下级放行、deptHead2 越界任务 403；`reviewEligible` 按当前组织事实复核为 false。

#### Scenario: 关联上级但操作者同级
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::关联人不因关联获得审核资格
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::同级不可审核：管理员审不了创始人创建的任务，完全放行不由审核资格绕过
- Assertion scope: 仅被列为关联人不产生审核资格（`canReview` 为 false），同级请求审核被拒，关联事实不改变结论。

#### Scenario: 管理员审核创始人任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::管理员与创始人同级：管理员审不了创始人创建的任务，即便其增改是完全放行
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::真实 MySQL：任务列表、详情与审核按组织范围放行或拒绝
- Assertion scope: 管理员对创始人创建任务审核被拒，即使 `mng:edit:task` 完全放行；端到端 `assertReviewForbidden(admin, founder 任务)` 同结论。

### Requirement: 日志条资源停用但保留历史数据

#### Scenario: 历史资源不能恢复业务入口
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionMysqlTest.java::legacyResourceRemainsStoredButCannotBeConfiguredOrEvaluated
- Assertion scope: `jrpc` 行仍以 `disabled=true` 保留（计数为 1）；`configure("mng:view:jrpc")` 返回 400，`PermissionResource.valueOf("jrpc")` 抛 `IllegalArgumentException`，不可恢复为活动资源。

### Requirement: 评论授权不授予高职位代删

#### Scenario: 本人评论
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::commentsRemainReadableAndHaveNoDeletionEndpointForAnyRole
  - [X] pandora_server/src/com/pandora/server/tests/CommentAppendOnlyContractTest.java::controllerServiceRepositoryAndEntityDoNotExposeDeletionOrRestoreCapabilities
- Assertion scope: 评论可读可发，但作者、管理员、创始人的 DELETE 均 404 且无 `canDelete` 能力；契约测试确认 Controller/Service/Repository/Entity 与旧路由均无删除或恢复方法。

### Requirement: 标签定义管理与目标标记分别授权

#### Scenario: 管理与选择分离
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::definitionsAreFounderOnlyAndValidated
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::targetResponsesIncludeFreshOrderedTags
  - [X] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::selectedRejectsActorWithoutTargetViewPermission
- Assertion scope: 非创始人（含管理员）标签 create/edit/delete 全 403，创始人可建；管理员为目标创建者时可给进行中任务增标签，详情与列表 tags 同步反映且按选择顺序返回。`selectedRejectsActorWithoutTargetViewPermission` 补选择侧的拒绝分支：员工对日志目标没有查看权时读取已选标签返回 `FORBIDDEN`/403，且不读取标签仓储，证明“读取已选标签继承目标查看权限”与标签定义管理权限相互独立。该用例的 Mock 范围为：`RolePermissionRepository` 返回员工 `hie:view:jrnl`、`UserFactsPort` 返回日志创建人且下属集合为空、`EntityManager` 返回目标日志；`TargetAccess`/`JournalAccess` 使用真实权限判定，标签仓储为 Mock 并断言零交互。该用例不验证管理员可增删标签的正向路径，正向路径由上述 MySQL 用例覆盖；也不以 HTTP 状态码为断言对象。

### Requirement: 管理端登录不按职位拦截

#### Scenario: 员工以有效凭据登录管理端
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::员工以有效凭据登录管理端：签发管理端会话且准入通过
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::员工以正确凭据登录管理端：签发管理端会话与准入通过
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::employeeCanLoginToAdminConsole
- Assertion scope: 员工凭据登录管理端返回成功会话且准入结论为通过，响应中不出现职位不足的拒绝。

#### Scenario: 职位变化不使管理端会话失效
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::职位变化不使管理端会话失效，资源仍按当前职位判定
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::有效凭据不因职位而拒绝；职位变化后管理端会话仍有效
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::positionChangeDoesNotDenyAdminSession
- Assertion scope: 改职位后同一管理端会话仍通过准入，资源判定改用变化后的当前职位矩阵结果。服务层同时验证 currentActorId 仍返回同一人，currentSession 返回当前员工职位。

#### Scenario: 凭据错误与停用账号仍被拒绝
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::账号不存在、口令错误、账号停用：同一 code、状态与文案
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::管理端登录的未知账号、错误密码与停用账号统一 401
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::credentialFailuresAreIndistinguishable
- Assertion scope: 未知账号、错密码、停用账号三种失败返回同一 code/状态/文案（401），不签发会话，文案不泄露账号是否存在。

#### Scenario: 资源权限矩阵保持不变
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::employeeCannotDeleteAnotherCreatorsTask
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionMysqlTest.java::employeeWebAdmissionDoesNotGrantCompanyGoalWrites
  - [ ] 覆盖缺口：无「持管理端会话的员工修改他人任务被 403」的单用例（现为服务层直接判定，未携会话）
- Assertion scope: 员工删除他人任务得 FORBIDDEN 且未停用；员工 Web 准入下 `require(edit, goal)` 仍抛 403，登录成功不扩大资源权限。

### Requirement: Web 准入不赋予额外服务权限

#### Scenario: 员工登录与受限服务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::员工端登录与 me：统一响应体、令牌与身份字段
  - [X] pandora_server/src/com/pandora/server/tests/RolePermissionMysqlTest.java::employeeWebAdmissionDoesNotGrantCompanyGoalWrites
  - [ ] 覆盖缺口：没有单用例同时完成「登录 Web + 调受限服务 + 断言 403」
- Assertion scope: 员工登录返回统一响应体、令牌与身份字段；受限写入 `require(edit, goal)` 抛 403，两段分属不同用例。

### Requirement: 操作审计资源只读且仅管理员可查看

#### Scenario: 管理员读取审计
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::adminUsesMngViewAudt
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::invalidDateRangeAndUnknownFilterReturn400
- Assertion scope: 管理员请求 `/api/audit-logs` 得 200、items 精确命中筛选且 page/size 为 0/20；接口自身的日期区间、action/targetType、size/page 约束仍返回 400 VALIDATION_FAILED 并指明字段。

#### Scenario: 非管理员被拒
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::founderAndOtherRolesDeniedByAudt
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::nonAdminGetsForbiddenWithoutTotal
- Assertion scope: FOUNDER/DEPARTMENT_HEAD/TEAM_LEAD/EMPLOYEE 一律 403 `FORBIDDEN`，`data` 为空且 `data.total` 不存在，无记录数泄露。

#### Scenario: 无审计写入口
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::audtHasNoWriteResource
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogApiTest.java::noMutationEndpointIsExposed
- Assertion scope: `audt` 只有 `view` 资源、未配置 `edit`（缺省拦截），接口层不存在任何增改或删除审计的变更端点。
## 缺口汇总
1. `mng:view:user` 的实体字符串未被断言：矩阵用例只比对 criterion 枚举与三列取值，未验证记录两端名称的拼接形式。
2. 替身矩阵仅比对 `task`/`team` 两列：`FakePermissionCriteria`/`MatrixRolePermissions` 手抄的 `user`、`jrnl`、`dept`、`airp`、`goal`、`audt` 六列与 `V2__role_permissions.sql`、`V33__audit_permission.sql` 漂移无断言。
3. 管理员修改部门的成功路径缺失：只有 `修改部门：管理员遇不存在部门返回 404`，`mng:edit:dept` 的「改」侧无正向用例。
4. 「字段非法 + 无权」组合缺失：现有 `VALIDATION_FAILED` 用例均由有权操作者提交，未证明字段校验先于基准授权且不读目标。
5. 无权拒绝的多对象一致性缺失：无「对多个对象逐个提交同一无权操作、断言结果完全一致」的枚举断言。
6. `UNAUTHENTICATED` 与 `FORBIDDEN` 无成对断言：两个 code 分属不同用例，同一请求下「无效凭据 vs 有效凭据无权」无对照。
7. `airp` 用户直接增改报告被 `FORBIDDEN` 拦截的断言缺失：`stp` 只在种子层与结构层被证明。
8. 「管理端会话 + 修改他人任务被拒」与「登录 Web + 调用受限服务 + 403」两条端到端链路均无单用例覆盖。
9. 定位符维护风险：`RolePermissionMysqlTest`、`PermissionEvaluatorTest`、`AuditLogApiTest`、`AnnotationMysqlTest`、`OrganizationAccessEndToEndMysqlTest`、`OrganizationSubordinateSqliteTest` 无 `@DisplayName`，只能引用方法名，改名后本文件引用会失效。
