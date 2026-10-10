# 任务—用户关系模块（task-user）草稿审查说明

- 模块键：`task-user`｜模块名：任务—用户关系｜责任人（DSH 代理）：`bfd019d3-ec6f-4469-b00b-91dbea598e27`
- 主规格：`openspec/specs/backend--task-user/spec.md`（全部 Requirement）
- 相关前端规格（仅承担下列具体页面行为，不承担整页框架）：
  - `frontend--field-home`：左下「与自己有关联的任务」格的前十条口径、标题位置与只读摘要边界
  - `frontend--field-task`：任务面两类关联任务中的「关联人事实」与关联任务范围
  - `frontend--field-task-detail`：可见属性中的「关联人」部分
- 阶段：第一阶段草稿（仅 `draft.json` 与本文），未执行任何远端写操作
- 产物：`openspec/codearts/modules/task-user/draft.json`、`openspec/codearts/modules/task-user/review.md`
- 规模：1 个 Epic、4 个 Feature、8 个 Story

本次修订（第 2 版，对应父代理边界意见）：

1. 主页**具体任务的就地展开机制**与 Q-58 第 4 条「不阻断其余界面」的模态读法改归 **task**，**common 仅承担四格框架与共用阅读**；`task-user.story.home-tile-framing` 的验收与依赖已改为 task 引用，本模块不重复建立展开 Story。
2. Q-44 继续保留：不把原型暂定比较器或「同一输入两次请求返回同一顺序」说成 `backend--task` 已定义的明确查询排序合同；前十条只表述为「按既有主页口径（时间优先级）」。
3. 明确共享前端规格分段负责：`frontend--field-task` 的「任务面保留两类关联任务」与 `frontend--field-task-detail` 的「任务的可见属性」中**关联人**段归本模块，task 只负责整页框架与其他属性，双方不重复覆盖。

## 一、Requirement 到 Story 覆盖

### backend--task-user（6 / 6，全部 Requirement 至少覆盖一次）

| # | Requirement（精确名） | 覆盖 Story | 场景是否被验收涵盖 |
|---|---|---|---|
| 1 | 任务用户关系记录两端标识 | task-user.story.record-two-ends、task-user.story.detail-assignees | 是（「两端可识别」→ 能确定任务与关联用户，创建者仍由任务记录表达） |
| 2 | 任务与用户的关联为多对多 | task-user.story.record-two-ends、task-user.story.task-face-two-kinds | 是（「关联独立存储」→ 每条关系各自记录且不重复；「一个任务多名关联人」→ 每名关联人都在其任务/任务面看到该任务） |
| 3 | 任务用户关系键与查询 | task-user.story.unique-key-query | 是（三个场景：重复关联只留一条、关联端不存在返回可定位失败且不改变已有关系、双向查询一致） |
| 4 | 关联上级与跨部门用户不受组织同级限制 | task-user.story.cross-dept-superior | 是（「员工关联跨部门上级」→ 接受关联、不因无共同部门拒绝、任务保持待审核不自动通过、关联人不自动成为审核人） |
| 5 | 关系写入不能绕过任务审核 | task-user.story.write-with-task-review | 是（「无权限修改关联」→ 拒绝且任务与关系不变；「关联写入失败」→ 任务与关系整体失败不留部分结果） |
| 6 | 本人关联任务查询最多返回十条 | task-user.story.my-tasks-top-ten | 是（三个场景：少于十条去重不补足、待审核不伪装进行中、已驳回不伪装已关闭） |

### frontend--field-home（本模块承担 3 条，均为左下关联任务格相关行为）

| Requirement | 覆盖 Story | 本模块承担范围 / 未承担部分 |
|---|---|---|
| 个人关联任务展示前十条 | task-user.story.my-tasks-top-ten | 全部（两个场景：超过十条按时间优先级取前十、不足十条不从其他用户任务补足；排序沿用任务查询合同，Q-44 未定） |
| 主页四格固定标题与位置 | task-user.story.home-tile-framing | 仅左下「与自己有关联的任务」标题与位置。「目标区域暂空」场景归 goal；右上「公司十大任务」归 task；右下日志归 journal；四格容器框架归 common |
| 主页摘要允许详情阅读 | task-user.story.home-tile-framing | 仅「关联任务格保留标题与数据口径、主页不可直接编辑、不新增『全部』或完整列表按钮」。「日志摘要阅读」场景归 journal；具体任务的就地展开机制与 Q-58 第 4 条模态读法归 task（依赖引用，不平行建 Story），common 仅四格框架与共用阅读 |

### frontend--field-task（本模块承担 1 条）

| Requirement | 覆盖 Story | 本模块承担范围 / 未承担部分 |
|---|---|---|
| 任务面保留两类关联任务 | task-user.story.task-face-two-kinds | 分段负责：本模块只承担关联任务范围（哪些任务属于公司任务与个人关联任务）与关联人事实；任务的紧凑列表框架、名称与详情呈现及进入详情页的整页行为由 task 模块的 `task.story.field-list` 承载，不重复覆盖 |

### frontend--field-task-detail（本模块承担 1 条中的关联人部分）

| Requirement | 覆盖 Story | 本模块承担范围 / 未承担部分 |
|---|---|---|
| 任务的可见属性 | task-user.story.detail-assignees | 分段负责：仅「关联人」段（可见、可多名、来自本表关系记录与多对多约束、创建者不混同、展示不授予权限）。名称、进度、详情、截止时间、紧急程度的整页呈现与「详情如实呈现状态与待定进度」由 task 模块的 `task.story.detail` 承载，不重复覆盖 |

## 二、相关页面行为归属

| 页面行为 | 归属 | 理由 |
|---|---|---|
| 主页左下格标题、位置与前十条口径 | 本模块（task-user.story.home-tile-framing / my-tasks-top-ten） | 展示对象即本表关联事实，前十条上限同时是后端查询合同 |
| 主页关联任务摘要只读、无「全部」入口 | 本模块（task-user.story.home-tile-framing） | 关联任务区的边界行为，可独立验收 |
| 主页四格框架与共用阅读 | common | 跨页面公共框架，四格共享；本模块只以依赖引用，不平行建 Story |
| 具体任务的就地展开机制、高层图层与收起交互（含 Q-58 第 4 条模态读法） | task | 展开作用在任务对象上，其机制与模态歧义主归 task；本模块不另定交互，也不平行建立展开 Story |
| 任务面紧凑列表、点击进入完整详情页 | task | 整页框架与任务字段呈现，属任务模块；本模块不重复建 Story |
| 任务面「哪些任务属于关联任务」与关联人事实 | 本模块（task-user.story.task-face-two-kinds） | 依据本表关系记录判定，与后端多对多合同同源；共享规格分段负责，与 task 不重复覆盖 |
| 任务详情页整页布局、状态、进度与待定说明 | task | 由 backend--task 合同与 Q-61 承载；共享规格分段负责 |
| 任务详情页「关联人」一栏 | 本模块（task-user.story.detail-assignees） | 数据来源与多对多约束即本表；与 task 的其余属性分段，不重复 |
| 日志面与任务面的翻转导航 | common / frontend--field-navigation | 双面切换属导航公共能力 |
| 公司十大任务与目标区域 | task、goal | 与本表无关，不回填 |
| 管理端任务/用户/权限页面 | task、user、role-permission | 本表无管理端页面要求 |

## 三、依赖（跨表协作，按模块 key 引用）

| 依赖模块 | 依赖点 | 涉及 Story |
|---|---|---|
| task | 关系两端指向已存在任务；关系写入与任务变更同事务；审核状态事实（查询排序规则尚未定义，见 Q-44）；任务面与详情页整页框架及其他属性；具体任务的就地展开机制（含 Q-58 第 4 条模态读法） | record-two-ends、unique-key-query、cross-dept-superior、write-with-task-review、my-tasks-top-ten、home-tile-framing、task-face-two-kinds、detail-assignees |
| user | 关联人 id 指向已存在用户；关联人身份与创建者区分；关联人不因关系获得权限 | record-two-ends、unique-key-query、cross-dept-superior、task-face-two-kinds、detail-assignees |
| user-department | 「跨部门」判定所需的部门成员关系事实；本模块不持有部门归属 | cross-dept-superior |
| role-permission | 任务增改权限判定；关联人不获得超出权限矩阵的编辑或审核能力；查看权限核验 | cross-dept-superior、write-with-task-review、my-tasks-top-ten、detail-assignees |
| common | 主页四格框架与共用阅读 | home-tile-framing |

## 四、未决问题（原样保留，未擅自定值）

| 问题 | 保留位置 | 草稿中明确未定的内容 |
|---|---|---|
| Q-44 主页「时间优先级」的排序口径未规定 | 模块级 `pending_questions`；task-user.story.my-tasks-top-ten | 不新定比较器、不选用①②③④任一条作为本模块口径；`backend--task` 当前并未定义明确的查询排序规则，故不把原型暂定比较器或「同一输入两次请求返回同一顺序」当作已确认合同；验收只要求按既有主页口径（时间优先级）取前十条，并在未确认前不新增排序规则 |
| Q-62 任务审核后的变更与再次提交 | 模块级；task-user.story.write-with-task-review | 通过后改内容或关联人是否重新审核、驳回后能否再次提交、人员变动期间审核有效性均未写入验收；不新增重新审核或多级审批流程，也不在关系记录中添加审批人或审批状态 |

未采纳的相关问题（归属其他模块，仅记边界）：

- Q-58 第 4 条「不阻断其余界面」的两种读法属**具体任务的就地展开交互**，主归 task；common 仅四格框架与共用阅读。本模块不据此定义关联任务格的手势或遮罩行为，也不另建展开 Story。
- Q-56 第 5 条（日视图能否深入任务详情）属日历与任务模块；本模块不涉。
- Q-61 任务进度口径、Q-64 完成率分母与日期窗口：属 task 模块；本模块验收只要求关联任务如实返回状态，不引入进度或完成率公式。
- Q-67 / Q-68 公司十大任务设置权限与显示机制：属 task 与 role-permission；本模块不涉及该名单。
- Q-66 公司十大目标数据接入：属 goal；本模块不填充目标区域。

## 五、边界（明确不做）

1. 不恢复职称字段、职称枚举、晋升通道或职业序列结构；本模块验收不涉及任何职称取值。
2. 不新增 AI 日志拆解或任何衍生表；不牵涉 AI 报告数据结构。
3. 关系记录不添加审批人、审批状态或审核结果字段；审核合同与任务状态由 `backend--task` 承载，审核资格引用 `backend--role-permission`。
4. 不在任务表新增「关联人」列；关联一律以本表独立记录表达，`backend--task` 不因此改动。
5. 关联上级与跨部门用户被允许，但不得免除任务增改权限与上级审核，关联人不自动成为审核人。
6. 共享 `frontend--field-task` 与 `frontend--field-task-detail` **分段负责**：本模块只承担关联任务范围与关联人事实／关联人段，不重复建立整页 Story（整页框架与其他属性由 task 模块 `task.story.field-list`、`task.story.detail` 承载）；主页四格框架归 common，具体任务的就地展开机制（含 Q-58 第 4 条）归 task，本模块均不立 Story。
7. 每个字段不独立建 Feature；Feature 按能力合并为「关联记录与唯一键」「关联写入的组织范围与审核边界」「本人关联任务查询与主页呈现」「任务面与详情页的关联人呈现」四项。
8. 相同业务的前后端两面放在同一 Story（本人关联任务查询与主页前十条、任务面两类关联任务与多对多事实、详情页关联人与两端标识）。
9. 不修改共享 SPEC / README / 脚本，不 Git 暂存、提交或切换分支，不改认证，不新开子代理；本阶段不执行任何远端写操作。
10. 不在本阶段创建 Task；模块独有后端 Story、远端录入与 `backend--task-user` 关联区维护留待父代理审查后在同一会话继续。

## 六、校验结果

- JSON 解析：通过（UTF-8 读取后 `ConvertFrom-Json`）。
- 结构合规：`schema_version` / `module_key` / `module_name` / `specs` / `dependencies` / `pending_questions` / `epic.key` / `epic.name` / `epic.summary` / `epic.features[].stories` 齐备；每 Story 含 `key` / `name` / `description` / `acceptance` / `sources` / `dependencies` / `pending_questions`；Story key 无重复。
- backend--task-user 精确覆盖：**6 / 6** 个 Requirement 名称均出现在某 Story 的 `sources[].requirements` 中，无错名、无漏项、无多余引用；各 Requirement 的 12 个场景均映射到验收条目（含待审核/已驳回如实返回、跨部门上级不自动通过、写入失败整体回滚）。
- 其余被引用规格覆盖：`frontend--field-home` 3 条（该规格共 6 条，其余归 goal / task / journal / common）、`frontend--field-task` 1 条（另一条由 task 承载）、`frontend--field-task-detail` 1 条（关联人部分，另一条由 task 承载）。
- `sources` 中的 spec 与 Requirement 精确名均取自现存主规格文件，未使用模板占位、猜测 ID 或虚构 URL；本阶段无远端链接。
- 父代理边界裁定已采纳（第 2 版）：(a) 具体任务的就地展开机制与 Q-58 第 4 条模态歧义主归 task，common 仅四格框架与共用阅读，`task-user.story.home-tile-framing` 的验收与依赖改为 task 引用，不重复建立展开 Story；(b) 共享 `frontend--field-task` 的「两类关联任务」与 `frontend--field-task-detail` 的「关联人」由本模块分段负责，task 只负责框架与其他属性，双方不重复覆盖；(c) Q-44 继续保留，不把原型暂定比较器或「可复现」当作 `backend--task` 已定义的排序合同。
- 仍待父代理审查：Story 粒度与 Feature 合并是否符合收敛要求，`specs` 中列出三份共享前端规格（仅部分页面行为）是否需改为只列 `backend--task-user`。
- 第 2 版修订轮仅完成上述边界修订与 JSON 来源校验；当轮未执行远端写操作、未修改 `modules/task-user/` 之外的文件。

## 七、远端初始化与核验（第二阶段）

- 执行命令：`python -B openspec/codearts/scripts/codearts_req.py ensure --draft openspec/codearts/modules/task-user/draft.json --apply`，随后 `python -B openspec/codearts/scripts/codearts_req.py verify --checkpoint openspec/codearts/modules/task-user/remote.json`。
- 项目：爱与正义的火箭队（`63a38a7675b34b5a8dfec42659837fe6`）。checkpoint `updated_at`：2026-10-10T10:26:50+00:00。
- 分类模块：`module_id = 6020460`，远程模块名「任务-用户关系」（项目内按模块分类，层级为 Epic > Feature > Story）。
- 层级计数：**1 Epic + 4 Feature + 8 Story = 13**，与 `draft.json` 完全一致；未合并、未遗漏、未新建 Task / Bug / 迭代。

| 层级 | source_key | 远端 ID | 父项 ID |
|---|---|---|---|
| Epic | task-user.epic | 71163525 | — |
| Feature | task-user.feature.record | 71163528 | 71163525 |
| Story | task-user.story.record-two-ends | 71163531 | 71163528 |
| Story | task-user.story.unique-key-query | 71163534 | 71163528 |
| Feature | task-user.feature.write-guard | 71163538 | 71163525 |
| Story | task-user.story.cross-dept-superior | 71163542 | 71163538 |
| Story | task-user.story.write-with-task-review | 71163545 | 71163538 |
| Feature | task-user.feature.my-tasks | 71163547 | 71163525 |
| Story | task-user.story.my-tasks-top-ten | 71163548 | 71163547 |
| Story | task-user.story.home-tile-framing | 71163549 | 71163547 |
| Feature | task-user.feature.relation-display | 71163550 | 71163525 |
| Story | task-user.story.task-face-two-kinds | 71163551 | 71163550 |
| Story | task-user.story.detail-assignees | 71163552 | 71163550 |

- `verify` 核对状态：13 / 13 `verified = true`、`problems` 均为空，无冲突、无待确认、无失败项。
- 管理默认值：全部为状态「新建」、优先级「中」；Story 点取默认 1；`begin_time` / `end_time` 为空，未设期限；未创建 Task / Bug，未关联迭代。
- 受派人：未显式分配受派人。按 API 默认，13 项的 `assigned_user` 均为当前创建者 `ChesterNotChest`（`id = 1667266`，与 `creator` 同一人）——这是接口默认行为，非人工指派，如实记录。
- 描述回填：每项的「来源规格」反向链接指向本分支 SPEC 路径，「覆盖 Requirement」「验收条件」「跨模块依赖」「待确认事项（未定值）」与 `draft.json` 一致；Q-44 保留在 `task-user.story.my-tasks-top-ten`，Q-62 保留在 `task-user.story.write-with-task-review`。
- 详情链接：本次 `remote.json` 未返回 CodeArts 需求项详情 URL（文件中的 URL 仅为 4 类 GitHub 规格反向链接）。按可追溯标准不猜测 URL，`backend--task-user` 等 SPEC 的 `## CodeArts 关联` 详情链接留待共享页面关联串行整合任务用真实详情页链接写入。
- 未对已存在对象做重复创建，未发生不明确返回，未做盲重试；`draft.json` 与任何 SPEC 均未改动。

## 八、本地追踪链接与后端 SPEC 关联区（第三阶段）

> 本节为第三阶段追加记录；第一至第七节为该阶段之前的真实历史，未作改写。第七节当时「详情链接未返回」的状态已由本节落实。

- 前置：用户从 CodeArts 复制真实 Story 71163314 详情链接 `…/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163314`；CLI 支持与 audit 助手已审查并配置真实 `/task/detail/` 路由、严格项目与 ID 校验（`DETAIL_ROUTE_TEMPLATE = "projectman/scrum/{project_id}/task/detail/{issue_id}"`）。
- 本阶段未调用 `ensure --apply`，未新建/更新任何 CodeArts 远端对象，未读凭据、未改配置、未 Git 提交、未新开子代理。

### 8.1 remote.json 详情链接（13 / 13）

- 方式：`importlib` 按文件路径加载 `openspec/codearts/scripts/codearts_req.py` 并在 `sys.modules` 正确注册后 `exec_module`；用 `Checkpoint(remote.json, module_key="task-user", project_id=…)`、`derive_detail_url(project_id, issue_id)` 逐条构造，再 `Checkpoint.record_detail_url(source_key, url)` 落盘；未手写字段绕过校验。每条 URL 均经 `validate_detail_url` 校验（https、官方控制台主机、路径精确含本项目 ID、末段详情 ID 与 `issue_id` 精确一致、无凭据/临时授权参数）。
- 结果：13 个 `verified` 条目全部补齐 `detail_url`、`detail_url_issue_id`、`detail_url_checked_at`，`updated_at` 随之刷新；`detail_url_issue_id` 与各自真实 `issue_id` 逐条一致，`bad/mismatched = []`。
- 保真核对：剥离 `detail_url*` 与 `updated_at` 后对整份 checkpoint 取 sha256，写入前后一致（`05a09031f9a8c0840dc55a4db8cf0a8593a0e37eae93d01de20a8c8c74690368`）——即真实响应、描述、ID、状态逐值保留，只增链接与核对字段；13 项 `state` 仍全为 `verified`。
- 本模块 URL 形态：`https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/<issue_id>`，对应 71163525 / 71163528 / 71163531 / 71163534 / 71163538 / 71163542 / 71163545 / 71163547 / 71163548 / 71163549 / 71163550 / 71163551 / 71163552。

### 8.2 backend--task-user 关联区（append → identical → identical）

- 命令：`python -B openspec/codearts/audit/assoc_footer.py apply --spec backend--task-user --owner task-user --write`（未运行 `plan`，避免共享快照相互抢写）。
- 首轮 `appended`（归属 task-user），随后 `check` 报 `identical`，二次 `apply` 仍报 `identical`：文件大小 8,523 字节、sha256 `9EF2B506773C7DEDAEAC428575B207801B9BF1B75D3D985CA786AD8F92231D5B` 两次完全一致，幂等成立。
- 关联行数：**12 行**（1 Epic + 4 Feature + 7 Story），只按已映射来源生成，未擅自改覆盖归属、未新增 Story。`task-user.story.home-tile-framing`（71163549）只覆盖 `frontend--field-home`，故不出现在本后端 SPEC 关联区，符合「一份规格只列实际关联项」。
- 正文与围栏保真：改动后文件首 4,972 字节与改动前逐字节相同；`git diff --numstat` 为 **19 added / 0 removed**，唯一 hunk `@@ -75,3 +75,22 @@` 位于文末；Markdown 代码围栏计数 0 → 0。原业务正文、Requirement、Scenario、`## 边界与依赖` 均未改动。

### 8.3 边界与保留

- 共享前端规格（`frontend--field-home`、`frontend--field-task`、`frontend--field-task-detail`）的关联区由 audit 代理负责，本模块未触碰。
- 未决业务问题原样保留：Q-44（主页时间优先级排序，保留在 `task-user.story.my-tasks-top-ten`）、Q-62（审核后变更与再次提交，保留在 `task-user.story.write-with-task-review`）；本阶段只补链接与关联区，未改任何业务取值或验收结论。
- 本阶段修改 `modules/task-user/remote.json`、`modules/task-user/review.md` 与 `specs/backend--task-user/spec.md`（仅文末关联区）；`draft.json` 未改，无 Git 提交。