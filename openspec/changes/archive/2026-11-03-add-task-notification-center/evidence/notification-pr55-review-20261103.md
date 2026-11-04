# PR #55 接收规则审查与远程失败修复

日期：2026-11-03。分支 `feat-announcement-system-backend`，审查基线 `4c564b54`，远程 dev 为 `ed10fee5`。本轮仅修改后端通知权限复用、标读一致性、回归及关联规格，不改变前端界面或接收业务范围。

## 远程失败定位

GitHub Actions run `41573583272` 中 backend 失败，quality-gate 随依赖失败；frontend、contract、specs 与 pr-format 已通过。没有远程 review 评论。

真实失败是 `NotificationApiMysqlTest.concurrentPersonalReadsKeepFirstTimeAndDoNotReadOtherRecipient` 的两次本人读态返回不一致。日志行 8840 指向测试第 108 行：一次 readAt 为 null，另一次为非空时间；不是另一收件人被标读。原因是 MySQL 默认 REPEATABLE READ：存在性/收件关系查询先建立未读快照，另一事务提交后，竞争失败的条件 UPDATE 不产生本事务的新版本；清理一级缓存后普通查询仍可能使用旧数据库快照。

保留 NotificationUserRepository.markRead 的 `read_at IS NULL` 条件更新和 clearAutomatically，仅将显式标读事务设为 READ_COMMITTED，让后续查询读取赢家提交的首次时间和当前未读数。不调整全局数据库隔离，不覆盖首次时间，不替他人标读。

## 接收规则审查结果与复用位置

| 决策/事实 | 调用来源 | 本轮处理 |
| --- | --- | --- |
| 当前在职和用户候选 | UserFactsPort.findFresh / idsWithRoles | 候选枚举全部 Role；移除通知层手写审核角色白名单 |
| 审核资格和任务查看 | TaskPermission.canReview / canView | 保留统一权限原子方法，不复制职位等级、组织树和矩阵 |
| TASK/JOURNAL 当前目标查看 | TargetAccess.canView → TaskPermission / JournalAccess | 新增共享无异常读投影，通知投递及历史脱敏复用；移除通知层日志权限拼装 |
| 创建者和有效任务关联人 | related(task) → TaskUserRepository.findByTaskIdAndDisabledFalseOrderByIdAsc | 结果告知和内容更新共用同一候选集合方法 |
| 精确目标的有效评论作者 | CommentRepository.participantIds | 已有仓储过滤 targetType、targetId、disabled，继续复用 |
| 事件相关性、排除操作者、去重 | 通知业务层 | 保留已批准的事件规则；查看型不广播给全部可见者，结果告知不新增操作者排除 |

通知层不自行判断部门、团队、职位高低或矩阵准则。重放仍先返回已有事件、不重新计算接收人；读取仍先校验个人收件关系，再复核当前目标权限。迁移、API 和生成客户端均未变化。

## 验证方法

- 新增强制交错 MySQL 用例：第一请求已经查询关系，在更新前等待；第二请求完成真实仓储更新并提交；第一请求继续。断言两个返回值均为同一非空首次时间、后者未读数为 0、另一收件人仍未读。
- 对修复前隔离设置执行同一用例，稳定得到预期失败（非空时间与 null 不一致）；固定源码随后恢复。本地证据：outputs/pr55-prefixed-countercheck-20261103.log。
- 接收规则单元测试验证候选完整性、查看/审核权限交集、结果去重、有效关联、操作者排除、日志权限委托和历史脱敏；组织 SQLite 回归验证共享 TargetAccess 对本人团队、跨团队及撤权的布尔投影和原 require 语义一致。
- 最初新增并发用例试图拦截 Spring Data 接口并调用 abstract real method，测试装置报错；已改为拦截具体业务时钟，只控制时序，不替代真实 SQL。
- 使用仅监听 127.0.0.1:13327 的本地 MySQL 9.3，主库 pandora_test_notification_review_20261103，迁移专用库 pandora_test_notification_review_migration_20261103；不使用开发或生产库。

## 最终本地验证

- `mvnw.cmd -B -ntp clean verify`：1,068 项，1,067 通过、0 失败、0 错误、1 跳过，BUILD SUCCESS，JAR 重打包及 JaCoCo 完成；日志 outputs/pr55-backend-final-20261103.log，Surefire XML 汇总一致。
- 唯一跳过仍为 ReportRevisionRealModelTest.correctsAttributionThroughRealModel（未启用外部真实模型人工验收），通知 MySQL 用例没有跳过。
- NotificationApiMysqlTest 6 项全部通过，包括原远程失败用例及强制交错回归；接收规则、查看型事件与真实组织权限相关用例均纳入完整运行。
- OpenSpec 全部 strict：70 通过、0 失败；新增接收规则/并发场景及修复乱码的 dev 重审说明单独复核通过。git diff --check 通过。
- 本轮没有修改前端/DTO/迁移/契约，不重复生成客户端或重跑前端；先前 PR 当前头的 frontend、contract、specs、pr-format 远程成功仅代表修复前提交，不冒充新提交 CI。
- 不把本地 MySQL 9.3 结果等同于生产或远程成功；推送后另行回读最新提交的检查状态。原始日志保留本地 outputs，不整目录提交。
