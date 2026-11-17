# 后端核心业务中期测试资料

本目录发布当前已完成的阶段性成果，不代表全部核心方法测试已补齐。基线为dev提交`09394af18c9a2138a5e1cb51865ee8e0af7273b6`。本次发布不重新运行JUnit、不修改业务实现，也不归档未完成的变更。

## 实测结果与边界

- 已新增7个Java测试文件、113个独立JUnit用例：前一批85项，本批28项。
- 2026-11-17完整回归：1383项，1381通过、1失败、0执行错误、1跳过，Maven退出码1。
- 227个原始方法签名中：25个已核实满足至少3条且覆盖正常/边界/异常，1个失败，198个待核验，3个有依据排除。失败项没有移出分母。
- D-001为实测缺陷：停用账号刷新请求返回401，但防御性撤销随事务回滚。没有证明正常离职流程失效或认证绕过；业务缺陷未在本PR修复。
- 唯一跳过项为真实AI模型用例；真实外部身份、线上部署及JDK17实际运行未验证。

## 正式报告

- [Word报告](后端核心业务中期测试报告.docx)：按指定排版保留六部分内容、78条代表用例和覆盖率截图。结构检查完成；逐页视觉核验未完成，不能宣称已完成排版视觉验收。
- [Markdown报告](本轮测试执行报告.md)：包含更详细的既有语义证据映射。
- [缺陷与建议](补测发现的缺陷与规格矛盾.md)：复现步骤、实测/静态推断及影响边界。
- [真实覆盖率截图](current-coverage-overview.png)及[jacoco.xml](jacoco.xml)。覆盖率来自这次失败的完整回归，生成覆盖率报告不使失败变成通过。

## 必要结果证据

- `results.junit.xml`：从本轮Surefire XML汇总，保留套件、用例、时间、失败与跳过信息；省去系统属性及stdout/stderr，避免上传环境信息和大量重复输出。它是既有结果的摘录，不是新测试执行。
- `test-results-current.csv`、`current-run-results.json`及`full-regression-exit-code.txt`：逐项结果、汇总和退出码。
- `method-scope.csv`、`method-evidence.json`、`audit-B1.json`至`audit-B4.json`：范围、人工登记的输入与断言、逐方法状态。工具结构检查不替代业务语义审查。
- `execution-manifest.json`：运行前全部Java源文件的原始字节SHA256；Windows换行转换可能影响检出后的原始字节值，不能据此伪造新运行。
- `publication-manifest.json`：本次发布包的摘要，并给出新增测试以LF标准化后的SHA256。

OpenSpec计划中的`outputs/backend-test-statistics/…`路径记录当时本地工作流，保留为历史定位；本次远程交付资料以此目录为准。原始日志、旧轮次报告、完整HTML缓存、浏览器配置、MySQL数据和临时工具均不上传。Markdown中保留的本地日志名不是随PR附件，可用上述XML/CSV复核结果。

## 复现命令（需要自行准备隔离测试库）

从仓库根目录执行，Maven与Java版本见报告；需启用`PANDORA_MYSQL_TEST=true`并设置`DB_HOST`、`DB_PORT`、`DB_NAME`、`TEST_DB_NAME`、`TEST_MIGRATION_DB_NAME`、`DB_USER`、`DB_PASSWORD`、`SPRING_CONFIG_IMPORT`。禁止使用生产数据库。

```text
mvn -B -ntp -f pandora_server/pom.xml -Dtest=CoreInputPartitionTest,BusinessTimePartitionTest,TaskReviewPolicyPartitionTest,JournalFacadePartitionTest,SessionBoundaryContractTest,PermissionBoundaryContractTest test
mvn -B -ntp -f pandora_server/pom.xml -Dtest=RefreshTransactionMysqlTest test
mvn -B -ntp -f pandora_server/pom.xml clean verify
mvn -B -ntp -f pandora_server/pom.xml jacoco:report
```

本次结果是上一轮本地执行的留存，不预测上述命令在其他环境的结果。D-001尚未修复，真实数据库启用时相关用例可能继续失败；不通过跳过或弱化断言隐藏它。
