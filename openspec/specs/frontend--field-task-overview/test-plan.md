# frontend--field-task-overview Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 视图页眉进入任务总表

#### Scenario: 从视图进入并返回

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_page_slots_api_injection_test.dart::FieldApp 把注入的真实适配器集交给生产路由页面
- Assertion scope: 从日历页眉点击「授权任务总表」进入同一总表，返回后 `FieldCalendarPage` 的 State 仍是进入前那一个，证明保留日历层级与日期，且不新增底部导航位。

### Requirement: 总表详情闭环

#### Scenario: 详情修改后返回

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::审核上下文组合筛选保持到后续页与详情返回，重置恢复初始范围
- Assertion scope: 点击任务名把该任务 id 交给详情回调，返回后再次以第 0 页读取，且仍带进入前的范围、事件类型、状态与关键词。

### Requirement: 状态标签并集筛选

#### Scenario: 关闭部分状态

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::状态多选并集，全灭不请求并提示，重新选中从第一页读
- Assertion scope: 熄灭进行中后，进行中记录不显示、其他已选状态的记录仍显示；仓储收到的状态集合等于当前选中集合。

#### Scenario: 全部熄灭与重新点亮

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::状态多选并集，全灭不请求并提示，重新选中从第一页读
- Assertion scope: 全灭时不新增请求、提示「请选择要展示的任务状态。」且无记录；重新点亮进行中后从第 0 页读取，请求只带进行中。

#### Scenario: 未知或空初始状态回退全选

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::pendingPreset_unknownStatusFallsBackToAll
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::pendingPreset_knownAndUnknown_keepsKnownOnly
- Assertion scope: 只有未知状态时首次读取不带 status 查询且五个状态全选；已知与未知混合时只保留已知状态、请求只带该状态，不发送空状态请求。

#### Scenario: 详情状态在读取后变化

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::详情状态与摘要不一致时按已选状态复核，不显示在错误筛选结果中
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::详情状态与摘要不一致时按所选状态复核，不放回错误筛选结果
- Assertion scope: 页面在仓储返回与已选状态不符的条目时不渲染该条，并在末页显示真实空态；适配层在摘要为待审核、详情为进行中时只返回仍为待审核的条目，`total`/`last` 保持服务端口径，未选择状态时不丢弃任务。

### Requirement: 任务列表精简呈现

#### Scenario: 打开任务列表

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::筛选行保持同一行，普通列表不提供扩大范围，可横滑访问时间与重置
- Assertion scope: 页眉为「任务列表」；普通入口正文有搜索、状态/事件类型/时间下拉、重置与五列数据表，没有范围下拉或「全部可见」文案；三个下拉 top 与 bottom 两两相等；滑到最右后重置进入可视范围；不显示已加载计数、冗余总数或左右滑动提示文案。

### Requirement: 任务列表关键词搜索

#### Scenario: 输入并修改关键词

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::关键词防抖、旧响应隔离、清空重查
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::多个状态以并集参数交给服务端分页，全灭不请求
- Assertion scope: 防抖 300ms 后提交 trim 关键词；旧请求迟到不覆盖新结果；分页与筛选继续使用同一关键词；适配器按 trim 后的关键词发请求。

#### Scenario: 清空搜索

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::关键词防抖、旧响应隔离、清空重查
- Assertion scope: 清空后以空关键词从第 0 页重新读取，不保留上次关键词。

### Requirement: 待审核入口复用任务总表并预选状态

#### Scenario: 从首页铃铛进入时只预选待审核

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::审核上下文预选请求状态并保留全部可见范围
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::首页读取本人未读数，铃铛打开通知列表而非任务总表
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::待审核入口以全部可见打开，不按我的任务收窄
- Assertion scope: 兼容上下文的请求仅含待审核、待关闭、mineOnly=false及分页参数，页面只选中两个请求状态并保留范围下拉；当前首页铃铛读取本人通知未读数并打开通知列表，不打开任务总表。
- Coverage note: 保留历史场景名，入口合同已明确为旧审核上下文兼容；当前铃铛由通知主规格约束。

#### Scenario: 日历入口仍默认全选

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::普通打开任务总表仍默认全选，不携带 status 查询
  - [X] pandora_actions/test/field/navigation/field_page_slots_api_injection_test.dart::FieldApp 把注入的真实适配器集交给生产路由页面
- Assertion scope: 普通打开时五个状态全选，请求带 `mineOnly=true`、不含 status 与 eventType 查询，页面没有范围下拉或「全部可见」文案。
- Coverage note: 返回用例选择周层级，核对 State、周起点和选中日期均保持。

#### Scenario: 预选状态不授予审核动作

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::bell_visibleButNotReviewable_doesNotGrantReviewActions
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::兼容审核上下文审核通过后返回总表移除记录并保留真实空态
- Assertion scope: 预选列表不出现「一键同意」「驳回」等审核控件，权限结论仍由详情与后端决定。

### Requirement: 预选状态下的空态、失败与返回

#### Scenario: 预选列表正常显示并可返回

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::pendingPreset_visibleList_returnsHome
- Assertion scope: 预选列表正常显示记录、搜索与状态下拉，页码从 0 开始；返回首页且不新增底部导航位。

#### Scenario: 状态变化后为空仍显示真实空态

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::兼容审核上下文审核通过后返回总表移除记录并保留真实空态
- Assertion scope: 审核完成返回后若已无可见审核队列任务，显示真实空态与刷新入口，不显示读取失败、不保留已审核记录、不自动改选其它状态。

#### Scenario: 读取失败与重试保留筛选

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::读取失败与空态区分，待审核重试保留条件
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::预选待审核后真实为空仍显示空态，失败可重试且保留筛选
- Assertion scope: 失败显示失败与重试、不显示空态；重试保留状态与范围并从第 0 页读取。

### Requirement: 搜索提示覆盖关联人扩展匹配

#### Scenario: 拼音或电话搜索

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::关键词防抖、旧响应隔离、清空重查
- Assertion scope: 关键词原样交给服务端从第一页读取，沿用当前状态与范围；不在客户端当前页过滤。
- Coverage note: 搜索框提示文案（姓名/账号/拼音/电话）未单独断言；扩展匹配本身由 `backend--task` 的拼音/电话用例覆盖。

### Requirement: 分类下拉组合筛选

#### Scenario: 组合条件与分页

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::审核上下文组合筛选保持到后续页与详情返回，重置恢复初始范围
- Assertion scope: 审核上下文选择全部可见 + 公司事件 + 部分状态 + 关键词时，后续页与详情返回仍传同一组条件，不在已加载页上伪筛选。

#### Scenario: 普通入口不能扩大范围

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通列表固定我的任务，事件类型从第一页读取且不提供扩大范围
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::筛选行保持同一行，普通列表不提供扩大范围，可横滑访问时间与重置
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::我的任务与事件类型参数交给服务端，默认 mineOnly=true
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 普通入口每次仓储调用都以 `OverviewScope.mine` 发起，页面没有范围下拉或「全部可见」选项；事件类型切换仍从第 0 页读取，服务端仍按 `mineOnly=true` 收窄。

#### Scenario: 业务时区与周月边界

- Test/check:
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::范围、事件类型与业务时区日期筛选完整传给服务端，支持跨月周界和重置
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::负偏移业务时区与跨年周界按配置换算
- Assertion scope: 今天/本周/本月生成闭区间起止并换算为 API 瞬时，终点为该业务日最后一毫秒；负偏移与跨年周界同样按配置业务时区计算。

#### Scenario: 重置条件

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::审核上下文组合筛选保持到后续页与详情返回，重置恢复初始范围
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通列表固定我的任务，事件类型从第一页读取且不提供扩大范围
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::重置筛选作废搜索中的旧响应且只读取第一页
- Assertion scope: 审核上下文重置后状态全选、范围恢复全部可见、事件类型全部、时间不限、关键词为空，取消待触发防抖并从第 0 页读取一次；普通入口重置后范围仍为我的任务、事件类型恢复全部类型。

### Requirement: 我的任务分页

#### Scenario: 默认只读我的任务

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通列表固定我的任务，事件类型从第一页读取且不提供扩大范围
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::我的任务与事件类型参数交给服务端，默认 mineOnly=true
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 首次加载范围为我、事件类型为全部；请求带 `mineOnly=true` 且不带 `eventType`；页面不提供范围放宽入口；服务端 SQL 不返回下级创建且我未参与的任务。

#### Scenario: 多页任务

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::分页失败重试原页，追加任务去重直至末页
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
- Assertion scope: 后续页沿用同一范围与事件类型，不重复追加，末页后不再显示加载更多；服务端分页与 total 使用同一状态/日期谓词。

#### Scenario: 读取失败与权限失效

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::读取失败与空态区分，待审核重试保留条件
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::无效分页不冒充空态，补充请求身份失效整页失败
- Assertion scope: 失败显示失败与重试、不显示空态；重试保留状态与范围并从第 0 页读取；无效分页与 401 都抛失败而非空集合，未在客户端补人或改参数扩大权限。

### Requirement: 飞书字段数据表

#### Scenario: 五列表头与字段映射

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::飞书五列表格：表头、字段映射与左右滑动，输出审核截图
  - [X] cd pandora_actions && flutter test --no-pub test/field/page_catalog/all_app_pages_capture.dart --plain-name "all production app pages light" --dart-define=APP_CAPTURE_OUT=.ci-artifacts/task-list-review
- Assertion scope: 表头依次为任务名称、截止日期、完成情况、进度备注、负责人；每行显示标签、`YYYY.MM.DD 周X` 日期、完整状态文字、详情正文与负责人姓名；进度备注最多两行且溢出省略；点击任务名触发详情回调；截图命令输出两张 390 宽评审图。
- Coverage note: 截图命令只产出评审图，不替代断言。

#### Scenario: 左右滑动访问负责人列

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::飞书五列表格：表头、字段映射与左右滑动，输出审核截图
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::窄屏下表格保持固定列宽并可横向滚动
- Assertion scope: 390 与 320 宽下列宽恒等于令牌总宽、无溢出异常；横滑后负责人表头与单元格进入可视范围，表头与数据行同步；不显示左右滑动提示。

#### Scenario: 完成情况显示真实状态

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::完成情况显示真实状态，待关闭不被显示为已完成
- Assertion scope: 五种状态分别显示完整文字，待审核与待关闭不显示为已完成，也不出现「已完成」二值文案。

#### Scenario: 补充信息失败与空值

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::补充信息失败保留名字和标签并明确提示
- Assertion scope: 详情读取失败时保留任务名与标签、提示补充信息读取失败、进度备注与负责人显示读取未完成；无正文显示未填写、无标签/无关联人显示未设置，失败不被当作未设置。

#### Scenario: 标签与负责人余量准确

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::标签与负责人余量准确显示 +n
- Assertion scope: 五个标签三个负责人显示前两个与 `+3`、`+1`，只有一个的条目显示全部且无余量提示，顺序不变。

### Requirement: 事件类型筛选

#### Scenario: 只看个人事件

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通列表固定我的任务，事件类型从第一页读取且不提供扩大范围
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::我的任务与事件类型参数交给服务端，默认 mineOnly=true
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 选择个人事件后仓储收到 `personal`、请求带 `eventType=PERSONAL` 且从第 0 页读取；服务端集合只含我创建的任务。

#### Scenario: 只看公司事件

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通列表固定我的任务，事件类型从第一页读取且不提供扩大范围
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::我的任务与事件类型参数交给服务端，默认 mineOnly=true
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 请求带 `eventType=COMPANY`；服务端在全部可见下含他人创建但未关联我的任务，在我的任务下只剩他人创建并关联我的任务。

#### Scenario: 与范围、状态、关键词组合

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::审核上下文组合筛选保持到后续页与详情返回，重置恢复初始范围
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyComposesWithOtherFiltersWithoutWideningScope
- Assertion scope: 页面每次仓储调用与后续页、详情返回都传同一组条件；服务端状态与我的任务在同一谓词内取交集。

#### Scenario: 重置恢复全部类型

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::审核上下文组合筛选保持到后续页与详情返回，重置恢复初始范围
- Assertion scope: 重置后事件类型恢复全部，并从第一页读取，不触发遗留防抖或接受旧响应。

### Requirement: 任务数据表视觉令牌

#### Scenario: 令牌变化一处生效

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::表头与数据行共用同一组列宽令牌
- Assertion scope: 五列宽度等于令牌值，表头与数据行逐列左边界对齐；表头底色等于令牌计算值且不等于行底色；行底色为低饱和叠加（非标签原色、亮度可读）；存在网格线；单元格最小高度生效。
- Coverage note: 「页面不出现第二套字面量」由表头与数据行都只遍历 `TaskTableColumn.values` 的结构保证，测试以列宽与左边界一致性间接验证。

#### Scenario: 状态胶囊复用

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::完成情况复用统一状态胶囊并显示完整状态名称
- Assertion scope: 每行完成情况使用统一 `TaskStatusChip`（密集字号档）并显示完整状态名称，1.6 倍字体下不溢出。
