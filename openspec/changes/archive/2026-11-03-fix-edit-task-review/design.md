# Design

## Context

PR51 的实现已经存在：内容编辑、关联人整组替换、任务标签增删都通过同一入口按创建者当前职位重判；原样重放不触发；日志标签不经过任务重判。当前工作树（`fix-edit-task-review`，HEAD 含并发修复）已经修正了 `backend--task` 的“实现状态”描述，但主规格仍处于部分更新状态：

- `backend--task` 的“任务状态”已有编辑重判场景，但状态转换矩阵缺少“进行中 → 待审核（实际编辑）”行，“职位变化”场景仍写“关键内容变更”，且“一般编辑不得直接改写状态”容易被误读为编辑永不改变状态。
- `backend--task-user` 仍在两处要求关联人替换“不触发重新提交判定或改变任务状态”。
- `backend--tag-target` 仍要求标记写入“不改写……任务状态”，且未把待关闭任务明确纳入“不可修改标签”。
- `backend--task` 的“任务业务异常”表仍写“关键内容变更”和“一般编辑改写状态”，没有列编辑重判并发、待关闭/已关闭编辑类动作与标签写入冲突的 `STATE_CONFLICT`，与新的状态合同不自洽。
- `frontend--field-task-detail` 的写入端点需求已要求按服务端返回状态呈现，但“任务详情支持多标签且独立保存标记”仍写“多标签保存……任务内容与状态不变”，与任务标签重审直接冲突；同时缺少“进行中保存后返回待审核”和标签保存后状态更新的测试映射。
- 他人的 `add-task-close-review` 是 `spec-driven` change，仍为 7/8 且待用户截图审核；其 `backend--task` delta 目前也含有编辑重审内容。本 change 不修改它。

本设计只决定规格边界和测试计划，不实现代码，不直接更新主规格，不归档。

## Goals / Non-Goals

**Goals:**

- 用一个独立 anvil change 作为三条编辑路径的唯一规格记录。
- 用完整 delta 统一 `backend--task`、`backend--task-user`、`backend--tag-target`、`frontend--field-task-detail` 的合同，消除“状态必须不变”的跨规格矛盾。
- 明确实际编辑、原样重放、日志标签负路径、并发冲突回滚四个边界。
- 为现有测试建立真实映射，把尚未存在的测试明确标为 `[ ]`。

**Non-Goals:**

- 不修改 Java/Dart，不实现新逻辑。
- 不直接改 `openspec/specs/**`，不执行 sync 或 archive。
- 不修改 `openspec/changes/add-task-close-review/**`，不替该 change 决定归档范围。
- 不改变审核资格、标签定义权限、日志标签资格、任务状态集合或错误码族。
- 不把 `backend--tag` 的“标签定义独立”改成“任务标签也独立”：定义与赋值是两个层次，本次只改赋值侧。

## Decisions

### 1. 单一权威 change，四个 modified capabilities

本 change 拥有三条编辑路径的 delta；`backend--task` 只负责状态规则，`backend--task-user` 和 `backend--tag-target` 引用该规则而不复制判定实现，前端只负责按返回状态呈现。这样避免同一行为在多个 capability 各写一套条件。

### 2. “实际编辑”的判定口径

- 内容：名称、详情、起止时间或全天标记实际变化。
- 关联人：去重后的集合实际变化；顺序变化、重复项、原样重放不算编辑。
- 标签：任务标签的有效集合实际变化；添加已有效标签、移除未生效标签、标签已处于目标状态不算编辑。
- 只有 `IN_PROGRESS` 任务才可能因编辑进入 `PENDING_REVIEW`；`PENDING_REVIEW`、`REJECTED`、`TO_BE_CLOSED`、`CLOSED` 不因编辑被隐式重开，按各自合同保持或拒绝。
- 创建者当前职位需要审核才进入待审核；管理员/创始人保持进行中。

### 3. 原样重放与并发

- 原样重放按幂等成功处理，不写状态、不写完成时间、不产生审核副作用。
- 重判在写事务内读取当前任务状态，并区分两个交错点：状态或逻辑删除有效性在取得任务锁前已被另一事务改变时，按锁内当前状态判定（已删除返回 `NOT_FOUND`；仍存在但已不可编辑返回 `STATE_CONFLICT`；仍可编辑则重判）；状态在重判读取之后、条件更新之前被改变时，条件更新返回 0 行，整次编辑返回 `STATE_CONFLICT`，内容、关联、标签及同事务成功审计不得半写。逻辑删除不改写状态，不属于条件更新冲突。失败审计仍按 `backend--admin-audit-log` 的既有合同在业务回滚后独立追加，不能断言审计表完全无新增。
- 并发冲突沿用既有 `STATE_CONFLICT` 族，不新增错误码；本 change 同步修改 `backend--task` 的“任务业务异常”表，补锁内条件更新失败、待关闭/已关闭编辑类动作与标签冲突。逻辑删除不改写状态，删除先提交时编辑按既有合同返回 `NOT_FOUND`，不归入“条件更新失败”的 `STATE_CONFLICT`。

### 4. 标签的“任务/日志”分层

- 任务标签增删属于任务编辑，实际变化触发 `backend--task` 的重判。
- 日志标签增删只改变日志—标签关系，不改变任何任务状态，也不触发任务审核；日志标签的日期/编辑资格仍由 `backend--tag-target` 原合同约束。
- 任务创建时的 `initialTagIds` 仍按创建合同在同一事务内建立，不触发“编辑后重判”。

### 5. 旧场景处理

Delta 的每个 MODIFIED requirement 都复制当前主规格的完整 requirement block，保留全部原场景。唯一就地改写的是与新合同直接冲突的绝对表述：

- `backend--task-user` 的“状态保持/不改变任务状态”改写为“关系写入本身不改变内容；集合实际变化时按 `backend--task` 重判”。
- `backend--tag-target` 的“标记写入不改写任务状态”改写为“任务标签实际变化按 `backend--task` 重判；日志标签不改变任务状态”。
- `backend--task` 的“职位变化”把“关键内容变更”改为“实际编辑”，状态矩阵补“进行中编辑重判”行与“待关闭拒绝编辑类动作”行。
- `backend--task` 的“任务业务异常”把“关键内容变更”改为实际编辑，`STATE_CONFLICT` 补编辑重判并发、待关闭/已关闭编辑类动作与标签写入冲突；`FORBIDDEN`/`VALIDATION_FAILED` 补关联人、标签与初始标签触发。
- `frontend--field-task-detail` 的“多标签保存”把“任务内容与状态不变”改为“任务内容不变，状态按服务端返回呈现；实际标签变化可能进入待审核”。

除此之外不删除、不弱化原场景；新增场景只补原样重放、实际集合变化、并发回滚和日志负路径。

### 6. 与 `add-task-close-review` 的边界

本 change 不修改该目录，也不依赖它归档。两者都会修改 `backend--task` 的“任务状态”需求，存在 delta 交叠：

- 本 change 同步后，主规格以本 change 的完整 delta 为准。
- `add-task-close-review` 归档时必须使用 `--skip-specs`，或由其维护者移除整个已无独立变更的交叠 MODIFIED requirement，或基于最新主规格重新整理完整 requirement block；仅删除该 delta 中的编辑重审场景不足以消除覆盖风险，因为残留的完整 MODIFIED block 仍可能在后续同步时覆盖本 change 的矩阵与场景。
- 该风险记录在 proposal/design，不通过修改他人 change 来解决。

### 7. 非需求文本的同步处置

`backend--task-user` 的“边界与依赖”段落位于 MODIFIED requirement 之外，delta 无法覆盖它。当前主规格仍写“仅改变任务关联人不触发重新提交判定且保持原任务状态”；本 change 不直接改主规格，但官方 sync 后必须同步修订该段为“关联人集合实际变化按 `backend--task` 重判；原样重放不重判”。

同步后的精确检查：

```powershell
Select-String -Path openspec/specs/backend--task-user/spec.md -Pattern '仅改变任务关联人不触发|保持原任务状态'
```

预期不再命中该边界句；若命中，说明非需求文本未更新，任务不得标记完成。历史归档中的旧表述不算命中。

## Risks / Trade-offs

- **产品合同反转**：关联人和任务标签变化从“状态不变”改为“可能重审”，与旧主规格相反。本 change 按用户明确的 PR 既定行为执行，但必须在 review 中重点确认，避免把产品决策误写成实现细节。
- **两个活跃 change 同改一个 requirement**：OpenSpec 只检查文件存在，不阻止语义交叠；归档顺序和 `--skip-specs` 需要人工把关。
- **测试缺口**：任务标签的关系持久化/重放断言、免审标签与内容分支、前端“进行中 → 待审核”与多标签保存后的状态更新、内容/关联字段不变、并发成功审计回滚与失败审计独立追加、已提交状态动作保留尚无测试；标签增删/重放的任务状态与日志标签负路径已有测试。test-plan 以 `[ ]` 标出剩余缺口，不冒充已覆盖。
- **代码仍在演进**：另一 agent 刚提交并发修复；本 test-plan 以当前 HEAD 的测试名为准，代码继续变化时需重新核对 locator，任何 locator 变化都会使 review 失效。
- **错误表已在本 change 的 delta 中修改**：新增触发条件只复用既有错误码，不新增错误码族；实现阶段若发现需要新的错误码或触发条件，必须更新计划并重新 review，不能只靠 `任务状态` 场景承担错误族合同。
