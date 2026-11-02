# Test Plan

Mapping only. Each concrete test/check locator has its own nested checkbox: `[X]` means the named test/check exists and its declared assertions were verified from test code; `[ ]` means the test, mapping, or assertions are planned or unconfirmed. A checkbox never means the test ran or passed.

## backend--task

### Requirement: 任务详情提供审核资格投影

#### Scenario: 待审核任务对合格上级可审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityTrueForEligiblePendingReviewer
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::detailSerializesReviewEligibility
- Assertion scope: 待审核任务由当前组织范围内严格上级读取时 `reviewEligible=true`；详情 JSON 实际包含该字段。API 用例只验证序列化，服务层用例验证投影计算。
- Coverage note: 两个用例为本次新增，映射已核对；组织范围真实 SQL 由既有 `OrganizationSubordinateSqliteTest` 覆盖 `canReview`，尚未直接断言投影字段。后端用例不验证客户端请求行为；“不扫描目录”由前端用例 `审核资格只消费服务端投影且不扫描组织目录` 覆盖。

#### Scenario: 本人不能审核自己的任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForCreator
- Assertion scope: 创建者读取自己的待审核任务 `reviewEligible=false`；同一用户直接审核仍被拒绝。
- Coverage note: 本次新增；现有 `TaskPermissionTest`/`TaskReviewTest` 已覆盖本人不能审核，但没有断言详情投影。

#### Scenario: 不可审核状态一律为 false

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForNonReviewableStates
- Assertion scope: 合格上级读取进行中、已驳回与已关闭任务时 `reviewEligible=false`，且不会退回职位比较。
- Coverage note: 本次新增；三个状态在同一用例中逐态读取。

#### Scenario: 待关闭任务对合格上级可审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityTrueForEligibleClosureReviewer
- Assertion scope: 员工申请关闭后，当前组织范围内严格上级读取待关闭详情 `reviewEligible=true`。
- Coverage note: 本次新增；关闭状态机本身已有 `TaskReviewTest`，投影字段尚无断言。

#### Scenario: 组织范围外或创建者同级更高不授予审核

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForAssociatedButDeniedReviewer
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForPeerOrHigherCreator
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::teamLeadExcludesOtherTeamEvenInSameDepartment
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::departmentIncludesDirectAndBothTeamMembersButNotOtherDepartment
- Assertion scope: 关联了任务但审核资格被组织范围拒绝的查看者得到 `reviewEligible=false`；创建者与查看者同级或更高的关联查看者也得到 false；SQLite 用例分别证明团队长拒绝同部门其他团队、部门老总拒绝其他部门时 `canReview=false`。
- Coverage note: 两个服务层用例用受控替身分别模拟组织外拒绝与同级/更高创建者；真实组织 SQL 已覆盖 `canReview` 的部门/团队边界，但未直接构造“投影字段”的 SQLite 断言。四个定位器覆盖不同分支，不把部门边界当作团队边界。

#### Scenario: 权限变化后实时重算

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityRecomputesAfterRoleChange
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::leadershipMembershipAndStatusChangesRevokeImmediately
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSubordinateSqliteTest.java::multipleDepartmentsAreUnionAndRevokedRelationsDoNotAuthorize
- Assertion scope: 首次读取为 true 后改变当前职位，再次读取同一任务得到 false，不返回缓存投影；两个 SQLite 用例只断言 `subordinateIds` 随负责人、成员关系、团队/部门状态、部门关系失效与账号停用而变化，**不**断言 `canReview` 或详情投影字段。
- Coverage note: 服务层用例只改变职位；账号停用、负责人/成员关系变化在 SQLite 中只覆盖下级集合层，未直接覆盖 `canReview` 层或详情投影层。**账号状态变化后的投影重算尚未直接构造投影级用例**；此处明确区分“下级集合 / canReview / 详情投影”三层，不把前者宣称为后者。

#### Scenario: 投影不是审核授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityDoesNotBypassReviewAuthorization
- Assertion scope: 在 `reviewEligible=false` 的关联查看者上直接调用审核接口仍返回权限拒绝，投影未改变写授权。
- Coverage note: 本次新增；与“组织范围外”用例共享同一受控拒绝装配。

## frontend--field-task-detail

### Requirement: 审核资格预判失败只收窄不阻断详情

#### Scenario: 服务端投影为有权

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核资格只消费服务端投影且不扫描组织目录
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::关闭申请通过生成 DTO 解码并审核：true
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::严格上级接受后进行中，并给出成功文字
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::严格上级驳回后转为已驳回，不显示完成时间
  - [X] pandora_actions/test/field/task_detail/task_close_review_test.dart::待关闭仅上级可审核，通过关闭、驳回恢复进行中
- Assertion scope: 待审核 API 用例断言 `reviewEligible=true` 时角色为严格上级、接受与驳回都在动作集合，且请求日志没有 `/api/departments`、`/api/teams`、`/api/user-departments`、团队成员扫描与 `/api/users` 人员目录集合；待关闭 API 用例断言接受/驳回动作；两个页面用例断言接受/驳回按钮及接受/驳回后的状态；关闭审查页用例覆盖待关闭状态的接受/驳回。
- Coverage note: 页面用例使用假仓储的 `viewerRole.strictSuperior`，不经过真实 API 投影；API 用例覆盖投影解码与禁止扫描，页面用例覆盖按钮渲染。两类合起来覆盖本场景，但没有任何一个用例单独覆盖“真实 API 投影 + 页面按钮渲染”的端到端组合。

#### Scenario: 投影为无权或字段缺失

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核投影为 false 或缺失时详情可读且无审核动作
- Assertion scope: `reviewEligible=false` 与字段缺失两种响应都保留任务名称、状态标签“待审核”和详情正文；false 分支动作集合为空，缺失分支动作集合为空，均不含接受/驳回。用例不直接断言页面渲染；页面降级由“组织范围读取失败仍展示详情”的页面用例覆盖。
- Coverage note: 本次新增；旧服务端字段缺失按 false 的兼容路径在同一用例中覆盖。动作集合为空比单独断言不含 accept/reject 更强，但未做页面级渲染断言。

#### Scenario: 本人和不可审核状态不显示审核

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::本人和不可审核状态不显示审核动作
- Assertion scope: 创建者本人即使收到 true 也按 creator 处理，动作集合恰为 `{edit}`，不含接受/驳回；已关闭、进行中、已驳回即使收到 true 也都不同时出现接受/驳回。
- Coverage note: 本次新增；模型动作矩阵已有 `task_detail_models_test`，本用例补充 API 投影与身份/状态组合。本人分支直接断言动作集合等于 `{edit}`，因此“不显示驳回”已被覆盖。

#### Scenario: 服务端拒绝审核

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::动作失败提示可被消费，不残留
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::并发冲突：接受失败后状态仍是待审核并提示刷新
- Assertion scope: 控制器用例断言接受失败后失败对象存在且可被清除；页面用例断言接受冲突后状态仍为待审核并显示刷新提示。两者合起来覆盖“失败提示可消费、状态不被当作成功”，都不经过真实 API 投影字段。
- Coverage note: 既有用例使用假仓储的严格上级视图，不经过真实 API 投影字段；投影解码由上面的 API 用例覆盖，服务端授权由 `TaskServiceTest` 覆盖。未直接断言控制器返回 false，因为该内部返回值不在本场景 THEN 中。

#### Scenario: 组织范围读取失败仍展示详情

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核投影为 false 或缺失时详情可读且无审核动作
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::投影不可审核时仍展示详情且不显示无权限提示
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::reviewEligibilityFalseForAssociatedButDeniedReviewer
- Assertion scope: 服务端因组织事实不可用/范围外返回 false 投影时，前端仍完成详情解码并展示状态/内容，不显示接受/驳回；页面层同时断言不显示“无权限”提示、任务状态保持待审核而非自动免审；服务端用例证明详情可经本人有效关联读取而投影为 false。
- Coverage note: 客户端已不再读取组织接口；服务端数据库异常导致详情请求整体失败的情形未模拟。该映射覆盖“投影不可用/无权”的常规降级，不把数据库故障伪装成已覆盖。
