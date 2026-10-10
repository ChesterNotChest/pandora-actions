# frontend--field-profile Specification

## Purpose

我的页面保留个人信息与修改入口、确认退出登录；取消职称和晋升通道。活跃度热力图、工作量保留展示区域，统计口径未确认时明确显示待定说明，不填虚构数值，确认口径后反映真实数据。

## Scope

- 规格类型：单页面。
- 对应对象：员工端我的页（个人信息、退出登录及待定统计区域）。
- 实现状态：本次对齐规格，未实施页面。

## Requirements

### Requirement: 陈列个人信息
「我的」页面 SHALL 陈列当前用户的头像与标识信息。

#### Scenario: 进入我的
- **WHEN** 用户从底部导航进入「我的」
- **THEN** 页面呈现该用户的头像与标识信息

### Requirement: 修改个人信息
「我的」页面 SHALL 提供修改个人信息的入口。

#### Scenario: 修改入口存在
- **WHEN** 用户进入「我的」
- **THEN** 存在可进入个人信息修改的入口

### Requirement: 页面底部提供红色退出登录按钮
“我的”页面 SHALL 在内容底部提供红色按钮，按钮文案 SHALL 为“退出登录”。入口 SHALL 保持可达，原个人信息展示、修改入口及活跃度和工作量口径待定的展示要求保持不变。

#### Scenario: 查看退出入口
- **WHEN** 已登录用户查看“我的”页内容底部
- **THEN** 可见红色“退出登录”按钮，不依赖颜色猜测其用途

### Requirement: 退出前确认
点击退出按钮 SHALL 弹出确认提示，提供取消及确认退出两种操作。取消 SHALL 关闭提示并保持登录状态，确认 SHALL 执行退出，不得在确认前清除凭据或个人数据缓存。

#### Scenario: 取消退出
- **WHEN** 用户点击退出登录后选择取消
- **THEN** 提示关闭，当前登录凭据、用户状态及个人数据缓存保持不变

#### Scenario: 确认退出
- **WHEN** 用户在提示中确认退出
- **THEN** 执行本机退出并返回登录页

### Requirement: 退出后不能恢复原登录状态
确认退出 SHALL 清除本机登录凭据、当前用户状态及个人数据缓存，返回登录页。返回导航或重新打开应用 SHALL NOT 恢复已退出的登录状态或上一用户的个人缓存展示，用户需重新登录。

该操作 SHALL NOT 删除账号、任务、日志或其他业务数据。本次 SHALL NOT 自行确定令牌形式、后端接口或其他设备的会话策略。

#### Scenario: 清理并返回登录
- **WHEN** 确认退出完成
- **THEN** 本机凭据、用户状态及个人数据缓存已清理，显示登录页

#### Scenario: 返回或重新打开
- **WHEN** 退出后使用返回导航或重新打开应用
- **THEN** 不进入原已登录状态，也不显示上一用户的个人缓存

#### Scenario: 业务数据保留
- **WHEN** 用户退出后重新登录查看原业务数据
- **THEN** 退出操作没有删除账号、任务、日志或其他业务记录

### Requirement: 展示活跃度与工作量
「我的」页面 SHALL 保留活跃度贡献热力图与工作量展示。两项统计的计算口径 SHALL 以 QUESTIONS.md Q-60 的后续答复为准，SHALL NOT 自行采用未确认的计算公式或以虚构数值填充。

口径未确认前 SHALL 保留展示区域并明确显示“统计口径待定”，不生成虚构热力图或零值指标。

#### Scenario: 展示保留
- **WHEN** 审查「我的」页面设计
- **THEN** 仍有活跃度贡献热力图与工作量展示位置，计算口径等待 Q-60 答复

### Requirement: 统计随数据变化
个人统计 SHALL 反映当前数据，SHALL NOT 呈现过期数值。

#### Scenario: 统计数据更新
- **WHEN** 按最终确认的统计口径计算所需的数据发生变化后回到「我的」
- **THEN** 展示数值与当前数据一致

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户 | Epic | [71163316 用户业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316) | 陈列个人信息、修改个人信息、页面底部提供红色退出登录按钮、退出前确认、退出后不能恢复原登录状态、展示活跃度与工作量、统计随数据变化 |
| 用户 | Feature | [71163337 个人资料与本人操作](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163337) | 陈列个人信息、修改个人信息、展示活跃度与工作量、统计随数据变化 |
| 用户 | Story | [71163339 陈列并修改个人信息](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163339) | 陈列个人信息、修改个人信息 |
| 用户 | Story | [71163342 活跃度与工作量待定展示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163342) | 展示活跃度与工作量、统计随数据变化 |
| 用户 | Feature | [71163349 登录会话与退出](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163349) | 页面底部提供红色退出登录按钮、退出前确认、退出后不能恢复原登录状态 |
| 用户 | Story | [71163352 退出登录与会话失效](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163352) | 页面底部提供红色退出登录按钮、退出前确认、退出后不能恢复原登录状态 |
