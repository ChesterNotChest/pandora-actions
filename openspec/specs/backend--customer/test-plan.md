# backend--customer Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户基础字段与类型

#### Scenario: 客户类型往返

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::客户类型往返
- Assertion scope: 输入：创始人创建企业和普通客户后读取。断言：类型、名称和合法可选字段准确返回；不出现客户表会员 id 或资格缓存。

#### Scenario: 字段边界与整单拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::字段边界与整单拒绝
- Assertion scope: 输入：名称输入 128 和 129 码点，或类型为空和非法枚举，并同时修改电话。断言：128 合法值接受；非法输入返回 VALIDATION_FAILED 并定位字段，其它字段不写入。

### Requirement: 客户范围与字段裁剪

#### Scenario: 创始人全量且普通关联只读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::创始人全量且普通关联只读
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::创始人全量且普通关联只读的HTTP状态与键裁剪
- Assertion scope: 输入：创始人无关联而管理员仅关联一个客户，二者列举并尝试修改。断言：创始人全量读写；管理员仅看本人关联客户，所有客户写请求为 FORBIDDEN。
- Coverage note: MySQL 定位验证真实持久化/授权集合，HTTP 定位在同一输入上验证状态码及隐藏 JSON 键不存在；两者共同覆盖本场景。

#### Scenario: 逐组字段不泄露

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::逐组字段不泄露
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::逐组字段不泄露的HTTP状态与键裁剪
- Assertion scope: 输入：普通人员只有联系方式和合同信息为 true。断言：仅联系人/联系电话及客户会员合同编号/签订日期可见；地址、备注、会员名称/权益/资格日期及其隐藏数据均不序列化。
- Coverage note: MySQL 定位验证真实持久化/授权集合，HTTP 定位在同一输入上验证状态码及隐藏 JSON 键不存在；两者共同覆盖本场景。

#### Scenario: 撤销后分页与详情一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::撤销后分页与详情一致
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::撤销后分页与详情一致的HTTP状态与键裁剪
- Assertion scope: 输入：创始人撤销关联后原用户搜索、翻页及使用旧详情地址。断言：列表和 total 排除该客户，单项读取拒绝；原缓存响应不能恢复授权。
- Coverage note: MySQL 定位验证真实持久化/授权集合，HTTP 定位在同一输入上验证状态码及隐藏 JSON 键不存在；两者共同覆盖本场景。
