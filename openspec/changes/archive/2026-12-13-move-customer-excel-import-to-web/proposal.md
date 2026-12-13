# Proposal

## Why

创始人客户 Excel 导入目前只存在于 APP 客户列表页，管理端 Web 无法使用。现要把该能力从 APP 完整搬迁到管理端 Web，APP 不再保留 Excel 入口，导入改由管理员在 Web 完成（管理端 Web 已仅管理员准入），APP 客户列表回归纯浏览与资料维护。

## What Changes

- 新增管理端 Web 客户 Excel 导入页、导航入口与工作区路由，承载浏览器本地 xlsx 解析、原预览/原子提交/同名判新/草稿与 X 排除交互。路由为 `/customer-import`，导航标签与页面标题为「客户导入」，入口加入「概览」分组并紧随首页；入口随工作区可见，不在前端再按职位隐藏，生产 Web 仅管理员准入且服务端 `preview`/`commit` 仅管理员授权。
- 机械搬迁 APP 的解析器、导入页与导入网关（preview/commit）到管理端 `lib/admin`，复用共享 OpenAPI 客户端的既有 `apiCustomersImportPreviewPost`/`apiCustomersImportPost`；MUST NOT 改为服务器上传文件或异步导入任务。管理端页面为工作区页面，不使用 `Dialog.fullscreen`，不显示独立返回按钮；离开路由即释放草稿。
- 导入源列采用六列：会员备注、会员到期日、会员权益已省金额、活动参与次数、未中奖次数、下单时间；会员备注映射为客户名称（非备注），用户名称/会员名称忽略且不 fallback。该六列即 `change-customer-import-match-to-membership-note` 预期完成后的口径，依赖顺序为「源列匹配调整」先行、「搬迁」随后。
- APP 客户列表 SHALL 移除「导入」入口、`CustomerDirectoryRoute` 的导入路由与相关实现，仅保留新建客户与资料维护（BREAKING）。
- 后端 `backend--customer-import` 把 `preview` 与 `commit` 两个端点的授权从「创始人 `cust edit=mng`」改为「仅管理员」，预览要求措辞「APP 已映射」改为「Web 已映射」；端点、导入校验与原子事务语义不变，且 MUST NOT 改变客户 `cust` 矩阵或其它客户 API 的权限。授权切换只作用于 `imports.preview`/`imports.commit` 的 actor 判定，普通客户 `create`/`get` 等仍由 `cust` 矩阵授权（创始人 edit/view=mng），不得把普通客户接口也改成管理员专属。管理员因导入获得的只是这两个导入端点的准入，不是客户读取权限：`preview` 仅按提交的导入行返回 `rows`（`row`、`status`、`matchedCustomerId`、`existing`、`errors`）、`existing`（仅 `customerType`、`notes`、`membershipExpiresOn`、`sourceOrderAt`、`updatedAt`）和 `summary`（`create`/`update`/`skip`/`conflict` 计数）；MUST NOT 返回完整客户、名称集合、联系人/电话/地址或可分页的客户集合，也不得作为客户搜索/列表接口使用。现有客户列表、详情、搜索及其读授权矩阵保持不变。
- `frontend--admin-shell` 新增客户导入导航入口与工作区路由，并明确直接访问该路由由服务端按管理员身份授权判定；已准入管理员的 `preview`/`commit` 收到 `FORBIDDEN` 时，导入页清空草稿、匹配、编辑与排除状态并显示无权态，不据此退出管理端。

## Capabilities

### New Capabilities

- `frontend--admin-customer-import`: 管理端 Web 的客户 Excel 导入页及其入口、浏览器本地解析、预览/提交/判新/草稿交互与管理员授权呈现。

### Modified Capabilities

- `frontend--field-customer-list`: 移除客户列表的 Excel 导入入口（创始人动作收窄为新建与资料维护），并移除导入相关五条 requirement（入口与必需列、精确解析与固定映射、同名判新与行级冲突、紧凑草稿与匹配状态、预览提交与跳过恢复）。
- `backend--customer-import`: `preview`/`commit` 授权从创始人改为仅管理员，预览要求措辞「APP 已映射」改为「Web 已映射」，行为、校验与原子事务不变。
- `frontend--admin-shell`: 新增客户导入导航入口与直接路由授权判定。

## Impact

- 代码：`pandora_actions/lib/field/features/customer/customer_import.dart`、`customer_import_page.dart`、`api/customer_api_repository.dart` 的导入部分、`customer_route_pages.dart` 的导入入口、`field/pages/field_customer_list_page.dart` 的导入按钮将移除或迁至 `lib/admin/features/customer_import/`；`admin_routes.dart`、`admin_nav.dart`、`admin_page_bindings.dart`、`admin_page_dependencies.dart` 注册新页。后端 `CustomerImportService` 的授权判定由 `cust edit=mng`（创始人）改为管理员身份判定。
- 测试：`test/field/customers/customer_import_test.dart`、`test/api_field/customer_api_repository_test.dart` 的导入用例迁至 `test/admin/customers/...` 与 `test/api_admin/customer/...`；后端 `CustomerImportMysqlTest` 保留创始人作为普通客户 `customers.create/get` 的 fixture/读回 actor，另建 `Role.ADMIN` actor 调 `imports.preview/commit`；`CustomerImportHttpTest.founderPreviewsAndCommitsThroughHttp` 保留创始人普通客户写请求 400 的断言，导入请求改用管理员 token。新增 preview 白名单断言，并用既有 `CustomerPermissionMysqlTest` 固定管理员普通读取仍为 `slf`、客户读矩阵未变。不得把同一测试 actor 简单从 `Role.FOUNDER` 全量替换为 `Role.ADMIN`。
- 依赖：无新增第三方依赖（复用 `archive`、`xml`、`file_selector` 既有依赖与共享 OpenAPI 客户端）；不新增后端接口、数据表或异步任务。`AdminPageDependencies` 新增的客户导入端口使用可选默认实现，未注入时保持显式不可用且不破坏既有测试构造。
- 权限：导入的 preview/commit 授权从创始人 `cust edit=mng` 改为仅管理员，与管理端 Web 仅管理员准入一致；这是导入工作流的最小写/预审权限，不授予管理员客户列表/详情/搜索等一般读取权限，客户 `cust` 读矩阵、现有客户读取端点和其它客户 API 权限不变。客户权限矩阵测试继续固定 admin 的普通读取为 `slf`。
