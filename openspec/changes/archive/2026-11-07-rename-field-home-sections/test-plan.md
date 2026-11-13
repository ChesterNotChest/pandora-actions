# Test Plan

<!-- Mapping only, not execution. [X] means the existing test was read and its declared
     assertions match; [ ] means unconfirmed or no adequate evidence. -->

## frontend--field-home

### Requirement: 公司十大任务展示本人即将到期任务

#### Scenario: 自动取今天与未来

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司重要事项先过滤进行中与非空今天/未来截止，再截取前十条
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司任务保留服务端顺序和截止日期字段
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::公司重要事项只保留进行中且截止今天/未来
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeOnlyKeepsInProgressAndOrdersByDeadline
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeFiltersAndSortsBeforeLimit
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserRepositoryContractTest.java::upcomingHomeQueriesFilterStatusBeforeOrderingByDeadline
- Assertion scope: 前端过滤非进行中、无截止和过期任务后从合法项取前十条，保持服务端顺序并保留 dueAt；服务端用例断言进行中任务的截止时间升序和过滤后取前十条，仓储契约用例直接断言 SQL 为 `ORDER BY t.effectiveEndTime ASC, t.id ASC`，覆盖同截止时间的 id 兜底。

#### Scenario: 仅进行中

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司重要事项先过滤进行中与非空今天/未来截止，再截取前十条
  - [X] pandora_actions/test/field/home/home_layout_smoke_test.dart::公司重要事项只保留进行中且截止今天/未来
- Assertion scope: 非进行中、无截止或过期项在十条截断前被过滤，closed-first 不占配额。

#### Scenario: 服务端排除无效项

- Test/check:
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
  - [X] pandora_actions/test/api_field/home_api_test.dart::权限失败映射为权限错误，不返回空结果
  - [X] pandora_actions/test/field/home/home_controller_test.dart::公司任务超过十条时只取前十条，不补位
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserServiceTest.java::upcomingHomeOnlyKeepsActiveAssignedAndViewableTasks
- Assertion scope: 前端走真实 `/api/tasks/assigned/upcoming-home` 并带 Bearer；403 映射 denied 而非空；controller 最多十项不补位；服务端排除未关联、失效关联、逻辑删除、无查看权限和昨日任务。

#### Scenario: 标题与数据同源

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区使用固定标题与左右位置，不出现旧四宫格标题
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
- Assertion scope: 首页右侧可见标题为 `任务看板`，仍从公司任务路径读取并映射字段，不请求个人任务或日志。
- Coverage note: 工作树中的主规格 `frontend--field-home` 已改为「任务看板」，与 delta/测试一致；该主规格同步尚未提交（`git status` 显示 modified）。另没有单条测试同时断言“标题绑定 companyTasks 数据源”，标题与数据路径分别覆盖。

### Requirement: 公司十大目标展示

#### Scenario: 按配置展示公司目标

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::目标只展示进行中配置，归档项移除且不补位
  - [X] pandora_actions/test/field/home/home_page_test.dart::空摘要使用各自的空态说明
  - [X] pandora_actions/test/field/home/home_page_test.dart::两区使用固定标题与左右位置，不出现旧四宫格标题
- Assertion scope: 顶部左侧显示进行中目标，归档项移除，后续前移，最多十条；空配置显示真实目标空态，不用其他板块补位。`两区使用固定标题...` 用例断言左侧可见标题为「事件纪」、右侧为「任务看板」及左右位置。
- Coverage note: delta 将可见左标题改为「事件纪」，主规格 `frontend--field-home` 已同步；Requirement 标题仍叫「公司十大目标展示」，这是需求名而非可见标题。

#### Scenario: 归档目标不补位

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::目标只展示进行中配置，归档项移除且不补位
- Assertion scope: 归档的 g2 被移除，g1/g3…前移，最终仍为 10 条进行中目标，不补入其他目标。

### Requirement: 顶部摘要密度与每日事项文本

#### Scenario: 参考摘要内几何与单行标题

- Test/check:
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 摘要卡内部几何与单行标题
- Assertion scope: 浅色 390×844 下分栏线 x≈190/top≈100/高≈94；左标题「事件纪」x≈32、17/600、高≈17、基线≈112；右标题「任务看板」x≈205、17/600、高≈24、基线≈112；目标框与任务框为 33 高、基线 170；左右标题、标题与预览框互不重叠；铃铛 48×48、中心 (350,39)。
- Coverage note: 测试名已从“双行”更新为“单行”，并用右标题渲染高度 24（单行行高）而非 `maxLines=1` 属性证明单行；未直接断言 `maxLines` 数值。工作树中的主规格 `frontend--field-home` 已同步「事件纪/任务看板」与单行基线，该同步尚未提交。

#### Scenario: 长内容不撑高顶部

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::长内容/加载/空/失败都不改变顶部摘要高度
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::长内容与加载态仍保持126高
  - [X] pandora_actions/test/field/home/home_density_test.dart::长公司任务标题最多两行并明确省略
  - [X] pandora_actions/test/field/home/home_density_test.dart::长目标与长任务自然换行，不破坏两区版式
- Assertion scope: 1.3 字号下基准/长文本/空/失败/加载的摘要高度与基准相差不超过 0.5；1.0 字号下长内容和加载态保持 126 高；长任务标题 `maxLines` 为 1 或 2 且省略；长目标/长任务存在且无异常。
- Coverage note: 没有在长内容、空态或失败态下直接断言两区坐标和每日事项卡 top 不变；1.0 字号没有覆盖空态/失败态的 126 绝对值。

#### Scenario: 溢出提示可展开

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::公司目标摘要显示准确+n并可进入对应展开页
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司重要事项超过首屏容量时摘要显示溢出提示，展开可滚动
  - [X] pandora_actions/test/api_field/home_api_test.dart::公司目标与公司重要事项使用真实路径和 Bearer 头读取
- Assertion scope: 目标 `+n` 等于总数减实际可见目标数并进入展开页；12 条任务时展开列表只显示 t10、不显示 t12；API 只请求 `/api/goals/home` 与 `/api/tasks/assigned/upcoming-home`，带 Bearer，不带分页参数。
- Coverage note: 任务 `+n` 的精确数值未断言；API 用例未直接断言服务端目标/任务查询上限为 10。

## frontend--field-navigation

### Requirement: 员工端底部导航

#### Scenario: 导航入口构成

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart::恰好五个入口，名称对应主页/视图/日志/AI 分析/我的
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart::五个入口在界面上都可点，且各自呈现自己的栏
- Assertion scope: `FieldTabRegistry.descriptors` 恰好 5 个，标签数组断言为 `首页`、`公司`、`日志`、`AI 分析`、`我的`；逐个点击呈现各自栏。
- Coverage note: 测试方法名仍写旧的「主页/视图」，实际断言已使用「首页/公司」；主规格 `frontend--field-navigation/spec.md` 已按 delta 同步为「首页/公司」。测试名本身是过期文本，不能作为旧标签仍生效的证据。
