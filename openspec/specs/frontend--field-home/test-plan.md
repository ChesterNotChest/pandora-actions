# frontend--field-home Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 公司十大任务展示本人即将到期任务

#### Scenario: 自动取今天与未来

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司重要事项先过滤进行中与非空今天/未来截止，再截取前十条
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司任务保留服务端顺序和截止日期字段
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::公司重要事项只保留进行中且截止今天/未来
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::upcomingHomeOnlyKeepsInProgressAndOrdersByDeadline
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::upcomingHomeFiltersAndSortsBeforeLimit
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserRepositoryContractTest.java::upcomingHomeQueriesFilterStatusBeforeOrderingByDeadline
- Assertion scope: 前端过滤 closed/no-due/past 后从合法项取前十条，保持输入服务端顺序，不按客户端 due 重排，dueAt 正确保留；服务端用例断言进行中任务的截止时间升序和过滤后取前十条，仓储契约用例直接断言 SQL 为 `ORDER BY t.effectiveEndTime ASC, t.id ASC`，覆盖同截止时间的 id 兜底。
- Coverage note: 前端没有客户端排序断言；截止时间与 id 兜底排序由服务端行为用例和仓储契约用例共同覆盖。

#### Scenario: 仅进行中

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司重要事项先过滤进行中与非空今天/未来截止，再截取前十条
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::公司重要事项只保留进行中且截止今天/未来
- Assertion scope: 非进行中/无截止/过期项被过滤，过滤发生在十条截断前，最终仅进行中；closed-first 不占配额。

#### Scenario: 服务端排除无效项

- Test/check:
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
  - [X] pandora_actions/test/api_field/home_api_test.dart::权限失败映射为权限错误，不返回空结果
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司任务超过十条时只取前十条，不补位
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::upcomingHomeOnlyKeepsActiveAssignedAndViewableTasks
- Assertion scope: 前端使用真实 `/api/tasks/assigned/upcoming-home` 和 Bearer，403 映射 denied 而非空；controller 最多十项不补位；后端测试排除未关联、失效关联、逻辑删除、无查看权限和昨日任务。
- Coverage note: 前端只对服务端返回集合做展示/截断，不复制后端 SQL 权限条件；服务端排除由 TaskUserServiceTest 证明，前后端分工明确。

#### Scenario: 标题与数据同源

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区使用固定标题与左右位置，不出现旧四宫格标题
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
- Assertion scope: 可见标题为「任务看板」；API 从公司任务路径读取并映射任务字段，未请求个人任务或日志。
- Coverage note: 没有单条测试同时断言「标题绑定 companyTasks 数据源」；标题和真实数据路径分别覆盖，标题与数据同源是组合结论。

### Requirement: 公司目标条目使用仅描边圆角框

#### Scenario: 长目标与放大字号

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::长内容/加载/空/失败都不改变顶部摘要高度
  - [X] pandora_actions/test/field/home/home_density_test.dart::公司目标摘要显示准确+n并可进入对应展开页
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开按序编号，超两行默认折叠并可展开收起
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::窄屏大字长文本展开页可读且不溢出
- Assertion scope: 长文本/放大字号场景顶部高度稳定；目标 `+n` 按可见 tile 数精确；展开页长目标完整换行不溢出，只描边。

#### Scenario: 仅描边且无新入口

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开按序编号，超两行默认折叠并可展开收起
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::目标预览仅描边无填充
- Assertion scope: 目标预览仅描边无填充；展开页长目标可展开和收起，短目标不显示切换按钮；所列检查未单独断言不存在编辑、保存或单目标详情入口。

#### Scenario: 展开页编号与折叠切换

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开按序编号，超两行默认折叠并可展开收起
- Assertion scope: 展开页每条目标按顺序带 `1.`、`2.` 序号且只用于呈现、不写回原文；长目标默认 `maxLines: 2`，点「展开全文」完整显示、再点「收起」回到两行；未超过两行的条目不出现切换控件。

### Requirement: 首页固定通知入口与未读徽标

#### Scenario: 右上固定并打开通知列表

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::light主题滚动每日事项后铃铛固定不遮挡
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::dark主题滚动每日事项后铃铛固定不遮挡
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart::360x800 / 1.3 / light / 首页（无完整页眉，外壳带新建回调也不出加号）
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart::360x800 / 1.3 / light / 首页（无完整页眉 + 空动作留白）
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart::360x800 / 1.3 / dark / 首页（无完整页眉，外壳带新建回调也不出加号）
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart::360x800 / 1.3 / dark / 首页（无完整页眉 + 空动作留白）
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart::390x844 / 1.3 / light / 首页（无完整页眉，外壳带新建回调也不出加号）
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart::390x844 / 1.3 / light / 首页（无完整页眉 + 空动作留白）
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart::390x844 / 1.3 / dark / 首页（无完整页眉，外壳带新建回调也不出加号）
  - [X] pandora_actions/test/core/ui/header_visual_audit_test.dart::390x844 / 1.3 / dark / 首页（无完整页眉 + 空动作留白）
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 摘要卡标题单行且任务预览利用可用宽度
- Assertion scope: 已列测试分别检查铃铛布局、最小触控区域、未读数读取和通知入口导航；摘要卡几何测试检查标题和预览布局。
- Coverage note: 缺少单条用例同时验证滚动后点击铃铛；360/390宽、1.3字号、浅深色页眉用例断言铃铛及日期区域的布局。

#### Scenario: 未读数量边界

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 0 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 1 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 99 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 100 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 128 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页light未读数0在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页light未读数1在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页light未读数99在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页light未读数100在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页light未读数128在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页dark未读数0在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页dark未读数1在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页dark未读数99在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页dark未读数100在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页dark未读数128在铃铛内完整显示
- Assertion scope: 0 隐藏数字；1/99 显示原数；100/128 显示 `99+`；`notification_bell_test` 的 0/1/99/100/128 用例保留铃铛可点击、至少 48×48 和实际未读数语义；首页浅/深色的 0/1/99/100/128 用例断言徽标完整落在 48×48 铃铛范围内，铃铛在问候页眉内且底边不高于摘要卡顶部。
- Coverage note: 首页 0 计数用例只断言数字隐藏、48×48 和页眉位置，不检查 0 的读屏语义；该分支由 `notification_bell_test.dart::bell count 0` 补齐。现有 bell 1/99/100/128 行保留，补足实际未读数语义与可点击性。

#### Scenario: 全部已读仍可查看历史

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 0 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::无未读时铃铛仍可进入通知历史或真实空态
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
- Assertion scope: 0 未读时铃铛仍启用，tooltip 包含「0 条未读」（实际文案为「通知，0 条未读」）；点击进入 `NotificationListPage` 并显示「暂无通知」真实空态，不出现 `TaskOverviewPage`。3 未读用例先读取本人通知未读端点，未请求 `/api/tasks?size=1` 旧任务总数，也未请求 `/api/tasks` 任务总表列表；0 计数组件仍可点击且语义可读。

### Requirement: 未读徽标来自本人收件关系并按生命周期刷新

#### Scenario: 别人处理不清除本人未读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
- Assertion scope: 共享结案不改变他人readAt；首页读取本人权威未读端点。

#### Scenario: 统计读取失败

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::加载中、真实空结果、失败三种状态可区分且失败不当成 0
- Assertion scope: 加载/空/错误状态区分，不把未知或失败伪装成0，铃铛可达。

#### Scenario: 切换账号

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::账号切换后旧账号迟到响应不能启用新账号铃铛
- Assertion scope: A的迟到未读数不能覆盖B的0计数，换账号后的铃铛语义正确。

### Requirement: 首页公司摘要与每日事项分区

#### Scenario: 顶部与下方比例

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 首页问候-摘要-每日事项三段几何
- Assertion scope: 在无顶部安全区（MediaQuery padding 0）、1.0 字号下，计划断言问候区 84 高、摘要卡 Rect(16,84,358,126) 与圆角 23、卡间距 16、每日事项卡 Rect(16,226,358,602) 与圆角 25、底边 828/视口 844；同时断言无完整 `PageHeader`。真实设备的安全区位移另行验证，不计入参考坐标。
- Coverage note: 现有 `home_layout_smoke_test.dart::顶部摘要 126 高且每日事项占其余高度` 已迁移为三段绝对值断言；旧 1:6 比例不再作为证明。

#### Scenario: 其他尺寸保持三段结构

- Test/check:
  - [X] pandora_actions/test/field/home/home_narrow_layout_test.dart::360x800 / 1.3：两区与每日事项完整呈现且无溢出
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::360x800 与 320x640 大字三段顺序和剩余高度
- Assertion scope: 现有窄屏用例断言 360×800、1.3 字号下两区标题与每日事项存在且无 Flutter overflow；计划用例补充两种窄屏下问候/摘要/每日事项的纵向顺序，摘要 1.0→126、1.3→126×layoutScale（约 163.8），每日事项占剩余高度且不重叠。
- Coverage note: 现有窄屏用例是在旧 1:5 布局下写的，迁移后保留其“无溢出/标题可见”断言；新三段比例由计划用例承担，不能把现有用例当成新结构已覆盖。

#### Scenario: 旧板块不再出现

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区使用固定标题与左右位置，不出现旧四宫格标题
  - [X] pandora_actions/test/field/home/home_svg2_test.dart::新首页不再渲染旧四区，保留两区摘要和每日事项
- Assertion scope: 首页只有公司目标与公司重要事项两区；不出现「个人十大任务」「今天的日志」「公司十大任务」或旧四宫格；每日事项仍在。

### Requirement: 公司十大目标展示

#### Scenario: 按配置展示公司目标

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::目标只展示进行中配置，归档项移除且不补位
  - [X] pandora_actions/test/field/home/home_page_test.dart::空摘要使用各自的空态说明
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区使用固定标题与左右位置，不出现旧四宫格标题
- Assertion scope: 进行中目标保留，归档目标移除，后续前移，最多十条；空配置显示真实目标空态和任务空态，不用其他板块补位；`两区使用固定标题...` 断言左侧可见标题为「事件纪」、右侧为「任务看板」及左右位置。
- Coverage note: 本场景同时覆盖目标条目范围、空态与可见标题；没有一条用例同时断言标题绑定 `companyGoals` 数据源，标题与数据路径分别覆盖。

#### Scenario: 归档目标不补位

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::目标只展示进行中配置，归档项移除且不补位
- Assertion scope: 归档的 g2 被移除，g1/g3…前移，最终包含 10 条进行中目标，不补入其他目标。

### Requirement: 公司摘要先展开再进详情

#### Scenario: 公司摘要保留三级阅读

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标摘要展开到板块页并返回
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::首页compact任务预览条点击先进入展开页而非详情
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::顶部公司摘要先进入展开列表而不是直接详情
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
- Assertion scope: 目标摘要进入展开页并返回；直接点击 compact 任务预览条先进入展开列表而不是详情；列表进入详情后返回保留列表/滚动位置，再返回首页。

#### Scenario: 每日事项直接编辑

- Test/check:
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::首页点击每日事项打开编辑而不是公司任务详情
- Assertion scope: 点击首页每日事项 bar 打开 `DailyPlansKeys.editor`，不出现 `HomeExpandedPage`，不进入公司任务展开或详情；编辑器保留正文。

### Requirement: 公司摘要名称与状态呈现

#### Scenario: 不合成条目名称

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::任务摘要只显示视觉状态，不显示可见状态标签
  - [X] pandora_actions/test/field/home/home_density_test.dart::长目标与长任务自然换行，不破坏两区版式
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开按序编号，超两行默认折叠并可展开收起
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::长公司任务展开列表保留完整原文
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::长每日事项内容编辑可读完整原文
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::公司任务长标题进入详情后保留完整原文
- Assertion scope: 顶部任务显示原文且无可见状态标签；长目标/长任务原文在顶部存在；长目标展开页完整换行；长公司任务在展开列表和详情保留同一完整原文；长每日事项编辑器读取完整原文。

#### Scenario: 公司任务状态不占文字

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::任务摘要只显示视觉状态，不显示可见状态标签
  - [X] pandora_actions/test/field/home/home_density_test.dart::只有进行中任务进入公司重要事项，且没有可见状态标签
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司任务展开列表留白与任务信息分层
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::公司任务长标题进入详情后保留完整原文
- Assertion scope: 顶部任务不显示状态文字；展开 tile 显示真实状态「进行中」且语义包含标题与状态；详情显示真实状态文字；非进行中任务不出现。

### Requirement: 顶部摘要密度与每日事项文本

#### Scenario: 参考摘要内几何与单行标题

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 摘要卡标题单行且任务预览利用可用宽度
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 0 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 1 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 99 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 100 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 128 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页light未读数128在铃铛内完整显示
  - [X] pandora_actions/test/field/home/home_notification_badge_test.dart::首页dark未读数128在铃铛内完整显示
- Assertion scope: 几何用例断言摘要分栏线 x≈190、top≈100、高≈94；左标题「事件纪」x≈32、17/600、基线≈112；右标题「任务看板」x≈205、基线≈112、`maxLines=1`；首行目标框 Rect(32,118,142,20)、任务框 Rect(205,118,154,20)，正文基线≈133、字号 12.5；铃铛 48×48、中心 (350,39)、在页眉内。
- Coverage note: 徽标用例只覆盖数量与触控边界；标题行数与几何由几何用例断言。

#### Scenario: 长内容不撑高顶部

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::长内容/加载/空/失败都不改变顶部摘要高度
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::长内容与加载态仍保持126高
  - [X] pandora_actions/test/field/home/home_density_test.dart::长公司任务标题最多两行并明确省略
  - [X] pandora_actions/test/field/home/home_density_test.dart::长目标与长任务自然换行，不破坏两区版式
- Assertion scope: 390×844、1.3 字号下，基准/长文本/空/失败/加载五种状态的摘要高度与基准相差不超过 0.5；390×844、1.0 下长内容和加载态摘要高度仍为 126；长公司任务标题的 `maxLines` 为 1 或 2 且 `TextOverflow.ellipsis`；长目标/长任务存在，当前可见标题存在且无异常。
- Coverage note: 未在长内容、空态或失败态下直接断言两区坐标和每日事项卡 top 不变；空态/失败态只有 1.3 字号下的相对等高，没有 1.0 字号的 126 绝对值；长文本用例只断言标题/内容存在和无异常，未断言 `+n` 或每日事项卡仍留在首屏。

#### Scenario: 溢出提示可展开

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::公司目标摘要显示准确+n并可进入对应展开页
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司重要事项超过首屏容量时摘要显示溢出提示，展开可滚动
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
- Assertion scope: 10 个目标时实际可见 tile 少于 10，`home-overflow-label` 的文本为 `+${10-visible}`，点击左标题进入 `HomeExpandedPage`；12 个任务时出现溢出提示，点击右标题进入展开页，展开列表包含「任务 t10」且不包含「任务 t12」；首页 API 只请求 `/api/goals/home` 和 `/api/tasks/assigned/upcoming-home`，带 Bearer，不附 page/size/limit/offset 等分页参数。
- Coverage note: 任务溢出用例只断言提示存在和 t10/t12 边界，未断言任务 `+n` 的精确数值；API 用例只证明客户端不附分页参数，未直接断言服务端目标/任务查询上限为 10。目标 `+n` 的精确条数已覆盖。

### Requirement: 首页三区独立读取状态

#### Scenario: 单区失败不顶掉其他区

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::一格失败不阻塞另一格，重试只重读失败格
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区同时失败时原位显示失败与重试
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::smoke home renders top summary and daily calendar
- Assertion scope: 目标失败时任务仍显示，重试只重读失败目标；两区同时失败时原位显示失败/重试；首页 smoke 同时显示两个公司标题和每日事项月历。
- Coverage note: 没有单条测试断言「目标失败时每日事项仍可读/可编辑」；当前由失败隔离与每日事项共存两条分开覆盖。

#### Scenario: 空结果与失败可区分

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::空摘要使用各自的空态说明
  - [X] pandora_actions/test/field/home/home_controller_test.dart::刷新失败时保留已有有效内容，并明确标识本次失败
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区同时失败时原位显示失败与重试
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::空结果是真实空态且不显示重试
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::失败态显示每日事项文案和重试且不出现任务
- Assertion scope: 两区空态显示各自说明；刷新失败保留旧 items 并标 refreshFailed；失败态原位显示说明/重试；每日事项空态无重试，网络失败有可读说明和重试。
- Coverage note: 没有单条 page-level 断言首页刷新失败仍保留旧内容并显示说明；controller 与每日事项失败测试分别覆盖。

### Requirement: 首页无完整页眉且不提供共享任务新建

#### Scenario: 问候头部不是完整页眉

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::安全区下问候与下拉刷新`
- Assertion scope: 断言无 `PageHeader`、问候头部高 84、安全区偏移与下拉刷新仍生效；新增 ID/入口不得改变该结构。

#### Scenario: 共享任务加号不出现

- Test/check:
  - [X] `pandora_actions/test/field/home/home_page_test.dart::首页不再提供新建任务入口`
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::点击头像或本人 ID 进入我的，铃铛不触发`
- Assertion scope: 首页没有「新建任务」tooltip 与加号；点击头像或本人 ID 只触发资料入口回调，任务创建回调计数保持 0。

#### Scenario: 每日事项入口可实际使用

- Test/check:
  - [X] `pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::新建每日事项可选择起始日期并保存`
- Assertion scope: 每日事项表单可打开、选择日期并保存为每日事项，不创建共享任务。
- Coverage note: 现有用例从每日事项区直接打开，不专门断言首页 `+` 的位置；首页入口布局由 `home_page_test.dart::每日事项月历在首屏与两区共存` 覆盖共存，未覆盖点击路径。

### Requirement: 首页问候使用真实会话与业务时段

#### Scenario: 真实姓名与头像或首字降级

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::问候使用会话真实姓名、头像首字与本人 ID`
- Assertion scope: 显示「顾言，早上好」、`ID user-a`，头像不存在时显示「顾」首字；`ID` 文本 left16/top64，头像圆心 `(39,39)`/直径 46，姓名 left77/基线46、23/600；不显示示例姓名或伪造头像。

#### Scenario: 切换用户不显示上一用户头像

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::A到B头像pending不显示A图片或姓名`
- Assertion scope: A 的姓名、`ID user-a` 与图片在切到 B 后立即消失；B 的姓名、`ID user-b` 与「李」首字显示；B 头像完成后只显示 B 图片，A 仍未回到界面。

#### Scenario: 业务时段边界

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::时段在 04-59-05-00-11-00-13-00-18-00 边界切换`
- Assertion scope: 04:59/05:00/10:59/11:00/12:59/13:00/17:59/18:00/23:59 分别显示晚上好/早上好/早上好/中午好/中午好/下午好/下午好/晚上好/晚上好。

#### Scenario: 生命周期与时段边界刷新

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::跨时段边界与前台恢复更新且销毁取消定时器`
- Assertion scope: 10:59→11:00 与恢复前台到 13:05 更新问候；销毁后定时器取消、无异常。

#### Scenario: 无会话不伪造姓名或头像

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::无会话只显示你好且不渲染假头像`
- Assertion scope: 只显示「你好」，不渲染 `UserAvatar`，不存在 `idKey`/`profileEntryKey`，不出现用户 ID 或示例姓名。

### Requirement: 首页参考图几何、颜色与真实渲染

#### Scenario: 参考颜色与内嵌字体

- Test/check:
  - [X] pandora_actions/test/field/home/home_palette_readability_test.dart::首页标签原色保留且极端标签颜色上的标题和状态可读 Brightness.light
  - [X] pandora_actions/test/field/home/home_palette_readability_test.dart::首页标签原色保留且极端标签颜色上的标题和状态可读 Brightness.dark
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 参考颜色令牌与 NotoSansSC
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 关键文本字号字重与基线
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::真实标签优先且无标签首页#E6EAE6全局#E5E8E5
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::目标预览仅描边无填充
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::首页#737C7B/#89908F有界对比例外与完整语义
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::首页局部半径字级与52%渐变
- Assertion scope: 计划断言背景 objectBoundingBox 方向 x1=0/y1=0→x2=.35/y2=1、stop #E4F5FF/#F3FAFF(52%)/#FFFFFF；卡片 #FFFFFF/0.91、描边 #ADB5B5/1；主文字 #303A3A、次要 #737C7B、相邻日期 #89908F、分隔线 #CCD2D2、事项条 #EDF0ED/#DBE0DB 0.6、选中圆/头像降级 #FFDDA2、任务预览图标 #53605B；任务预览有标签时用首标签原色、无标签才 #E6EAE6（全局 #E5E8E5）；目标仅描边无 fill。关键文本字号/字重/基线全部显式断言：问候 23/600@46、摘要标题 17/600@112/136、目标/任务 14/400@170、每日标题 22/700@264、副文案 12/400@288、月份 23/600@332、星期 13/600@364、日期 16/400-600@404/536/668/800、事项 11.5/400、`+n` 12/600。`#737C7B`/`#89908F` 保留参考值并作为首页有界对比例外，文字完整、语义不只靠颜色，其他页面仍 4.5:1。
- Coverage note: 新测试已核对定位；参考 SVG/PNG 仅计划资产，不是运行时页面资源；对比例外按用户明确色值验收，不声称达到 4.5:1。日期基线与事项条几何另由 `daily_plans_visual_geometry_test.dart` 覆盖。

#### Scenario: 实际 Flutter 渲染对照

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_render_test.dart::390x844 实际渲染采样并输出对照截图
- Assertion scope: 计划用 `RepaintBoundary.toImage` 在 390×844、`MediaQuery` padding 0 渲染真实 Flutter 首页，采样参考 8 点：`(0,0)=(228,245,255)`、`(389,0)=(237,248,255)`、`(0,200)=(234,247,255)`、`(389,200)=(244,251,255)`、`(0,420)=(240,249,255)`、`(389,420)=(249,253,255)`、`(0,843)=(252,254,255)`、`(389,843)=(255,255,255)`，单通道容差 ±1；同时断言卡片/分隔线/日期/事项条 Rect 与参考一致。截图写到 `.cache/home-style-review/actual-home-greeting-light.png`，不提交二进制。文字区域不做逐像素比较，仅允许 NotoSansSC 字形轮廓/抗锯齿，不允许字号/字重/行高/基线/行数或盒子偏移。
- Coverage note: 测试已真实生成 390×844 截图并核对 8 点；运行结果只留在测试日志，不写入本映射。

#### Scenario: 窄屏大字与深色可用

- Test/check:
  - [X] pandora_actions/test/field/home/home_palette_readability_test.dart::深色首页相邻月日期在卡面上保持可读
  - [X] pandora_actions/test/field/home/home_density_test.dart::深色 1.3 字号仍保留两区标题和日历
  - [X] pandora_actions/test/field/home/home_narrow_layout_test.dart::360x800 / 1.3：两区与每日事项完整呈现且无溢出
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::360x800 1.3 深色三段无溢出且日历可滚动
- Assertion scope: 现有用例断言深色/1.3/360×800 下两区标题与每日事项存在且无 overflow；新增用例补充问候与两卡顺序、每日事项视口可滚动、深色不使用浅色卡片/文字；深色相邻月日期 #919C9B 对三种渐变底上的合成卡面对比度均不低于 4.5:1。
- Coverage note: 现有用例与新增用例都在改造后的 84+126+剩余高度结构上定位；运行结果只留在日志。

### Requirement: 视觉改造不改变首页既有业务链路

#### Scenario: 公司摘要三级阅读保留

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标摘要展开到板块页并返回
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::首页compact任务预览条点击先进入展开页而非详情
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::顶部公司摘要先进入展开列表而不是直接详情
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::公司任务长标题进入详情后保留完整原文
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::首页点击每日事项打开编辑而不是公司任务详情
- Assertion scope: 目标摘要进入展开页并返回；compact 任务预览点击先进入展开页而非详情；公司任务展开列表进入详情时详情是顶层路由，返回仍保留列表位置；长任务详情显示完整原文；点击每日事项打开自己的编辑表单，不进入公司任务展开/详情。
- Coverage note: `home_expanded_navigation_test` 的用例名由 `$section` 参数化生成，本行写的是 companyTasks 运行时的具体名称；源码中仍是同一参数化测试，不是新增独立测试。

#### Scenario: 通知独立保留

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
  - [X] pandora_actions/test/field/home/home_page_test.dart::通知铃铛展示未读数
- Assertion scope: 铃铛读取本人未读数并显示徽标；点击进入通知列表而不是任务总表；计数来自通知统计而非任务总数。

#### Scenario: 真实 API 与独立状态保留

- Test/check:
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
  - [X] pandora_actions/test/field/home/home_page_test.dart::一格失败不阻塞另一格，重试只重读失败格
  - [X] pandora_actions/test/field/home/home_page_test.dart::空摘要使用各自的空态说明
  - [X] pandora_actions/test/field/home/home_controller_test.dart::权限不足按权限状态呈现，与一般读取失败分开
  - [X] pandora_actions/test/api_field/daily_plans_api_test.dart::每日事项请求只带Bearer和时间范围且不带owner-page-size
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::无权限状态文案使用每日事项且不出现任务
- Assertion scope: 公司目标与公司重要事项使用真实路径和 Bearer，不扫描全量；一区失败时另一区仍显示且重试只读失败区；空结果使用各自空态，不用失败或其他数据顶替；权限失败保留 `HomeSectionStatus.denied` 与 denied 文案，不伪装空态/普通失败；每日事项请求只带 Bearer 和时间范围，不带 owner/page/size，其 denied 文案仍使用「每日事项」。
- Coverage note: 每日事项的 loading/empty/failed UI 状态仍由既有日历测试覆盖；本行补 denied，避免视觉改造丢失权限语义。首页公司区没有单独的 denied widget 测试，controller denied 与页面失败/空态分开覆盖。

### Requirement: 中断的首页摘要读取可恢复

#### Scenario: 首次读取中切换页面

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::过期与超时 切走再切回：旧响应被丢弃，新响应生效
- Assertion scope: 首次目标请求在途时离开、返回后自动开始新的读取；新响应生效，旧响应迟到不覆盖。
- Coverage note: 两个摘要复用同一控制器槽位逻辑，具名测试以公司目标为例。

#### Scenario: 读取失败后切回首页

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::跨天重新可见 失败后切回仅重读失败槽位，空结果同日复用
- Assertion scope: 任务首次失败、目标为空后切走再返回，任务自动重读并为空，目标不重复读取。

#### Scenario: 已有完整结果同日复用

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::跨天重新可见 跨天后重新可见会重读公司重要事项并按新业务日过滤
  - [X] pandora_actions/test/field/home/home_controller_test.dart::跨天重新可见 失败后切回仅重读失败槽位，空结果同日复用
- Assertion scope: 同日返回时公司任务已有结果及目标为空时不重复读取，跨日公司任务重新读取；公司目标不随跨日重复读取。

### Requirement: 问候头像随本人换头像即时刷新

#### Scenario: 在「我的」页换头像后返回首页

- Test/check:
  - [X] pandora_actions/test/field/home/home_greeting_test.dart::本人上传新头像后首页问候立即刷新，无需重建页面
- Assertion scope: 首页已挂载且停留在其它栏目时，「我的」页上传成功、头像端口写入新字节并广播后，首页问候头像立即刷新为新图，不重建页面、不丢状态。

#### Scenario: 其他页面的头像同步刷新

- Test/check:
  - [X] pandora_actions/test/shared/user_avatar_test.dart::同一端口广播时多个已挂载头像一起刷新
- Assertion scope: 同一用户或他人的多个已挂载头像组件在同一端口广播后一起刷新为新字节，不遗漏任一挂载实例。

#### Scenario: 组件销毁后不再响应

- Test/check:
  - [X] pandora_actions/test/shared/user_avatar_test.dart::销毁后不再响应端口通知
- Assertion scope: 头像组件从树上移除后，端口再次广播不再触发其刷新或状态写入。

#### Scenario: 头像端口未接线

- Test/check:
  - [X] pandora_actions/test/shared/user_avatar_test.dart::未接线端口回退姓名首字且不报错
- Assertion scope: 端口为未接线的显式回退实现时，首页构建问候头部不报错，头像回退姓名首字。

### Requirement: 首页头像与本人 ID 进入我的

#### Scenario: 点击头像进入我的

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::点击头像或本人 ID 进入我的，铃铛不触发`
  - [X] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::首页头像与本人 ID 进入我的栏`
  - [X] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::journalSubroutesDoNotAddSixthTab`
- Assertion scope: 点击头像后资料回调只触发一次，通知与任务创建回调不触发；真实外壳中点击身份入口后 `activeBranch=profile` 且底部仍为 5 栏，返回首页仍显示「张三，」姓名问候。

#### Scenario: 点击本人 ID 进入我的

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::点击头像或本人 ID 进入我的，铃铛不触发`
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::问候使用会话真实姓名、头像首字与本人 ID`
  - [X] `pandora_actions/test/field/navigation/field_shell_integration_test.dart::首页头像与本人 ID 进入我的栏`
- Assertion scope: 点击 `idKey` 只触发一次资料回调，通知与任务创建回调不触发；真实外壳返回首页后点击本人 ID 仍进入 `profile`；ID 文本显示当前会话值 `ID user-a`。

#### Scenario: 铃铛与身份命中区分离

- Test/check:
  - [X] `flutter test test/field/home/home_notification_badge_test.dart`
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::点击头像或本人 ID 进入我的，铃铛不触发`
  - [X] `pandora_actions/test/field/home/home_page_test.dart::通知动作可用时点击铃铛调用回调`
- Assertion scope: 铃铛为 48×48 且位于问候头部、不遮挡摘要、各未读数显示完整；身份命中区宽 60、与铃铛矩形不相交；点头像/ID 不触发通知，点铃铛只触发通知回调、不触发资料入口。

#### Scenario: 无会话不伪造入口

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::无会话只显示你好且不渲染假头像`
- Assertion scope: 无会话时没有头像、ID、身份命中区或点击回调，仅「你好」。

#### Scenario: 身份入口不改变问候几何

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::安全区下问候与下拉刷新`
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::问候使用会话真实姓名、头像首字与本人 ID`
- Assertion scope: 390×844、1.0 字号下问候高 84、头像圆心 `(39,39)`/直径 46、姓名 left77/基线46、ID left16/top64；身份命中区底部不超过摘要顶部 108，不覆盖摘要。
