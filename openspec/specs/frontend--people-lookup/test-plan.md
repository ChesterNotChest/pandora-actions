# frontend--people-lookup Test Plan

Spec: [spec.md](spec.md)

Mapping only. Each concrete test/check locator has its own nested checkbox: `[X]` means the named test/check exists and its declared assertions were checked from test code; `[ ]` means the test, mapping, or assertions are planned or unconfirmed. A checkbox never means the test ran or passed. Run results stay in test logs/CI.

## Current Mapping

### Requirement: 共享人员层级查找

#### Scenario: 部门直属成员

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::departmentDirectMembersRemainVisible
- Assertion scope: 部门全部人员同时展示直属成员及团队成员，重复 id 去重；进入团队后只展示该团队成员，直属成员不被伪造到团队路径。


#### Scenario: 其他人员

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::其他人员只包含管理员创始人及无有效部门人员，部门关系失败不冒充无部门
- Assertion scope: 其他人员包含管理员、创始人与无部门在职人员，不混入普通部门成员；用户部门筛选读取失败明确报错，重试后恢复真实集合。


#### Scenario: 多组织与同页去重

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::departmentDirectMembersRemainVisible
- Assertion scope: 部门/团队读取走当前用户筛选契约，团队只显示所属部门下节点；同 id 人员行只出现一次，直属成员只在部门全部人员中出现。


#### Scenario: 未提供人员点击回调

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::withoutOnPersonTapPersonRowsRemainReadOnlyNoFakeSemantics
- Assertion scope: 人员行无 onTap、选中态、占位提示或虚假可点击语义；部门/团队导航正常。

#### Scenario: 提供人员点击回调

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::onPersonTapFiresOnceWithLookupPerson
- Assertion scope: 点击人员恰好一次回调，返回 id、姓名、账号和职位摘要；不弹选择结果、不发新的目录/组织写请求，原人员层级保留。


#### Scenario: 回调不是授权范围

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::allowedPersonIdsOnlyNarrowsCandidatesNotAuthorizes
- Assertion scope: allowedPersonIds 只收窄可见人员，回调仍只传 LookupPerson 摘要；不因候选过滤构造任务或组织授权。


#### Scenario: 不调用旧关系接口

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::其他人员只包含管理员创始人及无有效部门人员，部门关系失败不冒充无部门
- Assertion scope: 真实生成客户端仅调用部门/团队列表、按 departmentId/teamId 过滤的用户列表及既有业务访问探测；未知或旧关系路径使 HTTP harness 失败；用户查询失败显式报错，不回退旧关系。


#### Scenario: 归档与失效组织

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::组织归档和人员离职后刷新不复用旧目录
- Assertion scope: 先加载有效部门、团队及成员，服务端普通集合排除归档组织与离职人员后，刷新重新请求并清空旧节点/成员；用户查询显式限定 ENABLED，不调用旧关系或归档接口。

### Requirement: 搜索与范围遵循来源权限

#### Scenario: 按业务范围查找

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::逐级进入返回、限定候选去重、最底层点击人员不执行操作
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::迟到搜索响应不能覆盖新查询，失败不冒充空结果并可重试
- Assertion scope: 页面测试覆盖逐级进入/返回、`allowedPersonIds` 过滤、同 id 去重、点击人员不发新请求；API 测试覆盖姓名/账号大小写不敏感搜索、范围交集、分页响应与缓存；页面测试覆盖迟到响应不覆盖和失败重试。
- Coverage note: 真实后端授权边界未做端到端；现有证据到客户端过滤和请求路径层。

### Requirement: 会话切换清理人员查找

#### Scenario: 换账号

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::视图正式入口人员查找打开PeopleLookupPage，人员行进入目标视图并保留查找层级；退出/换账号关闭且不显示旧数据
- Assertion scope: 视图页眉入口打开共享 `PeopleLookupPage`，使用注入的只读 repository 和当前 SessionController；查找页打开期间 logout 后页面关闭、旧行不可见、repository 被 invalidate。
- Coverage note: 该用例只实际覆盖 logout，未单独构造 A→B 换账号；测试名中的“换账号”不能当作已执行分支。日志页眉不再提供人员查找入口属于 `frontend--field-journal` 的否定映射，不在这里充当 logout 或会话清理证据。

### Requirement: 人员列表复用认证头像与文字回退

#### Scenario: 可见人员显示真实头像

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_avatar_test.dart::人员行复用认证头像；无图回退姓名首字
- Assertion scope: 有认证头像数据时人员行实际渲染 `UserAvatar` 图片，不使用姓名首字占位。
- Coverage note: 图片分支同时核对姓名、账号副标题及未提供点击回调时的只读行为。

#### Scenario: 无头像或读取失败

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_avatar_test.dart::人员行复用认证头像；无图回退姓名首字
  - [X] pandora_actions/test/shared/people_lookup_avatar_test.dart::头像读取失败保留人员名称与副标题并回退首字
- Assertion scope: 无图及实际头像读取异常均显示姓名首字，不显示破图；异常分支保留姓名与账号副标题，头像请求只使用该人员 id。


#### Scenario: 分组行不伪造头像

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::分组行不伪造头像
- Assertion scope: 部门、团队及其他人员分组均有分组图标槽，没有 UserAvatar，不请求任何人员头像。


### Requirement: 人员业务查询权限灰显且不扩大授权

#### Scenario: 同部门其他团队员工不可查询

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::deniedPeopleAreGrayAndDisabledWithoutDialog
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::Business access empty success, forbidden, revocation and errors
- Assertion scope: 页面测试断言无权人员文字、头像和背景置灰，不显示锁或“无权限”文字，点击无回调、无弹窗；API 测试断言任一种查询明确 403 时 `canViewBusiness=false`。
- Coverage note: 页面用假 repository 的 `canViewBusiness=false` 视图，不经过真实 403 响应；API 测试覆盖 403 判定，两者分工覆盖页面与请求层。

#### Scenario: 目标无日志或任务仍有权限

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::Business access empty success, forbidden, revocation and errors
- Assertion scope: 任务与日志均返回 200 空集合时 `canViewBusiness=true`，不把无数据当无权限。

#### Scenario: 刷新失败与权限撤销

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::Business access empty success, forbidden, revocation and errors
- Assertion scope: 重复加载重新核验；403 后变为 false；500、401、400 等读取失败抛出错误，不返回 false 灰显。
- Coverage note: 页面层错误展示/重试未在该 API 用例中断言；`people_lookup_page_test.dart::迟到搜索响应不能覆盖新查询，失败不冒充空结果并可重试` 覆盖组件错误/重试路径，但不是业务访问探测的 400。

#### Scenario: 日志探测使用必填日期

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::日志业务探测发送后端必填的起止日期
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalControllerTest.java::pageRequiresStartAndEnd
- Assertion scope: 前端请求带非空、可解析、起点不晚于终点的 `start`/`end` 与 `creatorId/page/size`；后端 MockMvc 证明缺少 `start`/`end` 时真实返回 400。

#### Scenario: 日志探测的请求错误不灰显

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::Business access empty success, forbidden, revocation and errors
- Assertion scope: 日志探测收到 400 时抛出读取错误，`canViewBusiness` 不会变成 false；500/401 同样抛出。
- Coverage note: API 层断言错误不被当作无权；人员页对 400 的具体错误文案/重试未直接断言。

### Requirement: 职工树选择模式与可移除已选标签

#### Scenario: 跨团队多选及移除

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::关联人：只读展示与编辑态移除、浮层选择（真实交互）
- Assertion scope: 调用方详情页移除一个关联人，再在共享选择器勾回确认后该人员显示。
- Coverage note: 未直接覆盖跨团队多选、移除某标签后其余选择保留、列表勾选同步以及确认只返回剩余人员。

#### Scenario: 单选及取消

- Test/check:
  - [X] pandora_actions/test/admin/organization/organization_empty_picker_test.dart::空候选显示字段说明、禁用选择且可清空已有可选负责人
- Assertion scope: 表单初始负责人标签可移除，保存回调收到空负责人。
- Coverage note: 未覆盖树内甲改乙只剩乙标签、取消保持甲及确认空选择返回调用方的单选模式合同。

#### Scenario: 浏览与选人权限分离

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::deniedPeopleAreGrayAndDisabledWithoutDialog
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::allowedPersonIdsOnlyNarrowsCandidatesNotAuthorizes
- Assertion scope: 纯浏览明确无权人员灰显、禁用且不弹对话框；allowedPersonIds 仅收窄候选并回调人员摘要，不授予目标数据权限。
- Coverage note: 两例均不是 selectionMode；尚未验证同一无权查看日志人员在选择模式可选且写入仍由服务端授权。

### Requirement: 人员树路径可点击定位祖先层级

#### Scenario: 点击部门路径

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::人员路径为纯文字链接并保留选择与焦点语义
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::逐级进入返回、限定候选去重、最底层点击人员不执行操作
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::迟到搜索响应不能覆盖新查询，失败不冒充空结果并可重试
- Assertion scope: 路径项无 Material/Paper 按钮和装饰表面，祖先为按钮语义且可用键盘返回，当前层级保持选中且不可点击；聚焦祖先显示文字下划线，Enter 回到部门并移除团队路径，已选标签与人员选择保持，目录请求回到部门层。既有用例另覆盖逐级进入/返回、限定候选去重和旧搜索响应隔离。
- Coverage note: 键盘用例实际激活部门祖先路径；尚未用指针点击部门路径，也未断言返回后恢复该层搜索词与滚动 offset 的像素级位置，或构造旧团队请求迟到覆盖部门结果。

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
