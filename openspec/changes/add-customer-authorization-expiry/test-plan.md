# Test Plan

<!-- Mapping only. New/changed tests are planned and remain unchecked until created and their assertions are reviewed. -->

## backend--customer-user

### Requirement: 收回时间与到期自动销毁

#### Scenario: 收回时间下界与过去时刻

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::收回时间不得早于创建时间且允许过去时刻
- Assertion scope: 真实 MySQL 环境经 PUT 提交早于 created_at 的 revokeAt 被拒且行数据不变；改为 created_at 之后（含早于当前时刻）的值保存成功，视图返回该值；清空后 revokeAt 为空；全程仅一行关系。
- Coverage note: 计划中的新测试方法，尚未创建与确认断言。

#### Scenario: 到期自动销毁与已撤销行豁免

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::到期行物理删除并审计且已撤销行豁免
- Assertion scope: 真实 MySQL 环境执行一轮清理后，有效且 revoke_at 已过期的行被物理删除、审计记录销毁事件、有效名单与按客户查询不再返回该用户、该用户按客户可见范围查询不再返回该客户；disabled_at 非空且 revoke_at 已过期的行保留，创始人重授仍复用原行并按新四项开关与新收回时间生效。
- Coverage note: 计划中的新测试类（仿 EmployeeContractCleanupService 的既有清理测试惯例），尚未创建；上述两处扩展断言随测试一并实现。

#### Scenario: 重复分配只能编辑

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::重复提交复用同一行并按新值生效
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserConcurrencyMysqlTest.java::并发提交串行复用同一行且均按编辑生效
- Assertion scope: 已授权用户再次提交时复用同一关系行且开关/收回时间按新值生效；两条真实并发连接同时提交同一 pair 时，两个请求均成功且后到者按编辑复用同一行，最终仅存在一行关系（客户行锁串行化，唯一键只作绕过服务路径的兜底说明，不作并发断言）。
- Coverage note: 两个定位均为计划中的新测试方法，尚未创建；并发语义以既有 CustomerUserConcurrencyMysqlTest 的双连接串行惯例为准。

## frontend--field-customer-detail

### Requirement: 授权收回时间输入与不可选提示

#### Scenario: 不可选区域提示与合法选择

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::收回时间选择器禁用早于创建时间的日期并提示
- Assertion scope: 编辑弹窗打开选择器后，早于该行 createdAt 的日期不可选中且呈现禁用态与不可选提示；选择 createdAt 之后（含早于当前时刻）的时间可确认并回填。
- Coverage note: 计划中的新测试，尚未创建；依赖 PaperDateTimeField 支持下界参数后的渲染行为。

#### Scenario: 静态校验与编辑闭环

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::收回时间静态校验拦截并完成编辑清空闭环
- Assertion scope: 提交早于创建时间的收回时间被表单拦截且无网络请求；改为合法值保存后条目显示新收回时间；清空后条目不再显示收回时间且仍可再次编辑。
- Coverage note: 计划中的新测试，尚未创建。

#### Scenario: 已分配用户只能编辑

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::已分配条目无新增入口且回显编辑
- Assertion scope: 已授权条目点按进入的弹窗不出现人员选择入口，回显现有四项开关与收回时间，保存后仍为同一关系；新增入口仅对未分配用户出现。
- Coverage note: 计划中的新测试，尚未创建。
