# journal Specification

## Purpose
TBD - created by archiving change define-field-app-presentation. Update Purpose after archive.

## Requirements

### Requirement: 「日志」指个人日志而非运行日志
系统 SHALL 将「日志」一词用于指代用户的个人日志（Journal，亦称「个人面板」），SHALL NOT 用于指代程序运行日志。

#### Scenario: 命名不冲突
- **WHEN** 检查界面文案与代码标识
- **THEN** 「日志」均指个人日志；程序运行日志使用其它命名，不与之混用

### Requirement: 每人每天一条
个人日志 SHALL 以「人 + 日期」为唯一维度，每人每天至多一条。

#### Scenario: 同一天再次进入
- **WHEN** 用户在已有当日日志的情况下再次进入日志页面
- **THEN** 系统进入该条已有日志，而不是新建第二条

### Requirement: 日志记录当天工作与未来计划
一条日志 SHALL 记录当天的工作与未来的计划两部分内容。

#### Scenario: 日志内容构成
- **WHEN** 用户填写一条日志
- **THEN** 其中包含当天工作的记录与后续计划的记录

### Requirement: 可以关联任务
日志 SHALL 支持通过引用任务的方式把任务快速加入当天日志。

#### Scenario: 引用任务
- **WHEN** 用户在日志中引用一个已有任务
- **THEN** 该任务被加入当天日志，且仍与原任务保持关联

### Requirement: 展示与当前用户相关的任务
日志页面 SHALL 展示与当前用户相关的任务，其中 SHALL 同时包含公司任务与个人任务。

#### Scenario: 两类任务都出现
- **WHEN** 当前用户既有公司任务也有个人任务
- **THEN** 两类任务都出现在日志页面，不因来源不同而被排除

### Requirement: 日志页与任务页互为两面，可翻转切换
日志入口 SHALL 提供两个面：**日志页**与**任务页**。页面右下角 SHALL 提供翻转切换控件（↔），用于在两面之间切换。

结构上：日志页 SHALL 展示日志原文、按日期切换、以及历史；任务页 SHALL 展示任务列表与任务详情。

#### Scenario: 两个面
- **WHEN** 用户从底部导航进入日志入口
- **THEN** 呈现日志页或任务页其中之一

#### Scenario: 翻转
- **WHEN** 用户点击右下角的翻转控件
- **THEN** 在两面之间切换

### Requirement: 日志页展示拆解出的日志条
日志页 SHALL 展示由该条日志拆解出的日志条，且日志条 SHALL 以可展开的形式挂在对应任务之下。

#### Scenario: 查看拆解结果
- **WHEN** 用户查看一条已产生日志条的日志
- **THEN** 可以看到拆解出的各条日志条，并可展开查看其内容

### Requirement: 日志的新增与历史查询
日志页面 SHALL 支持新增日志与查询历史日志。

#### Scenario: 新增
- **WHEN** 用户提交一条新日志
- **THEN** 该日志被保存，并可在历史中查到

#### Scenario: 查询历史
- **WHEN** 用户查看历史日志
- **THEN** 系统呈现按日期排列的历史日志记录
