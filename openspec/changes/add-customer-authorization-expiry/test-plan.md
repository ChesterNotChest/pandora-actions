# Test Plan

## backend--customer-user

### Requirement: 显式授权与四项查看范围

#### Scenario: 默认只见基本信息

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::默认只见基本信息
- Assertion scope: 按新创建入口建立一条收回时间在未来的授权；四项 false；目标用户只见客户 id/名称/类型且不能编辑；名单返回该关系与真实姓名。
- Coverage note: 现有用例仍走旧 upsert/`set` 入口，需按创建/更新拆分更新后才能确认映射；当前不勾选。

#### Scenario: 撤销重授和组织变化

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::撤销重授和组织变化
- Assertion scope: 人工撤销只写首次 `disabled_at`；组织调动/复职不恢复；明确重授复用同一行；若 `revoke_at` 已过，本次必须给未来时间或显式 NULL（长期有效），省略不改变到期值且不能仅清 `disabled_at` 复活到期行，不产生第二行。
- Coverage note: 现有用例断言旧 `regrant` 清 `disabled_at` 的路径，需补收回时间冲突分支；未更新前不勾选。

#### Scenario: 普通人与管理员不能授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::普通人与管理员不能授权
- Assertion scope: 管理员/关联员工改 bool、改收回时间、为他人创建、撤销均 403；不产生授权、恢复、改期或代授权副作用；员工读名单 403。
- Coverage note: 现有用例覆盖 bool/撤销，未覆盖改收回时间；创建/更新入口拆分后需更新测试。

#### Scenario: 受控名单姓名与访问边界

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::授权分页带真实姓名
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserQueryCountTest.java::姓名投影一次查询不随人数线性增长
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserAccessHttpTest.java::创始人按客户读名单且员工不能列举
- Assertion scope: 创始人分页只返回该客户有效关系；每行 name 来自 app_user 真实姓名（停用用户也显示）；缺失引用 name 为空/前端中性未知人员；员工名单 403；无按用户或跨客户入口。
- Coverage note: 现有定位未覆盖 `includeInactive=true` 的三态维护名单；需更新后再确认。

#### Scenario: 收回时间边界与即时失权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::收回时间边界与即时失权
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtHttpTest.java::收回时间偏移与毫秒
- Assertion scope: `revoke_at < created_at` 返回 `VALIDATION_FAILED(revokeAt)` 且不写；设置为 `created_at`、过去 1 毫秒、未来 1 毫秒均可保存；`now < revoke_at` 有效，`now == revoke_at` 及之后按无授权；读取后行未改写；HTTP 输入带显式偏移、超过 3 位小数被拒、输出 UTC `Z` 毫秒。

#### Scenario: 收回时间为空长期有效与显式清空

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::NULL长期有效与显式清空
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserWriteSerializationTest.java::缺键显式NULL与非空
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtHttpTest.java::请求体三态
  - [ ] pandora_actions/test/api_field/customer_user_write_patch_test.dart::toJson三态
  - [ ] pandora_actions/test/api_field/customer_api_repository_test.dart::授权更新请求体三态
- Assertion scope: 创建省略/显式 NULL 都保存 NULL 并长期有效；更新省略保持原值；更新显式 NULL 清空且不恢复/改写 `disabled_at`；已人工撤销行清空后仍撤销；清空不触发物理删除；已到期非空值仍即时失权并等待清理。真实 JSON 缺键时后端 `hasRevokeAt=false`，显式 `null` 时 present=true 且清空，非空时 present=true 且设置；Dart `toJson` 分别缺 `revokeAt` 键/输出 `revokeAt:null`/输出 UTC 时间，MockClient 捕获的 PUT body 与之一致，仍走生成端点。

#### Scenario: 人工撤销动作不删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::人工撤销动作不删除
- Assertion scope: 人工撤销只写首次 `disabled_at`，关系行仍存在；重复撤销保持首次时刻；动作不调用物理删除；`revoke_at` 为空或未到期时行继续保留。

### Requirement: 自动到期清理的窄删除

#### Scenario: 到期清理包含已人工撤销行

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::到期清理包含已人工撤销行
- Assertion scope: 两条关系 `revoke_at` 均已到期，其中一条 `disabled_at` 非空；清理后两条都物理不存在；不因人工撤销保留过期行；其它客户/任务/通知行不变。

#### Scenario: 延期与删除并发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtConcurrencyMysqlTest.java::延期与删除并发
- Assertion scope: 更新先提交时清理锁后复核看到未来 `revoke_at` 并跳过；清理先删时更新锁后行不存在，统一返回 404 NOT_FOUND 且不重建；不会删除刚延期的行。

#### Scenario: 有界批次、游标推进与失败隔离

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::游标推进与失败隔离
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::逐行TransactionTemplate新事务
- Assertion scope: 每轮最多处理配置的批数×批量；扫描游标在每行后推进，最早一批全部失败时同轮后续到期行仍被处理；失败行下一轮重试；每行使用 `PROPAGATION_REQUIRES_NEW` 的真实新事务而非 self-invocation；失败不报成删除成功。

### Requirement: 创建、更新与重授分离

#### Scenario: 创建重复与更新缺失

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::创建重复与更新缺失
- Assertion scope: 同 `customer+user` 已有任意状态行时创建 409，关系行数不变；更新不存在（从未创建或已到期删除）返回 404，不插入；更新已撤销行仍保持 `disabled_at`；错误码稳定。

#### Scenario: 重授时收回时间已过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::重授时收回时间已过
- Assertion scope: 对 `disabled_at` 非空且 `revoke_at` 已过的现存行，未给未来 `revoke_at` 或 NULL 的显式重授返回 409，不清 `disabled_at`、不产生有效授权；同次给未来时间或 NULL 才成功且仍为同一行。

#### Scenario: 迟到更新不重建

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtConcurrencyMysqlTest.java::迟到更新不重建
- Assertion scope: 关系被到期清理删除后提交更新返回 404，关系仍不存在；不静默创建、不复用旧 id、不写审计成功记录。

### Requirement: 授权维护名单区分三态

#### Scenario: 有效、撤销与到期待清理分页

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::有效撤销与到期待清理分页
- Assertion scope: 默认名单只含有效行；`includeInactive=true` 返回有效/人工撤销/已到期三态，字段 active/disabledAt/revokeAt 正确；按 userId/id 稳定分页，total 一致。

#### Scenario: 非创始人不能读取三态名单

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserAccessHttpTest.java::非创始人不能读取三态名单
- Assertion scope: 管理员/员工请求 `includeInactive=true` 返回 403；不返回撤销/到期行；无按用户/跨客户入口。

### Requirement: 共用有效授权谓词

#### Scenario: 客户目录与详情即时收束

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::到期后客户目录与详情即时收束
- Assertion scope: 到达 `revoke_at` 后，原用户在列表、搜索、详情和 total 中立即被排除；清理未运行也相同；旧响应不恢复授权。

#### Scenario: 任务候选、绑定与创建任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::到期后任务候选与绑定拒绝
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/TaskCreateCustomerTransactionMysqlTest.java::到期客户创建任务整单失败
- Assertion scope: 到期后任务客户候选不返回该客户；绑定返回 403；创建任务返回 `VALIDATION_FAILED(customerIds)`，任务、关联、初始标签、客户关系和审核/通知事实全部回滚。

#### Scenario: 会员读取与过期授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::到期后会员读取拒绝
- Assertion scope: 仅有会员 bool 的用户到期后读取客户会员列表返回 403；不返回名称、权益或 total；清理未运行也相同；`mng` 读取不受个人授权影响。

## standard--backend-data-model-common

### Requirement: 实体与关系只做逻辑删除并保留历史

#### Scenario: 删除即标记

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::completionPreservesTaskAndAssociations
- Assertion scope: 任务完成保留负责人、关联、完成状态与时间；结构检查确认无独立删除能力；本变更不扩展任务删除实现。
- Coverage note: 复用主 test-plan 已确认的既有映射；本变更未改动任务实体。

#### Scenario: 数据访问层仅保留窄删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::仓储仅暴露deleteByCustomerIdAndMembershipId且无通用delete
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::仓储仅暴露到期条件删除
- Assertion scope: 客户当前会员关系仅暴露按客户+会员删除；customer_user 仅暴露带 `revoke_at IS NOT NULL AND revoke_at <= now` 的到期删除；不存在通用 `delete`、按主键或批量删除；`task_user` 显式移除仍置失效保留。
- Coverage note: 现有会员仓储映射保留；customer_user 窄删除待新用例创建后确认。

#### Scenario: 显式手动关系行物理移除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::removingAssigneeClearsItsDisplayOrder
- Assertion scope: 手动移除 `task_user` 只置失效并保留行，用户与任务实体保留；不存在业务实体物理删除路径。
- Coverage note: 复用主 test-plan 已确认映射；本次不改 task_user。

#### Scenario: 客户当前会员关系物理删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::移除关系物理删除且无停用历史
- Assertion scope: 按客户+会员组合移除时关系行物理不存在；不写停用/合同/历史；同客户其它会员关系、客户和会员定义不变。
- Coverage note: 复用主 test-plan 已确认映射；本次不改 customer_membership。

#### Scenario: 自动失效不是物理删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departmentArchiveClearsOrdersWithoutNotificationRefresh
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::人工撤销只写disabled_at
- Assertion scope: 离职、团队停用、部门归档、组织移动和 customer_user 人工撤销均不物理删除任务关联、通知收件关系、历史行或授权行；归档只清本部门 `display_order`；人工撤销只写 `disabled_at`。
- Coverage note: 前两行复用既有组织映射；customer_user 人工撤销分支待新用例确认。

#### Scenario: 客户授权自动到期物理删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::到期清理仅删除授权行
- Assertion scope: `revoke_at` 非空且 `now >= revoke_at` 时该 customer_user 行物理不存在；无论 `disabled_at` 是否非空；客户、customer_task、通知和其它实体未删除。

#### Scenario: 客户授权非到期路径仍保留

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::人工撤销只写disabled_at
- Assertion scope: 人工撤销、到期读取、创建/更新/重授等非自动清理路径均不物理删除关系；人工撤销只写 `disabled_at`，读取不写库，行保留到自动到期清理。

#### Scenario: 旧归属表退役是模型退役例外

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 旧表导出审计后 `DROP`，历史保留在 `business_audit_log`；业务实体、任务关联、通知和任务版本不被物理删除。
- Coverage note: 复用主 test-plan 已确认映射；本次不改旧归属退役。

#### Scenario: 评论无逻辑删除回退

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CommentTest/CommentAppendOnlyContractTest.java::controllerServiceRepositoryAndEntityDoNotExposeDeletionOrRestoreCapabilities
- Assertion scope: 评论接口/客户端/服务/仓储不提供删除、停用或恢复；旧 disabled 只作历史过滤；本例外不新增评论删除能力。
- Coverage note: 复用主 test-plan 已确认映射；本次不改评论。

## frontend--field-customer-detail

### Requirement: 授权维护显示收回时间与状态分组

#### Scenario: picker 分钟向上取整与立即收回

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::picker 分钟向上取整与立即收回
- Assertion scope: `created_at=10:23:00.000` 时 10:23 可选；`created_at=10:23:45.123` 时 10:23 不可选、10:24 为最早可选分钟，同日更晚时刻不被整体禁用；过去合法时刻提示立即收回；提交值为 UTC，显示为本地时间，精确值不小于 `created_at`。

#### Scenario: 清空收回时间长期有效且不恢复撤销

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::清空收回时间长期有效且不恢复撤销
- Assertion scope: 清空发送显式 `revokeAt=null`；列表显示“长期有效”而非日期；未撤销行恢复长期有效，已撤销行仍保持撤销；已到期未删除行清空后长期有效，已删除行显示 404 提示重新创建。

#### Scenario: 创建、更新与冲突分流

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::创建、更新与冲突分流
- Assertion scope: 新增走创建、点击已有行走更新；409 显示“已有记录请编辑”，404 显示“记录已到期或不存在”，400 显示收回时间无效；失败保留表单或明确退出，不宣称成功。

#### Scenario: 已撤销与已到期分组重授

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::已撤销与已到期分组重授
- Assertion scope: 有效行正常显示；人工撤销/已到期待清理行进入独立分组并显示状态和收回时间；仍存在的行可编辑或显式重授；已删除行只提示重新创建，不伪造旧行。

#### Scenario: 到期刷新与当前用户失权

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::到期刷新与当前用户失权
- Assertion scope: 刷新后按当前时刻重算 active 并更新分组，不等待清理；当前操作者失权时关闭可操作内容并提示访问已失效，不保留可保存的旧草稿。
