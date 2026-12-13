# backend--customer Specification

## Purpose

定义客户基础资料及企业或普通类型，普通客户接口由创始人全量维护，其他人员按显式关联浏览。管理员仅在客户导入预览和提交时获得专用准入；所有受限字段由服务端在返回前裁剪，不借用组织树或任务审核资格扩大授权。

## Requirements

### Requirement: 客户基础字段与类型

客户 SHALL 保存 id、name、customer_type、contact_name、contact_phone、address、notes、created_at、updated_at。类型 SHALL 为 ENTERPRISE 或 ORDINARY；客户表不得重复保存会员 id。名称 trim 后必填且最多 128 码点；联系人 64、电话 11、地址 512、备注 2000，均按 Unicode 码点校验。电话可空；非空时 trim 后 MUST 匹配 `^1[3-9][0-9]{9}$`；空串/纯空白清除，更新缺省保持。非法类型、超限、非法电话或未知写字段 MUST 整单拒绝。时间为 UTC 毫秒。

#### Scenario: 客户类型往返
- **WHEN** 创始人创建企业和普通客户后读取
- **THEN** 类型、名称和合法可选字段准确返回；合法手机号以 trim 后值返回；不出现客户表会员 id 或资格缓存

#### Scenario: 字段边界与整单拒绝
- **WHEN** 名称输入 128 和 129 码点，或类型为空和非法枚举，或电话分别提交 11 位合法号码、`111`、12 位数字，并同时修改其它字段
- **THEN** 128 码点名称和 11 位合法手机号接受；非法输入返回 VALIDATION_FAILED 并定位字段，整单其它字段不写入

### Requirement: 客户范围与字段裁剪

客户查看/编辑 SHALL 使用 cust 矩阵。创始人 view/edit=mng，其余在职人员 view=slf、edit=stp。slf 仅依据本人有效 customer_user，不沿 hier 扩展。id、name、customerType 为基本可见字段；`activityParticipationCount`、`noWinCount` 分别仅在 `can_view_activity_participation_count=true`、`can_view_no_win_count=true` 时出现，无对应授权时键不存在；创始人全量可见；contact/address/notes 仍按原三项 bool 投影；`membershipExpiresOn` 与 `benefitsReturnedAmount` 仅当 can_view_membership=true 时出现，无该 bool 时两个键均不存在。客户不再有 `membershipBenefits` 关系列表。

#### Scenario: 创始人全量且普通关联只读

- **WHEN** 创始人无关联而管理员仅关联一个客户，二者列举并尝试修改
- **THEN** 创始人全量读写；管理员仅看本人关联客户，所有客户写请求为 FORBIDDEN。任务内客户投影 SHALL 复用相同字段组与六项授权裁剪，保留既有任务查看及本人有效客户关系的双重前提，不扩大创始人或审核人的任务内客户范围。列表、搜索、详情和 total SHALL 使用同一授权集合；不返回隐藏字段、隐藏关联计数或无权客户摘要。

#### Scenario: 逐组字段不泄露

- **WHEN** 普通人员只有联系方式和会员权益为 true
- **THEN** 仅客户标识/名称/类型、联系人/联系电话、会员到期日和权益已返金额可见；地址、备注及未授权的两个统计键不序列化；不出现 membershipBenefits 键

#### Scenario: 撤销后分页与详情一致

- **WHEN** 创始人撤销关联后原用户搜索、翻页及使用旧详情地址
- **THEN** 列表和 total 排除该客户，单项读取拒绝；原缓存响应不能恢复授权

#### Scenario: 两个统计分别按授权裁剪

- **WHEN** 普通关联用户的两个统计开关分别为全关、仅活动参与次数开、仅未中奖次数开、全开
- **THEN** 列表、搜索、详情及任务内客户集合各只返回对应已授权的统计键，未授权键不存在；不以 0 冒充隐藏值，total 与客户关联范围不因统计开关改变，创始人仍读取全部统计

### Requirement: 客户会员日期、权益返利与统计字段

客户 SHALL 新增可空 `membershipExpiresOn`（DATE 日历日）、可空 `benefitsReturnedAmount`（非负 JSON 十进制字符串，最多 16 位整数和 2 位小数）、非负 `activityParticipationCount` 与 `noWinCount`（默认 0）。普通客户新建、读取和编辑 SHALL 沿用现有 `cust` 权限，四项字段维护不得增加额外写入门槛。唯一例外是仅管理员可访问的客户导入 preview 和 commit。预览仅返回 `backend--customer-import` 规定的最小投影，MUST NOT 授予管理员一般客户列表、详情或搜索权限。金额不使用浮点，到期日不转成时刻。会员身份 SHALL 仅由到期日派生：空日期或早于当前业务日期为非会员，当天及之后为会员；SHALL NOT 新增独立的会员身份数据库字段、接口字段或编辑开关。会员到期 SHALL NOT 改变六项授权 bool，亦不触发客户或授权失效、删除、屏蔽或通知。

#### Scenario: 正常维护会员日期、返利与统计

- **WHEN** 创始人通过客户新建/编辑写入到期日、权益已返金额和两个统计值，再读取
- **THEN** 值按 DATE、精确十进制和整数返回；空到期日为 null，不表示永久会员；空日期、昨日为非会员，今日、明日为会员；负金额、17 位整数或超过 2 位小数的金额返回字段错误且不写入；过期日期仍可读，六项授权 bool 不变，不新增独立会员身份字段

### Requirement: 客户源订单时间只读元数据

客户 SHALL 新增只读 `sourceOrderAt`（UTC 毫秒），仅由管理员的客户 Excel 导入提交按订单时间推导写入；普通客户新建/编辑 DTO MUST NOT 接受该字段，普通写请求 MUST 返回 VALIDATION_FAILED 并定位该字段且整单不写入。读回为 UTC 毫秒，不能被普通编辑反向改写。该字段是导入判新元数据，不改变既有会员到期日、权益返利和两个统计的维护权限。

#### Scenario: sourceOrderAt 只读

- **WHEN** 普通客户新建/编辑尝试提交 sourceOrderAt，或导入后读取该字段
- **THEN** 普通写请求返回 VALIDATION_FAILED 并定位该字段，整单不写入；只有导入可写入该元数据，读回为 UTC 毫秒且不能反向改写
