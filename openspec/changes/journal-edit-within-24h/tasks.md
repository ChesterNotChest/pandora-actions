# 任务

## 1. 规格

- [x] 1.1 新增 `backend--journal` 增量：创建窗口与建后 24 小时编辑窗口、并发与跨日复核、标签与正文同源。
- [x] 1.2 新增 `frontend--field-journal` 增量：补写确认文案、成功后窗口内可编辑、编辑器三日切换、今天页跨日仍拒绝。
- [x] 1.3 编写设计与测试台账（`design.md`、`test-plan.md`）。

## 2. 服务端

- [x] 2.1 `V39__journal_created_at.sql`：新增 `created_at`，按业务日零点回填历史行，收紧为 `NOT NULL DEFAULT CURRENT_TIMESTAMP(3)`。
- [x] 2.2 `Journal` 实体记录 `created_at`（UTC、`updatable = false`），`JournalView` / `openapi.json` 回传。
- [x] 2.3 `JournalAccess.isEditable` 统一 24 小时判据，`JournalWriter` 创建走创建窗口、更新走编辑窗口。
- [x] 2.4 `TargetAccess` 的正文、引用与标签资格改用同一判据。

## 3. 客户端

- [x] 3.1 `JournalEntry.createdAt` / `editableAt(24h)`，`JournalApiRepository` 解析并回传。
- [x] 3.2 `JournalEditorController.isReadOnly` 按创建时刻判定，缺失时回退今天判定；新增 `switchToDate`。
- [x] 3.3 编辑器内「今天 / 昨天 / 前天」切换与补写确认文案更新。
- [x] 3.4 今天页跨日仍拒绝保存，不静默降级为补写。

## 4. 测试

- [x] 4.1 前端 `test/field/journal` 238 项通过（跨日保护、补写只读语义按新窗口调整）。
- [ ] 4.2 服务端把「补写后永久只读」「跨日更新回滚」「标签资格仅限今天」的旧断言改写为 24 小时窗口语义，并恢复全部用例执行。
- [ ] 4.3 MySQL 用例在 CI 上全绿（本地无可用实例）。

## 5. 收尾

- [ ] 5.1 `openspec validate --change journal-edit-within-24h --strict` 通过。
- [ ] 5.2 合入后归档该变更，同步主规格与 test-plan。
