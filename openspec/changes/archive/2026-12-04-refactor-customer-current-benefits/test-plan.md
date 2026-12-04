# Test Plan

## backend--customer

### Requirement: 客户基础字段与类型

#### Scenario: 客户类型往返

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::客户类型往返
- Assertion scope: 创建企业/普通客户后读取，名称、类型、联系人、合法 11 位手机号、地址、备注准确；不出现客户表会员 id 或资格缓存列。
- Coverage note: 现有定位仍断言合同组，需按新四 bool/当前关系模型改写；改写前不勾选。

#### Scenario: 字段边界与整单拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::字段边界与整单拒绝
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerFoundationMigrationMysqlTest.java::客户电话迁移按trim归一化
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::未知字段/超限/空名整单拒绝，PATCH 缺省保持且空白清 null
- Assertion scope: 名称 128/129、类型空/非法、手机号 11 位合法/`111`/12 位、联系人/地址/备注超限时，合法值接受，非法返回 VALIDATION_FAILED 并定位字段，整单不写入；PATCH 缺省保持、空白/显式 null 清空电话；迁移按 TRIM 后新规则保存合法值、非法值置 null，不保留旧格式读取路径。

### Requirement: 客户范围与字段裁剪

#### Scenario: 创始人全量且普通关联只读

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::创始人全量且普通关联只读
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::创始人全量且普通关联只读的HTTP状态与键裁剪
- Assertion scope: 创始人读写全量；管理员仅看本人有效关联客户，所有客户写请求 403；列表/详情/total 使用同一授权集合。

#### Scenario: 逐组字段不泄露

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::逐组字段不泄露
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::逐组字段不泄露的HTTP状态与键裁剪
- Assertion scope: 仅联系方式与会员权益 bool 时，联系人/电话与当前会员名称/权益/更新时间可见；地址、备注、`membershipContracts`、合同/日期/资格字段的键不存在或值为空；total 不泄露无权组。
- Coverage note: 需新增 `membershipBenefits` 多会员条目断言，并删除 `membershipContracts` 断言。

#### Scenario: 撤销后分页与详情一致

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::撤销后分页与详情一致
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::撤销后分页与详情一致的HTTP状态与键裁剪
- Assertion scope: 撤销后列表/total 排除该客户，单项读取拒绝；旧缓存/迟到响应不恢复授权。

## backend--customer-membership

### Requirement: 客户当前会员关系四字段与唯一组合

#### Scenario: 同一客户多个会员

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::同一客户多个会员
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerFoundationMysqlTest.java::客户会员当前关系四列与唯一组合
- Assertion scope: 同一客户加入会员甲、乙后两条关系并存；`(customer_id, membership_id)` 各唯一；关系表只有 `id/customer_id/membership_id/updated_at`，无合同、日期、资格、创建/停用列。

#### Scenario: 重复组合与非法引用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::重复组合与非法引用
- Assertion scope: 重复加入同一组合只有一行且返回原关系；不存在的客户/会员返回 404；关系数不变。

### Requirement: 当前会员关系直接增删

#### Scenario: 新增幂等与移除重加

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::新增幂等与移除重加
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::删除不存在组合幂等成功且不伪造已删除
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::并发加入同组合按客户锁串行且各一条成功审计
- Assertion scope: 重复加入幂等；移除后关系行物理不存在；重新加入生成新关系 id，updated_at 等于本次服务端毫秒时刻（未推进时钟时允许与前次相等）；无 disabled 或历史行；删除不存在的现有组合成功、关系数不变；并发正常请求由客户行锁串行，关系唯一且各自真实成功审计，不捕获唯一键异常重读。

#### Scenario: 非创始人与非法引用拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::非创始人与非法引用拒绝
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::普通人与管理员不能授权
- Assertion scope: 员工/仅查看者/管理员写关系 403；缺失客户/会员 404；非法请求后关系数不变；无代授权副作用。

### Requirement: 当前会员关系读取与稳定分页

#### Scenario: 多会员可见与第二页

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::多会员可见与第二页
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::当前关系第二页与JSON无合同日期
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::仅有会员权益bool员工读取第二页白名单
  - [x] pandora_actions/test/field/customers/customer_membership_test.dart::当前会员列表加载第二页并保留首批
- Assertion scope: 21 条关系按 updated_at DESC、id DESC 分页；第二页 total/last 正确；仅有 can_view_membership 的员工读取第二页只含名称/权益/更新时间，无维护动作/合同字段；详情内嵌首批 20 条及分页元信息；JSON 不含合同编号、日期、资格。

#### Scenario: 无权益授权不泄露

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::有客户关系无会员bool详情200键不存在列表403
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::无客户关系详情403
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::无会员bool不构建会员组
- Assertion scope: 有有效客户关系但无 can_view_membership 时，客户详情 200 且 membershipBenefits 键不存在（不是整单 403）；会员列表 403 且不返回 total；无有效客户关系时详情 403；增删 403；客户端不构建隐藏组、不显示数量占位。

## backend--customer-user

### Requirement: 显式授权与四项查看范围

#### Scenario: 默认只见基本信息

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::默认只见基本信息
- Assertion scope: 新授权四项均 false；目标用户只见客户 id/名称/类型；不能编辑客户；名单返回该关系。

#### Scenario: 撤销重授和组织变化

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::撤销重授和组织变化
- Assertion scope: 撤销后组织调动/复职不恢复；明确重授复用同一关系行并按本次四项生效；`disabled_at` 首次时刻不被重复撤销覆盖。

#### Scenario: 普通人与管理员不能授权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::普通人与管理员不能授权
- Assertion scope: 管理员/员工写四项或为他人建关系均 403；无授权、恢复或代授权副作用；员工读名单 403。

#### Scenario: 受控名单姓名与访问边界

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::授权分页带真实姓名
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserQueryCountTest.java::姓名投影一次查询不随人数线性增长
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserAccessHttpTest.java::创始人按客户读名单且员工不能列举
  - [x] pandora_actions/test/field/customers/customer_user_access_test.dart::名单显示真实姓名与未知人员
- Assertion scope: 创始人分页只返回该客户当前有效关系，每行 name 来自 app_user 真实姓名（停用用户也显示）；缺失引用 name 为空/前端中性未知人员；不存在按用户或跨客户列表入口；查询不逐条取姓名。

## backend--membership

### Requirement: 会员定义由创始人维护

#### Scenario: 会员定义与客户投影分离

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/MembershipTest/MembershipMysqlTest.java::会员定义与客户投影分离
- Assertion scope: 创始人维护目录；员工直接请求目录 403；有会员权益 bool 的员工只在客户详情读取当前会员名称/权益，不获得目录权限；删除仍被引用定义被拒绝。

#### Scenario: 会员定义长度边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/MembershipTest/MembershipMysqlTest.java::会员定义长度边界
- Assertion scope: 名称 64、权益 4000 码点接受；65/4001、空白名称/权益拒绝且不部分写入；更新失败保留原值。现有断言未涉及合同/日期，行为不变。

## backend--role-permission

### Requirement: 客户与会员权限矩阵增量

#### Scenario: 五职位矩阵与组织层级隔离

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::五职位矩阵与组织层级隔离：cust/memb/ectr 精确增量且上级/管理员不继承客户关联
- Assertion scope: cust/memb 四操作逐职位结果不变；客户当前会员关系与授权维护仍仅创始人 cust edit；slf 只认有效 customer_user；上级/管理员/审核身份不继承；ectr 矩阵不被误改。

## backend--admin-audit-log

### Requirement: 客户当前会员关系增删留痕

#### Scenario: 当前会员关系增删留痕

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerMembershipAuditTest.java::增删各一条审计且目标为客户
- Assertion scope: 加入/移除各写一条 CUSTOMER_MEMBERSHIP_ADD/REMOVE 成功审计；目标为客户 id；详情仅含关系/会员标识与名称，不含合同、日期、权益正文；同事务提交。

#### Scenario: 拒绝与幂等不伪造成功

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerMembershipAuditTest.java::非创始人拒绝与幂等请求审计真实结果
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerMembershipAuditTest.java::并发正常请求各一条成功审计且关系唯一
- Assertion scope: 员工/仅查看者写入失败审计且无成功记录；缺失引用失败审计；重复加入只保留一条关系，审计与实际幂等结果一致，不伪造第二条关系或成功移除；并发正常请求由客户锁串行、各自成功且各一条成功审计，无唯一键异常重读/补偿。

## frontend--field-customer-detail

### Requirement: 客户详情原位编辑且非创始人只读

#### Scenario: 原位编辑和只读身份

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::founder edits in place and cancelling restores read mode
- Assertion scope: 创始人在原位置编辑类型/资料；员工/管理员无编辑入口和隐藏字段占位；取消还原读态。

#### Scenario: 失权和切换不串数据

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::失权后清空资料和编辑草稿
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::失权和切换不串数据：迟到的详情响应无法覆盖新目标
- Assertion scope: 失权关闭可操作内容；迟到响应不覆盖新客户；返回来源保持筛选/位置。

### Requirement: 当前会员关系与四项授权由创始人维护

#### Scenario: 多会员新增与移除

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_membership_test.dart::当前会员多选、移除与重新添加
- Assertion scope: 同一客户可同时显示甲/乙；从目录新增不产生重复；移除后列表与总数更新；重新加入形成新关系；界面没有合同编号、日期或资格输入。

#### Scenario: 四项授权与姓名

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_user_access_test.dart::新增授权默认四项关闭，单独授权会员权益并可撤销
  - [x] pandora_actions/test/field/customers/customer_user_access_test.dart::名单显示真实姓名与未知人员
- Assertion scope: 新增默认四项 false；开关只有联系方式/地址/备注/会员权益；名单显示真实 name；停用用户不丢姓名；缺失显示“未知人员”而非“员工{id}”；无合同开关。

### Requirement: 普通人员可见当前会员关系不被管理入口隐藏

#### Scenario: 仅会员 bool 与无 bool

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::三种授权投影中的仅会员/无会员两态
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::卡通客户权益正文像素不被卡片前景覆盖
- Assertion scope: can_view_membership=true 只出现当前会员只读列表，浅深色的权益正文实际绘制可见；无 bool 时不构建权益组或“暂无记录”占位；无合同组、维护动作或隐藏数量。

#### Scenario: 第二页与切客户不串数据

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::切换客户后旧第二页不会追加
  - [x] pandora_actions/test/field/customers/customer_membership_test.dart::只读当前会员加载第21条
- Assertion scope: 第二页按服务端顺序追加且 total 正确；切客户后旧第二页不写入新客户；无会员 bool 不发列表请求。

## frontend--field-customer-list

### Requirement: 会员目录子流程静态校验

#### Scenario: 边界输入不请求

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_forms_test.dart::新建客户手机号11位合法、111与12位不请求
  - [x] pandora_actions/test/field/customers/customer_forms_test.dart::会员目录输入边界、保存失败与失权
  - [x] pandora_actions/test/field/customers/customer_detail_page_test.dart::编辑客户电话空串提交清空且缺省保持原值
- Assertion scope: 合法 11 位手机号可提交；`111`、12 位、超限名称/联系人/地址/备注即时提示且不调用写接口；编辑时空白电话发送清空（null），未触碰电话时 PATCH 缺省保持原值；会员名称/权益 64/4000 边界保持。

#### Scenario: 草稿与权限变化

- Test/check:
  - [x] pandora_actions/test/field/customers/customer_forms_test.dart::新建客户输入越界不请求，合法请求失败保留草稿
  - [x] pandora_actions/test/field/customers/customer_list_page_test.dart::创始人与管理员看到不同集合
- Assertion scope: 请求失败保留草稿；失权后不再发送写请求；管理员/员工无创建入口；列表 total 以服务端为准。

## frontend--admin-operation-audit

### Requirement: 已知日志动作的中文映射

#### Scenario: 现有动作码完整映射

- Test/check:
  - [x] pandora_actions/test/admin/audit/audit_models_test.dart::CUSTOMER_MEMBERSHIP_ADD_REMOVE标签与旧合同动作不存在
- Assertion scope: CUSTOMER_MEMBERSHIP_ADD/REMOVE 显示“新增客户会员/移除客户会员”；旧合同动作/目标不出现；USER_RESTORE 仍显示复职人员；未知码如实显示。

## standard--backend-data-model-common

### Requirement: 实体与关系只做逻辑删除并保留历史

#### Scenario: 删除即标记

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureRestorePoolTeamDisableAndCompletedBoundary
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskDeletionTest.java::completionPreservesTaskAndAssociations
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskClosedLifecycleTest.java::closedTaskRejectsAllLifecycleMutations
- Assertion scope: 完成操作保留负责人、关联、完成状态与完成时间；已完成任务拒绝编辑等生命周期变更；结构检查确认无独立删除能力；组织变动测试确认已完成任务不追加顺延版本。
- Coverage note: 所列方法未直接断言完成时个人顺序保持和负责人顺延拒绝的全部条件；这些既有行为继续由主规格约束，本次只增加客户当前会员关系的窄删除例外，不扩展任务实现或新建任务测试组。

#### Scenario: 数据访问层仅保留窄删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::仓储仅暴露deleteByCustomerIdAndMembershipId且无通用delete
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::removingAssigneeClearsItsDisplayOrder
- Assertion scope: 业务实体/关系仓储不提供物理删除；客户当前会员关系仅暴露 `deleteByCustomerIdAndMembershipId(customerId,membershipId)`，不存在通用 `delete`/批量删除；`task_user` 显式移除仍置失效保留行。

#### Scenario: 显式手动关系行物理移除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::removingAssigneeClearsItsDisplayOrder
- Assertion scope: 手动移除 `task_user` 只置失效并保留行，用户与任务实体保留；不存在业务实体物理删除路径。

#### Scenario: 客户当前会员关系物理删除

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::移除关系物理删除且无停用历史
- Assertion scope: 创始人按客户+会员组合移除时 `customer_membership` 行物理不存在；不写停用、合同或历史；同客户其他会员关系、客户和会员定义不变。

#### Scenario: 自动失效不是物理删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departureCrossDepartmentSuccessionUsesDepartmentLeader
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::retainedAssociationRegainsEligibilityWithoutReassignment
  - [X] pandora_server/src/com/pandora/server/tests/integration/OrganizationTaskNotificationSqliteTest.java::departmentArchiveClearsOrdersWithoutNotificationRefresh
- Assertion scope: 离职、团队停用、部门归档或组织移动触发行失效时，任务关联、通知收件关系和历史行保留；任务负责人顺延不新增/删除普通关联；归档只清本部门顺序。

#### Scenario: 旧归属表退役是模型退役例外

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationMigrationMysqlTest.java::exportAllRowsOnceAndUnresolvedBlocks
- Assertion scope: 两张旧表允许导出审计后 `DROP`，其历史保留在 `business_audit_log`；业务实体、任务关联、通知和任务版本不被物理删除。

#### Scenario: 评论无逻辑删除回退

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskSchemaContractTest.java::logicalDeleteOnlyConstraints
  - [X] pandora_server/src/com/pandora/server/tests/CommentTest/CommentAppendOnlyContractTest.java::oldDeleteRouteDoesNotExistOrReachBusinessMethods
  - [X] pandora_server/src/com/pandora/server/tests/CommentTest/CommentAppendOnlyContractTest.java::controllerServiceRepositoryAndEntityDoNotExposeDeletionOrRestoreCapabilities
- Assertion scope: 评论接口/客户端/服务/仓储不提供删除、停用或恢复；旧 disabled 只作不可写历史过滤；本例外不新增评论删除能力。
- Coverage note: 除“客户当前会员关系物理删除”这一新例外行外，其余场景复用主 test-plan 的已存在真实定位；不新建无关测试组。
