# Spec Delta

## MODIFIED Requirements

### Requirement: 资源后缀覆盖八类资源
权限实体后缀 SHALL 保留既有八类 `user`、`task`、`dept`、`team`、`jrnl`、`airp`、`goal`、`audt`，并允许本规格新增矩阵明确登记的业务后缀；其中 `audt` 为只读操作审计资源，`jrnl` 仍指个人日志。新增后缀 SHALL NOT 改变既有资源后缀的含义或历史配置。

#### Scenario: 后缀取值
- **WHEN** 解析任一权限实体
- **THEN** 其后缀属于既有八类或本规格新增矩阵明确登记的业务资源；`audt` 只用于操作审计查看

#### Scenario: 既有后缀含义不变
- **WHEN** 解析 `hie:edit:task`、`slf:edit:jrnl` 或任一既有权限实体
- **THEN** 仍分别表示任务增改、本人日志增改等原语义，不因新增 `audt` 改变

#### Scenario: 审计后缀可解析
- **WHEN** 解析 `mng:view:audt`
- **THEN** 得到完全放行、查看、操作审计三段语义，并仅用于只读审计读取

## ADDED Requirements

### Requirement: 客户与会员权限矩阵增量

本规格 SHALL 登记 cust（客户）与 memb（会员定义）。创始人 cust view/edit 与 memb view/edit 均为 mng；管理员、部门老总、团队长、员工 cust view=slf、edit=stp，memb view/edit=stp。客户会员记录和授权维护沿用创始人 cust edit。slf 只认有效 customer_user；会员权益的受限客户投影不是会员定义目录授权。既有矩阵格保持。

#### Scenario: 五职位矩阵与组织层级隔离
- **WHEN** 逐职位核验客户及会员四种操作，并给关联人的上级访问同一客户
- **THEN** 结果严格符合新增矩阵；上级、管理员和审核身份不继承客户关联，未认证仍拒绝
