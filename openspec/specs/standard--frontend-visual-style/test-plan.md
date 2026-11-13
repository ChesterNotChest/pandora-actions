# standard--frontend-visual-style 测试覆盖

规格：[spec.md](spec.md)

本台账记录 `feat-tag-n-comment` 与 `compact-task-table-tags` 的相关映射；覆盖状态表示断言覆盖，运行结果单列。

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

### Requirement: 字体具有中文层次并优先保证信息可读

#### Scenario: 标题与正文同时呈现

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::字号/字重/行高逐档与规格一致
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::所有 Material 文字槽位使用内嵌字体与规定字号，包含登录标题
- Assertion scope: 页面标题 `28 / 700 / 1.25`、区块标题 `20 / 600 / 1.3`、正文 `16 / 400 / 1.5`、密集数据字号 `14` 与行高 `1.5`、导航与标签 `14 / 600 / 1.4`；两套主题的所有 Material 文本槽位使用 `NotoSansSC` 且字号落在 `14 / 16 / 20 / 28`。
- Coverage note: `AppTextStyles.dense.fontWeight` 未被断言，密集数据 `400` 字重仍为缺口；列出的测试也未渲染真实页面并排检查标题、正文和辅助说明，未断言辅助说明浅色/小字号可读性及具体页面层级。

#### Scenario: 两主题与两端的标题字体一致

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::两主题的字级完全相同，只有颜色不同
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::主题带出内嵌中文字体与纸面底色
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::所有 Material 文字槽位使用内嵌字体与规定字号，包含登录标题
- Assertion scope: 浅色与深色主题的正文 `body` 字号/字重/行高相同而颜色不同；页面标题仅字号相同被断言；两主题的 `bodyMedium`/`bodyLarge` 均使用 `NotoSansSC`；所有 Material 文本槽位使用内嵌字体且字号在 `14 / 16 / 20 / 28`。
- Coverage note: 页面标题的 `fontWeight`、`height` 与颜色未被断言；`两主题的字级完全相同，只有颜色不同` 只针对页面标题断言了 `fontSize`，并断言正文尺寸/字重/行高/颜色及字体族。未分别实例化员工端与管理端页面；未验证运行时不会请求在线字体，也未断言标题不是图片。

### Requirement: 圆角与间距使用有限的统一档位

#### Scenario: 两端文字动作按钮采用胶囊外形

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::文字动作按钮为胶囊：圆角随高度取一半
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::主要按钮为胶囊，圆角随高度取一半
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::危险按钮：失败色实心 + 明确动作文字
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::次要按钮：纸面底色 + 1 像素主文字色轮廓
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::禁用：不接受操作
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::异步动作：显示进度并禁止重复提交，完成后恢复
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::失败不产生未处理异常，按钮回到可用状态（错误文字由调用方给出）
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::键盘焦点有清晰轮廓
- Assertion scope: 主题层断言 filled、outlined、text 三种 `ButtonStyle` 的圆角均为 `24`；主要 `PaperButton` 使用主文字色实心、圆角为 `24`、高度 `48`；次要 `PaperButton` 使用纸面底色和 `1` 像素主文字色轮廓；危险 `PaperButton` 使用失败色实心、显示明确动作文字且圆角为 `24`；禁用按钮 `semantics.enabled=false`；异步动作显示进度、重复点击不产生第二次提交并在完成后恢复；失败用例断言无未处理异常且动作文字「保存」仍在，未断言 `Semantics.enabled`、`onPressed` 或 `busy`；焦点用例断言 `FocusNode` 可获焦、`FocusableActionDetector.enabled=true` 且存在 `DecoratedBox`。
- Coverage note: 颜色角色由主要/次要/危险行覆盖；缺口为次要按钮动作文字「取消」未显式 `find.text`，失败后是否恢复可用/可点击未断言（只断言无异常与动作文字），按下反馈未断言，焦点用例只断言 `FocusNode`/`enabled`/`DecoratedBox` 而未断言轮廓颜色/粗细，员工端/管理端页面实例未分别渲染。

#### Scenario: 多个页面并排检查

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::间距 / 圆角 / 轮廓 / 图标
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::输入框圆角 12，聚焦用 2 像素主文字色轮廓
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::内容表面、圆角 20；重点容器用 2 像素主文字色轮廓
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::所有状态含待关闭都显示完整名称，底色为低饱和半透明合成色
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::主要按钮为胶囊，圆角随高度取一半
- Assertion scope: 共享间距档位为 `4 / 8 / 12 / 16 / 24 / 32`，圆角档位为 `8 / 12 / 20`，按钮胶囊半径 `24`；输入框圆角 `12`，卡片圆角 `20`，状态胶囊圆角 `8`，主要按钮胶囊半径 `24`。
- Coverage note: 未并排渲染多个真实页面，也未断言页面间差异可由组件用途或信息密度解释；当前只验证共享档位与代表性组件取值。

#### Scenario: 任务表格标签使用有界紧凑尺寸

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::空标签不占位，负责人空值与详情失败保留，已有标签收紧
  - [X] pandora_actions/test/field/annotations/tag_labels_test.dart::默认标签保持原字号、内边距和间距
- Assertion scope: 任务表格标签 `TagLabels.compact=true`，标签文字 `fontSize=12`、`height=1.3`，容器内边距为水平 6、垂直 1，单个标签区高度小于 24；默认 `TagLabels` 仍保持 `Wrap.spacing=8`、`runSpacing=6`、容器内边距 `8×4`、圆角 `AppRadius.chipBorder`、圆点大小 10，高度大于 24。
- Coverage note: 未断言紧凑标签间距 `4 / 2` 或紧凑圆角仍为 `8`；默认用例只以组件参数证明其他页面默认档位未变，未逐页渲染首页、日历、日志与详情。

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
