# backend--customer Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户基础字段与类型

#### Scenario: 客户类型往返

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::客户类型往返
- Assertion scope: 创建企业/普通客户后读取，名称、类型、联系人、合法 11 位手机号、地址、备注准确；不出现客户表会员 id 或资格缓存列。
- Coverage note: 现有定位仍断言合同组，需按新四 bool/当前关系模型改写；改写前不勾选。

#### Scenario: 字段边界与整单拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::字段边界与整单拒绝
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerFoundationMigrationMysqlTest.java::客户电话迁移按trim归一化
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::未知字段/超限/空名整单拒绝，PATCH 缺省保持且空白清 null
- Assertion scope: 名称 128/129、类型空/非法、手机号 11 位合法/`111`/12 位、联系人/地址/备注超限时，合法值接受，非法返回 VALIDATION_FAILED 并定位字段，整单不写入；PATCH 缺省保持、空白/显式 null 清空电话；迁移按 TRIM 后新规则保存合法值、非法值置 null，不保留旧格式读取路径。

### Requirement: 客户范围与字段裁剪

#### Scenario: 创始人全量且普通关联只读

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::创始人全量且普通关联只读
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::创始人全量且普通关联只读的HTTP状态与键裁剪
- Assertion scope: 创始人读写全量；管理员仅看本人有效关联客户，所有客户写请求 403；列表/详情/total 使用同一授权集合。

#### Scenario: 逐组字段不泄露

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::逐组字段不泄露
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::逐组字段不泄露的HTTP状态与键裁剪
- Assertion scope: 仅联系方式与会员权益 bool 时，联系人/电话与当前会员名称/权益/更新时间可见；地址、备注、`membershipContracts`、合同/日期/资格字段的键不存在或值为空；total 不泄露无权组。
- Coverage note: 需新增 `membershipBenefits` 多会员条目断言，并删除 `membershipContracts` 断言。

#### Scenario: 撤销后分页与详情一致

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::撤销后分页与详情一致
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::撤销后分页与详情一致的HTTP状态与键裁剪
- Assertion scope: 撤销后列表/total 排除该客户，单项读取拒绝；旧缓存/迟到响应不恢复授权。
