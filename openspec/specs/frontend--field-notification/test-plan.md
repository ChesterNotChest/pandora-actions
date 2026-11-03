# frontend--field-notification Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 通知列表按时间展示事件摘要

#### Scenario: 请求和结果按时间混排

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 本人同时收到审核请求、关闭请求和审核结果 - THEN 按服务端时间顺序混排，分别展示对应标题与摘要，不套用旧任务总表的名字/标签/关联人三列表格
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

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
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 本人阅读仍开放的请求但未执行业务动作 - THEN 红点消失，仍显示待处理；不能把阅读动作当作审核或关闭成功
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 通知详情显示事件与共享处理记录

#### Scenario: 查看别人完成的处理

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 乙打开已由甲处理的通知且仍可查看目标 - THEN 详情显示甲、处理时间及结果，乙的已读按自己的打开结果记录，不提供重复处理动作
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 已读写入失败

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::failed read keeps content and retry changes only read state
- Assertion scope: 标读失败保留内容和未读状态，可重试，成功只改变本人读态。

### Requirement: 详情下方快捷进入当前合法目标

#### Scenario: 从审核请求进入处理

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 本人打开仍有效且有处理资格的审核请求并点击前往处理 - THEN 先进入该通知对应任务详情，再在既有操作区同意或驳回；通知详情自身没有一键审核或绕过确认的隐藏动作
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 仅失去处理权

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 本人仍有任务查看权但已没有审核资格 - THEN 通知仍可阅读，按钮为查看任务，目标页不显示审核动作；不能沿用投递时的资格
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 历史失权与目标不可用显示脱敏占位

#### Scenario: 已阅读时权限被撤销

- Test/check:
  - [X] pandora_actions/test/field/notifications/notification_pages_test.dart::refresh after permission loss removes cached content and target button
- Assertion scope: 刷新撤权后去掉旧正文，显示中性占位并禁用目标按钮。

#### Scenario: 目标删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/NotificationApiMysqlTest.java::processedMaskedAndMissingTargetsRemainUnreadUntilPersonalRead
- Assertion scope: 权限撤销及目标删除返回脱敏/不可用占位，历史本人关系保留且计入未读。
- Coverage note: 前端目标删除后的按钮与缓存组合需结合页面用例补核。

### Requirement: 会话与返回刷新保持通知上下文

#### Scenario: 处理后逐级返回

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::通知实际返回链：列表、详情、任务、详情、列表、首页并更新已读
- Assertion scope: 真实页面/路由/适配器链为首页→列表→详情→任务→详情→列表→首页，并更新个人已读数。
- Coverage note: 现有用例采用查看型事件；审核提交后的处理人刷新、原滚动位置及全部深链缺栈组合待补核。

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
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 用户从任务或日志评论通知点击查看评论 - THEN 进入对应任务/日志的实际内容及评论区并定位原评论；超过当前评论页时可按既有分页继续定位，已不存在时给中性说明，不伪造评论
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 所有实现界面文档交付

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 本轮查看型扩展实现完成 - THEN 所属 OpenSpec 归档变更的 evidence 文档汇总首版与新增界面，图片按归属打包为 tar，覆盖浅/深色主题、列表、详情、处理页、评论目标、失权占位，注明样例数据与真实测试边界；不得以截图代替测试结果
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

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
