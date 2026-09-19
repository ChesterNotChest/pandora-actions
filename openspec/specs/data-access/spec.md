# data-access Specification

## Purpose
TBD - created by archiving change bootstrap-scaffold. Update Purpose after archive.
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

### Requirement: 数据实体与 DTO 的归置
数据实体、DTO 与枚举等数据形状定义 SHALL 集中存放于 `schema/` 目录。

#### Scenario: 目录职责单一
- **WHEN** 检查 `schema/` 目录
- **THEN** 其中只包含数据形状定义，不含业务逻辑或数据访问代码

#### Scenario: 实体不泄露到接口层
- **WHEN** 审查任一接口的响应结构
- **THEN** 对外暴露的是 DTO 而非持久化实体，实体字段的增删不会直接改变接口返回结构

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

