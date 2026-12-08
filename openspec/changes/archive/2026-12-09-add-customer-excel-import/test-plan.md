# Test Plan

## backend--admin-audit-log

### Requirement: 系统日志记录成功与失败的业务写入

#### Scenario: 不同职位和入口的成功写入

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::不同职位和入口写入留痕`
- Assertion scope: 既有入口/职位的成功写仍各有一条真实操作者、动作、目标、成功标志和安全详情；不因新增导入动作改变终态规则。
- Coverage note: 计划测试尚未更新；只补客户导入断言。

#### Scenario: 已认证失败写入产生失败记录

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::已认证失败独立留痕`
- Assertion scope: 400/403/409 原业务不提交并回滚后，由独立事务追加失败审计；原 HTTP 状态不变。
- Coverage note: 计划测试尚未更新。

#### Scenario: 读取不产生系统日志

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::读取不增审计`
- Assertion scope: 读取客户、导入 preview、审计列表等只读路径不新增审计行。
- Coverage note: 计划测试尚未更新；preview 纳入只读检查。

#### Scenario: 登录、未认证与自动 AI 不产生系统日志

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::未认证与登录不记录`
- Assertion scope: 未认证/登录/登出/自动 AI 不写审计，也不伪造系统操作者；未认证导入不写。
- Coverage note: 计划测试尚未更新。

#### Scenario: 创建失败不伪造目标 id

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::导入批量审计空目标且不伪造`
- Assertion scope: 客户创建失败 targetId 仍为空；CUSTOMER_IMPORT 成功时 targetType=CUSTOMER、targetId=null，不写 0/负数/UUID；无批次表。
- Coverage note: 计划测试尚未创建。

### Requirement: 客户批量导入一次终态审计

#### Scenario: 成功导入一条审计

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::批量导入一条审计与安全摘要`
- Assertion scope: 一次多客户导入只增一条 CUSTOMER_IMPORT；targetId 空；详情只含 created/updated/skipped 计数和行号范围；与业务同事务。
- Coverage note: 计划测试尚未创建。

#### Scenario: 其它成功空目标仍拒绝

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::审计CHECK仅放行导入空目标`
- Assertion scope: V65 CHECK 只放行 CUSTOMER_IMPORT+CUSTOMER+null+success；其它 CUSTOMER/非 GOAL_HOME 成功空 target 仍拒绝；AuditAction.CUSTOMER_IMPORT.targetRequired=false。
- Coverage note: 计划测试尚未创建；使用真实 MySQL。

#### Scenario: 失败导入独立留痕

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::失败导入独立审计`
- Assertion scope: 导入冲突或字段失败时业务无部分写入；失败审计在原事务回滚后独立追加，原错误不被审计失败覆盖。
- Coverage note: 计划测试尚未创建。

## backend--customer

### Requirement: 客户会员日期、权益返利与统计字段

#### Scenario: 正常维护会员日期、返利与统计

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::客户会员日期返利统计手工往返`
- Assertion scope: 创始人通过正常 create/PATCH 写入日期、金额、次数并读回；空日期为 null，过期日期仍可读，无自动删除/通知；金额以字符串精确返回。
- Coverage note: 计划测试尚未创建；不新增仅导入可写限制。

#### Scenario: sourceOrderAt 只读

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::sourceOrderAt普通写拒绝且导入可读`
- Assertion scope: 普通 create/PATCH 带 sourceOrderAt 返回 VALIDATION_FAILED 并定位该字段，整单不写入；导入后预览/读取为 UTC 毫秒，不能被普通编辑改写。
- Coverage note: 计划测试尚未创建。

### Requirement: 客户范围与字段裁剪

#### Scenario: 创始人全量且普通关联只读

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::创始人全量且普通关联只读的HTTP状态与键裁剪`
- Assertion scope: 创始人全量读写；管理员仅本人有效关联；客户写请求 403；列表与详情同授权集合。
- Coverage note: 计划测试尚未更新；补新字段可见性。

#### Scenario: 逐组字段不泄露

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::逐组字段含会员日期返利与统计`
- Assertion scope: 基础统计、联系人/电话、到期日/返利按 bool 可见；地址/备注/无权组不序列化；`membershipBenefits` 永不出现。
- Coverage note: 计划测试尚未更新；删除旧关系列表断言。

#### Scenario: 撤销后分页与详情一致

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::撤销后分页与详情一致`
- Assertion scope: 撤销后列表、total 排除客户，详情拒绝，旧缓存不恢复授权。
- Coverage note: 计划测试沿用现有行为，仅确认新字段不扩权。

## backend--customer-import

### Requirement: 创始人只读导入预览

#### Scenario: 创始人预览创建、更新、跳过和歧义

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::预览创建更新跳过与同名歧义且不写`
- Assertion scope: 新名称 CREATE、唯一较新 UPDATE、唯一较旧 SKIP、多个同名 CONFLICT；逐行目标/既有类型/备注/既有键/错误和摘要正确；数据库、授权、对接、任务不变。
- Coverage note: 计划测试尚未创建；不返回会员、序号或联系方式动作。

#### Scenario: 非创始人预览拒绝

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::非创始人预览与提交403`
- Assertion scope: 管理员/员工/仅客户查看者 preview/submit 均 403，不返回匹配、数量或草稿内容，无写入。
- Coverage note: 计划测试尚未创建。

### Requirement: 导入全有或全无

#### Scenario: 创建、更新和跳过一次提交

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
- Assertion scope: 同一事务创建新客户、整行更新较新客户、跳过较旧客户；created/updated/skipped 计数与真实库一致；skippedRows 的原 Excel 行号、客户名称、跳过原因与实际跳过逐行对应，无漏项或混入更新行；更新后 sourceOrderAt 为新行 UTC 毫秒，跳过不改写。
- Coverage note: 计划测试尚未创建。

#### Scenario: 任一失败整单回滚

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::任一行失败整单回滚`
- Assertion scope: 字段非法、同名歧义、同键冲突、预览目标变化或 DB 失败时返回定位错误；所有创建/更新回滚，跳过无残留。
- Coverage note: 计划测试尚未创建。

### Requirement: 同名判新与整行更新

#### Scenario: 到期日优先于下单时间

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::到期日优先且整行更新`
- Assertion scope: 较晚到期日胜过较新 sourceOrderAt；到期日相同才比 sourceOrderAt；更新使用胜出整行字段，不拼接不同行。
- Coverage note: 计划测试尚未创建；覆盖库内既有客户的日期/时间优先级，文件内同名选新由前端测试覆盖。

#### Scenario: 空到期日与同键冲突

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::空日期排序与同键冲突`
- Assertion scope: null 到期日排在有效日期前；同日期下 null sourceOrderAt 排在有效时间前；同键同内容跳过；同键不同内容返回逐行冲突且不写入；已过期日期仍可读无自动副作用。
- Coverage note: 计划测试尚未创建。

### Requirement: 客户名称与字段写入边界

#### Scenario: 新客户默认与既有资料保留

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::新客户默认与既有联系方式保留`
- Assertion scope: 新客户正常服务端 ID、普通类型、备注/联系方式/地址为空；既有客户未在草稿修改的类型/备注及联系方式/电话/地址/备注保留；无关源列不导致行拒绝。
- Coverage note: 计划测试尚未创建；不按序号、ID 或外键绑定。

#### Scenario: 同名歧义与精确比较

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::同名歧义与二进制精确比较`
- Assertion scope: trim 后大小写/重音不同按不同客户；多个完全同名客户返回逐行歧义，不选择、不合并、不改 ID；无客户名称唯一约束。
- Coverage note: 计划测试尚未创建；用真实 MySQL BINARY/TRIM 查询。

#### Scenario: 既有类型与备注主动编辑

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::existingTypeAndNotesApplyOnlyWhenEdited`
- Assertion scope: 较新同名行未提交类型/备注时保留旧值；主动提交企业类型和新备注时写入新值；notes=null 清空；每种情况 contactName/contactPhone/address 不变；同键比较使用省略字段回填后的实际内容。
- Coverage note: 计划用例尚未实现，覆盖真正提交后的库值，不只检查草稿。

## backend--role-permission

### Requirement: 客户权限矩阵增量

#### Scenario: 五职位矩阵与组织层级隔离

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/RolePermissionTest/RolePermissionMysqlTest.java::cust矩阵保留memb退役且组织层级隔离`
- Assertion scope: 创始人 cust mng；其他职位 cust slf/stp；`memb` 不再解析/授权；上级/管理员/审核身份不继承客户关联；未认证拒绝。
- Coverage note: 计划测试尚未更新；补 V65 删除 memb 行。

### Requirement: 劳动合同权限矩阵增量

#### Scenario: 劳动合同五职位矩阵

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/RolePermissionTest/RolePermissionMysqlTest.java::laborContractMatrixUnaffectedByMembershipRetirement`
- Assertion scope: memb 退役后 ectr 五职位读取/新增/停用矩阵不变，仍只有管理员允许；客户关联和 Web 登录不扩大劳动合同权限。
- Coverage note: 在既有权限测试中补退役后的矩阵回归，不增加劳动合同能力。

## frontend--admin-operation-audit

### Requirement: 已知日志动作的中文映射

#### Scenario: 现有动作码完整映射

- Test/check:
  - [ ] `pandora_actions/test/admin/audit/audit_models_test.dart::CUSTOMER_IMPORT与历史会员标签`
- Assertion scope: CUSTOMER_IMPORT 显示“客户批量导入”；历史 CUSTOMER_MEMBERSHIP_ADD/REMOVE/MEMBERSHIP_* 标签仍只读显示；未知码原样；无可执行会员写动作。
- Coverage note: 计划测试尚未更新。

#### Scenario: 批量导入动作可筛选

- Test/check:
  - [ ] `pandora_actions/test/admin/audit/admin_audit_controller_test.dart::批量导入动作筛选与空目标展示`
- Assertion scope: 选择客户批量导入只查 CUSTOMER_IMPORT；空 targetId 不渲染伪造客户/批次链接，计数摘要可读。
- Coverage note: 计划测试尚未创建。

## frontend--field-customer-detail

### Requirement: 客户详情原位编辑且非创始人只读

#### Scenario: 原位编辑和只读身份

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_detail_page_test.dart::客户会员日期返利统计原位编辑与只读`
- Assertion scope: 创始人可编辑新客户字段并保存；普通用户只按投影看到授权字段；过期日期显示且无自动副作用。
- Coverage note: 计划测试尚未更新。

#### Scenario: 失权和切换不串数据

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_detail_page_test.dart::失权和切客户不串新字段`
- Assertion scope: 迟到响应不覆盖新客户；失权关闭操作内容，返回来源筛选/位置保持。
- Coverage note: 计划测试尚未更新。

### Requirement: 四项授权由创始人维护

#### Scenario: 四项授权与姓名

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_user_access_test.dart::四项授权与真实姓名`
- Assertion scope: 新增默认四项关闭；名单真实姓名，停用用户保留姓名，缺失引用“未知人员”；仍为四项 bool。
- Coverage note: 计划测试沿用现有授权；移除会员关系维护。

### Requirement: 会员日期与已返金额按 bool 可见

#### Scenario: 有会员权益 bool

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_detail_page_test.dart::有会员bool显示日期返利无关系列表`
- Assertion scope: 只显示会员日期/返利，无关系列表、目录、合同/资格/权益正文；过期日期仍显示。
- Coverage note: 计划测试尚未更新。

#### Scenario: 无会员权益 bool

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_detail_page_test.dart::无会员bool不构建会员字段`
- Assertion scope: 两个会员字段键完全不存在，无维护控件或隐藏数量；无客户关系时详情拒绝。
- Coverage note: 计划测试尚未更新。

## frontend--field-customer-list

### Requirement: 客户列表与创始人动作

#### Scenario: 创始人与管理员看到不同集合

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_list_page_test.dart::创始人新建导入与管理员只读`
- Assertion scope: 创始人列全量、有新建/导入，无会员目录；管理员仅关联客户、无写入口；total 服务端。
- Coverage note: 计划测试尚未更新。

#### Scenario: 列表失败分页与搜索

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_list_page_test.dart::列表失败分页与搜索`
- Assertion scope: 搜索翻页失败保留已加载内容和条件，显示重试，数量以服务端为准。
- Coverage note: 计划测试沿用现有行为。

### Requirement: 客户资料手工维护

#### Scenario: 边界输入与草稿保留

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_forms_test.dart::客户资料含会员日期返利统计边界`
- Assertion scope: 各字段合法/上限/超限、电话非法、负金额/超 2 位小数、负次数、非法日期即时提示且不发请求；失败/失权保留草稿。
- Coverage note: 计划测试尚未更新；删除会员目录字段。

### Requirement: 创始人客户 Excel 导入入口与必需列

#### Scenario: 选择含六必需列的合法文件

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::六必需列忽略无关列`
- Assertion scope: 用真实 20 列 fixture 打开草稿，断言用户名称/到期日/金额/两个统计/下单时间六个映射；序号/会员备注/收货人/手机号/地址/其它订单列不显示、不校验、不写业务，缺失或非法不阻止；非创始人无导入。
- Coverage note: 计划测试尚未创建；fixture 必须含真实 20 个列名。

#### Scenario: 缺少必需业务列

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::缺少必需列不生成草稿`
- Assertion scope: 缺少/重复必需列或空表头显示可恢复错误；不生成、不 preview/submit；重选失败保留旧草稿。
- Coverage note: 计划测试尚未创建。

### Requirement: 精确解析与客户固定映射

#### Scenario: 精确金额、空日期与墙钟

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::精确金额空日期与UTC墙钟`
- Assertion scope: 金额 `123456789.10` 精确保留；空日期为未知并排前；Asia/Shanghai `2026-10-01 08:30:00` 转对应 UTC 毫秒且只读。
- Coverage note: 计划测试尚未创建；直接构造 OOXML 原始数字文本。

#### Scenario: 非法必需值阻断了行

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::非法必需值阻断行`
- Assertion scope: 空/超长名称、负/超 2 位小数/非数字金额、非整数次数、非法日期/时间显示行错误，不取整/转 0/猜时区。
- Coverage note: 计划测试尚未创建。

### Requirement: 同名判新与行级冲突

#### Scenario: 到期日优先

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::同名到期日优先`
- Assertion scope: 同名组按到期日最晚选整行；仅日期相同再比下单时间；空日期排前；客户与所有客户字段只取胜出整行。
- Coverage note: 计划测试尚未创建。

#### Scenario: 同键不同内容与完全相同

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::同键冲突与完全相同折叠`
- Assertion scope: 日期/时间相同但金额/次数不同保留冲突，可编辑日期或排除；全部字段相同折叠；不拼接、不静默选。
- Coverage note: 计划测试尚未创建。

#### Scenario: 默认 included 与 X 排除

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::默认included与X排除`
- Assertion scope: 所有有效行初始 included；只有点击 X 才排除，恢复不回退较早行。
- Coverage note: 计划测试尚未创建；首列无绑定图标。

### Requirement: 紧凑草稿与客户匹配状态

#### Scenario: 单元格编辑与默认值

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::草稿字段默认与单元格编辑`
- Assertion scope: 新客户默认普通/null 备注；既有类型/备注回填；点击单元格只改该格；下单时间只读；无联系方式/地址/会员名称列。
- Coverage note: 计划测试尚未创建。

#### Scenario: X 图标与客户匹配行色

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::X图标与客户匹配行色`
- Assertion scope: 首列只有 X、4px、无可见小字、tooltip/语义和命中≥28；唯一匹配行浅绿，未匹配无特殊底色；无会员三色/绑定。
- Coverage note: 计划测试尚未创建。

### Requirement: 预览提交与创建/更新/跳过恢复

#### Scenario: 创建、更新、跳过摘要

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::创建更新跳过摘要`
- Assertion scope: 提交预览一致的新客户、较新更新、较旧跳过；显示真实 created/updated/skipped 和原因；清空并刷新列表。
- Coverage note: 计划测试尚未创建。

#### Scenario: 冲突或失败保留

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::冲突失败保留与迟到隔离`
- Assertion scope: 同名歧义/同键冲突/预览变化/请求失败不写部分客户；保留草稿与 X；退出/换账号关闭，迟到结果不显示。
- Coverage note: 计划测试尚未创建；真实 SessionBoundRoute+SessionGate。

## standard--backend-data-model-common

### Requirement: 实体与关系只做逻辑删除并保留历史

#### Scenario: 删除即标记

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::completionPreservesTaskAndAssociations`
- Assertion scope: 完成操作保留任务、负责人和关联；会员表退役不改变任务完成及个人顺序规则。
- Coverage note: 复用既有业务测试，本轮不新增任务生命周期测试组；个人顺序沿用主规格既有映射。

#### Scenario: 数据访问层仅保留窄删除

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::expiredRowsDestroyedNarrowlyWithoutAudit`
- Assertion scope: 清退旧会员仓储引用及其结构断言；其余仓储仍无通用物理删除，客户授权到期仅按条件窄删除。
- Coverage note: 更新既有源码结构断言并复用真实客户授权行为测试，不创建针对 SPEC 文档的检查器。

#### Scenario: 显式手动关系行物理移除

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::removingAssigneeClearsItsDisplayOrder`
- Assertion scope: 手动移除任务关联仍只置失效并清顺序，关系行与任务保留。
- Coverage note: 复用既有任务关联测试，不修改该业务。

#### Scenario: 客户当前会员关系物理删除

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerFoundationMigrationMysqlTest.java::retireMembershipTablesKeepsCustomerRelations`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::retiredMembershipRoutesReturnNotFound`
- Assertion scope: 新库及升级库无两张会员表，旧关系删除接口返回 404；客户新字段存在，customer_user/customer_task/liaison 和既有审计保留；无备份、旧会员数据搬迁或运行时兼容读取。
- Coverage note: 在既有迁移测试类补充计划用例，尚未实现；删除被退役能力的运行时测试。

#### Scenario: 自动失效不是物理删除

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departmentArchiveClearsOrdersWithoutNotificationRefresh`
  - [ ] `pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::retainedAssociationRegainsEligibilityWithoutReassignment`
- Assertion scope: 归档只清个人顺序，任务关联和通知历史保留；组织变动不因会员退役引入物理删除。
- Coverage note: 复用既有集成测试；顺延及其它失效场景沿用主规格映射。

#### Scenario: 客户授权自动到期物理删除

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::expiredRowsDestroyedNarrowlyWithoutAudit`
- Assertion scope: 客户授权到期条件窄删除保持，不删除客户、任务关联或通知。
- Coverage note: 复用已存在的授权收回测试，不扩展收回能力。

#### Scenario: 客户授权人工收回物理删除

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::manualRevokeDeletesImmediatelyAndIsIdempotent`
- Assertion scope: 人工收回物理删除关系且幂等，查询不清理，其它关系不变。
- Coverage note: 复用已存在的授权收回测试。

#### Scenario: 旧归属表退役是模型退役例外

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks`
- Assertion scope: 旧归属表既有迁移行为保持，本轮会员表退役不改动已执行的归属迁移。
- Coverage note: 复用既有迁移测试，旧归属表的历史方案不作为本轮会员数据迁移要求。

#### Scenario: 评论无逻辑删除回退

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CommentTest/CommentAppendOnlyContractTest.java::oldDeleteRouteDoesNotExistOrReachBusinessMethods`
- Assertion scope: 评论不新增删除、停用或恢复接口，会员退役不扩大评论权限。
- Coverage note: 复用既有测试，不新增评论测试组。

## standard--frontend-visual-style

### Requirement: 客户导入草稿首列图标不显示常驻小字

#### Scenario: 草稿首列图标有语义无小字

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::首列X无小字但语义完整`
- Assertion scope: 草稿首列 X 无底部小字，但 tooltip/读屏名称和命中≥28；页眉/其它操作图标仍显示既定小字。
- Coverage note: 计划测试尚未创建；例外不外溢。
