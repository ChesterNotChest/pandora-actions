# standard--backend-data-access Specification

## Purpose

服务端与数据库之间的那层规矩：连接池按环境区分，数据形状按其变更原因分处 `schema/`（实体）与 `requests/`（通讯形状），表结构只由版本化迁移脚本演进 —— 应用启动时不建表、不改表。集合读取与单对象读取按场景选择字段并分页。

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

`repositories/` 与 `schema/` 中，每张**当前存在**的表 SHALL 各自对应一个仓储文件与一个实体文件，SHALL NOT 把多张当前表的访问或实体合并到一个文件里。

关联表 SHALL 同样各自成文件，例如仍作为业务关系的 `task_user` 不因「只是关联」而降格。`user_department`、`user_team` 已在目标模型退役，不得继续作为当前关联表示例、实体或仓储文件；其历史迁移按「表结构由版本化迁移脚本演进」保留不可变，最终由 V52 前向迁移删除。`journal_task` 等已不存在于目标 schema 的名称也不得作为当前表示例。

文件名 SHALL 用领域的 PascalCase 名，而不是表名（`UserRepository` 对应 `app_user`）：表名是存储侧的事，代码里认的是领域概念。

> 为什么不合并且：一一对应让「改一张表要动哪些代码」有一个机械的答案 —— 恰好一个仓储文件加一个实体文件。这条能被核对，而「按需合并」不能。

#### Scenario: 一一对应
- **WHEN** 列出目标 schema 的全部当前表，与 `repositories/`、`schema/` 中的文件对照
- **THEN** 每张当前表都有且仅有一个对应的仓储文件与实体文件；已退役的 `user_department`/`user_team` 不在当前表清单，也不得要求实体/仓储文件

#### Scenario: 关联表不例外
- **WHEN** 检查仍存在的多对多中间表
- **THEN** 它们各自有独立的仓储与实体文件（如 `task_user`），未被并入两侧任何一方；已退役关联表不得作为当前反例保留文件

#### Scenario: 不承载单表访问的文件不是例外
- **WHEN** 检查 `repositories/` 中不对应任何当前表的文件
- **THEN** 只有基类（如 `LogicalRepository`）与 `package-info` 这类基础设施文件；旧 `UserDepartment*`/`UserTeam*` 仓储文件不存在

### Requirement: 表结构由版本化迁移脚本演进
数据库表结构 SHALL 由版本化的迁移脚本管理，应用启动时 SHALL NOT 自动创建或修改表结构。

#### Scenario: 启动时不改表
- **WHEN** 服务启动
- **THEN** 不执行任何建表、改表或删表操作

#### Scenario: 实体与表结构不一致
- **WHEN** 实体定义与数据库实际表结构不匹配
- **THEN** 启动失败并给出明确的差异信息，而非静默通过

#### Scenario: 迁移脚本可重放
- **WHEN** 先在空数据库上独立执行版本化迁移，再启动服务
- **THEN** 全部迁移脚本在启动前按顺序执行，得到目标表结构；应用启动只读校验该结构，不执行 DDL

#### Scenario: 迁移脚本只增不改
- **WHEN** 查看已提交的迁移脚本历史
- **THEN** 已执行过的脚本文件未被修改，结构变更以新增脚本的方式表达

### Requirement: 读取按场景选择字段并分页
仓储的数据访问 SHALL 支持按使用场景选择字段：集合读取以分页方式取回摘要字段，单对象读取取回详情字段；SHALL NOT 为省事把所有列一律取回再在接口层裁剪。读取形状、权限、稳定排序与分页结束判据的共享合同引用 `standard--api-read-pattern`。

#### Scenario: 集合读取分页取摘要
- **WHEN** 仓储为一个集合读取提供数据
- **THEN** 查询按页取回该场景的摘要字段，并带稳定排序所需的键

#### Scenario: 单对象读取取详情
- **WHEN** 仓储为一个单对象读取提供数据
- **THEN** 查询取回该场景的详细字段，而不是摘要的重复

### Requirement: 任务普通与归档 getter 分离
任务 repo SHALL 在同一任务仓储文件内提供互不混用且结果范围互斥的普通 getter 与管理员归档只读 getter。普通 getter 的单项、集合、计数、批量及自动处理候选坚决不返回所属部门已逻辑删除而派生为归档的任务；归档 getter 坚决只返回所属部门已逻辑删除而派生为归档的任务，不返回普通任务，调用链 SHALL 先验证真实管理员身份，并只返回不可用于普通写流程的只读结果。MUST NOT 额外持久化任务归档字段，不得以无过滤 getter 或缓存对象绕开该边界。

#### Scenario: 普通仓储不能读到归档任务
- **WHEN** 普通业务或后台工作按 id、集合、批量或计数查询任务
- **THEN** 所有普通 getter 均排除所属部门已删除的任务，包含管理员使用普通查询的情况；团队删除或任务完成本身不构成归档

#### Scenario: 管理员归档查询身份校验
- **WHEN** 员工、团队长、部门负责人、创始人或未认证调用者尝试使用归档 getter
- **THEN** 在读取归档任务前拒绝；只有真实管理员身份可调用，不能由自报角色或普通任务权限代替

#### Scenario: 归档 getter 只返回派生归档任务
- **WHEN** 管理员使用归档 getter 查询同时包含有效部门与已删除部门任务的数据，或按 id 请求有效部门的普通任务
- **THEN** 集合及计数只包含所属部门已逻辑删除的归档任务，单项查询不返回普通任务；团队删除和任务完成均不使任务进入归档结果

#### Scenario: 归档只读结果不进入自动工作
- **WHEN** 管理员通过归档 getter 取得部门任务及关联历史
- **THEN** 不调用普通任务 getter 或返回可继续写入的任务实体，不触发顺延、审核、通知或其他自动写工作；自动工作调用链不能反向使用归档 getter

## 数据库命名的工程约定

新建表和列使用小写 `snake_case`，Java 领域文件继续使用 PascalCase。已有 `app_user`、`task`、`department` 等表及其主键、状态和时间列名保留，不为统一命名改写历史迁移或批量重命名存量数据。

任务沿用 `created_time` 创建时间，`task.disabled` 已退役，任务逻辑删除仅表示进入已完成；`task_user` 等关系表继续按所属业务合同保留 `disabled` 与创建时间，其他已存在模块保留各自显式映射。新增字段先遵循所属模块既有命名，跨模块通过公开事实接口交换标识，不依赖列名相同。布尔标记和状态枚举是同一逻辑删除合同的不同存储表达，不强制把所有表改成同一种物理列。

Q-111 的早期命名前提已消失；本约定记录兼容性决定，不授权物理删除，也不改变已有业务生命周期。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | MySQL 连接、一个表一个文件、任务普通与归档 getter 分离、数据实体与通讯形状分处两个目录、表结构由版本化迁移脚本演进、读取按场景选择字段并分页 |
| 公共能力 | Feature | [71163355 数据访问与迁移](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163355) | MySQL 连接、一个表一个文件、任务普通与归档 getter 分离、数据实体与通讯形状分处两个目录、表结构由版本化迁移脚本演进 |
| 公共能力 | Story | [71163356 MySQL 连接池按环境区分](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163356) | MySQL 连接 |
| 公共能力 | Story | [71163357 实体与通讯形状分处两个目录](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163357) | 数据实体与通讯形状分处两个目录 |
| 公共能力 | Story | [71163408 一个表一个仓储与实体文件](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163408) | 一个表一个文件 |
| 公共能力 | Story | [71163409 表结构由版本化迁移脚本演进](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163409) | 表结构由版本化迁移脚本演进 |
| 公共能力 | Feature | [71163410 接口契约链路](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163410) | 读取按场景选择字段并分页 |
| 公共能力 | Story | [71163950 读取契约：分页摘要与单对象详情](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163950) | 读取按场景选择字段并分页 |
| 公共能力 | Story | [71305945 任务归档数据访问边界](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71305945) | 任务普通与归档 getter 分离 |
