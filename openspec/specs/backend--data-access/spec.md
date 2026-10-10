# backend--data-access Specification

## Purpose

服务端与数据库之间的那层规矩：连接池按环境区分，数据形状按其变更原因分处 `schema/`（实体）与 `requests/`（通讯形状），表结构只由版本化迁移脚本演进 —— 应用启动时不建表、不改表。密码的散列转换与持久化在此层有唯一落点，集合读取与单对象读取按场景选择字段并分页。

## Requirements

### Requirement: MySQL 连接
服务端 SHALL 通过连接池连接 MySQL，连接参数 SHALL 按环境区分。

#### Scenario: 建立连接池
- **WHEN** 以任一环境标识启动服务且数据库可达
- **THEN** 连接池初始化成功，启动日志中可见连接池已建立的记录

#### Scenario: 数据库不可达
- **WHEN** 启动服务但数据库不可达
- **THEN** 启动失败并给出可定位的失败信息，而非静默以降级状态运行

#### Scenario: 连接参数按环境区分
- **WHEN** 分别以开发环境与生产环境标识启动
- **THEN** 两者连接各自环境所配置的数据库

### Requirement: 数据实体与通讯形状分处两个目录
持久化实体与枚举 SHALL 存放于 `schema/`。接口的请求与响应形状 SHALL 存放于 `requests/`。

两者分开，是因为它们的**变更原因不同**：实体随表结构变，通讯形状随接口契约变。放在一处会让「改表」与「改接口」看起来是同一件事，也会让下面那条「实体不泄露到接口层」失去一处结构上的提醒 —— 而结构上的提醒比注释可靠。

#### Scenario: 目录职责单一
- **WHEN** 检查 `schema/` 与 `requests/`
- **THEN** `schema/` 只含实体与枚举，`requests/` 只含接口的请求与响应形状；两者都不含业务逻辑或数据访问代码

#### Scenario: 实体不泄露到接口层
- **WHEN** 审查任一接口的响应结构
- **THEN** 对外暴露的是 `requests/` 中的形状而非 `schema/` 中的实体，实体字段的增删不会直接改变接口返回结构

#### Scenario: 通讯形状与契约同源
- **WHEN** 接口的请求或响应形状发生变化
- **THEN** 变化体现在 `requests/` 中，导出的契约随之更新，而实体不受影响

### Requirement: 一个表一个文件

`repositories/` 与 `schema/` 中，每张表 SHALL 各自对应一个仓储文件与一个实体文件，SHALL NOT 把多张表的访问或实体合并到一个文件里。

关联表（多对多的中间表，如 `task_user`、`user_department`、`user_team`、`journal_task`）SHALL 同样各自成文件 —— 它们也是表，不因「只是关联」而降格。

文件名 SHALL 用领域的 PascalCase 名，而不是表名（`UserRepository` 对应 `app_user`）：表名是存储侧的事，代码里认的是领域概念。

> 为什么不合并且：一一对应让「改一张表要动哪些代码」有一个机械的答案 —— 恰好一个仓储文件加一个实体文件。这条能被核对，而「按需合并」不能。

#### Scenario: 一一对应
- **WHEN** 列出全部表，与 `repositories/`、`schema/` 中的文件对照
- **THEN** 每张表都有且仅有一个对应的仓储文件与实体文件

#### Scenario: 关联表不例外
- **WHEN** 检查多对多的中间表
- **THEN** 它们各自有独立的仓储与实体文件，未被并入两侧的任何一方

#### Scenario: 不承载单表访问的文件不是例外
- **WHEN** 检查 `repositories/` 中不对应任何表的文件
- **THEN** 只有基类（如 `LogicalRepository`）与 `package-info` 这类基础设施文件

### Requirement: 表结构由版本化迁移脚本演进
数据库表结构 SHALL 由版本化的迁移脚本管理，应用启动时 SHALL NOT 自动创建或修改表结构。

#### Scenario: 启动时不改表
- **WHEN** 服务启动
- **THEN** 不执行任何建表、改表或删表操作

#### Scenario: 实体与表结构不一致
- **WHEN** 实体定义与数据库实际表结构不匹配
- **THEN** 启动失败并给出明确的差异信息，而非静默通过

#### Scenario: 迁移脚本可重放
- **WHEN** 在一个空数据库上启动服务
- **THEN** 全部迁移脚本按顺序执行，最终得到与既有环境一致的表结构

#### Scenario: 迁移脚本只增不改
- **WHEN** 查看已提交的迁移脚本历史
- **THEN** 已执行过的脚本文件未被修改，结构变更以新增脚本的方式表达

### Requirement: 密码的散列转换与持久化集中在一处
仓储层 SHALL 统一承担密码的散列转换与持久化，使人员建立、引导创建、本人改密与管理员重置都经同一入口完成，SHALL NOT 各路径各写一套。服务层 SHALL 调用该仓储入口，不自行先行散列；仓储层 SHALL NOT 以明文或可逆形式写入存储，也 SHALL NOT 对已散列值再次散列。领域实体中的密码字段 SHALL NOT 随资料读取形状带出到接口层；建立人员或管理员重置时对系统刚生成密码的一次性交付是独立动作，不构成读取形状的一部分。密码原文（含一次性交付值）SHALL NOT 落日志。

#### Scenario: 所有写入路径同一入口
- **WHEN** 检查人员建立、引导创建、本人改密与管理员重置四条路径
- **THEN** 它们调用同一个散列转换与持久化入口，不存在各自实现的散列代码

#### Scenario: 不双重散列
- **WHEN** 沿任一写入路径跟踪一次密码写入
- **THEN** 密码原文只被转换一次，落库的是带盐散列

#### Scenario: 读取不带出散列
- **WHEN** 从仓储读取用户实体并组装资料读取形状
- **THEN** 接口形状中不含密码散列或明文

散列算法性质与凭据校验合同见 `backend--security`；仓储入口统一执行安全转换，服务层负责业务授权与事务。

### Requirement: 读取按场景选择字段并分页
仓储的数据访问 SHALL 支持按使用场景选择字段：集合读取以分页方式取回摘要字段，单对象读取取回详情字段；SHALL NOT 为省事把所有列一律取回再在接口层裁剪。读取形状、权限、稳定排序与分页结束判据的共享合同引用 `standard--api-read-pattern`。

#### Scenario: 集合读取分页取摘要
- **WHEN** 仓储为一个集合读取提供数据
- **THEN** 查询按页取回该场景的摘要字段，并带稳定排序所需的键

#### Scenario: 单对象读取取详情
- **WHEN** 仓储为一个单对象读取提供数据
- **THEN** 查询取回该场景的详细字段，而不是摘要的重复

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户 | Epic | [71163316 用户业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316) | 密码的散列转换与持久化集中在一处（用户 段） |
| 用户 | Feature | [71163337 个人资料与本人操作](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163337) | 密码的散列转换与持久化集中在一处 |
| 用户 | Story | [71163345 本人修改密码](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163345) | 密码的散列转换与持久化集中在一处 |
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | MySQL 连接、数据实体与通讯形状分处两个目录、一个表一个文件、表结构由版本化迁移脚本演进、读取按场景选择字段并分页（公共能力 段） |
| 公共能力 | Feature | [71163355 数据访问与迁移](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163355) | MySQL 连接、数据实体与通讯形状分处两个目录、一个表一个文件、表结构由版本化迁移脚本演进 |
| 公共能力 | Story | [71163356 MySQL 连接池按环境区分](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163356) | MySQL 连接 |
| 公共能力 | Story | [71163357 实体与通讯形状分处两个目录](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163357) | 数据实体与通讯形状分处两个目录 |
| 公共能力 | Story | [71163408 一个表一个仓储与实体文件](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163408) | 一个表一个文件 |
| 公共能力 | Story | [71163409 表结构由版本化迁移脚本演进](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163409) | 表结构由版本化迁移脚本演进 |
| 公共能力 | Feature | [71163410 接口契约链路](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163410) | 读取按场景选择字段并分页 |
| 公共能力 | Story | [71163950 读取契约：分页摘要与单对象详情](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163950) | 读取按场景选择字段并分页 |
