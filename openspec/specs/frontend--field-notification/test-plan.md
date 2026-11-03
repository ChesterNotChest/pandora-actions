# frontend--field-notification Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 通知列表按时间展示事件摘要

#### Scenario: 请求和结果按时间混排

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::请求、关闭请求与结果按服务端时间混排且不使用旧任务三列表格
- Assertion scope: 审核请求、关闭请求和审核结果的标题、摘要与状态按仓库返回的服务端时间顺序垂直排列；列表不出现旧任务总表的“名字/标签/关联人”表头，也不把结果通知改写成待处理。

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
- Assertion scope: 详情只有“前往处理”，没有接受/驳回或一键审核；点击后实际路由到 `/task/71?notificationId=101`，真实任务详情显示既有接受/驳回操作区，并只读取服务端任务一次。

#### Scenario: 仅失去处理权

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_processing_test.dart::仅失去处理权时按钮改为查看任务且目标页不显示审核动作
- Assertion scope: 仍有查看权但 canProcess=false 时通知正文可读，按钮为“查看任务”而非“前往处理”；进入任务详情后即使服务端原任务视图为严格上级，页面也不显示接受/驳回，证明未沿用投递时的处理资格。

### Requirement: 历史失权与目标不可用显示脱敏占位

#### Scenario: 已阅读时权限被撤销

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::refresh after permission loss removes cached content and target button
- Assertion scope: 刷新撤权后去掉旧正文，显示中性占位并禁用目标按钮。

#### Scenario: 目标删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::processedMaskedAndMissingTargetsRemainUnreadUntilPersonalRead
  - [X] pandora_actions/test/field/notifications/notification_list_state_test.dart::目标已删除时列表和详情使用不可用占位且禁用跳转
- Assertion scope: 后端目标删除返回不可用脱敏响应并保留历史关系/未读；前端列表与详情只显示“相关内容已不可用”，不出现旧任务名或目标入口，详情快捷按钮禁用。

### Requirement: 会话与返回刷新保持通知上下文

#### Scenario: 处理后逐级返回

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::通知实际返回链：列表、详情、任务、详情、列表、首页并更新已读
- Assertion scope: 真实页面/路由/适配器链为首页→列表→详情→任务→详情→列表→首页，并更新个人已读数。
- Coverage note: 现有用例采用查看型事件；审核提交后的处理人刷新与原滚动位置仍未覆盖；通知详情/任务来源深链缺栈由 `frontend--field-navigation` 的深链用例覆盖，日志来源深链仍缺。

#### Scenario: 换账号与迟到请求

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::通知未知目标类型无跳转入口；退出清除详情
- Assertion scope: 未知目标类型禁用跳转且退出后清除通知详情。
- Coverage note: 登录恢复、403和换账号列表迟到结果的组合另需核对；不能用未知类型用例替代全部认证场景。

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
- Assertion scope: 相对时间边界与未来时间钳制，已处理未读仍灰色带红点。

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
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::approvalAndCloseBodiesUseWorkChangeMessages
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::historicalResultBodiesUseUnifiedMessagesInListAndDetail
  - [X] pandora_actions/test/field/notifications/notification_result_copy_test.dart::approval results show the same work change message in list and detail
- Assertion scope: 后端新事件以及种入旧正文的历史通过事件在列表/详情返回约定提示；前端列表与详情展示同一正文，不显示内容更新或审核动作。

#### Scenario: 成功关闭提示工作动向

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::approvalAndCloseBodiesUseWorkChangeMessages
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::historicalResultBodiesUseUnifiedMessagesInListAndDetail
  - [X] pandora_actions/test/field/notifications/notification_result_copy_test.dart::closed results show the work direction message in list and detail
- Assertion scope: 新事件以及种入旧正文的历史关闭事件在列表/详情包含任务名与约定工作动向提示，前端显示一致。

#### Scenario: 失权结果通知不泄露任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskNotificationServiceTest.java::historicalRelationPersistsButAllTargetAndPeopleFieldsAreMasked
  - [X] pandora_server/src/com/pandora/server/tests/TaskAutomaticApprovalNotificationTest.java::historicalResultBodiesUseUnifiedMessagesInListAndDetail
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::automaticManualAndLegacyResultsPreserveRealProcessorMetadata
  - [X] pandora_actions/test/field/notifications/notification_result_copy_test.dart::masked result messages never restore the task name
- Assertion scope: 后端失权响应隐藏正文/名称/人员；前端列表与详情仅显示中性说明且无目标入口。
