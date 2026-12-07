# Spec Delta

## ADDED Requirements

### Requirement: 客户导入统计字段

客户 SHALL 持久化非负整数 `activityParticipationCount` 与 `noWinCount`，作为客户基础可见字段返回，不另立授权分组。两字段由导入写入，缺省 0；非法值 MUST 拒绝整单。普通客户编辑接口不因本字段扩张写入范围，编辑时保持原值。导入读取不是绕过既有客户范围或 `cust` 字段投影。

#### Scenario: 导入统计值可读且保持

- **WHEN** 创始人导入活动参与次数 12、未中奖次数 3，之后普通有效关联用户读取该客户，再通过既有编辑修改名称
- **THEN** 两个统计值作为基础字段准确返回；普通编辑后仍保持 12 和 3，不因无权或编辑被清零；负数、非整数或越界导入整单失败

## MODIFIED Requirements

### Requirement: 客户范围与字段裁剪

客户查看/编辑 SHALL 使用 cust 矩阵。创始人 view/edit=mng，其余在职人员 view=slf、edit=stp。slf 仅依据本人有效 customer_user，不沿 hier 扩展。id、name、customerType、activityParticipationCount、noWinCount 为基本可见字段；其余按四项 bool（联系方式、地址、备注、会员权益）投影。`can_view_membership=true` 时客户详情的 `membershipBenefits` 返回当前会员关系列表，含名称、到期日和权益已省金额，不返回合同、资格组或权益正文；无权组不出现键。列表、搜索、详情和 total SHALL 使用同一授权集合；不返回隐藏字段、隐藏关联计数或无权客户摘要。

#### Scenario: 创始人全量且普通关联只读

- **WHEN** 创始人无关联而管理员仅关联一个客户，二者列举并尝试修改
- **THEN** 创始人全量读写；管理员仅看本人关联客户，所有客户写请求为 FORBIDDEN

#### Scenario: 逐组字段不泄露

- **WHEN** 普通人员只有联系方式和会员权益为 true
- **THEN** 基础统计字段、联系人/联系电话、当前会员名称/到期日/权益已省金额可见；地址、备注、合同/资格字段及其隐藏数据均不序列化；权益正文不再存在，也不出现其空占位

#### Scenario: 撤销后分页与详情一致

- **WHEN** 创始人撤销关联后原用户搜索、翻页及使用旧详情地址
- **THEN** 列表和 total 排除该客户，单项读取拒绝；原缓存响应不能恢复授权
