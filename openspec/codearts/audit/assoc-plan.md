# CodeArts 关联区计划（由 audit/assoc_footer.py 生成）

> 只读计划：本文件不写任何 SPEC。写 SPEC 必须等到被引用工作项的 `detail_url` 全部确证。

## 1. 汇总

- 生成时间：`2026-10-10 19:41:49 +0800`
- 项目：爱与正义的火箭队（`63a38a7675b34b5a8dfec42659837fe6`），证据：checkpoint response.project.project_name（全部模块一致）
- 纳入范围：**44 份 SPEC / 243 条 Requirement**；计划引用 **292 行**（Epic/Feature/Story）
- 可写（URL 全部确证且覆盖完整）：**44** 份；被 URL 阻断：**0** 份；覆盖不完整：**0** 份
- 已确证 URL 的行：292 / 292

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

### `backend--admin-web-hosting`（非业务后端｜归属 common｜可写）

- 路径：`openspec/specs/backend--admin-web-hosting/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 管理端 Web 产物的托管、单页应用深链回退、基础路径与服务端挂载路径一致、构建产物不入版本库 |
| 公共能力 | Feature | `common.feature.admin-web-hosting` | 71163414 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163414 | 管理端 Web 产物的托管、单页应用深链回退、基础路径与服务端挂载路径一致、构建产物不入版本库 |
| 公共能力 | Story | `common.story.admin-hosting` | 71163415 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163415 | 管理端 Web 产物的托管、单页应用深链回退、基础路径与服务端挂载路径一致、构建产物不入版本库 |

### `backend--ai-report`（业务表后端｜归属 ai-report｜可写）

- 路径：`openspec/specs/backend--ai-report/spec.md`；Requirement 12 条，计划覆盖 12 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| AI分析报告 | Epic | `ai-report.epic` | 71163458 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163458 | AI 分析报告记录内容与持有者、AI 分析报告以用户加日期为粒度、分析结果的可见范围由权限矩阵决定、由日志与个人信息生成画像与建议、触发时机为日志变动之后、报告生成读取已保存的日志原文、模型输出为一次性 JSON，键为固定集合、分析由外部大模型服务完成、不降级，禁止旁路、报告内容经校验后整体写入、报告读取显式区分缺席与失败、报告更新只采用当前已保存原文 |
| AI分析报告 | Feature | `ai-report.feature.record` | 71163463 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163463 | AI 分析报告记录内容与持有者、AI 分析报告以用户加日期为粒度、报告内容经校验后整体写入 |
| AI分析报告 | Story | `ai-report.story.record-granularity` | 71163467 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163467 | AI 分析报告记录内容与持有者、AI 分析报告以用户加日期为粒度、报告内容经校验后整体写入 |
| AI分析报告 | Feature | `ai-report.feature.generation` | 71163471 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163471 | 由日志与个人信息生成画像与建议、触发时机为日志变动之后、报告生成读取已保存的日志原文 |
| AI分析报告 | Story | `ai-report.story.system-triggered` | 71163476 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163476 | 触发时机为日志变动之后 |
| AI分析报告 | Story | `ai-report.story.saved-source-context` | 71163480 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163480 | 报告生成读取已保存的日志原文 |
| AI分析报告 | Story | `ai-report.story.generate-three-sections` | 71163482 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163482 | 由日志与个人信息生成画像与建议 |
| AI分析报告 | Feature | `ai-report.feature.model-contract` | 71163486 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163486 | 模型输出为一次性 JSON，键为固定集合、分析由外部大模型服务完成、不降级，禁止旁路、报告更新只采用当前已保存原文 |
| AI分析报告 | Story | `ai-report.story.model-json-once` | 71163492 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163492 | 模型输出为一次性 JSON，键为固定集合 |
| AI分析报告 | Story | `ai-report.story.external-no-fallback` | 71163495 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163495 | 分析由外部大模型服务完成、不降级，禁止旁路 |
| AI分析报告 | Story | `ai-report.story.stale-result` | 71163500 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163500 | 报告更新只采用当前已保存原文 |
| AI分析报告 | Feature | `ai-report.feature.read` | 71163503 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163503 | 分析结果的可见范围由权限矩阵决定、报告读取显式区分缺席与失败 |
| AI分析报告 | Story | `ai-report.story.read-permission` | 71163505 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163505 | 分析结果的可见范围由权限矩阵决定、报告读取显式区分缺席与失败 |

### `backend--api-contract`（非业务后端｜归属 common｜可写）

- 路径：`openspec/specs/backend--api-contract/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 契约导出、两端由契约生成 API 客户端、契约链路纳入持续集成 |
| 公共能力 | Feature | `common.feature.api-contract` | 71163410 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163410 | 契约导出、两端由契约生成 API 客户端、契约链路纳入持续集成 |
| 公共能力 | Story | `common.story.contract-export` | 71163411 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163411 | 契约导出 |
| 公共能力 | Story | `common.story.contract-clients` | 71163412 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163412 | 两端由契约生成 API 客户端 |
| 公共能力 | Story | `common.story.contract-ci` | 71163413 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163413 | 契约链路纳入持续集成 |

### `backend--containerized-deployment`（非业务后端｜归属 common｜可写）

- 路径：`openspec/specs/backend--containerized-deployment/spec.md`；Requirement 7 条，计划覆盖 7 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 单一容器承载服务端与管理端产物、镜像不包含构建工具链、运行时配置经环境变量注入、资源受限运行、数据库不对公网暴露、数据持久化、容器健康检查 |
| 公共能力 | Feature | `common.feature.containerized-deployment` | 71163416 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163416 | 单一容器承载服务端与管理端产物、镜像不包含构建工具链、运行时配置经环境变量注入、资源受限运行、数据库不对公网暴露、数据持久化、容器健康检查 |
| 公共能力 | Story | `common.story.container-single` | 71163417 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163417 | 单一容器承载服务端与管理端产物、镜像不包含构建工具链 |
| 公共能力 | Story | `common.story.container-config` | 71163418 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163418 | 运行时配置经环境变量注入、资源受限运行 |
| 公共能力 | Story | `common.story.container-db-health` | 71163419 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163419 | 数据库不对公网暴露、数据持久化、容器健康检查 |

### `backend--data-access`（非业务后端｜归属 common｜可写）

- 路径：`openspec/specs/backend--data-access/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | MySQL 连接、数据实体与通讯形状分处两个目录、一个表一个文件、表结构由版本化迁移脚本演进 |
| 公共能力 | Feature | `common.feature.data-access` | 71163355 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163355 | MySQL 连接、数据实体与通讯形状分处两个目录、一个表一个文件、表结构由版本化迁移脚本演进 |
| 公共能力 | Story | `common.story.db-connection` | 71163356 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163356 | MySQL 连接 |
| 公共能力 | Story | `common.story.schema-requests-split` | 71163357 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163357 | 数据实体与通讯形状分处两个目录 |
| 公共能力 | Story | `common.story.one-table-one-file` | 71163408 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163408 | 一个表一个文件 |
| 公共能力 | Story | `common.story.migrations` | 71163409 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163409 | 表结构由版本化迁移脚本演进 |

### `backend--data-model-common`（非业务后端｜归属 common｜可写）

- 路径：`openspec/specs/backend--data-model-common/spec.md`；Requirement 2 条，计划覆盖 2 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 所有实体只做逻辑删除、数据模型预留多公司的余地 |
| 公共能力 | Feature | `common.feature.server-foundation` | 71163320 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320 | 所有实体只做逻辑删除、数据模型预留多公司的余地 |
| 公共能力 | Story | `common.story.logical-delete` | 71163332 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163332 | 所有实体只做逻辑删除 |
| 公共能力 | Story | `common.story.tenant-reserve` | 71163335 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163335 | 数据模型预留多公司的余地 |

### `backend--department`（业务表后端｜归属 department｜可写）

- 路径：`openspec/specs/backend--department/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 部门 | Epic | `department.epic` | 71163523 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163523 | 部门记录标识名称与负责人、创始人创立部门并任命负责人、部门老总只能修改自己负责的部门 |
| 部门 | Feature | `department.feature.record-and-head` | 71163526 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163526 | 部门记录标识名称与负责人 |
| 部门 | Story | `department.story.record-fields` | 71163529 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163529 | 部门记录标识名称与负责人 |
| 部门 | Feature | `department.feature.create-and-scope` | 71163532 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163532 | 创始人创立部门并任命负责人、部门老总只能修改自己负责的部门 |
| 部门 | Story | `department.story.create-and-appoint` | 71163535 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163535 | 创始人创立部门并任命负责人、部门老总只能修改自己负责的部门 |
| 部门 | Story | `department.story.head-edit-scope` | 71163539 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163539 | 部门老总只能修改自己负责的部门 |

### `backend--goal`（业务表后端｜归属 goal｜可写）

- 路径：`openspec/specs/backend--goal/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 目标 | Epic | `goal.epic` | 71163304 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163304 | 目标记录原文创建者编辑时间和状态、目标编辑保留身份并记录时间、目标读写采用目标资源权限、公司十大动向使用目标记录 |
| 目标 | Feature | `goal.feature.record` | 71163305 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163305 | 目标记录原文创建者编辑时间和状态、目标编辑保留身份并记录时间 |
| 目标 | Story | `goal.story.record-persist` | 71163306 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163306 | 目标记录原文创建者编辑时间和状态 |
| 目标 | Story | `goal.story.create-edit-identity` | 71163307 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163307 | 目标编辑保留身份并记录时间 |
| 目标 | Feature | `goal.feature.permission` | 71163308 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163308 | 目标读写采用目标资源权限 |
| 目标 | Story | `goal.story.goal-permission` | 71163309 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163309 | 目标读写采用目标资源权限 |
| 目标 | Feature | `goal.feature.company-trends` | 71163311 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163311 | 公司十大动向使用目标记录 |
| 目标 | Story | `goal.story.trends-goal-source` | 71163312 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163312 | 公司十大动向使用目标记录 |

### `backend--journal`（业务表后端｜归属 journal｜可写）

- 路径：`openspec/specs/backend--journal/spec.md`；Requirement 7 条，计划覆盖 7 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 日志 | Epic | `journal.epic` | 71163459 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459 | 日志记录标识原文日期和创建人、日志以人加日期为单位持久化、日志当天可改写历史原文只读、日志读写采用日志资源权限、日志原文保存独立于报告生成、日志不产生 AI 拆解的衍生记录、日志按创建人及日期区间查询 |
| 日志 | Feature | `journal.feature.daily-write` | 71163462 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163462 | 日志记录标识原文日期和创建人、日志以人加日期为单位持久化、日志当天可改写历史原文只读、日志原文保存独立于报告生成、日志不产生 AI 拆解的衍生记录 |
| 日志 | Story | `journal.story.record-fields` | 71163466 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163466 | 日志记录标识原文日期和创建人 |
| 日志 | Story | `journal.story.day-edit-record` | 71163470 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163470 | 日志以人加日期为单位持久化、日志当天可改写历史原文只读 |
| 日志 | Story | `journal.story.save-before-report` | 71163475 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163475 | 日志原文保存独立于报告生成 |
| 日志 | Story | `journal.story.no-ai-split` | 71163478 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163478 | 日志不产生 AI 拆解的衍生记录 |
| 日志 | Feature | `journal.feature.access-and-query` | 71163484 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163484 | 日志读写采用日志资源权限、日志按创建人及日期区间查询 |
| 日志 | Story | `journal.story.resource-permission` | 71163487 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163487 | 日志读写采用日志资源权限 |
| 日志 | Story | `journal.story.recent-journal-query` | 71163490 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163490 | 日志按创建人及日期区间查询 |

### `backend--role-permission`（业务表后端｜归属 role-permission｜可写）

- 路径：`openspec/specs/backend--role-permission/spec.md`；Requirement 15 条，计划覆盖 15 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 职位-权限实体关系 | Epic | `role-permission.epic` | 71163315 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163315 | 职位权限关系记录两端名称、权限实体由三段组成、放行准则的语义、操作类别只有查看与增改、资源后缀覆盖七类资源、无下级时「自己或下级」退化为「自己」、权限配置以职位与权限实体的对应关系存储、权限矩阵决定放行结果、同一职位资源操作只对应一个准则、权限判定使用调用模块提供的资源事实、下级依职位层级判定、用户权限不约束系统报告生成、任务审核资格独立核验上级关系、管理端登录时执行职位准入校验、日志条资源停用但保留历史数据 |
| 职位-权限实体关系 | Feature | `role-permission.feature.entity-config` | 71163318 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163318 | 职位权限关系记录两端名称、权限实体由三段组成、放行准则的语义、操作类别只有查看与增改、资源后缀覆盖七类资源、权限配置以职位与权限实体的对应关系存储、同一职位资源操作只对应一个准则、日志条资源停用但保留历史数据 |
| 职位-权限实体关系 | Story | `role-permission.story.entity-triple` | 71163321 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163321 | 职位权限关系记录两端名称、权限实体由三段组成、放行准则的语义、操作类别只有查看与增改、资源后缀覆盖七类资源 |
| 职位-权限实体关系 | Story | `role-permission.story.config-storage` | 71163324 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163324 | 权限配置以职位与权限实体的对应关系存储、同一职位资源操作只对应一个准则 |
| 职位-权限实体关系 | Story | `role-permission.story.jrpc-retired` | 71163327 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163327 | 日志条资源停用但保留历史数据 |
| 职位-权限实体关系 | Feature | `role-permission.feature.matrix-decision` | 71163330 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163330 | 无下级时「自己或下级」退化为「自己」、权限矩阵决定放行结果、权限判定使用调用模块提供的资源事实、下级依职位层级判定 |
| 职位-权限实体关系 | Story | `role-permission.story.authority-matrix` | 71163333 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163333 | 权限矩阵决定放行结果 |
| 职位-权限实体关系 | Story | `role-permission.story.decision-facts` | 71163336 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163336 | 权限判定使用调用模块提供的资源事实 |
| 职位-权限实体关系 | Story | `role-permission.story.subordinate-hierarchy` | 71163340 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163340 | 无下级时「自己或下级」退化为「自己」、下级依职位层级判定 |
| 职位-权限实体关系 | Feature | `role-permission.feature.access-boundary` | 71163343 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163343 | 用户权限不约束系统报告生成、任务审核资格独立核验上级关系、管理端登录时执行职位准入校验 |
| 职位-权限实体关系 | Story | `role-permission.story.audit-qualification` | 71163346 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163346 | 任务审核资格独立核验上级关系 |
| 职位-权限实体关系 | Story | `role-permission.story.system-report-exemption` | 71163348 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163348 | 用户权限不约束系统报告生成 |
| 职位-权限实体关系 | Story | `role-permission.story.admin-login-access` | 71163351 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163351 | 管理端登录时执行职位准入校验 |

### `backend--server-foundation`（非业务后端｜归属 common｜可写）

- 路径：`openspec/specs/backend--server-foundation/spec.md`；Requirement 7 条，计划覆盖 7 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 分层目录结构、服务层分为门面与模块、跨领域调用走实现层、统一响应体、全局异常处理、健康检查端点、分环境配置 |
| 公共能力 | Feature | `common.feature.server-foundation` | 71163320 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320 | 分层目录结构、服务层分为门面与模块、跨领域调用走实现层、统一响应体、全局异常处理、健康检查端点、分环境配置 |
| 公共能力 | Story | `common.story.layering` | 71163323 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163323 | 分层目录结构、服务层分为门面与模块、跨领域调用走实现层 |
| 公共能力 | Story | `common.story.response-errors` | 71163326 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326 | 统一响应体、全局异常处理 |
| 公共能力 | Story | `common.story.health-config` | 71163329 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163329 | 健康检查端点、分环境配置 |

### `backend--task`（业务表后端｜归属 task｜可写）

- 路径：`openspec/specs/backend--task/spec.md`；Requirement 15 条，计划覆盖 15 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452 | 任务以总体为单位持久化、任务的三组取值集合、来源不是任务的存储列、进度不由任务承载、任务的来源是相对当前用户的判定、任务具有优先级、任务状态、创建者终止进行中的任务、完成率分子仅统计已关闭任务、任务具有起止时间、公司成员均可创建任务、上级可向下级无条件派发任务、审核范围按职位起始层配置、上级审核是有状态约束的独立动作、任务进度展示口径待定 |
| 任务 | Feature | `task.feature.record` | 71163454 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163454 | 任务以总体为单位持久化、任务的三组取值集合、来源不是任务的存储列、任务的来源是相对当前用户的判定、任务具有优先级、任务具有起止时间 |
| 任务 | Story | `task.story.persist` | 71163456 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163456 | 任务以总体为单位持久化、任务具有起止时间 |
| 任务 | Story | `task.story.enums` | 71163460 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163460 | 任务的三组取值集合、任务具有优先级 |
| 任务 | Story | `task.story.source-derivation` | 71163464 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163464 | 来源不是任务的存储列、任务的来源是相对当前用户的判定 |
| 任务 | Feature | `task.feature.creation-review` | 71163468 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163468 | 任务状态、公司成员均可创建任务、上级可向下级无条件派发任务、审核范围按职位起始层配置、上级审核是有状态约束的独立动作 |
| 任务 | Story | `task.story.create` | 71163473 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163473 | 公司成员均可创建任务、上级可向下级无条件派发任务 |
| 任务 | Story | `task.story.review-scope` | 71163477 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163477 | 审核范围按职位起始层配置 |
| 任务 | Story | `task.story.review-state` | 71163481 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163481 | 任务状态、上级审核是有状态约束的独立动作 |
| 任务 | Feature | `task.feature.termination` | 71163485 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163485 | 创建者终止进行中的任务、完成率分子仅统计已关闭任务 |
| 任务 | Story | `task.story.terminate` | 71163489 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163489 | 创建者终止进行中的任务 |
| 任务 | Story | `task.story.completion-rate` | 71163493 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163493 | 完成率分子仅统计已关闭任务 |
| 任务 | Feature | `task.feature.progress` | 71163497 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163497 | 进度不由任务承载、任务进度展示口径待定 |
| 任务 | Story | `task.story.progress-pending` | 71163501 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163501 | 进度不由任务承载、任务进度展示口径待定 |

### `backend--task-user`（业务表后端｜归属 task-user｜可写）

- 路径：`openspec/specs/backend--task-user/spec.md`；Requirement 6 条，计划覆盖 6 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务-用户关系 | Epic | `task-user.epic` | 71163525 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525 | 任务用户关系记录两端标识、任务与用户的关联为多对多、任务用户关系键与查询、关联上级与跨部门用户不受组织同级限制、关系写入不能绕过任务审核、本人关联任务查询最多返回十条 |
| 任务-用户关系 | Feature | `task-user.feature.record` | 71163528 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163528 | 任务用户关系记录两端标识、任务与用户的关联为多对多、任务用户关系键与查询 |
| 任务-用户关系 | Story | `task-user.story.record-two-ends` | 71163531 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163531 | 任务用户关系记录两端标识、任务与用户的关联为多对多 |
| 任务-用户关系 | Story | `task-user.story.unique-key-query` | 71163534 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163534 | 任务用户关系键与查询 |
| 任务-用户关系 | Feature | `task-user.feature.write-guard` | 71163538 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163538 | 关联上级与跨部门用户不受组织同级限制、关系写入不能绕过任务审核 |
| 任务-用户关系 | Story | `task-user.story.cross-dept-superior` | 71163542 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163542 | 关联上级与跨部门用户不受组织同级限制 |
| 任务-用户关系 | Story | `task-user.story.write-with-task-review` | 71163545 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163545 | 关系写入不能绕过任务审核 |
| 任务-用户关系 | Feature | `task-user.feature.my-tasks` | 71163547 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163547 | 本人关联任务查询最多返回十条 |
| 任务-用户关系 | Story | `task-user.story.my-tasks-top-ten` | 71163548 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163548 | 本人关联任务查询最多返回十条 |
| 任务-用户关系 | Feature | `task-user.feature.relation-display` | 71163550 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163550 | 任务用户关系记录两端标识、任务与用户的关联为多对多 |
| 任务-用户关系 | Story | `task-user.story.task-face-two-kinds` | 71163551 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163551 | 任务与用户的关联为多对多 |
| 任务-用户关系 | Story | `task-user.story.detail-assignees` | 71163552 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163552 | 任务用户关系记录两端标识 |

### `backend--team`（业务表后端｜归属 team｜可写）

- 路径：`openspec/specs/backend--team/spec.md`；Requirement 5 条，计划覆盖 5 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 团队 | Epic | `team.epic` | 71163524 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163524 | 团队记录标识名称与负责人、团队与部门之间没有硬关联、部门负责人创建团队并任命负责人、组织架构的上下级越权、团队模块提供组织关系推导事实 |
| 团队 | Feature | `team.feature.entity` | 71163527 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163527 | 团队记录标识名称与负责人、团队与部门之间没有硬关联、团队模块提供组织关系推导事实 |
| 团队 | Story | `team.story.record-fields` | 71163530 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163530 | 团队记录标识名称与负责人 |
| 团队 | Story | `team.story.no-department-field` | 71163533 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163533 | 团队与部门之间没有硬关联 |
| 团队 | Story | `team.story.derivation-facts` | 71163536 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163536 | 团队模块提供组织关系推导事实 |
| 团队 | Feature | `team.feature.scoped-creation` | 71163537 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163537 | 部门负责人创建团队并任命负责人、组织架构的上下级越权 |
| 团队 | Story | `team.story.scoped-create-appoint` | 71163540 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163540 | 部门负责人创建团队并任命负责人、组织架构的上下级越权 |

### `backend--transport-security`（非业务后端｜归属 common｜可写）

- 路径：`openspec/specs/backend--transport-security/spec.md`；Requirement 6 条，计划覆盖 6 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 对外服务使用加密传输、明文请求不可用、证书为自签名且包含访问地址、证书不内嵌于镜像、配置默认关闭且经环境变量启用、健康检查兼容两种状态 |
| 公共能力 | Feature | `common.feature.transport-security` | 71163420 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163420 | 对外服务使用加密传输、明文请求不可用、证书为自签名且包含访问地址、证书不内嵌于镜像、配置默认关闭且经环境变量启用、健康检查兼容两种状态 |
| 公共能力 | Story | `common.story.tls-transport` | 71163421 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163421 | 对外服务使用加密传输、明文请求不可用、健康检查兼容两种状态 |
| 公共能力 | Story | `common.story.tls-cert` | 71163422 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163422 | 证书为自签名且包含访问地址、证书不内嵌于镜像、配置默认关闭且经环境变量启用 |

### `backend--user`（业务表后端｜归属 user｜可写）

- 路径：`openspec/specs/backend--user/spec.md`；Requirement 9 条，计划覆盖 9 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 用户 | Epic | `user.epic` | 71163316 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316 | 用户记录职位联系信息与个人信息、职位集合与分层、人员增删仅限管理员、完整的人员生命周期、用户读写采用用户资源权限、电话号码属于用户基础信息、用户可修改自己的密码、退出登录使当前会话失效、首次登录与后续登录使用同一权限来源 |
| 用户 | Feature | `user.feature.identity` | 71163319 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163319 | 用户记录职位联系信息与个人信息、职位集合与分层、人员增删仅限管理员、完整的人员生命周期、用户读写采用用户资源权限、电话号码属于用户基础信息 |
| 用户 | Story | `user.story.roster-write` | 71163322 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163322 | 用户记录职位联系信息与个人信息、人员增删仅限管理员、完整的人员生命周期 |
| 用户 | Story | `user.story.roster-read` | 71163328 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163328 | 用户记录职位联系信息与个人信息、用户读写采用用户资源权限 |
| 用户 | Story | `user.story.phone-text` | 71163331 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163331 | 电话号码属于用户基础信息 |
| 用户 | Story | `user.story.position-facts` | 71163334 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163334 | 职位集合与分层 |
| 用户 | Feature | `user.feature.profile` | 71163337 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163337 | 用户读写采用用户资源权限、用户可修改自己的密码 |
| 用户 | Story | `user.story.profile-view-edit` | 71163339 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163339 | 用户读写采用用户资源权限 |
| 用户 | Story | `user.story.password-self` | 71163345 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163345 | 用户可修改自己的密码 |
| 用户 | Feature | `user.feature.session` | 71163349 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163349 | 退出登录使当前会话失效、首次登录与后续登录使用同一权限来源 |
| 用户 | Story | `user.story.logout-session` | 71163352 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163352 | 退出登录使当前会话失效 |
| 用户 | Story | `user.story.login-authorization` | 71163354 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163354 | 首次登录与后续登录使用同一权限来源 |

### `backend--user-department`（业务表后端｜归属 user-department｜可写）

- 路径：`openspec/specs/backend--user-department/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 用户-部门关系 | Epic | `user-department.epic` | 71163556 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163556 | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询 |
| 用户-部门关系 | Feature | `user-department.feature.membership` | 71163559 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163559 | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询 |
| 用户-部门关系 | Story | `user-department.story.link-create` | 71163560 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163560 | 用户部门关系独立持久化、用户与部门的归属为多对多、用户部门关系键与查询 |
| 用户-部门关系 | Story | `user-department.story.link-integrity` | 71163562 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163562 | 用户部门关系键与查询 |
| 用户-部门关系 | Feature | `user-department.feature.facts` | 71163564 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163564 | 用户部门关系键与查询 |
| 用户-部门关系 | Story | `user-department.story.query-and-tree` | 71163567 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163567 | 用户部门关系键与查询 |

### `backend--user-team`（业务表后端｜归属 user-team｜可写）

- 路径：`openspec/specs/backend--user-team/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 用户-团队关系 | Epic | `user-team.epic` | 71163555 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163555 | 用户团队关系独立持久化、用户与团队的归属为多对多、团队负责人将人员加入本团队、用户团队关系键与查询 |
| 用户-团队关系 | Feature | `user-team.feature.membership` | 71163557 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163557 | 用户团队关系独立持久化、用户与团队的归属为多对多 |
| 用户-团队关系 | Story | `user-team.story.membership-write` | 71163561 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163561 | 用户团队关系独立持久化、用户与团队的归属为多对多 |
| 用户-团队关系 | Feature | `user-team.feature.lead-add` | 71163563 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163563 | 团队负责人将人员加入本团队 |
| 用户-团队关系 | Story | `user-team.story.lead-add-member` | 71163565 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163565 | 团队负责人将人员加入本团队 |
| 用户-团队关系 | Feature | `user-team.feature.key-query` | 71163566 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163566 | 用户团队关系键与查询 |
| 用户-团队关系 | Story | `user-team.story.key-query-tree` | 71163568 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163568 | 用户团队关系键与查询 |

### `frontend--admin-home`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--admin-home/spec.md`；Requirement 1 条，计划覆盖 1 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452 | 管理端有首页并展示统计信息 |
| 任务 | Feature | `task.feature.admin` | 71163504 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163504 | 管理端有首页并展示统计信息 |
| 任务 | Story | `task.story.admin-home-stats` | 71163510 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163510 | 管理端有首页并展示统计信息 |

### `frontend--admin-organization`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--admin-organization/spec.md`；Requirement 1 条，计划覆盖 1 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 用户 | Epic | `user.epic` | 71163316 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316 | 组织架构以树形结构呈现（用户 段） |
| 用户 | Feature | `user.feature.identity` | 71163319 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163319 | 组织架构以树形结构呈现 |
| 用户 | Story | `user.story.roster-read` | 71163328 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163328 | 组织架构以树形结构呈现 |
| 部门 | Epic | `department.epic` | 71163523 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163523 | 组织架构以树形结构呈现（部门 段） |
| 部门 | Feature | `department.feature.org-tree-presentation` | 71163541 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163541 | 组织架构以树形结构呈现 |
| 部门 | Story | `department.story.org-tree-dept-segment` | 71163544 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163544 | 组织架构以树形结构呈现 |
| 用户-部门关系 | Epic | `user-department.epic` | 71163556 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163556 | 组织架构以树形结构呈现（用户-部门关系 段） |
| 用户-部门关系 | Feature | `user-department.feature.facts` | 71163564 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163564 | 组织架构以树形结构呈现 |
| 用户-部门关系 | Story | `user-department.story.query-and-tree` | 71163567 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163567 | 组织架构以树形结构呈现 |
| 团队 | Epic | `team.epic` | 71163524 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163524 | 组织架构以树形结构呈现（团队 段） |
| 团队 | Feature | `team.feature.org-tree` | 71163543 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163543 | 组织架构以树形结构呈现 |
| 团队 | Story | `team.story.org-tree-team-node` | 71163546 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163546 | 组织架构以树形结构呈现 |
| 用户-团队关系 | Epic | `user-team.epic` | 71163555 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163555 | 组织架构以树形结构呈现（用户-团队关系 段） |
| 用户-团队关系 | Feature | `user-team.feature.key-query` | 71163566 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163566 | 组织架构以树形结构呈现 |
| 用户-团队关系 | Story | `user-team.story.key-query-tree` | 71163568 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163568 | 组织架构以树形结构呈现 |

### `frontend--admin-personnel`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--admin-personnel/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 用户 | Epic | `user.epic` | 71163316 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316 | 人员增删仅限管理员、完整的人员生命周期、人员管理以列表形式呈现 |
| 用户 | Feature | `user.feature.identity` | 71163319 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163319 | 人员增删仅限管理员、完整的人员生命周期、人员管理以列表形式呈现 |
| 用户 | Story | `user.story.roster-write` | 71163322 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163322 | 人员增删仅限管理员、完整的人员生命周期 |
| 用户 | Story | `user.story.roster-list` | 71163325 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163325 | 完整的人员生命周期、人员管理以列表形式呈现 |
| 用户 | Story | `user.story.roster-read` | 71163328 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163328 | 人员管理以列表形式呈现 |
| 用户 | Story | `user.story.position-facts` | 71163334 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163334 | 人员管理以列表形式呈现 |

### `frontend--admin-shell`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--admin-shell/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 职位-权限实体关系 | Epic | `role-permission.epic` | 71163315 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163315 | 管理端登录须具备职位准入资格（职位-权限实体关系 段） |
| 职位-权限实体关系 | Feature | `role-permission.feature.access-boundary` | 71163343 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163343 | 管理端登录须具备职位准入资格 |
| 职位-权限实体关系 | Story | `role-permission.story.admin-login-access` | 71163351 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163351 | 管理端登录须具备职位准入资格 |
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 管理端采用左侧导航加右侧工作区、导航按业务闭环组织（公共能力 段） |
| 公共能力 | Feature | `common.feature.ui-navigation` | 71163437 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163437 | 管理端采用左侧导航加右侧工作区、导航按业务闭环组织 |
| 公共能力 | Story | `common.story.admin-shell` | 71163440 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163440 | 管理端采用左侧导航加右侧工作区、导航按业务闭环组织 |

### `frontend--admin-system`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--admin-system/spec.md`；Requirement 2 条，计划覆盖 2 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 展示既有运行时信息、返回管理端首页 |
| 公共能力 | Feature | `common.feature.ui-navigation` | 71163437 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163437 | 展示既有运行时信息、返回管理端首页 |
| 公共能力 | Story | `common.story.admin-system` | 71163442 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163442 | 展示既有运行时信息、返回管理端首页 |

### `frontend--admin-task`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--admin-task/spec.md`；Requirement 2 条，计划覆盖 2 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452 | 管理端提供任务的完整增删改查、管理端设置公司十大任务 |
| 任务 | Feature | `task.feature.admin` | 71163504 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163504 | 管理端提供任务的完整增删改查、管理端设置公司十大任务 |
| 任务 | Story | `task.story.admin-crud` | 71163506 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163506 | 管理端提供任务的完整增删改查 |
| 任务 | Story | `task.story.top-ten-config` | 71163508 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163508 | 管理端设置公司十大任务 |

### `frontend--client-entrypoints`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--client-entrypoints/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 双入口结构、两套产物独立构建、共享代码的边界、共用界面元素的单一实现 |
| 公共能力 | Feature | `common.feature.ui-entrypoints` | 71163431 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163431 | 双入口结构、两套产物独立构建、共享代码的边界、共用界面元素的单一实现 |
| 公共能力 | Story | `common.story.entrypoints` | 71163433 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163433 | 双入口结构、两套产物独立构建、共享代码的边界、共用界面元素的单一实现 |

### `frontend--design-language`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--design-language/spec.md`；Requirement 5 条，计划覆盖 5 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 放不下的单行文本可横向拖动查看、堆叠超出的内容可纵向拖动查看、两个拖动方向各有所指、拖动手势在各处一致、提示不得依赖颜色单独表意 |
| 公共能力 | Feature | `common.feature.ui-entrypoints` | 71163431 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163431 | 放不下的单行文本可横向拖动查看、堆叠超出的内容可纵向拖动查看、两个拖动方向各有所指、拖动手势在各处一致、提示不得依赖颜色单独表意 |
| 公共能力 | Story | `common.story.drag-single-line` | 71163434 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163434 | 放不下的单行文本可横向拖动查看、两个拖动方向各有所指 |
| 公共能力 | Story | `common.story.drag-stacked` | 71163435 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163435 | 堆叠超出的内容可纵向拖动查看 |
| 公共能力 | Story | `common.story.drag-consistency` | 71163436 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163436 | 拖动手势在各处一致、提示不得依赖颜色单独表意 |

### `frontend--field-ai`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--field-ai/spec.md`；Requirement 5 条，计划覆盖 5 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| AI分析报告 | Epic | `ai-report.epic` | 71163458 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163458 | 呈现客观数据、分析结果分为三个独立板块、默认摘要并独立展开全文、全文采用统一且可完整阅读的层级、预览与排版不编造分析内容 |
| AI分析报告 | Feature | `ai-report.feature.generation` | 71163471 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163471 | 分析结果分为三个独立板块 |
| AI分析报告 | Story | `ai-report.story.generate-three-sections` | 71163482 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163482 | 分析结果分为三个独立板块 |
| AI分析报告 | Feature | `ai-report.feature.page` | 71163507 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163507 | 呈现客观数据、默认摘要并独立展开全文、全文采用统一且可完整阅读的层级、预览与排版不编造分析内容 |
| AI分析报告 | Story | `ai-report.story.page-objective-data` | 71163509 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163509 | 呈现客观数据 |
| AI分析报告 | Story | `ai-report.story.page-reader` | 71163511 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163511 | 默认摘要并独立展开全文、全文采用统一且可完整阅读的层级 |
| AI分析报告 | Story | `ai-report.story.page-no-fabrication` | 71163513 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163513 | 预览与排版不编造分析内容 |

### `frontend--field-calendar`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--field-calendar/spec.md`；Requirement 7 条，计划覆盖 7 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452 | 默认进入月视图、视图呈现的内容为任务、参考实现不构成要求、月周日三级视图与逐级返回、月格最多三条并显示剩余数量、年月选择面板确认后生效、周视图按周一开始 |
| 任务 | Feature | `task.feature.calendar` | 71163516 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163516 | 默认进入月视图、视图呈现的内容为任务、参考实现不构成要求、月周日三级视图与逐级返回、月格最多三条并显示剩余数量、年月选择面板确认后生效、周视图按周一开始 |
| 任务 | Story | `task.story.calendar-levels` | 71163517 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163517 | 默认进入月视图、视图呈现的内容为任务、参考实现不构成要求、月周日三级视图与逐级返回、周视图按周一开始 |
| 任务 | Story | `task.story.calendar-month-cell` | 71163518 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163518 | 月格最多三条并显示剩余数量 |
| 任务 | Story | `task.story.calendar-month-picker` | 71163519 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163519 | 年月选择面板确认后生效 |

### `frontend--field-home`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--field-home/spec.md`；Requirement 6 条，计划覆盖 6 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452 | 主页四格固定标题与位置、公司十大任务读取管理端设置、主页只读，任务可就地展开（任务 段） |
| 任务 | Feature | `task.feature.admin` | 71163504 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163504 | 主页四格固定标题与位置、公司十大任务读取管理端设置 |
| 任务 | Story | `task.story.top-ten-config` | 71163508 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163508 | 主页四格固定标题与位置、公司十大任务读取管理端设置 |
| 任务 | Feature | `task.feature.home` | 71163520 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163520 | 主页只读，任务可就地展开 |
| 任务 | Story | `task.story.home-readonly-expand` | 71163521 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163521 | 主页只读，任务可就地展开 |
| 日志 | Epic | `journal.epic` | 71163459 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459 | 本人日志展示近十个自然日、主页摘要允许详情阅读（日志 段） |
| 日志 | Feature | `journal.feature.access-and-query` | 71163484 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163484 | 本人日志展示近十个自然日 |
| 日志 | Story | `journal.story.recent-journal-query` | 71163490 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163490 | 本人日志展示近十个自然日 |
| 日志 | Feature | `journal.feature.page-reading` | 71163496 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163496 | 主页摘要允许详情阅读 |
| 日志 | Story | `journal.story.history-read` | 71163498 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163498 | 主页摘要允许详情阅读 |
| 目标 | Epic | `goal.epic` | 71163304 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163304 | 主页四格固定标题与位置、主页摘要允许详情阅读（目标 段） |
| 目标 | Feature | `goal.feature.home-slot` | 71163313 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163313 | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 目标 | Story | `goal.story.home-goal-blank` | 71163314 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163314 | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 任务-用户关系 | Epic | `task-user.epic` | 71163525 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525 | 主页四格固定标题与位置、个人关联任务展示前十条、主页摘要允许详情阅读（任务-用户关系 段） |
| 任务-用户关系 | Feature | `task-user.feature.my-tasks` | 71163547 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163547 | 主页四格固定标题与位置、个人关联任务展示前十条、主页摘要允许详情阅读 |
| 任务-用户关系 | Story | `task-user.story.my-tasks-top-ten` | 71163548 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163548 | 个人关联任务展示前十条 |
| 任务-用户关系 | Story | `task-user.story.home-tile-framing` | 71163549 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163549 | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 主页四格固定标题与位置、主页摘要允许详情阅读（公共能力 段） |
| 公共能力 | Feature | `common.feature.home-frame` | 71163443 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163443 | 主页四格固定标题与位置、主页摘要允许详情阅读 |
| 公共能力 | Story | `common.story.home-grid` | 71163444 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163444 | 主页四格固定标题与位置 |
| 公共能力 | Story | `common.story.home-summary` | 71163445 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163445 | 主页摘要允许详情阅读 |

### `frontend--field-journal`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--field-journal/spec.md`；Requirement 6 条，计划覆盖 6 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 日志 | Epic | `journal.epic` | 71163459 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459 | 「日志」指个人日志而非运行日志、每人每天一条、日志记录当天工作与未来计划、日志的新增与历史查询、当天编辑与历史阅读分区、可以关联任务 |
| 日志 | Feature | `journal.feature.daily-write` | 71163462 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163462 | 「日志」指个人日志而非运行日志、每人每天一条、日志记录当天工作与未来计划、当天编辑与历史阅读分区 |
| 日志 | Story | `journal.story.day-edit-record` | 71163470 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163470 | 「日志」指个人日志而非运行日志、每人每天一条、日志记录当天工作与未来计划、当天编辑与历史阅读分区 |
| 日志 | Feature | `journal.feature.page-reading` | 71163496 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163496 | 日志的新增与历史查询、当天编辑与历史阅读分区、可以关联任务 |
| 日志 | Story | `journal.story.history-read` | 71163498 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163498 | 日志的新增与历史查询、当天编辑与历史阅读分区 |
| 日志 | Story | `journal.story.page-task-reference` | 71163502 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163502 | 可以关联任务 |

### `frontend--field-navigation`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--field-navigation/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 员工端底部导航、无导航不可达的顶层页面、日志页与任务页互为两面，可翻转切换 |
| 公共能力 | Feature | `common.feature.ui-navigation` | 71163437 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163437 | 员工端底部导航、无导航不可达的顶层页面、日志页与任务页互为两面，可翻转切换 |
| 公共能力 | Story | `common.story.field-nav-bottom` | 71163438 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163438 | 员工端底部导航、无导航不可达的顶层页面 |
| 公共能力 | Story | `common.story.field-nav-flip` | 71163439 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163439 | 日志页与任务页互为两面，可翻转切换 |

### `frontend--field-profile`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--field-profile/spec.md`；Requirement 7 条，计划覆盖 7 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 用户 | Epic | `user.epic` | 71163316 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316 | 陈列个人信息、修改个人信息、页面底部提供红色退出登录按钮、退出前确认、退出后不能恢复原登录状态、展示活跃度与工作量、统计随数据变化 |
| 用户 | Feature | `user.feature.profile` | 71163337 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163337 | 陈列个人信息、修改个人信息、展示活跃度与工作量、统计随数据变化 |
| 用户 | Story | `user.story.profile-view-edit` | 71163339 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163339 | 陈列个人信息、修改个人信息 |
| 用户 | Story | `user.story.activity-workload-pending` | 71163342 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163342 | 展示活跃度与工作量、统计随数据变化 |
| 用户 | Feature | `user.feature.session` | 71163349 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163349 | 页面底部提供红色退出登录按钮、退出前确认、退出后不能恢复原登录状态 |
| 用户 | Story | `user.story.logout-session` | 71163352 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163352 | 页面底部提供红色退出登录按钮、退出前确认、退出后不能恢复原登录状态 |

### `frontend--field-task`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--field-task/spec.md`；Requirement 2 条，计划覆盖 2 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452 | 任务页展示任务列表与详情（任务 段） |
| 任务 | Feature | `task.feature.field-list` | 71163512 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163512 | 任务页展示任务列表与详情 |
| 任务 | Story | `task.story.field-list` | 71163514 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163514 | 任务页展示任务列表与详情 |
| 任务-用户关系 | Epic | `task-user.epic` | 71163525 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525 | 任务面保留两类关联任务（任务-用户关系 段） |
| 任务-用户关系 | Feature | `task-user.feature.relation-display` | 71163550 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163550 | 任务面保留两类关联任务 |
| 任务-用户关系 | Story | `task-user.story.task-face-two-kinds` | 71163551 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163551 | 任务面保留两类关联任务 |

### `frontend--field-task-detail`（前端页面｜归属 audit｜可写）

- 路径：`openspec/specs/frontend--field-task-detail/spec.md`；Requirement 2 条，计划覆盖 2 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 任务 | Epic | `task.epic` | 71163452 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452 | 任务的可见属性、详情如实呈现状态与待定进度（任务 段） |
| 任务 | Feature | `task.feature.field-list` | 71163512 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163512 | 任务的可见属性、详情如实呈现状态与待定进度 |
| 任务 | Story | `task.story.detail` | 71163515 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163515 | 任务的可见属性、详情如实呈现状态与待定进度 |
| 任务-用户关系 | Epic | `task-user.epic` | 71163525 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525 | 任务的可见属性（任务-用户关系 段） |
| 任务-用户关系 | Feature | `task-user.feature.relation-display` | 71163550 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163550 | 任务的可见属性 |
| 任务-用户关系 | Story | `task-user.story.detail-assignees` | 71163552 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163552 | 任务的可见属性 |

### `procedure--ci-pipeline`（流程｜归属 common｜可写）

- 路径：`openspec/specs/procedure--ci-pipeline/spec.md`；Requirement 9 条，计划覆盖 9 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 构建在流水线环境完成、构建顺序、镜像在部署目标构建、凭据不落版本库、流水线失败即阻断、Actions 提供合入前回归反馈、平台复用检查且部署责任明确、契约链路检查阻断漂移、检查报告与必需检查分离 |
| 公共能力 | Feature | `common.feature.ci-pipeline` | 71163427 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163427 | 构建在流水线环境完成、构建顺序、镜像在部署目标构建、凭据不落版本库、流水线失败即阻断、Actions 提供合入前回归反馈、平台复用检查且部署责任明确、契约链路检查阻断漂移、检查报告与必需检查分离 |
| 公共能力 | Story | `common.story.ci-pipeline` | 71163428 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163428 | 构建在流水线环境完成、构建顺序、镜像在部署目标构建、凭据不落版本库、流水线失败即阻断、平台复用检查且部署责任明确 |
| 公共能力 | Story | `common.story.ci-quality` | 71163429 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163429 | Actions 提供合入前回归反馈、契约链路检查阻断漂移、检查报告与必需检查分离 |

### `procedure--prototype-workflow`（流程｜归属 common｜可写）

- 路径：`openspec/specs/procedure--prototype-workflow/spec.md`；Requirement 15 条，计划覆盖 15 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 规格与未决问题只存在于 master、未决问题只有一份、答复后条目从台账清除、合并方向单向、同步 master 只用 merge、收割时使用 worktree、不审不查的豁免不越过原型、豁免有期限、分支随未决问题的清零而结束、原型按正式内容构建，置于独立分支、原型连接真实后端、员工端原型产出可安装的 APK、原型覆盖全部能力，不构建旁路、goal 的描述优先于本规格、不可读的约束源不作为判断依据 |
| 公共能力 | Feature | `common.feature.prototype-workflow` | 71163474 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163474 | 规格与未决问题只存在于 master、未决问题只有一份、答复后条目从台账清除、合并方向单向、同步 master 只用 merge、收割时使用 worktree、不审不查的豁免不越过原型、豁免有期限、分支随未决问题的清零而结束、原型按正式内容构建，置于独立分支、原型连接真实后端、员工端原型产出可安装的 APK、原型覆盖全部能力，不构建旁路、goal 的描述优先于本规格、不可读的约束源不作为判断依据 |
| 公共能力 | Story | `common.story.proto-source-of-truth` | 71163479 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163479 | 规格与未决问题只存在于 master、未决问题只有一份、答复后条目从台账清除 |
| 公共能力 | Story | `common.story.proto-branch` | 71163483 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163483 | 合并方向单向、同步 master 只用 merge、收割时使用 worktree |
| 公共能力 | Story | `common.story.proto-exemption` | 71163488 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163488 | 不审不查的豁免不越过原型、豁免有期限、分支随未决问题的清零而结束 |
| 公共能力 | Story | `common.story.proto-construction` | 71163491 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163491 | 原型按正式内容构建，置于独立分支、原型连接真实后端、原型覆盖全部能力，不构建旁路 |
| 公共能力 | Story | `common.story.proto-apk` | 71163494 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163494 | 员工端原型产出可安装的 APK |
| 公共能力 | Story | `common.story.proto-goal` | 71163499 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163499 | goal 的描述优先于本规格、不可读的约束源不作为判断依据 |

### `procedure--spec-naming`（流程｜归属 common｜可写）

- 路径：`openspec/specs/procedure--spec-naming/spec.md`；Requirement 8 条，计划覆盖 8 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 新增 capability 以门类前缀命名、门类按落点判定、命名由入库的钩子执行、后端单表与关联表各自成规格、前端以端和页面确定规格边界、划分依据只取已确认内容、混合规格迁移可逐条追溯、存量迁移作为独立变更归档 |
| 公共能力 | Feature | `common.feature.spec-naming` | 71163457 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163457 | 新增 capability 以门类前缀命名、门类按落点判定、命名由入库的钩子执行、后端单表与关联表各自成规格、前端以端和页面确定规格边界、划分依据只取已确认内容、混合规格迁移可逐条追溯、存量迁移作为独立变更归档 |
| 公共能力 | Story | `common.story.naming-prefix` | 71163461 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163461 | 新增 capability 以门类前缀命名、门类按落点判定、命名由入库的钩子执行 |
| 公共能力 | Story | `common.story.naming-boundaries` | 71163465 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163465 | 后端单表与关联表各自成规格、前端以端和页面确定规格边界、划分依据只取已确认内容 |
| 公共能力 | Story | `common.story.spec-migration` | 71163469 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163469 | 混合规格迁移可逐条追溯、存量迁移作为独立变更归档 |

### `standard--code-style`（标准｜归属 common｜可写）

- 路径：`openspec/specs/standard--code-style/spec.md`；Requirement 7 条，计划覆盖 7 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 提交信息禁止署名尾注、提交信息采用条目式格式、规范由入库的钩子执行、脚本以 LF 检出并带执行位、后端业务规格按表拆分、前端业务规格按页面拆分、业务规格迁移遵循分工边界 |
| 公共能力 | Feature | `common.feature.spec-standards` | 71163446 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163446 | 提交信息禁止署名尾注、提交信息采用条目式格式、规范由入库的钩子执行、脚本以 LF 检出并带执行位、后端业务规格按表拆分、前端业务规格按页面拆分、业务规格迁移遵循分工边界 |
| 公共能力 | Story | `common.story.commit-format` | 71163447 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163447 | 提交信息禁止署名尾注、提交信息采用条目式格式、规范由入库的钩子执行 |
| 公共能力 | Story | `common.story.script-exec` | 71163448 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163448 | 脚本以 LF 检出并带执行位 |
| 公共能力 | Story | `common.story.spec-granularity` | 71163449 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163449 | 后端业务规格按表拆分、前端业务规格按页面拆分、业务规格迁移遵循分工边界 |

### `standard--codearts-traceability`（标准｜归属 common｜可写）

- 路径：`openspec/specs/standard--codearts-traceability/spec.md`；Requirement 6 条，计划覆盖 6 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 主规格末尾统一记录 CodeArts 关联、需求关联保留表模块与页面边界、公共能力按实际职责关联、未录入内容明确保留待办状态、链接直接定位真实需求项、需求项反向引用规格并同步维护 |
| 公共能力 | Feature | `common.feature.spec-standards` | 71163446 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163446 | 主规格末尾统一记录 CodeArts 关联、需求关联保留表模块与页面边界、公共能力按实际职责关联、未录入内容明确保留待办状态、链接直接定位真实需求项、需求项反向引用规格并同步维护 |
| 公共能力 | Story | `common.story.codearts-linkage` | 71163450 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163450 | 主规格末尾统一记录 CodeArts 关联、链接直接定位真实需求项、需求项反向引用规格并同步维护 |
| 公共能力 | Story | `common.story.codearts-ownership` | 71163451 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163451 | 需求关联保留表模块与页面边界、公共能力按实际职责关联、未录入内容明确保留待办状态 |

### `standard--pull-request-format`（标准｜归属 common｜可写）

- 路径：`openspec/specs/standard--pull-request-format/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | PR 描述本次交付、模板内容不能冒充交付说明、PR 修改触发结构重验、PR 与 commit 格式分别维护 |
| 公共能力 | Feature | `common.feature.spec-standards` | 71163446 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163446 | PR 描述本次交付、模板内容不能冒充交付说明、PR 修改触发结构重验、PR 与 commit 格式分别维护 |
| 公共能力 | Story | `common.story.pr-format` | 71163453 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163453 | PR 描述本次交付、模板内容不能冒充交付说明、PR 修改触发结构重验、PR 与 commit 格式分别维护 |

### `standard--repo-layout`（标准｜归属 common｜可写）

- 路径：`openspec/specs/standard--repo-layout/spec.md`；Requirement 3 条，计划覆盖 3 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 仓库顶层结构、客户端工程承载两个端、版本控制忽略规则 |
| 公共能力 | Feature | `common.feature.spec-standards` | 71163446 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163446 | 仓库顶层结构、客户端工程承载两个端、版本控制忽略规则 |
| 公共能力 | Story | `common.story.repo-layout` | 71163455 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163455 | 仓库顶层结构、客户端工程承载两个端、版本控制忽略规则 |

### `standard--scope-boundaries`（标准｜归属 common｜可写）

- 路径：`openspec/specs/standard--scope-boundaries/spec.md`；Requirement 8 条，计划覆盖 8 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 以信息汇总展示为主职责、服务对象为内部人员、AI 分析属于核心链路、只做任务的呈现与操作，不含流程执行、排期只做呈现、不提供地点与地图能力、只服务单个公司，但预留多公司的余地、基于角色的权限管理 |
| 公共能力 | Feature | `common.feature.server-foundation` | 71163320 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320 | 只服务单个公司，但预留多公司的余地 |
| 公共能力 | Story | `common.story.tenant-reserve` | 71163335 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163335 | 只服务单个公司，但预留多公司的余地 |
| 公共能力 | Feature | `common.feature.scope-boundaries` | 71163338 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163338 | 以信息汇总展示为主职责、服务对象为内部人员、AI 分析属于核心链路、只做任务的呈现与操作，不含流程执行、排期只做呈现、不提供地点与地图能力、基于角色的权限管理 |
| 公共能力 | Story | `common.story.scope-info-first` | 71163341 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163341 | 以信息汇总展示为主职责、服务对象为内部人员 |
| 公共能力 | Story | `common.story.scope-ai-core` | 71163344 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163344 | AI 分析属于核心链路 |
| 公共能力 | Story | `common.story.scope-task-schedule` | 71163347 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163347 | 只做任务的呈现与操作，不含流程执行、排期只做呈现 |
| 公共能力 | Story | `common.story.scope-no-geo` | 71163350 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163350 | 不提供地点与地图能力 |
| 公共能力 | Story | `common.story.scope-role-permission` | 71163353 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163353 | 基于角色的权限管理 |

### `standard--self-contained-build`（标准｜归属 common｜可写）

- 路径：`openspec/specs/standard--self-contained-build/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 构建产物不依赖运行时外部网络、渲染引擎本地化、中文字体内嵌、约束由持续集成校验 |
| 公共能力 | Feature | `common.feature.self-contained-build` | 71163423 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163423 | 构建产物不依赖运行时外部网络、渲染引擎本地化、中文字体内嵌、约束由持续集成校验 |
| 公共能力 | Story | `common.story.offline-build` | 71163425 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163425 | 构建产物不依赖运行时外部网络、渲染引擎本地化、中文字体内嵌、约束由持续集成校验 |

### `standard--test-coverage`（标准｜归属 common｜可写）

- 路径：`openspec/specs/standard--test-coverage/spec.md`；Requirement 4 条，计划覆盖 4 条；现有关联区：present

| 模块 | 层级 | 来源标识 | 工作项 ID | URL | 覆盖范围（计划文本） |
|---|---|---|---|---|---|
| 公共能力 | Epic | `common.epic` | 71163317 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317 | 各端覆盖率分别报告、覆盖率报告必须来自有效执行数据、初始基线不擅自形成阻断阈值、测试语义与覆盖率分别验收 |
| 公共能力 | Feature | `common.feature.ci-pipeline` | 71163427 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163427 | 各端覆盖率分别报告、覆盖率报告必须来自有效执行数据、初始基线不擅自形成阻断阈值、测试语义与覆盖率分别验收 |
| 公共能力 | Story | `common.story.coverage` | 71163430 | https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163430 | 各端覆盖率分别报告、覆盖率报告必须来自有效执行数据、初始基线不擅自形成阻断阈值、测试语义与覆盖率分别验收 |

## 4. 写入规则（助手强制）

1. 只改 SPEC **末尾**的 `## CodeArts 关联`；正文与规格内围栏模板逐字节不变。
2. 任一被引用行缺「已确证 detail_url」→ 拒绝写入，只保留计划。
3. 重复执行 = 覆盖式更新实际 footer，不重复追加。
4. 单元格内管线转义为 `\|`、换行折叠为空格，保证 Markdown 合法。
5. 不为页面分段新建远端项；计划只引用既有工作项。
6. `--owner` 必须与上表归属一致（前端固定为 `audit`）。
