# frontend--field-navigation Specification

## Purpose

员工端跨页面共用导航与日志入口的双面：日志面以当天编辑为主页面，并可从「历史日志 · 查看全部」进入独立历史列表与支持近三天修改的全文；另一面为「个人十大任务」（内容归 `frontend--field-personal-top-tasks`），入口在视图页眉，切栏并改面但不换路由，日志页眉不再放同一入口，十大任务面根保留一条回到日志的回落动作且带文字说明。五个底部顶层入口及其他页面的导航要求保持原样；外壳对未选中的顶层页不产生常驻加载态与无效请求。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。页眉与可刷新数据区域 SHALL 同时遵循 `frontend--design-language` 的统一交互合同：不设置页眉刷新入口，刷新使用下拉手势，并保留本规格已确认的业务动作和布局。

## Requirements

### Requirement: 员工端底部导航
员工端 SHALL 在顶层页面提供底部导航，其中 SHALL 包含五个入口。

#### Scenario: 导航入口构成
- **WHEN** 检查员工端的底部导航
- **THEN** 存在五个入口，分别对应主页、视图、日志、AI 分析、我的

### Requirement: 无导航不可达的顶层页面
每个顶层页面 SHALL 能由底部导航中的某个入口到达，SHALL NOT 存在导航之外的顶层页面。

#### Scenario: 遍历顶层页面
- **WHEN** 遍历员工端全部顶层页面
- **THEN** 每一个都能由底部导航中的某个入口到达

### Requirement: 日志入口的两个面与入口方向

日志入口 SHALL 提供日志页（`/journal`）与个人十大任务面（`/journal/personal-top-tasks`）两个面；两条面根路径仍可用于深链与刷新，内容分别归 `frontend--field-journal` 与 `frontend--field-personal-top-tasks`。

「个人十大任务」入口 SHALL 位于视图页眉：点击时切到日志栏并显示该面，SHALL NOT 通过换路由来换面。两面 SHALL 共用日志栏内同一保活宿主；日志页眉 SHALL NOT 提供该入口，同一入口不得出现在两个页面上。

个人十大任务面根 SHALL 在正常页眉区域内提供「切换到日志」动作；该动作与视图入口都只改面、不换路由，SHALL NOT 用右下角悬浮按钮覆盖正文或列表。

未保存草稿 SHALL NOT 因切换丢失：两面由同一宿主保活，日志面另有草稿保存点兜底；切走再切回、切底部栏或从详情返回时草稿仍在。滚动位置与已加载数据随宿主保留。动作 SHALL 带简短文字说明，指出切换后到达的面。

#### Scenario: 从视图页眉进入十大任务面
- **WHEN** 用户在视图页眉点击「个人十大任务」
- **THEN** 底部栏切到日志入口、呈现个人十大任务面；不替换日志栏路由或销毁两面宿主，另一面的草稿仍保留

#### Scenario: 日志页眉不含该入口
- **WHEN** 用户打开日志页
- **THEN** 页眉不出现「切换到个人十大任务」，只有当天日期与「查看下级日志」

#### Scenario: 从十大任务面回到日志
- **WHEN** 用户在十大任务面点击页眉的「切换到日志」
- **THEN** 呈现日志页；只改面、不换路由，十大任务页仍在同一宿主中保活，之前未保存的名单与顺序草稿仍在

#### Scenario: 动作有文字说明
- **WHEN** 用户查看十大任务面的回落动作（悬停、长按或首次呈现）
- **THEN** 出现「切换到日志」说明，指出切换后到达的面

### Requirement: 日志双面入口保持既有业务范围
该入口 SHALL NOT 恢复全任务浏览、全任务过滤或创建；全任务浏览归 `frontend--field-calendar`，详情归 `frontend--field-task-detail`。个人十大任务的独立选择列表只返回本人名单勾选结果，SHALL NOT 扩展为全任务浏览或新增顶层入口。

#### Scenario: 不恢复全任务列表
- **WHEN** 检查日志入口的两个面
- **THEN** 不出现全任务列表、全任务过滤或任务创建入口

#### Scenario: 选择子流程不是全任务浏览
- **WHEN** 检查个人十大任务面的任务选择列表
- **THEN** 它只选择并返回本人名单条目，不提供全任务浏览、不新增顶层入口，也不改动既有查看权限

### Requirement: 未选中页不产生常驻加载态与无效请求
外壳保活多个顶层页面时，**不在可见范围**的页面 SHALL NOT 呈现常驻加载动画，SHALL NOT 因不可见而发出无效请求；其加载 SHALL 在页面进入可见范围后才开始，并 SHALL 在离开可见范围时结束或被作废。

切回某页 SHALL 最多发起一次有意义的刷新或加载，SHALL NOT 叠加重复请求，也 SHALL NOT 让用户看到上一轮遗留的加载态。

本条 SHALL 由外壳对页面可见性与生命周期的判定保证，SHALL NOT 以列表分页或更换列表控件替代该判定；分页列表的加载合同另见 `frontend--design-language`。

#### Scenario: 未选中页没有常驻加载动画
- **WHEN** 某个顶层页面当前不在可见范围
- **THEN** 该页不呈现加载动画

#### Scenario: 未选中页不发无效请求
- **WHEN** 某个顶层页面当前不在可见范围
- **THEN** 该页不发出只有可见时才需要发出的请求

#### Scenario: 切回只加载一次
- **WHEN** 用户切回某个顶层页面
- **THEN** 该页最多发起一次有意义的刷新或加载，不叠加重复请求

#### Scenario: 加载随可见性结束
- **WHEN** 页面在加载过程中离开可见范围
- **THEN** 该加载不再呈现为进行中，切回后按当前数据决定是否需要重新加载

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 员工端底部导航、无导航不可达的顶层页面、日志页与个人十大任务面互为两面，可翻转切换、未选中页不产生常驻加载态与无效请求 |
| 公共能力 | Feature | [71163437 员工端导航与管理端外壳](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163437) | 员工端底部导航、无导航不可达的顶层页面、日志页与个人十大任务面互为两面，可翻转切换、未选中页不产生常驻加载态与无效请求 |
| 公共能力 | Story | [71163438 员工端底部导航与顶层可达](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163438) | 员工端底部导航、无导航不可达的顶层页面、未选中页不产生常驻加载态与无效请求 |
| 公共能力 | Story | [71163439 日志入口两面与翻转控件](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163439) | 日志页与个人十大任务面互为两面，可翻转切换 |
