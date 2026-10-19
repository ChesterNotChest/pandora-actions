# frontend--field-task-detail Specification

## Purpose

独立任务详情页面呈现名称、详情、关联人、截止时间及真实四状态，进度区域直接显示状态而不换算百分比；任务审核与终止遵循后端合同，不恢复日志条、职称或已废除的任务优先级与紧急程度字段。

## Scope

- 规格类型：单页面。
- 对应对象：员工端任务完整详情页。
- 入口：主页任务项点击、视图页周与日视图的任务项、个人十大任务面的标题。同一任务经任一入口进入 SHALL 呈现同一份详情内容。
- 实现状态：本次仅同步已确认规格，详情页尚未实现。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。页眉与可刷新数据区域 SHALL 同时遵循 `frontend--design-language` 的统一交互合同：不设置页眉刷新入口，刷新使用下拉手势，并保留本规格已确认的业务动作和布局。

## Requirements

### Requirement: 任务的可见属性
任务详情页 SHALL 呈现名称、进度、详情、关联人、截止时间。关联人的记录与多对多约束 SHALL 引用 `backend--task-user`。

任务优先级与紧急程度的概念及字段已废除（见 `backend--task`），详情页 SHALL NOT 呈现这两项，也 SHALL NOT 由其它数据推导出替代取值。

#### Scenario: 查看一个任务
- **WHEN** 用户查看任一任务
- **THEN** 可见其名称、进度、详情、关联人、截止时间，不出现优先级或紧急程度

### Requirement: 详情如实呈现状态与状态型进度
任务详情 SHALL 如实呈现待审核、已驳回、进行中或已关闭状态；进度区域 SHALL 直接显示真实状态名称，不显示或推算百分比，也不常驻重复解释状态或审核资格。一般编辑 SHALL NOT 绕过审核，审核和终止资格引用 backend--task 与 backend--role-permission。操作区只呈现当前可用动作；没有可用动作时 SHALL NOT 为规则介绍保留说明卡片。缺少审核人等阻止操作的实际问题 SHALL 给出简短可行动提示，删除、终止等后果 SHALL 在确认操作时说明。

#### Scenario: 待审核不冒充进行中
- **WHEN** 打开待审核任务详情
- **THEN** 状态保持待审核，不能用一般编辑直接改成进行中

#### Scenario: 进度不换算百分比
- **WHEN** 查看任一状态的任务详情
- **THEN** 进度区域显示真实状态，不用零值、日志数或时间比例生成百分比

### Requirement: 详情返回进入它的来源页面

任务详情 SHALL 提供返回来源页面的导航，来源包括首页、日历周或日视图、个人十大任务面；返回 SHALL 保留来源页面已有的四宫格版式、所选日期与视图、列表位置及未保存选择，SHALL NOT 一律回首页或当前日期。来源页已确认的返回合同继续适用，不因复用详情而改变。

#### Scenario: 不同来源返回各自原位
- **WHEN** 用户分别从首页、某历史周或日、个人十大任务面进入详情后返回
- **THEN** 回到各自进入前的页面与查看位置，不跳到其他入口或丢失未保存选择

## CodeArts 关联

尚未录入及同步：详情返回来源页面并保留来源上下文。以下既有链接不表示已覆盖该新增要求。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 任务 | Epic | [71163452 任务管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 任务的可见属性、详情如实呈现状态与状态型进度（任务 段） |
| 任务 | Feature | [71163512 个人十大任务列表与任务详情](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163512) | 任务的可见属性、详情如实呈现状态与状态型进度 |
| 任务 | Story | [71163515 任务详情可见属性与真实状态](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163515) | 任务的可见属性、详情如实呈现状态与状态型进度 |
| 任务-用户关系 | Epic | [71163525 任务关联与个人任务名单](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525) | 任务的可见属性（任务-用户关系 段） |
| 任务-用户关系 | Feature | [71163550 个人任务名单与详情页关联人展示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163550) | 任务的可见属性 |
| 任务-用户关系 | Story | [71163552 任务详情页可见关联人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163552) | 任务的可见属性 |
