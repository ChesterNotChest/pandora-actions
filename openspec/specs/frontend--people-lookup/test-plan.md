# frontend--people-lookup Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 共享人员层级查找

#### Scenario: 部门直属成员

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重
  - [ ] pandora_actions/test/shared/people_lookup_api_repository_test.dart::部门全部人员包含未加入团队的部门直属成员
- Assertion scope: 已有 API 测试确认根层部门分页、部门层“部门全部人员”入口、团队按真实 `deptId` 过滤、成员读取和同 id 去重；没有断言只在部门、未加入团队的成员出现在部门全部人员列表。
- Coverage note: 直属成员成员关系与实际部门全部人员渲染仍缺具名断言；`[ ]` 行是计划用例，尚未创建。

#### Scenario: 其他人员

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_api_repository_test.dart::其他人员只包含管理员创始人及无有效部门人员，部门关系失败不冒充无部门
- Assertion scope: 计划断言根层其他人员只出现管理员、创始人及无有效部门关系人员；部门关系读取失败显示可重试错误，不返回错误的无部门集合。
- Coverage note: 现有 API 测试只确认根层存在“其他人员”入口，没有进入该层；待新增。

#### Scenario: 多组织与同页去重

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_page_test.dart::逐级进入返回、限定候选去重、最底层点击人员不执行操作
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重
- Assertion scope: 页面测试确认同一列表重复 id 只显示一行、非授权人员被过滤、人员行点击不发请求；API 测试确认成员摘要重复 `userId` 合并。跨组织归属呈现未断言。
- Coverage note: 同页去重已覆盖；同一人跨组织/团队的真实归属展示仍缺用例。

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
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::视图正式入口人员查找打开PeopleLookupPage，返回保留日期视图；退出/换账号关闭且不显示旧数据
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志正式入口唯一人员查找打开PeopleLookupPage，返回保留月份；退出/换账号关闭，不调用旧下级
- Assertion scope: 两个正式入口都确认打开共享 `PeopleLookupPage`、使用注入的只读 repository 和当前 SessionController；logout 后页面关闭、旧行不可见、repository 被 invalidate。
- Coverage note: 两用例只实际覆盖 logout，未单独构造 A→B 换账号；测试名中的“换账号”不能当作已执行分支。当前 view 入口传 controller，`FieldApp` 按会话重建；token 正常刷新不强制关闭。

## frontend--field-calendar

### Requirement: 视图页眉提供人员查找入口

#### Scenario: 从视图查找人员后返回

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::视图正式入口人员查找打开PeopleLookupPage，返回保留日期视图；退出/换账号关闭且不显示旧数据
- Assertion scope: 月、周、日页眉均能打开共享人员查找，返回后保留原日期/视图；页面打开期间 logout 会关闭共享页并清空旧数据；不产生人员选择或写请求。
- Coverage note: 未单独覆盖 A→B 换账号；logout 路径已覆盖。
