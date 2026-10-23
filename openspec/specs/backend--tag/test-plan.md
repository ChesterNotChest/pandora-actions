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

## 第5项修复证据（2026-10-23）

- 主 spec SHA256：`762f869c27d1286a01e3c3feacf918e7e88884b139260a4a32406983884a97fa`
- 新增恒跑单元测试 `TagServiceTest.java`，命令 `.\mvnw.cmd -q -Dtest=TagServiceTest test` → **Tests run: 3, Failures: 0, Errors: 0, Skipped: 0**。报告 `.cache/fix-founder-tag-permission-report.md`。
- 覆盖：`onlyFounderManagesDefinitions`（非创始人全角色创建/编辑/删除 403，不触达仓储）、`founderManagesDefinitions`（创始人可管理）、`nonFounderCanStillMarkTargets`（员工仍可按目标授权选标签）。

| Requirement | Scenario | 状态 | 测试位置与 nodeid | 证据/限制 |
|---|---|---|---|---|
| 只有创始人管理标签定义 | 非创始人不能创建 | 已覆盖 | [TagServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TagServiceTest.java)::onlyFounderManagesDefinitions | 恒跑单元测试；不依赖 MySQL。 |
| 只有创始人管理标签定义 | 创始人可管理 | 已覆盖 | [TagServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TagServiceTest.java)::founderManagesDefinitions | 创始人创建/编辑/删除通过。 |
| 标签定义与标记授权分离 | 非创始人仍可选标签 | 已覆盖 | [TagServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/TagServiceTest.java)::nonFounderCanStillMarkTargets | 员工不因定义管理门禁失去目标标记资格。 |

- 限制：`AnnotationMysqlTest` 仍需 `PANDORA_MYSQL_TEST=true` 与隔离 MySQL；CI 未设置时 16 项 skipped，不能算 MySQL 通过。全量后端未在本轮运行。

## 此前验证（历史，修复前）

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`762f869c27d1286a01e3c3feacf918e7e88884b139260a4a32406983884a97fa`。（历史版本，仅适用于当时验证）
- 最近运行状态：**未运行/跳过**。CI backend job 创建的是 `mysql:8.4` 服务，但未设置 `PANDORA_MYSQL_TEST=true`；下载 run [39819113716](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39819113716)（`3583196`）的 surefire 报告显示 `AnnotationMysqlTest` `tests=16, skipped=16`、`AnnotationMigrationMysqlTest` `tests=2, skipped=2`。CI job 成功不能宣称为本文件测试通过。
- 未在本地启动隔离 MySQL，未运行这些条件测试；覆盖状态只表示已对照测试源码与断言。
- 限制：真实 Flyway/InnoDB 证据需显式设置 `PANDORA_MYSQL_TEST=true`；不把 SQLite、mock 或 CI 的 skipped 结果当作 MySQL 验证。
