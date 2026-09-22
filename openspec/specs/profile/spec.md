# profile Specification

## Purpose
TBD - created by archiving change define-field-app-presentation. Update Purpose after archive.

## Requirements

### Requirement: 陈列个人信息
「我的」页面 SHALL 陈列当前用户的头像、标识信息与**职称**。

#### Scenario: 进入我的
- **WHEN** 用户从底部导航进入「我的」
- **THEN** 页面呈现该用户的头像、标识信息与职称

### Requirement: 修改个人信息
「我的」页面 SHALL 提供修改个人信息的入口。

#### Scenario: 修改入口存在
- **WHEN** 用户进入「我的」
- **THEN** 存在可进入个人信息修改的入口

### Requirement: 个人数据统计以日志条为口径
「我的」页面 SHALL 呈现当前用户的统计数据。

统计 SHALL 以**日志条**为口径，SHALL NOT 以「任务完成率」为口径 —— 任务没有独立于「已关闭」的完成态，用完成率会失真。

具体包含：

- **活跃度**：以日志条数量为度量的活跃度，SHALL 以贡献热力图的形式呈现（需求方称之为「绿墙」）
- **工作量**：挂有日志条的任务数量 —— 日志相当于工作汇报，有工作汇报即视为有工作量

#### Scenario: 活跃度以热力图呈现
- **WHEN** 用户进入「我的」
- **THEN** 页面以贡献热力图呈现基于日志条数量的活跃度

#### Scenario: 工作量按挂有日志条的任务计
- **WHEN** 统计用户的工作量
- **THEN** 口径是挂有日志条的任务数量，而不是已完成任务数

### Requirement: 统计随数据变化
个人统计 SHALL 反映当前数据，SHALL NOT 呈现过期数值。

#### Scenario: 完成一项待办后的统计
- **WHEN** 用户完成一项待办后回到「我的」
- **THEN** 统计数值已包含该项，与当前数据一致
