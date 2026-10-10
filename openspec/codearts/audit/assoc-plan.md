# CodeArts 关联区计划（由 audit/assoc_footer.py 生成）

> 只读计划：本文件不写任何 SPEC。写 SPEC 必须等到被引用工作项的 `detail_url` 全部确证。

## 1. 汇总

- 生成时间：`2026-10-10 18:52:07 +0800`
- 项目：爱与正义的火箭队（`63a38a7675b34b5a8dfec42659837fe6`），证据：checkpoint response.project.project_name（全部模块一致）
- 纳入范围：**44 份 SPEC / 243 条 Requirement**；计划引用 **292 行**（Epic/Feature/Story）
- 可写（URL 全部确证且覆盖完整）：**0** 份；被 URL 阻断：**44** 份；覆盖不完整：**0** 份
- 已确证 URL 的行：0 / 292

## 2. 分工（谁写哪份 SPEC）

| 归属 | SPEC 数 | SPEC |
|---|---|---|
| ai-report 模块代理 | 1 | `backend--ai-report` |
| audit（串行整合 16 前端） | 16 | `frontend--admin-home`、`frontend--admin-organization`、`frontend--admin-personnel`、`frontend--admin-shell`、`frontend--admin-system`、`frontend--admin-task`、`frontend--client-entrypoints`、`frontend--design-language`、`frontend--field-ai`、`frontend--field-calendar`、`frontend--field-home`、`frontend--field-journal`、`frontend--field-navigation`、`frontend--field-profile`、`frontend--field-task`、`frontend--field-task-detail` |
| common 代理（非业务 + 标准/流程） | 17 | `backend--admin-web-hosting`、`backend--api-contract`、`backend--containerized-deployment`、`backend--data-access`、`backend--data-model-common`、`backend--server-foundation`、`backend--transport-security`、`procedure--ci-pipeline`、`procedure--prototype-workflow`、`procedure--spec-naming`、`standard--code-style`、`standard--codearts-traceability`、`standard--pull-request-format`、`standard--repo-layout`、`standard--scope-boundaries`、`standard--self-contained-build`、`standard--test-coverage` |
| department 模块代理 | 1 | `backend--department` |
| goal 模块代理 | 1 | `backend--goal` |
| journal 模块代理 | 1 | `backend--journal` |
| role-permission 模块代理 | 1 | `backend--role-permission` |
| task 模块代理 | 1 | `backend--task` |
| task-user 模块代理 | 1 | `backend--task-user` |
| team 模块代理 | 1 | `backend--team` |
| user 模块代理 | 1 | `backend--user` |
| user-department 模块代理 | 1 | `backend--user-department` |
| user-team 模块代理 | 1 | `backend--user-team` |

## 3. 逐 SPEC 计划

### `backend--admin-web-hosting`（非业务后端｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--admin-web-hosting/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 管理端 Web 产物的托管、单页应用深链回退、基础路径与服务端挂载路径一致、构建产物不入版本库 |
| 公共能力 | Feature | `common.feature.admin-web-hosting` | 71163414 | **未确证（missing_url）** | 管理端 Web 产物的托管、单页应用深链回退、基础路径与服务端挂载路径一致、构建产物不入版本库 |
| 公共能力 | Story | `common.story.admin-hosting` | 71163415 | **未确证（missing_url）** | 管理端 Web 产物的托管、单页应用深链回退、基础路径与服务端挂载路径一致、构建产物不入版本库 |

- 阻断项：
  - [backend--admin-web-hosting] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [backend--admin-web-hosting] Feature common.feature.admin-web-hosting（管理端产物托管）：条目缺 detail_url
  - [backend--admin-web-hosting] Story common.story.admin-hosting（管理端托管、深链回退与路径一致）：条目缺 detail_url

### `backend--ai-report`（业务表后端｜归属 ai-report｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--ai-report/spec.md`；Requirement 12 条，计划覆盖 12 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| AI分析报告 | Epic | `ai-report.epic` | 71163458 | **未确证（missing_url）** | AI 分析报告记录内容与持有者、AI 分析报告以用户加日期为粒度、分析结果的可见范围由权限矩阵决定、由日志与个人信息生成画像与建议、触发时机为日志变动之后、报告生成读取已保存的日志原文、模型输出为一次性 JSON，键为固定集合、分析由外部大模型服务完成、不降级，禁止旁路、报告内容经校验后整体写入、报告读取显式区分缺席与失败、报告更新只采用当前已保存原文 |
| AI分析报告 | Feature | `ai-report.feature.record` | 71163463 | **未确证（missing_url）** | AI 分析报告记录内容与持有者、AI 分析报告以用户加日期为粒度、报告内容经校验后整体写入 |
| AI分析报告 | Story | `ai-report.story.record-granularity` | 71163467 | **未确证（missing_url）** | AI 分析报告记录内容与持有者、AI 分析报告以用户加日期为粒度、报告内容经校验后整体写入 |
| AI分析报告 | Feature | `ai-report.feature.generation` | 71163471 | **未确证（missing_url）** | 由日志与个人信息生成画像与建议、触发时机为日志变动之后、报告生成读取已保存的日志原文 |
| AI分析报告 | Story | `ai-report.story.system-triggered` | 71163476 | **未确证（missing_url）** | 触发时机为日志变动之后 |
| AI分析报告 | Story | `ai-report.story.saved-source-context` | 71163480 | **未确证（missing_url）** | 报告生成读取已保存的日志原文 |
| AI分析报告 | Story | `ai-report.story.generate-three-sections` | 71163482 | **未确证（missing_url）** | 由日志与个人信息生成画像与建议 |
| AI分析报告 | Feature | `ai-report.feature.model-contract` | 71163486 | **未确证（missing_url）** | 模型输出为一次性 JSON，键为固定集合、分析由外部大模型服务完成、不降级，禁止旁路、报告更新只采用当前已保存原文 |
| AI分析报告 | Story | `ai-report.story.model-json-once` | 71163492 | **未确证（missing_url）** | 模型输出为一次性 JSON，键为固定集合 |
| AI分析报告 | Story | `ai-report.story.external-no-fallback` | 71163495 | **未确证（missing_url）** | 分析由外部大模型服务完成、不降级，禁止旁路 |
| AI分析报告 | Story | `ai-report.story.stale-result` | 71163500 | **未确证（missing_url）** | 报告更新只采用当前已保存原文 |
| AI分析报告 | Feature | `ai-report.feature.read` | 71163503 | **未确证（missing_url）** | 分析结果的可见范围由权限矩阵决定、报告读取显式区分缺席与失败 |
| AI分析报告 | Story | `ai-report.story.read-permission` | 71163505 | **未确证（missing_url）** | 分析结果的可见范围由权限矩阵决定、报告读取显式区分缺席与失败 |

- 阻断项：
  - [backend--ai-report] Epic ai-report.epic（AI 分析报告业务表模块）：条目缺 detail_url
  - [backend--ai-report] Feature ai-report.feature.record（报告记录与人日唯一写入）：条目缺 detail_url
  - [backend--ai-report] Story ai-report.story.record-granularity（报告记录、人日唯一粒度与经校验整体写入）：条目缺 detail_url
  - [backend--ai-report] Feature ai-report.feature.generation（系统触发与输入上下文）：条目缺 detail_url
  - [backend--ai-report] Story ai-report.story.system-triggered（日志原文保存后由系统自动触发分析）：条目缺 detail_url
  - [backend--ai-report] Story ai-report.story.saved-source-context（只读已保存原文生成报告，失败不回滚原文）：条目缺 detail_url
  - [backend--ai-report] Story ai-report.story.generate-three-sections（生成并分板块呈现画像、近期建议与职业规划建议）：条目缺 detail_url
  - [backend--ai-report] Feature ai-report.feature.model-contract（模型输出合同与失败约束）：条目缺 detail_url
  - [backend--ai-report] Story ai-report.story.model-json-once（一次性 JSON 输出且键取自固定集合）：条目缺 detail_url
  - [backend--ai-report] Story ai-report.story.external-no-fallback（外部分析服务且不降级、禁止旁路）：条目缺 detail_url
  - [backend--ai-report] Story ai-report.story.stale-result（过时生成结果不覆盖新原文对应的报告）：条目缺 detail_url
  - [backend--ai-report] Feature ai-report.feature.read（报告读取与可见范围）：条目缺 detail_url
  - …另有 1 条

### `backend--api-contract`（非业务后端｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--api-contract/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 契约导出、两端由契约生成 API 客户端、契约链路纳入持续集成 |
| 公共能力 | Feature | `common.feature.api-contract` | 71163410 | **未确证（missing_url）** | 契约导出、两端由契约生成 API 客户端、契约链路纳入持续集成 |
| 公共能力 | Story | `common.story.contract-export` | 71163411 | **未确证（missing_url）** | 契约导出 |
| 公共能力 | Story | `common.story.contract-clients` | 71163412 | **未确证（missing_url）** | 两端由契约生成 API 客户端 |
| 公共能力 | Story | `common.story.contract-ci` | 71163413 | **未确证（missing_url）** | 契约链路纳入持续集成 |

- 阻断项：
  - [backend--api-contract] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [backend--api-contract] Feature common.feature.api-contract（接口契约链路）：条目缺 detail_url
  - [backend--api-contract] Story common.story.contract-export（服务端派生并提交契约）：条目缺 detail_url
  - [backend--api-contract] Story common.story.contract-clients（两端由契约生成客户端）：条目缺 detail_url
  - [backend--api-contract] Story common.story.contract-ci（契约链路纳入持续集成）：条目缺 detail_url

### `backend--containerized-deployment`（非业务后端｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--containerized-deployment/spec.md`；Requirement 7 条，计划覆盖 7 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 单一容器承载服务端与管理端产物、镜像不包含构建工具链、运行时配置经环境变量注入、资源受限运行、数据库不对公网暴露、数据持久化、容器健康检查 |
| 公共能力 | Feature | `common.feature.containerized-deployment` | 71163416 | **未确证（missing_url）** | 单一容器承载服务端与管理端产物、镜像不包含构建工具链、运行时配置经环境变量注入、资源受限运行、数据库不对公网暴露、数据持久化、容器健康检查 |
| 公共能力 | Story | `common.story.container-single` | 71163417 | **未确证（missing_url）** | 单一容器承载服务端与管理端产物、镜像不包含构建工具链 |
| 公共能力 | Story | `common.story.container-config` | 71163418 | **未确证（missing_url）** | 运行时配置经环境变量注入、资源受限运行 |
| 公共能力 | Story | `common.story.container-db-health` | 71163419 | **未确证（missing_url）** | 数据库不对公网暴露、数据持久化、容器健康检查 |

- 阻断项：
  - [backend--containerized-deployment] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [backend--containerized-deployment] Feature common.feature.containerized-deployment（容器化部署）：条目缺 detail_url
  - [backend--containerized-deployment] Story common.story.container-single（单容器承载两端且镜像不含工具链）：条目缺 detail_url
  - [backend--containerized-deployment] Story common.story.container-config（运行时配置注入与资源受限）：条目缺 detail_url
  - [backend--containerized-deployment] Story common.story.container-db-health（数据库不外露、数据持久化与健康检查）：条目缺 detail_url

### `backend--data-access`（非业务后端｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--data-access/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | MySQL 连接、数据实体与通讯形状分处两个目录、一个表一个文件、表结构由版本化迁移脚本演进 |
| 公共能力 | Feature | `common.feature.data-access` | 71163355 | **未确证（missing_url）** | MySQL 连接、数据实体与通讯形状分处两个目录、一个表一个文件、表结构由版本化迁移脚本演进 |
| 公共能力 | Story | `common.story.db-connection` | 71163356 | **未确证（missing_url）** | MySQL 连接 |
| 公共能力 | Story | `common.story.schema-requests-split` | 71163357 | **未确证（missing_url）** | 数据实体与通讯形状分处两个目录 |
| 公共能力 | Story | `common.story.one-table-one-file` | 71163408 | **未确证（missing_url）** | 一个表一个文件 |
| 公共能力 | Story | `common.story.migrations` | 71163409 | **未确证（missing_url）** | 表结构由版本化迁移脚本演进 |

- 阻断项：
  - [backend--data-access] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [backend--data-access] Feature common.feature.data-access（数据访问与迁移）：条目缺 detail_url
  - [backend--data-access] Story common.story.db-connection（MySQL 连接池按环境区分）：条目缺 detail_url
  - [backend--data-access] Story common.story.schema-requests-split（实体与通讯形状分处两个目录）：条目缺 detail_url
  - [backend--data-access] Story common.story.one-table-one-file（一个表一个仓储与实体文件）：条目缺 detail_url
  - [backend--data-access] Story common.story.migrations（表结构由版本化迁移脚本演进）：条目缺 detail_url

### `backend--data-model-common`（非业务后端｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--data-model-common/spec.md`；Requirement 2 条，计划覆盖 2 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 所有实体只做逻辑删除、数据模型预留多公司的余地 |
| 公共能力 | Feature | `common.feature.server-foundation` | 71163320 | **未确证（missing_url）** | 所有实体只做逻辑删除、数据模型预留多公司的余地 |
| 公共能力 | Story | `common.story.logical-delete` | 71163332 | **未确证（missing_url）** | 所有实体只做逻辑删除 |
| 公共能力 | Story | `common.story.tenant-reserve` | 71163335 | **未确证（missing_url）** | 数据模型预留多公司的余地 |

- 阻断项：
  - [backend--data-model-common] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [backend--data-model-common] Feature common.feature.server-foundation（服务端基础与公共数据约束）：条目缺 detail_url
  - [backend--data-model-common] Story common.story.logical-delete（全体实体只做逻辑删除）：条目缺 detail_url
  - [backend--data-model-common] Story common.story.tenant-reserve（单公司前提与多公司预留）：条目缺 detail_url

### `backend--department`（业务表后端｜归属 department｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--department/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 部门 | Epic | `department.epic` | 71163523 | **未确证（missing_url）** | 部门记录标识名称与负责人、创始人创立部门并任命负责人、部门老总只能修改自己负责的部门 |
| 部门 | Feature | `department.feature.record-and-head` | 71163526 | **未确证（missing_url）** | 部门记录标识名称与负责人 |
| 部门 | Story | `department.story.record-fields` | 71163529 | **未确证（missing_url）** | 部门记录标识名称与负责人 |
| 部门 | Feature | `department.feature.create-and-scope` | 71163532 | **未确证（missing_url）** | 创始人创立部门并任命负责人、部门老总只能修改自己负责的部门 |
| 部门 | Story | `department.story.create-and-appoint` | 71163535 | **未确证（missing_url）** | 创始人创立部门并任命负责人、部门老总只能修改自己负责的部门 |
| 部门 | Story | `department.story.head-edit-scope` | 71163539 | **未确证（missing_url）** | 部门老总只能修改自己负责的部门 |

- 阻断项：
  - [backend--department] Epic department.epic（部门业务表模块）：条目缺 detail_url
  - [backend--department] Feature department.feature.record-and-head（部门记录与负责人事实）：条目缺 detail_url
  - [backend--department] Story department.story.record-fields（部门记录标识名称与负责人）：条目缺 detail_url
  - [backend--department] Feature department.feature.create-and-scope（创立、任命与操作边界）：条目缺 detail_url
  - [backend--department] Story department.story.create-and-appoint（管理员或创始人创立部门并任命负责人）：条目缺 detail_url
  - [backend--department] Story department.story.head-edit-scope（部门老总仅修改自己负责的部门）：条目缺 detail_url

### `backend--goal`（业务表后端｜归属 goal｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--goal/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 目标 | Epic | `goal.epic` | 71163304 | **未确证（missing_url）** | 目标记录原文创建者编辑时间和状态、目标编辑保留身份并记录时间、目标读写采用目标资源权限、公司十大动向使用目标记录 |
| 目标 | Feature | `goal.feature.record` | 71163305 | **未确证（missing_url）** | 目标记录原文创建者编辑时间和状态、目标编辑保留身份并记录时间 |
| 目标 | Story | `goal.story.record-persist` | 71163306 | **未确证（missing_url）** | 目标记录原文创建者编辑时间和状态 |
| 目标 | Story | `goal.story.create-edit-identity` | 71163307 | **未确证（missing_url）** | 目标编辑保留身份并记录时间 |
| 目标 | Feature | `goal.feature.permission` | 71163308 | **未确证（missing_url）** | 目标读写采用目标资源权限 |
| 目标 | Story | `goal.story.goal-permission` | 71163309 | **未确证（missing_url）** | 目标读写采用目标资源权限 |
| 目标 | Feature | `goal.feature.company-trends` | 71163311 | **未确证（missing_url）** | 公司十大动向使用目标记录 |
| 目标 | Story | `goal.story.trends-goal-source` | 71163312 | **未确证（missing_url）** | 公司十大动向使用目标记录 |

- 阻断项：
  - [backend--goal] Epic goal.epic（目标业务表模块）：条目缺 detail_url
  - [backend--goal] Feature goal.feature.record（目标记录与编辑合同）：条目缺 detail_url
  - [backend--goal] Story goal.story.record-persist（持久化目标标识原文创建者时间与状态）：条目缺 detail_url
  - [backend--goal] Story goal.story.create-edit-identity（新建与修改目标保留标识和创建者）：条目缺 detail_url
  - [backend--goal] Feature goal.feature.permission（目标读写权限）：条目缺 detail_url
  - [backend--goal] Story goal.story.goal-permission（目标读写按 goal 资源配置判定）：条目缺 detail_url
  - [backend--goal] Feature goal.feature.company-trends（公司十大动向的数据来源）：条目缺 detail_url
  - [backend--goal] Story goal.story.trends-goal-source（管理端公司十大动向落在目标记录）：条目缺 detail_url

### `backend--journal`（业务表后端｜归属 journal｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--journal/spec.md`；Requirement 7 条，计划覆盖 7 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 日志 | Epic | `journal.epic` | 71163459 | **未确证（missing_url）** | 日志记录标识原文日期和创建人、日志以人加日期为单位持久化、日志当天可改写历史原文只读、日志读写采用日志资源权限、日志原文保存独立于报告生成、日志不产生 AI 拆解的衍生记录、日志按创建人及日期区间查询 |
| 日志 | Feature | `journal.feature.daily-write` | 71163462 | **未确证（missing_url）** | 日志记录标识原文日期和创建人、日志以人加日期为单位持久化、日志当天可改写历史原文只读、日志原文保存独立于报告生成、日志不产生 AI 拆解的衍生记录 |
| 日志 | Story | `journal.story.record-fields` | 71163466 | **未确证（missing_url）** | 日志记录标识原文日期和创建人 |
| 日志 | Story | `journal.story.day-edit-record` | 71163470 | **未确证（missing_url）** | 日志以人加日期为单位持久化、日志当天可改写历史原文只读 |
| 日志 | Story | `journal.story.save-before-report` | 71163475 | **未确证（missing_url）** | 日志原文保存独立于报告生成 |
| 日志 | Story | `journal.story.no-ai-split` | 71163478 | **未确证（missing_url）** | 日志不产生 AI 拆解的衍生记录 |
| 日志 | Feature | `journal.feature.access-and-query` | 71163484 | **未确证（missing_url）** | 日志读写采用日志资源权限、日志按创建人及日期区间查询 |
| 日志 | Story | `journal.story.resource-permission` | 71163487 | **未确证（missing_url）** | 日志读写采用日志资源权限 |
| 日志 | Story | `journal.story.recent-journal-query` | 71163490 | **未确证（missing_url）** | 日志按创建人及日期区间查询 |

- 阻断项：
  - [backend--journal] Epic journal.epic（日志业务表模块）：条目缺 detail_url
  - [backend--journal] Feature journal.feature.daily-write（逐日日志写入与保护）：条目缺 detail_url
  - [backend--journal] Story journal.story.record-fields（记录日志原文、业务日期与创建人）：条目缺 detail_url
  - [backend--journal] Story journal.story.day-edit-record（当天日志写入、改写与历史原文保护）：条目缺 detail_url
  - [backend--journal] Story journal.story.save-before-report（先保存原文再触发报告，报告失败不回滚）：条目缺 detail_url
  - [backend--journal] Story journal.story.no-ai-split（原文整体保存不做 AI 拆解）：条目缺 detail_url
  - [backend--journal] Feature journal.feature.access-and-query（授权与查询）：条目缺 detail_url
  - [backend--journal] Story journal.story.resource-permission（日志读写权限与资源归属）：条目缺 detail_url
  - [backend--journal] Story journal.story.recent-journal-query（最近十天查询与主页最近日志显示）：条目缺 detail_url

### `backend--role-permission`（业务表后端｜归属 role-permission｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--role-permission/spec.md`；Requirement 15 条，计划覆盖 15 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 职位-权限实体关系 | Epic | `role-permission.epic` | 71163315 | **未确证（missing_url）** | 职位权限关系记录两端名称、权限实体由三段组成、放行准则的语义、操作类别只有查看与增改、资源后缀覆盖七类资源、无下级时「自己或下级」退化为「自己」、权限配置以职位与权限实体的对应关系存储、权限矩阵决定放行结果、同一职位资源操作只对应一个准则、权限判定使用调用模块提供的资源事实、下级依职位层级判定、用户权限不约束系统报告生成、任务审核资格独立核验上级关系、管理端登录时执行职位准入校验、日志条资源停用但保留历史数据 |
| 职位-权限实体关系 | Feature | `role-permission.feature.entity-config` | 71163318 | **未确证（missing_url）** | 职位权限关系记录两端名称、权限实体由三段组成、放行准则的语义、操作类别只有查看与增改、资源后缀覆盖七类资源、权限配置以职位与权限实体的对应关系存储、同一职位资源操作只对应一个准则、日志条资源停用但保留历史数据 |
| 职位-权限实体关系 | Story | `role-permission.story.entity-triple` | 71163321 | **未确证（missing_url）** | 职位权限关系记录两端名称、权限实体由三段组成、放行准则的语义、操作类别只有查看与增改、资源后缀覆盖七类资源 |
| 职位-权限实体关系 | Story | `role-permission.story.config-storage` | 71163324 | **未确证（missing_url）** | 权限配置以职位与权限实体的对应关系存储、同一职位资源操作只对应一个准则 |
| 职位-权限实体关系 | Story | `role-permission.story.jrpc-retired` | 71163327 | **未确证（missing_url）** | 日志条资源停用但保留历史数据 |
| 职位-权限实体关系 | Feature | `role-permission.feature.matrix-decision` | 71163330 | **未确证（missing_url）** | 无下级时「自己或下级」退化为「自己」、权限矩阵决定放行结果、权限判定使用调用模块提供的资源事实、下级依职位层级判定 |
| 职位-权限实体关系 | Story | `role-permission.story.authority-matrix` | 71163333 | **未确证（missing_url）** | 权限矩阵决定放行结果 |
| 职位-权限实体关系 | Story | `role-permission.story.decision-facts` | 71163336 | **未确证（missing_url）** | 权限判定使用调用模块提供的资源事实 |
| 职位-权限实体关系 | Story | `role-permission.story.subordinate-hierarchy` | 71163340 | **未确证（missing_url）** | 无下级时「自己或下级」退化为「自己」、下级依职位层级判定 |
| 职位-权限实体关系 | Feature | `role-permission.feature.access-boundary` | 71163343 | **未确证（missing_url）** | 用户权限不约束系统报告生成、任务审核资格独立核验上级关系、管理端登录时执行职位准入校验 |
| 职位-权限实体关系 | Story | `role-permission.story.audit-qualification` | 71163346 | **未确证（missing_url）** | 任务审核资格独立核验上级关系 |
| 职位-权限实体关系 | Story | `role-permission.story.system-report-exemption` | 71163348 | **未确证（missing_url）** | 用户权限不约束系统报告生成 |
| 职位-权限实体关系 | Story | `role-permission.story.admin-login-access` | 71163351 | **未确证（missing_url）** | 管理端登录时执行职位准入校验 |

- 阻断项：
  - [backend--role-permission] Epic role-permission.epic（职位—权限实体关系业务表模块）：条目缺 detail_url
  - [backend--role-permission] Feature role-permission.feature.entity-config（权限实体与配置记录）：条目缺 detail_url
  - [backend--role-permission] Story role-permission.story.entity-triple（权限实体三段与取值集合）：条目缺 detail_url
  - [backend--role-permission] Story role-permission.story.config-storage（以职位与权限实体对应关系存储且唯一）：条目缺 detail_url
  - [backend--role-permission] Story role-permission.story.jrpc-retired（日志条资源停用与历史保留）：条目缺 detail_url
  - [backend--role-permission] Feature role-permission.feature.matrix-decision（权威矩阵与访问判定）：条目缺 detail_url
  - [backend--role-permission] Story role-permission.story.authority-matrix（权威矩阵决定放行结果）：条目缺 detail_url
  - [backend--role-permission] Story role-permission.story.decision-facts（权限判定使用调用模块提供的资源事实）：条目缺 detail_url
  - [backend--role-permission] Story role-permission.story.subordinate-hierarchy（下级依职位层级判定与无下级退化）：条目缺 detail_url
  - [backend--role-permission] Feature role-permission.feature.access-boundary（审核资格与准入边界）：条目缺 detail_url
  - [backend--role-permission] Story role-permission.story.audit-qualification（任务审核资格独立核验上级关系）：条目缺 detail_url
  - [backend--role-permission] Story role-permission.story.system-report-exemption（系统自动报告生成不受用户报告增改拦截）：条目缺 detail_url
  - …另有 1 条

### `backend--server-foundation`（非业务后端｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--server-foundation/spec.md`；Requirement 7 条，计划覆盖 7 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 分层目录结构、服务层分为门面与模块、跨领域调用走实现层、统一响应体、全局异常处理、健康检查端点、分环境配置 |
| 公共能力 | Feature | `common.feature.server-foundation` | 71163320 | **未确证（missing_url）** | 分层目录结构、服务层分为门面与模块、跨领域调用走实现层、统一响应体、全局异常处理、健康检查端点、分环境配置 |
| 公共能力 | Story | `common.story.layering` | 71163323 | **未确证（missing_url）** | 分层目录结构、服务层分为门面与模块、跨领域调用走实现层 |
| 公共能力 | Story | `common.story.response-errors` | 71163326 | **未确证（missing_url）** | 统一响应体、全局异常处理 |
| 公共能力 | Story | `common.story.health-config` | 71163329 | **未确证（missing_url）** | 健康检查端点、分环境配置 |

- 阻断项：
  - [backend--server-foundation] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [backend--server-foundation] Feature common.feature.server-foundation（服务端基础与公共数据约束）：条目缺 detail_url
  - [backend--server-foundation] Story common.story.layering（服务端分层与门面模块）：条目缺 detail_url
  - [backend--server-foundation] Story common.story.response-errors（统一响应体与集中异常处理）：条目缺 detail_url
  - [backend--server-foundation] Story common.story.health-config（健康检查端点与分环境配置）：条目缺 detail_url

### `backend--task`（业务表后端｜归属 task｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--task/spec.md`；Requirement 15 条，计划覆盖 15 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | **未确证（missing_url）** | 任务以总体为单位持久化、任务的三组取值集合、来源不是任务的存储列、进度不由任务承载、任务的来源是相对当前用户的判定、任务具有优先级、任务状态、创建者终止进行中的任务、完成率分子仅统计已关闭任务、任务具有起止时间、公司成员均可创建任务、上级可向下级无条件派发任务、审核范围按职位起始层配置、上级审核是有状态约束的独立动作、任务进度展示口径待定 |
| 任务 | Feature | `task.feature.record` | 71163454 | **未确证（missing_url）** | 任务以总体为单位持久化、任务的三组取值集合、来源不是任务的存储列、任务的来源是相对当前用户的判定、任务具有优先级、任务具有起止时间 |
| 任务 | Story | `task.story.persist` | 71163456 | **未确证（missing_url）** | 任务以总体为单位持久化、任务具有起止时间 |
| 任务 | Story | `task.story.enums` | 71163460 | **未确证（missing_url）** | 任务的三组取值集合、任务具有优先级 |
| 任务 | Story | `task.story.source-derivation` | 71163464 | **未确证（missing_url）** | 来源不是任务的存储列、任务的来源是相对当前用户的判定 |
| 任务 | Feature | `task.feature.creation-review` | 71163468 | **未确证（missing_url）** | 任务状态、公司成员均可创建任务、上级可向下级无条件派发任务、审核范围按职位起始层配置、上级审核是有状态约束的独立动作 |
| 任务 | Story | `task.story.create` | 71163473 | **未确证（missing_url）** | 公司成员均可创建任务、上级可向下级无条件派发任务 |
| 任务 | Story | `task.story.review-scope` | 71163477 | **未确证（missing_url）** | 审核范围按职位起始层配置 |
| 任务 | Story | `task.story.review-state` | 71163481 | **未确证（missing_url）** | 任务状态、上级审核是有状态约束的独立动作 |
| 任务 | Feature | `task.feature.termination` | 71163485 | **未确证（missing_url）** | 创建者终止进行中的任务、完成率分子仅统计已关闭任务 |
| 任务 | Story | `task.story.terminate` | 71163489 | **未确证（missing_url）** | 创建者终止进行中的任务 |
| 任务 | Story | `task.story.completion-rate` | 71163493 | **未确证（missing_url）** | 完成率分子仅统计已关闭任务 |
| 任务 | Feature | `task.feature.progress` | 71163497 | **未确证（missing_url）** | 进度不由任务承载、任务进度展示口径待定 |
| 任务 | Story | `task.story.progress-pending` | 71163501 | **未确证（missing_url）** | 进度不由任务承载、任务进度展示口径待定 |

- 阻断项：
  - [backend--task] Epic task.epic（任务业务表模块）：条目缺 detail_url
  - [backend--task] Feature task.feature.record（任务记录与受限取值）：条目缺 detail_url
  - [backend--task] Story task.story.persist（任务完整记录与起止时间）：条目缺 detail_url
  - [backend--task] Story task.story.enums（任务三组受限取值）：条目缺 detail_url
  - [backend--task] Story task.story.source-derivation（来源由创建者与当前用户判定）：条目缺 detail_url
  - [backend--task] Feature task.feature.creation-review（创建与审核状态机）：条目缺 detail_url
  - [backend--task] Story task.story.create（公司成员创建与向下级派发任务）：条目缺 detail_url
  - [backend--task] Story task.story.review-scope（审核起始层集中配置）：条目缺 detail_url
  - [backend--task] Story task.story.review-state（任务状态与上级审核独立动作）：条目缺 detail_url
  - [backend--task] Feature task.feature.termination（终止与完成率）：条目缺 detail_url
  - [backend--task] Story task.story.terminate（创建者终止进行中的任务）：条目缺 detail_url
  - [backend--task] Story task.story.completion-rate（完成率分子仅计已关闭任务）：条目缺 detail_url
  - …另有 2 条

### `backend--task-user`（业务表后端｜归属 task-user｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--task-user/spec.md`；Requirement 6 条，计划覆盖 6 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务-用户关系 | Epic | `task-user.epic` | 71163525 | **未确证（missing_url）** | 任务用户关系记录两端标识、任务与用户的关联为多对多、任务用户关系键与查询、关联上级与跨部门用户不受组织同级限制、关系写入不能绕过任务审核、本人关联任务查询最多返回十条 |
| 任务-用户关系 | Feature | `task-user.feature.record` | 71163528 | **未确证（missing_url）** | 任务用户关系记录两端标识、任务与用户的关联为多对多、任务用户关系键与查询 |
| 任务-用户关系 | Story | `task-user.story.record-two-ends` | 71163531 | **未确证（missing_url）** | 任务用户关系记录两端标识、任务与用户的关联为多对多 |
| 任务-用户关系 | Story | `task-user.story.unique-key-query` | 71163534 | **未确证（missing_url）** | 任务用户关系键与查询 |
| 任务-用户关系 | Feature | `task-user.feature.write-guard` | 71163538 | **未确证（missing_url）** | 关联上级与跨部门用户不受组织同级限制、关系写入不能绕过任务审核 |
| 任务-用户关系 | Story | `task-user.story.cross-dept-superior` | 71163542 | **未确证（missing_url）** | 关联上级与跨部门用户不受组织同级限制 |
| 任务-用户关系 | Story | `task-user.story.write-with-task-review` | 71163545 | **未确证（missing_url）** | 关系写入不能绕过任务审核 |
| 任务-用户关系 | Feature | `task-user.feature.my-tasks` | 71163547 | **未确证（missing_url）** | 本人关联任务查询最多返回十条 |
| 任务-用户关系 | Story | `task-user.story.my-tasks-top-ten` | 71163548 | **未确证（missing_url）** | 本人关联任务查询最多返回十条 |
| 任务-用户关系 | Feature | `task-user.feature.relation-display` | 71163550 | **未确证（missing_url）** | 任务用户关系记录两端标识、任务与用户的关联为多对多 |
| 任务-用户关系 | Story | `task-user.story.task-face-two-kinds` | 71163551 | **未确证（missing_url）** | 任务与用户的关联为多对多 |
| 任务-用户关系 | Story | `task-user.story.detail-assignees` | 71163552 | **未确证（missing_url）** | 任务用户关系记录两端标识 |

- 阻断项：
  - [backend--task-user] Epic task-user.epic（任务—用户关系业务表模块）：条目缺 detail_url
  - [backend--task-user] Feature task-user.feature.record（关联记录与唯一键）：条目缺 detail_url
  - [backend--task-user] Story task-user.story.record-two-ends（关联记录两端标识与多对多持久化）：条目缺 detail_url
  - [backend--task-user] Story task-user.story.unique-key-query（两端唯一键、去重与双向查询）：条目缺 detail_url
  - [backend--task-user] Feature task-user.feature.write-guard（关联写入的组织范围与审核边界）：条目缺 detail_url
  - [backend--task-user] Story task-user.story.cross-dept-superior（可关联上级与跨部门用户且不免除审核）：条目缺 detail_url
  - [backend--task-user] Story task-user.story.write-with-task-review（关系写入核验权限并与任务变更同事务）：条目缺 detail_url
  - [backend--task-user] Feature task-user.feature.my-tasks（本人关联任务查询与主页呈现）：条目缺 detail_url
  - [backend--task-user] Story task-user.story.my-tasks-top-ten（本人关联任务去重查询与主页前十条）：条目缺 detail_url
  - [backend--task-user] Feature task-user.feature.relation-display（任务面与详情页的关联人呈现）：条目缺 detail_url
  - [backend--task-user] Story task-user.story.task-face-two-kinds（任务面保留两类关联任务与关联人事实）：条目缺 detail_url
  - [backend--task-user] Story task-user.story.detail-assignees（任务详情页可见关联人）：条目缺 detail_url

### `backend--team`（业务表后端｜归属 team｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--team/spec.md`；Requirement 5 条，计划覆盖 5 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 团队 | Epic | `team.epic` | 71163524 | **未确证（missing_url）** | 团队记录标识名称与负责人、团队与部门之间没有硬关联、部门负责人创建团队并任命负责人、组织架构的上下级越权、团队模块提供组织关系推导事实 |
| 团队 | Feature | `team.feature.entity` | 71163527 | **未确证（missing_url）** | 团队记录标识名称与负责人、团队与部门之间没有硬关联、团队模块提供组织关系推导事实 |
| 团队 | Story | `team.story.record-fields` | 71163530 | **未确证（missing_url）** | 团队记录标识名称与负责人 |
| 团队 | Story | `team.story.no-department-field` | 71163533 | **未确证（missing_url）** | 团队与部门之间没有硬关联 |
| 团队 | Story | `team.story.derivation-facts` | 71163536 | **未确证（missing_url）** | 团队模块提供组织关系推导事实 |
| 团队 | Feature | `team.feature.scoped-creation` | 71163537 | **未确证（missing_url）** | 部门负责人创建团队并任命负责人、组织架构的上下级越权 |
| 团队 | Story | `team.story.scoped-create-appoint` | 71163540 | **未确证（missing_url）** | 部门负责人创建团队并任命负责人、组织架构的上下级越权 |

- 阻断项：
  - [backend--team] Epic team.epic（团队业务表模块）：条目缺 detail_url
  - [backend--team] Feature team.feature.entity（团队实体与归属事实）：条目缺 detail_url
  - [backend--team] Story team.story.record-fields（团队记录的标识、名称与负责人）：条目缺 detail_url
  - [backend--team] Story team.story.no-department-field（团队不持部门字段且归属经负责人推导）：条目缺 detail_url
  - [backend--team] Story team.story.derivation-facts（对外提供负责人与部门归属推导事实）：条目缺 detail_url
  - [backend--team] Feature team.feature.scoped-creation（本级创建与任命）：条目缺 detail_url
  - [backend--team] Story team.story.scoped-create-appoint（部门负责人本级创建团队并任命负责人）：条目缺 detail_url

### `backend--transport-security`（非业务后端｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--transport-security/spec.md`；Requirement 6 条，计划覆盖 6 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 对外服务使用加密传输、明文请求不可用、证书为自签名且包含访问地址、证书不内嵌于镜像、配置默认关闭且经环境变量启用、健康检查兼容两种状态 |
| 公共能力 | Feature | `common.feature.transport-security` | 71163420 | **未确证（missing_url）** | 对外服务使用加密传输、明文请求不可用、证书为自签名且包含访问地址、证书不内嵌于镜像、配置默认关闭且经环境变量启用、健康检查兼容两种状态 |
| 公共能力 | Story | `common.story.tls-transport` | 71163421 | **未确证（missing_url）** | 对外服务使用加密传输、明文请求不可用、健康检查兼容两种状态 |
| 公共能力 | Story | `common.story.tls-cert` | 71163422 | **未确证（missing_url）** | 证书为自签名且包含访问地址、证书不内嵌于镜像、配置默认关闭且经环境变量启用 |

- 阻断项：
  - [backend--transport-security] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [backend--transport-security] Feature common.feature.transport-security（传输安全）：条目缺 detail_url
  - [backend--transport-security] Story common.story.tls-transport（TLS 对外服务并拒绝明文）：条目缺 detail_url
  - [backend--transport-security] Story common.story.tls-cert（自签名证书、外置与默认关闭）：条目缺 detail_url

### `backend--user`（业务表后端｜归属 user｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--user/spec.md`；Requirement 9 条，计划覆盖 9 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 用户 | Epic | `user.epic` | 71163316 | **未确证（missing_url）** | 用户记录职位联系信息与个人信息、职位集合与分层、人员增删仅限管理员、完整的人员生命周期、用户读写采用用户资源权限、电话号码属于用户基础信息、用户可修改自己的密码、退出登录使当前会话失效、首次登录与后续登录使用同一权限来源 |
| 用户 | Feature | `user.feature.identity` | 71163319 | **未确证（missing_url）** | 用户记录职位联系信息与个人信息、职位集合与分层、人员增删仅限管理员、完整的人员生命周期、用户读写采用用户资源权限、电话号码属于用户基础信息 |
| 用户 | Story | `user.story.roster-write` | 71163322 | **未确证（missing_url）** | 用户记录职位联系信息与个人信息、人员增删仅限管理员、完整的人员生命周期 |
| 用户 | Story | `user.story.roster-read` | 71163328 | **未确证（missing_url）** | 用户记录职位联系信息与个人信息、用户读写采用用户资源权限 |
| 用户 | Story | `user.story.phone-text` | 71163331 | **未确证（missing_url）** | 电话号码属于用户基础信息 |
| 用户 | Story | `user.story.position-facts` | 71163334 | **未确证（missing_url）** | 职位集合与分层 |
| 用户 | Feature | `user.feature.profile` | 71163337 | **未确证（missing_url）** | 用户读写采用用户资源权限、用户可修改自己的密码 |
| 用户 | Story | `user.story.profile-view-edit` | 71163339 | **未确证（missing_url）** | 用户读写采用用户资源权限 |
| 用户 | Story | `user.story.password-self` | 71163345 | **未确证（missing_url）** | 用户可修改自己的密码 |
| 用户 | Feature | `user.feature.session` | 71163349 | **未确证（missing_url）** | 退出登录使当前会话失效、首次登录与后续登录使用同一权限来源 |
| 用户 | Story | `user.story.logout-session` | 71163352 | **未确证（missing_url）** | 退出登录使当前会话失效 |
| 用户 | Story | `user.story.login-authorization` | 71163354 | **未确证（missing_url）** | 首次登录与后续登录使用同一权限来源 |

- 阻断项：
  - [backend--user] Epic user.epic（用户业务表模块）：条目缺 detail_url
  - [backend--user] Feature user.feature.identity（人员身份与个人信息）：条目缺 detail_url
  - [backend--user] Story user.story.roster-write（管理员录入与变更人员）：条目缺 detail_url
  - [backend--user] Story user.story.roster-read（查看人员资料）：条目缺 detail_url
  - [backend--user] Story user.story.phone-text（电话号码按文本保存读取）：条目缺 detail_url
  - [backend--user] Story user.story.position-facts（职位取值与层级事实）：条目缺 detail_url
  - [backend--user] Feature user.feature.profile（个人资料与本人操作）：条目缺 detail_url
  - [backend--user] Story user.story.profile-view-edit（陈列并修改个人信息）：条目缺 detail_url
  - [backend--user] Story user.story.password-self（本人修改密码）：条目缺 detail_url
  - [backend--user] Feature user.feature.session（登录会话与退出）：条目缺 detail_url
  - [backend--user] Story user.story.logout-session（退出登录与会话失效）：条目缺 detail_url
  - [backend--user] Story user.story.login-authorization（首次登录与后续登录使用同一权限来源）：条目缺 detail_url

### `backend--user-department`（业务表后端｜归属 user-department｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--user-department/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 用户-部门关系 | Epic | `user-department.epic` | 71163556 | **未确证（missing_url）** | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询 |
| 用户-部门关系 | Feature | `user-department.feature.membership` | 71163559 | **未确证（missing_url）** | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询 |
| 用户-部门关系 | Story | `user-department.story.link-create` | 71163560 | **未确证（missing_url）** | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询 |
| 用户-部门关系 | Story | `user-department.story.link-integrity` | 71163562 | **未确证（missing_url）** | 用户部门关系键与查询 |
| 用户-部门关系 | Feature | `user-department.feature.facts` | 71163564 | **未确证（missing_url）** | 用户部门关系键与查询 |
| 用户-部门关系 | Story | `user-department.story.query-and-tree` | 71163567 | **未确证（missing_url）** | 用户部门关系键与查询 |

- 阻断项：
  - [backend--user-department] Epic user-department.epic（用户—部门关系业务表模块）：条目缺 detail_url
  - [backend--user-department] Feature user-department.feature.membership（多对多归属关系的建立与约束）：条目缺 detail_url
  - [backend--user-department] Story user-department.story.link-create（建立并保留用户—部门归属关系）：条目缺 detail_url
  - [backend--user-department] Story user-department.story.link-integrity（归属写入的两端存在性校验）：条目缺 detail_url
  - [backend--user-department] Feature user-department.feature.facts（归属事实的按端查询与组织树呈现）：条目缺 detail_url
  - [backend--user-department] Story user-department.story.query-and-tree（按端查询归属事实并呈现组织树成员分段）：条目缺 detail_url

### `backend--user-team`（业务表后端｜归属 user-team｜只出计划（URL 未确证））

- 路径：`openspec/specs/backend--user-team/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 用户-团队关系 | Epic | `user-team.epic` | 71163555 | **未确证（missing_url）** | 用户团队关系独立持久化、用户与团队的归属为多对多、团队负责人将人员加入本团队、用户团队关系键与查询 |
| 用户-团队关系 | Feature | `user-team.feature.membership` | 71163557 | **未确证（missing_url）** | 用户团队关系独立持久化、用户与团队的归属为多对多 |
| 用户-团队关系 | Story | `user-team.story.membership-write` | 71163561 | **未确证（missing_url）** | 用户团队关系独立持久化、用户与团队的归属为多对多 |
| 用户-团队关系 | Feature | `user-team.feature.lead-add` | 71163563 | **未确证（missing_url）** | 团队负责人将人员加入本团队 |
| 用户-团队关系 | Story | `user-team.story.lead-add-member` | 71163565 | **未确证（missing_url）** | 团队负责人将人员加入本团队 |
| 用户-团队关系 | Feature | `user-team.feature.key-query` | 71163566 | **未确证（missing_url）** | 用户团队关系键与查询 |
| 用户-团队关系 | Story | `user-team.story.key-query-tree` | 71163568 | **未确证（missing_url）** | 用户团队关系键与查询 |

- 阻断项：
  - [backend--user-team] Epic user-team.epic（用户—团队关系业务表模块）：条目缺 detail_url
  - [backend--user-team] Feature user-team.feature.membership（团队成员归属记录与多对多）：条目缺 detail_url
  - [backend--user-team] Story user-team.story.membership-write（记录团队成员归属与多对多事实）：条目缺 detail_url
  - [backend--user-team] Feature user-team.feature.lead-add（团队负责人加入本团队人员）：条目缺 detail_url
  - [backend--user-team] Story user-team.story.lead-add-member（团队负责人加入成员并受本级范围约束）：条目缺 detail_url
  - [backend--user-team] Feature user-team.feature.key-query（关系键、双向查询与组织树成员归属）：条目缺 detail_url
  - [backend--user-team] Story user-team.story.key-query-tree（关系键唯一、双向查询与组织树成员呈现）：条目缺 detail_url

### `frontend--admin-home`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--admin-home/spec.md`；Requirement 1 条，计划覆盖 1 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | **未确证（missing_url）** | 管理端有首页并展示统计信息 |
| 任务 | Feature | `task.feature.admin` | 71163504 | **未确证（missing_url）** | 管理端有首页并展示统计信息 |
| 任务 | Story | `task.story.admin-home-stats` | 71163510 | **未确证（missing_url）** | 管理端有首页并展示统计信息 |

- 阻断项：
  - [frontend--admin-home] Epic task.epic（任务业务表模块）：条目缺 detail_url
  - [frontend--admin-home] Feature task.feature.admin（管理端任务管理、公司十大任务与首页统计）：条目缺 detail_url
  - [frontend--admin-home] Story task.story.admin-home-stats（管理端首页展示统计信息）：条目缺 detail_url

### `frontend--admin-organization`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--admin-organization/spec.md`；Requirement 1 条，计划覆盖 1 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 用户 | Epic | `user.epic` | 71163316 | **未确证（missing_url）** | 组织架构以树形结构呈现（用户 段） |
| 用户 | Feature | `user.feature.identity` | 71163319 | **未确证（missing_url）** | 组织架构以树形结构呈现 |
| 用户 | Story | `user.story.roster-read` | 71163328 | **未确证（missing_url）** | 组织架构以树形结构呈现 |
| 部门 | Epic | `department.epic` | 71163523 | **未确证（missing_url）** | 组织架构以树形结构呈现（部门 段） |
| 部门 | Feature | `department.feature.org-tree-presentation` | 71163541 | **未确证（missing_url）** | 组织架构以树形结构呈现 |
| 部门 | Story | `department.story.org-tree-dept-segment` | 71163544 | **未确证（missing_url）** | 组织架构以树形结构呈现 |
| 用户-部门关系 | Epic | `user-department.epic` | 71163556 | **未确证（missing_url）** | 组织架构以树形结构呈现（用户-部门关系 段） |
| 用户-部门关系 | Feature | `user-department.feature.facts` | 71163564 | **未确证（missing_url）** | 组织架构以树形结构呈现 |
| 用户-部门关系 | Story | `user-department.story.query-and-tree` | 71163567 | **未确证（missing_url）** | 组织架构以树形结构呈现 |
| 团队 | Epic | `team.epic` | 71163524 | **未确证（missing_url）** | 组织架构以树形结构呈现（团队 段） |
| 团队 | Feature | `team.feature.org-tree` | 71163543 | **未确证（missing_url）** | 组织架构以树形结构呈现 |
| 团队 | Story | `team.story.org-tree-team-node` | 71163546 | **未确证（missing_url）** | 组织架构以树形结构呈现 |
| 用户-团队关系 | Epic | `user-team.epic` | 71163555 | **未确证（missing_url）** | 组织架构以树形结构呈现（用户-团队关系 段） |
| 用户-团队关系 | Feature | `user-team.feature.key-query` | 71163566 | **未确证（missing_url）** | 组织架构以树形结构呈现 |
| 用户-团队关系 | Story | `user-team.story.key-query-tree` | 71163568 | **未确证（missing_url）** | 组织架构以树形结构呈现 |

- 阻断项：
  - [frontend--admin-organization] Epic user.epic（用户业务表模块）：条目缺 detail_url
  - [frontend--admin-organization] Feature user.feature.identity（人员身份与个人信息）：条目缺 detail_url
  - [frontend--admin-organization] Story user.story.roster-read（查看人员资料）：条目缺 detail_url
  - [frontend--admin-organization] Epic department.epic（部门业务表模块）：条目缺 detail_url
  - [frontend--admin-organization] Feature department.feature.org-tree-presentation（组织架构树的部门分段）：条目缺 detail_url
  - [frontend--admin-organization] Story department.story.org-tree-dept-segment（组织架构树的部门节点与负责人呈现）：条目缺 detail_url
  - [frontend--admin-organization] Epic user-department.epic（用户—部门关系业务表模块）：条目缺 detail_url
  - [frontend--admin-organization] Feature user-department.feature.facts（归属事实的按端查询与组织树呈现）：条目缺 detail_url
  - [frontend--admin-organization] Story user-department.story.query-and-tree（按端查询归属事实并呈现组织树成员分段）：条目缺 detail_url
  - [frontend--admin-organization] Epic team.epic（团队业务表模块）：条目缺 detail_url
  - [frontend--admin-organization] Feature team.feature.org-tree（组织树中的团队呈现）：条目缺 detail_url
  - [frontend--admin-organization] Story team.story.org-tree-team-node（组织架构树中的团队节点与归属呈现）：条目缺 detail_url
  - …另有 3 条

### `frontend--admin-personnel`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--admin-personnel/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 用户 | Epic | `user.epic` | 71163316 | **未确证（missing_url）** | 人员增删仅限管理员、完整的人员生命周期、人员管理以列表形式呈现 |
| 用户 | Feature | `user.feature.identity` | 71163319 | **未确证（missing_url）** | 人员增删仅限管理员、完整的人员生命周期、人员管理以列表形式呈现 |
| 用户 | Story | `user.story.roster-write` | 71163322 | **未确证（missing_url）** | 人员增删仅限管理员、完整的人员生命周期 |
| 用户 | Story | `user.story.roster-list` | 71163325 | **未确证（missing_url）** | 完整的人员生命周期、人员管理以列表形式呈现 |
| 用户 | Story | `user.story.roster-read` | 71163328 | **未确证（missing_url）** | 人员管理以列表形式呈现 |
| 用户 | Story | `user.story.position-facts` | 71163334 | **未确证（missing_url）** | 人员管理以列表形式呈现 |

- 阻断项：
  - [frontend--admin-personnel] Epic user.epic（用户业务表模块）：条目缺 detail_url
  - [frontend--admin-personnel] Feature user.feature.identity（人员身份与个人信息）：条目缺 detail_url
  - [frontend--admin-personnel] Story user.story.roster-write（管理员录入与变更人员）：条目缺 detail_url
  - [frontend--admin-personnel] Story user.story.roster-list（人员列表与生命周期呈现）：条目缺 detail_url
  - [frontend--admin-personnel] Story user.story.roster-read（查看人员资料）：条目缺 detail_url
  - [frontend--admin-personnel] Story user.story.position-facts（职位取值与层级事实）：条目缺 detail_url

### `frontend--admin-shell`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--admin-shell/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 职位-权限实体关系 | Epic | `role-permission.epic` | 71163315 | **未确证（missing_url）** | 管理端登录须具备职位准入资格（职位-权限实体关系 段） |
| 职位-权限实体关系 | Feature | `role-permission.feature.access-boundary` | 71163343 | **未确证（missing_url）** | 管理端登录须具备职位准入资格 |
| 职位-权限实体关系 | Story | `role-permission.story.admin-login-access` | 71163351 | **未确证（missing_url）** | 管理端登录须具备职位准入资格 |
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 管理端采用左侧导航加右侧工作区、导航按业务闭环组织（公共能力 段） |
| 公共能力 | Feature | `common.feature.ui-navigation` | 71163437 | **未确证（missing_url）** | 管理端采用左侧导航加右侧工作区、导航按业务闭环组织 |
| 公共能力 | Story | `common.story.admin-shell` | 71163440 | **未确证（missing_url）** | 管理端采用左侧导航加右侧工作区、导航按业务闭环组织 |

- 阻断项：
  - [frontend--admin-shell] Epic role-permission.epic（职位—权限实体关系业务表模块）：条目缺 detail_url
  - [frontend--admin-shell] Feature role-permission.feature.access-boundary（审核资格与准入边界）：条目缺 detail_url
  - [frontend--admin-shell] Story role-permission.story.admin-login-access（管理端登录职位准入校验与准入结果呈现）：条目缺 detail_url
  - [frontend--admin-shell] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [frontend--admin-shell] Feature common.feature.ui-navigation（员工端导航与管理端外壳）：条目缺 detail_url
  - [frontend--admin-shell] Story common.story.admin-shell（管理端左导航右工作区与闭环分组）：条目缺 detail_url

### `frontend--admin-system`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--admin-system/spec.md`；Requirement 2 条，计划覆盖 2 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 展示既有运行时信息、返回管理端首页 |
| 公共能力 | Feature | `common.feature.ui-navigation` | 71163437 | **未确证（missing_url）** | 展示既有运行时信息、返回管理端首页 |
| 公共能力 | Story | `common.story.admin-system` | 71163442 | **未确证（missing_url）** | 展示既有运行时信息、返回管理端首页 |

- 阻断项：
  - [frontend--admin-system] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [frontend--admin-system] Feature common.feature.ui-navigation（员工端导航与管理端外壳）：条目缺 detail_url
  - [frontend--admin-system] Story common.story.admin-system（管理端系统信息页）：条目缺 detail_url

### `frontend--admin-task`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--admin-task/spec.md`；Requirement 2 条，计划覆盖 2 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | **未确证（missing_url）** | 管理端提供任务的完整增删改查、管理端设置公司十大任务 |
| 任务 | Feature | `task.feature.admin` | 71163504 | **未确证（missing_url）** | 管理端提供任务的完整增删改查、管理端设置公司十大任务 |
| 任务 | Story | `task.story.admin-crud` | 71163506 | **未确证（missing_url）** | 管理端提供任务的完整增删改查 |
| 任务 | Story | `task.story.top-ten-config` | 71163508 | **未确证（missing_url）** | 管理端设置公司十大任务 |

- 阻断项：
  - [frontend--admin-task] Epic task.epic（任务业务表模块）：条目缺 detail_url
  - [frontend--admin-task] Feature task.feature.admin（管理端任务管理、公司十大任务与首页统计）：条目缺 detail_url
  - [frontend--admin-task] Story task.story.admin-crud（管理端任务完整增删改查）：条目缺 detail_url
  - [frontend--admin-task] Story task.story.top-ten-config（公司十大任务设置与主页呈现闭环）：条目缺 detail_url

### `frontend--client-entrypoints`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--client-entrypoints/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 双入口结构、两套产物独立构建、共享代码的边界、共用界面元素的单一实现 |
| 公共能力 | Feature | `common.feature.ui-entrypoints` | 71163431 | **未确证（missing_url）** | 双入口结构、两套产物独立构建、共享代码的边界、共用界面元素的单一实现 |
| 公共能力 | Story | `common.story.entrypoints` | 71163433 | **未确证（missing_url）** | 双入口结构、两套产物独立构建、共享代码的边界、共用界面元素的单一实现 |

- 阻断项：
  - [frontend--client-entrypoints] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [frontend--client-entrypoints] Feature common.feature.ui-entrypoints（双入口与共用呈现约定）：条目缺 detail_url
  - [frontend--client-entrypoints] Story common.story.entrypoints（双入口、独立产物与共享边界）：条目缺 detail_url

### `frontend--design-language`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--design-language/spec.md`；Requirement 5 条，计划覆盖 5 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 放不下的单行文本可横向拖动查看、堆叠超出的内容可纵向拖动查看、两个拖动方向各有所指、拖动手势在各处一致、提示不得依赖颜色单独表意 |
| 公共能力 | Feature | `common.feature.ui-entrypoints` | 71163431 | **未确证（missing_url）** | 放不下的单行文本可横向拖动查看、堆叠超出的内容可纵向拖动查看、两个拖动方向各有所指、拖动手势在各处一致、提示不得依赖颜色单独表意 |
| 公共能力 | Story | `common.story.drag-single-line` | 71163434 | **未确证（missing_url）** | 放不下的单行文本可横向拖动查看、两个拖动方向各有所指 |
| 公共能力 | Story | `common.story.drag-stacked` | 71163435 | **未确证（missing_url）** | 堆叠超出的内容可纵向拖动查看 |
| 公共能力 | Story | `common.story.drag-consistency` | 71163436 | **未确证（missing_url）** | 拖动手势在各处一致、提示不得依赖颜色单独表意 |

- 阻断项：
  - [frontend--design-language] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [frontend--design-language] Feature common.feature.ui-entrypoints（双入口与共用呈现约定）：条目缺 detail_url
  - [frontend--design-language] Story common.story.drag-single-line（单行文本横向拖动与方向分工）：条目缺 detail_url
  - [frontend--design-language] Story common.story.drag-stacked（堆叠超出内容纵向拖动）：条目缺 detail_url
  - [frontend--design-language] Story common.story.drag-consistency（拖动手势一致与非颜色提示）：条目缺 detail_url

### `frontend--field-ai`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--field-ai/spec.md`；Requirement 5 条，计划覆盖 5 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| AI分析报告 | Epic | `ai-report.epic` | 71163458 | **未确证（missing_url）** | 呈现客观数据、分析结果分为三个独立板块、默认摘要并独立展开全文、全文采用统一且可完整阅读的层级、预览与排版不编造分析内容 |
| AI分析报告 | Feature | `ai-report.feature.generation` | 71163471 | **未确证（missing_url）** | 分析结果分为三个独立板块 |
| AI分析报告 | Story | `ai-report.story.generate-three-sections` | 71163482 | **未确证（missing_url）** | 分析结果分为三个独立板块 |
| AI分析报告 | Feature | `ai-report.feature.page` | 71163507 | **未确证（missing_url）** | 呈现客观数据、默认摘要并独立展开全文、全文采用统一且可完整阅读的层级、预览与排版不编造分析内容 |
| AI分析报告 | Story | `ai-report.story.page-objective-data` | 71163509 | **未确证（missing_url）** | 呈现客观数据 |
| AI分析报告 | Story | `ai-report.story.page-reader` | 71163511 | **未确证（missing_url）** | 默认摘要并独立展开全文、全文采用统一且可完整阅读的层级 |
| AI分析报告 | Story | `ai-report.story.page-no-fabrication` | 71163513 | **未确证（missing_url）** | 预览与排版不编造分析内容 |

- 阻断项：
  - [frontend--field-ai] Epic ai-report.epic（AI 分析报告业务表模块）：条目缺 detail_url
  - [frontend--field-ai] Feature ai-report.feature.generation（系统触发与输入上下文）：条目缺 detail_url
  - [frontend--field-ai] Story ai-report.story.generate-three-sections（生成并分板块呈现画像、近期建议与职业规划建议）：条目缺 detail_url
  - [frontend--field-ai] Feature ai-report.feature.page（AI 分析页面呈现）：条目缺 detail_url
  - [frontend--field-ai] Story ai-report.story.page-objective-data（客观数据区域呈现任务与日志数据）：条目缺 detail_url
  - [frontend--field-ai] Story ai-report.story.page-reader（三板块摘要预览、独立展开与统一阅读层级）：条目缺 detail_url
  - [frontend--field-ai] Story ai-report.story.page-no-fabrication（预览与排版不编造分析内容）：条目缺 detail_url

### `frontend--field-calendar`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--field-calendar/spec.md`；Requirement 7 条，计划覆盖 7 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | **未确证（missing_url）** | 默认进入月视图、视图呈现的内容为任务、参考实现不构成要求、月周日三级视图与逐级返回、月格最多三条并显示剩余数量、年月选择面板确认后生效、周视图按周一开始 |
| 任务 | Feature | `task.feature.calendar` | 71163516 | **未确证（missing_url）** | 默认进入月视图、视图呈现的内容为任务、参考实现不构成要求、月周日三级视图与逐级返回、月格最多三条并显示剩余数量、年月选择面板确认后生效、周视图按周一开始 |
| 任务 | Story | `task.story.calendar-levels` | 71163517 | **未确证（missing_url）** | 默认进入月视图、视图呈现的内容为任务、参考实现不构成要求、月周日三级视图与逐级返回、周视图按周一开始 |
| 任务 | Story | `task.story.calendar-month-cell` | 71163518 | **未确证（missing_url）** | 月格最多三条并显示剩余数量 |
| 任务 | Story | `task.story.calendar-month-picker` | 71163519 | **未确证（missing_url）** | 年月选择面板确认后生效 |

- 阻断项：
  - [frontend--field-calendar] Epic task.epic（任务业务表模块）：条目缺 detail_url
  - [frontend--field-calendar] Feature task.feature.calendar（员工端日历视图）：条目缺 detail_url
  - [frontend--field-calendar] Story task.story.calendar-levels（默认月视图与月周日三级视图导航）：条目缺 detail_url
  - [frontend--field-calendar] Story task.story.calendar-month-cell（月格最多三条并显示剩余数量）：条目缺 detail_url
  - [frontend--field-calendar] Story task.story.calendar-month-picker（年月选择面板确认后生效）：条目缺 detail_url

### `frontend--field-home`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--field-home/spec.md`；Requirement 6 条，计划覆盖 6 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | **未确证（missing_url）** | 主页四格固定标题与位置、公司十大任务读取管理端设置、主页只读，任务可就地展开（任务 段） |
| 任务 | Feature | `task.feature.admin` | 71163504 | **未确证（missing_url）** | 主页四格固定标题与位置、公司十大任务读取管理端设置 |
| 任务 | Story | `task.story.top-ten-config` | 71163508 | **未确证（missing_url）** | 主页四格固定标题与位置、公司十大任务读取管理端设置 |
| 任务 | Feature | `task.feature.home` | 71163520 | **未确证（missing_url）** | 主页只读，任务可就地展开 |
| 任务 | Story | `task.story.home-readonly-expand` | 71163521 | **未确证（missing_url）** | 主页只读，任务可就地展开 |
| 日志 | Epic | `journal.epic` | 71163459 | **未确证（missing_url）** | 本人日志展示近十个自然日、主页摘要允许详情阅读（日志 段） |
| 日志 | Feature | `journal.feature.access-and-query` | 71163484 | **未确证（missing_url）** | 本人日志展示近十个自然日 |
| 日志 | Story | `journal.story.recent-journal-query` | 71163490 | **未确证（missing_url）** | 本人日志展示近十个自然日 |
| 日志 | Feature | `journal.feature.page-reading` | 71163496 | **未确证（missing_url）** | 主页摘要允许详情阅读 |
| 日志 | Story | `journal.story.history-read` | 71163498 | **未确证（missing_url）** | 主页摘要允许详情阅读 |
| 目标 | Epic | `goal.epic` | 71163304 | **未确证（missing_url）** | 主页四格固定标题与位置、主页摘要允许详情阅读（目标 段） |
| 目标 | Feature | `goal.feature.home-slot` | 71163313 | **未确证（missing_url）** | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 目标 | Story | `goal.story.home-goal-blank` | 71163314 | **未确证（missing_url）** | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 任务-用户关系 | Epic | `task-user.epic` | 71163525 | **未确证（missing_url）** | 主页四格固定标题与位置、个人关联任务展示前十条、主页摘要允许详情阅读（任务-用户关系 段） |
| 任务-用户关系 | Feature | `task-user.feature.my-tasks` | 71163547 | **未确证（missing_url）** | 主页四格固定标题与位置、个人关联任务展示前十条、主页摘要允许详情阅读 |
| 任务-用户关系 | Story | `task-user.story.my-tasks-top-ten` | 71163548 | **未确证（missing_url）** | 个人关联任务展示前十条 |
| 任务-用户关系 | Story | `task-user.story.home-tile-framing` | 71163549 | **未确证（missing_url）** | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 主页四格固定标题与位置、主页摘要允许详情阅读（公共能力 段） |
| 公共能力 | Feature | `common.feature.home-frame` | 71163443 | **未确证（missing_url）** | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 公共能力 | Story | `common.story.home-grid` | 71163444 | **未确证（missing_url）** | 主页四格固定标题与位置 |
| 公共能力 | Story | `common.story.home-summary` | 71163445 | **未确证（missing_url）** | 主页摘要允许详情阅读 |

- 阻断项：
  - [frontend--field-home] Epic task.epic（任务业务表模块）：条目缺 detail_url
  - [frontend--field-home] Feature task.feature.admin（管理端任务管理、公司十大任务与首页统计）：条目缺 detail_url
  - [frontend--field-home] Story task.story.top-ten-config（公司十大任务设置与主页呈现闭环）：条目缺 detail_url
  - [frontend--field-home] Feature task.feature.home（主页公司任务区域）：条目缺 detail_url
  - [frontend--field-home] Story task.story.home-readonly-expand（主页公司任务只读与就地展开）：条目缺 detail_url
  - [frontend--field-home] Epic journal.epic（日志业务表模块）：条目缺 detail_url
  - [frontend--field-home] Feature journal.feature.access-and-query（授权与查询）：条目缺 detail_url
  - [frontend--field-home] Story journal.story.recent-journal-query（最近十天查询与主页最近日志显示）：条目缺 detail_url
  - [frontend--field-home] Feature journal.feature.page-reading（页面阅读与任务引用）：条目缺 detail_url
  - [frontend--field-home] Story journal.story.history-read（全部历史摘要与只读全文阅读）：条目缺 detail_url
  - [frontend--field-home] Epic goal.epic（目标业务表模块）：条目缺 detail_url
  - [frontend--field-home] Feature goal.feature.home-slot（主页公司十大目标标题与空区）：条目缺 detail_url
  - …另有 9 条

### `frontend--field-journal`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--field-journal/spec.md`；Requirement 6 条，计划覆盖 6 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 日志 | Epic | `journal.epic` | 71163459 | **未确证（missing_url）** | 「日志」指个人日志而非运行日志、每人每天一条、日志记录当天工作与未来计划、日志的新增与历史查询、当天编辑与历史阅读分区、可以关联任务 |
| 日志 | Feature | `journal.feature.daily-write` | 71163462 | **未确证（missing_url）** | 「日志」指个人日志而非运行日志、每人每天一条、日志记录当天工作与未来计划、当天编辑与历史阅读分区 |
| 日志 | Story | `journal.story.day-edit-record` | 71163470 | **未确证（missing_url）** | 「日志」指个人日志而非运行日志、每人每天一条、日志记录当天工作与未来计划、当天编辑与历史阅读分区 |
| 日志 | Feature | `journal.feature.page-reading` | 71163496 | **未确证（missing_url）** | 日志的新增与历史查询、当天编辑与历史阅读分区、可以关联任务 |
| 日志 | Story | `journal.story.history-read` | 71163498 | **未确证（missing_url）** | 日志的新增与历史查询、当天编辑与历史阅读分区 |
| 日志 | Story | `journal.story.page-task-reference` | 71163502 | **未确证（missing_url）** | 可以关联任务 |

- 阻断项：
  - [frontend--field-journal] Epic journal.epic（日志业务表模块）：条目缺 detail_url
  - [frontend--field-journal] Feature journal.feature.daily-write（逐日日志写入与保护）：条目缺 detail_url
  - [frontend--field-journal] Story journal.story.day-edit-record（当天日志写入、改写与历史原文保护）：条目缺 detail_url
  - [frontend--field-journal] Feature journal.feature.page-reading（页面阅读与任务引用）：条目缺 detail_url
  - [frontend--field-journal] Story journal.story.history-read（全部历史摘要与只读全文阅读）：条目缺 detail_url
  - [frontend--field-journal] Story journal.story.page-task-reference（在原文中手动引用任务）：条目缺 detail_url

### `frontend--field-navigation`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--field-navigation/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 员工端底部导航、无导航不可达的顶层页面、日志页与任务页互为两面，可翻转切换 |
| 公共能力 | Feature | `common.feature.ui-navigation` | 71163437 | **未确证（missing_url）** | 员工端底部导航、无导航不可达的顶层页面、日志页与任务页互为两面，可翻转切换 |
| 公共能力 | Story | `common.story.field-nav-bottom` | 71163438 | **未确证（missing_url）** | 员工端底部导航、无导航不可达的顶层页面 |
| 公共能力 | Story | `common.story.field-nav-flip` | 71163439 | **未确证（missing_url）** | 日志页与任务页互为两面，可翻转切换 |

- 阻断项：
  - [frontend--field-navigation] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [frontend--field-navigation] Feature common.feature.ui-navigation（员工端导航与管理端外壳）：条目缺 detail_url
  - [frontend--field-navigation] Story common.story.field-nav-bottom（员工端底部导航与顶层可达）：条目缺 detail_url
  - [frontend--field-navigation] Story common.story.field-nav-flip（日志入口两面与翻转控件）：条目缺 detail_url

### `frontend--field-profile`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--field-profile/spec.md`；Requirement 7 条，计划覆盖 7 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 用户 | Epic | `user.epic` | 71163316 | **未确证（missing_url）** | 陈列个人信息、修改个人信息、页面底部提供红色退出登录按钮、退出前确认、退出后不能恢复原登录状态、展示活跃度与工作量、统计随数据变化 |
| 用户 | Feature | `user.feature.profile` | 71163337 | **未确证（missing_url）** | 陈列个人信息、修改个人信息、展示活跃度与工作量、统计随数据变化 |
| 用户 | Story | `user.story.profile-view-edit` | 71163339 | **未确证（missing_url）** | 陈列个人信息、修改个人信息 |
| 用户 | Story | `user.story.activity-workload-pending` | 71163342 | **未确证（missing_url）** | 展示活跃度与工作量、统计随数据变化 |
| 用户 | Feature | `user.feature.session` | 71163349 | **未确证（missing_url）** | 页面底部提供红色退出登录按钮、退出前确认、退出后不能恢复原登录状态 |
| 用户 | Story | `user.story.logout-session` | 71163352 | **未确证（missing_url）** | 页面底部提供红色退出登录按钮、退出前确认、退出后不能恢复原登录状态 |

- 阻断项：
  - [frontend--field-profile] Epic user.epic（用户业务表模块）：条目缺 detail_url
  - [frontend--field-profile] Feature user.feature.profile（个人资料与本人操作）：条目缺 detail_url
  - [frontend--field-profile] Story user.story.profile-view-edit（陈列并修改个人信息）：条目缺 detail_url
  - [frontend--field-profile] Story user.story.activity-workload-pending（活跃度与工作量待定展示）：条目缺 detail_url
  - [frontend--field-profile] Feature user.feature.session（登录会话与退出）：条目缺 detail_url
  - [frontend--field-profile] Story user.story.logout-session（退出登录与会话失效）：条目缺 detail_url

### `frontend--field-task`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--field-task/spec.md`；Requirement 2 条，计划覆盖 2 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | **未确证（missing_url）** | 任务页展示任务列表与详情（任务 段） |
| 任务 | Feature | `task.feature.field-list` | 71163512 | **未确证（missing_url）** | 任务页展示任务列表与详情 |
| 任务 | Story | `task.story.field-list` | 71163514 | **未确证（missing_url）** | 任务页展示任务列表与详情 |
| 任务-用户关系 | Epic | `task-user.epic` | 71163525 | **未确证（missing_url）** | 任务面保留两类关联任务（任务-用户关系 段） |
| 任务-用户关系 | Feature | `task-user.feature.relation-display` | 71163550 | **未确证（missing_url）** | 任务面保留两类关联任务 |
| 任务-用户关系 | Story | `task-user.story.task-face-two-kinds` | 71163551 | **未确证（missing_url）** | 任务面保留两类关联任务 |

- 阻断项：
  - [frontend--field-task] Epic task.epic（任务业务表模块）：条目缺 detail_url
  - [frontend--field-task] Feature task.feature.field-list（员工端任务列表与详情）：条目缺 detail_url
  - [frontend--field-task] Story task.story.field-list（员工端任务列表框架与进入详情）：条目缺 detail_url
  - [frontend--field-task] Epic task-user.epic（任务—用户关系业务表模块）：条目缺 detail_url
  - [frontend--field-task] Feature task-user.feature.relation-display（任务面与详情页的关联人呈现）：条目缺 detail_url
  - [frontend--field-task] Story task-user.story.task-face-two-kinds（任务面保留两类关联任务与关联人事实）：条目缺 detail_url

### `frontend--field-task-detail`（前端页面｜归属 audit｜只出计划（URL 未确证））

- 路径：`openspec/specs/frontend--field-task-detail/spec.md`；Requirement 2 条，计划覆盖 2 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | **未确证（missing_url）** | 任务的可见属性、详情如实呈现状态与待定进度（任务 段） |
| 任务 | Feature | `task.feature.field-list` | 71163512 | **未确证（missing_url）** | 任务的可见属性、详情如实呈现状态与待定进度 |
| 任务 | Story | `task.story.detail` | 71163515 | **未确证（missing_url）** | 任务的可见属性、详情如实呈现状态与待定进度 |
| 任务-用户关系 | Epic | `task-user.epic` | 71163525 | **未确证（missing_url）** | 任务的可见属性（任务-用户关系 段） |
| 任务-用户关系 | Feature | `task-user.feature.relation-display` | 71163550 | **未确证（missing_url）** | 任务的可见属性 |
| 任务-用户关系 | Story | `task-user.story.detail-assignees` | 71163552 | **未确证（missing_url）** | 任务的可见属性 |

- 阻断项：
  - [frontend--field-task-detail] Epic task.epic（任务业务表模块）：条目缺 detail_url
  - [frontend--field-task-detail] Feature task.feature.field-list（员工端任务列表与详情）：条目缺 detail_url
  - [frontend--field-task-detail] Story task.story.detail（任务详情可见属性与真实状态）：条目缺 detail_url
  - [frontend--field-task-detail] Epic task-user.epic（任务—用户关系业务表模块）：条目缺 detail_url
  - [frontend--field-task-detail] Feature task-user.feature.relation-display（任务面与详情页的关联人呈现）：条目缺 detail_url
  - [frontend--field-task-detail] Story task-user.story.detail-assignees（任务详情页可见关联人）：条目缺 detail_url

### `procedure--ci-pipeline`（流程｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/procedure--ci-pipeline/spec.md`；Requirement 9 条，计划覆盖 9 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 构建在流水线环境完成、构建顺序、镜像在部署目标构建、凭据不落版本库、流水线失败即阻断、Actions 提供合入前回归反馈、平台复用检查且部署责任明确、契约链路检查阻断漂移、检查报告与必需检查分离 |
| 公共能力 | Feature | `common.feature.ci-pipeline` | 71163427 | **未确证（missing_url）** | 构建在流水线环境完成、构建顺序、镜像在部署目标构建、凭据不落版本库、流水线失败即阻断、Actions 提供合入前回归反馈、平台复用检查且部署责任明确、契约链路检查阻断漂移、检查报告与必需检查分离 |
| 公共能力 | Story | `common.story.ci-pipeline` | 71163428 | **未确证（missing_url）** | 构建在流水线环境完成、构建顺序、镜像在部署目标构建、凭据不落版本库、流水线失败即阻断、平台复用检查且部署责任明确 |
| 公共能力 | Story | `common.story.ci-quality` | 71163429 | **未确证（missing_url）** | Actions 提供合入前回归反馈、契约链路检查阻断漂移、检查报告与必需检查分离 |

- 阻断项：
  - [procedure--ci-pipeline] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [procedure--ci-pipeline] Feature common.feature.ci-pipeline（流水线、回归反馈与覆盖率）：条目缺 detail_url
  - [procedure--ci-pipeline] Story common.story.ci-pipeline（流水线编译、顺序、镜像与凭据）：条目缺 detail_url
  - [procedure--ci-pipeline] Story common.story.ci-quality（Actions 回归反馈与契约漂移阻断）：条目缺 detail_url

### `procedure--prototype-workflow`（流程｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/procedure--prototype-workflow/spec.md`；Requirement 15 条，计划覆盖 15 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 规格与未决问题只存在于 master、未决问题只有一份、答复后条目从台账清除、合并方向单向、同步 master 只用 merge、收割时使用 worktree、不审不查的豁免不越过原型、豁免有期限、分支随未决问题的清零而结束、原型按正式内容构建，置于独立分支、原型连接真实后端、员工端原型产出可安装的 APK、原型覆盖全部能力，不构建旁路、goal 的描述优先于本规格、不可读的约束源不作为判断依据 |
| 公共能力 | Feature | `common.feature.prototype-workflow` | 71163474 | **未确证（missing_url）** | 规格与未决问题只存在于 master、未决问题只有一份、答复后条目从台账清除、合并方向单向、同步 master 只用 merge、收割时使用 worktree、不审不查的豁免不越过原型、豁免有期限、分支随未决问题的清零而结束、原型按正式内容构建，置于独立分支、原型连接真实后端、员工端原型产出可安装的 APK、原型覆盖全部能力，不构建旁路、goal 的描述优先于本规格、不可读的约束源不作为判断依据 |
| 公共能力 | Story | `common.story.proto-source-of-truth` | 71163479 | **未确证（missing_url）** | 规格与未决问题只存在于 master、未决问题只有一份、答复后条目从台账清除 |
| 公共能力 | Story | `common.story.proto-branch` | 71163483 | **未确证（missing_url）** | 合并方向单向、同步 master 只用 merge、收割时使用 worktree |
| 公共能力 | Story | `common.story.proto-exemption` | 71163488 | **未确证（missing_url）** | 不审不查的豁免不越过原型、豁免有期限、分支随未决问题的清零而结束 |
| 公共能力 | Story | `common.story.proto-construction` | 71163491 | **未确证（missing_url）** | 原型按正式内容构建，置于独立分支、原型连接真实后端、原型覆盖全部能力，不构建旁路 |
| 公共能力 | Story | `common.story.proto-apk` | 71163494 | **未确证（missing_url）** | 员工端原型产出可安装的 APK |
| 公共能力 | Story | `common.story.proto-goal` | 71163499 | **未确证（missing_url）** | goal 的描述优先于本规格、不可读的约束源不作为判断依据 |

- 阻断项：
  - [procedure--prototype-workflow] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [procedure--prototype-workflow] Feature common.feature.prototype-workflow（原型流程）：条目缺 detail_url
  - [procedure--prototype-workflow] Story common.story.proto-source-of-truth（规格与未决问题只留在 master）：条目缺 detail_url
  - [procedure--prototype-workflow] Story common.story.proto-branch（单向合并与 worktree 收割）：条目缺 detail_url
  - [procedure--prototype-workflow] Story common.story.proto-exemption（原型豁免不越过原型且有期限）：条目缺 detail_url
  - [procedure--prototype-workflow] Story common.story.proto-construction（原型同构、连真实后端且不设旁路）：条目缺 detail_url
  - [procedure--prototype-workflow] Story common.story.proto-apk（员工端原型产出可安装 APK）：条目缺 detail_url
  - [procedure--prototype-workflow] Story common.story.proto-goal（goal 描述优先与不可读约束源）：条目缺 detail_url

### `procedure--spec-naming`（流程｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/procedure--spec-naming/spec.md`；Requirement 8 条，计划覆盖 8 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 新增 capability 以门类前缀命名、门类按落点判定、命名由入库的钩子执行、后端单表与关联表各自成规格、前端以端和页面确定规格边界、划分依据只取已确认内容、混合规格迁移可逐条追溯、存量迁移作为独立变更归档 |
| 公共能力 | Feature | `common.feature.spec-naming` | 71163457 | **未确证（missing_url）** | 新增 capability 以门类前缀命名、门类按落点判定、命名由入库的钩子执行、后端单表与关联表各自成规格、前端以端和页面确定规格边界、划分依据只取已确认内容、混合规格迁移可逐条追溯、存量迁移作为独立变更归档 |
| 公共能力 | Story | `common.story.naming-prefix` | 71163461 | **未确证（missing_url）** | 新增 capability 以门类前缀命名、门类按落点判定、命名由入库的钩子执行 |
| 公共能力 | Story | `common.story.naming-boundaries` | 71163465 | **未确证（missing_url）** | 后端单表与关联表各自成规格、前端以端和页面确定规格边界、划分依据只取已确认内容 |
| 公共能力 | Story | `common.story.spec-migration` | 71163469 | **未确证（missing_url）** | 混合规格迁移可逐条追溯、存量迁移作为独立变更归档 |

- 阻断项：
  - [procedure--spec-naming] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [procedure--spec-naming] Feature common.feature.spec-naming（规格命名、门类与迁移）：条目缺 detail_url
  - [procedure--spec-naming] Story common.story.naming-prefix（capability 前缀命名与门类判定）：条目缺 detail_url
  - [procedure--spec-naming] Story common.story.naming-boundaries（单表按页规格与已确认依据）：条目缺 detail_url
  - [procedure--spec-naming] Story common.story.spec-migration（混合规格迁移与独立归档）：条目缺 detail_url

### `standard--code-style`（标准｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/standard--code-style/spec.md`；Requirement 7 条，计划覆盖 7 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 提交信息禁止署名尾注、提交信息采用条目式格式、规范由入库的钩子执行、脚本以 LF 检出并带执行位、后端业务规格按表拆分、前端业务规格按页面拆分、业务规格迁移遵循分工边界 |
| 公共能力 | Feature | `common.feature.spec-standards` | 71163446 | **未确证（missing_url）** | 提交信息禁止署名尾注、提交信息采用条目式格式、规范由入库的钩子执行、脚本以 LF 检出并带执行位、后端业务规格按表拆分、前端业务规格按页面拆分、业务规格迁移遵循分工边界 |
| 公共能力 | Story | `common.story.commit-format` | 71163447 | **未确证（missing_url）** | 提交信息禁止署名尾注、提交信息采用条目式格式、规范由入库的钩子执行 |
| 公共能力 | Story | `common.story.script-exec` | 71163448 | **未确证（missing_url）** | 脚本以 LF 检出并带执行位 |
| 公共能力 | Story | `common.story.spec-granularity` | 71163449 | **未确证（missing_url）** | 后端业务规格按表拆分、前端业务规格按页面拆分、业务规格迁移遵循分工边界 |

- 阻断项：
  - [standard--code-style] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [standard--code-style] Feature common.feature.spec-standards（提交、规格与仓库规范）：条目缺 detail_url
  - [standard--code-style] Story common.story.commit-format（提交条目式格式与入库钩子）：条目缺 detail_url
  - [standard--code-style] Story common.story.script-exec（脚本 LF 检出与执行位）：条目缺 detail_url
  - [standard--code-style] Story common.story.spec-granularity（业务规格按表按页面拆分）：条目缺 detail_url

### `standard--codearts-traceability`（标准｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/standard--codearts-traceability/spec.md`；Requirement 6 条，计划覆盖 6 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 主规格末尾统一记录 CodeArts 关联、需求关联保留表模块与页面边界、公共能力按实际职责关联、未录入内容明确保留待办状态、链接直接定位真实需求项、需求项反向引用规格并同步维护 |
| 公共能力 | Feature | `common.feature.spec-standards` | 71163446 | **未确证（missing_url）** | 主规格末尾统一记录 CodeArts 关联、需求关联保留表模块与页面边界、公共能力按实际职责关联、未录入内容明确保留待办状态、链接直接定位真实需求项、需求项反向引用规格并同步维护 |
| 公共能力 | Story | `common.story.codearts-linkage` | 71163450 | **未确证（missing_url）** | 主规格末尾统一记录 CodeArts 关联、链接直接定位真实需求项、需求项反向引用规格并同步维护 |
| 公共能力 | Story | `common.story.codearts-ownership` | 71163451 | **未确证（missing_url）** | 需求关联保留表模块与页面边界、公共能力按实际职责关联、未录入内容明确保留待办状态 |

- 阻断项：
  - [standard--codearts-traceability] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [standard--codearts-traceability] Feature common.feature.spec-standards（提交、规格与仓库规范）：条目缺 detail_url
  - [standard--codearts-traceability] Story common.story.codearts-linkage（CodeArts 关联格式与真实链接）：条目缺 detail_url
  - [standard--codearts-traceability] Story common.story.codearts-ownership（需求归属与未录入状态）：条目缺 detail_url

### `standard--pull-request-format`（标准｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/standard--pull-request-format/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | PR 描述本次交付、模板内容不能冒充交付说明、PR 修改触发结构重验、PR 与 commit 格式分别维护 |
| 公共能力 | Feature | `common.feature.spec-standards` | 71163446 | **未确证（missing_url）** | PR 描述本次交付、模板内容不能冒充交付说明、PR 修改触发结构重验、PR 与 commit 格式分别维护 |
| 公共能力 | Story | `common.story.pr-format` | 71163453 | **未确证（missing_url）** | PR 描述本次交付、模板内容不能冒充交付说明、PR 修改触发结构重验、PR 与 commit 格式分别维护 |

- 阻断项：
  - [standard--pull-request-format] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [standard--pull-request-format] Feature common.feature.spec-standards（提交、规格与仓库规范）：条目缺 detail_url
  - [standard--pull-request-format] Story common.story.pr-format（PR 交付条目与结构校验）：条目缺 detail_url

### `standard--repo-layout`（标准｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/standard--repo-layout/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 仓库顶层结构、客户端工程承载两个端、版本控制忽略规则 |
| 公共能力 | Feature | `common.feature.spec-standards` | 71163446 | **未确证（missing_url）** | 仓库顶层结构、客户端工程承载两个端、版本控制忽略规则 |
| 公共能力 | Story | `common.story.repo-layout` | 71163455 | **未确证（missing_url）** | 仓库顶层结构、客户端工程承载两个端、版本控制忽略规则 |

- 阻断项：
  - [standard--repo-layout] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [standard--repo-layout] Feature common.feature.spec-standards（提交、规格与仓库规范）：条目缺 detail_url
  - [standard--repo-layout] Story common.story.repo-layout（仓库顶层结构与忽略规则）：条目缺 detail_url

### `standard--scope-boundaries`（标准｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/standard--scope-boundaries/spec.md`；Requirement 8 条，计划覆盖 8 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 以信息汇总展示为主职责、服务对象为内部人员、AI 分析属于核心链路、只做任务的呈现与操作，不含流程执行、排期只做呈现、不提供地点与地图能力、只服务单个公司，但预留多公司的余地、基于角色的权限管理 |
| 公共能力 | Feature | `common.feature.server-foundation` | 71163320 | **未确证（missing_url）** | 只服务单个公司，但预留多公司的余地 |
| 公共能力 | Story | `common.story.tenant-reserve` | 71163335 | **未确证（missing_url）** | 只服务单个公司，但预留多公司的余地 |
| 公共能力 | Feature | `common.feature.scope-boundaries` | 71163338 | **未确证（missing_url）** | 以信息汇总展示为主职责、服务对象为内部人员、AI 分析属于核心链路、只做任务的呈现与操作，不含流程执行、排期只做呈现、不提供地点与地图能力、基于角色的权限管理 |
| 公共能力 | Story | `common.story.scope-info-first` | 71163341 | **未确证（missing_url）** | 以信息汇总展示为主职责、服务对象为内部人员 |
| 公共能力 | Story | `common.story.scope-ai-core` | 71163344 | **未确证（missing_url）** | AI 分析属于核心链路 |
| 公共能力 | Story | `common.story.scope-task-schedule` | 71163347 | **未确证（missing_url）** | 只做任务的呈现与操作，不含流程执行、排期只做呈现 |
| 公共能力 | Story | `common.story.scope-no-geo` | 71163350 | **未确证（missing_url）** | 不提供地点与地图能力 |
| 公共能力 | Story | `common.story.scope-role-permission` | 71163353 | **未确证（missing_url）** | 基于角色的权限管理 |

- 阻断项：
  - [standard--scope-boundaries] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [standard--scope-boundaries] Feature common.feature.server-foundation（服务端基础与公共数据约束）：条目缺 detail_url
  - [standard--scope-boundaries] Story common.story.tenant-reserve（单公司前提与多公司预留）：条目缺 detail_url
  - [standard--scope-boundaries] Feature common.feature.scope-boundaries（系统范围与能力边界）：条目缺 detail_url
  - [standard--scope-boundaries] Story common.story.scope-info-first（汇总展示为主且只服务内部人员）：条目缺 detail_url
  - [standard--scope-boundaries] Story common.story.scope-ai-core（AI 分析属核心链路且允许失败）：条目缺 detail_url
  - [standard--scope-boundaries] Story common.story.scope-task-schedule（任务审核在范围内、排期只做呈现）：条目缺 detail_url
  - [standard--scope-boundaries] Story common.story.scope-no-geo（不提供地点与地图能力）：条目缺 detail_url
  - [standard--scope-boundaries] Story common.story.scope-role-permission（权限按职位角色判定）：条目缺 detail_url

### `standard--self-contained-build`（标准｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/standard--self-contained-build/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 构建产物不依赖运行时外部网络、渲染引擎本地化、中文字体内嵌、约束由持续集成校验 |
| 公共能力 | Feature | `common.feature.self-contained-build` | 71163423 | **未确证（missing_url）** | 构建产物不依赖运行时外部网络、渲染引擎本地化、中文字体内嵌、约束由持续集成校验 |
| 公共能力 | Story | `common.story.offline-build` | 71163425 | **未确证（missing_url）** | 构建产物不依赖运行时外部网络、渲染引擎本地化、中文字体内嵌、约束由持续集成校验 |

- 阻断项：
  - [standard--self-contained-build] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [standard--self-contained-build] Feature common.feature.self-contained-build（内网自包含构建）：条目缺 detail_url
  - [standard--self-contained-build] Story common.story.offline-build（内网自包含构建与产物本地化）：条目缺 detail_url

### `standard--test-coverage`（标准｜归属 common｜只出计划（URL 未确证））

- 路径：`openspec/specs/standard--test-coverage/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：absent

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | **未确证（missing_url）** | 各端覆盖率分别报告、覆盖率报告必须来自有效执行数据、初始基线不擅自形成阻断阈值、测试语义与覆盖率分别验收 |
| 公共能力 | Feature | `common.feature.ci-pipeline` | 71163427 | **未确证（missing_url）** | 各端覆盖率分别报告、覆盖率报告必须来自有效执行数据、初始基线不擅自形成阻断阈值、测试语义与覆盖率分别验收 |
| 公共能力 | Story | `common.story.coverage` | 71163430 | **未确证（missing_url）** | 各端覆盖率分别报告、覆盖率报告必须来自有效执行数据、初始基线不擅自形成阻断阈值、测试语义与覆盖率分别验收 |

- 阻断项：
  - [standard--test-coverage] Epic common.epic（公共能力模块（非业务表））：条目缺 detail_url
  - [standard--test-coverage] Feature common.feature.ci-pipeline（流水线、回归反馈与覆盖率）：条目缺 detail_url
  - [standard--test-coverage] Story common.story.coverage（覆盖率如实报告且初期不设阈值）：条目缺 detail_url

## 4. 写入规则（助手强制）

1. 只改 SPEC **末尾**的 `## CodeArts 关联`；正文与规格内围栏模板逐字节不变。
2. 任一被引用行缺「已确证 detail_url」→ 拒绝写入，只保留计划。
3. 重复执行 = 覆盖式更新实际 footer，不重复追加。
4. 单元格内管线转义为 `\|`、换行折叠为空格，保证 Markdown 合法。
5. 不为页面分段新建远端项；计划只引用既有工作项。
6. `--owner` 必须与上表归属一致（前端固定为 `audit`）。
