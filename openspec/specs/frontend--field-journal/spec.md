# frontend--field-journal Specification

## Purpose

日志页面保留当天编辑、全部历史摘要倒序滚动和只读全文，恢复用户手动引用任务；引用不依赖 AI 拆解，不生成衍生日志条。当天原文按东八区保存，历史不可修改；翻转的另一面是「个人十大任务」，归 `frontend--field-personal-top-tasks`，本规格不再承载任务列表。页面上的日期按统一格式呈现。

## Scope

- 规格类型：单页面。
- 对应对象：员工端日志页（当天编辑、全部历史摘要与只读全文）。
- 实现状态：规格已确认；当前 master 未实现业务页面。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。页眉与可刷新数据区域 SHALL 同时遵循 `frontend--design-language` 的统一交互合同：不设置页眉刷新入口，刷新使用下拉手势，并保留本规格已确认的业务动作和布局。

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

### Requirement: 日志的新增与历史查询
日志页面 SHALL 支持保存当天日志与查询当前用户全部历史日志。历史日志 SHALL 按日期倒序展示摘要并提供滚动条，可打开阅读全文，但不可修改。

历史摘要日期 SHALL 使用 `frontend--design-language` 的日粒度格式 `YYYY.MM.DD 周X`。摘要列表多于一屏时 SHALL 按 `frontend--design-language` 的分页加载合同加载，具备取消、复用、错误、空、结束与切回状态；列表不在可见范围时 SHALL NOT 预取。

#### Scenario: 新增
- **WHEN** 用户提交一条新日志
- **THEN** 该日志被保存，并可在历史中查到

#### Scenario: 查询历史
- **WHEN** 用户查看历史日志
- **THEN** 系统以日期倒序呈现本人全部历史日志摘要，可滚动查看并打开只读全文

#### Scenario: 历史摘要日期格式
- **WHEN** 查看历史日志摘要
- **THEN** 每条按 `YYYY.MM.DD 周X` 显示日期，星期与真实日期一致

#### Scenario: 历史多于一屏
- **WHEN** 历史日志摘要多于一屏
- **THEN** 滚动到已加载末尾附近时按分页合同继续加载，可到达全部历史，不重复请求同一页

#### Scenario: 报告失败仍可查询原文
- **WHEN** 用户已保存日志而后续报告生成失败
- **THEN** 如实提示报告失败，原文仍可在历史中只读查询

### Requirement: 当天编辑与历史阅读分区
日志面 SHALL 只展示日志：上方为当天日志的编辑区，下方为全部历史日志摘要列表。日期栏 SHALL 按 `frontend--design-language` 的日粒度格式 `YYYY.MM.DD 周X` 显示当天日期；日期栏右侧 SHALL NOT 保留修改按钮；当天编辑区 SHALL 保留保存及修改、重写同一条日志的操作。既有当天工作与未来计划内容结构保持不变。

#### Scenario: 当天修改或重写
- **WHEN** 用户在当天已有日志的情况下修改或重写并保存
- **THEN** 更新当天同一条日志，不创建第二条

#### Scenario: 日志面只显示日志
- **WHEN** 切换到日志面
- **THEN** 上方显示当天日志，下方显示历史摘要，不混入任务列表或日志条，允许在原文中手动引用任务，也没有日期栏右侧修改按钮

#### Scenario: 阅读历史全文
- **WHEN** 用户打开某条历史日志摘要
- **THEN** 可以阅读全文，但没有修改、重写或保存历史变更的操作

### Requirement: 可以关联任务
日志 SHALL 支持通过引用任务的方式把任务快速加入当天日志。

#### Scenario: 引用任务
- **WHEN** 用户在日志中引用一个已有任务
- **THEN** 该任务被加入当天日志，且仍与原任务保持关联

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 日志 | Epic | [71163459 日志管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459) | 「日志」指个人日志而非运行日志、每人每天一条、日志记录当天工作与未来计划、日志的新增与历史查询、当天编辑与历史阅读分区、可以关联任务 |
| 日志 | Feature | [71163462 逐日日志写入与保护](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163462) | 「日志」指个人日志而非运行日志、每人每天一条、日志记录当天工作与未来计划、当天编辑与历史阅读分区 |
| 日志 | Story | [71163470 当天日志写入、改写与历史原文保护](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163470) | 「日志」指个人日志而非运行日志、每人每天一条、日志记录当天工作与未来计划、当天编辑与历史阅读分区 |
| 日志 | Feature | [71163496 日志阅读与任务引用](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163496) | 日志的新增与历史查询、当天编辑与历史阅读分区、可以关联任务 |
| 日志 | Story | [71163498 全部历史摘要与只读全文阅读](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163498) | 日志的新增与历史查询、当天编辑与历史阅读分区 |
| 日志 | Story | [71163502 在原文中手动引用任务](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163502) | 可以关联任务 |
