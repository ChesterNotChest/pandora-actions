# Test Plan

## frontend--people-lookup

### Requirement: 共享人员层级查找

#### Scenario: 部门直属成员

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重
  - [ ] pandora_actions/test/shared/people_lookup_api_repository_test.dart::部门全部人员包含未加入团队的部门直属成员
- Assertion scope: 已有测试确认根层部门分页、部门层“部门全部人员”入口、团队按真实 `deptId` 过滤、团队成员读取、用户摘要字段与同 id 去重；它没有断言“只在部门、未加入团队”的成员出现在部门全部人员列表。
- Coverage note: 直属成员成员关系、部门全部人员实际渲染及“不因没有团队而遗漏”仍待补测；计划中的 `[ ]` 行是新增用例名，当前不存在，不能视为已覆盖。

#### Scenario: 其他人员

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_api_repository_test.dart::其他人员只包含管理员创始人及无有效部门人员，部门关系失败不冒充无部门
- Assertion scope: 计划断言根层“其他人员”进入后只出现管理员、创始人及未出现在任何有效部门成员关系中的在职人员；任一部门关系读取失败时显示可重试错误，不返回错误的无部门集合。
- Coverage note: 现有 API 测试只确认根层存在“其他人员”入口，没有进入该层，也没有覆盖部门关系批量读取失败；该 `[ ]` 用例尚未创建。

#### Scenario: 多组织与同页去重

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::逐级进入返回、限定候选去重、最底层点击人员不执行操作
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重
- Assertion scope: 页面测试确认同一列表重复 id 只出现一行、非授权人员被过滤；API 测试确认成员摘要中的重复 `userId` 合并为单条人员行。两者都没有断言同一人在多个组织/团队之间的真实归属如何呈现。
- Coverage note: “同一人同时属于多个组织/团队时分别保留真实关系”没有构造多组织页面用例；现有断言只覆盖同一列表去重，不覆盖跨组织归属呈现。

### Requirement: 搜索与范围遵循来源权限

#### Scenario: 按业务范围查找

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::逐级进入返回、限定候选去重、最底层点击人员不执行操作
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::迟到搜索响应不能覆盖新查询，失败不冒充空结果并可重试
- Assertion scope: 页面测试确认部门→团队→人员逐级进入与返回、`allowedPersonIds` 只保留授权人员、同 id 去重、点击人员不发新请求；API 测试确认姓名/账号大小写不敏感搜索、业务范围交集、分页响应与缓存复用；页面测试还确认旧搜索响应不能覆盖新查询、失败显示可重试错误。
- Coverage note: 多组织真实归属与“不扩大来源权限”的服务端授权边界没有真实后端联调；现有断言只到客户端过滤与请求路径层。

### Requirement: 会话切换清理人员查找

#### Scenario: 换账号

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::无会话不发送目录请求
  - [ ] pandora_actions/test/field/calendar/field_calendar_page_test.dart::视图正式入口人员查找打开PeopleLookupPage，返回保留日期视图；退出/换账号关闭且不显示旧数据
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志正式入口唯一人员查找打开PeopleLookupPage，返回保留月份；退出/换账号关闭，不调用旧下级
- Assertion scope: 已有测试确认无当前用户时 repository 直接拒绝且不发送目录请求；两个计划用例分别从视图月/周/日页眉和日志月历页眉打开共享页，显式传入当前 `SessionController` 与同一只读 `PeopleLookupRepository`，正常返回保留日历状态；页面打开期间退出或切换账号时立即关闭、旧人员行不可见且不复用旧数据。
- Coverage note: 当前视图正式入口已经传 controller，`FieldApp` 按会话重建数据源；父不认定现网存在越权。P2 是未来复用误用风险。本轮不改 `openPeopleLookup` 必填签名、不加调试口、不因 token 正常刷新强制关闭目录。两个 `[ ]` 入口测试尚未创建。

## frontend--field-calendar

### Requirement: 视图页眉提供人员查找入口

#### Scenario: 从视图查找人员后返回

- Test/check:
  - [ ] pandora_actions/test/field/calendar/field_calendar_page_test.dart::视图正式入口人员查找打开PeopleLookupPage，返回保留日期视图；退出/换账号关闭且不显示旧数据
- Assertion scope: 当前没有具名测试断言该入口的点击结果；计划用例应验证月、周、日页眉的“人员查找”动作都打开共享页面、显式传入当前 SessionController 与同一只读 repository、返回后保留原日期与视图，并确认期间没有人员维护或选择提交请求；同时覆盖退出/换账号关闭。
- Coverage note: 该 `[ ]` 行是计划中的入口级用例名，当前不存在。人员页面自身测试不能替代“从视图页眉进入并返回”的断言。
