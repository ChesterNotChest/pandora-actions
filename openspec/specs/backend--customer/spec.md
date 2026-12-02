# backend--customer Specification

## Purpose

定义客户基础资料及企业或普通类型，以创始人全量维护和其他人员显式自身关联浏览提供一致的客户范围；所有受限字段由服务端在返回前裁剪，不借用组织树或任务审核资格扩大授权。

## Requirements

### Requirement: 客户基础字段与类型

客户 SHALL 保存 id、name、customer_type、contact_name、contact_phone、address、notes、created_at、updated_at。类型 SHALL 为 ENTERPRISE 或 ORDINARY；客户表不得重复保存会员 id。名称 trim 后必填且最多 128 码点；联系人 64、电话 32、地址 512、备注 2000，均按 Unicode 码点校验。可选文本空白清除，更新缺省保持；非法类型、超限或未知写字段 MUST 整单拒绝。时间为 UTC 毫秒。

#### Scenario: 客户类型往返
- **WHEN** 创始人创建企业和普通客户后读取
- **THEN** 类型、名称和合法可选字段准确返回；不出现客户表会员 id 或资格缓存

#### Scenario: 字段边界与整单拒绝
- **WHEN** 名称输入 128 和 129 码点，或类型为空和非法枚举，并同时修改电话
- **THEN** 128 合法值接受；非法输入返回 VALIDATION_FAILED 并定位字段，其它字段不写入

### Requirement: 客户范围与字段裁剪

客户查看/编辑 SHALL 使用 cust 矩阵。创始人 view/edit=mng，其余在职人员 view=slf、edit=stp。slf 仅依据本人有效 customer_user，不沿 hier 扩展。id、name、customerType 为基本可见字段；其余按五项 bool 投影。列表、搜索、详情和 total SHALL 使用同一授权集合；不返回隐藏字段、隐藏关联计数或无权客户摘要。

#### Scenario: 创始人全量且普通关联只读
- **WHEN** 创始人无关联而管理员仅关联一个客户，二者列举并尝试修改
- **THEN** 创始人全量读写；管理员仅看本人关联客户，所有客户写请求为 FORBIDDEN

#### Scenario: 逐组字段不泄露
- **WHEN** 普通人员只有联系方式和合同信息为 true
- **THEN** 仅联系人/联系电话及客户会员合同编号/签订日期可见；地址、备注、会员名称/权益/资格日期及其隐藏数据均不序列化

#### Scenario: 撤销后分页与详情一致
- **WHEN** 创始人撤销关联后原用户搜索、翻页及使用旧详情地址
- **THEN** 列表和 total 排除该客户，单项读取拒绝；原缓存响应不能恢复授权
