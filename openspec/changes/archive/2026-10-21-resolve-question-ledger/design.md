# Design

## Context

本变更不是新的页面或业务功能，而是 2026-10-18 选定问题台账的收敛记录。`proposal.md` 的 Why/What Changes 保留当时范围；`.openspec.yaml` 已声明 `skip_specs: true`，本变更不产出 delta。当前 `openspec/specs/` 主规格与已归档的 2026-10-20/21 变更是较新真源，不能用旧提案或旧 verification 覆盖。

截至 2026-10-21，台账中的多数事项已由后续交付或决策覆盖：

- **Q-95 手动 AI 生成/失败重试**：旧“是否开放手动触发”的边界已由后续决策收敛为“日志保存后自动生成，仅本人配置业务时区今天、最近一次真实失败可受限重试；不开放通用手动生成”。见当前 `backend--ai-report` 主规格，以及归档的 `2026-10-20-persist-report-attempts`、`2026-10-20-recover-interrupted-report-attempts`。本变更不重开该问题，也不新增手动入口。
- **Q-107 公司十大任务手选配置**：已退役；主页右上按 `frontend--field-home` 自动读取 `upcoming-home`，管理端不再配置。
- **Q-115、Q-116、Q-117**：分别由任务/详情/人员当前主规格承接；Q-117 的留空年龄语义已写入 `frontend--admin-personnel`。
- **接口与数据访问约定**：由 `standard--backend-api-contract`、`standard--backend-data-access` 及后续同步承接；本变更不再生成旧 delta。
- **Q-108、Q-111、Q-112**：兼容性约定已在主规格与 tasks 中记录，不再作为未决问题。

本变更清单最后一项实现要求是 **1.6：`task_user` 两端物理外键**。`V16__task.sql`、`V17__task_user.sql` 按“跨模块引用只存标识”刻意未建；当前 `backend--task-user` 主规格要求“物理主外键和索引……由后续实现按逻辑约束落实”。该要求已由 `V26__task_user_foreign_keys.sql` 按本设计的先核查、后加约束方式补齐，局部验证见 D4。主代理已于 2026-10-21 亲自检查迁移 SQL、测试代码、交接记录和 Surefire 真实 3+5 全过报告，明确接受该增量；1.6 已勾选，本变更已归档。

## Goals / Non-Goals

**Goals：**

- 记录现行合同如何覆盖旧问题，避免重开已决事项或复制旧 delta。
- 以最小迁移 `V26__task_user_foreign_keys.sql` 补齐 `task_user.task_id`、`task_user.user_id` 两端物理外键。
- 先核查孤立关系，再建约束；失败时保留存量行，不自动清理。
- 用真实 MySQL 局部回归证明“合法旧行保留、孤立关系阻止迁移、非法引用/硬删被拒”。

**Non-Goals：**

- 不新增通用手动 AI 生成或重试；只确认既有“本人当日最近失败可重试”边界。
- 不改写 `V17`、`V25` 等已执行迁移，不自动删除、置空或改写孤立数据。
- 不改任务/用户业务写路径、逻辑删除、API 合同或主规格语义。
- 设计本身不代替主代理确认；1.6 的勾选与归档由主代理确认后执行（见 D4）。

## Decisions

### D1 当前主规格是真源，旧问题只做“已覆盖/已退役”记录

本变更的 proposal 是历史台账，不是待重新实现的规格。`skip_specs: true` 意味着没有 delta 可同步；若把旧提案文字回写成 delta，会覆盖后来的自动生成、受限重试、`upcoming-home`、Q-117 等新合同。因此设计只引用当前主规格与已归档交付，不复制或改写其语义。

替代方案：重新为每项写 delta。否决，因为会制造第二真源，并违反本变更“只清退已验证条目”的原始边界。

### D2 V26 先核查后加约束，失败即停

迁移用会话级临时表加 `CHECK` 分别统计任务端、用户端孤立行：

- `ck_task_user_orphan_task`：`task_user.task_id` 在 `task` 中不存在时失败；
- `ck_task_user_orphan_user`：`task_user.user_id` 在 `app_user` 中不存在时失败。

失败即停止 Flyway 迁移，存量行原样保留；临时表随连接结束消失。迁移中没有任何 `DELETE`/`UPDATE task_user` 语句，也不接受“先删孤儿再建外键”。

替代方案：迁移前自动删除孤儿。否决，因为会静默丢失关系事实，无法审计；若确有孤儿，应由人工核查后按 Flyway 既有流程处理并 `repair`。

### D3 两端外键 RESTRICT，沿用 V17 索引，不级联

V26 只追加：

- `fk_task_user_task(task_id) → task(id)`
- `fk_task_user_user(user_id) → app_user(user_id)`

两端均显式 `ON DELETE RESTRICT ON UPDATE RESTRICT`。任务与用户的“删除”仍由各自逻辑删除合同承担；物理硬删被引用行时数据库拒绝，关系不被级联删除。索引沿用 V17 的 `uk_task_user_pair(task_id, user_id)`（最左列支撑任务端）与 `idx_task_user_user(user_id)`（支撑用户端），不重复建索引。

替代方案：`CASCADE` 或 `SET NULL`。否决，因为会改变关系生命周期语义，且与逻辑删除合同冲突。

### D4 收口门禁：完成证据 + 主代理确认

V26 的完成证据在 `.cache/task-user-foreign-key-completion.md`：实现前同一测试 3/3 失败，实现后 `TaskUserForeignKeyMigrationMysqlTest` 3/3 通过；`TaskMergeCompositionMysqlTest` 5/5 通过；`compile` 成功。它只证明局部 MySQL 迁移与组合路径，不证明全量后端、前端、远端 MySQL 或 CI。

主代理已于 2026-10-21 亲自检查 V26 迁移 SQL、测试代码、`.cache/task-user-foreign-key-completion.md`，并读取 Surefire 真实 3+5 全过报告，明确接受该增量。因此 1.6 已勾选，本变更已归档。

证据分层保持不变：V26 只有局部真实 MySQL 3+5 与 `compile` 证据；21f1877 的 2,355 项 Flutter 与 3158b61 的 771 项后端是历史全量回归，不属于 V26 的验证，不能由它们推断 46 个待复核场景。本设计不把局部 3 项测试写成全量通过。

## Risks / Trade-offs

- **[存量孤立关系使 V26 失败]** → 这是有意的 fail-closed；先人工核查两端孤立行并按 Flyway 流程处置、`repair`，再重跑，不自动删除。
- **[RESTRICT 影响测试或运维的物理清理顺序]** → 交接已核查 `TaskMergeCompositionMysqlTest` 等真实 MySQL 用例的清理顺序为先 `task_user`、再任务/用户；但本轮没有重跑全量套件，其他硬删路径仍需在全量中复核。
- **[只验证局部 MySQL]** → 3 项迁移测试 + 5 项组合测试覆盖“外键存在、孤立阻止、非法引用/硬删被拒、合法旧行保留”；应用层 `NOT_FOUND`、事务回滚、审核/关联替换等 46 个场景仍待复核，不据此外推。
- **[迁移版本顺序]** → V26 只追加在 V25 之后，不改历史脚本；若目标库已有同名版本会由 Flyway 正常拒绝，不静默覆盖。

## Migration Plan

1. 在目标库执行前先确认 `V26` 未被占用；迁移自身会再次核查两端孤立关系。
2. 正常升级：Flyway 执行 V26 → 校验两个外键均存在且 `DELETE_RULE`/`UPDATE_RULE` 为 `RESTRICT`。
3. 若因孤立行失败：停止，人工核查并处置孤儿行，按既有 Flyway `repair` 流程后重跑；不执行自动清理。
4. 回归：`TaskUserForeignKeyMigrationMysqlTest` 3 项、`TaskMergeCompositionMysqlTest` 5 项；主代理已读取 Surefire 真实 3+5 全过报告并确认接受，1.6 已更新并归档。该局部结果不替代完整后端回归。
5. 回滚：不修改 V26 历史；如确需撤销，另写后续迁移删除两个外键并重新评估数据完整性，不做就地改写。

## Open Questions

无设计层未决问题。主代理已确认 V26 增量，1.6 已勾选并归档；旧 Q-95 等不再作为本变更的未决项。
