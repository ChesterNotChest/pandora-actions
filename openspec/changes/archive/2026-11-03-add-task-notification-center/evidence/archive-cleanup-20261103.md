# 通知中心归档整理（2026-11-03）

本轮只整理规格与证据；未修改业务代码、提交或推送。使用历史 `spec-driven` 变更完成归档，主规格的 sidecar 采用 Anvil mapping-only 格式，不追认历史 Anvil 计划审查。

## dev 同步

已成功执行 `git fetch --all --prune` 并显式刷新 origin/dev；dev 为 `1a0a7915`。当前 HEAD 为 `ec2e94dbe836a31f54b959fdfaa9d3261b71b50c`，包含 dev，合并返回 Already up to date。原有未提交内容保留。

## 归档与文档归属

`add-task-notification-center` 已同步到六项主规格并迁入本目录，保留 `.openspec.yaml`。根目录的 NOTIFICATION_UI_REVIEW.md、NOTIFICATION_INBOX_UI_REVIEW.md 及旧 DEV_MERGE_CONFLICTS.md 按通知归属收入 evidence；原先已迁入的各阶段验证记录继续保留，文件中的日期与历史结果不改写为本轮执行结果。仓库不存在 docs 目录。

用户明确同意按现状归档，保留 tasks.md 的 14 项未勾选任务（共 33 项），不将组合验收缺口标为通过。

## 主规格与测试计划

六项主规格均完成 delta 同步；侧文件按 Requirement / Scenario 身份逐项对齐，共 314 场景：backend--notification 29、backend--task 141、frontend--field-home 43、frontend--field-navigation 17、frontend--field-notification 19、frontend--field-task-detail 65。

六份 test-plan 均为单一 Current Mapping，未保留中文“当前场景映射”表格；旧侧文件的历史材料收入 [原 test-plan 记录](test-plans-before-anvil/)。新增 127 项仅映射到套件入口，保留未确认与 Coverage note；其中包括旧主规格映射欠账。既有未确认项同样保留。映射勾选表示定位与断言核对，不是测试运行结果。

## 截图与问题记录

106 张通知截图打包为 [notification-screenshots-20261103.tar](notification-screenshots-20261103.tar)。对每个成员核对名称、大小及 SHA256 后清退散图；[清单](notification-screenshots-manifest.json) 和 [索引与解包方法](notification-screenshots-index.md) 保留完整定位。Markdown 截图链接改为 tar 链接加包内路径。

QUESTIONS.md 只保留开头一个统计表，按原有 16 条加末尾新增 1 条更新为 17 条；保留既有问答顺序，归档缺口以 Q-feat-announcement-system-backend-1 追加。

## 本轮检查

- OpenSpec 全量 strict：71 项通过、0 失败。其他活跃 change 存在已同步条目或旧入口名称的 INFO 提示；本轮未改写他人 change。
- 六份主规格与 test-plan：314 个场景身份及顺序完全一致。
- 截图 tar：106 个普通文件，逐项大小与 SHA256 一致；归档内不再保留散图。
- 文档相对链接检查、禁止 docs 目录检查及 git diff --check 通过。
- 原有头像 PNG 哈希不变；用户原有删除文档保持删除；HEAD 不变。

本轮为文档与归档整理，未重复业务全量测试。最近业务检查见 [前端最终检查](notification-final-frontend-checks-20261103.md) 与 [后端及操作验证](notification-actions-validation-20261103.md)。本地检查通过不代表远程 PR CI 已通过，远程分支尚未更新。
