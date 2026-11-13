# frontend--field-personal-top-tasks Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 视图栏内个人十大任务

#### Scenario: 从视图页眉进入

- Test/check:
  - [X] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::从视图页眉进入后底部仍选视图，地址是视图栏子路由`
  - [X] `pandora_actions/test/field/navigation/field_page_router_test.dart::个人十大任务已接真实页面：视图栏子路由、底部仍选视图`
  - [X] `pandora_actions/test/field/navigation/field_journal_flip_test.dart::入口在视图页眉：push 视图栏子路由，底部仍选视图`
- Assertion scope: 视图页眉可进入个人十大任务页面，底部仍选视图，地址为视图子路由。

#### Scenario: 编辑名单与顺序后切到日志再返回

- Test/check:
  - [X] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::返回视图后再进入：未保存名单与顺序草稿仍在`
  - [X] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::进入十大任务不会丢日志草稿`
  - [X] `pandora_actions/test/field/navigation/field_journal_flip_test.dart::切到日志再从底部回视图，落在 /calendar 且草稿页仍保活`
- Assertion scope: 删除和拖动后的未保存草稿在切换日志并重新进入后保留；日志草稿也保持。

#### Scenario: 编辑中跨底部栏或进出详情

- Test/check:
  - [X] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::返回视图后再进入：未保存名单与顺序草稿仍在`
  - [X] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::任务详情从十大任务 push 后返回，仍在十大任务且草稿不丢`
  - [X] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::任务详情压在外壳之上，返回后来源栏与十大任务原样保留`
- Assertion scope: 切换底部栏和进入详情后返回时保留名单草稿、顺序和来源栏。

### Requirement: 从本人有效关联任务中选择

#### Scenario: 非关联任务不可选

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::tasksCreatedButNotAssignedAreExcluded`
- Assertion scope: 员工自己创建但未关联的任务不在候选与名单中，尝试选入返回 NOT_FOUND。
- Coverage note: 服务层测试使用内存仓储与可配置权限替身。

#### Scenario: 无查看权限不入候选

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::unviewableAssignedTasksAreExcluded`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::rejectsUnviewableTask`
- Assertion scope: 关联任务无查看权限时不出现在候选与名单；直接选入返回 FORBIDDEN。
- Coverage note: 服务层测试使用内存仓储与可配置权限替身。

#### Scenario: 候选超过十条

- Test/check:
  - [X] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_controller_test.dart::分页可达全部候选：以显式 hasMore 为准，不因名单上限截断`
  - [X] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::第 11 条勾选被拒绝并给出明确文字，候选列表不受上限影响`
- Assertion scope: 候选分页可加载 15 项；已有 10 项时拒绝第 11 项并仍可访问更多候选。

#### Scenario: 普通员工无编辑权可选

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::employeeCanSelectAssociatedViewableTaskWithoutEditPermission`
- Assertion scope: 员工可查看且已关联但无编辑权限的任务出现在候选，且可保存至个人名单。
- Coverage note: 服务层测试使用内存仓储与可配置权限替身。

### Requirement: 名单最多十条

#### Scenario: 允许十条

- Test/check:
  - [X] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::允许保存十条，并按服务端已持久化顺序再次读到同一份名单`
- Assertion scope: 十项名单提交成功，重新创建控制器后按保存顺序读取。
- Coverage note: 仓储为测试替身。

#### Scenario: 拒绝第十一条

- Test/check:
  - [X] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::超过十条的提交被整体拒绝，且不发出写入请求`
  - [X] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::第 11 条勾选被拒绝并给出明确文字，候选列表不受上限影响`
- Assertion scope: 超过十项不发送保存请求；选择第十一项时显示上限提示且计数不变。

### Requirement: 名单与顺序持久保存

#### Scenario: 退出再进

- Test/check:
  - [X] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::允许保存十条，并按服务端已持久化顺序再次读到同一份名单`
  - [X] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::保存提交当前草稿顺序，成功后采用服务端已持久化结果`
- Assertion scope: 提交当前顺序并使用仓储返回值，重新创建控制器后读到同一顺序。
- Coverage note: 仓储为测试替身，未覆盖真实服务端或设备重启。

#### Scenario: 更换设备

- Test/check:
  - [X] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::没有未保存修改时刷新采用服务端名单与顺序（换设备一致）`
- Assertion scope: 替身仓储的已保存顺序改变后，刷新采用新的名单与顺序。
- Coverage note: 使用替身模拟其他设备变更，未执行跨设备验证。

### Requirement: 编辑模式以已选名单为主要区域

#### Scenario: 进入编辑模式

- Test/check:
  - [X] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::进入编辑后显示把手与叉号，候选不并列铺开`
- Assertion scope: 编辑区显示已选项的把手和移除按钮、添加入口，候选列表不并列铺开。

### Requirement: 添加任务入口位于已选列表末尾

#### Scenario: 列表末尾添加

- Test/check:
  - [X] `pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::进入编辑后显示把手与叉号，候选不并列铺开`
- Assertion scope: 已有两项的编辑列表中，添加入口的顶部位于最后一项底部之后。
- Coverage note: 未覆盖超长列表滚动到底部的布局。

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
