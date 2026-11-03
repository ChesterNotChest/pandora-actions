# frontend--field-home Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 公司十大任务展示本人即将到期任务

#### Scenario: 自动取今天与未来

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司重要事项先过滤进行中与非空今天/未来截止，再截取前十条
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司任务保留服务端顺序和截止日期字段
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::公司重要事项只保留进行中且截止今天/未来
- Assertion scope: 过滤 closed/no-due/past 后从合法项取前十条，保持输入服务端顺序，不按客户端 due 重排；dueAt 字段正确保留；smoke 验证状态/截止过滤。
- Coverage note: 截止时间升序、同时间 id 升序属于服务端口径；前端测试只证明不重排服务端结果，没有客户端排序断言。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeOnlyKeepsActiveAssignedAndViewableTasks
- Assertion scope: 前端使用真实 `/api/tasks/assigned/upcoming-home` 和 Bearer，403 映射 denied 而非空；controller 最多十项不补位；后端测试排除未关联、失效关联、逻辑删除、无查看权限和昨日任务。
- Coverage note: 前端只对服务端返回集合做展示/截断，不复制后端 SQL 权限条件；服务端排除由 TaskUserServiceTest 证明，前后端分工明确。

#### Scenario: 标题与数据同源

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区使用固定标题与左右位置，不出现旧四宫格标题
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
- Assertion scope: 可见标题为「公司十大重要事项」；API 从公司任务路径读取并映射任务字段，未请求个人任务或日志。
- Coverage note: 没有单条测试同时断言「标题绑定 companyTasks 数据源」；标题和真实数据路径分别覆盖，标题与数据同源是组合结论。

### Requirement: 公司目标条目使用仅描边圆角框

#### Scenario: 长目标与放大字号

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::长内容/加载/空/失败都不改变顶部摘要高度
  - [X] pandora_actions/test/field/home/home_density_test.dart::公司目标摘要显示准确+n并可进入对应展开页
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开只描边完整换行且无编辑入口
- Assertion scope: 长文本/放大字号场景顶部高度稳定；目标 `+n` 按可见 tile 数精确；展开页长目标完整换行、只描边。

#### Scenario: 仅描边且无新入口

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开只描边完整换行且无编辑入口
- Assertion scope: 展开目标只描边无填充；无 InkWell/TextButton/IconButton/TextField，因此没有编辑、保存或单目标详情入口。

### Requirement: 首页固定通知入口与未读徽标

#### Scenario: 右上固定并打开通知列表

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::light主题滚动每日事项后铃铛固定不遮挡
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::dark主题滚动每日事项后铃铛固定不遮挡
- Assertion scope: 铃铛读取 `/api/notifications/unread-count`，点击进入通知列表而非任务总表；浅/深主题滚动每日事项后铃铛 rect 不变，不与公司卡或日历相交，触控至少 48×48。

#### Scenario: 未读数量边界

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 0 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 1 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 99 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 100 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 128 preserves clickability and accessible actual count
- Assertion scope: 0 不显示数字；1/99 显示原数；100/128 显示 99+；各计数语义仍报告真实未读数，铃铛可点击且触控 ≥48。

#### Scenario: 全部已读仍可查看历史

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_bell_test.dart::bell count 0 preserves clickability and accessible actual count
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::无未读时铃铛仍可进入通知历史或真实空态
- Assertion scope: 0 未读时铃铛仍启用，点击进入通知列表并显示「暂无通知」，不打开任务总表。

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

### Requirement: 首页公司摘要与每日事项分区

#### Scenario: 顶部与下方比例

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::顶部两区共享一个摘要条、等宽等高，日历占其余高度
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::顶部两区约占六分之一且下方每日事项占其余高度
- Assertion scope: 两区同顶、等宽等高；每日事项区域高度在顶部摘要 4~6 倍；smoke 直接断言顶部占比 closeTo(1/6)。

#### Scenario: 旧板块不再出现

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区使用固定标题与左右位置，不出现旧四宫格标题
  - [X] pandora_actions/test/field/home/home_svg2_test.dart::新首页不再渲染旧四区，保留两区摘要和每日事项
- Assertion scope: 首页只有公司目标/公司重要事项两区，固定标题和左右顺序；不出现个人十大任务、今天的日志、公司十大任务或旧四宫格；每日事项仍在。

### Requirement: 公司十大目标展示

#### Scenario: 按配置展示公司目标

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::目标只展示进行中配置，归档项移除且不补位
  - [X] pandora_actions/test/field/home/home_page_test.dart::空摘要使用各自的空态说明
- Assertion scope: 进行中目标保留，归档目标移除，后续前移，最多十条；空配置显示真实目标空态和任务空态，不用其他板块补位。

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
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开只描边完整换行且无编辑入口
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

#### Scenario: 长内容不撑高顶部

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::长内容/加载/空/失败都不改变顶部摘要高度
  - [X] pandora_actions/test/field/home/home_density_test.dart::长公司任务标题最多两行并明确省略
- Assertion scope: 基准/长文本/空/失败/加载五种状态的顶部摘要高度一致；长公司任务标题实际 1~2 行以内且使用 ellipsis。

#### Scenario: 溢出提示可展开

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::公司目标摘要显示准确+n并可进入对应展开页
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司重要事项超过首屏容量时摘要显示溢出提示，展开可滚动
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
- Assertion scope: 10 条目标时 `+n` 精确等于 10-实际可见目标数，点击进入展开页；12 条任务时展开只显示前 10 条（t10 在、t12 不在）且无异常；真实 API 仅请求 `/api/goals/home` 与 `/api/tasks/assigned/upcoming-home`，完整 query 为空，无 page/size/limit/offset，不扫描任务全量。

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

#### Scenario: 共享任务加号不出现

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页无页眉，通知从安全区下开始且不遮挡两区
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页不再提供新建任务入口
  - [X] pandora_actions/test/field/home/home_top_action_test.dart::顶部留白点击不触发新建任务
- Assertion scope: 首页无 PageHeader；通知铃铛从安全区下开始且不遮挡两区、触控 ≥48；首页无「新建任务」tooltip 或 add icon；注入 `openTaskCreate` 后点击顶部留白仍不触发新建。

#### Scenario: 每日事项入口可实际使用

- Test/check:
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::首页点击每日事项加号打开新建
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::新建每日事项表单只有内容与日期并POST目标日零点
- Assertion scope: 首页每日事项加号打开每日事项新建表单；表单只有内容/日期，保存通过 DailyPlansRepository POST 每日事项并成功后关闭。
- Coverage note: 没有断言共享任务创建回调未被调用的 spy；当前只证明入口打开每日事项表单且保存走每日事项仓储，不声称直接验证了共享任务回调为零。
