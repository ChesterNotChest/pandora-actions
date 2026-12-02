# backend--customer-user Specification

## Purpose

客户用户关系是普通人员查看客户的唯一自身关联来源，五项布尔权限决定客户数据的可见分组；授权维护归创始人，不随任务审核、组织调动或上级身份自动继承或补建。

## Requirements

### Requirement: 显式授权与五项查看范围

customer_user SHALL 保存 id、customer_id、user_id、can_view_contact、can_view_address、can_view_notes、can_view_membership、can_view_contract、granted_by、created_at、updated_at；五项 bool 非空且默认 false。每客户用户一条关系。仅创始人可授权、改 bool 或撤销；撤销用 disabled_at 逻辑失效并保留事实，明确重新授权才恢复。不新增可编辑 bool 或资格缓存。

#### Scenario: 默认只见基本信息
- **WHEN** 创始人新增一条未选择可选范围的授权
- **THEN** 目标用户只能看到客户 id、名称、类型，五项均 false，不能编辑客户

#### Scenario: 撤销重授和组织变化
- **WHEN** 撤销后发生调动复职，再由创始人明确重授
- **THEN** 调动复职不补建或恢复授权；明确重授使用同一客户用户关系并按本次 bool 生效

#### Scenario: 普通人与管理员不能授权
- **WHEN** 管理员或关联员工修改 bool 或为别人建立关系
- **THEN** 均按矩阵拒绝，不产生授权、恢复或代授权副作用
