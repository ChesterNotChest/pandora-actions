# CodeArts Req CLI 支持证据（`scripts/codearts_req.py`）

范围：只读核实 + 录入工具。本文件与 `scripts/` 是 CLI 支持代理的所有权范围。
**本轮零远端写入、零 Git 操作、未改认证配置。**

---

## 0. 结论摘要

1. 目标项目 `63a38a7675b34b5a8dfec42659837fe6`（爱与正义的火箭队，`project_type=scrum`），
   当前账号 `user_role=-1` = **项目创建者**（官方响应表：`-1` CREATOR）。
   *（§1 记录的"0 模块 / 0 工作项"是**工程开始时**的只读快照；录入完成后项目已有
   12 个模块 / 205 个工作项，均经独立 `ShowIssueV4` 回读核对，见 §10。）*
2. 录入工具已按官方**真实响应形状**收紧：模块 id 只取顶层 `module_id`，工作项 id 只取顶层 `id`，
   嵌套一律具名（`tracker.id` / `parent_issue.id` / `module.id`），**不做递归任取 id**。
3. 查重按**解析 description 的来源标识精确相等**（不做整体 JSON 子串匹配）；由于列表对象不含
   `description`，来源标识必须经 `ShowIssueV4` 详情判定（见 §7.3）。
4. 复用与回读 `verified` 需逐项比对 `tracker.id` / `parent_issue.id` / `module.id` / `name` /
   完整 `description`；`created_unverified` **不能**充当上级，也不代表验证通过。
5. 写前先落 `creating` 意图；`creating` / `unknown_outcome` 状态在续跑时**阻断盲目重建**。
6. `module_id` 必须有效：模块未 `verified` 时拒绝录入该模块工作项（不允许无分类工作项）。
7. 远端模块名遵循官方规则：**中英文/数字/`-`/`_`，长度 1..30**（Unicode 破折号统一为 ASCII `-`，
   中文表名如"用户""用户-部门关系"原样保留）；业务展示名同时记录在 `display_name`。
8. 详情链接：**路由已由用户真实样本确证**（§5）——`projectman/scrum/{project_id}/task/detail/{issue_id}`，
   末段参数即工作项 id，可结合 API 真实 `id` 批量构造。校验收紧为：官方主机 + 项目精确路径 +
   详情 ID **完整路径段**匹配 + 拒绝敏感参数；记录链接必须与该条真实 `issue_id` 精确一致。
   "无路由证据"路径仍保留（显式传空模板 → 拒绝构造，有回归测试）。

---

## 1. 工程开始时的只读快照（全量分页）

> **口径提醒**：本表是 CLI 支持开工时的只读快照（当时项目为空）。录入完成后项目已有
> **12 个模块 / 205 个工作项**（§10），因此**不得**把本表的 0 当作当前状态。

| 项 | 结果 | 口径 |
|---|---|---|
| `ShowProjectInfoV4` | `project_type=scrum`，`project_num_id=13650682` | 项目级 |
| `ListProjectModules` | **0**（offset=0 返回 0，total=0）—— 开工快照 | limit=100 翻页终止 |
| `ListIssuesV4` | **0** —— 开工快照 | 7 种筛选口径全为 total=0 |
| `ShowCurUserRole` | `{"user_role": -1}` | 官方表：创建者 |
| `ShowCurUserInfo` | `user_id` 为 String/32 位 UUID；`user_num_id` 为 Int32 | 仅 `user_id` 可用于 `owner.user_id` |
| `ListProjectMembersV4` | total 10 | 只读 |
| 状态枚举 | 1 新建 / 2 进行中 / 3 已解决 / 4 测试中 / 5 已关闭 / 6 已拒绝 | `id` 为 UUID，`status_id` 为整数 |
| 严重程度 | 10 关键 / 11 重要 / 12 一般 / 13 提示 | 实测 |
| Epic 工作流 | 6 条 | 实测 |

`ListIssuesV4` 的 7 种口径：默认、`tracker_ids=[5]`、`[6]`、`[7]`、`[2,3]`、`include_deleted=true`、
`query_type=backlog/feature/epic`。

**表述纪律**：`total` 是接口自报值，结论写作"当前账号在现有筛选口径下 API 报告 0"，不写作"绝对没有"。

---

## 2. 帮助与调用形状（`hcloud 7.2.12`，`--help` 实测）

| 操作 | 关键入参 | 位置 |
|---|---|---|
| `CreateProjectModule` | `module_name`、`owner.user_id`、`description`、`parent_module_id` | body |
| `ListProjectModules` | `limit`、`offset` | **query** |
| `CreateIssueV4` | `tracker_id`、`name`、`priority_id`、`status_id`、`description`、`parent_issue_id`、`module_id` | body |
| `ListIssuesV4` | `limit`、`offset` + 筛选条件 | **body** |
| `ShowIssueV4` | `issue_id`（Integer，path） | path |
| `UpdateIssueV4` | 同 Create 系列 | body |

所有请求经 `--cli-jsonInput=<utf8 文件>`，外层必须分区：`path` / `query` / `body`（body 字段不能放顶层）。
**例外**：无 path/query/body 的操作（如 `ShowCurUserInfo`）**不能带 `--cli-jsonInput`** ——
KooCLI 7.2.12 对 `{}` 会回 `[USE_ERROR] cli-jsonInput中位置不能为空`（见 §7.2）。

---

## 3. 官方权威来源

- CreateProjectModule（响应 200 示例）：
  <https://support.huaweicloud.com/intl/en-us/api-projectman/CreateProjectModule.html>
- ListIssuesV4（响应体 + 嵌套表 3–20）：
  <https://support.huaweicloud.com/intl/en-us/api-projectman/ListIssuesV4.html>
- ShowIssueV4 / CreateIssueV4 / UpdateIssueV4：
  <https://support.huaweicloud.com/intl/en-us/api-projectman/ShowIssueV4.html>
- 用户指南（详情页"复制链接"功能）：
  <https://support.huaweicloud.com/usermanual-projectman/projectman_01_0004.html>

---

## 4. 枚举与层级约束

- `tracker_id`：2 Task / 3 Bug / **5 Epic / 6 Feature / 7 Story**。
- **严格逐级**（官方 CreateIssueV4 页）：Epic → Feature → Story → Task/Bug；
  帮助文本里的"父不能为 2,3"只是必要条件，不充分。
- `priority_id`：1 低 / 2 中 / 3 高。
- 默认取值：`priority_id=2`、`status_id=1`（新建）；不设迭代、不建 Task/Bug；
  受派人默认值见 §6.3（实测不传即归项目创建者，**不是**"无人受派"）。

---

## 5. 工作项详情 URL：**已确证**（用户真实样本）

### 5.1 路由证据（确证）

- **样本来源**：用户本人于 **2026-10-10** 在 CodeArts Req 控制台对已录入的 Story 使用"复制链接"
  取得的**真实详情 URL**（非推测、非拼接）。
- **样本**（Story `71163314`）：

  ```
  https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163314
  ```

- **结论**：详情路由形如
  `projectman/scrum/{project_id}/task/detail/{issue_id}`，
  **末段参数就是工作项 id**（与 `ShowIssueV4` 返回的顶层 `id` 同域）。
  因此可结合 API 返回的真实 `id` **批量构造**详情链接，无需真人逐个复制。
- **已确证配置**：`DETAIL_ROUTE_TEMPLATE = "projectman/scrum/{project_id}/task/detail/{issue_id}"`，
  且 `derive_detail_url(项目, 71163314)` 的输出与上述样本**逐字节一致**（回归测试断言相等）。
- 早前匿名探测的结论（登录墙后取不到静态 JS、探测无鉴别力）仍成立，但不影响本结论 ——
  本结论的依据是**登录用户的真实链接样本**，不是匿名探测。

### 5.2 校验规则（`validate_detail_url`）

- 必须 **https**，且主机**精确等于**官方控制台主机 `devcloud.cn-north-4.huaweicloud.com`
  （拒绝 `cn-north-1`、`console.huaweicloud.com`、`…huaweicloud.com.evil.io` 等）；
  链接不得包含用户名/密码。
- 路径完整匹配 `/projectman/scrum/<project_id>/task/detail/<issue_id>`，项目与详情末段 ID 精确一致；拒绝列表入口、额外路径、端口、片段及子串编号。
- 拒绝疑似凭据/临时授权参数（`access_token`/`token`/`ak`/`sk`/`signature`/`ticket`…）。
- 只接受用户确证的 `task/detail` 路由；旧合成 fixture 的 `workitem/detail` 由验收代理更新，不作为有效路由的证据。

### 5.3 记录链接必须与真实 ID 精确对应

`Checkpoint.record_detail_url(source_key, url)`：

- `source_key` **必须已存在于 checkpoint**（未知条目直接拒绝）；
- 该条目**必须已有真实 `issue_id`**（`planned` 等无 ID 状态直接拒绝）；
- URL 中的详情 ID 必须与 `issue_id` **精确一致**（不使用子串匹配），并写入
  `detail_url_issue_id` 与 `detail_url_checked_at` 供审计核对。

### 5.4 无证据时的行为（保留）

路由模板仍可被显式置空以表达"没有路由证据"：`derive_detail_url(..., template=None)`
（CLI：`derive-url --issue-id N --template=`）**仍然拒绝构造并报错**，绝不猜测 —— 该行为有回归测试保留。

---

## 6. 响应字段的权威来源（严格读取）

### 6.1 模块：`CreateProjectModule` 200 官方示例

```json
{ "description": "module demo", "module_name": "demo", "module_id": 46691,
  "owner": { "user_id": "...", "user_num_id": 4091, "user_name": "...", "nick_name": "..." } }
```

→ id 取**顶层 `module_id`**；`owner.user_num_id` 是干扰项（旧实现递归找 id 正会取到它）。

### 6.2 工作项：`ListIssuesV4` 响应体（Table 1–2）

```json
{ "issues": [ /* ListIssueItemResponse */ ], "total": 0 }
```

元素顶层：`id`(Integer, 工作项 ID)、`name`、`tracker`、`status`、`priority`、`severity`、
`module`、`parent_issue`、`iteration`、`domain`、`project{project_id,project_name,project_num_id}`、
`creator`、`assigned_user`、`developer`、`custom_fields`、`new_custom_fields`、`done_ratio`、
`begin_time`、`end_time`、`created_time`、`updated_time`、`closed_time`、
`expected_work_hours`、`actual_work_hours`、`order`、`release_dev`、`find_release_dev`、`env`、`deleted`。

嵌套表（官方 Table 3–20）：`tracker{id,name}`、`status{id,name}`、`priority{id,name}`、
`severity{id,name}`、`module{id,name}`、`parent_issue{id,name}`、`iteration{id,name}`、
`domain{id,name}`、`env{id,name}`、`order{id,name}`；
`IssueUser`（creator/assigned_user/developer）含 `id`、`name`、`user_id`、`user_num_id`、`nick_name`。

**干扰项警示**：`creator.id`、`assigned_user.id`、`developer.id`、`domain.id`、`order.id` 都是整数 id。
因此工作项 id **只能**取顶层 `id`，嵌套 id **只能**走具名路径。

**实测补充（205 项真实数据）**：`ListIssuesV4` 的列表对象**不含 `description`**。真实元素键为
`id`、`name`、`tracker`、`status`、`priority`、`severity`、`module`、`parent_issue`、`iteration`、
`project`、`creator`、`assigned_user`、`assigned_cc_user`、`developer`、`custom_fields`、
`new_custom_fields`、`order`、`domain`、`env`、`deleted`、`done_ratio`、`begin_time`、`end_time`、
`created_time`、`updated_time`、`closed_time`、`expected_work_hours`、`actual_work_hours`、
`release_dev`、`find_release_dev`、`security_level`、`story_point`、`tag_list`。
→ **来源标识无法从列表取得**，只能靠 `ShowIssueV4` 详情（详情含 `description`，实测可解析出来源标识）。
因此**不得**声称"列表直接源 key 匹配成立"（见 §7.3）。

### 6.3 受派人 `assigned_user`：**未显式分配 ≠ 无人受派**

- 官方 CreateIssueV4 请求体（Table 3，<https://support.huaweicloud.com/intl/en-us/api-projectman/CreateIssueV4.html>）：
  `assigned_id` **非必填**（Mandatory = No，Integer），说明为
  "Handler ID, which corresponds to the numeric ID of the user information"（即用户**数字 ID** / `user_num_id`）。
- 该页**没有文档化默认值**，也没有给出"未分配 / 无受派人"的表示法（无 `-1` / `0` / `null` 之类说明）。
- **实测（本项目真实试点）**：脚本从未传 `assigned_id`，但创建结果响应中
  `assigned_user.id = 1667266`，即**当前项目创建者的数字 ID** → 服务端默认把受派人置为创建者。
- 因此对外表述只能是：**"未显式分配受派人（未传 `assigned_id`），服务默认归当前项目创建者"**；
  **不得**写成"远端无人受派 / 无受派人"。同理，模块 `owner` 是我们显式传入的，与工作项受派人无关。
- 默认 vs 显式动作的差别：
  - **不传** `assigned_id` → 服务端默认（实测 = 当前创建者），字段**非空**；
  - **显式传** `assigned_id=<user_num_id>` → 指派该数字 ID 用户（注意是数字 ID，不是 UUID）；
  - 若将来确需真正的"未分配"，必须先确认官方是否接受某个特定取值（本页未记载），
    **不得猜测后写入**。
- 该页另有一处标签错位：`assigned_cc_user` 描述写 "Copy To"、`assigned_user` 描述写 "Cc recipient"
  （与字段名不符），引用时以**字段名**为准。
- 本工具**行为不变**：仍不传任何受派人参数，也不做任何远端更新；本条只是如实记录该默认差异。

---

## 7. 本轮修复清单（对应审查意见 1–8）

| # | 修复 | 位置 |
|---|---|---|
| 1 | 模块 id 取顶层 `module_id`；工作项 id 取顶层 `id`；含 `{"issue":{...}}` 外壳兼容；`nested_id_of` 只走具名路径；删除递归 `iter_dicts`/`find_dict_with_value`/`numeric_id_of` | `module_id_of`、`issue_object_of`、`nested_id_of` |
| 2 | 来源标识解析后**精确相等**（`SOURCE_KEY_RE`），不再整段 JSON 子串匹配；名称匹配仅顶层 `module_name`/`name`；同名多项 → 拒绝自动复用 | `match_issue_by_source_key`、`match_module_by_name`、`match_issue_by_name` |
| 3 | `compare_issue` 逐项比对 `name`/`tracker.id`/`parent_issue.id`/`module.id`/完整 `description`；`verified_issue_id`/`verified_module_id` 仅认 `verified`；模块未 verified 拒绝录入工作项 | `compare_issue`、`Checkpoint`、`ensure_issue` |
| 4 | checkpoint 项目 ID 不同 → `CheckpointConflict` 拒绝覆盖；写前落 `creating` 意图；`creating`/`unknown_outcome` 续跑先查询，查不到则**拒绝重建**；分页达 `max_pages` 或提前空页而 `total` 未尽 → `IncompleteScan`；JSON 用 `raw_decode` 扫描 | `Checkpoint`、`all_pages`、`parse_json_blob` |
| 5 | 远端模块名 ASCII 化（Unicode 破折号 → `-`），中文展示名另存 `display_name`；`MAX_MODULE_DESCRIPTION_CHARS=255`、ASCII 名 ≤64、source key ≤64 校验 | `normalize_ascii_module_name`、各 `validate_*` |
| 6 | `ensure_draft` 完整消费 `description`/`summary`、`acceptance`、`sources` 逐条 Requirement、`pending_questions`、`dependencies`，并写入规格反向引用（默认 repo base `…/blob/spec-codearts-init`）；dry-run 输出完整计划含描述 | `build_description`、`ensure_draft` |
| 7 | 测试改用官方真实 JSON 形状，覆盖 `module_id` 不被 `owner.user_num_id` 冒充、`id` 不被 `creator.id` 冒充、引用他人 key 不误命中、父/模块/tracker/描述不符即未通过 | `tests/test_codearts_req.py`（35 项） |
| 8 | 详情 URL 路由**已由用户真实样本确证**（§5）；校验收紧为官方主机 + 项目精确路径 + 详情 ID 完整段匹配；无证据路径仍拒绝构造 | §5、`derive_detail_url`、`record-url` |

### 7.1 复审后修复（4 项）

| # | 缺口 | 修复 |
|---|---|---|
| a | `build_description` 对已生成的 `<a>` 二次 escape → 远端显示字面 `&lt;a&gt;` | 新增 `SafeHtml` 标记类：`html_paragraph` 对已转义片段不再转义，`spec_reference` 返回 `SafeHtml`；链接在远端真实可点击（回归测试断言 `<a href="…">` 存在且无 `&lt;a`） |
| b | 逐条 Requirement 与所属 spec 脱钩 | `_sources_of` 返回 `(spec, requirement)` 对，描述中渲染为 `backend--user :: 人员增删仅限管理员`，不再平铺同名条目 |
| c | `normalize_ascii_module_name` 过度限制（强制 ASCII、64 上限、丢弃中文表名） | 改为 `normalize_module_name`：`MODULE_NAME_RE = ^[A-Za-z0-9_\-\u4e00-\u9fff]+$`（不含 `.`），长度 1..30，仅替换 Unicode 破折号；保留中文表名，不再回退 `module_key`；source key 的 ASCII/≤64 约束保留 |
| d | 创建拿到真实 id 后到 `ShowIssueV4` 之间只留 `creating`，Show 中断即丢 id | 收到顶层 `id` 立即 `record_item(state="created_unverified", issue_id, response, expected_description)` 并落盘，**之后**才回读（回归测试用 Show 抛错断言磁盘上已有 `issue_id`） |
| e | `_verify_after_found` 在 `prior_state=reused` 时 `description=None` 跳过核对 | 一律核对：期望值取入参，缺失时回退 `checkpoint.expected_description`，两者都无则记为问题；同时核对 `source_key` 与验收条件文本；复用冲突 → 记录 `state="conflict"` 并**停止**（不新建、不覆盖、不视为本模块工作项） |
| f | `cmd_verify` 恒返回 0 | 抽出 `verify_checkpoint()`：任何一项未 `verified` 或存在问题（含 `expected_description` 与远端正文不一致）即 `failed=True`，`cmd_verify` 返回非零 |
| g | 未在 intent 保存期望正文 | `ensure_issue` 在 `creating` 意图与各 `record_item` 中写入 `expected_description`，供后续回读比对 |

### 7.2 传输层修复（真实试点暴露）

| 现象 | 根因 | 修复 |
|---|---|---|
| 模块 owner 步骤阻塞：`[USE_ERROR] cli-jsonInput中位置不能为空`，且**进程 exit_code=0** | `ShowCurUserInfo` 无 path/query/body，runner 仍写 `{}` 并传 `--cli-jsonInput`；分类逻辑"exit 0 即成功"把失败当成空响应 | `build_argv()`：**空 request 不带 `--cli-jsonInput`**（也不再创建临时文件）；非空 request 仍走 UTF-8 临时文件并在 finally 清理 |
| 失败文本被当作成功 | 只看退出码 | `_classify()`：`[USE_ERROR]` / `[API_ERROR]` / `[ERROR]` / 网络类 与"exit 0 但无合法 JSON"均判为失败；失败文本只在**合法 JSON 之外**的文本里识别（工作项正文里出现 `[API_ERROR]` 字样不会误判） |
| 写请求结果可能被误判并可被重试 | 未区分确定性失败与结果不明确 | 写操作恒为单次尝试；`[NETWORK_ERROR]`、无标记的非零退出、`[API_ERROR]` 且含 5xx、exit 0 无 JSON → `UnknownOutcome`（先查询，绝不自动重试）；4xx `[API_ERROR]` / `[USE_ERROR]` 为确定性失败 |
| 错误信息可能回显敏感输出 | 异常里拼了 `raw[:200]` | `_failure_summary()` 只输出类别与退出码，**不回显原始输出**；错误文本不再进入任何消息 |

实测：修复后直接 `ShowCurUserInfo`（无 jsonInput）返回真实合法 32 位十六进制 UUID（只校验形状，不输出用户信息）。

### 7.3 恢复/去重改为"详情水合"（真实 List 不含 description）

**问题**：`ListIssuesV4` 列表对象不含 `description`，因此"用列表做源 key 匹配"实际永远看不到源标识
（先前虽未产生重复，但那是靠名称匹配 + 完整 Show 兜住的，**不能**宣称列表源 key 匹配成立）。

**修复**：新增 `IssueIndex`（一次进程内的列表 + 详情缓存）与 `_locate_existing()`：

| 场景 | 行为 |
|---|---|
| checkpoint 已有 `issue_id`（`verified` **或** `created_unverified`） | **直接 `ShowIssueV4` 该真实 ID** 核对全文/来源标识/父级/模块/名称；**不查列表**。远端被改名或改动 → 记 `conflict` 并**停止**，绝不新建 |
| 无 ID 的恢复（`creating` / `unknown_outcome`） | 先 `invalidate()` 作废缓存，**刷新真实列表**找新增项，再经 Show 判定；仍无法确认（含被改名）→ 停止，禁止盲目重建 |
| 从空 checkpoint 复用（常规查重） | **先做一次全源扫描**（进程内缓存）确定该 key 的命中数与唯一性，再看同名候选的来源标识；命中即复用并全字段核对 |
| 唯一性判定 | 不能因为"首个同名候选 key 相同"就宣称唯一 —— 全源扫描发现**同 key 多条一律拒绝**；同名但 key 不同也拒绝 |
| 准备新建前的"不存在"证明 | 全量 hydrate 后按源 key 建索引；**任一工作项取不到详情（gap）→ 停止，不新建**；同 key 多条 → 拒绝 |
| **模块**：checkpoint 已有 `module_id` | 只按真实列表里的 **`module_id`** 核对（不按名字）：远端改名或列表中找不到该 ID → 记 `conflict` 并**停止，不新建** |
| **模块**：无 ID 且处于 `creating` / `unknown_outcome` | 只允许查询恢复（按名查真实列表）；查不到 → 停止，**绝不新建** |
| **模块**：创建响应的 `module_id` | **先落盘 `module_id`（`created_unverified`）再做列表回读** —— 回读失败也不丢 ID |
| 网络开销 | 同一 ID 在一次扫描内**最多 hydrate 一次**（进程级缓存），避免每条草稿全量 Show 造成 n²；列表也只取一次 |
| 写结果不明确 | `invalidate()` 后重新拉真实列表（**缓存不得用于证明远端不存在**），用新出现的 ID 恢复 |

判定原则：**"查不到" ≠ "不存在"**。只要无法取得完整详情，就不允许宣称"无源匹配"并新建。

---

## 8. 脚本调用方式（含验收命令）

```powershell
$py = 'E:\Miniconda3\python.exe'
$s  = 'E:\AI\pandora-actions\openspec\codearts\scripts\codearts_req.py'

# 只读
& $py $s status                    # 项目/角色/模块数/工作项数
& $py $s modules                   # 全量模块
& $py $s issues --tracker 5        # 按 tracker 过滤

# 录入（默认 dry-run；--apply 需任务授权）
& $py $s ensure --draft ..\modules\user\draft.json
& $py $s ensure --draft ..\modules\user\draft.json --apply

# 详情链接
& $py $s derive-url --issue-id 71163314    # 按已确证路由构造（§5），与用户样本逐字节一致
& $py $s derive-url --issue-id 71163314 --template=   # 显式"无证据" → 报错拒绝（非零退出）
& $py $s record-url --checkpoint ..\modules\user\remote.json --source-key user.epic --url <真实链接>

# 回读核对
& $py $s verify --checkpoint ..\modules\user\remote.json

# 验收（离线，不触网）
cd 'E:\AI\pandora-actions\openspec\codearts\scripts'
& $py -B -m unittest discover -s tests -p 'test_*.py' -v
```

行为要点：写操作**单次尝试**（`attempts` 只作用于读）；结果不明确 → `UnknownOutcome` →
先查询、查不到记 `unknown_outcome`；`[USE_ERROR]` 为明确失败，不重试；
`verify` 在任何一项未 verified 或描述漂移时**非零退出**；复用冲突记 `conflict` 并停止。

---

## 9. 测试结果

```
Ran 74 tests in 0.322s
OK
```

覆盖：严格字段提取（`module_id`/`id`/具名嵌套）、两种工作项外壳、来源标识精确匹配与
"仅被 dependencies 引用不算命中"、模块/工作项同名拒绝复用、`verified` 需各项字段全符
（父、模块、tracker、描述各自单独用例）、`created_unverified` 不能当上级、模块未 verified
拒绝录入、`unknown_outcome` 阻断重建与可恢复、intent 先于写落盘、`[USE_ERROR]` 不重试、
分页不完整（达上限/提前空页）、提示行前缀下的 JSON 解析、项目 ID 冲突拒绝覆盖、
模块名官方规则（中文保留、`.` 拒绝、1..30）、draft 全字段消费、**真实 `<a href>` 未被二次转义**、
**source→Requirement 关联渲染**、**Show 中断后 id 已落盘**、**复用冲突停止且不覆盖**、
**`verify_checkpoint` 在描述漂移或状态非 verified 时失败**、URL 校验与拒绝构造。

其中 `TestRealRunner` 针对**真实 `_subprocess_runner`**（patch `subprocess.run`，不触网）：
空 request 的 argv **不含** `--cli-jsonInput`、非空 request 的 UTF-8 临时文件内容与用后清理、
exit 0 + `[USE_ERROR]` 判失败且不回显原文、非零退出不重试、exit 0 无 JSON 判失败、
`[NOTICE]` 前缀 + 合法 JSON 可解析、JSON 正文内的错误字样不误判、`[API_ERROR]` 只报类别、
写请求遇网络/5xx/空输出 → `UnknownOutcome` 且**恰好调用一次**。

`TestHydratedRecovery` 使用**真实 List 形状**（列表对象无 `description`）回归：
同名但远端**改名**且 checkpoint 有真实 ID → 记 conflict 且**不新建**、不查列表；
`created_unverified` 中断后按已知 ID 恢复为 verified；
同名候选取不到详情 / 非同名条目取不到详情 → **停止不新建**；
同 key 多条 → 拒绝；**首个同名候选命中但另有一项同 key → 仍拒绝**；
`unknown_outcome` 后**新 ID** 经刷新列表 + Show 恢复；
同一进程内每个 ID **只 hydrate 一次**（2 条扫描共 2 次 Show、列表仅 1 次）。

`TestModuleRecovery` 覆盖模块恢复边界：`unknown_outcome`/`creating` 无 ID 且远端按名查不到 → 停止且
**零 CreateProjectModule**；已有 `module_id` 但远端**改名**或**列表中不存在该 ID** → 记 conflict、
零新建；创建响应含 `module_id` 而列表回读失败 → 磁盘上仍已保存该 `module_id`。

`TestDetailUrl` 覆盖已确证详情路由：`derive-url` 输出与**用户真实样本逐字节一致**；
显式无证据模板 → 拒绝构造；ID 前后附加字符（`711633141` / `171163314`）拒绝；
其它主机（`cn-north-1`、`console.huaweicloud.com`、伪后缀域名）拒绝；错项目拒绝；
列表入口无论是否给 `issue_id` 都拒绝；
敏感参数与 URL 内嵌用户名/密码拒绝；`record-url` 未知 key、缺 `issue_id`、ID 冲突/子串冒充一律拒绝，
正确链接落盘且记录 `detail_url_issue_id`；未确证路由、额外路径及出现在其它位置的 ID 均拒绝。

`status` 只读冒烟：退出码 0、UTF-8 中文正常。**注意** §1 的"0 / 0"是工程开始时的快照；
完成录入后的实况是 **12 个模块 / 205 个工作项**（本次只读复核仍为 12 / 205），
两者不可混用表述。

---

## 10. 边界与已定/未定项

- **已确证**：工作项详情 URL 路由（§5），来自用户真实样本，`derive-url` 可直接构造。
- **已确证**：`ListProjectModules` 元素字段为顶层 `module_id` / `module_name`
  （`CreateProjectModule` 200 示例与后续真实回读一致）；`ListIssuesV4` 元素字段见 §6.2。
- **已确证（工程后期实况）**：项目当前 **12 个模块 / 205 个工作项**，全部经独立 `ShowIssueV4`
  回读核对，真实响应已存入各模块 checkpoint（`remote.json`）。
  §1 的"0 / 0"仅为**工程开始时的只读快照**，不代表当前状态 —— 两者不可混用表述。
- **已确证**：模块 `description` 的上限为 255 字符，[CreateProjectModule 中国站官方文档](https://support.huaweicloud.com/api-projectman/CreateProjectModule.html)请求 Body 参数表明确标注 `0~255`（2026-10-10 复核；英文站简表未列长度，不能据此认定没有依据）。长内容放工作项描述。
- **受派人默认值**：`assigned_id` 官方非必填且未文档化默认；实测不传时服务默认归当前项目创建者
  （§6.3）。报告与验收文案禁止表述为"无人受派"。
- **列表不含 description**：来源标识只能经 `ShowIssueV4` 判定（§7.3）。因此"准备新建"前需要一次
  全量详情水合（进程内缓存，每 ID 一次）；已有 checkpoint `issue_id` 的正常续跑**不需要**列表与全量水合。
- 本模块拒绝创建 Task/Bug、拒绝未验证上级、拒绝无模块工作项、拒绝删除任何远端对象。
- 无 pip 依赖、无密钥读取/落盘/打印。
