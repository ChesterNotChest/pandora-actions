# standard--frontend-visual-style Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 两端空结果与失败反馈明确区分

#### Scenario: 查询成功但没有记录

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:276-308：`空态不显示可见重试，读屏仍可触发同一刷新`，断言「暂无数据」+说明，「重新读取」与 `PaperButton` 均不出现，等价刷新走不可见语义动作
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:346-370：`空态的业务动作（新建 / 新增）仍然可见且真实生效`，业务新增按钮保留且不冒充刷新
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:372-388：`空态没有等价刷新回调时不伪造动作`
- Assertion scope: 空结果使用正常说明、无失败样式与重试按钮，业务新增入口保留；未断言“已有刷新能力继续可用”在每一页都成立。

#### Scenario: 数据查询失败

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:390-405：`失败态：明确错误文字 + 数据区重试入口，且不与下拉刷新冲突`，断言「读取失败」+具体原因，点「重新读取」触发重试
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:483-498：`失败给出重试且不显示为已到末尾`
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:407-418：权限不足给文字说明且不出现「重新读取」
- Assertion scope: 失败态与空态在组件层被明确区分且失败保留恢复入口；未逐页验证失败文案不冒充正常空结果。

### Requirement: 两端共用视觉语言并适应各自操作环境

#### Scenario: 同一操作跨页面出现

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:114-134：`文字动作按钮为胶囊：圆角随高度取一半`，filled/outlined/text 三种 `ButtonStyle` 圆角统一 24
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:36-58：主要/次要按钮的颜色角色与 1 像素轮廓来自统一主题，不由页面自选
  - [ ] 覆盖缺口：未并排渲染员工端与真实管理端页面断言同类按钮/输入框/标签的颜色角色、圆角、状态表现逐项一致。
- Assertion scope: 断言 filled/outlined/text 三种按钮圆角统一为胶囊、主要与次要按钮的颜色角色及 1 像素轮廓取自统一主题而非页面自选；未并排渲染两端真实页面逐项比对。

#### Scenario: 管理端呈现业务表格

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart:19-51：`浅色导航与账户区保持参考图取色`，导航底、选中底、选中标记与账户区取共用角色
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart:173-221：`窄屏、常规与宽屏下浅深色均不溢出且账户区可见`，桌面档位下左导航/工作区/账户区保留
  - [X] pandora_actions/test/admin/ui_audit/web_final_audit_render_test.dart:233：`人员页 $suffix：工具行对齐、标签与值不粘连`，桌面表格行对齐与信息密度
- Assertion scope: 管理端保留桌面布局与操作密度，同时使用当前主题色角色与同系列图标；未断言组织关系页与人员列表页的全部视觉细节。

### Requirement: 浅色与深色主题使用同一组语义角色

#### Scenario: 系统切换深色

- Test/check:
  - [X] pandora_actions/test/core/ui/gesture_and_frame_test.dart:255-288：`主题切换只更新视觉，不重置页面状态与滚动位置`，断言滚动偏移保持、上下文文本仍在、色板切到 `AppColors.dark`
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart:53-133：深色导航/选中项/账户区必须使用深色角色且不得复用浅色底，文字对比度 ≥4.5
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:709-725：`深色主题下同一状态名称与含义不变`
- Assertion scope: 切深色只换视觉、状态不丢，且深色页面不混入浅色块；未断言“暖炭底色”这一具体纸面色值的页面级渲染（色值本身由 app_theme_test 断言）。

#### Scenario: 两主题显示同一任务

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_color_test.dart:6-27：浅/深两套色板下 `taskTint` 一致语义、`tagTint` 可区分、极端 HEX 文字对比 ≥4.5
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:335-345：`深色主题按当前色板计算，文字仍取主文字色`
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:255-266：`深色主题使用当前主题色板`，状态名仍是「已驳回」
- Assertion scope: 同一任务在两主题下映射角色与业务含义相同、文字可读；未在同一真实任务上做双主题截图对照。

### Requirement: 以温暖中性色和柔和粉彩建立色彩层级

#### Scenario: 页面整体观感

- Test/check:
  - [ ] 覆盖缺口：无“首页、列表与表单并排检查”的整体观感断言，也没有粉彩色块不压过正文的视觉权重检查。
- Assertion scope: 无可执行断言——没有并排检查首页/列表/表单的整体观感用例，也没有断言粉彩色块的视觉权重不压过正文。

#### Scenario: 颜色不被推断成业务规则

- Test/check:
  - [ ] 覆盖缺口：无断言粉彩/浅绿/珊瑚粉不被赋予“已完成”“紧急”等新语义；现有用例只断言任务状态不再决定主体底色（app_theme_test.dart:320-333），不覆盖“不新增语义”。
- Assertion scope: 现有唯一相关断言是任务状态不改变主体底色、无标签取中性色，因此只核对“色相不驱动状态”的正向行为，不含“粉彩/浅绿/珊瑚粉未被赋予已完成/紧急等新语义”的反向检查。

### Requirement: 轮廓层级用于建立重点而不围住全部数据

#### Scenario: 重点与普通信息并存

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:170-193：`内容表面、圆角 20；重点容器用 2 像素主文字色轮廓`，普通卡 1 像素轻线、重点卡 2 像素主文字色
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:200-228：轮廓档位只有 `1 / 2`，图标笔画按 24 栅格校准为 2
- Assertion scope: 主要操作/重点容器与普通数据区在轮廓重量上有明确区分；未在真实页面中同时渲染主要操作、普通列表与辅助分隔线做视觉重量比较。

#### Scenario: 手绘图标位于列表中

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:528-550：`图标动作有准确无障碍名称与命中范围`，命中尺寸固定为 `AppIconSize.headerHit`，不随装饰轮廓变化
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:502-516：`全部图形可绘制且尺寸一致`，同一尺寸 24 下无异常
  - [ ] 覆盖缺口：未断言图标与文本同一行时的文本基线/各行对齐（手绘感不外溢到排版）。
- Assertion scope: 断言图标动作的点击范围固定为 `AppIconSize.headerHit` 且不随装饰轮廓变化、无障碍名称准确，全部图形在同一 24 尺寸下可正常绘制；不核对图标与文本同行时的基线对齐。

### Requirement: 员工端页眉与纸面自然衔接并以操作图标为主

#### Scenario: 浅深主题下页眉自然融入页面

- Test/check:
  - [X] pandora_actions/test/core/ui/gesture_and_frame_test.dart:147：`页眉与正文共用纸面底色，无分割线与投影`
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:95-112：`appBarTheme.backgroundColor == colors.paper`、`elevation` 与 `scrolledUnderElevation` 均为 0
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart:75-85：标准页眉 Material 颜色为该主题 `paper`、`elevation` 0、无 `Divider`
- Assertion scope: 两主题下页眉与纸面同色、无分割线/栏框/投影，并保留标准高度；未断言员工端每个页面顶部都满足该约束。

#### Scenario: 顶层入口不重复显示栏目标题

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart:47：`首页无页眉，通知从安全区下开始且不遮挡两区`
  - [X] pandora_actions/test/core/ui/design_language_coverage_test.dart:20：`Scenario 页面无额外页级动作 → 空页眉保留标准高度、无栏目名、无刷新`
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart:86-90：页眉内不得出现「主页」「视图」「日志」等栏目名/页面类型标题
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart:176：导航选中项仍有图标、短文字与柔和黄选中底
- Assertion scope: 顶层页面页眉不重复栏目名、选中标记由导航承担；未遍历全部五个顶层页面（首页+共享页眉契约组合覆盖）。

#### Scenario: 首页顶部圆形新建入口

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart:60：`首页不再提供新建任务入口`
  - [X] pandora_actions/test/field/home/home_top_action_test.dart:8：`顶部留白点击不触发新建任务`
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart:60-63：首页分支断言外壳注入 `onCreate` 后 `createTapped` 仍为 false
- Assertion scope: 旧圆形新建入口与共享新建动作在首页均不出现、点击原顶部区域不触发创建；84 高问候几何由下一场景承担。

#### Scenario: 首页问候头部

- Test/check:
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart:45-47 + 141：参数化用例 `390x844 / 1.3 / light / 首页（无完整页眉，外壳带新建回调也不出加号）`（另有 `360x800`、`dark`、`首页（无完整页眉 + 空动作留白）` 变体）
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart:224-241：断言无 `PageHeader`、`Scaffold.appBar` 为 null、`HomeGreetingHeader` 顶部 24、高度 84×1.3，且摘要条紧接其下
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart:73：`390x844 首页问候-摘要-每日事项三段几何`
- Assertion scope: 安全区后为 84 高真实问候头部、不渲染完整 `PageHeader`、不显示共享新建按钮、不遮挡公司摘要与每日事项。

#### Scenario: 我的概览收紧而子页保留返回

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart:374：`概览不保留完整空页眉：24px 紧凑留白，无栏目名/返回/刷新`
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart:327：`概览 SafeArea 保留：紧凑留白从安全区下方开始，子页返回栏恢复`
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart:64-65 + 143-144：`我的概览（24px 紧凑留白）` 走紧凑分支，`编辑子页（返回 + 姓名）` 断言标准页眉高度 + 24 安全区
- Assertion scope: 概览保留约 24px 紧凑留白且无完整空页眉，资料/改密子页恢复标准页眉与返回，不补栏目名或装饰动作。

### Requirement: 字体具有中文层次并优先保证信息可读

#### Scenario: 标题与正文同时呈现

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:166-182：`字号/字重/行高逐档与规格一致`，页面标题 28/700/1.25、区块 20/600/1.3、正文 16/400/1.5、密集 14/1.5、导航 14/600/1.4
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:8-33：所有 Material 文字槽位使用内嵌字体且字号落在 `14/16/20/28`
  - [ ] 覆盖缺口：`AppTextStyles.dense.fontWeight` 未被断言；也未渲染真实页面并排检查辅助说明的可读性。
- Assertion scope: 断言标题/区块/正文/密集/导航五档的字号、字重、行高逐档落位，且所有 Material 文字槽位使用内嵌字体、字号只取 14/16/20/28；未断言 `dense.fontWeight` 与真实页面的辅助说明可读性。

#### Scenario: 两主题与两端的标题字体一致

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:184-196：`两主题的字级完全相同，只有颜色不同`，正文尺寸/字重/行高相同、标题字号相同、颜色不同
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:95-112：`主题带出内嵌中文字体与纸面底色`
  - [X] pandora_actions/test/field/navigation/field_page_scope_test.dart:234-248：员工端入口使用共用主题与内嵌字体
  - [ ] 覆盖缺口：页面标题的 `fontWeight`/`height` 未在双主题下断言；未分别实例化管理端页面，也未断言运行时不会请求在线字体或把业务文字做成图片。
- Assertion scope: 断言浅深两主题字级完全相同、只颜色不同，主题带出内嵌中文字体，员工端入口使用共用主题与内嵌字体；未在双主题下断言标题 `fontWeight`/`height`，也未实例化管理端页面。

### Requirement: 图标采用同一系列的手绘轮廓语言

#### Scenario: 导航图标并排展示

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart:47-59：`五个入口使用同一系列的手绘轮廓图形，不复用同一个图标`，glyph 必须来自 `PaperGlyph` 系列且五个不同
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart:31-45：`每个入口都有图标、短文字与无障碍名称`，视觉尺寸基线 28
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart:176：`导航外观取自共用主题：纸面底、柔和黄指示底、28 图标`
- Assertion scope: 同栏图标同系列、入口名来自本项目导航规格；未断言轮廓/填色细节程度的逐图标一致性（只断言系列与尺寸）。

#### Scenario: 复用参考图风格

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:518-526：`粉彩填色为同一系列角色，珊瑚强调色不承担操作识别`，pastel 取自 butter/lilac/mint，笔画统一 24 栅格 2 单位
  - [ ] 覆盖缺口：无断言“不把参考图角色/图标裁切成项目素材”（图标由代码绘制，但没有禁止引入位图素材的检查）。
- Assertion scope: 断言粉彩填色只取 butter/lilac/mint 同一系列角色、笔画统一 24 栅格 2 单位、珊瑚粉只作强调不承担操作识别；不含“不引入参考图位图素材”的检查。

### Requirement: 组件状态在轻松外观下仍清晰且一致

#### Scenario: 输入失败

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:570-592：`校验失败给出错误文字，不只表现为边框变色`，提交失败后出现字段错误文字且 `summaryError` 非空
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:594-607：输入框聚焦轮廓来自统一主题（2 像素主文字色）
- Assertion scope: 错误以文字+字段定位表达；未断言错误区不被装饰插画覆盖（组件层无插画）。

#### Scenario: 管理端键盘操作

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:138-166：`键盘焦点有清晰轮廓`，断言 `FocusNode` 可获焦、`FocusableActionDetector.enabled` 为真、焦点态存在 `DecoratedBox`
  - [X] pandora_actions/test/admin/shell/admin_long_text_test.dart:129：`键盘 Tab 焦点到达时显示完整原文`，管理端键盘可达且不改动业务状态
  - [ ] 覆盖缺口：焦点轮廓的颜色与粗细未被断言（只断言存在装饰盒）；也未覆盖表格内逐控件 Tab 顺序。
- Assertion scope: 断言控件 `FocusNode` 可获焦、`FocusableActionDetector.enabled` 为真、焦点态存在焦点装饰盒，管理端 Tab 到达时显示完整原文且不改业务状态；未断言焦点轮廓的颜色/粗细与表格内 Tab 顺序。

### Requirement: 任务着色沿用既有低饱和半透明约定

#### Scenario: 同一任务跨视图出现

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart:1251-1292：`taskTint_consistentAcrossCalendarViews`，同一任务在月条、周块、日卡使用同一 `taskTint`
  - [X] pandora_actions/test/field/annotations/tag_color_test.dart:6-27：状态不再决定主体底色，极端标签仍保证文字对比
  - [X] pandora_actions/test/field/home/home_density_test.dart:74：`任务摘要只显示视觉状态，不显示可见状态标签`
  - [ ] 覆盖缺口：未把同一真实任务经首页、月、周、日、详情逐项比对（各用例分别断言 tint/状态表达）。
- Assertion scope: 断言同一任务在月条、周块、日卡共用同一 `taskTint`，状态不决定主体底色且极端标签下正文对比仍 ≥4.5，首页摘要只显示视觉状态不显示可见状态标签；未把同一真实任务经首页/月/周/日/详情逐项比对。

#### Scenario: 同色任务条重叠

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart:473：`同周 segment 按起始列 first-fit 到最多 3 lane，lane 内不重叠`
  - [X] pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart:211：`weekGrid_allDay_overlappingRunsShareSingleRowAndHideExtras`，重叠 run 共用单行并隐藏冗余
  - [ ] 覆盖缺口：无「同标签色任务条按统一透明度叠加且保留轮廓边界」的断言（旧 test-plan 引用的 `calendar_week_time_layout_test.dart::weekOverlapBlocks_keepVisibleBoundaries` 在当前仓库中已不存在）。
- Assertion scope: 断言同周重叠 segment 按起始列 first-fit 排到最多 3 lane 且 lane 内不重叠、重叠 run 共用单行并隐藏冗余；未断言同标签色任务条的叠加透明度与轮廓边界保留。

### Requirement: 圆角与间距使用有限的统一档位

#### Scenario: 两端文字动作按钮采用胶囊外形

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:114-134：三种 ButtonStyle 圆角均为 `24`，等于 `AppRadius.pillOf(48)`
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:36-43：主要按钮圆角为胶囊、高 48、主文字色实心
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:45-58：次要按钮纸面底色 + 1 像素主文字色轮廓
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:60-73：危险按钮失败色实心、动作文字「退出登录」、圆角同为胶囊
- Assertion scope: 三种按钮角色同一几何规则；未分别渲染员工端/管理端页面实例，也未断言按下反馈。

#### Scenario: 多个页面并排检查

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:200-228：`间距 / 圆角 / 轮廓 / 图标`，档位 `4/8/12/16/24/32`、圆角 `8/12/20`、轮廓 `1/2`、图标 `24/28`
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:136-152：输入框圆角 `12`，聚焦 2 像素主文字色
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:170-193：卡片圆角 20
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:218-245：状态胶囊圆角 `AppRadius.chipBorder`（8）
  - [ ] 覆盖缺口：未并排渲染多个真实页面，也未断言页面间差异能由组件用途或信息密度解释。
- Assertion scope: 断言间距 4/8/12/16/24/32、圆角 8/12/20、轮廓 1/2、图标 24/28 档位封闭，输入框圆角 12、卡片 20、状态胶囊 8 全部落在这些档位内；未并排渲染多个真实页面。

#### Scenario: 任务表格标签使用有界紧凑尺寸

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart:119：`空标签不占位，负责人空值与详情失败保留，已有标签收紧`
  - [X] pandora_actions/test/field/annotations/tag_labels_test.dart:14：`默认标签保持原字号、内边距和间距`，其他页面共享标签默认值不变
  - [ ] 覆盖缺口：未断言紧凑档的标签间距 `4 / 2` 与紧凑圆角仍为 `8`；也未断言该例外不外溢到首页/日历/详情。
- Assertion scope: 断言任务表格里空标签不占位、已有标签收紧而负责人空值与详情失败仍保留，同时其他页面共享标签的默认字号/内边距/间距不变；未断言紧凑档间距 `4 / 2` 与紧凑圆角仍为 8。

### Requirement: 名单编辑区使用统一三横线把手与圆形叉号

#### Scenario: 两处编辑控件一致

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart:299-317：`已入选行左侧有三横线把手、右侧有圆形叉号，且没有上移/下移文字按钮`，断言把手在叉号左侧
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart:422-461：`进入编辑后显示把手与叉号，候选不并列铺开`
  - [ ] 覆盖缺口：未在同一条用例中比对两处把手的轮廓粗细、主题色角色与命中范围一致性。
- Assertion scope: 断言目标管理页与个人置顶任务页进入编辑后都出现三横线把手与圆形叉号、把手位于叉号左侧且候选不并列铺开、没有上移/下移文字按钮；未在同一用例中比对两处把手的轮廓粗细、色角色与命中范围。

### Requirement: 只读内容不添加常驻标志

#### Scenario: 查看不可编辑的信息

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart:251-302：`呈现头像姓名，陈列区只有职位与在职天数`，断言 `find.text('只读')` 为空，同时保留 tooltip 与 `Semantics.hint` 说明
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart:557-594：编辑子页身份字段同样无「只读」标志，限制原因由 hint 表达
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart:938-946：改密子页当前账号只读且无「只读」标志
  - [X] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart:274-291：`只读页面不存在编辑、删除或恢复入口`
- Assertion scope: 只读由查看行为与缺失写入口表达，无常驻徽标且限制原因可获知；未逐一覆盖职位/归档之外的只读字段。

### Requirement: 柔和配色不得牺牲文字与操作辨识

#### Scenario: 粉彩任务底色上显示正文

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:358-376：`文字在最终底色上保持足够对比（WCAG 4.5:1）`，浅/深两套色板全部状态断言 `taskInk` vs `taskTint` ≥ 4.5
  - [X] pandora_actions/test/field/annotations/tag_color_test.dart:12-25：极端 HEX（黑/白/红/绿/蓝）下正文对比 ≥4.5
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:378-398：墨色/次要文字在纸面与内容面 ≥4.5，含 `AppColors.adminLight`
- Assertion scope: 粉彩/低饱和（已合成）底色上的必要文字对比达标；未覆盖多层半透明叠加后的最终合成色对比。

#### Scenario: 不依赖色相判断状态

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart:74：`任务摘要只显示视觉状态，不显示可见状态标签`，状态由图标/语义而非颜色承担
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:218-245：所有状态含待关闭都显示完整名称，底色只是低饱和合成色
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:347-356：`TaskColor.accessibleLabel` 与状态文字一致，无障碍名称不依赖颜色
- Assertion scope: 状态可由文字或图标辨认；未逐一断言四种状态图标的形状差异与选中/失败态的等价位/形状提示。

### Requirement: 视觉资源随产物分发并保持统一维护

#### Scenario: 离线加载两端

- Test/check:
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:502-516：图标全部由代码绘制（`PaperIcon`/`PaperGlyph`），无外部素材请求，尺寸统一
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:8-33：两主题所有 Material 文字槽位都使用内嵌 `AppTheme.fontFamily`（NotoSansSC）
  - [X] pandora_actions/test/field/navigation/field_page_scope_test.dart:234-248：`FieldApp 使用共用浅深主题与内嵌中文字体`，员工端入口字体来自内嵌
  - [X] pandora_actions/test/core/runtime/web_release_tool_test.dart:199、458：`index.html 的资源属性指向外部地址时判失败`、`缺少内嵌中文字体、占位符未替换、base href 不符都判失败`
- Assertion scope: 两端的字体与图标不依赖运行时外部域名；未在真实离线环境验证插画资源（当前图标为代码绘制）。

#### Scenario: 调整共用视觉角色

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:347-356：`TaskColor 与 AppColors 共用同一算法（不出现第二套）`
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:154-162：`两主题的角色取值随主题切换而不是另生成第三套`
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:66-91：深浅主题角色一一对应、不混用
  - [ ] 覆盖缺口：无静态检查禁止页面自写色值/字级常量（现有用例只证明共享定义存在且被主题层引用），也未验证“改一处页面全量跟随”。
- Assertion scope: 断言 `TaskColor` 与 `AppColors` 共用同一算法（不存在第二套）、两主题角色取值随主题切换而非另生成第三套、深浅角色一一对应不混用；未验证改一处后页面全量跟随。

### Requirement: SVG-2 员工端浅色色板

#### Scenario: 无标签与已有标签

- Test/check:
  - [X] pandora_actions/test/field/home/home_svg2_test.dart:10：`App 配色保留首标签原色，无标签灰色，管理端不变`
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart:227：`真实标签优先且无标签首页#E6EAE6全局#E5E8E5`
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:309-318：无标签为中性色，标签背景统一 `0.60` 不透明度
- Assertion scope: 员工端浅色保留首标签准确原色、无有效标签走中性色；未断言 `#C8E9BC`/`#FFDAA1` 两个具名示例色本身（用函数级 tint 断言代替）。

### Requirement: 首页参考图局部视觉例外

#### Scenario: 首页局部半径字级与渐变

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart:309：`首页局部半径字级与52%渐变`
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart:152、207：`390x844 关键文本字号字重与基线`、`390x844 参考颜色令牌与 NotoSansSC`
  - [X] pandora_actions/test/core/ui/gesture_and_frame_test.dart:290：`未传backgroundGradient保持原pageGradient与paper`
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart:340：`非首页不读取HomePalette且全局档位不变`
- Assertion scope: 23/25 圆角、17/22/23/13/12/11.5 字级、52% 中停渐变只在首页生效，其他页面仍是全局档位；未验证真实截图逐像素一致。

#### Scenario: 真实标签优先与无标签首页例外

- Test/check:
  - [X] pandora_actions/test/field/home/home_svg2_test.dart:10：首标签原色、无标签灰色、管理端不变
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart:227：首页优先首标签原色，无标签时仅首页 `#E6EAE6`，全局 `tagTint(null)` 仍 `#E5E8E5`
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart:252：`目标预览仅描边无填充`
  - [ ] 覆盖缺口：极端标签底色下“仅调整标题与状态图标前景以保 4.5:1、不改填色”的首页专项断言未在已核对用例中出现（现有极端 HEX 断言只覆盖 `tagTint`/`ink` 全局函数）。
- Assertion scope: 断言首页优先首标签原色、无标签时仅首页取 `#E6EAE6` 而全局 `tagTint(null)` 仍为 `#E5E8E5`、管理端不受影响，且目标预览仅描边无填充；未断言极端标签底色下首页“只调前景不改填色”的专项保对比。

#### Scenario: 有界对比例外与完整语义

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart:287：`首页#737C7B/#89908F有界对比例外与完整语义`，断言颜色保持参考值、合成底对比约 4.28/3.25（与批准 4.25/3.23 的 ±0.1 内）、文字内容完整且不泛化豁免
  - [X] pandora_actions/test/core/theme/app_theme_test.dart:378-398：首页之外的墨色/次要文字仍 ≥4.5
- Assertion scope: 例外被限定在首页两个辅助色且有实测记录；未断言深色主题下同位置文字（用例只针对浅色首页合成底）。

### Requirement: 操作图标按钮带一行可见小字

#### Scenario: 页眉返回带短标签

- Test/check:
  - [X] pandora_actions/lib/core/ui/page_header.dart:181-196（源码人工复核，非自动化断言）：返回动作传入 `label: showActionLabels ? backLabel : null`，由 PaperIconButton 渲染底部小字
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::$page${system ? "系统" : "页眉"}返回保留进入前的页面
  - [ ] 覆盖缺口：没有用例断言返回图形底部实际渲染「返回」文字与页眉高度、命中范围不变。
- Assertion scope: 返回动作带短标签为源码人工复核；返回行为本身有导航回归护栏，标签渲染与几何无自动化断言。

#### Scenario: 页眉页面动作带短标签

- Test/check:
  - [X] pandora_actions/lib/core/ui/page_header.dart:230-240（源码人工复核，非自动化断言）：页眉动作按 `_labelFor(action)` 传入标签，未提供时退回语义说明的前两到四字
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::首页48紧凑铃铛在最大字号下容纳图标与小字且不溢出
  - [ ] 覆盖缺口：没有逐动作断言页眉小字文本与「不把整句说明塞进按钮」的用例。
- Assertion scope: 首页铃铛证明 48 命中范围下图标+小字可容纳且不溢出；其余页眉动作的标签文本与几何无逐项断言。

#### Scenario: 行内工具图标同样带字

- Test/check:
  - [X] pandora_actions/lib/core/ui/paper_icon_button.dart:95-125（源码人工复核，非自动化断言）：命中范围 ≥28 时渲染底部小字，行内与页眉共用同一组件
  - [ ] 覆盖缺口：输入框清空、行内移除、密码显隐、评论刷新、日期翻页等行内上下文没有「图形底部显示对应短词、行高按需增高、不裁标签不遮输入」的用例。
- Assertion scope: 行内工具图标带字为组件级实现的人工复核；各行内上下文的呈现无自动化断言。

#### Scenario: 紧凑触点使用紧凑字级

- Test/check:
  - [X] pandora_actions/lib/core/ui/paper_icon_button.dart:88-102（源码人工复核，非自动化断言）：命中范围 ≥28 才显示小字，`compact`（<48）时图形按 0.55 命中高收紧并使用 `iconLabelCompactSize`
  - [ ] 覆盖缺口：没有 28-47 命中范围下「图形与小字同步收紧、仍单行、命中不小于 28」的组件级用例。
- Assertion scope: 紧凑字级与收紧逻辑为源码人工复核；运行时几何无自动化断言。

#### Scenario: 系统字号放大

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::首页48紧凑铃铛在最大字号下容纳图标与小字且不溢出
  - [X] pandora_actions/lib/core/ui/paper_icon_button.dart:99-116（源码人工复核，非自动化断言）：标准触点 1.5 倍、紧凑触点按 `iconLabelCompactMaxScale` 钳制，`maxLines: 1` 与省略号收束
  - [ ] 覆盖缺口：除首页铃铛外，没有其他页眉/行内动作在放大字号下的省略号收束与相邻动作不遮挡断言。
- Assertion scope: 首页铃铛在 1.5 倍字号下 48×48 不溢出；钳制上限与省略号收束为源码人工复核；其余触点的放大行为无自动化断言。

### Requirement: 标签着色面的前景对比统一适配

#### Scenario: 深浅标签跨页面可读
- Test/check:
  - [X] pandora_actions/test/field/home/tag_event_readability_test.dart::任务卡普通态按首标签最终底色取可读标题、日期和图标
  - [X] pandora_actions/test/field/home/tag_event_readability_test.dart::首页compact预览条遇到深色标签仍保留tag底色并取可读前景
  - [X] pandora_actions/test/field/task_detail/task_detail_tag_contrast_test.dart::任务详情标题卡按首标签最终底色取可读标题与创建者 浅/深
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_tag_contrast_test.dart::候选任务复选框在深色标签底上仍可辨未选框与已选勾
  - [X] rg -n 'AppColors.readableInk' pandora_actions/lib/field/features/calendar/calendar_month_view.dart pandora_actions/lib/field/features/calendar/calendar_week_view.dart pandora_actions/lib/field/features/calendar/calendar_day_view.dart pandora_actions/lib/field/features/person_calendar/field_person_calendar_page.dart
- Assertion scope: 验证公共前景保留/回退规则，深浅标签及无标签在各着色面上文字与底色对比；标题、日期和必要图标取公共计算结果。
- Coverage note: 日历各着色面的接入由源码检查确认，共用算法与实际标题/辅助信息的对比由定向widget测试断言；并非逐一渲染全部日历记录。

#### Scenario: 嵌套标签与状态胶囊
- Test/check:
  - [X] pandora_actions/test/field/home/tag_event_readability_test.dart::任务看板展开条目标签胶囊按父级标签底色实际alphaBlend取字色
  - [X] pandora_actions/test/field/annotations/tag_labels_test.dart::父级标签底色上按实际12%合成胶囊色取可读文字，圆点保留原色
- Assertion scope: 展开卡片和半透明标签合成底色、独立状态胶囊的前景分别计算且可读。
