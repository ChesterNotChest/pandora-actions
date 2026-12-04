# backend--membership Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 会员定义由创始人维护

#### Scenario: 会员定义与客户投影分离

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/MembershipTest/MembershipMysqlTest.java::会员定义与客户投影分离
- Assertion scope: 创始人维护目录；员工直接请求目录 403；有会员权益 bool 的员工只在客户详情读取当前会员名称/权益，不获得目录权限；删除仍被引用定义被拒绝。

#### Scenario: 会员定义长度边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/MembershipTest/MembershipMysqlTest.java::会员定义长度边界
- Assertion scope: 名称 64、权益 4000 码点接受；65/4001、空白名称/权益拒绝且不部分写入；更新失败保留原值。现有断言未涉及合同/日期，行为不变。
