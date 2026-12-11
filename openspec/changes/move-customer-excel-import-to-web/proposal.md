# Proposal

## Why

创始人客户 Excel 导入目前只存在于 APP 客户列表页，管理端 Web 无法使用。现要把该能力从 APP 完整搬迁到管理端 Web，APP 不再保留 Excel 入口，使创始人改在 Web 完成导入，APP 客户列表回归纯浏览与资料维护。

## What Changes

- 新增管理端 Web 客户 Excel 导入页、导航入口与工作区路由，承载浏览器本地 xlsx 解析、原预览/原子提交/同名判新/草稿与 X 排除交互。
- 机械搬迁 APP 的解析器、导入页与导入网关（preview/commit）到管理端 `lib/admin`，复用共享 OpenAPI 客户端的既有 `apiCustomersImportPreviewPost`/`apiCustomersImportPost`；MUST NOT 改为服务器上传文件或异步导入任务。
- 导入源列采用六列：会员备注、会员到期日、会员权益已省金额、活动参与次数、未中奖次数、下单时间；会员备注映射为客户名称（非备注），用户名称/会员名称忽略且不 fallback。该六列即 `change-customer-import-match-to-membership-note` 预期完成后的口径，依赖顺序为「源列匹配调整」先行、「搬迁」随后。
- APP 客户列表 SHALL 移除「导入」入口、`CustomerDirectoryRoute` 的导入路由与相关实现，仅保留新建客户与资料维护（BREAKING）。
- 后端 `backend--customer-import` 仅把预览要求里「APP 已映射」措辞改为「Web 已映射」，端点、创始人 `cust edit=mng`、原子事务语义均不改变。
- `frontend--admin-shell` 新增客户导入导航入口，并明确直接访问该路由由服务端按创始人授权判定。

## Capabilities

### New Capabilities

- `frontend--admin-customer-import`: 管理端 Web 的客户 Excel 导入页及其入口、浏览器本地解析、预览/提交/判新/草稿交互与创始人授权呈现。

### Modified Capabilities

- `frontend--field-customer-list`: 移除客户列表的 Excel 导入入口（创始人动作收窄为新建与资料维护），并移除导入相关五条 requirement（入口与必需列、精确解析与固定映射、同名判新与行级冲突、紧凑草稿与匹配状态、预览提交与跳过恢复）。
- `backend--customer-import`: 预览要求中的「APP 已映射」改为「Web 已映射」，行为与端点不变。
- `frontend--admin-shell`: 新增客户导入导航入口与直接路由授权判定。

## Impact

- 代码：`pandora_actions/lib/field/features/customer/customer_import.dart`、`customer_import_page.dart`、`api/customer_api_repository.dart` 的导入部分、`customer_route_pages.dart` 的导入入口、`field/pages/field_customer_list_page.dart` 的导入按钮将移除或迁至 `lib/admin/features/customer_import/`；`admin_routes.dart`、`admin_nav.dart`、`admin_page_bindings.dart`、`admin_page_dependencies.dart` 注册新页。
- 测试：`test/field/customers/customer_import_test.dart`、`test/api_field/customer_api_repository_test.dart` 的导入用例迁至 `test/admin/...` 与 `test/api_admin/...`。
- 依赖：无新增第三方依赖（复用 `archive`、`xml`、`file_selector` 既有依赖与共享 OpenAPI 客户端）；不新增后端接口、数据表或异步任务。
- 权限：导入授权沿用后端创始人 `cust edit=mng`。管理端 Web 当前仅管理员准入、导入仅创始人，二者不一致；创始人如何取得管理端 Web 会话（准入方案）为待用户确认的开放决策，本 change 在确认前不放开任何职位权限。
