# frontend--field-notification Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 通知列表按时间展示事件摘要

#### Scenario: 请求和结果按时间混排

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::请求、关闭请求与结果按服务端时间混排且不使用旧任务三列表格
- Assertion scope: 审核请求、验收请求与结果按仓库时间顺序呈现标题和摘要；列表只请求一页既有列表接口，不逐项取详情、不标读或额外补入通知。


#### Scenario: 空与失败不同

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::list reads never mark notifications read; error is not empty
- Assertion scope: 列表读取不标已读，失败显示重试而非空态，重试成功显示正文。

### Requirement: 阅读状态与处理状态分别表达

#### Scenario: 已处理但本人未读

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::processed unread request stays gray with red dot at large text size
- Assertion scope: 已处理请求同时显示灰色、红点和已处理文字，大字长标题不溢出；列表不标读。

#### Scenario: 本人已读但尚未处理

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::本人已读的开放请求仍显示待处理且阅读不写处理状态
- Assertion scope: 本人已读的开放请求不显示红点且仍标“待处理”；进入详情后显示“已读 · 待处理”，不出现“已处理”或接受/驳回动作，标读写入次数为 0，返回列表后状态不变。

### Requirement: 通知详情显示事件与共享处理记录

#### Scenario: 查看别人完成的处理

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_processing_test.dart::乙查看甲已处理的通知显示处理人时间结果且只记本人已读
- Assertion scope: 详情显示实际处理人甲、按通知时间格式显示的处理时间和“处理结果：同意”；打开只写入乙本人一次已读，状态为“已读 · 已处理 · 同意”，按钮为查看任务且没有重复处理动作。这里的“同意”是后端处理结果文案，不是任务操作按钮；任务操作按钮统一为“接受/驳回”。

#### Scenario: 已读写入失败

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::failed read keeps content and retry changes only read state
- Assertion scope: 标读失败保留内容和未读状态，可重试，成功只改变本人读态。

### Requirement: 详情下方快捷进入当前合法目标

#### Scenario: 从审核请求进入处理

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_processing_test.dart::开放审核请求前往处理先进入任务详情再显示既有审核动作
  - [X] pandora_actions/test/field/notifications/notification_task_request_test.dart::从当前审核请求同意时绑定原请求轮次并展示真实处理结果
- Assertion scope: 通知详情只有前往处理入口；进入对应任务详情后才显示接受/驳回，提交原 requestNotificationId，返回真实处理人、时间和结果。


#### Scenario: 仅失去处理权

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_processing_test.dart::仅失去处理权时按钮改为查看任务且目标页不显示审核动作
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
- Assertion scope: 仍可读取的结果通知只提供查看任务，目标页没有审核动作；开放请求旧审核人失去资格后从列表/未读/详情排除，关系与读态保留。


### Requirement: 通知失权沿用当前权限判断

#### Scenario: 已阅读时权限被撤销

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::refresh after permission loss removes cached content and target button
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::权限撤销 后通知列表清除旧条目且详情拒绝访问
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::部门归档 后通知列表清除旧条目且详情拒绝访问
- Assertion scope: 已加载详情在下一次请求被拒绝后清除旧标题、正文、目标名、读态展示和跳转，不返回脱敏记录；列表不保留旧条目，未读为零。


#### Scenario: 目标删除

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::权限撤销 后通知列表清除旧条目且详情拒绝访问
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::部门归档 后通知列表清除旧条目且详情拒绝访问
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departmentArchiveClearsOrdersWithoutNotificationRefresh
- Assertion scope: 部门归档后普通通知访问排除目标：详情拒绝、列表与未读不显示，历史关系和通知事件保留；没有独立任务删除或管理员通知旁路。


### Requirement: 会话与返回刷新保持通知上下文

#### Scenario: 处理后逐级返回

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::通知实际返回链：列表、详情、任务、详情、列表、首页并更新已读
- Assertion scope: 真实页面/路由/适配器链为首页→列表→详情→任务→详情→列表→首页，并更新个人已读数。
- Coverage note: 现有用例采用查看型事件；审核提交后的处理人刷新与原滚动位置仍未覆盖；通知详情/任务来源深链缺栈由 `frontend--field-navigation` 的深链用例覆盖，日志来源深链仍缺。

#### Scenario: 换账号与迟到请求

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::通知未知目标类型无跳转入口；退出清除详情
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::切换账号后旧列表迟到响应不能恢复旧通知
- Assertion scope: 未知类型不跳转、退出清除详情；切换仓储/账号后只显示新账号集合，旧列表迟到响应不恢复私密通知，不产生标读。

### Requirement: 查看型通知只表达阅读且进入对应内容

#### Scenario: 评论已读不等于处理

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::TASK_COMMENT_CREATED marks only personal read state and offers viewing
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::JOURNAL_COMMENT_CREATED marks only personal read state and offers viewing
- Assertion scope: 任务/日志评论详情标本人已读，只显示查看评论，不显示前往处理或虚假处理人。

#### Scenario: 打开评论所属页面

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_comment_target_test.dart::任务评论通知进入任务详情并定位原评论
  - [X] pandora_actions/test/field/notifications/notification_comment_target_test.dart::日志评论通知进入只读日志全文并定位原评论
- Assertion scope: 任务/日志评论通知点击“查看评论”分别进入 `/task/71` 与 `/journal/history/72`，均携带 notificationId；目标页评论区显示“通知对应评论”并展示原评论正文；任务来源不出现审核动作，日志来源强制只读且无“修改日志”。

#### Scenario: 所有实现界面文档交付

- Test/check:
  - [X] openspec/changes/archive/2026-11-03-add-task-notification-center/evidence/NOTIFICATION_UI_REVIEW.md
  - [X] pwsh -NoProfile -Command "$t=tar -tf openspec/changes/archive/2026-11-03-add-task-notification-center/evidence/notification-screenshots-20261103.tar; $need=@('review/notification-center/light/02-original-list.png','review/notification-center/dark/02-original-list.png','review/notification-center/light/03-review-request.png','review/notification-center/dark/03-review-request.png','review/notification-center/light/19-review-actions.png','review/notification-center/dark/19-review-actions.png','review/notification-center/light/21-task-comment-target.png','review/notification-center/dark/21-task-comment-target.png','review/notification-center/light/22-journal-comment-target.png','review/notification-center/dark/22-journal-comment-target.png','review/notification-center/light/14-masked-task.png','review/notification-center/dark/14-masked-task.png','review/notification-center/light/15-masked-journal.png','review/notification-center/dark/15-masked-journal.png'); $missing=$need|Where-Object{$_ -notin $t}; if($missing){throw ('missing: '+($missing -join ','))}"
- Assertion scope: 归档审阅文档汇总首版六类与新增四类查看型界面，并注明样例 HTTP 数据、非真实数据库/测试结果边界；同名 tar 含浅/深色列表、审核处理页、任务/日志评论目标与失权占位成员。

### Requirement: 收件箱分隔行与组合筛选

#### Scenario: 不同时间和读态

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::relative notification time boundaries
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::processed unread request stays gray with red dot at large text size
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::本人已读的开放请求仍显示待处理且阅读不写处理状态
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::请求刷新只显示当前集合并保留结果读态
- Assertion scope: 相对时间覆盖分钟、小时、天、月、年边界；已处理未读同时显示灰色与红点，已读开放请求仍待处理；刷新仅显示本次服务端集合，移除旧请求而保留仍可见结果的已读状态，新增请求显示未读，不逐项取详情或标读。

#### Scenario: 窄屏与筛选返回

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::filters go to repository and do not mark read
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::processed unread request stays gray with red dot at large text size
- Assertion scope: 筛选条件传给仓库且不标读，窄屏大字长标题无溢出。
- Coverage note: 返回保留筛选/滚动及旧筛选迟到结果未由该组用例完整断言。

### Requirement: 紧凑通知行及左滑操作

#### Scenario: 左滑后设未读

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::left swipe reveals actions; failure preserves row; deletion removes it
- Assertion scope: 右滑不展开、左滑显示两个操作；显式调用设未读；删除失败保留行，成功移除，滑动本身不删除。
- Coverage note: 红点恢复和权威徽标更新由API/截图补充，现有组件用例未逐条断言所有刷新组合。

#### Scenario: 删除成功或失败

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::left swipe reveals actions; failure preserves row; deletion removes it
- Assertion scope: 右滑不展开、左滑显示两个操作；显式调用设未读；删除失败保留行，成功移除，滑动本身不删除。
- Coverage note: 红点恢复和权威徽标更新由API/截图补充，现有组件用例未逐条断言所有刷新组合。

### Requirement: 审核结果使用统一工作变动提示

#### Scenario: 创建和编辑审核通过文案一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::approvalAndCloseBodiesUseWorkChangeMessages
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::historicalResultBodiesUseUnifiedMessagesAndLosingViewRightDeniesReading
  - [X] pandora_actions/test/field/notifications/notification_result_copy_test.dart::approval results show the same work change message in list and detail
- Assertion scope: 后端新事件以及种入旧正文的历史通过事件在列表/详情返回约定提示；前端列表与详情展示同一正文，不显示内容更新或审核动作。

#### Scenario: 成功关闭提示工作动向

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::approvalAndCloseBodiesUseWorkChangeMessages
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::historicalResultBodiesUseUnifiedMessagesAndLosingViewRightDeniesReading
  - [X] pandora_actions/test/field/notifications/notification_result_copy_test.dart::closed results show the work direction message in list and detail
- Assertion scope: 新事件以及种入旧正文的历史关闭事件在列表/详情包含任务名与约定工作动向提示，前端显示一致。

#### Scenario: 失权结果通知不泄露任务

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::权限撤销 后通知列表清除旧条目且详情拒绝访问
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::部门归档 后通知列表清除旧条目且详情拒绝访问
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskAutomaticApprovalNotificationTest.java::historicalResultBodiesUseUnifiedMessagesAndLosingViewRightDeniesReading
- Assertion scope: 结果通知失权后列表为零且详情拒绝；前端刷新清除旧正文和任务名，不展示脱敏记录或本人读态。


### Requirement: 收件关系刷新后的通知展示

#### Scenario: 新审核人看到既有事件

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::sameDepartmentTeamChangeMovesOpenRequestReviewer
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::请求刷新只显示当前集合并保留结果读态
- Assertion scope: 真实组织变动为当前审核人补齐开放请求，列表/详情可处理且新关系未读；重复修正不增加行，不改变已有 delivered_at/read_at，结果历史关系保留。
- Coverage note: 后端真实事务核对组织变动与关系补齐，前端请求刷新用例核对权威集合变化后的列表与读态。


#### Scenario: 刷新不重置已读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead
- Assertion scope: 修正后保留原 read_at、个人 deleted_at 和真实处理人/时间/结果；资格恢复仍不把已读改未读或复活个人删除。


#### Scenario: 旧审核人移出列表

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::sameDepartmentTeamChangeMovesOpenRequestReviewer
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::请求刷新只显示当前集合并保留结果读态
- Assertion scope: 旧审核人的开放请求从列表、未读及详情资格中排除，历史关系和读态保留；结果历史关系不重建或删除。


#### Scenario: 普通顺延补齐当前请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::taskLevelRefreshRebuildsOnlyOpenRequestRelations
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::请求刷新只显示当前集合并保留结果读态
- Assertion scope: 跨部门顺延保留任务所属部门、原请求与轮次，由当前负责人解析唯一审核人，补齐开放请求关系；结果和历史关联事件不重建。


#### Scenario: 归档不补投

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departmentArchiveClearsOrdersWithoutNotificationRefresh
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::archivedTaskIsSkippedByTaskLevelRefresh
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::部门归档 后通知列表清除旧条目且详情拒绝访问
- Assertion scope: 归档不新增事件或收件关系，修正不遍历该任务通知；普通列表排除，前端详情请求拒绝并清除正文、跳转和未读，不改写历史读态。
