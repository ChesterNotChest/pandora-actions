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

### Requirement: 人员详情呈现部门与团队归属

人员详情 SHALL 读取并呈现该人员的真实部门归属、负责团队与加入团队，部门与团队名称来自组织关系读取。归属为空 SHALL 是成功的空结果；读取失败 SHALL 显示失败与可重试入口，SHALL NOT 将失败伪装成“无归属”。

#### Scenario: 展示多部门与多团队归属
- **WHEN** 人员归属多个部门并负责或加入多个团队
- **THEN** 详情逐项显示部门、团队及其角色，不覆盖或合并多对多关系

#### Scenario: 空归属
- **WHEN** 人员没有任何部门或团队关系且读取成功
- **THEN** 显示暂无归属，不提供失败重试

#### Scenario: 归属读取失败
- **WHEN** 组织关系读取失败
- **THEN** 人员资料仍可查看，归属区域显示真实失败并可重试

### Requirement: 人员归属按授权进入维护入口

人员详情 SHALL 按组织维护资格提供归属维护入口：管理员与创始人可进入任意部门或团队；部门老总仅可进入本人负责部门的团队负责人部门关系维护；团队长仅可进入本人负责团队的成员维护；其它角色 SHALL NOT 获得写入口。入口 SHALL 携带该人员与目标节点进入组织页，服务端仍是最终授权方。

#### Scenario: 管理员进入部门维护
- **WHEN** 管理员在人员详情点击某部门归属的维护入口
- **THEN** 组织页选中该部门并携带该人员上下文，返回后归属刷新

#### Scenario: 团队长进入本人团队
- **WHEN** 团队长在本人负责团队的人员详情点击团队成员维护
- **THEN** 进入该团队成员维护，不能进入部门关系维护

#### Scenario: 无权不提供写动作
- **WHEN** 普通成员或无权操作者查看人员归属
- **THEN** 只呈现真实归属，不提供部门或团队写入口

### Requirement: 新增人员后可继续分配归属

新增人员成功后，页面 SHALL 在一次性凭据交付完成后提供继续分配部门/团队的明确路径；操作者取消该路径 SHALL NOT 影响已创建的人员记录。继续分配 SHALL 携带新人员上下文进入组织页，避免落入无关默认节点。

#### Scenario: 创建后继续分配
- **WHEN** 管理员创建人员并选择继续分配归属
- **THEN** 组织页携带新人员标识进入可维护部门，返回后人员列表刷新

#### Scenario: 创建后稍后分配
- **WHEN** 管理员创建人员后选择稍后分配
- **THEN** 人员创建结果保留，列表可看到该人员，稍后仍可从详情进入归属维护

### Requirement: 人员页按用户上下文进入并刷新

人员页 SHALL 接受外部携带的用户标识直接打开该人员详情，SHALL NOT 仅显示列表首位。返回人员列表或从组织页返回时 SHALL 重新读取人员资料与归属；用户标识变化或会话变化时 SHALL NOT 让旧响应覆盖新人员。

#### Scenario: 从组织成员进入人员详情
- **WHEN** 组织页携带用户标识进入人员页
- **THEN** 人员页直接打开该用户详情，而不是默认选中列表首行

#### Scenario: 返回刷新
- **WHEN** 从人员详情进入组织页维护后返回
- **THEN** 人员详情与列表重新读取，显示最新归属与资料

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
