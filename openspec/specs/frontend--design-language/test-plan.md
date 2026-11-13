# frontend--design-language Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试文件已核对存在且覆盖该场景；`[ ]` 表示尚无确认覆盖。命令均在 `pandora_actions` 目录执行。

## Current Mapping

### Requirement: 弱化视觉边界仍保留页眉区域

#### Scenario: 弱化边界仍保留页眉

- Test/check:
  - [X] `flutter test test/core/ui/header_visual_audit_test.dart`
- Assertion scope: 页眉保留区域与高度，弱化只作用于边界视觉。

### Requirement: 页眉承载页面上下文且不设置刷新入口

#### Scenario: 页面无额外页级动作

- Test/check:
  - [X] `flutter test test/core/ui/gesture_and_frame_test.dart`
- Assertion scope: 页眉只有栏目名与返回，不渲染页级刷新按钮。

#### Scenario: 页面已有明确业务动作

- Test/check:
  - [X] `flutter test test/core/ui/gesture_and_frame_test.dart`
- Assertion scope: 页眉动作只保留业务动作，不叠加刷新。

#### Scenario: 失败重试保留

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 读取失败的页内重试入口保留，与页眉刷新分离。

#### Scenario: 业务上下文与栏目名可区分

- Test/check:
  - [X] `flutter test test/core/ui/gesture_and_frame_test.dart`
- Assertion scope: 栏目名与业务上下文分两行呈现，不合并成一句。

### Requirement: 首页紧凑顶部局部例外

#### Scenario: 首页无完整页眉

- Test/check:
  - [X] `flutter test test/field/home/home_greeting_test.dart`
- Assertion scope: 首页使用问候头部而非完整页眉，保留安全区。

#### Scenario: 首页刷新与安全区仍生效

- Test/check:
  - [X] `flutter test test/field/home/home_greeting_test.dart`
- Assertion scope: 首页仍可下拉刷新，顶部按安全区留白。

### Requirement: 我的概览紧凑顶部局部例外

#### Scenario: 我的概览不占用完整空页眉

- Test/check:
  - [X] `flutter test test/field/profile/profile_avatar_entry_visual_test.dart`
- Assertion scope: 我的页顶部紧凑，不出现空白页眉行。

### Requirement: 页眉图标动作具有可理解的说明与反馈

#### Scenario: 图标操作可被理解与使用

- Test/check:
  - [X] `flutter test test/core/ui/gesture_and_frame_test.dart`
- Assertion scope: 图标动作有语义标签与反馈，不只靠图形表意。

### Requirement: 可重新读取的数据页面统一支持下拉刷新

#### Scenario: 正常数据下拉刷新

- Test/check:
  - [X] `flutter test test/core/ui/pull_to_refresh_test.dart`
- Assertion scope: 达到阈值后触发重新读取，指示器正常结束。

#### Scenario: 空页和短页也能刷新

- Test/check:
  - [X] `flutter test test/core/ui/pull_to_refresh_test.dart`
- Assertion scope: 空内容与短内容仍可下拉触发刷新。

#### Scenario: 首取失败可恢复

- Test/check:
  - [X] `flutter test test/core/ui/pull_to_refresh_test.dart`
- Assertion scope: 首取失败后仍可下拉重试并恢复。

#### Scenario: 未达到触发阈值

- Test/check:
  - [X] `flutter test test/core/ui/pull_to_refresh_test.dart`
- Assertion scope: 未达阈值不发起读取。

### Requirement: 正常空结果不提供重试按钮

#### Scenario: 正常空结果无需重试

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 正常空结果只给说明，不给重试。

#### Scenario: 空态保留业务入口

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 空态保留新建/跳转等业务入口。

#### Scenario: 空结果与读取失败分别处理

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 空与失败是两种状态，失败才出现重试。

### Requirement: 下拉刷新与内容拖动具有明确边界

#### Scenario: 排序拖动与刷新互不触发

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 排序拖动不触发刷新，下拉不改变排序。

#### Scenario: 普通浏览不刷新

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 普通滚动与轻点不触发刷新。

#### Scenario: 内层内容滚动不刷新页面

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 内层可滚动区域消费手势，不冒泡为页面刷新。

#### Scenario: 空白与短内容仍可下拉刷新

- Test/check:
  - [X] `flutter test test/core/ui/pull_to_refresh_test.dart`
- Assertion scope: 内容不足一屏时仍可下拉。

#### Scenario: 日历文字拖动不改变任务

- Test/check:
  - [X] `flutter test test/field/calendar/calendar_text_gesture_test.dart`
- Assertion scope: 任务名横向拖动只移动文字，不移动任务。

#### Scenario: 日历时间网格纵向滚动不翻周

- Test/check:
  - [X] `flutter test test/field/calendar/calendar_period_swipe_test.dart`
- Assertion scope: 时间网格内纵向滚动不触发周切换。

### Requirement: 刷新保留上下文与未保存编辑并如实呈现结果

#### Scenario: 历史日期刷新

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 刷新后仍停在原日期与筛选。

#### Scenario: 日志编辑期间刷新

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 未保存正文与光标不被刷新覆盖。

#### Scenario: AI 页面刷新

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 刷新不弹出额外提示，状态由页面自身呈现。

#### Scenario: 有旧数据时刷新失败

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 保留旧数据并提示失败，不清空。

#### Scenario: 刷新超时后迟到响应

- Test/check:
  - [X] `flutter test test/core/ui/load_coordinator_test.dart`
- Assertion scope: 迟到响应被判为过期，不写回。

### Requirement: 刷新复用加载协调并保持分页结果一致

#### Scenario: 切回与下拉同时发生

- Test/check:
  - [X] `flutter test test/core/ui/load_coordinator_test.dart`
- Assertion scope: 只有最新一轮生效，旧轮作废。

#### Scenario: 分页内容显式刷新

- Test/check:
  - [X] `flutter test test/core/ui/pagination_test.dart`
- Assertion scope: 刷新重建第一页，分页状态一致。

#### Scenario: 切换上下文后旧响应返回

- Test/check:
  - [X] `flutter test test/core/ui/load_coordinator_test.dart`
- Assertion scope: 旧上下文响应被判过期，不写回。

### Requirement: 放不下的单行文本自动滚动并可手动拖动查看

#### Scenario: 任务名超出格子宽度

- Test/check:
  - [X] `flutter test test/core/ui/overflow_text_test.dart`
- Assertion scope: 超宽时自动滚动，未超出不滚。

#### Scenario: 日历长名称不自动滚动

- Test/check:
  - [X] `flutter test test/field/calendar/calendar_text_gesture_test.dart`
- Assertion scope: 日历任务名依赖手动拖动，不自动滚动。

#### Scenario: 任务条上的名字完整可读

- Test/check:
  - [X] `flutter test test/core/ui/overflow_text_test.dart`
- Assertion scope: 文字完整可读，不截断丢失。

#### Scenario: 拖动后内容完整可读

- Test/check:
  - [X] `flutter test test/core/ui/overflow_text_test.dart`
- Assertion scope: 拖动可到达末尾并完整查看。

#### Scenario: 未超出时不出现拖动提示

- Test/check:
  - [X] `flutter test test/core/ui/overflow_text_test.dart`
- Assertion scope: 未溢出时不显示拖动提示。

#### Scenario: 按住时暂停并接管

- Test/check:
  - [X] `flutter test test/field/calendar/calendar_text_gesture_test.dart`
- Assertion scope: 按住暂停自动滚动并由手势接管。

### Requirement: 首页自然换行局部例外

#### Scenario: 首页长文本

- Test/check:
  - [X] `flutter test test/field/home/home_expansion_test.dart`
- Assertion scope: 首页目标自然换行，不做横向滚动。

### Requirement: 多行文本块以独立纵向滚动呈现且不截断

#### Scenario: 长段落完整可读

- Test/check:
  - [X] `flutter test test/core/ui/overflow_blocks_test.dart`
- Assertion scope: 长段落独立纵向滚动，内容不截断。

#### Scenario: 滚动条外观不常驻

- Test/check:
  - [X] `flutter test test/core/ui/overflow_blocks_test.dart`
- Assertion scope: 滚动条按需出现，不常驻。

#### Scenario: 无溢出时无提示

- Test/check:
  - [X] `flutter test test/core/ui/overflow_blocks_test.dart`
- Assertion scope: 无溢出时不显示可滚动提示。

### Requirement: 堆叠超出的内容可纵向拖动查看

#### Scenario: 某一周任务纵向排列超出

- Test/check:
  - [X] `flutter test test/core/ui/overflow_blocks_test.dart`
- Assertion scope: 周内任务堆叠超出时区内纵向滚动。

#### Scenario: 提示按需出现

- Test/check:
  - [X] `flutter test test/core/ui/overflow_blocks_test.dart`
- Assertion scope: 仅在溢出时给提示。

#### Scenario: 无溢出时不强制可滑动

- Test/check:
  - [X] `flutter test test/core/ui/overflow_blocks_test.dart`
- Assertion scope: 无溢出时不启用手势。

#### Scenario: 主页板块条目超出

- Test/check:
  - [X] `flutter test test/field/home/home_expansion_test.dart`
- Assertion scope: 首页板块条目超出时区内滚动。

#### Scenario: 月格摘要例外

- Test/check:
  - [X] `flutter test test/field/calendar/calendar_visual_test.dart`
- Assertion scope: 月格摘要按固定行数截断，不启用区内滚动。

### Requirement: 两个拖动方向各有所指

#### Scenario: 两种情形同时出现

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 横向与纵向手势按方向分流。

#### Scenario: 斜向手势只触发一边

- Test/check:
  - [X] `flutter test test/core/ui/refresh_interaction_regression_test.dart`
- Assertion scope: 斜向手势只命中一个方向。

#### Scenario: 轻点仍算点击

- Test/check:
  - [X] `flutter test test/core/ui/gesture_and_frame_test.dart`
- Assertion scope: 轻点不触发拖动。

#### Scenario: 日历不争夺横向文字拖动

- Test/check:
  - [X] `flutter test test/field/calendar/calendar_text_gesture_test.dart`
- Assertion scope: 日历横向手势归文字滚动。

### Requirement: 拖动手势在各处一致

#### Scenario: 两处手势一致

- Test/check:
  - [X] `flutter test test/core/ui/gesture_and_frame_test.dart`
- Assertion scope: 文本与内容块使用同一拖动语义。

#### Scenario: 不同情形不强行同款提示

- Test/check:
  - [X] `flutter test test/core/ui/overflow_blocks_test.dart`
- Assertion scope: 提示按内容类型调整，不强行统一。

#### Scenario: 日历不获得拖动提示

- Test/check:
  - [X] `flutter test test/field/calendar/calendar_text_gesture_test.dart`
- Assertion scope: 日历不显示拖动提示。

### Requirement: 提示不得依赖颜色单独表意

#### Scenario: 提示可被非色觉方式识别

- Test/check:
  - [X] `flutter test test/core/design_language_coverage_test.dart`
- Assertion scope: 提示同时带文字或图标语义。

### Requirement: 日期与星期的显示格式统一

#### Scenario: 日粒度格式

- Test/check:
  - [X] `flutter test test/core/business_time_test.dart`
- Assertion scope: 日粒度含星期且格式统一。

#### Scenario: 月粒度格式

- Test/check:
  - [X] `flutter test test/core/business_time_test.dart`
- Assertion scope: 月粒度不显示星期，格式统一。

#### Scenario: 整合日期时间弹窗顶部摘要的紧凑格式

- Test/check:
  - [X] `flutter test test/core/ui/paper_date_time_field_test.dart`
- Assertion scope: 弹窗顶部摘要使用紧凑日期格式。

### Requirement: 时刻按配置业务时区转换与显示

#### Scenario: UTC 时刻显示为业务时区

- Test/check:
  - [X] `flutter test test/core/business_time_test.dart`
- Assertion scope: UTC 时刻按业务时区显示。

#### Scenario: 日期字段不偏移

- Test/check:
  - [X] `flutter test test/core/business_time_test.dart`
- Assertion scope: 日期字段不做时区偏移。

#### Scenario: 日期选择保留业务时刻

- Test/check:
  - [X] `flutter test test/core/ui/paper_date_field_test.dart`
- Assertion scope: 选择日期后保留业务时刻。

#### Scenario: 非法配置明确失败

- Test/check:
  - [X] `flutter test test/core/timezone_process_isolation_test.dart`
- Assertion scope: 非法时区配置显式失败，不静默回退。

### Requirement: 可编辑日期使用只读日期选择器

#### Scenario: 点按日期字段

- Test/check:
  - [X] `flutter test test/core/ui/paper_date_field_test.dart`
- Assertion scope: 点按打开选择器，输入框只读。

#### Scenario: 取消日期选择

- Test/check:
  - [X] `flutter test test/core/ui/paper_date_field_test.dart`
- Assertion scope: 取消不改原值。

### Requirement: 新建任务日期时间入口使用整合只读弹窗

#### Scenario: 点按新建任务日期时间字段

- Test/check:
  - [X] `flutter test test/core/ui/paper_date_time_field_test.dart`
- Assertion scope: 打开整合弹窗，日期与时间同屏选择。

#### Scenario: 取消整合日期时间选择

- Test/check:
  - [X] `flutter test test/core/ui/paper_date_time_field_test.dart`
- Assertion scope: 取消不改原值。

### Requirement: 分页列表按视口可见需求加载

#### Scenario: 按可见需求加载

- Test/check:
  - [X] `flutter test test/core/ui/pagination_test.dart`
- Assertion scope: 首屏按视口请求一页。

#### Scenario: 滚动到需要更多数据

- Test/check:
  - [X] `flutter test test/core/ui/pagination_test.dart`
- Assertion scope: 接近末尾时请求下一页。

#### Scenario: 页面不可见时不请求

- Test/check:
  - [X] `flutter test test/core/ui/load_coordinator_test.dart`
- Assertion scope: 不可见时取消在途请求且不发起新请求。

#### Scenario: 查询改变时取消

- Test/check:
  - [X] `flutter test test/core/ui/load_coordinator_test.dart`
- Assertion scope: 查询变化作废旧轮。

#### Scenario: 重新进入复用

- Test/check:
  - [X] `flutter test test/core/ui/pagination_test.dart`
- Assertion scope: 重新进入复用已载入页。

#### Scenario: 加载失败可重试

- Test/check:
  - [X] `flutter test test/core/ui/pagination_test.dart`
- Assertion scope: 失败后保留已载入内容并可重试。

#### Scenario: 已到末尾

- Test/check:
  - [X] `flutter test test/core/ui/pagination_test.dart`
- Assertion scope: 末页不再请求。

#### Scenario: 空列表

- Test/check:
  - [X] `flutter test test/core/ui/pagination_test.dart`
- Assertion scope: 空列表是成功状态，不重试。

#### Scenario: 切回续上

- Test/check:
  - [X] `flutter test test/core/ui/load_coordinator_test.dart`
- Assertion scope: 切回后从已载入位置继续。

### Requirement: 界面文字默认删减冗余解释

#### Scenario: 标题与操作已足够

- Test/check:
  - [ ] 无自动化检查
- Assertion scope: 暂无。
- Coverage note: 文案精简属人工评审，没有对文案长度的断言。

#### Scenario: 删除或归档确认

- Test/check:
  - [ ] 无自动化检查
- Assertion scope: 暂无。

#### Scenario: 服务暂不可用

- Test/check:
  - [ ] 无自动化检查
- Assertion scope: 暂无。

#### Scenario: 权限或职位限制

- Test/check:
  - [ ] 无自动化检查
- Assertion scope: 暂无。

#### Scenario: 按需说明业务规则

- Test/check:
  - [ ] 无自动化检查
- Assertion scope: 暂无。

### Requirement: 任务的着色统一为低饱和半透明

#### Scenario: 任务条不再整片实心

- Test/check:
  - [X] `flutter test test/field/annotations/tag_color_test.dart`
- Assertion scope: 任务条使用低饱和半透明着色，不再是整片实心。

#### Scenario: 同一状态各处一致

- Test/check:
  - [X] `flutter test test/field/calendar/calendar_visual_test.dart`
- Assertion scope: 同一状态在月/周各处着色一致。

#### Scenario: 重叠任务并排且仍可分辨

- Test/check:
  - [X] `flutter test test/field/calendar/calendar_week_overlap_layout_test.dart`
- Assertion scope: 重叠任务并排时仍可区分边界。

### Requirement: 月视图的纵向手势用于翻阅月份

#### Scenario: 月视图纵向起手翻月

- Test/check:
  - [X] `flutter test test/field/calendar/calendar_period_swipe_test.dart`
- Assertion scope: 月视图纵向起手翻月。

#### Scenario: 其它纵向场景不变

- Test/check:
  - [X] `flutter test test/field/calendar/calendar_text_gesture_test.dart`
- Assertion scope: 其它纵向滚动不触发翻月。
