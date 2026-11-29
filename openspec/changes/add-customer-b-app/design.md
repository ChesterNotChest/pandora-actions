# Design

## Context

沿用现有 Flutter 五栏壳、PaperButton/主题和应用层 repository 端口。客户能力尚无页面；任务详情已有独立异步区与写后刷新。后端表及接口唯一依据为 A 的 design.md，不把未合入契约假装成可用接口。

实施分支 `feat/customer-app`，后端 A 负责服务端和生成客户端；B 可并行构建测试替身与页面，合入 A 后补真实适配和联调。已确认的视觉草案在兄弟 change `redesign-admin-personnel-workspace/preview.html`，只作布局参考，不带入其中的硬编码样例数据。

## Goals / Non-Goals

**Goals:** 我的→列表→详情可达，创始人维护与其他人只读，任务独立客户区，逐字段静态校验和异步失权收束。

**Non-Goals:** 新底部栏目、Web 客户管理、劳动合同、额外客户推送、修改任务审核流程。

## Decisions

### D1. 文件及路由落点

```text
pandora_actions/lib/field/
  pages/field_customer_list_page.dart
  pages/field_customer_detail_page.dart
  features/customer/{customer_models,customer_repository,
                     customer_list_controller,customer_detail_controller}.dart
  features/customer/api/customer_api_repository.dart
  features/customer/widgets/{customer_form_fields,customer_membership_section,
                            customer_user_access_section}.dart
```

只按可复用职责拆这三个 widgets，不按每字段/每 bool 新建文件。列表、详情各一页面 SPEC；会员定义是列表内子流程、客户合同和授权是详情分区，不造新的页面 SPEC。现有 `field_routes.dart` 增加 customers/customerDetail 常量，`field_page_router.dart` 和 APP 实际路由装配登记根 Navigator 覆盖层；`field_profile_page.dart`/profile_section 增加客户入口，不改 FieldShell.branchOrder。任务客户显示复用同一个 CustomerApiRepository，不在 task adapter 猜端点。

### D2. 端口与查询模型

CustomerRepository 提供 listCustomers、loadCustomer、createCustomer、updateCustomer、listMemberships/saveMembership、listCustomerMemberships/saveCustomerMembership、listCustomerUsers/setCustomerUser/removeCustomerUser、listTaskCandidates、listTaskCustomers、bindTaskCustomer/unbindTaskCustomer。所有列表端口均显式接page/size并返回items/page/size/total，默认20、上限100；会员定义、客户会员management、客户授权以及普通只读benefits/contracts分别有独立分页状态和加载更多，查询/目标/会话变化失效旧请求，不能只取第一批。方法参数和字段取 A 的契约；写入 shape 不包含只读资格字段。适配器只调用 A 的生成客户端。

CustomerView 以可空“分组”区分无权与有权空值：无权分组不存在于解析后的模型；不通过空字符串“无权限”占位补字段。id/name/customerType 始终可显示；不把 membershipContracts 与 membershipBenefits 合成一个必填模型。bool 只有创始人的授权编辑模型携带，普通查看模型不自算权限。

### D3. 页面组成与权限

- 我的增加一行“客户”，不在首页预取所有客户。列表顶为返回、标题，创始人右上有会员和紧凑加号；其他身份不构建这些写控件。
- 客户列表显示名称、企业/普通；联系方式与会员摘要仅从实际投影取。搜索最多128码点，提交后查询指纹变化，回到第一批；分页沿现有组件，失败保留已有行和条件。
- 详情顶部“资料编辑”仅创始人显示；点击后原位置把 name、customerType、联系人/电话/地址/备注切为输入，保存/取消仍顶部。读态不重复铺一份表单。会员合同管理和授权标签只对创始人呈现；普通读态在资料下方按可见projection渲染只读会员权益及只读合同信息两组，没有对应组则完全不构建，不因没有维护标签隐藏已授权资料。
- 会员目录子流程复用 Paper 输入和按钮：name64、benefitsContent4000；客户 name128、contactName64、contactPhone32、address512、notes2000；合同编号64。显示计数，按 Unicode 码点计算，提交前静态校验；名称/编号非空，日期 DATE 使用选择器，反向区间拒绝。非法时定位字段、保留草稿、不发请求；服务端同样校验。
- 详情会员合同按 A 的开始日期倒序呈现每次事实，添加/修改均选择真实会员；不假定只有一个“当前会员”。授权列表每人一组五个开关，新授权默认关闭，保存仅创始人可发起。

### D4. 任务客户区

修改 `task_detail_body.dart` 的只读内容布局，在负责人区域后增加独立“关联客户”区；读数据由任务详情 controller 的专用区域状态管理，不并入 TaskEditRequest。只有当前 task edit 资格显示紧凑关联动作和每个可见关系的解绑动作；已完成、待验收不可编辑或归档没有写入口。

打开候选时调用 GET task-candidates，传 taskId；搜索trim且最多128码点，输入框静态校验超限时不请求。选中后 PUT 对应客户任务关系，单次处理中禁重复；成功刷新任务客户区，不调用任务 edit/resubmit/review。解绑同样 DELETE 专用关系；失败不清空任务正文/评论。候选翻页与搜索按权限后 total；只显示服务端给出的本人关联客户。创始人客户端也不把普通客户目录替代 task-candidates。

点击客户进入 `/customers/:id`，记录原任务和滚动来源。返回只刷新受影响客户区并恢复位置；原任务审核资格不依赖该区成功加载。没有可见客户时不显示隐藏客户总数、名称或“有客户但你无权”的占位。

### D5. 异步状态与验证落点

每个 controller 持请求代数及查询/目标/会话指纹，切客户、切会话、离页后丢弃迟到响应；写失败保留草稿，FORBIDDEN 清掉该目标可操作内容并引导返回。不得自动换客户端或补造关系。

`test/field/customers/customer_list_page_test.dart`、`customer_detail_page_test.dart`、`customer_forms_test.dart` 分别覆盖角色、组投影、静态校验/日期/状态。`test/field/task_detail/task_customer_section_test.dart` 验证任务审核独立、只读状态与绑定失败。`test/api_field/customer_api_repository_test.dart` 验证 A 生成客户端参数、未知响应和失败；`test/field/customers/customer_navigation_test.dart` 覆盖来源返回与深链。每项最终用真实 A 契约联调，不以生产假 repository 代替。

## Risks / Trade-offs

- 会员定义、会员合同、授权是同一客户功能的局部分区，不能把普通可见客户当作进入这些管理分区的资格。
- 前端校验只改善反馈，bool 和资格仍必须由后端投影；测试使用无权键缺失而非全对象本地遮盖。
