# Test Plan

skip_specs=true；无新增或修改Scenario，仅维护既有测试断言及报告。

## Mechanical Checks

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java::historyPagingUsesDocumentedSizeAndKeywordBounds
- Assertion scope: 创建前用独立SQL记录全局任务数N，显式创建历史原文与无关目录夹具两条任务；size=1/2/50/99/100时历史关键词仅返回第一条、总数1，版本总数1。空关键词返回N+2，x长度1/100/199/200的匹配总数精确等于创建前独立SQL统计的各自基数（两个新夹具均不含x）；原size=0/101、page=-1、201关键词及不存在版本目标的错误族断言保留。两条任务均由本类所有者清理，不清空外部数据。
- Coverage note: 计划时待增强既有定位；具体执行结果另存CI修复记录；只修测试隔离假设，不改变业务查询。全局基数基于测试专用库串行执行，不证明真实生产并发。

- Test/check:
  - [X] mvn -B -ntp -f pandora_server/pom.xml -Dtest=TaskHistoryMysqlTest test
  - [X] mvn -B -ntp -f pandora_server/pom.xml clean verify
- Assertion scope: 本地专用MySQL启用时运行受影响完整测试类与后端全量构建，保存真实退出码、JUnit结果及跳过原因；C表仅校正TC-HISTORY-019的空关键词及x长度代表值基数预期与受影响源码链接，其余正文保持。远端backend/quality-gate结果单独查询，不用本地通过替代远端。
- Coverage note: 命令在计划时待执行，具体结果另存CI修复记录；原D285项证据保留，不覆盖为新结果。
