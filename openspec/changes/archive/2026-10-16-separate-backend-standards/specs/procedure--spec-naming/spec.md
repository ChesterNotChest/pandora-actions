## MODIFIED Requirements

### Requirement: 新增 capability 以门类前缀命名

**新增**的 capability SHALL 以其门类前缀开头，形如 `<前缀>--<名称>`：前缀取自 `standard--`、`frontend--`、`backend--`、`procedure--` 四者之一，后接**两个**连字符，再接名称。

一个 capability SHALL 只属于一个门类，SHALL NOT 叠加两个前缀。后端技术规范使用 `standard--backend-<名称>`；其中 `standard--` 是唯一门类前缀，`backend-` 是名称部分，用于分工。

本要求只约束**新增**：既有 capability SHALL NOT 因此被强制改名，它们保留原名直到另行迁移。

> 为什么写在名字里而不是多分一层目录：OpenSpec 的 capability 标识就是目录名，多一层会让标识、工具链与全部既有互相引用同时错位；而名字是每个读者 —— 人与 Agent —— 必然经过的地方。代价是名字变长，显式且不牵连结构。

#### Scenario: 新增 capability 带前缀
- **WHEN** 新增一个 capability
- **THEN** 其目录名为 `<前缀>--<名称>`，前缀取自 `standard--`、`frontend--`、`backend--`、`procedure--` 之一

#### Scenario: 同一变更提议多个 capability
- **WHEN** 一个变更提议新增多个 capability
- **THEN** 每一个各自带前缀，不因同属一个变更而省略，也不因彼此相关而合并命名

#### Scenario: 不叠加前缀
- **WHEN** 一个 capability 同时像两类
- **THEN** 按「门类按落点判定」择其一，不写成 `frontend--backend--xxx`

#### Scenario: 存量 capability 不受约束
- **WHEN** 修改一个既有 capability 的正文
- **THEN** 不要求其改名，本要求只作用于新增

#### Scenario: 名称部分仍可自由取
- **WHEN** 前缀之后的名称部分
- **THEN** 仍按既有习惯取（小写、连字符分词），本要求不限定其用词

### Requirement: 门类按落点判定

四个门类 SHALL 先按业务模块、技术标准与工作流程划分职责，再按落点确定名称：

| 前缀 | 管辖 |
|---|---|
| `standard--` | 公共技术规范与仓库约定；后端技术规范用 `standard--backend-<名称>`，跨端标准保留通用名称 |
| `frontend--` | 客户端页面及既有跨页面呈现、导航、入口与构建约定 |
| `backend--` | 业务实体表与关联表模块的完整合同：数据、操作、权限事实、输入输出、失败及跨模块衔接 |
| `procedure--` | 人或工具怎么做事：原型流程、流水线、规格撰写与命名 |

强业务关联的规则 SHALL 由负责修改与验收的既有模块承载，其他模块引用；SHALL NOT 仅因涉及仓储、安全或跨模块调用就拆成技术标准。

页面规格 SHALL 归 `frontend--`，即使含业务口径。公共技术约束 SHALL 只有一个标准落点，各模块保留自身触发条件并引用；无端或跨端约定归 `standard--`。

#### Scenario: 页面规格
- **WHEN** 一个 capability 描述某个页面或若干页面的形态与行为
- **THEN** 它归入 `frontend--`，即使其中含业务规则

#### Scenario: 服务端规则
- **WHEN** 一个 capability 描述服务端共用的分层、数据访问、接口契约或部署约束
- **THEN** 它归入 `standard--backend-<名称>`，不占用业务模块的 `backend--` 标识

#### Scenario: 按模块承担完整业务职责
- **WHEN** 分派登录、密码、会话、防护、职位准入及日志与报告衔接的修改和验收
- **THEN** 认证与登录失败防护归用户模块，职位权限与管理端准入归权限模块，日志保存与报告失败的衔接由日志模块定义、报告模块引用；既有前端公共规格本次保持原分类

#### Scenario: 跨两端
- **WHEN** 一个 capability 同时约束两端，或与端无关
- **THEN** 它归入 `standard--`

#### Scenario: 做事的方式
- **WHEN** 一个 capability 描述人或工具怎么做事，而非系统是什么样
- **THEN** 它归入 `procedure--`

### Requirement: 后端单表与关联表各自成规格
后端每个已确认的实体表或关联表 SHALL 各有且仅有一份主表规格，使用 `backend--<领域名称>`；名称表达领域概念，不凭空确定物理表名。单表规格 SHALL 承载该表已确认的数据、取值、关系与约束，相关页面或机制通过引用使用它。

#### Scenario: 实体表与关联表同等对待
- **WHEN** 已确认任务、用户以及任务—用户多对多关联
- **THEN** 三者各有独立主表规格，关联表不并入两侧实体规格

#### Scenario: 跨表机制独立
- **WHEN** 一条要求规定所有业务模块共用的分层、数据访问、错误族、接口契约、部署或传输安全
- **THEN** 它归独立的 `standard--backend-` 技术标准，不为满足单表规则虚构数据库表

#### Scenario: 强业务关联规则归模块
- **WHEN** 一条规则定义用户认证、任务审核或日志保存与报告失败的业务衔接
- **THEN** 由已有负责模块定义并验收，其他模块通过引用使用，不因跨表或代码分层另造公共业务规格
