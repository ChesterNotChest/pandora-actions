# Proposal

## Why

客户与人员的对接记录目前没有结构化落点，APP 客户详情只能看到基础资料、会员和授权，无法按客户回看历史对接内容。需要先建立最小记录事实和只读呈现，为后续写入/导入规则保留独立决策空间。

## What Changes

- 新增 `liaison` 表：技术主键 `id`，业务列 `customer_id`、`liaison_at`、`content`；不含作者、附件、历史、通知、导入批次等字段。
- 新增只读分页查询 `GET /api/customers/{id}/liaisons`，按对接时间倒序、id 倒序，返回 `id`、`customerId`、`liaisonAt`、`content`。
- APP 客户详情底部新增“对接记录”列表；默认折叠正文，点击行内展开/收起全文；支持分页、空态、失败重试和切客户/失权隔离。
- 读取沿用客户详情现有授权：`cust view=mng` 可读任意存在客户，其他在职人员仅凭本人当前有效 `customer_user` 关系读取；不新增独立权限资源，也不按组织、任务审核或客户管理范围扩大。授权撤销或到期后即时不可读。
- 用户只要求建表和展示，本轮不新增创建、编辑、删除、导入、导出接口，也不扩展维护/删除能力；不修改 `standard--backend-data-model-common` 的删除约束。

## Capabilities

### New Capabilities

- `backend--customer-liaison`: 客户对接记录的持久化事实、只读分页查询与沿用客户详情的访问边界。

### Modified Capabilities

- `frontend--field-customer-detail`: 客户详情底部新增对接记录列表、正文展开与加载状态。

## Impact

- 后端新增实体、仓储、只读服务、DTO、控制器端点与一次性前向迁移；不新增写事务。
- OpenAPI 契约与共享生成客户端需重新生成；APP 客户模型、仓储适配、详情页及测试同步。
- `liaison.customer_id` 现在与 `customer.id` 同为 `BIGINT`；未来 `refactor-resource-uuid-identifiers` 落地时随该计划一起改为 UUID，不提前改全库，也不预设固定迁移版本。
- 不改主规格、不改 `QUESTIONS.md`，不实现、不提交。
