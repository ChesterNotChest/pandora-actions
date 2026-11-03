# dev 合并记录（冲突已解决）

日期：2026-11-03。用户确认规则：本次修改涉及部分以本地为准，其余以最新远程 dev 为准。

当前分支 `feat-modify-department-tree-display`，HEAD / origin/dev 均为 `ed10fee56d7ddc0be182836d3d921542915d2922`；由 `7bc32666` 快进 28 个提交。通知及测试修复仍为本地未提交内容。没有创建业务提交或推送。

## 处理结果

- 已消除 10 个冲突文件及所有冲突标记，Git 无未合并路径，暂存区为空。
- 保留本地通知实体、事务发布、独立已读、轮次防护、目标权限脱敏及前端界面/导航和测试修复。
- 保留 dev 的编辑重审、关联人并发锁覆盖检查、reviewEligible 投影、普通详情失败语义、头像及其他未涉及部分。
- TaskService / TaskUserService 按具体修改块整合，未用整文件覆盖另一方。关联差异仍在锁内计算，新增加的人仍收到查看型通知。
- dev 的 TaskReviewReopener 保留原判定与当前读；合并本地通知调用后，内容、关联人、标签三条实际重审路径同事务发布请求。已待审核和免审任务不误建新轮次；标签不产生内容变更通知。
- 本地测试夹具 manage 语义保留，兼容 dev 新增 subordinate 调用，共享明确组织范围及当前角色过滤，不按职位跨组织放行。通知 delta/design 已同步说明 dev 编辑重审衔接。

## 合并后检查

| 检查 | 结果 / 根目录日志 |
| --- | --- |
| 后端源码与测试源码编译 | 通过；`outputs/dev-merge-test-compile-20261103.log` |
| 后端定向回归 | 112 项通过、0 失败/错误/跳过；`outputs/dev-merge-focused-tests-20261103.log` |
| 前端定向回归 | 78 项全部通过；`outputs/dev-merge-frontend-tests-20261103.log` |
| Flutter analyze | 无问题；`outputs/dev-merge-analyze-20261103.log` |
| 通知 OpenSpec strict | 通过；`outputs/dev-merge-spec-check-20261103.log` |
| OpenAPI 两份契约 | 服务端与前端副本 JSON 内容一致；未手动改生成客户端 |
| git diff --check | 通过；`outputs/dev-merge-diff-check-20261103.log` |

后端定向包含 TaskService、TaskUserService、TaskCloseReview、通知原有单元及新增 TaskReviewNotificationMergeTest（实际重审发请求、已待审核不换轮次、免审不发、冲突不发）。前端包含任务 API、任务详情控制器和通知 API/组件。

本轮没有重跑全量或真实 MySQL 集成，合并前 MySQL/全量测试记录不能充当合并后的通过结论；也没有执行数据库迁移、提交、推送或归档。

## 原内容保护

原始未提交内容备份仍为 stash 固定对象 `6de01af06549a20a4ca787d92ee5b3561ade944f`，名称 `safety-before-dev-merge-20261103-notifications`。未删除此备份。原 45 个未跟踪文件恢复后逐一核验，均无缺失或差异；其中 Anvil 安装文件与 dev 新增同路径内容一致，现由 dev 跟踪。outputs 与前端缓存未纳入 stash，保留原处；原 today-spec-verification-20261022.md 删除状态保留。

## 后续完整验证

用户后续已授权补齐完整测试，最新结果见 [notification-postmerge-full-20261103.md](notification-postmerge-full-20261103.md)。本文件此前“未重跑全量/MySQL”为合并完成时的历史状态。后续前端 2,890 项全部通过，后端 clean verify 1,067 项、0 失败/错误、1 项外部模型验收跳过；仍未提交或推送。
