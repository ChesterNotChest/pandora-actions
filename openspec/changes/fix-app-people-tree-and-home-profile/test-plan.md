# Test Plan

## backend--department

### Requirement: 部门集合读取与部门数计数

#### Scenario: 逻辑删除不计

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::归档部门不计入部门集合与提示`
- Assertion scope: 逻辑删除的部门不出现在集合结果，也不出现在计数；新增 `restrictedBusiness` 字段不改变该排除规则。
- Coverage note: 现有测试未直接覆盖“逻辑删除后集合与提示”；本条为新增断言。

#### Scenario: 空集合返回零

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::空集合是成功的读取结果，不是错误`
- Assertion scope: 空部门集合返回 HTTP 200、`success=true`、`items` 为空、`total=0`，不是错误或占位数据。

#### Scenario: 集合分页稳定

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::部门集合：页大小五点原样传给仓储，名称归一化且总数不变（集合DTO切换后更新）`
  - [ ] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::新增提示不改变部门集合排序与分页`
  - [ ] `pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::部门集合使用新集合DTO`
- Assertion scope: 更新后的既有用例断言名称 trim、页大小/页码、总数与 `last`；新增用例断言同一页的 `deptId/deptName/leaderId` 顺序不因提示计算改变，跨页仍由同一稳定键排序；管理端组织仓库仍只读 deptId/deptName/leaderId，忽略 required boolean，不改变组织页面行为。
- Coverage note: 集合返回类型切换为 `DepartmentListSummary` 后，后端测试与管理端生成类型适配都必须更新；当前不能按 `[X]` 宣称已验证，跨页顺序与字段形状分别由本场景和字段契约场景覆盖。

### Requirement: 部门业务可见性提示批量计算

#### Scenario: 部门负责人与普通成员看到不同提示

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::部门负责人本部门提示为false而普通成员为true`
  - [ ] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::部门负责人看下属方向提示false`
  - [ ] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::下属看负责人方向提示true`
  - [ ] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::跨部门方向提示true`
- Assertion scope: 同一部门、同一成员快照下，部门负责人得到 `restrictedBusiness=false`，普通成员得到 `true`；负责人看下属时任务与日志均可命中、部门不因该下属灰显；下属看负责人时任务与日志均不命中、部门为 true；跨部门同样为 true。BiPredicate 适配必须把 `(viewerId, anchorId)` 转为 `personAnchorHit(anchorId, viewerId)`，不得同序传参。返回的部门集合仍可读，字段不改变部门维护权限。
- Coverage note: 测试尚未创建；用 mock `OrganizationHierarchy`/`TaskOrganizationFacts` 快照构造上下级事实，方向性三例必须分别断言。

#### Scenario: 空部门与批量边界

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::空部门提示为false且快照只取一次`
  - [ ] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::一页多个部门只构建一次人员快照`
- Assertion scope: 无可见普通成员的部门返回 false；一页多个部门时 `TaskOrganizationFacts.snapshot()` 只调用一次，部门仓储只调用一次分页查询，不出现逐部门/逐人查询。
- Coverage note: 测试尚未创建；需要用 mock 验证调用次数。

#### Scenario: 提示为 true 不扩大业务权限

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::受限提示不改变人员业务授权判定`
  - [X] `pandora_actions/test/shared/people_lookup_page_test.dart::deniedPeopleAreGrayAndDisabledWithoutDialog`
- Assertion scope: 后端计算 `restrictedBusiness=true` 不调用新的授权放行，也不改变 `PermissionService.can`/人员业务判定；APP 人员行在明确 403 时仍 `onTap=null`、灰显且不弹无权限提示。
- Coverage note: 现有 APP 用例只覆盖人员行灰显/不可点；服务端“提示不扩权”需要新增用例。

#### Scenario: 快照失败不伪装全可见

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentServiceTest.java::快照读取失败时部门集合整体失败`
- Assertion scope: `TaskOrganizationFacts.snapshot()` 抛错时 `readDepartments` 抛错，不返回 false/空集合；原有查看权限失败仍先于快照失败。
- Coverage note: 测试尚未创建；需要 mock snapshot 抛错并断言异常传播。

### Requirement: 部门集合提示字段契约

#### Scenario: 集合响应缺少或类型错误

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/DepartmentTest/DepartmentControllerTest.java::集合读取返回必填布尔restrictedBusiness`
  - [ ] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::departmentSummaryMissingRestrictedBusinessIsMalformed`
- Assertion scope: 集合响应每项都返回 primitive boolean；controller/JSON 不出现 null 或省略。APP 对缺少、null 或非 bool 的集合响应用 malformed response 失败，不补 false、不显示正常部门列表或灰度猜测。
- Coverage note: 测试尚未创建；后端契约与 APP 严格解析需要分别断言。

#### Scenario: 非集合摘要不读取提示

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::用户详情部门归属摘要不读取restrictedBusiness`
- Assertion scope: 用户详情返回的 `DepartmentSummary` 仍只有 deptId/deptName/leaderId，不包含也不要求 `restrictedBusiness`；该路径不经过集合 DTO 的 required boolean 解析。
- Coverage note: 测试尚未创建；需要确认非集合模型/解析路径未复用集合严格解析。

## frontend--people-lookup

### Requirement: 部门节点业务提示灰度但保持可进入

#### Scenario: 受限部门灰度但仍可进入

- Test/check:
  - [ ] `pandora_actions/test/shared/people_lookup_page_test.dart::restrictedDepartmentIsGrayButStillNavigates`
- Assertion scope: `PeopleLookupRow.group(restrictedBusiness:true)` 渲染为灰色背景/文字，`ListTile.onTap` 非空；点击后调用一次部门层 `load`，不显示锁图标或“无权限”，也不在根层调用 `/api/tasks` 或 `/api/journals`。
- Coverage note: 测试尚未创建；组行此前没有业务灰显状态。

#### Scenario: 缺少或类型错误不猜测

- Test/check:
  - [ ] `pandora_actions/test/shared/people_lookup_api_repository_test.dart::departmentSummaryMissingRestrictedBusinessIsMalformed`
- Assertion scope: 部门集合响应缺少 `restrictedBusiness`、为 null 或非 bool 时按 malformed response 失败；不把部门当 false、不显示正常部门列表或灰度猜测，根层加载不产生人员业务探测。
- Coverage note: 测试尚未创建；严格解析路径只在集合响应使用，非集合摘要不经过它。

#### Scenario: 灰度不扩大人员或日历权限

- Test/check:
  - [X] `pandora_actions/test/shared/people_lookup_page_test.dart::deniedPeopleAreGrayAndDisabledWithoutDialog`
  - [ ] `pandora_actions/test/shared/people_lookup_page_test.dart::grayDepartmentDoesNotEnablePersonTapOrCalendar`
- Assertion scope: 现有用例断言无权人员 `onTap=null`、灰显、无锁/无权限弹窗、点击不触发回调；新增用例断言从灰部门进入后人员行仍不可点，且不调用员工视图/日历入口。
- Coverage note: 现有用例只覆盖人员行；部门入口不扩权需要新增用例。

## frontend--field-home

### Requirement: 首页无完整页眉且不提供共享任务新建

#### Scenario: 问候头部不是完整页眉

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::安全区下问候与下拉刷新`
- Assertion scope: 断言无 `PageHeader`、问候头部高 84、安全区偏移与下拉刷新仍生效；新增 ID/入口不得改变该结构。

#### Scenario: 共享任务加号不出现

- Test/check:
  - [X] `pandora_actions/test/field/home/home_page_test.dart::首页不再提供新建任务入口`
- Assertion scope: 首页没有「新建任务」tooltip 与加号；新增头像/ID 点击不得触发任务创建。

#### Scenario: 每日事项入口可实际使用

- Test/check:
  - [X] `pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::新建每日事项可选择起始日期并保存`
- Assertion scope: 每日事项表单可打开、选择日期并保存为每日事项，不创建共享任务。
- Coverage note: 现有用例从每日事项区直接打开，不专门断言首页 `+` 的位置；首页入口布局由 `home_page_test.dart::每日事项月历在首屏与两区共存` 覆盖共存，未覆盖点击路径。

### Requirement: 首页问候使用真实会话与业务时段

#### Scenario: 真实姓名与头像或首字降级

- Test/check:
  - [ ] `pandora_actions/test/field/home/home_greeting_test.dart::问候显示真实姓名数字ID与头像首字`
- Assertion scope: 显示「顾言，早上好」、`ID user-a` 或数字等价 ID，头像不存在时显示「顾」首字；不显示示例姓名或伪造头像。
- Coverage note: 现有同名用例断言“不显示用户 ID”，与本变更冲突，必须更新后重新计为覆盖。

#### Scenario: 切换用户不显示上一用户头像

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::A到B头像pending不显示A图片或姓名`
  - [ ] `pandora_actions/test/field/home/home_greeting_test.dart::A到B切换后ID只显示B`
- Assertion scope: 现有用例断言 A→B 时姓名/头像不残留；新增断言 ID 文本随 B 更新且 A 的迟到结果不影响。
- Coverage note: 现有用例未断言 ID 文本。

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
- Assertion scope: 只显示「你好」，不渲染 `UserAvatar`、不出现用户 ID/示例姓名。

### Requirement: 首页头像与本人 ID 进入我的

#### Scenario: 点击头像进入我的

- Test/check:
  - [ ] `pandora_actions/test/field/home/home_greeting_test.dart::点击头像触发一次进入我的回调`
  - [ ] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::点击首页头像切换到我的栏`
- Assertion scope: 头部回调只触发一次；真实外壳中点击头像后 `activeBranch=profile`，不新增第六栏，返回首页仍保留姓名问候。
- Coverage note: 测试尚未创建；回调与真实路由需分别覆盖。

#### Scenario: 点击本人 ID 进入我的

- Test/check:
  - [ ] `pandora_actions/test/field/home/home_greeting_test.dart::点击ID触发一次进入我的回调`
  - [ ] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::点击首页ID切换到我的栏`
- Assertion scope: 点击 `home-greeting-id` 只触发一次同一回调；真实外壳切换到 `profile`，ID 显示当前会话本人值。
- Coverage note: 测试尚未创建；ID 命中区与头像分开断言。

#### Scenario: 铃铛与身份命中区分离

- Test/check:
  - [X] `flutter test test/field/home/home_notification_badge_test.dart`
  - [X] `pandora_actions/test/field/home/home_page_test.dart::通知动作可用时点击铃铛调用回调`
  - [ ] `pandora_actions/test/field/home/home_greeting_test.dart::头像ID与铃铛命中区不重叠且互不触发`
- Assertion scope: 现有用例断言铃铛 48×48、位于问候头部、不遮挡摘要、各未读数显示；新增用例断言头像/ID 与铃铛的矩形不相交，点头像/ID 不调用通知，点铃铛不调用我的。
- Coverage note: 现有铃铛用例未覆盖与新增身份入口的几何/回调隔离。

#### Scenario: 无会话不伪造入口

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::无会话只显示你好且不渲染假头像`
- Assertion scope: 无会话时没有头像、ID、身份命中区或点击回调，仅「你好」。

#### Scenario: 身份入口不改变问候几何

- Test/check:
  - [ ] `pandora_actions/test/field/home/home_greeting_test.dart::问候区84高头像姓名基线与ID位置不变`
- Assertion scope: 390×844、1.0 字号下问候高 84、头像圆心 (39,39)/直径46、姓名 left77/基线46、ID left16/top64，身份命中区不覆盖摘要。
- Coverage note: 测试尚未创建；现有几何用例需加入 ID 后重跑。
