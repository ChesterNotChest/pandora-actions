# frontend--field-personal-top-tasks 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮新增：重点映射入口迁移后的名单/顺序草稿保活，以及个人十大任务页的内容合同；页面级既有断言保留在文件内，本表只列本轮复核到的代表用例。覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 日志入口另一面为个人十大任务 | 从视图页眉进入 | 已覆盖 | [field_shell_integration_test.dart](../../../pandora_actions/test/field/navigation/field_shell_integration_test.dart)::从视图页眉进入另一面：切栏改面，不换路由销毁宿主<br>[field_journal_flip_test.dart](../../../pandora_actions/test/field/navigation/field_journal_flip_test.dart)::入口在视图页眉：从视图进入落在十大任务面，且不换路由 | 底部栏切到日志并呈现十大任务面；不换路由。 |
| 日志入口另一面为个人十大任务 | 编辑名单与顺序后切到日志再返回 | 已覆盖 | [field_shell_integration_test.dart](../../../pandora_actions/test/field/navigation/field_shell_integration_test.dart)::十大任务编辑名单与顺序后切日志、跨栏、进详情返回，草稿都还在 | 真实生产路由：移出名单、拖动排序后切日志，再从视图页眉返回，草稿与顺序仍在。 |
| 日志入口另一面为个人十大任务 | 编辑中跨底部栏或进出详情 | 已覆盖 | [field_shell_integration_test.dart](../../../pandora_actions/test/field/navigation/field_shell_integration_test.dart)::十大任务编辑名单与顺序后切日志、跨栏、进详情返回，草稿都还在 | 切「我的」再回日志、push 任务详情再 pop，均保持编辑状态与未保存提示。 |
| 从本人有效关联任务中选择 | 非关联、无权限与普通员工可选 | 已覆盖 | [personal_top_tasks_page_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart)::非关联任务不可选<br>::无查看权限不入候选<br>::普通员工无编辑权可选 | 页面替身与真实选择流程覆盖资格分支；未接真实后端。 |
| 名单最多十条 | 超过十条整体拒绝；保存采用服务端顺序 | 已覆盖 | [personal_top_tasks_page_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart)::超过十条的提交被整体拒绝，不发出写入请求<br>::保存成功采用服务端已持久化的顺序 | 提交上限与回显顺序均有断言。 |
| 添加任务入口位于已选列表末尾 | 末尾添加与空名单可达 | 已覆盖 | [personal_top_tasks_page_test.dart](../../../pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart)::进入编辑后显示把手与叉号，候选不并列铺开<br>::空名单：空状态且不伪造条目 | 添加入口在名单滚动区末尾，空名单仍可达。 |

## 最近验证

### 2026-10-23 PR34 重建定向验证（当前）

- 时间：2026-10-23 18:30 +08:00（Asia/Shanghai，本地定向）。
- 版本：`fix/rebuild-better-front-user` 工作树；前端修复 `9d4ada4`，主 spec 同步 `b38438b` 后。
- 主 spec SHA256：`BDFCF8EB2A059E696B721CE833DD892526306CE8B239A98B1DE872E6B29785BA`。
- 命令与环境：`flutter test --no-pub test/field/navigation test/field/personal_top_tasks test/field/journal test/field/home test/field/calendar test/api_field/profile_api_test.dart`；Windows 10，Flutter 3.47.5。
- 结果：744 通过、0 失败、0 跳过；本能力页面文件包含在该批次内。
- 限制：未运行真实后端端到端；草稿保活是路由/widget 级验证，不是设备实测。
