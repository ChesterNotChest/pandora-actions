# backend--membership Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 会员定义由创始人维护

#### Scenario: 会员定义与客户投影分离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/MembershipTest/MembershipMysqlTest.java::会员定义与客户投影分离
- Assertion scope: 输入：创始人新增定义，普通关联用户有权益 bool 而直接请求会员目录。断言：创始人可维护；普通人员只能在获授权客户上下文读取对应权益，目录请求拒绝。

#### Scenario: 会员定义长度边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/MembershipTest/MembershipMysqlTest.java::会员定义长度边界
- Assertion scope: 输入：名称为 64 与 65 码点，权益为 4000 与 4001 码点。断言：各上限值接受，超限返回字段校验错误且无部分写入。
