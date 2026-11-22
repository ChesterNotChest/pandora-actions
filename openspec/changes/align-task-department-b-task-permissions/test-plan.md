# Test Plan

## backend--role-permission

### Requirement: 放行准则的语义

#### Scenario: 拦截准则
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::hieSlfSemantics
- Assertion scope: 计划断言：该操作一律被拒绝，不因该用户与资源的关系而放行

#### Scenario: 资源本身关联人准则
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::taskEditResponsibleOnly
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderRenamesOwnTeam
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::teamLeaderCannotUpdateOtherTeam
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadUpdatesOwnDepartment
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadCannotUpdateOthersDepartment
- Assertion scope: 计划断言：只比较该表规定的资源本身关联人；任务比较当前负责人而非历史创建人，部门与团队比较负责人，组织树只提供当前有效负责人事实

### Requirement: 权限矩阵决定放行结果

#### Scenario: 权限配置保留权威矩阵
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::fakeMatrixMirrorsSeedForTaskAndTeam
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::v50UpdatesExactlyTenTaskCellsAndLeavesNonTaskRowsUntouched
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::taskMatrixAndResponsibleEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::taskMatrixStpAndMissingDenyEvenOwner
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::viewScopeValidatesCrtSlfAffiliationAndRootWithoutDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::taskMatrixGatesServiceCreateAndList
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::matrixScopeSingleAndSqlStayInLockstep
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::realRolePermissionRowsDriveTaskPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::currentV50TaskMatrixIsHieForViewAndSlfForEditOnAllFiveRoles
- Assertion scope: 计划断言：放行准则与下表一致（完全放行 = `mng`，自己或下级 = `hie`，自己 = `slf`，创建者 = `crt`，拦截 = `stp`）

#### Scenario: 员工修改他人创建的任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::taskEditResponsibleOnly
  - [X] pandora_server/src/com/pandora/server/tests/PermissionMatrixSeedTest.java::taskMatrixAndResponsibleEdit
- Assertion scope: 计划断言：系统拦截该操作；关联事实、更高职位、历史创建人或部门组织锚点本身都不授予编辑权

#### Scenario: 管理端可增改部门
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::adminCreatesDepartment
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::departmentHeadUpdatesOwnDepartment
- Assertion scope: 计划断言：系统放行；归档部门只读，不因完全放行准则获得编辑权
- Coverage note: adminCreatesDepartment / departmentHeadUpdatesOwnDepartment 只覆盖未归档部门创建/更新成功；现有测试未直接断言归档部门只读且不因完全放行准则获得编辑权。

#### Scenario: 员工不能增改团队
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::staffCannotCreateTeam
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::employeeCannotUpdateTeam
- Assertion scope: 计划断言：系统按团队增改的拦截配置拒绝该操作

### Requirement: hier 由组织树锚点向上命中

#### Scenario: 职位较低且不在同一团队
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：该员工仍是下级；其他部门的员工不是下级

#### Scenario: 团队长只管理本人团队员工
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
- Assertion scope: 计划断言：只有本人负责团队内具有有效成员关系的员工算下级；同部门或单纯职位较低不构成授权

#### Scenario: 多组织与失效关系
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：下级只按当前有效结构树判定，不保留曾隶属的多个组织，也不因曾经可见保留资格

#### Scenario: 同级不算下级
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：二者同级，不互为下级；同等层级之间不能仅凭职位数值产生 hier 路径

#### Scenario: 人员锚点自身及上级命中
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：命中该员工本人及其实际有效结构树祖先；是否经过团队、部门节点由其真实归属决定，不为候选池或部门直属成员虚构团队路径，不命中无关分支

#### Scenario: 部门直属成员的上级集合
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：上级集合仅包含 D 的有效部门负责人及创始人、管理员；D 下各团队负责人、其他部门负责人和普通同事均不在该集合

#### Scenario: 候选池成员的上级集合
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：该人员具有顶层直属成员锚点，上级集合仅包含创始人和管理员；任何部门负责人、团队负责人均不在该集合；本人仍可按人员锚点自身命中，离职人员不得以空归属取得该路径

#### Scenario: 团队成员上级集合与部门定位等价
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
- Assertion scope: 计划断言：上级集合仅包含 T 的有效团队负责人、D 的有效部门负责人及创始人、管理员；按 T 所属部门或员工所属部门定位得到完全相同的集合；其他团队负责人和无关分支不命中

#### Scenario: 组织锚点命中负责人与上级
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：D 锚点命中 D 的当前有效负责人、创始人与管理员；T 锚点命中 T 的当前有效负责人及其上方的 D 负责人、创始人与管理员；均不命中普通成员或无关分支负责人

#### Scenario: 根同级人员锚点不互为上级
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：创始人路径不命中同级管理员，管理员路径也不命中同级创始人；以部门节点为锚点时二人都命中

#### Scenario: 负责人槽位位置不改变路径
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：hier 仍按该槽位事实与用户实际归属判定，不因 UI 位置、目录可见性或缓存改变路径
- Coverage note: 有有效负责人槽/组织锚点覆盖，但没有 UI 位置或目录可见性变化的直接断言。

#### Scenario: 权限组与职位枚举不产生路径
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::anchorHierMatrix
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::rootPeerAndDepartmentAnchor
- Assertion scope: 计划断言：不因职位数值、权限组名称或部门目录可见性取得 hier；不新增第二棵权限树或缓存授权图
- Coverage note: rootPeerAndDepartmentAnchor 末尾把 dept10 负责人改为 DIRECT（仍为 EMPLOYEE）后实际负责人槽命中；旧 DEPT_HEAD 虽 Role 未变但不再 personAnchorHit，已证明职位名称/枚举等级本身不授 hier。部门目录 UI 可见性/第二权限树未单独构造，保留该部分 partial。

### Requirement: 任务审核资格独立核验当前审核人

#### Scenario: 队长审核员工任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
- Assertion scope: 计划断言：可按下级资格审核；同部门其他团队或其他部门员工的任务拒绝审核

#### Scenario: 部门老总只审核本部门下级任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::uniqueCurrentReviewerAndSelfReview
- Assertion scope: 计划断言：当前负责人须归属本人负责的有效部门；其他部门负责人被拒绝，实际审核仍复核任务状态

#### Scenario: 关联上级但操作者同级
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::peersCannotReviewEachOther
- Assertion scope: 计划断言：因其不是当前审核人而拒绝审核，关联事实不改变结论

#### Scenario: 管理员审核创始人任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::peersCannotReviewEachOther
- Assertion scope: 计划断言：因审核人解析不允许而拒绝，不以完全放行的一般编辑配置绕过资格

#### Scenario: 旧审核人不是当前审核人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 计划断言：按当前审核人拒绝，任务状态与旧处理记录不变，不因历史收件关系放行

#### Scenario: 多重身份当前审核人可审核
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::uniqueCurrentReviewerAndSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelCreatesInProgress
- Assertion scope: 计划断言：按当前审核人身份允许审核，不因关联人/历史创建人/根身份条款否决；仍须通过任务查看和状态校验

### Requirement: 权限判断接口只读且单资源与集合同源

#### Scenario: 单资源与集合一致
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::singleSetParity
- Assertion scope: 计划断言：使用同一有效负责人/关联人人员锚点与部门组织锚点并集，单资源为 true 当且仅当该任务属于集合，分页 total 不因调用方向不同而改变

#### Scenario: 纯判断不写数据
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationReadOnlyNoRepairMysqlTest.java::readOnlyNoRepair
- Assertion scope: 计划断言：任务、负责人、关联、通知、用户、部门与团队数据均不变，不产生顺延、收件关系或审计副作用；非法负责人只安全拒绝/明确报错
- Coverage note: OrganizationReadOnlyNoRepairMysqlTest::readOnlyNoRepair 真实 MySQL 回归对 task/task_user/notification/notification_user/app_user/department/team/business_audit_log/task_version/role_permission 十张表做前后全行全列快照，覆盖有效/离职/跨部门 owner、真实 permission/tree/matrix/currentReviewer/list；通知服务仍为 C 边界 mock，非完整 A/C app 链。

#### Scenario: 两类锚点调用同一 hier 原语
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::hieSlfSemantics
  - [X] python -c "from pathlib import Path; t=Path('pandora_server/src/com/pandora/server/services/TaskPermission.java').read_text(encoding='utf-8'); e=Path('pandora_server/src/com/pandora/server/services/PermissionEvaluator.java').read_text(encoding='utf-8'); x=Path('pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java').read_text(encoding='utf-8'); v=t.split('public boolean canView',1)[1].split('public boolean isCurrentResponsible',1)[0]; a=e.split('public static boolean allows',1)[1].split('public static boolean canAudit',1)[0]; assert 'departmentAnchorHit' in v and 'personAnchorHit' in v; assert 'case hie -> anchorOrSelf' in a and 'anchorHit.test(actor.id(), anchor.id())' in e and 'Role' not in a; assert 'hieSlfSemantics' in x and 'PermissionCriterion.hie' in x; print('static anchor contract OK')"
- Assertion scope: 计划断言：两者命中同一组织结构树原语；不出现 task 专属“创始人/老总直接允许”分支，也不以部门目录查看权冒充任务 hier

#### Scenario: 脏数据读取不修复
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::singleSetParity
- Assertion scope: 计划断言：返回安全拒绝或明确异常，不自动写负责人、部门、槽位、关系或通知；修复必须走显式组织事实修正/迁移

#### Scenario: 已完成失效负责人不阻断有效锚点
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::completedHistoricalResponsibleUsesCurrentVisibility
- Assertion scope: 计划断言：已完成负责人历史事实不被判脏数据，按既有锚点并集计算查看；失效负责人及其新上级不由该人员锚点获权；读取不改负责人

## backend--tag-target

### Requirement: 标记写入遵循目标的完整编辑资格

#### Scenario: 查看不等于标记资格
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagMaintenanceUsesCurrentResponsibleAndFreezesCompleted
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
- Assertion scope: 计划断言：不改变关系；权限不足返回 `FORBIDDEN`，业务状态或窗口不允许返回 `STATE_CONFLICT`

#### Scenario: 待关闭任务不可修改标签
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::toBeClosedTagWriteRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::toBeClosedTagWriteRejectsAndKeepsRelations
- Assertion scope: 计划断言：返回 `STATE_CONFLICT`，标签关系、任务内容、关联人与状态均不变

#### Scenario: 日志正文与标签使用相同修改窗口
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationJournalTagBoundaryTest.java::journalEditWindowHasInclusiveStartAndExclusiveEnd
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::backfilledHistoryStaysEditableWithinWindow
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingJournalTagsDoesNotReopenTaskReview
- Assertion scope: 计划断言：可添加或移除标签；仅有查看权限时只能阅读标签；越过窗口后与正文一起变为只读

#### Scenario: 当天日志正文与标签使用同一编辑状态
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::todayJournalReadOnlyCanReadExistingTags
  - [X] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::expiredJournalTagWriteConflictsAndKeepsReadableTags
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
- Assertion scope: 计划断言：标签资格返回 false，写接口返回 `FORBIDDEN`，但用户仍可读取已有标签

#### Scenario: 刚补写的日志在窗口内仍可加标签
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::backfilledHistoryStaysEditableWithinWindow
  - [X] pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java::backfilledJournalStaysEditableWithinWindow
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged
- Assertion scope: 计划断言：资格接口按创建时刻返回 true，写接口允许写入；越过窗口后两者一起失效，关系保持不变

#### Scenario: 跨业务日仍在创建窗口内可写
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::backfillYesterdayAndDayBeforeCreatesOnceThenEditable
  - [X] pandora_server/src/com/pandora/server/tests/JournalRecentEditTest.java::updateAcrossMidnightWithinWindowSucceeds
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged
- Assertion scope: 计划断言：标签写入按创建时刻复核仍被允许，标记关系正常写入；超过 24 小时后按窗口拒绝，已有标签与正文不变

#### Scenario: 创建任务时随请求建立首次关系
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::createWithInitialTagsKeepsOrderAndExposesTags
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered
  - [X] pandora_server/src/com/pandora/server/tests/TaskInitialTagTest.java::initialTagsCannotBypassTaskCreatePermission
- Assertion scope: 计划断言：任务与有序标记关系在同一事务内建立，不需要任务先取得 id 再调用普通标记接口；所选标签不扩大创建权限

#### Scenario: 任务标签实际变化触发重判
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::tagEditOnNoReviewCreatorStaysInProgress
- Assertion scope: 计划断言：标签关系写入成功，任务即时通过并产生审核通过结果；操作者不是当前审核人时按编辑重判进入待审核，原文、关联人与 AI 报告不变
- Coverage note: editingTagsReopensReview 直接断言状态、标签及 name/detail/start/end；tagEditOnNoReviewCreatorStaysInProgress 断言状态与标签。未观察关联人、AI 报告保持不变，现有 locator 不声称覆盖该 THEN。

#### Scenario: 任务标签原样重放不触发重判
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
- Assertion scope: 计划断言：按幂等成功处理，不触发任务重新判定，任务状态保持不变

#### Scenario: 日志标签不触发任务状态
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingJournalTagsDoesNotReopenTaskReview
- Assertion scope: 计划断言：只改变日志—标签关系，不改变任何任务状态，也不触发任务审核

#### Scenario: 标签重判按锁内当前状态判定
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::todayJournalReadOnlyCanReadExistingTags
  - [X] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::expiredJournalTagWriteConflictsAndKeepsReadableTags
  - [X] pandora_server/src/com/pandora/server/tests/TaskEditReviewMysqlTest.java::editingTagsReopensReview
- Assertion scope: 计划断言：按锁内当前状态判定：任务已不可编辑则返回 `STATE_CONFLICT`；任务仍为进行中则按当前任务负责人和实际操作者是否为当前审核人重判；不再按创建者职位或历史身份判定

#### Scenario: 标签重判条件更新失败整体回滚
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackTagsAndAudit
- Assertion scope: 计划断言：整次标签写入返回 `STATE_CONFLICT`，标签关系与同事务成功审计回滚，不留下半写；失败审计仍按 `backend--admin-audit-log` 的独立事务合同追加

## backend--task

### Requirement: 任务独立删除字段与接口完整退役

#### Scenario: 新迁移直接移除任务删除列
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskDisabledColumnIsRetired
- Assertion scope: 计划断言：`task.disabled` 不存在，任务主键、状态、完成时间、负责人及关系保留；不新增替代删除字段，也不改写已执行迁移

#### Scenario: 任务实体与仓储无删除标记依赖
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::taskQueriesHaveNoDisabledPredicate
- Assertion scope: 计划断言：不存在任务 `disabled` 字段、`disable()`/`isDisabled()`、任务表删除标记谓词或 `findByIdAndDisabledFalse*` 方法；已完成任务按当前权限和状态筛选读取

#### Scenario: 独立删除接口与客户端同时移除
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::taskDeleteSurfaceIsRetired
- Assertion scope: 计划断言：不注册任务 DELETE 操作，不存在 TaskService.disable 或客户端独立删除方法；旧请求不能执行成功或转接验收，任务与关联保持不变

#### Scenario: 完成不执行删除级联
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 计划断言：任务删除专用的 `disableTaskRelationsForTask` 调用链及 `TASK_DISABLE` 发布路径已移除，不设置 `task_user.disabled` 或清空 `display_order`；负责人固定、任务和关联保留，其他业务的关联失效按原合同保留

#### Scenario: 测试及种子不恢复旧删除能力
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::currentFixturesDoNotRestoreTaskDisabled
- Assertion scope: 计划断言：当前任务模型不定义或读取 `task.disabled`，不保留“已完成后删除成功、关联失效或任务消失”的成功断言；已完成不可编辑及任务完成保留关系的测试按本轮合同设计

### Requirement: 显式个人排序先于分页

#### Scenario: 跨页置顶与过滤
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPinTest.java::filteredPagination
- Assertion scope: 计划断言：符合全部筛选的置顶任务出现在未置顶任务之前，组内原四键稳定；不符合筛选或失权或不满足状态条件的任务不返回，total与分页不重不漏

#### Scenario: 其他视图不变
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPinTest.java::otherViewsUnchanged
- Assertion scope: 计划断言：原四键与原授权集合不受A置顶影响，不伪造其他用户置顶状态；个人十大任务的顺序不变

### Requirement: 任务集合按目标人员有效关联过滤

#### Scenario: 上级查看目标人员的月任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::supervisorReadsTargetMonthlyTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::creatorWithoutAssignmentIsExcluded
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::targetWithNoTasksReturnsEmptyPage
- Assertion scope: 计划断言：只返回员工A有效关联且查看者本来可见的任务，分页与 total 同源，状态、时间与排序口径不变

#### Scenario: 未关联的任务不混入
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::supervisorReadsTargetMonthlyTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::creatorWithoutAssignmentIsExcluded
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::targetWithNoTasksReturnsEmptyPage
- Assertion scope: 计划断言：只返回后者，不因目标人员是创建人而纳入前者

#### Scenario: 目标人员无任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::supervisorReadsTargetMonthlyTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::creatorWithoutAssignmentIsExcluded
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::targetWithNoTasksReturnsEmptyPage
- Assertion scope: 计划断言：返回成功的空分页与 `total=0`，不返回他人任务补齐

#### Scenario: 参数冲突
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::associatedUserAndAssociatedOnlyConflict
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED`，不读取任务集合

#### Scenario: 旧调用不变
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::existingListQueriesWithoutTargetRemainUnchanged
- Assertion scope: 计划断言：既有 `associatedOnly`、权限范围、状态、日期、排序和分页行为保持不变

### Requirement: 任务筛选、total 与分页使用同一集合

#### Scenario: 状态、关键词与日期同时 AND
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listCombinesStatusKeywordAndRangeWithAnd
- Assertion scope: 计划断言：只有同时满足查看范围、状态边界、关键词与日期交集的任务进入集合

#### Scenario: total 与分页同一集合
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
- Assertion scope: 计划断言：各页来自同一过滤后集合，`total` 是该集合总数，跨页不重不漏

### Requirement: 完成率分子仅统计已关闭任务

#### Scenario: 审核驳回不增加完成任务数
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::rejectionDoesNotCountAsCompleted
- Assertion scope: 计划断言：该任务状态为已驳回，不增加完成率分子

#### Scenario: 完成率排除未进入执行的任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::onlyPendingOrRejectedMeansNotApplicable
- Assertion scope: 计划断言：分母为零并显示暂无可统计任务，不将这些任务算作未完成

#### Scenario: 完成率按截止月份归属
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::tasksAreGroupedByEndTimeNotByCreatedTime
- Assertion scope: 计划断言：该任务计入本月分母，并按当前状态决定是否计入分子

#### Scenario: 不传月份取配置业务时区当前年月
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::defaultMonthIsTheCurrentCalendarMonth
- Assertion scope: 计划断言：统计月为配置业务时区的当前年月，统计范围仍是全公司

#### Scenario: 公司完成率跨创建者且不按可见范围收窄
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::companyRateAggregatesAcrossCreatorsForHistoricalMonth
- Assertion scope: 计划断言：公司完成率仍统计全部按本段状态口径纳入的任务，不按调用者可见范围、创建者或关联人收窄

#### Scenario: 历史月份仍是公司范围
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCompletionRateTest.java::companyRateAggregatesAcrossCreatorsForHistoricalMonth
- Assertion scope: 计划断言：返回该配置业务时区自然月的全公司聚合，不因月份或调用者改变范围

#### Scenario: 公司聚合与个人 AI 任务统计相互独立
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::supervisorReadsTargetMonthlyTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::creatorWithoutAssignmentIsExcluded
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonMysqlTest.java::targetWithNoTasksReturnsEmptyPage
- Assertion scope: 计划断言：公司接口统计全公司，个人 AI 页只统计本人有效关联且可查看任务；两者不互相替代，也不新增个人接口

#### Scenario: 非法月份被拒
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::malformedMonthIsValidationFailure
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并指明 `month`，不返回统计结果

### Requirement: 任务以总体为单位持久化

#### Scenario: 一条任务的完整记录
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::taskRecordKeepsNameCreatorTimesAllDayAndStatus
- Assertion scope: 计划断言：其名称、创建者、所属部门、当前负责人、开始时间、结束时间、全天标记与状态均被记录，当前负责人等于创建者

#### Scenario: 完成时间
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::closureApprovalRecordsFixedClockInstant
- Assertion scope: 计划断言：其完成时间被记录为该任务从进行中转为已完成的时刻，驳回只恢复进行中且不记录完成时间

### Requirement: 任务负责人申请验收进行中的任务

#### Scenario: 申请后审核通过
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
- Assertion scope: 计划断言：状态按 IN_PROGRESS → TO_BE_CLOSED → CLOSED 流转，只有通过时记录完成时间，任务与关联仍保留

#### Scenario: 申请后审核驳回
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
- Assertion scope: 计划断言：状态恢复 IN_PROGRESS，完成时间为空，内容与关联不变，可再次申请验收

#### Scenario: 禁止越权或重复申请
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::closureRequiresCreatorAndCurrentReviewer
- Assertion scope: 计划断言：越权返回 FORBIDDEN，状态不适用返回 STATE_CONFLICT，不写入数据；当前审核人就是负责人时按自审规则处理

#### Scenario: 最高层创建者免审完成
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
- Assertion scope: 计划断言：直接 CLOSED、记录完成时间并发送自动完成结果；否则进入待验收；重复操作返回 STATE_CONFLICT，无权操作仍返回 FORBIDDEN
- Coverage note: founderSelfClosesAndAdminRequiresFounderReview 覆盖创始人自审 CLOSED/完成时间/重复冲突与 ADMIN 需创始人审核；自动完成结果/通知属 C 未接通，不由该测试宣称。

#### Scenario: 顺延后的负责人可申请验收
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
- Assertion scope: 计划断言：新负责人按当前审核人规则进入待验收或自审完成，旧创建人不能以一个已失效的历史身份抢先或重复申请

### Requirement: 任务查询先过滤后排序

#### Scenario: 过滤后再排序
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::statusBoundaryDecidesTheSetBeforeSorting
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects
- Assertion scope: 计划断言：先得到该集合再排序，待审核、已驳回及归档任务不因排序需要被纳入该集合
- Coverage note: rangeStatusAndPaginationShareOneSet 直接覆盖 IN_PROGRESS/CLOSED 闭集分页与状态过滤；statusBoundaryDecidesTheSetBeforeSorting 覆盖待审核不因排序被纳入；archivedCollectionFilters... 覆盖归档排除。缺少的是 REJECTED 状态在排序/集合中的直接观察，不再要求单一聚合 locator。

#### Scenario: 日历范围只返回相交任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::allDayTasksMatchTheirBusinessDay
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listRangeUsesClosedIntersection
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects
- Assertion scope: 计划断言：返回与该区间有任意时间交集、当前用户为有效负责人/关联人或命中部门组织锚点的可见未归档任务，完全落在区间外或已归档的任务不进入分页与总数
- Coverage note: allDayTasksMatchTheirBusinessDay 只构造区间内 IN_PROGRESS 的全天/普通任务；listRangeUsesClosedIntersection 已覆盖闭区间相交、区间外任务排除及 total=3；archivedCollectionFilters... 覆盖归档排除。剩余未观察的是权限锚点/人员/组织可见范围，不要求另造聚合测试。

#### Scenario: 关键字过滤后分页
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesNameOrDetailLiterally
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet
- Assertion scope: 计划断言：名称或详情包含关键字的可见未归档任务进入结果，分页总数与过滤后的集合一致

#### Scenario: 进行中先于已关闭
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::inProgressSortsBeforeClosed
- Assertion scope: 计划断言：进行中任务排在已关闭任务之前，不因已关闭任务截止时间更近而反转

#### Scenario: 截止时间与创建时间
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::ordersByEffectiveDeadlineAcrossPages
- Assertion scope: 计划断言：结束时间较早者在前；结束时间相同时创建时间较新者在前

#### Scenario: 混合全天与普通任务按对外截止排序
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::ordersByEffectiveDeadlineAcrossPages
- Assertion scope: 计划断言：普通任务在前：全天任务对外截止为当日 `23:59:59.999`，晚于 `10:00`；两页顺序与整表一致，归档任务不参与排序

#### Scenario: 同日全天任务的有效截止相同
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::allDayTiesFallBackToCreatedTimeAndId
- Assertion scope: 计划断言：视为同一有效截止，按创建时间新者先、再按 id 兜底

#### Scenario: 稳定兜底
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::allDayTiesFallBackToCreatedTimeAndId
- Assertion scope: 计划断言：按任务 id 得到确定顺序，两次查询结果一致

#### Scenario: 排序不使用优先级
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::orderByCarriesAllFourComparisonKeys
- Assertion scope: 计划断言：其中没有优先级，任务也不因任何优先级取值改变次序

### Requirement: 有有效部门归属的成员可创建任务

#### Scenario: 普通员工创建任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createRequiresEffectiveDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeCreationEntersPendingReview
- Assertion scope: 计划断言：服务端取创建者当前部门；提交不同部门时整单返回 `VALIDATION_FAILED(departmentId)`；合法创建时负责人取创建者，按当前审核人进入待审核或即时进行中，有效关联人可按查看权限看到真实状态

#### Scenario: 最高层创建任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelCreatesInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelWithoutActualSuperiorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::rootMustChooseValidDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::legalDepartmentCreateReachesService
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
- Assertion scope: 计划断言：任务所属部门为该选择值并固定、负责人为创建者；省略、显式 null 或指向归档/不存在部门时返回 `VALIDATION_FAILED(departmentId)`；按当前审核人解析处理，解析为本人时即时自审通过

#### Scenario: 无部门普通人员不能创建
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment
- Assertion scope: 计划断言：一律返回 `VALIDATION_FAILED(departmentId)`，不创建任务或关联、不发起审核或通知；客户端指定部门不能补足本人部门资格，也不使用创始人/管理员的选择路径

#### Scenario: 普通创建人伪造部门被拒
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createRequiresEffectiveDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(departmentId)`，不写任务；部门不能由客户端自由选择

#### Scenario: 负责人字段不可提交
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelCreatesInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelWithoutActualSuperiorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::rootMustChooseValidDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::legalDepartmentCreateReachesService
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
- Assertion scope: 计划断言：整单按非法字段拒绝，负责人只能初始化为创建者

### Requirement: 上级可向下级无条件派发任务

#### Scenario: 上级派发
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::superiorDispatchIsVisibleToSubordinate
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::rootDispatchUsesExplicitDepartment
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
- Assertion scope: 计划断言：保存下级为显式关联人且不需要下级确认；任务按上级当前有效部门固定、负责人为上级，按当前审核人解析判定去向，不因派发自动通过，下级也不因此取得编辑权

#### Scenario: 顶层用户显式选择部门派发
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::rootDispatchUsesExplicitDepartment
- Assertion scope: 计划断言：创建任务所属部门为 D 且固定，创建人及初始负责人为实际派发人，下级只建立显式关联；不读取顶层用户的空部门充当任务归属，审核与通知沿用当前规则

#### Scenario: 无部门顶层用户拒绝空部门请求
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::rootCreateAndDispatchRejectMissingOrNullDepartment
- Assertion scope: 计划断言：返回 VALIDATION_FAILED(departmentId)，整单不写任务、关联、版本、审核轮次或通知，不从下级部门、旧任务、历史关联或默认部门推导

#### Scenario: 无部门员工不能用显式部门绕过资格
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment
- Assertion scope: 计划断言：仍返回 VALIDATION_FAILED(departmentId)，不创建任务、不写关联或通知；普通人员不能使用顶层用户的显式选部门路径，须先取得有效部门归属

### Requirement: 任务审核人按当前任务负责人与组织事实解析

#### Scenario: 部门老总与团队长创建任务需要审核
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::departmentHeadCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::teamLeadAndEmployeeCreationEntersPendingReview
- Assertion scope: 计划断言：任务进入待审核，不因职位较高而免审

#### Scenario: 顶级职位创建任务免审
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelCreatesInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelWithoutActualSuperiorStaysInProgress
- Assertion scope: 计划断言：任务即时自审通过进入进行中；解析出他人时仍进入待审核。管理员负责人解析到创始人时由创始人审核

#### Scenario: 无实际上级账号不影响判定
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::departmentHeadWithoutActualSuperiorStillEntersPendingReview
- Assertion scope: 计划断言：仍按结构树负责人与创始人兜底解析，不因账号集合改变；不生成“缺少审核人”提示

#### Scenario: 审核范围不可配置
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::reviewPolicyTypeIsRetired
- Assertion scope: 计划断言：不存在审核起始层配置或调整入口，每次提交均按当前负责人和当前组织事实解析

#### Scenario: 当前负责人是普通团队成员
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：Z 团队负责人是唯一审核人；Z 空缺或离职时依次回退部门负责人、创始人，不选择同部门其他团队负责人

#### Scenario: 当前负责人是部门直属成员
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：部门有效负责人是唯一审核人；部门负责人空缺或离职时由创始人审核，不虚构团队负责人

#### Scenario: 当前负责人是部门负责人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 计划断言：不选择本人作为上级，由创始人审核

#### Scenario: 当前负责人是创始人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
- Assertion scope: 计划断言：创始人兜底为本人，允许按实际操作者自审；管理员负责人仍由创始人审核

#### Scenario: 同部门换团队后审核人变化但负责人不变
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::contentChangeAfterSameDepartmentTeamMoveUsesNewTeamLead
- Assertion scope: 计划断言：任务负责人不替换，审核人按 Z 团队负责人、部门负责人、创始人顺序重新解析

#### Scenario: 离职顺延后创始人审核部门负责人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
- Assertion scope: 计划断言：该部门负责人之上没有更近负责人，由创始人审核；不由原团队负责人或旧创建人审核

#### Scenario: 旧审核人不能继续审核
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCurrentFactsMysqlTest.java::oldTeamLeaderCannotApproveAfterCommittedHrChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::contentChangeAfterSameDepartmentTeamMoveUsesNewTeamLead
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 计划断言：服务端按操作时当前审核人拒绝，任务状态与处理结果不变；旧通知或详情投影不放行

### Requirement: 上级审核是有状态约束的独立动作

#### Scenario: 上级通过
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::acceptMovesPendingToInProgress
- Assertion scope: 计划断言：任务原子转为进行中，已有任务—用户关系保持不变

#### Scenario: 上级驳回
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::rejectMovesPendingToRejectedWithoutCompletionTime
- Assertion scope: 计划断言：任务原子转为已驳回，原文及关联保留，不把驳回记录为完成

#### Scenario: 并发通过与驳回
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::losingConcurrentReviewGetsStateConflict
- Assertion scope: 计划断言：仅一个状态转换成功，另一请求得到明确状态冲突，不覆盖已完成的决定

#### Scenario: 一般编辑不能代替审核
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::editingCannotBypassReview
- Assertion scope: 计划断言：拒绝该状态变更；仅当其本人就是当前审核人时按自审通过处理，不以一般编辑权限绕过审核

#### Scenario: 没有实际上级账号不改变审核状态
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::departmentHeadWithoutActualSuperiorStillEntersPendingReview
- Assertion scope: 计划断言：由创始人兜底审核，任务仍进入或保持待审核，不自动通过、不降级为无审核流程

#### Scenario: 已关闭任务不能被审核
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
- Assertion scope: 计划断言：拒绝该状态转换，任务保持已关闭且内容与关联关系不变

### Requirement: 任务详情提供审核资格投影

#### Scenario: 待审核任务对合格上级可审核
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::detailSerializesReviewEligibility
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::reviewEligibleCurrentReviewer
- Assertion scope: 计划断言：`reviewEligible` 为 true，且不需要客户端扫描部门、团队或成员目录

#### Scenario: 本人不能审核自己的任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForCreator
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::uniqueCurrentReviewerAndSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelCreatesInProgress
- Assertion scope: 计划断言：`reviewEligible` 为 false；若创始人兜底或负责人本人就是审核人，则为 true 并允许自审

#### Scenario: 不可审核状态一律为 false
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForNonReviewableStates
- Assertion scope: 计划断言：`reviewEligible` 为 false，不因职位、历史审核关系或负责人身份放行；归档任务不通过普通 getter 返回

#### Scenario: 待关闭任务对合格上级可审核
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityTrueForEligibleClosureReviewer
- Assertion scope: 计划断言：`reviewEligible` 为 true

#### Scenario: 组织范围外或创建者同级更高不授予审核
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForPeerOrHigherCreator
- Assertion scope: 计划断言：`reviewEligible` 为 false，投影不扩大审核范围

#### Scenario: 权限变化后实时重算
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::detailSerializesReviewEligibility
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityRecomputesAfterRoleChange
- Assertion scope: 计划断言：在独立组织/人事写命令已修正事实后，`reviewEligible` 只读重算并反映最新结果，不复用旧响应或组织缓存；查询本身不写库、不触发顺延，负责人非法时安全 false/明确错误

#### Scenario: 投影不是审核授权
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::detailSerializesReviewEligibility
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityRecomputesAfterRoleChange
- Assertion scope: 计划断言：服务端仍按当前唯一审核人拒绝，投影不改变实际授权，也不授予任务查看权

### Requirement: 任务审核流转原子产生通知事件

#### Scenario: 六种业务事件映射
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewEventsAndSuccessionNoEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::reviewEventRecipients
- Assertion scope: 计划断言：生成下表对应事件并按通知规格确定当前收件人；自审通过使用审核通过结果，同次初始或新增关联可独立产生关联通知，不另发内容更新
- Coverage note: C 外部依赖：请求式通知/失权排除真实实现未接通；B 仅保留审核动作与收件资格边界，不宣称通知成功。

#### Scenario: 失败和无变化不产生通知
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewEventsAndSuccessionNoEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::reviewEventRecipients
- Assertion scope: 计划断言：不留下新通知、收件关系或虚假处理记录；合法新增关联按查看型事件规则单独通知，不能误生成审核请求
- Coverage note: C 外部依赖：请求式通知/失权排除真实实现未接通；B 仅保留审核动作与收件资格边界，不宣称通知成功。

#### Scenario: 顺延与人事变化不自动通过
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::selfReviewEventsAndSuccessionNoEvent
  - [ ] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::reviewEventRecipients
- Assertion scope: 计划断言：不产生审核通过/驳回或验收完成事件，不新建轮次，只刷新现有请求的当前收件资格
- Coverage note: C 外部依赖：请求式通知/失权排除真实实现未接通；B 仅保留审核动作与收件资格边界，不宣称通知成功。

### Requirement: 任务逻辑删除等同进入已完成

#### Scenario: 待审核任务不能被删除
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::pendingTaskCannotBeTerminated
- Assertion scope: 计划断言：拒绝请求，任务仍为待审核，内容、负责人及关联保持不变

#### Scenario: 已驳回任务不能被删除
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::rejectedTaskCannotBeTerminated
- Assertion scope: 计划断言：拒绝请求，任务仍为已驳回，不能绕过修改并重新提交

#### Scenario: 进行中任务只经验收完成
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::creatorTerminatesInProgressTask
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
- Assertion scope: 计划断言：按既有验收流程进入待验收，或实际操作者等于当前审核人时直接进入已完成；记录完成时间的时机、审核与通知沿用验收合同，不设置删除标记、不停用关联

#### Scenario: 已完成任务不存在再次删除
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
- Assertion scope: 计划断言：拒绝请求，原任务、负责人、状态、完成时间、关联与个人名单顺序保持不变，任务仍可按当前查看权限读取

#### Scenario: 无权者先被权限拒绝
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::onlyCreatorCanTerminate
- Assertion scope: 计划断言：返回无权，不因身份取得申请验收资格，也不存在独立删除能力

#### Scenario: 最高层负责人完成仍沿用验收
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 计划断言：按当前负责人资格与动态审核人执行验收合同；若进入已完成则保留任务与关联，不产生独立删除结果

### Requirement: 任务业务异常按统一错误族映射

#### Scenario: 任务失败按操作条件映射
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::stateConflictFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::creationPersistenceFailureReturnsInternalError
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::createLateVersionFailureRollsBackAllWritesAndOwnershipConstraintsReject
- Assertion scope: 计划断言：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果
- Coverage note: HTTP creationPersistenceFailure 只验证 500 映射；真实 createLateVersionFailureRollsBackAllWritesAndOwnershipConstraintsReject 覆盖 Service.create 后段失败时 task/task_user/tag_target/task_version/audit 全回滚，并验证 task 非空负责人/部门与外键约束；其他变更入口不声称由同一方法全覆盖。

#### Scenario: 越界取值被拒
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::editRejectsOverLimitNameAndDetail
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::resubmitRejectsOverLimitNameAndDetail
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::validationFamily
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED` 并指明字段，任务与关联不被写入

#### Scenario: 无权限与不存在相区分
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::forbiddenIsDistinctFromMissingAndLeaksNothing
- Assertion scope: 计划断言：前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且无权限文案不透露任务内容

#### Scenario: 已关闭任务的动作按权限与状态分别失败
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::forbiddenFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::notFoundFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::stateConflictFamily
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::failedMutationsRollBackWithoutChangingTaskOrRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::closedTaskTagWriteKeepsRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::closedTaskTagWriteDistinguishesForbiddenNotFoundAndConflict
- Assertion scope: 计划断言：分别返回 `FORBIDDEN`、`NOT_FOUND`、`STATE_CONFLICT`，状态冲突时任务、关系与标签保持不变

#### Scenario: 待关闭任务的动作按状态失败
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::toBeClosedTagWriteRejectsAndKeepsRelations
- Assertion scope: 计划断言：返回 `STATE_CONFLICT`，任务内容、关联、标签与状态保持不变；关闭审核接受/驳回仍可用

#### Scenario: 并发审核只有一个成功
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::losingConcurrentReviewGetsStateConflict
- Assertion scope: 计划断言：一个请求成功转换，另一个返回 `STATE_CONFLICT`，已完成的决定不被覆盖

#### Scenario: 持久化失败不留半写
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::creationPersistenceFailureReturnsInternalError
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::createLateVersionFailureRollsBackAllWritesAndOwnershipConstraintsReject
- Assertion scope: 计划断言：返回 `INTERNAL_ERROR`，整体回滚，不留下无关联、无负责人或通知半写任务，也不把失败伪装成成功
- Coverage note: HTTP creationPersistenceFailure 只验证 500 映射；真实 createLateVersionFailureRollsBackAllWritesAndOwnershipConstraintsReject 覆盖 Service.create 后段失败时 task/task_user/tag_target/task_version/audit 全回滚，并验证 task 非空负责人/部门与外键约束；其他变更入口不声称由同一方法全覆盖。

#### Scenario: 负责人非法由数据约束或冲突拒绝
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::unfinishedIllegalOwnerSafelyDenied
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::createLateVersionFailureRollsBackAllWritesAndOwnershipConstraintsReject
- Assertion scope: 计划断言：返回明确校验/冲突且不写入半套；已完成或归档任务保留存在但已失效的负责人属于合法历史事实，读取不修复

### Requirement: 任务集合读取支持仅本人关联的过滤

#### Scenario: 返回我有效关联的任务，包括本人创建
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations
- Assertion scope: 计划断言：返回任务 A 和任务 B；不返回仅由本人历史创建但未关联、负责人已顺延的任务

#### Scenario: 关联关系失效后不再出现
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations
- Assertion scope: 计划断言：该任务不再进入集合，集合总数与分页同步减少；负责人身份若仍有效只按不传该参数的查看锚点决定是否可见

#### Scenario: 与状态过滤同时生效
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::associatedOnlyKeepsMyApprovedAssociations
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::associatedOnlyFiltersCreatorStatusAndDisabledRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::associatedOnlyVisibleScopeParity
- Assertion scope: 计划断言：只有我有效关联、且状态为进行中或已关闭的任务进入集合，待审核与已驳回即使存在有效关联也不出现

#### Scenario: 不传参数时行为不变
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listDefaultsMineOnly
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listDefaultsAssociatedOnlyToFalse
- Assertion scope: 计划断言：集合按当前查看锚点与权限范围返回，不因本参数新增收窄，也不恢复历史创建人可见旧口径

### Requirement: 每轮请求独立且全部入口处理统一结案

#### Scenario: 驳回后重新提交
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::selfReviewerEditingPendingTaskApprovesImmediately
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::nonReviewerEditingInProgressReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::conditionalUpdateLossIsStateConflict
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldRoundCannotProcessNewRequest
- Assertion scope: 计划断言：新建一轮审核请求并按当前唯一审核人投递，旧请求保留原处理人、结果和所有人的独立读态，不重复激活旧收件关系
- Coverage note: C 外部依赖：旧 request notification 的独立读态、结果与 round 处理未接通；B 侧现有重提/自审/非审核人重判及 requireCurrentRequest 接缝只覆盖参数/授权拒绝。

#### Scenario: 从普通详情处理
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::selfReviewerEditingPendingTaskApprovesImmediately
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::nonReviewerEditingInProgressReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::conditionalUpdateLossIsStateConflict
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldRoundCannotProcessNewRequest
- Assertion scope: 计划断言：同一轮请求通知统一显示已处理，实际处理人据实记录，不遗漏结果通知
- Coverage note: C 外部依赖：旧 request notification 的独立读态、结果与 round 处理未接通；B 侧现有重提/自审/非审核人重判及 requireCurrentRequest 接缝只覆盖参数/授权拒绝。

#### Scenario: 无历史请求记录的存量任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::selfReviewerEditingPendingTaskApprovesImmediately
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::nonReviewerEditingInProgressReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::conditionalUpdateLossIsStateConflict
  - [ ] pandora_server/src/com/pandora/server/tests/TaskReviewPolicyPartitionTest.java::oldRoundCannotProcessNewRequest
- Assertion scope: 计划断言：按当前相关性发送结果通知，允许没有关联请求通知；不补造历史请求或给新负责人补发旧事件
- Coverage note: C 外部依赖：旧 request notification 的独立读态、结果与 round 处理未接通；B 侧现有重提/自审/非审核人重判及 requireCurrentRequest 接缝只覆盖参数/授权拒绝。

### Requirement: 任务固定部门与负责人初始化

#### Scenario: 创建固定部门与负责人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createRequiresEffectiveDepartment
- Assertion scope: 计划断言：任务所属部门仍为 D、负责人仍按系统事实决定，创建者历史字段不变，任务不随人移动

#### Scenario: 负责人初始为创建人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::createRequiresEffectiveDepartment
- Assertion scope: 计划断言：`responsible_user_id` 与 `creator_id` 相同，客户端不能通过创建载荷覆盖

#### Scenario: 编辑不能改部门或负责人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::resubmitRejectsLegacyOwnerAndDepartmentFields
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::reviewRejectsLegacyOwnerAndDepartmentFields
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::assigneesRejectLegacyOwnerAndDepartmentFields
  - [X] pandora_server/src/com/pandora/server/tests/TagControllerHttpTest.java::addRejectsUnexpectedJsonBodyWithoutServiceWrite
  - [X] pandora_server/src/com/pandora/server/tests/TagControllerHttpTest.java::removeRejectsUnexpectedJsonBodyWithoutServiceWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
- Assertion scope: 计划断言：请求按只读/非法字段拒绝，任务部门、创建者、当前负责人及既有关系不变

#### Scenario: 无部门普通人员被拒
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unaffiliatedEmployeeCannotCreateOrDispatchWithSuppliedDepartment
- Assertion scope: 计划断言：返回 `VALIDATION_FAILED(departmentId)`，不创建任务，也不写入空部门或空负责人

### Requirement: 当前任务负责人唯一维护主体

#### Scenario: 负责人编辑内容和关联标签
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 计划断言：按状态机完成写入后重新判定审核，关联人集合与标签仍按既有合同独立保存

#### Scenario: 负责人重提和申请验收
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 计划断言：使用其当前负责人身份执行，不要求仍是历史创建人，也不因顺延继承而丧失生命周期资格

#### Scenario: 有效关联人只读
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 计划断言：可查看的任务详情正常返回，但上述仍提供的维护接口均返回 `FORBIDDEN`，内容、状态、关联、标签及通知不变；独立任务 DELETE 不属于这些接口，其未注册由退役场景单独检查

#### Scenario: 负责人兼关联人或根可编辑
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::contentEditOnExemptCreatorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
- Assertion scope: 计划断言：按当前负责人身份允许其合法维护，不因其他身份条款否决；业务状态、审核和其他权限边界不变

#### Scenario: 创建人历史身份不授编辑
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 计划断言：即使任务详情仍展示创建人历史，其编辑、查看、审核和结果通知资格均不因创建身份恢复

#### Scenario: 审核人不因审核获得编辑
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 计划断言：只能接受/驳回其当前轮次，不能编辑内容、关联、标签、重提或申请验收

#### Scenario: 无人工转交负责人入口
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::responsibleOnlyMaintenance
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
- Assertion scope: 计划断言：不存在手工修改 `responsible_user_id`、转交负责人或选择新负责人的入口；负责人只由系统顺延替换

### Requirement: 任务查看锚点

#### Scenario: 有效负责人人员锚点
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
- Assertion scope: 计划断言：该负责人本人及其组织树祖先可查看任务，祖先不因此获得编辑

#### Scenario: 有效关联人人员锚点
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeSeesTaskAssociatedByHigherCreator
- Assertion scope: 计划断言：关联人本人及其组织树祖先可查看任务；损坏或无关分支的关联人不提供锚点

#### Scenario: 部门组织锚点命中负责人与根
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
- Assertion scope: 计划断言：D 的负责人和创始人/管理员经 D 组织锚点可查看任务，即使不是关联人；普通成员和其他团队负责人不命中

#### Scenario: 同部门普通成员不命中
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::viewScopeValidatesCrtSlfAffiliationAndRootWithoutDepartment
- Assertion scope: 计划断言：不能仅凭同部门归属查看任务；部门目录可见性和团队停用不授予任务权限
- Coverage note: personAndDepartmentAnchorUnion 明确构造同部门普通成员 EMPLOYEE 并断言 departmentHeadTask（dept10/owner DEPT_HEAD）不可查看；viewScopeValidatesCrtSlfAffiliationAndRootWithoutDepartment 另覆盖停用团队使 slf/crt 范围归零。部门目录 UI 可见性未直接构造，保留该部分 partial。

#### Scenario: 候选池普通成员不命中
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：其顶层直属位置只使其在自身人员锚点查询中仅向上命中创始人/管理员，不命中任何部门任务的组织锚点

#### Scenario: 创建人历史锚点已废止
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionPersonScopeTest.java::noCreatorAnchorAndCandidatePoolExcluded
- Assertion scope: 计划断言：不返回任务详情、不进入列表、不发送结果通知；合法部门锚点或有效关联关系可另行授权

### Requirement: 任务负责人有效性与自动顺延

#### Scenario: 负责人离职立即顺延部门负责人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
- Assertion scope: 计划断言：同一事务把 `responsible_user_id` 替换为部门负责人并只追加一条不可变版本记录，旧负责人失去任务权限，任务状态与已有版本不变

#### Scenario: 无部门负责人顺延创始人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
- Assertion scope: 计划断言：把负责人替换为创始人；不选择普通成员、关联人或其他部门负责人

#### Scenario: 负责人跨部门调出不高于原部门
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：立即顺延到任务原部门负责人或创始人，不因仍有多少有效关联人而跳过

#### Scenario: 负责人成为根仍有效
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：其仍是有效负责人，不触发顺延；查看继续按人员锚点或部门组织锚点

#### Scenario: 有效关联人不阻止顺延
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：仍替换负责人字段，关联关系和展示顺序保留；任务查看由新负责人继续，而非由关联人自动变成编辑者

#### Scenario: 同部门换团队不顺延
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：负责人字段不变，只重算审核人与通知收件资格

#### Scenario: 复职不恢复旧负责人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：不恢复其旧任务负责人身份；旧任务保持顺延结果，复职只按新归属参与未来事实

#### Scenario: 顺延后新部门负责人不自动抢回
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：现任创始人仍有效，不因新负责人到任自动反向顺延或改写任务

#### Scenario: 待验收仍系统顺延
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：系统替换负责人并在同一事务只追加一条不可变版本记录，状态、完成时间、内容、关联与已有版本不变，人工编辑仍冻结；验收驳回后由新负责人维护进行中任务

#### Scenario: 归档优先跳过顺延
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：先按归档合同保留任务原部门、状态与历史负责人，不执行普通顺延；归档由部门删除派生，不改任务字段；仅清空本部门任务 task_user.display_order，关联行/disabled保留，普通 getter 排除该任务

#### Scenario: 顺延不改生命周期字段
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：状态、完成时间、名称、详情、起止时间、标签、关联、审核轮次与已有版本均不变，只在同一事务追加一条不可变版本记录；用户组织事实不变，不产生组织任命或人事事件

#### Scenario: 顺延不新增普通关联人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
- Assertion scope: 计划断言：只改 `responsible_user_id`，不新增普通 `task_user`、不新增归档来源、不通知“新增关联”

#### Scenario: 顺延失败整体回滚
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
- Assertion scope: 计划断言：包含版本追加在内的任一步失败，组织事实、任务负责人、任务关系、版本与通知均不留下半写；整个事务回滚，不保留本次新增版本，并保留修正前可重试状态

#### Scenario: 已完成负责人离职不顺延
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::completedHistoricalResponsibleUsesCurrentVisibility
- Assertion scope: 计划断言：任务负责人仍为 X，状态与完成时间不变；X 的查看资格按现有在职与组织规则过滤，不为其补关联或另设查看例外

#### Scenario: 已完成负责人跨部门调动不顺延
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::completedHistoricalResponsibleUsesCurrentVisibility
- Assertion scope: 计划断言：负责人字段仍为 X，现有部门匹配过滤使 X 及其新上级不能凭该人员锚点查看；原部门组织锚点继续按既有规则授权

#### Scenario: 完成与离职并发按锁内状态
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::completedHistoricalResponsibleUsesCurrentVisibility
- Assertion scope: 计划断言：完成先提交时后续修正跳过顺延并保留完成时负责人；顺延先提交时完成操作按锁内当前负责人和审核资格重验，若合法完成则固定该负责人；不得完成后再改负责人

### Requirement: 任务负责人完整性不自动修复

#### Scenario: 负责人为空或引用不存在
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::unfinishedIllegalOwnerSafelyDenied
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：阻断上线/写入并报告可定位数据，不把空负责人当无维护主体，也不在读取时随机选人

#### Scenario: 离职未顺延的脏数据
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::unfinishedIllegalOwnerSafelyDenied
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：完整性检查失败并阻断切换或要求显式修复；读取不自动写库，也不把历史创建人回退成负责人

#### Scenario: 跨部门未顺延
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::unfinishedIllegalOwnerSafelyDenied
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：视为未完成修正并报告异常，不按该负责人提供有效编辑/审核资格；显式修正后才恢复可维护状态

#### Scenario: 读取不偷偷修复
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::unfinishedIllegalOwnerSafelyDenied
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：读取不改变任务、组织、关联或通知数据；按安全拒绝/异常报告处理，不产生顺延或通知副作用

#### Scenario: 归档历史负责人失效仍合法
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::emptyResponsibleAndDepartmentAreSafelyRejectedWithoutWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::unfinishedIllegalOwnerSafelyDenied
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：允许归档只读访问；不因历史负责人当前失效判为脏数据，不顺延或改写原部门、创建人、负责人、状态和历史；普通编辑、审核和验收仍禁止

#### Scenario: 已完成历史负责人失效仍合法
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::completedHistoricalResponsibleUsesCurrentVisibility
- Assertion scope: 计划断言：该记录合法，负责人不变，不因未顺延阻断检查或读取；查看由当前有效锚点决定，无权者不得读取

### Requirement: 组织与人事变化触发任务修正

#### Scenario: 人员归属变化触发
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationTaskNotificationSqliteTest.java::sameDepartmentTeamChangeMovesOpenRequestReviewer
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：受影响任务的负责人有效性、审核人和通知关系按当前事实修正，旧路径立即失权
- Coverage note: 真实 SQLite 链已覆盖 A 单值人事命令 → B 顺延/审核人 → C 开放请求收件关系；MySQL 原子性用例仍作为独立外部项保留。

#### Scenario: 负责人任免触发
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationTaskNotificationSqliteTest.java::sameDepartmentTeamChangeMovesOpenRequestReviewer
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：其影响范围内的任务先检查负责人顺延，再重算当前唯一审核人，旧审核人收件资格失效
- Coverage note: 真实 SQLite 链已覆盖团队长任命后的当前唯一审核人切换与旧审核人退出读取；MySQL 原子性用例保留。

#### Scenario: 组织删除触发
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationTaskNotificationSqliteTest.java::departmentArchiveClearsOrdersWithoutNotificationRefresh
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationTaskNotificationSqliteTest.java::departureRestorePoolTeamDisableAndCompletedBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：部门归档跳过普通顺延并冻结任务；团队停用只清团队层，保留部门任务并触发审核/通知修正
- Coverage note: 真实 SQLite 链已覆盖部门归档冻结/清序/不补投与团队停用；MySQL 原子性用例保留。

#### Scenario: 任务创建与业务变化触发
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：同一事务写入业务事实并刷新收件关系，不能只更新页面投影或遗漏通知
- Coverage note: 本轮 SQLite 集成覆盖人事入口，未装配完整 TaskService 创建链；该场景保留为 MySQL 原子性外部项，不以人事链代替。

#### Scenario: 重复并发幂等
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationTaskNotificationSqliteTest.java::correctionFailureRollsBackAndReadsAreSideEffectFree
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：每个任务/通知至多一条关系，负责人和审核资格幂等收敛；同一次实际顺延只追加一条不可变版本，重复/并发修正未再次改变负责人不追加；不重复事件、不重置读态/个人删除/处理结果
- Coverage note: SQLite 已覆盖重复命令幂等与不重复关系；并发竞争仍由 MySQL 原子性用例保留。

#### Scenario: 修正失败整体回滚
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationTaskNotificationSqliteTest.java::correctionFailureRollsBackAndReadsAreSideEffectFree
  - [ ] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::organizationTaskNotificationAtomicity
- Assertion scope: 计划断言：整体回滚，不留下组织已变而任务仍指旧负责人或通知仍投旧审核人的半写状态
- Coverage note: SQLite 已用真实触发器证明收件关系写入失败会回滚组织任命与负责人事实；MySQL 原子性用例保留。

### Requirement: 部门归档任务冻结且仅管理员读取

#### Scenario: 归档保留任务与状态
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：仅因所属部门的删除事实，其任务被视为归档；任务字段、原状态、负责人、关联行/disabled及历史均不改写，仅在同一归档事务清空本部门任务 display_order；不新增归档字段或管理员关联
- Coverage note: 现有投影测试只覆盖任务/只读字段；清序与关系保留已由 TaskClosedLifecycleSqliteTest::archivedTaskClearsDisplayOrdersButKeepsRelations、TaskArchiveWriteSerializationMysqlTest::departmentArchiveClearsDisplayOrdersAndFreesSlots 覆盖。

#### Scenario: 归档清空个人顺序
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveClearsDisplayOrdersAndFreesSlots
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskClearsDisplayOrdersButKeepsRelations
- Assertion scope: 计划断言：部门归档事务清空本部门任务全部非空 task_user.display_order，释放 1..10 槽位；task_user 行、disabled、任务字段、历史、审核与通知保持，顺序位可由新活跃任务复用，其他部门与团队停用不受影响
- Coverage note: 已执行：DepartmentServiceTest::archiveClearsDepartmentTaskDisplayOrdersInSameTransaction（unit 只验证 lock→cleaner→save，不真实事务）、TaskClosedLifecycleSqliteTest::archivedTaskClearsDisplayOrdersButKeepsRelations、TaskArchiveWriteSerializationMysqlTest::departmentArchiveClearsDisplayOrdersAndFreesSlots。

#### Scenario: 归档任务只读
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：普通 getter 无法取得该任务，写入不执行；管理员归档 getter 仅返回只读数据，不能转交普通写流程；任务字段、关联行/disabled不变，display_order归档时已清空且写操作不恢复
- Coverage note: 归档只读投影不观察清序；清序/行保留由已执行 TaskClosedLifecycleSqliteTest::archivedTaskClearsDisplayOrdersButKeepsRelations 与 native 清理测试覆盖。

#### Scenario: 仅管理员从归档区读取
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：管理员经独立只读查询取得部门及组织树，在部门节点读取该部门的归档任务；非管理员在查询前被拒绝，不能凭关联身份或历史权限调用

#### Scenario: 团队停用不归档部门任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveSerializesTaskWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::normalAndArchiveGettersHaveDisjointScopes
- Assertion scope: 计划断言：仅清理团队层人员归属与负责人槽；同部门任务仍可由普通 getter 按现有权限查询，不因团队删除归档，也不清个人顺序
- Coverage note: 现有测试覆盖团队层与普通 getter；个人顺序边界由 TaskUserServiceTest::completionTeamDisableLeaveAndReadDoNotClearDisplayOrders 覆盖。该测试仅组织 facts 变化后调用 B 读取，不代表完整 A 离职/团队写入口。

#### Scenario: 普通 getter 覆盖所有读取形态
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::normalAndArchiveGettersHaveDisjointScopes
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects
- Assertion scope: 计划断言：归档后普通 getter 的全部形态均排除该部门任务；不能由总数、直接 id、批量查询或无状态筛选绕过，管理员的普通查询也不例外

#### Scenario: 自动工作不调用归档 getter
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveSerializesTaskWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects
- Assertion scope: 计划断言：归档任务不进入候选，不调用其顺延、审核重算、通知刷新等自动写工作；不读取管理员归档 getter，不改变状态、轮次、负责人、关联或通知历史

#### Scenario: 归档与任务写入并发
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveSerializesTaskWrites
- Assertion scope: 计划断言：按同一一致性边界串行或重新校验；删除提交后不能以先前取得的普通任务对象继续写入，最终归档任务只保留删除前已提交的事实
- Coverage note: 现有并发方法已适配真实 DepartmentService 路径；清序与归档同事务、清理失败回滚由 TaskArchiveWriteSerializationMysqlTest::departmentArchiveClearsDisplayOrdersAndFreesSlots / ::departmentArchiveOrderCleanupRollsBackAndIsIdempotent 与 TaskClosedLifecycleSqliteTest::archivedTaskClearsDisplayOrdersButKeepsRelationsRollback 覆盖。

### Requirement: 任务旧归属与旧创建者契约退役

#### Scenario: 编辑携带归属字段被拒
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
- Assertion scope: 计划断言：整单返回 400，不写入任何字段；任务部门、负责人、创建人与状态保持原值

#### Scenario: 创建人与负责人均可筛选
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::creatorAndResponsibleFiltersIntersectVisibleScope
- Assertion scope: 计划断言：分别按历史创建人、当前负责人过滤，组合时取交集；筛选只收窄当前普通可见集合，分页与 total 使用相同条件

#### Scenario: 详情不返回旧数组
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::detailUsesSingleDepartmentAndCurrentOwnerWithoutLegacyArrays
- Assertion scope: 计划断言：只含单个 departmentId、creatorId、responsibleUserId；不返回 departments、teams、负责人数组或旧关系集合

#### Scenario: 客户端无旧调用
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listPassesCreatorAndResponsibleFilters
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskEventTypeFilterRejected
- Assertion scope: 计划断言：写请求不发送禁止的归属/负责人字段，无人工转交 operation；列表支持 creatorId 与 responsibleUserId 筛选，不再发送 eventType

#### Scenario: 筛选不恢复历史创建人权限
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::identityFiltersDoNotGrantVisibility
- Assertion scope: 计划断言：即使筛选 creatorId 为本人或 responsibleUserId 为历史负责人，普通 getter 也不返回无权或归档任务，不因参数获得额外权限

#### Scenario: 旧事件筛选参数被拒
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskEventTypeFilterRejected
- Assertion scope: 计划断言：返回 400 并定位参数；不把合法的 creatorId 或 responsibleUserId 查询参数视为任务写入字段

### Requirement: 任务状态与动作约束

#### Scenario: 状态转换矩阵
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::employeeCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelCreatesInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::topLevelWithoutActualSuperiorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::acceptMovesPendingToInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::rejectMovesPendingToRejectedWithoutCompletionTime
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::selfReviewerEditingPendingTaskApprovesImmediately
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::nonReviewerEditingPendingStaysPending
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitKeepsIdentityAndReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::resubmitPreservesOriginalDetailAndRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::contentChangeOnApprovedTaskReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewReopenerContractTest.java::nonReviewerEditingInProgressReopensReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::approvalClosesOnlyAfterReviewAndPreservesRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::rejectionRestoresExecutionAndAllowsAnotherRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::toBeClosedTagWriteRejectsAndKeepsRelations
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
- Assertion scope: 计划断言：系统仅允许下表所列转换

#### Scenario: 状态取值
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskStatusValueSetIsClosed
- Assertion scope: 计划断言：其状态属于上述五种，不将待审核伪装为进行中，也不将已驳回伪装为已完成

#### Scenario: 待审核不能直接完成
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::pendingTaskCannotBeTerminated
- Assertion scope: 计划断言：拒绝该状态转换，审核动作仍须由当前唯一审核人执行

#### Scenario: 驳回后修改并重新提交
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitKeepsIdentityAndReevaluates
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::resubmitPreservesOriginalDetailAndRelations
- Assertion scope: 计划断言：保留同一任务标识、原文、部门与关联，按提交时审核人解析进入待审核或即时进行中

#### Scenario: 已通过任务编辑后重新判定
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::contentChangeOnApprovedTaskReopensReview
- Assertion scope: 计划断言：当前负责人重新判定；本人是当前审核人时即时通过，否则回到待审核；不再按操作者职位免审

#### Scenario: 职位变化不追溯既有状态
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::currentRoleAppliesOnlyToLaterSubmissions
- Assertion scope: 计划断言：该任务既有状态保持不变；只有未完成且未归档任务的失效负责人才触发顺延，之后的重新提交、实际编辑或权限修正按变化后的当前事实重算

#### Scenario: 关联人与标签变更同样重新判定
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::editingCannotBypassReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TagServiceTest.java::taskTagEditingUsesResponsibleAndReviewer
- Assertion scope: 计划断言：写入成功后按当前审核人重新判定；本人是审核人则即时通过，否则进入待审核

#### Scenario: 原样重放不触发重新判定
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskLifecycleContractTest.java::assigneeReorderAndDuplicateReplayDoesNotRejudge
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::unchangedContentDoesNotReopenReview
- Assertion scope: 计划断言：按幂等成功处理，不触发重新提交判定，也不改变任务状态或通知

#### Scenario: 待关闭任务拒绝编辑类动作
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::pendingClosureRejectsMutationAndDuplicateRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::closureApprovalAndRejectionPersistAcrossTransactions
- Assertion scope: 计划断言：返回 `STATE_CONFLICT`，任务内容、关联人、标签、状态与完成时间均不变；审核仍可由当前审核人接受或驳回

#### Scenario: 已关闭任务是生命周期终点
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::closedTaskIsFinal
- Assertion scope: 计划断言：拒绝请求并保持已完成，负责人、内容、完成时间、关联关系、标签和历史均不变

#### Scenario: 已完成即逻辑删除终点且保留记录
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::closedIsLifecycleStateNotDeleteState
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 计划断言：任务按已完成状态和当前查看权限正常读取；再次删除被拒绝，不设置删除标记、不停用关联、不清空个人名单顺序

#### Scenario: 并发状态变化按锁内当前状态判定
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCurrentFactsMysqlTest.java::oldTeamLeaderCannotApproveAfterCommittedHrChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::losingConcurrentReviewGetsStateConflict
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::failedMutationsRollBackWithoutChangingTaskOrRelations
- Assertion scope: 计划断言：按锁内当前状态判定，已完成或其他不可编辑状态返回 `STATE_CONFLICT`；完成不返回任务已删除，也不把负责人顺延到完成之后

#### Scenario: 重判条件更新失败整体回滚
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackContentAndAudit
  - [X] pandora_server/src/com/pandora/server/tests/TaskMutationAtomicityMysqlTest.java::rejudgeFailureRollsBackAssigneesAndAudit
- Assertion scope: 计划断言：整次编辑返回 `STATE_CONFLICT`，内容、关联人、标签及同事务审核/通知回滚，不留下半写

#### Scenario: 最高层不因职位免审
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
- Assertion scope: 计划断言：不再因职位层级自动免审；仅当其就是当前解析出的审核人时即时自审通过，否则仍进入或保持待审核

#### Scenario: 最高层编辑待审核任务按当前审核人判定
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
- Assertion scope: 计划断言：转为进行中并发布自动通过结果、失效旧开放请求；不是当前审核人则保持待审核，旧请求不因此结案

### Requirement: 我的任务按当前负责人与有效关联过滤

#### Scenario: 我的任务只含当前负责人或有效关联
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyNarrowsTheCollection
- Assertion scope: 计划断言：列表只出现本人当前负责或作为有效关联且当前可查看的未归档任务；仅历史创建但不负责、不关联的任务不出现，分页 total 与列表同源

#### Scenario: 组合条件与总数同源
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyComposesWithOtherFiltersWithoutWideningScope
- Assertion scope: 计划断言：后续页沿用同一组条件直到末页，无重复记录，总数与取页由服务端同一结果判定

#### Scenario: 不提供参数时行为不变
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listDefaultsMineOnly
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listDefaultsAssociatedOnlyToFalse
- Assertion scope: 计划断言：仍按既有查看范围返回可查看任务，不因本次负责人模型扩大普通集合

#### Scenario: 我的任务可叠加创建人与负责人筛选
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyComposesWithOtherFiltersWithoutWideningScope
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyFiltersInSql
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::taskEventTypeFilterRejected
- Assertion scope: 计划断言：在本人当前负责或有效关联且可见的集合内按历史创建人与当前负责人继续取交集，分页和 total 同源；eventType 仍返回 400，不因允许筛选恢复历史创建人权限

#### Scenario: 历史创建人不再入选
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyNarrowsTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::tasksCreatedButNotAssignedAreExcluded
- Assertion scope: 计划断言：该任务不出现在其“我的任务”、个人十大候选或普通任务集合中，除非其通过当前部门组织锚点另行获得查看权

## backend--task-history

### Requirement: 成功任务操作记录完整版本

#### Scenario: 首次成功写入与后续修改
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::recordsImmutableVersionsAndDeduplicates
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::versionChainCoversCreateEditReviewAndResubmitThroughAuditRecorder
- Assertion scope: 计划断言：保存各次完整结果，后续版本递增，旧版本不被修改；启用前缺失版本不补造

#### Scenario: 添加及移除后重加记录顺序
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::tagHistoryPreservesSelectionOrderAcrossReaddAndRestore
- Assertion scope: 计划断言：对应版本分别记录 B/A 与 A/B，详情和首标签主色遵循各版本顺序，不按标签 id 排序

#### Scenario: 版本记录当前归属事实
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::recordsImmutableVersionsAndDeduplicates
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
- Assertion scope: 计划断言：版本快照记录当时的 `department_id`、`creator_id`、`responsible_user_id` 与状态；每次实际顺延在同一事务只追加一个不可变版本，旧版本完整保留；重复/并发修正未再次改变负责人不追加，失败回滚新增版本；已完成或归档任务不因修正追加版本，不把旧版本字段回写到当前任务

#### Scenario: 旧版本缺字段不推造
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::versionChainCoversCreateEditReviewAndResubmitThroughAuditRecorder
- Assertion scope: 计划断言：返回未知/空历史值并标记，不按当前任务、创建人或组织关系臆造旧快照

### Requirement: 恢复生成新版本并原子审计

#### Scenario: 恢复不带关系
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoreAppendsVersionAndOneSafeAudit
- Assertion scope: 计划断言：当前关联人/标签保留，仅恢复可编辑内容，产生新版本与原格式系统日志；部门、创建者、创建时间与负责人保持当前值

#### Scenario: 无效关系与并发
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::invalidPeopleBlockSelectedRestoreButUncheckedKeepsCurrent
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoreFailureRollsBackAndConcurrentSameTokenHasSingleWinner
- Assertion scope: 计划断言：明确提示并不修改任何任务、关系或版本，取消失效项对应勾选或刷新后可重试

#### Scenario: 恢复标签顺序与任务主色
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::tagHistoryPreservesSelectionOrderAcrossReaddAndRestore
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoreAppendsVersionAndOneSafeAudit
- Assertion scope: 计划断言：恢复后为 B/A 且主色取 B，产生新版本；异常时原子回滚当前顺序和其他写入

#### Scenario: 恢复不覆盖归属与状态
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoreOldUnknownOwnershipKeepsCurrentDepartmentAndResponsible
- Assertion scope: 计划断言：请求被拒绝或整单不采用；当前部门、创建人、负责人、状态和完成时间保持不变，恢复本身不写这些列

#### Scenario: 非当前负责人管理员只读
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::administratorWhoIsNotCurrentResponsibleCannotRestoreEmployeeTask
- Assertion scope: 计划断言：历史可读但恢复返回无权/只读，不因管理员身份或关联人身份绕过唯一维护主体

#### Scenario: 恢复后的审核仅按现行状态机
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoreOldUnknownOwnershipKeepsCurrentDepartmentAndResponsible
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoreRequiresAdminAndCurrentResponsibleWhileArchiveUsesDedicatedReadOnlyRoute
- Assertion scope: 计划断言：按实际操作者与当前唯一审核人执行既有审核/通知合同，状态变化只能由该合同产生；不把旧版本状态当作目标状态，也不因恢复自动通过或新建人工转交

#### Scenario: 归档历史使用独立只读查询
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoreRequiresAdminAndCurrentResponsibleWhileArchiveUsesDedicatedReadOnlyRoute
- Assertion scope: 计划断言：归档阅读只走管理员独立只读 getter，不触发版本记录、恢复、审核或通知；普通恢复 getter 取不到归档任务，任务、版本与负责人保持不变

## backend--task-user

### Requirement: 首页公司十大任务按业务时区与截止时间读取

#### Scenario: 身份只取当前登录用户
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUpcomingHomeSqliteTest.java::filtersSortsAndLimitsInRealSql
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeOnlyKeepsInProgressAndOrdersByDeadline
- Assertion scope: 计划断言：服务端按凭据解析当前用户并只查询该用户的有效关联，忽略任何客户端自报用户标识

#### Scenario: 业务时区跨日边界
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeHonorsEastEightMidnightBoundary
- Assertion scope: 计划断言：十五日任务被排除，十六日零点与十七日任务入选

#### Scenario: 今天已过的时刻仍属于今天
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeUsesBusinessDayStartNotCurrentInstant
- Assertion scope: 计划断言：该任务仍出现在公司十大任务中，不因时刻已过被排除

#### Scenario: 进行中按截止时间排序
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeOnlyKeepsInProgressAndOrdersByDeadline
- Assertion scope: 计划断言：只返回进行中任务，按截止时间与 id 排序；状态筛选发生在截取前十条之前

#### Scenario: 超过十条先过滤排序再截断
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeFiltersAndSortsBeforeLimit
- Assertion scope: 计划断言：先排除不合格任务并排序，再返回最早的十条，不因先截断而漏掉合格任务

#### Scenario: 不足十条返回实际条数
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeReturnsActualCountBelowLimit
- Assertion scope: 计划断言：返回两条真实任务，不补足十条

#### Scenario: 无效关联、删除任务与无权限均排除
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeOnlyKeepsActiveAssignedAndViewableTasks
- Assertion scope: 计划断言：这些任务均不出现在公司十大任务中

#### Scenario: 原左下接口语义不变
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::homeKeepsPendingAndRejectedStatusesTruthful
- Assertion scope: 计划断言：旧接口仍按四键排序返回本人关联任务，右上仅返回按截止时间与 id 排序的进行中任务；首页左下使用本人手选名单

### Requirement: 任务用户关系记录两端标识

#### Scenario: 两端可识别
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::queriesFromBothEndsAgree
- Assertion scope: 计划断言：能确定其任务、关联用户与来源，任务的创建者和当前负责人仍由任务记录表达，不把关联人当作负责人

### Requirement: 关系写入不能绕过任务审核

#### Scenario: 无权限修改关联
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::toBeClosedTaskCannotReplaceAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：拒绝变更，任务和已有关系均保持不变；有效关联人、审核人、历史创建人或管理员身份本身不放行

#### Scenario: 关联写入失败
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::toBeClosedTaskCannotReplaceAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：该次任务及关系创建整体失败，不留下只创建任务或部分关系的结果

#### Scenario: 关联人实际变化触发重判
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::toBeClosedTaskCannotReplaceAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：关联关系写入与任务状态重判在同一事务内完成；负责人本人是当前审核人则即时通过，否则进入待审核

#### Scenario: 关联人原样重放不触发重判
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsRelationWriteWithoutEditPermission
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::toBeClosedTaskCannotReplaceAssignees
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::relationWriteReviewBoundary
- Assertion scope: 计划断言：按幂等成功处理，不触发任务重新判定，任务状态保持不变

### Requirement: 关联人替换独立于任务内容写入

#### Scenario: 仅替换关联人不提交内容
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
- Assertion scope: 计划断言：只调用 `PUT /api/tasks/{taskId}/assignees`，返回状态由当前审核人解析决定，原样重放时保持提交前状态

#### Scenario: 关联人写入不授予审核资格
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
- Assertion scope: 计划断言：该关联事实本身不授予审核或编辑资格；若同一次替换实际改变了进行中任务的关联人集合，任务状态按当前审核人规则重新判定，审核资格仍由动态审核人规则决定

#### Scenario: 关联人变化后响应返回重判状态
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::replacesAssigneeSetAsAWhole
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::relationWriteDoesNotChangeTaskStatus
- Assertion scope: 计划断言：响应返回更新后的关联人集合和 `PENDING_REVIEW` 状态，任务内容、部门、负责人与起止时间不被该请求改写

### Requirement: 任务完成与人事变化不删除关联

#### Scenario: 任务完成保留关联与顺序
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserRelationBoundaryTest.java::completionPreservesAssociationsAndOrder
- Assertion scope: 计划断言：原任务、全部关联及 displayOrder 保留，负责人固定为完成时值；按现有权限和状态筛选读取，不额外停用关系

#### Scenario: 用户离职联动失效
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::taskRelationsSurviveReconcileAndUserFactLoss
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::explicitRemovalDoesNotReactivateOnPersonnelChange
- Assertion scope: 计划断言：其任务关系行与展示顺序保留，但该用户不再因关系取得查看或编辑权；任务按负责人有效性判断是否触发顺延，关联人不自动接替负责人

#### Scenario: 外部权限矩阵直接变更
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::taskRelationsSurviveReconcileAndUserFactLoss
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::explicitRemovalDoesNotReactivateOnPersonnelChange
- Assertion scope: 计划断言：系统在受影响用户下一次业务读取前按当前事实重新判定，不依赖关系行上的静态失效标记，也不承诺外部 SQL 修改后立即同事务触发

#### Scenario: 保留关联随当前资格恢复
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::retainedAssociationRegainsEligibilityWithoutReassignment
- Assertion scope: 计划断言：既有关系与顺序继续生效，无须重新关联；只恢复该关联提供的查看锚点，不恢复已顺延的任务负责人或编辑权

#### Scenario: 显式重新关联可恢复
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::reEnablesTheSameRelationRow
- Assertion scope: 计划断言：同一被显式移除的关系行可恢复，展示顺序初始为空；归档任务因普通 getter 排除而不能重新关联；此操作不改变任务负责人

#### Scenario: 显式移除不因人事恢复
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::explicitRemovalDoesNotReactivateOnPersonnelChange
- Assertion scope: 计划断言：已显式失效的关联不自动恢复；若无其他有效查看锚点，须由当前负责人在可编辑状态下显式重新关联

### Requirement: 待验收与已完成任务仅在人工入口禁止关联替换

#### Scenario: 待关闭替换关联人
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::toBeClosedTaskCannotReplaceAssignees
- Assertion scope: 计划断言：返回状态冲突，关联人与顺序保持不变；待验收的系统顺延不写关联；已完成跳过顺延；归档不插入管理员关联，任务不进入普通 getter

### Requirement: 任务关联人只读且负责人顺延不写关联

#### Scenario: 关联人不能编辑
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
- Assertion scope: 计划断言：服务端按当前唯一维护主体拒绝，任务、关联与通知不变

#### Scenario: 跨部门关联不产生查看路径
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
- Assertion scope: 计划断言：关系行按显式关联合同保留，但该关联身份不增加查看锚点；若该用户另为有效负责人或另有部门组织锚点，仍可按独立锚点查看

#### Scenario: 顺延不新增普通关联
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
- Assertion scope: 计划断言：不新增普通 `task_user` 行，原有关系不变；查看权只来自新负责人人员锚点和部门组织锚点

#### Scenario: 创建人历史关联不授权
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskPermissionTest.java::assigneeReadOnlyNoEdit
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionFallsBackToFounderAndFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
- Assertion scope: 计划断言：不被视为当前有效关联人，不自动补回关系，不因历史关联获得查看/编辑

#### Scenario: 原负责人返回不恢复维护身份
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskReviewTest.java::resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::retainedAssociationRegainsEligibilityWithoutReassignment
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::explicitRemovalDoesNotReactivateOnPersonnelChange
- Assertion scope: 计划断言：不恢复原负责人身份，也不自动新增其关联；当前负责人可在任务可编辑时手动将其加入关联人，加入后仅提供查看锚点

### Requirement: 归档关联保留且仅由独立只读查询访问

#### Scenario: 归档任务关联不可写
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskPreservesExistingRelationsAndRejectsWrites
- Assertion scope: 计划断言：普通 getter 不返回该任务，各写操作均不执行，原关联行/disabled保持不变；归档时 display_order 已清空，写操作不恢复；不新增个人偏好专用的归档授权分支
- Coverage note: TaskClosedLifecycleSqliteTest::archivedTaskPreservesExistingRelationsAndRejectsWrites 已改真实 DepartmentService 路径，断言关联行/disabled 保留、display_order 为 NULL，并保留拒绝写/只读断言。

#### Scenario: 归档不建立管理员关联
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：task_user 行数、用户集合、来源及 disabled 完全不因归档改变；仅该部门任务 display_order 在归档事务置空；不插入管理员行，管理员只读访问不依赖 task_user 关系
- Coverage note: 归档不建立管理员行；清序保留关系行/disabled 由 TaskClosedLifecycleSqliteTest::archivedTaskClearsDisplayOrdersButKeepsRelations 覆盖。

#### Scenario: 管理员只读不补普通关联
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：仅通过独立归档 getter 读取既有关联及历史，不调用关联写入、顺延或通知工作

#### Scenario: 归档清空并释放个人顺序
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveClearsDisplayOrdersAndFreesSlots
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::archiveCleanupKeepsRowsAndReleasesUniqueSlots
- Assertion scope: 计划断言：部门归档事务清空本部门全部任务非空 task_user.display_order，释放 1..10；task_user 行、disabled、任务、历史、审核与通知保持，顺序位可由新活跃任务复用；既有手工名单替换/显式解除关联的正常清 order 路径不变
- Coverage note: 已执行：TaskArchiveWriteSerializationMysqlTest::departmentArchiveClearsDisplayOrdersAndFreesSlots、TaskUserServiceTest::archiveCleanupKeepsRowsAndReleasesUniqueSlots。TaskUser 生命周期测试只在组织 facts 变化后调用 B 读取，不是完整 A 离职/团队写入口。
#### Scenario: 归档清序仅限部门归档且失败回滚
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveOrderCleanupRollsBackAndIsIdempotent
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::completionTeamDisableLeaveAndReadDoNotClearDisplayOrders
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskClearsDisplayOrdersButKeepsRelationsRollback
- Assertion scope: 计划断言：清序在部门归档同一事务/既有部门锁内完成，失败整体回滚；重复归档幂等；完成、团队停用/删除、离职/调岗、普通读取均不清个人顺序，不改任务、历史、审核或通知；既有手工名单替换/显式解除关联正常清 order 不受影响
- Coverage note: 已执行：TaskArchiveWriteSerializationMysqlTest::departmentArchiveOrderCleanupRollsBackAndIsIdempotent、TaskUserServiceTest::completionTeamDisableLeaveAndReadDoNotClearDisplayOrders。未覆盖完整 A 写入口或全链。 同时由 TaskClosedLifecycleSqliteTest::archivedTaskClearsDisplayOrdersButKeepsRelationsRollback 覆盖 SQLite 真实回滚。

## standard--backend-data-access

### Requirement: 一个表一个文件

#### Scenario: 一一对应
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::activeTablesHaveEntityAndRepository
- Assertion scope: 计划断言：每张当前表都有且仅有一个对应的仓储文件与实体文件；已退役的 `user_department`/`user_team` 不在当前表清单，也不得要求实体/仓储文件
- Coverage note: TagTargetRepository/TagTarget、TaskHomeRepository/TaskHome、TaskHomeSlotRepository/TaskHomeSlot 已真实存在并包含在 activeTablesHaveEntityAndRepository 的 24 表断言；嵌套 TaskHomeMappingSqliteTest 真实 SQLite 读取 V24 列。仅 A 旧 8 文件/旧归属退役断言失败，B 表实现不是缺口。

#### Scenario: 关联表不例外
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::activeTablesHaveEntityAndRepository
- Assertion scope: 计划断言：它们各自有独立的仓储与实体文件（如 `task_user`），未被并入两侧任何一方；已退役关联表不得作为当前反例保留文件
- Coverage note: TagTargetRepository/TagTarget、TaskHomeRepository/TaskHome、TaskHomeSlotRepository/TaskHomeSlot 已真实存在并包含在 activeTablesHaveEntityAndRepository 的 24 表断言；嵌套 TaskHomeMappingSqliteTest 真实 SQLite 读取 V24 列。仅 A 旧 8 文件/旧归属退役断言失败，B 表实现不是缺口。

#### Scenario: 不承载单表访问的文件不是例外
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::activeTablesHaveEntityAndRepository
- Assertion scope: 计划断言：只有基类（如 `LogicalRepository`）与 `package-info` 这类基础设施文件；旧 `UserDepartment*`/`UserTeam*` 仓储文件不存在
- Coverage note: TagTargetRepository/TagTarget、TaskHomeRepository/TaskHome、TaskHomeSlotRepository/TaskHomeSlot 已真实存在并包含在 activeTablesHaveEntityAndRepository 的 24 表断言；嵌套 TaskHomeMappingSqliteTest 真实 SQLite 读取 V24 列。仅 A 旧 8 文件/旧归属退役断言失败，B 表实现不是缺口。

### Requirement: 任务普通与归档 getter 分离

#### Scenario: 普通仓储不能读到归档任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::normalAndArchiveGettersHaveDisjointScopes
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects
- Assertion scope: 计划断言：所有普通 getter 均排除所属部门已删除的任务，包含管理员使用普通查询的情况；团队删除或任务完成本身不构成归档

#### Scenario: 管理员归档查询身份校验
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::adminArchiveDetailUsesReadOnlyServiceProjection
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::archiveRejectsNonAdministratorAtServiceBoundary
- Assertion scope: 计划断言：在读取归档任务前拒绝；只有真实管理员身份可调用，不能由自报角色或普通任务权限代替

#### Scenario: 归档 getter 只返回派生归档任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::normalAndArchiveGettersHaveDisjointScopes
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedCollectionFiltersDepartmentBeforePagingAndHasNoSideEffects
- Assertion scope: 计划断言：集合及计数只包含所属部门已逻辑删除的归档任务，单项查询不返回普通任务；团队删除和任务完成均不使任务进入归档结果

#### Scenario: 归档只读结果不进入自动工作
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskArchiveWriteSerializationMysqlTest.java::departmentArchiveSerializesTaskWrites
  - [X] pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java::archivedTaskOnlyUsesAdministratorReadProjection
- Assertion scope: 计划断言：不调用普通任务 getter 或返回可继续写入的任务实体，不触发顺延、审核、通知或其他自动写工作；自动工作调用链不能反向使用归档 getter

## standard--backend-data-model-common

### Requirement: 任务归属字段非空且单值

#### Scenario: 任务当前归属非空
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::nonNullOwnershipAndMigrationCheck
- Assertion scope: 计划断言：其 `department_id` 与 `responsible_user_id` 均非空且引用真实记录，不出现无部门或无负责人任务

#### Scenario: 负责人只由系统顺延改写
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskOwnershipColumnsAndResponsibleDefaults
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::legacyOwnerAndDepartmentFieldsRejected
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::readOnlyDepartmentAndResponsible
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::resubmitRejectsLegacyOwnerAndDepartmentFields
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::reviewRejectsLegacyOwnerAndDepartmentFields
  - [X] pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::assigneesRejectLegacyOwnerAndDepartmentFields
  - [X] pandora_server/src/com/pandora/server/tests/TagControllerHttpTest.java::addRejectsUnexpectedJsonBodyWithoutServiceWrite
  - [X] pandora_server/src/com/pandora/server/tests/TagControllerHttpTest.java::removeRejectsUnexpectedJsonBodyWithoutServiceWrite
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::responsibleSuccessionAppendsExactlyOneVersion
- Assertion scope: 计划断言：整单返回 400 `VALIDATION_FAILED`，其它字段也不写入；负责人只在创建初始或未完成且未归档的系统顺延事务中写入，已完成不可改写，任务版本不得被当作当前负责人来源

#### Scenario: 历史版本不约束当前事实
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoreOldUnknownOwnershipKeepsCurrentDepartmentAndResponsible
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::restoreRequiresAdminAndCurrentResponsibleWhileArchiveUsesDedicatedReadOnlyRoute
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::versionChainCoversCreateEditReviewAndResubmitThroughAuditRecorder
- Assertion scope: 计划断言：版本中的空部门/负责人或缺字段只作历史审计，不被应用到当前任务，也不通过读取触发顺延

### Requirement: 实体与关系只做逻辑删除并保留历史

#### Scenario: 删除即标记
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::taskRelationsSurviveReconcileAndUserFactLoss
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::reconcileAllDoesNotTouchTaskRelations
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeletionDisablesMembership
- Assertion scope: 计划断言：按该实体的业务合同处理：任务进入已完成且保留负责人、关联和个人顺序，不设置独立删除标记；其他允许停用的实体才置失效，记录仍在存储中；部门归档不删除任务或业务历史
- Coverage note: A 外部依赖：旧 user_department/user_team 及旧 8 文件尚未退役；B 当前实体/关系仓储断言不受影响。

#### Scenario: 数据访问层仅保留窄删除
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::taskRelationsSurviveReconcileAndUserFactLoss
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::reconcileAllDoesNotTouchTaskRelations
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeletionDisablesMembership
- Assertion scope: 计划断言：不存在针对业务实体表或 `task_user` 的物理删除方法；显式移除也只置失效
- Coverage note: A 外部依赖：旧 user_department/user_team 及旧 8 文件尚未退役；B 当前实体/关系仓储断言不受影响。

#### Scenario: 显式手动关系行物理移除
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::taskRelationsSurviveReconcileAndUserFactLoss
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::reconcileAllDoesNotTouchTaskRelations
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeletionDisablesMembership
- Assertion scope: 计划断言：关系行被置失效并保留，用户与任务实体保留；不存在业务实体物理移除路径
- Coverage note: A 外部依赖：旧 user_department/user_team 及旧 8 文件尚未退役；B 当前实体/关系仓储断言不受影响。

#### Scenario: 自动失效不是物理删除
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::taskRelationsSurviveReconcileAndUserFactLoss
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::reconcileAllDoesNotTouchTaskRelations
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeletionDisablesMembership
- Assertion scope: 计划断言：任务关联、通知收件关系与历史行按各自合同保留；任务负责人顺延也不新增/删除普通任务关联
- Coverage note: A 外部依赖：旧 user_department/user_team 及旧 8 文件尚未退役；B 当前实体/关系仓储断言不受影响。

#### Scenario: 旧归属表退役是模型退役例外
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::taskRelationsSurviveReconcileAndUserFactLoss
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::reconcileAllDoesNotTouchTaskRelations
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::teamDeletionDisablesMembership
- Assertion scope: 计划断言：两张旧表允许被 `DROP`，其历史只保留在 `business_audit_log`；业务实体、任务关联、通知与任务版本不被物理删除
- Coverage note: A 外部依赖：旧 user_department/user_team 及旧 8 文件尚未退役；B 当前实体/关系仓储断言不受影响。

#### Scenario: 评论无逻辑删除回退
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/CommentAppendOnlyContractTest.java::oldDeleteRouteDoesNotExistOrReachBusinessMethods
  - [X] pandora_server/src/com/pandora/server/tests/CommentAppendOnlyContractTest.java::controllerServiceRepositoryAndEntityDoNotExposeDeletionOrRestoreCapabilities
- Assertion scope: 计划断言：不提供删除、停用或恢复方法，公共逻辑删除约定不为禁删评论新增能力；旧 disabled 仅作不可写历史数据过滤标记

### Requirement: 目标 schema 与契约启动校验

#### Scenario: 任务删除列不属于目标 schema
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskDisabledColumnIsRetired
- Assertion scope: 计划断言：`task.disabled` 不存在，Task 无对应字段或方法，任务删除接口未注册；其他实体与任务关联自身的失效字段不被本次退役误删

#### Scenario: 新列缺失阻止启动
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::startupSchemaContractRejectsLegacyAndHalfModel
  - [ ] pandora_actions/test/organization_contract_test.dart::runtimeContractHasNoLegacyOperations
- Assertion scope: 计划断言：启动失败并报告缺失列，不开放业务接口
- Coverage note: TaskSchemaContractTest.startupSchemaContractRejectsLegacyAndHalfModel 覆盖缺失列/旧表/旧 bean/旧路由的单元校验；生产启动仍受 A 旧 8 文件/旧表退役未完成影响，未宣称启动通过。

#### Scenario: 旧表存在阻止启动
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::startupSchemaContractRejectsLegacyAndHalfModel
  - [ ] pandora_actions/test/organization_contract_test.dart::runtimeContractHasNoLegacyOperations
- Assertion scope: 计划断言：启动失败并报告模型未退役，不注册旧路由、不读取旧表
- Coverage note: TaskSchemaContractTest.startupSchemaContractRejectsLegacyAndHalfModel 覆盖缺失列/旧表/旧 bean/旧路由的单元校验；生产启动仍受 A 旧 8 文件/旧表退役未完成影响，未宣称启动通过。

#### Scenario: 旧契约入口未注册
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::startupSchemaContractRejectsLegacyAndHalfModel
  - [ ] pandora_actions/test/organization_contract_test.dart::runtimeContractHasNoLegacyOperations
- Assertion scope: 计划断言：旧 `/api/user-departments`、`/api/users/{userId}/teams`、团队成员写接口及其 operation 不存在；旧客户端调用返回 404，不被别名或 fallback 接管
- Coverage note: TaskSchemaContractTest.startupSchemaContractRejectsLegacyAndHalfModel 覆盖缺失列/旧表/旧 bean/旧路由的单元校验；生产启动仍受 A 旧 8 文件/旧表退役未完成影响，未宣称启动通过。

#### Scenario: 校验只读
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::startupSchemaContractRejectsLegacyAndHalfModel
  - [ ] pandora_actions/test/organization_contract_test.dart::runtimeContractHasNoLegacyOperations
- Assertion scope: 计划断言：只报告并停止启动，不修改 schema、不回填字段、不触发任务/通知修正
- Coverage note: TaskSchemaContractTest.startupSchemaContractRejectsLegacyAndHalfModel 覆盖缺失列/旧表/旧 bean/旧路由的单元校验；生产启动仍受 A 旧 8 文件/旧表退役未完成影响，未宣称启动通过。

### Requirement: 任务归档仅由部门逻辑删除派生

#### Scenario: 归档无任务写入及独立字段
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::archiveDerivedOnlyFromDepartmentDeletion
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::archiveCleanupKeepsRowsAndReleasesUniqueSlots
- Assertion scope: 计划断言：任务归档完全由 task.department_id 指向的部门删除事实派生，不增加归档列，不写任务字段/历史；task_user 仅在同一归档事务清空本部门任务 display_order，关系行/disabled保留；其他组织逻辑删除字段保留
- Coverage note: 现有 schema 断言覆盖字段/派生；清序、行/disabled 保留与唯一槽位释放由已执行 TaskUserServiceTest::archiveCleanupKeepsRowsAndReleasesUniqueSlots 覆盖。

#### Scenario: 完成与归档独立
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion
  - [X] pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java::closedIsLifecycleStateNotDeleteState
- Assertion scope: 计划断言：前者仅已完成而未归档，后者均为归档且状态保持原值；归档不强制完成，完成也不触发归档
