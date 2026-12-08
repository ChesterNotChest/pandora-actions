# Proposal

> 2026-12-09：本计划拆分为 [simplify-customer-membership-model](../../simplify-customer-membership-model/proposal.md) 和 [import-customers-from-excel](../../import-customers-from-excel/proposal.md)，依次实施。本计划按被替代计划归档，原实施任务保持未完成；后续实施与验收由两个新 change 承接。本次归档跳过主规格同步。

## Why

上一版把会员目录、客户会员关系、序号主键绑定和双时间判新一起引入，规模大于实际需求。用户确认本轮真实需求是把 20 列 Excel 中少量客户字段导入现有客户表，按同名客户的会员到期日/下单时间决定整行更新，并彻底退役两张会员表；序号、联系方式/地址和无关订单列不参与。

## What Changes

- 删除 `membership` 与 `customer_membership` 两张表，客户新增 `membershipExpiresOn`（DATE）、`benefitsReturnedAmount`（DECIMAL/十进制字符串）、`activityParticipationCount`、`noWinCount` 和只读 `sourceOrderAt`（UTC 毫秒）。
- Excel 仅识别六个必需业务列：用户名称、会员到期日、会员权益已省金额、活动参与次数、未中奖次数、下单时间。序号、会员备注、收货人、手机号、收货地址及其它订单列全部忽略，不因缺失/为空/非法拒绝。
- 客户名称按 trim 后显式二进制精确匹配；不新增唯一约束。库里同名多条返回逐行歧义，不任选、不合并、不改 ID。
- 判新键为（会员到期日，sourceOrderAt）：到期日最晚者优先，空日期排在有效日期前；日期相同再比下单时间；键相同且内容一致跳过，键相同内容不同为行级冲突；较新整行更新、较旧跳过，不拼接不同源行。
- 新客户用服务端正常 ID，类型普通、备注/联系方式/地址为空；既有客户未编辑的类型/备注、联系方式/地址保持原值。客户可维护字段继续走 `cust` 权限，`sourceOrderAt` 只由导入写。
- 新增创始人 preview 与单事务 import；preview 只读，commit 在事务内按当前库的日期+订单时间复核，创建/更新/跳过客户行，返回 created/updated/skipped 摘要。无会员定义、会员关系、ID 绑定或外键级联动作。
- `membership`、`customer_membership` 顶层的目录/关系 API、DTO、实体、仓储、页面、`memb` 权限和新增会员审计写入口全部退役；历史审计只读保留。`can_view_membership` 仍门控客户到期日与返利。
- 一次导入只记录一条 `CUSTOMER_IMPORT` 审计，targetId 可空；数据库 CHECK 只精确放行该动作/目标组合，不建批次表/UUID/任务表。
- 不迁移旧会员数据、不备份、不提供运行时兼容/降级回退、不新增订单或任务表、不额外造 SPEC 检查器。

## Capabilities

### New Capabilities

- `backend--customer-import`: 创始人客户 Excel 的只读预览、同名判新、整行创建/更新/跳过和原子提交。

### Modified Capabilities

- `backend--customer`: 客户新增会员日期/返利/统计/源订单时间字段及字段权限投影。
- `backend--admin-audit-log`: 新增 CUSTOMER_IMPORT 空 target 审计，移除会员关系增删审计 write 合同，历史只读。
- `backend--role-permission`: 撤下 `memb` 资源，只保留 `cust`。
- `standard--backend-data-model-common`: 移除会员关系的运行时物理删除例外，明确两张会员表一次性退役；客户授权收回及其它历史保留规则保持。
- `frontend--field-customer-list`: 客户列表入口、六列导入、同名判新、紧凑草稿和客户资料手工维护；退役会员目录。
- `frontend--field-customer-detail`: 移除会员关系维护，展示客户会员日期/返利并保留四项授权。
- `frontend--admin-operation-audit`: 新增 CUSTOMER_IMPORT 中文标签，历史会员动作标签只读保留。
- `standard--frontend-visual-style`: 仅导入草稿首列 X 不显示常驻小字。
- `backend--membership`: **整体退役**，所有 requirement 由 REMOVED delta 清退。
- `backend--customer-membership`: **整体退役**，所有 requirement 由 REMOVED delta 清退。

## Impact

- 服务端：V65 新增客户字段、删除两张会员表、撤销 `memb` 权限、更新审计 CHECK；退役会员 API/DTO/实体/仓储/服务；客户 DTO/投影、导入服务与 OpenAPI 重新生成。
- APP：新增导入解析/页面；客户列表与详情移除会员目录/关系列表，增加客户会员字段展示和手工维护；删除旧会员目录/关系 API 适配。
- 审计：历史会员动作只读保留；一次导入只记一条 `CUSTOMER_IMPORT`。
- 数据：会员表数据可弃，不做迁移/备份；客户名称不加唯一约束；不新增序号/ID 绑定或外键级联。
