# Plan Review

## Review Record

- Change: optimize-app-polling-conditional-get
- Reviewer: independent fresh-context subagent
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/**/spec.md, design.md, test-plan.md; relevant tests for locator feasibility and assertion scope
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE

---

# Implementation Review

## 审查范围与结论

- 审查对象：PR135 `origin/moyi-feat-get-rebased` @ `f04ccd12e094404bea65d98b4e2b7484b9ee0834`。
- 对照基线：`origin/dev` @ `4deaa38c7a2fdd6e288242f1d090c567c1f7b581`（审查期间已合入 PR131：标签重排、交接、通知前台分钟检查；PR135 的 merge-base 仍为 `bb6ae1ca8e816a495be443405fc31d8603062f20`）。
- 已读：本变更 `proposal/design/specs/tasks/test-plan`、主规格 `standard--conditional-read` 与 `frontend--field-calendar`、服务端条件读取/修订/过滤/写路径、Flutter 条件缓存/传输/协调器/日历轮询实现及现有测试。
- 约束：只读审查；未修改源码或测试，未提交、推送、合并；仅追加本文件。未新增测试，未运行 CI/生产。
- 结论：**REQUEST_CHANGES**。阻塞项是 PR131 合入后新增的标签重排写路径没有接条件读取失效；修复并完成下述 rebase/生成物对接后，结合本地定向测试可通过。

## 阻塞问题

### 1. 标签重排写路径未推进 `tasks` 修订，旧 ETag 会继续返回旧标签顺序

- 位置：`pandora_server/src/com/pandora/server/services/TagService.java` 的 `reorder(...)`（PR131 在 `origin/dev` 中新增，约 190-212 行）；PR135 只在同文件的 `edit`、`delete`、`mark` 路径调用 `invalidateTaskReads()`，合并后 `reorder` 仍没有该调用。
- 事实链：`TagService.reorder` 改写 `TagTarget.selectionOrder`；`TagTargetRepository.forTargets` 以 `r.selectionOrder,r.id` 排序；`TaskOperations.list` 通过 `tags.summaries(items)` 组装 `TaskSummaryResponse.tags`。因此标签顺序是任务列表完整表示的组成部分，顺序变化必须改变 ETag。
- 服务端表示索引只比较 `tasks` 与 `authorization` 两个 scope；`reorder` 两者都不递增。于是 `ConditionalReadGate` 仍认为索引有效，稳定命中后直接返回 304，任务列表的标签顺序会一直停留到其他任务/授权写入，违反 `standard--conditional-read`「相关写入与权限变化使旧表示失效」以及 design D1「`tasks` 覆盖…标签…」。
- 复现：创建带 A、B 两个标签的任务；`GET /api/tasks` 取得 ETag；将标签顺序改为 B、A；带旧 ETag 再请求，仍可能 304 或返回 A、B 旧顺序。
- 修复要求：在合并后的 `TagService.reorder` 成功路径中，对 `TargetType.TASK` 调用 `invalidateTaskReads()`（同一事务；`JOURNAL` 重排无需推进 `tasks`）。同时补一条服务端条件读取断言：重排后旧 ETag 必须得到 200，且新正文的 `tags` 顺序变化。修复前不能放行。

## 必要对接点

1. **先 rebase/merge 到当前 `origin/dev`**：PR135 仍基于 `bb6ae1ca`，不能按旧基线的“无冲突”结论直接合并；重点解决 `TagService` 与两份 OpenAPI/生成客户端的重叠。
2. **合并 `TagService` 时同时保留** PR131 的 `reorder` 和 PR135 的 `ConditionalReadRevisions` 注入/`invalidateTaskReads()`；不要以一侧文件覆盖另一侧。`reorder` 补上 `tasks` 失效是最低要求。
3. **重新生成契约与客户端**：PR131 新增标签重排端点，PR135 新增任务列表 `If-None-Match`/304；`pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json`、`openapi.swagger*.dart` 必须从合并后的服务端契约重新生成，不能手工在冲突中二选一。
4. **复核 PR131 通知前台检查/后台轮询**：确认其 `NotificationRepository.page(conditional: true)` 仍经同一 `FieldApi.invokeConditional`/`BackendApi`、TLS 与缓存代次；`field_app` 的 `clearConditionalCache` 与 PR135 的会话监听共同工作，不另建 HTTP/缓存。
5. **保留交接路径失效**：PR131 的 `PENDING_REVIEW` 交接拦截不改变任务表示；PR135 的 `TaskService.requestHandover/reviewHandover` 已标记 `tasks`，合并后应保留。
6. **CI/MySQL 验证**：本地未设置 `PANDORA_MYSQL_TEST=true`，以下真实库用例未运行：`TaskConditionalGetMysqlTest`、`NotificationConditionalHttpMysqlTest`、`ConditionalReadMultiInstanceMysqlTest`。合并后必须补跑；标签重排失效建议在 `TaskConditionalGetMysqlTest` 增加断言。

## 非阻塞问题

1. **日历缓存键未按 design 包含 `associatedOnly`**：`CalendarApiRepository._readTaskPage` 使用 `tasks:$rangeStart:$rangeEnd:$personId:$page:$size`，design D3 要求带 `${associatedUserId ?? 'self'}:${associatedOnly}`。当前 self 固定 `associatedOnly=true`、目标人员固定 `null`，两者互斥，因此今天不会串缓存；但键的隔离维度不完整，后续若同一 person 范围增加 `associatedOnly` 变体会静默复用。建议按 design 补全。
2. **首次构建的 15 秒计时起点早于首个请求完成**：`FieldCalendarPage._syncMonthRefreshTimer` 在页面可见时启动单次计时，而首次 `ensureLoaded` 的完成不会推进 `fullRefreshRevision`。若首轮读取耗时 T 秒，第一次定时轮询发生在“可见后 15 秒”而不是“首个请求完成后 15 秒”，与 design D5「以请求完成时刻启动单次计时」有轻微偏差。仅影响首轮；后续成功/失败均由 `_refreshVisibleMonth` 完成时重排，且不会叠加请求。建议首轮也由读取完成回调统一启动。
3. **任务列表 OpenAPI 的 200/304 响应头文档不完整**：`TaskController.list` 注释只声明了 `ETag`，未声明 `Cache-Control`/`Vary`；实际过滤器已设置，运行行为正确，仅契约文档不完整。非阻塞。

## 定向测试记录

已运行且通过（本地，未运行 CI/生产，未新增测试）：

- `flutter test --no-pub --reporter compact test/core/api/conditional_read_cache_test.dart test/core/api/backend_api_conditional_test.dart test/core/ui/load_coordinator_test.dart`
- `flutter test --no-pub --reporter compact test/field/calendar/calendar_conditional_polling_test.dart test/field/calendar/calendar_active_refresh_test.dart test/field/calendar/calendar_month_polling_test.dart`
- `flutter test --no-pub --reporter compact test/api_field/backend_api_field_api_test.dart test/api_field/calendar_api_test.dart test/api_field/notification_api_repository_test.dart`
- `.\mvnw.cmd -q "-Dtest=ConditionalGetFilterTest,ConditionalReadEarlyFilterTest,ConditionalRepresentationIndexTest" test`
- `.\mvnw.cmd -q "-Dtest=TaskOpenApiContractTest,NotificationOpenApiContractTest" test`

未运行：`PANDORA_MYSQL_TEST=true` 的 MySQL 用例、CI、生产环境。测试产生的临时生成物已清理/还原；工作区仅在追加本文件后保留 `review.md` 变更。

## 实现审查结论

VERDICT: REQUEST_CHANGES

修复阻塞项 1，并完成当前 `origin/dev`（含 PR131）的 rebase/契约重新生成后，可转为 LGTM。

---

# 修复复核与 MySQL 验证

## 复核环境

- 实际分支 worktree：`E:\AI\pandora-actions-moyi-feat-get-rebased`。
- 当前 HEAD：`bdf50f275d917cfeddde62d98f1f0199311afa46`（已 merge `origin/dev` @ `4deaa38c`）。
- 上一篇独立实现审已复制到本文件，计划审和原实现审内容保持不变，本节仅追加修复记录。
- 本节点只修改 `TaskConditionalGetMysqlTest.java` 与本 `review.md`；`TagService.java` 的修复采用实际分支现有改动，未再改源码。

## 阻塞修复核验

`TagService.reorder` 现按实际顺序变化判断：

- 对 `TargetType.TASK` 且顺序确实改变时调用 `invalidateTaskReads()`；重复相同顺序不推进修订。
- `JOURNAL` 重排不额外推进 `tasks` 修订。
- `TagServiceTest.reorderPersistsAndValidates` 已加 `ConditionalReadRevisions` mock：一次 TASK 顺序变化恰好 `mark(TASKS)` 一次，重复相同顺序及 JOURNAL 不产生额外 `mark`；该用例通过。
- 任务列表标签顺序由 `TagTargetRepository.forTargets` 的 `selectionOrder, id` 排序进入 `TaskSummaryResponse.tags`，所以该失效点与表示链一致。

在 `TaskConditionalGetMysqlTest` 新增真实 MySQL 用例：

`taskTagReorderInvalidatesRepresentationAndThenRevalidates`

- 创建带 A、B 两标签的任务，首读记录初始顺序与 ETag。
- 通过真实 `TagService.reorder` 改为 B、A，断言 `tasks` 修订恰好 +1。
- 旧 ETag 请求返回 200、新 ETag 和新顺序 B、A。
- 携带新 ETag 再请求返回 304、相同 ETag 和空正文。
- 该用例通过，说明“重排后旧 ETag 不再 304，重新计算后又稳定 304”已闭环。

## MySQL 执行记录

临时独立容器：

- 镜像：`mysql:8.4`（实际 MySQL 8.4.10）。
- 名称：`pandora-pr135-mysql-20261212`。
- 绑定：`127.0.0.1:33306`。
- 库：`pandora_test_pr135`；空 root 口令、允许远端 root。
- 通过既有 `scripts/ci/prepare_database.py::prepare_database` 流程对 `server-1.0.0.jar` 执行 baseline、V48 legacy preflight、migrate；最终 schema 版本 67。

定向测试命令：

`.\mvnw.cmd -B -ntp "-Dtest=TagServiceTest,TaskConditionalGetMysqlTest,NotificationConditionalHttpMysqlTest,ConditionalReadMultiInstanceMysqlTest" test`

定向测试结果（全部通过）：

- `TagServiceTest`：14 个，0 失败。
- `TaskConditionalGetMysqlTest`：9 个，0 失败（含新增标签重排用例）。
- `NotificationConditionalHttpMysqlTest`：13 个，0 失败。
- `ConditionalReadMultiInstanceMysqlTest`：2 个，0 失败。
- 合计 38 个测试，Failures 0、Errors 0、Skipped 0。
- 主代理侧已报告 88 项 Flutter 测试全过；本节点未重复运行 Flutter，保留其验证结果。

测试结束后已执行 `docker rm -f pandora-pr135-mysql-20261212`，确认临时容器不再存在；未保留本次启动的 MySQL 容器。

## OpenAPI/生成客户端核对

未无差别重写生成物，直接核对合并后的契约与生成结果：

- `pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json` 均同时包含：
  - `/api/tasks` GET 的 `If-None-Match` 参数和 304 响应。
  - `/api/targets/{targetType}/{targetId}/tags/order` PUT。
- `pandora_actions/lib/core/api/generated/openapi.swagger.dart` 同时存在任务列表 `ifNoneMatch` 与 `apiTargetsTargetTypeTargetIdTagsOrderPut`；chopper 文件也有对应 `If-None-Match` 和标签重排方法。
- 两端的标签重排与条件读取没有互相覆盖，无需重新生成。
- `TaskOpenApiContractTest`（10 个）与 `NotificationOpenApiContractTest`（1 个）通过，契约快照的服务端/客户端双份检查均成功。

## 结论

**LGTM（无阻塞）。**

先前实现审中的三项非阻塞观察仍保留，不影响本次合并：

1. `CalendarApiRepository._readTaskPage` 缓存键未包含 design 要求的 `associatedOnly`；当前 self/target 互斥，暂无实际串缓存。
2. 首次构建的 15 秒计时起点早于首个请求完成，仅影响首轮计时。
3. 任务列表 OpenAPI 的 200/304 响应头文档仍只声明 `ETag`，实际响应已由过滤器设置。

未提交、未推送、未触发 CI/生产；本次 MySQL 验证使用一次性容器并已清理。

## ???????

- ???????? `origin/dev` ? PR131???????????????
- ?????????????????? MySQL ??????? DSH ????????
- ???????? 75 ? Flutter ?????????????????????????????????????????????????? 88 ? Flutter ???????
- ????? OpenAPI ?????????????????????????????????????????????
- ?? `2026-12-11-optimize-app-polling-conditional-get` ?????? Requirement ?????????????????????????????? test-plan ???
- ?? MySQL ?????? 38 ?????????????? 0??? MySQL ??????

VERDICT: APPROVE
