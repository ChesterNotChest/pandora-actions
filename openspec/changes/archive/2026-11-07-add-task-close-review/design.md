# Decisions
- `IN_PROGRESS → TO_BE_CLOSED → CLOSED`；`IN_PROGRESS → TO_BE_CLOSED → IN_PROGRESS`。
- terminate 保留路径以兼容已有调用，但语义改为申请关闭；不保留直接完成旁路。
- review 根据当前状态决定目标，使用行锁和条件更新防止覆盖并发结果。
- 待关闭冻结内容和关联写入，避免审核对象变化；仅审核结果为 CLOSED 时写完成时间。
- CLOSED 仍为可见完成终态，逻辑删除继续使用独立标记，不将关闭自动等同于隐藏。
- 严格上级权限沿用，最高职位缺少审核人的问题记入 QUESTIONS，不自动批准。
