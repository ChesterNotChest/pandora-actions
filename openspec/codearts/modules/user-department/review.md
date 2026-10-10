# 用户—部门关系模块（user-department）草稿审查说明

- 模块键：`user-department`｜模块名：用户—部门关系｜责任人（DSH 代理）：`737cfb88-74d1-4289-894e-972dbb69c3b3`
- 主规格：`openspec/specs/backend--user-department/spec.md`
- 关联前端规格：`openspec/specs/frontend--admin-organization/spec.md`（管理端组织架构页，本模块只见「组织树部门成员归属」分段）
- 业务合同来源：现有已确认 OpenSpec 主规格与 `QUESTIONS.md`；不以实现或原型反推业务（该前端规格自身标注「本次对齐规格，未实施页面」）
- 阶段：第一阶段草稿（仅 `draft.json` 与本文），未执行任何远端写操作
- 产物：`openspec/codearts/modules/user-department/draft.json`、`openspec/codearts/modules/user-department/review.md`
- 规模：1 个 Epic、2 个 Feature、3 个 Story
- 文件所有权：仅本模块目录；未修改共享 SPEC / README / 脚本，未 Git 暂存、提交或切换分支，未改认证，未新开子代理

## 一、Requirement 到 Story 覆盖

### backend--user-department（3 / 3，每条 Requirement 至少覆盖一次）

| # | Requirement（精确名） | 覆盖 Story | 场景是否被验收涵盖 |
|---|---|---|---|
| 1 | 用户部门关系独立持久化 | user-department.story.link-create | 是（「归属的两端」→ 存在独立关系记录，分别含用户 id 与部门 id，用户记录不出现单值部门字段） |
| 2 | 用户与部门的归属为多对多 | user-department.story.link-create | 是（「用户归属多个部门」→ 各自独立记录、互不覆盖；「部门包含多名用户」→ 后续加入不覆盖已有成员关系） |
| 3 | 用户部门关系键与查询 | user-department.story.link-create（重复关联）、user-department.story.link-integrity（关联端不存在）、user-department.story.query-and-tree（双向查询一致） | 是（「重复关联」→ 同一对标识仍只有一条关系；「关联端不存在」→ 拒绝写入、可定位失败信息、已有关系不变；「双向查询一致」→ 按两端查询同一条关系均命中） |

说明：

- Requirement 3 同时含唯一键、两端校验与按端查询三类可验收行为，故由三个 Story 分别承接相应场景，未为「用户 id」「部门 id」逐字段机械拆 Story。
- 前后端相同业务合并同一 Story：`user-department.story.query-and-tree` 的 `sources` 同时引用 `backend--user-department`「用户部门关系键与查询」与 `frontend--admin-organization`「组织架构以树形结构呈现」，不再为组织树单独建只读 Story。

### frontend--admin-organization（1 / 1，跨模块分段）

| Requirement（精确名） | 覆盖 Story | 分段说明 |
|---|---|---|
| 组织架构以树形结构呈现 | user-department.story.query-and-tree | 该 Requirement 的验收由 user、department、team、user-department、user-team 分段共同完成。本模块只负责部门成员归属分段：部门的成员来自本表关系事实（不出现成员列或单值部门字段），人员节点按本表关系显示其所属部门；团队部门归属使用 team 模块按团队负责人经本表推导的结果，本模块不实现推导逻辑，也不声称已覆盖人员、部门实体、团队与团队成员分段 |

场景覆盖合计：`backend--user-department` 6 个 Scenario 与 `frontend--admin-organization` 1 个 Scenario 均有对应验收条目。

| 场景（精确名） | 承接 Story / 验收条目 |
|---|---|
| 归属的两端 | link-create 第 1 条 |
| 用户归属多个部门 | link-create 第 2 条 |
| 部门包含多名用户 | link-create 第 3 条 |
| 重复关联 | link-create 第 4 条 |
| 关联端不存在 | link-integrity 第 1、2 条 |
| 双向查询一致 | query-and-tree 第 1 条 |
| 树形呈现 | query-and-tree 第 3 条 |

## 二、相关页面行为归属

| 页面行为 | 归属 | 理由 |
|---|---|---|
| 管理端组织架构页的部门成员展开（部门 → 成员） | 本模块（user-department.story.query-and-tree） | 成员归属由本表多对多关系事实承载，部门记录不加成员列 |
| 管理端组织架构页的人员所属部门显示（人员 → 部门） | 本模块（user-department.story.query-and-tree） | 人员归属部门由本表按用户端查询得到，同人多部门保留 |
| 管理端组织架构页的部门节点（部门名、负责人） | department | 部门实体标识、名称与负责人归部门模块 |
| 管理端组织架构页的人员字段与职位显示 | user | 用户字段与职位取值归用户模块 |
| 管理端组织架构页的团队节点与团队部门归属推导 | team | 团队实体、负责人与推导逻辑归 team；本表只提供负责人部门关系事实 |
| 管理端组织架构页的团队成员展开 | user-team | 团队成员关系归用户—团队关系模块 |
| 组织页公共外壳、树容器与公共布局规范 | common | 跨页面公共体验，不随本分段重复归属 |

## 三、依赖（跨表协作，按模块 key 引用）

| 依赖模块 | 依赖点 |
|---|---|
| user | 关系记录的用户端必须对应已存在的用户；组织树中的人员事实 |
| department | 关系记录的部门端必须对应已存在的部门；组织树中的部门实体事实 |
| team | 团队部门归属由 team 模块按团队负责人经本表关系推导（推导逻辑归 team，本模块只提供事实）；Q-47 的团队负责人任命前提 |
| role-permission | 写权限在 `backend--user-department` 中未明确、留待后续详细化；本模块不擅自设定权限要求，涉及写授权时引用该模块判定 |
| common | 组织页公共外壳与公共呈现规范；本模块不重复建立公共能力 Story |

说明：`link-create`、`link-integrity` 依赖 user 与 department（两端存在性）；`query-and-tree` 依赖 user、department、team 与 common。本表规格未引用 `backend--data-model-common` 的实体逻辑删除要求（关系移除方式本身留待详细化），故本模块不据此假设逻辑删除或物理删除。

## 四、未决问题（原样保留，未擅自定值）

| 问题 | 保留位置 | 草稿中明确未定的内容 |
|---|---|---|
| Q-47 团队负责人的任命前提 | 模块级 `pending_questions`；user-department.story.link-create、user-department.story.query-and-tree | 被任命的团队负责人是否必须先是本人所负责部门的成员未决；本模块只记录归属关系事实，不把实现中「先把人加入本部门」的临时取值写成正式前提，也不在组织树中写成部门成员约束 |

无编号的规格边界说明（不是 `QUESTIONS.md` 条目，仅原样保留，不自行编号、不定值）：

- `backend--user-department` 尾部写明「关系移除方式、负责人多部门时的具体展示和未明确的写权限留待后续详细化」：本模块不发明成员移除入口或移除语义（规格无「移除」Requirement，故不为其建 Story），不规定负责人多部门在树上的具体展示样式，仅要求提供全部关系事实、不写死为单个部门，也不新增写权限要求。
- Q-20 的「多对多」答复已被规格吸收（用户「所在部门 id」解释为本表），故不作为未决问题列入 `pending_questions`；本模块据此不恢复用户单值 `department_id`。

## 五、边界（明确不做）

1. 不恢复用户表单值 `department_id`，也不在部门记录上增加成员列或单值部门字段；归属一律经本关系表表达。
2. 同人多部门保留：同一用户的全部部门关系原样保留，不覆盖、不挑选、不合并为单个部门。
3. 人员生命周期（录入、变更、离职 `DISABLED`）归 user；部门实体、负责人与任命归 department；本模块不承载这些事实。
4. 团队部门归属推导逻辑归 team（team 读取本表）；本模块只提供按端查询的关系事实，不实现推导、不写入团队部门字段。团队成员归 user-team。
5. 不恢复职称、职称枚举、晋升通道或职业序列；不做 AI 日志拆解、衍生日志表或任何衍生表。
6. 不新增或恢复创建者字段、权限矩阵条目；写权限未明确时不擅自设定，涉及授权引用 role-permission。
7. 不为补齐层级为「用户 id」「部门 id」逐字段机械拆 Feature / Story；不为本表虚构业务表或需求项。
8. 不把 `frontend--admin-organization` 的完整 Requirement 说成已整条覆盖；本模块只声明部门成员归属分段，其余分段归对应模块，公共体验归 common。
9. 本阶段不执行任何远端写操作，不创建 Task，不修改共享 SPEC / README / 脚本，不改认证，不 Git 暂存、提交或切换分支，不新开子代理。
10. 模块独有后端录入、远端模块与需求项创建、`backend--user-department` 与 `frontend--admin-organization` 关联区链接，待父代理审查通过后在同一会话继续。

## 六、校验结果

- JSON 解析：通过（UTF-8 读取后 `ConvertFrom-Json`）。
- 结构合规：`schema_version` / `module_key` / `module_name` / `specs` / `dependencies` / `pending_questions` / `epic.features.stories` 齐备；3 个 Story 均含 `key` / `name` / `description` / `acceptance` / `sources` / `dependencies` / `pending_questions`，Story key 唯一且无缺失字段。
- backend--user-department 精确覆盖：3 / 3 个 Requirement 名称均出现在某 Story 的 `sources[].requirements` 中，无错名、无漏项、无多余引用。
- frontend--admin-organization 覆盖：1 / 1，以部门成员归属分段形式覆盖，未声称整条完成。
- `sources` 中的 spec 名称与 Requirement 精确名均取自现存主规格文件，未使用模板占位、猜测 ID 或引用不存在的 Requirement。
- 场景覆盖核对：backend 6 个 Scenario 与 frontend 1 个 Scenario 均有对应验收条目（见第一节表）。
- `specs` 字段同时列入 `backend--user-department` 与 `frontend--admin-organization`，与同页的 department、team 模块草稿约定一致（user、task 早期草稿仅列 backend 主规格）。

## 七、缺口与待父代理审查

1. Story 粒度：`link-create` 同时承接独立持久化、多对多与重复关联三类已确认行为；`link-integrity` 只承接两端校验；`query-and-tree` 合并按端查询与前端组织树分段。是否需再拆，请父代理裁定。
2. Feature 划分：2 个 Feature（建立与约束 / 查询与呈现）是否过粗，或是否应把「供 team 推导引用」单列。
3. Q-47 保留位置：模块级与两个 Story；是否需与 team、department 模块的 Q-47 条目对齐。
4. 组织树分段边界：本模块声称「部门成员归属分段」，与 department 的「部门节点与负责人分段」、team 的「团队节点与推导分段」、user-team 的成员分段是否存在重叠或空档。
5. 依赖项 `role-permission`、`common` 仅为「写权限待详细化」与「组织页公共呈现」的引用；是否需要在模块级 `dependencies` 中保留，请父代理确认。
6. 远端录入已按授权执行（见第八节）；`backend--user-department` 与 `frontend--admin-organization` 的 SPEC 关联区链接仍未写入，待真实详情链接样本与串行整合步骤。

## 八、真实初始化记录（本地已授权执行）

- 执行命令（本地，无远端写以外副作用）：
  - `python -B openspec/codearts/scripts/codearts_req.py ensure --draft openspec/codearts/modules/user-department/draft.json --apply` → 退出码 0
  - `python -B openspec/codearts/scripts/codearts_req.py verify --checkpoint openspec/codearts/modules/user-department/remote.json` → 退出码 0
- 项目：爱与正义的火箭队（`63a38a7675b34b5a8dfec42659837fe6`），无跨项目写入。
- 模块分类：`用户-部门关系`，`module_id = 6020462`（Epic 直属模块，deepth=1）。
- 层级与计数（Epic > Feature > Story，本模块分类下）：

| 层级 | 计数 | 远端 ID |
|---|---|---|
| Epic | 1 | 71163556（用户—部门关系业务表模块） |
| Feature | 2 | 71163559（多对多归属关系的建立与约束）、71163564（归属事实的按端查询与组织树呈现） |
| Story | 3 | 71163560（link-create）、71163562（link-integrity）、71163567（query-and-tree） |

- 父级关系：两个 Feature 的父为 Epic 71163556；三个 Story 分别挂在 71163559（前两条）与 71163564 之下。
- 未创建 Task / Bug，未设置迭代、起止期限、故事点或工时；未显式指定受派人。远端返回的 `assigned_user` 与 `creator` 均为 API 默认的当前创建者 `ChesterNotChest`（user_num_id 1667266）——如实报告，本模块未做人工指派。
- 状态与优先级：全部为「新建」与「中」，系管理默认值，不代表产品业务枚举或最终排期。
- 平台回填字段：三个 Story 远端返回 `story_point = "1"`（id 3），为 CodeArts 建单默认，draft 未要求、本模块未指定。
- verify 结果：6 / 6 个 items（Epic 1 + Feature 2 + Story 3）`verified = true`、`problems` 为空；ensure 阶段 module 与全部 items 状态均为 `verified`，无 `unknown_outcome` / `conflict` / `created_unverified`。
- 产物：`openspec/codearts/modules/user-department/remote.json`（脚本生成）与本文；未修改 `draft.json`、共享 SPEC / README / 脚本、认证，未 Git 暂存、提交或切换分支，未新开子代理。
- 详情链接：本批 `remote.json` 均未记录 `detail_url`（与其他模块一致，检索无该字段）；真实详情链接待用户样本/父代理串行整合时写入 SPEC 关联区，不以猜测 URL 冒充有效关联。
  （该条为第八阶段当时的真实状态；已由第九节阶段执行取代。）

## 九、追踪链接与 SPEC 关联阶段记录（本地执行，未调用远端写）

- 路由依据：用户提供真实 Story 详情 URL 样本 `https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163314`；CLI 支持与 audit 助手已审查 `/task/detail/` 路由及严格项目 + ID 校验后，本模块才据此生成链接，未自行猜测路由。
- `detail_url` 记录方式：`importlib` 加载 `openspec/codearts/scripts/codearts_req.py`（加载前将模块注册进 `sys.modules`），用 `Checkpoint` 读取 `remote.json`，对每条真实 `issue_id` 调 `derive_detail_url(project_id, issue_id)` 生成链接，再经 `Checkpoint.record_detail_url(source_key, url)` 落盘；未手写 JSON、未绕过 `validate_detail_url` 校验。
- URL 项数量：**6 / 6** 已 `verified` 条目（Epic 1、Feature 2、Story 3）全部补齐 `detail_url` + `detail_url_issue_id` + `detail_url_checked_at`。

| source_key | issue_id | detail_url |
|---|---|---|
| user-department.epic | 71163556 | /task/detail/71163556 |
| user-department.feature.membership | 71163559 | /task/detail/71163559 |
| user-department.story.link-create | 71163560 | /task/detail/71163560 |
| user-department.story.link-integrity | 71163562 | /task/detail/71163562 |
| user-department.feature.facts | 71163564 | /task/detail/71163564 |
| user-department.story.query-and-tree | 71163567 | /task/detail/71163567 |

- 校验与保留：全部 URL 精确匹配 `/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/<完整 issue_id>`（官方控制台主机、无端口/片段/凭据参数）；写入前后逐值比对 `state` / `issue_id` / `tracker_id` / `name` / `parent_source_key` / `module_remote_name` / `expected_description` / `response` / `intent` / `intent_at` / `problems` / `created_at` / `verified_at` 一致，条目键集合恰为原 14 键 + 3 个 `detail_url` 字段；仅 `updated_at` 随落盘更新。
- SPEC 关联区：`python -B openspec/codearts/audit/assoc_footer.py apply --spec backend--user-department --owner user-department --write` → `appended`（**6 行**，归属 user-department），failures=0；未运行 `plan`（避免共享快照相互抢写）。
- SPEC 关联行数量：**6 行** = Epic 1 + Feature 2 + Story 3，仅按 `draft.json` 已映射来源生成，未改覆盖归属、未新增或改名 Story。
- 幂等检查：`check` → `identical`（行 6，failures=0）；二次 `apply --write` → `identical`（failures=0）；两次操作前后 SPEC 文件 SHA256 不变（`0480F369…71C4`）。
- 正文完整性：原正文 1213 字符为新增内容前缀（`prefix_intact=True`），代码围栏 0 → 0，`## CodeArts 关联` 标题 1 处；业务正文、QUESTIONS 引用与未决内容未被改动。
- 共享前端 `frontend--admin-organization` 关联区由 audit 串行负责，本次未触碰；`draft.json`、共享脚本、认证、Git 均未改动，未新开子代理。
- 本阶段未调用 `ensure --apply`，未新建或更新任何 CodeArts 远端对象，未读取凭据或修改配置。
- 未决业务问题仍原状保留：Q-47（团队负责人任命前提）及无编号边界（关系移除方式、负责人多部门时的具体展示、未明确的写权限），未因链接录入而定值。
- 本阶段产物：`openspec/codearts/modules/user-department/remote.json`（仅补 3 个 URL 字段与 `updated_at`）、`openspec/specs/backend--user-department/spec.md`（仅追加关联区）、本文。