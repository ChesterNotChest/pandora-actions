# Proposal

## Why

客户联系方式目前只校验长度，允许 `111` 等非法号码，前后端规则不一致；客户会员被设计成带合同编号、签订/资格日期和历史分页的“会员合同”，而用户确认的语义只是“客户当前拥有哪些会员权益”，且同一客户可以同时拥有多个会员。继续保留合同字段和五项授权会让数据模型、接口、APP 与审计长期表达错误概念。

## What Changes

- **BREAKING**：客户 `contactPhone` 非空时统一按人员手机号规则校验：`trim` 后必须匹配 `^1[3-9][0-9]{9}$`；可留空/清空，提交前前端静态校验，后端独立拒绝非法值。客户端长度上限从 32 改为 11。
- **BREAKING**：删除客户会员“合同”概念及全部设计：`contract_no`、`signed_on`、`starts_on`、`ends_on`、合同历史分页、`projection=contracts`、`membershipContracts` 与 `can_view_contract` 全部移除。
- `customer_membership` 改为仅四列的当前关系表：`id`、`customer_id`、`membership_id`、`updated_at`；同一 `(customer_id, membership_id)` 唯一，同一客户可同时有多个会员。新增为直接插入，移除为直接删除关系行，不写停用/资格历史。
- 保留 `membership` 会员定义目录（`id`、`name`、`benefits_content`、`created_at`、`updated_at`）；创始人唯一维护定义、当前关系和授权，其他人员只按本人有效 `customer_user.can_view_membership` 读取当前会员名称与权益。
- 客户详情以 `membershipBenefits` 返回当前会员关系分页投影；列表按 `updated_at DESC, id DESC` 稳定排序，不再有日期资格判定。`customer_user` 只保留四项 bool：联系方式、地址、备注、会员权益。
- 授权名单 `CustomerUserView` 新增真实姓名 `name`：由按客户过滤的批量投影返回，包含当前停用用户；不新增按用户列举授权或跨客户查询入口，`CustomerUserService.page` 仍要求创始人管理权限。缺失引用返回空姓名，客户端不以“员工{id}”伪造姓名。
- 审计动作改为客户当前会员关系新增/移除；删除旧合同动作与目标类型，客户端日志标签同步。
- 前向迁移直接弃用受影响假数据：删除旧关系/合同数据、`can_view_contract` 列和旧审计行，不提供旧库回退、备份、双读或兼容接口；清除不符合新手机号规则的客户电话。
- 外部会员源对接仅保留未来扩展余地，本轮不实现外部同步；公共 OSS 不在本变更范围。

## Capabilities

### New Capabilities

（无）

### Modified Capabilities

- `backend--customer`：客户手机号合法性与四项字段投影；删除合同字段组。
- `backend--customer-membership`：多对多当前会员关系、直接增删、稳定分页；删除合同历史与三种投影。
- `backend--customer-user`：四项授权、受控名单姓名与访问边界；删除合同 bool。
- `backend--membership`：会员定义仅作为可被多个客户当前关系引用的权益目录，不再承载合同/日期语义。
- `backend--role-permission`：cust/memb 矩阵中的“客户会员记录”改为“客户当前会员关系”，矩阵格不变。
- `backend--admin-audit-log`：新增客户当前会员关系增删留痕，删除旧合同动作语义。
- `frontend--field-customer-detail`：当前会员关系多选/移除与四项授权；删除合同维护和合同只读组。
- `frontend--field-customer-list`：新客户手机号 11 位格式与提交前静态校验。
- `frontend--admin-operation-audit`：客户会员关系新增/移除动作标签，移除旧合同动作标签。
- `standard--backend-data-model-common`：为四列 `customer_membership` 当前关系明确物理删除唯一例外，不改变其它实体/关系的逻辑删除规则。

## Impact

- 数据库：`customer`、`customer_membership`、`customer_user`、`business_audit_log`；新增前向迁移（计划 `V61`，最终版本号由父集成时统一分配）。
- 规范：`standard--backend-data-model-common` 仅为四列 `customer_membership` 当前关系增加物理删除例外；其他实体/关系的逻辑删除规则不变。
- 服务端：客户/会员/授权 DTO、实体、仓储、服务与控制器；审计动作、目标类型与快照；JSON 严格性登记；客户/会员/授权/审计测试。
- 客户端：客户详情/列表、会员选择与授权分区、字段校验、审计标签、生成 API 客户端与相关测试；不新增底部栏目或页面。
- 非目标：不实现外部会员源同步，不改公共 OSS，不改员工劳动合同 `employee_contract`，不修改 `main` specs、`QUESTIONS.md`、`pubspec.lock` 或其它 change，不实现/提交/部署。
