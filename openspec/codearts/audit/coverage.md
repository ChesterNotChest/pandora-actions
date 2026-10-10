# CodeArts 初始化跨模块覆盖核验

> 本文件由 `openspec/codearts/audit/verify.py` 生成；核验只读，不改任何模块草稿。草稿可能被对应模块代理持续修订，结论绑定下方读取时间与哈希。

**结论边界**：FAIL 为 0 只表示 key 唯一、dependencies 合法、来源 Requirement 精确存在、业务主规格覆盖完整、未决问题编号存在——是**结构自洽**，不是业务语义验收，也不表示远端对象已建立。相同行为是否重复建设、前端分段 Story 切分是否恰当，须按第 7 节逐项人工判断；本脚本不替需求方裁决业务取值。

## 1. 运行信息与阶段

- 运行时间：`2026-10-10 18:07:40 +0800`
- 阶段：`draft-only`（draft 阶段为当前结论；remote 阶段仅在 `modules/<key>/remote.json` 真实存在时核验）
- 结论计数：FAIL **0**｜REVIEW **0**｜PENDING **1**｜INFO 7
- 规格：`openspec/specs` 共 44 份；模块草稿目录 12 个；`QUESTIONS.md` 解析到编号 21 条（一览合计 21）
- remote 证据：支持脚本 存在：E:\AI\pandora-actions\openspec\codearts\scripts\codearts_req.py；Checkpoint 字段见 scripts/codearts_req.py:325-346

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
| common | 存在 | 2026-10-10 18:03:42 | 476e0612de0a30d2 | OK |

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

- [user,task,journal,goal,task-user,department,user-department,team,user-team,role-permission,ai-report,common] `remote_json_missing`：12 个已生成草稿的模块尚无 remote.json：远端模块与工作项 ID、详情链接、核验结果尚未录入（user (draft 04126bdf)、task (draft bc5861cc)、journal (draft 7eb2665f)、goal (draft fa789f68)、task-user (draft e80bde7d)、department (draft 1750b4b7)、user-department (draft d5f87e66)、team (draft e83e7e01)、user-team (draft bc8f5fcd)、role-permission (draft 0d622edc)、ai-report (draft 49833bca)、common (draft 476e0612)）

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
python openspec/codearts/audit/verify.py --write-report openspec/codearts/audit/coverage.md
```

## 10. 本轮阶段结论与后续（公共能力协作代理补充）

### 10.1 阶段

- **draft 阶段已完成核验**：12 个模块目录均已存在 `draft.json`，全部解析成功；FAIL 0。
- **remote 阶段未开始**：`modules/*/remote.json` 一个都不存在，故本节不作任何远端完成度结论。
  脚本对远端只用证据判定：形状为 checkpoint-like（`items`/`modules` 字典，字段与
  `scripts/codearts_req.py:325-346` 的 `Checkpoint` 一致）时按脚本自身规则核对 issue_id 与
  详情链接；形状对不上支持脚本时不判通过/失败，只报 `remote_json_schema_unconfirmed` 待人工确认。
  **不猜测 remote.json 的最终 schema。**

### 10.2 运行期间草稿正在被修订（实证）

本次生成报告时读到的时间与哈希（第 1.1 节）显示草稿在核验期间仍在变化：

| 模块 | 首次派发后可见时间 | 本次读取时间 | 说明 |
|---|---|---|---|
| task-user | 17:54:40 | 18:00:53 | 已被对应代理修订 |
| role-permission | 17:55:06 | 18:00:21 | 已被对应代理修订 |
| ai-report | 17:55:27 | 18:05:38（另有 18:01:48 一次） | 连续修订 |
| common | 目录为空 | 18:03:42（15 Feature / 53 Story） | 草稿在本次核验期间才出现 |
| user | 17:50:44 | 18:07:19 | 第二次修订；18:06:21 那次运行报的 `source_not_declared` 与「缺组织树分段」在修订后消失 |
| task | 17:54:59 | 18:07:12 | 第二次修订；18:06:21 那次运行报的 6 处 `source_not_declared` 在修订后消失 |

同一会话内共观察到 4 个模块的二次修订（user、task、ai-report、task-user）与 1 次新稿出现（common）。
本报告第 1–9 节绑定一次独立运行（时间见第 1 节、哈希见 1.1 节）：`18:06:21` 那次为
FAIL 0 / REVIEW 9 / PENDING 1，`18:07:40` 那次为 FAIL 0 / REVIEW 0 / PENDING 1，本文件采用后者。
**主代理在草稿停止修订后需重跑**，命令见第 9 节。脚本对「缺稿」始终报 PENDING 而不是算作已覆盖
（common 出现前后分别报 PENDING 26 → 1）。

### 10.3 已核到的真实覆盖（机制口径）

- 11 张业务表主规格 Requirement 全部由**本表所属模块**覆盖，无一遗漏、无一跨模块重复：
  user 9/9、task 15/15、journal 7/7、goal 4/4、task-user 6/6、department 3/3、
  user-department 3/3、team 5/5、user-team 4/4、role-permission 15/15、ai-report 12/12。
  与 `review.md` 首批四模块记录的 9 + 7 + 4 + 3 一致（本次为独立重算）。
- 前端页面 16 份、共 59 条 Requirement 均有覆盖；其中 `frontend--admin-shell` 3/3
  （role-permission 承担准入、common 承担布局导航）、`frontend--field-home` 6/6
  （goal/task/task-user/journal 分段 + common 四格框架）。
- 非业务后端 7 份、`standard--` 7 份、`procedure--` 3 份，共 17 份规格在 common 草稿中有覆盖，
  但**不作为逐条挂表的强制项**（第 3 节标为「观察（不要求逐条挂表）」/「不在逐条挂表范围」），
  避免把非业务标准强挂到业务表。44 = 11 业务后端 + 16 前端 + 17 非业务，与规格总数一致。
- 未决问题：12 个模块引用的 21 条编号全部命中当前 `QUESTIONS.md`（无编号漂移）；台账 21 条中
  其余条目未被任何草稿引用属正常（不要求每条都被引用）。

### 10.4 校验器灵敏度（故障注入探测，临时目录，未污染 modules/）

探测副本建在 `%TEMP%\codearts-audit-probe`，以 `--modules-dir` 指向副本运行真实规格与台账：

| 探测 | 注入 | 观察到的结果 |
|---|---|---|
| p1 | 假规格 `backend--ghost`、不存在的 Requirement 标题、`Q-999`、重复 Story key | FAIL 7、退出码 1：`source_spec_fake`×2、`source_requirement_fake`×2、`pending_question_unknown`、`key_not_unique_in_module`、`key_not_unique_cross_module` |
| p2 | `draft.json` 截断为非法 JSON | FAIL 1、退出码 1：`draft_json_invalid`；该表 Requirement 转为 `business_primary_draft_missing`（PENDING，不冒充已覆盖） |
| p3 | checkpoint-like `remote.json`：verified 缺 issue_id、详情链接带 `access_token`、来源标识不在草稿中；另一模块为未知形状 | FAIL 3、退出码 1：`remote_issue_id_missing`、`remote_detail_url_invalid`；并报 `remote_source_key_unknown`（REVIEW 与 `remote_json_schema_unconfirmed`（REVIEW，不判通过/失败） |

探测使用真实规格与真实台账，不复制一份实现来对拍（不写镜像实现测试）。

### 10.5 待父审查项

本文件采用的运行 REVIEW 为 0（第 7 节），即**没有留下必须人工裁决的机制性疑点**。为便于父代理核对
草稿演进，记录本次会话中曾经出现、并已由对应模块修订消除的两类问题：

1. **草稿声明与实际来源不一致（已消除）**：`user`、`task` 的 `specs` 曾只声明后端主规格，Story 却
   引用前端页面规格（共 8 处）。18:07 的修订后 `source_not_declared` 归零。
2. **组织树缺 user 分段（已消除）**：`frontend--admin-organization` 曾由 department、team、
   user-department、user-team 分段覆盖而无 user 分段；department 的 Story 自述完整验收需 user 模块
   提供人员事实分段。18:07 的 user 修订后该提示消失。

仍建议父代理人工确认（脚本只给观察，不代判业务）：

3. **分段 Story 是否重复建设**：第 8 节列出「同一 Requirement 跨模块/同模块多 Story」的 INFO 明细
   （组织树 4 段、主页四格与摘要各 4 段、任务详情 2 段）。本次未发现名称相似度 ≥0.80 的重复 Story；
   主页四格框架归 common、具体任务就地展开归 task 的分工与任务书一致。
4. **100% 是机制口径**：覆盖判据是「来源 Requirement 标题精确存在」，不校验 Story 语义是否真正
   承接了该 Requirement。common 草稿一次性覆盖全部标准与流程（15 Feature / 53 Story），尤需人工抽样。

### 10.6 后续（前置条件）

远端全部录入并验证后，才会被串行派发「共享 frontend SPEC 关联区整合」任务；**届时才允许编辑
`openspec/specs/**`**。在此之前本代理只写 `audit/`，不改 `scripts/`、`modules/`、共享 SPEC/README，
不提交 Git、不改认证、不写远端、不新开代理。
