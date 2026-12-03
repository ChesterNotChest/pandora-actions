# Spec Delta

## MODIFIED Requirements

### Requirement: 客户与会员权限矩阵增量

本规格 SHALL 登记 cust（客户）与 memb（会员定义）。创始人 cust view/edit 与 memb view/edit 均为 mng；管理员、部门老总、团队长、员工 cust view=slf、edit=stp，memb view/edit=stp。客户当前会员关系与授权维护沿用创始人 cust edit。slf 只认有效 customer_user；当前会员关系投影不是会员定义目录授权。既有矩阵格保持。

#### Scenario: 五职位矩阵与组织层级隔离
- **WHEN** 逐职位核验客户及会员四种操作，并给关联人的上级访问同一客户
- **THEN** 结果严格符合新增矩阵；上级、管理员和审核身份不继承客户关联，未认证仍拒绝
