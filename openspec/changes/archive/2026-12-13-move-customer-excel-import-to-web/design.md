# Design

## Context

APP 客户 Excel 导入已实现并归档（`2026-12-11-import-customers-from-excel`），核心为纯 Dart 解析器 `customer_import.dart`（`archive`+`xml` 直读 OOXML 原始文本）、`customer_import_page.dart`（`CustomerImportPage`，预览/提交/判新/草稿/X 排除界面）与 `CustomerApiRepository` 中的 `CustomerImportGateway` 实现（复用共享 OpenAPI 客户端的 `apiCustomersImportPreviewPost`/`apiCustomersImportPost`）。后端 `POST /api/customers/import` 与 `/preview` 已存在，事务原子语义已由 `backend--customer-import` 固定，但当前授权是「创始人 `cust edit=mng`」。

管理端 Web 已有左侧导航+右侧工作区外壳、路由/导航/页面绑定/依赖注入四层注册机制，且共享同一 `BackendApi` 客户端与 `AdminApi`/`AdminApiContext` 边界。生产管理端准入只取服务端事实：`PermissionEvaluator.canEnterAdmin(role) == Role.ADMIN`；测试中的 `admittedSession(position: founder)` 只是 UI 替身，不能证明生产准入放行非管理员。导入改由管理员完成后，前端不再复制一套职位判定，入口随工作区可达，真正的导入授权由后端 `preview`/`commit` 判定。

## Goals / Non-Goals

**Goals:**
- 把导入解析、预览/提交/判新/草稿交互机械搬迁到管理端 Web，行为与 APP 一致。
- 移除 APP 的导入入口与实现，APP 客户列表回归浏览与资料维护。
- 后端 `preview`/`commit` 授权从创始人改为仅管理员，保留导入校验与原子事务。
- 保持浏览器本地解析，不改为服务器上传或异步任务。
- 导入预览只保留预览/提交流程所需的最小导入投影，不把管理员变成客户读者。

**Non-Goals:**
- 不新增管理端客户列表/客户管理页面（用户仅要求导入页）。
- 不授予管理员客户列表/详情/搜索的一般读取权限，不改变客户读授权矩阵，也不复用或修改现有客户读取端点来支撑导入。
- 不改变客户 `cust` 矩阵（客户 list/detail/create/patch/授权维护的 view/edit 准则不变，仍创始人 mng）或其它客户 API（对接记录、客户授权、任务客户绑定等）的权限。
- 不改变后端 `backend--customer-import` 的端点、校验与事务语义；预览/提交的仅管理员准入是导入工作流例外。

## Decisions

1. **路由、导航与页面身份**：注册 `AdminRoutes.customerImport = '/customer-import'`（应用内路径，不带 `/admins`），导航 id 为 `customer-import`，导航标签与页面标题均为「客户导入」。条目加入 `AdminNavGroup.overview`，紧随 `home`；入口不设 `requiresAdministrator`，随工作区可见，不在客户端再按职位隐藏。理由：生产 Web 只有管理员能通过准入，入口可见不等于业务放行；若再加一层前端职位判断，会形成第二套授权来源，且已准入会话被降权时仍需服务端 `FORBIDDEN` 兜底。对应地在 `AdminRoutes.businessPaths`、`AdminRoutes.capabilities`、`AdminNav.items`/`groupedItems`、`AdminPageBindings`、`AdminPageDependencies` 各加一条注册；`AdminPageBindings` 用 deferred 库直接接入页面。

2. **工作区页面而非全屏对话框**：解析器、`CustomerImportPage` 与导入网关迁到 `lib/admin/features/customer_import/`（`customer_import.dart`、`customer_import_page.dart`、`admin_customer_import_repository.dart`）。页面不再包 `Dialog.fullscreen`/`Scaffold.appBar`，不显示独立 `BackButton`；标题「客户导入」作为工作区页面内容呈现，离开由左侧导航/路由完成，离开即释放草稿。直接深链 `/customer-import` 与导航进入渲染同一页面。页面进入后先显示空态与「选择 Excel」动作，由用户点击后再调 `file_selector`；不在 `initState` 的 post-frame 自动弹系统文件选择器，因为 Web 浏览器要求用户手势，否则可能静默失败。

3. **浏览器本地解析与文件选择**：保留 `file_selector` 的 `openFile`+`XTypeGroup` 选 `.xlsx` 并 `readAsBytes`，解析仍用 `archive`+`xml` 纯 Dart 实现。沿用「进入 loading 后启动解析、完成前禁用重复选择/预览/提交」的 `_busy` 状态机；`parseCustomerImportInBackground` 的 `compute` 在 Web 不产生独立 isolate，实际阻塞与吞吐按真实浏览器验证，本设计不预先断言「5 MiB 主线程同步即可接受」，也不新增 worker/isolate 平台。绝不改为服务器上传或异步任务。

4. **导入网关与依赖注入**：新增 `AdminCustomerImportRepository implements CustomerImportGateway`，经 `AdminApi.invoke` 调用共享客户端的两个导入端点，并复制 `_CustomerImportWireRequest` 的「省略组不落空」处理（notes 缺省与显式 null 区分）。生产装配在 `AdminBackendDependencies` 中注入真实仓库；`AdminPageDependencies` 新增可选字段 `customerImport`，默认值为显式不可用的 `const UnavailableCustomerImportGateway()`，因此既有测试构造 `AdminPageDependencies(...)` 不必补参数，未注入时页面只保留本地草稿/明确失败，不伪造请求成功。`AdminPageBindings` 从依赖 scope 取该端口传给页面。

5. **后端授权改为仅管理员**：`CustomerImportService.preview`/`commit` 现有的 `CustomerOperations.requireEdit(actor)`（`cust edit=mng`，创始人）改为 `PermissionEvaluator.canEnterAdmin(actor.role())` 判定，失败抛既有 `BusinessException.forbidden()`。只改这两个导入方法，`CustomerOperations.requireView/requireEdit` 与普通客户 `create/get/list/patch` 不动；客户 `cust` 矩阵、授权、对接与任务 API 权限完全不变。校验、同名判新、`(membershipExpiresOn, sourceOrderAt)` 复核与单一事务回滚逻辑保持原样，只换授权入口。测试不得把同一 actor 全量换成管理员：`CustomerImportMysqlTest` 保留 founder 做 `customers.create/get` 的 fixture/读回，另建 `Role.ADMIN` actor 调 `preview`/`commit`；`CustomerImportHttpTest` 保留 founder 的普通客户写请求 400 断言，导入请求改用管理员 token。

6. **导入预览的最小结果与读权限边界**：管理员对 `preview`/`commit` 的准入是导入专用（purpose-bound）写/预审权限，不是客户读取授权。`preview` 只按管理员提交的完整导入行做精确名称匹配，返回且仅返回：
   - `rows[]`：`row`（源行号）、`status`（`CREATE|UPDATE|SKIP|CONFLICT`）、`matchedCustomerId`（可空）、`existing`（可空）、`errors`（字段→错误）；
   - `existing`：`customerType`、`notes`、`membershipExpiresOn`、`sourceOrderAt`、`updatedAt`；
   - `summary`：`create`、`update`、`skip`、`conflict` 计数。
   `matchedCustomerId` 与 `updatedAt` 供提交携带 `expectedCustomerId`/`expectedCustomerUpdatedAt` 做预览目标复核；`customerType`/`notes` 供草稿回填，`membershipExpiresOn`/`sourceOrderAt` 供库内判新键展示。除这些字段外 MUST NOT 返回完整 `Customer`、客户名称集合、联系人/电话/地址、授权字段、created/其它资料，也不提供列表、搜索、分页或按 ID 任意读取；请求必须是已映射、已去重的导入行，不能退化为「只传名称查询客户」。页面 MUST NOT 调用现有客户列表/详情/搜索端点补齐资料，MUST NOT 依赖或请求管理员 `cust view=mng`。现有 `GET /api/customers`、`GET /api/customers/{id}` 等读取端点及其 `cust` 读矩阵全部不变；管理员普通读取仍按既有 `slf`，不因导入而扩大。

7. **源列、匹配键与 sourceOrderAt 边界**：导入源列明写六列（会员备注、会员到期日、会员权益已省金额、活动参与次数、未中奖次数、下单时间）。唯一名称/匹配键是「会员备注」映射后的 Pandora 客户名称；会员备注映射为客户名称而非备注，会员名称/用户名称忽略且不 fallback，也不参与匹配、去重或冲突。Web 行的 `sourceOrderAt` 只能由合法下单时间推导；下单时间缺失或非法时该行字段错误，不生成可提交行。空 `sourceOrderAt` 只适用于库内既有历史客户参与判新比较，不是合法 Web 入参；因此不新增「前端空 sourceOrderAt」场景，也不把后端历史空值测试冒充前端输入测试。该口径与 `change-customer-import-match-to-membership-note` 预期结果一致；主规格归档后自洽，不引用任何 change 名。

8. **管理端会话身份与 FORBIDDEN 状态**：导入页不复用员工端 `SessionBoundRoute`/`SessionGate`。页面通过 `AdminSessionScope`（或绑定的 `AdminSessionConsumer`）读取管理端会话事实，并以 userId、准入状态、职位和显示名构成页面代际键；会话切换/退出准入时重建页面并清空 `_rows`、`_preview`、`_matches`、`_edits`、`_excluded`、`_rejected`、`_result`、`_skippedDetails` 与活动单元格，同时递增请求代际，丢弃迟到的 picker/preview/commit 结果。收到业务 `AppFailure`（`FailureKind.forbidden`）时，页面进入整页无权态并再次清空上述状态，只显示「当前账号没有导入客户的权限」类文案，不显示任何草稿行、客户名称、匹配、数量或部分摘要；不调用 `reportAdmissionDenied`，因为业务 403 不是管理端准入拒绝，服务端失败审计允许保留。管理端准入拒绝仍由既有 `AdminAccessGuard` 处理并退出工作区。

9. **成功后不刷新列表**：`CustomerImportPage` 的 `onImported` 在管理端删除，成功后清空草稿与预览/匹配/编辑/X 状态，仅显示成功摘要。理由：管理端无客户列表页，不越界新增客户管理；测试需把原 `onImported` 的刷新断言改为「草稿清空且不触发刷新」。

## Risks / Trade-offs

- **授权切换范围**：导入端点从 `cust edit=mng`（创始人）改为仅管理员，若误改会波及客户 `cust` 矩阵或其它客户 API。缓解：只替换 `CustomerImportService` 内两处授权调用，客户域其它入口保持不动；后端权限用例覆盖「管理员可导入、创始人/员工/仅客户查看者被拒」并保留 founder 普通客户 fixture。
- **导入被误当客户读取通道**：管理员可在预览中看到其上传行命中的客户类型/备注/判新键，若字段扩大或允许只传名称查询，就会绕开既有 `cust` 读矩阵。缓解：规定预览只返回决策允许的最小字段、必须提交完整导入行、禁止列表/搜索/按 ID 任意读取；新增 HTTP 白名单断言，并保留 `CustomerPermissionMysqlTest` 对 admin 普通读取 `slf` 的断言。
- **Web 解析耗时/阻塞未验证**：`compute` 在 Web 无 isolate，较大文件的解析耗时与主线程阻塞程度尚未在真实浏览器测得。缓解：保留 loading 态与完成前禁重复，验收阶段按真实浏览器验证后再定是否需要 worker，不预下断语。
- **入口可见与服务端授权分离**：入口不按职位隐藏，非管理员若在某测试替身中被准入仍可打开页面，但 preview/commit 会 403 并进入无权态；生产准入仍只放行管理员。该分层由页面 FORBIDDEN 测试与后端 403 测试分别证明，不把 fake admitted session 当作生产准入证据。
- **源列语义一致性**：本 change 与匹配 change 若并行开发，六列口径可能不一致。缓解：严格按依赖顺序，匹配 change 先合入，本 change 只机械搬迁并以该六列为准。

## Task Follow-up

- 移除 APP 端导入入口与实现时，一并在 task 阶段清理 APP 侧「客户 Excel 导入」宣称（路由、入口文案与相关测试）；主规格 sync 后新 `frontend--admin-customer-import` 的 Purpose 保持自洽、不含「从 APP 搬迁」等遗留宣称。该清理记录在实现 task 的 follow-up 位置，本计划阶段不改主规格。
- 既有主规格 Purpose 残留需在 sync 后一并修正（delta 不可带 Purpose，specs 指令禁止对既有能力写 Purpose，故只能作为 sync/archive 的 follow-up，不在本 delta 内改主规格）：
  - `openspec/specs/backend--customer-import/spec.md` 的 Purpose「创始人客户 Excel 导入」改为「管理员客户 Excel 导入」；
  - `openspec/specs/frontend--field-customer-list/spec.md` 的 Purpose「创始人的新建、Excel 导入、资料维护入口」移除「Excel 导入」宣称，改为「创始人的新建、资料维护入口」（保留创始人主语，不因导入迁出而丢创始人）。
- `openspec/specs/backend--customer/spec.md` 的 Purpose「以创始人全量维护」及「四项 SHALL 通过现有 `cust` 权限正常维护」「sourceOrderAt 仅由客户 Excel 导入写入」需在 sync/archive 复核并补明：导入 `preview`/`commit` 是管理员唯一例外，但这只是导入专用准入，不授予管理员客户列表/详情/搜索读取，也不改 `cust` 读矩阵；普通客户 create/get、四项字段维护仍走 `cust`（创始人 mng）；sourceOrderAt 仍只由导入写入。导入预览只返回 `backend--customer-import` 规定的最小投影，不能作为读取端点复用。本 change 不改该主规格，只登记此 follow-up。
- `openspec/specs/standard--frontend-visual-style/spec.md` 的「客户导入草稿首列图标不显示常驻小字」场景仍写「创始人在导入草稿」；sync/archive 时改为「管理员在管理端导入草稿」，并把 `test-plan.md` 中指向 `test/field/customers/customer_import_test.dart::首列X无小字但语义完整` 的 locator 更新为迁移后的 admin 测试。侧车同步同样处理。
- `openspec/specs/backend--admin-audit-log/spec.md` 的「客户批量导入一次终态审计」仍写「APP/Web 展示同一中文标签“客户批量导入”」；APP 入口移除后 sync/archive 应改为 Web 展示。其 `test-plan.md` 仍用 `CustomerImportMysqlTest` 的 founder 用例作映射，后端角色拆分后需核对并更新 locator/Coverage note，明确 fixture 与导入 actor 不同。
- 迁移后清理点：`backend--customer-import` 的 preview requirement 由「创始人只读导入预览」改为「管理员只读导入预览」，采用 REMOVED + ADDED（而非 RENAMED + MODIFIED），使 scenario 名可一并改为「管理员预览创建、更新、跳过和歧义」「预览结果不扩大客户读取权限」「非管理员预览拒绝」，sync 后主规格无「创始人」scenario 名残留。`openspec validate` 证实 MODIFIED requirement 不能改名 scenario（报「omits scenario(s) / adds scenarios not in current spec」），故用 REMOVED + ADDED 承载场景改名；`导入全有或全无` 仍用 MODIFIED（其两个 scenario 名不含「创始人」，仅 WHEN 改为管理员提交）。`客户名称与字段写入边界` 新增为 MODIFIED，只加「导入仅管理员是唯一例外、普通 cust 不变、preview 只返回最小投影」的限定，三个 scenario 名与主规格保持一致。
- 测试迁移与同步点（实现 task 处理，本计划只登记）：
  - `test/field/customers/customer_import_test.dart` 的导入用例迁至 `test/admin/customers/customer_import_test.dart`；`test/api_field/customer_api_repository_test.dart::customer import keeps omitted fields and explicit null distinct` 迁至 `test/api_admin/customer/customer_api_repository_test.dart` 并改测 `AdminCustomerImportRepository`。
  - `test/admin/shell/admin_nav_test.dart` 的「六个条目」改为「七个条目」（新增 `/customer-import`，顺序在 `home` 之后）；「四个基础条目」改为「五个基础项对四类非管理员职位恰为五条，管理员另含系统日志与任务历史共七项」（客户导入随工作区可见）。计划补断言：创始人/部门老总/团队长/员工四类非管理员的 `visibleItems` 恰为五个基础项 `home`、`customer-import`、`personnel`、`organization`、`goals`；管理员 `visibleItems` 含这五个基础项，并额外含 `audit`、`task-history`，共七项。不能只遍历 `visibleItems` 或用「五种职位都只有五条」概括管理员。`admin_routes_test.dart` 的业务路径数 7→8；`admin_shell_layout_test.dart` 当前名为「七条业务路由」但 expected 实际固定 6 条（缺 `task-history`），需改为「八条业务路由」并同时补齐 `taskHistory` 与 `customerImport`；`admin_page_bindings_test.dart`/`admin_deferred_routes_test.dart`/`shellTestBindings` 补客户导入绑定与 deferred loader。
  - 新增管理端导入页、直链、FORBIDDEN 与会话切换测试；测试中的 fake admitted session 只证明外壳/页面 UI 行为，生产准入由服务端 `Role.ADMIN` 证明，不得混写。
  - 新增后端 preview 白名单断言：管理员命中既有客户时，响应只含 `row`、`status`、`matchedCustomerId`、`existing` 的五个字段、`errors` 与 `summary`，不含完整客户、名称集合、联系人/电话/地址或可分页结果；不得通过 preview 实现列表/搜索/按 ID 任意读取。保留 `CustomerPermissionMysqlTest::fivePositionMatrixAndOrganizationIsolation` 证明 admin 普通读取仍为 `slf`、客户读矩阵未变。
  - `frontend--field-customer-list` 的 sidecar 在 sync 后删除五条导入 requirement 的旧映射；其现有 MODIFIED requirement「客户列表与创始人动作」的 Assertion scope 仍写「有导入」、Coverage note 仍写「把无导入改为有导入」，需改为「创始人无 Excel 导入、保留新建/资料维护」并删除已移除的五条导入映射，避免主 spec 删除导入后 sidecar 仍宣称「有导入，已实现」。新建 `frontend--admin-customer-import` sidecar 按本 change 的 test-plan 落入主规格映射。
  - `openspec/specs/backend--customer-import/test-plan.md` 的旧 requirement/scenario 名（「创始人只读导入预览」「创始人预览创建…」「非创始人预览拒绝」）需改为管理员语义；`CustomerImportHttpTest.founderPreviewsAndCommitsThroughHttp` 等旧测试名需按新测试名更新，并保留 founder 做普通客户 fixture/读回、管理员调导入的 Coverage note。
  - `openspec/specs/frontend--admin-shell/test-plan.md` 需新增本 change 的「导入入口可达」「管理员直达与非管理员回登录」「已准入会话的预览提交无权态」「管理端会话切换」四个 scenario 映射；同时把旧导航测试名「六个条目」「四个基础条目」与布局测试名/expected（6→8）同步更新，并写清四类非管理员五条、管理员七条。
