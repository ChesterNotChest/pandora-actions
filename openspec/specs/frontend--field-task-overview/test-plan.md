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
- Assertion scope: 点击任务名把该任务 id 交给详情回调，返回后再次以第 0 页读取，且仍带进入前的范围、状态与关键词。

### Requirement: 状态标签并集筛选

#### Scenario: 关闭部分状态

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::状态多选并集，全灭不请求并提示，重新选中从第一页读
- Assertion scope: 熄灭进行中后，进行中记录不显示、其他已选状态的记录仍显示；仓储收到的状态集合等于当前选中集合。

#### Scenario: 连续切换多个状态

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::状态菜单连续切换保持展开，完成与点外部才收起
- Assertion scope: 连续切换三种状态时菜单不收起且即时传递新并集；点击完成或菜单外部才关闭。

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
- Assertion scope: 页眉为「任务列表」；普通入口正文有搜索、状态/时间下拉、重置与五列数据表，没有范围下拉或「全部可见」文案；筛选控件保持同一行；滑到最右后重置进入可视范围；不显示已加载计数、冗余总数或左右滑动提示文案。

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
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::pendingPreset_visibleList_returnsHome
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::关键词防抖、旧响应隔离、清空重查
  - [ ] pandora_actions/test/field/task_overview/task_overview_page_test.dart::拼音或电话关键词从第一页请求并保留状态分页（planned, 未创建）
- Assertion scope: 任务总表实际显示“搜索任务、关联人姓名/账号/拼音/电话”；现有测试用中文关键词验证 350ms 防抖、作用域保持 `mine`、旧请求不覆盖新结果、清空后重新请求。
- Coverage note: 现有测试没有单独覆盖拼音/电话输入，也没有断言关键词变化后请求页码为 0、分页状态与关键词共同保留；待创建的计划用例覆盖这两项。提示文案本身由 `pandora_actions/lib/field/features/task_overview/task_overview_page.dart:208` 实现，测试只覆盖渲染结果。

### Requirement: 分类下拉组合筛选

#### Scenario: 组合条件与分页

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::审核上下文组合筛选保持到后续页与详情返回，重置恢复初始范围
- Assertion scope: 审核上下文选择全部可见 + 部分状态 + 关键词时，后续页与详情返回仍传同一组条件，不在已加载页上伪筛选。

#### Scenario: 普通入口不能扩大范围

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通列表固定我的任务，不提供范围或事件类型分类切换
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::筛选行保持同一行，普通列表不提供扩大范围，可横滑访问时间与重置
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::范围映射 mineOnly，默认我的任务，不发送已删除的事件类型参数
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::mineOnlyFiltersInSql
- Assertion scope: 普通入口每次仓储调用都以 `OverviewScope.mine` 发起，页面没有范围下拉、「全部可见」选项或事件类型切换；服务端仍按 `mineOnly=true` 收窄。

#### Scenario: 业务时区与周月边界

- Test/check:
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::范围、状态、关键词与业务时区日期筛选完整传给服务端，支持跨月周界和重置
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::负偏移业务时区与跨年周界按配置换算
- Assertion scope: 今天/本周/本月生成闭区间起止并换算为 API 瞬时，终点为该业务日最后一毫秒；负偏移与跨年周界同样按配置业务时区计算。

#### Scenario: 重置条件

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::审核上下文组合筛选保持到后续页与详情返回，重置恢复初始范围
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::重置筛选作废搜索中的旧响应且只读取第一页
- Assertion scope: 审核上下文重置后状态全选、范围恢复全部可见、时间不限、关键词为空，取消待触发防抖并从第 0 页读取一次；普通入口重置后范围仍为我的任务、状态恢复全选。

### Requirement: 我的任务分页

#### Scenario: 默认只读我的任务

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通列表固定我的任务，不提供范围或事件类型分类切换
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::范围映射 mineOnly，默认我的任务，不发送已删除的事件类型参数
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::mineOnlyFiltersInSql
- Assertion scope: 默认请求 mineOnly=true；SQL 只保留当前负责人或有效关联人，排除仅历史创建人任务。

#### Scenario: 多页任务

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::分页失败重试原页，追加任务去重直至末页
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
- Assertion scope: 后续页沿用筛选，失败重试原页，追加去重至末页；SQL 的 count 与分页使用同一筛选。

#### Scenario: 读取失败与权限失效

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::读取失败与空态区分，待审核重试保留条件
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::人物筛选不保留被普通getter拒绝的归档或无权任务
- Assertion scope: 失败和空态分别显示；单项403/404不返回旧缓存条目，不调用归档 getter。

### Requirement: 飞书字段数据表

#### Scenario: 五列表头与字段映射

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::飞书五列表格：表头、字段映射与左右滑动，输出审核截图
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::表头与数据行共用同一组列宽令牌
  - [X] cd pandora_actions && flutter test --no-pub test/field/page_catalog/all_app_pages_capture.dart --plain-name "all production app pages light" --dart-define=APP_CAPTURE_OUT=.ci-artifacts/task-list-review
- Assertion scope: 五个表头各出现一次，旧字段「名字」「标签」「关联人」「紧急程度」不出现；两行日期均为 `2026.11.12 周四`；详情正文出现两次，首条进度文本 `maxLines=2` 且 `overflow=ellipsis`；当前负责人「设计组」出现，普通关联人「采购组」不作为负责人显示；点击任务名把 id `1` 交给详情回调；表格宽度等于 `TaskTableColumn.totalWidth` 且无异常。表格用例逐列断言表头与数据行左边界相同、单元格宽度等于列令牌；表头底色等于 `TaskTableSkin.headerFill`，行底色不等于标签原色且亮度大于 `0.6`，存在横向网格线，名称单元格高度不低于 `cellMinHeight`。
- Coverage note: 截图命令只产出 390 宽评审图，不替代上述断言。本场景未直接断言任务名称文本与完成情况文字；完成情况由「完成情况显示真实状态」用例覆盖，标签名称由「补充信息失败保留名字和标签并明确提示」的富文本断言覆盖，名称入口仅以 Key 点击和回调断言。

#### Scenario: 左右滑动访问负责人列

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::飞书五列表格：表头、字段映射与左右滑动，输出审核截图
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::窄屏下表格保持固定列宽并可横向滚动
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::窄屏放大字体不横向溢出，刷新旧响应和销毁后响应不回填
- Assertion scope: 390 宽下表宽等于令牌总宽；横滑前负责人「设计组」在 390 之外，横滑后其右边界不大于 390；页面不出现「左右滑动」提示。320 宽下令牌总宽大于 320，横滑前「负责人」表头右边界大于 320，横滑后表头与「林晓」右边界均不大于 320，且无异常。320 宽、1.6 倍字体下表宽仍等于令牌总宽且无异常。
- Coverage note: 1.6 倍字体用例未实际执行横滑；表头与数据行同步由二者处于同一 Table 和横向滚动容器、且横滑前后分别断言表头与负责人姓名进入视口间接覆盖，未比较两者位移差值。

#### Scenario: 完成情况显示真实状态

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::完成情况显示真实状态，待验收与已完成按任务区分
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::完成情况复用统一状态胶囊并显示完整状态名称
- Assertion scope: 页面为五种状态各渲染一条任务，`TaskStatusChip` 共 5 个，每个 `status.label` 出现一次，旧文案「已关闭」不出现；表格用例在 1.6 倍字体下同样得到 5 个胶囊、五种 `status.label` 各一次，首个胶囊 `dense=true`，且无异常。
- Coverage note: 未断言「未完成」不出现；`find.text(status.label)` 即使字形被省略或裁切也可能匹配，因此也未单独验证 1.6 倍字体下状态文字不截断。

#### Scenario: 补充信息失败与空值

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::补充信息失败保留名字和标签并明确提示
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::空标签不占位，负责人空值与详情失败保留，已有标签收紧
- Assertion scope: 详情失败行保留任务名，「补充信息读取失败」出现一次，「读取未完成」全局共两次。含「产品」的富文本出现一次。无正文显示「未填写」一次；无普通关联人仍保留单值负责人，不显示「未设置」。表格用例进一步断言：空标签任务的名称单元格内没有 `TagLabels` 且没有「未设置」，任务名顶部与单元格顶部差值等于 `cellPaddingV`，即不保留标签占位或标签区与任务名之间的间距；有标签行仍渲染 `TagLabels`，详情失败行仍提示失败与两次「读取未完成」，且无异常。
- Coverage note: 「读取未完成」只断言全局两次，未按进度备注/负责人单元格限定查找，列归属未验证。

#### Scenario: 标签余量与单一负责人

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::标签余量与负责人单值准确显示
- Assertion scope: 五个标签只显示前两个及 +3；另一条单标签无余量；当前负责人单值，三名普通关联人不作为多负责人显示。

#### Scenario: 标签紧凑展示

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::空标签不占位，负责人空值与详情失败保留，已有标签收紧
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::补充信息失败保留名字和标签并明确提示
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::标签余量与负责人单值准确显示
  - [X] pandora_actions/test/field/annotations/tag_labels_test.dart::默认标签保持原字号、内边距和间距
- Assertion scope: 表格内 `TagLabels.compact=true`，标签文字 `fontSize=12`、`height=1.3`，标签容器内边距为水平 6、垂直 1，单个标签区高度小于 24；有标签行仍渲染标签组件（共 2 个 `TagLabels`），含「产品」的标签富文本仍出现一次；5 个标签场景显示一个 `+3` 且第三至第五个标签不显示，负责人为单值。默认 `TagLabels` 仍保持 `Wrap.spacing=8`、`runSpacing=6`、`Text.style=null`、容器内边距水平 8、垂直 4、圆角 `AppRadius.chipBorder`、圆点大小 10，高度大于 24。
- Coverage note: 未断言标签胶囊实际背景色或边框色；名称由富文本「产品」断言覆盖，专用紧凑用例只按 `Text` 类型取样样式，未断言文本内容；余量由五标签 `+3` 及单标签无余量对照覆盖；紧凑 `4 / 2` 标签间距与圆角 `8` 未在任务表用例中断言；其他页面以共享组件的默认参数断言作为回归护栏，未逐页渲染首页、日历、日志与详情。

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

### Requirement: 置顶操作在表格左侧独立呈现

#### Scenario: 长短任务行与置顶对齐
- Test/check:
  - [X] E:/flutter/bin/flutter.bat test test/field/task_overview
- Assertion scope: 操作区在表格左侧且逐行对齐，名称格无按钮，五列表头、横滚和长文本布局保留。

#### Scenario: 置顶动作与忙碌态
- Test/check:
  - [X] E:/flutter/bin/flutter.bat test test/field/task_overview
- Assertion scope: 置顶回调对象正确，按钮不触发详情、保存中不重复调用，已置顶及无回调布局正确。

### Requirement: 横向筛选具有右侧提示

#### Scenario: 窄屏滚动与宽屏

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_personal_preferences_test.dart::filter overflow hint
- Assertion scope: 窄屏提示箭头透明、与滚动区隔离且对齐；点击可滚至尽头，宽屏或 resize 时正确隐藏。

### Requirement: 任务列表提供个人置顶

#### Scenario: 置顶取消与失败

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_personal_preferences_test.dart::pin save reload failure
- Assertion scope: 两个主题均覆盖置顶、取消、保存中防重、成功重读第一页和失败保留真实状态。

#### Scenario: 筛选与账号切换

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_personal_preferences_test.dart::pin stale context
- Assertion scope: 当前账号按最新筛选重读；切换仓储账号后旧写入与旧读取不刷新新账号或留下旧提示。

### Requirement: 归档任务不进入员工端总表

#### Scenario: 归档任务从总表消失

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通总表刷新遵守部门归档而团队停用不隐藏任务
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departmentArchiveClearsOrdersWithoutNotificationRefresh
- Assertion scope: 部门归档后普通集合刷新移除任务且 total 为0，无员工端归档 getter 或写入；真实 SQLite 命令验证归档排除边界。

#### Scenario: 团队停用不改变总表

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::普通总表刷新遵守部门归档而团队停用不隐藏任务
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureRestorePoolTeamDisableAndCompletedBoundary
- Assertion scope: 团队停用保持所属部门及任务；普通 getter 仍返回时总表保持原任务和状态。

#### Scenario: 旧链接不打开写入口

- Test/check:
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::人物筛选不保留被普通getter拒绝的归档或无权任务
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::任务详情 404 与权限失败映射为不同领域失败
- Assertion scope: 旧普通请求403/404按失败显示，列表不保留该任务，也不调用归档专用读取。

### Requirement: 创建人与当前负责人分别筛选

#### Scenario: 人物筛选入口与其它下拉一致

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::人物筛选复用下拉外观且保留选择、清空与请求
- Assertion scope: 创建人与负责人入口不包含 TextButton/PaperButton，均显示标签、当前值和向下箭头；文字样式、48dp 高度和表面装饰与状态下拉一致，语义为可点击按钮；点击仍打开人员选择器，选择后发送 creatorId，清空后恢复「不限」并以空条件重查。

#### Scenario: 两种人物条件组合及分页

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::创建人与负责人组合筛选沿用分页条件，返回详情和重置不丢失基线
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::创建人与负责人同时筛选且后续页沿用条件，不扩大我的任务范围
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::creatorAndResponsibleFiltersIntersectVisibleScope
- Assertion scope: 创建人和负责人独立选择且同时发送，后续页及详情返回沿用，重置清空；后端取两者与当前可见范围交集，不改任务。

#### Scenario: 无权或归档任务不因筛选出现

- Test/check:
  - [X] pandora_actions/test/api_field/task_overview_api_test.dart::人物筛选不保留被普通getter拒绝的归档或无权任务
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::identityFiltersDoNotGrantVisibility
- Assertion scope: 人物条件不扩大 mineOnly 或当前可见集合；拒绝单项不混入缓存、不调用归档 getter 或写入。
