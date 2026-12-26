# Test Plan

## standard--backend-resource-identifiers

### Requirement: 三类资源以 UUID 作为主标识与外部标识

#### Scenario: 客户、任务、用户 UUID 往返

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidMigrationMysqlTest.java::三类核心表主键为CHAR36且生成UUID
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidJpaMappingTest.java::UUID主键与引用字段实库往返
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::客户UUID在详情列表和PATCH中往返
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::任务UUID在创建详情和列表中往返
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::用户UUID在详情和会话中往返
  - [ ] pandora_actions/test/customer_api_contract_test.dart::生成客户端三类UUID为String数值ID保持int
  - [ ] pandora_actions/test/field/task_detail/task_detail_models_test.dart::生成任务与人员UUID字段为String
- Assertion scope: 创建客户/任务/用户后返回 36 位小写 UUID；详情、列表、路由再次读取同一 UUID；数据库主键/引用列为 CHAR(36)；OpenAPI/重新生成客户端中三类 ID 为 String，数值 ID 保持 int。
- Coverage note: 现有定位均为 Long 断言，需按 UUID fixture 改写；JPA 映射需在真实 MySQL 上确认 `@JdbcTypeCode(SqlTypes.CHAR)` 覆盖 ID 生成与查询绑定。

#### Scenario: 数值与短前缀不当作 ID

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidApiContractTest.java::数字旧ID短前缀和非UUID路径返回400
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidApiContractTest.java::path-query-json-batch拒绝大写32位短分段花括号空白
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidApiContractTest.java::合法UUID不存在返回404无权403
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::客户数字ID不再命中
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::任务短前缀不命中
- Assertion scope: 数字、旧 Long、6 位前缀、非 UUID 字符串，以及大写、32 位无连字符、`1-1-1-1-1` 短分段、花括号、空白，在 path/query/JSON/batch 四种入口均返回 400 VALIDATION_FAILED；格式合法但不存在的 UUID 返回 404，无权 403；不经过 Long.parseLong、不按前缀查询、不命中其它资源。

#### Scenario: 其它资源自身 ID 不随迁

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidMigrationMysqlTest.java::membership-goal-journal-comment等自身ID仍为数值
  - [ ] pandora_server/src/com/pandora/server/tests/shared/TaskSchemaContractTest.java::activeTablesHaveEntityAndRepository
- Assertion scope: department/team/membership/goal/journal/comment/notification/合同自身主键仍为数值；只有指向客户/任务/用户的列改 UUID；31 表实体/仓储清单不漂移。

### Requirement: 所有指向三类资源的引用同步为 UUID

#### Scenario: 引用列与主键同型

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidMigrationMysqlTest.java::25张引用表列类型与外键全部为UUID
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidMigrationMysqlTest.java::精确列名attempt_id-read_at-deleted_at-disabled_at
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidMigrationMysqlTest.java::改列NULL_NOT_NULL逐项保持且仅SYSTEM_actor新增nullable
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidMigrationMysqlTest.java::task_version外键保留CASCADE其余保留原动作
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidMigrationMysqlTest.java::无BIGINT残留与无旧映射备份表
- Assertion scope: 25 张含引用的当前表对应列为 CHAR(36)/VARCHAR(64)（多态）；精确列名含 `ai_report_attempt.attempt_id`、`notification_user.read_at/deleted_at`、`customer_user.disabled_at`、`customer_task.disabled_at`；逐项比对 D2 完整可空性矩阵：leader_id、reviewer_id、processed_by、审计 target/related、pending_task_id 和 task_home_slot.task_id 保持可空，task_user/customer_user/customer_task/task_version/employee_contract 等引用非空；仅 SYSTEM actor 改 nullable CHAR(36)；外键动作逐条保留；不存在旧 BIGINT 同类引用、旧映射/备份表或悬空外键；6 张无关表保持原类型。

#### Scenario: 权限 self/hie 与批量筛选

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionBoundaryContractTest.java::UUID本人与下级集合命中同一组织路径
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskPermissionTest.java::UUID负责人和关联人集合权限
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::UUID客户关联集合分页与total
  - [ ] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserApiTest.java::UUID userIds批量替换
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidApiContractTest.java::userIds与taskIds批量UUID及非法400
- Assertion scope: self/hie、任务负责人、关联人、客户有效关联、批量 userIds/customerIds/taskIds 在服务端以 UUID 集合/绑定执行；空集、重复、不匹配不误命中；无 Long 转换。

#### Scenario: 排序与检索稳定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidSortSearchMysqlTest.java::UUID排序有业务时间兜底且跨页不重不漏
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSearchSqliteTest.java::UUID任务搜索与排序
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::UUID用户搜索与排序
- Assertion scope: 完整 UUID 可检索；短前缀/数值不命中；列表以既有业务时间/版本/名称为主排序，UUID 只作并列兜底；两次请求稳定、跨页不重不漏。

### Requirement: 多态 target 按资源类型编解码

#### Scenario: TASK 用 UUID、JOURNAL 用数值

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceRefCodecTest.java::TASK编码UUID-JOURNAL编码十进制
  - [ ] pandora_server/src/com/pandora/server/tests/CommentTest/CommentApiTest.java::任务与日志评论targetId类型化
  - [ ] pandora_server/src/com/pandora/server/tests/TagTest/TagTargetUuidHttpTest.java::任务与日志标签targetId类型化
- Assertion scope: 同一 target_id 列为任务写 36 位 UUID、日志写无前导零十进制；读取还原同类型；任务/日志评论与标签可共存，不串型。

#### Scenario: 通知与审计多态往返

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/NotificationApiMysqlTest.java::UUID任务与数值日志通知targetId
  - [ ] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::UUID资源与数值资源target-relatedId
  - [ ] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::CUSTOMER_USER目标数值关系id与UUID用户related
- Assertion scope: 通知 TASK 为 UUID、JOURNAL 为数值；审计 target/related 的 USER/TASK/CUSTOMER 为 UUID，DEPARTMENT/TAG/JOURNAL/CUSTOMER_USER/EMPLOYEE_CONTRACT 等为数值；`CUSTOMER_USER` 目标保留关系行数值 id、related 用户为 UUID 时仍类型对应；响应字符串与类型标签一致。

#### Scenario: 类型与格式不匹配拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceRefCodecTest.java::TASK给数字-JOURNAL给UUID-未知类型均拒绝
  - [ ] pandora_server/src/com/pandora/server/tests/CommentTest/CommentApiTest.java::targetType与targetId错配400
- Assertion scope: TASK 数字、JOURNAL UUID、大写/无连字符 UUID、前导零/负数/非数字数值、未知 targetType 均返回 HTTP 400 VALIDATION_FAILED；不写入、不强转。

### Requirement: 会话主体与当前操作者使用 UUID

#### Scenario: 登录、刷新与撤销使用 UUID

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::登录刷新撤销共享UUID主体
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::auth_session user_id为UUID且刷新不改主体
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/SessionBoundaryContractTest.java::UUID主体失效与撤销边界
- Assertion scope: 登录响应 AuthUser.userId 为 UUID；刷新/撤销/当前会话/当前操作者读同一 UUID；无 JWT subject、无 Long 解析；停用/撤销后旧会话不可用。

#### Scenario: 初始化不硬编码

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/BootstrapAdminRunnerTest.java::引导管理员获得随机UUID且非1或2
  - [ ] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::创始人UUID fixture权限不依赖自增顺序
- Assertion scope: 既有 BootstrapAdminRunner 只创建 ADMIN，获得随机 UUID；创始人为 UUID fixture；不写死 1/2，不新增创始人部署配置/引导系统；权限仍由职位矩阵判定。

#### Scenario: 头像与合同附件归属使用 UUID

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeysTest.java::UUID用户头像Key归属往返
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::UUID操作者与员工附件凭据归属往返
- Assertion scope: 头像用户路径段保持完整 UUID；劳动合同 `receipt.objectKey()` 的 `employee-contracts/{userId}/...` 用户段为完整 UUID；合同凭据 actor/user 两段往返同一 UUID 并按值相等核验，错误用户拒绝；合同自身 id、size/issued/expires 保持数值，原签名/有效期与失败清理断言保留，不接受旧数字主体。

### Requirement: 前向迁移不保留旧 ID 双轨

#### Scenario: 受影响假数据清空且固定行保留

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidMigrationMysqlTest.java::受影响表清空与固定行保留
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidMigrationMysqlTest.java::department-team行保留但leader置空
- Assertion scope: 三类资源及引用表旧行清空/重写；task_home/goal_home/tag/membership/role_permission 固定行仍在；department/team 自身行保留但 leader 为空；无映射/备份表。

#### Scenario: 无双轨与旧入口

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidMigrationMysqlTest.java::无旧BIGINT列无displayUid无映射备份
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidApiContractTest.java::旧数字路由400或404
  - [ ] pandora_actions/test/customer_api_contract_test.dart::生成客户端三类UUID为String数值ID保持int
- Assertion scope: 迁移后 schema 无旧 BIGINT 主键/引用列、无 ID 映射/备份、无 displayUid；启动校验只拒绝旧 schema；旧数值路由由 API 测试返回 400/404，生成客户端在契约测试中验证 UUID String；不要求启动扫描路由或客户端源码。

### Requirement: 权限种子与资源标签保持不变

#### Scenario: 权限标签与矩阵不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::UUID迁移前后role_permission逐行一致
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::cust-memb-ectr-audt标签不变
- Assertion scope: cust/memb/ectr/audt 等资源标签、职位矩阵、disabled 值逐行不变；UUID 迁移不覆盖、不删种、不新增权限行。

#### Scenario: 初始化仍走矩阵与 UUID

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/BootstrapAdminRunnerTest.java::UUID初始化后仍按矩阵判定
  - [ ] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::UUID操作者矩阵结果不变
- Assertion scope: 仅既有 ADMIN 引导与创始人 UUID fixture 获得 UUID，权限仍由职位矩阵与业务锚点决定；不新增创始人引导配置，不因 ID 形式改变 allow/deny。

## frontend--resource-id-display

### Requirement: 三类资源 ID 显示前六位且姓名不被替代

#### Scenario: 客户、任务、用户短前缀

- Test/check:
  - [ ] pandora_actions/test/core/ui/resource_id_test.dart::三类UUID显示前六位并保留姓名标题
  - [ ] pandora_actions/test/field/customers/customer_detail_page_test.dart::客户与授权人员ID短前缀
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::任务与人员ID短前缀
  - [ ] pandora_actions/test/admin/personnel/personnel_detail_test.dart::人员ID短前缀
- Assertion scope: 客户/任务/用户 ID 显示 6 位前缀；姓名/任务名仍主文本；列表不要求新增 ID 复制，详情使用共享复制组件；其它资源 ID 未被误截。

#### Scenario: 列表不新增 ID 复制

- Test/check:
  - [ ] pandora_actions/test/core/ui/resource_id_test.dart::列表不新增ID复制入口
  - [ ] pandora_actions/test/field/customers/customer_list_page_test.dart::客户列表短前缀且不新增ID复制
  - [ ] pandora_actions/test/admin/personnel/personnel_list_test.dart::人员列表短前缀且不新增ID复制
  - [ ] pandora_actions/test/field/task_overview/task_table_test.dart::任务列表短前缀且不新增ID复制
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::通知列表短前缀且不新增ID复制
  - [ ] pandora_actions/test/admin/audit/audit_table_test.dart::审计列表短前缀且不新增ID复制
- Assertion scope: 客户/任务/人员列表及日志/通知列表只呈现 6 位前缀；不要求新增 ID 复制按钮/图标，也不删除既有审计文本复制等与 ID 展示无关的能力；完整 ID 在详情可复制。

#### Scenario: 复制完整值且只有图标

- Test/check:
  - [ ] pandora_actions/test/core/ui/resource_id_test.dart::详情复制图标写入完整UUID且无可见配文
  - [ ] pandora_actions/test/core/ui/resource_id_test.dart::tooltip与语义标签含完整ID
- Assertion scope: 详情点击复制后剪贴板为完整 UUID（无省略号/前缀）；按钮只有 icon，无可见“复制”文字；tooltip/Semantics 可读完整 ID；成功反馈简短。

#### Scenario: 六位相同不混认

- Test/check:
  - [ ] pandora_actions/test/core/ui/resource_id_test.dart::两个同前缀UUID仍按完整值区分
  - [ ] pandora_actions/test/field/navigation/resource_id_routing_test.dart::同前缀客户或任务不互相命中
- Assertion scope: 两个前 6 位相同的 UUID 在列表中各有正确短前缀，详情各自使用完整 UUID 复制；选择、删除、路由使用完整 UUID；不因前缀相同合并或误选。

### Requirement: 路由与查找只接受完整 UUID

#### Scenario: 短前缀路由不命中

- Test/check:
  - [ ] pandora_actions/test/field/navigation/resource_id_routing_test.dart::短前缀数字旧ID与非UUID不路由
  - [ ] pandora_actions/test/admin/personnel/task_history_routing_test.dart::短前缀任务ID不请求
- Assertion scope: 6 位前缀/旧数字/非 UUID 按 400/格式错误拒绝，不发送前缀查找或 Long 转换请求；完整 UUID 不存在按 404/不存在显示；两者不互相冒充，不落到同前缀另一资源。

#### Scenario: 完整 ID 深链与返回

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_navigation_test.dart::完整UUID深链返回原来源
  - [ ] pandora_actions/test/field/task_detail/task_navigation_test.dart::完整UUID任务深链与返回
- Assertion scope: 完整 UUID 写入路由并可刷新/返回原来源；不把短前缀写回 URL/请求；详情与列表标识一致。

### Requirement: 其它资源 ID 与日志/通知编号按类型显示

#### Scenario: 审计日志类型化编号

- Test/check:
  - [ ] pandora_actions/test/admin/audit/resource_id_display_test.dart::审计UUID目标短前缀数值目标完整
  - [ ] pandora_actions/test/admin/audit/audit_table_test.dart::目标与关联编号按类型显示
- Assertion scope: 审计中 USER/TASK/CUSTOMER 目标只显示 6 位，DEPARTMENT/TAG/JOURNAL 等完整显示；不要求新增 ID 复制，既有审计复制保留；目标类型与编号对应，不串型。

#### Scenario: 通知任务与日志编号

- Test/check:
  - [ ] pandora_actions/test/field/notifications/notification_resource_id_test.dart::任务通知短前缀日志通知完整
  - [ ] pandora_actions/test/field/notifications/notification_pages_test.dart::通知自身id不截断
- Assertion scope: 任务通知 targetId 只显示 6 位，日志 targetId 完整显示；不要求新增 ID 复制；notification.id 等其它编号不截断。

### Requirement: 共享复制组件与可访问性

#### Scenario: 共享组件与语义

- Test/check:
  - [ ] pandora_actions/test/core/ui/resource_id_test.dart::详情复用同一ResourceId组件且列表不新增ID复制
  - [ ] pandora_actions/test/core/ui/resource_id_test.dart::辅助技术读取完整UUID而非仅前缀
- Assertion scope: 客户/任务/用户详情使用同一复制组件；列表只显示短前缀、不要求新增 ID 复制，既有无关复制保留；复制控件是共享 PaperIconButton、glyph 为 PaperGlyph.copy、label 为 null 且不使用 Material IconButton；tooltip/Semantics 含“复制完整ID”和完整 UUID；辅助技术不只拿到 6 位前缀。

#### Scenario: 复制失败与成功

- Test/check:
  - [ ] pandora_actions/test/core/ui/resource_id_test.dart::复制成功短反馈且不跳转
  - [ ] pandora_actions/test/core/ui/resource_id_test.dart::剪贴板不可用提示失败且不伪造成功
- Assertion scope: 成功显示简短反馈、不跳转；失败给出可理解提示、保留页面和完整值可重试；不声称已复制。

## backend--task

### Requirement: 任务集合按目标人员有效关联过滤

#### Scenario: 上级查看目标人员的月任务
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::UUID associatedUserId月任务筛选
- Assertion scope: 完整 UUID 目标人员的有效关联任务被筛出，分页/total/状态/时间/排序同源；数字/短前缀不命中。

#### Scenario: 未关联的任务不混入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::UUID目标人员历史创建但未关联不混入
- Assertion scope: 目标人员仅因创建人不进入集合；只有有效 task_user 关联任务进入。

#### Scenario: 目标人员无任务
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::UUID目标人员空分页total零
- Assertion scope: 合法 UUID、有查看权但无关联任务时返回成功空分页和 total=0。

#### Scenario: 参数冲突
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::UUID associatedUserId与associatedOnly冲突400
- Assertion scope: 同时给出两个参数返回 400 VALIDATION_FAILED，不读取任务集合。

#### Scenario: 旧调用不变
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::不提供associatedUserId时既有筛选不变
- Assertion scope: 缺省参数时 associatedOnly/权限/状态/日期/排序/分页行为不变。

#### Scenario: 非法 UUID 与不存在用户
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidApiContractTest.java::associatedUserId数字短前缀400合法不存在404
- Assertion scope: 数字/短前缀/非 UUID 参数 400；合法 UUID 但用户不存在/停用 404；不按 Long 或前缀查找。

### Requirement: 创建任务可原子写入客户关联

#### Scenario: 合法客户随创建一次写入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::UUID合法客户随创建写入
- Assertion scope: 两个客户 UUID 在同一事务内生成 task、task_user、tag_target、customer_task；创建后详情可读到客户；无创建后绑定调用。

#### Scenario: 任一客户无权时整单回滚
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::UUID任一客户无权整单回滚
- Assertion scope: 不存在/已撤销授权/非本人有效关系的客户 UUID 使整单 400 `VALIDATION_FAILED(customerIds)`；任务、关联、标签、客户关系与审核/通知事实均无记录。

#### Scenario: 空或缺省客户不建立关系
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::UUID空数组或缺省customerIds不建关系
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/TaskApiTest.java::UUID创建请求解析可选customerIds
- Assertion scope: 省略和 `[]` 都创建成功且 customer_task 计数 0；可选字段不被误判为必填。

#### Scenario: 仅重复标识去重后建立一条
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::UUID重复customerIds去重后写一条
- Assertion scope: `[X,X]` 去重为 `[X]`，成功后 customer_task 恰一条且 customer_id=X；不是 0 条或 2 条。

#### Scenario: 混合重复标识保序去重
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::UUID混合customerIds按首次出现保序
- Assertion scope: `[X,Y,X,Z]` 按首次出现去重为 `[X,Y,Z]`，建立三条关系；不按 UUID 排序、不重复写 X。

#### Scenario: 任务 edit 失败不伪装成客户错误
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::UUID客户有效但task edit冲突保持状态冲突
- Assertion scope: 客户授权均有效但事务内 task edit 复核失败时返回既有状态冲突/权限错误，`error.fields.customerIds` 不存在，任务与客户关系回滚。

#### Scenario: 创始人也不扩大客户范围
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::UUID创始人不能使用全量客户
- Assertion scope: 创始人提交本人 customer_user 之外的客户时整次创建失败，不因客户管理权限/组织范围/目录可见性获得例外。

#### Scenario: 客户写入不触发重审或通知
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::UUID客户写入不改变审核与通知
- Assertion scope: 创建后状态、负责人、审核轮次、通知数量与不带客户的合法创建一致；客户关系不追加审核、验收或客户通知。


## backend--comment

### Requirement: 评论以目标和作者持久化

#### Scenario: 保存真实作者
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CommentTest/CommentTargetUuidTest.java::任务UUID与日志数值target保存真实作者
- Assertion scope: TASK 评论 target_id 为规范 UUID、JOURNAL 为十进制字符串；作者/创建时间来自服务端；不接受伪造作者或删除标记。

#### Scenario: 非法输入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CommentTest/CommentTargetUuidTest.java::TASK非UUID与JOURNAL非正整数均400
- Assertion scope: 目标类型未知、TASK 非 UUID、JOURNAL UUID/非正整数、空白/超长正文返回 400；合法 UUID 但目标不存在/不可见按 404/403，不写评论。

#### Scenario: 历史已删除记录不恢复
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CommentTest/CommentAppendOnlyContractTest.java::旧disabled评论不恢复且无删除入口
- Assertion scope: 旧 disabled 仅过滤，不恢复；新评论仅追加；无设置/恢复/清理方法。

## backend--ai-report

### Requirement: 报告输入识别日志正文与引用上下文

#### Scenario: 有效正文和引用可读
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportJournalContextTest.java::UUID任务引用只返回白名单上下文
- Assertion scope: 引用数组为规范任务 UUID；模型得到正文与名称/状态/起止时间，不含尾注、快照、详情、创建者或关联人；无日志写入。

#### Scenario: 无权限或不可用引用不泄露
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportJournalContextTest.java::重复非UUID不可见超限引用计数且不泄露
- Assertion scope: 重复/非 UUID/旧数字 ID 计 invalidOrDuplicate，不可见/已删除计 unavailable，超限计 truncated；只进安全日志；普通旧正文不查询不写入；非 403/404 向上失败。

## backend--customer-task

### Requirement: 关系候选与分页排序明确

#### Scenario: 解绑后重绑保留唯一行
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::UUID客户任务解绑重绑复用唯一行
- Assertion scope: 同一客户/任务 UUID 解绑重绑复用关系主键，仅更新绑定事实/清失效；不重复、不改任务版本/审核。

#### Scenario: 分页补序与候选输入边界
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::UUID客户与用户字典序分页及候选关键词边界
- Assertion scope: 客户/用户 UUID 字典序稳定分页，同名补序不重不漏；候选关键词 128 可查、129 返回字段错误。

#### Scenario: 非法 UUID 与不存在引用
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/ResourceUuidApiContractTest.java::customer-task非法UUID400不存在404无权403
- Assertion scope: customer_id/task_id/user_id 为数字/短前缀/非 UUID 时 400；合法但不存在 404；无权 403；不按 Long/前缀或另一资源兜底。

## standard--backend-data-model-common

### Requirement: 旧归属模型一次性退役与审计导出

#### Scenario: 预检未裁决不进入正式迁移
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [ ] scripts/ci/tests/test_organization_migration.py::MigrationGate.test_inactive_organization_slots_require_explicit_decision
- Assertion scope: 未裁决/BLOCK 行使预检失败且不进入正式迁移；补齐并重跑通过后才迁移。

#### Scenario: 系统迁移操作者审计可读
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/OrganizationAuditActorTest.java::systemMigrationActorUsesNullUuidAndSnapshots
  - [ ] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditLogApiTest.java::systemActorNullUuidNotMatchedByRealUserFilter
- Assertion scope: `actor_user_id` 为 NULL，响应 `actorUserId=null`、`actorName='数据迁移'`、`actorPosition='SYSTEM'`；不按真实用户查询、不参与登录/权限/组织、不被真实 actor 过滤命中；无数字 0 主体。

#### Scenario: 导出成功后才删表
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 旧归属行全部导出且审计写入成功后才回填/删表；任一行导出失败不进入结构变更。

#### Scenario: 异常未裁决中止
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
  - [ ] scripts/ci/tests/test_organization_migration.py::MigrationGate.test_inactive_organization_slots_require_explicit_decision
- Assertion scope: 多归属/无唯一部门/团队部门不一致/负责人槽失配且无裁决时失败，输出可定位清单，不自动择一。

#### Scenario: 裁决应用后退役
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 单值写入、旧表导出/删除、旧代码引用移除在同一发布序列完成，审计保留。

#### Scenario: 半模型不开放
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/OrganizationSchemaReadinessTest.java::legacyOrIncompleteSchemaFailsClosed
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 旧表/未完成标记使启动检查失败，不提供旧表读取、双写补偿或兼容开关。

#### Scenario: 空库先建立不可变迁移基线
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 空库先重放既有迁移至 V48，再预检/V49–V52；空集合导出成功且无须虚构裁决或创始人任务，最终旧表不存在、新结构合法才启动。

#### Scenario: 中断后只向前恢复
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::emptyBaselinePreflightAndForwardRecovery
- Assertion scope: 中断后保持关闭，按导出审计/裁决/阶段幂等续跑；不重建已删旧表、不重复导出、不恢复旧代码或双读，全部校验通过才开放。
