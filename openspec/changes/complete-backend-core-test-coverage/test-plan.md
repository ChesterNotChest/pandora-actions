# Test Plan

skip_specs=true，无新增/修改业务场景，不编造delta spec映射。以下为本次测试改进的具体测试及机械检查，未勾选代表定位/断言待核实，不代表失败或执行状态。

## Session input partitions

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::resolveNormal
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::resolveOneMillisecondBeforeExpiry
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::resolveExactlyAtExpiry
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::resolveMalformedHeader
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::refreshNormal
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::refreshAfterAccessExpiry
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::refreshRevokedFamily
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::revokeNormal
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::revokeRepeated
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::revokeMalformed
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::revokeAllNormal
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::revokeAllEmpty
  - [ ] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::revokeAllUnrelatedUser
- Assertion scope: 真实AuthSessionService与内存存储，60秒TTL；有效凭据正常解析、到期前1ms仍有效、恰好到期拒绝、非法Bearer/长度/字符返回empty。FIELD刷新可在访问过期后产生新访问凭据但不续期旧行；同族撤销后刷新拒绝，重复/非法撤销false；revokeAll仅目标用户且空集合不影响其他人。revokeAll无效用户的拒绝输入适用性按合同审定，不把正常空集合凑异常输入。
- Coverage note: 上述新定位尚未创建，不声称执行或通过；这些用例不证明真实仓储并发和事务，MySQL既有测试另行保留。

## Permission input partitions

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::currentActorNormal
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::currentActorSmallestId
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::currentActorMissing
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::criterionNormal
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::criterionMissingDefaultsToStop
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::criterionCorruptRow
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::requireNormal
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::requireEmptyAssociatedBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::requireDenied
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::canNormal
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::canSelfBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/PermissionBoundaryContractTest.java::canUnscopedDenied
- Assertion scope: 真实PermissionService，仓储/身份及人员事实为Mock依赖；当前身份精确返回、id=1可读、查无用户返回UNAUTHENTICATED。有效矩阵解析、缺行stp、损坏矩阵不得放行。require合法/空关联本人放行，无权FORBIDDEN；can按有效下级事实放行、本人边界放行、跨组织拒绝。断言错误字段/代码及无错误放行。
- Coverage note: 尚未创建；Mock身份事实不证明外部认证。具体角色准则从现有实现/规格读取，不以null依赖触发NPE充当业务异常。

## Persistent refresh transaction

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/RefreshTransactionMysqlTest.java::normalRefreshPersistsFamilyAcrossTransactions
  - [ ] pandora_server/src/com/pandora/server/tests/RefreshTransactionMysqlTest.java::expiredAccessStillRefreshesAtBoundary
  - [ ] pandora_server/src/com/pandora/server/tests/RefreshTransactionMysqlTest.java::disabledRefreshRevokesFamilyPersistently
- Assertion scope: Spring代理中的真实AuthService/AuthSessionService及生产刷新仓储，独立MySQL。正常FIELD刷新持久化新访问行、同族且不存明文；旧访问恰好到期仍能用长期凭据刷新且旧行不续期。已签发会话后，将权威用户状态变为DISABLED，再调用refresh应统一401且全部旧会话在失败请求事务结束后仍持久撤销；这是AuthService.refresh注释明确的安全兜底合同，不能仅验证Mock revoke被调用或只看内存对象。
- Coverage note: 新定位尚未创建，尚无实测结论。停用状态通过测试隔离库直接更新，特意验证refresh本身的防御路径，不声称模拟UserService.disable入口（该入口另有主动撤销测试）。若事务回滚使撤销未持久化，保留失败并登记MD，不改业务代码或弱化断言。

## Whole-scope evidence checks

- Test/check:
  - [ ] python outputs/backend-test-statistics/full-test-plan/complete_core_audit.py --batch B1 --verify
  - [ ] python outputs/backend-test-statistics/full-test-plan/complete_core_audit.py --batch B2 --verify
  - [ ] python outputs/backend-test-statistics/full-test-plan/complete_core_audit.py --batch B3 --verify
  - [ ] python outputs/backend-test-statistics/full-test-plan/complete_core_audit.py --batch B4 --verify
- Assertion scope: 每个纳入签名至少3个有意义语义用例且N/B/E齐全，输入和预期为人工核实的实际断言；test定位存在并匹配当前运行结果，排除含合同与理由。pending必须使verify非零。程序仅结构/定位/执行一致性检查，业务断言仍由人工审核；不因缺陷排除，不把依赖Mock算真实业务执行。
- Coverage note: 检查程序尚待实现；现有224方法及17确认基线来自full-test-plan工作单，剩余207不会自动判合格。此机械检查不能代替各方法具体用例设计；识别新测试定位时必须补计划并重新独立审阅后继续该定位实现。

## Regression and reporting

- Test/check:
  - [ ] mvn -B -ntp -f pandora_server/pom.xml -Dtest=SessionBoundaryContractTest,PermissionBoundaryContractTest test
  - [ ] mvn -B -ntp -f pandora_server/pom.xml clean verify
- Assertion scope: 前一命令验证本次新增输入分区；后一命令从当前源码全量编译，运行既有及补充JUnit/MySQL并生成JaCoCo。真实外部模型仍排除，原始执行数/排除数分开；覆盖率不是方法合规替代。MD报告含过程、设计、结论、真实截图、提示词，缺陷MD供用户修复，不改业务代码。
- Coverage note: MySQL实例及schema隔离，结果在原始日志和outputs报告，不写入本测试计划。历史85项变更与报告留档。
