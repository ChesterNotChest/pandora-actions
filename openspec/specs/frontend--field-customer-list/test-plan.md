# frontend--field-customer-list Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户列表与创始人动作

#### Scenario: 创始人与管理员看到不同集合

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_list_page_test.dart::创始人新建与管理员只读`
- Assertion scope: 创始人列全量、有新建，点击客户行进入详情可原位维护，无会员目录、无导入；管理员仅关联客户、无写入口；total 服务端。
- Coverage note: A 不创建导入入口，B 再在同一测试上增加导入断言。

#### Scenario: 列表失败分页与搜索

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_list_page_test.dart::列表失败分页与搜索`
- Assertion scope: 搜索翻页失败保留已加载内容和条件，显示重试，数量以服务端为准。
- Coverage note: 计划测试沿用现有行为。

### Requirement: 客户资料手工维护

#### Scenario: 边界输入与草稿保留

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_forms_test.dart::客户资料含会员日期返利统计边界`
- Assertion scope: 各字段合法/上限/超限、电话非法、负金额/超 2 位小数、16位整数合法/17位拒绝、负次数、非法日期即时提示且不发请求；失败/失权保留草稿。
- Coverage note: 客户资料字段替代会员目录字段。
