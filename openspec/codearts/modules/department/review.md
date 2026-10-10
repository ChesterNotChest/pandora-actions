# 部门模块（department）草稿审查说明

- 模块键：`department`｜模块名：部门｜责任人（DSH 代理）：`a5efd025-1925-488e-93d0-2ec1a1d3fa0b`
- 主规格：`openspec/specs/backend--department/spec.md`
- 关联前端规格：`frontend--admin-organization`（组织架构页，只见部门分段；页面规格自身标注「未实施页面」，故本模块行为一律从规格 Requirement 读取，不以实现或原型猜业务）
- 阶段：第一阶段草稿（仅 `draft.json` 与本文），未执行任何远端写操作
- 产物：`openspec/codearts/modules/department/draft.json`、`openspec/codearts/modules/department/review.md`
- 规模：1 个 Epic、3 个 Feature、4 个 Story
- 文件所有权：仅本模块目录；未修改共享 SPEC / README / 脚本，未 Git 暂存、提交或切换分支，未改认证，未新开子代理

## 一、Requirement 到 Story 覆盖

### backend--department（3 / 3，全部 Requirement 至少覆盖一次）

| # | Requirement（精确名） | 覆盖 Story | 场景是否被验收涵盖 |
|---|---|---|---|
| 1 | 部门记录标识名称与负责人 | department.story.record-fields | 是（「部门有负责人」→ 记录含标识、名称、负责人；「负责人引用有效用户」→ 无效负责人拒绝写入且已有记录不变） |
| 2 | 创始人创立部门并任命负责人 | department.story.create-and-appoint | 是（「创始人创立部门」→ 部门存在且被任命者成为负责人；访问判定引用 role-permission 部门配置） |
| 3 | 部门老总只能修改自己负责的部门 | department.story.create-and-appoint（创建边界）、department.story.head-edit-scope（修改范围） | 是（「上级委派」→ 老总创建被拦截；「老总修改本部门」→ 放行；「老总修改其他部门」→ 拦截；`crt:edit:dept` 按负责人判定、不新增创建者列、`edit` 合并不取消边界） |

说明：Requirement 3 同一条含创建边界与修改范围两类可验收行为，故由两个 Story 共同覆盖 —— 创建边界与「创始人创立部门并任命负责人」的创建行为同源，修改范围单独成 Story。未为部门 id、部门名、负责人 id 逐字段拆 Story。

### frontend--admin-organization（1 / 1，跨模块分段）

| Requirement（精确名） | 覆盖 Story | 分段说明 |
|---|---|---|
| 组织架构以树形结构呈现 | department.story.org-tree-dept-segment | 该 Requirement 的验收由 user、department、team、user-department、user-team 分段共同完成。本模块只负责部门分段：部门节点用部门名与负责人事实；团队归属使用 team 模块的推导结果（团队不持部门字段），不出现部门硬包含团队；组织树的人员与其它分段不在本 Story 声称已覆盖 |

## 二、相关页面行为归属

| 页面行为 | 归属 | 理由 |
|---|---|---|
| 管理端组织架构页的部门节点（部门名、负责人） | 本模块（department.story.org-tree-dept-segment） | 页面呈现的正是部门表的标识、名称与负责人事实 |
| 管理端组织架构页的部门创立与负责人任命操作入口 | 本模块（department.story.create-and-appoint） | 页面行为与后端「管理员或创始人创立部门并任命负责人」是同一需求的前后端两面 |
| 管理端组织架构页的团队节点与团队部门归属推导 | team | 团队实体、负责人与部门推导由 team 规格承载 |
| 管理端组织架构页的部门成员展开 | user-department | 多对多归属由关系表承载，部门记录不加成员列 |
| 管理端组织架构页的团队成员展开 | user-team | 同上，成员关系归用户—团队关系模块 |
| 组织树的人员事实与职位显示 | user | 人员字段与职位取值归用户模块 |
| 组织页公共外壳、树容器公共呈现与公共布局规范 | common | 跨页面公共体验，不随部门分段重复归属；本模块只负责部门分段的事实与行为 |
| 部门访问判定与权限矩阵（含 `crt:edit:dept`、`mng:edit:dept` 的准则定义） | role-permission | 本模块只提供负责人事实并引用判定结果，不另建权限 Story |
| 管理端首页「部门数」等统计的指标与口径 | 管理端首页相关模块（边界见 Q-45），不属本模块 | 本模块只提供部门的存储事实与逻辑删除状态 |

## 三、依赖（跨表协作，按模块 key 引用）

| 依赖模块 | 依赖点 |
|---|---|
| role-permission | 部门资源（`dept`）的 `view` / `edit` 配置；`crt` 判据取部门负责人；`edit` 覆盖新增与修改且删除为逻辑删除；创建边界不由合并的 `edit` 派生 |
| user | 部门负责人 id 必须对应一名存在的用户；组织树中的人员事实 |
| user-department | 部门成员事实；团队部门归属推导的一端；部门老总修改范围判定中「成员不算资源本身关联人」需要成员关系加以区分 |
| team | 组织树中团队节点与其部门归属使用 team 模块按负责人推导的结果；团队不持部门字段，部门不硬包含团队 |
| common | 全局逻辑删除口径（`backend--data-model-common`）与组织页公共外壳、公共呈现规范；本模块不重复建立公共能力 Story |

说明：`department.story.record-fields` 只依赖 user；`department.story.create-and-appoint` 依赖 role-permission 与 user；`department.story.head-edit-scope` 依赖 role-permission 与 user-department；`department.story.org-tree-dept-segment` 依赖 team、user-department、user 与 common。

## 四、未决问题（原样保留，未擅自定值）

| 问题 | 保留位置 | 草稿中明确未定的内容 |
|---|---|---|
| Q-47 团队负责人的任命前提 | 模块级 `pending_questions`；department.story.org-tree-dept-segment | 被任命的团队负责人是否必须先是本人所负责部门的成员未决；不得据此在部门记录或组织树中写成正式部门成员约束，也不把实现中「先加入部门」的临时取值当业务要求 |

相关但归属其他模块的问题（仅记录边界，不写入本模块 `pending_questions`，避免重复归属）：

- Q-45「管理端首页展示哪些统计」中的部门数口径 —— 展示归管理端首页相关模块，本模块只提供部门事实。
- Q-56 / Q-58 的界面呈现与格式裁决 —— 涉及员工端日志页、日历与员工端呈现，与部门无关。
- Q-67「公司十大任务设置权限」—— 归 role-permission 与任务范围，本模块不引入部门之外的管理端权限。

无编号的规格边界说明（不是 `QUESTIONS.md` 条目，仅原样保留，不自行编号、不定值）：

- `backend--user-department` 尾部写明「关系移除方式、负责人多部门时的具体展示和未明确的写权限留待后续详细化」；本模块不据此发明部门成员移除入口、负责人多部门展示规则或额外写权限。
- `backend--department` 尾部写明本表遵循 `backend--data-model-common` 的全局逻辑删除要求；本模块不新增物理删除行为，也不在部门上新增创建者列。

## 五、边界（明确不做）

1. 不恢复职称字段、职称枚举、职业序列或晋升通道结构；组织树验收明确不出现职称晋升层级。
2. 不新增或恢复 AI 日志拆解、衍生日志表与任何衍生表；部门模块无相关入口与验收。
3. 不把团队硬含进部门：部门记录不持团队字段，团队归属一律由 team 模块按团队负责人经 user-department 推导。
4. 不在部门记录上增加成员列或单值部门字段；成员归属一律经 user-department 关系表。
5. 不新增创建者字段，部门修改的关联事实是负责人；不把权限矩阵、`crt` 判据或准入判定搬进本模块，全部引用 role-permission。
6. 不为部门 id、部门名、负责人 id 逐字段机械拆 Story；不为补齐层级虚构 Feature 或 Story。
7. 不把 `frontend--admin-organization` 的完整 Requirement 说成已整条覆盖；本模块只声明部门分段，其余分段归对应模块。
8. 本阶段不执行任何远端写操作，不创建 Task，不修改共享 SPEC / README / 脚本，不改认证，不 Git 暂存、提交或切换分支，不新开子代理。
9. 模块独有后端录入、远端模块与需求项创建、`backend--department` 与 `frontend--admin-organization` 关联区链接，待父代理审查通过后在同一会话继续。

## 六、校验结果

- JSON 解析：通过（`Get-Content -Raw -Encoding UTF8 | ConvertFrom-Json`）。
- 结构合规：`schema_version` / `module_key` / `module_name` / `specs` / `dependencies` / `pending_questions` / `epic.features.stories` 齐备；4 个 Story 均含 `key` / `name` / `description` / `acceptance` / `sources` / `dependencies` / `pending_questions`（脚本核对无缺失字段）。
- backend--department 精确覆盖：3 / 3 个 Requirement 名称均出现在某 Story 的 `sources[].requirements` 中，无错名、无漏项。
- frontend--admin-organization 覆盖：1 / 1，且以部门分段形式覆盖，未声称整条完成。
- `sources` 中的 spec 名称（`backend--department`、`frontend--admin-organization`）与 Requirement 精确名均取自现存主规格文件，未使用模板占位、猜测 ID 或引用不存在的 Requirement。
- 场景覆盖核对：backend--department 的 6 个 Scenario 与 frontend--admin-organization 的 1 个 Scenario 均有对应验收条目。
- 待父代理审查：Story 粒度、Feature 划分、Q-47 保留位置、跨模块依赖与组织树分段边界是否需增减。

## 七、远端初始化结果（第二阶段，2026-10-10）

- 执行命令：`python -B openspec/codearts/scripts/codearts_req.py ensure --draft openspec/codearts/modules/department/draft.json --apply`；随后 `python -B openspec/codearts/scripts/codearts_req.py verify --checkpoint openspec/codearts/modules/department/remote.json`。
- 项目：爱与正义的火箭队（`63a38a7675b34b5a8dfec42659837fe6`）。
- 远端模块：`部门`，`module_id = 6020458`（CreateProjectModule，deepth=1，owner = ChesterNotChest / 1667266）。
- 层级与真实 ID：
  - Epic `department.epic` → `71163523`（tracker 5，部门业务表模块）
  - Feature `department.feature.record-and-head` → `71163526`
  - Story `department.story.record-fields` → `71163529`
  - Feature `department.feature.create-and-scope` → `71163532`
  - Story `department.story.create-and-appoint` → `71163535`
  - Story `department.story.head-edit-scope` → `71163539`
  - Feature `department.feature.org-tree-presentation` → `71163541`
  - Story `department.story.org-tree-dept-segment` → `71163544`
- 计数：1 Epic、3 Feature、4 Story，全部归属分类 `部门`；未创建 Task / Bug、未创建或指定迭代、未填写期限、未显式分配受派人。
- verify 核对状态：8 / 8 项 `verified = true`，`problems` 全为空；父子关系与草稿一致（3 个 Feature 的父项为 Epic 71163523；4 个 Story 的父项分别为 71163526 / 71163532 / 71163532 / 71163541）。
- 平台默认值如实记录（非本模块设置）：状态 `新建`、优先级 `中`；`assigned_user` 为 API 默认的当前创建者 `ChesterNotChest`（id 1667266），本模块未主动指定受派人；Story 上出现 CodeArts 默认故事点（`story_point` id 3 / 名称「1」），Epic 与 Feature 为空，草稿未定义故事点。
- 链接：`remote.json` 未包含详情 URL；按用户要求不改 SPEC、不使用详情 URL 样本，故本说明不写未提供的链接，不虚构 URL。详情链接待用户样本后再串行维护关联区。
- 本阶段文件所有权：仅 `remote.json` 与本文；`draft.json` 设计未改，未改任何共享 SPEC / README / 脚本、未改认证、未新开代理、未执行 Git 暂存 / 提交 / 切换分支。
- 边界与未决问题保持不变：第五节边界全部继续有效，Q-47 继续保留在模块级与 `department.story.org-tree-dept-segment`。

## 八、追踪链接与后端 SPEC 关联区（第三阶段，2026-10-10）

- 范围：仅本地追踪链接与 `backend--department` 末尾关联区。未调用 `ensure --apply`，未新建或更新任何 CodeArts 远端对象，未读取凭据、未改配置，未执行 Git 提交，未新开子代理。
- 用真实路由样例（用户从 CodeArts 复制的 Story 71163314 详情 URL）确认 `/projectman/scrum/<project_id>/task/detail/<issue_id>`；样例工作项不属于本模块，本模块 ID 一律取自 `remote.json`，未替换、未伪造。
- 详情链接：对本模块 8 条已 `verified` 条目，用 `importlib` 加载 `openspec/codearts/scripts/codearts_req.py`（以 `sys.modules` 正确注册）后，按 `derive_detail_url(project_id, issue_id)` 构造并逐个通过 `validate_detail_url` 校验，再以 `Checkpoint.record_detail_url(source_key, url)` 落盘。8 / 8 条均写入 `detail_url`、`detail_url_issue_id`、`detail_url_checked_at`（2026-10-10T11:10:37+00:00），checkpoint `updated_at` 同步更新，无手写绕过校验。
  - `department.epic` → 71163523｜`department.feature.record-and-head` → 71163526｜`department.story.record-fields` → 71163529｜`department.feature.create-and-scope` → 71163532｜`department.story.create-and-appoint` → 71163535｜`department.story.head-edit-scope` → 71163539｜`department.feature.org-tree-presentation` → 71163541｜`department.story.org-tree-dept-segment` → 71163544
  - 逐值保留核对：`schema_version` / `module_key` / `project_id` / `modules` 全部相同，`items` 的每个原有键值（真实响应、描述、ID、状态、父子来源）逐一比对一致，仅新增上述三个链接字段与 `updated_at`。
- 后端 SPEC 关联区：执行 `python -B openspec/codearts/audit/assoc_footer.py apply --spec backend--department --owner department --write`，结果为 `appended`（6 行：1 Epic + 2 Feature + 3 Story），仅按已映射来源生成，未改覆盖归属、未新增 Story；`check --spec backend--department` 为 `identical`（failures=0），二次 `apply --write` 仍为 `identical`，SPEC 正文与代码围栏完全不变（关联区之前的前缀逐字节一致，围栏 0 → 0）。
  - 关联行与本 SPEC 的覆盖：Epic 覆盖三条 Requirement；`record-and-head`／`record-fields` 覆盖「部门记录标识名称与负责人」；`create-and-scope`／`create-and-appoint`／`head-edit-scope` 覆盖「创始人创立部门并任命负责人」「部门老总只能修改自己负责的部门」。
  - `department.feature.org-tree-presentation` 与 `department.story.org-tree-dept-segment` 的来源是共享前端 `frontend--admin-organization`，其关联区由 audit 代理串行整合；本模块不碰共享前端 SPEC。
- 本阶段修改文件：`openspec/codearts/modules/department/remote.json`、`openspec/specs/backend--department/spec.md`（仅末尾关联区）、`openspec/codearts/modules/department/review.md`（本记录）。`draft.json` 未改；QUESTIONS.md 与 Q-47 等未决业务问题、第五节边界全部保留不变。