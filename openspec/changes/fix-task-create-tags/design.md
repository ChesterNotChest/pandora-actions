# Design

## Context

当前 `POST /api/tasks` 的请求只有名称、详情、起止时间、关联人与全天标记；`TaskService.create` 也只写任务与关联人，标签只能在任务取得 id 后调用普通标记接口补写。日志侧已有一条成熟路径：`JournalWrite.initialTagIds` 由 `JournalWriter` 校验存在/启用、去重保序，并在同一事务内写日志与 `tag_target`。本次把同一语义接到任务创建，不修改既有标记接口、标签定义权限或数据库结构。

任务详情读取已通过 `TagProjection` 返回有序标签，任务首标签颜色也由该顺序决定；创建响应复用同一详情装配即可看到新标签。

## Goals / Non-Goals

**Goals:**

- 创建任务与初始标签一次请求、一个事务完成，失败不留半写任务。
- 复用日志初始标签的校验口径：只引用有效标签、去重保序、未选不写关系。
- 新建任务表单复用现有标签目录与多选交互，展示选中项并在失败时保留草稿。
- 契约由服务端派生后重新生成共享 Dart 客户端，不手改生成物。
- 既有编辑/重提、任务详情标签增删、标签管理权限保持不变。

**Non-Goals:**

- 不新增端点、标签表字段或数据库迁移。
- 不在创建页提供新建/改名/改色/删除标签定义。
- 不把初始标签扩展到编辑、重提或普通标记接口。
- 不修改周日历重叠实现/规格，也不修改 Q1 标签颜色选择器缺陷。

## Decisions

### D1. 在任务创建请求内增加 `initialTagIds`，不先建任务再补标记

`TaskCreateRequest` 增加可选 `List<Long> initialTagIds`。记录继续保留旧构造器重载，缺省时按 `null` 处理，保证既有 Java 调用与旧客户端兼容。服务端先校验标签，再落任务，最后按选中顺序写 `TagTarget(TASK, taskId, order)`；整个方法仍由既有 `@Transactional` 包住，任一步异常整体回滚。

标签校验使用新增的 `TagRepository.findEnabledByIdsForUpdate`：按 id 升序加悲观写锁后过滤 `disabled=false`，再按请求首次出现顺序组装。这样并发删除标签时，要么创建事务先完成、删除再失效关系，要么创建等在删除后看到停用而整体失败，不会留下指向已停用标签的有效关系。重复标识用 `LinkedHashSet` 去重；空/缺省直接返回空列表，不查库。

备选：创建成功后再调用 `PUT /api/targets/TASK/{id}/tags/{tagId}`。不采用——任务已经对外可见，第二步失败会留下无标签任务，重试还可能重复创建；而且需要多次请求才能表达顺序。

### D2. 标签校验失败使用既有 `VALIDATION_FAILED`

非法标识、标签不存在或已停用返回 `VALIDATION_FAILED`，字段为 `initialTagIds`，与日志初始标签一致。校验发生在任务写入前；即使数据库层在写关系时失败，事务也回滚任务与关联人。标签可读不等于可管理：不调用 `TagService` 的创始人校验，也不因提交初始标签而放宽任务创建权限。

审计沿用 `TASK_CREATE`，成功详情增加 `initialTagCount`；`AuditDetailPolicy` 只为该动作放行此键，避免未声明键导致事务回滚。

### D3. 前端把「初始标签选择」抽成共享组件

从 `JournalInitialTagsSection` 抽出无业务状态的多选组件 `InitialTagSelector`，由父级持有已选 `List<TagLabel>` 和错误文字。组件负责分页读取现有标签、展示已选名称/颜色、多选弹窗、移除、加载失败重试与提交中禁用；不负责创建或保存标签定义。日志区保留原有卡片 key、字段错误与提示文案，通过前缀参数维持既有测试 key；任务创建页使用 `task-create` 前缀。

`TaskDetailDraft` 增加默认空的 `initialTags`；`TaskDetailApiRepository.createTask` 将其映射为 `initialTagIds`。编辑与重提不读取、不发送该字段。创建页在现有表单中加入「标签」区，提交中禁用；目录读取失败只影响选择区，不阻断无标签创建。服务端字段错误 `initialTagIds` 映射到 `TaskDraftField.initialTags` 并展示在标签区。

备选：在创建页直接复用 `JournalInitialTagsSection` 和 `JournalEditorController`。不采用——会把日志草稿状态耦合进任务页，且无法表达任务字段错误。

### D4. 契约与生成物按现有链路更新

修改后端请求记录后运行 `pandora_server/scripts/export-openapi.sh` 导出 `pandora_server/openapi.json`，再运行 `scripts/generate-clients.sh` 同步到 `pandora_actions/openapi/openapi.json` 并重建 `lib/core/api/generated/`。不手改生成代码；如果生成环境不可用，保留源码与测试并如实记录。

### D5. 测试与证据分离

- 后端定向测试覆盖：成功保序、重复去重、空标签、未知/停用整体回滚、创建权限不放宽、审计失败回滚；SQLite 真实事务测试验证「任务已写入、标签关系失败」后两者都不留下，MySQL 集成测试补验真实关系、行锁与并发语义。
- 前端定向测试覆盖：入口/选中效果、只读标签目录、目录失败不阻断创建、提交中禁用、创建失败保留选择、API 请求体携带一次 `initialTagIds`、编辑不携带。
- `test-plan.md` 只记录场景到测试的映射；`verification.md` 单独记录实际命令、通过/失败数量和未执行原因，不把映射当作运行通过。
- 截图沿用现有 Flutter 测试截图机制，输出创建页选中标签前后的画面；环境不可用时记录具体错误。

## Risks / Trade-offs

- **抽取共享选择组件可能影响日志页** → 保留原 key、文案和错误展示，运行既有 `journal_initial_tags_test.dart` 与日志页面测试。
- **悲观锁增加创建事务持锁时间** → 只锁本次选中的少量标签且按 id 升序，避免死锁；标签目录读取仍无锁。
- **新增记录字段可能破坏既有构造调用** → 保留旧构造器重载，生成客户端由契约重建。
- **MySQL 测试可能因本机无数据库跳过** → 另跑服务层/控制器定向测试，并在 `verification.md` 明确未执行原因，不宣称通过。
- **截图环境可能缺少 Web/字体** → 使用 Widget 测试的离屏截图路径；失败时记录命令与错误原文。

## Migration Plan

无数据库迁移。部署顺序：服务端先发布（旧客户端省略字段仍可创建）→ 重新生成客户端并发布员工端。回滚只回退应用版本；已写入的 `tag_target` 关系仍可由既有标记接口读取/移除，不需要数据修复。

## Open Questions

无。标签选择范围、错误码、原子性与截图要求均已由现有日志实现和用户确认范围确定。
