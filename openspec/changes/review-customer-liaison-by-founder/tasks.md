# Tasks

## 1. V67.1 数据迁移与 CHECK 约束

- [x] 1.1 扩展 `Liaison` 实体与持久化字段：`status`（PENDING/APPROVED/REJECTED）、`reviewerUserId`、`reviewedAt`、可选 `reviewComment`；创建入口按创始人/非创始人分流，创始人免审查写 `reviewerUserId=作者`、`reviewedAt=免审查时刻`，员工 `PENDING` 时 reviewer/reviewedAt 为空；验证：加载结果为九字段投影，`backend--customer-liaison / 对接记录最小字段与稳定排序 / 最小字段往返` 的断言可通过。
- [X] 1.2 编写 V67.1（`V67_1__customer_liaison_review.sql`）迁移的 liaison 部分：`status NOT NULL DEFAULT 'APPROVED'`、显式历史回填、`ck_liaison_status` CHECK、新增 reviewer/reviewedAt/reviewComment 列；历史行无审核事实，reviewer/reviewedAt 保持 NULL，不伪造；不增加会拒绝历史行的 status-reviewer 非空 CHECK；保留现有省略 status 的 JDBC 插入 fixture 走默认值，PENDING/REJECTED/免审查终态测试使用显式 insert 重载；验证：`backend--customer-liaison / 对接记录最小字段与稳定排序 / 迁移回填与状态约束` 的 `V67_1BackfillsLiaisonStatusApprovedAndEnforcesCheck` 通过（真实 MySQL/Flyway）。
- [X] 1.3 编写 V67.1（`V67_1__customer_liaison_review.sql`）迁移的 notification 部分：同时 drop/recreate `ck_notification_type`、`ck_notification_event`、`ck_notification_target_event`；`ck_notification_target_event` 的 TASK 分支使用任务事件显式全集，JOURNAL 分支保留 comment_id 条件，CUSTOMER_LIAISON 分支仅接受三事件；验证：`backend--notification / 任务审核与查看型事件具有明确分类 / 通知 CHECK 容纳 CUSTOMER_LIAISON 目标与事件` 的 `V67_1AllowsCustomerLiaisonNotificationTargetAndEvents` 覆盖合法三事件、原 TASK/JOURNAL 组合及 `(TASK, CUSTOMER_LIAISON_REQUESTED/APPROVED)` 被拒绝。

## 2. 客户对接创建、查询与审核后端

- [x] 2.1 在 `CustomerLiaisonService.create` 实现身份分流：创始人（`cust edit=mng`）按「免审查」在同一事务内由本人审核并 fast-forward 到 APPROVED，写 reviewerUserId=作者、reviewedAt=免审查时刻、reviewComment=null，且不发布通知、不产生三事件、不推送；非创始人写 PENDING（reviewer/reviewedAt 空）并发布 `CUSTOMER_LIAISON_REQUESTED`，after-commit 按实际创始人收件人推送；所有创建写一条 `CUSTOMER_LIAISON_CREATE` 审计，失败走既有失败审计；验证：`backend--customer-liaison / 可查看客户的人员新增对接记录 / 有效关联人员新增并读取` 与 `/ 创始人新增按免审查通过` 对应测试通过。
- [x] 2.2 实现 `CustomerLiaisonRepository` 的可见分页与 count 同源谓词：客户授权后按 `viewAll OR status=APPROVED OR authorUserId=actor` 过滤，COUNT 与 findPage 共用同参条件，排序保持 `liaisonAt DESC, id DESC`；验证：`backend--customer-liaison / 客户对接记录只读分页 / 状态可见过滤同源` 与 `/ 分页与排序` 对应测试通过。
- [x] 2.3 新增 `GET /api/customers/{id}/liaisons/{liaisonId}`：先客户详情授权，再按 `(liaisonId, customerId)` 等值绑定，不匹配按 notFound，不做状态/只读写入；验证：`backend--customer-liaison / 对接记录单条读取定位 / 单条定位与状态可见` 与 `/ 跨客户记录标识按不存在处理` 对应测试通过。
- [x] 2.4 新增 `POST /api/customers/{id}/liaisons/{liaisonId}/review`：仅处理员工新增的 PENDING 记录，创始人免审查已 APPROVED 的记录不得再次审核；路径客户与记录等值绑定，不匹配按 notFound 且不写审核审计；绑定通过后锁行复核 PENDING，写状态/reviewer/reviewedAt/reviewComment，结案请求通知并发布结果通知，after-commit 按实际作者收件人推送一次；验证：`backend--customer-liaison / 创始人审核对接记录 / 创始人接受与驳回`、`/ 跨客户记录标识不审核`、`/ 作者撤权不再收结果` 对应测试通过。
- [X] 2.5 实现审核并发与失败语义：重复、非 PENDING 或免审查已终态返回 `STATE_CONFLICT`，并发至多一次成功，失败事务回滚并按既有失败审计处理；验证：`backend--customer-liaison / 创始人审核对接记录 / 重复与并发审核至多一次` 与 `/ 非创始人被拒` 对应测试通过。
- [x] 2.6 新增审核审计专用白名单 `AuditSnapshots.liaisonReview(liaisonId, decision, reviewerUserId)`（或等价 shape），显式审核成功审计 after 仅三键、before 空对象，明确不复用 `AuditSnapshots.liaison`；验证：`backend--admin-audit-log / 客户对接审核动作审计 / 成功一次一条终态审计` 的 `liaisonReviewSingleTerminalAudit` 断言 `content`、`contentSummary`、`authorUserId`、`authorName`、`reviewComment` 及自由文本均不存在。
- [x] 2.7 定义审核请求契约与 `reviewComment` 可选语义：`decision` 必填、`reviewComment` trim 后空存 NULL、最长 2000 码点、响应 `@JsonInclude(NON_NULL)`；验证：`backend--customer-liaison / 创始人审核对接记录 / 创始人接受与驳回` 中 reviewComment null 键省略、空串落 NULL、超长校验断言通过。
- [x] 2.8 扩展创建审计快照：`AuditSnapshots.liaison` after 增加 `status`、`reviewerUserId`、`reviewedAt`；创始人免审查的创建与免审查同一请求只写一条 `CUSTOMER_LIAISON_CREATE`，不追加 `CUSTOMER_LIAISON_REVIEW`；验证：`backend--admin-audit-log / 客户对接审核动作审计 / 创始人免审查随创建一次留痕` 的 `founderSelfReviewSingleCreateAudit` 通过。

## 3. 通知领域、工厂与投递规则

- [x] 3.1 扩展 `TargetType.CUSTOMER_LIAISON` 与 `NotificationEventType` 三事件，并让 `request()` 包含 `CUSTOMER_LIAISON_REQUESTED`；验证：现有 TASK/JOURNAL 通知测试不回归，三事件在枚举/分类测试中可见。
- [x] 3.2 为 `Notification` 增加 request/result specialized factory：请求事件 `OPEN` 且无请求引用，结果事件 `NOT_REQUIRED` 且引用 `requestNotificationId`；不新增 public setter，结果由 `recordProcessor` 写真实处理人/时间/结果；验证：`backend--notification / 任务审核与查看型事件具有明确分类 / 请求与结果配对` 的 `liaisonRequestFactoryStateAndResultProcessor` 通过。
- [x] 3.3 扩展 `TargetAccess`：注入 `CustomerLiaisonRepository`，用 `liaisonId` 解析 `customer_id`，再调用 boolean `CustomerOperations.canView`；`require`/`canEdit` 对 CUSTOMER_LIAISON 显式拒绝，不落 Journal 分支；同步更新 `CommentService.relatedType`、`TagService.auditTarget`；验证：`backend--customer-liaison / 创始人审核对接记录` 相关审计不受影响，`backend--notification / 客户对接审核通知投递与处理 / 评论与标签不接受对接目标` 通过。
- [x] 3.4 在 `NotificationDeliveryRules.deliverable` 中把 CUSTOMER_LIAISON 分支放在通用任务 request 分支之前：请求候选为当前在职且 `cust edit=mng` 的创始人，且只由员工 PENDING 创建发布；结果候选为记录作者且仍看权；验证：`backend--notification / 接收规则复用权威权限与关系事实 / 四类事件分别细筛且不扩大查看权` 与 `/ 权限规则变化与候选完整性` 对应测试通过。
- [x] 3.5 保持 `NotificationDeliveryCorrectionService.REQUEST_TYPES` 仅含任务审核/验收/交接，不扩展 `requestCandidateIds`；请求关系仅在发布时一次性建立，读取时按当前资格过滤，结果关系不因修正重建；验证：`backend--notification / 客户对接审核请求不参与任务刷新 / 对接请求不随人事任务刷新补建` 的 `customerLiaisonNotInTaskRequestRefreshScope` 通过。
- [x] 3.6 更新所有受构造签名影响的装配：`TargetAccess`、`NotificationDeliveryRules`、`NotificationOperations` 的测试/配置 bean（含 `TagServiceTest` 6 处、`TaskHistoryMysqlTest` 约 line 1227、`OrganizationTaskNotificationSqliteTest`）；验证：上述测试编译并通过，`custEditMng` 使用专用 `CustomerOperations.canManage` 而非泛 `canEdit`。
- [x] 3.7 接入同 PR 的 EMAS after-commit 调度：员工创建 `CUSTOMER_LIAISON_REQUESTED`、审核结果 `CUSTOMER_LIAISON_APPROVED/REJECTED` 均通过通用 `NotificationPushScheduler` 按实际保存收件关系每人一次推送；创始人免审查不产生事件、不推送；回滚/重放/关系刷新不推送；与 `replace-android-background-notifications-with-emas-push` 共用 adapter，不新增独立 infra。验证：`NotificationPushTest` 的三事件参数化、创始人免审查不推、回滚/重放/刷新不推通过；对应 `... / 新建事件按收件人推送`。

## 4. 通知收件箱、详情与 OpenAPI 接线

- [x] 4.1 扩展 `InboxQuery`/`INBOX_WHERE`：增加 `viewAllCustomers`、`custEditMng`（专用 `canManage`）、`now`；实现 CUSTOMER_LIAISON 客户查看权、请求/结果候选、PENDING 请求过滤；验证：`backend--notification / 客户对接审核通知沿用统一读取与筛选 / 读取按当前创始人资格过滤` 与 `/ 目标客户无权时排除` 对应测试通过。
- [x] 4.2 扩展 `NotificationOperations.page` 的 REVIEW 分类与 requestTypes/resultTypes，纳入 REQUESTED/APPROVED/REJECTED；验证：`backend--notification / 通知组合筛选在分页前执行 / 未读与评论跨页组合` 的 `customerLiaisonEventsClassifiedAsReview` 断言 REVIEW 含三事件、PENDING 仅 OPEN+PENDING 对接，COMMENT/UPDATE 不含。
- [x] 4.3 扩展 `NotificationOperations.render`：CUSTOMER_LIAISON 存在性经 liaison/customer、canProcess=请求 OPEN+记录 PENDING+本人 manage、canVisitTarget=记录存在且看权；`Detail` 返回 `customerId=liaison.customer_id`、`targetId=liaison.id`，其他目标 customerId=null；验证：`backend--notification / 客户对接审核通知沿用统一读取与筛选 / 列表与详情一致` 的 `liaisonDetailExposesCustomerIdAndTargetId` 与 `liaisonNotificationListDetailConsistent` 通过。
- [x] 4.4 更新 `NotificationDtos.Detail` 及 OpenAPI 输出：服务端 schema/`pandora_server/openapi.json` 声明可空 `customerId`，复制到 `pandora_actions/openapi/openapi.json`，运行 `scripts/generate-clients.sh` 重新生成 `openapi.swagger.dart`、`openapi.swagger.g.dart`、`openapi.swagger.chopper.dart`、`openapi.enums.swagger.dart` 及相关生成文件；验证：`backend--notification / 客户对接审核通知沿用统一读取与筛选 / 列表与详情一致` 的 `notificationDetailSnapshotDeclaresCustomerId` 检查两份 snapshot，Flutter `NotificationDetail` 含 customerId。
- [x] 4.5 更新通知投递/读取测试：创始人免审查无请求/结果通知、请求仅合资格创始人、结果仅作者、作者撤权不收结果、普通详情可审、处理后不可处理、目标无权排除；并覆盖 `NotificationPushTest` 的三事件 after-commit、实际收件人每人一次、回滚/重放/关系刷新不推、创始人免审查不推；验证：`backend--notification / 客户对接审核通知投递与处理` 各场景与 `/ 客户对接审核通知沿用统一读取与筛选 / 目标客户无权时排除` 的对应测试通过。

## 5. 客户对接前端

- [x] 5.1 扩展 Dart 客户模型与投影/API：`CustomerLiaison` 增加 status/reviewerUserId/reviewedAt/reviewComment，`customer_projection_codec#liaison` 解析可选字段；`CustomerRepository` 增加单条读取与审核方法，`customer_api_repository.dart` 实现并同步所有 fakes；验证：`frontend--field-customer-detail / 客户详情新增对接记录 / 新增成功刷新列表` 的 API 解析用例与 `customer_api_contract_test.dart::客户对接单条读取与审核使用生成模型和路径` 通过。
- [x] 5.2 客户详情 UI 增加三态展示、创始人接受/驳回入口、可选理由、单条定位与成功后刷新；继续复用 `CustomerPagedController`，非创始人无审核操作；创始人免审查记录直接以 APPROVED 展示，不出现待审审核入口；验证：`frontend--field-customer-detail / 对接记录状态展示与待审可见 / 状态与可见集合`、`/ 新增进入待审后仅作者可见`、`/ 创始人审核入口 / 创始人接受与驳回` 对应测试通过。
- [x] 5.3 迁移既有 Dart fixture 与 `[X]` 测试：`customer_liaison_test.dart::_liaison`、`customer_api_repository_test.dart`、`customer_detail_page_test.dart`、`customer_navigation_test.dart`、`customer_visual_preview_test.dart`、`style_preview_support.dart` 补新字段和 CustomerRepository 新方法；PENDING 可保留空 reviewer，免审查/已审核 fixture 必须提供真实 reviewer/at；验证：既有 `frontend--field-customer-detail / 客户详情新增对接记录 / 校验与失败保留` 与 `/ 失权或切换隔离` 测试重新编译并通过。
- [x] 5.4 覆盖错误与重复提交隔离：审核失败/已处理/切客户时保留输入、显示可重试或冲突、忙时禁止重复、迟到结果不污染新客户；验证：`frontend--field-customer-detail / 创始人审核入口 / 失败保留与重复提交隔离` 通过。

## 6. 通知前端与后台导航

- [x] 6.1 扩展 `NotificationItem`/解析：增加可空 `customerId`，`notificationItemFromJson` 读取 Detail.customerId，`request/informational/settled/stateLabel` 识别三事件；验证：`frontend--field-notification / 客户对接审核通知展示与分类 / 请求与结果分类展示`、`/ 已处理未读仍计未读` 与 `notification_api_repository_test.dart::通知详情解析customerId与targetId` 通过。
- [x] 6.2 扩展通知详情导航：CUSTOMER_LIAISON 请求显示「前往处理」进入客户详情审核区，结果显示「查看客户」；用 `customerId+liaisonId` 请求单条接口定位，不逐页扫描；验证：`frontend--field-notification / 详情下方快捷进入当前合法目标 / 客户对接请求进入处理`、`/ 客户对接结果进入查看客户`、`/ 客户对接通知定位历史记录 / 跳入不在第一页的旧记录` 与 `/ 目标客户无权时收束` 通过。
- [x] 6.3 明确定义 EMAS 点击链路：payload 固定 `ownerUserId:notificationId`；冷/热启动先校验当前账号与 owner 一致，再打开 `/notifications/:id`，Detail 重新请求得到 `customerId` 与 `targetId(liaisonId)`，用单条接口定位；账号不匹配丢弃且不导航；不引入后台轮询、条件读取、本地通知快照或本地通知派生。验证：`notification_push_tap_test.dart`/通知详情解析测试覆盖 owner:id、账号不符不导航、customerId+liaisonId 重新读取；不依赖本地快照。

## 7. 集成验证与交付

- [X] 7.1 运行本变更涉及的 backend 测试集（CustomerLiaison、Notification、AdminAuditLog、Tag/Comment 及受构造签名影响的 TaskHistory/集成测试），确认 test-plan 中所有 `[X]` 迁移项变为通过、`[ ]` 新用例已创建并通过；验证：测试日志/CI 结果。
- [x] 7.2 运行本变更涉及的 Flutter 测试集（`test/field/customers`、`test/field/notifications`、`test/api_field`、`test/customer_api_contract_test.dart`）及生成物编译；验证：测试与 analyzer/build 结果。
- [x] 7.3 运行 `openspec validate review-customer-liaison-by-founder --strict` 并检查 `git diff --check`；验证：两条命令均以 0 退出，且未修改主规格、review.md 或与变更无关的文件。

## 7.1 核验记录

- 相关后端分组已通过。客户对接与迁移 47 项、通知与收件箱 140 项、审计 106 项、标签／评论／任务历史及相关集成 93 项。最终补充断言后，重跑受影响的客户对接 19 项与通知 API 12 项，均通过。分组之间有重复，不累加为全仓统计。
- 员工端相关场景及 API 契约 42 项通过，最终受影响的审核及通知页面再跑 12 项通过。测试计划定位均能在源码找到，最新独立计划复审为 APPROVE。
- 本次核验范围为 Change 相关回归。测试计划保留未直接断言的边界，无新增全仓回归结论。

## Workflow follow-up

- 本次创始人免审查语义修订已改变需求、场景、设计、测试映射和任务，既有 `review.md` 的 `VERDICT: APPROVE` 不再覆盖修订后的计划；进入 apply 前必须由 Codex 重新评审并给出新的 `VERDICT: APPROVE`。
- 实施完成并通过官方 `openspec-verify-change` 后，再执行 sync/archive；本任务清单不提前声明验证或归档完成。
- 若实现发现 test-plan 的 locator、Assertion scope 或 Coverage note 必须变化，停止并按 Anvil 流程更新计划后重新评审；不得为适配实现削弱测试。
