# Test Plan

<!-- Mapping only. Each concrete test/check locator has its own nested checkbox:
     [X] mapping confirmed valid (existing test/check + assertions); [ ] pending or unconfirmed.
     This is not execution/pass/fail and not automatic full-scenario coverage. -->

## frontend--admin-customer-import

### Requirement: 管理端客户 Excel 导入入口与必需列

#### Scenario: 选择含六必需列的合法文件

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::六必需列忽略无关列`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::导入页首屏选择Excel并生成草稿`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::导入文件限制5MiB与只读首工作表`
- Assertion scope: 解析用例以会员备注为名称源，断言六列 source、errors 为空，并接受序号/会员名称/用户名称/收货人/地址等列缺失或非法；页面用例断言首屏有「选择 Excel」、点击后生成草稿并显示源行号和正确六列字段值，未预览/提交；文件限制用例断言超过 5 MiB 拒绝、只读第一个工作表。
- Coverage note: 三个 locator 均未创建；计划由 `test/field/customers/customer_import_test.dart` 改造搬迁，当前 field 版仍以「用户名称」为名称源。APP 的 `独立导入入口与本地草稿` 测的是已移除的 APP 入口，不映射到此。入口可见性、直达路由与管理员准入由 `frontend--admin-shell` 的导航/直达测试证明，不由本场景证明。5 MiB/首工作表只有计划用例，未创建；紧凑草稿的固定表头、4 logical px、字号 14、横纵滚动和密度视觉由真实浏览器视觉验收，现有与计划自动化测试不对像素级视觉作完成声明。

#### Scenario: 缺少必需业务列

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::缺少必需列不生成草稿`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::重复必需列不生成草稿`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::空表头不生成草稿`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::缺少必需列显示错误且重选失败保留草稿`
- Assertion scope: 现有解析用例断言缺列抛 `FormatException`，并断言重复当前 fixture 中的「用户名称」列抛错；计划新增用例断言重复必需列「会员备注」抛 `FormatException`，另一新增用例断言空表头抛 `FormatException`；widget 用例断言可恢复错误、不生成草稿、不预览/提交，重选失败保留旧草稿。
- Coverage note: 现有 `缺少必需列不生成草稿` 的重复列是「用户名称」——新方案中该列应被忽略，不能作为重复必需列覆盖；`重复必需列不生成草稿`（重复会员备注）与 `空表头不生成草稿` 均为新增解析用例，未创建；widget 用例未创建，不能据此声称 UI 错误提示或旧草稿保留已覆盖。若要保留现有重复测试，需把 fixture 改为重复「会员备注」，不能把重复「用户名称」继续当作必需列校验。

### Requirement: 精确解析与客户固定映射

#### Scenario: 精确金额、空日期与墙钟

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::精确金额空日期与UTC墙钟`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::精确金额空日期显示与只读下单时间`
- Assertion scope: 解析用例断言金额原文 `123456789.10`、空到期日为 null、Asia/Shanghai 墙钟转 UTC 毫秒；widget 用例断言空日期显示未知并排在有效日期前、下单时间只读。
- Coverage note: 现有解析用例不断言会员备注/客户名称映射，也不断言草稿显示顺序或只读；widget 用例未创建。名称映射只在「会员备注映射名称而非备注」场景断言，不在此处冒充。

#### Scenario: 非法必需值阻断了行

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::非法必需值阻断行`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::会员备注纯空白超长不回退`
- Assertion scope: 搬迁后的解析用例以会员备注为名称源，断言会员备注空串、非法到期日、负/超 2 位小数金额、非整数次数、非法下单时间时六列均有 error key；新增用例断言纯空白、超 128 码点报错且不回退到会员名称/用户名称。
- Coverage note: 当前 field 版解析仍以「用户名称」为名称源；搬迁后只检查 error key 集合，未断言错误文案、不可提交、不取整/四舍五入/转 0/猜时区；新增用例未创建。

#### Scenario: 会员备注映射名称而非备注

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::会员备注映射名称而非备注`
- Assertion scope: 客户名称取会员备注「张三」；会员名称/用户名称不参与映射或匹配；新客户 notes 为空、既有客户 notes 取 preview 回填值，不写源会员备注。
- Coverage note: 计划测试未创建，依赖 `change-customer-import-match-to-membership-note` 的解析语义先合入；本 change 只搬迁该断言。

### Requirement: 同名判新与行级冲突

#### Scenario: 到期日优先

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::同名到期日优先`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::空到期日排前且整行字段胜出`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::到期日相同比较下单时间与整行字段`
- Assertion scope: 现有用例只断言较晚到期日的行进入 `winners`；新增用例分别断言空到期日排在有效日期前、日期相同时较晚 sourceOrderAt 胜出，以及胜出行全部客户字段，而非拼接两行。
- Coverage note: 现有 `同名到期日优先` 只断言 winner，不断言空日期、日期相同比较、整行字段或冲突/排除路径；两个新增用例未创建。

#### Scenario: 同键不同内容与完全相同

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::同键冲突与完全相同折叠`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::同键冲突排除后仅发送保留行`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::同键冲突编辑到期日解除`
- Assertion scope: 现有折叠/冲突用例断言完全相同折叠为一行、不同金额产生冲突且不静默选择；排除用例断言冲突时预览禁用、X 排除一行后仅发送保留行；新增用例断言编辑到期日可解除冲突并重新预览。
- Coverage note: 排除用例只到 preview，不提交；现有用例不断言「提示编辑日期或排除」的 UI 文案；编辑日期用例未创建。该场景的排除路径已由 `同键冲突排除后仅发送保留行` 承接，日期编辑仍是缺口。

#### Scenario: 会员备注合组与会员名称无关

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::会员备注相同会员名称不同合组`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::会员名称相同会员备注不同分开`
- Assertion scope: 会员备注相同而会员名称/用户名称不同时按客户名称合组并选新或冲突；会员名称相同而会员备注不同时分成不同组，不因会员名称相同而合并；均不使用会员名称/用户名称去重。
- Coverage note: 两个计划用例未创建，依赖匹配 change 的六列 fixture；现有测试没有会员名称/用户名称参与去重的断言。

#### Scenario: 默认 included 与 X 排除

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::默认included与X排除`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::排除最新行不回退，恢复后仅发送最新行`
- Assertion scope: 默认 included、只有点击 X 才排除；排除较新行后预览只发剩余行，恢复后重新包含原较新行并提交最新行，不回退到较早行。
- Coverage note: 两个用例未创建（计划从 field 搬迁）；断言范围已覆盖默认 included、X 排除和恢复不回退。

### Requirement: 紧凑草稿与客户匹配状态

#### Scenario: 单元格编辑与默认值

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::草稿字段默认与单元格编辑`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::回填资料不受其他格编辑影响且需要重新预览`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::单元格编辑只改本行不影响其他行`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::下单时间只读且无会员名称列`
- Assertion scope: 默认类型普通/备注空、既有类型/备注回填、无联系方式/地址列；编辑金额后同一行类型/备注不变且确认按钮禁用；新增用例断言只改当前行、另一行值不变，以及下单时间只读、无会员名称列。
- Coverage note: 现有两个用例只覆盖默认/回填和同一行其他字段不变；未断言另一行不变、下单时间只读或无会员名称列，两个新增用例未创建。

#### Scenario: 会员备注不落入客户备注列

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::会员备注不落入客户备注列`
- Assertion scope: 新客户客户名称列显示「张三」、备注列为空；既有客户备注列显示 preview 回填值，不显示源会员备注。
- Coverage note: 计划测试未创建，依赖匹配 change 的解析语义。

#### Scenario: 草稿只使用预览投影

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_page_test.dart::草稿只消费预览投影不读取客户`
- Assertion scope: 注入只返回 `customerType`/`notes`/`membershipExpiresOn`/`sourceOrderAt`/`updatedAt` 的 preview 投影和会记录调用的客户读取 fake；断言草稿只按该投影回填，提交只带由 `matchedCustomerId`/`updatedAt` 派生的 `expectedCustomerId`/`expectedCustomerUpdatedAt`，页面没有调用客户列表/详情/搜索，且不显示投影之外的客户资料。
- Coverage note: 计划测试未创建；现有页面测试使用 field gateway，没有管理端客户读取依赖可注入，不能据此声称无读取已覆盖。

#### Scenario: X 图标与客户匹配行色

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::X图标与客户匹配行色`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::默认included与X排除`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::首列X无小字但语义完整`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::无会员三色与绑定图标`
- Assertion scope: 唯一匹配行浅绿、未匹配无特殊底色；首列只有 X、4px、无可见小字、tooltip/语义与命中≥28；排除行有可见文字提示；新增用例断言不出现会员三色、绑定图标或序号。
- Coverage note: 现有三个用例未断言「无会员三色/绑定图标」，新增用例未创建；现有测试只覆盖匹配/未匹配行色和 X 图标语义，不能据此声称会员三色/绑定范围已覆盖。

### Requirement: 预览提交与创建/更新/跳过恢复

#### Scenario: 创建、更新、跳过摘要

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::创建更新跳过摘要`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::混合导入摘要与两条跳过原因`
  - [ ] `pandora_actions/test/api_admin/customer/customer_api_repository_test.dart::customer import keeps omitted fields and explicit null distinct`
- Assertion scope: 两个摘要用例断言 created/updated/skipped 文案与 OLDER/UNCHANGED 跳过原因；改造后还断言成功后草稿、文件名、预览/匹配状态清空且不触发客户列表刷新；仓库用例断言 preview 省略 notes/customerType，commit 发送 `notes: null` 与 expectedCustomerId。
- Coverage note: 当前 `创建更新跳过摘要` 仍断言 `onImported` 触发刷新，与本 change 相反；它和 `混合导入摘要与两条跳过原因` 都未断言清空草稿，需同时修改。仓库用例当前位于 `test/api_field/customer_api_repository_test.dart` 且测 field repository，需迁至 `test/api_admin/customer/` 并改测 `AdminCustomerImportRepository`。以上均未完成。

#### Scenario: 冲突或失败保留

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::确认失败保留草稿和行错误`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::提交失败保留已排除行与X状态`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::冲突失败保留与迟到隔离`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::管理端会话切换清空草稿与迟到结果`
- Assertion scope: `确认失败保留草稿和行错误` 断言提交失败后草稿行与行错误保留、确认按钮禁用、预览可重试；新增 `提交失败保留已排除行与X状态` 断言已有 X 排除行在失败后仍排除；`冲突失败保留与迟到隔离` 断言页面关闭后的迟到 preview/commit 结果不显示、不抛错；管理端会话切换用例断言旧用户草稿/匹配/编辑/排除被清空，迟到结果不显示给新用户。
- Coverage note: 现有 `确认失败保留草稿和行错误` 没有排除行，不能证明「X 状态保留」；新增 `提交失败保留已排除行与X状态` 未创建。现有两个用例也不证明服务端未写部分客户，且不覆盖管理端会话切换。服务端整单回滚由 `backend--customer-import` 的用例承接；`独立导入入口与本地草稿` 属已移除的 APP 入口，不映射到此。

## frontend--field-customer-list

### Requirement: 客户列表与创始人动作

#### Scenario: 创始人与管理员看到不同集合

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_list_page_test.dart::创始人新建与管理员只读`
- Assertion scope: 创始人列全量且有新建/资料维护，无会员目录、无 Excel 导入；管理员仅关联客户、无写入口。
- Coverage note: 计划修改既有同一测试，把原「有导入」断言改为「无导入」；不新增相反断言的新测试。未修改前不确认。

#### Scenario: 列表失败分页与搜索

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_list_page_test.dart::列表失败分页与搜索`
- Assertion scope: 搜索翻页失败保留已加载内容和搜索条件，显示重试；total 以服务端响应为准。
- Coverage note: 沿用既有测试，导入迁出不应改变该行为；未执行验证。

## frontend--admin-shell

### Requirement: 管理端导航提供客户导入入口与直接路由授权

#### Scenario: 导入入口可达

- Test/check:
  - [ ] `pandora_actions/test/admin/shell/admin_nav_test.dart::七个条目包含客户导入与任务历史入口，顺序与路径固定`
  - [ ] `pandora_actions/test/admin/shell/admin_nav_test.dart::五个基础项对四类非管理员职位恰为五条，管理员另含系统日志与任务历史共七项`
  - [ ] `pandora_actions/test/admin/shell/admin_nav_test.dart::每个分组对应一条业务闭环而不是页面类型`
  - [ ] `pandora_actions/test/admin/shell/admin_nav_test.dart::客户导入入口可进入页面`
  - [ ] `pandora_actions/test/admin/shell/admin_page_bindings_test.dart::production 绑定覆盖全部业务路径`
  - [ ] `pandora_actions/test/admin/shell/admin_shell_layout_test.dart::八条业务路由都渲染在同一个外壳里`
- Assertion scope: 导航顺序与路径包含 `customer-import`，位于 `home` 之后、「概览」分组；计划补断言四类非管理员职位（创始人/部门老总/团队长/员工）的 `visibleItems` 恰为五个基础项 `home`、`customer-import`、`personnel`、`organization`、`goals`；管理员 `visibleItems` 含这五个基础项，并额外含 `audit`、`task-history`，共七项；系统日志与任务历史仍仅管理员可见；点击入口进入标题为「客户导入」的页面；生产绑定包含该路径，外壳渲染该路由。
- Coverage note: 现有导航测试固定六条目、概览只有 `home`，基础条目测试名仍是「四个」；`admin_shell_layout_test` 名为「七条业务路由」但 expected 实际固定 6 条（缺 `task-history`），更新为 8 条时需同时补齐 `taskHistory` 与新增 `customerImport`，不能只改名。现有 `visibleItems` 测试只逐项断言可见条目存在，没有断言四类非管理员的五个基础项集合，也没有断言管理员为五基础项加 `audit`/`task-history` 的七项集合，计划补具体 id/数量断言。「客户导入入口可进入页面」为新增测试，未创建。`production 绑定覆盖全部业务路径` 只断言绑定非空，不断言页面内容。以上均未完成。

#### Scenario: 管理员直达与非管理员回登录

- Test/check:
  - [ ] `pandora_actions/test/admin/shell/admin_routes_test.dart::客户导入直达在准入后进入且未准入回登录页`
  - [ ] `pandora_actions/test/admin/shell/admin_admission_test.dart::服务端明确拒绝准入后清除管理端登录态并返回登录页`
  - [ ] `pandora_actions/test/admin/shell/admin_routes_test.dart::管理端路由不含员工端路径`
- Assertion scope: 新增直链用例分别断言已准入管理员直达 `AdminRoutes.customerImport`（`/customer-import`）进入导入页，未准入访问回登录页；既有准入拒绝用例断言管理端会话被清、回登录页；路由用例断言业务路径数更新为 8 且包含 `AdminRoutes.customerImport`。
- Coverage note: 现有准入拒绝用例使用人员路由，不是客户导入直链；直链用例未创建；路由长度用例当前断言 7，需改 8。`admittedSession()` 为测试替身，只证明 UI 行为，生产非管理员准入由服务端 `Role.ADMIN` 判定，不能把该替身当生产准入证据。

#### Scenario: 已准入会话的预览提交无权态

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_page_test.dart::预览提交FORBIDDEN清空草稿与匹配`
  - [ ] `pandora_actions/test/admin/shell/admin_admission_test.dart::客户导入FORBIDDEN不触发退出管理端`
- Assertion scope: 页面用例注入 `AppFailure.forbidden` 后断言显示无权态，`_rows`、匹配、预览、编辑、排除、结果均清空，不显示客户名称/数量/摘要；管理端用例断言不调用 `reportAdmissionDenied`、不清管理端会话、不跳登录页。
- Coverage note: 两个用例均未创建；现有 `普通业务权限不足不触发退出管理端` 只断言初始状态，没有模拟 `FORBIDDEN`，不能作为本场景证据。失败审计允许由后端记录，不属于页面数据。

#### Scenario: 管理端会话切换

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_page_test.dart::管理端会话切换清空草稿与迟到结果`
- Assertion scope: 打开草稿后切换管理端 principal/userId 或退出准入，页面清空行、匹配、预览、编辑、排除与结果；旧 preview/commit 迟到结果不显示给新用户。
- Coverage note: 计划测试未创建；现有 `positionChangeDoesNotClearAdminSession` 只验证外壳会话事实，不验证导入页草稿清理，不能替代本用例。

## backend--customer-import

### Requirement: 管理员只读导入预览

#### Scenario: 管理员预览创建、更新、跳过和歧义

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::同名歧义与二进制精确比较`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::existingTypeAndNotesApplyOnlyWhenEdited`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::到期日优先且整行更新`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::管理员预览与提交通过`
- Assertion scope: MySQL 用例断言 CREATE/UPDATE 状态、提交前不创建客户、无 CUSTOMER_IMPORT 成功审计、重复同名返回 CONFLICT；`到期日优先且整行更新` 断言较早到期日的行返回 SKIP、同日期更晚 sourceOrderAt 的行返回 UPDATE；HTTP 用例断言管理员 preview/commit 成功和重复提交 `IMPORT_PREVIEW_STALE`。
- Coverage note: 现有 MySQL 用例用同一 founder 既做 `customers.create/get` fixture/读回又调 preview/commit，必须改为 founder 做普通客户、`Role.ADMIN` 调导入；HTTP 用例当前名为 `founderPreviewsAndCommitsThroughHttp`，需改为管理员导入并保留 founder 普通客户 `sourceOrderAt` 400 断言。现有用例未逐项断言 preview 的逐行 errors、既有类型/备注回填、全部既有键/updatedAt、授权/对接/任务表未变化，这些仍是覆盖缺口。

#### Scenario: 预览结果不扩大客户读取权限

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::预览只返回导入白名单字段且不扩大读取`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::fivePositionMatrixAndOrganizationIsolation`
- Assertion scope: HTTP 用例让管理员 preview 命中唯一既有客户，逐项断言 `rows[]` 仅 `row/status/matchedCustomerId/existing/errors`，`existing` 仅 `customerType/notes/membershipExpiresOn/sourceOrderAt/updatedAt`，顶层仅 `rows`/`summary`；断言响应不含完整客户、名称集合、联系人/电话/地址、授权/created 或可分页结果。再用同一管理员调用客户列表/详情，断言仍按 `cust` 的 `slf` 只返回本人关联客户，而非导入命中客户；不用 preview 替代列表/详情/搜索。矩阵用例继续断言 founder=mng、admin=slf/stp，读矩阵未因导入改变。
- Coverage note: 白名单 HTTP 用例未创建；现有 `管理员预览与提交通过` 只断言 status=CREATE 和 created=1，不能证明字段最小集或无读取扩大。`fivePositionMatrixAndOrganizationIsolation` 已存在且不调用导入，只能证明普通读取矩阵未变，不能替代白名单断言。

#### Scenario: 非管理员预览拒绝

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::非管理员预览与提交403`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::管理员预览与提交通过`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::fivePositionMatrixAndOrganizationIsolation`
- Assertion scope: 计划改造后的 HTTP 用例断言创始人/员工/仅客户查看者 preview 与 commit 均 403，管理员通过；客户权限矩阵用例断言 cust founder=mng、admin=slf/stp，不因导入管理员准入而变。
- Coverage note: 现有 403 用例只覆盖员工且只断言状态码；创始人、仅客户查看者、响应体不含匹配/数量/草稿内容、无客户/授权/对接/任务写入均未断言。失败审计按既有规则可以记录，不在禁止写入之列。客户矩阵用例不调用导入接口，只证明矩阵本身未变。

### Requirement: 客户名称与字段写入边界

#### Scenario: 新客户默认与既有资料保留

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::新客户默认与既有联系方式保留`
- Assertion scope: 新客户以正常服务端 ID 创建，类型普通、备注/联系方式/地址为空；既有客户未编辑时联系方式、电话、地址、备注、类型保留。
- Coverage note: 该用例计划保留 founder 做 `customers.create/get`，另用管理员调 preview/commit；当前尚未拆分角色。测试行只构造名称/日期/金额/次数，未实际发送无关源列，故「无关源列不导致行拒绝」未被该用例证明。

#### Scenario: 同名歧义与精确比较

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::同名歧义与二进制精确比较`
- Assertion scope: trim 后完全同名、大小写不同的名称按不同客户匹配；多个完全同名客户返回 CONFLICT。
- Coverage note: 用例未覆盖重音字符差异，不能据此声称「大小写/重音均精确区分」；也未断言「客户名称无唯一约束」或歧义行不改 ID。计划角色拆分同上，未完成。

#### Scenario: 既有类型与备注主动编辑

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::existingTypeAndNotesApplyOnlyWhenEdited`
- Assertion scope: 显式 notes=null 后最终库内类型为 ENTERPRISE、notes 为 null；随后空到期日的较旧行返回 SKIP。
- Coverage note: 用例未回读首次未编辑类型/备注时是否保留旧值，也未断言主动写入新备注（只覆盖 notes=null 清空）；未逐项断言联系方式/电话/地址在编辑情况下保持原值。SKIP 已有断言。计划角色拆分同上，未完成。

### Requirement: 导入全有或全无

#### Scenario: 创建、更新和跳过一次提交

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::到期日优先且整行更新`
- Assertion scope: 同一事务创建新客户、整行更新较新客户、跳过较旧客户；created/updated/skipped 计数与库值一致；重复提交时两条 UNCHANGED 原因；`到期日优先且整行更新` 断言较早到期日行 SKIP、同日期更晚 sourceOrderAt 行 UPDATE 且整行字段写入。
- Coverage note: 现有用例只断言 skippedRows 的 reason，不断言逐行 row/name 与原跳过行一一对应；也未断言跳过行的 sourceOrderAt 不被改写。计划保留 founder 做 fixture/读回、管理员调导入，未完成。

#### Scenario: 任一失败整单回滚

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::任一行失败整单回滚`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::管理员预览与提交通过`
- Assertion scope: MySQL 用例断言同键不同内容返回 400 并定位 `rows.3.name`，新客户未创建，成功/失败审计计数；HTTP 用例断言 preview 过期后提交返回 409 `IMPORT_PREVIEW_STALE` 并定位行。
- Coverage note: 「任一行失败整单回滚」只构造同键冲突，未覆盖字段非法、同名歧义、预览目标变化、数据库失败；也未断言已有客户更新被回滚（该用例只有新客户写入）。HTTP 用例只覆盖 preview stale 一类。上述失败类型仍是覆盖缺口，不能由前端错误/冲突测试替代。页面错误或冲突只能证明页面保留草稿、不显示部分成功，不能证明服务端整单回滚；服务端回滚只由本组 MySQL/HTTP 用例承接。
