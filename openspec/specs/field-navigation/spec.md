# field-navigation Specification

## Purpose
员工端在页面之间怎么走：底部导航的五个入口、顶层页面一律由它到达，以及从主页任一板块进入该板块的完整内容。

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

### Requirement: 从主页可进入各板块的完整内容
主页的任一板块 SHALL 提供进入其对应完整内容的入口。

#### Scenario: 从板块跳转
- **WHEN** 用户点击主页的任一板块
- **THEN** 系统导航至该板块对应的完整内容所在页面
