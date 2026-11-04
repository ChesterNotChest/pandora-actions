# frontend--field-home Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 主页四格固定标题与位置

#### Scenario: 四格标题

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::四格使用固定大标题与位置，不出现旧口径标题
  - [X] pandora_actions/test/field/home/home_page_test.dart::fourQuadrantTitlesAndPositionsRemain
- Assertion scope: 四格标题与左上/右上/左下/右下位置固定，旧来源、优先级、重要紧急标题不出现。

#### Scenario: 按设置展示公司目标

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::目标只展示进行中配置，归档项移除且不补位
  - [X] pandora_actions/test/field/home/home_controller_test.dart::成功返回空结果是真实空态，不是失败
- Assertion scope: 只保留进行中目标，保持配置顺序并最多十条；归档项移除后不补位，空结果是真实空态。

#### Scenario: 标题与个人名单一致

- Test/check:
  - [X] pandora_actions/test/api_field/home_api_test.dart::home 四格用真实路径/头读取：右上即将到期、左下保存名单、右下今天
  - [X] pandora_actions/test/field/home/home_controller_test.dart::本人手选名单保持服务端顺序，只保留进行中，不补位
  - [X] pandora_actions/test/field/home/home_controller_test.dart::本人手选名单超过十条时只取前十条，不补位
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::unviewableAssignedTasksAreExcluded
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::disabledRelationDisappearsFromPersonalTop
- Assertion scope: 左下通过 personal-top 端点读取本人保存名单，保持服务端展示顺序；关闭/待审核项被过滤后不补位，超过十条只取前十条；无查看权限或已失效关联的条目不会出现在服务端名单中。

### Requirement: 公司十大任务展示本人即将到期任务

#### Scenario: 自动取今天与未来

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::右上只保留进行中且截止今天/未来的任务，保持服务端顺序，最多十条
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeUsesBusinessDayStartNotCurrentInstant
- Assertion scope: 页面过滤昨天/无截止日并保留今天及未来，最多十条且不重排；服务端以业务日零点为界，今天已过时刻仍保留。

#### Scenario: 仅进行中

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::已关闭/待审核任务不进入任务格，页面不显示可见状态字
  - [X] pandora_actions/test/field/home/home_controller_test.dart::右上只保留进行中且截止今天/未来的任务，保持服务端顺序，最多十条
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeOnlyKeepsInProgressAndOrdersByDeadline
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeFiltersStatusBeforeLimit
- Assertion scope: 待审核、已驳回、已关闭即使截止更早也不进入右上；状态过滤先于十条截断，结果只含进行中。

#### Scenario: 服务端排除无效项

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::右上只保留进行中且截止今天/未来的任务，保持服务端顺序，最多十条
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeOnlyKeepsActiveAssignedAndViewableTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeNeverIncludesUnassociatedTasks
  - [X] pandora_server/src/com/pandora/server/tests/TaskUpcomingHomeSqliteTest.java::filtersSortsAndLimitsInRealSql
- Assertion scope: 未关联、失效关联、逻辑删除、无查看权限与昨日任务均被排除；页面只从到达结果中过滤，不自行猜测或补入其他任务。
- Coverage note: 前端没有独立制造“已删除/无权限”服务端无效项；这些排除由后端与真实 SQL 测试覆盖。

### Requirement: 个人十大任务展示本人名单

#### Scenario: 关联任务超过十条

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::本人手选名单超过十条时只取前十条，不补位
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::personalTopTasksRemainTenNotAll
- Assertion scope: 名单超过十条时只显示前十条，保持保存顺序，不因关联任务多而换成自动排序集合。

#### Scenario: 关联任务不足十条

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::关联任务不足十条时只展示已有条目
  - [X] pandora_actions/test/field/home/home_controller_test.dart::本人手选名单保持服务端顺序，只保留进行中，不补位
- Assertion scope: 不足十条时保留实际入选的进行中项，过滤造成的空位不从其他关联任务补足。

#### Scenario: 本人维护名单

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::保存名单后切回首页：左下重读并展示新的手选顺序
  - [X] pandora_actions/test/field/home/home_page_test.dart::页面不可见时不发请求，切回后读取一次并刷新左下名单
  - [X] pandora_actions/test/api_field/home_api_test.dart::home 四格用真实路径/头读取：右上即将到期、左下保存名单、右下今天
- Assertion scope: 首页重新可见时强制重读 personal-top；保存后的新名单顺序与进行中过滤结果立即展示，其余格复用旧内容。

#### Scenario: 首页只读

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::主页不提供编辑与「全部」入口
- Assertion scope: 首页不出现编辑、保存、新增、删除、全部入口；四格只读渲染。
- Coverage note: 测试逐项检查编辑/保存/新增/删除/全部文本，没有单独断言“手选”“排序”“移除”控件；首页组件本身未渲染这些控件，但没有独立的负向定位断言。

### Requirement: 今天的日志摘要

#### Scenario: 今天有日志

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::todaySummaryOpensFullTextWithTodayOnlyEdit
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::todayLogEditableHistoryReadOnlyInExpanded
- Assertion scope: 右下只显示今天一条；点击进入全文，仅目标日为今天时可修改；历史 D-1/D-2 不显示编辑入口。

#### Scenario: 今天没有日志

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::missingTodayJournalShowsFriendlyEmptyWithoutRetry
  - [X] pandora_actions/test/field/home/home_page_test.dart::今天没有日志时是友善空态，写日志入口走既有导航
- Assertion scope: 显示“今天还没有写日志”和写日志提示，不出现读取失败式重试；有真实导航动作时写入入口走既有路径。

#### Scenario: 跨天与刷新

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::crossDayAndRefreshReloadNewToday
  - [X] pandora_actions/test/field/home/home_controller_test.dart::跨天后切回强制重读右上/右下，左下也重读，左上保持
- Assertion scope: 跨业务日或下拉刷新按新的今天重取日志，不沿用昨天；旧日志不再进入今天格。

### Requirement: 主页摘要允许详情阅读

#### Scenario: 日志摘要阅读

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::summaryReadKeepsDraftAndLimitsEditToToday
- Assertion scope: 点击日志摘要进入全屏今天全文；只有今天可修改，历史无修改入口；返回四宫格不覆盖日志页草稿。

#### Scenario: 新四格保持

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::fourQuadrantTitlesAndPositionsRemain
- Assertion scope: 进入/返回后四标题、位置与数据内容保持，不恢复旧分类。

### Requirement: 主页只读，点击任务进入完整详情

#### Scenario: 点击任务进入详情

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::点击任务项打开完整详情：整块可点、不弹窗、不就地展开
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
- Assertion scope: 四格任务预览先进入全屏展开列表，再从列表打开独立详情；详情为最上层路由且可命中。

#### Scenario: 不用弹窗呈现详情

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::点击任务项打开完整详情：整块可点、不弹窗、不就地展开
- Assertion scope: 不使用 Dialog、浮层或首页内展开代替详情。

#### Scenario: 返回仍是四宫格

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::主页点击先进入展开列表，详情返回展开层再回四格
  - [X] pandora_actions/test/field/home/home_page_test.dart::点击任务经路由进入详情页，返回后仍是四宫格、位置与滚动保留且不重复读取
- Assertion scope: 详情返回展开列表并保留滚动位置，再返回四宫格；格数与位置不变。

#### Scenario: 主页上不可编辑

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::主页不提供编辑与「全部」入口
- Assertion scope: 四格与展开列表均不出现任务业务内容编辑控件。

### Requirement: 首页严格保持四宫格

#### Scenario: 任何状态下都是四宫格

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::加载中仍是四宫格，四个标题都在
  - [X] pandora_actions/test/field/home/home_page_test.dart::全部失败时四格原位显示失败与重试，其他格不被顶掉
  - [X] pandora_actions/test/field/home/home_page_test.dart::空态也能下拉刷新，四格分别重新读取且仍是四宫格
  - [X] pandora_actions/test/field/home/home_page_test.dart::小屏下仍是四宫格且四格等大
  - [X] pandora_actions/test/field/home/home_narrow_layout_test.dart::fourAreasRemainTwoByTwoAcrossStates
- Assertion scope: 加载、失败、空态、小屏均保持两行两列、四区同时可见且等大；失败不被当成零条计数。

#### Scenario: 交互不改变格高

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::格内从中段下滑到顶仅滚当前栏目，不拖动整页或触发刷新
  - [X] pandora_actions/test/field/home/home_page_test.dart::点击任务项打开完整详情：整块可点、不弹窗、不就地展开
- Assertion scope: 格内滑动不滚动内容，点击预览只打开展开页，格高不因交互变化。

#### Scenario: 内容多不撑高格

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::十条仅容纳三条时显示+7且不能格内滚动
- Assertion scope: 固定格高下只完整容纳三条时显示 `+7`，无格内滚动，展开列表可查看原十条。

#### Scenario: 格内回滚不拖动整页

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::格内从中段下滑到顶仅滚当前栏目，不拖动整页或触发刷新
- Assertion scope: 四格内没有可滚动预览，纵向手势不触发格内回滚，下拉刷新由首页统一识别。

### Requirement: 条目沿用既有名称或正文

#### Scenario: 不合成条目名称

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::任务两行省略、目标与今天日志完整换行，区标题用 body 档
  - [X] pandora_actions/test/field/home/home_density_test.dart::longTextShowsPreviewAndExactOverflow
- Assertion scope: 页面按原文查找并完整保留长任务名、目标原文和日志正文，不拼接序号或状态前缀。

### Requirement: 首页任务格不显示可见状态文字

#### Scenario: 四种状态

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::任务格只展示进行中；不显示可见状态标签
  - [X] pandora_actions/test/field/home/home_density_test.dart::状态只影响底色，不改变同一任务卡的高度
- Assertion scope: 当前首页任务格不显示状态文字或 `TaskStatusChip`；直接渲染任务卡时四种状态只影响底色与语义，不改变卡片高度。
- Coverage note: 当前主规格的前置要求已把右上与左下都收窄为仅进行中，因此“两个任务区同时展示四种真实状态”在首页不可再观察；现有测试验证的是非进行中不进入两格、直接任务卡仍保留四状态视觉语义。四状态详情文字由「点击详情」场景覆盖。

#### Scenario: 点击详情

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::四种状态各自如实呈现，不把待审核伪装成进行中
- Assertion scope: 进入既有任务详情后显示真实状态名称，标签色不替代状态含义。

### Requirement: 首页内容密度与自然换行

#### Scenario: 长标题与长正文

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::longTextShowsPreviewAndExactOverflow
  - [X] pandora_actions/test/field/home/home_density_test.dart::任务两行省略、目标与今天日志完整换行，区标题用 body 档
- Assertion scope: 任务标题最多两行省略，目标与日志完整换行；溢出显示准确 `+n` 或“展开全文”，全文可在展开层阅读且不格内滚动。

#### Scenario: 日期

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::taskDateFullyVisibleWithoutOverlap
- Assertion scope: 截止日期完整显示，任务卡边界包含日期，标题不覆盖日期。

#### Scenario: 四区同时可见

- Test/check:
  - [X] pandora_actions/test/field/home/home_narrow_layout_test.dart::fourAreasRemainTwoByTwoAcrossStates
- Assertion scope: 不同状态、字号与内容量下四区保持两行两列等大，位置不互相挤压。

### Requirement: 公司目标条目使用仅描边圆角框

#### Scenario: 长目标与放大字号

- Test/check:
  - [X] pandora_actions/test/field/home/home_visual_audit_test.dart::360x800 / 1.3 / light：目标圆角描边框截图
  - [X] pandora_actions/test/field/home/home_visual_audit_test.dart::390x844 / 1.3 / light：目标圆角描边框截图
- Assertion scope: 三条长目标在 360 宽显示 `+3`、390 宽显示 `+2`，四格不溢出，截图验证仅描边容器。
- Coverage note: 展开页完整读到末尾没有独立断言；本场景只确认固定格高与 `+n` 计算。

#### Scenario: 仅描边且无新入口

- Test/check:
  - [X] pandora_actions/test/field/home/home_visual_audit_test.dart::360x800 / 1.3 / light：目标圆角描边框截图
- Assertion scope: 目标预览为仅描边容器，不新增填充底色或编辑入口。
- Coverage note: 点击目标预览进入目标展开页并确认不存在单目标详情的端到端断言尚未建立。

### Requirement: 四格分别呈现读取状态且不互相替代

#### Scenario: 单格失败与其他格成功

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::一格失败、一格空、两格成功：四种呈现同时在场
  - [X] pandora_actions/test/field/home/home_page_test.dart::单格重试只重读该格，其他格内容不变
- Assertion scope: 失败格保留原位说明与重试，其他格继续展示有效内容，四个标题与等大尺寸保持；单格重试只重读该格。

#### Scenario: 空结果与失败可区分

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::一格失败、一格空、两格成功：四种呈现同时在场
  - [X] pandora_actions/test/field/home/home_page_test.dart::未连接真实仓库时四格真实失败，不冒充空态，也不暴露实现细节
- Assertion scope: 空结果无可见重试并显示真实空态文案；失败显示说明与重试，两者不使用同一条空内容说明。

### Requirement: 首页顶部无完整页眉且不提供新建入口

#### Scenario: 首页不出现加号

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页无完整页眉：保留通知操作区，四区从其下开始
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页不再提供新建任务入口，传入动作也不渲染加号
- Assertion scope: 首页无 PageHeader/appBar，保留 60 高顶部通知操作区且无“新建任务”提示；四宫格顶部紧接操作区下沿。

#### Scenario: 外壳注入动作也不渲染

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页不再提供新建任务入口，传入动作也不渲染加号
  - [X] pandora_actions/test/field/home/home_top_action_test.dart::顶部留白点击不触发新建任务
- Assertion scope: 注入 `openTaskCreate` 后入口仍不渲染；点击 60 高顶部留白不触发创建回调，也不出现“新建任务”提示。

#### Scenario: 四区起点不变

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页无完整页眉：保留通知操作区，四区从其下开始
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页不再提供新建任务入口，传入动作也不渲染加号
- Assertion scope: 顶部操作区高度保持 60，四宫格顶部紧接其下沿；注入 `openTaskCreate` 后入口仍不渲染、创建动作不触发，撤销入口不改变四区起点。

### Requirement: SVG-2 浅色首页布局

#### Scenario: 浅色首页四区与入口

- Test/check:
  - [X] pandora_actions/test/field/home/home_svg2_test.dart::SVG-2 Size(390.0, 844.0) failed=false 保留四区与右上通知入口
  - [X] pandora_actions/test/field/home/home_narrow_layout_test.dart::390x844 light：四格等大，标题与条目完整呈现
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::十条仅容纳三条时显示+7且不能格内滚动
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::日志溢出使用展开全文而非+1
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::主页点击先进入展开列表，详情返回展开层再回四格
  - [X] pandora_actions/test/field/home/home_page_test.dart::todaySummaryOpensFullTextWithTodayOnlyEdit
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::todayLogEditableHistoryReadOnlyInExpanded
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
- Assertion scope: 390 宽浅色首页四区同时可见且等大、格内无 Scrollable；内容超出分别显示准确 `+n` 或“展开全文”；右上方铃铛位于四格之外且不遮挡，点击进入通知列表而非任务总表；点击任务板块进入既有展开列表和现有任务详情并可逐级返回四格；点击日志摘要调用既有全文入口，展开层渲染真实日志阅读页。

### Requirement: 首页固定通知入口与未读徽标

#### Scenario: 右上固定并打开通知列表

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
- Assertion scope: 生产装配读取通知未读端点，铃铛进入通知列表，不调用旧任务探针。
- Coverage note: 固定安全区及四格不遮挡由页面截图/既有首页布局检查补充，未合并为单条端到端用例。

#### Scenario: 未读数量边界

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 0 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 100 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 128 preserves clickability and accessible actual count
- Assertion scope: 徽标0隐藏、100/128显示99+且保留实际数量语义，0时仍可点击，触控不少于48。
- Coverage note: 同文件参数循环另含1/99；已读历史列表由通知API默认ALL查询补充核对。

#### Scenario: 全部已读仍可查看历史

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 0 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 100 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 128 preserves clickability and accessible actual count
- Assertion scope: 徽标0隐藏、100/128显示99+且保留实际数量语义，0时仍可点击，触控不少于48。
- Coverage note: 同文件参数循环另含1/99；已读历史列表由通知API默认ALL查询补充核对。

### Requirement: 未读徽标来自本人收件关系并按生命周期刷新

#### Scenario: 别人处理不清除本人未读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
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
