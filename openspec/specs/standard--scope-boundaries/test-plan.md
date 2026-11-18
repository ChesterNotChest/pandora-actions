# standard--scope-boundaries Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 以信息汇总展示为主职责

#### Scenario: 主页呈现聚合信息

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart:60：`首页不再提供新建任务入口` 断言外壳注入创建回调也不出现新建入口
  - [X] pandora_actions/test/field/home/home_page_test.dart:129-154：`一格失败不阻塞另一格，重试只重读失败格`，两区内容来自注入的读取端口而非页面录入
  - [ ] 覆盖缺口：无断言首页信息必须“由既有任务与日志汇总而来”（数据来源口径），只验证了不提供录入入口。
- Assertion scope: 断言首页即使注入创建回调也不出现新建入口、两格内容全部来自注入的读取端口而非页面录入，且一格失败不阻塞另一格、重试只重读失败格；不校验数据是否汇总自既有任务与日志。

#### Scenario: 无数据时不阻塞

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart:118-127：`空摘要使用各自的空态说明` 断言无数据时给出「管理端还没有配置公司目标。」「今天和未来没有即将到期的任务。」
  - [X] pandora_actions/test/core/ui/paper_components_test.dart:276-308：空态只给说明与「暂无数据」，不出现「重新读取」或任何可见按钮
- Assertion scope: 空数据呈现空态文案而不引导先录入；没有断言“所有空态路径都不出现录入引导”的全覆盖。

### Requirement: 服务对象为内部人员

#### Scenario: 不存在对外自助入口

- Test/check:
  - [ ] 覆盖缺口：无检查遍历公开入口/契约断言不含注册、订购、试用流程；`scripts/ci/` 内检索不到 register/signup/自助注册相关门禁，`check_contract.py:49-52` 只做契约快照漂移比对。
- Assertion scope: 无可执行断言——唯一相关的 `check_contract.py:49-52` 契约快照门禁只断言导出契约与快照逐字一致，不含注册/订购/试用入口的存在性核对。

#### Scenario: 账号由内部建立

- Test/check:
  - [ ] 覆盖缺口：无测试或门禁断言账号开通只由具备管理权限的内部人员执行、本人不能自助注册。
- Assertion scope: 无可执行断言——仓库内没有测试或门禁触及账号开通路径，“开通只由有管理权限的内部人员执行、本人不能自助注册”完全未被核对。

### Requirement: AI 分析属于核心链路

#### Scenario: 由日志产生分析结果

- Test/check:
  - [ ] 覆盖缺口：无断言“分析结果与该用户日志内容相关”的测试或门禁；AI 能力目前只有规格与页面模块，未见结果相关性校验。
- Assertion scope: 无可执行断言——AI 分析当前只有规格与页面模块，没有任何校验把分析结果与该用户日志内容做相关性核对。

#### Scenario: 分析服务不可用

- Test/check:
  - [ ] 覆盖缺口：无测试断言外部分析服务不可用时允许直接失败、不提供降级路径。
- Assertion scope: 无可执行断言——没有用例模拟外部分析服务不可用，因此“允许直接失败、不提供降级路径”未被核对。

### Requirement: 只做任务的呈现与操作，不含流程执行

#### Scenario: 任务上级审核

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_models_test.dart:50：`待审核只由严格上级审核`
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart:374、395：`严格上级接受后进行中，并给出成功文字` / `严格上级驳回后转为已驳回，不显示完成时间`
  - [X] pandora_actions/test/field/task_detail/task_close_review_test.dart:29：`待验收仅上级可审核，通过关闭、驳回恢复进行中`
- Assertion scope: 创建后进入待审核并由有资格的上级接受/驳回有行为断言；未验证“需要审核的用户”这一前置条件本身。

#### Scenario: 审核不变成通用工作流

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_models_test.dart:144：`动作不跨状态出现（编辑不是审核，也不改写状态）`，审核动作集合按状态封闭
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart:413：`创建者看不到审核入口，状态之外不重复解释审核规则`
  - [ ] 覆盖缺口：无断言“不存在多级审批链、不存在其他对象的流程执行/逐级签核”。
- Assertion scope: 断言审核可用动作按状态封闭（编辑不等于审核且不改状态、动作不跨状态出现），创建者看不到审核入口且页面不重复解释审核规则；不检查是否存在多级审批链或其他对象的流程执行。

### Requirement: 排期只做呈现

#### Scenario: 按日期查看任务

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart:473：`同周 segment 按起始列 first-fit 到最多 3 lane，lane 内不重叠`，任务按日期列排布
  - [X] pandora_actions/test/field/calendar/calendar_week_grid_test.dart:1251-1292：`taskTint_consistentAcrossCalendarViews`，按日期在月/周/日视图间切换同一任务
- Assertion scope: 日期维度组织任务由日历分段与视图切换用例间接证明；未断言“日期是排期的唯一视图维度”这一整体结论。

#### Scenario: 排期中不能直接改期

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_move_integration_test.dart:13：`从月历拖动打开预填表单并提交`，排期上的改动走任务表单提交而非就地改期
  - [ ] 覆盖缺口：未断言排期视图不提供改期、调整、取消控件（现状只有“改动发生在任务表单”的正向用例）。
- Assertion scope: 断言拖动月历只打开预填任务表单、改期通过表单提交完成（正向路径）；“排期视图不存在改期/调整/取消控件”这一反向结论未被核对。

### Requirement: 不提供地点与地图能力

#### Scenario: 不存在地图与定位

- Test/check:
  - [ ] 覆盖缺口：无功能清单检查或测试断言不存在地图渲染、坐标展示、定位与路径导航。
- Assertion scope: 无可执行断言——没有功能清单检查或用例触及地图渲染、坐标展示、定位与路径导航，本场景零覆盖。

#### Scenario: 名称含「地图」的分析页面不属于本条的禁止范围

- Test/check:
  - [ ] 覆盖缺口：无针对「AI 地图」「数据地图」页面的职责断言（不含地理坐标/地图渲染）。
- Assertion scope: 无可执行断言——没有任何用例声明「AI 地图」「数据地图」页面的职责边界（不含地理坐标与地图渲染），豁免范围本身未被核对。

### Requirement: 只服务单个公司，但预留多公司的余地

#### Scenario: 当前不提供公司切换

- Test/check:
  - [ ] 覆盖缺口：无断言“任何界面都无公司/租户切换入口”的检查；员工端导航只断言固定五个入口与栏根，管理端外壳断言导航/账户区可见，均未覆盖租户切换。
- Assertion scope: 无可执行断言——现有导航与外壳用例只断言固定五个入口、栏根与导航/账户区可见，没有任何检查排除公司/租户切换入口。

#### Scenario: 数据模型留有位置

- Test/check:
  - [X] scripts/ci/check_contract.py:49-52：把导出 OpenAPI 与服务端、客户端两份版本化快照逐字比对，任何新增请求参数（含租户参数）都必须显式刷新快照才能通过
  - [ ] 覆盖缺口：无断言“当前不增加租户列/租户参数/切换入口”，也没有对“请求上下文可扩展租户事实”的结构性检查；契约门禁只保证变更是显式的，不保证方向。
- Assertion scope: 断言导出 OpenAPI 与服务端、客户端两份快照逐字一致，任何新增参数（含租户参数）都必须显式刷新快照才能通过；只保证变更显式，不断言当前没有租户列/参数。

### Requirement: 基于角色的权限管理

#### Scenario: 权限按角色判定

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart:354：`待审核任务的创建者不能审核：本地就拒绝，且不发请求`，按职位层级而非登录态放行
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart:898：`部门老总只读：没有增改入口，也没有拖动把手与叉号`
  - [ ] 覆盖缺口：无覆盖全部资源的角色-权限矩阵测试，仅验证任务审核与目标管理两处。
- Assertion scope: 断言权限按职位层级而非登录态判定——创建者本地即被拒且不发请求、部门老总在目标管理页只读且无增改入口/拖动把手/叉号；不覆盖全资源角色-权限矩阵。
