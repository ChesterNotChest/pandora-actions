# Test Plan

## frontend--field-customer-detail

### Requirement: 授权维护显示收回时刻并只展示有效关系

#### Scenario: picker 分钟向上取整与立即收回

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::picker 分钟向上取整：恰整分钟取该分钟，带秒/毫秒进到下一分钟
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::picker 分钟下界跨小时与跨日
- Assertion scope: 单人编辑最早分别为10:23、10:24，仅早于下限的时分不可选，合法过去时刻提示立即收回；提交精确值不早于created_at。

#### Scenario: 已有收回时刻完整编辑与取消

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::共用选择器完整初始化日期时分且取消保持原值
- Assertion scope: 单人编辑日历和滚轮初始化为现有值，确认整体写回，取消保持原草稿。

#### Scenario: 清空收回时刻长期有效

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::清空收回时间发送显式 null 且长期有效
- Assertion scope: 单人编辑清空发送显式 revokeAt=null，列表显示长期有效；404 后提示重新添加并刷新。

#### Scenario: 创建、更新与冲突分流

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::六项授权与真实姓名
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::编辑有效行走更新：未动收回时间缺键保持
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::404/409 关闭失效编辑并刷新提示，400 保留草稿
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量提交无关系先创建且409转更新显式覆盖
- Assertion scope: 单人编辑保持更新缺键保持、404/409 提示并关闭、400 显示“收回时间无效”并保留草稿；批量逐人先 POST，409 转 PUT 显式覆盖整组开关与收回时刻（含 null），PUT 404 记失败不自动重建，400 显示“收回时间无效”；批量尚无成功时可改草稿，首次成功时配置固定。
- Coverage note: 既有新增加人测试的弹窗标题与流程断言已随多选弹窗更新并通过；批量 409 映射与部分结果测试在下方场景覆盖。

#### Scenario: 人工与定时收回后名单消失

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::名单只展示有效关系且按钮统一为收回
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::到期后刷新名单即时消失且不阻挡再次授权
- Assertion scope: 收回后行消失、无历史分组或重授；再次添加走新建，到期旧行不阻挡新建。

#### Scenario: 到期刷新与当前用户失权

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::本人失权时沿 handleFailure 清草稿并标记 accessLost
- Assertion scope: 立即按当前有效集合更新；本人失权时清草稿并关闭可操作内容，不保留旧权限。

### Requirement: 六项授权由创始人维护

#### Scenario: 六项授权与姓名

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::六项授权与真实姓名
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::名单显示真实姓名与未知人员
- Assertion scope: 授权弹窗六项开关默认关闭，保留四组与两个统计开关；名单显示真实姓名、停用用户保留姓名、缺失引用显示“未知人员”。
- Coverage note: 既有 `六项授权与真实姓名` 已更新为批量统一配置弹窗及其流程断言，执行通过；姓名显示由已有测试回归。

#### Scenario: 两个统计开关独立且不显示隐藏占位

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::两个统计开关独立且默认关闭
  - [X] pandora_actions/test/field/customers/customer_detail_page_test.dart::两个统计分别按授权显隐
- Assertion scope: 两个统计开关默认关闭且互不影响，员工只看到已授权统计字段，隐藏项无标题/数值/占位。

### Requirement: 移动端多选授权人员与统一配置

#### Scenario: 选择初始为空并支持多选移除

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::多选选择器初始为空显示本次选择且叉除生效
- Assertion scope: 已有授权人员不被预选或标记；选择页顶部初始“已选 0 人”且无标签；跨部门/搜索选择两人后叉除一人，标签与勾选同步只剩一人；取消不改原名单且不开配置弹窗，确认空选择不写库。
- Coverage note: 对应 widget 测试已实施并通过；共享选择器多选/标签由既有 `people_lookup_page_test.dart` 覆盖。

#### Scenario: 选择期间切换客户或账号

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::选择返回校验详情代次并丢弃旧结果
- Assertion scope: 打开选择器前捕获详情 generation；选择期间切换客户、切换账号或其他原因使 generation 变化后，返回丢弃选择、不打开配置弹窗、不刷新新目标；刷新名单前同样校验 generation/customerId/canManage。
- Coverage note: 对应测试已实施并通过；用于覆盖复用现有 `customer.generation` 的返回与刷新校验。

#### Scenario: 统一六项开关与同一收回时刻

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::统一配置多人共用六项开关与同一收回时刻
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::编辑有效行走更新：未动收回时间缺键保持
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::清空收回时间发送显式 null 且长期有效
- Assertion scope: 多人弹窗只有一组六项开关（默认全 false）和一个收回时刻（初始长期有效），时刻下界为当前分钟向上取整且不提供过去立即收回；多人提交相同整组六开关与同一 UTC 时刻，清空显式发送 `revokeAt=null`；弹窗禁止遮罩关闭、完成后可关闭退出。既有单人编辑保持缺键保持与显式清空。
- Coverage note: 多人配置测试已实施并通过；两个既有测试仅回归单人编辑三态。

### Requirement: 批量弹窗内调整授权名单

#### Scenario: 叉除标签不收回旧授权并同步提交名单

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量弹窗叉除标签不收回旧授权且同步提交名单
- Assertion scope: 弹窗叉除已有授权员工标签后人数与标签减少，不调用收回接口且原授权关系保留；保存只提交剩余人员，不提交被叉除人员。

#### Scenario: 继续选人回显本批当前选择并保留配置

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量弹窗继续选人回显当前选择并保留配置
- Assertion scope: 继续选人进入共享树形选择器时顶部已选仅为本批当前人员，不出现历史授权人员标签；增选确认返回后标题人数与标签同步，原开关与收回时刻保留，保存只提交当前名单。

#### Scenario: 继续选人取消无变化

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量弹窗继续选人取消无变化
- Assertion scope: 从弹窗进入选择器增选后取消返回，标题人数、标签名单与已填开关保持进入前状态，保存只提交原名单。

#### Scenario: 移除全部禁用保存且可继续加人

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量弹窗移除全部禁用保存且可继续加人
- Assertion scope: 叉除全部标签后标题为 0 人且保存按钮不可用，继续选人入口仍可用；重新选择确认后保存恢复可用并只提交新名单。

#### Scenario: 零成功可改名单后保存

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量零成功可改名单后保存
- Assertion scope: 零成功失败后叉除一人并继续选人增选另一人，失败结果清除回到可编辑状态，标题人数同步，保存只提交调整后的名单且不提交已移除人员。

### Requirement: 逐人员创建更新与部分结果重试

#### Scenario: 无关系先创建且 409 转更新覆盖原组

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量提交无关系先创建且409转更新显式覆盖
- Assertion scope: 甲无关系只调用一次 POST 成功；乙 POST 返回 409 后调用 PUT，显式提交整组六开关与同一收回时刻（含 `revokeAt=null`），覆盖乙原组、清除原收回时间并保留原创建时刻；全程只调用现有创建/更新接口。
- Coverage note: 对应测试已实施并通过；既有后端创建 409、更新整组覆盖与显式 null 语义由后端现有测试回归，本次不改后端。

#### Scenario: 部分失败明确结果且仅重试剩余

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量部分失败明示成功与失败并仅重试剩余
- Assertion scope: 第一人创建成功、第二人 400、第三人 409 转 PUT 后 404；界面列出成功人员、失败人员及原因（400 为“收回时间无效”）；本批配置固定为首次产生成功时使用的整组开关与收回时刻，开关/时刻不可再改，重试仅对未成功人员提交并沿用该配置，不再提交第一人；重试成功后刷新名单，取消不回滚已成功人员。
- Coverage note: 对应测试已实施并通过；零成功时可改草稿的重试由下方独立场景覆盖。

#### Scenario: 系统返回与关闭结果一致

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::系统返回关闭部分成功结果并刷新授权名单
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::提交中途系统返回不退出且完成后保留结果刷新
- Assertion scope: 部分成功结果态调用系统返回与“关闭”一致，关闭弹窗并刷新已成功人员名单；提交过程中系统返回被阻止，待本轮完成并呈现逐人结果后再次系统返回才关闭刷新，避免中途退出丢失已成功人员的刷新。
- Coverage note: 对应测试已实施并通过；覆盖 PopScope 对系统返回的拦截与结果标记透传。

#### Scenario: 零成功时 400 可改配置后重试

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量零成功400可改配置后重试
- Assertion scope: 所有选中人员均未成功且包含 400 时，弹窗保留可编辑开关与收回时刻；修改配置后重试仅提交未成功人员并使用修改后的配置，成功后刷新名单。
- Coverage note: 对应测试已实施并通过；验证“零成功才可改、首次成功即固定”的边界。

#### Scenario: 失权、切换与迟到结果隔离

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量提交失权中止与切换隔离迟到结果
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量POST收到401立即停止并清理
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量409转PUT收到401立即停止并清理
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量失权提示包含此前失败人员及原因
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::本人失权时沿 handleFailure 清草稿并标记 accessLost
- Assertion scope: 逐人提交第一人成功后第二人返回 403 或 401 时停止后续请求；POST 与 409 转 PUT 两条路径收到 401 都立即中止并沿 `isCustomerAccessDenied` 触发失权清理；调用 handleFailure 卸载授权区前，根 ScaffoldMessenger 显示一次性 SnackBar，列出本次成功、此前失败人员及原因与未提交人员名单且不含旧客户资料，随后关闭可操作内容；切换客户/账号或退出后的迟到结果不改新客户名单、不重开旧配置。
- Coverage note: 对应测试已实施并通过；既有测试只覆盖单人失权清草稿，批量 401/403 中止、此前失败反馈与切换隔离由上述组件测试覆盖。

#### Scenario: 批量提交前或写入间收回时刻过期

- Test/check:
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量提交收回时刻过期时零成功可重选后重试
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量提交中途收回时刻过期停止写入并保留成功结果
  - [X] pandora_actions/test/field/customers/customer_user_access_test.dart::批量提交409转PUT前收回时刻过期停止更新
- Assertion scope: 保存前重新校验已选最早收回分钟是否过期；零成功时停止写入且保持开关/时刻可编辑，重选后重试只提交剩余人员；首人成功后中途过期或 409 转 PUT 前过期都立即停止后续 POST/PUT，提示本批收回时刻已过期、保留已成功与失败逐人结果且已有成功时不再提供重试。
- Coverage note: 对应测试已实施并通过；通过组件可选时钟注入确定性推进时间，覆盖提交开始、POST 后下一人循环与 409 转 PUT 前三个校验点。
