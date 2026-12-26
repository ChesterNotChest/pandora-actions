# CodeArts 初始化清单

项目：[爱与正义的火箭队（工作项列表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/list)，项目 ID `63a38a7675b34b5a8dfec42659837fe6`。

## 增量同步归档

增量同步已按部分完成[归档](../changes/archive/2026-12-26-sync-codearts-current-specs/archive-review.md)，已验证条目见[同步记录](../changes/archive/2026-12-26-sync-codearts-current-specs/sync-log.md)。下文的 12 模块、217 工作项和覆盖数字为历史批次快照。当前清单见 `manifest.json`，远端状态以实际回读为准。

## 历史本地规格来源

2026-10-16 按业务职责归并后为 48 份主规格、318 条 Requirement；本地清单来源已同步，12 模块与 217 个工作项的 ID、名称、层级和父级不变。认证与密码统一归用户模块，7 份公共技术规范改用 `standard--backend-`。本次未写远端、未重新实时回读；以下为既有同步批次的历史记录。

## 既有远端同步快照

12 个分类模块、12 个 Epic、**217 个工作项**已真实录入，并逐项实时回读：标题、类型、父级、分类模块、完整描述与来源标识全部与本地意图一致，非目标字段零漂移。项目级实时列表（`ListIssuesV4`）返回的 ID 集合与清单**完全一致**（217/217，无缺失、无多余、无重复）。

相对初始化批次，本轮**只增不删、不改业务归属之外的字段**：

- **新建 12 项**：3 个 Feature + 9 个 Story，用于承载初始化后新增的主规格（`frontend--field-personal-top-tasks`、认证安全〔现已归并 `backend--user`〕、`standard--api-read-pattern`、`standard--client-certificate-trust`、`frontend--admin-goal`、`frontend--admin-goal-archive` 等）与新的横切能力；
- **改写 205 项既有工作项**：按最终 SPEC 契约重写描述（逐条 Requirement 的真实名称、完整验收与表格语义），并按已定决策改名 8 项、迁移 1 项（任务统计从「任务」迁到「公共能力」，父级改为新建的 `common.feature.admin-home-metrics`）、补 18 处来源关联；
- 未新建或删除 Epic，未创建 Task/Bug，未改动任何工作项的负责人、状态、平台优先级、起止时间、工时、故事点或迭代。

**同步已完成**：217 个工作项的详情链接与全部 **49 份主规格**关联区均已补齐，共 **376 行**关联（Epic 73 / Feature 111 / Story 192）；反链固定到 `43ab430caab7581a6404d875cc646d751836ee6d`，全部链接由已回读的真实 ID 生成，并精确核对项目、主机与编号。

机器可读的永久映射见 [`manifest.json`](manifest.json)：12 模块 / 217 工作项（12 Epic + 59 Feature + 146 Story）/ 49 份 SPEC / 319 条 Requirement，含每个 source key 的真实 ID、tracker、父级与来源 Requirement；一条 Requirement 至少由一个 Story 的 `sources` 覆盖（319/319，无缺口）。

## 存储边界（为什么仓库里看不到 draft/remote）

仓库**只提交**轻量清单与精简说明；以下完整证据镜像在仓库根 `.cache/codearts/`（同构目录，已 gitignore，可用 `CODEARTS_CACHE_DIR` 覆盖位置）：

| 内容 | 镜像路径（仓库根相对） |
|---|---|
| 模块草稿（描述、来源、依赖、待确认项） | `.cache/codearts/modules/<module>/draft.json` |
| 真实 checkpoint（模块/工作项 ID、响应、意图、详情链接） | `.cache/codearts/modules/<module>/remote.json` |
| 本轮实时回读（217 项，含项目 ID 集合比对与 checkpoint SHA256） | `.cache/codearts/live-verification.json` |
| 缓存清单（逐文件 SHA256，含上一轮哈希与冻结历史） | `.cache/codearts/CACHE-MANIFEST.json` |
| 严格验收报告、关联区计划 | `.cache/codearts/audit/coverage.md`、`audit/assoc-plan.{json,md}` |
| 43ab430c 冻结基线 / 同步前冻结包（含同步前的规划基线） | `.cache/codearts/baseline-history/after-43ab430c.json`、`baseline-history/pre-43ab430c/`（`manifest.json` + 12 个 `remote.json` + `planning/remote-plans.json`） |
| 初始化批次记录（不改原文，仅附批次说明） | `modules/<module>/review.md`、`audit/audit-notes.md`、`cli-evidence.md`、`review.md` |
| 规划真实记录与验收 | `.cache/codearts/planning/api/remote-plans.json`、`planning/live-acceptance.json` |
| 排期草的**完整原件** | `.cache/codearts/planning/schedule/schedule-draft.json`（仓库保留轻量版） |

缓存是**离线记录**，不是实时核验：`verify.py --require-remote --strict` 与本目录工具默认从这里读回 checkpoint；缓存缺失时只报告「未实时核验」（实测退出码非 0），不声称完成。业务合同的唯一来源仍是 `openspec/specs/` 下的主 SPEC。

## 模块与真实 ID

初始化批次的一次性责任登记与过程长叙述已移出跟踪（原件在缓存 `tool-retirement/`）；本轮为同步收尾，未新增模块或 Epic。每个模块有且仅有一个 Epic；Feature 与 Story 按能力与可验收行为划分。

| 模块 | 真实名称 | 分类 module_id | Epic ID | Feature | Story |
|---|---|---:|---:|---:|---:|
| user | 用户 | 6020448 | [71163316](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316) | 3 | 11 |
| task | 任务 | 6020455 | [71163452](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 8 | 17 |
| journal | 日志 | 6020457 | [71163459](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459) | 3 | 8 |
| goal | 目标 | 6020446 | [71163304](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163304) | 5 | 7 |
| task-user | 任务-用户关系 | 6020460 | [71163525](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163525) | 4 | 9 |
| department | 部门 | 6020458 | [71163523](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163523) | 3 | 4 |
| user-department | 用户-部门关系 | 6020462 | [71163556](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163556) | 2 | 3 |
| team | 团队 | 6020459 | [71163524](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163524) | 3 | 5 |
| user-team | 用户-团队关系 | 6020461 | [71163555](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163555) | 3 | 3 |
| role-permission | 职位-权限实体关系 | 6020447 | [71163315](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163315) | 3 | 9 |
| ai-report | AI分析报告 | 6020456 | [71163458](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163458) | 5 | 11 |
| common | 公共能力 | 6020449 | [71163317](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 17 | 59 |
| 合计 | 12 个模块 | — | 12 个 Epic | 59 | 146 |

本轮新建的真实 ID：Feature `71163944`（公共能力-管理端首页指标）、`71163945`（公共能力-认证与安全加固）、`71163946`（目标-管理端目标页）；Story `71163947`、`71163950`、`71163951`、`71163952`、`71163953`、`71163954`、`71163955`、`71163956`、`71163957`。

## 范围与未决事项

49 份主规格的 320 条 Requirement 全部由 Story 的 `sources` 覆盖（业务表后端 11 份各自 100% 覆盖且归属唯一；前端 18 份按页面行为分段归属；标准 9 份、流程 3 份不要求逐条挂表）。**公共能力对每张业务表的「计数/统一错误族」等横切要求承担覆盖**，已在工具登记为跨模块聚合（`CROSS_MODULE_AGGREGATES`）：表的所有权与全量 Requirement 覆盖仍属原模块，聚合不等于夺表。迁移项 `task.story.admin-home-stats` 保留历史 source key（登记于 `LEGACY_NODE_KEYS`），来源标识不因迁移漂移。

`QUESTIONS.md` 中 Q-59 至 Q-72 已全部清退，定案口径已写入主规格与 `manifest.json` 的 Requirement 来源映射，当前未决问题为 0。

没有创建 Task/Bug，没有恢复职称、晋升通道、AI 日志拆解或活动衍生表。本轮未显式指定受派人、迭代或期限；API 默认把受派人设为当前创建者、Story 默认故事点，属平台建单默认，不代表人员分工、工作量评估或业务状态。既有工作项的负责人、状态、平台优先级、起止时间、工时、故事点与迭代均未改动。

## 验收证据与复核入口

- 模块级结论与未决范围：[`modules/README.md`](modules/README.md)；初始化批次完整记录在缓存 `modules/<module>/review.md`（原文未改，仅附批次说明）。
- 实时回读证据：`.cache/codearts/live-verification.json`（217 项；`ListIssuesV4` 项目级 ID 集合比对 217/217；12 个模块 ID/名称与 checkpoint SHA256；含上一轮 checkpoint SHA256）。父代理的独立复核（逐项读回 217 条，核名称/完整描述/模块/父级与 intents、清单一致，且 205 条原始工作项除名称/描述/`updated_time`/模块/父级外全字段不变）记录在 `.cache/codearts/audit/parent-final-remote-check.json`（readbacks 217 / planned 217 / problems 0 / 移位仅 `71163510`）。
- 规划只读验收：`.cache/codearts/planning/live-acceptance.json`（`ok=true`，`source_revision` 为 43ab430c，期望树来源为仓库 `manifest.json`，217 个工作项，两个规划 ID `61107cb2…`/`5ed23b7f…` 与 12 个 Epic 关联，12 个 Epic 日期与原四周排期一致，非目标字段零漂移）。同步导致 Epic 描述变化后，维护基线按「只读回读 → 断言只有 `description` 漂移 → 原值存入 `non_date_history` + 批准记录 `non_date_advance` → 才推进基准」的方式有记录地前移；推进前的基线冻结在 `.cache/codearts/baseline-history/pre-43ab430c/planning/remote-plans.json`，用它重跑仍如实报 12 条原漂移（负向对照，判定未放宽）。
- 严格验收：`python -B openspec/codearts/audit/verify.py --require-remote --strict` 在本地缓存下 **FAIL 0 / REVIEW 0 / PENDING 0**（INFO 15）：12 模块、217 工作项、49 规格、319 Requirement 全部覆盖，并附清单永久映射比对；无缓存时只报「未实时核验」且退出码非 0。
- 关联区：`.cache/codearts/audit/assoc-plan.{json,md}`（49 份规格按实际覆盖引用 376 行）；`assoc_footer.py check` 复算 49/49 identical。
- 清单与基线：`manifest_store.py check`（结构 + 当前 SPEC 覆盖）与 `check --baseline .cache/codearts/baseline-history/after-43ab430c.json`（逐项比对）通过；按历史快照 `--expect-profile initialization-items` 必须失败（217≠205 / 59≠56 / 146≠137），证明计数不是永久上限。
- 离线测试（不触网、不写远端）：CLI 76 项 + 清单存储 23 项 + 远端阶段 33 项 + 关联区助手 16 项 + 规划工具 70 项 = **218 项通过**。命令见 [`README.md`](README.md) 的「日常维护入口」。
- 稳定反链：217 个工作项的反向引用统一指向固定提交 `43ab430caab7581a6404d875cc646d751836ee6d`；`codearts_req.py` 不再硬编码提交，默认从 `manifest.json` 的 `source_revision` 读取。本轮同步前的清单与 12 个 checkpoint 冻结在缓存 `baseline-history/pre-43ab430c/`，完整逐字节副本与来源说明随批次保存在缓存。
