# backend--user Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 用户记录职位联系信息与个人信息

#### Scenario: 用户的字段

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::detailExposesProfileFieldsWithoutAge
- Assertion scope: 详情返回人员资料合同字段，不伪造age字段
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回姓名、身份证号、邮箱、生日、角色、单值部门/团队归属、电话号码、MBTI 与在岗状态，不含年龄字段；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 归属通过关系表表达

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::detailReturnsActiveAffiliationProjection
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::summaryCarriesNoAffiliationFields
- Assertion scope: 详情department/team为单对象；摘要不含departments/teams数组
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：归属以 `app_user.department_id/team_id` 当前单值字段为唯一权威，不读取、不返回 `user_department`/`user_team` 关系行，也不返回多个有效归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 未登记身份信息

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::unregisteredIdentityFieldsStayNullInDetail
- Assertion scope: 历史未登记证件/邮箱/生日保持null
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：详情中对应字段为空，而不是空串或占位值；画像上下文中的年龄显示「未填写」；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 用户基础字段边界

#### Scenario: 姓名 64/65 字符边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::createAndUpdateAcceptFiveRepresentativeNameLengths
- Assertion scope: 创建与更新合法五点为 1、2、16、31、32 个汉字；只允许汉字与 ·，拉丁字母、空格、连字符、撇号、空白、33 码点及其他非法字符拒绝，非身份资料不部分更新。本人入口不含姓名。

#### Scenario: 电话 32/33 字符与控制字符

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::phoneBoundaryAtAllWriteEntries
- Assertion scope: 三个写入口统一为合法大陆 11 位手机号；空白可清除；非法长度、号段及字符定位 phone，拒绝更新时原值保持。

#### Scenario: 邮箱长度与地址形状边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 128 个字符的合法邮箱可入、129 个字符返回 `VALIDATION_FAILED(email)`；非法地址形状按字段拒绝，且创建与管理员更新都不写入同请求的其他资料。

#### Scenario: 非法更新不留半写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::phoneBoundaryAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 电话非法、邮箱非法或姓名非法时，同请求的其他字段都不写入；管理员与本人入口一致。

### Requirement: 生日字段边界

#### Scenario: 生日不得在 JSON 读取时被改写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::blankBirthdayIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::birthdayOnCreateOrUpdateIsRejected
  - [X] `pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::independentBirthdayIsRejectedWithoutChangingUser`
- Assertion scope: 独立 birthday 键不在请求形状中，含 null、空串、合法或非法日期均整单拒绝；生日与同次提交的其他资料不变。
- Coverage note: 生产请求转换和控制器覆盖 HTTP 路径，用户存储为内存测试替身。

#### Scenario: 生日空串

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::blankBirthdayIsRejected
  - [X] `pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::independentBirthdayIsRejectedWithoutChangingUser`
- Assertion scope: 空串与空白都拒绝，不静默转成 null 清除原生日；HTTP 更新同样返回 400 VALIDATION_FAILED，原生日保持。
- Coverage note: 生产请求转换和控制器覆盖 HTTP 路径，用户存储为内存测试替身。

### Requirement: 请求体未知字段被拒绝

#### Scenario: 自助更新携带身份字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::birthdayOnSelfUpdateIsRejected
  - [X] `pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::selfUpdateWithIdentityFieldsRejectsEntireRequest`
- Assertion scope: 本人更新请求携带 realName/idCard/position/birthday 都整单拒绝，不静默丢弃；HTTP 自助更新同时携带姓名、身份证号与邮箱时返回 400 VALIDATION_FAILED，身份、职位和邮箱均保持原值。
- Coverage note: 生产请求转换与控制器覆盖 HTTP 路径，用户存储为内存测试替身。

#### Scenario: 管理端更新携带已删除的年龄

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::legacyAgeIsRejected
  - [X] `pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::unknownFieldsOnUserRequestsAreRejectedOverHttp`
- Assertion scope: 新增与更新请求携带 age 都整单拒绝；管理端 HTTP 请求同时携带 age 与邮箱时返回 400 VALIDATION_FAILED，姓名与邮箱不变。
- Coverage note: 生产请求转换与控制器覆盖 HTTP 路径，用户存储为内存测试替身。

#### Scenario: 拼错的字段名

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::unknownFieldsOnUserRequestsAreRejectedOverHttp
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::nonUserRequestsKeepUnknownFieldCompatibility
  - [X] `pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::misspelledBirthdayFieldIsRejectedWithoutChangingUser`
- Assertion scope: 用户请求携带形状外字段整单 400 且不写入；birthDay 拼写错误返回 400 VALIDATION_FAILED，原生日与同次提交的姓名不变；严格性只作用于用户请求，其他请求保持未知字段兼容。
- Coverage note: 生产请求转换和控制器覆盖 HTTP 路径，用户存储为内存测试替身。

### Requirement: 本人资料更新仅写三个字段

#### Scenario: 本人更新三个字段

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::blankTextClearsAndSelfUpdateKeepsBirthday
- Assertion scope: 自助只改email/phone/mbti并保持birthday
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：只写这三个字段，其余字段（含生日、角色、部门、团队与负责人槽）保持原值；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 本人资料提交不改变身份或职位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::selfUpdateWithIdentityFieldsRejectsEntireRequest
- Assertion scope: 本人资料携带姓名/身份证等字段时整单拒绝，原资料保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：整单返回 HTTP 400 与 `VALIDATION_FAILED`，三个可写字段也不写入；不得忽略后继续保存；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员本人资料入口同样受限

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
- Assertion scope: 自助请求不能携带角色/归属字段，即使null也拒绝
- Coverage note: B/D/E契约生成与展示部分：同样整单拒绝；管理端人员资料入口仍可按既有权限修改姓名/身份证号，生日只能由身份证派生，角色与归属只能走组织任命/移动。

### Requirement: 用户详情返回在职天数派生字段

#### Scenario: 按创建时间派生

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::employmentDaysUsesBusinessCalendarDays
- Assertion scope: 按东八区业务日历自然日差派生，同日 0 天、未来创建不为负、缺失为 null。

#### Scenario: 只读派生不落库

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::detailExposesEmploymentDays
  - [X] pandora_server/src/com/pandora/server/schema/User.java（源码人工复核，非自动化断言）：实体没有 employmentDays 字段
- Assertion scope: 详情实时返回派生值且不落库；实体无对应列由源码人工复核佐证。

### Requirement: 本人资料更新不改变归属与密码

#### Scenario: 本人资料更新不改变归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 本人与管理员更新请求形状均无归属字段，更新不改变部门/团队归属。

#### Scenario: 本人资料更新不改变密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::readShapesCarryNoPassword
- Assertion scope: 本人更新请求形状不含口令字段，携带口令类字段按未知字段整单拒绝；本人资料更新后密码散列保持原值；读形状不带散列。

### Requirement: 职位集合与分层

#### Scenario: 职位取值

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PositionTest.java::adminAndFounderRemainDistinctValues
- Assertion scope: 管理员/创始人是独立枚举及角色、中文名称可解析，非法职位拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：其角色为管理员、创始人、部门老总、团队长、员工其中之一；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 层级比较

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PositionTest.java::levelsFollowTheDeclaredHierarchy
- Assertion scope: 管理员/创始人同级且高于部门老总/团队长/员工，同级非严格更高
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：管理员与创始人同级；其余上下级只按组织树路径判定，不用职位数值额外放行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员与创始人仍是两个取值

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PositionTest.java::adminAndFounderRemainDistinctValues
- Assertion scope: 管理员和创始人枚举及角色不同，中文名称独立
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：管理员与创始人是两个独立取值，不合并；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 人员新增与离职仅限管理员

#### Scenario: 管理员新增或办理离职

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 管理员创建员工并一次性交付密码，读取不含密码；离职保留归属、清槽并失效；复职回池并撤销会话
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：系统建立默认员工或执行离职（`DISABLED`），记录、归属字段、关联与通知历史保留，受影响任务进入修正。

#### Scenario: 非管理员新增或办理离职

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::createIsAdministratorOnly
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nonAdminCannotDisableOrResetPassword
- Assertion scope: 非管理员创建/离职/重置被拒；离职目标状态和原密码保持且不撤销会话
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：系统拦截该操作；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 删除即离职且无 DELETE

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：后端不存在人员物理删除端点；顶层离职被拒绝并保持原状态；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 创建重复身份证按在岗离职提示

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::duplicateIdentityDistinguishesActiveAndDepartedWithoutCreatingUser
- Assertion scope: 相同证件创建分别409提示在岗/请办理复职，人数不增加、不创建另一登录名
- Coverage note: B/D/E契约生成与展示部分：在岗返回“已有此人（仍然在岗）”，离职返回“请为其办理复职（已离职）”并给出复职入口；不创建重复用户，不覆盖原资料。

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::changeOwnPasswordRevokesAllSessions
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::resetPasswordRevokesTargetSessions
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 创建初始凭据与存储散列；资料更新不写归属；本人改密撤销旧会话；管理员重置撤销目标会话；离职和复职状态/归属/角色与会话撤销
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：覆盖录入、变更、离职与复职，不只是一个添加按钮；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 离职不删除记录

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：其记录被标记为 `DISABLED` 并保留，部门/团队字段保留但不再参与权限判断；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 生命周期写入口在事务内锁定用户行

#### Scenario: 同一用户两个生命周期写串行

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserLifecycleLockSqliteTest.java::sameUserTransactionsSerializeAndSeeCommittedState
- Assertion scope: 两个真实事务串行，后者等待并读到前者提交的姓名After
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：后进入者在用户行锁上等待，取得锁后看到先提交事务的状态与槽位，不基于旧快照覆盖；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 锁必须在已有事务内

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserLifecycleLockSqliteTest.java::lockRequiresExistingTransaction
- Assertion scope: 无事务取用户锁抛IllegalTransactionStateException
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：取锁失败，不退化为进程内锁或静默空操作；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 用户锁后使用数据库当前事实

#### Scenario: 锁后使用当前职位与状态

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：取得锁后按已提交的状态、部门/团队归属与负责人槽判定，不把锁前读到的旧值当作当前事实；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 不存在用户只空锁且不泄露存在性

#### Scenario: 不存在用户只空锁

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserLifecycleLockSqliteTest.java::不存在用户只空锁，不创建记录
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::missingUserDisableReturnsNotFoundWithoutCreatingRow
- Assertion scope: 锁对不存在目标用户影响 0 行、不创建记录；服务入口随后返回 `NOT_FOUND`，不以锁结果泄露存在性；复用既有已确认测试定位与断言。
- Coverage note: 待入职创建为附件引用互斥锁定上传管理员已有行的行为，由 `backend--employee-contract / 待入职首份合同引用与待入职附件清理保护 / 创建与清理交错时按上传者行锁互斥` 场景承接。

### Requirement: 离职在同一事务置状态并清理组织引用

#### Scenario: 离职一次清理全部引用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::离职一次清理全部引用
- Assertion scope: 其状态为 `DISABLED`、负责人槽全部为空、会话撤销；任务关联与通知历史保留，用户归属字段保留，受影响任务按当前事实顺延
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 中途失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::disableFailureRollsBackStatusAndLeader
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::sessionFailureRollsBackDeparture
- Assertion scope: 事务回滚，用户仍为办理前状态，负责人引用、归属字段、任务与通知全部保持办理前值
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 离职按关系类型清理部门与团队引用

#### Scenario: 只失效有效团队关系

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：只清空负责人槽并令其单值归属失效读取，用户归属字段与任务/通知历史保留；不读取、创建或复活旧关系行；任务负责人不以其离职状态继续有效。

### Requirement: 离职清空负责人并保留用户与组织记录

#### Scenario: 用户与组织记录保留

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留
- Assertion scope: 离职后部门、团队记录与负责人字段被清空但组织实体保留。

### Requirement: 离职无需改派且可重复清理

#### Scenario: 无需人工改派

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::无需人工改派
- Assertion scope: 检查通过后离职成功并清空该组织负责人槽，不要求先补任组织岗位；保留后置修正，系统顺延主要用于失效责任的数据修复，不用顺延替代任务交接放行离职
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 重复离职幂等清理遗留引用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::userLifecycleRepeatedDisableClearsResidualSlot
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::离职一次清理全部引用
- Assertion scope: 再次清理成功且不报冲突；已失效归属不被复活，不产生重复有效关系或重复审核轮次
- Coverage note: 复用既有业务场景；本行核对范围见 Assertion scope。

### Requirement: 组织新增成员与任命先锁目标用户

#### Scenario: 离职持锁时新增成员等待

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职持用户锁时新增部门成员等待，提交后按已离职用户拒绝
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职持用户锁时新增团队成员等待，提交后按已离职用户拒绝
- Assertion scope: 部门与团队新增成员在离职持锁时等待，提交后按已离职拒绝。

#### Scenario: 任命先提交时离职随后清理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::组织先提交时离职随后清理：部门成员与团队成员均被移除
- Assertion scope: 任命先提交成功后，随后的离职清理把该引用移除。

### Requirement: 组织写锁序为用户、部门、团队

#### Scenario: 职位变更与任命串行

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：按用户→部门→团队→任务锁序串行，后进入者按已提交的槽位、归属与状态判定；不能留下多个负责人槽或组织/任务半写。

### Requirement: 组织任命锁后按最新状态与槽位校验

#### Scenario: 离职持锁时任命等待

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：任命等待同一用户锁；离职提交后按已离职用户拒绝，不写入负责人；组织/任务修正不半写。

### Requirement: 共享锁不改变授权与团队长边界

#### Scenario: 团队长边界不变

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadOwnAndForeign
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTeamLeadCannotAppoint
- Assertion scope: 团队长只维护自己团队，其他团队拒绝；不能自行任命负责人
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：仍按 `backend--team` 返回 `FORBIDDEN`，共享用户锁不扩大其权限；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 用户读写采用用户资源权限

#### Scenario: 非管理员修改他人资料

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::updateOthersIsForbiddenForNonAdmin
- Assertion scope: 非管理员不能改他人资料，原资料不被覆盖
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按用户增改的“自己”准则拦截，目标用户资料保持不变；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 查看他人资料

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::anyoneCanViewAnotherProfile
- Assertion scope: 员工可读取同事的id/username
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按用户查看的“完全放行”准则放行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 个人信息变更不覆盖归属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 普通资料保存不覆盖既有归属投影或密码
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：已有部门、团队归属、角色、负责人槽与任务负责人保持不变。

### Requirement: 人员列表支持内容关键词搜索

#### Scenario: 姓名、登录名、电话分别命中

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::keywordMatchesEachFieldAndDeduplicates
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::真实 SQL：关键词在姓名/登录名/电话间 OR，大小写与空白归一，多字段命中只一条
- Assertion scope: 内存假仓储与真实 SQLite SQL 都按三字段 OR 命中。

#### Scenario: 同一人员多字段命中只返回一次

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::keywordMatchesEachFieldAndDeduplicates
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::真实 SQL：关键词在姓名/登录名/电话间 OR，大小写与空白归一，多字段命中只一条
- Assertion scope: 多字段同时命中同一人员只返回一条，total 不重复计数。

#### Scenario: 关键词与状态和权限 AND

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::keywordAndStatusAreCombined
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::真实 SQL：关键词与状态/逻辑删除 AND；无权限先拒绝
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::listRequiresViewPermissionBeforeSearch
- Assertion scope: 关键词与状态、逻辑删除在同一谓词内 AND；无查看权限先拒绝且不执行内容查询。

#### Scenario: 分页和 total 使用同一最终集合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::keywordPaginationAndTotalUseSameFinalSet
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::真实 SQL：分页不重不漏，total 与最终去重集合一致
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::keywordPaginationAndTotalUseSameFinalSet
- Assertion scope: 分页取自同一去重集合，total 与最终集合一致，不重不漏。

#### Scenario: 空关键词不限制内容

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::blankKeywordDoesNotRestrictContent
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::真实 SQL：空关键词不限制内容，状态仍生效
- Assertion scope: 空白关键词不产生内容过滤，状态过滤仍生效。

#### Scenario: 特殊字符按字面匹配

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::searchSpecialCharactersAreLiteral
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::真实 SQL：%/ /! 按字面匹配，不展开为通配符
- Assertion scope: LIKE 通配字符按字面匹配，不展开。

#### Scenario: 不搜索密码、散列、认证信息与职位枚举

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::searchDoesNotUsePasswordHashOrPosition
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::真实 SQL：密码散列、认证信息与职位枚举不参与搜索
- Assertion scope: 口令散列、认证信息与职位枚举不出现在搜索谓词里。

### Requirement: 人员列表状态 ALL 使用统一查询

#### Scenario: 缺省仍只看在岗

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::listFiltersByStatus
- Assertion scope: 不传 status 时默认只返回 ENABLED。

#### Scenario: ALL 一次查询包含两种状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::真实 SQL：status=ALL 一次查询包含两种状态，统一排序与 total
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::listAllStatusOverHttp
- Assertion scope: status=ALL 用一次统一查询返回两种状态，排序与 total 同源。

#### Scenario: 非法状态被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::invalidStatusIsRejectedBeforeSearch
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::invalidStatusIsRejectedBeforeSearch
- Assertion scope: 非法 status 返回 400 且不执行内容查询。

### Requirement: 人员表格查询支持列筛选排序

#### Scenario: 组合过滤与稳定分页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::combinesLiteralFiltersAndCountsBeforeStablePagination
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::enumSelectionsAreOrWithinColumnAndAndAcrossColumns
- Assertion scope: 输入：同名同职位人员跨页，叠加列条件与 keyword 后按姓名排序。断言：结果为所有条件交集，页间不重不漏，count 同谓词且姓名同值按 userId 升序。

#### Scenario: 白名单与字面筛选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::invalidTableParametersAreRejectedBeforeQuery
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserTableQueryMysqlTest.java::columnSearchTreatsWildcardAndEscapeCharactersLiterally
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserSearchSqliteTest.java::productionServiceCombinesFiltersAndRejectsInvalidQueries
- Assertion scope: 输入：提交非法排序列、status 与 statuses 并存，或含百分号下划线的列筛选。断言：非法参数整次拒绝不拼 SQL；合法文本按字面处理，既有调用无新参仍 userId ASC。

### Requirement: 角色只能经组织任命变化

#### Scenario: 非管理员持有普通编辑权也不能改职位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelHttpTest.java::unknownAndRetiredFieldsFailBeforeServices
- Assertion scope: 资料角色/归属字段及组织leader字段即使null也拒绝，团队改属字段拒绝；部门归属命令的teamId/position/role/leaderId/extra即使null也400并定位字段；部门改名leaderId仅断言400，团队改名deptId仅断言403，服务无交互，服务无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该变更被拒绝，角色保持原值，不因普通资料编辑权限放行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 职位不变的普通资料保存不受影响

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 不携带组织字段的普通资料可保存且保留归属投影/密码
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：仍按普通资料编辑权限处理，不按角色变更要求管理员资格；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 管理员改职位仍受既有校验

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelHttpTest.java::unknownAndRetiredFieldsFailBeforeServices
- Assertion scope: 资料角色/归属字段及组织leader字段即使null也拒绝，团队改属字段拒绝；部门归属命令的teamId/position/role/leaderId/extra即使null也400并定位字段；部门改名leaderId仅断言400，团队改名deptId仅断言403，服务无交互，服务无交互
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：请求被拒绝；角色只能经合法组织任命产生，管理员也不能用资料编辑绕过；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 职位变更失败不留下半写

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelHttpTest.java::unknownAndRetiredFieldsFailBeforeServices
- Assertion scope: 资料角色/归属字段及组织leader字段即使null也拒绝，团队改属字段拒绝；部门归属命令的teamId/position/role/leaderId/extra即使null也400并定位字段；部门改名leaderId仅断言400，团队改名deptId仅断言403，服务无交互，服务无交互
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：本次事务整体回滚，角色、其它资料、组织关系与任务负责人保持提交前事实。

### Requirement: 组织任命不得产生多重归属或超限

#### Scenario: 团队成员晋升部门老总被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
- Assertion scope: 资料不能携带职位；合法调任释放团队槽/归属并获得部门角色
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：资料改角色被拒绝；若走合法部门任命，则先清团队槽与团队归属，再写部门负责人并成功；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人晋升部门老总被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
- Assertion scope: 资料角色字段拒绝；任命释放旧团队槽和归属
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：直接资料变更被拒绝；通过组织任命时同一事务清空团队负责人槽与团队归属，再写部门负责人，旧槽不得保留；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 普通部门成员晋升部门老总允许

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsReplacement
- Assertion scope: 任命生成部门归属/角色，旧负责人降员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：任命成功，角色变为部门老总，原部门归属被新部门槽替换；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门成员晋升管理员被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
- Assertion scope: 资料不能写position/role字段
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：拒绝资料变更；管理员、创始人角色不可经组织任命或资料编辑产生；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 无组织归属的职位变更允许

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
- Assertion scope: 无归属员工可先被任命团队，再合法调任部门负责人
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按任命写入新槽与角色，不因缺少归属额外拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 相同职位不触发兼容性检查

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::profileUpdateDoesNotRepairDirtyAffiliation
- Assertion scope: 员工本人和管理员资料保存成功，失配department/team及STAFF角色、密码不变，不调用组织命令或撤销会话
- Coverage note: A缺口：领导槽本身不变未接真实仓储断言；当前源码仅证明资料写入不调用组织命令。

#### Scenario: 拒绝不自动清理关系

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::dirtyCandidateAndOldLeaderBlockReplacementWithoutMutation
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationDirtySlotRejectedWithoutRepair
- Assertion scope: 脏旧负责人阻止替换；脏候选不能移动，候选/旧槽均保留且无C调用；操作者负责人槽与归属不一致时拒绝，不调用C
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：原角色、其它用户资料、部门/团队/负责人槽与任务负责人仍在，未被自动删除或静默降级。

#### Scenario: 失效关系不参与判定

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::assignmentRepairsDanglingSourceAndReleasesSlots
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::candidatePoolReadsArePureAndPaged
- Assertion scope: 源码断言读取只投影有效事实且无写入；显式有权分配可覆盖空部门、悬空或停用组织引用，并释放旧槽。
- Coverage note: 两方法覆盖投影与显式分配；任命资格和迁移裁决不借此放宽，其完整矩阵仍按原场景另行验收。

### Requirement: 用户详情返回有效部门与团队归属

#### Scenario: 返回真实有效归属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::detailReturnsActiveAffiliationProjection
- Assertion scope: 详情返回注入的真实部门/team单对象和用户ID
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：`department` 与 `team` 返回对应记录的真实标识与名称，团队条目含所属部门标识；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 不存在归属返回空数组

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::detailWithoutAffiliationsReturnsEmptyArrays
- Assertion scope: 无归属时department/team均为null（沿用旧测试名称，断言已为单值）
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：请求成功，两个归属均为 null，而不是多个空数组或失败；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 失效关系与失效组织不返回

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::realMemberQueryFiltersDepartedAndArchive
- Assertion scope: 离职及角色/归属失配不授予有效领导/成员事实；离职从当前成员查询排除、历史部门仍保留
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：该归属不出现在有效详情中，也不以其它名称补造；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 用户不存在先返回 404

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::missingUserDoesNotReadAffiliations
- Assertion scope: 缺失用户返回NOT_FOUND，归属事实查询次数0
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `NOT_FOUND`，不读取或返回任何归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 无查看权限先返回 403

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::detailRequiresViewPermissionBeforeAffiliationRead
- Assertion scope: 缺查看权限返回FORBIDDEN，归属事实不读取
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `FORBIDDEN`，不读取或返回任何归属；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 资料编辑请求不能改归属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 资料形状无组织字段；更新后现有部门投影和密码不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：整单返回 400 `VALIDATION_FAILED`，资料、归属、角色与负责人均保持不变，不静默忽略后继续保存；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 列表摘要不携带归属明细

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::summaryCarriesNoAffiliationFields
- Assertion scope: 摘要不暴露departments/teams数组
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：摘要只携带单个 `departmentId`/`teamId` 标识（可为 null），不返回部门/团队完整对象、负责人槽或多值数组；共享人员查找据此按单值分组；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人关系不自动计为成员归属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 真实仓储下领导事实/成员/归属有效；离职或角色/归属失配后不再授予团队负责人资格
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：详情不把负责人槽当普通成员归属；合法负责人槽应同时满足所属部门/团队不变量；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 电话号码属于用户基础信息

#### Scenario: 保存带区号的号码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::phoneIsTrimmedAndStoredAsText
- Assertion scope: 电话按文本保存，前导零与区号原样保留。

### Requirement: MBTI 必须属于十六型

#### Scenario: 合法十六型与大小写标准化

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::allSixteenMbtiTypesAreAcceptedAndNormalized
- Assertion scope: 十六型全部接受并规范化为全大写。

#### Scenario: 非十六型反例被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::invalidMbtiIsRejectedWithoutWrite
- Assertion scope: 非十六型按字段拒绝且不写入。

#### Scenario: 空值与清空保持既有语义

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::blankMbtiClearsAndNullPreserves
- Assertion scope: 空串清空，null 或缺省保持原值。

#### Scenario: 绕过前端也由后端拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::invalidMbtiOnCreateIsRejectedOverHttp
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::invalidMbtiOnUpdateIsRejectedWithoutWriteOverHttp
- Assertion scope: 绕过前端直发 HTTP 的非法 MBTI 在建立与更新时都被 400 拒绝且不写入。

### Requirement: 账号由具备管理权限的人员建立并自动生成初始密码

#### Scenario: 建立人员时自动生成初始密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
- Assertion scope: 创建返回由系统生成的一次性初始密码，长度与字节上限合法，响应 JSON 包含该密码，存储散列可匹配且不含明文；新员工可用该初始密码完成员工端登录。

#### Scenario: 录入请求不决定初始密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::createRequestCarriesNoPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::unknownFieldsOnUserRequestsAreRejectedOverHttp
- Assertion scope: `CreateRequest` 记录组件不含任何 password 字段，调用方不能提交自选密码；携带形状外字段的 HTTP 创建/更新整单 `400` 且不写入。
- Coverage note: 结构级断言加未知字段拒绝；未专门以 `password` 字段名发一次 HTTP 请求。

#### Scenario: 列表与详情不返回密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::readShapesCarryNoPassword
- Assertion scope: `UserDtos.Summary` 与 `UserDtos.Detail` 的记录组件均不含 password 字段，因此列表与详情序列化不出现初始密码、当前密码或散列。
- Coverage note: 这是响应形状断言；未逐字段比对真实 JSON 响应。

### Requirement: 登录名按原字符区分大小写

#### Scenario: Admin 与 admin 是两个账号

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UsernameCaseSensitivityMysqlTest.java::真实 MySQL：Admin/admin 建号与登录、错大小写 401、精确重复 409、搜索仍不区分大小写
- Assertion scope: 真实 MySQL 下 Admin/admin 是两个独立账号，错大小写登录 401。

#### Scenario: 查重与唯一约束区分大小写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UsernameCaseSensitivityMysqlTest.java::真实 MySQL：唯一索引按大小写敏感，仅大小写不同可并存
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/DuplicateUsernameMysqlTest.java::真库唯一键冲突：映射为 409 STATE_CONFLICT
- Assertion scope: 唯一索引大小写敏感，精确重复冲突映射为 409。

#### Scenario: 迁移不改写既有登录名

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UsernameCaseMigrationMysqlTest.java::真实 MySQL：V19->V22 保留混合大小写登录名，仅 username 列变为 utf8mb4_bin
- Assertion scope: V19→V22 迁移保留混合大小写登录名，仅改 username 列序理为 utf8mb4_bin。

#### Scenario: 账号维度频控区分大小写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::账号维度区分大小写：Admin 的失败不锁 admin
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::成功只清原字符账号桶，不清另一个大小写账号
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::successClearsOnlyExactCaseAccountBucket
- Assertion scope: 账号频控按原字符区分大小写，成功只清精确账号桶。

#### Scenario: 搜索仍不区分大小写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UsernameCaseSensitivityMysqlTest.java::真实 MySQL：Admin/admin 建号与登录、错大小写 401、精确重复 409、搜索仍不区分大小写
- Assertion scope: 搜索关键词仍不区分大小写，与账号大小写敏感并存。

### Requirement: 新口令准入采用最小规则

#### Scenario: 长度下限与上限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordPolicyBoundaryTest.java::minimumRetainsUtf16LengthSemantics
  - [X] pandora_server/src/com/pandora/server/tests/shared/CoreInputPartitionTest.java::passwordMinimumBoundary
  - [X] pandora_server/src/com/pandora/server/tests/shared/CoreInputPartitionTest.java::passwordBelowMinimumRejected
  - [X] pandora_server/src/com/pandora/server/tests/shared/CoreInputPartitionTest.java::passwordMaximumBoundary
  - [X] pandora_server/src/com/pandora/server/tests/shared/CoreInputPartitionTest.java::passwordAboveMaximumRejected
  - [X] pandora_server/src/com/pandora/server/tests/shared/CoreInputPartitionTest.java::passwordNormal
- Assertion scope: 长度下限按 UTF-16 码元计数。ASCII 五点样本接受 8、9、40、71、72，越界的 7、73 被拒绝并定位 newPassword。

#### Scenario: 上限按 UTF-8 字节而非字符

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordPolicyBoundaryTest.java::maximumCountsUtf8Bytes
  - [X] pandora_server/src/com/pandora/server/tests/shared/CoreInputPartitionTest.java::passwordMultibyteMaximumBoundary
  - [X] pandora_server/src/com/pandora/server/tests/shared/CoreInputPartitionTest.java::passwordMultibyteOverflowRejected
- Assertion scope: 长度上限按 UTF-8 字节计数。24 个汉字恰好 72 字节，接受；25 个汉字为 75 字节，定位 newPassword。

#### Scenario: 不要求复杂度

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordPolicyBoundaryTest.java::minimumRetainsUtf16LengthSemantics
  - [X] pandora_server/src/com/pandora/server/services/PasswordPolicy.java::requireAcceptable（源码人工复核，非自动化断言）：拒绝空白并校验长度，不含字符类别要求
- Assertion scope: 纯小写 8 字符口令与 emoji 口令均被接受，说明没有大写/数字/符号复杂度要求；源码人工复核确认策略只校验非空与长度。

#### Scenario: 纯空白不是有效口令

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordPolicyBoundaryTest.java::minimumRetainsUtf16LengthSemantics
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordContractTest.java::空口令不接受：口令不能写成一个空串
  - [X] pandora_server/src/com/pandora/server/tests/shared/CoreInputPartitionTest.java::passwordBlankRejected
- Assertion scope: 只含空格的 8 个 UTF-16 单元口令被策略拒绝；空串与 null 在仓储入口被拒绝。

#### Scenario: 生成口令满足同一规则

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/BootstrapAdminRunnerTest.java::未配置时跳过；配置不完整或口令不合规时启动失败
- Assertion scope: 系统生成的初始口令长度至少 8 个字符且 UTF-8 不超过 72 字节；部署期配置口令过短或超过 72 字节时引导失败。

### Requirement: 密码只以带盐不可逆散列持久化并统一经仓储入口转换

#### Scenario: 持久化的是带盐散列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordContractTest.java::落库的是带盐散列，不含明文
- Assertion scope: 落库值是带盐散列，不含明文。

#### Scenario: 所有写入路径同一入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordContractTest.java::不双重散列：重写一次后仍只有一个散列层
  - [X] pandora_server/src/com/pandora/server/repositories/UserRepository.java::saveWithPassword（源码人工复核，非自动化断言）：仓储入口负责散列转换
- Assertion scope: 重复写入不叠加散列层；统一入口由源码人工复核佐证。
- Coverage note: 未逐路径追踪录入、引导、本人改密与管理员重置四条调用链，只验证仓储入口本身不双重散列。

#### Scenario: 同一密码两次入库不可比

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordContractTest.java::同一口令两次入库不可比：盐不同，散列不同
- Assertion scope: 同一口令两次入库盐不同、散列不同。

#### Scenario: 不双重散列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordContractTest.java::不双重散列：重写一次后仍只有一个散列层
- Assertion scope: 已散列值重写不产生第二层散列。

#### Scenario: 读取不带出散列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::readShapesCarryNoPassword
- Assertion scope: 列表与详情读形状不携带散列。

#### Scenario: 唯一例外是一次性交付

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::resetPasswordRevokesTargetSessions
- Assertion scope: 明文口令只在录入与重置的一次性交付响应中出现，存储里始终只有散列；交付记录的 toString 不带出口令，列表/详情读形状也不带口令。
- Coverage note: 未检查日志、指标与 URL 中不出现一次性口令；这些仅由源码复核与审计脱敏测试间接佐证。

### Requirement: 密码校验以存储散列不可逆比对且散列参数可升级

#### Scenario: 校验针对散列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordContractTest.java::校验以存储散列比对：正确接受、错误拒绝
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordContractTest.java::对不存在的账号做等价比对：结果恒为否，但会真的跑一次散列
- Assertion scope: 校验只针对存储散列；不存在账号恒为否且消耗等价时间。

#### Scenario: 参数可升级

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordContractTest.java::低于当前工作因子的旧散列会被标记为需要升级
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::登录成功时按当前参数重散列旧口令
- Assertion scope: 旧参数散列被标记需升级，登录成功时按当前参数重散列。

### Requirement: 用户可修改自己的密码

#### Scenario: 本人改密

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::changeOwnPasswordRevokesAllSessions
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::changeOwnPasswordAcceptsMinimumLengthBoundary
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::changeOwnPasswordAcceptsMaximumUtf8ByteBoundary
- Assertion scope: 核验当前口令后写新散列，旧口令失效并撤销本人全部会话。

#### Scenario: 更改他人密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/ProfileController.java::changePassword（源码人工复核，非自动化断言）：本人改密入口使用当前会话用户，无目标用户参数
- Assertion scope: 本人改密入口使用当前会话用户，不接受目标用户参数；另有受权限约束的管理员密码重置入口。

#### Scenario: 失败不改变有效密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::failedPasswordChangeChangesNothing
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::changeOwnPasswordRejectsAboveMaximumWithoutRevocation
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::failedPasswordChangeChangesNothing
- Assertion scope: 当前口令校验失败时口令不变、会话不撤销。

### Requirement: 管理员以独立授权重置他人密码

#### Scenario: 管理员重置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::resetPasswordRevokesTargetSessions
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::resetPasswordRevokesTargetSessions
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::repeatedResetInvalidatesPreviousDeliveredPassword
- Assertion scope: 管理员重置使旧口令失效、新口令一次性交付并撤销目标全部会话。连续重置两次时第一次交付的口令失效，第二次有效，记录两次会话撤销。

#### Scenario: 资料编辑不能改密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::readShapesCarryNoPassword
- Assertion scope: 资料编辑请求形状无口令字段；口令变更只经独立入口。

#### Scenario: 非管理员重置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nonAdminCannotDisableOrResetPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::createIsAdministratorOnly
- Assertion scope: 创始人调用重置口令返回 FORBIDDEN，目标旧口令仍可用且没有会话被撤销；录入同样限管理员。

### Requirement: 登录失败对外只呈现统一结果

#### Scenario: 三种输入结果一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::账号不存在、口令错误、账号停用：同一 code、状态与文案
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::管理端登录的未知账号、错误密码与停用账号统一 401
- Assertion scope: 未知账号、错误口令、停用账号在同一端点返回同一 code、HTTP 状态与文案。

#### Scenario: 不转述可区分的服务端原话

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::缺失或伪造凭据一律 401，不泄露账号存在性
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::登录失败统一 401；退出后同一凭据 401；停用账号 401
- Assertion scope: 失败响应统一 401 文案，不携带可区分账号存在性的服务端原话。

### Requirement: 登录失败按账号与来源两个维度频控且阈值由部署配置

#### Scenario: 连续失败触发防护

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::同一账号连续失败达到阈值后，正确凭据也被拒绝
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::accountLockExpires
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::accountThresholdBlocksCorrectCredentials
- Assertion scope: 同一账号连续失败达到阈值后进入防护，正确凭据也被拒。领域测试中第一次失败返回 false、第二次返回 true，锁定后续失败返回 false；认证入口返回 429，并保留账号状态及口令。

#### Scenario: 分发尝试被限制

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::同一来源横扫多个账号达到阈值：来源维度独立生效
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::来源维度跨账号生效，且成功登录不清来源计数
- Assertion scope: 来源维度跨账号累计，横扫被限制；成功登录不清来源计数。

#### Scenario: 阈值与窗口由部署配置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::同一账号连续失败达到阈值后，正确凭据也被拒绝
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::同一来源横扫多个账号达到阈值：来源维度独立生效
  - [X] pandora_server/src/resources/application.yml:136-147（源码人工复核，非自动化断言）：登录防护阈值与窗口来自部署配置项
- Assertion scope: 以不同阈值构造的守卫分别按账号 2 次、来源 2 次触发防护，证明阈值参数实际生效；配置项来源由源码复核。
- Coverage note: 未通过 Spring 配置绑定启动上下文验证 `application.yml` 到守卫参数的注入链，只验证守卫对不同参数值的行为。

### Requirement: 防护的拒绝有明确有效期与恢复上限且不改变账号状态

#### Scenario: 到期自动恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::账号阈值触发防护，到期自动恢复
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::accountLockExpires
- Assertion scope: 防护到期后自动恢复，无需人工干预。10 秒锁定配置下，第 9999 毫秒剩余 1 毫秒，第 10000 与 10001 毫秒均返回空。

#### Scenario: 重复触发仍受恢复上限约束

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::重复触发延长防护但有上限，到点恢复
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::repeatedTriggersHaveRecoveryCap
- Assertion scope: 重复触发延长防护但受恢复上限约束，到点恢复。

#### Scenario: 防护期内的尝试不改变账号状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::同一账号连续失败达到阈值后，正确凭据也被拒绝
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::账号阈值触发防护，到期自动恢复
- Assertion scope: 防护期间正确凭据也返回 429，但用户仍为 ENABLED、原口令仍可校验；防护状态只存在于守卫自身，不改账号状态。

#### Scenario: 恢复不以明文为代价

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/PasswordContractTest.java::落库的是带盐散列，不含明文
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::同一账号连续失败达到阈值后，正确凭据也被拒绝
- Assertion scope: 恢复只清计数；防护前后用户存储仍是带盐散列，原口令校验仍通过，不涉及明文恢复。

### Requirement: 认证事件与防护可观测且日志与指标不含凭据

#### Scenario: 攻击量可观测

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::失败潮的防护计数可观测，指标与日志不含口令和令牌
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::来源维度跨账号生效，且成功登录不清来源计数
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsQueryTest.java::queryFiltersByHalfOpenTimeRangeAndSource
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsQueryTest.java::queryTreatsFromInclusiveAndToExclusive
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsQueryTest.java::truncationRespectsSourceFilter
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsQueryTest.java::concurrentOverflowAtSameTimestampReportsTruncation
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsQueryTest.java::overwrittenSampleNewerThanOldestRetainedIsReported
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsQueryTest.java::droppedSourceTrackingOverflowNeverHidesTruncation
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsQueryTest.java::longSourceIsBoundedAndFilteredByExactValue
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsQueryTest.java::controlCharactersInSourceAreEscapedInLogsAndFilterable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsQueryTest.java::concurrentWritesAndQueriesRemainConsistent
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsApiTest.java::adminQueriesAuthMetricsByTimeAndSource
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsApiTest.java::adminFiltersByStableSourceKey
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsApiTest.java::sourceAndSourceKeyAreMutuallyExclusive
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsApiTest.java::malformedSourceKeyReturnsFieldValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsApiTest.java::emptyBufferReturnsNullOldestAndZeroCounts
- Assertion scope: 连续失败、触发防护、被拒绝与成功可由 `AuthMetrics.snapshot()` 的 ATTEMPT/FAILURE/GUARD_TRIGGERED/REJECTED/SUCCESS 计数看出；HTTP 查询按半开 `[from,to)` 与精确来源过滤并返回有界采样元数据；同毫秒/并发覆盖、时钟回拨和来源范围淘汰时 `truncated` 不漏报；日志 `sourceKey` 是固定长度 SHA-256、可直接筛选且不含原文，`sourceDisplay` 可能截断/转义、不能作为筛选值，`source` 与 `sourceKey` 互斥；写入与查询同时运行的用例保持计数、截断和最终快照一致；空缓冲返回 null `oldestRetainedAt` 与 0 计数。
- Coverage note: 指标是进程内、固定容量的最近样本，不是跨重启/多实例的持久聚合；容量覆盖后查询计数不完整，`truncated` 只表示“可能不完整”，来源范围淘汰后可能保守多报。HTTP 端点复用 `audt:view`，仅 ADMIN 可读；矩阵由 `RolePermissionMysqlTest` 覆盖。

#### Scenario: 指标不含凭据

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::失败潮的防护计数可观测，指标与日志不含口令和令牌
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsApiTest.java::adminQueriesAuthMetricsByTimeAndSource
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthMetricsApiTest.java::adminFiltersByStableSourceKey
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::oneTimePasswordIsNotLoggedOnCreateOrReset
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditRedactionTest.java::snapshotsOmitSecretsAndRawPayload
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditRedactionTest.java::rawRequestAndSensitiveFieldsAreAbsent
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/CredentialAccessLogTest.java::accessLogOmitsCredentialsButShowsQueryStringProbe
- Assertion scope: 认证日志与 `AuthMetrics.snapshot()` 不含明文口令、错误口令、访问令牌或刷新令牌；建立/重置的一次性口令不出现在日志；测试专用访问日志不含正常请求中的口令、令牌及一次性口令，正常 URL 不携带凭据；认证指标 HTTP 响应白名单不含来源原值、来源键、账号、密码、散列或令牌；审计快照同样不含秘密与原始载荷。
- Coverage note: 测试专用 Tomcat access log 检查正常认证请求的请求行、口令与令牌；测试需要隔离 MySQL，生产默认未启用 access log。查询字符串会被记录，本测试不证明主动将凭据放入 URL 时会被脱敏。一次性交付值已补日志断言；认证指标查询路径本身不接收该值，不存在可再断言的指标输入路径。认证指标查询路径不接收凭据，除响应白名单和日志脱敏外没有可有意义新增的凭据断言；`adminFiltersByStableSourceKey` 已补“稳定键与原文均不回显”。来源/账号控制字符转义由 `AuthMetricsQueryTest::controlCharactersInSourceAreEscapedInLogsAndFilterable` 覆盖，属于日志注入防护而非凭据泄露断言。

### Requirement: 会话凭据退出后在服务端撤销且员工端长期保持

#### Scenario: 撤销后复用被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::退出在服务端撤销，重复退出不恢复
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionServiceTest.java::解析只接受 Bearer 且未过期、未撤销
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SessionBoundaryContractTest.java::revokeNormal
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SessionBoundaryContractTest.java::revokeAllNormal
- Assertion scope: 服务端撤销后同一凭据复用被拒；解析只接受未过期未撤销的 Bearer。

#### Scenario: 重复退出不恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::退出在服务端撤销，重复退出不恢复
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::logoutRevokesAndRepeatedLogoutDoesNotRestore
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SessionBoundaryContractTest.java::revokeRepeated
- Assertion scope: 重复退出幂等，已撤销凭据不会恢复。

#### Scenario: 过期访问凭据被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::过期凭据按未认证处理
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionServiceTest.java::解析只接受 Bearer 且未过期、未撤销
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SessionBoundaryContractTest.java::resolveOneMillisecondBeforeExpiry
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SessionBoundaryContractTest.java::resolveExactlyAtExpiry
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SessionBoundaryContractTest.java::resolveMalformedHeader
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::expiredSessionIsRejected
- Assertion scope: 过期凭据按未认证处理；解析器拒绝过期令牌。60 秒会话的到期前 1 毫秒仍可解析，到期时及之后均返回空；仓储唯一会话仍未撤销。

### Requirement: 员工端长期刷新凭据保持登录且不削弱撤销

#### Scenario: 员工端长期关闭后刷新

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionServiceTest.java::refreshAfterExpiryIssuesNewAccessAndKeepsRefreshCredential
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::refreshAfterAccessExpiryRotatesAccess
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::refreshUsesDatabaseRefreshIndexAndRevokesFamily
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SessionBoundaryContractTest.java::refreshNormal
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/RefreshTransactionMysqlTest.java::normalRefreshPersistsFamilyAcrossTransactions
- Assertion scope: 访问凭据过期后使用刷新凭据换取新访问凭据；刷新凭据本身保持同值，新访问记录写入摘要，旧访问凭据仍过期；真实 MySQL 下通过 `refresh_digest` 查找锚点并完成刷新。
- Coverage note: 单元用例使用进程内刷新索引构造器；`AuthSessionRefreshMysqlTest` 覆盖生产仓储构造器与真实事务路径，但未覆盖进程重启后的会话恢复。

#### Scenario: 刷新不复活旧访问凭据

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionServiceTest.java::refreshAfterExpiryIssuesNewAccessAndKeepsRefreshCredential
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::refreshAfterAccessExpiryRotatesAccess
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::refreshUsesDatabaseRefreshIndexAndRevokesFamily
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SessionBoundaryContractTest.java::refreshAfterAccessExpiry
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/RefreshTransactionMysqlTest.java::expiredAccessStillRefreshesAtBoundary
- Assertion scope: 刷新只新增访问记录，不改写旧访问记录；旧访问凭据刷新后仍不可用，刷新凭据也不能当访问凭据使用。MySQL 中旧访问恰好到期，刷新后旧行到期时间保持，新访问到期时间为当前加 60 秒。

#### Scenario: 管理端没有刷新能力

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionServiceTest.java::adminAndLegacySessionsCannotRefresh
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::adminSessionHasNoRefreshCredential
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::adminAndLegacySessionsCannotRefresh
  - [X] pandora_server/src/com/pandora/server/controller/AuthController.java:81-85（源码人工复核，非自动化断言）：刷新入口仅调用服务层，不按通道另行放行
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionServiceTest.java::issueWithOneSecondAccessTtl
- Assertion scope: 管理端签发结果没有刷新凭据；拿管理端访问凭据调用刷新同样返回 401/UNAUTHENTICATED。访问有效期设为 1 秒时，ADMIN 签发结果仍没有刷新凭据，用户与通道正确且记录增加一条。

#### Scenario: 撤销后刷新被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionServiceTest.java::revokedFamilyCannotRefresh
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::logoutRejectsRefreshFamily
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::disabledUserRefreshIsRejectedAndRevokesAccess
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::revokeAllOfUsesDatabaseAndRejectsRefresh
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SessionBoundaryContractTest.java::refreshRevokedFamily
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/RefreshTransactionMysqlTest.java::disabledRefreshRevokesFamilyPersistently
- Assertion scope: 退出撤销整族、`revokeAllOf` 或停用账号后，刷新凭据返回空/401；真实 MySQL 的 `revokeAllOf` 同样使刷新被拒；访问凭据同时不可用，重复刷新仍被拒。撤销会话族后拒绝刷新且记录不增加；停用账号的刷新请求返回 401，撤销在事务外可见且其他用户会话仍有效。

#### Scenario: 并发撤销与同毫秒并列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionServiceTest.java::revokeDuringRefreshDoesNotIssueUsableCredential
  - [X] pandora_server/src/com/pandora/server/services/AuthSessionService.java:205-270（源码人工复核，非自动化断言）：READ_COMMITTED 预检、签发后复查与并发撤销的补偿处理
- Assertion scope: 在刷新签发写入被阻塞期间执行撤销，刷新返回空并撤回刚签发的访问记录；不会把撤销后的长期会话交给客户端。
- Coverage note: 未真实构造“同毫秒并列”的两次事务排序，也未在真实 MySQL 上强制并发竞争；确定性单元用例只覆盖撤销发生在刷新保存期间的补偿路径。

#### Scenario: 历史会话不能刷新

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionServiceTest.java::adminAndLegacySessionsCannotRefresh
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::adminAndLegacySessionsCannotRefresh
  - [X] pandora_server/src/resources/db/migration/V47__auth_session_refresh.sql:1-23（源码人工复核，非自动化断言）：存量会话 refresh_digest 为空，不迁移、不补发刷新凭据
- Assertion scope: 无 `refresh_digest` 的 FIELD 会话在到期前仍可按访问凭据解析，但不能刷新；真实 MySQL 下同样返回空。

#### Scenario: 升级时仍有效的旧会话

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionServiceTest.java::adminAndLegacySessionsCannotRefresh
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::adminAndLegacySessionsCannotRefresh
  - [X] pandora_server/src/resources/db/migration/V47__auth_session_refresh.sql:1-23（源码人工复核，非自动化断言）：升级不撤销仍有效的旧会话，只在原到期时刻自然失效
- Assertion scope: 改造前的旧会话仍按原到期时刻可用，不被迁移撤销；到期后按未认证处理，且没有补发刷新凭据。

### Requirement: 凭据形式由实现选择但受本规格合同约束

#### Scenario: 更换令牌机制不改变合同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionServiceTest.java::签发只存摘要；toString 不输出令牌
- Assertion scope: 签发只存摘要、令牌不进日志/toString 是与实现无关的合同；更换机制时合同用例仍适用。

#### Scenario: 不引入外部通道

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AuthController.java:1-90（源码人工复核，非自动化断言）：凭据只经本服务 HTTP 端点交换，无外部投递通道
- Assertion scope: 凭据不经短信/邮件等外部通道（人工复核）；合同由端点清单佐证。

### Requirement: 首次登录与后续登录使用同一权限来源

#### Scenario: 员工首次登录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::员工端登录与 me：统一响应体、令牌与身份字段
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalFirstLoginAuthorizationTest.java::firstEmployeeLoginStillCannotEditEvenWithForgedRoleHeader`
- Assertion scope: 首次登录签发会话并返回身份字段，权限来自服务端矩阵；员工首次登录后携带真实会话及伪造管理员请求头修改目标，返回 403 FORBIDDEN，目标仓储未被访问。
- Coverage note: 用户、权限矩阵和目标仓储使用测试替身；测试使用生产会话、认证、权限和目标服务。

#### Scenario: 伪造客户端职位

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::管理员登录通道不能拿员工端令牌冒充
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::缺失或伪造凭据一律 401，不泄露账号存在性
  - [X] `pandora_server/src/com/pandora/server/tests/GoalTest/GoalMysqlTest.java::httpUsesTrustedIdentityAndRejectsInvalidRequestsWithoutMutation`
- Assertion scope: 客户端声明的职位不参与授权判定；伪造/缺失凭据一律 401；用户职位变为员工后，请求携带伪造管理员头仍返回 403，原目标保持不变，读取仍成功。
- Coverage note: 集成测试的认证身份由测试身份提供器生成；权限按变更后的用户事实判定。

### Requirement: 首次登录不设授权引导或强制改密

#### Scenario: 初始密码可直接首次登录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::员工以有效凭据登录管理端：签发管理端会话且准入通过
- Assertion scope: 初始口令按原样可完成首次登录，无强制改密拦截。

#### Scenario: 首次登录仍按矩阵授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::员工以有效凭据登录管理端：签发管理端会话且准入通过
- Assertion scope: 首次登录会话与后续会话使用同一矩阵授权，无新手放宽。

#### Scenario: 登录响应无强制阻塞标记

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::员工端登录与 me：统一响应体、令牌与身份字段
- Assertion scope: 登录与 me 响应不包含 `mustChangePassword` 分支字段（data 与 data.user 均显式负断言），也没有密码散列字段。

### Requirement: 首个管理员沿用部署期授权初始化

#### Scenario: 部署期建立首个管理员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::registersOnEmptyDatabase
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AdminSetupHttpMysqlTest.java::emptyApplicationRegistersWithFixedCode
- Assertion scope: 空库保持待设置；固定设置码注册成功后状态完成，唯一管理员散列接受自选密码；全应用 HTTP 用例验证真实待设置状态、固定码注册和 Web 登录。

#### Scenario: 可选配置不是本轮必须功能

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AdminSetupFixedCodeTest.java::fixedCodeIgnoresLegacySettingsInBothProfiles
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AdminSetupHttpMysqlTest.java::emptyApplicationRegistersWithFixedCode
- Assertion scope: 在 `dev`、`prod` profile 注入旧 `ADMIN_SETUP_CODE_SHA256` 后，配置值被拒且首层校验前不访问数据库；全应用用例中旧 bootstrap 配置不建号，旧码被拒，固定码通过并完成注册。
- Coverage note: 全应用用例使用 `test` profile；双 profile 配置无效性由独立上下文覆盖。

#### Scenario: 不存在登录期建号入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AdminSetupHttpMysqlTest.java::emptyApplicationRegistersWithFixedCode
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::failedRegistrationKeepsLegacyState
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AdminSetupFixedCodeTest.java::repeatedWrongSetupCodesAreRateLimitedBeforeDatabaseReads
- Assertion scope: 未持有效设置码的注册请求返回 `403` 且不创建账号；错误码与缺失码返回同一业务提示；持有有效码但用户名冲突返回 `409`；拒绝响应不暴露账号存在性；同一来源连续错误设置码达到阈值后返回 `429`，且在设置码校验失败前不读取数据库或账号仓储。
- Coverage note: 建号入口是独立设置端点而非登录接口；未用路由清单断言不存在其他登录期建号入口。新增频控用例使用真实 `LoginAttemptGuard` 与 mock 仓储。

### Requirement: 在岗人员计数排除已离职用户

#### Scenario: 全公司范围计数不按组织过滤

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserActiveCountTest.java::五职位读取同一全公司 ENABLED 计数；DISABLED 不计入且不读组织归属
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserActiveCountHttpTest.java::在职员工：读取全公司 ENABLED 计数，DISABLED 不计入
- Assertion scope: 五职位读取同一全公司 ENABLED 计数，不按组织过滤。

#### Scenario: 离职后不计入在岗人数

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::activeCountExcludesDisabled
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserActiveCountTest.java::五职位读取同一全公司 ENABLED 计数；DISABLED 不计入且不读组织归属
- Assertion scope: DISABLED 不计入在岗人数，不读组织归属。

#### Scenario: 空集合与查询失败不同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserActiveCountTest.java::真空人员集合返回 0
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserActiveCountTest.java::计数查询失败向外传播，不伪装成 0
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserActiveCountTest.java::emptyCompanyReturnsZero
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserActiveCountTest.java::countFailurePropagatesInsteadOfZero
- Assertion scope: 空集合返回 0；查询失败向外传播，不伪装成 0。

### Requirement: 用户业务失败映射到稳定错误码

#### Scenario: 用户失败按操作条件映射

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::userLifecycle
- Assertion scope: 离职保留部门/team、清团队槽并失效；复职两个字段为空、角色员工，两个动作均撤销会话
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回对应稳定 code 和 HTTP 状态，并保持所列数据效果；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 重置失败不交付新密码

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::resetPersistenceFailureDoesNotDeliverPassword
- Assertion scope: saveWithPassword入口抛异常时无凭据响应、原密码hash不变且不撤销会话
- Coverage note: A缺口：真实事务在部分落库后故障的回滚尚待隔离数据库断言；当前故障注入发生在仓储写入口。

#### Scenario: 无权限与不存在分别处理

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nonAdminCannotDisableOrResetPassword
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::resetMissingUserDeliversNothing
- Assertion scope: 非管理员办理离职/重置FORBIDDEN，目标及会话不变；管理员重置不存在用户NOT_FOUND，不撤销会话
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：分别返回 `FORBIDDEN` 与 `NOT_FOUND`，文案不返回目标资料或内部查询细节；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 不泄露账号存在性且凭据失败先于准入

#### Scenario: 无枚举入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::missingOrForgedCredentialsAreUnauthenticated
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::credentialFailuresAreIndistinguishable
- Assertion scope: 管理端登录对未知账号、错误密码和停用账号返回同一失败且不含账号存在性字段；无令牌或伪造令牌访问认证会话返回统一 `401`，不泄露账号状态。
- Coverage note: 只覆盖登录与会话路由的响应；未枚举认证控制器全部公开路由，仓库级“无枚举入口”仍需人工审查。

#### Scenario: 凭据失败先于任何登录规则

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::invalidOrDisabledCredentialsNeverReadPosition
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::credentialFailuresAreIndistinguishable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable
- Assertion scope: 错误密码或停用账号在读取职位之前即返回统一认证失败；HTTP 响应无 `adminAdmission`、无数据、无账号存在性差异。

#### Scenario: 有效凭据不因职位被额外拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::nonAdminsCannotLoginToWeb
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::employeeCannotLoginToAdminConsole
- Assertion scope: 账号有效、凭据正确时仍按当前职位校验 Web 准入；非管理员得到 `DENIED` 且不签发 Web 会话，员工端登录合同不受影响。

### Requirement: 防护不改变职位、权限矩阵与登录规则

#### Scenario: 矩阵与职位集合不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::来源维度跨账号生效，且成功登录不清来源计数
  - [X] `pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionEvaluatorTest.java::employeeHierarchyDegeneratesToSelfForEveryRelationship`
- Assertion scope: `PermissionEvaluatorTest` 验证用户层级判定对员工在所有关系下退化为本人；`LoginAttemptGuardTest` 只验证失败计数与防护状态，不读取或改写矩阵。
- Coverage note: 未在“防护开启前后”对同一矩阵调用做 A/B 对照；该测试只证明矩阵判定本身，`LoginAttemptGuardTest` 也不触碰矩阵。

#### Scenario: 防护不分职位

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/LoginAttemptGuardTest.java::账号维度区分大小写：Admin 的失败不锁 admin
  - [X] `pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::failedLoginThresholdAppliesToAdministratorsAndEmployees`
- Assertion scope: 防护桶只按账号与来源，不分职位（人工复核）；管理员和员工连续两次认证失败后，正确凭据均返回 429 RATE_LIMITED；五个职位一致生效的参数化断言仍缺失。
- Coverage note: 现有用例只覆盖管理员与员工两个职位，未对五个职位做参数化断言。

### Requirement: 姓名与身份证号仅管理员可改

#### Scenario: 非管理员改自己的姓名被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 非管理员在管理端更新接口改自己的姓名返回 FORBIDDEN，姓名保持原值；该用例与身份证权限共用同一字段权限入口。

#### Scenario: 非管理员清空身份证号被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 非管理员提交空串清空身份证号返回 FORBIDDEN，身份证号保持原值，且拒绝先于唯一性检查。

#### Scenario: 原值回填不算改动

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 非管理员回填与现值相同的身份证号并同时修改电话时请求成功，电话写入，身份证号保持原值。

#### Scenario: 管理员可改

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 管理员更新入口接受姓名与身份证号并写入规范化后的值（姓名按代码点校验，末位小写 x 规范为 X）。

### Requirement: 身份证号邮箱与生日的校验口径

#### Scenario: 身份证末位小写 x

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 小写x规范为X并推导生日
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按大写 `X` 保存；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 身份证长度或字符非法

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 非法证件长度或字符返回VALIDATION_FAILED并定位idCard
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(idCard)`，不创建或变更记录；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 邮箱形状非法

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 非法邮箱形状及长度定位email
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(email)`；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 生日越界

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::idCardRequiredDateAndChecksumRules
- Assertion scope: 证件日期早于1900、未来日、无效日或校验位错误定位idCard
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED(idCard)`；独立 birthday 字段按未知字段拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 容器为 UTC 时的业务当天

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::idCardBirthdayTodayUsesBusinessZone
- Assertion scope: 容器UTC时按东八区业务当天接受当天生日并拒绝未来日
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：按业务当天接受，不因 UTC 仍是前一日而拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 身份证号已被占用

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::duplicateIdentityDistinguishesActiveAndDepartedWithoutCreatingUser
- Assertion scope: 重复证件409且按在岗/离职提示，不创建重复人员
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：创建时在岗返回“已有此人（仍然在岗）”、离职返回“请为其办理复职（已离职）”；更新冲突返回 `STATE_CONFLICT`；均不创建重复用户、不静默覆盖既有记录；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 更新本人原身份证号允许

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 本人原号码回填不当作身份变更，非管理员变更在查重前拒绝
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：不按重复拒绝，允许保存其它资料；查重排除当前用户，不把自己的原值判为他人占用；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 多人未登记身份证号

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::unregisteredIdentityFieldsStayNullInDetail
- Assertion scope: 历史未登记证件维持null
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：唯一约束不生效，不因空值互相冲突；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 新字段的留空语义

#### Scenario: 空串清除文本字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::blankTextClearsAndSelfUpdateKeepsBirthday
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::adminBlankTextClearsAndNullBirthdayPreserves
- Assertion scope: 本人与管理员入口的邮箱、电话、MBTI 空串都清空，生日不受空串影响。

#### Scenario: 缺省保持原值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::adminBlankTextClearsAndNullBirthdayPreserves
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::birthdayOnCreateOrUpdateIsRejected
- Assertion scope: 省略 birthday 且证件不变时保留历史生日；显式 birthday 键包含 null 时整单拒绝。

#### Scenario: 不因空串清空生日

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::blankBirthdayIsRejected
- Assertion scope: 生日空串被拒绝而非读成 null 清除。

### Requirement: 用户头像路径由服务端生成并持久化

#### Scenario: 本人首次上传生成受控路径

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::uploadsToOssWithServerGeneratedKey
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::normalizedContentCommitsAndIsReadableImmediately
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::avatarUrlIsExposedWithoutStoragePath
- Assertion scope: 本人上传写入服务端生成的本人前缀 Key；服务返回 `/api/users/{id}/avatar?v=uuid`；HTTP 详情/列表对未设置或越界引用不返回 avatarUrl，对有效 Key 返回同一形状且不含 `avatars/`。
- Coverage note: 测试前缀为空或未显式断言 Key 的环境前缀；未逐项断言响应不含 Bucket、Endpoint、签名或 `avatar_object_key` 字段。

#### Scenario: 客户端不能提交路径

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::clientLocationNeverSelectsObject
- Assertion scope: 携带文件名、URL、跨用户和跨环境位置时不参与 Key 生成，实际对象只属于本人受管前缀；最后一次 PUT 使用本人 Key，客户端位置参数未触发 GET/DELETE，存储键不包含 intruder 或 `..`。
- Coverage note: 现有断言只检查最后一次 PUT 与对象前缀，未遍历全部 PUT Key 证明客户端指定 Key 从未写入。

#### Scenario: 未设置头像

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeyMigrationMysqlTest.java::dropsLegacyReferencesWithoutCopying
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::unsetAvatarReturnsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::avatarUrlIsExposedWithoutStoragePath
- Assertion scope: 旧有测试头像不复制，未设置头像的新列为 null；旧列不存在；HTTP 未设置时无 avatarUrl 且读取返回 404。
- Coverage note: 未断言本地磁盘查询或旧字段读取路径。

### Requirement: 本人头像上传与图片校验

#### Scenario: PNG/JPEG 合法上传

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::validContentIsNormalizedBeforePut
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::normalizedContentCommitsAndIsReadableImmediately
- Assertion scope: PNG/JPEG、伪扩展名和不准确声明 MIME 的真实合法图片均归一化为最长边不超过 512 的 PNG，PUT 类型 image/png；真实提交后认证读取返回该新 PNG 与 ETag，立即生效。

#### Scenario: 超过 2 MiB

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::uploadSizeBoundaryRejectsWithoutOss
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::multipartLimitKeepsStructuredFailure
- Assertion scope: 体积上限前一点和上限合法写入 `image/png`；上限后一字节及 Multipart 超限返回 `VALIDATION_FAILED(file)`，PUT 计数不增加。
- Coverage note: `uploadSizeBoundaryRejectsWithoutOss` 在超限前有合法上传，但未捕获或断言旧 Key 与旧对象字节；`multipartLimitKeepsStructuredFailure` 未准备旧头像。

#### Scenario: 伪 MIME、GIF 与不可解码文件

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::invalidFormatsNeverReachStorage
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::fakeImageReturnsFieldValidation
- Assertion scope: Service 对真实 GIF 与 4 字节随机内容返回 `VALIDATION_FAILED`，PUT 不增加，旧 Key 与旧对象保持；HTTP 文本伪 PNG 返回 400 且定位 `error.fields.file`。
- Coverage note: 现有测试未覆盖 WebP 与截断内容；文本伪 PNG 仅由 HTTP 测试覆盖。

#### Scenario: 尺寸过小或过大

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::dimensionAndPixelBoundariesRejectBeforeStorage
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::validContentIsNormalizedBeforePut
- Assertion scope: 宽高 15/4097、4000×4001 与 4096×4096 等非法尺寸返回 `VALIDATION_FAILED`，PUT 不增加，旧 Key 与旧对象保持；16–4096 边界及 4000×4000 合法上传后输出最长边不超过 512；PNG/JPEG 800×600 归一化保持 4:3。
- Coverage note: 未断言 `fields.file`，也未以解码计数证明非法尺寸在完整解码前被拒。

#### Scenario: 上传不存在审核态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::uploadSucceedsWithoutReviewState
- Assertion scope: 上传成功返回受控 `avatarUrl`，响应中不存在 `reviewStatus` 或 `pendingReview`。
- Coverage note: 现有测试未查询数据库或 schema，数据库侧无审核状态未验证。

### Requirement: 头像读取服从用户可见权限

#### Scenario: 有查看权限的同事读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::colleagueWithViewPermissionReadsTargetAvatar
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::authorizedReadReturnsPngAndPrivateVersionCaching
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::readsOwnAvatarWithVersionEtag
- Assertion scope: 认证同事按 `user:view` 读取返回 PNG、ETag 和 PNG 首字节；本人读取的 ETag 带引号并可用 `If-None-Match` 返回 304。
- Coverage note: HTTP 测试未断言 `Cache-Control: private, no-cache`，也未断言响应头、正文和 DTO 不含 OSS 地址、签名、`avatar_object_key` 或完整 Key。

#### Scenario: 无权限读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::deniedViewNeverReadsOss
- Assertion scope: 矩阵拒绝时返回 `FORBIDDEN`，GET 次数不增加。

#### Scenario: 未认证读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::unauthenticatedReadNeverCallsOss
- Assertion scope: 缺失凭据的上传和读取都返回 401 `UNAUTHENTICATED`；读取的 GET 次数不增加。

#### Scenario: 未设置或文件缺失

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::nullReferenceAndNoSuchKeyReturnNotFound
- Assertion scope: null 引用返回 404；带对象 Key 但明确 NoSuchKey 时返回 404，并真实执行一次 GET。
- Coverage note: 未断言 null 引用不调用 OSS、磁盘查询或数据库引用不变。

#### Scenario: 非法对象引用与存储故障

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeysTest.java::rejectsForeignOrMalformedAvatarKeys
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::traversalPathIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::crossUserPathIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::invalidReferencesNeverDriveExternalDeletion
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::storageFailureIsInternalErrorNotMissingAvatar
- Assertion scope: 越界路径和跨用户 Key 的读取返回 `NOT_FOUND`；非法旧引用不驱动外部 DELETE；合法引用的云端拒绝、超时、凭证或不可用故障返回 `INTERNAL_ERROR`，且读取真实执行一次 GET。
- Coverage note: 未对非法引用断言 HTTP 404 或 OSS GET 次数；HTTP 只覆盖合法引用的存储故障。

### Requirement: 头像替换失败保留旧值并补偿文件

#### Scenario: 数据库更新失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::rollbackAfterSaveFlushOrCommitCompensatesOnlyNewObject
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::actualCommitFailureRollsBackAndCompensatesNewObject
- Assertion scope: 真实 MySQL 约束触发失败、显式 rollback-only 与实际 commit 失败三条路径均保留旧引用与旧对象，并补偿删除本次新对象。
- Coverage note: 保存与 flush 未单独注入失败；回滚路径未注入补偿删除失败，未断言删除失败时数据库异常仍为主错误。

#### Scenario: 新文件写入失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::putFailureAndLostResponseDoNotCommitReference
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::collisionNeverDeletesExistingObject
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::sweepRecoversOrphansWithoutCallbackState
- Assertion scope: PUT 明确拒绝不写新对象；响应丢失后不提交新引用、旧引用保持、未知新 Key 保留；碰撞对象不被补偿删除；`sweepRecoversOrphansWithoutCallbackState` 在独立测试中对手工孤儿执行后续扫描删除。
- Coverage note: 这些是不同测试状态，未在同一对象链条上连续验证“丢响应后由后续扫描删除未知 Key”；扫描用例使用手工孤儿对象。

#### Scenario: 提交后清理旧文件

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::replacementDeletesOldFileAfterSuccess
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::afterCommitDeleteFailureStillReturnsCommittedAvatar
- Assertion scope: 替换成功后删除旧对象；真实 MySQL 提交后删除失败时上传仍返回成功，新引用和新对象可读，旧对象保留。
- Coverage note: 未在提交后删除失败场景中断言旧对象由后续扫描回收。

#### Scenario: 路径穿越

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeysTest.java::rejectsForeignOrMalformedAvatarKeys
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::traversalPathIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::crossUserPathIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::invalidReferencesNeverDriveExternalDeletion
- Assertion scope: Key 生成和 URL 拒绝绝对路径、`..`、他人归属与其他环境；越界/跨用户引用读取返回 `NOT_FOUND`；非法旧引用不触发外部 DELETE。
- Coverage note: 未断言非法引用的 HTTP 404 或 OSS GET 计数；回调/扫描删除只由 `invalidReferencesNeverDriveExternalDeletion` 的 DELETE 计数覆盖。

#### Scenario: 并发替换与结果不明

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::concurrentReplacementsUseUserLock
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::unknownCommitDefersDeletionUntilCurrentRead
- Assertion scope: 两连接控制竞争，后写见先提交事实；注入已提交/未提交但 STATUS_UNKNOWN，确认不即时删新对象，独立持锁刷新后只删无引用对象。

### Requirement: 头像无引用对象可在退出后恢复清理

#### Scenario: 崩溃与补偿失败后回收

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::sweepRecoversOrphansWithoutCallbackState
- Assertion scope: 以真实数据库手工构造孤儿对象并注入删除失败；扫描不删除当前引用，删除失败时孤儿保留，恢复后下一轮删除。
- Coverage note: 未构造 PUT 后未提交、提交后未清旧或进程退出状态；现有用例只覆盖手工孤儿与删除失败重试。

#### Scenario: 清理不干扰在途替换

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::cleanupWaitsForWriterAndSkipsYoungOrUncertainObjects
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::cleanupLockTimeoutPreservesObject
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::cleanupQueryFailurePreservesObject
- Assertion scope: 真实并发上传持锁时清理等待；宽限期前、等于、后一时刻边界；真实锁超时与查库故障均跳过，恢复后下一轮可删，不误删引用对象。

#### Scenario: 未知命名与其他业务对象保留

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::cleanupPreservesMalformedForeignAndUnresolvedObjects
- Assertion scope: 混合他人用途、其他环境、错误 UUID、用户不存在及未知归属对象，均不删除。
- Coverage note: 未断言严格合法的无引用孤儿在本场景被删除；该测试只覆盖异常与无法解析对象的保留。

### Requirement: 员工姓名按字符集与码点长度校验

#### Scenario: 姓名五点边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::createAndUpdateAcceptFiveRepresentativeNameLengths
- Assertion scope: 创建及更新验证 1、2、16、31、32 个汉字；只允许汉字与 ·，拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符拒绝，原姓名保持。

#### Scenario: 姓名空值与非法字符

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::createAndUpdateAcceptFiveRepresentativeNameLengths
- Assertion scope: 创建及更新验证 1、2、16、31、32 个汉字；只允许汉字与 ·，拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符拒绝，原姓名保持。

#### Scenario: 只允许汉字与间隔号

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::createAndUpdateAcceptFiveRepresentativeNameLengths
- Assertion scope: 创建及更新验证 1、2、16、31、32 个汉字；只允许汉字与 ·，拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符拒绝，原姓名保持。

#### Scenario: 存量姓名未改写时不阻断其他字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::legacyNameDoesNotBlockUnrelatedUpdates
- Assertion scope: 历史姓名（如 `Anne-Marie`）在未改写时只改手机号与邮箱可成功，原姓名保持；把姓名改成另一个不符合规则的值仍按 realName 返回 400，整单不写入。

### Requirement: 身份证必填、真实出生日期与校验位

#### Scenario: 合法证件推导生日

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::idCardRequiredDateAndChecksumRules
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 覆盖必填、形状、真实日期、上下限、校验位、X 归一、重复冲突、非管理员拒绝、换证推导及历史非身份资料更新。

#### Scenario: 缺省、空白与历史数据

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::idCardRequiredDateAndChecksumRules
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 覆盖必填、形状、真实日期、上下限、校验位、X 归一、重复冲突、非管理员拒绝、换证推导及历史非身份资料更新。

#### Scenario: 非法证件与重复证件

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::idCardRequiredDateAndChecksumRules
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 覆盖必填、形状、真实日期、上下限、校验位、X 归一、重复冲突、非管理员拒绝、换证推导及历史非身份资料更新。

#### Scenario: 身份修改权限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::idCardRequiredDateAndChecksumRules
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 覆盖必填、形状、真实日期、上下限、校验位、X 归一、重复冲突、非管理员拒绝、换证推导及历史非身份资料更新。

### Requirement: 生日只读且仅由身份证推导

#### Scenario: 独立生日写入被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::birthdayOnCreateOrUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::birthdayOnSelfUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::independentBirthdayIsRejectedWithoutChangingUser
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::idCardRequiredDateAndChecksumRules
- Assertion scope: 生日独立写入含 null 均拒绝且整单不写；合法新证件推导生日，改证同步，缺省保留历史资料。

#### Scenario: 换证同步生日

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::birthdayOnCreateOrUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::birthdayOnSelfUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::independentBirthdayIsRejectedWithoutChangingUser
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::idCardRequiredDateAndChecksumRules
- Assertion scope: 生日独立写入含 null 均拒绝且整单不写；合法新证件推导生日，改证同步，缺省保留历史资料。

### Requirement: 手机号统一为可空中国大陆 11 位

#### Scenario: 合法手机号与空清除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::phoneBoundaryAtAllWriteEntries
- Assertion scope: 创建/管理员更新/本人更新共用手机号校验；合法号码、非法分区与空清除断言按实际入口覆盖，拒绝时不留半写。

#### Scenario: 非法手机号

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::phoneBoundaryAtAllWriteEntries
- Assertion scope: 创建/管理员更新/本人更新共用手机号校验；合法号码、非法分区与空清除断言按实际入口覆盖，拒绝时不留半写。

### Requirement: 用户详情提供真实日历工龄

#### Scenario: 日历年月日与业务时区

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/EmploymentDurationTest.java::calendarDuration
- Assertion scope: 断言闰年、月末、跨年、业务时区、同日及未来/缺失起点，原天数不变

#### Scenario: 只读并实时派生

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/EmploymentDurationTest.java::detailContract
- Assertion scope: 断言详情随后端日期变化、更新返回派生值；未知写字段拒绝且不写资料；实体无工龄列

### Requirement: 复职清空归属池

#### Scenario: 复职回到员工池

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::responsibleRestoreKeepsPasswordPoolAndAssociationWithoutReclaiming
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::restorePreservesPasswordAndClearsHistoryAffiliation
- Assertion scope: 复职保留原密码散列、清历史归属及槽位并撤销会话，调用C 真实业务路径补充：办理离职、顺延后再复职，正常登录可读到员工角色及空部门/团队，回池期间无旧任务查看或编辑资格。
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：用户状态恢复 `ENABLED`，部门/团队为空、无负责人槽、角色为员工，可由组织树重新分配；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 复职不恢复旧授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::responsibleRestoreKeepsPasswordPoolAndAssociationWithoutReclaiming
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::restorePreservesPasswordAndClearsHistoryAffiliation
- Assertion scope: 复职保留原密码散列、清历史归属及槽位并撤销会话，调用C 真实业务路径补充：复职回池不夺回任务负责人，随后显式分配原部门只使保留的普通关联恢复查看，不恢复维护权。
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：旧归属不自动生效，负责人槽不恢复，旧任务不把负责人改回复职人员；任务继续按顺延后的当前事实判断。

#### Scenario: 复职不改变密码且旧会话不复活

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::responsibleRestoreKeepsPasswordPoolAndAssociationWithoutReclaiming
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::restorePreservesPasswordAndClearsHistoryAffiliation
- Assertion scope: 复职保留原密码散列、清历史归属及槽位并撤销会话，调用C 真实业务路径补充：用复职前原密码重新登录成功，复职前旧会话访问资料返回 UNAUTHENTICATED。
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：密码凭据不变，原会话继续失效，用户可用原密码重新登录；忘记密码走已有重置接口，不随复职新建密码或发送初始凭据；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 重复复职幂等

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::userLifecycleRepeatedRestoreDoesNotUndoAppointment
- Assertion scope: 重复复职不撤销后来任命，不再次调用C/撤销会话
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回成功或明确的当前状态结果，不重复清空、不创建新用户、不改写历史；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 复职与任命或移动并发

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::writeGuardSerializesTwoAssignments
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationUsesCurrentActor
- Assertion scope: 两个真实事务分配串行，后者最终部门生效且各调用C一次；门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；操作者已降员工时不能用旧管理员快照写入
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：按用户行锁串行；后进入者看到已复职、清空归属或最新任命事实，最终状态满足单值/槽位不变量，不把旧任务负责人或旧组织恢复。

### Requirement: 顶层用户只读且不可任职

#### Scenario: 顶层不能被纳入组织

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：操作被拒绝，顶层节点只保留只读展示，不写入归属或槽位；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 顶层不可离职

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 管理员/创始人不能分配到部门/团队、任命为负责人或离职，字段和角色不变
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：返回 `VALIDATION_FAILED`，账号状态与角色保持不变；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 只读区不授予额外权限

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationTopExcluded
- Assertion scope: 顶层人员不能进入组织或担任负责人；任务权限与界面由B/D负责
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：不提供角色/权限编辑或组织任命入口；任务维护与审核仍按当前负责人/当前审核人规则判定；B/D/E契约生成与展示部分：不提供角色/权限编辑或组织任命入口；任务维护与审核仍按当前负责人/当前审核人规则判定。

### Requirement: 组织事实写入统一触发修正

#### Scenario: 人员移动触发任务修正

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::crossDepartmentMoveSucceedsTaskToOriginalDepartmentHead
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::sameDepartmentTeamChangeKeepsResponsibleAndHistoryRecipients
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::leavingTeamKeepsResponsibleAndMovesReviewerToDepartmentHead
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::returnToPoolClearsAffiliationAndMovesTaskToDepartmentHead
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::repairFailurePropagatesForTransactionRollback
- Assertion scope: 门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；C异常向调用方传播，不吞错（实际数据库回滚另见SQLite） 跨模块真实 HTTP 路径补充：跨部门、同部门换组、出组和回池后，检查任务负责人、当前审核人与原开放请求收件资格，固定部门、创建人、状态和轮次不因人事变化改写。
- Coverage note: 新增 HTTP 路径覆盖普通员工跨部门、换组、出组和回池后的任务/审核/通知结果；负责人跨组织调任时的旧领导槽释放未由这些新增路径单独覆盖。

#### Scenario: 负责人任免触发任务修正

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentLeaderAppointmentReplacementAndClearRecomputeOpenRequest
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::teamLeaderAppointmentReplacementAndClearRecomputeOpenRequest
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::organizationAuthorizationLocksBeforeChanges
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::repairFailurePropagatesForTransactionRollback
- Assertion scope: 门闩→用户→部门→团队锁先于用户保存，flush/clear后才调用C；C异常向调用方传播，不吞错（实际数据库回滚另见SQLite） 跨模块真实 HTTP 路径补充：同一待审任务先后任命、替换、清空部门或团队负责人，每一步检查当前审核人与同一通知请求的读取/处理权限，不新增审核轮次或顺延版本。
- Coverage note: 新增 HTTP 路径覆盖任命、替换、清空后的审核资格与原请求；任命同时使原任务负责人跨组织失效的单独路径仍未新增。

#### Scenario: 离职复职触发任务修正

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::responsibleRestoreKeepsPasswordPoolAndAssociationWithoutReclaiming
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::vacantLeaderFallsBackToFounderWithoutAutoApproval
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::restorePreservesPasswordAndClearsHistoryAffiliation
- Assertion scope: 复职保留原密码散列、清历史归属及槽位并撤销会话，调用C 跨模块真实 HTTP 路径补充：离职立即撤销旧会话，负责人顺延部门老总或创始人，原开放请求收件资格随之切换，任务状态与轮次保持。 真实业务路径补充：顺延后复职、回原部门仍保留接任结果，普通关联没有重复插入，顺延版本数保持一条。
- Coverage note: 新增 HTTP 路径覆盖离职顺延、复职不恢复负责人及保留密码；重复或并发复职未由这些新增路径单独覆盖。

#### Scenario: 组织删除触发任务修正

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::teamDeletionOnlyClearsTeamAndKeepsTaskOpenRequest
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsArchiveIncludesDeparted
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsDeleteIncludesDeparted
- Assertion scope: 部门归档清理人员并传已删除部门排除上下文；团队删除只清team并保留部门 跨模块真实业务路径补充：团队删除仅清团队归属并切换原任务审核人；部门归档保留任务状态、负责人及历史且排除普通任务/通知集合，不执行普通顺延，仅清个人名单顺序。
- Coverage note: 新增 HTTP 路径覆盖团队删除与部门归档的正常业务结果；未新增组织锁竞争或修正失败时的真实 MySQL 整体回滚路径。

#### Scenario: 修正失败整体回滚

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackAffiliationAndSlot
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::databaseFailureRollsBackArchiveAndLeaderSlots
- Assertion scope: 真实事务中C失败后用户团队/角色和团队负责人槽回滚；数据库trigger中止团队停用时部门状态、用户team及负责人槽均回滚
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：组织事实、用户归属、任务与通知整体回滚，不留下半写或旧审核人继续处理。

#### Scenario: 读取不修复脏数据

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server/controller'); assert not any('reconcileBeforeRead' in p.read_text(encoding='utf-8') or 'RelationReadGate' in p.read_text(encoding='utf-8') for p in r.glob('*.java')); assert not Path('pandora_server/src/com/pandora/server/services/RelationReadGate.java').exists()"
- Assertion scope: 所有Controller源码无旧读取前对账调用及依赖，旧RelationReadGate源文件不存在；不以此断言B的全部getter。
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：只报告/安全拒绝，不自动改字段、槽位、任务或通知；修复只走显式迁移或组织事实修正。

### Requirement: 人员列表与详情只暴露单值归属

#### Scenario: 列表摘要携带单值标识

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::summaryCarriesNoAffiliationFields
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::realMemberQueryFiltersDepartedAndArchive
- Assertion scope: 摘要无多值数组；真实分页按单值部门/team过滤在职成员
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：每行只含单个 `departmentId`/`teamId` 与既有识别字段，可直接按部门/团队分组，不需要再调用旧关系接口；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 详情单个对象

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::detailReturnsActiveAffiliationProjection
- Assertion scope: 详情department/team为单对象、team内含deptId
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：`department` 与 `team` 各为单个对象，团队对象含 `deptId`；不出现 `departments`/`teams` 数组；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 空归属成功

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::detailWithoutAffiliationsReturnsEmptyArrays
- Assertion scope: 无归属详情成功且department/team为null
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：摘要标识为 null、详情对象为 null，请求成功；不以空数组或旧关系行填充；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 归档或离职隐藏

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 离职用户有效归属/成员/负责人资格隐藏
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：有效列表与详情不返回该归属；任务、历史与审计仍保留，读取不自动修复。

#### Scenario: 不查询旧关系表

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server'); forbidden=('UserDepartmentRepository','UserTeamRepository','UserDepartmentService','UserTeamService'); assert not [(str(p),x) for p in r.rglob('*.java') if 'tests' not in p.parts and p.name != 'TargetSchemaContractValidator.java' for x in forbidden if x in p.read_text(encoding='utf-8')]"
- Assertion scope: 非测试运行时Java源码不引用旧关系仓储/服务；仅静态检查旧模型退役，不检查生成客户端。
- Coverage note: B/D/E契约生成与展示部分：只查询 `app_user` 单值字段和部门/团队实体，不出现 `user_department`/`user_team` 查询、请求或响应结构 关系集合或旧客户端 操作定义。

### Requirement: 用户模块旧归属模型退役

#### Scenario: 用户资料不写归属

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 资料请求无归属字段，普通更新保留现有投影
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：请求中的 `departmentId/teamId/departments/teams` 一律按非法字段拒绝，归属只经部门/团队命令写入；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 离职与复职只用单值字段

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::restorePreservesPasswordAndClearsHistoryAffiliation
- Assertion scope: 复职保留原密码散列、清历史归属及槽位并撤销会话，调用C
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：离职保留 `department_id/team_id` 但清负责人槽，复职清空两字段与残留槽；不读写任何旧关系行；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 启动校验旧模型

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/shared/OrganizationSchemaReadinessTest.java::legacyOrIncompleteSchemaFailsClosed
- Assertion scope: 旧表或未退役标记导致启动检查失败
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：缺少单值列或仍存在 `user_department`/`user_team` 表时拒绝启动，不进入兼容模式；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 代码与契约无旧引用

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server'); forbidden=('UserDepartmentRepository','UserTeamRepository','UserDepartmentService','UserTeamService'); assert not [(str(p),x) for p in r.rglob('*.java') if 'tests' not in p.parts and p.name != 'TargetSchemaContractValidator.java' for x in forbidden if x in p.read_text(encoding='utf-8')]"
- Assertion scope: 非测试运行时Java源码不引用旧关系仓储/服务；仅静态检查旧模型退役，不检查生成客户端。
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：不存在 `UserDepartment`/`UserTeam` 类型、旧仓储/服务、旧 API 操作定义 或旧表 SQL；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 组织与人员读取无修正副作用

#### Scenario: 用户与资料读取无写入

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server/controller'); assert not any('reconcileBeforeRead' in p.read_text(encoding='utf-8') or 'RelationReadGate' in p.read_text(encoding='utf-8') for p in r.glob('*.java')); assert not Path('pandora_server/src/com/pandora/server/services/RelationReadGate.java').exists()"
- Assertion scope: 所有Controller源码无旧读取前对账调用及依赖，旧RelationReadGate源文件不存在；不以此断言B的全部getter。
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：不写用户、部门、团队、关系、任务或通知，不触发对账/修正；重复读取结果只随已提交事实变化。

#### Scenario: 任务相关读取无写入

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server/controller'); assert not any('reconcileBeforeRead' in p.read_text(encoding='utf-8') or 'RelationReadGate' in p.read_text(encoding='utf-8') for p in r.glob('*.java')); assert not Path('pandora_server/src/com/pandora/server/services/RelationReadGate.java').exists()"
- Assertion scope: 所有Controller源码无旧读取前对账调用及依赖，旧RelationReadGate源文件不存在；不以此断言B的全部getter。
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：不调用 `reconcileBeforeRead`，不补写 `task_user`、通知或负责人字段；无权限/脏数据只安全拒绝或报告。

#### Scenario: 旧读前对账入口不存在

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server/controller'); assert not any('reconcileBeforeRead' in p.read_text(encoding='utf-8') or 'RelationReadGate' in p.read_text(encoding='utf-8') for p in r.glob('*.java')); assert not Path('pandora_server/src/com/pandora/server/services/RelationReadGate.java').exists()"
- Assertion scope: 所有Controller源码无旧读取前对账调用及依赖，旧RelationReadGate源文件不存在；不以此断言B的全部getter。
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：不存在 `reconcileBeforeRead` 调用或写入型读前对账实现；旧 `UserTeamController` 等随旧模型删除；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 普通员工读取组织目录

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus
- Assertion scope: 真实仓储下领导事实/成员/归属有效；离职或角色/归属失配后不再授予团队负责人资格
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：可读取当前有效组织与单值 `departmentId/teamId` 摘要，分页/筛选/权限与既有用户查看合同一致，不返回 `departments`/`teams` 完整数组；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 读取失败不自动修复

- Test/check:
  - [x] python -c "from pathlib import Path; r=Path('pandora_server/src/com/pandora/server/controller'); assert not any('reconcileBeforeRead' in p.read_text(encoding='utf-8') or 'RelationReadGate' in p.read_text(encoding='utf-8') for p in r.glob('*.java')); assert not Path('pandora_server/src/com/pandora/server/services/RelationReadGate.java').exists()"
- Assertion scope: 所有Controller源码无旧读取前对账调用及依赖，旧RelationReadGate源文件不存在；不以此断言B的全部getter。
- Coverage note: A本地覆盖仅限上述 Assertion scope，未列明的本地断言仍待补；跨模块联合验收还需检查：只返回真实事实或明确错误，不写库、不补关系、不触发顺延或通知修正。

### Requirement: 负责人任命派生角色且单一槽位

#### Scenario: 部门负责人改团队长被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
- Assertion scope: 直接改职位请求拒绝；合法组织调任释放部门槽并派生团队角色
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：资料变更被拒绝，角色与部门负责人关系保持不变；通过组织调任先释放部门槽后可成为团队长；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 团队负责人改员工被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamAssignmentsSameTeamDemotes
- Assertion scope: 直接改职位请求拒绝；合法普通栈命令释放领导槽并派生员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：拒绝资料变更，不自动移除其团队负责人身份；离任须走槽位清空/调任；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人精确职位允许

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommands
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
- Assertion scope: 合法任命派生部门老总且清team；合法任命派生团队长且清旧部门槽
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：角色随任命变为部门老总或团队长，对应负责人关系成立，旧槽释放；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 负责人可空且同一时刻仅一个槽位

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::departmentCommandsClearAndNoop
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommandsClearAndNoop
- Assertion scope: 解除部门任命后保留成员归属、角色员工；解除团队任命后保留成员归属、角色员工
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：空负责人允许；同一时刻至多保留一个负责人槽，新任命释放旧槽，不保留多组织负责；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

#### Scenario: 部门老总合法调任团队长

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::teamCommands
- Assertion scope: 部门老总经任命调任团队长，释放原部门槽并写新部门、团队及角色
- Coverage note: A剩余验收预期（当前定位未证明完整覆盖）：部门负责人槽释放、团队与部门归属重写、角色变团队长，任命成功而非以“已有槽/部门不同”拒绝；仅 Assertion scope 中列明的断言有对应源码，其余为待补覆盖。

### Requirement: 有效归属投影与候选池修复

#### Scenario: 悬空部门人员进入候选池

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::candidatePoolProjectsMissingAndInactiveDepartment
- Assertion scope: 源码断言不存在及停用部门均进入全局池，投影部门/团队为空，组织筛选不包含该用户
- Coverage note: 上述定位只覆盖列明的组织事实、投影和替身修正调用；跨B/C的真实资源事务仍待联合验收，不把本地回滚测试替代联合验收。

#### Scenario: 空部门保留失效团队也可发现

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::candidatePoolProjectsMissingAndInactiveDepartment
- Assertion scope: 源码断言部门为空且仍有团队历史值的用户进入池，投影团队为空
- Coverage note: 上述定位只覆盖列明的组织事实、投影和替身修正调用；跨B/C的真实资源事务仍待联合验收，不把本地回滚测试替代联合验收。

#### Scenario: 有效部门失效团队进入普通栈

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::departmentStackRetainsInvalidTeamMembers
- Assertion scope: 源码断言不存在/停用/跨部门团队不隐藏有效部门用户，团队投影为空，团队筛选不纳入
- Coverage note: 上述定位只覆盖列明的组织事实、投影和替身修正调用；跨B/C的真实资源事务仍待联合验收，不把本地回滚测试替代联合验收。

#### Scenario: 池与成员投影读取无写入

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::candidatePoolReadsArePureAndPaged
- Assertion scope: 源码断言关键词分页总数一致；读取后原始部门、团队、角色和负责人槽未改变，无资源修正调用
- Coverage note: 上述定位只覆盖列明的组织事实、投影和替身修正调用；跨B/C的真实资源事务仍待联合验收，不把本地回滚测试替代联合验收。

#### Scenario: 候选人员显式分配真实部门

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::assignmentRepairsDanglingSourceAndReleasesSlots
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelSqliteTest.java::repairFailureRollsBackStaleAffiliation
- Assertion scope: 源码断言失效/空部门显式分配成功、旧槽释放、团队空且角色员工；实际变化调用修正恰一次，重复完整目标不调用；修正失败真实事务回滚
- Coverage note: 上述定位只覆盖列明的组织事实、投影和替身修正调用；跨B/C的真实资源事务仍待联合验收，不把本地回滚测试替代联合验收。

#### Scenario: 失效团队人员显式分配真实团队

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::assignmentRepairsDanglingSourceAndReleasesSlots
  - [x] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelContractTest.java::repairStillChecksEffectiveSourceAndTarget
- Assertion scope: 源码断言失效团队显式重分配并同步部门、释放旧负责人槽、派生员工；有效部门来源不可越权，目标无效仍拒绝
- Coverage note: 上述定位只覆盖列明的组织事实、投影和替身修正调用；跨B/C的真实资源事务仍待联合验收，不把本地回滚测试替代联合验收。

### Requirement: 负责未结任务时拦截人事变动

#### Scenario: 未结任务阻止离职

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::未结任务阻止离职
- Assertion scope: 返回 STATE_CONFLICT 并提示先交接，人员仍在职，组织归属、负责人槽、会话、任务、版本和通知不变
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 所有实际改变部门的人工入口统一拦截

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::所有实际改变部门的人工入口统一拦截
- Assertion scope: 均由同一规则拒绝，不先清原槽、不先改角色或部门，也不先顺延任务来放行命令
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 交接待审或驳回仍不能离开

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::交接待审或驳回仍不能离开
- Assertion scope: 仍以 A 为当前负责人检查并拒绝；只有全部阻碍任务已交接通过、完成或归档后才能继续
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 完成归档和同部门变动不误拦截

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::完成归档和同部门变动不误拦截
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::归档任务不阻碍转入新部门
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::sameDepartmentTeamChangeKeepsResponsibleAndHistoryRecipients
- Assertion scope: 本条不阻止操作，继续既有授权与组织校验；已完成负责人不改，归档任务不进入修正，同部门变化仍重算审核资格
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 交接完成后按新负责人检查

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::交接完成后按新负责人检查
- Assertion scope: A 通过本条检查，X 成为后续检查对象；存在其他未交接任务时 A 仍被拒绝
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 检查与新增责任并发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::检查与新增责任并发
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::concurrentCreationAndDepartureCannotLeaveInvalidResponsibility
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::concurrentHandoverApprovalAndDeparture
  - [X] pandora_server/src/com/pandora/server/tests/TaskTest/TaskResponsibilityHandoverMysqlTest.java::修正与接任人离职并发不遗留无效负责人
- Assertion scope: 按统一锁序和锁后事实串行决定，不能同时成功为已离职或已调离人员留下新的非法负责人事实；失败者整单回滚
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

#### Scenario: 复职不取回历史责任

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/integration/TaskHandoverPersonnelMysqlTest.java::复职不取回历史责任
- Assertion scope: 仍按既有规则清空归属回总候选池且保留密码，不套用在职人员调动前的拦截；不取回旧任务，异常遗留责任在同一事务走现有修正，失败整体回滚
- Coverage note: 交接场景映射；本行核对范围见 Assertion scope。

### Requirement: 管理员账号最多一个

#### Scenario: 首次注册接管管理员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::registrationReplacesLegacyAdministrators
- Assertion scope: 注册后唯一管理员为新账号，在职与停用旧管理员均降为员工并清除过渡标记，旧会话被撤销，旧账号审计记录保留，新账号散列接受自选密码。
- Coverage note: 账号与会话使用聚合断言，未按旧账号 ID 逐条比较；接管后的 HTTP 登录未在该用例内执行，空库 HTTP 冒烟用例覆盖新管理员 Web 登录。

#### Scenario: 注册未成功时保留原管理员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::failedRegistrationKeepsLegacyState
- Assertion scope: 缺失/错误设置码、用户名冲突及完成标记提交前注入写入失败均被拒绝；最终待设置状态、旧管理员数量、未撤销会话和样本审计记录保留，失败用户名不存在。
- Coverage note: 只在全部拒绝及回滚后检查聚合结果；未在每次失败后分别建立独立快照，也未逐条比较旧账号与会话字段。

#### Scenario: 并发和重复注册

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::onlyOneConcurrentRegistrationSucceeds
- Assertion scope: 两个并发注册只成功一个；完成后有效设置码重试返回 `409`；竞争失败者与重放用户名均未创建；状态完成且所有账号中仅一名管理员。
- Coverage note: 未直接比对唯一管理员用户名与成功请求，也未逐条比较失败前后的既有账号字段。

#### Scenario: 第二名管理员写入被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::rejectsSecondAdministrator
- Assertion scope: 完成设置后，更新既有账号、插入新管理员、创建过渡标记绕过唯一约束均被数据库约束拒绝，最终管理员数量仍为一。

### Requirement: 头像上传只接受单个文件部分

#### Scenario: 缺失或错误字段名沿用绑定失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::missingFileReturnsFieldValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::duplicateAndMultipleFilePartsRejected
- Assertion scope: 既有 `missingFileReturnsFieldValidation` 仅断言 `POST /api/profile/avatar` 无文件部分时返回 HTTP 400、`error.code=VALIDATION_FAILED`、`error.fields.file` 存在；已实现的 `duplicateAndMultipleFilePartsRejected` 补充断言缺失 `file` 与字段名错误（仅有其他字段名文件部分）请求返回 HTTP 400、`success=false`、`error.code=VALIDATION_FAILED`、`error.fields.file` 存在、无新增 OSS 对象、原头像 Key 与用户记录不变。
- Coverage note: 既有用例未断言无写入及旧头像/用户记录不变，也未覆盖错误字段名；这些 THEN 断言由已实现并勾选的 `duplicateAndMultipleFilePartsRejected` 覆盖，端到端由 `SecurityFileTest#file09SizeAndMultipartBoundaries` 佐证。

#### Scenario: 重复或多余文件部分在认证后被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file09SizeAndMultipartBoundaries
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::duplicateAndMultipleFilePartsRejected
- Assertion scope: 现有 FILE-09 用例提交头像重复同名 `file` 部分时断言响应为 400/413、存储对象数量不增加；已实现的 `duplicateAndMultipleFilePartsRejected` 覆盖错误字段名（400 `VALIDATION_FAILED`、`error.fields.file` 存在）、已认证重复同名 `file` 与 `file`+其他文件字段（HTTP 400、`success=false`、`error.code=VALIDATION_FAILED`、`error.fields.file` 存在、旧头像 Key 不变、OSS/DB 无新增、响应不含对象 Key 或存储路径）、无效令牌同类请求返回 401 且不写入。
- Coverage note: 现有 FILE-09 对头像重复部分只断言状态范围与存储计数，未单独断言业务码、字段、无效令牌优先级和旧引用；这些由已实现并勾选的 `duplicateAndMultipleFilePartsRejected` 覆盖，端到端由 `SecurityFileTest#file09SizeAndMultipartBoundaries` 佐证。头像入口现有 `MatrixRolePermissions` 对所有职位授予 `edit:user=slf`，无天然无权限账号，故不声明/测试头像无权限畸形优先级。

#### Scenario: 合法单文件上传保持成功

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::uploadSucceedsWithoutReviewState
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::clientLocationNeverSelectsObject
- Assertion scope: `uploadSucceedsWithoutReviewState` 断言单个 `file` PNG 上传返回 HTTP 200、`$.success=true`、`avatarUrl` 以 `/api/users/{id}/avatar?v=` 开头且不含 `avatars/`；`clientLocationNeverSelectsObject` 断言客户端路径/文件名参数不参与对象选择、`reviewStatus` 与 `pendingReview` 键不存在、用户记录 `avatarObjectKey` 写入 `avatars/{id}/` 新 Key 且属于本人、OSS 只新增一次 PUT 且无 GET/DELETE。
- Coverage note: 两个既有 HTTP 方法未直接断言缩放/归一化后的图片尺寸；该部分由既有 `AvatarServiceTest::validContentIsNormalizedBeforePut` 与 `dimensionAndPixelBoundariesRejectBeforeStorage` 覆盖，本变更不修改。`clientLocationNeverSelectsObject` 只断言响应 JSON 无 `reviewStatus`/`pendingReview` 键及用户 `avatarObjectKey` 与最后一次 PUT Key 一致，不断言数据库层原子写入。认证、权限与不存在语义保持不变由既有 `AvatarHttpTest::unauthenticatedReadNeverCallsOss`（未认证上传/读取 401）、`unsetAvatarReturnsNotFound`（无头像 NOT_FOUND）与 `colleagueWithViewPermissionReadsTargetAvatar` 覆盖。

### Requirement: 头像响应禁止 MIME 嗅探

#### Scenario: 头像 200 与 304 响应带 nosniff

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file11DownloadHeadersAndDisguisedContent
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::authorizedReadReturnsPngAndPrivateVersionCaching
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::avatarResponsesSetNosniff
- Assertion scope: 现有 FILE-11 用例断言头像 200 响应的 `Content-Type=image/png` 与 `X-Content-Type-Options: nosniff` 存在；`authorizedReadReturnsPngAndPrivateVersionCaching` 断言头像读取 200 的 `Content-Type=image/png`、存在非空 ETag、PNG 魔数首字节，以及匹配 `If-None-Match` 再次读取返回 304；已实现的 `avatarResponsesSetNosniff` 断言 200 与 304 均含 nosniff、200 与 304 的 `Cache-Control` 同时包含 `private` 与 `no-cache`、304 无正文及版本 ETag，200 不泄露对象 Key/存储路径。
- Coverage note: FILE-11 未覆盖 304 分支的响应头，`authorizedReadReturnsPngAndPrivateVersionCaching` 未断言 `Cache-Control` 与 nosniff；这些断言由已实现并勾选的 `avatarResponsesSetNosniff` 覆盖。FILE-11 端到端在同步 dev 后运行通过。


### Requirement: 新增员工必须与首份劳动合同原子创建

#### Scenario: 合法人员与首份合同原子创建

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::createSuccessLinksPendingObject
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::createAtomicCommitsUserAndFirstContract
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::mixedRolesAndChannelsAppendOneEach
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditRedactionTest.java::rawRequestAndSensitiveFieldsAreAbsent
  - [X] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalReadRevisionMysqlTest.java::userCreateAdvancesAuthorizationRevisionAtCommit
- Assertion scope: 管理员通过 `POST /api/users` 提交合法人员字段、合法首份合同字段与本人有效待入职凭据，断言 HTTP 200 返回既有 `InitialPasswordDelivered` 形状且初始密码非空、后续详情/列表不出现密码、上传凭据（`uploadReceipt`/签名载荷）与对象信息（对象 Key/摘要/大小）不出现在后续用户详情、列表响应或合同投影；真实 MySQL 用例以方法级 `@Transactional(propagation = Propagation.NOT_SUPPORTED)` 执行，断言恰好新增一名默认员工与一份引用上传对象 Key 的首份合同（编号/期限/起止/规范 `salary` 一致），同事务写入 `USER_CREATE` 与 `EMPLOYEE_CONTRACT_CREATE` 成功审计，合同详情与附件下载可正常读取；既有审计用例同步补合同 fixture、按新增合同审计更新断言并保持脱敏/单事件语义；生产入口的 `invalidateAuthorization()` 由 `UserService.create` 在可写事务内触发，提交时递增 authorization revision（既有 `NotificationTest/ConditionalReadRevisionMysqlTest.java::userCreateAdvancesAuthorizationRevisionAtCommit` 扩展并运行断言）。

#### Scenario: 缺合同或合同非法整单拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::createRejectsMissingOrInvalidContract
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::createRejectsMissingContractAndKeepsUserCount
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::invalidMbtiOnCreateIsRejectedOverHttp
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::birthdayOnCreateOrUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
- Assertion scope: 分别提交缺少 `contract`、缺合同编号/期限/签订日/开始日/固定结束日、非法月薪、凭据缺失/过期/跨管理员/非待入职凭据，断言 HTTP 400 `VALIDATION_FAILED` 且 `error.fields` 定位 `contract` 或 `contract.<字段>`/`contract.uploadReceipt`；断言用户数、合同数、成功审计数不变，已上传对象未被合同引用；既有 `UserControllerTest`/`UserServiceTest` 创建请求已补合法 `contract` 与测试 onboarding 端口，原 `username`/`idCard`/`mbti` 字段错误断言保持，且无合同请求不再被接受；既有 JSON 契约用例更新 `CreateRequest` 组件后继续拒绝生日/组织职位等禁用字段并接受 `contract`。

#### Scenario: 冲突或审计失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::createConflictRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::createAtomicRollbackLeavesNoUserOrContract
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::onboardingAuditFailureRollsBackBoth
  - [X] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::failedCreateUsesNullTargetIdWithoutFabrication
- Assertion scope: 构造登录名/身份证重复、对象已被引用、合同保存失败与 `USER_CREATE`/`EMPLOYEE_CONTRACT_CREATE` 审计写入失败，断言人员与合同均不提交、无半写成功审计、authorization revision 不递增、仓库/HTTP 保持冲突或错误映射；重复身份证在岗/离职文案与 `existingUserId` 冲突字段及既有复职提示数据保持；既有失败审计用例更新合同 fixture 后仍断言失败目标/原因/事务语义不变，上传对象未被引用。

#### Scenario: 同凭据并发或复用仅成功一次

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::sameReceiptConcurrentOnlyOneSucceeds
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::createRejectsMissingOrInvalidContract
- Assertion scope: 两个并发事务/请求（方法级 `@Transactional(propagation = Propagation.NOT_SUPPORTED)`，与既有 `concurrentCreate` 同夹具模式）使用同一待入职凭据创建员工与首份合同，断言最多成功一条、仅一名用户、一份引用该对象的合同、对象只被引用一次，失败方整单回滚并返回冲突或字段/凭据错误；先后复用同一凭据并更改人员字段时同样不新增第二个用户/合同。

### Requirement: 注册初始化与既有人员路径不受首合同约束

#### Scenario: 首次管理员注册初始化无需合同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AdminSetupHttpMysqlTest.java::emptyApplicationRegistersWithFixedCode
- Assertion scope: 扩展现有唯一 fresh isolated database 用例（不新增第二个成功注册方法/getter）：调用 `POST /api/admin/auth/setup` 完成首次管理员注册并验证原有空库/固定码/重复设置保护；扩展断言该请求无需 `contract` 字段或待入职凭据、不创建合同记录、不产生 `EMPLOYEE_CONTRACT_CREATE` 审计；既有 `AdminSetupFixedCodeTest` 回归。

#### Scenario: 既有资料编辑与复职无需合同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::updateAndRestorePathsDoNotRequireContract
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::updateAndRestoreIgnoreFirstContractRequirement
- Assertion scope: 分别调用 `PUT /api/users/{userId}` 更新既有人员资料与 `POST /api/users/{userId}/restore` 复职，断言请求体无需 `contract`、权限/字段校验/响应形状与既有行为一致，不创建合同、不写 `EMPLOYEE_CONTRACT_CREATE` 审计，也不因缺少合同返回 `VALIDATION_FAILED`；既有 UserService 构造/更新/复职回归用例同步新构造器端口后保持断言。

### Requirement: 登录口令哈希计算不占用数据库事务连接

#### Scenario: 登录校验在事务外且会话写入为短事务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::loginStoresOnlyDigest
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::adminSessionHasNoRefreshCredential
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::fieldLoginAndSessionValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::nonAdminsCannotLoginToWeb
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::loginHashRunsOutsideDatabaseTransaction
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::loginRevalidatesCurrentHashActiveAndAdminPositionInWriteTransaction
- Assertion scope: 既有用例验证员工登录令牌明文不落库、会话仅存摘要且可解析、员工端有刷新凭据、管理端无刷新凭据、HTTP 员工登录响应/me 身份、管理端授予准入且非管理员被拒；真实 MySQL 用例验证账号读取位于只读事务且 BCrypt/升级散列执行时无活跃事务（正常登录不计算升级散列、旧散列路径在事务外编码），短写事务内完成行锁、当前事实复核、条件散列更新（仅旧散列路径）与会话签发，且当前散列变化、账号停用或管理员职位被降级时拒绝签发且不写会话/不更新散列/不记录成功。
- Coverage note: `loginHashRunsOutsideDatabaseTransaction` 通过探针读取事务状态验证事务边界，未直接统计数据库连接占用；`loginRevalidatesCurrentHashActiveAndAdminPositionInWriteTransaction` 覆盖当前散列变化、停用和管理员降职拒绝，正常/升级成功路径由 `loginHashRunsOutsideDatabaseTransaction` 与既有登录用例覆盖。

#### Scenario: 登录失败统一结果频控与事务外等价比对

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::credentialFailuresAreIndistinguishable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::invalidOrDisabledCredentialsNeverReadPosition
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::accountThresholdBlocksCorrectCredentials
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::failedLoginThresholdAppliesToAdministratorsAndEmployees
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::sourceThresholdBlocksAcrossAccounts
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::loginFailuresLogoutAndDisabledSessions
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::failedLoginComparesUnknownAndOpensNoWriteTransaction
- Assertion scope: 既有用例验证不存在账号、错误口令与停用账号的员工端/管理端响应统一为 401 `UNAUTHENTICATED`，失败不读取职位，账号与来源维度频控在达到阈值后拒绝正确凭据且不改写账号状态/口令，管理端失败响应不携带 `adminAdmission`，退出后访问凭据失效、停用账号现有会话被拒；真实 MySQL 用例验证未知账号执行一次事务外等价比对且无写事实/无会话，错误口令与停用账号执行一次事务外比对且不开启写事实/签发，触发频控（429）先于账号查询与凭据/等价比对，所有失败路径成功计数与会话数不变且不记录成功。
- Coverage note: 既有测试覆盖统一响应、频控与失败不写会话；`failedLoginComparesUnknownAndOpensNoWriteTransaction` 直接覆盖未知账号一次等价比对、失败无写事务/无会话和 429 短路。未在该用例内逐项断言频控计数增量或指标精确值，频控行为由既有阈值用例覆盖。

#### Scenario: 并发登录与升级散列不覆盖并发改密结果

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::loginUpgradesLegacyHash
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::disabledUserSessionIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::refreshUsesDatabaseRefreshIndexAndRevokesFamily
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::upgradeHashDoesNotOverwriteConcurrentPasswordReset
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::loginRevalidatesCurrentHashActiveAndAdminPositionInWriteTransaction
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::concurrentLoginRevalidatesCurrentFactsForNormalAndUpgradePaths
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthSessionRefreshMysqlTest.java::concurrentLoginsDoNotHoldPoolConnectionsDuringBcrypt
- Assertion scope: 既有用例验证旧散列登录后升级为新散列可由原口令匹配、停用账号旧会话被拒、刷新轮换访问凭据且只存摘要、撤销后整族不可刷新；内存与真实 MySQL 用例验证普通与旧散列登录在口令比对后遇到并发改密时返回 401、保留新散列且不签发会话（旧散列路径仍在事务外计算升级散列，但短写事务复核拒绝后不条件下更新），强制会话签发失败时条件散列更新与会话写入整体回滚；管理员降职/账号停用/散列变化在短写事务复核时拒绝且不记录成功；并发登录数超过 Hikari 连接池上限时所有请求同时进入 BCrypt 阶段并全部成功签发可解析会话，证明 BCrypt 阶段不占满连接池。
- Coverage note: 连接池用例通过令并发数大于池上限并等待全部线程进入 `passwordMatches` 来证明 BCrypt 期间不占连接，未直接读取 JMX active/pending 或断言连接获取超时；并发改密/停用/降职通过真实 MySQL 探针在 `passwordMatches` 后注入其他连接更新模拟，不是并行 HTTP 登录与改密请求；`concurrentLoginRevalidatesCurrentFactsForNormalAndUpgradePaths` 同时覆盖正常/升级路径的并发改密拒绝与会话签发失败回滚，未单独对“条件 UPDATE 返回 0 行”构造竞态（由当前散列复核和条件更新语义共同承接）。

## backend--employee-contract
