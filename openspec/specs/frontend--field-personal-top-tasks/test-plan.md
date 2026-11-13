# frontend--field-personal-top-tasks 测试覆盖

规格：[spec.md](spec.md)

> Mapping-only：`已覆盖`/`部分覆盖`/`未覆盖` 依据测试源码中的 nodeid 与断言范围核对，**不表示本轮执行结果**；本次只修正映射，未重跑耗时测试。
>
> 本表聚焦本轮视图栏入口迁移及三个代表内容合同；未列出的拖动、详情、空状态等 Scenario 未在本次逐条重审。
>
> 2026-11-06 归档收口：旧表格保留为既有映射；`fix-task-tag-surfaces` 新增的候选任务行标签底色映射见文末 `Current Mapping`。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 视图栏内个人十大任务 | 从视图页眉进入 | 已覆盖 | [field_shell_integration_test.dart](../../../pandora_actions/test/field/navigation/field_shell_integration_test.dart)::从视图页眉进入后底部仍选视图，地址是视图栏子路由<br>[field_page_router_test.dart](../../../pandora_actions/test/field/navigation/field_page_router_test.dart)::个人十大任务已接真实页面：视图栏子路由、底部仍选视图<br>[field_journal_flip_test.dart](../../../pandora_actions/test/field/navigation/field_journal_flip_test.dart)::入口在视图页眉：push 视图栏子路由，底部仍选视图 | 生产路由断言页面呈现、底部选中视图、地址为 `/calendar/personal-top-tasks`；页面无创建/筛选/过滤入口由 `personal_top_tasks_page_test.dart::不提供任务创建与全任务筛选入口` 另覆盖，未证明服务端不下发全任务列表。 |
| 视图栏内个人十大任务 | 编辑名单与顺序后切到日志再返回 | 已覆盖 | [field_shell_integration_test.dart](../../../pandora_actions/test/field/navigation/field_shell_integration_test.dart)::返回视图后再进入：未保存名单与顺序草稿仍在<br>::进入十大任务不会丢日志草稿<br>[field_journal_flip_test.dart](../../../pandora_actions/test/field/navigation/field_journal_flip_test.dart)::切到日志再从底部回视图，落在 /calendar 且草稿页仍保活 | 真实生产路由：移出名单并拖动排序后返回视图，再进日志、回视图、从页眉重新进入；名单顺序、未保存提示与日志草稿仍在，页面 State 不被销毁。 |
| 视图栏内个人十大任务 | 编辑中跨底部栏或进出详情 | 已覆盖 | [field_shell_integration_test.dart](../../../pandora_actions/test/field/navigation/field_shell_integration_test.dart)::返回视图后再进入：未保存名单与顺序草稿仍在<br>::任务详情从十大任务 push 后返回，仍在十大任务且草稿不丢<br>::任务详情压在外壳之上，返回后来源栏与十大任务原样保留 | 跨底部栏后视图仍回 `/calendar`，重新进入保留草稿；任务详情为根 Navigator overlay，push/pop 后仍停在十大任务路由且未保存提示保持。 |
| 从本人有效关联任务中选择 | 非关联任务不可选 | 部分覆盖 | [personal_top_tasks_picker_page_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart)::候选范围不扩大：只呈现本人有效关联且可查看的条目 | 假仓储只返回 t1/t2 候选，测试断言 t3 与“全公司”不出现；未单独构造“本人创建但未关联”的服务端数据。 |
| 从本人有效关联任务中选择 | 无查看权限不入候选 | 部分覆盖 | [personal_top_tasks_page_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart)::无查看权限呈现无权限状态，不显示空名单 | 覆盖名单读取被拒时的无权限状态；候选读取被拒/无权候选混入未单独具名断言。 |
| 从本人有效关联任务中选择 | 候选超过十条 | 已覆盖 | [personal_top_tasks_picker_controller_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_controller_test.dart)::分页可达全部候选：以显式 hasMore 为准，不因名单上限截断<br>[personal_top_tasks_picker_page_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart)::第 11 条勾选被拒绝并给出明确文字，候选列表不受上限影响 | 候选分页可越过名单上限继续加载；第 11 条被拒但候选列表仍可达全部。 |
| 从本人有效关联任务中选择 | 普通员工无编辑权可选 | 未覆盖 | — | 现有页面/控制器测试不建模“普通员工无任务编辑权”；无具名断言，不能用候选范围用例替代。 |
| 名单最多十条 | 允许十条 | 已覆盖 | [personal_top_tasks_controller_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart)::允许保存十条，并按服务端已持久化顺序再次读到同一份名单 | 十条可保存，保存请求为一份十项名单；重新读取顺序一致。 |
| 名单最多十条 | 拒绝第十一条 | 已覆盖 | [personal_top_tasks_controller_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart)::超过十条的提交被整体拒绝，且不发出写入请求<br>[personal_top_tasks_picker_page_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart)::第 11 条勾选被拒绝并给出明确文字，候选列表不受上限影响 | 控制器拒绝整次写入且保留草稿；选择列表拒绝第 11 条并给出明确文字。 |
| 名单与顺序持久保存 | 退出再进 | 已覆盖 | [personal_top_tasks_controller_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart)::允许保存十条，并按服务端已持久化顺序再次读到同一份名单<br>::保存提交当前草稿顺序，成功后采用服务端已持久化结果 | 保存后新控制器重新读取同一份服务端名单；页面层另有 `保存成功采用服务端已持久化的顺序`。 |
| 名单与顺序持久保存 | 更换设备 | 已覆盖 | [personal_top_tasks_controller_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart)::没有未保存修改时刷新采用服务端名单与顺序（换设备一致） | 假仓储模拟另一设备已保存的名单；刷新采用服务端顺序，未保存草稿不被覆盖的分支另有用例。 |
| 编辑模式以已选名单为主要区域 | 进入编辑模式 | 已覆盖 | [personal_top_tasks_page_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart)::进入编辑后显示把手与叉号，候选不并列铺开 | 编辑区显示把手/叉号与添加入口，候选列表不并列铺开；首帧布局完成后才接受拖动。 |
| 添加任务入口位于已选列表末尾 | 列表末尾添加 | 部分覆盖 | [personal_top_tasks_page_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart)::进入编辑后显示把手与叉号，候选不并列铺开 | `personal-top-tasks-add` 在编辑区可见，候选列表未并排；未用几何断言证明该入口必须位于滚动列表最末尾。 |

## 历史验证

> 以下为旧工作树的历史执行记录，不代表当前映射所在的工作树；本次未重跑。

### 2026-10-23 PR34 重建定向验证

- 时间：2026-10-23 18:30 +08:00（Asia/Shanghai，本地定向）。
- 版本：`fix/rebuild-better-front-user` 工作树；前端修复 `9d4ada4`，主 spec 同步 `b38438b` 后。
- 主 spec SHA256：`BDFCF8EB2A059E696B721CE833DD892526306CE8B239A98B1DE872E6B29785BA`。
- 命令与环境：`flutter test --no-pub test/field/navigation test/field/personal_top_tasks test/field/journal test/field/home test/field/calendar test/api_field/profile_api_test.dart`；Windows 10，Flutter 3.47.5。
- 结果：744 通过、0 失败、0 跳过。
- 限制：未运行真实后端端到端；草稿保活是路由/widget 级验证，不是设备实测。

## Current Mapping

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
