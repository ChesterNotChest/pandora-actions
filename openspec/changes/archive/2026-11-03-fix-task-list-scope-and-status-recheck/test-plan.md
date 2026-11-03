# Test Plan

## frontend--field-task-overview

### Requirement: 状态标签并集筛选

#### Scenario: 详情状态在读取后变化

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::详情状态与摘要不一致时按已选状态复核，不显示在错误筛选结果中
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::详情状态与摘要不一致时按所选状态复核，不放回错误筛选结果
- Assertion scope: 页面在仓储返回与已选状态不符的条目时不渲染该条，并在末页显示真实空态；适配层在摘要为待审核、详情为进行中时只返回仍为待审核的条目，`total`/`last` 保持服务端口径，未选择状态时不丢弃任务。

### Requirement: 任务列表精简呈现

#### Scenario: 打开任务列表

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::筛选行保持同一行，普通列表不提供扩大范围，可横滑访问时间与重置
- Assertion scope: 普通入口筛选行只有状态、事件类型与时间，不出现范围菜单或「全部可见」文案；三个下拉同一行，横向滑动可访问重置。

### Requirement: 待审核入口复用任务总表并预选状态

#### Scenario: 从首页铃铛进入时只预选待审核

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::授权总数>0：轻量探针启用铃铛，进入总表预选审核队列
- Assertion scope: 铃铛进入后请求带两个审核状态且 `mineOnly=false`，页面只选中这两个状态，并保留范围下拉（默认全部可见），不新增审核队列或一键审核控件。

#### Scenario: 日历入口仍默认全选

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::普通打开任务总表仍默认全选，不携带 status 查询
- Assertion scope: 普通入口五个状态全选、请求带 `mineOnly=true` 且不带 `status`/`eventType`，页面没有范围下拉与「全部可见」文案。

### Requirement: 分类下拉组合筛选

#### Scenario: 组合条件与分页

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::审核上下文组合筛选保持到后续页与详情返回，重置恢复初始范围
- Assertion scope: 审核上下文选择公司事件、本周、部分状态与关键词后，后续页和详情返回仍传同一组条件，范围保持全部可见。

#### Scenario: 普通入口不能扩大范围

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通列表固定我的任务，事件类型从第一页读取且不提供扩大范围
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::筛选行保持同一行，普通列表不提供扩大范围，可横滑访问时间与重置
- Assertion scope: 普通入口每次仓储调用都以 `OverviewScope.mine` 发起，页面没有范围下拉，事件类型切换仍从第 0 页读取。

#### Scenario: 重置条件

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::审核上下文组合筛选保持到后续页与详情返回，重置恢复初始范围
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通列表固定我的任务，事件类型从第一页读取且不提供扩大范围
- Assertion scope: 审核上下文重置后状态全选、范围恢复全部可见、事件类型全部、时间不限、关键词为空并从第 0 页读取一次；普通入口重置后范围仍为我的任务、事件类型恢复全部类型。
