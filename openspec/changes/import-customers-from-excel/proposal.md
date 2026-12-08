# Proposal

## Why

`simplify-customer-membership-model` 退役独立会员目录并把会员日期、返利和两个统计并入客户后，剩余真实需求是把 20 列 Excel 中少量客户字段导入现有客户表，按同名客户的会员到期日/下单时间决定整行更新，并保留可核对的预览与单事务提交。本变更在 A 完成后实现导入，不重新引入会员功能。

## What Changes

- A 负责新增四个客户字段；B 不重复添加。V66 仅新增只读 `source_order_at DATETIME(3) NULL`，作为导入判新元数据，普通客户新建/编辑 DTO 不接受。
- Excel 仅识别六个必需业务列：用户名称、会员到期日、会员权益已省金额、活动参与次数、未中奖次数、下单时间。序号、会员备注、收货人、手机号、收货地址及其它订单列全部忽略，不因缺失/为空/非法拒绝。
- 客户名称按 trim 后显式二进制精确匹配；不新增唯一约束。库里同名多条返回逐行 `CONFLICT`，不任选、不合并、不改 ID。
- 判新键为（会员到期日，`sourceOrderAt`）：到期日最晚者优先，空日期排在有效日期前；日期相同再比下单时间；键相同且内容一致跳过，键相同内容不同为行级冲突；较新整行更新、较旧跳过，不拼接不同源行。空日期最旧，过期只记录，不自动失效/通知。
- 新增创始人只读 preview 与单事务 import；preview 只读，commit 在事务内按当前库的日期+订单时间复核，创建/更新/跳过客户行，返回 created/updated/skipped 摘要。无会员定义、会员关系、ID 绑定或外键级联动作。
- 既有客户未编辑的类型/备注不提交并保持原值，显式 `notes=null` 清空；同名同键下主动编辑内容不同仍为冲突，不为方便改规则。既有 contact/address 始终保留，导入 DTO 不含这些字段。
- 一次导入只记录一条 `CUSTOMER_IMPORT` 审计，targetId 可空；V66 CHECK 只精确放行该动作/目标组合，不建批次表/UUID/任务表。APP/管理端显示中文标签“客户批量导入”。
- APP 客户列表增加导入入口；导入草稿仅含六个映射和客户类型/备注，紧凑草稿、首列 X 排除、唯一匹配浅绿；X 图标为操作图标小字规则的唯一新增例外。
- 不迁移旧会员数据、不备份、不提供运行时兼容/降级回退、不新增订单或任务表、不额外造 SPEC 检查器或 CI 脚本。

## Capabilities

### New Capabilities

- `backend--customer-import`: 创始人客户 Excel 的只读预览、同名判新、整行创建/更新/跳过和原子提交。

### Modified Capabilities

- `backend--customer`: 新增只读 `sourceOrderAt` 导入元数据；不重复 A 的四个客户字段。
- `backend--admin-audit-log`: 新增 CUSTOMER_IMPORT 空 target 审计与 CHECK，允许批量导入目标为空。
- `frontend--field-customer-list`: 在 A 的列表与资料维护基础上增加六列导入入口、草稿和预览提交。
- `frontend--admin-operation-audit`: 新增 CUSTOMER_IMPORT 中文标签和筛选，历史会员动作标签只读保留。
- `standard--frontend-visual-style`: 仅导入草稿首列 X 不显示常驻小字。

## Impact

- 服务端：V66 仅新增 `source_order_at`；新增客户导入 preview/commit、DTO/服务和 OpenAPI；新增 CUSTOMER_IMPORT 动作与 CHECK。A 的四列、会员表退役和 `memb` 退役不在本变更重复。
- APP：新增导入解析/页面和客户列表入口；客户详情继续使用 A 的会员字段投影，不恢复会员目录/关系。
- 审计：一次导入只记一条 `CUSTOMER_IMPORT`；历史会员动作只读。
- 数据：不迁移/备份；客户名称不加唯一约束；不新增序号/ID 绑定或导入批次表。
- 依赖：B 在 A 完成后实施；B 的共享规格 MODIFIED 基于 A 同步后的最终内容。
