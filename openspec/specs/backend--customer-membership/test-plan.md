# backend--customer-membership Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户当前会员关系四字段与唯一组合

#### Scenario: 同一客户多个会员

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::同一客户多个会员
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerFoundationMysqlTest.java::客户会员当前关系四列与唯一组合
- Assertion scope: 同一客户加入会员甲、乙后两条关系并存；`(customer_id, membership_id)` 各唯一；关系表只有 `id/customer_id/membership_id/updated_at`，无合同、日期、资格、创建/停用列。

#### Scenario: 重复组合与非法引用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::重复组合与非法引用
- Assertion scope: 重复加入同一组合只有一行且返回原关系；不存在的客户/会员返回 404；关系数不变。

### Requirement: 当前会员关系直接增删

#### Scenario: 新增幂等与移除重加

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::新增幂等与移除重加
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::删除不存在组合幂等成功且不伪造已删除
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::并发加入同组合按客户锁串行且各一条成功审计
- Assertion scope: 重复加入幂等；移除后关系行物理不存在；重新加入生成新关系 id，updated_at 等于本次服务端毫秒时刻（未推进时钟时允许与前次相等）；无 disabled 或历史行；删除不存在的现有组合成功、关系数不变；并发正常请求由客户行锁串行，关系唯一且各自真实成功审计，不捕获唯一键异常重读。

#### Scenario: 非创始人与非法引用拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::非创始人与非法引用拒绝
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::普通人与管理员不能授权
- Assertion scope: 员工/仅查看者/管理员写关系 403；缺失客户/会员 404；非法请求后关系数不变；无代授权副作用。

### Requirement: 当前会员关系读取与稳定分页

#### Scenario: 多会员可见与第二页

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::多会员可见与第二页
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::当前关系第二页与JSON无合同日期
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::仅有会员权益bool员工读取第二页白名单
  - [x] pandora_actions/test/field/customers/customer_membership_test.dart::当前会员列表加载第二页并保留首批
- Assertion scope: 21 条关系按 updated_at DESC、id DESC 分页；第二页 total/last 正确；仅有 can_view_membership 的员工读取第二页只含名称/权益/更新时间，无维护动作/合同字段；详情内嵌首批 20 条及分页元信息；JSON 不含合同编号、日期、资格。

#### Scenario: 无权益授权不泄露

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::有客户关系无会员bool详情200键不存在列表403
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::无客户关系详情403
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::无会员bool不构建会员组
- Assertion scope: 有有效客户关系但无 can_view_membership 时，客户详情 200 且 membershipBenefits 键不存在（不是整单 403）；会员列表 403 且不返回 total；无有效客户关系时详情 403；增删 403；客户端不构建隐藏组、不显示数量占位。
