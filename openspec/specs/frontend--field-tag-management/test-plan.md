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

## 第5项修复证据（2026-10-23）

- 主 spec SHA256：`8378e106e30a380c58d63259d6f675ad876e5853f07c6ab4d9409652b7f3378e`
- 实际角色：dev `app_user.user_id=5` chenjingxing 确为 **FOUNDER/创始人且 ENABLED**；`/api/auth/login`、`/api/auth/me`、`/api/profile` 均返回创始人；后端 `/api/tags` 已通过创始人门禁（空 body 400、删除不存在 404，不是 403）。
- 根因：标签管理页被推到 MaterialApp 根 Navigator，读不到 `FieldPageDependenciesScope`，`user == null` 导致前端本地显示“当前账号不能管理标签”；不是后端权限拒绝。修复：`openTagManagement(context)` 在 push 前捕获并重供依赖；`_TagSessionBoundRoute` 在退出/换账号时关闭旧 route。
- 运行：`flutter test test/field/annotations/tag_management_test.dart --reporter expanded` → **12/12 通过**；`flutter test test/field/profile/field_profile_page_test.dart` → **47/47 通过**；`flutter analyze lib/field/features/annotations test/field/annotations/tag_management_test.dart` → No issues。报告 `.cache/fix-founder-tag-permission-report.md`。

| Requirement | Scenario/行为 | 状态 | 测试位置与 nodeid | 证据/限制 |
|---|---|---|---|---|
| 创始人在 App 管理共享标签 | 根 Navigator 打开标签管理仍保留创始人依赖，不误报无权限 | 已覆盖 | [tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::根 Navigator 打开标签管理仍保留创始人依赖，不误报无权限 | 真实 FieldPageDependenciesScope + 根 Navigator；红/绿已复现。 |
| 创始人在 App 管理共享标签 | 根 Navigator 打开标签管理不扩大权限：管理员仍被拒绝 | 已覆盖 | [tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::根 Navigator 打开标签管理不扩大权限：管理员仍被拒绝 | 管理员非创始人仍被拒绝，不因重放依赖而放宽。 |
| 创始人在 App 管理共享标签 | A 创始人退出后 B 员工登录不复活旧标签管理页 | 已覆盖 | [tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::A 创始人退出后 B 员工登录不复活旧标签管理页 | 会话边界关闭旧 route；真实 AuthSessionController。 |
| 创始人在 App 管理共享标签 | 非创始人/管理员管理标签 | 已覆盖 | [tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::非创始人禁止管理，职位变化后立即收起动作 | 既有前端 + 后端 TagServiceTest；真管理员/员工仍 403。 |

- 限制：未做真机 A→退出→B 登录；未启动 `PANDORA_MYSQL_TEST=true` 的 AnnotationMysqlTest；最终整合全量 Flutter/analyze 已通过，见末节。

## 此前验证（历史，修复前）

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`8378e106e30a380c58d63259d6f675ad876e5853f07c6ab4d9409652b7f3378e`。（历史版本，仅适用于当时验证）
- 本地定向：`flutter test --no-pub -r expanded test/field/annotations ...` 中本规格相关文件全部通过；同一命令共 296 项通过、0 失败（日志：`.cache/pr-review-20261023/reports/tag-targeted-flutter.log`）。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）frontend job 成功；修复后精确 head CI 以 PR 页面为准。
- 限制：本轮未运行全量 Flutter；颜色选择器未在真机触摸/读屏器下验证；后端权限/唯一约束由 `backend--tag` 对应后端台账记录。


## 最终整合验证（2026-10-23）

- 受测源码：`2d664e96d0ba7dd2a2d6ea52907ab4a5cc278d80`，包含本能力；此后文档提交不改变 Dart 树。
- 完整前端：`flutter test --no-pub -r expanded`，2479 通过、0 失败、0 跳过；`flutter analyze --no-pub` 无问题；受影响 38 个 Dart 文件格式检查 0 changed。
- 前述聚焦计数/历史 SHA 仅适用于各自标注的运行；最终范围与限制见 [verify.md](../../changes/fix-calendar-overlap-and-navigation/verify.md)。

## 2026-10-24 月历与十二色变更（未验证）

本轮按用户要求不运行测试。旧首页编辑布局、随机颜色及连续调色盘流程的历史断言不代表当前页面；新场景及待回归范围见 `openspec/changes/journal-month-calendar-and-fixed-tag-palette/implementation.md`。
当前 spec SHA256：`e50fc3b580515966135c86e522c0cdaee303cd321ad9aba0b0d0dcb77cf42962`。

## 2026-10-25 自动化验证
固定十二色、选色前禁用创建、无额外颜色请求、编辑旧色保留、允许同色、失败保留草稿和取消：`test/field/annotations/tag_management_test.dart`。
