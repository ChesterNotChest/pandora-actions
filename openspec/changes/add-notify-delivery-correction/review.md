# Plan Review

## Review Record

- Change: `add-notify-delivery-correction`
- Reviewer: independent fresh-context reviewer (read-only, code-explorer agent)，对照主规格与后端实现现状静态走审
- Reviewed plan: proposal.md、design.md、test-plan.md、tasks.md 与两份 specs/**/spec.md delta
- Invalidation scope: 任何 requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope 或 Coverage note 的语义变更；勾选未变更断言的复算、外部运行/日志变化不使本评审失效
- Scope limit: planning only. Implementation、任务完成、测试执行与归档就绪不在本评审范围

## Findings（初评 VERDICT: REVISE，修订后复验通过）

### Blocking（已修订）

- **B1**「排除事件操作者」与主规格「免审创建即时通过」（创建者收到通过通知）矛盾且无测试支撑 → delta R2 已改为按既有发布规则限定：评论类排除本次评论作者、新增关联排除操作者，请求/结果类不额外排除。
- **B2** 刷新失效条件未对候选身份为「事件发生时特定人员」的类型（TASK_ASSIGNED/历史 TASK_CONTENT_UPDATED）作例外，与 design D4 矛盾 → delta R2 补齐该两类的候选定义，delta R3 增加「历史候选身份保留」例外条款。

### Non-blocking（已采纳）

- N1 D5 补充 `reconcileAllViewRelations()` 不接入的理由（运维批量入口不表达单人权限事实变化，读前对账门按用户自愈）。
- N2 data-model delta 不再将 V51 硬编码为规范语义，改为「一次新增迁移（本变更落地为 V51）」。
- N3 test-plan 全部定位符路径前缀修正为 `pandora-actions/pandora_server/src/...`。
- N4 D4 明确刷新路径统一使用 `TargetAccess.canView`（覆盖任务/日志停用），避免与发布路径的 `TaskPermission.canView` 语义漂移。

### 复验结论

修订完全按评审建议落地并逐条自查：B1 修订后与主规格免审创建场景一致（不排除创建者）；B2 修订后 delta R2/R3 与 design D4、test-plan Coverage notes 三处口径一致；「历史通知不补发」「未读统计不排除已处理」「个人软删除」「请求按处理权限投递」四条主规格 requirement 与 delta 无矛盾；无 ADDED 重名；无范围越界（负责人顺延、组织模型改造被显式排除）。

## VERDICT: APPROVE
