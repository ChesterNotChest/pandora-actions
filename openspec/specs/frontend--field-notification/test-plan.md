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
- Assertion scope: 红点消失，状态仍为查看通知，不出现同意、驳回、处理人或“已处理”
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 打开评论所属页面

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_comment_target_test.dart::任务评论通知进入任务详情并定位原评论
  - [X] pandora_actions/test/field/notifications/notification_comment_target_test.dart::日志评论通知进入只读日志全文并定位原评论
- Assertion scope: 进入对应任务/日志的实际内容及评论区并定位原评论；超过当前评论页时可按既有分页继续定位，已不存在时给中性说明，不伪造评论
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 所有实现界面文档交付

- Test/check:
  - [X] openspec/changes/archive/2026-11-03-add-task-notification-center/evidence/NOTIFICATION_UI_REVIEW.md
  - [X] pwsh -NoProfile -Command "$t=tar -tf openspec/changes/archive/2026-11-03-add-task-notification-center/evidence/notification-screenshots-20261103.tar; $need=@('review/notification-center/light/02-original-list.png','review/notification-center/dark/02-original-list.png','review/notification-center/light/03-review-request.png','review/notification-center/dark/03-review-request.png','review/notification-center/light/19-review-actions.png','review/notification-center/dark/19-review-actions.png','review/notification-center/light/21-task-comment-target.png','review/notification-center/dark/21-task-comment-target.png','review/notification-center/light/22-journal-comment-target.png','review/notification-center/dark/22-journal-comment-target.png','review/notification-center/light/14-masked-task.png','review/notification-center/dark/14-masked-task.png','review/notification-center/light/15-masked-journal.png','review/notification-center/dark/15-masked-journal.png'); $missing=$need|Where-Object{$_ -notin $t}; if($missing){throw ('missing: '+($missing -join ','))}"
- Assertion scope: 所属 OpenSpec 归档变更的 evidence 文档汇总首版与新增界面，图片按归属打包为 tar，覆盖浅/深色主题、列表、详情、处理页、评论目标、失权占位，注明样例数据与真实测试边界；不得以截图代替测试结果
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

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
  - [X] pandora_actions/test/field/notifications/notification_handover_test.dart::新审核人看到既有事件
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::审核人变化沿用原交接请求
- Assertion scope: 负责人未变时新审核人可见开放审核/验收/交接请求；负责人顺延时仅仍开放的内容审核/验收请求可补投，旧交接申请失效；新关系已读为空、处理状态按原事件真实展示，不重复条目或重置既有读态
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 刷新不重置已读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationDeliveryMysqlTest.java::refreshPreservesDeletionProcessingMetadataAndNonReviewerRead
- Assertion scope: 本人读态、个人删除状态、共享处理人、处理时间与结果保持不变，不重新标为未读
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 旧审核人移出列表

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_handover_test.dart::旧审核人移出列表
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::teamDisableRefreshesHandoverReviewer
- Assertion scope: 该请求通知从当前列表、未读与处理入口移除，历史关系与已读时间仍保留，不伪造处理结果；其结果/评论通知若仍满足各自候选及查看权则保留
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 普通顺延补齐当前请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::taskLevelRefreshRebuildsOnlyOpenRequestRelations
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::请求刷新只显示当前集合并保留结果读态
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::自动修正后旧交接不能覆盖
- Assertion scope: 列表按当前审核人显示仍开放的内容审核/验收请求；原负责人交接申请失效并退出列表与处理入口、不补投；已读与历史处理状态保留，旧负责人/旧审核人不出现处理入口
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

#### Scenario: 归档不补投

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departmentArchiveClearsOrdersWithoutNotificationRefresh
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationCorrectionServiceTest.java::archivedTaskIsSkippedByTaskLevelRefresh
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::部门归档 后通知列表清除旧条目且详情拒绝访问
- Assertion scope: 归档不新建事件或刷新收件关系；既有任务通知因普通 getter 不返回目标而从本次列表、未读与详情中排除，原通知关系与读态保留；管理员身份不使通知接口改用归档 getter
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 交接通知只处理对应申请

#### Scenario: 接受和驳回走交接接口

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_handover_test.dart::接受和驳回走交接接口
  - [X] pandora_actions/test/field/notifications/notification_handover_test.dart::交接请求进入详情且处理后当前集合和计数刷新
  - [X] pandora_actions/test/field/notifications/notification_task_request_test.dart::交接通知不能触发任务内容审核
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::当前审核人在任务详情处理交接
- Assertion scope: 携带原申请及通知身份调用专用交接审核动作，防重复提交；刷新列表与计数，不调用任务内容审核或验收动作，通知详情没有一键审核
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 失效条目不继续操作

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_handover_test.dart::失效条目不继续操作
  - [X] pandora_actions/test/field/notifications/notification_task_request_test.dart::失效交接通知不恢复新申请的处理资格
  - [X] pandora_actions/test/field/notifications/notification_handover_test.dart::停留期间交接失效时收束按钮并刷新集合计数
- Assertion scope: 以后端处理结果收束旧入口并刷新，不重复处理或提前显示负责人已经更换
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。
