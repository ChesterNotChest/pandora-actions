# frontend--field-home Specification

## Purpose

员工端主页保持公司目标、公司任务、个人关联任务和近期日志四宫格。各板块的数据口径保留：左上与右上读取管理端配置，左下由系统自动按 `backend--task` 的查询排序取前十条，不由本人选择或维护；允许任务在当前文档与布局内就地展开、日志只读全文阅读，不允许主页编辑。

## Scope

- 规格类型：单页面。
- 对应对象：员工端首页（公司目标、公司任务、个人关联任务、本人近期日志四宫格）。
- 实现状态：规格已确认；当前 master 仅有占位页。

## Requirements

### Requirement: 主页四格固定标题与位置
主页 SHALL 保持四宫格，使用下表大标题与位置，SHALL NOT 沿用旧的来源、优先级或重要紧急标题。

| 位置 | 大标题 | 内容 |
|---|---|---|
| 左上 | 公司十大目标 | 管理端设置的公司目标 |
| 右上 | 公司十大任务 | 管理端设置的公司任务 |
| 左下 | 与自己有关联的任务 | 关联当前用户的任务前十条 |
| 右下 | 最近十天的日志 | 本人近十个自然日的日志 |

目标区域 SHALL 读取 `backend--goal` 中由管理员或创始人手动选定的最多十条进行中目标，按配置顺序呈现；SHALL NOT 用任务、日志或假数据代替目标。目标被归档、删除或移出配置后 SHALL 从列表移除，其后条目整体前移且不自动选择新目标补足。

#### Scenario: 四格标题
- **WHEN** 用户进入主页
- **THEN** 四格使用上述大标题及位置，不出现旧的来源与优先级分区标题

#### Scenario: 按设置展示公司目标
- **WHEN** 管理端配置了一组可用公司目标
- **THEN** 左上按配置顺序展示最多十条；没有配置时显示真实空态，不展示替代或模拟目标

### Requirement: 公司十大任务读取管理端设置
右上 SHALL 展示管理端从全公司范围手动选定的最多十条任务，按管理端指定的顺序和显示设置呈现摘要，SHALL NOT 自动取当前用户收到的任务前十条。

已关闭任务在显示开关开启时 SHALL 保留并如实展示状态；删除或移出配置的任务 SHALL 从列表移除，其后条目保持相对顺序并整体前移，不留中间空位且不自动选择新任务补足。员工 SHALL 无需也 SHALL NOT 在主页维护这份名单。

#### Scenario: 按设置展示
- **WHEN** 管理端选定并排列一组公司任务
- **THEN** 右上展示该组任务，最多十条，顺序与显示设置来源于管理端

#### Scenario: 不按个人收到的任务替换
- **WHEN** 当前用户收到的任务与管理端选定名单不同
- **THEN** 右上仍按管理端的公司任务设置展示，不改为个人收到任务的列表

### Requirement: 个人关联任务展示前十条
左下 SHALL 从与当前用户有关联的任务中**自动**取前十条：关联判定引用 `backend--task-user`，排序引用 `backend--task` 的任务查询排序（依次为进行中先于已关闭、结束时间近者先、创建时间新者先、任务 id 兜底）。本规格 SHALL NOT 重复定义比较键，SHALL NOT 使用优先级或紧急程度作为比较键，也 SHALL NOT 为排序新增任务字段。不足十条时展示已有条目，SHALL NOT 用无关联任务补足。

该列表 SHALL 由系统自动产生，SHALL NOT 由本人在主页选择或维护，也 SHALL NOT 与 `frontend--field-personal-top-tasks` 的个人名单互相代替或互为默认值。

#### Scenario: 关联任务超过十条
- **WHEN** 当前用户的关联任务超过十条
- **THEN** 左下只展示按 `backend--task` 排序后的前十条

#### Scenario: 关联任务不足十条
- **WHEN** 当前用户只有三条关联任务
- **THEN** 左下展示这三条，不从其他用户的任务补足

#### Scenario: 不由本人维护
- **WHEN** 用户在个人十大任务面选择了另一份名单
- **THEN** 左下仍按系统排序展示本人的关联任务前十条，不改为该名单

### Requirement: 本人日志展示近十个自然日
右下 SHALL 展示当前用户最近十个自然日的个人日志，日期范围为今天及之前九天，包含今天，按日期从近到远排列。无日志的日期 SHALL 跳过，SHALL NOT 向更早日期取记录补足十条。数据 SHALL 来自本人既有日志，不是程序运行日志。

#### Scenario: 日期范围与顺序
- **WHEN** 当前用户在近十个自然日内有多条日志
- **THEN** 仅展示该日期范围内本人的日志，并按日期倒序排列

#### Scenario: 缺失日期不补足
- **WHEN** 近十个自然日内只有四天有日志，但更早日期仍有日志
- **THEN** 右下只展示这四天的日志，不展示更早记录补足十条

### Requirement: 主页只读，任务可就地展开
主页 SHALL NOT 允许直接修改板块中的任务。每个任务 SHALL 可以就地展开，展示该任务的详情。

展开 SHALL **以该任务所在的那一行为起点，在当前文档与布局中铺开**，收起时回到该行。它 SHALL NOT 是弹窗：SHALL NOT 使用全屏阻断遮罩，SHALL NOT 夺取模态焦点，SHALL NOT 拦截背后的板块与控件。

展开期间主页其余控件 SHALL 仍可被操作：点击背景中的控件 SHALL 落到该控件上，SHALL NOT 只触发收起。

若展开的内容包含文本输入，SHALL 允许用户自然地把焦点移入输入框；本条 SHALL NOT 被读成「一概不改变焦点」。

收起 SHALL 有清晰的收起入口（该行自身或一个明确的收起控件），点击后回到四格列表的原位置，不遗留遮罩或常驻图层。

> 需求方原话：「以某条内容为起点，在高层图层逐步铺满屏幕的形式，但是不是真弹窗，交互还是点击收起。」原实现以高层图层铺满屏幕并覆盖全屏遮罩，与「不阻断其余界面」相矛盾，故按本条改为在当前文档与布局内铺开、不阻断其余控件，并把收起入口写清楚。

#### Scenario: 主页上不可编辑
- **WHEN** 用户尝试在主页直接修改某个任务
- **THEN** 主页不提供该编辑能力

#### Scenario: 展开任务
- **WHEN** 用户点击某个任务
- **THEN** 自该行起在当前文档与布局中铺开，展示任务详情

#### Scenario: 不是阻断式弹窗
- **WHEN** 任务处于展开态
- **THEN** 没有覆盖全屏并拦截输入的遮罩，也没有夺取模态焦点的弹窗

#### Scenario: 背后控件仍可操作
- **WHEN** 任务处于展开态时用户点击背后的某个主页控件
- **THEN** 该次点击落到那个控件上，而不是只把展开收起

#### Scenario: 输入可自然聚焦
- **WHEN** 展开的内容里有文本输入
- **THEN** 用户可以把焦点移入输入框并输入，不要求焦点一概不变

#### Scenario: 收起
- **WHEN** 用户在展开态通过清晰的收起入口点击
- **THEN** 收起并回到四格列表的原位置，不遗留遮罩或常驻图层

### Requirement: 主页摘要允许详情阅读
主页 SHALL 保留公司十大目标、公司十大任务、与自己有关联的任务和最近十天的日志四格标题及各自已确认数据口径。任务按就地展开合同查看详情，日志摘要 SHALL 可进入只读全文。目标区域只展示管理端明确配置的目标，本次不新增目标详情页面。页面 SHALL 不允许直接编辑业务内容，也不新增“全部”或完整列表按钮。

#### Scenario: 日志摘要阅读
- **WHEN** 用户点击右下已有日志摘要
- **THEN** 可阅读对应日志全文，但不可在主页改写历史日志

#### Scenario: 新四格保持
- **WHEN** 本次恢复详情交互后查看主页
- **THEN** 四个新标题和各自数据来源仍保留，不恢复来源乘优先级的旧分类

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 任务 | Epic | [71163452 任务业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 主页四格固定标题与位置、公司十大任务读取管理端设置、主页只读，任务可就地展开（任务 段） |
| 任务 | Feature | [71163504 管理端任务管理、公司十大任务与首页统计](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163504) | 主页四格固定标题与位置、公司十大任务读取管理端设置 |
| 任务 | Story | [71163508 公司十大任务设置与主页呈现闭环](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163508) | 主页四格固定标题与位置、公司十大任务读取管理端设置 |
| 任务 | Feature | [71163520 主页公司任务区域](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163520) | 主页只读，任务可就地展开 |
| 任务 | Story | [71163521 主页公司任务只读与就地展开](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163521) | 主页只读，任务可就地展开 |
| 日志 | Epic | [71163459 日志业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459) | 本人日志展示近十个自然日、主页摘要允许详情阅读（日志 段） |
| 日志 | Feature | [71163484 授权与查询](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163484) | 本人日志展示近十个自然日 |
| 日志 | Story | [71163490 最近十天查询与主页最近日志显示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163490) | 本人日志展示近十个自然日 |
| 日志 | Feature | [71163496 页面阅读与任务引用](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163496) | 主页摘要允许详情阅读 |
| 日志 | Story | [71163498 全部历史摘要与只读全文阅读](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163498) | 主页摘要允许详情阅读 |
| 目标 | Epic | [71163304 目标业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163304) | 主页四格固定标题与位置、主页摘要允许详情阅读（目标 段） |
| 目标 | Feature | [71163313 主页公司十大目标标题与空区](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163313) | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 目标 | Story | [71163314 主页保留公司十大目标标题并留空](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163314) | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 任务-用户关系 | Epic | [71163525 任务—用户关系业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525) | 主页四格固定标题与位置、个人关联任务展示前十条、主页摘要允许详情阅读（任务-用户关系 段） |
| 任务-用户关系 | Feature | [71163547 本人关联任务查询与主页呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163547) | 主页四格固定标题与位置、个人关联任务展示前十条、主页摘要允许详情阅读 |
| 任务-用户关系 | Story | [71163548 本人关联任务去重查询与主页前十条](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163548) | 个人关联任务展示前十条 |
| 任务-用户关系 | Story | [71163549 主页左下格标题、位置与只读摘要](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163549) | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 主页四格固定标题与位置、主页摘要允许详情阅读（公共能力 段） |
| 公共能力 | Feature | [71163443 主页四格框架与摘要只读](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163443) | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 公共能力 | Story | [71163444 主页四格框架与固定标题位置](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163444) | 主页四格固定标题与位置 |
| 公共能力 | Story | [71163445 主页摘要只读与四格保持](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163445) | 主页摘要允许详情阅读 |
