# backend--comment Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试已核对存在且断言范围与本场景一致；`[ ]` 表示尚无确认覆盖。勾选不代表最近一次运行结果；`AnnotationMysqlTest` 依赖 `PANDORA_MYSQL_TEST=true`，未设置时会被跳过。

## Current Mapping

### Requirement: 评论以目标和作者持久化

#### Scenario: 保存真实作者

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::realHttpAuthenticationValidationAndAuthorOwnership
- Assertion scope: HTTP 请求伪造 `creatorId` 时，落库与响应仍使用认证用户的身份；作者为发表者本人。

#### Scenario: 非法输入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::commentInputAndPermissionAndStablePagination
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::realHttpAuthenticationValidationAndAuthorOwnership
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::commentContentAcceptsFivePointLengths
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::commentPageAcceptsFivePointSizes
- Assertion scope: 空白正文、超长正文、未知 `targetType` 与非法分页返回 400；合法的作者与正文正常写入。 隔离MySQL直接服务调用补充strip后UTF-16单元长度1、2、500000、999999、1000000精确写入读回及日志原文不变；size五点验证稳定首项、total和last，既有拒绝用例增加size=0。
- Coverage note: `targetId<=0` 与 `comment=null` 由 Bean Validation 兜底，未单独形成 HTTP 断言。


#### Scenario: 历史已删除记录不恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::legacyDeletedCommentsRemainHiddenWithoutADeletionOrRestoreMethod
- Assertion scope: 旧 `disabled=1` 评论不出现在分页结果，也没有恢复入口；新评论仍按正常分页返回。

### Requirement: 评论权限继承目标查看且评论不可删除

#### Scenario: 只读目标仍可讨论

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::historicalAndClosedTargetsAllowCommentsButNotTags
- Assertion scope: 历史日志与已关闭任务可发表评论，目标正文与状态不被改写；标签仍受各自窗口限制。

#### Scenario: 高职位不能代删

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::commentsRemainReadableAndHaveNoDeletionEndpointForAnyRole
  - [X] pandora_server/src/com/pandora/server/tests/CommentAppendOnlyContractTest.java::controllerServiceRepositoryAndEntityDoNotExposeDeletionOrRestoreCapabilities
- Assertion scope: 作者、管理员、创始人对任何评论都没有删除端点；旧删除地址返回 404，响应不含 `canDelete`，记录保持不变。

#### Scenario: 作者失去查看权限

- Test/check:
  - [ ] 未找到「作者先有权限、后被撤权再删除」的测试
- Assertion scope: 暂无；实现每次删除都重新校验目标查看权限，但没有用例锁定该行为。
- Coverage note: 已知缺口，未用现有 403/404 用例冒充。该场景在删除能力退役后仅保留「读取/发表」的权限复核语义。

### Requirement: 评论接口分页且不扩大目标可见范围

#### Scenario: 同号不同目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::identicalNumericTaskAndJournalIdsHaveSeparateCommentThreads
- Assertion scope: TASK 12 与 JOURNAL 12 各自返回自己的评论线程，不串号。

#### Scenario: 目标不可用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::deletedTargetRejectsWaitingCommentAfterCurrentRead
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::establishedRepeatableReadSnapshotDoesNotResurrectDeletedCommentTarget
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::realHttpAuthenticationValidationAndAuthorOwnership
- Assertion scope: 已删除目标拒绝新评论并返回 404；不存在目标 HTTP 404；旧快照不会让已删目标复活。
- Coverage note: 没有单独断言「已删除目标上的评论分页读取」，也未验证 `total` 不泄漏。

#### Scenario: 删除契约完全不存在

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CommentAppendOnlyContractTest.java::oldDeleteRouteDoesNotExistOrReachBusinessMethods
  - [X] pandora_server/src/com/pandora/server/tests/CommentAppendOnlyContractTest.java::controllerServiceRepositoryAndEntityDoNotExposeDeletionOrRestoreCapabilities
- Assertion scope: 旧删除地址无论匿名还是携带旧客户端令牌都不进入权限/业务方法；控制器、服务、仓库与实体均无删除/停用/恢复能力。

### Requirement: 评论操作与目标正文独立

#### Scenario: 日志评论不触发报告

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::commentInputAndPermissionAndStablePagination
- Assertion scope: 发表评论后 `journal.content` 与任务字段不变，评论独立分页。
- Coverage note: 没有直接观察 AI 报告队列未被触发，只能证明正文未被改写。
