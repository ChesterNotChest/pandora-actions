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
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::创始人全量且普通关联只读的HTTP状态与键裁剪`
- Assertion scope: 创始人全量读写；管理员仅本人有效关联；客户写请求 403；列表与详情同授权集合。
- Coverage note: 覆盖四个客户会员/统计字段可见性。

#### Scenario: 逐组字段不泄露

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::逐组字段含会员日期返利与统计`
- Assertion scope: 联系人/电话、到期日/返利及两个统计分别按对应 bool 可见；地址/备注/无权组不序列化；`membershipBenefits` 永不出现。
- Coverage note: 客户字段裁剪替代旧关系列表断言。

#### Scenario: 撤销后分页与详情一致

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::撤销后分页与详情一致`
- Assertion scope: 撤销后列表、total 排除客户，详情拒绝，旧缓存不恢复授权。
- Coverage note: 计划测试沿用现有行为，仅确认新字段不扩权。

#### Scenario: 两个统计分别按授权裁剪

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::两个统计独立授权的列表搜索详情投影`
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::任务内客户六项权限裁剪`
- Assertion scope: 固定客户关联，覆盖两个统计开关的 false/false、true/false、false/true、true/true；列表、搜索、详情及任务内客户读取仅序列化已授统计键，未授键不存在而非 0，total 保持；创始人始终看到两项。

### Requirement: 客户会员日期、权益返利与统计字段

#### Scenario: 正常维护会员日期、返利与统计

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::客户会员日期返利统计手工往返`
- Assertion scope: 创始人通过正常 create/PATCH 写入日期、金额、次数并读回；空日期为 null，过期日期仍可读，六项授权不因到期改变，无自动删除/通知；金额以字符串精确返回，覆盖非负、16位整数合法、17位整数/负数/超过2位小数拒绝且不写入，不新增独立会员身份字段。
- Coverage note: 会员身份的日期派生边界由本计划 frontend--field-customer-detail 的固定业务日纯派生测试覆盖，后端只存/返回 DATE，不新增身份字段。

### Requirement: 客户源订单时间只读元数据

#### Scenario: sourceOrderAt 只读

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::sourceOrderAt普通写拒绝且导入可读`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
- Assertion scope: 普通 create/PATCH 带 sourceOrderAt 返回 VALIDATION_FAILED 并定位该字段，整单不写入；管理员导入后，由创始人通过普通接口读回 UTC 毫秒，不能被普通编辑改写。
- Coverage note: 已实现；不重复断言 A 的四个客户字段。
