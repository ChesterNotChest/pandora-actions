# backend--customer-user Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 显式授权与四项查看范围

#### Scenario: 默认只见基本信息

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::默认只见基本信息
- Assertion scope: 新授权四项均 false；目标用户只见客户 id/名称/类型；不能编辑客户；名单返回该关系。

#### Scenario: 撤销重授和组织变化

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::撤销重授和组织变化
- Assertion scope: 撤销后组织调动/复职不恢复；明确重授复用同一关系行并按本次四项生效；`disabled_at` 首次时刻不被重复撤销覆盖。

#### Scenario: 普通人与管理员不能授权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::普通人与管理员不能授权
- Assertion scope: 管理员/员工写四项或为他人建关系均 403；无授权、恢复或代授权副作用；员工读名单 403。

#### Scenario: 受控名单姓名与访问边界

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::授权分页带真实姓名
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserQueryCountTest.java::姓名投影一次查询不随人数线性增长
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserAccessHttpTest.java::创始人按客户读名单且员工不能列举
  - [x] pandora_actions/test/field/customers/customer_user_access_test.dart::名单显示真实姓名与未知人员
- Assertion scope: 创始人分页只返回该客户当前有效关系，每行 name 来自 app_user 真实姓名（停用用户也显示）；缺失引用 name 为空/前端中性未知人员；不存在按用户或跨客户列表入口；查询不逐条取姓名。
