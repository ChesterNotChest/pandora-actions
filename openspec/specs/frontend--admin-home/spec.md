# frontend--admin-home Specification

## Purpose

管理员登录后的首页和统计信息。首页 SHALL 展示在岗人数、部门数、团队数、目标数与绿墙五项真实数据，SHALL NOT 展示任务统计，也不设效率指标。指标只在读取时跨来源聚合，各来源表各自负责计数。跨页面布局与导航由 frontend--admin-shell 承载；个人「我的」页按当前自然月统计活跃度与工作量，不被本页指标代替。

## Scope

- 规格类型：单页面。
- 对应对象：管理端首页。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。

## Requirements

### Requirement: 管理端有首页并展示统计信息
管理端 SHALL 有一个首页，首页 SHALL 展示统计信息，指标 SHALL 为在岗人数、部门数、团队数、目标数与绿墙五项。首页 SHALL NOT 展示任务总数、进行中任务数、已关闭任务数等任务统计，也 SHALL NOT 引入效率、完成率一类尚未确认的度量。

#### Scenario: 登录后进入首页
- **WHEN** 管理员登录管理端
- **THEN** 进入首页，其中展示在岗人数、部门数、团队数、目标数与绿墙五项

#### Scenario: 不展示任务统计
- **WHEN** 检查首页指标
- **THEN** 不存在任务总数、进行中任务数或已关闭任务数

### Requirement: 首页各指标取自各自实体的真实计数
在岗人数 SHALL 取自 `backend--user` 中未标记 `DISABLED` 的用户记录数，离职者不计；部门数 SHALL 取自 `backend--department` 未逻辑删除的记录数；团队数 SHALL 取自 `backend--team` 未逻辑删除的记录数；目标数 SHALL 取自 `backend--goal` 未逻辑删除的目标记录数。各数值 SHALL NOT 使用估算、占比或虚构填充；真实计数为零时 SHALL 显示零。

#### Scenario: 离职者不计入在岗人数
- **WHEN** 一名用户的记录被标记 `DISABLED`
- **THEN** 该用户不计入在岗人数

#### Scenario: 空集合显示零
- **WHEN** 公司尚无部门或尚无目标
- **THEN** 对应数值显示为零，不显示占位符或模拟数据

#### Scenario: 已归档目标仍计入目标数
- **WHEN** 一条未逻辑删除的目标从进行中变为已归档
- **THEN** 首页目标数不减少，因为归档是目标状态而不是逻辑删除

### Requirement: 绿墙按业务日期聚合真实日志量
绿墙 SHALL 从 `backend--journal` 的逐日日志记录按配置业务时区（默认 +08:00）业务日期聚合出每日真实日志量，一格对应一个业务日期。只计已保存原文的有效日志记录；同一人同一天重写同一条日志 SHALL NOT 重复增加该日计数。贡献格的深浅 SHALL 只表达该日真实日志量的多少，SHALL NOT 引入与量无关的等级名或效率评价；首页 SHALL 为绿墙给出必要说明，指明其按日日志量口径。绿墙 SHALL NOT 恢复 AI 拆解、日志条或相关衍生字段，SHALL NOT 呈现单条日志原文、作者或可定位到个人的明细。

绿墙的可见范围 SHALL 按 `backend--role-permission` 的 `jrnl` 查看准则判定，SHALL NOT 扩大该列：管理员按完全放行得到公司口径的每日量，创始人、部门老总按其查看范围得到相应每日量，页面 SHALL NOT 用聚合值绕过日志查看范围。

#### Scenario: 当天重写不重复计数
- **WHEN** 同一名用户同一天先保存日志再重写同一篇原文
- **THEN** 该业务日期的日志量仍为一，不因改写增加

#### Scenario: 不暴露个人明细
- **WHEN** 查看绿墙
- **THEN** 只见按日的聚合量，不见单条原文或作者明细

#### Scenario: 格的深浅只反映真实量
- **WHEN** 两个业务日期的日志量不同
- **THEN** 两格可区分，且区分只依据该日真实日志量

### Requirement: 首页统计跨模块聚合且不建立统计表
各项计数 SHALL 由 `backend--user`、`backend--department`、`backend--team`、`backend--goal`、`backend--journal` 各自负责查询与计数，首页 SHALL 只在读取时跨这些来源聚合。系统 SHALL NOT 为目标、日志或首页统计另建持久化的统计表、汇总实体或缓存快照，SHALL NOT 把计数责任移出各来源表规格。单项来源查询失败 SHALL NOT 使整个首页失败或改用虚构数值：该指标 SHALL 可识别地显示为暂不可用，其余指标照常显示。

#### Scenario: 计数责任留在来源表
- **WHEN** 检查首页统计的实现依赖
- **THEN** 每项计数由对应来源模块提供，不存在另建的统计表或汇总实体

#### Scenario: 单项来源失败
- **WHEN** 团队数查询失败而其余来源正常
- **THEN** 团队数显示为暂不可用，其余指标仍按真实数据展示，不显示推测数值

### Requirement: 绿墙及范围展示尺寸

首页 SHALL 增大绿墙日格、标签和日期范围字号，在卡内留白；宽屏统计范围在右侧区域居中，窄屏保持可读和可滚动。

#### Scenario: 绿墙与范围在卡内展示
- **WHEN** 用户在宽屏或窄屏打开首页
- **THEN** 绿墙与统计范围保持卡内留白且内部元素增大；范围位于右侧区域内或窄屏网格下方，不溢出

### Requirement: 首页绿墙内容填充卡片

首页绿墙 SHALL 在宽屏有界卡片内随可用空间放大网格、图例与统计范围，减少大片空白；窄屏及无界滚动布局保留可读内容，刷新、错误和读取行为保持。

#### Scenario: 宽屏绿墙随卡片放大
- **WHEN** 首页宽屏绿墙卡片有足够可用空间
- **THEN** 网格、图例和统计范围同步放大填充卡内空间，保持留白且不溢出；矮窗口及窄屏仍可读、刷新可用

## 边界与依赖

任务统计已从首页移除。各指标来源见 `backend--user`、`backend--department`、`backend--team`、`backend--goal`、`backend--journal`，查看权限引用 `backend--role-permission`，管理端准入与导航见 `frontend--admin-shell`。本页指标是管理端口径，SHALL NOT 代替 `frontend--field-profile` 的当前自然月活跃度与工作量口径，也不承担 `backend--task` 的自然月任务完成率统计。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 管理端有首页并展示统计信息、首页各指标取自各自实体的真实计数、绿墙按业务日期聚合真实日志量、首页统计跨模块聚合且不建立统计表 |
| 公共能力 | Feature | [71163944 管理端首页跨模块指标](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163944) | 管理端有首页并展示统计信息、首页各指标取自各自实体的真实计数、绿墙按业务日期聚合真实日志量、首页统计跨模块聚合且不建立统计表 |
| 公共能力 | Story | [71163510 管理端首页指标：跨模块真实计数](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163510) | 管理端有首页并展示统计信息 |
| 公共能力 | Story | [71163947 管理端首页五项指标取自各表真实计数](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163947) | 管理端有首页并展示统计信息、首页各指标取自各自实体的真实计数、绿墙按业务日期聚合真实日志量、首页统计跨模块聚合且不建立统计表 |
