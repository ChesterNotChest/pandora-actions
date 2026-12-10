# backend--customer-user Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 显式授权与字段查看范围

#### Scenario: 默认只见基本信息

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::defaultGrantSeesOnlyBasicFields
- Assertion scope: 六项 false、有效授权仅可见客户基本信息且不能编辑。

#### Scenario: 撤销重授和组织变化

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::revokeDeletesRowAndRecreateUsesNewRow
- Assertion scope: 人工收回行不存在，调动复职不补建，再次POST生成新id。

#### Scenario: 普通人与管理员不能授权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::nonFoundersCannotAuthorize
- Assertion scope: 管理员/员工不能创建、编辑、收回或修改收回时刻。

#### Scenario: 受控名单姓名与访问边界

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserQueryCountTest.java::activeListUsesBatchJoinAcrossUsersAndRejectsNonFounders
- Assertion scope: 只含有效授权行、姓名一次join，账号停用但授权仍有效时保留人员姓名，缺失引用为空；非创始人403。

#### Scenario: 收回时间边界与即时失权

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::revokeAtBoundariesAndImmediateExpiry
- Assertion scope: 创建前拒绝，前1ms有效、等于及之后失权，读取无写入。

#### Scenario: 收回时间为空长期有效与显式清空

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserWriteSerializationTest.java::missingKeyIsAbsent
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserWriteSerializationTest.java::explicitNullIsPresentAndEmpty
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserWriteSerializationTest.java::nonEmptyTimeIsPresentAndOffsetParsed
- Assertion scope: 创建省略/NULL长期，PUT三态；到期/缺失404，前后端真实请求体一致。

#### Scenario: 人工收回立即删除

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::manualRevokeDeletesImmediatelyAndIsIdempotent
- Assertion scope: 组合关系删除，不改其它实体，成功审计随事务，重复不记成功。

#### Scenario: 新统计开关默认关闭且独立维护

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserAccessHttpTest.java::统计权限默认关闭与分别维护`
- Assertion scope: 原有和新增关系的两项统计开关默认 false；创始人可分别更新，原四组及收回时刻不变；员工和管理员的写入被拒绝。

### Requirement: 自动到期清理的窄删除

#### Scenario: 到期行后台删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::expiredRowsDestroyedNarrowlyWithoutAudit
- Assertion scope: 只删到期授权，尚未清理已无权限、不展示。

#### Scenario: 延期与删除并发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtConcurrencyMysqlTest.java::lateUpdateAfterCleanupGetsNotFoundAndDoesNotRecreate
- Assertion scope: 锁后复核，迟到PUT404，旧清理不删新建id。

#### Scenario: 有界批次、游标推进与失败隔离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::boundedBatchAdvancesCursorAcrossRounds
- Assertion scope: 首批全失败仍推进，逐行新事务，下一轮绕回重试，有界。

### Requirement: 创建、编辑与收回分离

#### Scenario: 创建重复与更新缺失

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::duplicateCreateConflictsAndMissingUpdateNotFound
- Assertion scope: 有效重复409，缺失/到期PUT404，不插入恢复。

#### Scenario: 到期未清理也能再次授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtConcurrencyMysqlTest.java::createReplacesExpiredRowAtomicallyAndSurvivesConcurrentCleanup
- Assertion scope: 旧行删除新建原子事务，有效新id唯一，失败回滚。

#### Scenario: 迟到更新不重建

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtConcurrencyMysqlTest.java::lateUpdateAfterCleanupGetsNotFoundAndDoesNotRecreate
- Assertion scope: 人工/自动删除后旧PUT404，无重建或成功审计。

### Requirement: 共用有效授权谓词

#### Scenario: 客户目录与详情即时收束

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::customerDirectoryAndDetailCollapseImmediately`
- Assertion scope: 人工/到期后列表、搜索、详情、total即时失权，不等待清理。

#### Scenario: 任务候选、绑定与创建任务

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::creationCandidatesOnlyContainOwnGrants`
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::revocationCommittedFirstRejectsLateBind`
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::relationWriteFailureRollsBackAndAuditsAfterRollback`
- Assertion scope: 收回后候选排除、绑定拒绝、创建整单回滚。

#### Scenario: 会员读取与过期授权

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::membershipReadRejectsWithoutGrant`
- Assertion scope: 收回后请求客户会员字段 403，不泄漏会员到期日、已返金额或客户摘要；不等待清理任务。
- Coverage note: 复用原会员读取测试，断言改为客户会员字段读取与过期授权拒绝。
