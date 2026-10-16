# frontend--field-personal-top-tasks Specification

## Purpose

日志入口翻转的另一面为「个人十大任务」：本人从与本人有有效关联的任务中自选最多十条并持久保存展示顺序，标题可点击进入既有完整详情页；该面不承接全任务浏览、全任务过滤或任务创建，全任务浏览由视图页的月周日视图承接。

## Scope

- 规格类型：单页面（日志入口翻转的另一面）。
- 对应对象：员工端日志入口的「个人十大任务」面。
- 实现状态：规格已确认；当前 master 未实现业务页面。
- 迁移来源：由原 `frontend--field-task`（已随本次迁移退役，主规格不再保留）迁移而来。原能力的全任务列表职责不再保留：全任务浏览由 `frontend--field-calendar` 的月周日视图承接，完整任务详情由 `frontend--field-task-detail` 承接；原能力用过的 CodeArts 需求项由本规格复用，见文末关联区。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。页眉与可刷新数据区域 SHALL 同时遵循 `frontend--design-language` 的统一交互合同：不设置页眉刷新入口，刷新使用下拉手势，并保留本规格已确认的业务动作和布局。

## Requirements

### Requirement: 日志入口另一面为个人十大任务
日志入口翻转的另一面 SHALL 为「个人十大任务」面，SHALL NOT 恢复全任务列表、全任务过滤或任务创建入口。翻转控件与两面关系由 `frontend--field-navigation` 承载；全任务浏览 SHALL 由视图页的月周日视图承载。

#### Scenario: 翻转进入
- **WHEN** 用户点击日志入口右下角的翻转控件
- **THEN** 呈现个人十大任务面，其中不出现全任务列表、全任务过滤或创建入口

### Requirement: 从本人有效关联任务中选择
本人 SHALL 只能从与本人存在有效关联的任务中选择名单条目，SHALL NOT 以创建者身份替代关联资格。候选任务与详情查看 SHALL 复用 `backend--task` 与 `backend--task-user` 的既有查看权限合同，本规格不新增权限规则；候选读取 SHALL 按 `standard--api-read-pattern` 分页返回本人全部可查看关联任务，不因名单已满而截断。个人选择 SHALL 只修改本人关系行的展示顺序，SHALL NOT 要求本人拥有任务编辑或审核权限，也 SHALL NOT 绕过任务查看权限。

#### Scenario: 非关联任务不可选
- **WHEN** 本人创建了某任务但该任务未与本人建立关联
- **THEN** 该任务不进入候选，也不能被选入名单

#### Scenario: 无查看权限不入候选
- **WHEN** 本人与某任务存在关联，但不具备该任务的查看权限
- **THEN** 该任务不进入候选与名单

#### Scenario: 候选超过十条
- **WHEN** 本人有十五项可查看关联任务
- **THEN** 候选可分页取得全部任务，不被名单上限截断

#### Scenario: 普通员工无编辑权可选
- **WHEN** 普通员工选择本人有效关联且可查看的任务
- **THEN** 可以入选，不因缺少任务编辑权被拒

### Requirement: 名单最多十条
个人名单 SHALL 最多包含十条任务，每条任务 SHALL 只入选一次。超过十条的写入 SHALL 被拒绝，且不写入部分条目。该十条上限 SHALL 只作用于已入选名单，SHALL NOT 套用到候选读取，也 SHALL NOT 套用到日周月视图的任务浏览。

#### Scenario: 允许十条
- **WHEN** 本人选择十条有效关联任务
- **THEN** 名单保存这十条

#### Scenario: 拒绝第十一条
- **WHEN** 本人已选择十条后再次选择一条任务
- **THEN** 该次写入被拒绝，名单保持原十条不变

### Requirement: 名单与顺序持久保存
已保存的名单及其展示顺序 SHALL 持久保存。本人退出后再次进入，或在另一台设备以同一账号进入，SHALL 读到同一份名单与顺序。

#### Scenario: 退出再进
- **WHEN** 本人保存名单后退出并重新进入该面
- **THEN** 名单与顺序同保存时一致

#### Scenario: 更换设备
- **WHEN** 本人在另一台设备以同一账号进入该面
- **THEN** 读到同一份已保存的名单与顺序

### Requirement: 展示顺序由本人指定
名单展示顺序 SHALL 由本人的选择顺序或显式重排确定；SHALL NOT 恢复任务优先级字段，SHALL NOT 为排序新增独立任务属性。该顺序 SHALL 只作用于个人名单的展示，SHALL NOT 改写候选集合的既有查询排序。

#### Scenario: 按选择顺序
- **WHEN** 本人依次选择三项任务
- **THEN** 名单按本人的选择顺序展示

#### Scenario: 显式重排
- **WHEN** 本人调整名单顺序并保存
- **THEN** 新顺序被持久保存，并在再次进入时保持

### Requirement: 不足十条与空状态
有效选择不足十条时，名单 SHALL 只展示已有条目，SHALL NOT 用非关联任务补足，SHALL NOT 自动补位。尚无任何选择时 SHALL 呈现空状态，不伪造条目。

#### Scenario: 只有三条
- **WHEN** 本人只选择了三条任务
- **THEN** 名单展示这三条，不自动补入其它任务

#### Scenario: 空名单
- **WHEN** 本人尚未选择任何任务
- **THEN** 呈现空状态，不展示占位任务

### Requirement: 关联移除后不再展示
任务与本人的关联被移除后，该任务 SHALL 不再出现在名单中，其展示顺序条目 SHALL 一并清除。仅从名单取消展示 SHALL NOT 被视为取消业务关联，SHALL NOT 删除任务与本人的关联关系。

#### Scenario: 关联被移除
- **WHEN** 名单中某任务与本人的关联被移除
- **THEN** 该任务不再出现在名单中，也不残留展示顺序

#### Scenario: 仅取消展示
- **WHEN** 本人把某任务从名单中移除
- **THEN** 任务与本人的业务关联仍然存在，仍可作为后续候选

### Requirement: 已关闭任务不自动替换
名单中任务进入已关闭状态 SHALL NOT 触发自动替换、自动隐藏或自动补位；其是否可选与可展示 SHALL 按 `backend--task` 与 `backend--task-user` 的既有查看权限合同判定，本规格不新增状态筛选规则。

#### Scenario: 任务关闭
- **WHEN** 名单中某任务进入已关闭状态
- **THEN** 不自动换入其它任务，也不因此改写本人已保存的名单构成

### Requirement: 标题可进入既有详情页
名单条目 SHALL 展示任务标题，标题 SHALL 可点击进入该任务的既有完整详情页。该面 SHALL NOT 提供任务创建或全任务过滤入口，旧任务面的创建与全任务过滤职责迁往日周月视图及既有创建入口。

#### Scenario: 点击标题
- **WHEN** 本人点击名单中某任务的标题
- **THEN** 进入该任务的完整详情页

#### Scenario: 不承接创建与过滤
- **WHEN** 检查个人十大任务面可用的操作
- **THEN** 只有查看名单、选择与重排名单、进入详情，不出现全任务过滤或创建入口

### Requirement: 复用既有列表呈现
名单 SHALL 复用既有任务列表的紧凑呈现方式，SHALL NOT 新增与既有列表平行的第二套列表样式，也 SHALL NOT 新增既有列表没有的交互功能。

#### Scenario: 列表呈现
- **WHEN** 名单展示任务条目
- **THEN** 使用既有紧凑列表样式，不出现新增的列表功能

## 边界与依赖

- 翻转控件与两面关系归 `frontend--field-navigation`；日志面内容归 `frontend--field-journal`；全任务浏览归 `frontend--field-calendar` 的月周日视图；完整任务详情归 `frontend--field-task-detail`。
- 关联事实、关联资格与查看权限归 `backend--task-user` 与 `backend--task`。名单的入选与展示顺序由 `backend--task-user` 的「个人十大任务展示顺序存于任务—用户关系」与「个人名单写入只改本人展示顺序」承载；候选读取按 `standard--api-read-pattern` 分页。个人选择只改本人关系行的展示顺序，不要求任务编辑权，也不绕过查看权限。
- 与主页「个人关联任务展示前十条」的区别：主页左下自动按既有顺序取前十条，不由本人维护；本规格的名单由本人自选并持久保存，两者互不替代，也不互为默认值。
- 与「公司十大任务」的区别：公司十大任务由管理员或创始人从全公司范围设置，归 `frontend--admin-task` 与 `frontend--field-home`；本规格的个人名单不读取管理端设置，也不需要管理端权限。
- `backend--task-user` 的「本人关联任务查询最多返回十条」只约束主页自动前十条，不限制本规格的候选读取；候选按 `standard--api-read-pattern` 分页，本规格的名单顺序为本人个人的展示顺序，两者互不覆盖。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 任务 | Epic | [71163452 任务管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 标题可进入既有详情页、复用既有列表呈现（任务 段） |
| 任务 | Feature | [71163512 个人十大任务列表与任务详情](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163512) | 标题可进入既有详情页、复用既有列表呈现 |
| 任务 | Story | [71163514 展示个人十大任务列表并打开详情](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163514) | 标题可进入既有详情页、复用既有列表呈现 |
| 任务-用户关系 | Epic | [71163525 任务关联与个人任务名单](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525) | 日志入口另一面为个人十大任务、从本人有效关联任务中选择、名单最多十条、名单与顺序持久保存、展示顺序由本人指定、不足十条与空状态、关联移除后不再展示、已关闭任务不自动替换（任务-用户关系 段） |
| 任务-用户关系 | Feature | [71163547 本人关联任务与个人十大任务名单](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163547) | 日志入口另一面为个人十大任务、从本人有效关联任务中选择、名单最多十条、名单与顺序持久保存、展示顺序由本人指定、不足十条与空状态、关联移除后不再展示、已关闭任务不自动替换 |
| 任务-用户关系 | Story | [71163956 手选并排序个人十大任务](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163956) | 日志入口另一面为个人十大任务、从本人有效关联任务中选择、名单最多十条、名单与顺序持久保存、展示顺序由本人指定、不足十条与空状态、关联移除后不再展示、已关闭任务不自动替换 |
| 任务-用户关系 | Feature | [71163550 个人任务名单与详情页关联人展示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163550) | 从本人有效关联任务中选择 |
| 任务-用户关系 | Story | [71163551 校验个人任务名单的本人关联资格](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163551) | 从本人有效关联任务中选择 |
