# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: 客户与会员权限矩阵增量`
- TO: `### Requirement: 客户权限矩阵增量`

## MODIFIED Requirements

### Requirement: 客户权限矩阵增量

本客户权限矩阵增量 SHALL 只登记 cust（客户）。创始人 cust view/edit=mng；管理员、部门老总、团队长、员工 cust view=slf、edit=stp。`memb` 资源及对应权限行 SHALL 随会员目录退役，不新增会员资源。客户授权维护沿用创始人 cust edit；slf 只认有效 customer_user。既有其它矩阵格保持。

#### Scenario: 五职位矩阵与组织层级隔离

- **WHEN** 逐职位核验客户 view/edit，并给客户关联人的上级访问同一客户
- **THEN** 结果严格符合 cust 矩阵；上级、管理员和审核身份不继承客户关联，未认证仍拒绝；`memb` 不再被解析或授权

### Requirement: 劳动合同权限矩阵增量

本规格 SHALL 登记 ectr（劳动合同）。仅管理员 view/edit=mng，创始人、部门老总、团队长、员工 view/edit=stp；本人关联或人员查看权限不扩大。edit 仅允许新增和不可逆停用，不授予已提交合同事实修改/删除。客户及其它既有矩阵保持，会员定义 memb 随目录退役；登录 Web 本身不授予合同权限。

#### Scenario: 劳动合同五职位矩阵

- **WHEN** 逐职位请求合同读取、上传、新增、下载、停用及提醒
- **THEN** 仅管理员允许；创始人不因客户管理能力取得劳动合同权，其它职位本人合同也拒绝
