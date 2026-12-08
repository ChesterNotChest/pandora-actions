# Test Plan

## backend--customer

### Requirement: 客户会员日期、权益返利与统计字段

#### Scenario: 正常维护会员日期、返利与统计

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::客户会员日期返利统计手工往返`
- Assertion scope: 创始人通过正常 create/PATCH 写入日期、金额、次数并读回；空日期为 null，过期日期仍可读，无自动删除/通知；金额以字符串精确返回。
- Coverage note: 计划测试尚未创建；不新增额外写入门槛。

### Requirement: 客户范围与字段裁剪

#### Scenario: 创始人全量且普通关联只读

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::创始人全量且普通关联只读的HTTP状态与键裁剪`
- Assertion scope: 创始人全量读写；管理员仅本人有效关联；客户写请求 403；列表与详情同授权集合。
- Coverage note: 计划测试尚未更新；补四个客户会员/统计字段可见性。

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

## backend--customer-user

### Requirement: 共用有效授权谓词

#### Scenario: 客户目录与详情即时收束

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::customerDirectoryAndDetailCollapseImmediately`
- Assertion scope: 人工/到期后列表、搜索、详情、total即时失权，不等待清理。

#### Scenario: 任务候选、绑定与创建任务

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::creationCandidatesOnlyContainOwnGrants`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::revocationCommittedFirstRejectsLateBind`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::relationWriteFailureRollsBackAndAuditsAfterRollback`
- Assertion scope: 收回后候选排除、绑定拒绝、创建整单回滚。

#### Scenario: 会员读取与过期授权

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::membershipReadRejectsWithoutGrant`
- Assertion scope: 收回后请求客户会员字段 403，不泄漏会员到期日、已返金额或客户摘要；不等待清理任务。
- Coverage note: 计划复用并改写现有会员读取测试为客户会员字段读取；现有测试仍针对旧会员列表，A 实施时必须替换后才算确认。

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
  - [ ] `pandora_actions/test/field/customers/customer_list_page_test.dart::创始人新建与管理员只读`
- Assertion scope: 创始人列全量、有新建/资料维护，无会员目录、无导入；管理员仅关联客户、无写入口；total 服务端。
- Coverage note: 计划测试尚未更新；A 不创建导入入口，B 再在同一测试上增加导入断言。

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
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::retiredMembershipRoutesReturnNotFound`
- Assertion scope: 新库及升级库无两张会员表，旧关系删除接口返回 404；客户新字段存在，customer_user/customer_task/liaison 和既有审计保留；无备份、旧会员数据搬迁或运行时兼容读取。
- Coverage note: 在既有迁移/客户 HTTP 测试类补充计划用例，尚未实现；删除被退役能力的运行时测试。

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
