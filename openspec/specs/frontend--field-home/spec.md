# frontend--field-home Specification

## Purpose

员工端主页保持公司目标、公司任务、个人关联任务和近期日志四宫格。各板块的数据口径保留，允许任务就地展开及日志只读全文阅读，不允许主页编辑；目标区域暂空，具体数据接入仍待后续确认。

## Scope

- 规格类型：单页面。
- 对应对象：员工端首页（公司目标、公司任务、个人关联任务、本人近期日志四宫格）。
- 实现状态：规格已确认；当前 master 仅有占位页。

## Requirements

### Requirement: 主页四格固定标题与位置
主页 SHALL 保持四宫格，使用下表大标题与位置，SHALL NOT 沿用旧的来源、优先级或重要紧急标题。

| 位置 | 大标题 | 内容 |
|---|---|---|
| 左上 | 公司十大目标 | 本次留空 |
| 右上 | 公司十大任务 | 管理端设置的公司任务 |
| 左下 | 与自己有关联的任务 | 关联当前用户的任务前十条 |
| 右下 | 最近十天的日志 | 本人近十个自然日的日志 |

目标区域 SHALL 保留标题且内容为空，SHALL NOT 用任务、日志或假数据代替目标。本次 SHALL NOT 定义目标表字段。

#### Scenario: 四格标题
- **WHEN** 用户进入主页
- **THEN** 四格使用上述大标题及位置，不出现旧的来源与优先级分区标题

#### Scenario: 目标区域暂空
- **WHEN** 本次版本展示左上区域
- **THEN** 显示“公司十大目标”标题，内容留空，不展示替代或模拟目标

### Requirement: 公司十大任务读取管理端设置
右上 SHALL 展示管理端从全公司范围手动选定的最多十条任务，按管理端指定的顺序和显示设置呈现摘要，SHALL NOT 自动取当前用户收到的任务前十条。

设置权限及关闭、删除等状态的具体显示机制本次暂不定义，SHALL NOT 自行新增角色、自动隐藏或补位规则。员工 SHALL 无需在主页维护这份名单。

#### Scenario: 按设置展示
- **WHEN** 管理端选定并排列一组公司任务
- **THEN** 右上展示该组任务，最多十条，顺序与显示设置来源于管理端

#### Scenario: 不按个人收到的任务替换
- **WHEN** 当前用户收到的任务与管理端选定名单不同
- **THEN** 右上仍按管理端的公司任务设置展示，不改为个人收到任务的列表

### Requirement: 个人关联任务展示前十条
左下 SHALL 从与当前用户有关联的任务中，按原主页的时间优先级顺序取前十条；不足十条时展示已有条目，SHALL NOT 用无关联任务补足。关联判定与排序细节 SHALL 沿用既有口径，不新增字段或比较规则。

#### Scenario: 关联任务超过十条
- **WHEN** 当前用户的关联任务超过十条
- **THEN** 左下只展示原时间优先级排序的前十条

#### Scenario: 关联任务不足十条
- **WHEN** 当前用户只有三条关联任务
- **THEN** 左下展示这三条，不从其他用户的任务补足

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

展开 SHALL **以该任务所在的那一行为起点**，在**高层图层上动画铺满屏幕**，收起时沿原路径收回该行。它 SHALL NOT 是弹窗 —— 不取得模态焦点、不阻断其余界面，交互仍是点击收起。

> 需求方原话：「以某条内容为起点，在高层图层逐步铺满屏幕的形式，但是不是真弹窗，交互还是点击收起。」
>
> 本条初稿写的是「向下展开」，即行内展开一截。两种做法展示的内容相同，差别在可读宽度：主页四格是等分的瓦片，每格宽约半屏，详情挤在里面读起来吃力；铺满屏幕则给了它完整宽度。故以本条为准。

#### Scenario: 主页上不可编辑
- **WHEN** 用户尝试在主页直接修改某个任务
- **THEN** 主页不提供该编辑能力

#### Scenario: 展开任务
- **WHEN** 用户点击某个任务
- **THEN** 自该行起在高层图层铺满屏幕，展示任务详情

#### Scenario: 收起
- **WHEN** 用户在展开态点击
- **THEN** 动画收回该行，回到四格列表

### Requirement: 主页摘要允许详情阅读
主页 SHALL 保留公司十大目标、公司十大任务、与自己有关联的任务和最近十天的日志四格标题及各自已确认数据口径。任务按就地展开合同查看详情，日志摘要 SHALL 可进入只读全文。目标区域当前仍留空，本次不新增目标详情页面或自动填入目标数据。页面 SHALL 不允许直接编辑业务内容，也不新增“全部”或完整列表按钮。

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
