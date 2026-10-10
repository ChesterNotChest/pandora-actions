# 职位—权限实体关系模块（role-permission）草稿审查说明

- 模块键：`role-permission`｜模块名：职位—权限实体关系｜责任人（DSH 代理）：`3e9d8cbc-38a4-4867-b508-eb3453a1a6a2`
- 后端主规格：`openspec/specs/backend--role-permission/spec.md`
- 相关前端主规格：`openspec/specs/frontend--admin-shell/spec.md`（本模块完整承载其「管理端登录须具备职位准入资格」一条的前后端；布局与导航两条归 common）
- 未决问题来源：`QUESTIONS.md`（Q-42 登录与凭据形式、Q-67 公司十大任务设置权限）
- 阶段：第一阶段草稿（仅 `draft.json` 与本文），未执行任何远端写操作
- 产物：`openspec/codearts/modules/role-permission/draft.json`、`openspec/codearts/modules/role-permission/review.md`
- 规模：1 个 Epic、3 个 Feature、9 个 Story
- 文件所有权：仅本模块目录；未修改共享 SPEC / README / 脚本，未 Git 暂存、提交或切换分支，未改认证，未新开子代理

## 一、Requirement 到 Story 覆盖

### backend--role-permission（15 / 15，全部 Requirement 至少覆盖一次）

| # | Requirement（精确名） | 覆盖 Story | 场景是否被验收涵盖 |
|---|---|---|---|
| 1 | 职位权限关系记录两端名称 | role-permission.story.entity-triple | 是（「配置记录可解释」→ 读取时含职位名与权限实体名两端并可确定准则；「矩阵格展开为关系记录」→ 「管理员、mng:view:user」，且不另建矩阵表、权威来源不是另一套常量规则） |
| 2 | 权限实体由三段组成 | role-permission.story.entity-triple | 是（「解析一条权限实体」→ `hie:edit:task` 分解为准则/操作/资源） |
| 3 | 放行准则的语义 | role-permission.story.entity-triple | 是（五种前缀语义写入取值集合；「拦截准则」→ `stp` 一律拒绝；「资源本身关联人准则」→ `crt` 只比较任务创建者、部门与团队负责人） |
| 4 | 操作类别只有查看与增改 | role-permission.story.entity-triple | 是（中缀取 `view`/`edit`；「删除是逻辑删除」→ 标记已删除而非移除） |
| 5 | 资源后缀覆盖七类资源 | role-permission.story.entity-triple | 是（「后缀取值」→ 后缀为 user/task/dept/team/jrnl/airp/goal 之一） |
| 6 | 无下级时「自己或下级」退化为「自己」 | role-permission.story.subordinate-hierarchy | 是（「员工行的退化」→ 无下级员工 `hie` 结果与 `slf` 相同） |
| 7 | 权限配置以职位与权限实体的对应关系存储 | role-permission.story.config-storage | 是（「权限来源唯一」→ 结论来自对应关系而非代码分支） |
| 8 | 权限矩阵决定放行结果 | role-permission.story.authority-matrix | 是（「权限配置保留权威矩阵」→ 五行逐格一致且简称映射正确；「员工修改他人创建的任务」→ 拦截；「管理端可增改部门」→ 放行；「员工不能增改团队」→ 按团队增改拦截） |
| 9 | 同一职位资源操作只对应一个准则 | role-permission.story.config-storage | 是（「重复配置」→ 保持一条关系、结果不变；「冲突配置」→ 写入失败且既有配置不被覆盖；验收并明确判定不依记录顺序） |
| 10 | 权限判定使用调用模块提供的资源事实 | role-permission.story.decision-facts | 是（「任务关联参与本人判定」→ `slf` 成立、`crt` 仍只看创建者；「部门老总修改本部门」→ 按负责人满足 `crt:edit:dept` 且不授予创建能力；并涵盖部门创建/团队组织/日志当天写入的业务前提不被合并 `edit` 绕过、目标归属取创建者） |
| 11 | 下级依职位层级判定 | role-permission.story.subordinate-hierarchy | 是（「职位较低且不在同一团队」→ 仍为下级；「同级不算下级」→ 管理员与创始人互不为下级；并明确组织归属不替代职位比较） |
| 12 | 用户权限不约束系统报告生成 | role-permission.story.system-report-exemption | 是（「系统自动生成」→ 调用主体为系统，不受日志提交者拦截配置阻止；「用户直接增改」→ 按 `airp` 增改拦截；验收并核对五行 `airp` 增改均为拦截） |
| 13 | 任务审核资格独立核验上级关系 | role-permission.story.audit-qualification | 是（「队长审核员工任务」→ 严格较高职位放行；「关联上级但操作者同级」→ 拒绝且关联事实不改变结论；「管理员审核创始人任务」→ 同级拒绝、不以完全放行绕过；并涵盖本人/下级拒绝、负责人等身份不自动授予资格、审核不授予一般编辑） |
| 14 | 管理端登录时执行职位准入校验 | role-permission.story.admin-login-access | 是（「允许三个职位」「正确凭据仍被拒绝」「绕过前端不能绕过准入」「员工端及权限保留」四条均有对应验收，并以同一 Story 联合前端来源） |
| 15 | 日志条资源停用但保留历史数据 | role-permission.story.jrpc-retired | 是（「历史资源不能恢复业务入口」→ 不重新暴露为活动增改资源、不删除历史记录；验收并涵盖历史日志仍受 backend--journal 日期限制、管理员也不能绕过） |

说明：Requirement 1–5 是同一套「三段语义与取值集合」的组成规则，合并为一个 Story，未按 `mng`/`hie`/`slf`/`crt`/`stp` 或七类资源逐字段机械拆分；Requirement 6 与 11 同属下级判定能力，合并为一个 Story，未为「管理员=创始人」「无下级退化」等分支单独建 Story。

### frontend--admin-shell（分段覆盖 1 / 3）

| Requirement（精确名） | 覆盖 Story | 分段说明 |
|---|---|---|
| 管理端登录须具备职位准入资格 | role-permission.story.admin-login-access | 本模块**整条完整承载**该 Requirement 的前后端行为（后端职位准入校验 + 前端使用后端准入结果、提示无资格、不把拒绝当成功、不只靠隐藏导航/按钮）。后端来源与前端来源放在同一 Story 的 `sources`，不在两个 Story 重复该行为 |
| 管理端采用左侧导航加右侧工作区 | 不属本模块（common） | 跨页面公共外壳与布局，按实际职责归公共能力，本模块不重复建立公共体验 Story |
| 导航按业务闭环组织 | 不属本模块（common） | 同上 |

## 二、相关页面行为归属

| 页面行为 | 归属 | 理由 |
|---|---|---|
| 管理端登录入口的职位准入拒绝结果与「没有管理端登录资格」提示 | 本模块（role-permission.story.admin-login-access） | 与后端「管理端登录时执行职位准入校验」是同一需求的前后端两面，故联合来源放同一 Story |
| 管理端左侧导航、右侧工作区布局与导航分组 | common | 跨页面公共体验，不随权限模块重复归属 |
| 权限矩阵对各业务页面的放行/拦截结果（任务、日志、用户、部门、团队、目标、AI 报告） | 本模块提供判定事实与准则；具体页面操作行为归各自模块 | 本模块只承载「职位 × 资源 × 操作」配置与判定，不重复创建各业务表具体操作 Story |
| 人员管理页的录入、变更、离职与职位取值呈现 | user | 页面行为与用户表字段、职位集合同源 |
| 任务页面的完整增删改查、来源判定与审核状态机 | task（审核资格由本模块承载） | 本模块只承载「审核资格严格高于创建者」这一判定，通过/驳回的状态约束与起始层配置归 task |
| 组织页面的部门/团队/成员行为 | department、team、user-department、user-team | 各表自身行为由其模块承载，本模块只提供 `dept`/`team` 的 `crt` 判据口径 |
| 日志页面行为与当天写入的日期约束 | journal | 本模块只引用其范围/日期前提，不重建日志页面 Story |
| AI 报告页面的读取与生成行为 | ai-report | 本模块只承载「系统作为调用主体的豁免」这一边界 |
| 公司十大任务设置的权限 | 暂不建 Story；问题保留在 Q-67 | 规格明确尚未定义设置权限，不从一般任务 `edit` 推断，也不新增 `frontend--admin-task` 来源；其展示机制归 Q-68 与 task 范围 |
| 管理端首页统计（含部门数等口径） | 管理端首页相关模块（边界见 Q-45） | 与本模块权限配置无关，本模块不提供统计口径 |

## 三、依赖（跨表协作，按模块 key 引用）

| 依赖模块 | 依赖点 |
|---|---|
| user | 职位集合与层级「管理员 = 创始人 > 部门老总 > 团队长 > 员工」；管理端准入名单取自该职位事实；不采用客户端声明职位 |
| task | 任务创建者事实、任务审核的待审核状态与起始层配置；任务一般增改配置保持既有值 |
| task-user | `slf`/`hie` 判定所需的关联人事实；审核资格判定中「成为关联人不自动授予资格」 |
| department | 部门负责人作为 `crt:edit:dept` 判据；部门创建/修改的本级范围独立核验，不新增创建者字段 |
| team | 团队负责人作为 `crt` 判据；团队组织操作范围由团队模块独立核验 |
| journal | 日志当天写入的日期前提；历史日志修改的东八区日期限制；jrpc 日志条历史数据停用保留的归属 |
| goal | 目标归属以创建者提供，其增改结果按矩阵的完全放行或拦截准则 |
| ai-report | 系统自动生成/更新报告的调用主体与写入合同 |
| common | 全局逻辑删除口径（`edit` 的删除为逻辑删除）；公共外壳与公共呈现规范 |

说明：Story 级依赖已收敛到各自需要的最小集合，例如 `role-permission.story.entity-triple` 仅依赖 common，`role-permission.story.subordinate-hierarchy` 与 `role-permission.story.admin-login-access` 仅依赖 user。

## 四、未决问题（原样保留，未擅自定值）

| 问题 | 保留位置 | 草稿中明确未定的内容 |
|---|---|---|
| Q-42 登录与凭据形式未规定 | 模块级 `pending_questions`；role-permission.story.admin-login-access | 管理端准入沿用「既有凭据校验」，但登录方式、凭据形式、令牌与接口方案未规定；本 Story 只要求执行职位准入并继续既有其他登录条件，不自行选定鉴权方式、令牌形式或接口，也不引入登录后职位降级 |
| Q-67 公司十大任务设置权限 | 模块级 `pending_questions`；role-permission.story.admin-login-access | 哪些角色可设置公司十大任务未决；管理端准入**不**授予该设置权限，不按一般任务 `edit` 配置推断，不为其新建 Story 或取值 |

相关但归属其他模块的问题（仅记录边界，不写入本模块 `pending_questions`，避免重复归属）：

- Q-62 任务审核后的变更与再次提交 —— 通过后改内容/关联人是否重新审核、驳回后能否再次提交、创建者职位变更或无可用上级账号，均属任务状态机范围；本模块只承载审核资格（严格高于创建者），不定义重新提交或多级审批。
- Q-60 / Q-61 / Q-64 —— 活跃度与工作量、单项任务进度、任务完成率口径，分属 user / task 范围，与本模块判定无关。
- Q-45 管理端首页统计指标 —— 展示归管理端首页相关模块，本模块不提供指标口径。
- Q-47 团队负责人任命前提 —— 属 department / team 范围，本模块只取团队负责人作为 `crt` 判据。

无编号的规格边界说明（不是 `QUESTIONS.md` 条目，仅原样保留，不自行编号、不定值）：

- `backend--role-permission` 尾部写明：10 月 9 日译文表中队长、员工的「任务增改」为自己或下级，而旧主规格为创建者，**差异留给任务负责者处理**；本模块按当前权威矩阵承载，不自行改动，也不把该差异写成本模块验收。
- 该规格同时写明「部门创建与修改的具体边界见 `backend--department`，团队和成员操作范围见 `backend--team`、`backend--user-team`」；本模块只承载判定事实与前提不可绕过，不替这些模块定义本级范围。
- `frontend--admin-shell` 写明「具体如何划分闭环，需求方给出的措辞是『按闭环来组织即可』，即此处留给实现决定」；本模块不规定导航分组内容。

## 五、边界（明确不做）

1. 权限矩阵只作为「职位—权限实体关系」记录的二维表达，**不另建权限矩阵表、不新开矩阵 SPEC，也不以另一套常量规则代替关系配置作为权威来源**（不额外规定所有常量类绝对不存在）；`sources` 只引用现存主规格。
2. **不重建各业务表的具体操作 Story**：任务增删改查、日志读写、部门/团队/成员操作、AI 报告读写等一律不在本模块建 Story，只承载配置、判定与边界。
3. 审核资格归本模块，任务状态归 task：本模块不定义通过/驳回的状态转换、起始层配置、重新提交或多级审批。
4. Q-67 保持待定，不按一般任务 `edit` 推断十大任务设置权限，不为其建 Story。
5. jrpc 停用状态仅保留已确认的历史处理：**不恢复**日志条活动表、活动接口或矩阵列，不物理删除历史数据。
6. 不恢复职称字段或职称枚举、不恢复晋升通道结构、不恢复 AI 日志拆解或任何衍生表；本模块草稿无相关取值与验收。
7. 当前矩阵为权威，**不按尾部旧分工说明自行改动矩阵**；任务增改差异原样留给任务负责者。
8. 不新增创建者字段：部门与团队的 `crt` 判据取负责人；不把 `edit` 合并理解为可绕过部门创建、团队组织或日志当天写入的业务前提。
9. 不改动员工端原有登录行为与资源权限矩阵，不引入登录后职位降级，不自行选定新的鉴权方式、令牌形式或接口方案。
10. `frontend--admin-shell` 只声明「管理端登录须具备职位准入资格」一条为完整承载，未声称布局与导航两条已覆盖；公共呈现一律交 common。
11. 本阶段不执行任何远端写操作，不创建 Task，不修改共享 SPEC / README / 脚本，不改认证，不 Git 暂存、提交或切换分支，不新开子代理。
12. 模块独有后端录入、远端模块与需求项创建，以及 `backend--role-permission`、`frontend--admin-shell` 关联区链接，待父代理审查通过后在同一会话继续。

## 六、校验结果

- JSON 解析：通过（`Get-Content -Raw -Encoding UTF8 | ConvertFrom-Json`）。
- 结构合规：`schema_version` / `module_key` / `module_name` / `specs` / `dependencies` / `pending_questions` / `epic.features.stories` 齐备；9 个 Story 均含 `key` / `name` / `description` / `acceptance` / `sources` / `dependencies` / `pending_questions`。
- backend--role-permission 精确覆盖：15 / 15 个 Requirement 名称均出现在某 Story 的 `sources[].requirements` 中，无错名、无漏项（脚本逐名比对）。
- frontend--admin-shell：以分段形式覆盖 1 条（管理端登录须具备职位准入资格），未声称其余两条已覆盖。
- `sources` 中的 spec 名称（`backend--role-permission`、`frontend--admin-shell`）与 Requirement 精确名均取自现存主规格文件，未使用模板占位、猜测 ID 或引用不存在的 Requirement。
- 场景覆盖核对：backend--role-permission 的 29 个 Scenario 与 frontend--admin-shell「管理端登录须具备职位准入资格」的 3 个 Scenario 均有对应验收条目；admin-shell 其余两条（布局、导航）不在本模块场景范围。
- 联合归属核对：管理端登录准入的前后端行为在同一 Story 内联合 `sources`，未在两个 Story 重复；user 模块已移除 `frontend--admin-shell` 来源，本模块为唯一承载方。
- 待父代理审查：Feature 划分（3 个）、Story 粒度（9 个）、Q-42 / Q-67 的保留位置、跨模块依赖集合与「矩阵关系记录」边界是否需增减。

## 七、真实远端录入结果（第二阶段，已授权执行）

草稿已通过主代理人工验收并授权录入。执行命令与结果：

```powershell
python -B openspec/codearts/scripts/codearts_req.py ensure --draft openspec/codearts/modules/role-permission/draft.json --apply
python -B openspec/codearts/scripts/codearts_req.py verify --checkpoint openspec/codearts/modules/role-permission/remote.json
```

- 目标项目：`63a38a7675b34b5a8dfec42659837fe6`（爱与正义的火箭队），`remote.json` 记录 `project_id` 与之一致；未写入其他项目。
- 模块分类（CodeArts 模块）：**`module_id=6020447`**，远端名 `职位-权限实体关系`（Unicode 破折号 `—` 按脚本官方规则转为 ASCII `-`），`display_name=职位—权限实体关系`，状态 `verified`。
- 层级：严格 Epic > Feature > Story，逐级父项均为 `verified`；未创建 Task / Bug，未设 assignee、迭代、期限，状态为「新建」、优先级为「中」。
- 命名沿用脚本的「来源标识」去重与 checkpoint 恢复，未盲重建；`remote.json` 已由脚本落盘，未手工改动。

| 源 key | 层级 | 远端 ID | 远端名称 | 验证 |
|---|---|---|---|---|
| role-permission.epic | Epic | 71163315 | 职位—权限实体关系业务表模块 | verified |
| role-permission.feature.entity-config | Feature | 71163318 | 权限实体与配置记录 | verified |
| role-permission.story.entity-triple | Story | 71163321 | 权限实体三段与取值集合 | verified |
| role-permission.story.config-storage | Story | 71163324 | 以职位与权限实体对应关系存储且唯一 | verified |
| role-permission.story.jrpc-retired | Story | 71163327 | 日志条资源停用与历史保留 | verified |
| role-permission.feature.matrix-decision | Feature | 71163330 | 权威矩阵与访问判定 | verified |
| role-permission.story.authority-matrix | Story | 71163333 | 权威矩阵决定放行结果 | verified |
| role-permission.story.decision-facts | Story | 71163336 | 权限判定使用调用模块提供的资源事实 | verified |
| role-permission.story.subordinate-hierarchy | Story | 71163340 | 下级依职位层级判定与无下级退化 | verified |
| role-permission.feature.access-boundary | Feature | 71163343 | 审核资格与准入边界 | verified |
| role-permission.story.audit-qualification | Story | 71163346 | 任务审核资格独立核验上级关系 | verified |
| role-permission.story.system-report-exemption | Story | 71163348 | 系统自动报告生成不受用户报告增改拦截 | verified |
| role-permission.story.admin-login-access | Story | 71163351 | 管理端登录职位准入校验与准入结果呈现 | verified |

- 计数核对：Epic 1、Feature 3、Story 9，共 13 项；`tracker_id` 分布 5×1 / 6×3 / 7×9，与草稿层级完全一致。
- 各层验证结果：`ensure` 逐项 `verified`，`verify --checkpoint` 独立回读 13 / 13 全部 `verified`，`problems` 均为空，退出码 0；无 `created_unverified`、无 `conflict`、无 `unknown_outcome`。
- 详情链接：`remote.json` 的 `url` 均未写入 —— 工作项详情 URL 路由仍未确证（cli-evidence §5），脚本拒绝构造；真实 URL 待用户样本确认后由后续环节处理。
- 未决事项保留：Q-42、Q-67 仍保留在草稿与本模块 `pending_questions`，未定值；Q-62 等跨模块边界维持第五节所述归属。
- 本阶段未写任何 SPEC 关联区（真实 URL 待确认），`backend--role-permission` 与 `frontend--admin-shell` 的关联区由后续环节补齐，共享前端页面关联由唯一整合代理串行负责。
- 本阶段仅写 `modules/role-permission/remote.json` 与本文；草稿设计未擅改，未改共享脚本，未做 Git / 认证 / 新子代理 / 无关项目写入。
- 第五节第 11、12 条为第一阶段（草稿期）的当时边界陈述，现第二阶段已按授权完成模块与工作项录入；其余边界继续有效。

## 八、本地追踪链接与后端 SPEC 关联区（第三阶段）

真实详情路由已由用户样本确证（`/projectman/scrum/<project_id>/task/detail/<issue_id>`），CLI 支持与 audit 助手完成路由配置与严格项目/ID 校验。本轮只做本地追踪链接回填与本人后端 SPEC 关联区，**未调用 `ensure --apply`，未新建或更新任何 CodeArts 远端对象，未读凭据/改配置，未 Git 提交，未新开子代理**。

### 8.1 `remote.json` 详情链接回填（13 / 13）

- 方式：`importlib` 加载 `openspec/codearts/scripts/codearts_req.py`（`sys.modules` 正确注册后 `exec_module`），使用 `Checkpoint` 打开本模块 checkpoint，对每条 `verified` 条目调用 `derive_detail_url(project_id, item.issue_id)` 生成链接，再经 `Checkpoint.record_detail_url(source_key, url)` 校验并落盘；**未手写 JSON、未绕过校验**。
- 结果：13 条 `verified` 条目全部写入 `detail_url`，`detail_url_issue_id` 与各自 `issue_id` 精确一致，`detail_url_checked_at` 均为核对时间，链接互不重复。
- 对比证明（回读后逐值比对）：所有非 URL 字段（含 `state` / `issue_id` / `tracker_id` / `parent_source_key` / `module_remote_name` / `expected_description` / `response` / `intent` / `created_at` / `verified_at` / `problems`）**完全不变**；`modules` 段逐字节不变；仅新增三个 URL 字段与 checkpoint 的 `updated_at`。
- 链接前缀统一为 `https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/`，项目 ID 与既有 `project_id` 一致。

| 源 key | issue_id | detail_url 末段 |
|---|---|---|
| role-permission.epic | 71163315 | 71163315 |
| role-permission.feature.entity-config | 71163318 | 71163318 |
| role-permission.story.entity-triple | 71163321 | 71163321 |
| role-permission.story.config-storage | 71163324 | 71163324 |
| role-permission.story.jrpc-retired | 71163327 | 71163327 |
| role-permission.feature.matrix-decision | 71163330 | 71163330 |
| role-permission.story.authority-matrix | 71163333 | 71163333 |
| role-permission.story.decision-facts | 71163336 | 71163336 |
| role-permission.story.subordinate-hierarchy | 71163340 | 71163340 |
| role-permission.feature.access-boundary | 71163343 | 71163343 |
| role-permission.story.audit-qualification | 71163346 | 71163346 |
| role-permission.story.system-report-exemption | 71163348 | 71163348 |
| role-permission.story.admin-login-access | 71163351 | 71163351 |

### 8.2 `backend--role-permission` 末尾关联区

```powershell
python -B openspec/codearts/audit/assoc_footer.py apply --spec backend--role-permission --owner role-permission --write
python -B openspec/codearts/audit/assoc_footer.py check --spec backend--role-permission
python -B openspec/codearts/audit/assoc_footer.py apply --spec backend--role-permission --owner role-permission --write
```

- 写入前：`check` 为 `absent`（行 13，归属 role-permission），SPEC 无 `## CodeArts 关联`。
- 第一次 `apply --write`：`appended`（行 13，归属 role-permission），共 **13 行**（Epic 1 + Feature 3 + Story 9），每行链接均为本轮真实 `detail_url`，覆盖范围仅列 `backend--role-permission` 的 Requirement；未新增 Story、未改覆盖归属。
- `check` 复检：`identical`（行 13），`failures=0`。
- 第二次 `apply --write`（幂等）：`identical`，退出码 0，SPEC 字节级不变（写后 SHA256 `19AFAA580F106131FFEC1B7A24F9B47F69A24ADB064C888FD43E862B711625B5` 两次相同）。
- 原正文完整性：写入后文件正文前缀与写入前原文件**完全一致**（`StartsWith` 为真），原有代码围栏计数 0 → 0，未改动任何业务正文、Requirement 或场景。
- 共享前端 `frontend--admin-shell` 关联区**未触碰**，由 audit 整合代理负责。

### 8.3 本轮修改文件清单

| 文件 | 变更 |
|---|---|
| `openspec/codearts/modules/role-permission/remote.json` | 13 条 `verified` 条目补 `detail_url` / `detail_url_issue_id` / `detail_url_checked_at` 与 `updated_at`；其余字段逐值保留 |
| `openspec/specs/backend--role-permission/spec.md` | 末尾追加 `## CodeArts 关联` 区 13 行；正文与代码围栏零改动 |
| `openspec/codearts/modules/role-permission/review.md` | 追加本节第三阶段记录；历史阶段文字未伪改 |

- 未改动 `draft.json`（层级与设计保持已验收状态），未改共享脚本 / 计划快照 / 其他模块文件，未调用 `ensure --apply`，未做远端写、Git、认证或子代理操作。
- 未决业务问题保留：Q-42（登录与凭据形式）、Q-67（公司十大任务设置权限）仍在草稿与本模块 `pending_questions` 中保持未定值；Q-62 等跨模块边界归属不变。