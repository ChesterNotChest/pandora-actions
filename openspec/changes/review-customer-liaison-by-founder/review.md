# Plan Review

## Review Record

- Change: review-customer-liaison-by-founder
- Reviewer: 独立最终复审（只读；仅写 review.md）
- Access: read-only; this file is the only write
- Reviewed increment: PR #133 中与本 change 相关的 payload/详情定位一致性、owner mismatch 测试覆盖、跨 change proposal 收尾，以及 review 中 Java locator note。
- Verification basis: 有界读取本 change 的 `proposal.md`、`design.md` D9/D13、`tasks.md` 2.1/2.4/3.7/4.5/6.3、`test-plan.md` 相关通知段落，以及同 PR EMAS change 的 D5/13 事件/test-plan；未全仓重查、未重跑 strict/diff、未执行实现或测试；未读取凭据文件。
- Final checks:
  - **payload 与定位一致：通过。** `proposal.md:35`、`tasks.md:49`（6.3）、`test-plan.md:493-494` 统一为：payload 固定 `ownerUserId:notificationId`；冷/热点击先校验当前账号与 owner，一致后再打开 `/notifications/:id`；Detail 重新请求取得 `customerId` 与 `targetId(liaisonId)`，用单条接口 `GET /api/customers/{customerId}/liaisons/{liaisonId}` 定位；owner 不符丢弃且不导航；不依赖本地通知快照或后台轮询。
  - **owner mismatch 覆盖：通过。** `test-plan.md:490` 已列待新增 `notification_push_tap_test.dart::客户对接通知owner不符丢弃不导航`，与 `tasks.md:49` 的验证要求和 `proposal.md:35` 一致；同一场景的 `test-plan.md:493` Assertion scope 明确账号不符不导航。
  - **跨 change 交接：通过。** `proposal.md:36` 最后一句明确“不新建独立通知推送 infra，三事件接入同 PR 的 EMAS 通用 after-commit 调度”；与 EMAS D6 的 `CustomerLiaisonService.create/review` 接线一致，无冲突。
  - **review note 修正：通过。** 本 review 已把 EMAS 的 13 事件 locator 记为合法方法名 `allThirteenNewEventsPushToSavedRecipients`；本 change 自身的四条 push locator 均为合法 Java 方法名，且 tasks 2.1/2.4/3.7/4.5 有对应。
  - 本 change 的三枚举仍由本 delta 保留；EMAS 13 事件参数化已包含 `CUSTOMER_LIAISON_REQUESTED/APPROVED/REJECTED`，未删除/改写三枚举，也未新建独立推送路径。
- Cross-change check: `move-customer-excel-import-to-web` 管理员仅获导入写权限、普通客户读取不扩大，与本 change 无冲突；`replace-android-background-notifications-with-emas-push` 的 after-commit 合同与本 change 的 create/review 接线一致。
- Invalidation scope: 任何 requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope 或 payload/账号校验语义的改动均使本结论失效。
- Scope limit: planning only；实现、任务完成、测试执行、同 PR 合并顺序与 archive readiness 不在本次结论内。

## Findings

### Blocking

- None.

### Non-blocking

- 本 change 与 EMAS 共用待新增的 `NotificationPushTest.java`；实施时应把本 change 的四条 push 方法与 EMAS 的 13 事件参数化合并到同一测试文件/调度覆盖，不新建第二个同名文件或独立推送 infra。该事项不影响本 change 现有 locator 与任务映射。

## Verdict

VERDICT: APPROVE

---

# Plan Review

## Review Record

- Change: review-customer-liaison-by-founder
- Reviewer: 独立复核代理，未参与计划编写
- Access: read-only; this file is the only write
- Reviewed plan: 本次 test-plan.md 增量和相关测试源码，范围限已调整的定位符、断言与覆盖缺口。
- Invalidation scope: requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope 或 Coverage note 的语义变化。仅重新核对未变化断言的勾选或外部运行记录变化不影响本次结论。
- Scope limit: 仅评审计划映射。未评审实现、任务完成、测试执行或归档条件。

## Findings

### Blocking

- test-plan.md:14–26 — 员工创建服务用例只检查 PENDING、空审核字段及发布调用，推送用例模拟 after-commit 并检查两名收件人各一次。补记真实客户读权限、完整资格投递与单条创建审计缺口。创始人新增服务用例也不能证明各角色可读、实际通知表和收件表无新增，以及单条创建审计与零审核审计。逐项写明缺口，并用已有通知单测的定位符承接其确实检查的断言。
- test-plan.md:103–105、220–222 — 迁移测试只捕获 SQLException 或检查非零错误码。约束名称和 CHECK 错误身份均未验证。收窄已断言范围并列出待核对项，包括通知三项 CHECK 的定义。
- test-plan.md:140–145 — founderAcceptAndReject 实际只走 ACCEPT、trim、通知调用和通用审计调用。若要声明驳回、空理由和长度检查，映射 reviewCommentBlankBecomesNullAndTooLongRejected，并说明其长度输入是 2001 个 ASCII 字符。推送用例检查通过结案和作者推送，customerLiaisonRollbackReplayRefreshDoesNotPush 实际只检查请求回滚。补记驳回结果推送、重放、刷新、审核理由的 HTTP 序列化与持久化、成功动作码审计及免审查入口保护的缺口，移除未列入本场景的 UI、生成客户端覆盖描述。
- test-plan.md:149–166 — 非创始人用例使权限 mock 抛错，只断言 BusinessException 和通用失败审计调用，尚未验证各实际身份的错误码、记录/通知不变与不泄露。跨客户用例对按两 ID 查询的 mock 只断言 BusinessException，不检查不存在错误码。并发用例的终态响应、审计和结果通知数量不能覆盖请求的结案次数。按可观察断言与缺口修订。
- test-plan.md:205–208、261–270、289–298 — 工厂用例直接构造请求与结果，生产路径事件条数与不使用任务轮次待确认。创始人自审的推送缓冲区仅在未触发提交回调时为空，补记 after-commit 执行与 notification 保存调用的缺口。多创始人规则用例的作者未配置在职和可见事实，尚未验证有查看权的作者和其他关联者仍被排除。个人删除测试直接 JDBC 硬删除收件行并调 review 服务，应标明覆盖无收件行时审核与向作者建关系，正常个人删除入口、客户详情 UI 未覆盖。已处理请求详情只检查同一创始人的可访问与不可处理，第二位创始人的处理结果展示也需列为缺口。
- test-plan.md:303–324 — 任务刷新映射使用反射仅检查请求类型集合，实际刷新不补通知/收件关系以及对历史状态的保护都需要列出。权限变化 MySQL 用例只检查 Role.FOUNDER 变为 EMPLOYEE 后 REVIEW 列表排除，尚未检查具体 edit=mng 与 edit=stp、离职、total/PENDING、历史关系和 readAt 保留。
- test-plan.md:329–334 — 现有用例覆盖请求和通过结果的 REVIEW 分类、模拟单条列表及 total 与详情 ID、两个快照含 customerId 属性。尚待确认驳回结果、本人未读与首次标读、非对接目标 customerId 为 null、快照字段可空和生成 Flutter 字段。按具体缺口更新，当前四条定位符均为已确认，不能把分类或分页笼统归给尚未确认映射。
- test-plan.md:350–359 — 白名单单测只检查审核 after 快照键与决定值，创始人创建快照只确认 reviewedAt 键存在。应具体列出 before、targetType/targetId、审核值及创建 reviewedAt 非空等缺口，若依赖并发用例证明条数，在本场景补列该定位符。
- test-plan.md:382–385、424–434、457–466、489–494 — 创始人新增前端场景只有未确认组件定位符，写明表单、真实作者与免审查状态展示仍待覆盖。审核组件按已确认接受与刷新、冲突及重试编写范围，列出驳回、非创始人隐藏入口、请求体、失败后理由保留和竞态缺口。只提供查看客户的通知测试使用 APPROVED 且以假路由断言客户页，列出 REJECTED 与实际定位对应记录的缺口。旧记录定位另列 cold/warm owner 校验中尚未由同一用例覆盖的入口。

### Non-blocking

- None.

## Verdict

VERDICT: REVISE

---

# Plan Review

## Review Record

- Change: review-customer-liaison-by-founder
- Reviewer: 独立复核代理，未参与计划编写
- Access: read-only; this file is the only write
- Reviewed plan: 修订后的 test-plan.md，以及核对映射所需的服务、MySQL、通知、契约和组件测试源码。
- Invalidation scope: requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope 或 Coverage note 的语义变化。仅重新核对未变化断言的勾选或外部运行记录变化不影响本次结论。
- Scope limit: 仅评审测试计划映射。任务完成、实现验收、测试执行和归档条件不在本次结论范围内。

## Findings

### Blocking

- None.

### Non-blocking

- test-plan.md:428 — 隐藏审核入口的共享覆盖对应 customer_liaison_review_test.dart:182 的「普通关联人员不见审核操作」。后续维护该场景时可直接引用定位符，方便复查。

## Verdict

VERDICT: APPROVE

---

# Plan Review

## Review Record

- Change: review-customer-liaison-by-founder
- Reviewer: 独立复核代理，未参与计划编写
- Access: read-only; this file is the only write
- Reviewed plan: 上次批准后 test-plan.md 中新增和修订的创建 HTTP 与 MySQL 字段映射、客户端契约、审核按钮权限及并发审核审计映射。逐项核对对应测试源码。
- Invalidation scope: requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope 或 Coverage note 的语义变化。仅重新核对未变化断言的勾选或外部运行记录变化不影响本次结论。
- Scope limit: 仅评审测试计划映射。任务完成、实现验收、测试执行和归档条件不在本次结论范围内。

## Findings

### Blocking

- None.

### Non-blocking

- test-plan.md:89–90 — 同一个 minimalFieldsRoundTrip 在 CustomerLiaisonMysqlTest.java:151 起直接断言改名、离职与空名回退。维护映射时可将目前笼统引用的现有用例替换为该定位符内的具体断言。
- test-plan.md:384–385 — 通用表单关闭和刷新由 customer_liaison_test.dart:842 的组件用例覆盖。维护映射时可直接引用该用例以便复查，显示待审状态及多角色可见性组合仍保留为待核对。

## Verdict

VERDICT: APPROVE

---

# Plan Review

## Review Record

- Change: review-customer-liaison-by-founder
- Reviewer: 独立复核代理，未参与计划编写
- Access: read-only; this file is the only write
- Reviewed plan: test-plan.md 中新增的员工创建、显式审核、作者撤权、单条读取三种情形以及两项迁移测试的映射与覆盖说明，逐项核对测试源码。
- Invalidation scope: requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope 或 Coverage note 的语义变化。仅重新核对未变化断言的勾选或外部运行记录变化不影响本次结论。
- Scope limit: 仅评审测试计划映射。任务完成、实现验收、测试执行和归档条件不在本次结论范围内。

## Findings

### Blocking

- None.

### Non-blocking

- test-plan.md:108–109 — 迁移用例在迁移前写入历史样本，并在迁移后验证省略 status 的样本仍得到 APPROVED。若需核对 V40/V54 原始 fixture 本身，可另列具体定位。

## Verdict

VERDICT: APPROVE

---

# Plan Review

## Review Record

- Change: review-customer-liaison-by-founder
- Reviewer: 独立复核代理，未参与计划编写
- Access: read-only; this file is the only write
- Reviewed plan: 上次批准后 test-plan.md 的映射与覆盖说明，包括客户状态读写、重复失败审计、通知权威资格和免审推送，以及前端状态、通知分类、独立读态和失权收束。核对对应 HTTP、MySQL、服务、通知和 Flutter 测试源码。
- Invalidation scope: requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope 或 Coverage note 的语义变化。仅重新核对未变化断言的勾选或外部运行记录变化不影响本次结论。
- Scope limit: 仅评审测试计划映射。任务完成、实现验收、测试执行和归档条件不在本次结论范围内。

## Findings

### Blocking

- None.

### Non-blocking

- test-plan.md:386 — API 适配器中的审核字段解析是 reviewerUserId 与 reviewComment，reviewedAt 只作为响应样本提供。前端审核映射已经列明时间值解析待核对。

## Verdict

VERDICT: APPROVE

---

# Plan Review

## Review Record

- Change: review-customer-liaison-by-founder
- Reviewer: 独立复核代理，未参与计划编写
- Access: read-only; this file is the only write
- Reviewed plan: 上次批准后 test-plan.md 的创始人免审创建、跨客户单条读取、两名创始人读态隔离、前端驳回与刷新失权映射。核对对应 Java 和 Dart 测试断言。
- Invalidation scope: requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope 或 Coverage note 的语义变化。仅重新核对未变化断言的勾选或外部运行记录变化不影响本次结论。
- Scope limit: 仅评审测试计划映射。任务完成、实现验收、测试执行和归档条件不在本次结论范围内。

## Findings

### Blocking

- None.

### Non-blocking

- test-plan.md:202 对跨客户审核 POST 的交叉引用限于审核场景的服务单测。该审核场景已明确记下 HTTP 与数据库副作用待核对，后续维护可在 GET 交叉引用中写明这层范围。
- test-plan.md:518 的刷新组件用例通过模拟详情拒绝检查旧标题、摘要与处理入口清除且没有追加标读。定位接口拒绝后的从通知到客户详情的组合流程仍可独立核对。

## Verdict

VERDICT: APPROVE

---

# PR #141 实现与交付复核

- Reviewed increment: PR #141 的测试代码、`tasks.md` 验证定位和 `test-plan.md` 场景映射；同时核对 `origin/dev` 上的创始人自审、审核审计与通知行为。
- Findings corrected in this PR: 更新 `NotificationApiMysqlTest` 与客户 API 适配器的真实 locator；将通知失权测试 locator 改为源码中的实际名称；将两名创始人的 MySQL 独立读态用例映射到“已处理未读仍计未读”；补入创始人自审 MySQL 持久化断言并更新覆盖说明；移除与客户对接验收无关的任务交接测试改动。
- Verification: 已逐项核对上述 locator 与源码方法名，OpenSpec strict validation 与 `git diff --check` 通过。当前 PR 查询未报告 GitHub check run；本次没有运行测试。

## Findings

### Blocking

- None after the listed locator and scope corrections.

### Non-blocking

- 创始人新建的记录由其他有客户查看权账号读取，尚未由本组新增测试直接覆盖；既有读取规则与已通过记录的 HTTP 读取测试仍覆盖对应读取路径。

## Verdict

VERDICT: APPROVE
