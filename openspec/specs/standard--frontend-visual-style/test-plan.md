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
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::管理端跨页同类组件保持统一基线
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::同一操作跨页面出现
- Assertion scope: 在同一端和同一风格下，不同页面呈现同类按钮、输入框、标签或提示，核对其颜色角色、字重、轮廓、圆角和状态表现一致，不由页面各自选择一套外观，比较同一端同风格下两个页面的实际组件样式及焦点状态。

#### Scenario: 管理端呈现业务表格

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::员工风格配置不改变管理端主题和布局
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::管理端跨页同类组件保持统一基线
- Assertion scope: 员工端启用 cheerful 后在桌面管理端展示人员列表或组织关系，核对管理端保持自身主题、桌面布局与操作密度，不出现员工端插画或导航。

### Requirement: 浅色与深色主题使用同一组语义角色

#### Scenario: 系统切换深色

- Test/check:
  - [X] pandora_actions/test/core/ui/gesture_and_frame_test.dart::主题切换只更新视觉，不重置页面状态与滚动位置
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::系统切换深色
- Assertion scope: 无显式明暗偏好时，在未保存编辑和滚动后切换系统深色，核对页面采用暖炭底色、暖浅文字与深色粉彩角色，当前页面和编辑状态保留，不混入浅色背景块。

#### Scenario: 两主题显示同一任务

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::两主题显示同一任务
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::两主题显示同一任务
- Assertion scope: 同一任务分别在浅色和深色主题显示，核对状态名称、映射角色与业务含义相同，采用各自主题的色值且文字均可读。

### Requirement: 以温暖中性色和柔和粉彩建立色彩层级

#### Scenario: 页面整体观感

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::页面整体观感
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::员工端不受影响
- Assertion scope: 将员工端首页、列表与表单以及管理端目标、导入与登录并排检查，核对员工端浅色各自风格底色、管理端浅色白色工作面与工作区浅灰侧栏、两端深色原色板和文字清晰度，辅助色只区分信息，不压过正文。

#### Scenario: 颜色不被推断成业务规则

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::颜色不被推断成业务规则
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::颜色不被推断成业务规则
- Assertion scope: 将参考图中的浅绿或珊瑚粉用于项目页面，核对不据此新增“已完成”“紧急”等语义；业务状态仍以已有规格和明确文字为准。

### Requirement: 轮廓层级用于建立重点而不围住全部数据

#### Scenario: 重点与普通信息并存

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::重点与普通信息并存
- Assertion scope: 同一页面同时有主要操作、普通列表和辅助分隔线，核对主要操作的轮廓明确，普通数据区更轻，视觉重量能够区分层级。

#### Scenario: 手绘图标位于列表中

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::手绘图标位于列表中
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::手绘图标位于列表中
- Assertion scope: 一行同时包含手绘图标与文本，核对图标保持手绘形态，文本及各行对齐规整，点击区域不随装饰轮廓变化。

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
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::导航图标并排展示
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::导航图标并排展示
- Assertion scope: 检查同一导航栏内的全部图标，核对其轮廓、填色和细节程度属于同一系列，且入口名称来自本项目导航规格。

#### Scenario: 复用参考图风格

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::复用参考图风格
- Assertion scope: 核对应用素材清单与打包资源不包含参考 SVG 及已知裁片。
- Coverage note: 组件测试不能证明绘制来源。人工比对源文件、图标轮廓和配色，排查直接裁切的角色、广告或图标。

### Requirement: 组件状态在轻松外观下仍清晰且一致

#### Scenario: 输入失败

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::输入失败
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::双风格小屏大字键盘下字段错误和提交均可达
- Assertion scope: 表单校验失败，核对有明确错误文字及字段定位，错误不只表现为边框变色，也不被装饰插画覆盖。

#### Scenario: 管理端键盘操作

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::管理端键盘操作
- Assertion scope: 用户用键盘切换焦点至可操作控件，核对焦点位置清晰可见，自定义外观不取消焦点提示。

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
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::文字动作按钮按端使用统一轮廓
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::普通主题与显式详情按钮边界保持
- Assertion scope: 核对管理端两主题各类文字按钮为直角、无阴影、视觉高度 28、命中高度 44，员工端保留独立的办公与卡通外观。
- Coverage note: 员工端样例不能穷举全部交互与颜色角色，需结合员工端风格回归。

#### Scenario: 多个页面并排检查

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::管理端跨页同类组件保持统一基线
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::多个页面并排检查
- Assertion scope: 对比多个页面的卡片、按钮与信息间距，核对同类组件采用相同档位，差异可由组件用途或信息密度解释。

#### Scenario: 任务表格标签使用有界紧凑尺寸

- Test/check:
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::任务表格标签使用有界紧凑尺寸
- Assertion scope: 任务总表的任务名称单元格显示已有标签，核对标签胶囊字号为 `12sp`、行高为 `1.3`、水平内边距为 `6`、垂直内边距为 `1`、标签间距为 `4 / 2`，圆角仍为 `8`；该例外仅限本表标签，共享标签默认值、其他页面（含既有首页、日历局部例外）及非标签组件继续遵循原有档位。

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
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::无标签与已有标签
- Assertion scope: 员工端浅色页面显示任务，核对首标签 #C8E9BC 与 #FFDAA1 分别保持其准确原色，无有效标签显示浅灰，不按状态或序号猜测标签颜色。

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
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::classic代表页与已确认的视觉基线一致
  - [ ] 覆盖缺口：输入框清空、行内移除、评论刷新、日期翻页等行内上下文没有「图形底部显示对应短词、行高按需增高、不裁标签不遮输入」的用例。
- Assertion scope: 登录密码显隐图标按已确认基线不显示常驻小字；一般行内工具图标带字为组件级实现复核，其余行内上下文的呈现保留原覆盖缺口。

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

### Requirement: 员工端风格由程序统一配置

#### Scenario: 配置选择新旧风格

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::缺省classic与cheerful启动使用同一主题源
- Assertion scope: 拟建分别以缺省、classic、cheerful 启动员工端，断言各自实际 `MaterialApp` 主题外观/主题源正确；缺省与 cheerful 使用新外观，classic 使用完整旧外观，三者均可重复启动。
- Coverage note: 现有 `本机主题优先级恢复与无效存储回退` 只验证 controller 存储恢复/回退，不启动 FieldApp，不能作为本场景已确认覆盖。

#### Scenario: 运行时切换保留业务状态

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::两个并排主题按钮切换保留日志草稿与路由
- Assertion scope: 拟建断言切换风格后路由、会话、日志草稿、已加载数据和业务请求次数不变；`GoRouter` 与页面 State 保持同一实例。

#### Scenario: 无效配置明确失败

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::非法PANDORA_FIELD_STYLE启动明确失败
- Assertion scope: 拟建使用未识别 `PANDORA_FIELD_STYLE` 启动员工端，断言启动阶段抛出/显示明确配置错误，不静默回退或进入混合风格页面。
- Coverage note: 现有存储回退测试不覆盖构建配置解析，不能替代本场景。

#### Scenario: 我的页原地切换主题

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::我的页风格按钮原地切换并保留业务状态
- Assertion scope: 拟建断言点击风格按钮后全员工端切换，文案更新；不进入子页面，不触发重复保存；320 宽、大字和深浅色下可操作。

#### Scenario: 本机偏好恢复

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::生产默认根等待恢复并沿用保存的风格
- Assertion scope: 拟建断言启动等待风格与明暗恢复；重新创建应用或换账号登录后沿用已保存风格；管理端不读取风格键。

#### Scenario: 主题保存异常与重复操作

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::保存期间禁止重复切换风格且失败可重试
- Assertion scope: 拟建断言保存期间风格按钮不接受重复切换；写入失败保留当前视觉并显示“仅本次生效”及重试；重试只保存风格，不改认证或业务数据。

### Requirement: 员工端卡通快乐视觉变体

#### Scenario: 核心与次级页面统一呈现

- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_route_inventory_test.dart::全部员工路由和临时界面均有风格验收条目
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::逐页应用新风格且不覆盖标签与权限灰色
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route login light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route login dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route login narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route home light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route home dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route home narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route calendar light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route calendar dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route calendar narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journal light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journal dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journal narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route ai light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route ai dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route ai narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profile light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profile dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profile narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route notifications light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route notifications dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route notifications narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route notificationDetail light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route notificationDetail dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route notificationDetail narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskOverview light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskOverview dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskOverview narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskCreate light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskCreate dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskCreate narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskDetail light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskDetail dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskDetail narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalHistory light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalHistory dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalHistory narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalSubordinates light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalSubordinates dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalSubordinates narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalHistoryDetail light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalHistoryDetail dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route journalHistoryDetail narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profileEdit light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profileEdit dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profileEdit narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profilePassword light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profilePassword dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route profilePassword narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route calendarPersonalTopTasks light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route calendarPersonalTopTasks dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route calendarPersonalTopTasks narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route legacyJournalPersonalTopTasks light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route legacyJournalPersonalTopTasks dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route legacyJournalPersonalTopTasks narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route personCalendar light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route personCalendar dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route personCalendar narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskOverviewPendingReview light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskOverviewPendingReview dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::actual route taskOverviewPendingReview narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-editor light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-editor dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-editor narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-read light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-read dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-read narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-picker light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-picker dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary journal-picker narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary home-goals light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary home-goals dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary home-goals narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary home-tasks light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary home-tasks dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary home-tasks narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary tags light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary tags dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary tags narrow
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary task-create light
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary task-create dark
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::secondary task-create narrow
- Assertion scope: 清单覆盖当前20个路由常量、全部 field *_page.dart 和列出的共享/非路由入口；实际员工端20入口按浅深/窄屏渲染，七类次级界面另有渲染；主主题存在 CheerfulSkin 且首标签原色和注入的人员端口保持。
- Coverage note: 源文件清单不证明全部业务状态均已覆盖；临时日期/确认/标签弹窗、日历周日切换及每个自绘组件的逐色断言仍未全覆盖。

#### Scenario: 参考手账配色与图案

- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_reference_style_test.dart::手账色板与卡通按钮粉蓝选中统一且旧风格隔离
  - [X] pandora_actions/test/field/style/cheerful_reference_style_test.dart::本地猫咪图案适配尺寸且不参与命中和读屏
  - [X] pandora_actions/test/field/style/cheerful_reference_style_test.dart::手账风代表页浅深窄屏实际截图
  - [X] pandora_actions/test/core/theme/field_visual_style_test.dart::新风格最终合成色文字与操作对比达标
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::classic代表页与已确认的视觉基线一致
- Assertion scope: 断言纸白/粉彩实际主题值、实际FilledButton卡通底色为奶黄、NavigationBar/Switch粉蓝角色一致、classic/admin主题不含新Skin且标签原色保持；猫咪/笔记本图案在大小尺寸与深色绘制无异常且IgnorePointer/ExcludeSemantics生效；从真实Flutter页面生成登录/首页/日志/通知/我的浅深及窄屏截图并检查无渲染异常。既有对比测试验证必要文字、按钮前后景及焦点颜色，classic五类代表页基线保持。
- Coverage note: 三项新测试已建立映射；图案审美及各控件最终像素须人工审阅，未逐页逐状态或真机验收。主题值与无异常断言不代表所有最终绘制像素均满足对比度；对比测试包含新导航强调色对。

#### Scenario: 系统深色与文字放大

- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::深色窄屏大字长内容可读且状态不变
  - [X] pandora_actions/test/core/theme/field_visual_style_test.dart::新风格最终合成色文字与操作对比达标
- Assertion scope: 20入口按深色/320宽1.5倍字渲染，任务详情含长标题和长正文，渲染无框架异常、任务状态未改；另对主题最终颜色组合检查正文/辅助字>=4.5、主动作/焦点>=3。
- Coverage note: 除登录字段的可达性专项外，未逐页滚动/聚焦证明所有必要操作均可达；对比测试覆盖列出的语义底色组合，未遍历全部任意标签原色与全部像素合成。

### Requirement: 卡通装饰克制且资源本地化

#### Scenario: 有限空间与不同业务状态

- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_decoration_test.dart::装饰在窄屏大字和不同状态下让位且不参与语义命中
- Assertion scope: 首页保留真实姓名和头像首字、常规有一处简化问候图案与一处显式calendar图案，逐个检查 IgnorePointer/ExcludeSemantics 生效，320宽大字时装饰隐藏；正常空、加载、失败、权限状态组件渲染无异常，错误保留恢复文案，加载/失败/权限不显示卡通图案。
- Coverage note: 未逐一测量所有长姓名、错误文案和禁用原因的屏幕几何；共享状态组件用例不代表各业务页面的组合状态已验收。

#### Scenario: 离线与减少动画

- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_decoration_test.dart::离线样式资源完整且减少动画无持续帧
- Assertion scope: 从本地资产加载中文与 MaterialIcons 字体，卡通图案 painter、导航图标和功能图标组件存在且有尺寸；样式渲染和按钮点击不创建网络客户端；正常/减少动画模式反馈结束后无待调度帧。
- Coverage note: 该组件测试未逐字形/逐图标比较像素，不代替浏览器禁外域及真机离线渲染验收；最终无持续帧不证明减少动画模式在反馈期间立即停用了有限时长动效，后者尚缺专项断言。

### Requirement: 风格变化保持现有业务合同

#### Scenario: 首页与任务保持真实业务

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_business_contract_test.dart::双风格首页任务保留真实栏目标签顺序状态与权限
- Assertion scope: 双风格首页有真实问候/公司两区/每日事项，无概念图今日安排及今日日志；请求保持 mine 和全状态，首标签顺序/HEX与待审核展示保持；详情创建者可编辑、其他人不可编辑/删除；目录不可查业务者保持灰底、不能进入业务且无无权限提示，可查看者仍可进入。
- Coverage note: 标签顺序/HEX读取断言取自测试端口，未把同一标签任务在全部视图的最终像素逐一比较；人员权限与任务动作是端口已投影事实的 UI 回归，不是后端权限矩阵集成验收。

#### Scenario: 通知读处理状态与左滑操作

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_business_contract_test.dart::双风格通知保留后端读状态处理灰显与滑动动作
- Assertion scope: 双风格按后端快照验证未读、已读、他人处理本人未读的红点和处理灰显、相对时间及筛选；风格切换不新增读写；cheerful 下左滑后同底按钮与中间竖线存在，设未读后出现红点，删除后该用户列表移除且请求计数正确。
- Coverage note: 未模拟真实审批动作和数据库持久化，仅消费处理后快照；通知与动作区左侧分隔线未单独像素断言；classic 下的左滑、同底、分隔和两项写动作未由此 locator 专项断言。

### Requirement: 员工端页面装饰覆盖适宜留白

#### Scenario: 多页面适宜位置有图案
- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_page_art_test.dart::共享页眉图案不占用业务触点且按空间隐藏
  - [X] pandora_actions/test/field/style/cheerful_page_art_test.dart::多页面图案与例外清单浅深窄屏实际截图
- Assertion scope: 在未关闭装饰的共享PageHeader普通宽度有装饰、返回及动作可点击，复杂contextWidget/长上下文动作/窄屏/大字隐藏；20个真实路由按浅深窄屏渲染无异常并生成截图，10个代表路由在普通宽度断言存在任意CheerfulArt，窄屏下页眉/身份卡/月标题三个新增key均不存在；临时弹窗、周日拥挤日历、原生页面及未接入占位页为明确例外。
- Coverage note: 两项测试已建立断言映射；具体图案位置、按功能差异与首页登录原图案身份需人工截图核对，不由任意CheerfulArt存在断言证明；截图人工审阅不能替代全部状态/真机操作；不逐像素证明所有图案不重叠，不覆盖最新origin/dev未整合业务。

#### Scenario: 拥挤布局让位且旧风格隔离
- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_page_art_test.dart::共享页眉图案不占用业务触点且按空间隐藏
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::classic代表页与已确认的视觉基线一致
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::员工风格配置不改变管理端主题和布局
- Assertion scope: 新测试验证页眉宽度/字号/上下文排除规则、classic无装饰且高度相同、常规返回/保存48触点与图案不相交并可点击及窄屏保存可点击；既有classic代表页golden及AdminApp隔离断言继续使用。
- Coverage note: 大字/复杂上下文隐藏分支未逐个点击操作，超过两个动作的排除分支未单独断言；全路由各式弹窗和所有系统字号未逐项验收；管理端通过主题隔离保护，非全页面截图覆盖。

### Requirement: 页面图案差异化并进入内容区

#### Scenario: 功能图案各异且内容区域有装饰
- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_stationery_test.dart::不同功能图案与内容区手账槽位
  - [X] pandora_actions/test/field/style/cheerful_stationery_test.dart::内容装饰适配与业务触点不相交
  - [X] pandora_actions/test/field/style/cheerful_stationery_test.dart::多图案代表页浅深窄屏实际截图
- Assertion scope: 七种motif在浅深本地绘制无异常且浅色RGBA七组不同，scope读取与注入一致；CheerfulIllustratedRow常规槽位图案与TextField矩形不相交、常规及窄屏输入回调生效，窄屏/大字/classic隐藏并保留输入；PaperCard默认padding/无显式颜色有trim，显式业务色/零padding/classic不加且业务色保持；九个真实代表路由（含首页、六类主页面及任务/通知详情）按浅深/窄屏生成截图，检查存在匹配motif的Scope；通知列表/详情及AI内容行有实例且普通宽度有content-art key、窄屏无该key，三页均无页眉art key；任务列表按新场景验证页眉与全宽搜索，日志普通宽度有纸页组件。
- Coverage note: 三项现有断言已核对；第三项任务页仅检查motif作用域，页眉/全宽另由light_gallery定位验证。图案差异审美、胶带/荧光笔与日志纸页最终像素需人工审阅，不以存在性断言证明每页都完整可读。未逐一检验所有正文/弹窗/真机；远端未整合和人员视图fixture缺口保留。

#### Scenario: 小空间隐藏并保留交互和旧风格
- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_stationery_test.dart::内容装饰适配与业务触点不相交
  - [X] pandora_actions/test/field/style/field_style_state_test.dart::双向切换保留日志草稿日期会话路由与请求计数
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::classic代表页与已确认的视觉基线一致
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::员工风格配置不改变管理端主题和布局
- Assertion scope: 新增组件检查覆盖装饰隐藏和常规/窄屏搜索点击输入，大字与classic只断言隐藏及保留输入；既有状态测试验证双向切换草稿/会话/路由/请求计数，classic截图和管理端隔离继续复用。
- Coverage note: 不代表每个实际图案都逐像素正确，也未逐个断言所有路由图片位置、每张胶带/标记；不代表所有页面操作均逐个点击；正文可读性和所有实际合成像素未完全自动断言。保持原测试范围与缺口，不将静态验证当真机联调。

### Requirement: 任务搜索完整宽度与浅色总图册

#### Scenario: 任务图案归位且搜索全宽
- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_light_gallery_test.dart::任务图案归页眉且搜索保留原宽度
- Assertion scope: 用实际任务页比较cheerful与classic搜索矩形宽度，检查图案在返回同排靠右、搜索旁无content-art；原输入controller与筛选继续由既有业务用例验证。
- Coverage note: 该定位已建立断言映射；不以矩形对比代替所有输入/筛选业务状态或全部屏幕尺寸验收。

#### Scenario: 余白装饰与浅色完整展示
- Test/check:
  - [X] pandora_actions/test/field/style/cheerful_light_gallery_test.dart::小装饰无命中且旧版和窄屏隔离
  - [X] pandora_actions/test/field/style/cheerful_light_gallery_test.dart::总图册浅色主次页面与正常人员样例
  - [X] Mechanical check: `python outputs/style-review/verify_light_gallery.py --manifest outputs/style-review/light-gallery-manifest.json --pdf output/pdf/员工端卡通主题_浅色完整图册_20261113.pdf`
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::classic代表页与已确认的视觉基线一致
- Assertion scope: 检查新分隔装饰包装IgnorePointer/ExcludeSemantics及常规高度12、classic和320/1.5倍字高度0，默认PaperCard正文距离左上边>=16，常规业务按钮可点击；20主路由与7次级和共享选择器逐个截图无异常，人员使用77目标、两个正常端口均有调用且失败标题消失；AI/我的/任务详情/任务创建及适用日志编辑补图下半页，通知通过左滑、公司与员工视图通过月周日入口生成补图，记录manifest与无法进入时的gaps。PDF机械检查以manifest为清单：至少包含20主路由+7次级+共享人员选择器，条目id唯一、variant均为light、源图存在且为780×1688；重开PDF检查页数、每条页名可提取、每图页嵌入图片数量与分配条目一致；所有页可渲染，目录文字含全部条目名称。任一不符则脚本非零退出；最终排版另人工看渲染图。不作为运行测试结果写回此侧车。
- Coverage note: 两项新组件/截图定位与PDF机械检查脚本断言均已核对；勾选仅表示映射，不表示全部业务场景验收。小图的美感与最终像素仍需人工看图，未逐张证明每个图案均不重叠。额外入口以实际可达为准，无法进入则记录缺口，不能把首屏当作长页全部内容；不代表所有组合状态/真机/最新dev已整合。

### Requirement: 手绘主题鲜明且同页装饰有层次

#### Scenario: 同页插画与装饰配色避免机械重复
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_distinctive_style_test.dart::同页预设稳定且AI板块图区分
- Assertion scope: 计划枚举分区预设并检查AI五区主illustrationId不同、相邻accent不同，页面主插画ID不重复/大色块与小花星星数量预算；刷新、排序/滚动构建与重建同slot视觉预设不变。内容空态与页眉计入同页清单，业务图标/语义颜色从装饰预算排除。
- Coverage note: 尚未创建；预设ID不同不证明画面造型实质不同，镜像/换色变体是否同款及最终美感仍需看完整长页人工审阅，不能仅按首屏计算预算。

#### Scenario: 工作区边缘装饰保留数据几何
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_distinctive_style_test.dart::工作区边饰与表格数据命中隔离
  - [X] pandora_actions/test/field/style/cheerful_light_gallery_test.dart::任务图案归页眉且搜索保留原宽度
- Assertion scope: 新测试计划对表格/日历边饰检查IgnorePointer/ExcludeSemantics、数据矩形不相交、点击/横向滚动仍达到原目标；余白不足省图，不把装饰写成业务行；原定位仅验证当前任务搜索宽度与图案位置，不能证明未来新边饰通过。
- Coverage note: 新定位未创建；不是每种表格/日期格/拖动路径的穷举，不逐像素覆盖所有边缘；任务标签与权限色还需沿用业务回归而不能按美术换色。

#### Scenario: 纸纹背景静态离线且内容可读
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_distinctive_style_test.dart::手绘背景静态离线且合成对比达标
- Assertion scope: 计划检查本地固定seed/纹理alpha与间距参数、重建绘制稳定、样式无网络客户端及持续帧；正文/数据/输入表面不透明；以实际背景合成与代表像素组合检查必要文字4.5和操作/焦点3，不以旧主题常量检查替代。
- Coverage note: 未创建；参数和代表像素不代表全部字体抗锯齿/设备GPU/任意业务标签颜色与屏幕像素都达标，真实可读性还需浅深与长内容截图审阅。

#### Scenario: 微圆角框不改变档位和触点
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_distinctive_style_test.dart::微圆角容器保留几何触点和旧版
  - [X] pandora_actions/test/field/style/cheerful_style_render_test.dart::classic代表页与已确认的视觉基线一致
- Assertion scope: 计划对cheerful卡片20/字段与工作框12/状态签8及原胶囊形、外表格圆角与数据区/触点进行检查；保持搜索宽、48dp页眉动作、不裁剪首尾文字和滚动。已有classic基线定位只证明其既有断言，不代表未来改造后执行结果。
- Coverage note: 新定位未创建；不证明每种表格样式/所有字体尺度和子控件都已验收，classic既有截图只覆盖代表页。

#### Scenario: 卡通功能图标保持识别与语义
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_distinctive_style_test.dart::卡通图标保留语义动作尺寸与状态
- Assertion scope: 计划枚举全部PaperGlyph及已盘点Material映射，检查cheerful对应画法/24或28视觉档位和48页眉触点，tooltip/semanticLabel/回调仍一致，选中/禁用/危险取原状态色，未知图标回退不误映射，classic/admin用原形且不触发新业务动作。
- Coverage note: 尚未创建Material调用清单及测试；类型/语义断言不证明图案对人一眼可辨，锁/警告等识别、全部功能页中的实际图标尺寸与对比仍须人工看图；纯装饰与业务图标不能共用排除语义规则。

#### Scenario: 风格变更不改变业务与交付阶段
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_distinctive_style_test.dart::鲜明主题代表页实际渲染
  - [X] pandora_actions/test/field/style/field_style_state_test.dart::双向切换保留日志草稿日期会话路由与请求计数
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::员工风格配置不改变管理端主题和布局
- Assertion scope: 未来代表页计划涵盖AI五区、任务表格、日志、通知、我的、日历/人员与登录，内部浅深/320大字渲染无异常，并生成浅色审阅图；复用既有状态与admin隔离定位的真实断言。当前实现已获授权，但用户要求不运行这些检查；用户截图审核尚待完成。
- Coverage note: 所有新locator均未创建；前版374项回归与37张截图为历史证据，未证明新要求通过。远端未整合/真机/全部组合状态缺口保留。未来PDF继续用原light-gallery流程，但它的机械图数/目录检查不证明新插画、背景、图标的审美或像素正确。

### Requirement: 纸片卡通强化保持返回与内容清晰

#### Scenario: 个人十大返回位于左侧
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_paper_cards_test.dart::十大任务唯一左返回保留原动作
- Assertion scope: 未来检查普通/选择模式leading图标在页眉左侧、48dp命中、仅一个返回、语义与原动作一致，旧独立日志面回退、系统返回/取消及未保存草稿保留。
- Coverage note: 未来locator未创建，用户要求本次不运行测试；静态分析不证明路由或交互通过。

#### Scenario: 工作卡片有层次而数据区保持清楚
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_paper_cards_test.dart::纸片卡片差异与业务颜色隔离
- Assertion scope: 未来检查不透明中性纸面/显式预设边饰不同、80×60槽位小空间降级、全页主图预算、整页正常空态一图与局部/错误无新增插图；输入/表格/日期/通知、真实标签色/灰色隔离，合成对比及classic/admin保持。
- Coverage note: 未创建未执行；不覆盖所有页面业务组合与审美，人眼识别和实际遮挡仍需完整长页截图。

#### Scenario: 背景纸纹在实际留白可辨
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_paper_cards_test.dart::实际背景留白纸纹可见且内容面不透纹
- Assertion scope: 未来检查纹理真实渲染像素与无纹基线不同、8至12dp线段/间距/alpha限制、本地稳定、输入数据面不透明及浅深classic/admin隔离。
- Coverage note: 未创建未执行；纤维参数与独立卡通场景分层检查，场景范围另见后续映射；静态参数不替代最终像素，缩放后主观清晰度和真机效果须后续审阅；本次不运行截图脚本或测试。

### Requirement: 中性工作区与卡通背景边框

#### Scenario: 普通工作面不染色
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_scene_style_test.dart::工作面中性不透明且真实业务颜色保持
- Assertion scope: 未来检查不同preset的PaperCard与输入框都使用surface、显式业务widget.color/真实标签及错误/选择/禁用/灰色不被覆盖；卡片不透明，场景不透入正文数据。
- Coverage note: 未创建未执行；用户本次不要求运行测试；静态分析不证明全状态颜色或像素对比。

#### Scenario: 单幅场景在页面留白展示
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_scene_style_test.dart::单幅功能背景可见且无命中语义及外部资源
- Assertion scope: 未来核对frame/登录各只有一scene实例、固定语义映射、实际留白像素与无scene基线不同，主体不重复、无命中/语义和持续帧/网络；窄屏大字降级、classic/admin隔离、状态/草稿/请求保持。纤维alpha约束与独立场景不同，实际合成文字4.5/动作3。
- Coverage note: 未创建未执行；本次不运行截图脚本，后续完整长页审阅才可判断被遮挡/审美/全部对比，不能将先前37图当新效果。

#### Scenario: 双线圆角边框保持几何和状态
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_scene_style_test.dart::手绘边框仅改画法保留尺寸触点和状态
- Assertion scope: 未来对卡片/表格工作框检查20/12dp布局基线与固定绘制；主造型和内缩限度由后续花样映射检查，不强制普通双线圆角、布局/48dp触点/列宽未变、hairline=false无强制框及重点/错误/焦点/选中语义、classic/admin保持；字段保留Material浮动标签gap。
- Coverage note: 未创建未执行；实际触点、文字裁切、框线像素仍需未来测试和截图，边框参数不能替代验收。

### Requirement: 造型卡通边框保持中性与交互

#### Scenario: 语义分区固定使用不同造型
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_fancy_frame_test.dart::五种造型和语义预设稳定且不叠重复边饰
- Assertion scope: 未来检查五种真实轮廓路径差异、AI五区映射不同、刷新和重排不换样式，装饰仅一个主造型、未恢复整面彩底，旧场景/插图合同保持。
- Coverage note: 未创建未执行；enum名称不同不能证明形状差异/审美，需未来真实浅色长页截图。

#### Scenario: 花样只使用原边缘留白
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_fancy_frame_test.dart::造型轮廓不侵入内容且命中几何保持
- Assertion scope: 未来检查侧边3.5/折角18限度、原border占位和内容矩形不透明、无子clip及命中变化，显式业务颜色/重点/hairline=false保持；padding不足、小尺寸/窄屏大字回退，classic/admin隔离及全页状态保留。
- Coverage note: 未创建未执行；路径边界断言不代表全部字体/动态表格/实际点击均验收，不运行截图脚本也不能判断真实遮挡。

#### Scenario: 字段与数据面保留功能线条
- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_fancy_frame_test.dart::花边字段保留标签开口状态与表格数据格
- Assertion scope: 未来检查输入顶部gap、侧/底<=2、复制/插值仍保留错误/聚焦/禁用颜色与宽度、原字段几何和编辑状态；工作外框不修改单元格和日期/任务条触点、按钮标签胶囊保持。
- Coverage note: 未创建未执行；最终标签/对比/滚动拖动须后续测试与截图。本轮仅静态检查，不将既有截图或测试记为新效果通过。

### Requirement: 共享紧凑卡通动作按钮

#### Scenario: 卡通主题自动覆盖全部文字动作按钮

- Test/check:
  - [X] pandora_actions/test/core/ui/cheerful_button_coverage_test.dart::卡通主题自动覆盖共享及全部原生文字按钮并保留图标按钮
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::卡通主题自动覆盖全部文字动作按钮
- Assertion scope: 在卡通主题浅深色下查看共享按钮、各类原生文字按钮、日志局部动作及带图标和文字的按钮，核对无须显式启用即采用统一卡通主次外观与紧凑尺寸，文字清晰且可点击；纯图标按钮外观不变。

#### Scenario: 弹窗按钮继承主题且保持交互

- Test/check:
  - [X] pandora_actions/test/core/ui/cheerful_button_coverage_test.dart::弹窗原生按钮保留按压焦点禁用及既有危险底色
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::弹窗按钮继承主题且保持交互
- Assertion scope: 在卡通主题中打开含确认、取消及禁用动作的弹窗，并按压、取消按压或使用键盘激活动作，核对弹窗文字按钮采用同一外观，按下位移、焦点和禁用正确，取消按压不执行动作，危险或状态底色保留。

#### Scenario: 普通主题与显式详情按钮边界保持

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::普通主题与显式详情按钮边界保持
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::普通主题与显式详情按钮边界保持
- Assertion scope: 核对管理端两主题各类文字按钮为直角、无阴影、视觉高度 28、命中高度 44，员工端保留独立的办公与卡通外观。
- Coverage note: 员工端样例不能穷举全部交互与颜色角色，需结合员工端风格回归。

#### Scenario: 两种员工主题共用紧凑外观

- Test/check:
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::两种员工主题共用紧凑外观
  - [X] pandora_actions/test/core/ui/paper_button_cartoon_test.dart::compact cartoon buttons share both employee themes
- Assertion scope: 分别在办公、卡通及其浅深色主题查看编辑与申请验收按钮，核对按钮均采用相同卡通轮廓和主次角色，常规尺寸紧凑，文字可读；按钮内部反馈不遮挡详情。

#### Scenario: 按下焦点与提交状态保持真实交互

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::按下焦点与提交状态保持真实交互
  - [X] pandora_actions/test/core/ui/paper_button_cartoon_test.dart::cartoon button preserves press focus and async exclusion
- Assertion scope: 用户按下、取消按压、键盘激活或在异步提交期间重复点击动作，核对按下与释放有即时反馈、焦点可见，原动作只执行一次；提交结束或失败后正确恢复，禁用动作不执行。

#### Scenario: 窄屏大字下按钮可操作

- Test/check:
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::窄屏大字下按钮可操作
  - [X] pandora_actions/test/core/ui/paper_button_cartoon_test.dart::long cartoon actions fit narrow large text
- Assertion scope: 在320逻辑像素宽度及1.5倍文字下查看长动作名称，核对按钮能够换行排列或增高，不横向溢出、不裁掉操作文字，保留至少48的点击区域。

### Requirement: 两端明暗偏好可显式覆盖系统并独立保存

#### Scenario: 无显式偏好跟随系统

- Test/check:
  - [x] pandora_actions/test/core/theme/visual_brightness_test.dart::无偏好跟随系统
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::系统明暗变化保留员工端路由与草稿
- Assertion scope: 拟建断言默认值为 system，`themeMode` 为 ThemeMode.system；系统浅深变化只影响解析结果，不写存储键；员工端页面随系统切换且当前路由、会话与未保存草稿保持。
- Coverage note: Web 管理端半边由 C 的 `admin_app_font_theme_test.dart`/`admin_shell_theme_test.dart` 计划测试承担；A 不实现 Web。

#### Scenario: 显式白天与夜间持久保存

- Test/check:
  - [x] pandora_actions/test/core/theme/visual_brightness_test.dart::显式白天夜间持久化
- Assertion scope: 拟建断言选择白天/夜间后分别写入 brightnessKey；重建 controller 调用 restore 恢复最新显式值，不被系统亮度覆盖。

#### Scenario: 风格与明暗互不覆盖

- Test/check:
  - [x] pandora_actions/test/core/theme/visual_brightness_test.dart::风格与明暗使用独立键
- Assertion scope: 拟建断言风格写入只改 visual_style 键，明暗写入只改 brightness 键；先后切换后两个值都保持最新，互不清空。

#### Scenario: 明暗切换保留业务状态

- Test/check:
  - [x] pandora_actions/test/field/style/field_style_preference_test.dart::明暗切换保留日志草稿与路由
- Assertion scope: 拟建断言切换明暗后当前路由、会话、日志草稿、已加载数据、滚动位置不变，不新增认证或业务请求。

#### Scenario: 明暗存储失败可重试

- Test/check:
  - [x] pandora_actions/test/core/theme/visual_brightness_test.dart::明暗读取失败回退系统保存失败可重试
- Assertion scope: 拟建断言读取失败回退 system 并给出存储警告；写入失败保持当前明暗，重试只写 brightnessKey，不触碰风格键或认证。

### Requirement: 客户导入草稿首列图标不显示常驻小字

#### Scenario: 草稿首列图标有语义无小字

- Test/check:
  - [x] `pandora_actions/test/admin/customers/customer_import_test.dart::首列X无小字但语义完整`
- Assertion scope: 草稿首列 X 无底部小字，但 tooltip/读屏名称和命中≥28；页眉/其它操作图标仍显示既定小字。
- Coverage note: 已实现；例外不外溢。

### Requirement: 管理员 Web 工业编辑视觉例外

#### Scenario: 管理端浅色外观

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::管理端浅色外观
- Assertion scope: 管理员 Web 以浅色主题打开登录或业务页面，核对使用白底与墨色的工业编辑层级，选中导航为黑底，主按钮为矩形，普通数据以细线分隔，常规操作控件视觉高度不超过 28，PaperIconButton 视觉 28、命中 44 或 48。正文和说明文字对比度至少 4.5:1，操作图形与焦点至少 3:1，禁用与加载状态明确且不接受重复操作。核对工作区直角外框和独立统计卡圆角、顶线、内部分隔、线性图标和重点标注。分别采样登录及各工作区最终合成颜色、测量普通字号几何及图标命中区，检查灰绿、灰蓝、陶红点缀与深色原色板，按 Tab 检验焦点并尝试重复提交。

#### Scenario: 管理端明暗轮廓一致

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::管理端明暗轮廓一致
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::操作统计独立卡在加载、失败和重试成功时保留圆角
- Assertion scope: 两主题对照工作区卡、输入框、标签与按钮的直角，核对深色底色。管理端真实外壳下检查统计卡加载、失败及重试成功三态外框圆角和边线。
- Coverage note: 通过十画面明暗截图补查导航和业务局部轮廓、汇总卡圆角、图标与深色配色。

#### Scenario: 员工端不受影响

- Test/check:
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::员工端不受影响
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::员工风格配置不改变管理端主题和布局
- Assertion scope: 员工端显示相同类别的导航与按钮，核对继续遵循员工端既有视觉规范，不继承管理端例外，分别比较 classic、cheerful 两种亮度下导航、按钮和色板。
