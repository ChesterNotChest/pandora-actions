# Plan Review

## Review Record

- Change: add-task-responsibility-handover
- Reviewer: 独立全新上下文复核者（未参与本变更 proposal/design/specs/test-plan 编写）
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/**/spec.md（9 份 delta）, design.md, test-plan.md
- Re-review scope: 只复核上一轮剩余意见；不扩展需求、checker、测试或格式门禁，不重复要求旧 baseline 的每种输入都新增测试。
- Inheritance check: `TaskResponsibilityHandoverMysqlTest`、`TaskHandoverNotificationMysqlTest`、`TaskHandoverPersonnelMysqlTest`、`TaskHandoverAuditMysqlTest`、`TaskHandoverHistoryMysqlTest` 继承 `TaskPersonnelBusinessPathsMysqlTest` 的真实 HTTP/MySQL 测试已计入；创建、离职、同部门换组、旧创建人终止、归档只读等路径均按继承覆盖核对。
- Prior-finding status: 上一轮剩余项已由当前断言闭环：管理员待审编辑仍 PENDING 且原请求 OPEN；顺延后旧创建人 `terminate` 401；A 保留普通关联时 GET 200、编辑/重提/终止 403；修正与接任人离职并发；重复离职残留槽下 task/relations/events/recipients 不变；同号 journal/task 隔离；普通顺延失效旧交接在 ALL/UNREAD/PENDING 排除且详情 403、关系不变；两个页面停留期间失效 widget；共享人员目录组织归档/离职刷新与后端非法候选组合。
- Corrections accepted: 上一轮“修正与离职只能一方成功”的表述撤回；当前测试允许人事先成功、修正再合法顺延到创始人等两种合法串行结果，并断言最终 owner、active、version 一次。归档截图 tar 视为既有主规格留存，不要求本次重做全部旧页面。目标不存在/当前权限不可见按同一资源权限谓词组合覆盖，不要求物理删除路径。LookupPerson 无 status 字段，ENABLED 由真实 API 目录筛选，结合后端非法候选即可，不要求 handover fake 伪造字段。
- Locator check: 当前 Test/check 行均可解析到现有文件、方法或动态生成测试名；未发现新的不存在定位。
- Scope limit: planning only. 本复核未运行测试、未构建、未验证实现、未审任务完成或归档就绪；不声称前端 23 项或后端受影响用例执行通过。

## Findings

### Blocking

- None.

### Non-blocking

- **`test-plan.md:360-369`（最高层编辑待审核）的旧请求失效映射可再明确**：该行列出的 `exemptContentAssigneeAndTagEditsEachApproveOnce` 从创始人自审创建开始，没有既有开放请求，因此不验证“失效旧开放请求”。该行为实际由已有的 `TaskReviewReopenerContractTest::selfReviewerEditingPendingTaskApprovesImmediately`（自审编辑调用即时审核）和 `TaskNotificationInboxContractTest::approveImmediatelySupersedesActiveRequestBoundary`（旧请求 `SUPERSEDED`、清空 active request）覆盖。建议把这两条已有测试补入本行；不需要新增测试，属映射说明而非产品行为缺口。
- **`test-plan.md:214-220`（新任负责人不补发历史）的日志/历史组件映射可再明确**：`rejectedTaskSuccessionDoesNotRebuildHistoricalResultOrCommentRecipients` 覆盖任务结果与任务评论，`taskWritesRouteThroughCorrectionPortWithoutRebuildingResultRelations` 覆盖历史关联事件，`NotificationJournalMaskingMysqlTest` 覆盖日志评论；本行目前只列前两者与 `teamDisableRefreshesHandoverReviewer`。若按字面“日志评论、历史关联事件”要求，可补列已有测试，不需要重复造用例。
- **`test-plan.md:983-988`（时间精确到时分）的映射可再明确**：本行只列全天任务测试，非全天开始/截止到分钟的断言由既有 `task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场...` 覆盖；建议补列该已有测试，属映射说明。
- **`test-plan.md:9-14`（人工交接审计）的失败详情可再细化，保持非阻塞**：现有 `TaskHandoverAuditMysqlTest` 已覆盖 400/409 失败行、错误码、成功申请快照和 403 已知信息；400/409 的 `before_json`/`after_json` 已知字段及“无效目标不生成申请”仍未逐项断言。若严格按 Assertion scope，可补 `targetResponsibleUserId`、无 `handoverRequestId` 和申请行数断言；这是断言细化，不升级为阻塞。

## Verdict

VERDICT: APPROVE
