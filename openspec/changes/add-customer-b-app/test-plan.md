# Test Plan

本计划为实施待办；每个定位为拟新增或扩展的具体测试，未执行前不勾选。Assertion scope 列明输入与可观察结果；实施时逐个核对真实测试正文后才能确认映射。

## frontend--field-customer-detail

### Requirement: 客户详情原位编辑且非创始人只读

#### Scenario: 原位编辑和只读身份
- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_detail_page_test.dart::原位编辑和只读身份
- Assertion scope: 输入：创始人点击资料编辑，再以员工或管理员打开同一客户。断言：创始人在原位置编辑类型和资料；其他人无编辑和隐藏字段占位。

#### Scenario: 失权和切换不串数据
- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_detail_page_test.dart::失权和切换不串数据
- Assertion scope: 输入：客户加载中切换客户或授权被撤销。断言：迟到响应不覆盖新目标；失权关闭可操作内容，返回来源保持筛选和位置。

### Requirement: 会员合同与五项授权由创始人维护

#### Scenario: 两类会员可见性分开
- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_detail_page_test.dart::两类会员可见性分开
- Assertion scope: 输入：创始人为员工仅打开权益或仅打开合同 bool 后该员工读取。断言：两种投影准确分开，前端不从另一分区补出隐藏信息。

#### Scenario: 授权录入边界
- Test/check:
  - [x] pandora_actions/test/field/customers/customer_user_access_test.dart::新增授权默认关闭五项，单独授权合同并可撤销
  - [x] pandora_actions/test/field/customers/customer_membership_test.dart::会员合同使用目录选项并校验合同编号和日期区间
- Assertion scope: 输入：新增工作人员或提交超限合同编号、反向资格日期。断言：新增默认五项关闭；非法输入在字段旁提示且不请求，原资料和授权保持。
- Coverage note: 已通过 Flutter 页面与仓储替身验证。真实生成客户端及后端联调见任务 5.1。

### Requirement: 普通人员可见会员投影不被管理入口隐藏

#### Scenario: 三种授权投影
- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_detail_page_test.dart::三种授权投影
- Assertion scope: 输入：分别以仅权益、仅合同、两者皆无的普通用户打开客户详情。断言：前两者只出现各自只读组，无添加修改授权动作；第三者无两组及隐藏数量提示。

#### Scenario: 管理与只读历史加载第二页
- Test/check:
  - [x] pandora_actions/test/field/customers/customer_membership_test.dart::管理合同加载第二页并保留首批记录
  - [x] pandora_actions/test/field/customers/customer_user_access_test.dart::人员授权加载第二页并保留首批记录
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::只读会员权益和合同各自加载第 21 条
  - [ ] pandora_actions/test/field/customers/customer_list_page_test.dart::会员目录第二页及total
- Assertion scope: 输入：会员目录、客户会员、客户授权及可见投影各有21条以上记录。断言：对应页面可加载第二页，保留正确total和稳定顺序；切客户后旧第二页不写入新客户。
- Coverage note: 列表测试负责会员目录第二页与total；详情测试负责客户会员、客户授权和两种可见投影的第二页、顺序及切目标迟到响应。

## frontend--field-customer-list

### Requirement: 客户列表与创始人动作

#### Scenario: 创始人与管理员看到不同集合
- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_list_page_test.dart::创始人与管理员看到不同集合
- Assertion scope: 输入：切换创始人和仅关联两名客户的管理员。断言：前者列全量且有新建会员动作；后者仅两名客户、类型可见且无写入口。

#### Scenario: 列表失败分页与搜索
- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_list_page_test.dart::列表失败分页与搜索
- Assertion scope: 输入：搜索名称并翻页，随后请求失败。断言：保留已加载内容和搜索条件，显示重试；数量以服务端响应为准。

### Requirement: 会员目录子流程静态校验

#### Scenario: 边界输入不请求
- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_forms_test.dart::边界输入不请求
- Assertion scope: 输入：在会员与新客户输入各上限及上限加一码点内容。断言：合法内容可提交；超限字段即时提示，点击提交不调用写接口。

#### Scenario: 草稿与权限变化
- Test/check:
  - [x] pandora_actions/test/field/customers/customer_forms_test.dart::会员目录输入边界、保存失败与失权
  - [x] pandora_actions/test/field/customers/customer_forms_test.dart::新建客户输入越界不请求，合法请求失败保留草稿
- Assertion scope: 输入：填写后请求失败或当前用户已失去创始人资格。断言：失败保留草稿供纠正；失权不继续发送写请求或缓存成功。

## frontend--field-navigation

### Requirement: 客户路由保留来源上下文

#### Scenario: 任务来源返回原位
- Test/check:
  - [x] pandora_actions/test/field/customers/customer_navigation_test.dart::customer detail returns to the same directory search or task
- Assertion scope: 输入：在任务详情进入客户并返回，或无来源深链被拒。断言：正常返回同一任务原位置；无权深链安全收束，不能转成全量客户列表资格。

## frontend--field-profile

### Requirement: 我的页提供客户列表入口

#### Scenario: 客户入口与五栏保持
- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_navigation_test.dart::客户入口与五栏保持
- Assertion scope: 输入：任一已登录在职用户从我的点击客户。断言：进入同一客户列表路由，服务端决定可见集合；原五栏顺序和状态保留。

## frontend--field-task-detail

### Requirement: 客户区查看与关系维护独立于审核

#### Scenario: 紧凑入口与立即生效
- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_customer_section_test.dart::紧凑入口与立即生效
- Assertion scope: 输入：负责人选择本人已关联客户后绑定或解绑。断言：客户区更新，不更改任务审核状态或轮次；操作中防重，失败保留详情。

#### Scenario: 审核与客户资格分开
- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_customer_section_test.dart::审核与客户资格分开
  - [x] pandora_actions/test/field/task_detail/task_customer_section_test.dart::任务详情客户与审核入口 pendingReview/strictSuperior
  - [x] pandora_actions/test/field/task_detail/task_customer_section_test.dart::任务详情客户与审核入口 toBeClosed/strictSuperior
  - [x] pandora_actions/test/field/task_detail/task_customer_section_test.dart::任务详情客户与审核入口 closed/responsible
  - [x] pandora_actions/test/field/task_detail/task_customer_section_test.dart::任务编辑失权后收起已打开的客户候选
- Assertion scope: 输入：审核人可审核任务但无客户关联，或负责人客户授权被撤销。断言：前者客户区不泄露信息且任务审核可用；后者不允许用旧候选绑定解绑并刷新范围。

#### Scenario: 候选分页和失败保留
- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_customer_section_test.dart::候选分页和失败保留
- Assertion scope: 授权候选超过20条；加载第二页失败后保留原集合、搜索和total，重试成功可追加下一页；改搜索回首批，迟到旧页不混入新结果。

### Requirement: 候选搜索静态校验

#### Scenario: 候选搜索上限
- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_customer_section_test.dart::候选搜索上限
- Assertion scope: 输入：输入128与129码点候选搜索词并提交。断言：128提交trim后的原词，129不调用候选API，保留输入和已选客户。
