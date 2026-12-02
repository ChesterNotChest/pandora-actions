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
  - [X] pandora_actions/test/field/customers/customer_forms_test.dart::会员目录输入边界、保存失败与失权
  - [X] pandora_actions/test/field/customers/customer_forms_test.dart::新建客户输入越界不请求，合法请求失败保留草稿
- Assertion scope: 会员名称/权益及新客户各限长字段按上限码点校验；合法内容可提交，超限即时提示且提交不调用写接口。

#### Scenario: 草稿与权限变化

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_forms_test.dart::会员目录输入边界、保存失败与失权
  - [X] pandora_actions/test/field/customers/customer_forms_test.dart::新建客户输入越界不请求，合法请求失败保留草稿
- Assertion scope: 保存失败保留草稿供纠正；失去创始人资格后不继续发送写请求或缓存成功。
