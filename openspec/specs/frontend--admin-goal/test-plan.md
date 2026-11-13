# frontend--admin-goal Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 页面提供展示配置与未结束池两个列区

#### Scenario: 两个列区可见

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::展示配置列区与标题为「目标池」的表格列区同时存在
  - [X] pandora_actions/test/admin/goal/admin_goal_visual_audit_test.dart::1493x722 light：目标页可点可读且无布局异常
- Assertion scope: 断言「公司十大目标」与「目标池」标题各一处、`configColumnKey`/`poolColumnKey` 两列区同时存在、页面不含「未结束」字样；审计用例额外断言两列区 top/bottom/height 一致。
- Coverage note: 标题与列区存在性双路径覆盖（假仓储 + 1493×722 真实渲染审计）。

#### Scenario: 未结束池不含已归档

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::已归档目标不出现在目标池
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::目标池不呈现已归档目标（即使上游混入）
- Assertion scope: 页面层断言进行中原文可见、已归档原文 `findsNothing`；控制器层断言上游混入 archived 记录后被过滤，池内只剩进行中目标。

#### Scenario: 字段与状态范围

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::目标池表格只呈现已确认字段与两态状态
  - [X] pandora_actions/test/admin/goal/goal_models_test.dart::只有进行中与已归档两个取值，且不是任务状态
- Assertion scope: 断言表头仅「目标原文/创建者/最近编辑时间/状态」，状态文本为「进行中」，并逐项断言「期限、紧急度、待审核、已驳回、已关闭、未结束」均不出现；模型层断言枚举只有两态。

### Requirement: 十大目标与目标池两栏等高对齐

#### Scenario: 两栏数据量不同

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::条目数明显不同时两栏仍上下对齐、等高
  - [X] pandora_actions/test/admin/goal/admin_goal_visual_audit_test.dart::1600x900 目标池十行与第十行归档操作不被底部遮挡
  - [X] pandora_actions/test/admin/goal/admin_goal_responsive_test.dart::1600×900、100%：保持等高并排双列
- Assertion scope: 9 条池 vs 2 条配置下断言两列 height 相等、top 相同且高度 > 300；审计用例断言十行池内容与末行归档按钮在视口内可命中、无溢出。

#### Scenario: 一栏为空或尚未读取成功

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::一栏为空、另一栏读取失败时仍等高
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::一栏加载中、另一栏已有内容时仍等高
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::空目标池也保持等高并呈现空态
- Assertion scope: 分别在配置失败+池有内容、池加载中+配置空态、双侧空态下断言两列 height 相等，且各自呈现「展示配置读取失败 / 正在读取 / 目标池为空」真实状态，不因失败收缩。

### Requirement: 页面文字只保留操作所需信息

#### Scenario: 只读用户

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::部门老总只读：没有增改入口，也没有拖动把手与叉号
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::常驻解释文字已移除：标题、字段、状态与动作足够
- Assertion scope: 断言「新建目标/归档/选择目标…/保存配置/撤销修改」与 `GoalDragHandle`、`GoalRemoveButton` 全部不存在，且不含「仅可查看」等权限长段；同时断言数据仍完整可见（池行与配置行都在）。

#### Scenario: 新建或选择表单

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::新建表单不再常驻说明，字段与错误足够
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::尝试选择第十一条时不被接受并给出上限说明
  - [ ] 覆盖缺口：选择器（`GoalPickerDialog`）未断言不出现「创建者记录/配置存储机制」类解释文案，仅新建对话框有此断言
- Assertion scope: 新建对话框内断言无「会自动记录」说明、无字段提示副文案，只有「目标原文」字段；上限用例断言选择器内显示「10/10」与「最多 10 条」提示。
- Coverage note: 选择器侧只覆盖「当前选择数量 + 上限提示」，缺「不解释存储机制」的负向断言。

### Requirement: 展示配置从进行中目标中显式选取并排序

#### Scenario: 选取与排序

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::选择器列出进行中目标，确认后写入草稿
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::目标池行的加入按钮把目标追加进草稿，已在名单中时不再重复
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::显式选取去重且同一目标只出现一次
- Assertion scope: 勾选后确认，断言配置行按所选出现、未选不出现、`saveConfigCalls == 0`（仅草稿）；追加用例断言保存结果顺序为 `['g1','g2']` 且计数「已选 2/10」不重复。

#### Scenario: 候选跨多页

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::候选超过一页时选择器读取余下分页，已选目标不被静默丢弃
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::选择器读取完全部分页，后页候选与已选目标都可保留
  - [X] pandora_actions/test/admin/goal/admin_goal_backend_flow_test.dart::目标管理真实适配器全流程：分页、冲突恢复、归档与返回
- Assertion scope: 25 条候选、已选在第 2 页（g25）时断言 `ongoingOffsets == [0,20]`、选择器内仍显示「已选 1/10」，加选后保存结果为 `['g25','g24']`；端到端用例对真实 HTTP 断言 `goalIds == [1,2,21]`。
- Coverage note: 剩余候选读取失败时的如实提示由 `GoalPickerDialog` 路径未单独覆盖（见缺口汇总）。

#### Scenario: 超过十条

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::尝试选择第十一条时不被接受并给出上限说明
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::超过十条不被接受，名单保持不变
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::已达十条时不再接受新增并给出原因
- Assertion scope: 已选 10 条时勾选第 11 条出现「最多 10 条」，确认后仍为「已选 10/10」；控制器断言 `configDraftIds` 长度与内容不变。

#### Scenario: 归档不自动补位

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::归档：确认后目标离开目标池并与展示配置一致生效
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::归档把状态变更与配置变更放在同一次提交，且不自动补位
  - [X] pandora_actions/test/admin/goal/goal_models_test.dart::移出后不会自动补入其它目标
- Assertion scope: 归档后断言池行与配置行均消失、归档请求携带的 `configIds` 为剩余项，且草稿/服务端名单不新增其它目标（保持相对顺序）。
- Coverage note: 未直接断言归档后「选择器候选」中不再出现该目标（仅经池列表移除间接体现）。

### Requirement: 十大目标编辑采用拖动把手与圆形叉号

#### Scenario: 管理员拖动展示顺序

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::按住把手拖动改变展示顺序（只改草稿，不立即保存）
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::已入选行左侧有三横线把手、右侧有圆形叉号，且没有上移/下移文字按钮
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::把手支持键盘与辅助技术的等价重排
- Assertion scope: 拖动 g3 后断言行序变化（g3 在 g1 之上）、`saveConfigCalls == 0` 且出现「有未保存的修改」；结构用例断言把手在左、叉号在右，「上移/下移」文字不存在；键盘用例断言 ArrowUp 重排生效。

#### Scenario: 圆形叉号只移出配置

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::圆形叉号只把目标移出配置：仍在目标池、不归档、不立即保存
  - [X] pandora_actions/test/admin/goal/goal_models_test.dart::移出后后续条目整体前移且不留空位
- Assertion scope: 点击 X 后断言该行离开配置、池行仍在、`archiveCalls == 0` 与 `saveConfigCalls == 0`、计数降为「已选 1/10」并标记未保存；模型层断言紧凑前移无空位。

#### Scenario: 无配置修改权限

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::部门老总只读：没有增改入口，也没有拖动把手与叉号
  - [X] pandora_actions/test/admin/goal/goal_models_test.dart::部门老总即使被上游误报可增改，也不呈现写能力
- Assertion scope: 即便注入 `canEdit: true` 的部门老总职位，页面仍不渲染把手/叉号/保存/选择入口；模型层断言写能力由职位裁剪而非上游布尔值决定。

### Requirement: 展示配置草稿保全与版本冲突恢复

#### Scenario: 保存期间冻结草稿

- Test/check:
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::保存期间不允许再改草稿，成功后不会吞掉后续修改
  - [ ] 覆盖缺口：widget 层未断言保存请求在途时拖动把手、叉号、「选择目标…」「保存配置」按钮均置灰不可用
- Assertion scope: 保存 gate 未完成时 `configWriteBusy == true`、`canMutateConfigDraft == false`，`removeFromConfig` 返回 false 且草稿不变；完成后草稿收敛为保存结果、`configDirty == false`。
- Coverage note: 冻结语义仅在控制器层验证，页面控件禁用态缺断言。

#### Scenario: 归档或刷新失败时保留草稿

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::归档时未保存草稿不被丢弃，只移除被归档目标
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::归档成功时保留未保存草稿，只移除被归档目标
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::刷新不覆盖未保存草稿，并如实提示配置已在别处更新
  - [X] pandora_actions/test/admin/goal/admin_goal_archive_page_test.dart::进入归档页再返回：目标页未保存草稿保留
- Assertion scope: 先移出 g2 形成脏草稿再归档 g1，断言草稿仅剩 g3、g2 未被服务端权威顺序覆盖、仍标「有未保存的修改」，保存结果 `['g3']`；刷新与导航返回用例断言草稿不丢。

#### Scenario: 版本冲突恢复

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::版本冲突后重新读取配置，草稿保留并可再次保存
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::版本冲突后重新读取配置可恢复，草稿保留且再次保存成功
  - [X] pandora_actions/test/admin/goal/lib/admin/features/goal 对应仓储层：pandora_actions/test/api_admin/goal/backend_goal_repository_test.dart::保存冲突后重新读取配置取得新 revision，再用新版本保存成功
- Assertion scope: conflict 后断言「保存失败」+「重新读取配置」出现、草稿保留；刷新取到新 version 后恢复动作消失、再次保存成功且用新 revision（非旧版本反复提交）。

### Requirement: 目标的创建编辑与归档动作可验收

#### Scenario: 管理员完成三个动作

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_backend_flow_test.dart::目标管理真实适配器全流程：分页、冲突恢复、归档与返回
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::新建目标：空白被本地拒绝，填写成功后出现在目标池
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::编辑目标原文使用既有原文预填，保存后行内更新
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::归档：确认后目标离开目标池并与展示配置一致生效
- Assertion scope: 端到端断言 `POST /api/goals`、`PUT /api/goals/100`、归档事务与归档页可见已归档目标；页面用例断言三动作分别落到仓储并更新行内容/状态。
- Coverage note: 「归档后状态为已归档」由 `goal_controller_test::归档成功后归档页数据源包含该目标` 断言 `status == archived` 补齐。

#### Scenario: 老总被拦截

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::部门老总只读：没有增改入口，也没有拖动把手与叉号
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::部门老总不发任何写请求，本地即拒绝
  - [X] pandora_actions/test/api_admin/goal/backend_goal_repository_test.dart::职位事实按服务端职位名映射：管理员可编辑，部门老总只读
  - [ ] 覆盖缺口：未断言服务端 403 拦截后记录不变的响应级用例
- Assertion scope: 页面无增改入口；控制器断言 `createGoal/updateGoalText/archiveGoal` 均返回 false 且 create/update/archive/saveConfig 调用数均为 0，草稿不变。

#### Scenario: 不引入审批

- Test/check:
  - [X] pandora_actions/test/admin/goal/goal_models_test.dart::只有进行中与已归档两个取值，且不是任务状态
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::归档成功后归档页数据源包含该目标
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::目标池表格只呈现已确认字段与两态状态
- Assertion scope: 归档一次写入即生效，断言目标状态直接为 `archived`，页面不出现「待审核/已驳回」等任务状态文本。

#### Scenario: 写入成功但重读失败

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::新建成功但列表重读失败：不谎称没保存，保留已确认目标
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::写入成功但目标池重读失败时保留已确认结果并如实提示
  - [X] pandora_actions/test/admin/goal/goal_controller_test.dart::归档成功但目标池重读失败时展示配置仍同步移除并如实提示
  - [X] pandora_actions/test/api_admin/goal/backend_goal_repository_test.dart::写入成功但创建者目录读取失败：四种写入都不误报失败
- Assertion scope: 断言无「创建未能完成」、`actionFailure == null`、池中保留已确认目标，并出现「修改已保存，但列表暂时无法刷新」+ `poolReconcileFailure` 文案；归档分支同时断言配置已同步移除。

### Requirement: 归档目标页只读可达且与编辑分离

#### Scenario: 进入归档页

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::页面上有进入独立归档目标页的入口
  - [X] pandora_actions/test/admin/goal/admin_goal_archive_page_test.dart::外壳未注入回调时，入口仍真实导航到归档目标页
  - [X] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart::只列已归档：进行中目标与模拟数据都不出现
- Assertion scope: 点击「查看归档目标」触发注入动作/真实压栈；归档页断言只渲染 `GoalArchiveRow` 一条已归档记录，进行中目标 `findsNothing`，且「共 1 条」计数只含已归档。

#### Scenario: 归档页无编辑与恢复

- Test/check:
  - [X] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart::只读页面不存在编辑、删除或恢复入口
  - [ ] 覆盖缺口：`expectNoWriteAffordance` 的具体覆盖面（编辑/删除/恢复三类控件的逐一断言与「恢复为进行中」文案负向断言）需在用例内补明确项
- Assertion scope: 两条归档行渲染后统一调用 `expectNoWriteAffordance(tester)`，断言页面不存在任何写入口。

## 缺口汇总

- 选择器表单：缺「不解释创建者记录/配置存储机制」的负向文案断言（仅新建对话框有）。
- 保存在于请求在途：缺 widget 层「拖动/叉号/选择/再次保存均不可用」的禁用态断言，当前只有控制器 `configWriteBusy`/`canMutateConfigDraft` 断言。
- 老总拦截：缺服务端 403 响应后记录不变的用例（现有为前端本地拒绝 + 职位映射只读）。
- 归档不自动补位：缺归档后「选择器候选不再出现该目标」的直接断言。
- 候选读取失败：缺「剩余候选读取失败如实提示、不得用不完整候选替换名单」的场景断言。
- 归档页只读：`expectNoWriteAffordance` 内部断言项需补齐编辑/删除/恢复三类控件的逐项校验。
