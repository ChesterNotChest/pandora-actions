# procedure--spec-naming Specification

## Purpose

规格库自身的命名、分类与迁移规则：四类门类前缀、后端一表一规格、前端一页一规格、公共能力独立、只依已确认内容划分，以及迁移记录与历史归档的要求。

## Requirements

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
- **WHEN** 分派登录、密码、会话、防护、管理端登录规则及日志与报告衔接的修改和验收
- **THEN** 认证与登录失败防护归用户模块，职位权限与管理端登录规则归权限模块，日志保存与报告失败的衔接由日志模块定义、报告模块引用；既有前端公共规格本次保持原分类

#### Scenario: 跨两端
- **WHEN** 一个 capability 同时约束两端，或与端无关
- **THEN** 它归入 `standard--`

#### Scenario: 做事的方式
- **WHEN** 一个 capability 描述人或工具怎么做事，而非系统是什么样
- **THEN** 它归入 `procedure--`

### Requirement: 命名由入库的钩子执行

本要求 SHALL 由一个**入版本控制**的 git 钩子执行，SHALL NOT 只靠约定。

钩子 SHALL 只校验**新增**的 capability。存量尚未迁移，若一并校验，钩子会从启用当日起拒绝一切提交 —— 一个把正常提交也拦下的钩子，其实际后果是所有人都加 `--no-verify`。

钩子 SHALL NOT 校验 `openspec/changes/archive/` 下的内容：存档是历史记录，历史不追改。

拒绝时 SHALL 输出四个门类各自的管辖与一个合规范例，使提议者无需另查文档即可改名重试。这是「引导」而非「惩罚」—— 读到拒绝信息的人，应当已经知道怎么改。

> 钩子的换行与执行位遵循 `standard--code-style` 的「脚本以 LF 检出并带执行位」：Windows 上 `core.filemode` 为 false，本地 `chmod +x` 有效而入库仍是 `100644`，Linux 上报 exit 126。

#### Scenario: 新增的无前缀 capability 被拒
- **WHEN** 提交中新增了一个不带四类前缀的 capability
- **THEN** 提交被拒绝，且不产生提交

#### Scenario: 带前缀的新增放行
- **WHEN** 提交中新增的 capability 带有四类前缀之一
- **THEN** 放行

#### Scenario: 存量不触发拒绝
- **WHEN** 提交只修改既有 capability 的正文，未新增 capability
- **THEN** 钩子放行

#### Scenario: 存档不受校验
- **WHEN** 提交涉及 `openspec/changes/archive/` 下的内容
- **THEN** 钩子不校验

#### Scenario: 拒绝信息自带改法
- **WHEN** 钩子拒绝一次提交
- **THEN** 输出中包含四个门类各自的管辖，以及一个合规范例

#### Scenario: 钩子在仓库内且可执行
- **WHEN** 检查仓库内容
- **THEN** 钩子位于 `githooks/` 且被版本控制，执行位为 `100755`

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

### Requirement: 前端以端和页面确定规格边界
每个已确认页面 SHALL 各有且仅有一份主页面规格，采用 `frontend--field-<页面>` 或 `frontend--admin-<页面>` 区分员工端与管理端。同名页面在两端分别成规格，页面内既有业务口径 SHALL 保留在该页面规格。页面里的展开详情、月日视图等子视图 SHALL NOT 仅因视图不同就被推断为新增页面。

#### Scenario: 两端首页分开
- **WHEN** 员工端与管理端都定义了首页
- **THEN** 分别由 `frontend--field-home` 和 `frontend--admin-home` 承载

#### Scenario: 公共前端能力独立
- **WHEN** 要求约束公共导航、跨页面跳转、通用交互、入口结构或构建边界
- **THEN** 保留独立 `frontend--` 公共能力规格，不将多个页面合成一份规格

### Requirement: 划分依据只取已确认内容
分类 SHALL 优先依据已确认规格中的实体、关联与页面。实现尚缺时 SHALL 标明「规格已确认、未实现」或实际占位状态；SHALL NOT 将缺少代码误判为没有需求。既有代码中尚无独立规格的页面，只 SHALL 据实际行为补录并标明来源。

迁移 SHALL NOT 凭空补充字段、类型、物理表名、键、索引、接口、页面或业务要求；示例中出现的表名 SHALL NOT 自动升级为已确认实体。已有冲突与缺口 SHALL 保留，不借分类迁移作业务决定。

#### Scenario: 尚未建业务表
- **WHEN** master 只有未创建业务表的基线迁移，而规格已确认实体与关联
- **THEN** 依已确认逻辑实体和关联建立表规格，并说明物理实现未确定，不新增建表脚本

#### Scenario: 命名示例不构成表定义
- **WHEN** 数据访问规范的举例列出某个关联表名，业务规格没有确认其独立持久化
- **THEN** 不因该示例另造表规格或字段

### Requirement: 混合规格迁移可逐条追溯
混合规格 SHALL 按表、页面与公共能力的边界拆分。迁移 SHALL 保留全部已确认要求、场景、说明与已知缺口；涉及多实体的句子只 SHALL 作保持原义的拆分。主规格内及活跃文档中的引用 SHALL 更新到新落点；一对多迁移 SHALL 提供旧规格与每条要求到新规格的映射。

#### Scenario: 一份数据模型拆成多表
- **WHEN** 数据模型规格同时描述用户、任务及关联表
- **THEN** 单表内容分别归入各表规格，全局约束归入公共数据规格，且映射可定位每条原要求

#### Scenario: 内容不足不代为补齐
- **WHEN** 权限矩阵缺少团队资源规则或字段尚未确定
- **THEN** 迁移保留缺口和未确定状态，不填写新的权限或字段

### Requirement: 存量迁移作为独立变更归档
已获授权的存量迁移 SHALL 在 `openspec/changes/<变更名称>/` 保存 proposal、design、tasks 和规格变更，并附迁移映射及验证记录。完成并验证后 SHALL 按 `YYYY-MM-DD-<变更名称>` 归档；既有 `changes/archive/` 历史 SHALL 保持原样，不追改名字或正文。本规则允许另行授权的存量迁移，不将原「不强制改名」解释为禁止迁移。

#### Scenario: 旧历史保持原样
- **WHEN** 本次迁移重命名主规格并拆分混合内容
- **THEN** 既有历史归档文件内容保持不变，本次迁移有独立历史记录

#### Scenario: 迁移完成归档
- **WHEN** 主规格、引用及内容完整性验证通过
- **THEN** 本次变更归档，映射、迁移前快照与实际验证结果可复核

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 划分依据只取已确认内容、前端以端和页面确定规格边界、后端单表与关联表各自成规格、命名由入库的钩子执行、存量迁移作为独立变更归档、新增 capability 以门类前缀命名、混合规格迁移可逐条追溯、门类按落点判定 |
| 公共能力 | Feature | [71163457 规格命名、门类与迁移](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163457) | 划分依据只取已确认内容、前端以端和页面确定规格边界、后端单表与关联表各自成规格、命名由入库的钩子执行、存量迁移作为独立变更归档、新增 capability 以门类前缀命名、混合规格迁移可逐条追溯、门类按落点判定 |
| 公共能力 | Story | [71163461 capability 前缀命名与门类判定](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163461) | 命名由入库的钩子执行、新增 capability 以门类前缀命名、门类按落点判定 |
| 公共能力 | Story | [71163465 单表按页规格与已确认依据](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163465) | 划分依据只取已确认内容、前端以端和页面确定规格边界、后端单表与关联表各自成规格 |
| 公共能力 | Story | [71163469 混合规格迁移与独立归档](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163469) | 存量迁移作为独立变更归档、混合规格迁移可逐条追溯 |
