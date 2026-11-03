# backend--journal 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：并入 PR #35 新增的下级日志列表要求与 dev #31 的近三天改写窗口及其错误边界；未列出的既有场景未在本轮重审。覆盖状态表示断言是否证明了场景，运行结果另见「最近验证」。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 日志按下级范围提供只读列表 | 上级读到下级日志 | 部分覆盖 | [JournalMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java)::subordinateListExcludesSelfAndHigherPositions<br>[JournalControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalControllerTest.java)::subordinateListCarriesAuthorFacts | MySQL 用例断言团队长只读到一名下属、姓名/职位/日期齐全；控制器用例只验证响应映射与缺省参数。未断言「最近十个业务日」的完整窗口与多页排序。 |
| 日志按下级范围提供只读列表 | 本人日志不在该列表 | 已覆盖 | [JournalMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java)::subordinateListExcludesSelfAndHigherPositions | 同一日期下同时有本人、下属、上级日志；断言 `total=1` 且只返回下属。 |
| 日志按下级范围提供只读列表 | 无下属职位得到空集合 | 已覆盖 | [JournalMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalMysqlTest.java)::subordinateListExcludesSelfAndHigherPositions | 员工调用返回 `total=0`，不是权限拒绝。 |
| 日志按下级范围提供只读列表 | 日期区间非法 | 未覆盖 | — | 新端点复用 `JournalReader.range`，但本轮没有针对 `/subordinates` 的 start>end 或非法日期请求测试。 |
| 日志按下级范围提供只读列表 | 无查看权 | 未覆盖 | — | 当前 `jrnl` 查看矩阵没有任何职位配置为 `stp`；没有可构造的拒绝路径测试。 |
| 日志按下级范围提供只读列表 | 分页 total 与排序同源 | 部分覆盖 | [JournalControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/JournalControllerTest.java)::subordinateListCarriesAuthorFacts | 只验证单页响应；没有多页、日期倒序与 id 兜底的执行断言。 |
| 日志读写采用日志资源权限 | 查看下级日志 | 待复核 | — | 既有 `hie` 权限行为未在本轮重审；新列表只复用 `JournalAccess.scope`。 |

## Current Mapping

### Requirement: 日志业务异常按统一错误族映射

#### Scenario: 日志失败按操作条件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalErrorMappingApiTest.java::mapsValidationAuthNotFoundConflictAndInternalFamilies
- Assertion scope: 各失败返回对应 code/HTTP，字段错误可定位，FORBIDDEN 不枚举日志，冲突不改原文。

#### Scenario: 窗口外改写被拒且与不存在区分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalErrorMappingApiTest.java::outsideWindowConflictVersusMissingNotFound
- Assertion scope: D-3 改写 409，不存在 404，code 不同且不泄露无权内容。

#### Scenario: 历史日志改写被拒且与不存在区分

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalErrorMappingApiTest.java::existingHistoricalLogConflictVersusMissingNotFound
- Assertion scope: D-1/D-2 已存在 409 保留原文；不存在 id 404。

#### Scenario: 当天重写是成功而非冲突

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::todayRewriteSucceedsAndKeepsSingleRow
- Assertion scope: 今天再次保存成功，id 不变，库中一条。

#### Scenario: 报告失败不改变原文保存结果

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalReportBoundaryTest.java::reportFailureKeepsSavedBodyAndStatus
- Assertion scope: saved=true，报告 FAILED，原文可读，保存结果不回滚。

#### Scenario: 原文保存失败不触发报告

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalReportBoundaryTest.java::failedJournalWriteDoesNotSubmitReport
- Assertion scope: 权限/日期/标签/存储失败无成功响应，报告投递计数 0。

### Requirement: 日志补写窗口与仅当天编辑

#### Scenario: 今天新建或更新

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::todayCreateAndUpdateReuseSameRow
- Assertion scope: 今天缺失新建，已有时更新同 id/创建人/日期；不产生第二行。

#### Scenario: 补写昨天或前天

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::backfillYesterdayAndDayBeforeCreatesOnceThenReadOnly
- Assertion scope: D-1/D-2 缺失各创建一条；创建后立即用同一请求再提交返回 409，原文、id、日期不变。

#### Scenario: 补写成功后再次提交

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::backfilledHistoryIsImmediatelyImmutable
- Assertion scope: 补写后再次提交（含管理员）返回 409，正文/引用/标签不变，不触发新报告。

#### Scenario: 已有历史日志只读

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::existingHistoricalJournalCannotBeRewrittenOrTagged
- Assertion scope: daily 与按 id 重写均 409；普通标签接口资格 false/写入 409，原文和标签保持。

#### Scenario: 窗口外与未来日期

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalWritePolicyMysqlTest.java::rejectsOutsideWindowAndFuture
- Assertion scope: D-3、更早、D+1 均 409，不写入、不覆盖、不投递报告。

### Requirement: 补写创建的并发唯一与跨日复核

#### Scenario: 两个并发首次补写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalWriteConcurrencyMysqlTest.java::concurrentMissingBackfillHasOneWinner
- Assertion scope: 两并发不同正文最多一个成功；库中一条，失败 409，首份正文/标签不被覆盖。

#### Scenario: 新建期间跨日但仍在补写窗口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalCrossDayPolicyTest.java::createAcrossMidnightInsideBackfillWindowCommits
- Assertion scope: D-1 补写跨日成为 D-2，仍在窗口时成功一次，保存后只读。

#### Scenario: 新建期间跨出补写窗口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalCrossDayPolicyTest.java::createAcrossMidnightOutsideWindowRollsBack
- Assertion scope: 目标早于新 D-2 时事务回滚，无记录，返回 409。

#### Scenario: 更新期间跨日

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalCrossDayPolicyTest.java::updateAcrossMidnightRollsBackAndKeepsOriginal
- Assertion scope: 今天更新跨日后回滚，原正文保留，返回 409，不降级为补写。

### Requirement: 日志附属写入与评论边界

#### Scenario: 补写后的标签入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::backfilledJournalNormalTagEditsRejected
- Assertion scope: 刚补写历史日志 tag-editable=false，普通增删 409，标签关系不变。

#### Scenario: 历史日志评论

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalJournalCommentsRemainAvailable
- Assertion scope: 有查看权者可读/发表/删本人评论；正文、引用、标签不变。

### Requirement: 日志创建可原子设置初始标签

#### Scenario: 创建时带初始标签

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalInitialTagMysqlTest.java::createWithInitialTagsIsAtomicAndOrdered
  - [X] pandora_server/src/com/pandora/server/tests/JournalInitialTagMysqlTest.java::founderAndEmployeeCanSelectExistingTagsOnOwnCreate
- Assertion scope: 今天/历史创建成功时日志、正文、引用、按序标签关系同事务出现；重复 id 首次去重；创始与非创始都可为自己创建的日志选择现有有效标签；历史随后普通标签写入 409。
- Coverage note: 当前标签目录对所有已登录用户开放，没有私有标签 ACL；因此不设“标签存在但仅部分用户可选”的额外分支，只验证有效标签存在性和日志创建权限。

#### Scenario: 无效初始标签整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalInitialTagMysqlTest.java::invalidOrDisabledInitialTagRollsBack
- Assertion scope: 不存在/停用标签返回 400(initialTagIds)，日志、标签关系、报告均不写入。

#### Scenario: 更新传入初始标签

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalInitialTagMysqlTest.java::updateWithNonEmptyInitialTagsConflicts
- Assertion scope: 已存在日志收到非空 initialTagIds 返回 409，正文/引用/既有标签不变。

#### Scenario: 旧客户端不误清标签

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalInitialTagMysqlTest.java::omittedInitialTagsPreserveExistingTags
- Assertion scope: 更新省略或空数组时今天正文/引用成功，既有标签顺序不变，不清空。

#### Scenario: 并发补写不写标签覆盖

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalWriteConcurrencyMysqlTest.java::concurrentBackfillDoesNotOverwriteTags
- Assertion scope: 两并发补写携带不同初始标签，只有胜者标签写入；败者 409，不追加/替换关系。

#### Scenario: 初始标签不绕过日志创建权限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalInitialTagMysqlTest.java::initialTagsCannotBypassJournalCreatePermission
- Assertion scope: 无目标日志创建/写入资格的用户携带合法 initialTagIds 仍返回 403，不写日志、不写标签关系、不投递报告。

## 组织范围下级定义回归（2026-11-02）

下级定义以 `backend--role-permission` 为准；不再使用职位较低本身作为跨组织授权证据。生产组织查询与任务、日志及附属目标授权由 `OrganizationSubordinateSqliteTest` 覆盖本人负责团队/部门、同部门其他团队与跨部门拒绝、直属员工、多组织并集、组织/关系/账号失效及负责人变更；本人有效任务关联仍保留，不能据此获得审核权。具体测试方法、命令、执行结果和未完成的 MySQL 集成验证见 `openspec/changes/archive/2026-11-02-scope-subordinates-to-owned-organizations/evidence/department-tree-permissions-20261102.md`。历史通过记录不替代本次结果，SQLite 不证明 MySQL 方言或并发锁行为。
