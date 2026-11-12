# Test Plan

## frontend--field-home

### Requirement: 问候头像随本人换头像即时刷新

#### Scenario: 在「我的」页换头像后返回首页

- Test/check:
  - [X] `pandora_actions/test/field/home/home_greeting_test.dart::本人上传新头像后首页问候立即刷新，无需重建页面`
- Assertion scope: 首页保持挂载时写入新头像字节并广播，问候头像从姓名首字切换为真实图片，无需重建页面。

#### Scenario: 其他页面的头像同步刷新

- Test/check:
  - [X] `pandora_actions/test/shared/user_avatar_test.dart::同一端口广播时多个已挂载头像一起刷新`
- Assertion scope: 两个已挂载头像共享同一端口；任一头像写入新字节后，所有挂载点都重读并各取自己的字节。

#### Scenario: 头像端口未接线

- Test/check:
  - [X] `pandora_actions/test/shared/user_avatar_test.dart::未接线端口回退姓名首字且不报错`
- Assertion scope: `UnavailableAvatarRepository` 挂载时回退姓名首字，不发起网络请求、不抛异常。

#### Scenario: 组件销毁后不再响应

- Test/check:
  - [X] `pandora_actions/test/shared/user_avatar_test.dart::销毁后不再响应端口通知`
- Assertion scope: 卸载后端口广播不再触发读取，无异常、无监听泄漏。

## frontend--field-calendar

### Requirement: 月视图定期刷新

#### Scenario: 停留月视图超过 15 秒

- Test/check:
  - [X] `pandora_actions/test/field/calendar/calendar_month_polling_test.dart::月视图可见时每 15 秒静默刷新一次`
- Assertion scope: 不足 15 秒不读取；跨过周期后读取次数增加；卸载后无残留计时器异常。

#### Scenario: 切换到周视图

- Test/check:
  - [X] `pandora_actions/test/field/calendar/calendar_month_polling_test.dart::切到周视图后停止轮询`
- Assertion scope: 切到周视图后等待 15 秒不再产生读取。

#### Scenario: 页面不可见或退到后台

- Test/check:
  - [X] `pandora_actions/test/field/calendar/calendar_month_polling_test.dart::页面不可见时不启动轮询`
  - [X] `pandora_actions/test/field/calendar/calendar_month_polling_test.dart::被详情遮挡时切后台再恢复，不重启月视图轮询`
  - [X] `pandora_actions/test/core/ui/gesture_and_frame_test.dart::路由仍被遮挡时恢复前台不报告可见`
- Assertion scope: 不可见时不启动；详情遮挡期间切后台再恢复，页面仍报告不可见且不产生读取；关闭详情后恢复可见并重新开始轮询。

#### Scenario: 分页读取途中离开月视图

- Test/check:
  - [X] `pandora_actions/test/field/calendar/calendar_inflight_cancel_test.dart::月刷新第一页返回前切到周视图，不再请求下一页`
  - [X] `pandora_actions/test/field/calendar/calendar_inflight_cancel_test.dart::月刷新第一页返回前退到后台，不再请求下一页`
- Assertion scope: 第一页挂起期间切周或退后台，第一页返回 `hasMore` 后不再出现同月份的下一页请求。

#### Scenario: 应用在后台首次构建月视图

- Test/check:
  - [X] `pandora_actions/test/field/calendar/calendar_month_polling_test.dart::应用在后台时首次构建不发起读取`
- Assertion scope: 后台首帧的读取次数为 0，不在收到不可见通知前先发一次无效读取。

#### Scenario: 刷新失败不打断阅读

- Test/check:
  - [X] `pandora_actions/test/field/calendar/calendar_controller_test.dart::下一页失败：已加载内容保留、不显示为已到末尾，重试只补下一页`
- Assertion scope: 读取失败时已载入内容保留，不被清空或伪装成已到末尾。
- Coverage note: 定时器 tick 与手动刷新共用同一加载协调；滚动位置保持由 `_refreshContinuousMonths()` 现有实现保证，本轮轮询用例只断言读取次数与停止条件，不重复断言滚动。

## frontend--field-task-detail

### Requirement: 创建任务必须至少一个关联人

#### Scenario: 未选关联人直接提交

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_create_page_test.dart::未选择关联人时创建被拦下，不发请求并提示必填`
- Assertion scope: 页面停留、显示「请至少选择一个关联人」、仓库未收到创建请求。

#### Scenario: 选择关联人后提交

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_create_page_test.dart::新建任务页提交生成真实领域草稿并回到详情回调`
  - [X] `pandora_actions/test/field/task_detail/task_create_tags_flow_test.dart::新建任务带初始标签创建成功后直接进入详情且不补发标记请求`
- Assertion scope: 选中关联人后草稿带真实 id 并成功提交，成功回调进入详情。

#### Scenario: 编辑已有任务

- Test/check:
  - [X] `pandora_actions/test/field/task_detail/task_detail_models_test.dart::关联人为空与有关联人是两种可区分的事实`
- Assertion scope: 空关联人在草稿层仍是可提交的合法状态；仅创建页显式传 `requireAssignees: true` 时拦截。
- Coverage note: 编辑请求体不含关联人字段，重提沿用默认校验参数；控制器既有编辑用例保持通过。

## backend--task

### Requirement: 创建任务请求必须包含关联人

#### Scenario: 缺省关联人

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskApiTest.java::missingAssigneesIsRejected`
- Assertion scope: 缺省 `assigneeUserIds` 返回 400 `VALIDATION_FAILED` 且 `error.fields.assigneeUserIds` 为「请至少选择一个关联人」。

#### Scenario: 空关联人数组

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskApiTest.java::missingAssigneesIsRejected`
- Assertion scope: `assigneeUserIds: []` 返回同样的 400 校验失败，服务层未被调用。

#### Scenario: 至少一个关联人

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskApiTest.java::successUsesUnifiedEnvelope`
- Assertion scope: 请求体携带一个有效关联人时创建成功，响应仍是统一信封。

#### Scenario: 契约表达必填与数量下限

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskOpenApiContractTest.java::snapshotsRequireAssigneeUserIds`
- Assertion scope: 两份快照的 `TaskCreateRequest.required` 都含 `assigneeUserIds`，且该属性 `minItems=1`。

#### Scenario: 编辑与重提不受影响

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::editRejectsOverLimitNameAndDetail`
  - [X] `pandora_server/src/com/pandora/server/tests/TaskWriteValidationHttpTest.java::resubmitRejectsOverLimitNameAndDetail`
- Assertion scope: 编辑与重提请求体不含关联人字段仍能到达内容校验，不被关联人必填拦截。
