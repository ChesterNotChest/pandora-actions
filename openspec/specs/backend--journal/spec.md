# backend--journal Specification

## Purpose

定义逐天日志这一张实体表的身份、原文和创建人，以人和日期确定唯一记录。日志模块负责当天写入、历史读取、日期区间查询及向报告模块提供已保存原文，日志的页面表现由页面规格负责。

## Requirements

### Requirement: 日志记录标识原文日期和创建人
系统 SHALL 持久化日志，每条日志 SHALL 包含日志 id、日志原文、日期和创建人 id。创建人 id SHALL 指向存在的用户，日期 SHALL 是业务日期而非文本中的日期；原文 SHALL 保持用户提交的内容，SHALL NOT 用 AI 改写结果替换。

#### Scenario: 读取日志身份与内容
- **WHEN** 读取一条日志
- **THEN** 能确定其标识、原文、业务日期与创建人，原文与已接受的用户输入一致

#### Scenario: 创建人不存在
- **WHEN** 新建日志所指向的用户不存在
- **THEN** 写入失败，不生成孤立日志

### Requirement: 日志以人加日期为单位持久化
日志 SHALL 以「创建人 id、日期」作为逻辑唯一键。同一人同一天重复提交或并发提交 SHALL NOT 产生第二条日志；当天改写 SHALL 更新同一条记录，保留日志 id、创建人和日期。

#### Scenario: 同一人同一天唯一
- **WHEN** 同一创建人在同一天已有日志并再次提交
- **THEN** 当天允许改写时更新已有记录，不产生第二条

#### Scenario: 并发保存
- **WHEN** 同一创建人同一天的两个写入同时到达
- **THEN** 存储仍只有一条该人该日的日志

### Requirement: 日志当天可改写历史原文只读
日志模块 SHALL 以服务端配置的东八区（UTC+08:00）业务时区确定当前日期。新建日志 SHALL 归属当前日期；只有日期为当前日期的日志 SHALL 允许修改或整篇重写原文。历史日志原文 SHALL 保持只读，SHALL NOT 通过修改日期或创建人绕过限制；权限矩阵放行仍须满足此日期限制。

#### Scenario: 当天重写
- **WHEN** 有写权限的操作者重写当天日志
- **THEN** 更新该日志原文，记录身份与日期保持不变

#### Scenario: 历史不可编辑
- **WHEN** 操作者请求修改此前日期的日志原文，包括管理员请求
- **THEN** 拒绝改写，历史原文保持不变

#### Scenario: 跨日校验
- **WHEN** 客户端在前一天打开编辑，但写入时服务端业务日期已变更
- **THEN** 按写入时的业务日期拒绝改写，不以客户端打开时间放行

### Requirement: 日志读写采用日志资源权限
日志模块 SHALL 根据创建人提供资源归属事实，并引用 `backend--role-permission` 的 `jrnl` 查看和增改配置。非管理员 SHALL 只能写自己的日志；请求中的创建人 SHALL NOT 代替经过认证的操作者身份。

#### Scenario: 查看下级日志
- **WHEN** 配置为自己或下级的操作者读取严格低于其职位的用户日志
- **THEN** 按职位层级和日志创建人放行，无需以共同部门替代职位比较

#### Scenario: 非管理员写他人日志
- **WHEN** 非管理员请求创建或改写另一名用户的日志
- **THEN** 按日志增改的自己准则拒绝，不保存原文或触发报告

### Requirement: 日志原文保存独立于报告生成
用户提交的日志原文 SHALL 在报告模型调用前保存。原文保存失败 SHALL NOT 触发报告；报告生成或报告写入失败 SHALL NOT 回滚原文保存。自动生成 SHALL 由系统按 `backend--ai-report` 执行，保存结果与生成失败 SHALL 分别可识别。

#### Scenario: 报告失败不丢失输入
- **WHEN** 已保存日志后的报告生成失败
- **THEN** 日志原文和日期归属仍可查询，报告失败单独如实反馈

#### Scenario: 原文保存失败
- **WHEN** 日志写入因权限、日期或存储失败而未提交
- **THEN** 不用未保存内容触发报告，不返回原文保存成功

### Requirement: 日志不产生 AI 拆解的衍生记录
日志模块 SHALL 将已保存的原文直接作为报告输入，SHALL NOT 调用 AI 对原文分条、拆解任务或生成衍生日志表记录。保留用户引用任务的能力 SHALL NOT 依赖 AI 拆解，也 SHALL NOT 使 AI 自动建立任务关联。

#### Scenario: 用户提交包含多个工作事项
- **WHEN** 用户保存含多个工作事项的原文
- **THEN** 原文整体保存并供报告分析，不产生 AI 拆出的日志条

### Requirement: 日志按创建人及日期区间查询
日志模块 SHALL 支持按创建人和业务日期区间查询，并逐条核验查看权限。最近十天查询 SHALL 取当前业务日期及此前九天，按日期倒序返回实际存在的日志；没有日志的日期 SHALL NOT 伪造记录补齐十条。

#### Scenario: 最近十天中有缺席日期
- **WHEN** 查询本人最近十天且只有四个日期保存了日志
- **THEN** 返回这四条及各自日期，不把十天解释为任意最近十条

#### Scenario: 日期区间越界
- **WHEN** 日期区间起点晚于终点
- **THEN** 返回可识别的参数失败，不返回无边界的全部日志

## 边界与依赖

用户身份和职位来自 `backend--user`，权限来自 `backend--role-permission`，已保存原文供 `backend--ai-report` 使用。全局逻辑删除及多公司预留引用 `backend--data-model-common`；物理字段、实体和仓储拆分遵循 `backend--data-access`。业务时区须显式配置并由服务端统一使用，客户端本地日期不作为写入判据。日志引用任务保留需求，本轮不新增或迁移其独立关系表。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 日志 | Epic | [71163459 日志业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459) | 日志记录标识原文日期和创建人、日志以人加日期为单位持久化、日志当天可改写历史原文只读、日志读写采用日志资源权限、日志原文保存独立于报告生成、日志不产生 AI 拆解的衍生记录、日志按创建人及日期区间查询 |
| 日志 | Feature | [71163462 逐日日志写入与保护](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163462) | 日志记录标识原文日期和创建人、日志以人加日期为单位持久化、日志当天可改写历史原文只读、日志原文保存独立于报告生成、日志不产生 AI 拆解的衍生记录 |
| 日志 | Story | [71163466 记录日志原文、业务日期与创建人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163466) | 日志记录标识原文日期和创建人 |
| 日志 | Story | [71163470 当天日志写入、改写与历史原文保护](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163470) | 日志以人加日期为单位持久化、日志当天可改写历史原文只读 |
| 日志 | Story | [71163475 先保存原文再触发报告，报告失败不回滚](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163475) | 日志原文保存独立于报告生成 |
| 日志 | Story | [71163478 原文整体保存不做 AI 拆解](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163478) | 日志不产生 AI 拆解的衍生记录 |
| 日志 | Feature | [71163484 授权与查询](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163484) | 日志读写采用日志资源权限、日志按创建人及日期区间查询 |
| 日志 | Story | [71163487 日志读写权限与资源归属](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163487) | 日志读写采用日志资源权限 |
| 日志 | Story | [71163490 最近十天查询与主页最近日志显示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163490) | 日志按创建人及日期区间查询 |
