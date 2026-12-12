# Plan Review

## Review Record

- Change: add-load-test-auth-tasks
- Reviewer: Independent fresh-context Anvil reviewer (review_load)
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, design.md, test-plan.md (skip_specs: true, no delta specs). Baseline: Pandora后端压力测试方案.md 必需项。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- design.md:13 建议在公共参数模板记录角色分布、固定页大小和组合筛选值，便于混合场景复用。

## Verdict

VERDICT: APPROVE

---

# Plan Review — 2026-12-12 独立复审

> 本段是当前生效的审查结论；以上内容为历史记录，按原样保留。本次审查未运行负载测试、未修改生产配置、未实现或改动任何计划文件。

## Review Record

- Change: add-load-test-auth-tasks
- Reviewer: Independent fresh-context Anvil reviewer（本次复审会话；未参与该计划编写）
- Access: read-only；本文件是唯一工作区文件写入。未改 proposal/design/test-plan/tasks，未实现脚本，未运行负载测试，未改生产配置。
- Reviewed plan: proposal.md、design.md、test-plan.md、.openspec.yaml（`skip_specs: true`，无 delta specs）。对照基线：`Pandora后端压力测试方案.md`；Anvil 规则：`openspec/schemas/anvil/schema.yaml`、`templates/review.md`、`templates/test-plan.md`。
- Context read: `tasks.md`（仅核对历史意见吸收与计划—任务一致性，不评判任务完成）；只读核对可执行性的源码：`pandora_server/src/com/pandora/server/controller/AuthController.java`、`TaskController.java`、`requests/AuthDtos.java`、`requests/PageResult.java`、`services/shared/Paging.java`。
- Prior review disposition: 既有记录的唯一非阻塞建议（`design.md:13` 记录角色分布、固定页大小和组合筛选值）已落入 `tasks.md:5` 的 1.1 公共参数模板；视为已吸收。既有 `VERDICT: APPROVE` 是历史结论，不是本轮结论。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- **`design.md:13`、`tasks.md:5`、`test-plan.md:13`：任务列表的数据基线未定义，预期 ID 集合/总数/深页断言不可复现。** `design.md:13` 只写“预置员工、部门负责人、跨部门不可见任务和可见对照集”，没有目标数据量、部门/团队分布、各角色可见/不可见任务数、深页页码和基线恢复方式；`tasks.md:5` 已承接角色分布、固定页大小和筛选值，但未承接目标数据量、可见集规模和重置口径。`Pandora后端压力测试方案.md:20` 要求模块 A 先确定目标数据量，`:37` 要求记录员工数、组织分布和任务量，`:51` 要求预置多个部门及不同规模任务，`:22` 要求各档恢复数据基线。修正：在 design 增加“数据基线”小节，写明部门/团队数、员工数及角色分布、每角色/部门任务数、跨部门不可见与可见对照集数量、page size（引用 1.1）、深页页码、固定排序键、快照/恢复命令及每档执行人；在 tasks 1.1 增加产出与恢复该基线的步骤；若任务列表只读，明确只需重置会话/审计。
- **`test-plan.md:12-13`：一个 `task-list` 检查合并默认页、组合筛选和深页，未定义“各组”，无法分别断言和比较 P95。** 基线 `Pandora后端压力测试方案.md:51` 明确“将深页请求另设场景”，`:30` 要求默认列表与常用组合筛选固定分页。当前断言只写“按角色分别请求默认页、组合筛选和深页……记录各组 P95”，没有角色×查询类型矩阵、请求参数、page/size、预期 total/ID 集合/`last`、样本数；若在同一检查内不加独立 sample label，P95 会被合并，即使加也没有在计划中定义组名和输入，无法核对。修正：拆成 `task-list-default`、`task-list-filter`、`task-list-deep`（或至少三个独立 transaction controller/sample label），逐组写明 `GET /api/tasks` 参数、角色、page/size、预期 total/ID 集合/`last`、样本数和 P95；若共用线程组，在 Coverage note 说明共享样本和未覆盖项。
- **`design.md:15`、`tasks.md:12-13`：报表字段和原始证据不足，验收表无法逐列交付。** 设计只列并发人数、样本数、平均耗时、P95、RPS、错误率；缺少基线 `Pandora后端压力测试方案.md:69` 的“有效采样时长”和“错误类型”，也未说明 `:23` 要求的原始记录/分档结果；`tasks.md:13` 的“脱敏证据”没有定义 JTL/CSV、JMeter 配置和环境清单（`:37` 的代码提交、部署配置、机器规格、连接池配置）。修正：在 design/report 模板增加“场景/接口、并发 VU、有效采样时长（排除预热）、样本数、平均、P95（由原始样本按组计算）、吞吐量、错误率、错误类型（HTTP 状态/业务码/超时/断言）、批次窗口、run ID”；tasks 2.3 明确保留每档 JTL/CSV、JMX/参数、commit、部署配置、机器规格、池配置，并按 run ID 归档。
- **`test-plan.md:9`、`design.md:13`、`tasks.md:6`：登录“可用于本人会话”没有落成可证伪的探测断言。** 断言只写“令牌非空且可用于本人会话”；`tasks.md:6` 只说“独立会话探测”，`design.md:13` 只写“令牌按线程隔离”，`test-plan.md:9` 只写“排除会话探测耗时”，没有定义探测请求或“本人”的判据；仅断言 200 无法排除拿到了其他账号的有效 token。基线 `Pandora后端压力测试方案.md:50` 要求检查登录成功及会话可用。修正：明确探测 `GET /api/auth/me`，断言 200 且 `data.user.userId`/`username` 等于该线程分配的账号；把探测放在独立 sample label，登录计时仍排除探测耗时。

### Non-blocking

- **`design.md:13-14`、`test-plan.md:9`：计时与样本口径需补。** 持续场景只写预热 1 分钟、采样 10 分钟，风险段只说“分离预热及夹具请求”，未写 task-list 线程组的 ramp-up、循环/思考时间、预热样本如何标记/剔除；按当前“每人一次、单批次”的写法，10/30/50 档只有 10/30/50 个登录样本，n=10 的 P95 接近最大值；若计划多批次，应在 1.2 写明。建议在 JMX 参数表和报告口径中写明线程组形状、样本剔除规则，并注明登录 P95 的样本量限制，不与 10 分钟稳态任务列表 P95 直接横比。
- **`design.md:14-15`：混入模块 B 的 304/通知阈值和 A/B 联合采集表述。** `design.md:15` 的“合法 304 计成功”和“通知 P95 300 ms”属于模块 B（`add-load-test-notifications-journals`）；`design.md:14` 的“两组设施同步采集模块 A、B 的流量”是跨 change 协调。建议标注为跨模块参考或移到共享说明，使本 change 的 design/test-plan 只保留登录和任务列表的验收边界。

## Verdict

VERDICT: REVISE

---

# 同步 dev 后的补充审查 — 2026-12-12

## Review Record

- 同步方向：`dev → test/backend-performance-plans`，PR #134 保持独立交付。
- 同步基线：`origin/dev` 为 `b4f32bfe16c639248119e7a26e531647734e10c5`，已包含 PR #131 与 PR #135；合并记录为 `c01692af`，原始计划提交 `63b0a4f5` 保留。
- 当前依据：`openspec/specs/standard--conditional-read/spec.md`、`openspec/specs/frontend--field-calendar/spec.md`、`openspec/specs/frontend--field-background-notifications/spec.md`，以及下列实际实现。
- 本段补充主线新增行为对计划的影响；上轮列出的数据基线、采集通道、报表和执行步骤缺口继续按原意见修订。

## Findings

### Blocking

1. **任务列表压测需要区分完整读取与实际条件轮询。**
   - 依据：`standard--conditional-read / 客户端只在实际轮询且有缓存时发送条件请求`、`frontend--field-calendar / 月视图 15 秒轮询使用条件读取`；实现为 `CalendarApiRepository._readTaskPage`、`ConditionalReadGate` 和 `NotificationConditionalGetFilter`。`GET /api/tasks` 现在支持 `If-None-Match` 与提前 304。
   - 修正 `design.md` 的任务组和 `tasks.md` 1.3：保留员工/负责人各自默认页、组合筛选和深页的普通 GET 基线；另为每个实际轮询查询定义首读 200、稳定条件读取、影响返回表示的业务变更后重读三个阶段。缓存按账号/会话、端点、完整查询与分页隔离，用首读 ETag 发条件请求。进入页面、返回页面和主动刷新沿用普通 GET。
   - `test-plan.md` 将普通读取、稳定轮询和变更后的完整重算映射到独立 sample label；条件查询的角色、筛选、页码、页大小与 A 提供给 B 的公共参数一致。分别记录 200/304 数量、P95、吞吐与错误；304 校验相同 ETag 和空正文，影响表示的变更校验 200、新正文/ETag 及原角色可见集合、total 和顺序。无关写入后相同表示可以继续 304。
   - 总方案的任务列表、混合办公和结果记录段落同步采用上述分类。原 review 中“304 仅属于模块 B”的范围建议由本条更新，任务轮询现已纳入模块 A。

2. **稳定 304 的测量应区分服务端表示预热与完整重算。**
   - 依据：`ConditionalReadGate.begin/find/record`、`ConditionalRepresentationIndex`、`ConditionalReadRevisions.snapshot`。索引按账号/会话、查询和分页建立，单实例容量为 1024；认证、当前必要权限和共享修订读取仍执行。进程重启、容量淘汰或相关修订变化后会重新计算完整结果，相同结果仍可在响应阶段得到 304。
   - 在 `design.md` 与 `tasks.md` 1.1/2.1 定义同一账号和查询的预热顺序、所访问实例和冷/热状态，分开记录普通 200、稳定命中 304 和失效后重算样本。将任务列表/关联查询次数与响应状态按同一运行窗口对齐，直接核对稳定命中时完整读取被跳过；认证/权限/修订 SQL 单列。任务完整查询的原参考目标保留，304 的结果单列。
   - 将这些参数与 sample label 作为公共约定交付模块 B、设施 A 和设施 B，沿用现有业务路径施加变更。

## 任务状态核对

- 本 change 的 tasks 1.1～1.3、2.1～2.3 共 6 项仍待实施。当前已交付计划文档；performance/ 对应脚本、采集文档、试跑及分档证据尚未产生，保留现有未勾选状态。
- 主线 `optimize-app-polling-conditional-get` 已归档，12 项完成标记随本次同步保留；`task-tags-handover-notification-timing` 的 Android 真机复验 3.3 保持待办。
- test-plan 的勾选按具体检查与断言映射核对；本 change 尚待创建的 performance/ 检查保留未勾选。

## Verdict

VERDICT: REVISE

---

# 修订计划独立复审 — 2026-12-12

## Review Record

- Change: add-load-test-auth-tasks
- Reviewer: 独立 Anvil 评审，未参与方案修订。
- Access: 只读，唯一写入为本评审记录。
- Reviewed plan: proposal.md、design.md、test-plan.md，交叉核对 tasks.md 和历次 review；无 delta specs。基线 origin/dev b4f32bfe。
- Invalidation scope: 需求、场景、设计、映射、检查定位、断言范围或 Coverage note 的语义变动使结论失效。仅重新核对未变动的勾选或外部运行结果不影响本结论。
- Scope limit: 仅评审计划。实现、任务完成标记、测试执行和归档就绪均在范围之外。

## Findings

### Blocking

- `design.md:25–33`、`test-plan.md:26–30` 为负责人深页同时规定 `page=2/last=false` 与 `page=29/last=true`，后者目前放在 Coverage note，不能作为同一映射的确定断言。将角色页码和 last 合并进唯一矩阵，并把同 ETag/空正文、独占窗口列表 SQL 为 0、变更后重算的断言放入 Assertion scope 或对应检查。

### Non-blocking

- 登录本人探测、任务数据规模及原始报表记录已补齐。

## Verdict

VERDICT: REVISE


---

# 阻塞项修订后的独立复审 — 2026-12-12

## Review Record

- Change: add-load-test-auth-tasks
- Reviewer: 独立 Anvil 评审，未参与方案修订。
- Access: 只读，唯一写入为本评审记录。
- Reviewed plan: proposal.md、design.md、test-plan.md，交叉核对 tasks.md 与前一轮阻塞项；无 delta specs。基线 origin/dev b4f32bfe。
- Invalidation scope: 需求、场景、设计、映射、检查定位、断言范围或 Coverage note 的语义变动使结论失效。
- Scope limit: 仅评审计划。实现、任务状态、测试执行和归档就绪均在范围之外。
- Resolved: `design.md:25–35` 与 `test-plan.md:26–32` 对齐员工第 2 页和负责人第 29 页，两组均断言末页；条件读取断言已列明同 ETag、空正文、独占窗口列表 SQL 为零及变更后的新正文与 ETag。

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE
