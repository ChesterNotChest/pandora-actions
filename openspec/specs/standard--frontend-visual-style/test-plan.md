# standard--frontend-visual-style 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录 `feat-tag-n-comment` 对任务首标签着色、独立状态表达和首页密度的修改；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 任务着色沿用既有低饱和半透明约定 | 同一任务跨视图出现 | 部分覆盖 | [tag_color_test.dart](../../../pandora_actions/test/field/annotations/tag_color_test.dart)::标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比<br>[home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::状态只影响底色，不改变同一任务卡的高度<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekBlock_usesLowSaturationTint | 首页、任务卡与日历周条分别断言 `tagTint`/固定 HEX 派生；**未**把同一真实任务同时经首页、月、周、日、详情截图逐项比对。 |
| 任务着色沿用既有低饱和半透明约定 | 同色任务条重叠 | 部分覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekOverlapBlocks_keepVisibleBoundaries | 重叠条保留可见边界；本轮未新增“同标签色”重叠的专项断言，标为部分覆盖。 |
| 柔和配色不得牺牲文字与操作辨识 | 粉彩任务底色上显示正文 | 已覆盖 | [tag_color_test.dart](../../../pandora_actions/test/field/annotations/tag_color_test.dart)::标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比 | 浅/深主题极端 HEX 下正文对比度 ≥4.5；首页任务卡文字用主文字色。 |
| 柔和配色不得牺牲文字与操作辨识 | 不依赖色相判断状态 | 部分覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::四种状态在两个任务区都无可见标签，原文/底色/语义保留<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::已关闭任务保留真实状态：无可见状态字，底色与语义仍是已关闭 | 首页四种状态有语义/图标，详情保留状态文字；**未**逐一断言四种图标形状及所有页面的语义名称。 |

## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`523c6a9e46be380737a88f550dc6b174b3ace953ab25ba16ecf9be53a1dce7f3`。
- 本地定向命令包含 `test/field/annotations`、`test/field/home`、`test/core/theme/app_theme_test.dart`、`test/core/ui/design_language_coverage_test.dart`；同一命令共 296 项通过、0 失败（日志：`.cache/pr-review-20261023/reports/tag-targeted-flutter.log`）。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）frontend job 成功；最终 head CI 以 PR 页面为准。
- 限制：未在真机浅深主题、系统字号或读屏器下逐项复核；未运行全量 Flutter。

## Current Mapping

### Requirement: 员工端页眉与纸面自然衔接并以操作图标为主

#### Scenario: 浅深主题下页眉自然融入页面

- Test/check:
  - [X] pandora_actions/test/core/ui/design_language_coverage_test.dart::Scenario 页面无额外页级动作 → 空页眉保留标准高度、无栏目名、无刷新
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 首页问候-摘要-每日事项三段几何
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::首页局部半径字级与52%渐变
- Assertion scope: 现有共享页眉用例断言标准高度、无栏目名、无刷新动作；首页用例断言问候头部使用首页背景、没有完整 `PageHeader`，且深色实际截图不出现浅色卡片块。
- Coverage note: 现有用例是共享页眉契约；首页渐变/无 PageHeader 由新增几何与色板用例覆盖，深色/窄屏实际截图另存供人工对照。

#### Scenario: 顶层入口不重复显示栏目标题

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页无页眉，通知从安全区下开始且不遮挡两区
  - [X] pandora_actions/test/core/ui/design_language_coverage_test.dart::Scenario 页面无额外页级动作 → 空页眉保留标准高度、无栏目名、无刷新
- Assertion scope: 首页不出现完整页眉或「主页」栏目名；共享页眉不重复栏目名、保留标准高度。
- Coverage note: 两个 locator 分别覆盖首页与共享页眉，没有一条测试遍历所有顶层页面；不声称全站已逐页验证。

#### Scenario: 首页顶部圆形新建入口

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页不再提供新建任务入口
  - [X] pandora_actions/test/field/home/home_top_action_test.dart::顶部留白点击不触发新建任务
- Assertion scope: 即使外壳注入 `openTaskCreate`，首页也不显示旧圆形新建按钮或「新建任务」tooltip；点击原顶部区域不触发共享任务创建。
- Coverage note: `home_top_action_test` 的点击坐标改造后会落在问候区域，仍应保持“不触发新建”；它不证明 84 高问候几何，几何由下一场景承担。

#### Scenario: 首页问候头部

- Test/check:
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart::390x844 / 1.3 / light / 首页（无完整页眉，外壳带新建回调也不出加号）
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 首页问候-摘要-每日事项三段几何
- Assertion scope: 新增断言首页渲染 84 高真实问候头部、无完整 `PageHeader`、无共享任务新建、问候不覆盖公司摘要/每日事项；390×844 下问候/摘要/每日事项的 Rect 与参考一致；header audit 另在安全区 24 后断言问候 84×layoutScale 与摘要紧随其后。
- Coverage note: `header_visual_audit_test` 已从未 24px 顶部迁移为问候头部 + 安全区断言；运行结果只留在日志。

#### Scenario: 我的概览收紧而子页保留返回

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::概览不保留完整空页眉：24px 紧凑留白，无栏目名/返回/刷新
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::概览 SafeArea 保留：紧凑留白从安全区下方开始，子页返回栏恢复
- Assertion scope: 「我的」概览保留 24px 紧凑留白、无完整空页眉/栏目名/返回/刷新；安全区后开始；资料/改密子页恢复标准页眉与返回。
- Coverage note: 该场景是本次修改的 standard 要求中未改动的另一局部例外；保留映射用于证明修改首页段没有连带改掉「我的」。

### Requirement: 首页参考图局部视觉例外

#### Scenario: 首页局部半径字级与渐变

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::首页局部半径字级与52%渐变
  - [X] pandora_actions/test/field/home/home_reference_render_test.dart::390x844 实际渲染采样并输出对照截图
  - [X] pandora_actions/test/core/ui/gesture_and_frame_test.dart::未传backgroundGradient保持原pageGradient与paper
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::非首页不读取HomePalette且全局档位不变
- Assertion scope: 新增断言首页 23/25 圆角、17/22/23/13/12/11.5 字级、52% 中停渐变；渐变按 objectBoundingBox 物理向量并采样 8 点；`FieldPageFrame` 不传 `backgroundGradient` 时仍用原 `colors.pageGradient`/`colors.paper`；非首页不读取 HomePalette，全局 20 圆角/全局字级/背景不变。
- Coverage note: 这些是用户授权的首页局部例外；新增用例只证明首页取值与 frame 默认回归，不声称全局标准被替换。

#### Scenario: 真实标签优先与无标签首页例外

- Test/check:
  - [X] pandora_actions/test/field/home/home_palette_readability_test.dart::首页标签原色保留且极端标签颜色上的标题和状态可读 Brightness.light
  - [X] pandora_actions/test/field/home/home_palette_readability_test.dart::首页标签原色保留且极端标签颜色上的标题和状态可读 Brightness.dark
  - [X] pandora_actions/test/field/home/home_svg2_test.dart::App 配色保留首标签原色，无标签灰色，管理端不变
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::真实标签优先且无标签首页#E6EAE6全局#E5E8E5
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::目标预览仅描边无填充
- Assertion scope: 现有 `tagTint` 用例断言首标签原色、无标签 #E5E8E5、管理端不变；新增用例断言首页任务有标签时预览用首标签原色而非 #E6EAE6，无标签时仅首页 #E6EAE6，全局 `tagTint(null)` 仍 #E5E8E5；目标预览只有 border、无 fill。极端黑白红绿蓝标签填色不变，仅当前景对比度不足时选择可读的标题与状态图标前景，保证至少 4.5:1；原前景可读时保持原色。
- Coverage note: 现有用例只测色板函数，不测首页预览；首页优先/局部 fallback 与目标仅描边由新增用例承担。

#### Scenario: 有界对比例外与完整语义

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::首页#737C7B/#89908F有界对比例外与完整语义
- Assertion scope: 新增断言首页 #737C7B/#89908F 保持参考色不加深，合成底实际对比度实测约 4.28/3.25（与批准约 4.25/3.23 的 ±0.1 一致），记录为首页有界例外；文字内容完整、语义不只依赖颜色；其他页面/深色/其他文字仍满足全局 4.5:1，不泛化豁免。
- Coverage note: 该例外是用户明确色值授权的有界偏差；不声称达到 4.5:1，也不允许其他页面复用。
