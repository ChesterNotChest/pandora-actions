# frontend--field-home Specification

## Purpose

员工端主页保持公司目标、公司任务、个人关联任务和近期日志四宫格。各板块的数据口径保留：左上与右上读取管理端配置，左下由系统自动按 `backend--task` 的查询排序取前十条，不由本人选择或维护；任务项点击进入完整详情页、日志只读全文阅读，不允许主页编辑，四个板块在任何状态下严格保持四宫格。

## Scope

- 规格类型：单页面。
- 对应对象：员工端首页（公司目标、公司任务、个人关联任务、本人近期日志四宫格）。
- 实现状态：规格已确认；当前 master 仅有占位页。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。页眉与可刷新数据区域 SHALL 同时遵循 `frontend--design-language` 的统一交互合同：不设置页眉刷新入口，刷新使用下拉手势，并保留本规格已确认的业务动作和布局。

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

### Requirement: 主页摘要允许详情阅读
主页 SHALL 保留公司十大目标、公司十大任务、与自己有关联的任务和最近十天的日志四格标题及各自已确认数据口径。任务按「主页只读，点击任务进入完整详情」的合同查看详情，日志摘要 SHALL 可进入只读全文。目标区域只展示管理端明确配置的目标，本次不新增目标详情页面。页面 SHALL 不允许直接编辑业务内容，也不新增“全部”或完整列表按钮。

#### Scenario: 日志摘要阅读
- **WHEN** 用户点击右下已有日志摘要
- **THEN** 复用 `frontend--field-journal` 的只读全文阅读视图，呈现该条日志全文；包括当日日志在内均不提供编辑，返回后保留首页四宫格与列表位置，不覆盖日志页已有草稿

#### Scenario: 新四格保持
- **WHEN** 本次把任务改为点击进入详情后查看主页
- **THEN** 四个新标题和各自数据来源仍保留，不恢复来源乘优先级的旧分类

### Requirement: 主页只读，点击任务进入完整详情

主页 SHALL NOT 允许直接修改板块中的任务。每个任务项 SHALL 在被点击时**跳转到该任务的完整详情页**（`frontend--field-task-detail`），SHALL NOT 在主页内就地展开，SHALL NOT 以弹窗、浮层或全屏遮罩承载任务详情。

这次跳转 SHALL NOT 改变首页的四宫格：离开前与返回后的版式一致，SHALL NOT 因该次点击改变格数、格高或各格位置。

从详情页返回 SHALL 回到首页，且仍是原来的四宫格与列表位置。

#### Scenario: 点击任务进入详情
- **WHEN** 用户点击首页四格中的某个任务项
- **THEN** 进入该任务的完整详情页，首页内不展开任何内容

#### Scenario: 不用弹窗呈现详情
- **WHEN** 用户点击任务项
- **THEN** 不出现弹窗、浮层或全屏遮罩来承载任务详情

#### Scenario: 返回仍是四宫格
- **WHEN** 用户从任务详情页返回首页
- **THEN** 首页仍是四宫格，格数与各格位置与点击前一致

#### Scenario: 主页上不可编辑
- **WHEN** 用户尝试在主页直接修改某个任务
- **THEN** 主页不提供该编辑能力

### Requirement: 首页严格保持四宫格

首页 SHALL 在任何状态下严格以四宫格呈现：两行两列、四个板块同时可见、等大定高。SHALL NOT 因内容多少、用户交互或数据状态改变格数、把某一格撑高，或把其余格挤出屏幕。

四个板块内条目放不下时 SHALL 在格内解决（见 `frontend--design-language` 的堆叠超出纵向拖动与单行文本自动滚动），SHALL NOT 用撑高所在格的方式容纳。

#### Scenario: 任何状态下都是四宫格
- **WHEN** 首页处于默认、空态、加载中或取数失败
- **THEN** 四个板块同时可见、两行两列，不出现某一格被顶出屏幕

#### Scenario: 交互不改变格高
- **WHEN** 用户点击任务项、点击日志摘要或在格内拖动条目
- **THEN** 四个板块的高度与位置不变，仍为等大定高

#### Scenario: 内容多不撑高格
- **WHEN** 某个板块的条目多于一格能显示的数量
- **THEN** 该格高度不变、其余格位置不变，多出的条目在该格内可达

#### Scenario: 格内回滚不拖动整页
- **WHEN** 用户从格内列表中段开始向下滑动，即使同一次手势将该列表滚回顶部
- **THEN** 仅滚动该格内容，四格外框及其他格保持原位，不在同一次手势中转为整页下拉刷新；列表已在起点时重新发起下拉仍可刷新

### Requirement: 条目沿用既有名称或正文

首页 SHALL 直接展示既有任务名称、目标原文及日志正文摘要，不额外拼接「第一项」「任务 0x」或状态文字作为名称的一部分。有独立名称的条目 SHALL 使用该名称，不拼入描述正文；没有独立标题的目标或日志 SHALL 沿用其现有正文，SHALL NOT 为此新增标题字段或修改后端数据结构。独立状态指示与必要日期仍按本规格及公共视觉标准呈现。

#### Scenario: 不合成条目名称
- **WHEN** 首页展示既有任务、目标和日志
- **THEN** 名称或摘要来自现有字段，不合成序号或状态前缀；业务原文中本来存在的文字不被前端规则删除

### Requirement: 四格分别呈现读取状态且不互相替代

四个板块 SHALL 分别在固定格内呈现加载、真实空结果及失败；读取某格失败 SHALL 保留该格标题并提供失败说明与重试入口，不把失败当作零条数据，也不阻止其他已成功板块展示。刷新失败时该格已有有效数据仍可读并明确标识本次失败；SHALL NOT 用其他格内容或模拟数据顶替。状态变化 SHALL NOT 改动四格尺寸、位置与当前格内查看位置。

#### Scenario: 单格失败与其他格成功
- **WHEN** 一个板块读取失败而其余板块读取成功
- **THEN** 失败格原位显示说明与重试，其余格继续展示有效内容，四个标题与格高不变

#### Scenario: 空结果与失败可区分
- **WHEN** 某格成功返回空结果，另一格读取失败
- **THEN** 前者呈现真实空态，后者呈现失败及重试，两者不以同一条空内容说明替代

## CodeArts 关联

尚未录入及同步：首页日志复用只读全文并返回来源、四格独立读取状态与失败恢复。以下既有链接不表示已覆盖这些新增要求。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 任务 | Epic | [71163452 任务管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 主页四格固定标题与位置、公司十大任务读取管理端设置、主页只读，点击任务进入完整详情、首页严格保持四宫格（任务 段） |
| 任务 | Feature | [71163504 管理端任务管理与公司十大任务配置](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163504) | 主页四格固定标题与位置、公司十大任务读取管理端设置 |
| 任务 | Story | [71163508 配置公司十大任务的顺序与显示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163508) | 主页四格固定标题与位置、公司十大任务读取管理端设置 |
| 任务 | Feature | [71163520 主页公司任务区域](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163520) | 主页只读，点击任务进入完整详情、首页严格保持四宫格 |
| 任务 | Story | [71163521 主页公司任务只读与就地展开](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163521) | 主页只读，点击任务进入完整详情、首页严格保持四宫格 |
| 日志 | Epic | [71163459 日志管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459) | 本人日志展示近十个自然日、主页摘要允许详情阅读（日志 段） |
| 日志 | Feature | [71163484 日志访问权限与查询](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163484) | 本人日志展示近十个自然日 |
| 日志 | Story | [71163490 最近十天查询与主页最近日志显示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163490) | 本人日志展示近十个自然日 |
| 日志 | Feature | [71163496 日志阅读与任务引用](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163496) | 主页摘要允许详情阅读 |
| 日志 | Story | [71163498 全部历史摘要与只读全文阅读](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163498) | 主页摘要允许详情阅读 |
| 目标 | Epic | [71163304 目标管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163304) | 主页四格固定标题与位置、主页摘要允许详情阅读（目标 段） |
| 目标 | Feature | [71163313 主页公司十大目标展示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163313) | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 目标 | Story | [71163314 按配置展示主页公司十大目标](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163314) | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 任务-用户关系 | Epic | [71163525 任务关联与个人任务名单](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525) | 主页四格固定标题与位置、个人关联任务展示前十条、主页摘要允许详情阅读（任务-用户关系 段） |
| 任务-用户关系 | Feature | [71163547 本人关联任务与个人十大任务名单](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163547) | 主页四格固定标题与位置、个人关联任务展示前十条、主页摘要允许详情阅读 |
| 任务-用户关系 | Story | [71163548 自动展示本人关联任务前十条](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163548) | 个人关联任务展示前十条 |
| 任务-用户关系 | Story | [71163549 主页左下格标题、位置与只读摘要](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163549) | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 主页四格固定标题与位置、主页摘要允许详情阅读（公共能力 段） |
| 公共能力 | Feature | [71163443 主页四格框架与摘要只读](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163443) | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 公共能力 | Story | [71163444 主页四格框架与固定标题位置](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163444) | 主页四格固定标题与位置 |
| 公共能力 | Story | [71163445 主页摘要只读与四格保持](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163445) | 主页摘要允许详情阅读 |
