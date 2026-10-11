# frontend--field-navigation Specification

## Purpose

员工端跨页面共用导航与日志/任务双面切换：日志面呈现当天编辑和历史阅读，任务面呈现紧凑列表并进入完整详情；五个底部顶层入口及其他页面的导航要求保持原样。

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

### Requirement: 日志页与任务页互为两面，可翻转切换
日志入口 SHALL 提供两个面：**日志页**与**任务页**。页面右下角 SHALL 提供翻转切换控件（↔），用于在两面之间切换。

结构上：日志页 SHALL 展示上方当天编辑区及下方历史日志摘要，历史可只读阅读全文；任务页 SHALL 展示名称与详情的紧凑列表，点击后进入完整任务详情页。

#### Scenario: 两个面
- **WHEN** 用户从底部导航进入日志入口
- **THEN** 呈现日志页或任务页其中之一

#### Scenario: 翻转
- **WHEN** 用户点击右下角的翻转控件
- **THEN** 在两面之间切换

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 员工端底部导航、无导航不可达的顶层页面、日志页与任务页互为两面，可翻转切换 |
| 公共能力 | Feature | [71163437 员工端导航与管理端外壳](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163437) | 员工端底部导航、无导航不可达的顶层页面、日志页与任务页互为两面，可翻转切换 |
| 公共能力 | Story | [71163438 员工端底部导航与顶层可达](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163438) | 员工端底部导航、无导航不可达的顶层页面 |
| 公共能力 | Story | [71163439 日志入口两面与翻转控件](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163439) | 日志页与任务页互为两面，可翻转切换 |
