# Spec Delta

## ADDED Requirements

### Requirement: 客户会员日期、权益返利与统计字段

客户 SHALL 新增可空 `membershipExpiresOn`（DATE 日历日）、可空 `benefitsReturnedAmount`（最多 16 位整数和 2 位小数）、非负 `activityParticipationCount` 与 `noWinCount`（默认 0）、只读 `sourceOrderAt`（UTC 毫秒）。前四项 SHALL 通过现有 `cust` 权限正常维护，不得增加“仅导入可写”限制；`sourceOrderAt` 只能由客户导入按订单时间推导，普通客户新建/编辑 DTO MUST NOT 接受该字段。金额不使用浮点，到期日不转成时刻；到期日过期只记录，不自动失效、删除、屏蔽或通知。

#### Scenario: 正常维护会员日期、返利与统计

- **WHEN** 创始人通过客户新建/编辑写入到期日、权益已返金额和两个统计值，再读取
- **THEN** 值按 DATE、精确十进制和整数返回；空到期日为 null，不表示永久会员；过期日期仍可读且无自动副作用

#### Scenario: sourceOrderAt 只读

- **WHEN** 普通客户新建/编辑尝试提交 sourceOrderAt，或导入后读取该字段
- **THEN** 普通写请求返回 VALIDATION_FAILED 并定位该字段，整单不写入；只有导入可写入该元数据，读回为 UTC 毫秒且不能反向改写

## MODIFIED Requirements

### Requirement: 客户范围与字段裁剪

客户查看/编辑 SHALL 使用 cust 矩阵。创始人 view/edit=mng，其余在职人员 view=slf、edit=stp。slf 仅依据本人有效 customer_user，不沿 hier 扩展。id、name、customerType、activityParticipationCount、noWinCount 为基本可见字段；contact/address/notes 仍按原三项 bool 投影；`membershipExpiresOn` 与 `benefitsReturnedAmount` 仅当 can_view_membership=true 时出现，无该 bool 时两个键均不存在。客户不再有 `membershipBenefits` 关系列表。列表、搜索、详情和 total SHALL 使用同一授权集合；不返回隐藏字段、隐藏关联计数或无权客户摘要。

#### Scenario: 创始人全量且普通关联只读

- **WHEN** 创始人无关联而管理员仅关联一个客户，二者列举并尝试修改
- **THEN** 创始人全量读写；管理员仅看本人关联客户，所有客户写请求为 FORBIDDEN

#### Scenario: 逐组字段不泄露

- **WHEN** 普通人员只有联系方式和会员权益为 true
- **THEN** 仅基础统计、联系人/联系电话、会员到期日和权益已返金额可见；地址、备注及无权组不序列化；不出现 membershipBenefits 键

#### Scenario: 撤销后分页与详情一致

- **WHEN** 创始人撤销关联后原用户搜索、翻页及使用旧详情地址
- **THEN** 列表和 total 排除该客户，单项读取拒绝；原缓存响应不能恢复授权
