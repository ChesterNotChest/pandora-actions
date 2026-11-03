# Test Plan

## frontend--field-task-overview

### Requirement: 待审核入口复用任务总表并预选状态

#### Scenario: 从首页铃铛进入时只预选待审核

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::审核上下文预选请求状态并保留全部可见范围
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::待审核入口以全部可见打开，不按我的任务收窄
- Assertion scope: 兼容上下文的请求仅含待审核、待关闭、mineOnly=false及分页参数，页面只选中两个请求状态并保留范围下拉；当前首页铃铛读取本人通知未读数并打开通知列表，不打开任务总表。
- Coverage note: 保留历史场景名，入口合同已明确为旧审核上下文兼容；当前铃铛由通知主规格约束。

#### Scenario: 日历入口仍默认全选

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::普通打开任务总表仍默认全选，不携带 status 查询
  - [X] pandora_actions/test/field/navigation/field_page_slots_api_injection_test.dart::FieldApp 把注入的真实适配器集交给生产路由页面
- Assertion scope: 普通打开时五个状态全选，请求带 `mineOnly=true`、不含 status 与 eventType 查询，页面没有范围下拉或「全部可见」文案。
- Coverage note: 返回用例选择周层级，核对 State、周起点和选中日期均保持。

#### Scenario: 预选状态不授予审核动作

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::bell_visibleButNotReviewable_doesNotGrantReviewActions
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::兼容审核上下文审核通过后返回总表移除记录并保留真实空态
- Assertion scope: 预选列表不出现「一键同意」「驳回」等审核控件，权限结论仍由详情与后端决定。

### Requirement: 预选状态下的空态、失败与返回

#### Scenario: 预选列表正常显示并可返回

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::pendingPreset_visibleList_returnsHome
- Assertion scope: 预选列表正常显示记录、搜索与状态下拉，页码从 0 开始；返回首页且不新增底部导航位。

#### Scenario: 状态变化后为空仍显示真实空态

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::兼容审核上下文审核通过后返回总表移除记录并保留真实空态
- Assertion scope: 审核完成返回后若已无可见审核队列任务，显示真实空态与刷新入口，不显示读取失败、不保留已审核记录、不自动改选其它状态。

#### Scenario: 读取失败与重试保留筛选

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::读取失败与空态区分，待审核重试保留条件
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::预选待审核后真实为空仍显示空态，失败可重试且保留筛选
- Assertion scope: 失败显示失败与重试、不显示空态；重试保留状态与范围并从第 0 页读取。

### Requirement: 分类下拉组合筛选

#### Scenario: 组合条件与分页

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::审核上下文组合筛选保持到后续页与详情返回，重置恢复初始范围
- Assertion scope: 审核上下文选择全部可见 + 公司事件 + 部分状态 + 关键词时，后续页与详情返回仍传同一组条件，不在已加载页上伪筛选。

#### Scenario: 普通入口不能扩大范围

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通列表固定我的任务，事件类型从第一页读取且不提供扩大范围
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::筛选行保持同一行，普通列表不提供扩大范围，可横滑访问时间与重置
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::我的任务与事件类型参数交给服务端，默认 mineOnly=true
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 普通入口每次仓储调用都以 `OverviewScope.mine` 发起，页面没有范围下拉或「全部可见」选项；事件类型切换仍从第 0 页读取，服务端仍按 `mineOnly=true` 收窄。

#### Scenario: 业务时区与周月边界

- Test/check:
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::范围、事件类型与业务时区日期筛选完整传给服务端，支持跨月周界和重置
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::负偏移业务时区与跨年周界按配置换算
- Assertion scope: 今天/本周/本月生成闭区间起止并换算为 API 瞬时，终点为该业务日最后一毫秒；负偏移与跨年周界同样按配置业务时区计算。

#### Scenario: 重置条件

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::审核上下文组合筛选保持到后续页与详情返回，重置恢复初始范围
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通列表固定我的任务，事件类型从第一页读取且不提供扩大范围
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::重置筛选作废搜索中的旧响应且只读取第一页
- Assertion scope: 审核上下文重置后状态全选、范围恢复全部可见、事件类型全部、时间不限、关键词为空，取消待触发防抖并从第 0 页读取一次；普通入口重置后范围仍为我的任务、事件类型恢复全部类型。
