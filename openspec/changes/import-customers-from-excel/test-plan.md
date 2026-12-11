# Test Plan

## backend--admin-audit-log

### Requirement: 系统日志记录成功与失败的业务写入

#### Scenario: 不同职位和入口的成功写入

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::mixedRolesAndChannelsAppendOneEach`
- Assertion scope: 既有入口/职位的成功写仍各有一条真实操作者、动作、目标、成功标志和安全详情；不因新增导入动作改变终态规则。

#### Scenario: 已认证失败写入产生失败记录

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::permissionValidationConflictAndServerFailuresAppendAfterRollback`
- Assertion scope: 400/403/409 原业务不提交并回滚后，由独立事务追加失败审计；原 HTTP 状态不变。

#### Scenario: 读取不产生系统日志

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::readsDoNotAppend`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
- Assertion scope: 读取客户、导入 preview、审计列表等只读路径不新增审计行。

#### Scenario: 登录、未认证与自动 AI 不产生系统日志

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::loginFailureAndAiRetryDoNotAppend`
  - [X] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::unauthenticatedRequestsDoNotForgeActor`
- Assertion scope: 未认证/登录/登出/自动 AI 不写审计，也不伪造系统操作者；未认证导入不写。

#### Scenario: 创建失败不伪造目标 id

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
  - [X] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::failedCreateUsesNullTargetIdWithoutFabrication`
- Assertion scope: 客户创建失败 targetId 仍为空；CUSTOMER_IMPORT 成功时 targetType=CUSTOMER、targetId=null，不写 0/负数/UUID；无批次表。

### Requirement: 客户批量导入一次终态审计

#### Scenario: 成功导入一条审计

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
- Assertion scope: 一次多客户导入只增一条 CUSTOMER_IMPORT；targetId 空；详情只含 created/updated/skipped 计数和行号范围；与业务同事务。

#### Scenario: 其它成功空目标仍拒绝

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::审计CHECK仅放行导入空目标`
- Assertion scope: V66 CHECK 只放行 CUSTOMER_IMPORT+CUSTOMER+null+success；其它 CUSTOMER/非 GOAL_HOME 成功空 target 仍拒绝；AuditAction.CUSTOMER_IMPORT.targetRequired=false。
- Coverage note: 已实现；使用真实 MySQL。

#### Scenario: 失败导入独立留痕

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::任一行失败整单回滚`
- Assertion scope: 导入冲突或字段失败时业务无部分写入；失败审计在原事务回滚后独立追加，原错误不被审计失败覆盖。

## backend--customer

### Requirement: 客户源订单时间只读元数据

#### Scenario: sourceOrderAt 只读

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::sourceOrderAt普通写拒绝且导入可读`
- Assertion scope: 普通 create/PATCH 带 sourceOrderAt 返回 VALIDATION_FAILED 并定位该字段，整单不写入；导入后预览/读取为 UTC 毫秒，不能被普通编辑改写。
- Coverage note: 已实现；不重复断言 A 的四个客户字段。

## backend--customer-import

### Requirement: 创始人只读导入预览

#### Scenario: 创始人预览创建、更新、跳过和歧义

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::同名歧义与二进制精确比较`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::existingTypeAndNotesApplyOnlyWhenEdited`
- Assertion scope: 新名称 CREATE、唯一较新 UPDATE、唯一较旧 SKIP、多个同名 CONFLICT；逐行目标/既有类型/备注/既有键/错误和摘要正确；数据库、授权、对接、任务不变。

#### Scenario: 非创始人预览拒绝

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::非创始人预览与提交403`
- Assertion scope: 管理员/员工/仅客户查看者 preview/submit 均 403，不返回匹配、数量或草稿内容，无写入。

### Requirement: 导入全有或全无

#### Scenario: 创建、更新和跳过一次提交

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
- Assertion scope: 同一事务创建新客户、整行更新较新客户、跳过较旧客户；created/updated/skipped 计数与真实库一致；skippedRows 的原 Excel 行号、客户名称、跳过原因与实际跳过逐行对应，无漏项或混入更新行；更新后 sourceOrderAt 为新行 UTC 毫秒，跳过不改写。

#### Scenario: 任一失败整单回滚

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::任一行失败整单回滚`
- Assertion scope: 字段非法、同名歧义、同键冲突、预览目标变化或 DB 失败时返回定位错误；所有创建/更新回滚，跳过无残留。

### Requirement: 同名判新与整行更新

#### Scenario: 到期日优先于下单时间

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::到期日优先且整行更新`
- Assertion scope: 较晚到期日胜过较新 sourceOrderAt；到期日相同才比 sourceOrderAt；更新使用胜出整行字段，不拼接不同行。
- Coverage note: 已实现；覆盖库内既有客户的日期/时间优先级，文件内同名选新由前端测试覆盖。

#### Scenario: 空到期日与同键冲突

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::空日期排序与同键冲突`
- Assertion scope: null 到期日排在有效日期前；同日期下 null sourceOrderAt 排在有效时间前；同键同内容跳过；同键不同内容返回逐行冲突且不写入；已过期日期仍可读无自动副作用。

### Requirement: 客户名称与字段写入边界

#### Scenario: 新客户默认与既有资料保留

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::新客户默认与既有联系方式保留`
- Assertion scope: 新客户正常服务端 ID、普通类型、备注/联系方式/地址为空；既有客户未在草稿修改的类型/备注及联系方式/电话/地址/备注保留；无关源列不导致行拒绝。
- Coverage note: 已实现；不按序号、ID 或外键绑定。

#### Scenario: 同名歧义与精确比较

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::同名歧义与二进制精确比较`
- Assertion scope: trim 后大小写/重音不同按不同客户；多个完全同名客户返回逐行歧义，不选择、不合并、不改 ID；无客户名称唯一约束。
- Coverage note: 已实现；用真实 MySQL BINARY/TRIM 查询。

#### Scenario: 既有类型与备注主动编辑

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::existingTypeAndNotesApplyOnlyWhenEdited`
- Assertion scope: 较新同名行未提交类型/备注时保留旧值；主动提交企业类型和新备注时写入新值；notes=null 清空；每种情况 contactName/contactPhone/address 不变；同键比较使用省略字段回填后的实际内容，主动编辑导致实际内容不同时仍判冲突。
- Coverage note: 已实现，覆盖真正提交后的库值，不只检查草稿。

## frontend--admin-operation-audit

### Requirement: 已知日志动作的中文映射

#### Scenario: 现有动作码完整映射

- Test/check:
  - [x] `pandora_actions/test/admin/audit/audit_models_test.dart::CUSTOMER_IMPORT与历史会员标签`
- Assertion scope: CUSTOMER_IMPORT 显示“客户批量导入”；历史 CUSTOMER_MEMBERSHIP_ADD/REMOVE/MEMBERSHIP_* 标签仍只读显示；未知码原样；无可执行会员写动作。

#### Scenario: 批量导入动作可筛选

- Test/check:
  - [x] `pandora_actions/test/admin/audit/admin_audit_controller_test.dart::批量导入动作筛选与空目标展示`
- Assertion scope: 选择客户批量导入只查 CUSTOMER_IMPORT；空 targetId 不渲染伪造客户/批次链接，计数摘要可读。

## frontend--field-customer-list

### Requirement: 客户列表与创始人动作

#### Scenario: 创始人与管理员看到不同集合

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_list_page_test.dart::创始人新建与管理员只读`
- Assertion scope: 创始人列全量、有新建/资料维护/导入，无会员目录；管理员仅关联客户、无写入口；total 服务端。
- Coverage note: 更新 A 的同一个测试，把创始人的“无导入”断言改为“有导入”，保留无会员目录、资料维护及管理员只读断言；不新增另一个相反断言的测试。已实现。

#### Scenario: 列表失败分页与搜索

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_list_page_test.dart::列表失败分页与搜索`
- Assertion scope: 搜索翻页失败保留已加载内容和条件，显示重试，数量以服务端为准。
- Coverage note: 计划测试沿用现有行为。

### Requirement: 创始人客户 Excel 导入入口与必需列

#### Scenario: 选择含六必需列的合法文件

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::六必需列忽略无关列`
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::独立导入入口与本地草稿`
- Assertion scope: 用真实 20 列表头 fixture 验证六列映射；无关列缺失或非法也通过，且不展示、校验或写入。界面验证创始人页眉导入入口、非创始人无入口、只读草稿的源行号及字段错误，不发预览或提交请求。退出页面或权限变化丢弃草稿与迟到结果。
- Coverage note: 已实现；fixture 必须含真实 20 个列名。

#### Scenario: 缺少必需业务列

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::缺少必需列不生成草稿`
- Assertion scope: 缺少/重复必需列或空表头显示可恢复错误；不生成、不 preview/submit；重选失败保留旧草稿。

### Requirement: 精确解析与客户固定映射

#### Scenario: 精确金额、空日期与墙钟

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::精确金额空日期与UTC墙钟`
- Assertion scope: 金额 `123456789.10` 精确保留；空日期为未知并排前；Asia/Shanghai `2026-10-01 08:30:00` 转对应 UTC 毫秒且只读。
- Coverage note: 已实现；直接构造 OOXML 原始数字文本。

#### Scenario: 非法必需值阻断了行

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::非法必需值阻断行`
- Assertion scope: 空/超长名称、负/超 2 位小数/非数字金额、非整数次数、非法日期/时间显示行错误，不取整/转 0/猜时区。

### Requirement: 同名判新与行级冲突

#### Scenario: 到期日优先

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::同名到期日优先`
- Assertion scope: 同名组按到期日最晚选整行；仅日期相同再比下单时间；空日期排前；客户与所有客户字段只取胜出整行。

#### Scenario: 同键不同内容与完全相同

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::同键冲突与完全相同折叠`
- Assertion scope: 日期/时间相同但金额/次数不同保留冲突，可编辑日期或排除；全部字段相同折叠；不拼接、不静默选。

#### Scenario: 默认 included 与 X 排除

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::默认included与X排除`
- Assertion scope: 所有有效行初始 included；只有点击 X 才排除，恢复不回退较早行。
- Coverage note: 已实现；首列无绑定图标。

### Requirement: 紧凑草稿与客户匹配状态

#### Scenario: 单元格编辑与默认值

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::草稿字段默认与单元格编辑`
  - [X] `pandora_actions/test/field/customers/customer_import_test.dart::回填资料不受其他格编辑影响且需要重新预览`
- Assertion scope: 新客户默认普通/null 备注；既有类型/备注回填；点击单元格只改该格；下单时间只读；无联系方式/地址/会员名称列。

#### Scenario: X 图标与客户匹配行色

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::X图标与客户匹配行色`
  - [X] `pandora_actions/test/field/customers/customer_import_test.dart::默认included与X排除`
  - [X] `pandora_actions/test/field/customers/customer_import_test.dart::首列X无小字但语义完整`
- Assertion scope: 首列只有 X、4px、无可见小字、tooltip/语义和命中≥28；唯一匹配行浅绿，未匹配无特殊底色；排除行有明确文字提示且不只依赖颜色；无会员三色/绑定。

### Requirement: 预览提交与创建/更新/跳过恢复

#### Scenario: 创建、更新、跳过摘要

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::创建更新跳过摘要`
  - [X] `pandora_actions/test/field/customers/customer_import_test.dart::混合导入摘要与两条跳过原因`
- Assertion scope: 提交预览一致的新客户、较新更新、较旧跳过；显示真实 created/updated/skipped 和原因；清空并刷新列表。

#### Scenario: 冲突或失败保留

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::冲突失败保留与迟到隔离`
  - [X] `pandora_actions/test/field/customers/customer_import_test.dart::确认失败保留草稿和行错误`
  - [X] `pandora_actions/test/field/customers/customer_import_test.dart::独立导入入口与本地草稿`
- Assertion scope: 同名歧义/同键冲突/预览变化/请求失败不写部分客户；保留草稿与 X；退出/换账号关闭，迟到结果不显示。
- Coverage note: 已实现；迟到 preview/commit 结果隔离已覆盖，真实 SessionBoundRoute+SessionGate 的换账号仍由 3.0/3.5 既有用例承接。

## standard--frontend-visual-style

### Requirement: 客户导入草稿首列图标不显示常驻小字

#### Scenario: 草稿首列图标有语义无小字

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::首列X无小字但语义完整`
- Assertion scope: 草稿首列 X 无底部小字，但 tooltip/读屏名称和命中≥28；页眉/其它操作图标仍显示既定小字。
- Coverage note: 已实现；例外不外溢。
