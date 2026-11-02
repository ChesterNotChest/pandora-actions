# Verification

## Baseline

- Worktree: `E:\AI\pandora-actions\.cache\sync-fix-edit-task-review`
- HEAD at verification start: `0168cd0`；工作树仅本 change 目录未跟踪，另有本 change 的测试/规格修改。
- `git fetch --all --prune` 在会话开始时成功；后续重试因 GitHub 网络不可达失败。当前 HEAD 与本地 `origin/fix-edit-task-review` 均为 `0168cd0`，未发现本地落后。

## Implemented in this round

- 规格：4 个 capability 的主规格已按官方 sync 流程合并本 change 的 delta。
- 治理：`backend--task-user` 的“边界与依赖”旧句已改为引用 `backend--task` 的编辑重判合同。
- 测试：
  - `TaskEditReviewMysqlTest` 新增待关闭标签拒绝、免审创建者标签编辑保持进行中；扩展现有标签/关联人用例，断言标签关系持久化、原样重放和任务内容不被关联人/标签端点改写。
  - `task_detail_page_test.dart` 新增仅改关联人保存返回待审核/进行中时按服务端状态提示；`fakes.dart` 支持注入仅改关联人保存后的状态。
- 并行活跃 change 的 delta 覆盖风险处理：为避免旧 delta 未来归档覆盖新合同，将 `add-task-close-review` 的“任务状态”“任务业务异常” MODIFIED block、`fix-task-create-tags` 的“标记写入遵循目标的完整编辑资格” MODIFIED block 替换为当前主规格完整块。这不是“仅补场景/未改变行为意图”，而是把旧 delta 的内容同步到已批准的新合同；两个 change 的归档仍建议 `--skip-specs`。
- Sidecar：4 个主规格 `test-plan.md` 已按 `anvil-test-plan` 增量更新；新测试对应的 `[ ]`、`尚未创建` 和“未断言关系/内容”表述已按实际测试修正。
- 前端状态断言：`task_detail_page_test.dart` 的两个 pending/进行中用例除 snackbar 外，已断言页面主状态区显示服务端返回状态、且不显示另一状态。
- 并发映射：`assigneeReplayComparesCurrentSetInsideTaskLock` 从“任务状态并发”移入“关联人实际变化”；新增 `newActiveAssigneeAfterPreLockReadIsRejected`、`editReadsTaskUnderRowLock` 映射；删除并发用例保留为部分覆盖，不当作完整状态冲突证明。

## Commands and results

### Passed

```powershell
cd pandora_server
.\mvnw.cmd -q -DskipTests test-compile
# exit 0

.\mvnw.cmd -q "-Dtest=TaskServiceTest,TaskReviewTest,TaskCloseReviewTest,TaskClosedLifecycleTest,TaskInitialTagTest,TaskUserServiceTest,TaskApiTest,TaskUserApiTest" test
# exit 0
```

```powershell
cd pandora_actions
dart analyze lib/field/features/task_detail test/field/task_detail
# No issues found!
```

```powershell
openspec validate fix-edit-task-review --strict
# Change 'fix-edit-task-review' is valid

openspec validate --specs --strict
# 58 passed, 0 failed

openspec validate --all --strict
# 70 passed, 0 failed
```

### Not counted as passed

```powershell
cd pandora_server
$env:PANDORA_MYSQL_TEST='true'
.\mvnw.cmd -q -Dtest=TaskEditReviewMysqlTest test
# ERROR: ApplicationContext failed: MySQL Communications link failure.
# Local MySQL is reachable only inside WSL/Docker; Windows JDBC cannot connect.
# New MySQL tests compile, but were not executed locally.
```

```powershell
cd pandora_actions
flutter test test/field/task_detail/task_detail_page_test.dart test/field/task_detail/task_create_tags_test.dart
# Blocked: "Building with plugins requires symlink support. Please enable Developer Mode."
# Frontend tests were not executed locally.
```

## Visual and execution limitations

- 本 change 涉及任务详情状态提示与多标签状态呈现；本地没有运行 Flutter 测试，也没有生成截图或做真机视觉核验。
- 已有前端 CI 历史结果（PR #51 旧 head 的 Regression 41102552606）通过，但不能代表本轮新增的 pending/进行中提示与多标签改动已通过。
- 本轮没有在 CI 上执行新增前端/MySQL 用例；新增后端 MySQL 用例仅完成编译，未在可用测试库运行。
- 因此视觉行为、前端新增用例、MySQL 新增用例的结论是“代码/映射已更新，执行验证缺失”，不是“已验证通过”。

## Remaining `[ ]` test-plan gaps

以下仍为 test-plan 中明确标注的缺口，未在本轮伪造为通过：

- 写状态/来源越界、状态数据库约束、来源不落列。
- 创建持久化失败返回 `INTERNAL_ERROR`/HTTP 500；MySQL 写入后失败回滚。
- 内容并发成功分支、删除后编辑 `NOT_FOUND`、并发审计回滚/已提交动作保留。
- 双请求并发审核胜负与获胜决定保留。
- 已关闭标签的 403/404、移除、关系保持（待关闭标签增删已由 `toBeClosedTagWriteRejected` 覆盖）。
- 首标签驱动主体颜色、标签保存失败保留草稿、进入详情/不补发普通标记请求、初始标签失败不重复创建。
- 关联人同事务成功提交的显式断言、内容免审分支、标签编辑后关联人与 AI 报告不变；标签编辑后名称/详情/起止时间不变已有断言。

## Out-of-scope sidecar gaps

以下问题是既有 sidecar 中与本 change 规则无关的历史映射缺口，本轮只保留已发现的修正，不再全库扩张修改；后续独立跟进：

- `backend--task-user/test-plan.md` 的个人名单“普通员工无任务编辑权也能选择”场景引用了团队长用例，普通员工分支仍缺直接断言。
- `backend--task/test-plan.md` 的部分目标人员/概览历史映射仍混用服务层与 HTTP 断言；本轮已收窄已触及条目，未重审全部历史条目。
- 这些缺口不影响本 change 的 45 个 delta scenario 与四个受本次规则影响的 sidecar 段；review 范围应限于本 change 增改和受其规则影响的映射，不应要求全库重审。

## Archive prerequisites

- `openspec validate --all --strict` 归档前为 70/70；归档后为 69/69。
- `openspec/changes/add-task-close-review` 仍为独立的活跃 change（7/8），未由本 change 归档；其冲突 MODIFIED block 已同步为当前主规格完整块，归档仍应由该 change 维护者决定是否使用 `--skip-specs`。
- `openspec/changes/fix-task-create-tags` 的 tag-target MODIFIED block 已同步为当前主规格完整块并通过校验。
- 本 change 已归档；最终修正已本地提交（见当前分支 HEAD），未 push。

## Post-archive

- `openspec archive fix-edit-task-review --skip-specs -y` 成功，归档为 `openspec/changes/archive/2026-11-03-fix-edit-task-review`。
- 归档后 `openspec validate --all --strict`：69 passed / 0 failed（本 change 已移出活跃列表）。
- 最终独立 review（`review.md`）为 `VERDICT: APPROVE`，无 Blocking；唯一 non-blocking 是矩阵 Coverage note 引用的 `tagEditOnNoReviewCreatorStaysInProgress` 未列入矩阵 Test/check 行，记录为后续可追溯性小项，不改变本轮结论。
- 本轮收尾提交包含主规格、4 个 sidecar、测试、两个并行 delta MODIFIED block 同步、归档目录与本记录；最终修正已本地提交、未 push，origin 仍为 `cf6662b`。
