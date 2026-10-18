# frontend--field-home Specification

## Purpose

员工端主页保持公司目标、公司任务（自动即将到期）、个人十大任务和今天的日志四宫格。各板块的数据口径：左上读取管理端配置的公司目标；右上自动读取与本人关联、截止今天或未来的最近任务；左下可见标题为「个人十大任务」，但数据仍由系统自动按 `backend--task` 的查询排序取本人关联任务前十条，不由本人选择或维护；右下只展示今天的单条日志。任务项点击进入完整详情页、日志只读全文阅读，不允许主页编辑，四个板块在任何状态下严格保持四宫格。

## Scope

- 规格类型：单页面。
- 对应对象：员工端首页（公司目标、公司任务、个人十大任务、今天的日志四宫格）。
- 实现状态：规格已确认；当前 master 仅有占位页。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。页眉与可刷新数据区域 SHALL 同时遵循 `frontend--design-language` 的统一交互合同：不设置页眉刷新入口，刷新使用下拉手势，并保留本规格已确认的业务动作和布局。

## Requirements

### Requirement: 主页四格固定标题与位置
主页 SHALL 保持四宫格，使用下表大标题与位置，SHALL NOT 沿用旧的来源、优先级或重要紧急标题。

| 位置 | 大标题 | 内容 |
|---|---|---|
| 左上 | 公司十大目标 | 管理端设置的公司目标 |
| 右上 | 公司十大任务 | 自动获取与本人关联、今天或未来到期的最近任务 |
| 左下 | 个人十大任务 | 系统自动取当前用户关联任务前十条（非手选名单，口径不变） |
| 右下 | 今天的日志 | 本人今天的单条日志 |

目标区域 SHALL 读取 `backend--goal` 中由管理员或创始人手动选定的最多十条进行中目标，按配置顺序呈现；SHALL NOT 用任务、日志或假数据代替目标。目标被归档、删除或移出配置后 SHALL 从列表移除，其后条目整体前移且不自动选择新目标补足。

#### Scenario: 四格标题
- **WHEN** 用户进入主页
- **THEN** 四格使用上述大标题及位置，不出现旧的来源与优先级分区标题

#### Scenario: 按设置展示公司目标
- **WHEN** 管理端配置了一组可用公司目标
- **THEN** 左上按配置顺序展示最多十条；没有配置时显示真实空态，不展示替代或模拟目标

#### Scenario: 标题更名不改变数据
- **WHEN** 用户查看左下标题已改为「个人十大任务」
- **THEN** 仍展示系统自动产生的本人关联任务前十条，不改为公司任务配置，也不改为个人十大任务面保存的手选名单

### Requirement: 首页顶部无完整页眉与紧凑新建入口

首页 SHALL NOT 渲染完整 `PageHeader` 或 `Scaffold.appBar`；在顶部安全区之后 SHALL 保留约 48 逻辑 px 的空白顶部操作区。仅当外壳提供 `openTaskCreate` 动作时，该区右侧 SHALL 显示约 36px 可视直径的圆形新建按钮，命中区至少 48px；按钮 SHALL NOT 显示文字标题、SHALL NOT 覆盖四区内容，点击走既有新建动作。动作不存在时 SHALL 保留同一高度空白，四区位置不因动作/权限变化而跳动。

首页 SHALL 继续保留下拉刷新、顶部安全区、可见性与生命周期处理；其他页面 SHALL 继续使用标准页眉。

#### Scenario: 顶部操作区有新建动作
- **WHEN** 外壳提供新建任务动作
- **THEN** 首页顶部右侧显示小圆形新建按钮，可视圆约 36px、命中区至少 48px，位于 48px 空白操作区内且不覆盖四区；点击可打开新建任务

#### Scenario: 顶部操作区无新建动作
- **WHEN** 外壳未提供新建任务动作
- **THEN** 顶部仍保留同一高度空白，不显示按钮，四区从空白区下方开始

### Requirement: 公司十大任务展示本人即将到期任务
右上 SHALL 自动读取与当前用户有关联、截止日为今天或未来、最近的十条任务；由专用 upcoming-home 查询按截止时间升序、同截止时间按任务 id 升序返回，页面 SHALL NOT 扫描任务全量、SHALL NOT 使用管理端手选配置，也 SHALL NOT 重排服务端顺序。所有任务状态 SHALL 均可出现，SHALL NOT 额外排除已关闭任务；只排除服务端已删除、不可见或关联无效的任务。

页面 SHALL 只做今天/未来过滤与十条上限；没有符合条件任务时显示真实空态，不拿左下关联任务或其他数据顶替。左下的取数与排序 SHALL 完全保持不变。

#### Scenario: 自动取今天与未来
- **WHEN** 当前用户的任务中包含昨天、今天和未来到期的关联任务
- **THEN** 右上只展示今天及未来到期的前十条，顺序为截止时间升序、同时间按任务 id 升序；不扫描任务全量

#### Scenario: 所有状态均可
- **WHEN** 符合条件的任务为待审核、已驳回、进行中或已关闭
- **THEN** 均可出现在右上；不因状态被额外排除

#### Scenario: 服务端排除无效项
- **WHEN** 任务已删除、当前用户不可见或关联已失效
- **THEN** 该任务不出现在右上列表；页面不自行猜测或补入其他任务

### Requirement: 个人关联任务展示前十条
左下可见标题 SHALL 为「个人十大任务」，其数据 SHALL 从与当前用户有关联的任务中**自动**取前十条：关联判定引用 `backend--task-user`，排序引用 `backend--task` 的任务查询排序（依次为进行中先于已关闭、结束时间近者先、创建时间新者先、任务 id 兜底）。本规格 SHALL NOT 重复定义比较键，SHALL NOT 使用优先级或紧急程度作为比较键，也 SHALL NOT 为排序新增任务字段。不足十条时展示已有条目，SHALL NOT 用无关联任务补足。

该列表 SHALL 由系统自动产生，SHALL NOT 由本人在主页选择或维护，也 SHALL NOT 与 `frontend--field-personal-top-tasks` 的个人名单互相代替或互为默认值。标题更名 SHALL NOT 改变上述数据与排序口径。

#### Scenario: 关联任务超过十条
- **WHEN** 当前用户的关联任务超过十条
- **THEN** 左下只展示按 `backend--task` 排序后的前十条

#### Scenario: 关联任务不足十条
- **WHEN** 当前用户只有三条关联任务
- **THEN** 左下展示这三条，不从其他用户的任务补足

#### Scenario: 不由本人维护
- **WHEN** 用户在个人十大任务面选择了另一份名单
- **THEN** 左下仍按系统排序展示本人的关联任务前十条，不改为该名单

#### Scenario: 标题与自动列表一致
- **WHEN** 用户看到左下标题「个人十大任务」
- **THEN** 该区仍为自动前十条，不出现手选、排序或移除控件

### Requirement: 今天的日志摘要
右下 SHALL 只展示当前用户**今天**的一条个人日志；今天按服务端一致的东八区业务日。读取 SHALL 使用现有日志查询的 `creatorId=self`、`start=end=今天`、`page=0` 与单条页大小；SHALL NOT 展示历史日志、SHALL NOT 用历史或空记录补位。数据来自本人既有日志，不是程序运行日志。

今天没有日志时 SHALL 显示「今天还没有写日志」及友好提示，SHALL NOT 表述为数据缺失或读取失败，SHALL NOT 提供空态重试。若外壳提供真实 `setJournalFace` 与 `goToBranch`，页面可显示小的「写今天的日志」入口，通过既有导航进入日志编辑面，SHALL NOT 新增假路由。点击已有日志仍只读全文。手动刷新以及跨天切回 SHALL 按新的今天重取。

#### Scenario: 今天有日志
- **WHEN** 当前用户今天有日志
- **THEN** 右下只展示这一条摘要；点击进入只读全文，不展示历史日志

#### Scenario: 今天没有日志
- **WHEN** 当前用户今天没有日志
- **THEN** 显示「今天还没有写日志」和写日志提示，不出现空态重试；若有真实导航动作可显示小写入入口

#### Scenario: 跨天与刷新
- **WHEN** 页面跨过业务日或用户手动下拉刷新
- **THEN** 按新的今天重取日志，不沿用昨天的日志

### Requirement: 主页摘要允许详情阅读
主页 SHALL 保留公司十大目标、公司十大任务、个人十大任务和今天的日志四格标题及各自已确认数据口径。任务按「主页只读，点击任务进入完整详情」的合同查看详情，日志摘要 SHALL 可进入只读全文。目标区域只展示管理端明确配置的目标，本次不新增目标详情页面。页面 SHALL 不允许直接编辑业务内容，也不新增“全部”或完整列表按钮；今天未写日志时只提供进入日志编辑的真实入口，不在主页就地编辑。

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

首页四个内容区 SHALL 共用同一内容面，以细十字分隔，不要求四个独立大圆角卡片；区标题 SHALL 使用现有 body 档（16 / 600），正常字号一行、窄屏最多两行。

四个板块内条目放不下时 SHALL 在格内解决（见 `frontend--design-language` 的堆叠超出纵向拖动与首页自然换行局部例外），SHALL NOT 用撑高所在格的方式容纳。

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

首页 SHALL 直接展示既有任务名称、目标原文及日志正文摘要，不额外拼接「第一项」「任务 0x」或状态文字作为名称的一部分。有独立名称的条目 SHALL 使用该名称，不拼入描述正文；没有独立标题的目标或日志 SHALL 沿用其现有正文，SHALL NOT 为此新增标题字段或修改后端数据结构。任务状态 SHALL 按「首页任务格不显示可见状态文字」由底色与无障碍语义承载；必要日期按本规格及公共视觉标准以紧凑次要样式呈现。任务标题、目标原文、日志摘要的自然换行按下一节执行。

#### Scenario: 不合成条目名称
- **WHEN** 首页展示既有任务、目标和日志
- **THEN** 名称或摘要来自现有字段，不合成序号或状态前缀；业务原文中本来存在的文字不被前端规则删除

### Requirement: 首页任务格不显示可见状态文字

首页「公司十大任务」与「个人十大任务」两区中的任务 SHALL NOT 显示任何可见状态标签或独立状态文字，待审核、已驳回、进行中、已关闭四种状态一视同仁；SHALL NOT 把状态词拼入业务名称。真实状态 SHALL 继续由任务行现有底色承载，并 SHALL 通过完整无障碍语义提供状态名称；点击任务进入的完整详情仍 SHALL 展示真实状态。其他页面 SHALL NOT 因本例外隐藏状态文字。

#### Scenario: 四种状态
- **WHEN** 两区展示待审核、已驳回、进行中或已关闭任务
- **THEN** 均无可见状态标签或独立状态字，任务行底色与读屏语义仍为真实状态，业务名称原文保留

#### Scenario: 点击详情
- **WHEN** 用户查看任务详情
- **THEN** 完整详情仍呈现真实状态，不因首页隐藏而丢失

### Requirement: 首页内容密度与自然换行

任务标题 SHALL 允许自然换行，最多两行，超出时以省略号明确表示，并仍可点击进入详情；目标原文 SHALL 完整换行，SHALL NOT 省略或截断；日志正文 SHALL 显示 2-3 行摘要，并可点击查看全文。日期 SHALL 使用既有日粒度格式与次要文字色，完整可读。首页 SHALL NOT 依赖单行横向自动滚动才能理解任务标题、目标原文或日志摘要。

#### Scenario: 长标题与长正文
- **WHEN** 任务标题、目标原文或日志正文较长
- **THEN** 任务标题最多两行并明确省略、目标完整换行、日志显示 2-3 行摘要；打开详情或全文可读完整内容

#### Scenario: 日期
- **WHEN** 任务有截止日期
- **THEN** 日期以既有 `YYYY.MM.DD 周X` 格式和次要文字色完整呈现，不被状态标签挤占

#### Scenario: 四区同时可见
- **WHEN** 任意读取状态或内容多少
- **THEN** 四区仍两行两列同时可见，各区独立滚动，滚动手势不改变其他区位置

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
| 任务 | Epic | [71163452 任务管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 主页四格固定标题与位置、右上自动即将到期任务、主页只读，点击任务进入完整详情、首页严格保持四宫格（任务 段） |
| 任务 | Feature | [71163504 管理端任务管理与公司十大任务配置](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163504) | 管理端任务管理保留；公司十大任务配置要求已撤销，不再是主页数据来源 |
| 任务 | Feature | [71163520 主页公司任务区域](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163520) | 主页只读，点击任务进入完整详情、首页严格保持四宫格 |
| 任务 | Story | [71163521 主页公司任务只读与就地展开](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163521) | 主页只读，点击任务进入完整详情、首页严格保持四宫格 |
| 日志 | Epic | [71163459 日志管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459) | 本人今天的单条日志、主页摘要允许详情阅读（日志 段） |
| 日志 | Feature | [71163484 日志访问权限与查询](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163484) | 本人今天的单条日志 |
| 日志 | Story | [71163490 最近十天查询与主页最近日志显示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163490) | 今天查询与主页今天的单条日志 |
| 日志 | Feature | [71163496 日志阅读与任务引用](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163496) | 主页摘要允许详情阅读 |
| 日志 | Story | [71163498 全部历史摘要与只读全文阅读](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163498) | 主页摘要允许详情阅读 |
| 目标 | Epic | [71163304 目标管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163304) | 主页四格固定标题与位置、主页摘要允许详情阅读（目标 段） |
| 目标 | Feature | [71163313 主页公司十大目标展示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163313) | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 目标 | Story | [71163314 按配置展示主页公司十大目标](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163314) | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 任务-用户关系 | Epic | [71163525 任务关联与个人任务名单](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525) | 主页四格固定标题与位置、个人十大任务（自动前十条）、主页摘要允许详情阅读（任务-用户关系 段） |
| 任务-用户关系 | Feature | [71163547 本人关联任务与个人十大任务名单](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163547) | 主页四格固定标题与位置、个人十大任务（自动前十条）、主页摘要允许详情阅读 |
| 任务-用户关系 | Story | [71163548 自动展示本人关联任务前十条](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163548) | 个人十大任务（自动前十条） |
| 任务-用户关系 | Story | [71163549 主页左下格标题、位置与只读摘要](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163549) | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 主页四格固定标题与位置、主页摘要允许详情阅读（公共能力 段） |
| 公共能力 | Feature | [71163443 主页四格框架与摘要只读](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163443) | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 公共能力 | Story | [71163444 主页四格框架与固定标题位置](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163444) | 主页四格固定标题与位置 |
| 公共能力 | Story | [71163445 主页摘要只读与四格保持](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163445) | 主页摘要允许详情阅读 |
