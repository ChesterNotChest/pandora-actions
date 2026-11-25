# frontend--field-notification Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 通知列表按时间展示事件摘要

#### Scenario: 请求和结果按时间混排

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::requestOnlyInboxUsesExistingInterfaces
- Assertion scope: 计划断言：仅展示服务端通过资源权限与事件细筛返回的本人通知，按时间顺序混排并显示对应标题与摘要，不套用任务总表布局，不额外通过推送或旁路补入条目
- Coverage note: 计划方法，尚未实现；请求既有接口，顺序正确，无推送订阅、平行查询或旧缓存补入。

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
  - [ ] pandora_actions/test/field/notifications/notification_processing_test.dart::当前审核人处理入口
- Assertion scope: 计划断言：先进入该通知对应任务详情，再在既有操作区同意或驳回；通知详情自身没有一键审核或绕过确认的隐藏动作

#### Scenario: 仅失去处理权

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_processing_test.dart::当前审核人处理入口
- Assertion scope: 计划断言：仅当仍满足该事件当前收件条件时可读通知并显示查看任务；不再符合事件候选时移出通知集合，不能只凭任务可见保留旧请求

### Requirement: 通知失权沿用当前权限判断

#### Scenario: 已阅读时权限被撤销

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::通知有效资格刷新与脱敏
- Assertion scope: 计划断言：该条移出当前列表并清除旧正文，详情按权限拒绝，只给通用失败反馈，不展示额外脱敏通知记录

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

#### Scenario: 目标删除

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::通知有效资格刷新与脱敏
- Assertion scope: 计划断言：按服务端共用权限结果移除或拒绝，不基于管理员/非管理员身份另造通知访问入口；任务完成不视为目标消失

- Coverage note: 计划方法与本轮修正规则对应，尚未实现；实现时核对完整前置与断言。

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
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::当前有效集合分隔行与组合筛选
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::筛选刷新保读态与个人删除
- Assertion scope: 计划断言：在服务端返回的当前可见通知集合内，仅本人关系 `read_at` 为空的条目显示红点；右侧显示刚刚或几分钟/小时/天/月/年前，详情仍有精确时间；已处理未读可同时灰色并有红点，失权或关系无效条目不由旧缓存恢复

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
  - [ ] pandora_actions/test/field/notifications/notification_list_state_test.dart::通知结果失权不返回脱敏详情
- Assertion scope: 计划断言：从当前集合移除并拒绝详情读取，不另提供脱敏通知记录，不显示旧名称或从旧正文恢复任务名称
- Coverage note: 计划方法，尚未实现；核对完成不构成独立删除及共用访问资格。

### Requirement: 收件关系刷新后的通知展示

#### Scenario: 新审核人看到既有事件

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：下一次请求通知列表时出现对应事件，新关系的已读为空、处理状态按原事件真实展示；不出现重复条目，已存在关系的读态不重置

#### Scenario: 刷新不重置已读

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：本人读态、个人删除状态、共享处理人、处理时间与结果保持不变，不重新标为未读

#### Scenario: 旧审核人移出列表

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：该通知从当前列表、未读与处理入口移除，历史关系与已读时间仍保留，不伪造处理结果

#### Scenario: 普通顺延补齐当前请求

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：列表按刷新后的当前审核人显示可处理请求，已读与历史处理状态保留；旧负责人/旧审核人不出现处理入口

#### Scenario: 归档不补投

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_task_request_test.dart::顺延后请求收件人与旧审核人移出
- Assertion scope: 计划断言：归档不新建事件或刷新收件关系；既有任务通知因普通 getter 不返回目标而从本次列表、未读与详情中排除，原通知关系与读态保留；管理员身份不使通知接口改用归档 getter
