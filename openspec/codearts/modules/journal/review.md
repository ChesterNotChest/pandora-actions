# journal（日志）模块草稿审查

- 模块：`journal` / 日志（业务表模块，Epic `journal.epic`）
- 代理：journal 模块代理 `7a5bebbb-e838-43fb-bab2-391c15c6b839`
- 阶段：第一阶段，仅本地草稿（`draft.json`）。未执行任何远端写操作，未修改共享 SPEC／README／脚本，未 Git 暂存或提交。
- 主规格：`openspec/specs/backend--journal/spec.md`、`openspec/specs/frontend--field-journal/spec.md`、`openspec/specs/frontend--field-home/spec.md`（仅日志相关 Requirement）
- 最终结构：1 Epic、**3 Feature、8 Story**（首稿为 1／7／13，本稿按「减少机械层级、同一行为前后端不重复」收敛）。

## 一、最终结构

| Feature | Story | Story 性质 |
|---|---|---|
| 逐日日志写入与保护 | `record-fields` | 记录标识、原文、业务日期、创建人 |
| | `day-edit-record` | 当天编辑（合并唯一键、当天改写窗口、日志页当天编辑区） |
| | `save-before-report` | 先存原文、报告失败不回滚 |
| | `no-ai-split` | 无 AI 拆解、无衍生记录 |
| 授权与查询 | `resource-permission` | 日志读写权限（合并查看放行与非管理员写自己） |
| | `recent-journal-query` | 最近十天查询与主页最近日志显示（前后端联合 sources） |
| 页面阅读与任务引用 | `history-read` | 历史全量摘要与只读全文阅读 |
| | `page-task-reference` | 原文中手动引用任务 |

合并说明：
- `day-edit-record` 覆盖同一行为的后端合同与前端页面（README「一项需求覆盖前后端」），不再把「同一人同一天唯一」「当天改写」「日志页当天编辑」拆成三段。
- 「日志」命名要求并入 `day-edit-record` 的一条验收，不再单列 Story。
- 最近十天查询与主页最近日志显示为同一合同的两个落点，合并进 `recent-journal-query` 并联合引用两份主规格。
- 历史全量阅读独立保留为 `history-read`，并承接主页日志摘要的只读阅读场景。

## 二、backend--journal Requirement → Story 精确覆盖

| # | Requirement（精确名） | 覆盖 Story | 场景落点（验收条） |
|---|---|---|---|
| 1 | 日志记录标识原文日期和创建人 | `journal.story.record-fields` | 读取日志身份与内容；创建人不存在 |
| 2 | 日志以人加日期为单位持久化 | `journal.story.day-edit-record` | 同一人同一天唯一；并发保存 |
| 3 | 日志当天可改写历史原文只读 | `journal.story.day-edit-record` | 当天重写；历史不可编辑；跨日校验 |
| 4 | 日志读写采用日志资源权限 | `journal.story.resource-permission` | 查看下级日志；非管理员写他人日志 |
| 5 | 日志原文保存独立于报告生成 | `journal.story.save-before-report` | 报告失败不丢失输入；原文保存失败 |
| 6 | 日志不产生 AI 拆解的衍生记录 | `journal.story.no-ai-split` | 用户提交包含多个工作事项 |
| 7 | 日志按创建人及日期区间查询 | `journal.story.recent-journal-query` | 最近十天中有缺席日期；日期区间越界 |

覆盖结论：backend--journal 全部 **7/7** 条 Requirement 进入 `sources`，`uncovered=<none>`、`phantom=<none>`；每条 Requirement 的全部 Scenario 都有对应验收条，无场景减少。

权限措辞修正：`resource-permission` 不再泛称「创建人必须等于操作者」。第三条限定为**非管理员不得通过请求参数伪造创建人**；第四条明确**管理员按其 jrnl 增改配置（完全放行）可创建或改写他人当天日志，不被创建人限制拦截**，仅未新增任何管理员限制，日期只读限制对所有放行者仍生效。

## 三、前端相关页面行为 → Story 覆盖

| 主规格 | Requirement（精确名） | 覆盖 Story | 覆盖范围 |
|---|---|---|---|
| frontend--field-journal | 「日志」指个人日志而非运行日志 | `journal.story.day-edit-record` | 作为该页面 Story 的一条命名验收 |
| frontend--field-journal | 每人每天一条 | `journal.story.day-edit-record` | 再次进入当天已有日志 |
| frontend--field-journal | 日志记录当天工作与未来计划 | `journal.story.day-edit-record` | 编辑区内容结构 |
| frontend--field-journal | 日志的新增与历史查询 | `journal.story.history-read` | 新增可查到、历史倒序摘要、只读全文、报告失败仍可查询 |
| frontend--field-journal | 当天编辑与历史阅读分区 | `journal.story.day-edit-record`、`journal.story.history-read` | 上方编辑区／下方历史摘要、无日期栏右侧修改按钮 |
| frontend--field-journal | 可以关联任务 | `journal.story.page-task-reference` | 原文中手动引用任务（只保留引用能力） |
| frontend--field-home | 本人日志展示近十个自然日 | `journal.story.recent-journal-query` | 主页右下日志区域数据口径与排序 |
| frontend--field-home | 主页摘要允许详情阅读 | `journal.story.history-read` | 仅「日志摘要阅读」场景；任务展开部分归 task 模块 |

归属说明：
- `frontend--field-navigation` 的日志页／任务页两面与右下翻转控件属公共外壳，归 `common` 模块，本模块 `specs` 不含该规格，不重复公共体验。
- `frontend--field-home` 四宫格整体不归本模块；本模块只承接右下最近日志区域的数据口径与只读阅读行为，`主页摘要允许详情阅读` 仅覆盖日志场景。
- 引用任务不建日志—任务独立关系表，跨表协作以模块 key `task` 表达。

## 四、未决问题

| 问题 | 处理 | 落点 |
|---|---|---|
| Q-56 第 6 项：日期格式两套并存（视图页 `2026.09`，日志页 `2026-09-23 周三`，历史日志 `2026-09-22 周二`） | 保留未决，不自行统一或改格式，待需求方裁决 | 模块级 `pending_questions`；`journal.story.day-edit-record`、`journal.story.history-read` |
| Q-56 第 4 项：翻转控件无文字说明 | 日志／任务两面切换的公共外壳，归 `common` | 边界说明 |
| Q-56 第 3 项：未选中页加载态 | 外壳保活机制，归 `common` | 边界说明 |
| Q-58 第 2 项：多行截断（含日志任务面卡片 2 行） | 「任务面」为另一面公共呈现，归 `common` | 边界说明 |
| Q-51 AI 凭据未注入部署目标 | 属 ai-report 生成流程；本模块只承担「先存原文／失败不回滚」衔接 | `journal.story.save-before-report` 描述已限定 |
| Q-43 报告 JSON 固定键集合 | 属 ai-report | 不在本模块 |
| Q-44 主页「时间优先级」排序口径 | 属主页关联任务排序（task／home）；日志区域按业务日期倒序，不涉及 | 不在本模块 |
| Q-42／Q-52／Q-48／Q-49／Q-59／Q-60／Q-61／Q-62／Q-63／Q-66—Q-69 | 分属 user／common／profile／task／goal 等模块 | 不在本模块 |

未决问题在 Story 描述中已区分「已确认范围」与「待确认部分」，未擅自定值。

## 五、边界与依赖

- 模块依赖 key：`user`（创建人身份存在性）、`role-permission`（`jrnl` 查看／增改配置与职位层级放行）、`ai-report`（原文保存后系统自动生成报告，失败不回滚）、`task`（用户手动引用任务）、`common`（逻辑删除与多公司预留、字段与仓储拆分、日志／任务两面公共外壳）。
- 业务时区：东八区（UTC+08:00）由服务端显式配置并统一使用，客户端本地日期不作为写入判据。
- 明确不做：AI 日志拆解、任务拆解、衍生日志表记录；日志—任务独立关系表；职称、晋升通道相关内容。
- 不改认证机制；CodeArts 远端初始化统一使用新建状态与中优先级管理默认值，不代表业务枚举；不自动分配人员、迭代、截止时间。

## 六、遗留缺口（待父代理审查后派发）

1. ~~远端录入：Epic／Feature／Story 的 CodeArts 创建与 ID 回填（`remote.json`）。~~ 已完成，见第七节。
2. `backend--journal` 末尾 `## CodeArts 关联` 区的真实详情链接写入（待一个真实详情 URL 样本，不改 SPEC）。
3. `frontend--field-journal`、`frontend--field-home` 关联条目由共享页面关联区串行整合任务写入，本模块仅提供条目。
4. `frontend--field-home` 的 `主页摘要允许详情阅读` 由本模块 `history-read` 覆盖日志场景，需与 task 模块确认由哪个 Story 主承担该需求项的 CodeArts 引用，避免重复创建同一需求项。

## 七、远端初始化结果（真实录入，2026-10-10）

执行命令：

```
python -B openspec/codearts/scripts/codearts_req.py ensure --draft openspec/codearts/modules/journal/draft.json --apply
python -B openspec/codearts/scripts/codearts_req.py verify --checkpoint openspec/codearts/modules/journal/remote.json
```

- 项目：爱与正义的火箭队（`63a38a7675b34b5a8dfec42659837fe6`）——全部对象仅在此项目。
- 远端模块：`日志`，`module_id=6020457`，state=`verified`。
- 层级计数：**1 Epic ＋ 3 Feature ＋ 8 Story = 12 项**；全部 `新建`／`中`；无 Task／Bug／迭代／期限。
- 校验结果：12/12 `state=verified`、`problems=0`；`unknown_outcome=0`、`conflict=0`、`unverified=0`，无 API 失败，未发生重试创建。
- 受派人：未显式指定，API 默认 `assigned_user=ChesterNotChest`（当前创建者），非业务分配决定。

| 层级 | 名称 | source_key | issue_id |
|---|---|---|---|
| Epic | 日志业务表模块 | `journal.epic` | 71163459 |
| Feature | 逐日日志写入与保护 | `journal.feature.daily-write` | 71163462 |
| Story | 记录日志原文、业务日期与创建人 | `journal.story.record-fields` | 71163466 |
| Story | 当天日志写入、改写与历史原文保护 | `journal.story.day-edit-record` | 71163470 |
| Story | 先保存原文再触发报告，报告失败不回滚 | `journal.story.save-before-report` | 71163475 |
| Story | 原文整体保存不做 AI 拆解 | `journal.story.no-ai-split` | 71163478 |
| Feature | 授权与查询 | `journal.feature.access-and-query` | 71163484 |
| Story | 日志读写权限与资源归属 | `journal.story.resource-permission` | 71163487 |
| Story | 最近十天查询与主页最近日志显示 | `journal.story.recent-journal-query` | 71163490 |
| Feature | 页面阅读与任务引用 | `journal.feature.page-reading` | 71163496 |
| Story | 全部历史摘要与只读全文阅读 | `journal.story.history-read` | 71163498 |
| Story | 在原文中手动引用任务 | `journal.story.page-task-reference` | 71163502 |

父子关系核验：3 个 Feature 的 `parent_issue` 均为 Epic 71163459；8 个 Story 的 `parent_issue` 分别为所属 Feature（71163462／71163484／71163496）；全部对象 `module=日志`。

未决与分段保留：Q-56 仍为待裁决项，随 `day-edit-record`、`history-read` 的描述进入远端；跨模块依赖（user／role-permission／ai-report／task／common）按 Story 分别记录，未合并成全局依赖。本轮只改 `modules/journal/remote.json` 与 `review.md`，未改 draft 设计、未改 SPEC、未动共享脚本／认证／Git。

## 八、追踪链接与后端 SPEC 关联（本地，2026-10-10）

用户提供真实 Story 详情链接样本后，CLI 支持与 audit 助手已配置真实 `/projectman/scrum/<project_id>/task/detail/<issue_id>` 路由与严格项目、ID 校验。本阶段只做本地链接登记与 SPEC 关联区，**未调用 `ensure --apply`，未新建或更新任何 CodeArts 远端对象，未读凭据、未改配置、未 Git 提交**。

链接登记方式（经工具校验，未手写 URL）：

```
importlib 加载 openspec/codearts/scripts/codearts_req.py（sys.modules 注册）
derive_detail_url("63a38a7675b34b5a8dfec42659837fe6", item.issue_id)
Checkpoint.record_detail_url(source_key, url)   # 逐条落盘并记 detail_url_checked_at
```

- 详情链接：**12/12 已 `verified` 条目**全部登记 `detail_url`、`detail_url_issue_id`、`detail_url_checked_at`；逐条 `validate_detail_url` 通过，项目与完整 ID 精确一致，无子串匹配。
- 保真核对：12 条的 `issue_id`、`state=verified`、`problems=[]`、真实 `response`、`expected_description` 全部逐值保留，仅新增 `detail_url*` 字段与 `updated_at`。
- 样本 URL：`https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459`

后端 SPEC 关联区：

```
python -B openspec/codearts/audit/assoc_footer.py apply --spec backend--journal --owner journal --write
```

- `openspec/specs/backend--journal/spec.md` 末尾追加 `## CodeArts 关联`，**9 行**关联（按已映射来源生成）：Epic 71163459、Feature 71163462／71163484、Story 71163466／71163470／71163475／71163478／71163487／71163490。
- 未进入后端关联区的 3 项（Feature 71163496、Story 71163498、71163502）只覆盖前端页面行为，无 backend--journal Requirement 映射，按工具映射规则自然排除；其关联条目由共享页面前端整合任务处理，本模块不改覆盖归属、不新造 Story。
- 覆盖范围列已覆盖 backend--journal 全部 7 条 Requirement（脚本核对 `missing=NONE`），9 行链接全部通过 `validate_detail_url`。
- 幂等与正文保护：`check` 结果为 `identical`；第二次 `apply --write` 文件哈希不变（`FBEB6AB96AA9A823A4E06B385AD9F942458B44654369244E090387E4B51F848A`），`git diff --numstat` 为 `16 0`（仅新增、无删除），唯一 hunk 为 `@@ -88,0 +89,16 @@`，正文为 HEAD 内容的精确前缀，代码围栏 span 数量与内容一致。

未决业务问题保留：Q-56（日志页／历史日期格式两套并存）仍为待裁决项，未在本阶段定值；QUESTIONS.md 未改动，业务正文未改动。

修改文件清单（本阶段）：`openspec/codearts/modules/journal/remote.json`（补 12 条 `detail_url*` 与 `updated_at`）、`openspec/specs/backend--journal/spec.md`（仅追加末尾关联区）、`openspec/codearts/modules/journal/review.md`（本节）。未触碰共享 frontend SPEC。