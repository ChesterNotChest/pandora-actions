# Review

## Review Record

- Change: refactor-service-a-identity
- Reviewer: Codex 主审；覆盖此前自审及 REQUEST_CHANGES 的当前结论。
- 审查提交：`3b7d6c848ed17b0b4665831407e53a2b1648030c`，已合入 `origin/dev` 的 `0a20038ea7ac124fba0e66e1280070fcda4a224c`。
- 依据：本分工 proposal.md、design.md、tasks.md、test-plan.md，以及主规格 standard--code-style、standard--backend-server-foundation 和用户、认证、会话、头像原业务规格。
- 沿用已分配 A change 的 `schema: anvil`、`skip_specs: true`；不另写业务 SPEC，不新增检查器。
- 本轮验证现有实现和测试；代码两项修正由原实施方提交，本轮同步 dev 并维护审查及完成状态。
- Invalidation scope: 实现、事务、公开业务方法、文件去向、依赖接线或测试断言发生语义变化时重新核对受影响部分。

## Findings

当前 A 已交付范围没有阻塞合入的问题。

- UserNamesAdapter 已删除类级自动只读事务；UserLifecycleLockAdapter 的 MANDATORY 保留，姓名读取仍由既有 Service 读取入口承接。
- 独立 ScalarRecord.java 已删除，投影位于 UserRepository 内部。findFreshScalar 仅查询 id/position，保留状态过滤，findFreshIdentity 装配标量结果；未改回实体缓存读取。
- User/Auth/AuthSession 三个原实现整块搬入 Operations，原公开业务方法、重载、事务和提交后拒绝顺序保留；头像实现未机械拆分。
- 已逐项核对26个源文件、2个既有仓储文件及38个测试/辅助文件；原测试方法、参数化输入和断言保留，旧路径删除，消费者及 Spring 配置按实际类型适配。
- dev 的通知收件箱查询修复、无审核人测试数据隔离、OpenAPI 和客户端变动已合入本分支；冲突没有丢失这些修改。
- 无关 outputs、282张 PNG、额外 SPEC 检查脚本已从 PR 差异清除；提前归档已撤销，活动 change 保留。
- 提交采用中文条目格式，原贡献者署名保留，未添加共同署名。

## 待 B 交接

- tasks.md 2.3、2.4 及根 QUESTIONS 的 `feat-refactor-service-a-identity-1` 保持未完成。
- UserOperations 当前保留尚未拆分的 OrganizationPersonnelService；B 的 OrganizationPersonnelOperations 随 #101 交付后，由 B 同批适配 A 的构造器和调用方并执行受影响回归，再删除该 Q。
- 这是已登记的跨分工交接；本次先合入 A，活动 change 不提前归档，不将待交接项勾选完成。

## 实际验证

- 本机 Jenkins 容器，以审查提交的源码快照，在既有隔离 MySQL `pandora_test_verify` 开启 `PANDORA_MYSQL_TEST=true`，运行原 `./mvnw -B -ntp clean test`。
- 全套发现1817项；首次运行的12项契约用例因验证副本缺少 App 契约快照和生成客户端文件失败，其余1802项通过，3项按既有条件跳过。
- 补入同一提交的 App 契约及生成客户端文件，仅重跑 TaskOpenApiContractTest、DailyItemOpenApiContractTest：12项全部通过，BUILD SUCCESS。
- 合并这两次执行：1814项通过，3项按原条件跳过；没有新增测试、删减原用例或弱化断言。认证刷新、离职/复职、当前读、组织—任务—通知、原子回滚、并发及归档串行场景均保留并通过。
- 原主审397项和实施方116项为此前执行记录；本次全套与12项重跑单独计数，不重复算作新增用例。
- 日志：`/root/jenkins_home/.config/pandora-network/review-a-final-tests.log`、`review-a-final-contract-retry.log`；报告：`/tmp/pandora-a-final-verification/pandora_server/target/surefire-reports/`。

## Verdict

VERDICT: APPROVE

LGTM：A 当前交付可以合入 dev。B 的接线和最终归档继续按上述待办跟踪。
