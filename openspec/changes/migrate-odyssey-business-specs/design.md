# Design

## Context

本变更完成按表模块的 SPEC 迁移与必要详细设计，见 proposal.md。工作分支为 `spec-odyssey`；需求方确认本次只迁移八张表，前端仅录入按页面拆分规则。原始依据为仓库中的 [10 月 9 日需求与 Q&A](../../../2026年10月9日原始需求与Q&A/原始需求与Q&A.md)，以及既有主规格和 9 月 22 日已归档设计。

## Goals / Non-Goals

**Goals:** 给每张指定实体表或关联表建立独立的 `backend--` 模块规格，补齐必要的输入输出、关系键与生成合同；清退已吸收的散落要求，保留未吸收内容。

**Non-Goals:** 不实施数据库或 Java/Dart 变更，不拆分前端页面，不调整未分配的任务、日志、日志条等表，不改非业务规格的结构与历史归档，不替需求方解决 QUESTIONS.md 的悬置项。

## Decisions

### D1 表粒度与命名

沿用 `procedure--spec-naming` 的门类前缀，八张表各自对应以下规格：

| 表 | 主规格 |
|---|---|
| 任务—用户关系（任务 id、关联人 id） | `backend--task-user` |
| 用户 | `backend--user` |
| 职位—权限实体关系 | `backend--role-permission` |
| AI 分析报告 | `backend--ai-report` |
| 部门 | `backend--department` |
| 用户—部门 | `backend--user-department` |
| 团队 | `backend--team` |
| 用户—团队 | `backend--user-team` |

本次明确逻辑标识、关系唯一键、有效端点和模块读写合同；不从尚无业务表的分支推断 SQL 类型或未确认的字段可空性。物理映射应在后续实现设计中与 MySQL 迁移脚本、契约和未迁移表的标识类型一并落实。用户「所在部门 id」按原始 Q-20 的答复解释为独立的多对多关系，日期字段按已确认的报告人日粒度保留。

### D2 权限矩阵归属配置表

需求方提醒矩阵没有独立表，也提出可考虑单独的后端 SPEC 或顶层常量容器。本次采用其允许的另一种办法：矩阵是「职位—权限实体关系」记录的二维展开。例如管理员查看用户、完全放行，对应 `管理员 → mng:view:user`。矩阵与配置语义一同放在 `backend--role-permission`，不新增第九张表或第九份业务规格，也不生成 Java 常量文件。

若后续实现另行引入常量容器，需求方倾向将其放在最顶层目录，名称不限定为 `Constants.java`；若实现引入统一常量容器，其位置取服务端基础包顶层（`com/pandora/server/`，与 `controller` 等目录同级），不塞进某张表的仓储或业务实现；具体类名不限，本次不创建该文件。持久化枚举仍遵循 `data-access` 的 `schema/` 约定。配置值仍须服从本规格，不成为第二份可独立改写的权限规则。

### D3 服务端行为与页面表现分开

人员录入、离职、职位与职称约束归用户表；创立部门归部门表；创建团队和任命归团队表；加入团队归关系表。人员列表、组织树和职称下拉框继续留在既有 `personnel-management`，不重命名或拆页面。

报告生成、触发与前置条件、JSON、外部模型和禁止旁路合同归报告表。画像、建议及客观数据呈现保留在 `ai-insight`；日志拆解、任务上下文及日志条写入尚未迁移，继续留在旧规格，通过引用复用已归入报告模块的合同。报告模块不负责写入日志或日志条。

组织页面只接收团队模块提供的部门归属与组织关系事实，不另定义推导规则。任务规格中的关联人多对多规则和原场景归入任务—用户关系规格，任务可见属性保留引用，任务状态和派发规则不变。

### D4 只删除完全迁出的主规格

`access-control` 和 `job-title` 的全部要求均有新归属，删除主规格。综合规格仅移走本次相关条款：

| 旧规格 | 迁出要求 | 归属 |
|---|---|---|
| `data-model` | 任务与用户的关联为多对多 | `backend--task-user` |
| `data-model` | 用户记录其职位、职称与个人信息 | `backend--user`、`backend--user-department`、`backend--user-team` |
| `data-model` | 部门与团队的负责人 | `backend--department`、`backend--team` |
| `data-model` | 团队与部门之间没有硬关联 | `backend--team` |
| `data-model` | AI 分析报告以用户加日期为粒度 | `backend--ai-report` |
| `access-control` | 职位集合与分层 | `backend--user` |
| `access-control` | 权限实体由三段组成 | `backend--role-permission` |
| `access-control` | 放行准则的语义 | `backend--role-permission` |
| `access-control` | 操作类别只有查看与增改 | `backend--role-permission` |
| `access-control` | 资源后缀覆盖七类资源 | `backend--role-permission` |
| `access-control` | 无下级时「自己或下级」退化为「自己」 | `backend--role-permission` |
| `access-control` | 权限矩阵决定放行结果 | `backend--role-permission` |
| `access-control` | 权限配置以职位与权限实体的对应关系存储 | `backend--role-permission` |
| `job-title` | 职称与职位名是两个不同的概念 | `backend--user` |
| `job-title` | 职称由序列与层级两个维度确定 | `backend--user` |
| `job-title` | 职称网格 | `backend--user` |
| `job-title` | 并列关系 | `backend--user` |
| `job-title` | 大小级关系 | `backend--user` |
| `job-title` | 职称的用途 | `backend--user` |
| `job-title` | 职称只由管理员编辑 | `backend--user（服务端限制）`、`personnel-management（页面入口）` |
| `personnel-management` | 人员增删仅限管理员 | `backend--user` |
| `personnel-management` | 完整的人员生命周期 | `backend--user` |
| `personnel-management` | 组织架构由上级建立并任命 | `backend--department`、`backend--team`、`backend--user-team` |
| `personnel-management` | 组织架构的上下级越权 | `backend--team`、`backend--user-team` |
| `ai-insight` | 分析结果的可见范围由权限矩阵决定 | `backend--ai-report` |
| `ai-insight` | 分析报告以「人 + 天」为粒度 | `backend--ai-report` |
| `ai-insight` | 由日志与个人信息生成画像与建议 | `backend--ai-report（生成和上下文）`、`ai-insight（页面呈现）` |
| `ai-insight` | 触发时机为日志变动之后 | `backend--ai-report` |
| `ai-insight` | 先完成日志条编辑，再进入分析 | `backend--ai-report` 承载报告前置条件；旧规格保留日志条 JSON 与写入 |
| `ai-insight` | 模型输出为一次性 JSON，键为固定集合 | `backend--ai-report`；日志处理通过引用复用 |
| `ai-insight` | 分析由外部大模型服务完成 | `backend--ai-report` |
| `ai-insight` | 不降级，禁止旁路 | `backend--ai-report` |
| `personnel-management` | 组织架构以树形结构呈现 | 页面保留树形；部门归属推导事实归 `backend--team` |
| `task-management` | 任务的关联人为多对多 | `backend--task-user`；旧可见属性保留引用 |

`data-model` 的任务、日志、日志条以及全局逻辑删除、多公司预留条款保留原文；后两条为全局约定，不能因迁移业务表而删除。各表引用这些约定，不另造租户列或关系表删除规则。

### D5 来源差异不扩大到其他表

10 月 9 日译文表将队长、员工的「任务增改」写为「自己或下级」，现有主规格则为「创建者」。任务不在本次分工内，权限配置迁移保留现值及既有任务访问场景；把差异明确交给任务表负责者，而不借移动配置表改变任务权限。

10 月 9 日材料的 Q-33 仍引用 Q-22，但该版没有 Q-22 正文。用户职称网格及用途按既有已确认的 `job-title` 迁入，不根据这次材料的删节擅自移除职称或创造新取值。

### D6 模块合同与数据归属

| 表模块 | 逻辑标识／唯一维度 | 本次明确的输入输出与职责 |
|---|---|---|
| 任务—用户 | 任务 id + 关联人 id | 校验两端、去重关联、双向查询；提供任务关联事实 |
| 用户 | 用户 id | 个人信息、职位与职称、生命周期；输出报告个人上下文与引用身份 |
| 职位—权限实体 | 职位名 + 资源 + 操作 | 准则唯一；输入操作者和资源事实，输出按矩阵计算的放行判定 |
| AI 报告 | 报告 id；用户 id + 日期唯一 | 接收日志处理完成的上下文，校验模型 JSON 后整体新建或更新；按持有者与日期读取 |
| 部门 | 部门 id | 名称、有效负责人、创建与任命；成员事实由用户—部门模块提供 |
| 用户—部门 | 用户 id + 部门 id | 校验两端、去重、多部门归属及双向查询 |
| 团队 | 团队 id | 名称、有效负责人、创建范围；输出负责人部门关系，成员事实由用户—团队提供 |
| 用户—团队 | 用户 id + 团队 id | 校验两端、去重、双向查询及负责人添加本团队成员 |

这是一份实现可采用的职责映射，不宣称业务代码已经存在。实体与仓储按 `data-access` 各表各一文件，领域名分别采用 TaskUser、User、RolePermission、AiReport、Department、UserDepartment、Team、UserTeam。服务入口、可选 Module 和跨领域调用遵循 `server-foundation`，不额外发明分层。

报告调用链：日志处理方完成拆解与日志条增删改 → 提供被分析用户、报告日期和日志上下文 → 报告模块补入用户个人上下文 → 请求外部模型 → 校验完整 JSON → 按人日唯一维度新建或更新。报告模块的局部写入校验不决定日志原文的事务保留策略（Q-54）；固定键和重试口径仍等待 Q-43、Q-55。未选择任何默认画像或本地降级路径。

### D7 规格整理与后续 apply

本次 tasks 的完成仅代表文档与钩子工作完成，不代表上述业务模块已实现。后续 apply 应另建实现变更或另列实现任务，将数据库映射、契约与代码按这些主规格对齐；悬置项在台账裁决后再纳入对应模块，不把暂定实现当作答案。

### D8 钩子判据修正

新增 delta 文件可以修改或移除已有 capability。pre-commit 对变更 delta 检查 HEAD 中对应主规格是否存在，存在则按存量标识放行；查看 HEAD 而非工作区可覆盖本次已删除的旧主规格。真正新增的主规格和无已有主规格的 delta 继续要求门类前缀，归档仍豁免。

## Risks / Trade-offs

- 跨表关系可能在迁移时丢失 → 用上表逐条核对旧要求，保持关系表与实体表各自引用。
- 旧综合规格仍含未迁移的后端流程和前端页面 → 只缩小本批边界，保留剩余条款原文；后续分工再迁移。
- 重复维护权限或职称 → 删除完全迁出的主规格，页面与资源访问统一引用新归属。
- 原规格的歧义被误当成已解决 → 只迁移已确认语义，保留 QUESTIONS.md，明确相关编号。

## Migration Plan

1. 创建变更与八份新增表规格、七份旧规格 delta。
2. 将新增要求和旧规格的迁出操作同步到主规格；更新残留规格的 Purpose，使其对应剩余范围。
3. 删除已无剩余条款的两份旧主规格。历史归档保持原样。
4. 检查逐条迁移映射、未迁出块的原文、非业务与未分配规格、QUESTIONS.md 和业务代码是否保持不变。
5. 执行 OpenSpec 严格校验、完整性与暂存区空白检查；验证钩子真实提交路径，按中文条目格式提交。没有业务代码测试或部署步骤。

回退时按本变更的文件差异恢复旧主规格、移除八份新增主规格与代码风格新增条款即可，不涉及数据回填。

## 涉及的悬置问题

以下仅提供迁移定位，问题正文及状态仍唯一记录在 [QUESTIONS.md](../../../QUESTIONS.md)；这些项目不阻塞结构迁移，也没有在本次被裁决。

| 编号 | 迁移涉及的规格或保留边界 |
|---|---|
| Q-41 | `backend--team`、`backend--user-team`、`backend--role-permission` |
| Q-42 | `backend--user`；不迁入暂定凭据与引导字段 |
| Q-43 | `backend--ai-report` 承载固定键合同，具体键集合保留未决 |
| Q-46 | `backend--department`、`backend--role-permission` |
| Q-47 | `backend--team`、`backend--user-department` |
| Q-51 | `backend--ai-report` 依赖的 AI 能力；部署配置不改 |
| Q-54 | `backend--ai-report` 依赖的日志—分析事务边界；现有流程不改 |
| Q-55 | `backend--ai-report` 引用的 JSON 调用约束；重试规则不改 |
| Q-59 第 1、2、8、9 项 | 报告、权限配置、用户职称与团队规格 |

Q-44、Q-45、Q-48～Q-50、Q-52、Q-53、Q-56、Q-58 及 Q-59 其余项的既有承载没有在本次迁移；QUESTIONS.md 整体保持原样。

## 验证结果

- `openspec validate --all --strict --json`：33 份主规格和 1 个变更全部通过，无问题。
- 钩子缺陷在修改前复现：既有主规格的新 delta 被误拒；修复后 8 条真实提交路径全部符合预期。
- 钩子验证覆盖新增有前缀、无前缀主规格、无前缀新 delta、存量 delta、旧主规格已删除的 delta、归档豁免、错误提交信息和存量正文修改。
- 权限矩阵保持原值；新增主规格与对应 delta 一致，清退操作逐项与迁移表对照。
- 原文对照保留 24 个未吸收的 Requirement 块；新增与既有 delta、旧规格整份移除、工作区范围和文件空白检查均通过。
- 业务代码、数据库迁移、QUESTIONS.md、未吸收规格内容及历史归档保留。本次额外代码改动只有 `githooks/pre-commit` 的既有 delta 判据。
