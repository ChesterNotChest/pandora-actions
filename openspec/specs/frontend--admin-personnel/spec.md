# frontend--admin-personnel Specification

## Purpose

管理端人员管理页面保留列表与人员生命周期入口，用户资料与服务端权限来自 backend--user；不再展示、录入或编辑职称，不建立职业序列或晋升通道结构。密码重置是独立授权动作，资料编辑不指定他人新密码，初始与重置密码一次性交付。已确认的电话号码属于用户数据，其他新增信息仍待确定。

## Scope

- 规格类型：单页面。
- 对应对象：管理端人员管理页。
- 实现状态：本次对齐规格，未实施页面。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。

## Requirements

### Requirement: 人员增删仅限管理员
人员的添加与删除 SHALL 只由具备管理员角色的人员执行，SHALL NOT 允许其余角色执行。

#### Scenario: 管理员增删人员
- **WHEN** 管理员添加或删除一名人员
- **THEN** 系统执行该操作

#### Scenario: 非管理员增删人员
- **WHEN** 非管理员角色的用户尝试添加或删除人员
- **THEN** 系统拦截该操作

### Requirement: 完整的人员生命周期
人员管理 SHALL 覆盖完整的人员生命周期，SHALL NOT 只提供一个示意性的添加按钮。

「离职」SHALL 以 `DISABLED` 表达，SHALL NOT 从存储中移除该人员的记录。

> 需求材料自述没有对公司的运作（人员录入、人员离职等）作过说明，并反问是否只需一个示意按钮。答复选了完整生命周期，同时把「离职」的语义定在 `DISABLED` 上。

#### Scenario: 覆盖完整生命周期
- **WHEN** 检查人员管理提供的能力
- **THEN** 覆盖人员的录入、变更与离职，不只是一个添加按钮

#### Scenario: 离职不删除记录
- **WHEN** 一名人员离职
- **THEN** 其记录被标记为 `DISABLED` 并保留

### Requirement: 重置他人密码是独立授权动作
管理端人员管理 SHALL 提供独立的密码重置动作，只对具备管理员权限的操作者可见并执行；SHALL NOT 在资料编辑表单中提供或接受他人新密码，资料编辑 SHALL NOT 改写密码。重置 SHALL 由系统自动生成新密码并一次性展示给操作者用于交付，SHALL NOT 在人员列表或详情中显示、回显或再次读出；SHALL NOT 依赖邮箱或短信等外部通道。新建人员 SHALL 同样不录入初始密码，由系统生成并一次性交付。服务端合同见 `backend--user`。

#### Scenario: 独立重置入口
- **WHEN** 管理员在人员管理中重置某人员的密码
- **THEN** 通过独立动作完成，资料编辑表单内不存在新密码字段

#### Scenario: 一次性交付
- **WHEN** 新建人员或重置密码完成
- **THEN** 操作者当次可见自动生成的密码用于交付，人员列表与详情此后不显示该密码

#### Scenario: 非管理员不可重置
- **WHEN** 不具备管理员权限的操作者查看或尝试重置他人密码
- **THEN** 不提供该入口，且服务端按管理员限制拒绝

### Requirement: 人员管理以列表形式呈现
人员管理 SHALL 以列表形式呈现。当前阶段以可用性优先。

#### Scenario: 列表形态
- **WHEN** 管理员进入人员管理
- **THEN** 人员以列表形式呈现

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户 | Epic | [71163316 用户管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316) | 人员增删仅限管理员、完整的人员生命周期、重置他人密码是独立授权动作、人员管理以列表形式呈现 |
| 用户 | Feature | [71163319 人员身份与个人信息](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163319) | 人员增删仅限管理员、完整的人员生命周期、重置他人密码是独立授权动作、人员管理以列表形式呈现 |
| 用户 | Story | [71163322 管理员录入与变更人员](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163322) | 人员增删仅限管理员、完整的人员生命周期 |
| 用户 | Story | [71163325 人员列表与生命周期呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163325) | 完整的人员生命周期、人员管理以列表形式呈现 |
| 用户 | Story | [71163328 查看人员资料](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163328) | 人员管理以列表形式呈现 |
| 用户 | Story | [71163334 职位取值与层级事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163334) | 人员管理以列表形式呈现 |
| 用户 | Story | [71163957 管理员独立授权重置他人密码](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163957) | 重置他人密码是独立授权动作 |
