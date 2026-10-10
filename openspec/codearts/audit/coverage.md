# CodeArts 初始化跨模块覆盖核验

> 本文件由 `openspec/codearts/audit/verify.py` 生成；核验只读，不改任何模块草稿。草稿可能被对应模块代理持续修订，结论绑定下方读取时间与哈希。

**结论边界**：FAIL 为 0 只表示 key 唯一、dependencies 合法、来源 Requirement 精确存在、业务主规格覆盖完整、未决问题编号存在——是**结构自洽**，不是业务语义验收，也不表示远端对象已建立。相同行为是否重复建设、前端分段 Story 切分是否恰当，须按第 7 节逐项人工判断；本脚本不替需求方裁决业务取值。

## 1. 运行信息与阶段

- 运行时间：`2026-10-10 19:41:49 +0800`
- 模式：**最终严格 `--require-remote`**；阶段：`remote-final-strict`
- 阶段说明：draft 模式只核验草稿；`remote.json` 存在时附带核验远端证据；`--require-remote` 要求 12 个模块的全部草稿节点都有真实 ID、verified、无 problems、模块 ID、确证详情 URL，且主 SPEC 关联区符合 norm——任一缺失即 FAIL。**本脚本只核对离线证据，不代替实时 API 回读**；线上回读由主代理调用 `codearts_req.py verify`。
- 结论计数：FAIL **0**｜REVIEW **0**｜PENDING **0**｜INFO 7
- 规格：`openspec/specs` 共 44 份；模块草稿目录 12 个；`QUESTIONS.md` 解析到编号 21 条（一览合计 21）
- remote 证据：支持脚本 存在：E:\AI\pandora-actions\openspec\codearts\scripts\codearts_req.py；Checkpoint SCHEMA_VERSION=2 / modules+items / compare_issue / validate_detail_url 均取自该文件（不猜 schema）

### 1.1 读取到的实际文件（时间与哈希）

| 模块 | draft.json | 读取时间 | sha256 前 16 位 | 解析 |
|---|---|---|---|---|
| user | 存在 | 2026-10-10 18:07:19 | 04126bdf08cc0993 | OK |
| task | 存在 | 2026-10-10 18:07:12 | bc5861cc0efd0b02 | OK |
| journal | 存在 | 2026-10-10 17:52:08 | 7eb2665fb67866ea | OK |
| goal | 存在 | 2026-10-10 17:51:44 | fa789f68c05ea786 | OK |
| task-user | 存在 | 2026-10-10 18:00:53 | e80bde7d63cd51c2 | OK |
| department | 存在 | 2026-10-10 17:52:32 | 1750b4b79bbd0bd5 | OK |
| user-department | 存在 | 2026-10-10 17:54:28 | d5f87e6606345033 | OK |
| team | 存在 | 2026-10-10 17:52:59 | e83e7e015934972a | OK |
| user-team | 存在 | 2026-10-10 17:53:48 | bc8f5fcdeb75488b | OK |
| role-permission | 存在 | 2026-10-10 18:00:21 | 0d622edc2fc6b67f | OK |
| ai-report | 存在 | 2026-10-10 18:05:38 | 49833bca51846460 | OK |
| common | 存在 | 2026-10-10 18:08:47 | 2b2f9e6d9bccfa1d | OK |

## 2. 模块总览

| 模块 | 业务表 | Feature | Story | 验收条数 | 主规格 | 主规格 Requirement 覆盖 | 未决问题 | 结论 |
|---|---|---|---|---|---|---|---|---|
| user | 用户 | 3 | 10 | 36 | `backend--user` | 9/9 | Q-42、Q-63、Q-60 | 草稿结构通过 |
| task | 任务 | 8 | 18 | 76 | `backend--task` | 15/15 | Q-45、Q-56、Q-58、Q-61、Q-62、Q-64、Q-67、Q-68、Q-69 | 草稿结构通过 |
| journal | 日志 | 3 | 8 | 31 | `backend--journal` | 7/7 | Q-56 | 草稿结构通过 |
| goal | 目标 | 4 | 5 | 18 | `backend--goal` | 4/4 | Q-66 | 草稿结构通过 |
| task-user | 任务—用户关系 | 4 | 8 | 29 | `backend--task-user` | 6/6 | Q-44、Q-62 | 草稿结构通过 |
| department | 部门 | 3 | 4 | 15 | `backend--department` | 3/3 | Q-47 | 草稿结构通过 |
| user-department | 用户—部门关系 | 2 | 3 | 11 | `backend--user-department` | 3/3 | Q-47 | 草稿结构通过 |
| team | 团队 | 3 | 5 | 15 | `backend--team` | 5/5 | Q-47 | 草稿结构通过 |
| user-team | 用户—团队关系 | 3 | 3 | 12 | `backend--user-team` | 4/4 | Q-47 | 草稿结构通过 |
| role-permission | 职位—权限实体关系 | 3 | 9 | 47 | `backend--role-permission` | 15/15 | Q-42、Q-67 | 草稿结构通过 |
| ai-report | AI 分析报告 | 5 | 11 | 52 | `backend--ai-report` | 12/12 | Q-43、Q-51、Q-59、Q-64 | 草稿结构通过 |
| common | （非业务表） | 15 | 53 | 221 | `—` | — | Q-48、Q-49、Q-52、Q-56、Q-58、Q-59 | 草稿结构通过 |

合计：Feature 56｜Story 137｜验收条数 563。

## 3. 各 SPEC Requirement 覆盖

| SPEC | 类别 | Requirement | 已覆盖 | 覆盖模块 | 状态 |
|---|---|---|---|---|---|
| `backend--admin-web-hosting` | 非业务后端 | 4 | 4 | common | 观察（不要求逐条挂表） |
| `backend--ai-report` | 业务表后端 | 12 | 12 | ai-report | 已覆盖 |
| `backend--api-contract` | 非业务后端 | 3 | 3 | common | 观察（不要求逐条挂表） |
| `backend--containerized-deployment` | 非业务后端 | 7 | 7 | common | 观察（不要求逐条挂表） |
| `backend--data-access` | 非业务后端 | 4 | 4 | common | 观察（不要求逐条挂表） |
| `backend--data-model-common` | 非业务后端 | 2 | 2 | common | 观察（不要求逐条挂表） |
| `backend--department` | 业务表后端 | 3 | 3 | department | 已覆盖 |
| `backend--goal` | 业务表后端 | 4 | 4 | goal | 已覆盖 |
| `backend--journal` | 业务表后端 | 7 | 7 | journal | 已覆盖 |
| `backend--role-permission` | 业务表后端 | 15 | 15 | role-permission | 已覆盖 |
| `backend--server-foundation` | 非业务后端 | 7 | 7 | common | 观察（不要求逐条挂表） |
| `backend--task` | 业务表后端 | 15 | 15 | task | 已覆盖 |
| `backend--task-user` | 业务表后端 | 6 | 6 | task-user | 已覆盖 |
| `backend--team` | 业务表后端 | 5 | 5 | team | 已覆盖 |
| `backend--transport-security` | 非业务后端 | 6 | 6 | common | 观察（不要求逐条挂表） |
| `backend--user` | 业务表后端 | 9 | 9 | user | 已覆盖 |
| `backend--user-department` | 业务表后端 | 3 | 3 | user-department | 已覆盖 |
| `backend--user-team` | 业务表后端 | 4 | 4 | user-team | 已覆盖 |
| `frontend--admin-home` | 前端页面 | 1 | 1 | task | 已覆盖 |
| `frontend--admin-organization` | 前端页面 | 1 | 1 | department、team、user、user-department、user-team | 已覆盖 |
| `frontend--admin-personnel` | 前端页面 | 3 | 3 | user | 已覆盖 |
| `frontend--admin-shell` | 前端页面 | 3 | 3 | common、role-permission | 已覆盖 |
| `frontend--admin-system` | 前端页面 | 2 | 2 | common | 已覆盖 |
| `frontend--admin-task` | 前端页面 | 2 | 2 | task | 已覆盖 |
| `frontend--client-entrypoints` | 前端页面 | 4 | 4 | common | 已覆盖 |
| `frontend--design-language` | 前端页面 | 5 | 5 | common | 已覆盖 |
| `frontend--field-ai` | 前端页面 | 5 | 5 | ai-report | 已覆盖 |
| `frontend--field-calendar` | 前端页面 | 7 | 7 | task | 已覆盖 |
| `frontend--field-home` | 前端页面 | 6 | 6 | common、goal、journal、task、task-user | 已覆盖 |
| `frontend--field-journal` | 前端页面 | 6 | 6 | journal | 已覆盖 |
| `frontend--field-navigation` | 前端页面 | 3 | 3 | common | 已覆盖 |
| `frontend--field-profile` | 前端页面 | 7 | 7 | user | 已覆盖 |
| `frontend--field-task` | 前端页面 | 2 | 2 | task、task-user | 已覆盖 |
| `frontend--field-task-detail` | 前端页面 | 2 | 2 | task、task-user | 已覆盖 |
| `procedure--ci-pipeline` | 流程 | 9 | 9 | common | 不在逐条挂表范围 |
| `procedure--prototype-workflow` | 流程 | 15 | 15 | common | 不在逐条挂表范围 |
| `procedure--spec-naming` | 流程 | 8 | 8 | common | 不在逐条挂表范围 |
| `standard--code-style` | 标准 | 7 | 7 | common | 不在逐条挂表范围 |
| `standard--codearts-traceability` | 标准 | 6 | 6 | common | 不在逐条挂表范围 |
| `standard--pull-request-format` | 标准 | 4 | 4 | common | 不在逐条挂表范围 |
| `standard--repo-layout` | 标准 | 3 | 3 | common | 不在逐条挂表范围 |
| `standard--scope-boundaries` | 标准 | 8 | 8 | common | 不在逐条挂表范围 |
| `standard--self-contained-build` | 标准 | 4 | 4 | common | 不在逐条挂表范围 |
| `standard--test-coverage` | 标准 | 4 | 4 | common | 不在逐条挂表范围 |

### 3.1 未覆盖 Requirement 明细（业务表后端与前端页面）

- 无。

非业务后端、`standard--` 与 `procedure--` 的 Requirement 不要求逐条挂到业务表，上表只作为观察值（`观察（不要求逐条挂表）` / `不在逐条挂表范围`）。

### 3.2 remote 阶段证据（最终门槛）

| 模块 | remote.json | 形状 | 模块 ID | items | verified | 详情 URL | 读取时间 |
|---|---|---|---|---|---|---|---|
| user | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020448 | 14 | 14 | 14 | 2026-10-10 19:05:37 |
| task | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020455 | 27 | 27 | 27 | 2026-10-10 19:07:45 |
| journal | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020457 | 12 | 12 | 12 | 2026-10-10 19:08:31 |
| goal | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020446 | 10 | 10 | 10 | 2026-10-10 19:05:36 |
| task-user | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020460 | 13 | 13 | 13 | 2026-10-10 19:11:32 |
| department | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020458 | 8 | 8 | 8 | 2026-10-10 19:10:37 |
| user-department | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020462 | 6 | 6 | 6 | 2026-10-10 19:12:26 |
| team | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020459 | 9 | 9 | 9 | 2026-10-10 19:10:41 |
| user-team | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020461 | 7 | 7 | 7 | 2026-10-10 19:13:26 |
| role-permission | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020447 | 13 | 13 | 13 | 2026-10-10 19:05:30 |
| ai-report | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020456 | 17 | 17 | 17 | 2026-10-10 19:09:18 |
| common | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020449 | 69 | 69 | 69 | 2026-10-10 19:07:32 |

- 详情链接判据：主机 `devcloud.cn-north-4.huaweicloud.com`；已确证路由模板 `projectman/scrum/{project_id}/task/detail/{issue_id}`；路径须与模板逐段一致、末段为该工作项**完整** ID（拒绝 `/detail/91234` 冒充 `123`），入口列表/错误主机/错误项目一律不通过。

### 3.3 主 SPEC 关联区（norm）

| SPEC | 关联区 | 关联行 | 已覆盖 Requirement | 未覆盖 Requirement |
|---|---|---|---|---|
| `backend--admin-web-hosting` | 有 | 3 | 4 | 0 |
| `backend--ai-report` | 有 | 13 | 12 | 0 |
| `backend--api-contract` | 有 | 5 | 3 | 0 |
| `backend--containerized-deployment` | 有 | 5 | 7 | 0 |
| `backend--data-access` | 有 | 6 | 4 | 0 |
| `backend--data-model-common` | 有 | 4 | 2 | 0 |
| `backend--department` | 有 | 6 | 3 | 0 |
| `backend--goal` | 有 | 8 | 4 | 0 |
| `backend--journal` | 有 | 9 | 7 | 0 |
| `backend--role-permission` | 有 | 13 | 15 | 0 |
| `backend--server-foundation` | 有 | 5 | 7 | 0 |
| `backend--task` | 有 | 14 | 15 | 0 |
| `backend--task-user` | 有 | 12 | 6 | 0 |
| `backend--team` | 有 | 7 | 5 | 0 |
| `backend--transport-security` | 有 | 4 | 6 | 0 |
| `backend--user` | 有 | 12 | 9 | 0 |
| `backend--user-department` | 有 | 6 | 3 | 0 |
| `backend--user-team` | 有 | 7 | 4 | 0 |
| `frontend--admin-home` | 有 | 3 | 1 | 0 |
| `frontend--admin-organization` | 有 | 15 | 1 | 0 |
| `frontend--admin-personnel` | 有 | 6 | 3 | 0 |
| `frontend--admin-shell` | 有 | 6 | 3 | 0 |
| `frontend--admin-system` | 有 | 3 | 2 | 0 |
| `frontend--admin-task` | 有 | 4 | 2 | 0 |
| `frontend--client-entrypoints` | 有 | 3 | 4 | 0 |
| `frontend--design-language` | 有 | 5 | 5 | 0 |
| `frontend--field-ai` | 有 | 7 | 5 | 0 |
| `frontend--field-calendar` | 有 | 5 | 7 | 0 |
| `frontend--field-home` | 有 | 21 | 6 | 0 |
| `frontend--field-journal` | 有 | 6 | 6 | 0 |
| `frontend--field-navigation` | 有 | 4 | 3 | 0 |
| `frontend--field-profile` | 有 | 6 | 7 | 0 |
| `frontend--field-task` | 有 | 6 | 2 | 0 |
| `frontend--field-task-detail` | 有 | 6 | 2 | 0 |
| `procedure--ci-pipeline` | 有 | 4 | 9 | 0 |
| `procedure--prototype-workflow` | 有 | 8 | 15 | 0 |
| `procedure--spec-naming` | 有 | 5 | 8 | 0 |
| `standard--code-style` | 有 | 5 | 7 | 0 |
| `standard--codearts-traceability` | 有 | 4 | 6 | 0 |
| `standard--pull-request-format` | 有 | 3 | 4 | 0 |
| `standard--repo-layout` | 有 | 3 | 3 | 0 |
| `standard--scope-boundaries` | 有 | 9 | 8 | 0 |
| `standard--self-contained-build` | 有 | 3 | 4 | 0 |
| `standard--test-coverage` | 有 | 3 | 4 | 0 |

未覆盖明细：
- 无。

## 4. 未决问题集

| 模块 | 模块级 pending_questions | Story 级引用 | 台账状态 |
|---|---|---|---|
| user | Q-42、Q-63、Q-60 | Q-42、Q-60、Q-63 | Q-42=存在/实现中暂定；Q-63=存在/待答复；Q-60=存在/待答复 |
| task | Q-45、Q-56、Q-58、Q-61、Q-62、Q-64、Q-67、Q-68、Q-69 | Q-45、Q-56、Q-58、Q-61、Q-62、Q-64、Q-67、Q-68、Q-69 | Q-45=存在/实现中暂定；Q-56=存在/待答复；Q-58=存在/待答复；Q-61=存在/待答复；Q-62=存在/待答复；Q-64=存在/待答复；Q-67=存在/搁置；Q-68=存在/搁置；Q-69=存在/搁置 |
| journal | Q-56 | Q-56 | Q-56=存在/待答复 |
| goal | Q-66 | Q-66 | Q-66=存在/搁置 |
| task-user | Q-44、Q-62 | Q-44、Q-62 | Q-44=存在/实现中暂定；Q-62=存在/待答复 |
| department | Q-47 | Q-47 | Q-47=存在/实现中暂定 |
| user-department | Q-47 | Q-47 | Q-47=存在/实现中暂定 |
| team | Q-47 | Q-47 | Q-47=存在/实现中暂定 |
| user-team | Q-47 | Q-47 | Q-47=存在/实现中暂定 |
| role-permission | Q-42、Q-67 | Q-42、Q-67 | Q-42=存在/实现中暂定；Q-67=存在/搁置 |
| ai-report | Q-43、Q-51、Q-59、Q-64 | Q-43、Q-51、Q-59、Q-64 | Q-43=存在/实现中暂定；Q-51=存在/实现中暂定；Q-59=存在/待答复；Q-64=存在/待答复 |
| common | Q-48、Q-49、Q-52、Q-56、Q-58、Q-59 | Q-48、Q-49、Q-52、Q-56、Q-58、Q-59 | Q-48=存在/实现中暂定；Q-49=存在/待答复；Q-52=存在/实现中暂定；Q-56=存在/待答复；Q-58=存在/待答复；Q-59=存在/待答复 |

当前 `QUESTIONS.md` 编号：Q-42、Q-43、Q-44、Q-45、Q-47、Q-48、Q-49、Q-51、Q-52、Q-56、Q-58、Q-59、Q-60、Q-61、Q-62、Q-63、Q-64、Q-66、Q-67、Q-68、Q-69（共 21 条，一览合计 21）。

## 5. 缺口与待生成稿（PENDING，不当作已完成）

- PENDING：无。

## 6. 失败项（FAIL）

- 无。

## 7. 待父审查项（REVIEW）

- 无。

## 8. 观察项（INFO）

- [common] `text_observed`：14 条同类观察：epic.features[4].stories[0].acceptance[0] 含尖括号为模式记法或示例值；epic.features[4].stories[0].acceptance[0] 含草稿含 URL 字样（须确认不是需求项链接）；epic.features[4].stories[0].acceptance[1] 含尖括号为模式记法或示例值｜证据：浏览器访问 http://<host>:<port>/admins 时返回管理端应用的入口页面；入口页面加载完成后应用界面正常渲染，无因资源路径错误导致的空白页 ｜ 浏览器访问 http://<host>:<port>/admins 时返回管理端应用的入口页面；入口页面加载完成后应用界面正常渲染，无因资源路径错误导致的空白页 ｜ 浏览器直接访问 /admins/<任意客户端路由> 时返回管理端入口页面且应用渲染出该路由对应的界面
- [common] `declared_nonbusiness_standard_common`：10 条同类观察：common 声明非业务规格 standard--code-style（职责内：标准与流程按实际职责挂公共模块）；common 声明非业务规格 standard--repo-layout（职责内：标准与流程按实际职责挂公共模块）；common 声明非业务规格 standard--pull-request-format（职责内：标准与流程按实际职责挂公共模块）
- [frontend--admin-organization] `frontend_segmented_requirement`：frontend--admin-organization 的 Requirement「组织架构以树形结构呈现」由 5 个模块分段覆盖｜证据：department: department.story.org-tree-dept-segment；team: team.story.org-tree-team-node；user: user.story.roster-read；user-department: user-department.story.query-and-tree；user-team: user-team.story.key-query-tree
- [user] `same_module_multi_story`：2 条同类观察：frontend--admin-personnel 的同一 Requirement「完整的人员生命周期」由同模块 2 个 Story 拆分覆盖（允许）；frontend--admin-personnel 的同一 Requirement「人员管理以列表形式呈现」由同模块 3 个 Story 拆分覆盖（允许）｜证据：user.story.roster-write、user.story.roster-list ｜ user.story.roster-list、user.story.roster-read、user.story.position-facts
- [frontend--field-home] `frontend_segmented_requirement`：2 条同类观察：frontend--field-home 的 Requirement「主页四格固定标题与位置」由 4 个模块分段覆盖；frontend--field-home 的 Requirement「主页摘要允许详情阅读」由 4 个模块分段覆盖｜证据：common: common.story.home-grid；goal: goal.story.home-goal-blank；task: task.story.top-ten-config；task-user: task-user.story.home-tile-framing ｜ common: common.story.home-summary；goal: goal.story.home-goal-blank；journal: journal.story.history-read；task-user: task-user.story.home-tile-framing
- [journal] `same_module_multi_story`：frontend--field-journal 的同一 Requirement「当天编辑与历史阅读分区」由同模块 2 个 Story 拆分覆盖（允许）｜证据：journal.story.day-edit-record、journal.story.history-read
- [frontend--field-task-detail] `frontend_segmented_requirement`：frontend--field-task-detail 的 Requirement「任务的可见属性」由 2 个模块分段覆盖｜证据：task: task.story.detail；task-user: task-user.story.detail-assignees

## 9. 校验入口

```powershell
python openspec/codearts/audit/verify.py                    # 文本报告，FAIL 时退出码 1
python openspec/codearts/audit/verify.py --json             # 机器可读
python openspec/codearts/audit/verify.py --require-remote   # 最终严格模式（证据不全即 FAIL）
python openspec/codearts/audit/verify.py --require-remote --write-report openspec/codearts/audit/coverage.md
python openspec/codearts/audit/test_remote_stage.py         # 离线 fixture 验证（audit 内）
python openspec/codearts/audit/assoc_footer.py plan        # 关联区计划（只读，写 audit/assoc-plan.*）
python openspec/codearts/audit/assoc_footer.py render --spec <spec>       # 打印将写入的关联区（需 URL 确证）
python openspec/codearts/audit/assoc_footer.py apply  --spec <spec> --owner <key> --write
python openspec/codearts/audit/test_assoc_footer.py        # 关联区助手 fixture 验证
```
