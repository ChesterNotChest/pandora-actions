# backend--comment 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录 `feat-tag-n-comment` 新增的评论场景；覆盖状态表示断言覆盖，不代表最近一次运行结果。未涉及的其他主规格历史映射未逐条重审。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 评论以目标和作者持久化 | 保存真实作者 | 部分覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::realHttpAuthenticationValidationAndAuthorOwnership<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::commentsOnlyAuthorMayDeleteEvenForAdministratorsAndFounders | HTTP 请求伪造 `creatorId` 后响应仍为认证用户；服务层断言作者为发表者。`createdAt` 由服务端写入但测试未冻结时钟单独断言。 |
| 评论以目标和作者持久化 | 非法输入 | 部分覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::commentInputAndPermissionAndStablePagination<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::realHttpAuthenticationValidationAndAuthorOwnership | 空白正文、超过 1,000,000 UTF-16 单元、未知 `targetType`、非法分页已断言；`targetId<=0` 与 `comment=null` 依赖 Bean Validation，未单独形成 HTTP 断言。 |
| 评论权限继承目标查看且仅作者可删除 | 只读目标仍可讨论 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::historicalAndClosedTargetsAllowCommentsButNotTags | 历史日志和已关闭任务均可发表评论，原文/状态未被改写。 |
| 评论权限继承目标查看且仅作者可删除 | 高职位不能代删 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::commentsOnlyAuthorMayDeleteEvenForAdministratorsAndFounders | 管理员、创始人对他人评论均为 403；普通可见用户 `canDelete=false`。 |
| 评论权限继承目标查看且仅作者可删除 | 作者失去查看权限 | 未覆盖 | — | 没有“作者先有权限、后被撤权再删除”的测试；代码在每次删除时重新校验目标查看权限，但不以现有断言冒充已覆盖。 |
| 评论接口分页且不扩大目标可见范围 | 同号不同目标 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::identicalNumericTaskAndJournalIdsHaveSeparateCommentThreads | TASK 12 与 JOURNAL 12 各自返回自己的评论。 |
| 评论接口分页且不扩大目标可见范围 | 目标不可用 | 部分覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::deletedTargetRejectsWaitingCommentAfterCurrentRead<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::establishedRepeatableReadSnapshotDoesNotResurrectDeletedCommentTarget<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::realHttpAuthenticationValidationAndAuthorOwnership | 已删除目标拒绝新评论并返回 404；不存在目标 HTTP 404。**未**单独断言已删除目标上的评论分页读取，无 total 泄漏测试。 |
| 评论操作与目标正文独立 | 日志评论不触发报告 | 部分覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::commentInputAndPermissionAndStablePagination | 断言评论后 `journal.content` 不变；没有直接观察报告队列是否未被触发，不能据此宣称报告路径已覆盖。 |

## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`7ecaf84833dba952c73a45e0f8d79baa6b149fb042e9e5cd318702d04a68c7df`。
- 最近运行状态：**未运行/跳过**。CI 的 backend job 虽创建 `mysql:8.4` 服务，但 `.github/workflows/ci.yml` 与 `scripts/ci/check_backend.py` 都未设置 `PANDORA_MYSQL_TEST=true`。下载 run [39819113716](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39819113716)（`3583196`）的 surefire 报告：`AnnotationMysqlTest` 为 `tests=16, skipped=16`，`AnnotationMigrationMysqlTest` 为 `tests=2, skipped=2`。CI job 成功不代表这些条件测试通过。
- 本地没有隔离 MySQL，本轮没有运行这些测试；覆盖状态只表示已对照测试源码与断言，不是最近一次通过。
- 限制：真实 Flyway/InnoDB 证据需显式设置 `PANDORA_MYSQL_TEST=true`；`AnnotationMigrationMysqlTest` 的存量重名升级测试同样依赖该变量。外部 AI 模型不属于本规格范围。
