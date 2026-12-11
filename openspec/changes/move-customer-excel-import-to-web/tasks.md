# Tasks

## 1. 前置依赖与后端授权

- [ ] 1.1 确认前置 `change-customer-import-match-to-membership-note` 已合入：解析器以会员备注为名称源，会员名称/用户名称被忽略且不 fallback。若未合入，停止并报告依赖阻塞，不得以保留 APP 导入入口作为回退。验证：前置 change 的解析/映射测试通过，且本 change 的六列 fixture 使用会员备注（`frontend--admin-customer-import` / 管理端客户 Excel 导入入口与必需列 / 选择含六必需列的合法文件）。
- [ ] 1.2 修改 `CustomerImportService.preview` 与 `commit` 的授权：仅把两处 `permissions.requireEdit(actor)` 改为 `PermissionEvaluator.canEnterAdmin(actor.role())`，失败返回既有 FORBIDDEN；不改 `CustomerOperations`、客户列表/详情/搜索或普通客户 API，不授予管理员一般读取。验证：管理员预览/提交通过，创始人/员工/仅客户查看者 403，普通 `customers.create/get` 仍按 `cust` 矩阵，管理员客户读取仍为 `slf`（`backend--customer-import` / 管理员只读导入预览 / 非管理员预览拒绝；`CustomerPermissionMysqlTest::fivePositionMatrixAndOrganizationIsolation`）。
- [ ] 1.3 改造 `CustomerImportMysqlTest` 的角色拆分：保留 founder 调 `customers.create/get` 做 fixture/读回，另建 `Role.ADMIN` actor 调 `preview/commit`；覆盖 CREATE/UPDATE/SKIP/CONFLICT、到期日优先、空日期、歧义、既有类型/备注、新客户默认。验证：对应 MySQL 用例通过，且不把同一 actor 全量替换为管理员（`backend--customer-import` / 管理员只读导入预览 / 管理员预览创建、更新、跳过和歧义；`客户名称与字段写入边界` / 新客户默认与既有资料保留；`客户名称与字段写入边界` / 同名歧义与精确比较；`客户名称与字段写入边界` / 既有类型与备注主动编辑）。
- [ ] 1.4 改造提交与回滚用例：断言 created/updated/skipped 真实计数与跳过原因、逐行跳过、整单回滚；补齐字段非法、同名歧义、预览目标变化、DB 失败等失败类型或明确保留 Coverage note。验证：`CustomerImportMysqlTest::创建更新跳过摘要`、`任一行失败整单回滚` 通过且失败类型与 test-plan 一致（`backend--customer-import` / 导入全有或全无 / 创建、更新和跳过一次提交；任一失败整单回滚）。
- [ ] 1.5 改造 `CustomerImportHttpTest`：`founderPreviewsAndCommitsThroughHttp` 的导入请求改用管理员 token，保留 founder 普通客户写请求 `sourceOrderAt` 400 断言；新增/调整创始人、员工、仅客户查看者 403 与管理员成功、preview stale 409。验证：HTTP 用例通过，403 响应不含匹配/数量/草稿内容且不写客户/授权/对接/任务（`backend--customer-import` / 管理员只读导入预览 / 非管理员预览拒绝）。
- [ ] 1.6 收紧 preview 响应为导入最小投影并加白名单测试：顶层仅 `rows`/`summary`；行仅 `row/status/matchedCustomerId/existing/errors`；`existing` 仅 `customerType/notes/membershipExpiresOn/sourceOrderAt/updatedAt`；summary 仅四个计数。断言不返回完整客户、名称集合、联系人/电话/地址、授权/created 或可分页结果，且 preview 只能接收完整导入行、不能按名称任意查询。验证：管理员命中既有客户的 HTTP 白名单断言通过；同一管理员客户列表/详情仍按 `cust` 的 `slf`，`CustomerPermissionMysqlTest::fivePositionMatrixAndOrganizationIsolation` 继续通过（`backend--customer-import` / 管理员只读导入预览 / 预览结果不扩大客户读取权限）。

## 2. 解析器、导入网关与数据测试迁移

- [ ] 2.1 把 `customer_import.dart` 从 `lib/field/features/customer/` 迁至 `lib/admin/features/customer_import/`，保留六列、会员备注→客户名称、金额/日期/UTC 墙钟、同名判新与冲突折叠逻辑；不新增服务器上传或异步任务。验证：解析测试通过，APP 侧不再保留解析实现（`frontend--admin-customer-import` / 精确解析与客户固定映射 / 精确金额、空日期与墙钟）。
- [ ] 2.2 新增 `AdminCustomerImportRepository implements CustomerImportGateway`，经 `AdminApi.invoke` 调既有 preview/commit，保留“省略字段不落空、显式 notes:null 保留”；把 `customer_api_repository_test.dart::customer import keeps omitted fields and explicit null distinct` 迁至 `test/api_admin/customer/` 并改测该仓库。验证：仓库用例通过，preview 省略 notes/customerType 时不含键，commit 显式 null 保留（`frontend--admin-customer-import` / 预览提交与创建/更新/跳过恢复 / 创建、更新、跳过摘要）。
- [ ] 2.3 迁移并补齐解析测试：六必需列、忽略用户名称/会员名称/序号/收货人/地址、缺少必需列、重复会员备注、空表头、精确金额、空日期、UTC 墙钟、非法必需值、会员备注映射名称而非备注。验证：`test/admin/customers/customer_import_test.dart` 对应用例通过；重复“用户名称”不再被当作必需列覆盖（`frontend--admin-customer-import` / 管理端客户 Excel 导入入口与必需列 / 缺少必需业务列；`精确解析与客户固定映射` / 精确金额、空日期与墙钟；`精确解析与客户固定映射` / 非法必需值阻断了行；`精确解析与客户固定映射` / 会员备注映射名称而非备注）。
- [ ] 2.4 迁移并补齐同名判新测试：到期日优先、日期相同比 sourceOrderAt、空日期排前、整行字段胜出、同键冲突折叠、可编辑到期日解除、X 排除与恢复不回退、会员备注合组且会员名称无关。验证：对应解析/选择测试通过，空 sourceOrderAt 不在前端入参场景断言（`frontend--admin-customer-import` / 同名判新与行级冲突 / 到期日优先；`同名判新与行级冲突` / 同键不同内容与完全相同；`同名判新与行级冲突` / 会员备注合组与会员名称无关；`同名判新与行级冲突` / 默认 included 与 X 排除）。

## 3. 管理端导入页面

- [ ] 3.1 把 `CustomerImportPage` 迁至管理端工作区：删除 `Dialog.fullscreen`、页面 `AppBar` 返回按钮和 `onImported` 刷新回调；标题为「客户导入」，首屏显示「选择 Excel」并由用户点击后打开文件选择器；保留固定表头、4 logical px、字号 14、横纵滚动。验证：页面路由内渲染标题和首屏动作，不出现全屏对话框；真实浏览器视觉验收记录固定表头、密度与滚动（`frontend--admin-shell` / 管理端导航提供客户导入入口与直接路由授权 / 导入入口可达）。
- [ ] 3.2 接入 5 MiB 限制、只读第一个工作表和六列草稿展示；实现客户名称取会员备注、客户备注独立、新客户默认普通/null、既有类型/备注回填、单元格原地编辑、下单时间只读、无会员名称/联系方式/地址列。既有资料只用 preview 的 `existing` 投影，判新/提交只用 `membershipExpiresOn`/`sourceOrderAt`/`matchedCustomerId`/`updatedAt`，不调用客户列表/详情/搜索。验证：`导入文件限制5MiB与只读首工作表`、`草稿字段默认与单元格编辑`、`单元格编辑只改本行不影响其他行`、`下单时间只读且无会员名称列`、`会员备注不落入客户备注列`、`草稿只消费预览投影不读取客户` 用例通过（`frontend--admin-customer-import` / 紧凑草稿与客户匹配状态 / 单元格编辑与默认值；会员备注不落入客户备注列；草稿只使用预览投影）。
- [ ] 3.3 实现首列 X、匹配行色和排除提示：只有点击 X 才排除，恢复保留原较新行；唯一匹配浅绿、未匹配无底色；不出现会员三色、绑定图标或序号。验证：`X图标与客户匹配行色`、`默认included与X排除`、`首列X无小字但语义完整`、`无会员三色与绑定图标` 用例通过（`frontend--admin-customer-import` / 紧凑草稿与客户匹配状态 / X 图标与客户匹配行色；同名判新与行级冲突 / 默认 included 与 X 排除）。
- [ ] 3.4 接入 preview/commit：预览显示逐行状态和错误，提交发送 preview 结果；成功后清空草稿且不刷新客户列表；失败保留草稿、已排除行、X 状态与行错误，不显示部分成功。验证：两个摘要测试都断言清空草稿/不刷新，`提交失败保留已排除行与X状态` 通过（`frontend--admin-customer-import` / 预览提交与创建/更新/跳过恢复 / 创建、更新、跳过摘要；冲突或失败保留）。
- [ ] 3.5 实现管理端会话与 FORBIDDEN：页面订阅 `AdminSessionScope`，按 userId/准入状态/职位重建代际；切换用户或退出准入时清空 rows、preview、matches、edits、excluded、rejected、result 并丢弃迟到 picker/preview/commit；业务 `AppFailure.forbidden` 清空上述状态并显示无权态，不调用 `reportAdmissionDenied`。验证：`预览提交FORBIDDEN清空草稿与匹配`、`管理端会话切换清空草稿与迟到结果`、`客户导入FORBIDDEN不触发退出管理端` 通过（`frontend--admin-shell` / 管理端导航提供客户导入入口与直接路由授权 / 已准入会话的预览提交无权态；管理端会话切换）。

## 4. 管理端路由、导航、绑定与依赖

- [ ] 4.1 在 `AdminRoutes` 注册 `customerImport = '/customer-import'`，在 `businessPaths`/`capabilities` 注册；在 `AdminNav` 的「概览」分组首页之后加入「客户导入」；在 `AdminPageBindings` 增加 deferred 页面绑定，`AdminPageDependencies` 增加可选 `customerImport` 默认不可用实现，并在 `AdminBackendDependencies` 注入真实仓库。验证：`AdminPageBindings.production` 覆盖该路径，既有测试构造无需补依赖参数（`frontend--admin-shell` / 管理端导航提供客户导入入口与直接路由授权 / 导入入口可达）。
- [ ] 4.2 更新管理端框架测试：七条目顺序为 `home`、`customer-import`、`personnel`、`organization`、`goals`、`audit`、`task-history`；四类非管理员 `visibleItems` 恰为五个基础项，管理员为五基础项加 `audit`/`task-history` 共七项；概览分组成员、导航高亮和页面跳转更新。验证：`admin_nav_test`、`admin_routes_test` 业务路径数 8、`admin_shell_layout_test` expected 补齐 `taskHistory` 和 `customerImport`（`frontend--admin-shell` / 管理端导航提供客户导入入口与直接路由授权 / 导入入口可达）。
- [ ] 4.3 补直达与准入测试：管理员直达 `/customer-import` 进入页面，未准入/非管理员回登录页；管理端已有准入测试仍生效；不新增第二套角色拦截。验证：`admin_routes_test` 直链用例、`admin_admission_test` 准入拒绝用例通过（`frontend--admin-shell` / 管理端导航提供客户导入入口与直接路由授权 / 管理员直达与非管理员回登录）。

## 5. APP 入口与实现移除

- [ ] 5.1 删除 APP 客户列表「导入」入口、`CustomerDirectoryRoute` 导入路由、导入页/网关/解析实现及相关测试；APP 客户列表只保留新建客户与资料维护，不保留导入占位或回退入口。验证：APP 侧无导入入口/路由/实现引用，导入能力只在 `lib/admin`（`frontend--field-customer-list` / 客户列表与创始人动作 / 创始人与管理员看到不同集合）。
- [ ] 5.2 更新客户列表测试：创始人仍有新建/资料维护但无 Excel 导入、无会员目录；管理员仅关联客户且无写入口；列表失败分页/搜索保持原行为。验证：`创始人新建与管理员只读`、`列表失败分页与搜索` 通过（`frontend--field-customer-list` / 客户列表与创始人动作 / 创始人与管理员看到不同集合；列表失败分页与搜索）。

## 6. 集成与交付验证

- [ ] 6.1 运行受影响前端测试（管理端导入、管理端外壳、客户列表）与后端导入/客户权限测试，确认管理员唯一导入、preview 返回白名单最小投影、管理员无客户一般读取扩大、普通客户 `cust` 读矩阵不变、APP 无导入入口。验证：测试实际通过，不把 test-plan 的 `[ ]`/`[X]` 当运行结果（覆盖两个 capability 的导入场景及 `frontend--field-customer-list` 移除场景）。
- [ ] 6.2 运行 `openspec validate move-customer-excel-import-to-web --strict --no-interactive`，并检查 `git diff --check`。验证：strict validate 通过，无空白错误；不提交、不归档。
- [ ] 6.3 在真实浏览器完成导入页视觉与文件验收：固定表头、4 logical px、字号 14、横纵滚动、5 MiB 上限、只读第一个工作表，记录截图供用户审核。验证：用户审核通过前不提交/归档（`frontend--admin-customer-import` / 紧凑草稿与客户匹配状态 / 单元格编辑与默认值；X 图标与客户匹配行色）。

## Workflow follow-up

- 本修订版计划完成后，须由 Codex 以全新上下文重新 review；`review.md` 只由 reviewer 更新，DSH 不编辑。未取得修订版 APPROVE 前不得 apply、提交或归档。
- apply 完成后使用官方 `openspec-verify-change` 验证；不使用 anvil verify 工件。
- 官方 sync 成功后按 `anvil-test-plan` 更新受影响 sidecar，并按 design 的 Task Follow-up 更新主规格 Purpose、`standard--frontend-visual-style`、`backend--admin-audit-log` 及 `backend--customer` 的导入例外描述。
- 用户截图/视觉审核通过后再进行提交与归档；未获授权不提交。
