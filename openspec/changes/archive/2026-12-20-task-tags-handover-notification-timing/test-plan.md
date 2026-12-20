# Test Plan

## backend--tag-target

### Requirement: 第一个所选标签决定任务颜色

#### Scenario: 移除与重新添加

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryTest/TaskHistoryMysqlTest.java::tagHistoryPreservesSelectionOrderAcrossReaddAndRestore
  - [X] pandora_actions/test/field/annotations/tag_color_test.dart::标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比
- Assertion scope: 服务端移除/重加后标签顺序正确（B、A）；前端任务主体底色取第一个标签，任务状态不再决定颜色。
- Coverage note: 服务端颜色断言由 `TaskHistoryMysqlTest#tagHistoryPreservesSelectionOrderAcrossReaddAndRestore` 的恢复后首标签 HEX 覆盖，前端组件用例覆盖底色；移除/重加后当次首标签颜色、刷新及第二设备读取未单独构造。

#### Scenario: 持久化手动标签顺序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::reorderPersistsAndValidates
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::manualOrderPersistsForTasksAndJournalsWithoutChangingTheirBusinessState
- Assertion scope: 验证任务和日志的顺序及读回、任务详情首标签及其颜色值、任务状态和审核通知轮次、日志正文不变；覆盖无权、重复 ID、标签移除后使用过期全集的拒绝。
- Coverage note: 尚未单独对重排与增删的竞态做并行 MySQL 注入，也未在此测试读取日志的所有业务字段。

## backend--task

### Requirement: 负责人交接经申请审核后生效

#### Scenario: 申请待审不转移责任

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::申请待审不转移责任
- Assertion scope: 断言提交后申请待审、请求通知关联正确、任务负责人仍为 A，并比较任务快照及提名人访问权限。
- Coverage note: 失败事务回滚另有既有用例，本行未验证错误路径。

#### Scenario: 审核通过才更换负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核通过才更换负责人
- Assertion scope: 断言通过后负责人、请求状态、版本条数、审计、任务其他字段、新负责人权限与收件关系。
- Coverage note: 本行未验证版本不可变性或调用新负责人的动态审核资格。

#### Scenario: 审核未通过相当于没有申请

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核未通过相当于没有申请
- Assertion scope: 断言驳回后负责人及任务快照未改、版本和结果告知未新增、申请与审计保留，并可再次发起。
- Coverage note: 未直接验证通知列表中待处理项的移除。

#### Scenario: 已完成或归档禁止交接

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::已完成或归档禁止交接
- Assertion scope: 断言已完成和归档任务的交接申请及审核被拒绝，负责人不变。
- Coverage note: 未调用普通写入携带负责人或管理员归档只读接口。

#### Scenario: 待验收交接不改变验收

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::待验收交接不改变验收
- Assertion scope: 断言接任成功，待验收状态、完成时间和轮次保持，并覆盖普通维护限制。
- Coverage note: 未直接验证标签编辑或基于新负责人执行动态验收人操作。

#### Scenario: 提名人与审核人不是权限旁路

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::提名人与审核人不是权限旁路
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::交接目标必须属于任务部门
- Assertion scope: 断言非法发起、审核或提名的 HTTP 拒绝状态，核对负责人及申请、任务版本、通知计数，并覆盖同部门合法提名。
- Coverage note: 缺少错误码细分、其他任务字段对比、旧创建人及无权驳回路径。

#### Scenario: 申请资格与审核人重判

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::申请资格与审核人重判
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskHandoverOperationsTest.java::selfReviewApprovesWithoutPendingNotification
- Assertion scope: 断言自审直接通过且无待审通知；原审核人失效后请求被拒，候选失效时新审核人接受失败、负责人不变且仍可驳回。
- Coverage note: 未直接尝试替换候选人，旧审核人的拒绝仅覆盖该用例内的组织变化。

#### Scenario: 待审核禁止新交接

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskHandoverOperationsTest.java::pendingReviewBlocksNewRequestOnly
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/TaskHandoverNotificationMysqlTest.java::不混用其他轮次
- Assertion scope: 待审核时发起新申请被拒，不保存申请或发送通知；已有交接可以被审核。MySQL 用例真实发起交接后再编辑任务，使任务进入待审核，交接审核仍成功且内容审核通知保持待处理。

## frontend--field-task-detail

### Requirement: 任务详情支持多标签且独立保存标记

#### Scenario: 多标签保存

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::连续添加两个标签只调用标记接口，首标签着色并按服务端状态呈现
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::标签标记失败保留任务编辑草稿
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::遮挡期间的刷新只登记待刷新，恢复可见后自动补读一次
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::连续选择多标签，移除首个再添加时排在末尾
  - [X] pandora_actions/test/field/annotations/tag_color_test.dart::标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比
- Assertion scope: 页面用例连续添加“重要”“设计”，断言只发生两次 `mark`、任务端点只有自动读取（首取后至少两次刷新）、没有内容编辑/重提/关联人调用，任务名称与详情不变；第二次标记后任务状态按注入服务端返回变为待审核，名称卡颜色取首标签 `#FF0000`。标记失败用例在任务编辑态下断言名称草稿仍在、可继续提交，且未发生任务写入。控制器用例断言遮挡期间 `refresh` 不发请求、恢复可见后只补读一次并读取到新状态/首色。组件用例负责多标签集合/顺序、移除后追加顺序及颜色函数。
- Coverage note: 页面用例使用注入端口而非真实 HTTP；标签选择器是覆盖详情页的路由，生产控制器在遮挡时只登记待刷新，恢复可见后自动补读一次，测试等待自动读取次数而不手工刷新。

#### Scenario: 新建任务随创建一次提交标签

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createSendsSelectedInitialTagsOnce
  - [X] pandora_actions/test/field/task_detail/task_create_tags_flow_test.dart::新建任务带初始标签创建成功后直接进入详情且不补发标记请求
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::任务创建、编辑关联人全部走生成 DTO 请求体且没有删除请求
- Assertion scope: 组件用例断言 `create` 只调用一次、`initialTags` 按选择顺序提交、创建回调得到非空 id；生产装配用例通过 `FieldApp` 真实路由断言创建成功后进入 `/task/60` 详情，且没有补发普通标签标记请求；API 用例断言生成的请求体携带 `initialTagIds`。
- Coverage note: 页面/路由与 API 请求体分开验证；未用真实后端事务，事务写入由 `backend--tag-target`/创建合同覆盖。

#### Scenario: 初始标签失败不产生重复任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createFailureKeepsSelectedTagsAndFieldError
  - [X] pandora_actions/test/field/task_detail/task_create_tags_flow_test.dart::初始标签创建失败只创建一次且保留表单与标签
- Assertion scope: 组件用例断言创建失败后已选标签、任务名称和 `initialTagIds` 字段错误仍在、没有错误提示为成功；重复创建用例进一步断言失败后 `create` 调用次数仍为一次、没有进入详情，等待后也不自动重试。
- Coverage note: “不触发第二次创建”由新用例显式断言。

#### Scenario: 新建与编辑拖动任务标签

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_reorder_test.dart::任务标签拖动
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createSendsSelectedInitialTagsOnce
- Assertion scope: 拖动时新建组件上报重排后的初始序列且不请求重排接口；独立标签区发送新顺序并渲染服务端回应。新建表单用例另验证请求携带选定顺序且只发送一次。
- Coverage note: 首标签颜色另由后端读回测试与既有标签着色测试覆盖，未在同一拖动截图流程验证整张任务卡换色；拖动及表单创建请求分别验证。

## frontend--field-task-detail

### Requirement: 当前负责人通过专用交接入口移交责任

#### Scenario: 提交后仍显示原负责人

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::提交后仍显示原负责人
- Assertion scope: 断言发起后仍显示原负责人和待审目标，同一申请不再开放重复申请。
- Coverage note: 未单独断言按钮与状态区域的结构、箭头/独立卡的不存在、提名人的访问权限。

#### Scenario: 拒绝后正常继续任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::拒绝后正常继续任务
- Assertion scope: 拒绝后的页面刷新仍显示原负责人，移除待审提示。
- Coverage note: 未专门断言维护资格或其他失败状态 UI 的不存在。

#### Scenario: 通过后刷新权限与身份

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::通过后刷新权限与身份
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::审核通过才更换负责人
- Assertion scope: 断言批准后重新加载详情和无权提示，后端断言接任后的负责人和相关权限。
- Coverage note: 未直接断言退出路由或旧负责人无自动关联的具体写入行为。

#### Scenario: 只读任务和非法候选

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::只读任务和非法候选
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::交接查找与搜索始终限定任务部门，排除当前负责人
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::快速重复点击只打开一个人员选择页
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::窄屏下身份卡等高且交接按钮可用
  - [X] pandora_actions/test/shared/people_lookup_api_repository_test.dart::组织归档和人员离职后刷新不复用旧目录
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::交接目标必须属于任务部门
- Assertion scope: 断言只读入口隐藏，选人按任务部门过滤且排除当前负责人，失效或非法候选被拒绝；覆盖窄屏身份卡和快速点击。
- Coverage note: 长姓名下完成整个选择到保存流程未单独联验。

#### Scenario: 当前审核人在任务详情处理交接

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::当前审核人在任务详情处理交接
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::审核资格变化后提交被拒并收束交接入口
- Assertion scope: 断言交接接受及驳回动作呈现，接受使用专用接口，普通编辑隐藏，资格变化后相关入口收束。
- Coverage note: 未在本组断言比较 A/X 所在布局或执行驳回调用。

#### Scenario: 待审核时只关闭新申请

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_handover_test.dart::待审核时只关闭新申请
- Assertion scope: 待审核时负责人看不到申请入口且未发起写入；有权审核的用户仍可看到已有交接的同意和驳回动作。
- Coverage note: 前端用例仅核对待审核场景的按钮，未在该页面点击完成审核；后端已独立覆盖待审核期间接受既有交接。

## frontend--field-journal

### Requirement: 日志标签支持独立排序

#### Scenario: 新建与编辑拖动日志标签

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_reorder_test.dart::日志标签拖动
  - [X] pandora_actions/test/field/journal/journal_initial_tags_test.dart::createFormSendsSelectedExistingTagsWithJournal
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::manualOrderPersistsForTasksAndJournalsWithoutChangingTheirBusinessState
- Assertion scope: 新建选择器上报拖动后的列表，创建表单断言保存一次且携带按选择顺序排列的初始标签；已有日志独立写重排顺序，MySQL 再读得到该顺序且正文不变。
- Coverage note: 拖动及实际日志创建请求分开验证，未将两步合为一个端到端测试，也未直接断言创建后没有另发标签接口。

## frontend--field-background-notifications

### Requirement: 前台及时检查系统通知

#### Scenario: 前台轮询与恢复

- Test/check:
  - [X] pandora_actions/test/field/notifications/background/background_notification_settings_test.dart::前台每分钟与恢复立即检查
  - [X] pandora_actions/test/field/notifications/background/background_notification_poll_lock_test.dart::前台和工作进程竞争只发布一次
- Assertion scope: 前台达到一分钟检查，切后台停止前台定时，回前台立即查且不重复注册工作任务，保留 15 分钟工作配置。注入锁争用，确认释放后再查且只有一次发布和一致的持久状态。
- Coverage note: 人工设备上尚未验证 Android Worker 与主界面实际跨隔离区争用、旧代次仍持锁时的交错及系统通知栏展示。
