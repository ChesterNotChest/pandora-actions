# PR79 CI 修复记录

## 远端失败与原因

原提交453c0124的[Regression运行](https://github.com/ChesterNotChest/pandora-actions/actions/runs/44305556715)中，backend共1762项、1失败、0错误、1跳过。唯一失败为TaskHistoryMysqlTest.historyPagingUsesDocumentedSizeAndKeywordBounds第136行：空关键词预期1，实际15。quality-gate日志仅报告“Unsuccessful checks: backend”，属于汇总失败；不是自部署Actions端未上线、依赖安装或编译失败。最新PR format已通过，先前失败的格式检查是旧运行。

TaskHistoryService.tasks的管理员目录为空关键词时会查询全局任务，包含停用记录，不局限于本次测试创建的那一条。原测试依赖“全库仅有一条任务”，因此独立类执行与全量执行表现不同；业务查询本身不需要为测试改变。

## 修复与复现过程

1. 原代码在本地专用MySQL复现：20项中1失败，空关键词预期1、实际9（已有8条任务）。见[修复前摘要](ci-history-before-summary.txt)。
2. 首次修复空关键词后，单类20项通过，但首次全量又发现同一方法的非空x关键词硬编码0也不成立：实际3条。该失败完整保留为[中间全量失败摘要](ci-backend-intermediate-failed-summary.txt)，没有把这次运行记为通过。
3. 最终在创建前用独立SQL记录全局任务数N和x长度1/100/199/200各自匹配基数，再创建“历史原文”“无关目录夹具”两条归本类清理的任务。空关键词总数精确等于N+2；非空x结果精确等于各自原有匹配数；历史关键词仍仅命中第一条。保留size五点、越界、非法页码、超长关键词及版本不存在等断言；没有删除或忽略测试，没有清空其他夹具或改变CI门禁。

本CI修复额外只修改TaskHistoryMysqlTest.java的既有辅助构造及一个既有测试。报告C部分仅同步TC-HISTORY-019预期和TaskHistoryMysqlTest受影响行链接；A/B/D/E正文与并行远端cc7a5055保持一致。远端同时补充的D测试、映射与归档已完整保留，未用本地旧版本覆盖；业务代码未变。

首次推送因远端并行新增cc7a5055被普通推送保护拒绝。随后合入其完整改动，保留其归档计划原文，并将CI修复独立记录在fix-task-history-ci-isolation。合并前1762项成功结果另存[合并前结果](pre-merge-results.json)，以下计数来自合并后重新执行，不把合并前结果当作最终验证。

## 最终本地验证

```text
mvn -B -ntp -f pandora_server/pom.xml -Dtest=TaskHistoryMysqlTest test
mvn -B -ntp -f pandora_server/pom.xml clean verify
```

- 受影响类：20项通过，0失败、0错误、0跳过。见[最终单类摘要](ci-history-after-summary.txt)。
- 后端全量clean verify：共1767项，其中1766项通过，失败0、错误0、跳过1，Maven退出码0，构建及JaCoCo报告生成成功。见[最终全量摘要](ci-backend-full-summary.txt)。
- 1项真实模型人工验收因未启用AI_REAL_MODEL_TEST=true跳过，不属于本次失败修复，也不宣称已验证外部模型。
- correctsAttributionThroughRealModel：Environment variable [AI_REAL_MODEL_TEST] does not exist
- D报告175行全部对应定位也已确认进入此次全量JUnit记录；报告允许的修改范围和相对cc7a5055的Java差异范围由[证据收集脚本](collect_results.py)校验。

[结构化结果与本轮XML指纹](results.json)保存各测试类计数、跳过原因及修复源码SHA256。原D历史及补充证据按远端归档保留，不用新全量XML重写原结果。本次变更后的完整证据由ci-followup-20261118/collect_results.py收集。

环境：Windows、Java24.0.1、Maven3.9.10、专用MySQL9.3，127.0.0.1:23366，数据库pandora_test_core_d_20261118；启用PANDORA_MYSQL_TEST=true，测试库隔离守卫生效。本地实际环境与远端Java17/MySQL8.4有差异，远端新提交结果须独立查询PR checks，不能用本地通过替代。

## 发布范围

用户已明确授权推送同一test-D分支并更新PR79；此次修复按现有anvil计划完成独立计划复审，严格静态校验和提交差异检查另行执行。没有运行本环境不可用的official openspec-verify-change；归档另行按用户明确授权执行。
