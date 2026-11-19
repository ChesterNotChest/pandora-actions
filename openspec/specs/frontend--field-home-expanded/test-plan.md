# frontend--field-home-expanded Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 展开页允许滚动并遵循三级返回

#### Scenario: 逐级返回

- Test/check:
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标摘要展开到板块页并返回
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::顶部公司摘要先进入展开列表而不是直接详情
- Assertion scope: 目标摘要展开/返回；任务摘要先到列表；列表滚动到 t8 后进详情，返回保留 offset 和列表，再返回首页 cell 可点。

#### Scenario: 详情始终顶层可见

- Test/check:
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::公司任务长标题进入详情后保留完整原文
- Assertion scope: 详情 `isCurrent` 且 `FieldTaskDetailPage` 可见，依赖重放；长任务详情显示完整原文与真实状态「进行中」。

#### Scenario: 依赖跨根路由仍可用

- Test/check:
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
- Assertion scope: nested router 下首页位于分支 Navigator，展开页和详情位于根 Navigator；两页均取得 push 前注入的 `taskDetailRepository`，详情使用真实 Fake 数据而非 Unavailable。

#### Scenario: 权限变化或刷新失败后的返回

- Test/check:
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::homeExpanded_detailReturn_removedTaskNotShown
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::homeExpanded_detailReturn_deniedClearsOldItems
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::homeExpanded_sessionInvalidated_detailHidden
- Assertion scope: 详情期间删除任务，返回后重新读取并移除 t8，滚动位置被夹取；403 后返回清空旧 items、显示无权限且不显示旧内容提示；会话失效时旧详情隐藏，不继续露出旧账号正文。

### Requirement: 两个公司板块提供全屏展开页

#### Scenario: 只剩两个公司板块

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::展开页只保留对应公司板块，不出现个人任务日志或新建
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::两区标题始终固定，不因数据量或状态改变
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标摘要展开到板块页并返回
- Assertion scope: 展开任务页只显示对应公司板块，不出现公司目标/个人任务/日志/新建/TextField；首页两区标题固定；目标摘要可进入展开页并返回。

#### Scenario: 原查询上限不变

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司重要事项超过首屏容量时摘要显示溢出提示，展开可滚动
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司任务超过十条时只取前十条，不补位
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
- Assertion scope: 12 条任务时展开列表 t10 在、t12 不在；controller 截取前十不补位；真实 API 仅请求原有两个固定端点，完整 query 为空，无分页或放大查询上限参数，不扫描任务全量。

#### Scenario: 两板块状态独立

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::展开页单区失败原位重试，另一区仍可读
  - [X] pandora_actions/test/field/home/home_page_test.dart::一格失败不阻塞另一格，重试只重读失败格
- Assertion scope: 目标展开失败时原位显示说明/重试，重试成功后目标出现；返回后任务仍可读；首页一层目标失败不阻塞任务，重试只读失败区。
- Coverage note: 展开页一次只承载一个公司板块，没有同一展开页两板块同时铺开的断言；覆盖的是展开页单区失败与首页另一区可读。

### Requirement: 两个公司板块展开列表留白与信息分层

#### Scenario: 任务展开后更宽松
- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司任务展开列表留白与任务信息分层
- Assertion scope: 页面及条目内边距16，相邻卡片间距12。

#### Scenario: 目标只描边且完整换行
- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开按序编号并使用主题表面70%半透明底，超两行默认可展开收起
  - [X] pandora_actions/test/field/home/tag_event_readability_test.dart::事件纪每条使用主题表面70%半透明底，正文与展开动作可读
- Assertion scope: 条目以主题卡面原色70%不透明度填充、主题可读正文，长文本默认两行且可展开/收起，顺序编号不变，无编辑入口。

#### Scenario: 展开任务信息分层
- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司任务展开列表留白与任务信息分层
- Assertion scope: 首行状态图标/名称/详情箭头，下方真实状态与截止日期，无伪造人员。
