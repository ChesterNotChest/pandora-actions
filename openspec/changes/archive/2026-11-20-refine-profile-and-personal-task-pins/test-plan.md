# Test Plan

## backend--task

### Requirement: 当前用户独立任务置顶

#### Scenario: 隔离与幂等持久化

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPinTest.java::isolatedPersistence
- Assertion scope: 实际仓储重复置顶/取消唯一行逻辑停用、新服务实例读回；B状态不变，任务/关联/十大顺序无写入

#### Scenario: 授权与非法请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPinTest.java::authorizationAndValidation
- Assertion scope: 覆盖匿名、无权限、删除、缺省/null/未知字段，拒绝并断言无写入

### Requirement: 显式个人排序先于分页

#### Scenario: 跨页置顶与过滤

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPinTest.java::filteredPagination
- Assertion scope: 真实SQLite仓储查询覆盖跨页置顶、组内四键、状态/关键词/日期/mineOnly/权限/删除条件、total与全页去重

#### Scenario: 其他视图不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskPinTest.java::otherViewsUnchanged
- Assertion scope: 断言默认、另一用户、目标人员和associatedOnly查询沿用原顺序，pinned=false；十大顺序不变

## backend--user

### Requirement: 用户详情提供真实日历工龄

#### Scenario: 日历年月日与业务时区

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmploymentDurationTest.java::calendarDuration
- Assertion scope: 断言闰年、月末、跨年、业务时区、同日及未来/缺失起点，原天数不变

#### Scenario: 只读并实时派生

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmploymentDurationTest.java::detailContract
- Assertion scope: 断言详情随后端日期变化、更新返回派生值；未知写字段拒绝且不写资料；实体无工龄列

## frontend--field-profile

### Requirement: 陈列个人信息

#### Scenario: 进入我的

- Test/check:
  - [ ] pandora_actions/test/field/profile/profile_personal_preferences_test.dart::进入我的
- Assertion scope: 页面呈现头像与姓名，资料陈列区只有「职位」与「在职天数」两行，不出现身份证号、邮箱、生日、电话号码、MBTI 的陈列行，也没有年龄项或用户标识

#### Scenario: 身份类字段只读

- Test/check:
  - [ ] pandora_actions/test/field/profile/profile_personal_preferences_test.dart::身份类字段只读
- Assertion scope: 它们只有文本与说明，没有输入控件，也没有可就地保存的入口

#### Scenario: 未登记字段

- Test/check:
  - [ ] pandora_actions/test/field/profile/profile_personal_preferences_test.dart::未登记字段
- Assertion scope: 对应行如实说明（未记录），不显示空串、`0` 或哨兵日期，也不以客户端换算伪造天数

#### Scenario: 在职天数来自派生字段

- Test/check:
  - [ ] pandora_actions/test/field/profile/profile_personal_preferences_test.dart::在职天数来自派生字段
- Assertion scope: 页面直接显示「n年m月k天」，与后端派生值一致；不读取 `createdAt` 自行计算，也不缓存过期天数

### Requirement: 本人资料字段校验边界

#### Scenario: 邮箱边界

- Test/check:
  - [ ] pandora_actions/test/field/profile/profile_personal_preferences_test.dart::邮箱边界
- Assertion scope: 128 个字符的合法地址可保存；129 个字符与形状非法的地址给出字段错误且不发送保存请求

#### Scenario: 生日边界

- Test/check:
  - [ ] pandora_actions/test/field/profile/profile_personal_preferences_test.dart::生日边界
- Assertion scope: 表单不含生日控件，校验不产生生日字段错误；生日不可由本人提交，也不因本人保存而改变

#### Scenario: 电话边界与控制字符

- Test/check:
  - [ ] pandora_actions/test/field/profile/profile_personal_preferences_test.dart::电话边界与控制字符
- Assertion scope: 框内只保留最多11位数字；空值仍清除，合法手机号可保存，非法非空号码给出字段错误且不发送请求；其他草稿保留

#### Scenario: MBTI 边界

- Test/check:
  - [ ] pandora_actions/test/field/profile/profile_personal_preferences_test.dart::MBTI 边界
- Assertion scope: 空值按清除处理；非空非法值给出字段错误且不发送保存请求

#### Scenario: 字段错误就近显示且保留草稿

- Test/check:
  - [ ] pandora_actions/test/field/profile/profile_personal_preferences_test.dart::字段错误就近显示且保留草稿
- Assertion scope: 对应输入项旁显示服务端文案，其余已填内容保留

## frontend--field-task-overview

### Requirement: 横向筛选具有右侧提示

#### Scenario: 窄屏滚动与宽屏

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_personal_preferences_test.dart::filter overflow hint
- Assertion scope: 断言窄屏箭头透明底、独立占位，与ClipRect滚动区间隔至少8dp且纵向中心一致；点击向右滚动、尽头消失，宽屏与resize隐藏，搜索宽度及筛选操作保留

### Requirement: 任务列表提供个人置顶

#### Scenario: 置顶取消与失败

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_personal_preferences_test.dart::pin save reload failure
- Assertion scope: 断言置顶/取消、加载中防重、成功第一页重读、失败真实状态及详情导航，两个主题均覆盖

#### Scenario: 筛选与账号切换

- Test/check:
  - [ ] pandora_actions/test/field/task_overview/task_personal_preferences_test.dart::pin stale context
- Assertion scope: 用延迟写入切换关键词及状态筛选，断言同账号成功按当前条件重读第一页并可取消置顶、失败仍提示；切换repository账号实例后旧写入成功/失败均不刷新新账号或显示旧账号提示，旧列表读取响应不污染新列表

## backend--task

### Requirement: 任务查询先过滤后排序

#### Scenario: 过滤后再排序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::statusBoundaryDecidesTheSetBeforeSorting
  - [ ] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::orderByCarriesAllFourComparisonKeys
- Assertion scope: 先按状态边界取进行中+已关闭集合，待审核/已驳回不因排序被纳入；排序文本含四项比较键。

#### Scenario: 日历范围只返回相交任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listRangeUsesClosedIntersection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::allDayTasksMatchTheirBusinessDay
- Assertion scope: 闭区间相交才进入集合与 total，完全在区间外的不进入；全天任务按业务日归整后判断相交。

#### Scenario: 关键字过滤后分页

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesActiveAssignees
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listKeywordMatchesNameOrDetailCaseInsensitively
- Assertion scope: 名称/详情/有效关联人命中进入过滤后集合；分页 total 与数据页使用同一谓词。

#### Scenario: 进行中先于已关闭

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::inProgressSortsBeforeClosed
- Assertion scope: 进行中排在已关闭之前，不因已关闭任务截止更近而反转。

#### Scenario: 截止时间与创建时间

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::sameStatusOrdersByEndTimeThenCreatedTime
- Assertion scope: 同状态先按结束时间升序；结束时间相同按创建时间新者先。

#### Scenario: 混合全天与普通任务按对外截止排序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::ordersByEffectiveDeadlineAcrossPages
  - [ ] pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java::listOrdersByEffectiveDeadline
- Assertion scope: 全天任务对外截止为业务日末；同日普通任务（10:00）排在全天任务（23:59:59.999）之前，跨页顺序一致。

#### Scenario: 同日全天任务的有效截止相同

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::allDayTiesFallBackToCreatedTimeAndId
- Assertion scope: 同一业务日的全天任务有效截止相同，按创建时间新者先、再按 id 兜底；隐藏原始时分不参与排序。

#### Scenario: 稳定兜底

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::allDayTiesFallBackToCreatedTimeAndId
  - [ ] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::orderByCarriesAllFourComparisonKeys
- Assertion scope: 结束与创建时间都相同时按 id 升序得到确定顺序；排序文本含 id 兜底，该兜底不产生优先级。

#### Scenario: 排序不使用优先级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::orderByCarriesAllFourComparisonKeys
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSchemaContractTest.java::taskTableHasNoSourceProgressOrPriorityColumn
- Assertion scope: 排序文本不含 priority，实体与任务表也没有优先级列。

### Requirement: 任务筛选、total 与分页使用同一集合

#### Scenario: 状态、关键词与日期同时 AND

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::listCombinesStatusKeywordAndRangeWithAnd
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet
- Assertion scope: 状态、关键词与日期同时满足才进入集合；SQLite 侧验证关键词/状态/日期/分页使用同一谓词。

#### Scenario: total 与分页同一集合

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::rangeStatusAndPaginationShareOneSet
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::keywordMatchesActiveAssignees
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::associatedOnlyFiltersCreatorStatusAndDisabledRelations
- Assertion scope: 带日期、关键词或 associatedOnly 条件翻页时，count 与取页使用同一过滤集合；total 是该集合总数，跨页不重不漏。

### Requirement: 任务集合读取支持我的任务过滤

#### Scenario: 我的任务只含我创建或我关联

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyNarrowsTheCollection
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyFiltersInSql
- Assertion scope: 内存假仓储与 SQLite 实际 JPQL 都返回我创建与我有效关联的并集，未关联我且非我创建的任务与失效关联不出现；SQLite 断言 total 与取页同源。

#### Scenario: 组合条件与总数同源

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyComposesWithOtherFiltersWithoutWideningScope
  - [ ] pandora_server/src/com/pandora/server/tests/TaskSearchSqliteTest.java::mineOnlyFiltersInSql
  - [ ] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::allSummaryQueriesCarryMineFragment
  - [ ] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::mineOnlyFragmentStaysWithinVisibility
- Assertion scope: 状态边界与我的任务取交集，total 等于同谓词条数；契约反射确认四条摘要查询的 value 与 countQuery 都含 mineOnly 片段且该片段不扩大可见范围，关键词、日期、逻辑删除与排序键未变。

#### Scenario: 历史事件类型参数不再生效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskRepositoryQueryContractTest.java::mineOnlyFragmentStaysWithinVisibility
- Coverage note: 没有用例向 `GET /api/tasks` 发送历史 `eventType=PERSONAL`/`COMPANY` 并断言结果与不发送一致；当前由契约快照不含该参数与控制器无此参数兜底。
- Assertion scope: 反射断言 associatedOnly 不排除本人创建，mineOnly 含本人创建及本人有效关联片段；历史参数行为缺口见 Coverage note。

#### Scenario: 不提供参数时行为不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listDefaultsMineOnly
  - [ ] pandora_server/src/com/pandora/server/tests/TaskApiTest.java::listPassesKeywordAndRangeToService
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTargetPersonApiTest.java::associatedUserAndAssociatedOnlyConflict
  - [ ] pandora_server/src/com/pandora/server/tests/TaskServiceTest.java::mineOnlyNarrowsTheCollection
- Assertion scope: 缺省 mineOnly=false 交服务层；既有 associatedOnly、关键词与日期仍原样转发，associatedUserId 与 associatedOnly 的冲突仍是带两个字段的 400；不传参数时集合总数不变。

### Requirement: 员工姓名按字符集与码点长度校验

#### Scenario: 姓名五点边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createAndUpdateAcceptFiveRepresentativeNameLengths
- Assertion scope: 创建及更新验证 1、2、16、31、32 码点与允许姓名字符；空白、33 码点、数字、emoji 和控制字符拒绝，原姓名保持。

#### Scenario: 姓名空值与非法字符

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createAndUpdateAcceptFiveRepresentativeNameLengths
- Assertion scope: 创建及更新验证 1、2、16、31、32 码点与允许姓名字符；空白、33 码点、数字、emoji 和控制字符拒绝，原姓名保持。

#### Scenario: 允许的外文姓名与分隔符

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createAndUpdateAcceptFiveRepresentativeNameLengths
- Assertion scope: 创建及更新验证 1、2、16、31、32 码点与允许姓名字符；空白、33 码点、数字、emoji 和控制字符拒绝，原姓名保持。

### Requirement: 身份证必填、真实出生日期与校验位

#### Scenario: 合法证件推导生日

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 覆盖必填、形状、真实日期、上下限、校验位、X 归一、重复冲突、非管理员拒绝、换证推导及历史非身份资料更新。

#### Scenario: 缺省、空白与历史数据

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 覆盖必填、形状、真实日期、上下限、校验位、X 归一、重复冲突、非管理员拒绝、换证推导及历史非身份资料更新。

#### Scenario: 非法证件与重复证件

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 覆盖必填、形状、真实日期、上下限、校验位、X 归一、重复冲突、非管理员拒绝、换证推导及历史非身份资料更新。

#### Scenario: 身份修改权限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 覆盖必填、形状、真实日期、上下限、校验位、X 归一、重复冲突、非管理员拒绝、换证推导及历史非身份资料更新。

### Requirement: 生日只读且仅由身份证推导

#### Scenario: 独立生日写入被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::birthdayOnCreateOrUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::birthdayOnSelfUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::independentBirthdayIsRejectedWithoutChangingUser
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
- Assertion scope: 生日独立写入含 null 均拒绝且整单不写；合法新证件推导生日，改证同步，缺省保留历史资料。

#### Scenario: 换证同步生日

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::birthdayOnCreateOrUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::birthdayOnSelfUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::independentBirthdayIsRejectedWithoutChangingUser
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
- Assertion scope: 生日独立写入含 null 均拒绝且整单不写；合法新证件推导生日，改证同步，缺省保留历史资料。

### Requirement: 手机号统一为可空中国大陆 11 位

#### Scenario: 合法手机号与空清除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::phoneBoundaryAtAllWriteEntries
- Assertion scope: 创建/管理员更新/本人更新共用手机号校验；合法号码、非法分区与空清除断言按实际入口覆盖，拒绝时不留半写。

#### Scenario: 非法手机号

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::phoneBoundaryAtAllWriteEntries
- Assertion scope: 创建/管理员更新/本人更新共用手机号校验；合法号码、非法分区与空清除断言按实际入口覆盖，拒绝时不留半写。
