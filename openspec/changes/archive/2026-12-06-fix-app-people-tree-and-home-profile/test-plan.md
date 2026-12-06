# Test Plan

## backend--department

### Requirement: 部门集合读取与部门数计数

#### Scenario: 逻辑删除不计

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::归档部门不计入部门集合与提示`
  - [X] `pandora_server/src/com/pandora/server/tests/integration/OrganizationSummaryQueryTest.java::departmentSummariesSelectSummaryColumnsAndOrderByKeys`
- Assertion scope: 服务层用例断言集合仅含部门 1、`restrictedBusiness=false`、`total=1`、计数 1；`findSummaries`/`countByStatus` 均以 `ENABLED` 调用，快照只取一次；快照仍含归档部门 9 及其成员 600，但不进入结果。集成用例在真实 MySQL 断言归档部门不进入集合内容与总数。

#### Scenario: 空集合返回零

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::emptyCollectionIsSuccess`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::countDepartmentsReturnsRealCount`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::countReturnsCount`
- Assertion scope: 空集合返回 HTTP 200、`success=true`、`items` 为空、`total=0`；服务计数为 0；计数端点返回 `data.count=0`，不是错误或占位数据。

#### Scenario: 集合分页稳定

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsAcceptsFivePointPageSizes`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsReportsLastPage`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsReturnsPagedSummaries`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsTrimsNameAndUsesDefaultPaging`
  - [X] `pandora_server/src/com/pandora/server/tests/integration/OrganizationSummaryQueryTest.java::departmentSummariesArePagedByDatabase`
  - [X] `pandora_server/src/com/pandora/server/tests/integration/OrganizationSummaryQueryTest.java::departmentSummariesSelectSummaryColumnsAndOrderByKeys`
  - [X] `pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::restrictedBusiness=true 不改变管理端组织投影`
  - [X] `pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::loadsSingleAffiliationAndCallsCommands`
- Assertion scope: 页大小 1/2/50/99/100 原样传给仓储，名称 trim，总数与 `last` 符合预期；默认页码/页大小 0/20；第 2 页第 1 条 `last=true` 且请求未带 sort。真实 MySQL 断言首末页内容、总数与 `dept_name, dept_id` 排序；归档部门不进入集合。管理端 true/false 夹具均按新集合 DTO 解析，组织投影仍只读 id/name/leader/members 与既有命令。

### Requirement: 部门业务可见性提示批量计算

#### Scenario: 部门负责人与普通成员看到不同提示

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::leaderSeesSubordinateWithoutRestriction`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::subordinateAndCrossDepartmentRestricted`
- Assertion scope: 负责人读取部门 1 得到 `restrictedBusiness=false`；同一组织事实与同一部门页下，普通成员读取部门 1 得到 `true`，两次返回的 `deptId/deptName/leaderId` 保持不变。下属/跨部门用例中部门 1、2 均为 `true`，并按输入顺序保留 id、名称、负责人与结果。BiPredicate 方向由负责人用例锁定。

#### Scenario: 空部门与批量边界

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::emptyAndMixedDepartments`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::emptyPageSkipsSnapshot`
- Assertion scope: 混合部门为 `true`、空部门为 `false`，并保留 id/name/leader 顺序；一次请求只调用一次 `snapshot`、一次分页查询和一次日志权限准则；空页返回空集合且不取快照。

#### Scenario: 提示为 true 不扩大业务权限

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::hieSlfSemantics`
  - [X] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::Business access empty success, forbidden, revocation and errors`
  - [X] `pandora_actions/test/shared/people_lookup_page_test.dart::deniedPeopleAreGrayAndDisabledWithoutDialog`
- Assertion scope: 既有权限用例独立锁定 `hie`/`slf` 与组织锚点判定；任务或日志明确 403 时人员得到 `canViewBusiness=false`，200 时为 true；页面无权人员 `onTap=null`、文字灰显、无锁/无“无权限”、无 Dialog、点击不触发员工视图回调。

#### Scenario: 快照失败不伪装全可见

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::snapshotFailurePropagates`
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::readDepartmentsRejectsWithoutViewBeforeQuery`
- Assertion scope: `TaskOrganizationFacts.snapshot()` 抛错时 `readDepartments` 原样抛出异常，不返回 false/空集合；无查看准则时在仓储查询前返回 `FORBIDDEN`。

### Requirement: 部门集合提示字段契约

#### Scenario: 集合响应缺少或类型错误

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::listReturnsUnifiedEnvelope`
  - [X] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::集合缺少 restrictedBusiness 为 malformed`
  - [X] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::集合 restrictedBusiness 为 null 为 malformed`
  - [X] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::集合 restrictedBusiness 非 bool 为 malformed`
- Assertion scope: controller 的集合项 JSON 显式断言 `restrictedBusiness` 为 boolean 且值为 false；APP 对缺少、null、非 bool 三种集合响应均抛出 `AppFailure`，不补 false、不显示正常部门列表。APP 测试辅助只接受 `/api/departments` 与 `/api/users`，出现 tasks/journals 请求即失败。

#### Scenario: 非集合摘要不读取提示

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::detailReturnsActiveAffiliationProjection`
- Assertion scope: 用户详情 `department()` 等于三字段 `DepartmentSummary(deptId, deptName, leaderId)`，`team()` 与 `userId` 正常；Jackson 序列化明确包含 deptId/deptName/leaderId 且不包含 `restrictedBusiness`，该路径不经过集合 DTO 的 required boolean 解析。

## frontend--people-lookup

### Requirement: 部门节点业务提示灰度但保持可进入

#### Scenario: 受限部门灰度但仍可进入

- Test/check:
  - [X] `pandora_actions/test/shared/people_lookup_page_test.dart::受限部门灰显但仍可进入且不额外探测`
- Assertion scope: 根层组行灰底 `#F0F0F0`、灰字 `#757575`、`ListTile.onTap` 非空；点击后进入 `department:d1/`，根层不出现 tasks/journals 探测。进入该部门人员层后，无权人员仍灰显、`onTap=null`、无锁/无“无权限”、点击不触发员工视图回调；选人模式下同一受限组行不灰显且仍可点击进入部门。

#### Scenario: 缺少或类型错误不猜测

- Test/check:
  - [X] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::集合缺少 restrictedBusiness 为 malformed`
  - [X] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::集合 restrictedBusiness 为 null 为 malformed`
  - [X] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::集合 restrictedBusiness 非 bool 为 malformed`
- Assertion scope: 缺失、null、非 bool 三种集合响应均以 `AppFailure` 失败；不补 false、不显示正常部门列表或灰度猜测；非集合摘要不经过该解析路径。

#### Scenario: 灰度不扩大人员或日历权限

- Test/check:
  - [X] `pandora_actions/test/shared/people_lookup_page_test.dart::deniedPeopleAreGrayAndDisabledWithoutDialog`
  - [X] `pandora_actions/test/shared/people_lookup_page_test.dart::受限部门灰显但仍可进入且不额外探测`
  - [X] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::Business access empty success, forbidden, revocation and errors`
- Assertion scope: 既有人员用例断言 `canViewBusiness=false` 的人员 `onTap=null`、灰字、无锁/无“无权限”、无 Dialog、点击不触发回调；受限部门用例断言从灰部门进入人员层后同一限制仍生效，且选人模式不因业务提示禁用组行或灰度。API 用例分别覆盖任务/日志 403 与 200 时的 `canViewBusiness` 结果。

## frontend--field-home

### Requirement: 首页无完整页眉且不提供共享任务新建

#### Scenario: 问候头部不是完整页眉

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::安全区下问候与下拉刷新`
- Assertion scope: 断言无 `PageHeader`、问候头部高 84、安全区偏移与下拉刷新仍生效；新增 ID/入口不得改变该结构。

#### Scenario: 共享任务加号不出现

- Test/check:
  - [X] `pandora_actions/test/field/home/home_page_test.dart::首页不再提供新建任务入口`
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::点击头像或本人 ID 进入我的，铃铛不触发`
- Assertion scope: 首页没有「新建任务」tooltip 与加号；点击头像或本人 ID 只触发资料入口回调，任务创建回调计数保持 0。

#### Scenario: 每日事项入口可实际使用

- Test/check:
  - [X] `pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::新建每日事项可选择起始日期并保存`
- Assertion scope: 每日事项表单可打开、选择日期并保存为每日事项，不创建共享任务。
- Coverage note: 现有用例从每日事项区直接打开，不专门断言首页 `+` 的位置；首页入口布局由 `home_page_test.dart::每日事项月历在首屏与两区共存` 覆盖共存，未覆盖点击路径。

### Requirement: 首页问候使用真实会话与业务时段

#### Scenario: 真实姓名与头像或首字降级

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::问候使用会话真实姓名、头像首字与本人 ID`
- Assertion scope: 显示「顾言，早上好」、`ID user-a`，头像不存在时显示「顾」首字；`ID` 文本 left16/top64，头像圆心 `(39,39)`/直径 46，姓名 left77/基线46、23/600；不显示示例姓名或伪造头像。

#### Scenario: 切换用户不显示上一用户头像

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::A到B头像pending不显示A图片或姓名`
- Assertion scope: A 的姓名、`ID user-a` 与图片在切到 B 后立即消失；B 的姓名、`ID user-b` 与「李」首字显示；B 头像完成后只显示 B 图片，A 仍未回到界面。

#### Scenario: 业务时段边界

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::时段在 04-59-05-00-11-00-13-00-18-00 边界切换`
- Assertion scope: 04:59/05:00/10:59/11:00/12:59/13:00/17:59/18:00/23:59 分别显示晚上好/早上好/早上好/中午好/中午好/下午好/下午好/晚上好/晚上好。

#### Scenario: 生命周期与时段边界刷新

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::跨时段边界与前台恢复更新且销毁取消定时器`
- Assertion scope: 10:59→11:00 与恢复前台到 13:05 更新问候；销毁后定时器取消、无异常。

#### Scenario: 无会话不伪造姓名或头像

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::无会话只显示你好且不渲染假头像`
- Assertion scope: 只显示「你好」，不渲染 `UserAvatar`，不存在 `idKey`/`profileEntryKey`，不出现用户 ID 或示例姓名。

### Requirement: 首页头像与本人 ID 进入我的

#### Scenario: 点击头像进入我的

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::点击头像或本人 ID 进入我的，铃铛不触发`
  - [X] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::首页头像与本人 ID 进入我的栏`
  - [X] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::journalSubroutesDoNotAddSixthTab`
- Assertion scope: 点击头像后资料回调只触发一次，通知与任务创建回调不触发；真实外壳中点击身份入口后 `activeBranch=profile` 且底部仍为 5 栏，返回首页仍显示「张三，」姓名问候。

#### Scenario: 点击本人 ID 进入我的

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::点击头像或本人 ID 进入我的，铃铛不触发`
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::问候使用会话真实姓名、头像首字与本人 ID`
  - [X] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::首页头像与本人 ID 进入我的栏`
- Assertion scope: 点击 `idKey` 只触发一次资料回调，通知与任务创建回调不触发；真实外壳返回首页后点击本人 ID 仍进入 `profile`；ID 文本显示当前会话值 `ID user-a`。

#### Scenario: 铃铛与身份命中区分离

- Test/check:
  - [X] `flutter test test/field/home/home_notification_badge_test.dart`
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::点击头像或本人 ID 进入我的，铃铛不触发`
  - [X] `pandora_actions/test/field/home/home_page_test.dart::通知动作可用时点击铃铛调用回调`
- Assertion scope: 铃铛为 48×48 且位于问候头部、不遮挡摘要、各未读数显示完整；身份命中区宽 60、与铃铛矩形不相交；点头像/ID 不触发通知，点铃铛只触发通知回调、不触发资料入口。

#### Scenario: 无会话不伪造入口

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::无会话只显示你好且不渲染假头像`
- Assertion scope: 无会话时没有头像、ID、身份命中区或点击回调，仅「你好」。

#### Scenario: 身份入口不改变问候几何

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::安全区下问候与下拉刷新`
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::问候使用会话真实姓名、头像首字与本人 ID`
- Assertion scope: 390×844、1.0 字号下问候高 84、头像圆心 `(39,39)`/直径 46、姓名 left77/基线46、ID left16/top64；身份命中区底部不超过摘要顶部 108，不覆盖摘要。
