# backend--customer Specification

## Purpose

定义客户基础资料及企业或普通类型，以创始人全量维护和其他人员显式自身关联浏览提供一致的客户范围；所有受限字段由服务端在返回前裁剪，不借用组织树或任务审核资格扩大授权。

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

客户查看/编辑 SHALL 使用 cust 矩阵。创始人 view/edit=mng，其余在职人员 view=slf、edit=stp。slf 仅依据本人有效 customer_user，不沿 hier 扩展。id、name、customerType 为基本可见字段；其余按四项 bool（联系方式、地址、备注、会员权益）投影。`can_view_membership=true` 时客户详情的 `membershipBenefits` 返回当前会员关系列表，不返回合同、日期或资格组；无权组不出现键。列表、搜索、详情和 total SHALL 使用同一授权集合；不返回隐藏字段、隐藏关联计数或无权客户摘要。

#### Scenario: 创始人全量且普通关联只读
- **WHEN** 创始人无关联而管理员仅关联一个客户，二者列举并尝试修改
- **THEN** 创始人全量读写；管理员仅看本人关联客户，所有客户写请求为 FORBIDDEN

#### Scenario: 逐组字段不泄露
- **WHEN** 普通人员只有联系方式和会员权益为 true
- **THEN** 仅联系人/联系电话及当前会员名称/权益可见；地址、备注、合同/日期/资格字段及其隐藏数据均不序列化

#### Scenario: 撤销后分页与详情一致
- **WHEN** 创始人撤销关联后原用户搜索、翻页及使用旧详情地址
- **THEN** 列表和 total 排除该客户，单项读取拒绝；原缓存响应不能恢复授权
