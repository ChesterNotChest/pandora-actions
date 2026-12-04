# frontend--field-customer-list Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户列表与创始人动作

#### Scenario: 创始人与管理员看到不同集合

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_list_page_test.dart::创始人与管理员看到不同集合
- Assertion scope: 创始人看到全量客户及新建、会员动作；仅关联两名客户的管理员只看到这两名客户、类型可见且无写入口。

#### Scenario: 列表失败分页与搜索

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_list_page_test.dart::列表失败分页与搜索
- Assertion scope: 搜索并翻页后请求失败时保留已加载内容与搜索条件，显示重试；数量以服务端响应为准。

### Requirement: 会员目录子流程静态校验

#### Scenario: 边界输入不请求

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_forms_test.dart::新建客户手机号11位合法、111与12位不请求
  - [x] pandora_actions/test/field/customers/customer_forms_test.dart::会员目录输入边界、保存失败与失权
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::编辑客户电话空串提交清空且缺省保持原值
- Assertion scope: 合法 11 位手机号可提交；`111`、12 位、超限名称/联系人/地址/备注即时提示且不调用写接口；编辑时空白电话发送清空（null），未触碰电话时 PATCH 缺省保持原值；会员名称/权益 64/4000 边界保持。

#### Scenario: 草稿与权限变化

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_forms_test.dart::新建客户输入越界不请求，合法请求失败保留草稿
  - [x] pandora_actions/test/field/customers/customer_list_page_test.dart::创始人与管理员看到不同集合
- Assertion scope: 请求失败保留草稿；失权后不再发送写请求；管理员/员工无创建入口；列表 total 以服务端为准。
