# frontend--field-customer-detail Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户详情原位编辑且非创始人只读

#### Scenario: 原位编辑和只读身份

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_detail_page_test.dart::founder edits in place and cancelling restores read mode
  - [X] pandora_actions/test/field/customers/customer_detail_page_test.dart::read-only view renders only the published contract projection
- Assertion scope: 创始人可在原位置进入资料编辑并取消还原读态；非创始人只看到服务端已发布字段，不出现资料编辑、未授权地址、权益或维护动作。

#### Scenario: 失权和切换不串数据

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_detail_page_test.dart::失权和切换不串数据：迟到的详情响应无法覆盖新目标
  - [X] pandora_actions/test/field/customers/customer_detail_page_test.dart::失权后清空资料和编辑草稿
- Assertion scope: 切换客户后先到的旧详情不能覆盖新目标；失去客户操作资格时清空资料、编辑草稿和可管理状态。

### Requirement: 会员合同与五项授权由创始人维护

#### Scenario: 两类会员可见性分开

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_detail_page_test.dart::三种授权投影
- Assertion scope: 分别以仅权益、仅合同、两者皆无的数据渲染详情；仅显示对应投影，不由另一分区补出隐藏信息。
- Coverage note: 当前由同一投影测试与只读第 21 条测试共同覆盖两类会员的独立可见性；未发现单独命名的“两类会员可见性”测试。

#### Scenario: 授权录入边界

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::新增授权默认关闭五项，单独授权合同并可撤销
  - [X] pandora_actions/test/field/customers/customer_membership_test.dart::会员合同使用目录选项并校验合同编号和日期区间
- Assertion scope: 新增工作人员授权默认五项关闭；合同编号、目录选项及资格日期按上限和先后关系在提交前校验，非法输入不请求，原资料和授权保持。
- Coverage note: 页面测试使用仓储替身；真实生成客户端及后端联调见任务 5.1。

### Requirement: 普通人员可见会员投影不被管理入口隐藏

#### Scenario: 三种授权投影

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_detail_page_test.dart::三种授权投影
- Assertion scope: 仅权益、仅合同、两者皆无三种普通用户看到各自只读组；无维护动作，两者皆无时不构建两组及隐藏数量提示。

#### Scenario: 管理与只读历史加载第二页

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_membership_test.dart::管理合同加载第二页并保留首批记录
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::人员授权加载第二页并保留首批记录
  - [X] pandora_actions/test/field/customers/customer_detail_page_test.dart::只读会员权益和合同各自加载第 21 条
  - [X] pandora_actions/test/field/customers/customer_list_page_test.dart::会员目录第二页及total
  - [X] pandora_actions/test/field/customers/customer_detail_page_test.dart::切换客户后旧第二页不会追加
- Assertion scope: 管理合同、人员授权、只读权益/合同及会员目录均可加载第 21 条并保留正确 total 与顺序；切换客户后旧第二页不写入新客户。
- Coverage note: 列表测试覆盖会员目录第二页与 total；详情测试覆盖客户会员、客户授权、两种只读投影的第二页及切目标迟到响应。
