# CodeArts Req 需求规划（mind / gantt）落地证据

范围：`openspec/codearts/planning/api/`（本代理独占）。项目：**爱与正义的火箭队**
`63a38a7675b34b5a8dfec42659837fe6`（`project_type=scrum`）。
本轮**只**创建/复用两个规划、**只关联既有 12 个 Epic**、**只改这 12 个 Epic 的起止日期**。

---

## 0. 结论摘要（真实远端结果）

| 规划 | 类型 | 真实 plan_id | 规划项回读 | 状态 |
|---|---|---|---|---|
| 项目需求总览 | `mind` | `61107cb2bddd4fc0877879a8231f2054` | 恰好 12 个既有 Epic（全部 `tracker.id=5`） | verified |
| 四周整组走向（暂定） | `gantt` | `5ed23b7f6669474583a8cb9b33599ea8` | 恰好 12 个既有 Epic（全部 `tracker.id=5`） | verified |

* 两个规划创建前项目规划数为 **0**（`ShowScrumPlansByCondition` → `total="0"`, `minds="0"`, `gantts="0"`），
  故均为**新建**（无同名可复用项），创建后回读 `total="2"`。
* 关联 API `ImportScrumIssueToPlan` 对 **mind 同样被服务接受**（`{"status":"success"}`），
  回读规划项为 12 个 Epic；不存在"mind 无法关联"的限制。
* 12/56/137 层级真实引用：规划项 = 12 Epic；这 12 个 Epic 在项目真实工作项层级下的后代
  = **56 Feature + 137 Story**；项目 Epic/Feature/Story 总数 = **205**，与既有 checkpoint 完全一致。
* 12 个 Epic 的 `begin_time` / `end_time` 已按父代理已接受的
  `../schedule/schedule-draft.json` 逐项写入并回读一致；**非日期字段逐项比对零差异**（`problems: []`）。
* 未新建/未删除任何工作项；未写受派人；未改状态/标题/层级/描述/模块/优先级/严重程度/工时/自定义字段。
* 全部 32 个新增离线测试通过；其中 3 个由统筹代理补充，覆盖业务失败和错误规划身份。既有 `scripts/tests/test_codearts_req.py` 74 个测试仍全绿（未改主工具）。

---

## 1. 官方接口与完整字段要求（本轮实际使用）

来源：中国站官方文档，本仓库记录字段摘要与实际调用结果，不保留下载的整篇正文。

[规划列表](https://support.huaweicloud.com/api-projectman/ShowScrumPlansByCondition.html)、
[创建规划](https://support.huaweicloud.com/api-projectman/CreateScrumPlanToProject.html)、
[规划详情](https://support.huaweicloud.com/api-projectman/ListPlanInfo.html)、
[关联工作项](https://support.huaweicloud.com/api-projectman/ImportScrumIssueToPlan.html)、
[规划工作项查询](https://support.huaweicloud.com/api-projectman/ListIssuesInPlanByCondition.html)、
[修改工作项](https://support.huaweicloud.com/api-projectman/UpdateIssueV4.html)。

| 接口 | Method / URI | 请求要点 | 本机 CLI 是否内置 |
|---|---|---|---|
| `ShowScrumPlansByCondition` | `POST /v3/plan/{project_id}/managements` | body：`page_no`(必)、`page_size`(必,1..200)、`search`、`user_ids`、`sort`、`type`(`gantt`\|`mind`) | ✅ 内置 |
| `CreateScrumPlanToProject` | `POST /v3/plan/{project_id}/management` | body：`name`(必)、`type`(必,`gantt`\|`mind`,默认 `mind`) | ✅ 内置 |
| `ListPlanInfo` | `GET /v3/plan/{project_id}/{plan_id}/info` | 仅路径参数 | ❌ 缺口 |
| `ImportScrumIssueToPlan` | `POST /v3/plan/{project_id}/{plan_id}/issue` | body = **`Array of integers`**（工作项 ID 列表），**上限 100** | ❌ 缺口 |
| `ListIssuesInPlanByCondition` | `POST /v3/plan/{project_id}/{plan_id}/issues` | body：`show_type`(`list`\|`tree`)、`subject`、`pageNo`、`pageSize`、`tracker_id` | ❌ 缺口 |
| `UpdateIssueV4` | `PUT /v4/projects/{project_id}/issues/{issue_id}` | body 全字段**均非必填**，见 §6 | ✅ 内置 |

官方文档中**没有**"把既有工作项加入 mind 规划"的其它接口；mind 侧的 `CreateEpicIssue`
（`POST /v2/issues/create`，可带 `plan_id`）是**新建**工作项，本轮**禁止使用**（会新建需求）。
`ListPlanByCondition`（`POST /v3/plan/{project_id}/{plan_id}/addable-issues`，"查询当前规划可添加的工作项列表"）
是 UI "添加Epic / 添加已有工作项" 的候选列表接口，未在本轮调用。

**控制台入口（不编造路由）**：官方用户指南的导航是
`项目主页 → 工作项 > 需求管理 > 规划 → 规划 → 思维导图规划 / 甘特规划`。
已验证可用的深链只有工作项列表
`https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/list`；
规划页签的深链未见官方文档明示，故不给出未经证据的 URL。

---

## 2. KooCLI 覆盖缺口与处理（重要，可一键还原）

**实测结论**：本机 KooCLI `7.2.12` 的 ProjectMan 元数据**不含** `ImportScrumIssueToPlan`、
`ListIssuesInPlanByCondition`、`ListPlanInfo`。证据（可复现）：

```
hcloud ProjectMan --help                 # Available Operations 中无这三个
hcloud ProjectMan ImportScrumIssueToPlan --help
  → [USE_ERROR]不支持的operation:ImportScrumIssueToPlan
hcloud APIExplorer ListApis --productshort=ProjectMan --name=ImportScrumIssueToPlan
  → count=0（官方 API Explorer 目录亦未收录该 CLI/SDK 项）
%USERPROFILE%\.hcloud\metaRepo\template\projectman\apis_cn.json 中无这三个 Name
```

已排除的替代通道：`hcloud --help` 无通用 HTTP/自定义 API 入口；`hcloud ProjectMan --help` 全量
operation 无"加入规划"类操作；`hcloud CodeArtsReq` 服务不存在；
`hcloud meta clear` + 重新拉取在线元数据、`hcloud meta download` 离线包均仍无这三个接口。

**处理方式（显式、可审计、可还原）**：`plan_tool.py metadata ensure` 把这三个**官方文档化**接口的
URI/Method/参数写入本机 KooCLI 元数据缓存（备份 `apis_cn.json.planning-backup`），
继续使用**官方 CLI + 现有认证**发起请求；**不改认证配置、不读凭据、不输出 token、不使用 cookie**。
`plan_tool.py metadata revert` 一键删除模板并还原 `apis_cn.json`。

写入本机缓存的三个定义（与官方文档逐字对应）：

| Operation | Path | Method | Params |
|---|---|---|---|
| `ListPlanInfo` | `/v3/plan/{{project_id}}/{{plan_id}}/info` | GET | `project_id`(path), `plan_id`(path) |
| `ListIssuesInPlanByCondition` | `/v3/plan/{{project_id}}/{{plan_id}}/issues` | POST | + body placeholder |
| `ImportScrumIssueToPlan` | `/v3/plan/{{project_id}}/{{plan_id}}/issue` | POST | + body placeholder |

**正确性交叉验证**：用不存在的 plan_id 调用三个接口，均返回**服务端业务错误**
`DEV_21_466679 规划不存在或已删除`（而非 `[USE_ERROR]`），证明端点、鉴权、请求形态均已被服务端接受；
随后用真实 plan_id 调用全部成功。
`ImportScrumIssueToPlan` 的**原始数组 body** 由 `client.call(..., body=[int, ...])` 经 `--cli-jsonInput`
原样发出（`{"path":{...},"body":[71163304,...]}`），写操作**单次尝试**。

---

## 3. 执行记录（真实调用顺序）

| 步骤 | 命令（`plan_tool.py`） | 结果 |
|---|---|---|
| 1 | `metadata ensure` | 三个缺口接口已登记（幂等） |
| 2 | `status` | 期望树 12/56/137；规划列表为空（`total="0"`） |
| 3 | `ensure-plan --type mind --apply` | 新建 mind `61107cb2bddd4fc0877879a8231f2054`；回读 `ListPlanInfo` 一致 |
| 4 | `assoc --key plan.mind --apply` | body=`[12 个 Epic ID]` → `{"status":"success"}` |
| 5 | `readback --key plan.mind` | 规划项 = 12 Epic；层级 56/137；`ok: true` |
| 6 | `ensure-plan --type gantt --apply` | 新建 gantt `5ed23b7f6669474583a8cb9b33599ea8`；回读一致 |
| 7 | `assoc --key plan.gantt --apply` | `{"status":"success"}` |
| 8 | `dates`（dry-run） | 12 项均为 `begin/end = null`，决策 `write` |
| 9 | `dates --apply` | 12 项 `written`，`problems: []` |
| 10 | `readback --key plan.gantt` | `ok: true` |
| 11 | `report` | 真实结果写入 `remote-plans.json` 的 `summary` |
| 12 | `verify` | `{"problems": [], "ok": true}`（重新只读核对规划、规划项、日期、非日期字段） |

**失败与恢复（真实发生一次）**：`CreateScrumPlanToProject` 的首次响应解析未取到 `id`
（官方 `result` 既可能是对象也可能是 `{plans:[...]}`）。因为写前已落 `creating` 意图、写后落
`created_unverified` 并**保存完整原始响应**，恢复路径是"先查询、按已存响应认领 ID、再回读验证"，
**没有重建**。归属逻辑已修正为 `plan_object_of()` 并有离线用例。

---

## 4. 规划项与层级回读（12/56/137）

* `ListIssuesInPlanByCondition`（`show_type=tree`，`pageSize=100`）回读两个规划的规划项：
  **恰好 12 条，全部 `tracker.id=5`**，与白名单 `missing=[] / unexpected=[]` 完全一致。
* 实测语义：`ImportScrumIssueToPlan` 只把 **Epic** 写成规划项；Feature/Story 通过工作项自身
  父子层级随 Epic 呈现（与官方用户指南"移出 Epic 会连同其所有子工作项"一致）。
* 同一时刻真实回读项目工作项（`ListIssuesV4`, tracker 5/6/7）构建层级：
  项目合计 **205**；从规划内 12 个 Epic 可达 **56 Feature + 137 Story**，与期望完全相等。

12 个 Epic 真实 ID：`71163304, 71163315, 71163316, 71163317, 71163452, 71163458, 71163459,
71163523, 71163524, 71163525, 71163555, 71163556`。

---

## 5. 12 个 Epic 的暂定日期结果（逐项回读）

来源：父代理已接受的 `../schedule/schedule-draft.json`（只读）。窗口 `2026-10-12 ~ 2026-11-08`。
日期为**暂定周区间**，只代表整组四周走向；60 人天是**可用容量**，不是估算或承诺。

| 模块 | Epic ID | begin_time | end_time | 写前状态 | 写后回读 |
|---|---:|---|---|---|---|
| 用户 | 71163316 | 2026-10-12 | 2026-10-25 | 空 | 一致 |
| 职位—权限实体关系 | 71163315 | 2026-10-12 | 2026-10-25 | 空 | 一致 |
| 部门 | 71163523 | 2026-10-12 | 2026-10-18 | 空 | 一致 |
| 团队 | 71163524 | 2026-10-12 | 2026-10-18 | 空 | 一致 |
| 用户—部门关系 | 71163556 | 2026-10-19 | 2026-10-25 | 空 | 一致 |
| 用户—团队关系 | 71163555 | 2026-10-19 | 2026-10-25 | 空 | 一致 |
| 目标 | 71163304 | 2026-10-19 | 2026-10-25 | 空 | 一致 |
| 任务 | 71163452 | 2026-10-19 | 2026-11-01 | 空 | 一致 |
| 任务—用户关系 | 71163525 | 2026-10-26 | 2026-11-01 | 空 | 一致 |
| 日志 | 71163459 | 2026-10-26 | 2026-11-08 | 空 | 一致 |
| AI 分析报告 | 71163458 | 2026-10-26 | 2026-11-08 | 空 | 一致 |
| 公共能力 | 71163317 | 2026-10-12 | 2026-11-08 | 空 | 一致 |

* 写前 12 项 `begin_time` / `end_time` **均为空**，因此不存在"已有其它值"的冲突；
  若存在其它值，工具会 `stop` 并记录 `conflict`，**不覆盖**（离线用例已覆盖该分支）。
* **未写受派人**：`assigned_id` 一个都没传；`assigned_user` 保持平台建单默认（创建者）。

---

## 6. `UpdateIssueV4` 字段与"是否会影响既有规格描述"

官方 `UpdateIssueV4` Body 参数：`actual_work_hours`、`assigned_id`、`begin_time`、
`description`、`developer_id`、`domain_id`、`done_ratio`、`end_time`、`expected_work_hours`、
`iteration_id`、`module_id`、`name`、`new_custom_fields`、`parent_issue_id`、`priority_id`、
`severity_id`、`status_id`、`tracker_id`——**全部"否"（非必填）**。

* 因此**不需要**整 payload 回填：本轮每项只发
  `{"begin_time": "...", "end_time": "..."}` 两个字段（离线用例断言 body 仅含这两个键）。
* 关键字段口径：`begin_time`/`end_time` = `YYYY-MM-DD` 字符串；`assigned_id` = **处理人的数字 ID**
  （成员列表里的 `user_num_id`，不是 32 位 UUID）；本轮的 `user_id` 型 UUID 与 `assigned_id` 不可混用。
* **风险与已验证的护栏**：官方文档未声明 PUT 对缺省字段的语义（"不修改" vs "置空"），
  故本轮以**实证**约束：写前 `ShowIssueV4` 全量快照 → 最小 payload 写入 →
  写后再次 `ShowIssueV4` → **逐项比对除 `begin_time`/`end_time`/`updated_time` 以外的所有字段**。
  实测 12/12 项差异为 0，其中包含完整 `description`（含来源标识与规格关联正文）、
  `tracker`、`parent_issue`、`module`、`status`、`priority`、`severity`、`name`、`story_point`、
  `custom_fields`、`expected_work_hours` 等，说明缺省字段**没有被置空**。
* 仍建议下一阶段：任何进一步批量写日期前，保留"快照→最小 payload→回读比对"三步护栏；
  不要改用全量 payload 覆盖。

**甘特绑定规划项**：由 `ImportScrumIssueToPlan` 完成（不是 `UpdateIssueV4`）。
`UpdateIssueV4` 的 body **没有 `plan_id`**，无法用来把工作项加入规划。

---

## 7. 可复现命令

```powershell
$py = "E:\Miniconda3\python.exe"; $t = "openspec/codearts/planning/api/plan_tool.py"
& $py -B $t metadata status                 # 缺口接口登记状态（不修改本机缓存）
& $py -B $t status                          # 只读：规划列表 + 期望树规模
& $py -B $t ensure-plan --type mind  --apply
& $py -B $t ensure-plan --type gantt --apply
& $py -B $t assoc --key plan.mind  --apply
& $py -B $t assoc --key plan.gantt --apply
& $py -B $t readback --key plan.mind
& $py -B $t readback --key plan.gantt
& $py -B $t dates                 # dry-run（只读快照 + 决策）
& $py -B $t dates --apply         # 只写 12 个 Epic 的起止日期
& $py -B $t verify                # 最终只读回读
& $py -B $t report                # 刷新 remote-plans.json 的 summary
& $py -B "openspec/codearts/planning/api/tests/test_plan_tool.py"    # 32 个离线测试
& $py -B $t metadata revert       # 如需回到原生 KooCLI 元数据
```

`remote-plans.json`（复用 `scripts/codearts_req.py` 的 `Checkpoint`）保留：写前 `intent`/`intent_at`、
真实 `plan_id`、原始响应、`readback.*` 回读计数、每个 Epic 的 `before_non_date` / `after_non_date`
快照与 `problems`，以及人读摘要 `summary`。

---

## 8. 边界、未做与未决

* **未做**：未新建/未删除任何 Epic/Feature/Story/Task/Bug；未改需求描述、状态、标题、层级、模块、
  优先级、严重程度、工时、自定义字段；未写受派人；未改 Feature/Story 的日期；未创建任何测试/多余规划；
  未执行 Git、未归档、未改主 SPEC / `QUESTIONS.md`、未改 `scripts/codearts_req.py`、
  未写 `planning/schedule/`（仅只读其已接受的草稿）。
* **未决/限制**：`ListIssuesInPlanByCondition` 的 `pageSize` 实测上限为 **100**（≥200 报
  `DEV_21_401001 参数错误`），已在工具内夹紧并分页；规划项只含 Epic（Feature/Story 不在规划项内）；
  日期为暂定，`2026-10-12` 起始日本身仍是未确认假设（沿用排期草稿口径）。
* **本机状态副作用（可还原）**：为打通 CLI 缺口，写入了 3 个元数据模板并登记 3 条 `apiList` 条目，
  备份为 `~/.hcloud/metaRepo/template/projectman/apis_cn.json.planning-backup`。
  运行过官方 `hcloud meta clear` / `hcloud meta download`（仅刷新 CLI 自身缓存，未改认证配置）。
