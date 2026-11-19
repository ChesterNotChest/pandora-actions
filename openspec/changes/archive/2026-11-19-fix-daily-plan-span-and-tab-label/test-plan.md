# Test Plan

## frontend--field-daily-plans

### Requirement: 跨天事项连续展示

#### Scenario: 同周跨天连续条

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plan_week_layout_test.dart::同周跨月合并为一条连续段，不按月切分
  - [X] pandora_actions/test/field/daily_plans/daily_plans_span_test.dart::同周跨天渲染一条连续条并可点击编辑
- Assertion scope: 同周跨月事项只产生一个连续段（不按月切分）；周二至周四渲染只画一条覆盖三列并可点击编辑。

#### Scenario: 跨周跨月续接

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plan_week_layout_test.dart::跨周在周边界分段且各段只覆盖本周
  - [X] pandora_actions/test/field/daily_plans/daily_plan_week_layout_test.dart::周日至下周二跨周分段且周内跨月连续
  - [X] pandora_actions/test/field/daily_plans/daily_plans_span_test.dart::跨周跨月两个周段各自覆盖本周且可编辑
- Assertion scope: 周日到下周周二的事项在两个周内分别产生正确日期段，周界分段且周内跨月不额外切断；两个周段均可点击编辑。

#### Scenario: 重叠事项与隐藏计数

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plan_week_layout_test.dart::每日前两条与隐藏计数准确，相交段分配到不同轨道
  - [X] pandora_actions/test/field/daily_plans/daily_plans_span_test.dart::重叠跨天条分轨不互盖且+3只列真正隐藏项
  - [X] pandora_actions/test/field/daily_plans/daily_plans_span_test.dart::起始日被更强事项占满时条从首个可见日开始且浮窗准确
- Assertion scope: 每天画出的事项是排序前两条，相交段分配不同轨道且不互盖；+n 与浮窗只列真正隐藏项；起始日被占满时连续条从首个可见日开始。

#### Scenario: 拖动连续条

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::跨月事项在覆盖日显示，移动后保留时间和跨度
  - [X] pandora_actions/test/field/daily_plans/daily_plans_span_test.dart::长按跨天条拖动保留开始时刻、结束时刻与跨度
- Assertion scope: 控制器移动保留跨月跨度与时分；连续条长按拖动只提交一次，移动后开始/结束时刻与跨度均保持。

### Requirement: 每日事项月历视觉几何

#### Scenario: 参考周几何与日期基线

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_visual_geometry_test.dart::390x844 周高 132 与日期基线 404-536-668-800
  - [X] pandora_actions/test/field/daily_plans/daily_plans_visual_geometry_test.dart::390x844 选中日期圆心 195-530 半径 16
- Assertion scope: 周行高 132，日期基线、卡片与页头几何保留，选中日期圆心与半径正确。

#### Scenario: 两条事项与 +n 几何

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_visual_geometry_test.dart::390x844 五条显示前两条与+3胶囊28.57×18
- Assertion scope: 单日两条事项各高 28、间隔 4，正文 11.5 保留两行；顶边 y548/y580，+3 顶边 y608、高 18，隐藏数量正确。

#### Scenario: 共享日历默认不变

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_continuous_geometry_override_test.dart::未传几何覆盖时任务与人员月历周高和日期圆保持原值
- Assertion scope: 未传每日事项样式覆盖时，任务与人员日历保留原周高、日期圆及几何参数。

#### Scenario: 窄屏大字与深色仍可滚动

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_visual_geometry_test.dart::360x800 1.3 深色日期事项不重叠且可滚动
- Assertion scope: 窄屏、1.3 字号、深色下事项和 +n 不互盖，周行按字号放大并保持滚动。

#### Scenario: 视觉改造后业务交互保留

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_span_test.dart::长按跨天条拖动保留开始时刻、结束时刻与跨度
  - [X] flutter test test/field/daily_plans
- Assertion scope: 连续条手势保持跨度，既有每日事项目录回归覆盖浮窗、新建编辑删除、滚动、取消与失败回滚、账号隔离。

## frontend--field-navigation

### Requirement: 员工端底部导航

#### Scenario: 导航入口构成

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart::恰好五个入口，名称对应主页/视图/日志/AI 分析/我的
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart::五个入口在界面上都可点，且各自呈现自己的栏
- Assertion scope: 底栏名称顺序为首页、视图、日志、AI 分析、我的，点击仍进入既有对应栏目。
