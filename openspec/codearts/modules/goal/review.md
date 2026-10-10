# goal（目标）模块草稿审查

- 模块：`goal` / 目标（业务表模块，Epic `goal.epic`）
- 代理：目标模块代理 `98f0212e-c37d-471d-aaf7-a02d9a80acad`
- 阶段：第一阶段，仅本地草稿（`draft.json`）。未执行任何远端写操作，未修改共享 SPEC／README／脚本，未 Git 暂存或提交，未改动认证，未新开子代理。
- 主规格：`openspec/specs/backend--goal/spec.md`（全部 Requirement）、`openspec/specs/frontend--field-home/spec.md`（仅目标相关 Requirement）
- 结构：1 Epic、4 Feature、5 Story。

## 一、backend--goal Requirement → Story 覆盖

| # | Requirement（精确名） | 覆盖 Story | 场景落点 |
|---|---|---|---|
| 1 | 目标记录原文创建者编辑时间和状态 | `goal.story.record-persist` | 目标内容可识别；创建者不存在 |
| 2 | 目标编辑保留身份并记录时间 | `goal.story.create-edit-identity` | 修改原文；修改失败 |
| 3 | 目标读写采用目标资源权限 | `goal.story.goal-permission` | 普通员工读取；创始人编辑；老总编辑 |
| 4 | 公司十大动向使用目标记录 | `goal.story.trends-goal-source` | 编辑大动向内容 |

覆盖结论：`backend--goal` 全部 4 条 Requirement 均进入至少一个 Story 的 `sources`，且每条 Requirement 的全部 Scenario 都在对应 Story 的 `acceptance` 中有可核验条目。Story 按业务能力（记录合同、编辑身份与时间、权限判定、动向数据来源）拆分，未按目标字段机械拆分：目标 id、原文、创建者、最近编辑时间、状态五个字段合并在记录合同与编辑合同两条 Story 内表达。

## 二、前端相关页面行为 → Story 覆盖

| 主规格 | Requirement（精确名） | 覆盖 Story | 页面行为范围 |
|---|---|---|---|
| frontend--field-home | 主页四格固定标题与位置 | `goal.story.home-goal-blank` | 仅左上「公司十大目标」大标题与位置；「目标区域暂空」场景 |
| frontend--field-home | 主页摘要允许详情阅读 | `goal.story.home-goal-blank` | 仅目标部分：目标区域仍留空、不新增目标详情页面、不自动填入目标数据 |

归属说明：

- `frontend--field-home` 为共享单页面规格，本模块只承接与目标有关的两条 Requirement 中的目标部分；该规格的其余 Requirement（公司十大任务、相关任务、最近日志、任务就地展开、日志只读全文、主页只读）分别归 `task`、`task-user`、`journal` 模块，本模块不重复建 Story，也不重复公共体验。
- 「四格标题」场景涉及全部四格标题，本模块只就左上「公司十大目标」的可核验结果负责，其余三格标题落在对应模块的 Story。
- 后台编辑公司十大动向目前只由 `backend--goal` 的 `公司十大动向使用目标记录` 承载，未找到对应的管理端前端主规格条目；本轮不虚构管理端页面行为，仅以 `goal.story.trends-goal-source` 覆盖其后端数据来源与写入约束，管理端页面呈现留待父代理确认（见第五节）。

## 三、未决问题

| 问题 | 归属处理 | 落点 |
|---|---|---|
| Q-66 公司十大目标的数据定义与接入 | 保留搁置。主页左上标题保留、内容留空；不自行补接口、数据或展示机制，不以任务或假数据填充 | 模块级 `pending_questions`；`goal.story.home-goal-blank` 的 `pending_questions` |
| 未确认的选择、排序与展示 | 目标后端合同不定义展示十条的选取、排布与状态表现；确认前不定义选择、排序与展示机制 | `goal.story.trends-goal-source` 描述与验收已限定，未擅自定值 |

未决问题在相关 Story 的描述中已区分「已确认范围」与「待确认部分」，未擅自确定业务取值或验收结论。

## 四、边界与依赖

- 模块依赖 key：`user`（创建者身份存在性）、`role-permission`（`goal` 查看与增改配置、五职位放行与拦截）、`common`（`backend--data-model-common` 逻辑删除与多公司预留、`backend--data-access` 字段与仓储拆分）。
- 明确不做：套用任务审核状态或新增目标状态枚举；为公司十大动向另建公告实体表；把十大动向内容保存为任务或改写任务—用户关系；恢复职称、晋升通道、AI 日志拆解或衍生表；定义主页目标接入的数据、接口与展示机制。
- 权限：不改认证机制；目标读写判定引用 `role-permission`，创建者身份不带来额外写权限。
- 远端初始化默认：统一使用新建状态与中优先级作为管理默认值，不代表产品业务枚举或最终排期；不自动分配人员、迭代、截止时间。

## 五、遗留缺口（待父代理审查后派发）

1. 远端录入：Epic／Feature／Story 的 CodeArts 创建与 ID 回填（`remote.json`）。
2. `backend--goal` 末尾 `## CodeArts 关联` 区的真实详情链接写入。
3. `frontend--field-home` 的关联条目由共享页面关联区串行整合任务写入，本模块仅提供目标相关条目，避免与 task、journal 模块同时修改同一页面文件。
4. 管理端编辑十大动向的前端承载规格（页面行为归属）尚未在现有前端主规格中找到对应条目，需父代理确认是归入既有管理端规格还是标为未录入；本轮不虚构。
5. Q-66 解除前，主页目标区域保持空区，不安排任何目标数据接入的前端 Story。

## 六、远端录入试点结果（已停止，零写入）

- 阶段：真实 `ensure --apply`（非 dry-run），项目 `63a38a7675b34b5a8dfec42659837fe6`，模块 `goal`。
- 结果：在**建模块前的取 owner 步骤**中止，**未创建任何远端对象**，**无新增 ID**，**未生成 `remote.json`**。
- 远端现状回读：`modules_total=0`、`issues_total=0`（与录入前一致）。
- 中止原因（工具层前置条件，非业务设计问题）：`ShowCurUserInfo` 经脚本的 `--cli-jsonInput={}` 调用被 KooCLI 拒绝，报
  `[USE_ERROR] cli-jsonInput 中位置（path/query/body/formData/header/cookie）不能为空 … 文件内容不符合要求`；
  脚本随后读到空响应，`current_user_id()` 抛 `PreconditionError: ShowCurUserInfo.user_id 不是 32 位 UUID`。
  已用只读方式确证：该操作是 **GET 且仅需 `--cli-region`**（无 path/query/body），**不经 jsonInput 直接调用返回官方形状**
  （含 32 位十六进制 `user_id`，仅核形状、不落值）。即：环境与凭据正常，阻塞在参数为空的调用被强制套用 jsonInput。
- 附带观察：该 `[USE_ERROR]` 文本出现时 KooCLI 退出码为 `0`，脚本对"exit 0 但无 JSON"的读调用不置错，因此异常被静默转为空响应后才在前置条件处暴露。
- 依赖约束：`CreateProjectModule` 的 `--owner.user_id` 为 **required（body，32 位字符串）**，故本模块写入必须能取到该值。
- 处置：按约定**立即停止，未重试、未改脚本、未改业务设计、未新建替代项**。待 CLI 支持代理修复后，用原命令重跑
  `ensure --draft openspec/codearts/modules/goal/draft.json --apply`，随后 `verify --checkpoint openspec/codearts/modules/goal/remote.json`。
- 本轮未修改任何 SPEC（真实详情 URL 仍待确证），未做 Git／认证／共享文件写入，未新开子代理。
- **后续**：CLI 支持修复传输层（空 request 不带 `--cli-jsonInput`；`[USE_ERROR]` 不再被 exit 0 静默吞掉）后，本模块已重跑成功，见第七节。

## 七、远端录入结果（已完成，全部 verified）

项目 `63a38a7675b34b5a8dfec42659837fe6`。分类模块：`目标`，`module_id=6020446`。checkpoint `modules/goal/remote.json`（schema 2）。

| source_key | 类型 | issue_id | 父级 source_key | 远端父 id | 模块 id | 状态 |
|---|---|---|---|---|---|---|
| `goal.epic` | Epic | 71163304 | — | — | 6020446 | verified |
| `goal.feature.record` | Feature | 71163305 | `goal.epic` | 71163304 | 6020446 | verified |
| `goal.story.record-persist` | Story | 71163306 | `goal.feature.record` | 71163305 | 6020446 | verified |
| `goal.story.create-edit-identity` | Story | 71163307 | `goal.feature.record` | 71163305 | 6020446 | verified |
| `goal.feature.permission` | Feature | 71163308 | `goal.epic` | 71163304 | 6020446 | verified |
| `goal.story.goal-permission` | Story | 71163309 | `goal.feature.permission` | 71163308 | 6020446 | verified |
| `goal.feature.company-trends` | Feature | 71163311 | `goal.epic` | 71163304 | 6020446 | verified |
| `goal.story.trends-goal-source` | Story | 71163312 | `goal.feature.company-trends` | 71163311 | 6020446 | verified |
| `goal.feature.home-slot` | Feature | 71163313 | `goal.epic` | 71163304 | 6020446 | verified |
| `goal.story.home-goal-blank` | Story | 71163314 | `goal.feature.home-slot` | 71163313 | 6020446 | verified |

- 规模与计划一致：1 分类模块 + 1 Epic + 4 Feature + 5 Story；`Task=0`、`Bug=0`，无迭代、无期限，未设置受派人。
- `verify --checkpoint modules/goal/remote.json` 退出码 0，10 项全部 `verified`，逐项 `problems=[]`；回读比对了 name／tracker.id／parent_issue.id／module.id／完整 description／来源标识。
- 写入形状与官方一致：响应顶层 `id`、具名 `tracker.id`／`parent_issue.id`／`module.id`；正文按 HTML 归一化后与期望一致，无漂移。
- 未创建 Task／Bug、未删除任何远端对象；未记录详情 URL（路由仍待确证），本轮未改任何 SPEC，未做 Git／认证／共享文件写入，未新开子代理。

## 八、详情链接与 backend--goal 关联区（已完成，仅本地追踪）

真实详情路由已由用户样例确证（Story 71163314），本轮**未调用 `ensure --apply`，未新建／更新任何远端对象**。

1. **详情链接**：经 `importlib` 加载 `codearts_req`（`sys.modules` 正确注册）后，用 `Checkpoint` + `derive_detail_url(project_id, issue_id)` 为 `modules/goal/remote.json` 全部 **10** 个 `verified` 条目生成链接，再经 `Checkpoint.record_detail_url(source_key, url)` 落盘，未手写绕过校验。
   - 新增字段仅 `detail_url`／`detail_url_issue_id`／`detail_url_checked_at`，顶层仅 `updated_at`；逐值比对旧字段**无漂移**，`response`／`expected_description`／ID／状态原样保留。
   - 10 条 URL 均通过 `validate_detail_url`（官方主机 + `/projectman/scrum/<本项目 ID>/task/detail/<完整 issue_id>` 精确匹配，含 71163314 样例）。
2. **SPEC 关联区**：`python -B openspec/codearts/audit/assoc_footer.py apply --spec backend--goal --owner goal --write` → `appended`，写入 **8 行**（Epic 1 + Feature 3 + Story 4），覆盖 `backend--goal` 全部 4 条 Requirement；只按已映射来源生成，未改覆盖归属、未新 Story。
   - 幂等：随后 `check` = `identical`；二次 `apply` 亦 = `identical`，`failures=0`。
   - 正文保护：写入前 3331 字节、写入后 5509 字节，**原文件字节是新文件的精确前缀**，正文与代码围栏逐字节不变（工具内 `code_fence_spans` 亦有同位校验）。
   - 归属说明：`frontend--field-home` 的 `home-slot`／`home-goal-blank` 只引用前端规格，未出现在本后端关联区；共享前端关联区由 audit 串行整合，本模块不碰。
3. **未决业务问题仍保留**：Q-66（公司十大目标的数据定义与接入）保持搁置，主页目标区域仍留空；目标状态不套任务状态、不新增枚举；无 Task／迭代／受派人／期限；未建公告表。
4. 本轮修改文件仅：`modules/goal/remote.json`、`openspec/specs/backend--goal/spec.md`（仅末尾追加关联区）、`modules/goal/review.md`。未读凭据、未改配置、未 Git 提交、未新开子代理。