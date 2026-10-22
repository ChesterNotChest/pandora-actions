# frontend--field-tag-management 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：覆盖创始人标签管理页、自动配色、独立调色盘及本次修复的分页删除回归；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 创始人在 App 管理共享标签 | 编辑标签颜色 | 已覆盖 | [tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::创始人在App创建任意HEX标签并可编辑 | 创建/编辑名称与 HEX 后服务端返回值回显；保存失败保留表单草稿（另有 `保存失败保留表单和颜色，删除必须确认影响`）。 |
| 创始人在 App 管理共享标签 | 非创始人进入 | 已覆盖 | [tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::非创始人禁止管理，职位变化后立即收起动作 | 职位从创始人变为管理员后入口与列表收起；服务端越权映射到后端 `AnnotationMysqlTest`，但该条件测试在 CI 被跳过，最近运行状态见 `backend--tag` 台账。 |
| 新建标签自动选择易区分的随机颜色 | 参考后续分页 | 已覆盖 | [tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::自动配色读取所有分页，改名和重建不会重置，编辑保留原色 | 读取 page 0/1 后生成颜色并排除已有色；改名不重随机；编辑保留原色。 |
| 新建标签自动选择易区分的随机颜色 | 颜色密集 | 已覆盖 | [tag_colors_test.dart](../../../pandora_actions/test/field/annotations/tag_colors_test.dart)::颜色密集时最大化与现有颜色的最小距离<br>[tag_colors_test.dart](../../../pandora_actions/test/field/annotations/tag_colors_test.dart)::候选全部被占用时不返回相同 HEX，忽略非法历史颜色 | 纯函数断言候选全被占用时仍返回合法非同 HEX；不承诺无限可区分。 |
| 新建标签自动选择易区分的随机颜色 | 读取失败可恢复 | 已覆盖 | [tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::读取失败保留名称，重试成功才允许保存默认色<br>[tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::自动配色失败可手动选择颜色继续，取消调色不改变表单 | 读取失败时保存禁用、名称保留、可重试；也可手动选色继续。 |
| 创建和编辑通过独立调色盘自选颜色 | 实时选色并确认 | 已覆盖 | [tag_color_picker_test.dart](../../../pandora_actions/test/field/annotations/tag_color_picker_test.dart)::无推荐色卡，连续选色实时预览并确认，未确认前不写回 | 拖动连续选色区后 HEX 与预览同步，确认才返回颜色；无推荐色卡。 |
| 创建和编辑通过独立调色盘自选颜色 | 取消不覆盖草稿 | 已覆盖 | [tag_color_picker_test.dart](../../../pandora_actions/test/field/annotations/tag_color_picker_test.dart)::取消和系统返回都不应用新颜色<br>[tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::自动配色失败可手动选择颜色继续，取消调色不改变表单 | 取消按钮与系统返回均不写回；调色盘关闭后表单颜色仍是打开前值。 |
| 创建和编辑通过独立调色盘自选颜色 | 手动允许同色 | 已覆盖 | [tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::手动同色可保存，迟到自动配色不覆盖手动选择 | 手动选择已有色保存成功；迟到自动配色不覆盖手动选择。 |
| 创建和编辑通过独立调色盘自选颜色 | 无效 HEX | 已覆盖 | [tag_color_picker_test.dart](../../../pandora_actions/test/field/annotations/tag_color_picker_test.dart)::非法HEX禁用确认且保留合法预览，合法小写规范化 | 非法输入显示字段错误且禁用确认；合法小写规范化为大写。 |

## 补充回归（本轮修复）

| 行为 | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|
| 删除首页标签后仍能通过分页看到后页标签 | 已覆盖 | [tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::删除首页条目后重载分页，不丢失后页标签 | 21 个标签、删除第 1 条后重载 page 0；原第 21 条仍可见，“更多标签”按服务端 `last` 收起。该测试是本轮针对分页丢失缺陷新增，修复前会失败。 |

## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`8378e106e30a380c58d63259d6f675ad876e5853f07c6ab4d9409652b7f3378e`。
- 本地定向：`flutter test --no-pub -r expanded test/field/annotations ...` 中本规格相关文件全部通过；同一命令共 296 项通过、0 失败（日志：`.cache/pr-review-20261023/reports/tag-targeted-flutter.log`）。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）frontend job 成功；修复后精确 head CI 以 PR 页面为准。
- 限制：本轮未运行全量 Flutter；颜色选择器未在真机触摸/读屏器下验证；后端权限/唯一约束由 `backend--tag` 对应后端台账记录。
