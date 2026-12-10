# Proposal

## Why

旧计划把会员目录、客户会员关系、序号主键绑定和 Excel 导入判新一起引入，规模大于实际需求。用户确认先彻底退役独立会员目录与客户会员关系，把少量会员字段并入客户表；Excel 导入另立后续变更，不混入本次数据模型简化。

## What Changes

- **BREAKING** 删除 `membership` 与 `customer_membership` 两张表；客户只保留 `membershipExpiresOn`（DATE）、`benefitsReturnedAmount`（DECIMAL/十进制字符串）、`activityParticipationCount`、`noWinCount`。
- 退役 `membership`、`customer_membership` 顶层的目录/关系 API、DTO、实体、仓储、服务、页面、客户端适配、`memb` 权限和新增会员审计写入口；历史审计只读保留。
- 客户详情按 `can_view_membership` 展示会员到期日与权益已返金额；删除 `membershipBenefits` 关系列表；授权继续由创始人维护，保留原四组并增加活动参与次数、未中奖次数两个独立查看开关，共六项；界面沿用现有授权弹窗和开关。
- 会员身份仅由到期日派生：空日期或早于业务当天为非会员，当天及之后为会员；不新增独立会员身份 bool，不改变六项授权 bool。
- 客户手工维护名称、类型、联系人、电话、地址、备注、会员日期、返利和两个统计；新字段仍走 `cust` 权限。
- 公共数据模型规范移除会员关系的运行时物理删除例外，登记两张会员表的一次性退役；客户授权收回及其它历史保留规则保持。
- 补 `backend--customer-user` 中共用有效授权谓词的旧会员列表表述，改为客户会员字段读取。
- 不迁移旧会员数据、不备份、不提供运行时兼容/降级回退、不新增客户名称唯一约束、不新增订单/导入任务/批次表或额外 SPEC 检查器。
- 本变更不包含 Excel 导入、`sourceOrderAt`、`CUSTOMER_IMPORT` 审计或导入页面；这些由后续 `import-customers-from-excel` 在本变更完成后实现。

## Capabilities

### New Capabilities

无；本变更只修改现有能力并退役两个会员能力。

### Modified Capabilities

- `backend--customer`: 客户新增会员日期、返利和两个统计字段，更新字段投影。
- `backend--customer-user`: 保留四组授权，新增两个统计查看 bool，更新共用有效授权谓词的会员字段表述。
- `backend--admin-audit-log`: 移除会员关系增删审计写合同，历史只读。
- `backend--role-permission`: 撤下 `memb` 资源，只保留 `cust`。
- `standard--backend-data-model-common`: 移除会员关系的运行时物理删除例外，明确两张会员表一次性退役。
- `frontend--field-customer-list`: 退役会员目录，保留创始人新建和客户资料手工维护。
- `frontend--field-customer-detail`: 移除会员关系维护，展示客户会员日期/返利并保留六项授权。
- `backend--membership`: **整体退役**，所有 requirement 由 REMOVED delta 清退。
- `backend--customer-membership`: **整体退役**，所有 requirement 由 REMOVED delta 清退。

## Impact

- 服务端：V65 新增客户四个字段、删除两张会员表、撤销 `memb` 权限；退役会员 API/DTO/实体/仓储/服务，新增 `customer_user.can_view_activity_participation_count` 与 `can_view_no_win_count`，均非空默认 false；更新客户及授权 DTO/投影和 OpenAPI。本变更不新增 `source_order_at`。
- APP：客户列表与详情移除会员目录/关系列表和旧会员 API 适配；客户详情展示/手工维护会员日期与返利；不增加导入入口或导入页面。
- 审计：历史会员动作只读保留；删除会员审计新增写入口，不新增替代审计动作。
- 数据：会员表数据可弃，不做迁移/备份；客户名称不加唯一约束；不新增序号/ID 绑定、外键级联或导入相关表。
