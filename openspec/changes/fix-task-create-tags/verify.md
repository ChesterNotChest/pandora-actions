# 验证报告

## Verification Report: fix-task-create-tags

### Summary

| Dimension | Status |
|---|---|
| Completeness | 17/17 任务；4 个 ADDED/MODIFIED 要求（后端 2、前端 2） |
| Correctness | 4/4 要求已映射到实现；22 个场景均有代码/测试映射，真实 MySQL 行锁场景未在本机执行 |
| Coherence | 设计 D1–D5 已落实；无关键偏差，1 个环境警告 |

### Completeness

- `openspec instructions apply` 显示 `total=17, complete=17, remaining=0`。
- 能力范围：`backend--task` 新增「创建任务可原子写入初始标签」；`backend--tag-target` 修改「标记写入遵循目标的完整编辑资格」；`frontend--field-task-detail` 修改「任务详情支持多标签且独立保存标记」并新增「新建任务表单提供初始标签选择」。
- 场景映射：后端创建 6 个、标签目标 7 个、前端修改 3 个、前端新增 6 个，共 22 个；逐项映射见 `test-plan.md`。

### Correctness

- `TaskCreateRequest.initialTagIds`、`TaskService.create` 的校验/去重/保序/同事务写入、`TagRepository.findEnabledByIdsForUpdate` 与 `AuditDetailPolicy` 均已实现。
- 前端共享 `InitialTagSelector`、创建页接入、`TaskDetailDraft.initialTags`、创建请求一次提交及错误映射均已实现；编辑/重提不发送该字段。
- 测试证据：后端 9 类 93 项通过；前端 6 个文件 59 项通过（含 11 页分页与异常空页）；`flutter analyze` 无问题；契约导出与两份快照完全一致；生成客户端仅 `TaskCreateRequest` 两处内容差异。
- 分页修复：`InitialTagSelector` 持续读取至 `last=true`；空页但 `last=false` 转为可重试错误，不再固定 10 页静默截断或无限请求。本轮未运行生成器，未修改 `generated/` 或 OpenAPI。
- 未执行：真实 MySQL 行锁/事务（`TaskInitialTagMysqlTest` 3 项按环境跳过）；SQLite 真实事务测试已证明任务与标签关系写入失败时整体回滚。

### Coherence

- 创建页复用日志的标签目录、多选和错误展示，未新增标签定义入口；`JournalInitialTagsSection` 既有 key/文案保持，日志测试通过。
- 初始标签不授予标签管理权限，也不放宽任务创建权限；先执行既有创建权限判定，再校验/写标签。
- 未修改周日历重叠实现/规格、Q1 标签颜色选择器、普通标记接口或任务详情既有标签增删逻辑。

### Issues by Priority

#### CRITICAL

无。

#### WARNING

1. **真实 MySQL 行锁/事务未执行**：本机 3306 未监听、无 `mysql` 客户端，Docker 服务不可启动，`TaskInitialTagMysqlTest` 的 3 项按环境跳过。SQLite 已覆盖事务回滚，但不能替代 MySQL `PESSIMISTIC_WRITE` 与并发标签删除语义。
   - 建议：在提供隔离 MySQL 的环境设置 `PANDORA_MYSQL_TEST=true` 后运行 `TaskInitialTagMysqlTest`。

#### SUGGESTION

1. **主工作树存在与本变更无关的并发未提交修改**：日历周布局、用户头像和其他 OpenSpec 变更导致主工作树的全量 `flutter analyze`/后端编译不可用；本次在 `.cache/verify-fix-task-tags` 隔离副本中验证，未改动这些文件。
   - 建议：合并前在干净工作树重跑全量分析与全量套件。

### Final Assessment

No critical issues found in the checks that ran. 1 warning remains（真实 MySQL 行锁/事务未执行）and 1 suggestion（主工作树并发修改）。截图已生成，等待用户审核；在审核通过且 MySQL 场景补跑前，不宣称全量或 MySQL 通过。
