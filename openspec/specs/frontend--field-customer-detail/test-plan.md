# frontend--field-customer-detail Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户详情原位编辑且非创始人只读

#### Scenario: 原位编辑和只读身份

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::founder edits in place and cancelling restores read mode
- Assertion scope: 创始人在原位置编辑类型/资料；员工/管理员无编辑入口和隐藏字段占位；取消还原读态。

#### Scenario: 失权和切换不串数据

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::失权后清空资料和编辑草稿
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::失权和切换不串数据：迟到的详情响应无法覆盖新目标
- Assertion scope: 失权关闭可操作内容；迟到响应不覆盖新客户；返回来源保持筛选/位置。

### Requirement: 当前会员关系与四项授权由创始人维护

#### Scenario: 多会员新增与移除

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_membership_test.dart::当前会员多选、移除与重新添加
- Assertion scope: 同一客户可同时显示甲/乙；从目录新增不产生重复；移除后列表与总数更新；重新加入形成新关系；界面没有合同编号、日期或资格输入。

#### Scenario: 四项授权与姓名

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_user_access_test.dart::新增授权默认四项关闭，单独授权会员权益并可撤销
  - [x] pandora_actions/test/field/customers/customer_user_access_test.dart::名单显示真实姓名与未知人员
- Assertion scope: 新增默认四项 false；开关只有联系方式/地址/备注/会员权益；名单显示真实 name；停用用户不丢姓名；缺失显示“未知人员”而非“员工{id}”；无合同开关。

### Requirement: 普通人员可见当前会员关系不被管理入口隐藏

#### Scenario: 仅会员 bool 与无 bool

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::三种授权投影中的仅会员/无会员两态
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::卡通客户权益正文像素不被卡片前景覆盖
- Assertion scope: can_view_membership=true 只出现当前会员只读列表，浅深色的权益正文实际绘制可见；无 bool 时不构建权益组或“暂无记录”占位；无合同组、维护动作或隐藏数量。

#### Scenario: 第二页与切客户不串数据

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::切换客户后旧第二页不会追加
  - [x] pandora_actions/test/field/customers/customer_membership_test.dart::只读当前会员加载第21条
- Assertion scope: 第二页按服务端顺序追加且 total 正确；切客户后旧第二页不写入新客户；无会员 bool 不发列表请求。
