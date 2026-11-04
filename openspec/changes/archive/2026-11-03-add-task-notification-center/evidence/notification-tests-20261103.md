# 通知中心测试与修复记录

日期：2026-11-03。用户在界面文档交付后明确授权测试。本次执行前完成 `git fetch --all --prune` 及显式 dev 引用更新。测试对象为 HEAD `7bc32666` 加当前未提交通知实现；`origin/dev` 为 `ed10fee5`，本地落后 28 个提交，未自动合并。因此本报告不代表最新 dev 合并后的结果。

## 结论与执行证据

已执行前后端全量测试，发现问题后修复并复测全部失败组及受影响通知测试。最后一轮相关复测均通过。**没有在修复后重新执行一次完整且全绿的全量命令**；以下分别保留全量运行和定向复测结果，不把二者混写为单次全量成功。

| 检查 | 结果 | 本地证据（仓库根目录相对路径） |
| --- | --- | --- |
| Flutter 首轮全量 | 发现旧首页入口、高度及读数语义断言不兼容 | `outputs/notification-frontend-tests-20261103.log` |
| 通知及首页受影响组定向复测 | 96 项全部通过 | `outputs/notification-frontend-focused-20261103.log` |
| Flutter 后续全量 | 共 2,874 项，2,872 通过、2 项旧目标密度断言失败 | `outputs/notification-frontend-final-20261103.log` |
| 剩余首页视觉文件修复复测 | 32 项全部通过，包含上述两项 | `outputs/notification-home-visual-retest-20261103.log` |
| Maven 默认环境全量 | 1,013 项，0 断言失败、24 数据库连接错误、177 跳过；默认 root 无口令无法连接现有实例 | `outputs/notification-backend-tests-20261103.log` |
| 隔离 MySQL 环境 Maven 全量 | 1,028 项，4 断言失败、17 错误、1 跳过 | `outputs/notification-backend-mysql-tests-20261103.log` |
| 后端所有失败组及新增场景复测 | 90 项，0 失败、0 错误、0 跳过，BUILD SUCCESS | `outputs/notification-backend-fixed-retest-20261103.log` |
| Flutter analyze | No issues found | `outputs/notification-analyze-tests-20261103.log` |
| Dart 格式检查 | 614 文件，0 改动，退出码 0 | `outputs/notification-format-check-20261103.log` |
| OpenSpec 全部严格校验 | 70 通过、0 失败 | `outputs/notification-test-spec-validation-20261103.log` |
| Git whitespace | `git diff --check` 通过 | `outputs/notification-test-diff-check-20261103.log` |

全量后端中唯一跳过项为 `ReportRevisionRealModelTest.correctsAttributionThroughRealModel`，缺少显式启用的 `AI_REAL_MODEL_TEST`，本轮没有调用外部真实模型。XML 报告目录可能留有历史套件，数量以对应 Maven 本次日志的汇总为准，不把目录内所有 XML 相加充当本次全量数。

## 实际修复

1. **通知详情空指针**：`TaskNotificationService.render` 的条件表达式混合基础类型 `long` 与可空 `Long`，导致开放请求、查看型通知的空处理人被隐式拆箱。将结果通知操作者分支显式装箱，保留未处理人为空的业务含义，不伪造处理人。
2. **首页旧合同断言**：铃铛现为右上固定通知入口、56px 触控区域、60px 操作区，不再读取待审核任务资格探针。更新位置、安全区、入口、加载/失败/零未读、换账号读数及展开数量断言；普通任务总表筛选、权限、空态、重试、返回覆盖保留。徽标语义节点会合并可视数字，测试匹配实际未读数说明，不要求节点恰好只有说明文本。
3. **旧权限测试夹具**：若干既有 MySQL 测试仅创建高低职位，未提供管理范围，却预期跨组织访问。模块夹具现在可显式声明管理成员并继续按当前角色过滤；日志、任务目标、审核和审计用例明确提供该事实。真实模块组合用例建立真实部门归属；成员及显式关联都移除后断言 403。只读标签用例使用有效任务关联，不放宽生产权限。
4. **会话夹具**：生产装配测试按新会话重建数据源，避免把 A 的通知仓库复用于 B；保留旧响应不能覆盖新账号、旧仓库不能写入新账号通知的断言。

除通知处理人装箱修复外，本阶段没有修改业务权限或界面实现。测试、文档和任务记录的变更保持未提交。

## 通知专项覆盖

| 套件 | 通过数 | 覆盖重点 |
| --- | ---: | --- |
| `TaskNotificationServiceTest` | 6 | 当前处理/查看权限、有效收件人去重、重放不补发、历史失权脱敏、通知关系授权、旧轮次冲突 |
| `InformationalNotificationTest` | 5 | 任务/日志评论范围、排除操作者/离职/失权者、Unicode 摘要边界、评论不改请求轮次、查看型无处理人 |
| `NotificationMysqlTest` | 8 | 六类审核/关闭事件循环及旧令牌拒绝、任务/日志评论真实落库、初始关联/重复名单/移除后重加、内容实际变化与无变化、独立幂等已读、多人共享处理、相反并发决定仅一人成功、收件写失败整体回滚 |
| 前端通知 API/组件及生产入口回归 | 包含于 96 项 | 四类新枚举及 commentId/目标上下文、GET 不标读、PUT 标读、错误不广播成功、账号迟到响应隔离、0/1/99/100/128 徽标、查看型详情、标读失败重试、撤权清除旧内容、列表错误区别于空态 |

90 项后端复测还包含 Annotation、AuditTrail、Journal、TaskContract、TaskMergeComposition、TaskRelationConcurrency、TaskTargetOverview、TaskTargetPerson 等所有全量失败组。没有删除或跳过失败测试来获得通过。

## 真实数据库与边界

- 本轮创建独立 MySQL 9.3 实例，仅监听 `127.0.0.1:13327`，数据在 `outputs/notification-mysql-20261103/data`，使用专用 `pandora_test_notification_*` 库。未连接开发/生产库执行测试或清理；完成后关闭本轮实例，保留证据文件。
- Flyway V39/V40 在真实 MySQL 成功迁移，事件/收件唯一索引、评论索引存在。`EXPLAIN` 显示收件过滤及未读统计使用用户索引，事件通过主键连接；列表仍需对个人收件结果排序（temporary/filesort）。证据：`outputs/notification-mysql-index-check-20261103.log`。这不是生产规模性能或生产 MySQL 版本兼容结论。
- 样例页面截图不替代真数据库测试。本轮没有执行生产浏览器连接真后端的完整端到端验收；通知分页/全部返回栈/评论跨页定位/真实组织撤权的完整新自动化组合尚未穷尽，相关 OpenSpec 任务不整体勾选。
- 本地测试结果不等于远程 CI 结果。未提交、推送、创建 PR、同步正式规格或归档；没有假定用户已给出截图审阅通过结论。原有删除、缓存、交接文档等内容均保留。

界面文档：[NOTIFICATION_UI_REVIEW.md](NOTIFICATION_UI_REVIEW.md)。OpenSpec：`openspec/changes/archive/2026-11-03-add-task-notification-center/`。


## 合并 dev 后的完整重跑

本文件为合并前验证记录。后续已在 ed10fee5 与本地通知实现整合后重新执行完整测试，见 [notification-postmerge-full-20261103.md](notification-postmerge-full-20261103.md)，不要把本文件的定向复测结果当作合并后的结论。
