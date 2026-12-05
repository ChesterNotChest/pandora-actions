# Proposal

## Why

客户与人员的对接记录目前没有结构化落点，APP 客户详情只能看到基础资料、会员和授权，无法按客户回看历史对接内容，也无法知道每条记录由谁书写。需要先建立最小记录事实、书写人身份和只读呈现，为后续写入/导入规则保留独立决策空间。

## What Changes

- 新增 `liaison` 表：技术主键 `id`，业务列 `customer_id`、`author_user_id`、`liaison_at`、`content`；`author_user_id` 是写这条记录的用户（`app_user.user_id` 外键），不保存作者姓名快照，不新增附件、历史、通知、导入批次等字段。
- 新增只读分页查询 `GET /api/customers/{id}/liaisons`，按对接时间倒序、id 倒序，返回 `id`、`customerId`、`authorUserId`、`authorName`、`liaisonAt`、`content`。`authorName` 是读取时对当前 `app_user.real_name` 的投影，不是持久化快照；姓名未设置/空白时回退为 `authorUserId` 的十进制字符串。
- APP 客户详情底部新增“对接记录”列表；默认折叠正文，点击行内展开/收起全文；每条记录在折叠态和展开态都在时间旁以次要文本显示书写人姓名；列表左侧以窄浅色时间轴按设备本地日期 `yyyy-MM-dd` 分组：日期文字本身作为唯一日期节点，水平中心与竖轴重合，竖线在日期文字区域真实留空（不穿文字、不使用不透明遮罩），不再单独绘制圆点；左栏约 64 logical px，完整日期用小于正文的小字号显示，右侧对接正文获得更多宽度。对接卡片沿用当前主题的票券 shape，仅在复制时指定约 21 logical px 的距顶缺口 offset，使缺口中心与日期文字节点/时间/作者头部同 y；折叠、展开或长姓名导致卡片增高后缺口保持距顶固定，不随卡片高度居中；其他卡片缺口保持主题默认。只有已有记录的日期才有一个日期节点，按最近到最久远排列，日期节点对齐同日已加载记录中最下方一条的时间/书写人头部；分页追加同日记录时合并到同一日期组并移动节点，不重复节点；支持分页、空态、失败重试和切客户/失权隔离。已离职作者的记录和姓名仍按历史事实显示，不因作者离职/调动过滤。时间轴仅由已加载记录在客户端计算，不新增服务端日期字段、额外请求、接口或自动全量预读。
- 读取沿用客户详情现有授权：`cust view=mng` 可读任意存在客户，其他在职人员仅凭本人当前有效 `customer_user` 关系读取；不新增独立权限资源，也不按组织、任务审核、客户管理范围或书写人身份扩大。授权撤销或到期后即时不可读。
- 用户只要求建表、展示和书写人字段，本轮不新增创建、编辑、删除、导入、导出接口，也不扩展维护/删除能力；不修改 `standard--backend-data-model-common` 的删除约束。

## Capabilities

### New Capabilities

- `backend--customer-liaison`: 客户对接记录的持久化事实、书写人投影、只读分页查询与沿用客户详情的访问边界。

### Modified Capabilities

- `frontend--field-customer-detail`: 客户详情底部新增对接记录列表、左侧本地日期时间轴、书写人展示、正文展开与加载状态。

## Impact

- 后端新增实体、仓储、只读服务、DTO、控制器端点与一次性前向迁移；`author_user_id` 使用 `app_user.user_id` 外键，不新增写事务。
- OpenAPI 契约与共享生成客户端需重新生成；APP 客户模型、仓储适配、详情页及测试同步携带 `authorUserId`/`authorName`。
- 日期时间轴只在 APP 侧按已加载记录的设备本地日期分组；左栏约 64 logical px，日期文字作为轴节点、竖线分段让出文字区域，右侧正文因此加宽；对接卡片复制当前主题票券 shape 时只覆盖距顶缺口 offset，其他卡片默认不变；不新增服务端日期字段、额外请求、接口或自动全量预读。
- `liaison.customer_id` 现在与 `customer.id` 同为 `BIGINT`；`liaison.author_user_id` 与 `app_user.user_id` 同为 `BIGINT`。未来 `refactor-resource-uuid-identifiers` 落地时随该计划一起迁移，不提前改全库，也不预设固定迁移版本。
- 迁移已从与 dev `V62__single_admin_account.sql` 冲突的旧序号重编号为当前可用的 `V63__customer_liaison.sql`，保留单管理员 V62；V63 尚未发布，已应用旧 V62 的局部测试库可重建，不新增兼容迁移、回填或备份。
- 不保存作者姓名快照/审计/历史；作者姓名变化或作者离职时，列表按当前用户事实投影姓名，缺失时回退用户 ID。作者身份不授予任何客户查看权。
- 不改主规格、不改 `QUESTIONS.md`，不实现、不提交。
