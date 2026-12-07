# Test Plan

## backend--admin-audit-log

### Requirement: 系统日志记录成功与失败的业务写入

#### Scenario: 不同职位和入口的成功写入

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::不同职位和入口写入留痕`
- Assertion scope: 既有不同入口/职位的成功写入仍各有一条真实操作者、动作、目标、成功标志和安全详情；客户导入新增不改变这一终态规则。
- Coverage note: 计划测试尚未更新；只补客户导入相关断言，不改无关动作。

#### Scenario: 已认证失败写入产生失败记录

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::已认证失败独立留痕`
- Assertion scope: 403/400/409 原业务不提交并回滚后，失败审计由独立事务追加一条；原 HTTP 状态不变，审计失败不覆盖原错误。
- Coverage note: 计划测试尚未更新；导入失败场景复用同一合同。

#### Scenario: 读取不产生系统日志

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::读取不增审计`
- Assertion scope: 读取客户、导入预览、审计列表等只读路径不新增审计行。
- Coverage note: 计划测试尚未更新；新增 preview 读取必须纳入。

#### Scenario: 登录、未认证与自动 AI 不产生系统日志

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::未认证与登录不记录`
- Assertion scope: 未认证/登录/登出/自动 AI 不写审计，也不伪造系统操作者；未认证导入预览/提交同样不写。
- Coverage note: 计划测试尚未更新。

#### Scenario: 创建失败不伪造目标 id

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::导入批量审计空目标且不伪造`
- Assertion scope: 客户创建失败 targetId 仍为空；成功的 CUSTOMER_IMPORT 使用 targetType=CUSTOMER、targetId=null，不写 0/负数/UUID；没有批次表。
- Coverage note: 计划测试尚未创建。

### Requirement: 客户批量导入一次终态审计

#### Scenario: 成功导入一条审计

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::批量导入一条审计与安全摘要`
- Assertion scope: 一次多客户/多会员导入只新增一条 CUSTOMER_IMPORT 成功审计；targetType=CUSTOMER、targetId 空；详情只含计数和序号摘要，不含姓名/电话/地址/完整草稿；与业务同事务；真实 INSERT 通过 V65 CHECK。
- Coverage note: 计划测试尚未创建；需统计审计行数为一，并覆盖迁移前后 CHECK 行为。

#### Scenario: 其它成功空目标仍拒绝

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::审计CHECK仅放行导入空目标`
- Assertion scope: `ck_business_audit_target_present` 放行 CUSTOMER_IMPORT+CUSTOMER 成功空 target；非 CUSTOMER_IMPORT 的 CUSTOMER 成功空 target 和其它非 GOAL_HOME 成功空 target 仍被拒绝；AuditAction.CUSTOMER_IMPORT.targetRequired=false。
- Coverage note: 计划测试尚未创建；必须打真实 MySQL 约束，不用 mock。

#### Scenario: 失败导入独立留痕

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::失败导入独立审计`
- Assertion scope: 导入冲突/校验失败时业务无部分写入；失败审计在原业务回滚后独立追加一条，错误码安全，审计失败不覆盖原错误。
- Coverage note: 计划测试尚未创建。

### Requirement: 客户当前会员关系增删留痕

#### Scenario: 当前会员关系增删留痕

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerMembershipAuditTest.java::会员关系审计含日期金额不含权益正文`
- Assertion scope: 成功加入/移除各一条 CUSTOMER_MEMBERSHIP_ADD/REMOVE，目标为客户 id；详情白名单含关系/会员标识、名称、到期日、金额、客户 id，不含合同、资格或权益正文。
- Coverage note: 计划测试尚未更新；删除权益正文后旧白名单断言必须改。

#### Scenario: 拒绝与幂等不伪造成功

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerMembershipAuditTest.java::拒绝与幂等不伪造成功`
- Assertion scope: 员工/非法引用失败审计不写成功；重复加入仍一条关系，每次真实请求各一条一致终态，不产生第二条或虚假移除。
- Coverage note: 计划测试尚未更新。

## backend--customer

### Requirement: 客户导入统计字段

#### Scenario: 导入统计值可读且保持

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::基础统计字段可读且普通编辑保持`
- Assertion scope: 导入 12/3 后普通有效关联用户详情读到两个基础字段；普通 PATCH 名称后仍为 12/3；负数/非整数/越界导入整单失败。
- Coverage note: 计划测试尚未更新；统计字段属于基础可见字段，不新增四 bool 分组。

### Requirement: 客户范围与字段裁剪

#### Scenario: 创始人全量且普通关联只读

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::创始人全量且普通关联只读的HTTP状态与键裁剪`
- Assertion scope: 创始人全量读写；管理员只读本人有效关联；客户写请求 403；列表与详情同授权集合。
- Coverage note: 计划测试尚未更新；仅补统计字段存在性，不改变其他范围。

#### Scenario: 逐组字段不泄露

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::逐组字段含日期金额与统计`
- Assertion scope: 只有联系方式和会员权益时，基础统计、联系人和当前会员名称/到期日/金额可见；地址、备注、合同、资格与权益正文键不存在；无权组不泄露。
- Coverage note: 计划测试尚未更新；需删除旧 benefitsContent 和日期隐藏断言。

#### Scenario: 撤销后分页与详情一致

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::撤销后分页与详情一致`
- Assertion scope: 撤销后列表、total 排除客户，详情拒绝，旧缓存不恢复授权。
- Coverage note: 计划测试沿用现有行为，仅确认新字段不改变范围。

## backend--customer-import

### Requirement: 创始人只读导入预览

#### Scenario: 创始人预览新建、匹配与绑定

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创始人预览新建匹配绑定且不写`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::导入IEC请求响应保持现有信封`
- Assertion scope: 预览返回新建、更新、绑定及会员动作且不写任何表；ID/金额为字符串、次数为非负32位 JSON 整数；响应沿用 ApiResponse success/data/error；expected*UpdatedAt 为 UTC Z+3 位字符串或无目标时 null；LINK 尚无关系时不要求 relationId，但带日期/金额，新增定义、绑定及更新均准确写入会员字段。
- Coverage note: 计划测试尚未创建；MySQL 定位核对预览无写入，HTTP 定位覆盖请求响应及会员字段提交。

#### Scenario: 非创始人预览拒绝

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::非创始人预览与提交403`
- Assertion scope: 管理员/员工/仅查看者 preview 与 submit 均 403，不返回匹配结果或数量，无写入。
- Coverage note: 计划测试尚未创建；服务端不信任客户端 isFounder。

### Requirement: 导入全有或全无

#### Scenario: 全部成功一次提交

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::多行导入全部成功`
- Assertion scope: 新客户、匹配更新、绑定替换、会员定义和关系在同一事务成功；成功摘要计数完整。
- Coverage note: 计划测试尚未创建；断言四类引用同步，不重建关系。

#### Scenario: 任一失败整单回滚

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::任一行失败整单回滚`
- Assertion scope: 单行字段非法、目标不存在、序号占用或会员冲突时返回定位错误；所有应用行与主键/级联均保持提交前值。
- Coverage note: 计划测试尚未创建；含 native PK 替换失败路径。

### Requirement: 序号主键与绑定替换

#### Scenario: 绑定替换并保留引用

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::绑定替换保留四类引用与历史快照`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::绑定后revoke_at与人工物理收回不变`
- Assertion scope: 客户主键变为序号；customer_user/customer_task/liaison/customer_membership 的 customer_id 随 CASCADE 更新；关系 id、正文、授权、任务和会员保持不变；liaison 的 fk_liaison_customer 真实级联；绑定后 customer_user.revoke_at、人工收回物理删除路径和历史审计快照不变。
- Coverage note: 计划测试尚未创建；多行用例先更新前一行，再绑定后一行，断言 flush 后 clear 不丢前一行写入；不能只改实体对象，也不能未 flush 就清上下文。

#### Scenario: 主键冲突与自增推进

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::主键冲突回滚与自增推进`
- Assertion scope: 占用序号时整单回滚且原 ID 不变；成功后下一次普通新建 customer.id 大于所有导入/绑定 ID；无 external_id 列或字段。
- Coverage note: 计划测试尚未创建；覆盖高序号和绑定后下一次普通创建。

### Requirement: 预览与提交一致且不静默改绑

#### Scenario: 预览后目标变化

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::预览后目标变化409不回退绑定`
- Assertion scope: 序号被占用、关系被移除、同名定义新建后提交返回 IMPORT_PREVIEW_STALE；不换绑，其它行不写入。
- Coverage note: 计划测试尚未创建；HTTP 409 使用 success=false、data=null、error.code=IMPORT_PREVIEW_STALE；error.fields 的键按 rows.{原Excel行号}.{字段路径} 定位，400 校验失败同形且 code=VALIDATION_FAILED。

#### Scenario: 同批重复目标

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::同批重复目标阻断`
- Assertion scope: 两个序号绑定同一客户或请求含重复序号时 preview/submit 返回冲突；不产生重复定义、覆盖绑定或部分写入。
- Coverage note: 计划测试尚未创建。

### Requirement: 导入会员与空名称解析

#### Scenario: 非空会员只改目标关系

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::导入非空会员保留其它已有关系`
- Assertion scope: 已有甲乙后导入丙，只新增丙；再更新甲，只改甲的日期与金额；其它关系的 id、日期、金额保持，不删除、不重建乙等其它关系。
- Coverage note: 计划测试尚未创建；与空会员名用例分别覆盖。

#### Scenario: 空会员名不删除关系

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::空会员名不删除既有关系`
- Assertion scope: 会员名为空时只更新客户字段；既有 customer_membership、到期日、金额不变，不新增无名称定义。
- Coverage note: 计划测试尚未创建。

#### Scenario: 会员名大小写重音与共享定义

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::会员名trim大小写重音与共享定义`
- Assertion scope: 同批同名只一条定义；仅大小写/重音不同按不同名称接受；首尾空白 trim 后匹配；V65 列/唯一索引采用 utf8mb4_0900_as_cs。
- Coverage note: 计划测试尚未创建；不在运行时制造多条同名定义。

#### Scenario: 同批新会员名共享一次创建

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::同批新会员名共享定义`
- Assertion scope: 多个行使用同一新会员名只插入一条 membership；各客户关系按唯一组合挂接，摘要只计一次；不创建较早行会员。
- Coverage note: 计划测试尚未创建；唯一约束作为并发兜底。

## backend--customer-membership

### Requirement: 客户当前会员关系六字段与唯一组合

#### Scenario: 同一客户多个会员

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::导入会员关系保存六字段且组合唯一`
- Assertion scope: 两条关系并存，字段为 id/customer_id/membership_id/expires_on/benefits_saved_amount/updated_at；各自日期和精确金额；组合唯一。
- Coverage note: 计划测试尚未更新；金额按字符串/定点断言。

#### Scenario: 重复组合与非法引用

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::重复组合非法引用与非法金额拒绝`
- Assertion scope: 重复组合仍一行；不存在客户/会员 404；负金额或超过两位小数报字段错误，关系数不变。
- Coverage note: 计划测试尚未更新。

#### Scenario: 已过期日期仍只读可见

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::过期会员仍可读且无自动副作用`
- Assertion scope: expires_on 早于业务今天时关系仍存在；列表/详情仍返回到期日/金额，total 不减少；不自动删除、停用、屏蔽或新增通知/定时任务。
- Coverage note: 计划测试尚未创建；用户明确要求日期只记录。

### Requirement: 当前会员关系直接增删

#### Scenario: 新增幂等与移除重加

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::新增幂等移除重加空日期金额`
- Assertion scope: 重复加入一行；移除后物理不存在；重新加入新关系，expires_on/benefits_saved_amount 为空，updatedAt 为服务端毫秒。
- Coverage note: 计划测试尚未更新。

#### Scenario: 非创始人与非法引用拒绝

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::非创始人与非法引用拒绝`
- Assertion scope: 员工/仅查看/管理员写拒绝；不存在引用 404；关系数不变，不补写日期金额。
- Coverage note: 计划测试尚未更新。

### Requirement: 当前会员关系读取与稳定分页

#### Scenario: 多会员可见与第二页

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::多会员分页读取日期金额`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::会员关系JSON含日期金额不含权益正文`
- Assertion scope: 21 条按 updated_at DESC/id DESC 分页；员工只读名称、到期日、金额、更新时间；契约无权益正文/合同/资格。
- Coverage note: 计划测试尚未更新；金额为两位小数字符串，日期为 YYYY-MM-DD。

#### Scenario: 无权益授权不泄露

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::有客户关系无会员bool详情200键不存在列表403`
- Assertion scope: 无 can_view_membership 详情 200 且无 membershipBenefits 键；列表 403 无 total；无关系详情 403；客户端无隐藏组。
- Coverage note: 计划测试尚未更新。

## backend--membership

### Requirement: 会员定义由创始人维护

#### Scenario: 会员定义与客户投影分离

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/MembershipTest/MembershipMysqlTest.java::会员定义无权益正文且目录权限分离`
- Assertion scope: 创始人只维护名称；响应/数据库无 benefits_content；普通用户仅在有权限客户上下文读名称/日期/金额；目录 403。
- Coverage note: 计划测试尚未更新；删除字段无兼容读取。

#### Scenario: 会员定义长度边界

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/MembershipTest/MembershipMysqlTest.java::会员名称64边界与唯一冲突`
- Assertion scope: 64 码点接受；65/空白/trim 后重名拒绝且不部分写入；仅大小写/重音不同接受，首尾空白先 trim；被引用定义删除被拒绝；不存在权益正文长度边界。
- Coverage note: 计划测试尚未更新；V65 唯一约束和 409 需覆盖。

#### Scenario: 存量重名升级失败

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/MembershipTest/MembershipMigrationMysqlTest.java::存量重名升级失败`
- Assertion scope: 升级前存在 trim 后重名/大小写重音相同数据时迁移失败并报告；不建立半成品唯一约束、不静默合并；清理后可重跑成功。
- Coverage note: 计划测试尚未创建；不在运行时制造多条同名定义。

## frontend--admin-operation-audit

### Requirement: 已知日志动作的中文映射

#### Scenario: 现有动作码完整映射

- Test/check:
  - [ ] `pandora_actions/test/admin/audit/audit_models_test.dart::CUSTOMER_IMPORT中文动作标签`
- Assertion scope: CUSTOMER_IMPORT 显示“客户批量导入”；既有人重复职、客户会员新增/移除等标签保留；未知码原样。
- Coverage note: 计划测试尚未更新。

#### Scenario: 批量导入动作可筛选

- Test/check:
  - [ ] `pandora_actions/test/admin/audit/admin_audit_controller_test.dart::批量导入动作筛选与空目标展示`
- Assertion scope: 选择客户批量导入只查询 CUSTOMER_IMPORT；空 targetId 不渲染伪造客户/批次链接；计数摘要可读。
- Coverage note: 计划测试尚未创建。

## frontend--field-customer-detail

### Requirement: 当前会员关系与四项授权由创始人维护

#### Scenario: 多会员新增与移除

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_membership_test.dart::当前会员显示到期日金额不含权益正文`
  - [ ] `pandora_actions/test/field/customers/customer_membership_test.dart::当前会员多选无重复移除重加`
- Assertion scope: 列表显示多个会员及到期日/金额；无合同/资格/权益正文；移除后总数减少且甲消失；重新加入两个字段为空、无重复关系、无停用/历史行。
- Coverage note: 计划测试尚未更新。

#### Scenario: 四项授权与姓名

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_user_access_test.dart::四项授权与真实姓名`
- Assertion scope: 新增四项默认关闭；名单真实姓名，停用用户保留姓名，缺失引用“未知人员”；仍为四项 bool。
- Coverage note: 计划测试沿用现有行为，不改授权语义。

### Requirement: 普通人员可见当前会员关系不被管理入口隐藏

#### Scenario: 仅会员 bool 与无 bool

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_detail_page_test.dart::无会员bool不构建会员组`
  - [ ] `pandora_actions/test/field/customers/customer_membership_test.dart::只读会员显示日期金额不含权益正文`
- Assertion scope: 有会员 bool 只读展示名称、到期日、金额，无维护/正文占位；无 bool 时组键完全不存在。
- Coverage note: 计划测试尚未更新。

#### Scenario: 第二页与切客户不串数据

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_membership_test.dart::当前会员第二页与切客户`
- Assertion scope: 第二页按服务端顺序追加且 total 正确；金额/日期精确；切客户后旧响应不写入。
- Coverage note: 计划测试尚未创建切客户部分。

## frontend--field-customer-list

### Requirement: 创始人导入入口与必需列

#### Scenario: 创始人选择含必需列的文件

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::创始人导入入口与必需列`
- Assertion scope: 创始人列表有导入；管理员/员工无；选择合法文件打开草稿；无关订单列缺失、为空或存在额外无关表头都不阻止，未用列不校验非空。
- Coverage note: 计划测试尚未创建；使用注入 picker/parser。

#### Scenario: 缺少必需映射列

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::缺少必需列不生成草稿`
- Assertion scope: 缺少/重复必需列或空表头显示可恢复错误，不生成、不 preview/submit；已有草稿重选失败保留。
- Coverage note: 计划测试尚未创建。

### Requirement: 精确解析与固定映射

#### Scenario: 大整数 ID 与精确金额

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::大整数序号与精确金额`
- Assertion scope: 超出 JS 安全整数的序号以完整字符串保存和提交；金额 `123456789.10` 精确保留；不出现浮点尾差/科学计数法。
- Coverage note: 计划测试尚未创建；需直接构造 OOXML 原始数值文本。

#### Scenario: 完整 20 列表头映射

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::完整20列映射与九列忽略`
- Assertion scope: 一次完整 fixture 断言用户名称/会员备注/收货人/手机号/收货地址/统计/到期日/金额逐项映射；九个订单列不进入客户、会员或关系；下单时间只用于本次选新，不写客户表。
- Coverage note: 计划测试尚未创建；fixture 必须含真实 20 个列名。

#### Scenario: 墙钟时间与未映射列

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::墙钟与忽略订单列`
- Assertion scope: `2026-10-01 08:30:00` 作为文件墙钟只用于本次选新；订单金额/支付状态等未映射列不显示、不校验非空、不写业务；下单时间不提交客户表。
- Coverage note: 计划测试尚未创建。

#### Scenario: 非法数字阻断了行

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::非法数字阻断行`
- Assertion scope: 非正整数/超长序号、超 2 位小数/负数/非数字金额、非整数次数、非法日期/时间都显示行错误，不静默取整/四舍五入/转 0。
- Coverage note: 计划测试尚未创建；逐类至少一个断言。

### Requirement: 序号选重与行级冲突

#### Scenario: 不同时间取更晚

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::同序号取更晚`
- Assertion scope: 草稿只保留更晚整行，较早客户/会员/金额不出现；不同序号全保留。
- Coverage note: 计划测试尚未创建。

#### Scenario: 同时间不同数据与缺失时间

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::同时间或缺失时间行级冲突`
- Assertion scope: 冲突行默认 included 并提示编辑时间或排除；未解决不能提交；不静默选择/合并。
- Coverage note: 计划测试尚未创建；覆盖编辑时间和排除两条解决路径。

#### Scenario: 完全相同行折叠

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::完全相同行折叠`
- Assertion scope: 映射字段和时间相同的重复行只显示一行，不重复提交。
- Coverage note: 计划测试尚未创建。

### Requirement: 紧凑可编辑草稿

#### Scenario: 编辑全部字段与默认类型

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::草稿默认类型备注与单元格编辑`
- Assertion scope: 新客户默认普通、备注空且可编辑；既有客户类型/备注回填；点击单元格只改该格；客户端/会员/统计/时间字段齐全。
- Coverage note: 计划测试尚未创建。

#### Scenario: 首列图标无额外文字

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::首列图标并排无可见小字`
- Assertion scope: 未匹配行排除与绑定图标间距 4、仅 tooltip/语义无可见小字；已匹配只有排除；命中≥28；无状态/图例列。
- Coverage note: 计划测试尚未创建；默认 included 由 X 未点击时提交集合断言。

### Requirement: 三会员格状态色与行级覆盖

#### Scenario: 每行三会员格同色，三行分别为新/绑/更新

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::三行三会员格同色且优先整行绿`
- Assertion scope: 三行分别命中新定义/自动绑定/更新；每行会员名称、到期日、金额三格同色，三行的会员三格依次为浅黄/浅蓝/浅绿，不被整行客户绿覆盖；非会员格保持整行浅绿；不出现单行三色；无颜色说明列。
- Coverage note: 计划测试尚未创建；颜色断言带 tooltip/语义。

#### Scenario: 未匹配与绑定

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::未匹配绑定与行色`
- Assertion scope: 未匹配无特殊行色；绑定后非会员格整行绿，三个会员格仍按该行唯一状态同色；不误写其它客户。
- Coverage note: 计划测试尚未创建。

### Requirement: 草稿提交与失败恢复

#### Scenario: 去重后的最新行写入

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::去重最新行写入`
- Assertion scope: 同序号不同时间只提交较晚行；客户和会员三字段都取该行，不保留较早行会员；成功摘要只计一次创建/更新。
- Coverage note: 计划测试尚未创建。

#### Scenario: 成功刷新

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::提交成功刷新`
- Assertion scope: 只提交 included 行；显示创建/更新/绑定摘要；清空草稿并刷新列表；不显示旧错误。
- Coverage note: 计划测试尚未创建。

#### Scenario: 失败保留与迟到隔离

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::提交失败保留与迟到隔离`
- Assertion scope: 400/409 保留全部草稿、X 状态、绑定并定位错误；退出/换账号关闭，迟到结果不显示。
- Coverage note: 计划测试尚未创建；需真实 SessionBoundRoute+SessionGate。

### Requirement: 会员目录子流程静态校验

#### Scenario: 边界输入不请求

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::会员目录名唯一无权益正文`
- Assertion scope: 64 码点接受；65/空白/重名提示不请求；会员请求体无权益正文；非法客户字段/手机号不请求。
- Coverage note: 计划测试尚未更新；删除 4000/4001 断言。

#### Scenario: 草稿与权限变化

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::会员目录失败保留失权`
- Assertion scope: 请求失败保留会员名称草稿；失权不发送请求/不缓存成功；目录无权益正文。
- Coverage note: 计划测试尚未更新。

## standard--frontend-visual-style

### Requirement: 客户导入草稿首列图标不显示常驻小字

#### Scenario: 草稿首列图标有语义无小字

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::首列图标例外不影响其他动作小字`
- Assertion scope: 导入草稿首列图标无底部可见小字，仍有 tooltip/读屏名称和至少 28 命中；页眉/其他操作图标保留既定小字，例外不外溢。
- Coverage note: 计划测试尚未创建；需对比草稿外的一个标准操作图标。
