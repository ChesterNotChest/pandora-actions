# backend--customer-membership Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户会员记录独立保存

#### Scenario: 多次签约与日期事实

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::多次签约与日期事实
- Assertion scope: 输入：创始人为同一客户建立两条不同会员合同后读取。断言：两条记录分别保留引用、编号与 DATE，不覆盖历史，也不写客户表当前会员。

#### Scenario: 两个授权维度独立

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::两个授权维度独立
- Assertion scope: 输入：分别以仅合同 bool 和仅权益 bool 的人员读取同一客户。断言：前者只得关系标识、合同编号和签订日期；后者只得会员名称、权益内容与资格起止，不互相泄露。

#### Scenario: 非法引用日期和编号不写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::非法引用日期和编号不写入
- Assertion scope: 输入：提交不存在的客户或会员、结束早于开始或 65 码点编号。断言：返回稳定的引用或字段错误，整单不新增记录。

### Requirement: 会员读取投影与历史稳定分页

#### Scenario: 投影跨页和维护隔离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::投影跨页和维护隔离
  - [X] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::三种投影第二页权限与JSON裁剪
- Assertion scope: 输入：客户有超过 20 条签约记录，创始人读 management、仅权益 bool 员工读 benefits、仅合同 bool 员工读 contracts 的第二页，并分别访问无权投影及写入。断言：三种投影均按 startsOn DESC,id DESC 得到正确第二页及 total；各只读组仅含授权字段，普通人无权的投影及全部写入拒绝；客户详情各可见组首批至多 20 条并带分页元信息，无权组及其 total 键完全不存在。
- Coverage note: MySQL 定位验证真实持久化/授权集合，HTTP 定位在同一输入上验证状态码及隐藏 JSON 键不存在；两者共同覆盖本场景。
