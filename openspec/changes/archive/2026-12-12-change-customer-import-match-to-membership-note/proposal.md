# Proposal

## Why

商城会员「会员备注」才是稳定可用的客户标识，而现导入以「用户名称」作为客户名称主键来源（该列代码实际名为「用户名称」，并非口头所称「会员名称」），导致同源客户因用户名不一致而拆散。需把 Excel 客户匹配的主键源从旧的「用户名称」改为「会员备注」，使去重、判新与后端名称匹配都基于会员备注推导的客户名称。

## What Changes

- BREAKING：必需业务列的名称源列由「用户名称」改为「会员备注」；旧的「用户名称」与「会员名称」两列一律忽略、不参与匹配、不回退。
- 合法文件固定映射改为「会员备注→客户名称（`name`）」；会员备注 trim 后必填且最多 128 码点，为空或纯空白该行字段错误，MUST NOT 回退取会员名称或用户名称。
- 会员备注映射为客户的 `name`，MUST NOT 映射为客户备注 `notes`；草稿「备注」列仍是客户 `notes`，沿用原逻辑（新客户默认 null、既有客户 preview 回填）。
- 同名去重与判新键 `(membershipExpiresOn, sourceOrderAt)` 及冲突/X 排除/不回退、预览过期、原子提交等既有语义全部保留，仅分组名称来源改变；会员名称/用户名称不参与去重或匹配。
- 数据库客户 `id` 生成、客户表主键与名称唯一约束均不改变；会员备注不写入客户 `notes`，更不作为数据库主键。
- 后端 `backend--customer-import` 协议不变：服务端仍按 trim 后精确客户名称匹配，源列名变化只发生在前端映射层；「APP 已映射」等前端来源描述由 `move-customer-excel-import-to-web` 另行处理。

## Capabilities

### New Capabilities

<!-- 无新增能力 -->

### Modified Capabilities

- `frontend--field-customer-list`: 客户 Excel 导入的必需列名称源由「用户名称」改为「会员备注」，固定映射、同名去重与紧凑草稿相关 requirement 同步更新，明确会员备注映射 `name` 而非 `notes`、会员名称/用户名称忽略不回退。

## Impact

- 代码：`pandora_actions/lib/field/features/customer/customer_import.dart`（`customerImportHeaders` 首列改为「会员备注」、`name` 取会员备注、校验文案）、`customer_import_page.dart`（草稿名称/备注展示不变）。
- 测试：`pandora_actions/test/field/customers/customer_import_test.dart` 的 fixture 表头与相关用例更新，新增「会员备注相同/会员名称不同合组、会员名称相同/会员备注不同分开、会员备注缺失/空白不回退」用例。
- 后端：无协议或数据表变更；`/api/customers/import` 两个端点、创始人 `cust edit=mng`、原子事务语义均不变。
- 顺序依赖：本 change 先于 `move-customer-excel-import-to-web` 实施；搬迁 change 机械迁移前端映射语义，不重复定义源列。
