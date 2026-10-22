# backend--tag 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录 `feat-tag-n-comment` 新增的共享标签场景；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 标签定义与 HEX 颜色持久化 | 自选颜色 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::definitionsAreFounderOnlyAndValidated<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::targetResponsesIncludeFreshOrderedTags | `#12abEF` 创建后返回 `#12ABEF`；改名/改色后目标投影读取新定义；task 与 journal 共用标签 id。 |
| 标签定义与 HEX 颜色持久化 | 非法颜色 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::definitionsAreFounderOnlyAndValidated | 已断言 8 位 HEX、`red`、超过 1,000,000 字符名称返回 400；未逐一断言缺少 `#`、非法十六进制，但同一正则拒绝路径成立。 |
| 标签定义与 HEX 颜色持久化 | 创建和改名不得同名 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::namesAreUniqueOnCreateAndRenameAndReusableAfterDeletion<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::concurrentDuplicateNamesHaveExactlyOneWinner | 创建/改名冲突均 409；并发创建同名只有一个成功，数据库只保留一条有效记录。 |
| 标签定义与 HEX 颜色持久化 | 自身改色和已删除名称复用 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::namesAreUniqueOnCreateAndRenameAndReusableAfterDeletion | 标签保持自身名称改色成功；逻辑删除后可复用名称，不恢复旧标签或旧关系。 |
| 只有创始人管理标签定义 | 管理员不能创建 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::definitionsAreFounderOnlyAndValidated<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::realHttpAuthenticationValidationAndAuthorOwnership | 遍历全部非创始人职位断言 403；HTTP 员工创建标签 403。标签列表分页本身未在此测试中断言，前端台账另行覆盖读取/分页。 |
| 标签修改和删除传播到引用 | 删除不删目标 | 部分覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges | 删除被日志引用的标签后日志正文仍在、已选列表只剩下一标签；**未**单测被任务引用的标签删除后任务仍存在及任务颜色顺延（前端颜色回归补足首标签取色）。 |

## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`762f869c27d1286a01e3c3feacf918e7e88884b139260a4a32406983884a97fa`。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）的 backend job 成功；MySQL 环境包含本文件所列测试。
- 未在本地启动隔离 MySQL，未重复全量后端；最终精确 head 的 CI 以 PR 页面为准。
- 限制：`AnnotationMigrationMysqlTest` 的存量重名升级测试需要 `PANDORA_MYSQL_TEST=true`；本文件不把 SQLite 或 mock 结果当作 MySQL 验证。
