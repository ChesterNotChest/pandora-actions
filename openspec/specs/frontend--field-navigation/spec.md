# frontend--field-navigation Specification

## Purpose

员工端共用导航与日志/任务页间翻转规则，包含五个顶层入口以及主页到完整内容的导航；本规格是跨页面能力，不是页面集合。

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

结构上：日志页 SHALL 展示日志原文、按日期切换、以及历史；任务页 SHALL 展示任务列表与任务详情。

#### Scenario: 两个面
- **WHEN** 用户从底部导航进入日志入口
- **THEN** 呈现日志页或任务页其中之一

#### Scenario: 翻转
- **WHEN** 用户点击右下角的翻转控件
- **THEN** 在两面之间切换
