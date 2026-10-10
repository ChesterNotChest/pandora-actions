# 用户—团队关系（user-team）模块草稿审查

- 模块键：`user-team`｜模块名：用户—团队关系｜责任人（DSH 代理）：`3ed3aa3f-7611-4be0-a0fe-39fffcba1d59`
- 主规格：`openspec/specs/backend--user-team/spec.md`（全部 Requirement）
- 关联前端规格：`openspec/specs/frontend--admin-organization/spec.md`（仅组织树「团队成员归属」部分）
- 阶段：第一阶段草稿（仅 `draft.json` 与本文），未执行任何远端写操作，未修改共享 SPEC／README／脚本，未 Git 暂存、提交或切换分支，未新开子代理
- 产物：`openspec/codearts/modules/user-team/draft.json`、`openspec/codearts/modules/user-team/review.md`
- 规模：1 个 Epic、3 个 Feature、3 个 Story

## 一、结构与收敛说明

| Feature（能力） | Story | 性质 |
|---|---|---|
| `user-team.feature.membership` 团队成员归属记录与多对多 | `user-team.story.membership-write` | 归属表达：两端标识、多对多、不覆盖、不替代负责人 |
| `user-team.feature.lead-add` 团队负责人加入本团队人员 | `user-team.story.lead-add-member` | 本级写入能力与权限引用 |
| `user-team.feature.key-query` 关系键、双向查询与组织树成员归属 | `user-team.story.key-query-tree` | 唯一键、两端校验、双向查询；同一事实的组织树呈现（前后端联合 sources） |

收敛依据：

1. `backend--user-team` 的「用户团队关系独立持久化」与「用户与团队的归属为多对多」同属**归属记录如何表达**这一项能力，合并进 `membership-write`；不为用户 id、团队 id 两个字段各拆 Story，也不为多对多另立 Feature。
2. 「团队负责人将人员加入本团队」是独立写能力，单列 Feature／Story，承载本级范围约束与 `role-permission` 团队增改配置引用。
3. 「用户团队关系键与查询」与 `frontend--admin-organization` 的「组织架构以树形结构呈现」属**同一业务行为**（同一成员归属事实的读取与呈现）：按任一端查询的结果即组织树团队成员归属的数据来源，故联合 `sources` 录一条 Story，前后端不再各建一条。
4. Feature 按能力合并，3 个 Feature 均非字段级；无「每字段一 Feature」「每字段一 Story」。

## 二、Requirement 到 Story 覆盖

### backend--user-team（4 / 4 条 Requirement 均覆盖）

| # | Requirement（精确名） | 覆盖 Story | 场景是否被验收涵盖 |
|---|---|---|---|
| 1 | 用户团队关系独立持久化 | `user-team.story.membership-write` | 是（「成员归属的两端」：关系同时含用户 id 与团队 id） |
| 2 | 用户与团队的归属为多对多 | `user-team.story.membership-write` | 是（两个场景：用户多团队各自独立记录；团队多成员且已有成员关系不被覆盖） |
| 3 | 团队负责人将人员加入本团队 | `user-team.story.lead-add-member` | 是（两个场景：负责人加入后该人员归属；为其他负责人团队添加成员被本级拦截） |
| 4 | 用户团队关系键与查询 | `user-team.story.key-query-tree` | 是（三个场景：重复提交仍一条；任一端不存在返回可定位失败且不改变已有关系；双向查询结果一致） |

覆盖结论：`backend--user-team` 全部 **4/4** 条 Requirement 进入某 Story 的 `sources[].requirements`，`uncovered=<none>`、`phantom=<none>`；每条 Requirement 的全部 Scenario 均有对应验收条，无场景减少。

### frontend--admin-organization（本模块承担部分）

| Requirement（精确名） | 覆盖 Story | 覆盖范围 |
|---|---|---|
| 组织架构以树形结构呈现 | `user-team.story.key-query-tree` | 仅「团队成员归属」落点：树中团队成员的归属事实引用本关系表按团队或按用户查询的结果；树形呈现场景由该 Story 的验收条承接 |

归属说明：该规格为**一页一规格**的共享页面规格，可关联多个模块的需求项。其中部门节点与部门成员关系归 `department`／`user-department`，团队节点、负责人与部门推导归 `team`，树的公共布局与呈现规范归 `common`；本模块只承接团队成员归属，不重复建 Story、不重复公共体验，也不声明整份页面的独有归属。

## 三、相关页面行为归属

| 页面行为 | 归属 | 理由 |
|---|---|---|
| 组织架构树中团队成员的归属事实（按团队或按用户读取成员关系） | 本模块 `user-team.story.key-query-tree` | 呈现的对象是本关系表的成员归属事实，与查询合同同源 |
| 组织树的树形容器、节点展开与公共视觉规范 | common | 跨页面／跨模块公共呈现，不随成员 Story 重复归属 |
| 部门节点、部门成员关系 | department、user-department | 各自表合同承载，本模块不重复 |
| 团队节点、团队负责人与团队部门归属推导 | team | 团队实体与推导事实由团队表规格负责 |
| 团队成员写入的权限判定实现（`team` 增改配置、本级范围判定） | role-permission | 本模块只引用判定结果与团队负责人事实，不另建权限 Story |
| 团队负责人的任命、团队创建 | team | 本模块不承载团队记录的创建与任命 |

## 四、依赖（跨表协作，按模块 key 引用）

| 依赖模块 | 依赖点 |
|---|---|
| role-permission | 团队增改配置用于成员写入放行与拦截；本级范围判定所需的团队负责人事实 |
| team | 团队记录与负责人事实（成员关系不写入、不替代负责人字段）；团队部门归属推导 |
| user | 关系用户端指向已存在的用户记录；用户生命周期归 user 模块 |

说明：`user-team.story.membership-write` 依赖 `user`、`team` 用于两端存在性；`lead-add-member` 另依赖 `role-permission`；`key-query-tree` 依赖 `user`、`team` 提供两端与团队事实。模块级 `dependencies` 取三者合集。`pending_questions` 仅 `Q-47`。

## 五、未决问题（原样保留，未擅自定值）

| 问题 | 保留位置 | 草稿中明确未定的内容 |
|---|---|---|
| Q-47 团队负责人的任命前提 | 模块级 `pending_questions`；`user-team.story.lead-add-member` | 被任命的团队负责人是否必须先是本部门成员未定；本轮只落实「使用团队负责人事实 + 本级范围拦截」，不把实现中「先把人加入部门再任命」的暂定取值写成正式约束，也不据此收紧成员写入验收 |

未采纳的相关问题（归属其他模块，仅记录边界）：

- Q-42「登录与凭据形式」——成员写入的人员身份来自 user 模块与认证结果，具体凭据与令牌机制不在本模块。
- Q-45「管理端首页展示哪些统计」中的团队数口径——展示归管理端首页范围，本模块只提供团队与成员事实。

规格已声明但不属台账条目的边界（不新增问题编号）：`backend--user-team` 末尾明确「未指定的关系移除方式不补写」，故本模块不建成员移除 Story，也不规定级联删除方式；用户与团队实体的逻辑删除各自见 `backend--user`、`backend--team`。

## 六、边界（明确不做）

1. 不恢复职称、职称枚举或晋升通道结构；本模块任何 Story 均不引入职称字段或晋升层级。
2. 不新增 AI 日志拆解、成员画像或任何衍生表；成员关系只保存用户端与团队端引用。
3. 不把团队负责人字段当作成员记录，也不为每位负责人自动生成成员关系；负责人事实由 team 模块承载。
4. 不以单值团队字段表达归属，不限制同一用户的团队数量。
5. 不规定未指定的关系移除方式、级联删除与历史成员留痕。
6. 不建权限矩阵或资源后缀 Story，`team` 增改配置、本级判定与准入全部引用 role-permission。
7. 不承载团队创建与负责人任命（team 模块），不承载部门成员关系（user-department），不承载组织树公共布局（common）。
8. 不创建 Task；本阶段不执行任何远端写操作，不修改共享 SPEC／README／脚本，不 Git 暂存、提交或切换分支，不新开子代理。

## 七、校验结果

- JSON 解析：通过（UTF-8 读取后由 PowerShell `ConvertFrom-Json` 校验，`schema_version=1`）。
- 结构合规：`schema_version` / `module_key` / `module_name` / `specs` / `dependencies` / `pending_questions` / `epic.features.stories` 齐备；每 Story 含 `key` / `name` / `description` / `acceptance` / `sources` / `dependencies` / `pending_questions`，Story key 唯一且无重复。
- backend--user-team 精确覆盖：4 / 4，无漏项、无错名、无多余引用（脚本比对 `sources[].requirements` 与主规格 `### Requirement:` 标题集合）。
- frontend--admin-organization 精确覆盖：1 / 1（仅本模块承担的 Requirements，精确名取自现存主规格）。
- `sources` 中所有 Requirement 名均来自现存主规格文件，未使用模板占位、猜测 ID 或虚构链接；本阶段无任何远端对象引用。
- 待父代理审查：3 个 Feature／3 个 Story 的粒度是否需再拆（尤其 `membership-write` 合并两条 Requirement）、组织树共享页面的关联条目是否由整合任务串行写入，以及 Q-47 的保留方式。

## 八、真实初始化与核验（第二阶段，已授权）

- 执行：`python -B openspec/codearts/scripts/codearts_req.py ensure --draft openspec/codearts/modules/user-team/draft.json --apply`，随后 `python -B openspec/codearts/scripts/codearts_req.py verify --checkpoint openspec/codearts/modules/user-team/remote.json`
- 项目：爱与正义的火箭队（`63a38a7675b34b5a8dfec42659837fe6`，project_num_id 13650682），未跨项目。
- 写入产物：`remote.json`（`schema_version: 2`，`updated_at` 2026-10-10T10:28:13+00:00）由脚本生成；`draft.json` 未改动。
- 分类模块：远端名 `用户-团队关系`（module_id **6020461**，deepth 1），显示名 `用户—团队关系`，描述含 `backend--user-team, frontend--admin-organization`。
- 层级与数量：**Epic 1 / Feature 3 / Story 3**；未创建 Task、Bug；父子挂载为 Epic → Feature → Story。

| source_key | 层级 | Issue ID | 远端名称 | 父项 |
|---|---|---|---|---|
| `user-team.epic` | Epic (tracker 5) | 71163555 | 用户—团队关系业务表模块 | — |
| `user-team.feature.membership` | Feature (tracker 6) | 71163557 | 团队成员归属记录与多对多 | 71163555 |
| `user-team.story.membership-write` | Story (tracker 7) | 71163561 | 记录团队成员归属与多对多事实 | 71163557 |
| `user-team.feature.lead-add` | Feature (tracker 6) | 71163563 | 团队负责人加入本团队人员 | 71163555 |
| `user-team.story.lead-add-member` | Story (tracker 7) | 71163565 | 团队负责人加入成员并受本级范围约束 | 71163563 |
| `user-team.feature.key-query` | Feature (tracker 6) | 71163566 | 关系键、双向查询与组织树成员归属 | 71163555 |
| `user-team.story.key-query-tree` | Story (tracker 7) | 71163568 | 关系键唯一、双向查询与组织树成员呈现 | 71163566 |

核验结果：`verify` 返回 **7/7 `verified: true`**，逐条 `problems: []`，无 unknown／conflict／API 失败；回读 `remote.json` 的 `module_id`、`issue_id`、`parent_issue`、`module` 与上表一致，无孤儿项、无跨模块挂载，Epic 用 `—` 而 Feature／Story 同名，符合预期。

平台默认值（如实报告，均非本模块显式设置）：

- 状态 `新建`、优先级 `中`、严重程度 `一般`、order 1、`expected_work_hours` 0.0；`iteration` / `domain` 为 null，`begin_time` / `end_time` 为空 —— 未加迭代与期限，与 README 管理默认值一致。
- 受派人：请求未显式指定，API 默认 `assigned_user = ChesterNotChest（id 1667266，卫煜文24301105）`，与 `creator` 相同；如需改派由父代理决定。
- Story 上出现 `story_point = 1（id 3）`，非本模块意图、非显式设置，判定为 CodeArts Story 类型的平台默认取值；如需清空请父代理确认，本模块未擅自清除。

未决与边界保持原状：Q-47 仍只保留在模块级 `pending_questions` 与 `lead-add-member` 的 `pending_questions`，远端描述以「待确认事项（未定值）1. Q-47」原样记录，未定值；`frontend--admin-organization` 的团队组织树分段仍只由 `key-query-tree` 承接，公共树布局归 common，本模块未改动其他模块的页面归属。

未触碰：未修改 `draft.json`、任何 SPEC、README、共享脚本与认证；未 Git 暂存、提交或切换分支；未新开子代理。本轮脚本未持久化需求详情 URL，仅记录可核对的 Issue ID；真实详情链接待按用户样本另行补入，本阶段不写入 draft／SPEC。

## 九、真实详情链接与本 SPEC 关联区（第三阶段，已授权）

- 路由证据：用户提供真实 Story `71163314` 详情 URL，CLI 支持与 audit 助手已确证 `/projectman/scrum/<project_id>/task/detail/<issue_id>` 路由并加严格项目与 ID 校验；本轮**未调用 `ensure --apply`**，未新建/更新任何 CodeArts 远端对象，未读凭据、未改配置。
- 链接回填：以 `importlib` 加载 `openspec/codearts/scripts/codearts_req.py`（`sys.modules` 正确注册），用 `Checkpoint` + `derive_detail_url(project_id, item.issue_id)` 生成链接，再由 `Checkpoint.record_detail_url(source_key, url)` 落盘并记录核对时间；**未手写绕过校验**。

| # | source_key | Issue ID | detail_url（末段一致） | detail_url_checked_at |
|---|---|---|---|---|
| 1 | `user-team.epic` | 71163555 | 一致 | 已记录 |
| 2 | `user-team.feature.membership` | 71163557 | 一致 | 已记录 |
| 3 | `user-team.story.membership-write` | 71163561 | 一致 | 已记录 |
| 4 | `user-team.feature.lead-add` | 71163563 | 一致 | 已记录 |
| 5 | `user-team.story.lead-add-member` | 71163565 | 一致 | 已记录 |
| 6 | `user-team.feature.key-query` | 71163566 | 一致 | 已记录 |
| 7 | `user-team.story.key-query-tree` | 71163568 | 一致 | 已记录 |

- URL 项数量：**7 / 7**（全部 `verified` 条目）；URL 前缀 `https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/<issue_id>`。
- 逐值保留证据：回填前后对每条目除 `detail_url*` 外的全部字段（`response`、`expected_description`、`issue_id`、`state`、`intent`、时间戳等）取规范化哈希比对，`preserved_before_after = true`（7/7）；`updated_at` 更新为 2026-10-10T11:13:26+00:00，另加 `detail_url`、`detail_url_issue_id`、`detail_url_checked_at` 三个字段。
- 本地复核：逐条再次 `validate_detail_url(project_id, issue_id)`，`recheck_bad = []`；未调用远端 API。

SPEC 关联区（`openspec/specs/backend--user-team/spec.md` 末尾）：

- 命令：`python -B openspec/codearts/audit/assoc_footer.py apply --spec backend--user-team --owner user-team --write`（**未运行 `plan`**，避免共享快照抢写）。
- 生成行数：**7 行**（Epic 1、Feature 3、Story 3），仅按已映射来源生成，未改覆盖归属、未新 Story；表头为「模块 / 层级 / CodeArts 链接 / 本 SPEC 覆盖范围」，链接文字含真实 ID 与标题。
- 幂等：首次 `apply --write` → `appended`（failures=0）；随后 `check` → `identical`（failures=0）；二次 `apply --write` → `identical`（failures=0），字节不再变化。
- 正文完整性：写入前 `spec.md` 无关联区、sha256 `7167530d…0ab5`；写入后 sha256 `c6975d62…955b`，原正文为其前缀（`body_prefix_preserved = true`）；该规格围栏代码块写入前后均为 0 个，工具 `code_fence_spans` 比对一致，未改动任何正文与代码围栏。
- 共享文件未动：`audit/assoc-plan.json`、`audit/assoc-plan.md` 的 mtime 仍为 18:52:07（非本模块写入）；共享 frontend 关联区归 audit，本模块未触碰。

本轮修改文件：`openspec/codearts/modules/user-team/remote.json`（仅补 `detail_url` 等三字段与 `updated_at`）、`openspec/codearts/modules/user-team/review.md`（本节）、`openspec/specs/backend--user-team/spec.md`（末尾追加关联区）。`draft.json` mtime 仍为 17:53:48，未改；未 Git 提交，未新开子代理。

未决业务问题保持原状：Q-47 未定值仍保留在模块级与 `lead-add-member`；「未指定的关系移除方式不补写」仍为规格边界；组织树团队分段归属不变。