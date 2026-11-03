# frontend--field-navigation Test Plan

Spec: [spec.md](spec.md)

> Mapping-only. `[X]` 表示已从测试源码核对 nodeid 与断言范围，**不是**本轮执行结果；本次只修正映射，未重跑耗时测试。

## Current Mapping

### Requirement: 员工端底部导航

#### Scenario: 导航入口构成

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart::五个入口在界面上都可点，且各自呈现自己的栏
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart::恰好五个入口，名称对应主页/视图/日志/AI 分析/我的
- Assertion scope: 底部导航恰好五个入口，名称与顺序对应主页、视图、日志、AI 分析、我的；逐个点击呈现各自栏。

### Requirement: 无导航不可达的顶层页面

#### Scenario: 遍历顶层页面

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart::遍历全部顶层页面，每个都能由某个入口到达
  - [X] pandora_actions/test/field/navigation/field_page_router_test.dart::五个栏根都命中真实页面类
- Assertion scope: 五个栏根均能命中真实页面；遍历底部入口后五个栏都可到达，个人十大任务不是第六个顶层入口。

### Requirement: 个人十大任务归视图栏

#### Scenario: 从视图页眉进入十大任务面

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::从视图页眉进入后底部仍选视图，地址是视图栏子路由
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::进入十大任务不会丢日志草稿
  - [X] pandora_actions/test/field/navigation/field_page_router_test.dart::个人十大任务已接真实页面：视图栏子路由、底部仍选视图
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::入口在视图页眉：push 视图栏子路由，底部仍选视图
  - [X] pandora_actions/test/field/navigation/field_page_router_test.dart::个人十大任务归视图栏，旧日志路径仍解析到同一页面
- Assertion scope: 页面呈现在 `/calendar/personal-top-tasks`，底部 `NavigationBar` 仍选「视图」；进入前后日历页保持同一个 State；日志草稿在进入十大任务后仍可恢复。路由测试同时断言旧日志路径解析到同一页面、个人十大任务不在 `topLevel`。
- Coverage note: 使用生产 `FieldApp` 路由与真实会话；未接真实后端数据。

#### Scenario: 日志页眉不含任务入口

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::日志页眉不含个人十大任务入口
  - [X] pandora_actions/test/field/navigation/field_page_router_test.dart::「个人十大任务」入口只在视图页眉，日志页眉不再提供
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志页眉只保留创建日志，不提供人员查找或下级日志入口
- Assertion scope: 日志页眉没有「个人十大任务」入口，没有「人员查找」或员工视图入口，也没有旧的「切换到个人十大任务」；视图页眉仍有这些入口。
- Coverage note: 前两个导航用例未单独断言「查看下级日志」快捷动作与「人员查找」；这两项由上面第三个日志页用例否定断言，其余页眉动作约束见 `frontend--field-journal` 台账。

#### Scenario: 从十大任务面回到视图

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::页眉返回视图：回到 /calendar 且日历仍是同一份 State
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::返回视图后再进入：未保存名单与顺序草稿仍在
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::系统返回：十大任务回原视图，选择列表先关闭并保留草稿
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::任务详情从十大任务 push 后返回，仍在十大任务且草稿不丢
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::系统返回/页眉返回都落回 /calendar，十大任务页仍保活
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::切到日志再从底部回视图，落在 /calendar 且草稿页仍保活
- Assertion scope: 页眉返回和系统返回都落回 `/calendar`，日历 State 不变；再次进入时未保存名单、顺序与未保存提示仍在；选择列表打开时系统返回先取消选择而不 pop 页面；任务详情 pop 后回到十大任务且草稿不丢。
- Coverage note: 当前 spec 正文中的旧深链重定向由 `field_shell_integration_test.dart::旧日志深链兼容：重定向到视图栏并返回 /calendar` 与 `field_journal_flip_test.dart::旧日志深链重定向到视图栏新路径并选中视图` 覆盖；spec 未将其单列为 Scenario。

#### Scenario: 动作有文字说明

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_journal_face_header_test.dart::页眉提供「返回视图」动作；深链直达也回到 /calendar
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::页眉返回视图：回到 /calendar 且日历仍是同一份 State
- Assertion scope: 十大任务页眉动作的 tooltip/语义名为「返回视图」，不出现「切换到日志」；深链直达时该动作仍回到 `/calendar`。

### Requirement: 个人十大任务保持既有业务范围

#### Scenario: 不恢复全任务列表

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::不提供任务创建与全任务筛选入口
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::个人十大任务不是第六个底部入口
- Assertion scope: 个人十大任务页不出现创建、筛选或过滤入口；底部仍恰好五个入口，个人十大任务不新增顶层入口。
- Coverage note: 该用例只断言无创建/筛选/过滤文案，不证明服务端没有下发全任务列表；全任务浏览仍由视图月周日视图承载。

#### Scenario: 选择子流程不是全任务浏览

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::候选范围不扩大：只呈现本人有效关联且可查看的条目
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::跨分页勾选保留，确认后存续保序、新增按勾选顺序追加
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::第 11 条勾选被拒绝并给出明确文字，候选列表不受上限影响
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::个人十大任务不是第六个底部入口
- Assertion scope: 选择列表只呈现仓储返回的本人候选（测试中 t1/t2 可见、t3 与“全公司”不出现），确认后只把勾选结果回写名单草稿，不新增顶层入口；候选分页不被名单上限截断。
- Coverage note: 资格过滤由假仓储提供候选集合，未接真实后端；未单独构造“非关联/无权限候选混入”场景。

### Requirement: 未选中页不产生常驻加载态与无效请求

#### Scenario: 未选中页没有常驻加载动画

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_visibility_test.dart::未选中页不呈现加载动画
- Assertion scope: 不可见栏不呈现常驻加载动画。

#### Scenario: 未选中页不发无效请求

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_visibility_test.dart::未选中页不发无效请求，切回后只加载一次
- Assertion scope: 不可见栏不发出只有可见时才需要的请求；切回只加载一次。

#### Scenario: 切回只加载一次

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_visibility_test.dart::未选中页不发无效请求，切回后只加载一次
- Assertion scope: 切回目标栏最多发起一次有意义的加载，不叠加重复请求。

#### Scenario: 加载随可见性结束

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_visibility_test.dart::加载过程中离开可见范围：不再呈现进行中，切回按当前数据决定
- Assertion scope: 加载中离开可见范围后不再呈现进行中；切回按当前数据决定是否加载。

## 返回键逐个审计（2026-11-03）

要求：返回键在任何页面都不能「按了没反应」，也不能越过页内模式直接弹栈；系统返回与页眉返回必须走同一条接线。

| 返回面 | 期望行为 | 证据 |
|---|---|---|
| 任务详情 `/task/:id` | 有未保存草稿先确认，无草稿回落来源 | `task_detail_page_test.dart`::系统返回有未保存修改时同样需要确认，不能直接丢草稿<br>::系统返回没有未保存修改时不弹确认 |
| 新建任务 `/task/new` | 系统返回与页眉返回弹同一路由，回到来源栏 | `field_shell_integration_test.dart`::新建任务：系统返回走路由 owner 的返回动作 |
| 任务总表 `/calendar/tasks` | 弹回来源栏，外壳与底栏仍在 | `field_shell_integration_test.dart`::任务总表：系统返回回到来源栏 |
| 日志只读全文 `/journal/history/:id` | 弹回来源栏 | `field_shell_integration_test.dart`::日志只读全文：系统返回回到来源栏 |
| 员工视图 `/people/:personId/calendar` | 弹回来源栏（从人员查找进入时回查找层级） | `field_shell_integration_test.dart`::员工视图覆盖层：系统返回回到来源栏 |
| 视图周/日层级 | 日→周→月逐级回退，不落到退出应用 | `field_calendar_page_test.dart`::系统返回同样逐级回退：日→周→月，不落到退出应用 |
| 个人十大任务面 | 选择列表先关闭，再回原视图并保留草稿 | `field_shell_integration_test.dart`::系统返回：十大任务回原视图，选择列表先关闭并保留草稿 |
| 「我的」页内分区 | 回到概览而不是把页面弹掉 | `field_profile_page_test.dart`::返回键回到概览而不是弹出页面 |
| 人员查找 | 逐帧回退，仅根帧离开查找页 | `people_lookup_page_test.dart`::逐级进入返回、限定候选去重、最底层点击人员不执行操作 |
| 日志补写编辑器 | 页眉返回改用 `maybePop`，无栈可弹时不崩 | `journal_backfill_test.dart`::补写编辑器显示目标日期与返回入口 |

接线修正：详情页补 `PopScope`（草稿状态驱动 `canPop`）、新建任务页补 `PopScope` 转交 `onBack`、`TaskDetailReturn` 的个人十大任务落点改为 `/calendar/personal-top-tasks`、人员查找与首页展开页的裸 `pop()` 改为 `maybePop()`。
