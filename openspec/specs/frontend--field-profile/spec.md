# frontend--field-profile Specification

## Purpose

我的页面保留个人信息与修改入口、本人修改密码入口、确认退出登录；取消职称和晋升通道。退出须使服务端凭据失效。活跃度热力图按当前自然月每天是否保存日志呈现，工作量按同月日志实际引用的不同任务计数。

## Scope

- 规格类型：单页面。
- 对应对象：员工端我的页（个人信息、本人改密、退出登录及当月统计区域）。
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

### Requirement: 提供修改本人密码入口
「我的」页面 SHALL 提供修改本人密码的入口，修改 SHALL 要求当前密码核验；成功 SHALL 提示已修改且不回显密码内容，失败 SHALL 保持原密码有效。页面 SHALL NOT 提供指定他人账号或代他人改密的入口。服务端合同见 `backend--user` 与 `backend--security`。

#### Scenario: 入口存在
- **WHEN** 用户进入「我的」
- **THEN** 存在修改本人密码的入口，且不出现可选择他人账号的字段

#### Scenario: 修改需核验当前密码
- **WHEN** 用户提交修改本人密码
- **THEN** 请求包含当前密码核验；核验失败时密码不变并给出失败提示

#### Scenario: 成功后旧密码失效
- **WHEN** 改密成功
- **THEN** 再次登录使用新密码，界面不回显密码内容

### Requirement: 页面底部提供红色退出登录按钮
“我的”页面 SHALL 在内容底部提供红色按钮，按钮文案 SHALL 为“退出登录”。入口 SHALL 保持可达，原个人信息展示、修改入口及活跃度和工作量展示要求保持不变。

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
确认退出 SHALL 调用服务端退出，使当前会话凭据失效，并清除本机登录凭据、当前用户状态及个人数据缓存，返回登录页。返回导航或重新打开应用 SHALL NOT 恢复已退出的登录状态或上一用户的个人缓存展示，用户需重新登录。仅清除本机状态而不使服务端凭据失效 SHALL NOT 视为完成退出。

该操作 SHALL NOT 删除账号、任务、日志或其他业务数据。本次只约束当前会话的凭据撤销，不规定其他设备的会话策略。

#### Scenario: 服务端凭据失效
- **WHEN** 退出完成后使用该会话的原凭据直接请求需认证资源
- **THEN** 服务端拒绝访问，说明退出不只是清除本机状态

#### Scenario: 撤销未成功
- **WHEN** 确认退出后服务端撤销失败或网络结果无法确认
- **THEN** 显示失败并允许重试，不宣称退出完成；只有确认当前会话已失效后才进入退出完成状态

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
「我的」页面 SHALL 保留活跃度贡献热力图与工作量展示。统计窗口 SHALL 为按东八区自然日计算的当前自然月，从当月 1 日起至当月最后一日；跨月后 SHALL 自动切换到新月份，不使用滚动 30 天或滚动 365 天窗口。

活跃度 SHALL 以当前用户当月每天是否保存过日志为单位：有日志记为 1，无日志记为 0；同一天的后续编辑不重复增加。工作量 SHALL 为当月当前用户日志实际引用过的不同任务数量，同一任务被多天或多篇日志引用只计一次。无日志或无任务引用属于真实零值，页面 SHALL 如实显示，SHALL NOT 用任务完成率、日志字数或虚构公式替代。

#### Scenario: 展示活跃度和工作量
- **WHEN** 当前用户在本月若干天保存日志并引用任务
- **THEN** 热力图按日显示 0 或 1，工作量显示去重后的被引用任务数

### Requirement: 统计随数据变化
个人统计 SHALL 反映当前数据，SHALL NOT 呈现过期数值。

#### Scenario: 统计数据更新
- **WHEN** 按最终确认的统计口径计算所需的数据发生变化后回到「我的」
- **THEN** 展示数值与当前数据一致

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户 | Epic | [71163316 用户管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316) | 陈列个人信息、修改个人信息、提供修改本人密码入口、页面底部提供红色退出登录按钮、退出前确认、退出后不能恢复原登录状态、展示活跃度与工作量、统计随数据变化 |
| 用户 | Feature | [71163337 个人资料与本人操作](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163337) | 陈列个人信息、修改个人信息、提供修改本人密码入口、展示活跃度与工作量、统计随数据变化 |
| 用户 | Story | [71163339 查看与修改本人资料](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163339) | 陈列个人信息、修改个人信息 |
| 用户 | Story | [71163342 展示当月活跃度与任务引用工作量](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163342) | 展示活跃度与工作量、统计随数据变化 |
| 用户 | Story | [71163345 本人修改密码](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163345) | 提供修改本人密码入口 |
| 用户 | Feature | [71163349 登录会话与退出](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163349) | 页面底部提供红色退出登录按钮、退出前确认、退出后不能恢复原登录状态 |
| 用户 | Story | [71163352 退出登录与会话失效](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163352) | 页面底部提供红色退出登录按钮、退出前确认、退出后不能恢复原登录状态 |
