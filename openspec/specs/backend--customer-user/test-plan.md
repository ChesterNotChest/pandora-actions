# backend--customer-user Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 显式授权与五项查看范围

#### Scenario: 默认只见基本信息

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::默认只见基本信息
- Assertion scope: 输入：创始人新增一条未选择可选范围的授权。断言：目标用户只能看到客户 id、名称、类型，五项均 false，不能编辑客户。

#### Scenario: 撤销重授和组织变化

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::撤销重授和组织变化
- Assertion scope: 输入：撤销后发生调动复职，再由创始人明确重授。断言：调动复职不补建或恢复授权；明确重授使用同一客户用户关系并按本次 bool 生效。

#### Scenario: 普通人与管理员不能授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::普通人与管理员不能授权
- Assertion scope: 输入：管理员或关联员工修改 bool 或为别人建立关系。断言：均按矩阵拒绝，不产生授权、恢复或代授权副作用。
