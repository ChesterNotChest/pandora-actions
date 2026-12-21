# Test Plan

## backend--customer

### Requirement: 客户基础字段与类型

#### Scenario: 客户类型往返

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::customerTypeRoundTrip
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerFoundationMysqlTest.java::customerTypeRoundTrip
- Assertion scope: 创始人创建企业客户和个人客户后读取，分别准确返回 `ENTERPRISE` 和 `PERSONAL`，名称、合法可选字段和 trim 后手机号准确；不出现客户表会员 id 或资格缓存列。
- Coverage note: 既有用例仍断言 `CustomerType.ORDINARY` 与“普通”，需随 `PERSONAL`/“个人”更新，尚未改写确认。

#### Scenario: 字段边界与整单拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::fieldBoundariesRejectWholeRequest
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::strictShapeAndUnknownFields
- Assertion scope: 名称 128 码点与 11 位合法手机号接受；类型为空、`ORDINARY` 或其它非法枚举报 `VALIDATION_FAILED` 并定位 `customerType`，整单其它字段不写入，且没有旧值兼容映射。

### Requirement: 可见目录分页与分组位置

#### Scenario: 可见范围与名称匹配

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::scopesDirectoryToVisibleNames
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::rejectsDirectoryWithoutViewPermission
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::excludesRevokedCustomersFromSections
- Assertion scope: 只返回当前可见且名称匹配的客户；分组和总数不包含隐藏客户，未授权字段缺席，无会员信息仍可见基本资料；无客户查看权调用目录返回 `FORBIDDEN` 且不返回 items/sections/total。核对创始人与仅关联部分客户管理员的 items、sections、total 与字段投影。
- Coverage note: 既有隔离 MySQL 用例源码需随响应类型与筛选参数更新，本机未执行确认；`rejectsDirectoryWithoutViewPermission` 为计划新增拒绝用例，尚未创建确认。

#### Scenario: 全局位置与分页边界

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::returnsGlobalOffsetsAndValidatesPaging
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::matchesPageRowsToSectionOffsets
- Assertion scope: 非空组给出从 0 开始的首条全局位置和数量，各页分组信息一致，分页 total 等于组数量之和；空结果无分组；默认第 0 页每页 20，非法页码/页大小返回参数错误，原列表契约不变。
- Coverage note: 既有隔离 MySQL 用例源码需复核新增可选筛选不影响无筛选旧断言，本机未执行确认。

#### Scenario: 客户类型筛选与权限关键词同源

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::filtersDirectoryByTypeWithinVisibleScope
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::filtersSectionsAndPagesByCustomerType
- Assertion scope: 分别以 `customerType=PERSONAL`、`ENTERPRISE`、省略和关键词查询创始人及仅关联部分客户的管理员：只返回可见、名称匹配且类型符合的记录；sections 的 count/firstOffset 与 result.total 之和一致，关键词与类型 AND；隐藏客户及未授权字段不出现，省略返回全部；非法类型返回 `VALIDATION_FAILED` 且不读取数据。
- Coverage note: 计划新增 HTTP/MySQL 用例，尚未创建确认。

### Requirement: 客户类型旧值单向硬迁移

#### Scenario: 存量旧值硬迁移与约束

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPersonalTypeMigrationMysqlTest.java::migratesOrdinaryToPersonalAndEnforcesConstraint
- Assertion scope: 用真实 Flyway 从含 `ORDINARY`/`ENTERPRISE` 客户、目录键、授权关系及 `updated_at` 的旧库升级到新版本并再次执行迁移：所有旧值改为 `PERSONAL`、无 `ORDINARY` 残留；客户 ID、业务字段、授权、目录键和 `updated_at` 不变；数据库 CHECK 拒绝 `ORDINARY`、接受 `ENTERPRISE`/`PERSONAL`；目标迁移只成功执行一次，无备份表/备份值或回退路径。
- Coverage note: 计划新增迁移用例，尚未创建确认。

#### Scenario: 旧字面量写入拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::rejectsOrdinaryCustomerType
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPersonalTypeMigrationMysqlTest.java::rejectsLegacyOrdinaryAtDatabaseAndApi
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::rejectsOrdinaryAtExistingDtoBinding
- Assertion scope: 普通创建/编辑提交 `ORDINARY` 返回 `VALIDATION_FAILED` 并定位 `customerType`；导入请求提交 `ORDINARY` 沿用现有 DTO/Jackson 请求体绑定失败返回 `VALIDATION_FAILED` 并定位 `body`（无逐行解析/无 `rows.<行号>.customerType`）；直接 SQL 提交 `ORDINARY` 被 CHECK 拒绝；均不产生兼容读取或双写，目标记录与关联不变。
- Coverage note: 计划新增/改写用例，尚未创建确认。

## backend--customer-import

### Requirement: 客户名称与字段写入边界

#### Scenario: 新客户默认与既有资料保留

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::新客户默认与既有联系方式保留
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::管理员预览与提交通过
- Assertion scope: 新客户导入以正常 ID 创建，类型为 `PERSONAL`（个人），备注/联系方式/地址为空；既有客户类型/联系方式/地址/备注在未主动编辑时保留；无关源列不导致行拒绝。
- Coverage note: 既有用例断言 `CustomerType.ORDINARY`，需改为 `PERSONAL` 后确认，尚未改写。

#### Scenario: 同名歧义与精确比较

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::同名歧义与二进制精确比较
- Assertion scope: 库内同名但大小写/重音不同的客户按精确规则区分；多个完全同名客户返回逐行歧义，不选择、不合并、不改 ID。
- Coverage note: 既有隔离 MySQL 用例需随类型夹具更新后复核，尚未运行确认。

#### Scenario: 既有类型与备注主动编辑

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::existingTypeAndNotesApplyOnlyWhenEdited
- Assertion scope: 较新同名客户行未编辑类型/备注时请求省略并保留旧值；主动改为企业或清空备注时仅写入选定新值与备注；联系方式、电话和地址保持原值，类型只接受 `PERSONAL`/`ENTERPRISE`。
- Coverage note: 既有用例需更新旧类型夹具并补充新类型断言，尚未改写确认。

#### Scenario: 旧类型字面量沿用现有请求体拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::rejectsOrdinaryAtExistingDtoBinding
- Assertion scope: 对预览与提交接口发送含 `customerType=ORDINARY` 的请求，在进入导入服务前由现有 DTO/Jackson 枚举绑定失败返回 HTTP 400 `VALIDATION_FAILED` 且 `error.fields.body` 存在；响应不返回逐行 rows/summary，不创建或更新任何客户，不实现 `rows.<行号>.customerType` 或逐行解析，不兼容或双写旧值。
- Coverage note: 计划新增 HTTP 用例，尚未创建确认；验证沿用既有 `GlobalExceptionHandler.handleUnreadable` 映射而不是新增解析机制。

## frontend--admin-customer-import

### Requirement: 紧凑草稿与客户匹配状态

#### Scenario: 单元格编辑与默认值

- Test/check:
  - [ ] pandora_actions/test/admin/customers/customer_import_test.dart::草稿字段默认与单元格编辑
  - [ ] pandora_actions/test/admin/customers/customer_import_test.dart::回填资料不受其他格编辑影响且需要重新预览
  - [ ] pandora_actions/test/admin/customers/customer_import_test.dart::单元格编辑只改本行不影响其他行
- Assertion scope: 新客户类型初始显示“个人”、备注为空；既有客户类型/备注按 preview 回填；无联系方式/地址等列；点击并修改某一单元格只改当前行该格，其他单元格/行不变，回填资料不被其它编辑影响且编辑后需要重新预览（既有预览状态失效/确认按钮暂不可用）。三个用例共同覆盖默认值、单元格编辑范围与跨行隔离。
- Coverage note: 既有用例断言“普通”或旧类型夹具，需改为“个人”/`PERSONAL` 后确认；所列为既有测试，尚未改写确认。

#### Scenario: 会员备注不落入客户备注列

- Test/check:
  - [ ] pandora_actions/test/admin/customers/customer_import_test.dart::会员备注不落入客户备注列
- Assertion scope: 源会员备注映射到客户名称列；新客户备注为空，既有客户备注只显示 preview 回填值，不显示源会员备注。

#### Scenario: 草稿只使用预览投影

- Test/check:
  - [ ] pandora_actions/test/admin/customers/customer_import_page_test.dart::草稿只消费预览投影不读取客户
- Assertion scope: 页面只使用 preview 返回的 `existing.customerType`/`notes`/`membershipExpiresOn`/`updatedAt` 与 `matchedCustomerId` 回填、预览和提交；不展示 `sourceOrderAt`，不调用客户列表/详情/搜索接口，不扩大读取范围。

#### Scenario: 草稿不展示下单时间

- Test/check:
  - [ ] pandora_actions/test/admin/customers/customer_import_test.dart::不展示下单时间且无会员名称列
- Assertion scope: 草稿表头与数据行均无下单时间列，既有客户行只显示库内到期日，不显示库内下单时间或会员名称列。

#### Scenario: X 图标与客户匹配行色

- Test/check:
  - [ ] pandora_actions/test/admin/customers/customer_import_test.dart::X图标与客户匹配行色
  - [ ] pandora_actions/test/admin/customers/customer_import_test.dart::首列X无小字但语义完整
- Assertion scope: 唯一匹配行浅绿、未匹配无特殊底色；首列仅 X 图标且有 tooltip/无障碍语义，排除行有明确文字提示。

#### Scenario: 客户类型选项与线值

- Test/check:
  - [ ] pandora_actions/test/admin/customers/customer_import_test.dart::客户类型下拉显示个人和企业并发送新字面量
- Assertion scope: 下拉选项只显示“个人”“企业”，新客户默认个人；预览与提交载荷的 `customerType` 为 `PERSONAL` 或 `ENTERPRISE`；界面不出现“普通”，请求不发送 `ORDINARY`。
- Coverage note: 计划新增/改写用例，尚未创建确认。

## frontend--field-customer-list

### Requirement: 客户列表与创始人动作

#### Scenario: 创始人与管理员看到不同集合

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_list_page_test.dart::创始人新建与管理员只读
  - [ ] pandora_actions/test/field/customers/customer_directory_page_test.dart::顶部筛选与默认全部
  - [ ] pandora_actions/test/api_field/customer_api_repository_test.dart::unknown customer type fails rather than displaying the wrong type
- Assertion scope: 创始人看到全量客户、新建/资料维护动作，无会员目录、无任何客户导入入口或导入请求；管理员只看到关联客户、类别显示为个人/企业且无写入口；客户端详情/目录解码只接受 `ENTERPRISE`/`PERSONAL`，遇到 `ORDINARY` 或未知值抛格式错误而不是显示为个人或企业。
- Coverage note: 既有列表用例断言“普通”和旧导入断言，需改为“个人”并保留无导入入口回归；既有 `unknown customer type...` 解码用例需补 `ORDINARY` 拒绝断言，均尚未改写确认。

#### Scenario: 列表失败分页与搜索

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_list_page_test.dart::列表失败分页与搜索
- Assertion scope: 搜索名称并翻页失败后保留已加载内容和搜索条件并显示重试；数量采用服务端响应，不拼接无权数据。

### Requirement: 客户资料手工维护

#### Scenario: 边界输入与草稿保留

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_forms_test.dart::客户资料含会员日期返利统计边界
  - [ ] pandora_actions/test/field/customers/customer_forms_test.dart::客户类型选项为个人和企业
- Assertion scope: 名称/联系人/电话/地址/备注/会员日期/金额/次数的合法与越界输入按既有规则校验且非法不请求；类型选项只有“个人”“企业”，新建默认为个人，提交 `PERSONAL`/`ENTERPRISE`；失败或失权保留草稿。
- Coverage note: 计划补充类型选项断言并更新旧值夹具，尚未改写确认。

### Requirement: 客户总表客户类型筛选

#### Scenario: 顶部筛选与默认全部

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_directory_page_test.dart::顶部筛选与默认全部
  - [ ] pandora_actions/test/api_field/customer_api_repository_test.dart::目录请求携带客户类型筛选
- Assertion scope: 客户总表顶部存在“全部/个人/企业”三项且默认全部；首次请求、切回“全部”和清空筛选后的请求均不包含 `customerType` 参数；行标签展示“个人/企业”；原新建/只读权限及无导入入口保持不变。
- Coverage note: 计划新增/改写用例，尚未创建确认。

#### Scenario: 类型关键词分组分页同源

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_directory_page_test.dart::类型关键词分组分页同源
  - [ ] pandora_actions/test/api_field/customer_api_repository_test.dart::目录请求携带客户类型筛选
- Assertion scope: 选个人/企业且输入关键词、翻页/点字母时，仓储请求带 `customerType=PERSONAL|ENTERPRISE` 并保留 keyword/page/size；仅展示符合类型与关键词的记录，sections 计数与首偏移/分页 total 同源且求和一致；切换筛选清空 `_pages` 并保留关键词后从首组重载，旧筛选迟到响应不落地；无结果显示空态且字母全部禁用。
- Coverage note: 计划新增/改写用例，尚未创建确认。

#### Scenario: 筛选权限失败隔离

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_directory_page_test.dart::筛选权限失败隔离
  - [ ] pandora_actions/test/api_field/customer_api_repository_test.dart::目录不可用时不切换普通列表
- Assertion scope: 页面仅按服务端返回集合适配展示，筛选请求携带当前类型且不客户端过滤/不伪造 total；失败保留当前筛选/关键词/已加载内容并显示重试，重试携带相同筛选；失权或切换账号清空条目、分组和索引，迟到响应不恢复。仅关联部分客户管理员的可见范围与服务端拒绝由 `backend--customer` 的 `filtersDirectoryByTypeWithinVisibleScope` / `rejectsDirectoryWithoutViewPermission` 覆盖，前端用例不推断服务端权限。
- Coverage note: 计划新增筛选权限/失败页面用例并更新既有目录用例夹具，尚未创建确认；服务端可见范围与拒绝由 backend--customer 对应测试保障。

## frontend--field-customer-detail

### Requirement: 客户详情原位编辑且非创始人只读

#### Scenario: 原位编辑和只读身份

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_detail_page_test.dart::客户会员日期返利统计原位编辑与只读
  - [ ] pandora_actions/test/field/customers/customer_detail_page_test.dart::类型展示与编辑选项统一为个人和企业
- Assertion scope: 创始人原位编辑并保存类型、会员日期、返利、统计及基础字段，类型展示和编辑选项只使用“企业”“个人”并提交 `ENTERPRISE`/`PERSONAL`，不出现“普通”；普通人无编辑入口、无隐藏字段占位，只按投影看到授权字段。
- Coverage note: 计划新增类型展示/选项断言并更新旧类型夹具，尚未改写确认。

#### Scenario: 失权和切换不串数据

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_detail_page_test.dart::失权和切客户不串新字段
- Assertion scope: 客户加载中切换客户或撤销授权时迟到响应不覆盖新目标；失权关闭可操作内容，返回来源保持筛选和位置。
