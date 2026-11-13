# frontend--field-personal-top-tasks Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 视图栏内个人十大任务

#### Scenario: 从视图页眉进入

- Test/check:
  - [ ] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::从视图页眉进入后底部仍选视图，地址是视图栏子路由`
  - [ ] `pandora_actions/test/field/navigation/field_page_router_test.dart::个人十大任务已接真实页面：视图栏子路由、底部仍选视图`
  - [ ] `pandora_actions/test/field/navigation/field_journal_flip_test.dart::入口在视图页眉：push 视图栏子路由，底部仍选视图`
- Assertion scope: 原映射记载：生产路由断言页面呈现、底部选中视图、地址为 `/calendar/personal-top-tasks`；页面无创建/筛选/过滤入口由 `personal_top_tasks_page_test.dart::不提供任务创建与全任务筛选入口` 另覆盖，未证明服务端不下发全任务列表。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 编辑名单与顺序后切到日志再返回

- Test/check:
  - [ ] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::返回视图后再进入：未保存名单与顺序草稿仍在`
  - [ ] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::进入十大任务不会丢日志草稿`
  - [ ] `pandora_actions/test/field/navigation/field_journal_flip_test.dart::切到日志再从底部回视图，落在 /calendar 且草稿页仍保活`
- Assertion scope: 原映射记载：真实生产路由：移出名单并拖动排序后返回视图，再进日志、回视图、从页眉重新进入；名单顺序、未保存提示与日志草稿仍在，页面 State 不被销毁。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 编辑中跨底部栏或进出详情

- Test/check:
  - [ ] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::返回视图后再进入：未保存名单与顺序草稿仍在`
  - [ ] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::任务详情从十大任务 push 后返回，仍在十大任务且草稿不丢`
  - [ ] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::任务详情压在外壳之上，返回后来源栏与十大任务原样保留`
- Assertion scope: 原映射记载：跨底部栏后视图仍回 `/calendar`，重新进入保留草稿；任务详情为根 Navigator overlay，push/pop 后仍停在十大任务路由且未保存提示保持。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 从本人有效关联任务中选择

#### Scenario: 非关联任务不可选

- Test/check:
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::候选范围不扩大：只呈现本人有效关联且可查看的条目`
- Assertion scope: 原映射记载：假仓储只返回 t1/t2 候选，测试断言 t3 与“全公司”不出现；未单独构造“本人创建但未关联”的服务端数据。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 无查看权限不入候选

- Test/check:
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::无查看权限呈现无权限状态，不显示空名单`
- Assertion scope: 原映射记载：覆盖名单读取被拒时的无权限状态；候选读取被拒/无权候选混入未单独具名断言。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 候选超过十条

- Test/check:
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_controller_test.dart::分页可达全部候选：以显式 hasMore 为准，不因名单上限截断`
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::第 11 条勾选被拒绝并给出明确文字，候选列表不受上限影响`
- Assertion scope: 原映射记载：候选分页可越过名单上限继续加载；第 11 条被拒但候选列表仍可达全部。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 普通员工无编辑权可选

- Test/check:
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_contract_plan_test.dart::普通员工无编辑权可选`
- Assertion scope: 现有页面/控制器测试不建模“普通员工无任务编辑权”；无具名断言，不能用候选范围用例替代。
- Coverage note: 该测试为计划项，尚未创建或确认。

### Requirement: 名单最多十条

#### Scenario: 允许十条

- Test/check:
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::允许保存十条，并按服务端已持久化顺序再次读到同一份名单`
- Assertion scope: 原映射记载：十条可保存，保存请求为一份十项名单；重新读取顺序一致。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 拒绝第十一条

- Test/check:
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::超过十条的提交被整体拒绝，且不发出写入请求`
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::第 11 条勾选被拒绝并给出明确文字，候选列表不受上限影响`
- Assertion scope: 原映射记载：控制器拒绝整次写入且保留草稿；选择列表拒绝第 11 条并给出明确文字。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 名单与顺序持久保存

#### Scenario: 退出再进

- Test/check:
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::允许保存十条，并按服务端已持久化顺序再次读到同一份名单`
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::保存提交当前草稿顺序，成功后采用服务端已持久化结果`
- Assertion scope: 原映射记载：保存后新控制器重新读取同一份服务端名单；页面层另有 `保存成功采用服务端已持久化的顺序`。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 更换设备

- Test/check:
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::没有未保存修改时刷新采用服务端名单与顺序（换设备一致）`
- Assertion scope: 原映射记载：假仓储模拟另一设备已保存的名单；刷新采用服务端顺序，未保存草稿不被覆盖的分支另有用例。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 编辑模式以已选名单为主要区域

#### Scenario: 进入编辑模式

- Test/check:
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::进入编辑后显示把手与叉号，候选不并列铺开`
- Assertion scope: 原映射记载：编辑区显示把手/叉号与添加入口，候选列表不并列铺开；首帧布局完成后才接受拖动。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 添加任务入口位于已选列表末尾

#### Scenario: 列表末尾添加

- Test/check:
  - [ ] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::进入编辑后显示把手与叉号，候选不并列铺开`
- Assertion scope: 原映射记载：`personal-top-tasks-add` 在编辑区可见，候选列表未并排；未用几何断言证明该入口必须位于滚动列表最末尾。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 候选任务行整行使用首标签底色

#### Scenario: 候选行整行着色

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::个人十大候选行最外层卡片背景取标签底色
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_visual_test.dart::候选任务行整行标签底色 png
- Assertion scope: 选择列表渲染带有效首标签 `#AABBCC` 的候选 `tagged` 与无标签候选 `untagged`，分别读取最外层 `PaperCard.color`；带标签行等于 `AppColors.light.tagTint('#AABBCC')`。视觉用例在真实候选页渲染同一底色并写出 PNG，不以左侧色条或 chip 代替整行背景。

#### Scenario: 候选行无标签回退

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::个人十大候选行最外层卡片背景取标签底色
- Assertion scope: 无标签候选行最外层 `PaperCard.color` 等于 `AppColors.light.tagTint(null)`，即共享中性回退；同一用例同时断言带标签与无标签两行，避免只看局部装饰。
