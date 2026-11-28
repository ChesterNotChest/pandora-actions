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

### Requirement: 劳动合同权限矩阵增量

本规格 SHALL 登记 ectr（劳动合同）。仅管理员 view/edit=mng，创始人、部门老总、团队长、员工 view/edit=stp；本人关联或人员查看权限不扩大。edit 仅允许新增和不可逆停用，不授予已提交合同事实修改/删除。客户、会员以及既有矩阵保持；登录 Web 本身不授予合同权限。

#### Scenario: 劳动合同五职位矩阵
- **WHEN** 逐职位请求合同读取、上传、新增、下载、停用及提醒
- **THEN** 仅管理员允许；创始人不因客户管理能力取得劳动合同权，其它职位本人合同也拒绝
