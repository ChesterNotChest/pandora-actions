# Test Plan

## backend--task

### Requirement: 任务审核人按当前任务负责人与组织事实解析

#### Scenario: 部门老总与团队长创建任务需要审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::departmentHeadCreationEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::teamLeadAndEmployeeCreationEntersPendingReview
- Assertion scope: 部门老总、团队长与员工创建任务均保存为 `PENDING_REVIEW`，不因职位较高而免审；响应 `notice` 不再按实际审核人数量生成。
- Coverage note: 顶级职位的免审路径见下一条。

#### Scenario: 顶级职位创建任务免审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelCreatesInProgress
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorCreatesWithoutReviewButEditRequiresFounder
- Assertion scope: 管理员与创始人创建直接进入 `IN_PROGRESS`；管理员创建持久化一条操作者为实际管理员的 `TASK_REVIEW_APPROVED`，不产生 `TASK_REVIEW_REQUESTED`；后续编辑才进入待审核并由创始人审核。
- Coverage note: 未单独删除创始人账号验证“管理员创建不依赖是否存在创始人”；现有断言已证明管理员创建直接进行中且无审核请求。

#### Scenario: 无实际上级账号不影响判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelWithoutActualSuperiorStaysInProgress
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::employeeWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::departmentHeadWithoutActualSuperiorStillEntersPendingReview
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 团队负责人空缺时回退部门负责人，部门负责人本人被排除后回退创始人；移除实际账号后仍按结构槽解析；不自动通过，不生成“缺少审核人”提示。

#### Scenario: 审核范围不可配置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::reviewPolicyTypeIsRetired
- Assertion scope: 旧 `TaskReviewPolicy` 源文件不存在且生产/测试源码无引用；`application.yml` 不出现 `review` 加 `start/level/layer` 的审核起始层配置。
- Coverage note: 该检查针对源码与部署配置；运行期动态覆盖入口未另设 API 检查。

#### Scenario: 当前负责人是普通团队成员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::employeeWithoutActualSuperiorStillEntersPendingReview
- Assertion scope: 团队成员由所属团队有效负责人审核；团队负责人空缺或离职时回退部门负责人，不选同部门其他团队负责人。
- Coverage note: 部门负责人也空缺时回退创始人的同一条链路未在该用例直接构造；部门直属成员的“负责人空缺回退创始人”在 `teamDeptFounderFallback` 中另有断言。

#### Scenario: 当前负责人是部门直属成员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentHeadDepartureOnDirectEmployeeTaskMovesToFounderThenNewHead
- Assertion scope: 部门直属成员由部门负责人审核，不虚构团队负责人；部门负责人空缺或离职时由创始人审核，同一开放请求在补任新负责人后转交且任务状态、负责人和轮次不变。

#### Scenario: 当前负责人是部门负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::departmentHeadWithoutActualSuperiorStillEntersPendingReview
- Assertion scope: 部门负责人本人不作为自己的上级，审核人回退创始人；任务保持待审核，不自动通过。

#### Scenario: 当前负责人是创始人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelCreatesInProgress
- Assertion scope: 创始人兜底为本人并允许自审；管理员负责人仍解析到创始人审核；创始人创建进入进行中。

#### Scenario: 同部门换团队后审核人变化但负责人不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::sameDepartmentTeamChangeKeepsResponsibleAndHistoryRecipients
- Assertion scope: 同部门换团队后负责人、创建人、任务部门、状态和通知轮次不变；旧团队负责人被拒绝，新团队负责人可读取并处理同一开放请求；历史结果与评论收件关系不重建。

#### Scenario: 离职顺延后创始人审核部门负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 员工离职后任务负责人顺延部门老总，任务仍待审核；旧团队长失权，创始人取得同一开放请求并实际审核；状态不自动通过，只追加一条顺延版本。
- Coverage note: 由部门负责人兜底为任务负责人后由创始人审核；未构造部门负责人之上还有更近负责人的分支。

#### Scenario: 旧审核人不能继续审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCurrentFactsMysqlTest.java::oldTeamLeaderCannotApproveAfterCommittedHrChange
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::nonCurrentIdentitiesCannotReviewPending
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::oldTeamLeadCannotReviewClosureAfterTeamMove
- Assertion scope: 真实 MySQL 当前事实下旧团队长审核返回 `FORBIDDEN`，任务状态、负责人、关联、标签与通知均不变且不追加版本；历史创建人/普通关联/全局身份同样不能审核待审或待验收任务，失败后详情与关联行保持一致。

## backend--notification

### Requirement: 请求按处理权限投递而结果按任务相关性投递

#### Scenario: 部门老总与团队长共同收到请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationAccessEndToEndMysqlTest.java::notificationsFollowRealOrganizationScopeAndKeepHistoricalMembership
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::requestRequiresActiveProcessingAndViewingRights
- Assertion scope: 真实组织夹具中开放审核请求只有当前团队长一条收件关系，部门直属成员任务只有部门负责人一条；请求投递只取当前唯一审核人，不取更远负责人、历史创建人或仅有查看权者。单测另行断言保存的收件集合只含当前审核人。
- Coverage note: 真实夹具直接统计了收件关系；未在同一用例逐项断言部门老总与历史创建人的通知行均为零。

#### Scenario: 结果接收者去重

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::historicalRelationPersistsButIneligibleRecipientsAreDenied
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata
- Assertion scope: 结果候选为当前负责人与有效关联人的去重并集；失去查看权限者不再新增关系，详情读取返回 `FORBIDDEN`，真实 MySQL 列表中剔除该历史结果且不写已读。
- Coverage note: 既有关系行保留未在同一用例直接查询；该行保留由数据模型/刷新测试另覆盖。

#### Scenario: 没有合法处理人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NoEligibleProcessorNotificationMysqlTest.java::creationWithoutReviewerRejectsWithoutTaskOrNotificationWrites
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::emptyAuthoritativeCandidateCreatesNoRelationResultOrRound
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::teamDeptFounderFallback
- Assertion scope: 无审核人时可继续按当前负责人/创始人兜底解析；没有有效创始人时解析结果为空；创建失败不写入任务、通知或收件关系；刷新空候选不产生关系、结果或新轮次，也不自动通过。

#### Scenario: 创始人经部门锚点收到管理员任务的审核请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::personAndDepartmentAnchorUnion
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorCreatesWithoutReviewButEditRequiresFounder
- Assertion scope: 创始人可经部门锚点查看管理员任务；管理员创建仍不产生 `TASK_REVIEW_REQUESTED` 或待处理收件关系，创建只留下管理员操作者的一条通过结果；后续编辑才产生创始人可处理的请求。
- Coverage note: 未在该业务用例内直接断言创始人能查看管理员任务；查看锚点由 `TaskPermissionTest` 单独覆盖。

#### Scenario: 负责人顺延后请求改投新审核人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::teamLeadDepartureKeepsEmployeeResponsibleAndNewLeadReviewsSameRequest
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
- Assertion scope: 顺延或换组后沿用同一开放请求与通知轮次，新审核人取得当前收件资格并可处理，旧审核人失权；任务状态、负责人和轮次不被自动改写，既有历史关系行保留但不放行。

#### Scenario: 历史创建人不是结果收件人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::historicalCreatorWithoutCurrentRelationIsNotResultRecipient
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationServiceTest.java::resultsDeduplicateCreatorAndOnlyNotifyActiveVisibleAssociates
- Assertion scope: 当前负责人不同于创建人时，结果收件集合只含当前负责人与有效关联人，历史创建人即使无当前关系也被排除；创建人同时是负责人时仍以当前负责人身份收到一条。
- Coverage note: 新用例用单测构造“创建人 5、负责人 9、关联人 6”的结果投递；未在真实 HTTP/MySQL 流程中重跑该身份组合。

#### Scenario: 自审结果包含本人且不生成请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::automaticApprovalUsesResultRecipientsAndNeverNeedsProcessing
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptCreationApprovesAfterInitialAssigneesAreSaved
- Assertion scope: 自审不生成待处理请求；结果收件集合包含作为当前负责人的实际操作者本人与有效关联人并去重；结果详情 `NOT_REQUIRED`、不可处理、无请求关联。

### Requirement: 自审通过产生即时审核通过结果

#### Scenario: 免审创建即时通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptCreationApprovesAfterInitialAssigneesAreSaved
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorCreatesWithoutReviewButEditRequiresFounder
- Assertion scope: 创建进入 `IN_PROGRESS`，只产生一条 `TASK_REVIEW_APPROVED`，没有 `TASK_REVIEW_REQUESTED` 或 `TASK_CONTENT_UPDATED`；收件人为当前负责人与有效关联人；管理员创建时事件操作者为实际管理员；没有活动请求。

#### Scenario: 免审实际编辑即时通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptContentAssigneeAndTagEditsEachApproveOnce
- Assertion scope: 内容、关联人和标签每次实际变更各新增一条 `TASK_REVIEW_APPROVED`；不产生内容更新或审核请求；收件人按变更后的当前负责人与有效关联人计算；任务保持 `IN_PROGRESS`。

#### Scenario: 无变化保存不通知

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptNoOpContentAssigneeAndTagEditsDoNotNotify
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::unchangedContentDoesNotReopenReview
- Assertion scope: 重复保存相同内容、关联集合和标签集合后，通过、分配、请求和内容更新事件计数均不变；任务仍为 `IN_PROGRESS`。

#### Scenario: 免审重新提交隔离旧轮次

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::exemptResubmissionApprovesWithoutReopeningOldRequest
- Assertion scope: 已驳回任务由当前负责人重提后进入 `IN_PROGRESS`，只新增一条通过结果，旧请求仍为原处理结果且旧审核人读取被拒；`requireCurrentRequest` 对旧请求返回 `STATE_CONFLICT`，不制造新的待处理请求。

#### Scenario: 即时通过通知失败回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::automaticApprovalRecipientFailureRollsBackMutation
- Assertion scope: 注入收件关系写入失败后，创建、实际编辑和重新提交均整体回滚；不保留任务、通知、半条结果或通知轮次变化，重新提交失败后仍为 `REJECTED`。
- Coverage note: 未对验收完成路径注入同样的收件失败。

#### Scenario: 最高层本人验收即时完成

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::completeImmediatelyPublishesClosedResultWithoutRequest
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskCloseReviewTest.java::founderSelfClosesAndAdminRequiresFounderReview
- Assertion scope: 创始人作为当前负责人自审验收产生自动 `TASK_CLOSED`；结果无请求关联，既有开放验收请求被 `SUPERSEDED` 且活动请求标识清空；管理员作为负责人仍需创始人审核。
- Coverage note: 未直接统计 `TASK_CLOSE_REQUESTED` 事件为零，也未逐项断言验收结果收件人集合或注入验收通知失败回滚。

#### Scenario: 最高层实际编辑待审核任务即时通过

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewTest.java::pendingEditByCurrentSelfReviewerImmediatelyApproves
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskReviewNotificationMergeTest.java::selfReviewApprovesPendingTaskWithoutAnotherRequest
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskNotificationInboxContractTest.java::approveImmediatelySupersedesActiveRequestBoundary
- Assertion scope: 待审核任务由当前审核人本人实际编辑后进入 `IN_PROGRESS`，内容确实更新；只调用一次即时通过，不新建请求；既有活动请求被取代并清空。
- Coverage note: 覆盖创始人作为当前审核人；管理员在待审核任务上实际编辑的同类路径未单独覆盖。

#### Scenario: 非负责人审核人不能编辑触发自审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskReviewPolicyPartitionTest.java::oldReviewerAndGlobalRoleDenied
- Assertion scope: 当前审核人不是任务负责人时 `canEdit` 为 false，审核身份不取得维护权，也不触发自审；审核判定不改变任务状态。
- Coverage note: 这是权限层断言；未在服务层断言编辑请求返回 `FORBIDDEN` 且内容、状态、轮次与通知均未变化。

#### Scenario: 顺延不产生自审结果

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::rejectedTaskSuccessionDoesNotRebuildHistoricalResultOrCommentRecipients
- Assertion scope: 离职顺延后任务保持待审核或已驳回，不自动通过/完成；活动请求、通知轮次、既有结果与评论收件集合不变，不追加新结果或为接任人重建历史关系。
- Coverage note: 用例比较状态、请求、轮次和收件集合；未直接查询 `TASK_REVIEW_APPROVED` 事件数为零。

## backend--role-permission

### Requirement: 管理端仅允许当前在职管理员准入

#### Scenario: 员工以有效凭据登录管理端

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::nonAdminsCannotLoginToWeb
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::employeeCannotLoginToAdminConsole
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
- Assertion scope: 所有已认证职位中仅管理员获得 `GRANTED` Web 会话；其他职位返回 `403`、`adminAdmission=DENIED` 且不签发令牌；员工的员工端登录保持 `NOT_APPLICABLE`；真实 HTTP 流程中管理员会话可访问 `/api/admin/auth/me`，员工登录管理端被拒但员工端资料可用。

#### Scenario: 职位变化不使管理端会话失效

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::demotedAdminCannotRestoreWebSession
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::positionChangeDeniesAdminSession
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
- Assertion scope: 管理员降为员工后，旧 Web 会话在 `/api/admin/auth/me`、`/api/users/active-count` 及会话校验中均返回 `403 DENIED`，不能凭旧会话继续访问。
- Coverage note: 场景名保留旧锚点；当前规格正文要求失权后拒绝准入，断言以该行为为准。

#### Scenario: 凭据错误与停用账号仍被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::credentialFailuresAreIndistinguishable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::invalidOrDisabledCredentialsNeverReadPosition
- Assertion scope: 未知账号、错误密码与停用账号返回同一 `401 UNAUTHENTICATED`、同一文案，不返回 `adminAdmission` 或会话数据；失败路径不读取职位。

#### Scenario: 资源权限矩阵保持不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::founderAndRelatedAdminHttp
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::adminBusinessDenialKeepsWebAdmission
- Assertion scope: 管理员用合法 `name` + `customerType=ENTERPRISE` 请求 `POST /api/customers` 返回 `403 FORBIDDEN`，错误字段不含 `adminAdmission`；同一真实 Web 会话随后访问 `/api/admin/auth/me` 仍成功，业务拒绝不等同于准入拒绝。
- Coverage note: `CustomerHttpTest` 使用测试认证令牌覆盖资源矩阵；新增真实会话用例覆盖准入保持。

### Requirement: Web 准入不赋予额外服务权限

#### Scenario: 员工登录与受限服务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::adminBusinessDenialKeepsWebAdmission
- Assertion scope: 员工端令牌访问 `/api/admin/auth/me` 被拒，但可访问 `/api/profile`；管理员 Web 会话创建客户仍被资源权限拒绝，随后管理端准入检查仍成功；登录成功不扩大业务权限。
- Coverage note: 员工端受限服务由员工端资料与管理员会话路径分别覆盖，未穷举所有资源操作。

## backend--user

### Requirement: 不泄露账号存在性且凭据失败先于准入

#### Scenario: 无枚举入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::missingOrForgedCredentialsAreUnauthenticated
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::credentialFailuresAreIndistinguishable
- Assertion scope: 管理端登录对未知账号、错误密码和停用账号返回同一失败且不含账号存在性字段；无令牌或伪造令牌访问认证会话返回统一 `401`，不泄露账号状态。
- Coverage note: 只覆盖登录与会话路由的响应；未枚举认证控制器全部公开路由，仓库级“无枚举入口”仍需人工审查。

#### Scenario: 凭据失败先于任何登录规则

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::invalidOrDisabledCredentialsNeverReadPosition
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::credentialFailuresAreIndistinguishable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable
- Assertion scope: 错误密码或停用账号在读取职位之前即返回统一认证失败；HTTP 响应无 `adminAdmission`、无数据、无账号存在性差异。

#### Scenario: 有效凭据不因职位被额外拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::nonAdminsCannotLoginToWeb
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::employeeCannotLoginToAdminConsole
- Assertion scope: 账号有效、凭据正确时仍按当前职位校验 Web 准入；非管理员得到 `DENIED` 且不签发 Web 会话，员工端登录合同不受影响。

### Requirement: 账号由具备管理权限的人员建立并自动生成初始密码

#### Scenario: 建立人员时自动生成初始密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
- Assertion scope: 创建返回由系统生成的一次性初始密码，长度与字节上限合法，响应 JSON 包含该密码，存储散列可匹配且不含明文；新员工可用该初始密码完成员工端登录。

#### Scenario: 录入请求不决定初始密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::createRequestCarriesNoPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::unknownFieldsOnUserRequestsAreRejectedOverHttp
- Assertion scope: `CreateRequest` 记录组件不含任何 password 字段，调用方不能提交自选密码；携带形状外字段的 HTTP 创建/更新整单 `400` 且不写入。
- Coverage note: 结构级断言加未知字段拒绝；未专门以 `password` 字段名发一次 HTTP 请求。

#### Scenario: 列表与详情不返回密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::readShapesCarryNoPassword
- Assertion scope: `UserDtos.Summary` 与 `UserDtos.Detail` 的记录组件均不含 password 字段，因此列表与详情序列化不出现初始密码、当前密码或散列。
- Coverage note: 这是响应形状断言；未逐字段比对真实 JSON 响应。

### Requirement: 首个管理员沿用部署期授权初始化

#### Scenario: 部署期建立首个管理员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::registersOnEmptyDatabase
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AdminSetupHttpMysqlTest.java::emptyApplicationRegistersWithFixedCode
- Assertion scope: 空库保持待设置；固定设置码注册成功后状态完成，唯一管理员散列接受自选密码；全应用 HTTP 用例验证真实待设置状态、固定码注册和 Web 登录。

#### Scenario: 可选配置不是本轮必须功能

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AdminSetupFixedCodeTest.java::fixedCodeIgnoresLegacySettingsInBothProfiles
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AdminSetupHttpMysqlTest.java::emptyApplicationRegistersWithFixedCode
- Assertion scope: 在 `dev`、`prod` profile 注入旧 `ADMIN_SETUP_CODE_SHA256` 后，配置值被拒且首层校验前不访问数据库；全应用用例中旧 bootstrap 配置不建号，旧码被拒，固定码通过并完成注册。
- Coverage note: 全应用用例使用 `test` profile；双 profile 配置无效性由独立上下文覆盖。

#### Scenario: 不存在登录期建号入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AdminSetupHttpMysqlTest.java::emptyApplicationRegistersWithFixedCode
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::failedRegistrationKeepsLegacyState
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AdminSetupFixedCodeTest.java::repeatedWrongSetupCodesAreRateLimitedBeforeDatabaseReads
- Assertion scope: 未持有效设置码的注册请求返回 `403` 且不创建账号；错误码与缺失码返回同一业务提示；持有有效码但用户名冲突返回 `409`；拒绝响应不暴露账号存在性；同一来源连续错误设置码达到阈值后返回 `429`，且在设置码校验失败前不读取数据库或账号仓储。
- Coverage note: 建号入口是独立设置端点而非登录接口；未用路由清单断言不存在其他登录期建号入口。新增频控用例使用真实 `LoginAttemptGuard` 与 mock 仓储。

### Requirement: 管理员账号最多一个

#### Scenario: 首次注册接管管理员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::registrationReplacesLegacyAdministrators
- Assertion scope: 注册后唯一管理员为新账号，在职与停用旧管理员均降为员工并清除过渡标记，旧会话被撤销，旧账号审计记录保留，新账号散列接受自选密码。
- Coverage note: 账号与会话使用聚合断言，未按旧账号 ID 逐条比较；接管后的 HTTP 登录未在该用例内执行，空库 HTTP 冒烟用例覆盖新管理员 Web 登录。

#### Scenario: 注册未成功时保留原管理员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::failedRegistrationKeepsLegacyState
- Assertion scope: 缺失/错误设置码、用户名冲突及完成标记提交前注入写入失败均被拒绝；最终待设置状态、旧管理员数量、未撤销会话和样本审计记录保留，失败用户名不存在。
- Coverage note: 只在全部拒绝及回滚后检查聚合结果；未在每次失败后分别建立独立快照，也未逐条比较旧账号与会话字段。

#### Scenario: 并发和重复注册

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::onlyOneConcurrentRegistrationSucceeds
- Assertion scope: 两个并发注册只成功一个；完成后有效设置码重试返回 `409`；竞争失败者与重放用户名均未创建；状态完成且所有账号中仅一名管理员。
- Coverage note: 未直接比对唯一管理员用户名与成功请求，也未逐条比较失败前后的既有账号字段。

#### Scenario: 第二名管理员写入被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::rejectsSecondAdministrator
- Assertion scope: 完成设置后，更新既有账号、插入新管理员、创建过渡标记绕过唯一约束均被数据库约束拒绝，最终管理员数量仍为一。

## frontend--admin-shell

### Requirement: 管理端仅允许当前在职管理员准入

#### Scenario: 非管理员以有效凭据登录

- Test/check:
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::准入被拒时不进入工作区且不持久化
  - [X] pandora_actions/test/admin/shell/admin_auth_adapter_test.dart::服务端 denied：职位名是管理员也不进入工作区
- Assertion scope: 服务端拒绝准入时登录结果为失败、未登录且不写本机会话；准入被拒的会话不渲染工作区或导航，只显示无资格说明。
- Coverage note: 控制器用例未直接断言登录页组件仍在；适配层用例断言不进入工作区。未真实提交非管理员凭据到后端。

#### Scenario: 职位变更不触发登录资格拒绝

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::服务端明确拒绝准入后清除管理端登录态并返回登录页
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::降级只清管理端键：员工端会话与存储保持不变
- Assertion scope: 工作区收到服务端准入拒绝后清除管理端会话并回到登录页，员工端会话与存储保持不变；普通业务 `403` 不触发该清理。
- Coverage note: 场景名保留旧锚点；实际断言按当前规格的“失权即清理 Web 会话”行为。

#### Scenario: 未知账号、错误密码与停用账号同一失败

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::unknownWrongDisabled_showSameAuthFailure
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable
- Assertion scope: 未知账号、错误密码、停用账号三种状态均映射为未登录，展示同一条认证失败，文案不含职位、停用或不存在；后端 HTTP 对三种输入返回同一 `401`，不签发会话。
- Coverage note: 前端用例用同一失败构造模拟三种输入并检查文案/状态，未真实提交三次；后端 HTTP 用例覆盖真实三次提交。

#### Scenario: 凭据错误仍被拒绝

- Test/check:
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::凭据错误时保持未登录并保留失败原因
- Assertion scope: 凭据错误后控制器保持未登录、主体为空，失败原因保留且不归因职位。
- Coverage note: 未直接断言界面停留在登录页并渲染统一文案；该 UI 断言仍为缺口。

#### Scenario: 登录开放不扩大业务权限

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::普通业务权限不足不触发退出管理端
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::无权限读取显示权限态，文案统一
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::普通 403 只记录失败，不登出也不清存储
- Assertion scope: 普通业务 `403` 只记录失败，不清管理端会话、不跳登录；页面显示统一无权限文案，不把业务拒绝解释为准入拒绝。

### Requirement: 首次打开管理端自动显示管理员注册

#### Scenario: 待设置时自动显示

- Test/check:
  - [X] pandora_actions/test/admin/shell/single_admin_web_test.dart::pending administrator setup opens registration automatically
  - [X] pandora_actions/test/admin/shell/single_admin_web_test.dart::setup status failure retries to registration
  - [X] pandora_actions/test/admin/shell/single_admin_web_test.dart::setup status failure retries to login
- Assertion scope: 待设置时无需点击即显示注册页及登录名、姓名、密码、确认、邮箱、手机号、内部设置码字段，可返回既有登录；状态查询失败时显示错误与“重试”按钮。
- Coverage note: 状态接口以 `pending=true/false` 表达待设置/完成；HTTP 用例断言该字段的 true/false，未单独断言响应无其他字段。两条重试用例断言实际再次查询、无 Flutter 异常，且按新状态分别进入注册页或登录页。

#### Scenario: 注册表单提交

- Test/check:
  - [X] pandora_actions/test/admin/shell/single_admin_web_test.dart::registration validates retries and goes to login
- Assertion scope: 两次密码不一致时不发请求并提示；接口失败后显示错误、保留已输入用户名并允许直接重试；成功后回到登录；再次打开且状态完成时不再显示注册页。

### Requirement: 管理员在 Web 修改本人密码

#### Scenario: 管理员本人改密

- Test/check:
  - [X] pandora_actions/test/admin/shell/single_admin_web_test.dart::管理员本人改密
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::changeOwnPasswordRevokesAllSessions
- Assertion scope: 确认不一致不发送请求；匹配时调用本人改密接口，服务端拒绝时保留对话框并显示错误，成功后关闭对话框；真实 HTTP 流程确认旧会话撤销、旧密码被拒、新密码可登录；服务端本人改密撤销会话。
- Coverage note: 表单用例只断言改密对话框关闭，未断言界面返回登录页；真实会话与登录跳转仍待浏览器审阅。
