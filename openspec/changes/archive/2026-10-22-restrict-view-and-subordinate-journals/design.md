# 设计

## D1 视图过滤放在 `GET /api/tasks` 的参数上，不改默认集合

视图页是唯一调用 `GET /api/tasks` 的界面（首页与个人十大任务走 `/api/tasks/assigned/*`）。因此只新增可选参数 `associatedOnly`，由视图页传 `status=IN_PROGRESS&status=CLOSED&associatedOnly=true`：

- 「已审核通过」直接落到 `TaskStatus.enteredExecution()` 的两种状态（`IN_PROGRESS`/`CLOSED`）。管理员与创始人创建的任务免审直达 `IN_PROGRESS`，按状态口径同样视为已通过。
- 「我参与」落到 `task_user` 的有效关联行，且显式排除 `creatorId = 操作者`，避免「自己创建 + 自己也被关联」的任务出现。
- 不改默认值，`GET /api/tasks` 的既有调用与规格场景保持有效；过滤条件与权限范围、逻辑删除、状态、关键词、日期交集在 SQL 层 AND，`count` 与取页共用同一谓词。
- 不在前端剔除：规格 `frontend--field-calendar` 已要求服务端在状态等既有条件之上过滤，客户端先取全量再筛选会破坏分页与 `total`。

## D2 下级日志列表用新端点与新 DTO，不改既有日志读取契约

`GET /api/journals` 必须带 `creatorId`，`JournalView` 也不含姓名。若把姓名塞进 `JournalView`，所有日志读取的响应都会变化，历史列表、首页摘要与只读全文的契约都要跟着复核。

改为新增 `GET /api/journals/subordinates` 与 `JournalScopeView(id, content, creatorId, creatorName, positionName, date)`：

- 权限复用 `JournalAccess.scope(actor)`：`mng` 覆盖全部，`hie` 覆盖本人与职位严格更低者，`slf` 只覆盖本人，`stp` 直接拒绝。
- 集合再排除 `creatorId = 操作者`，即「下级」而非「可见范围」。
- 姓名与职位来自与 `app_user` 的连接查询，不新增表、不改权限矩阵；`jrnl` 的查看准则本来就是「自己及下属」，本次只是把该范围开放成只读列表。
- 排序 `date desc, id desc`，与既有分页口径一致。

## D3 前端页眉入口与子视图，复用历史列表范式

日志页页眉已经由 `journalFaceHeaderActions(context)` 提供动作列表，新增一个动作即可，不新增底部顶层入口。子视图沿用 `/journal/history` 的形态（独立路由、只读列表、点条目进只读全文），路由为 `/journal/subordinates`：

- 列表读取新端点，缺省最近十个业务日，滚动分页。
- 每条显示「姓名 · 职位」「日期」「正文摘要」，摘要按行数截断，不提供搜索与筛选（与历史列表一致）。
- 空态与失败态分开：空集合显示「暂无可查看的下级日志」，失败显示可重试错误，避免把读取失败当成没有日志。
- 客户端不做下属推断：`SessionUser` 只有展示用职位名，权限矩阵不暴露给客户端，服务端返回什么就显示什么。

## D4 月视图只补测试，不改渲染

跨天条的合并与分轨已在 `CalendarTaskLayout.monthBandLayout` 实现，本次只补未覆盖的边界：跨月（月末落进相邻月份日期格）、跨年（12 月 → 次年 1 月）、闰年 2 月网格、4 周月网格、同一天三条跨天任务与单日任务共存时的省略号位置，以及页面级「点相邻月份日期格仍进入对应周」。

测试用既有 helper（`fixedClock`、`calendarTask`、`pumpCalendarPage`），不引入 golden 或新依赖；同时在 `frontend--field-calendar/test-plan.md` 的场景映射表登记新增用例。

## D5 契约快照与生成客户端同步刷新

后端增加参数与端点后，`pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 与 `lib/core/api/generated/` 必须一起刷新，否则 `contract` 检查会判定漂移。刷新顺序按 `scripts/ci/check_contract.py`：构建 jar → 启动服务导出 `/v3/api-docs` → 写两份快照 → `scripts/generate-clients.sh` → `git diff` 必须干净。

## 限制

- 视图页不再显示本人创建的任务，即使本人也在关联人中；这是需求原文的口径，若业务希望「我创建且我参与」保留，只需去掉 SQL 中的创建者排除条件。
- 下级日志列表是只读视图，不提供按人筛选或关键词搜索；人事目录接口（`GET /api/users`）返回全员，不能拿来在客户端筛下级。
