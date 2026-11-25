# frontend--people-lookup Test Plan

Spec: [spec.md](spec.md)

Mapping only. Each concrete test/check locator has its own nested checkbox: `[X]` means the named test/check exists and its declared assertions were checked from test code; `[ ]` means the test, mapping, or assertions are planned or unconfirmed. A checkbox never means the test ran or passed. Run results stay in test logs/CI.

## Current Mapping

### Requirement: 共享人员层级查找

#### Scenario: 部门直属成员

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：通过部门全部人员仍可找到，不因没有团队而遗漏，也不伪造团队路径

#### Scenario: 其他人员

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：管理员、创始人及无当前有效部门的在职人员可出现；候选池普通人员只按顶层直属展示，用户列表读取失败不冒充无部门或空列表

#### Scenario: 多组织与同页去重

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：只展示其当前单一部门/团队归属，同一列表只显示一条人员行；不读取旧关系行，也不伪造唯一归属

#### Scenario: 未提供人员点击回调

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::withoutOnPersonTapPersonRowsRemainReadOnlyNoFakeSemantics
- Assertion scope: 人员行无 onTap、选中态、占位提示或虚假可点击语义；部门/团队导航正常。

#### Scenario: 提供人员点击回调

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：只调用一次回调并传入该人员的 `LookupPerson`，不弹出选择结果、不提交组织变更或任务负责人变更，人员查找状态留在原层级

#### Scenario: 回调不是授权范围

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：它只过滤可见候选，不向回调或目标业务传递授权结论；任务维护、审核和结果通知仍由服务端当前事实决定

#### Scenario: 不调用旧关系接口

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：只使用用户列表单值标识与部门/团队列表，不调用旧关系或成员接口；旧接口 404 不被 fallback 或缓存掩盖
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。

#### Scenario: 归档与失效组织

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::单值组织与候选池根层
- Assertion scope: 计划断言：该节点/人员不出现在当前有效组织结果；历史任务与审计不进入查找选择器
- Coverage note: 本次新增/改写的断言；计划扩展现有测试类或新增同名方法，方法/断言尚未实现，映射保持 [ ] 待确认，不声称已存在、已确认或已通过。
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
- Coverage note: 该测试没有断言该人员行的名称、副标题或点击目标在头像存在时保持不变。

#### Scenario: 无头像或读取失败

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_avatar_test.dart::人员行复用认证头像；无图回退姓名首字
- Assertion scope: 清除头像数据后人员行渲染姓名首字回退，不显示破图或通用人物图标。
- Coverage note: 用例覆盖“无图”回退；“读取失败”与无图共用同一回退路径，但未单独模拟失败异常。

#### Scenario: 分组行不伪造头像

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_page_test.dart::分组行不伪造头像
- Assertion scope: 计划断言部门、团队或“其他人员”分组行继续使用分组图标，不构造人员头像。
- Coverage note: 该计划用例尚未创建；现有 `people_lookup_page_test.dart` 未直接断言分组行头像选择。不能把人员行回退用例当成该场景已覆盖。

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
  - [X] pandora_server/src/com/pandora/server/tests/JournalControllerTest.java::pageRequiresStartAndEnd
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
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::逐级进入返回、限定候选去重、最底层点击人员不执行操作
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::迟到搜索响应不能覆盖新查询，失败不冒充空结果并可重试
- Assertion scope: 逐级进入后通过返回按钮回到团队/部门，限定候选去重；同层旧搜索结果不覆盖新搜索，失败可重试。
- Coverage note: 未点击部门 breadcrumb，未带已选人员跨层返回，也未断言旧团队请求对部门结果的隔离或恢复搜索/滚动位置。
