# Test Plan

Mapping only. `[X]` means the named test/check exists and its declared assertions were checked from test code; it does not mean the test ran or passed. Run results stay in test logs/CI.

## frontend--field-task-detail

### Requirement: 审核资格预判失败只收窄不阻断详情

#### Scenario: 服务端投影为有权

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核资格只消费服务端投影且不扫描组织目录
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::关闭申请通过生成 DTO 解码并审核：true
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::严格上级接受后进行中，并给出成功文字
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::严格上级驳回后转为已驳回，不显示完成时间
  - [X] pandora_actions/test/field/task_detail/task_close_review_test.dart::待关闭仅上级可审核，通过关闭、驳回恢复进行中
- Assertion scope: 待审核 API 用例断言 `reviewEligible=true` 时角色为严格上级、接受与驳回都在动作集合，且没有部门/团队/成员/用户关系或 `/api/users` 集合扫描；待关闭 API 用例断言接受/驳回动作；页面用例断言接受/驳回按钮及状态结果。
- Coverage note: 页面用例使用假仓储的 `viewerRole.strictSuperior`，不经过真实 API 投影；API 用例覆盖投影解码与禁止扫描。两类合起来覆盖场景，但没有单条“真实 API + 页面渲染”的端到端用例。

#### Scenario: 投影为无权或字段缺失

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核投影为 false 或缺失时详情可读且无审核动作
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::投影不可审核时仍展示详情且不显示无权限提示
- Assertion scope: API 用例在 false 与缺失两种响应下保留任务名称、状态“待审核”和详情正文，动作集合为空；页面用例断言详情仍展示、不显示接受/驳回、“无权限”提示或自动免审。
- Coverage note: false/缺失路径直接覆盖；旧服务端字段缺失与 false 在同一 API 用例中覆盖。

#### Scenario: 本人和不可审核状态不显示审核

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::本人和不可审核状态不显示审核动作
- Assertion scope: 创建者本人收到 true 时角色仍为 creator，动作集合恰为 `{edit}`；进行中、已驳回、已关闭收到 true 时都不出现接受/驳回。
- Coverage note: 模型动作矩阵已有 `task_detail_models_test`；本用例补充 API 投影与身份/状态组合。

#### Scenario: 服务端拒绝审核

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::动作失败提示可被消费，不残留
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::并发冲突：接受失败后状态仍是待审核并提示刷新
- Assertion scope: 控制器断言接受失败后失败对象存在且可清除；页面断言接受冲突后状态仍为待审核并显示刷新提示。
- Coverage note: 既有用例使用假仓储严格上级视图，不经过真实 API 投影；投影解码由 API 用例覆盖，服务端授权由 `backend--task` 的 `TaskServiceTest` 覆盖。

#### Scenario: 组织范围读取失败仍展示详情

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核投影为 false 或缺失时详情可读且无审核动作
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::投影不可审核时仍展示详情且不显示无权限提示
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::associationWithoutReviewScopeKeepsDetailButHidesReview
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::taskReadsAndReviewsUseProductionOrganizationScope
- Assertion scope: 前端 API 用例在 false/缺失投影时保留名称、状态“待审核”和详情正文，动作集合为空；页面用例断言详情可见、无接受/驳回、无“无权限”提示且状态保持待审核。MySQL E2E 断言：组织外团队/部门关联或撤销团队成员关系后，真实详情仍可读但 `reviewEligible=false`；可见的待审核非本人任务为 true；本人、进行中/免审任务为 false；审核前详情为 true、审核后为 false。
- Coverage note: MySQL 两个方法在补齐断言并核对后标记为 `[X]`；checkbox 只表示映射/断言核对，不表示运行或通过。数据库/查询异常没有注入模拟，也不在“详情仍可用”的保证内；本场景覆盖组织事实缺失（撤销团队关系）、范围拒绝（同部门其他团队/其他部门）与投影 true/false，不覆盖数据库故障降级。既有归档 delta/test-plan 的“不可用”措辞保留为历史记录，本 change 不修改其 review 结论。
