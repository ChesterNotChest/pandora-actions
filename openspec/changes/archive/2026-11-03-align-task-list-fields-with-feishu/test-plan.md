# Test Plan

## backend--task

### Requirement: 任务集合读取支持我的任务与事件类型过滤

#### Scenario: 我的任务只含我创建或我关联

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyAndEventTypeNarrowTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 内存假仓储与真实 SQLite JPQL 都确认 `mineOnly=true` 返回我创建与我有效关联的并集（含「我创建但未关联我」「他人创建但关联我」），未关联我且非我创建的任务不出现，失效关联不计入；SQLite 用例另外断言 `total` 与取页同源，服务层用例断言组合条件下的 `total`。

#### Scenario: 事件类型按查看者派生

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyAndEventTypeNarrowTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: `eventType=PERSONAL` 集合只含我创建的任务；`eventType=COMPANY` 在「全部可见」下含他人创建但未关联我的任务，在「我的任务」下只剩他人创建并关联我的任务；同一任务的筛选结果与 `TaskSummaryResponse.source` 判定一致，SQL 中按 `creatorId` 派生且不新增存储列。

#### Scenario: 我的任务与事件类型组合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyAndEventTypeNarrowTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: `mineOnly=true` 与 `eventType=COMPANY` 同时给出时只返回他人创建且有效关联我的任务，我创建但未关联我的任务被排除；两个条件在同一谓词内 AND。

#### Scenario: 组合条件与总数同源

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyComposesWithOtherFiltersWithoutWideningScope
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::allSummaryQueriesCarryMineAndEventTypeFragments
- Assertion scope: 状态边界仍与 `mineOnly` 取交集（已关闭的我的任务在只选进行中时不出现），`total` 等于同谓词条数；契约反射逐条检查四条摘要查询的 value 与 countQuery 都含我的任务与事件类型片段，并确认关键词、日期、逻辑删除条件与三个排序键未被改动。

#### Scenario: 未知事件类型被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::unknownEventTypeIsValidationFailure
- Assertion scope: 请求 `eventType=TEAM` 返回 400、`VALIDATION_FAILED`，错误字段集包含 `eventType`，服务层未被调用。

#### Scenario: 不提供参数时行为不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listDefaultsMineOnlyAndEventType
  - [X] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listPassesKeywordAndRangeToService
  - [X] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::associatedUserAndAssociatedOnlyConflict
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyAndEventTypeNarrowTheCollection
  - [X] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::allSummaryQueriesCarryMineAndEventTypeFragments
  - [ ] python scripts/ci/check_contract.py
- Assertion scope: 控制器把缺省 `mineOnly=false`、`eventType=null` 交给服务层；既有 `associatedOnly`、关键词与日期参数仍原样转发；`associatedUserId` 与 `associatedOnly=true` 的冲突仍是带两个字段的 400；不传新参数时集合总数保持既有可见范围；四条查询中的新片段默认恒真；契约快照与生成客户端同实现一致。
- Coverage note: 契约命令由 CI `contract` 门禁执行，计划阶段未运行；结果只写入验证记录，不写进本文件。

## frontend--field-task-overview

### Requirement: 我的任务分页

#### Scenario: 默认只读我的任务

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::默认我的任务，切换范围与事件类型从第一页读取
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::我的任务与事件类型参数交给服务端，默认 mineOnly=true
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 页面首次加载的仓储调用为 `OverviewScope.mine`、事件类型为全部；接口请求带 `mineOnly=true` 且不带 `eventType`；服务端 SQLite 用例确认这样的请求不再返回下级创建且我未参与的任务。
- Coverage note: 页面用例断言请求契约与页面渲染，集合成员过滤由服务端 SQLite 用例断言，二者合起来覆盖「只读我的任务」。

#### Scenario: 多页任务

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::分页失败重试原页，追加任务去重直至末页
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
- Assertion scope: 页面后续页沿用同一范围与事件类型且不重复追加，末页后不再显示加载更多；服务端用例断言分页与 `total` 使用同一状态/日期谓词，不会因先取回再筛而偏移。

#### Scenario: 读取失败与权限失效

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::读取失败与空态区分，待审核重试保留条件
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::无效分页不冒充空态，补充请求身份失效整页失败
- Assertion scope: 失败显示失败文案与重试入口、不显示空态；重试保留状态与范围并从第 0 页读取；接口层确认无效分页与 401 都抛出失败而不是返回空集合，也没有通过客户端补人或改参数扩大权限。

### Requirement: 飞书字段数据表

#### Scenario: 五列表头与字段映射

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::飞书五列表格：表头、字段映射与左右滑动，输出审核截图
  - [X] cd pandora_actions && flutter test --no-pub test/field/page_catalog/all_app_pages_capture.dart --plain-name "all production app pages light" --dart-define=APP_CAPTURE_OUT=.ci-artifacts/task-list-review
- Assertion scope: 表头依次为任务名称、截止日期、完成情况、进度备注、负责人（无标签/关联人/紧急程度表头）；每行显示标签、`YYYY.MM.DD 周X` 日期、完整状态文字、详情正文与负责人姓名；进度备注文本最多两行且溢出为省略号；点击任务名触发详情回调；截图命令输出 `17-task-overview-light.png` 与 `18-pending-reviews-light.png`，可核对五列表格、状态胶囊、两行进度备注与筛选行。
- Coverage note: 截图命令只产出评审图，不替代上面的断言。

#### Scenario: 左右滑动访问负责人列

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::飞书五列表格：表头、字段映射与左右滑动，输出审核截图
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::窄屏下表格保持固定列宽并可横向滚动
- Assertion scope: 390 与 320 宽下表格内容宽恒等于令牌总宽、无溢出异常；横向拖动后负责人表头与单元格右边界进入可视范围；表头与数据行同步移动；页面不显示「左右滑动」提示文字。

#### Scenario: 完成情况显示真实状态

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::完成情况显示真实状态，待关闭不被显示为已完成
- Assertion scope: 五种状态分别显示「待审核/已驳回/进行中/待关闭/已关闭」完整文字，待关闭与待审核不显示为已完成，也不出现「已完成」二值文案。

#### Scenario: 补充信息失败与空值

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::补充信息失败保留名字和标签并明确提示
- Assertion scope: 详情读取失败时任务名与标签仍在、提示补充信息读取失败、进度备注与负责人列显示读取未完成；同一用例的另一条目没有正文、标签与负责人，分别显示未填写与未设置，证明失败不被当作未设置。

#### Scenario: 标签与负责人余量准确

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::标签与负责人余量准确显示 +n
- Assertion scope: 五个标签三个负责人显示前两个与 `+3`、`+1`，只有一个的条目显示全部且无余量提示，顺序不变。

### Requirement: 事件类型筛选

#### Scenario: 只看个人事件

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::默认我的任务，切换范围与事件类型从第一页读取
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::我的任务与事件类型参数交给服务端，默认 mineOnly=true
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 选择个人事件后仓储收到 `OverviewEventType.personal`、接口带 `eventType=PERSONAL` 且页码回到 0；服务端集合只含我创建的任务。
- Coverage note: 列表成员判定以服务端用例为准；页面用例断言选择后发出的参数与首屏重读，不重复构造服务端集合。

#### Scenario: 只看公司事件

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::默认我的任务，切换范围与事件类型从第一页读取
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::我的任务与事件类型参数交给服务端，默认 mineOnly=true
  - [X] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyAndEventTypeFilterInSql
- Assertion scope: 选择公司事件后接口带 `eventType=COMPANY`；服务端集合只含他人创建的任务（全部可见下不要求关联我），与我的任务同时给出时只保留他人创建并关联我的任务。

#### Scenario: 与范围、状态、关键词组合

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::组合筛选保持到后续页与详情返回，重置恢复默认条件
  - [X] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyComposesWithOtherFiltersWithoutWideningScope
- Assertion scope: 全部可见 + 公司事件 + 部分状态 + 关键词时，页面每次仓储调用与后续页、详情返回都传同一组条件，不在已加载页上伪筛选；服务端用例确认状态与我的任务在同一谓词内取交集。

#### Scenario: 重置恢复全部类型

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::组合筛选保持到后续页与详情返回，重置恢复默认条件
- Assertion scope: 重置后状态全选、范围我的任务、事件类型全部、时间不限、关键词为空，并取消待触发防抖、作废旧响应。

### Requirement: 任务数据表视觉令牌

#### Scenario: 令牌变化一处生效

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::表头与数据行共用同一组列宽令牌
- Assertion scope: 五列的宽度分别等于令牌值，表头与数据行逐列左边界对齐；表头行使用令牌底色且不等于行底色；数据行底色为低饱和叠加（不直接铺标签原色，亮度仍可读）；行与行之间有网格线；单元格内容高度不低令牌最小高度。
- Coverage note: 「页面不得出现第二套字面量」由结构保证——表头与数据行都只遍历 `TaskTableColumn.values`，测试以列宽与左边界一致性间接验证，没有单独的源码扫描检查。

#### Scenario: 状态胶囊复用

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::完成情况复用统一状态胶囊并显示完整状态名称
- Assertion scope: 每行完成情况列渲染统一 `TaskStatusChip`，带状态文字且使用密集字号档；放大字体 1.6 倍时状态文字完整可见、无溢出异常；颜色不单独承担含义的约束由统一胶囊本身保证。

### Requirement: 状态标签并集筛选

#### Scenario: 关闭部分状态

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::状态多选并集，全灭不请求并提示，重新选中从第一页读
- Assertion scope: 熄灭进行中后，进行中任务不显示、其余已选状态的任务仍显示；仓储每次收到当前已选状态集合。

#### Scenario: 全部熄灭与重新点亮

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::状态多选并集，全灭不请求并提示，重新选中从第一页读
- Assertion scope: 全灭时不发起新请求、提示选择状态且无任务记录；重新点亮后从第 0 页读取、请求只带该状态、记录重新显示。

#### Scenario: 未知或空初始状态回退全选

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::pendingPreset_unknownStatusFallsBackToAll
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::pendingPreset_knownAndUnknown_keepsKnownOnly
- Assertion scope: 只有未知状态时首次读取不带 status 查询且五个状态全选；已知与未知混合时只保留已知状态，请求只带该状态、`mineOnly` 仍为默认值，不发送空状态请求也不改变授权集合。

### Requirement: 任务列表精简呈现

#### Scenario: 打开任务列表

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::筛选行保持同一行，可横向滑动访问事件类型、时间与重置
- Assertion scope: 页眉为「任务列表」；正文有搜索、状态/范围/事件类型/时间下拉、重置与五列数据表；四个下拉的 top 与 bottom 两两相等（同一行），拖动筛选行后重置进入可视范围；页面不显示已加载计数、冗余总数或左右滑动提示文案。

### Requirement: 分类下拉组合筛选

#### Scenario: 组合条件与分页

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::组合筛选保持到后续页与详情返回，重置恢复默认条件
- Assertion scope: 范围、事件类型、状态、关键词同时生效时仓储每次调用收到同一组条件，后续页与详情返回不丢条件，且不在已加载页上筛选。

#### Scenario: 业务时区与周月边界

- Test/check:
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::范围、事件类型与业务时区日期筛选完整传给服务端，支持跨月周界和重置
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::负偏移业务时区与跨年周界按配置换算
- Assertion scope: 今天/本周/本月分别生成当日至当日、周一至周日、首日至末日的闭区间起止并换算为 API 瞬时（终点为该业务日最后一毫秒），负偏移与跨年周界同样按配置业务时区计算。

#### Scenario: 重置条件

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::组合筛选保持到后续页与详情返回，重置恢复默认条件
- Assertion scope: 重置清空关键词、恢复默认范围、全部事件类型与不限时间，触发一次第 0 页读取且无遗留防抖请求。

### Requirement: 待审核入口复用任务总表并预选状态

#### Scenario: 从首页铃铛进入时只预选待审核

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::授权总数>0：轻量探针启用铃铛，进入总表预选审核队列
- Assertion scope: 铃铛进入后列表请求只带「待审核」与「待关闭」两个状态、`mineOnly=false`（全部可见），不携带 `associatedOnly`、关键词、日期与事件类型；页面上的状态选择只有这两项被选中。
- Coverage note: 场景名沿用主规格的「只预选待审核」，内容按 `frontend--field-home` 既有审核队列口径同时预选待关闭。

#### Scenario: 日历入口仍默认全选

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::普通打开任务总表仍默认全选，不携带 status 查询
- Assertion scope: 普通打开时五个状态全选，请求带 `mineOnly=true`、不含 status 与 eventType 查询。
- Coverage note: 同场景 THEN 的「返回保留进入前的日历层级与日期」属于既有根路由栈行为，本变更未改入口与返回实现；本次未新增日历往返用例，仅由 `pandora_actions/test/field/navigation/field_page_slots_api_injection_test.dart::FieldApp 把注入的真实适配器集交给生产路由页面` 间接覆盖入口仍走同一页面。

#### Scenario: 预选状态不授予审核动作

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::bell_visibleButNotReviewable_doesNotGrantReviewActions
- Assertion scope: 预选列表不出现同意/驳回等审核控件，权限结论仍由详情与后端决定。
