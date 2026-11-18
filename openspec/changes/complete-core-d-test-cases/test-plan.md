# Test Plan

## CI Follow-up Mechanical Checks

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::historyPagingUsesDocumentedSizeAndKeywordBounds
- Assertion scope: 创建前用独立SQL记录全局任务数N，显式创建历史原文与无关目录夹具两条任务；size=1/2/50/99/100时历史关键词仅返回第一条、总数1，版本总数1。空关键词返回N+2，x长度1/100/199/200的匹配总数精确等于创建前独立SQL统计的各自基数（两个新夹具均不含x）；原size=0/101、page=-1、201关键词及不存在版本目标的错误族断言保留。两条任务均由本类所有者清理，不清空外部数据。
- Coverage note: 计划时待增强既有定位；具体执行结果另存CI修复记录；只修测试隔离假设，不改变业务查询。全局基数基于测试专用库串行执行，不证明真实生产并发。

- Test/check:
  - [X] mvn -B -ntp -f pandora_server/pom.xml -Dtest=TaskHistoryMysqlTest test
  - [X] mvn -B -ntp -f pandora_server/pom.xml clean verify
- Assertion scope: 本地专用MySQL启用时运行受影响完整测试类与后端全量构建，保存真实退出码、JUnit结果及跳过原因；C表仅校正TC-HISTORY-019的空关键词及x长度代表值基数预期与受影响源码链接，其余正文保持。远端backend/quality-gate结果单独查询，不用本地通过替代远端。
- Coverage note: 命令在计划时待执行，具体结果另存CI修复记录；原D285项证据保留，不覆盖为新结果。

skip_specs=true：无新增或修改的规范Scenario，不造delta或虚构Scenario映射。对既有主规格的D范围映射只在源码断言核实后维护；以下机械检查和补测定位用于计划审阅。

## Mechanical Checks

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DepartmentServiceTest.java::readDepartmentsAcceptsFivePointPageSizes
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::readTeamsAcceptsFivePointPageSizes
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::bothReadDirectionsAcceptFivePointPageSizes
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::bothReadDirectionsRejectInvalidPaging
- Assertion scope: size=1、2、50、99、100原样返回，非空关系total不变、末页判据符合size；size=0/101、page=-1拒绝，已有成员关系保持不变。部门/团队查询验证实际Pageable参数和归一化名称。
- Coverage note: 计划时定位为待新增；实施后定位与断言已核对，执行结果另见evidence/执行记录.md。既有角色、详情、创建/修改/删除、负责人资格、幂等和锁序断言均保留；报告先读既有测试再逐行落表。

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::invalidTeamIdDoesNotDisableUnrelatedMembership
  - [X] pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java::invalidDepartmentIdDoesNotDisableUnrelatedMembership
- Assertion scope: 在真实SQLite写事务内使用负目标ID，返回0，已有有效成员关系仍存在且disabled=false；不将无目标更新伪装为异常抛出。
- Coverage note: 计划时定位为待新增；实施后定位与断言已核对，执行结果另见evidence/执行记录.md。正常级联、空集合和重复调用复用本类现有方法，不据此声明生产MySQL并发语义。

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::commentContentAcceptsFivePointLengths
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::commentPageAcceptsFivePointSizes
- Assertion scope: strip后合法评论长度1、2、500000、999999、1000000均写入并读回精确内容，目标日志原文不变；size=1、2、50、99、100均保留total并返回稳定首项和正确last。空白、1000001、非owner、无查看权和非法分页复用既有commentInputAndPermissionAndStablePagination；补充缺失size=0断言。
- Coverage note: 计划时新定位待创建；实施后定位与断言已核对，执行结果另见evidence/执行记录.md。使用真实Spring和隔离MySQL，不以关闭PANDORA_MYSQL_TEST后跳过证明通过。

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogPagingBoundaryTest.java::pageAcceptsFivePointSizes
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogPagingBoundaryTest.java::dateRangeAcceptsFivePointDayCounts
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogPagingBoundaryTest.java::dateRangeRejectsReverseAndThirtyTwoDays
  - [X] pandora_server/src/com/pandora/server/tests/AuditLogPagingBoundaryTest.java::pageRejectsInvalidPagingBeforeRepository
  - [X] pandora_server/src/com/pandora/server/tests/AuthenticationPermissionAuditBoundaryTest.java::auditStatsFillsWindowAndSumsDays
- Assertion scope: page size五点和日期跨度1、2、16、30、31按+08:00闭区间映射为左闭右开Instant查询，保持同一success筛选；逆序/32日、page=-1/size=0/101在仓储前拒绝。增强既有统计用例：仓储提供当天成功2/失败1及未来一天成功99/失败99，断言未来日期三种计数均为0、future=true，总计仍为3且窗口恰好364日。
- Coverage note: 计划时新定位待创建；实施后定位与断言已核对，执行结果另见evidence/执行记录.md。计划时既有统计用例缺未来非零清零输入和断言；实施后已按本段Assertion scope补齐。Mock数据查询边界不是实际MySQL日期聚合联调，不扩大宣称。

- Test/check:
  - [X] python openspec/changes/complete-core-d-test-cases/evidence/check_d_report.py
  - [X] mvn -B -ntp -f pandora_server/pom.xml -Dtest=DepartmentServiceTest,TeamServiceTest,UserDepartmentServiceTest,UserTeamPermissionTest,UserTeamServiceTest,RelationLifecycleSqliteTest,OrganizationReadVisibilitySqliteTest,OrganizationJournalTagBoundaryTest,AuthenticationPermissionAuditBoundaryTest,AuditLogPagingBoundaryTest,AnnotationMysqlTest test
- Assertion scope: 报告D恰好27个CORE、每方法至少3行、仅VEC/IEC、五列参数tuple、无占位测试链接、编号按业务组织；源定位存在且链接行位于对应测试；A/B/C/E正文哈希不变，顶部汇总按实际行数重算。JUnit执行限定负责范围，数量和失败/跳过另存执行记录。
- Coverage note: 校验脚本已创建且定位已确认，只验证结构和登记的定位，不替代人工输入/预期/fixture核对；Maven命令必须启用隔离MySQL并具备环境，不能把历史或未执行结果写为本轮通过。若出现当前计划外的新定位，更新计划并重新独立审阅。
