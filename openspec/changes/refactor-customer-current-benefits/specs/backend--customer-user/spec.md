# Spec Delta

## Purpose

客户用户关系是普通人员查看客户的唯一自身关联来源，四项布尔权限决定联系方式、地址、备注和当前会员权益的可见范围；授权维护归创始人，按客户受控读取名单并显示真实人员姓名。

## REMOVED Requirements

### Requirement: 显式授权与五项查看范围

**Reason**: 合同信息已从客户会员概念中删除，`can_view_contract` 不再存在；授权只保留四项 bool，同时受控名单需要显示真实姓名。

**Migration**: 使用本变更新增的“显式授权与四项查看范围”。旧五行数据中 `can_view_contract` 直接丢弃，其余四项保留；不提供兼容字段或双读。

## ADDED Requirements

### Requirement: 显式授权与四项查看范围

customer_user SHALL 保存 id、customer_id、user_id、can_view_contact、can_view_address、can_view_notes、can_view_membership、granted_by、created_at、updated_at、disabled_at；四项 bool 非空且默认 false，`disabled_at DATETIME(3) NULL` 表示逻辑撤销。每客户用户一条关系。仅创始人可授权、改 bool 或撤销；撤销用 disabled_at 逻辑失效并保留事实，明确重新授权才恢复。受控名单查询 SHALL 保持仅创始人按客户读取，不得新增跨客户或按用户列举入口。响应 SHALL 批量投影 app_user.real_name 返回 name，包含当前停用用户；引用缺失时 name 为空，不得伪造姓名。

#### Scenario: 默认只见基本信息
- **WHEN** 创始人新增一条未选择可选范围的授权
- **THEN** 目标用户只能看到客户 id、名称、类型，四项均 false，不能编辑客户

#### Scenario: 撤销重授和组织变化
- **WHEN** 撤销后发生调动复职，再由创始人明确重授
- **THEN** 调动复职不补建或恢复授权；明确重授使用同一客户用户关系并按本次四项 bool 生效

#### Scenario: 普通人与管理员不能授权
- **WHEN** 管理员或关联员工修改 bool 或为别人建立关系
- **THEN** 均按矩阵拒绝，不产生授权、恢复或代授权副作用

#### Scenario: 受控名单姓名与访问边界
- **WHEN** 创始人分页读取某客户的有效授权名单，其中一名用户已停用、另一条引用缺失姓名；再以仅拥有该客户查看权的员工请求同一名单
- **THEN** 创始人得到该客户范围内的真实姓名（停用用户也显示），缺失引用 name 为空而不伪造“员工{id}”；员工请求被拒绝，不存在按用户列举全部授权或跨客户读取的入口
