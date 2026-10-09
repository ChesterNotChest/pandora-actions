## REMOVED Requirements

### Requirement: 进度不由任务承载
**Reason**: 日志条进度来源取消，进度暂时隐藏。
**Migration**: 使用任务进度暂时停用，保留不增加进度字段的边界，清理日志条来源链接。

## ADDED Requirements

### Requirement: 任务进度暂时停用
任务进度 SHALL 暂时隐藏，不再根据日志条计算。系统 SHALL NOT 新增任务进度字段，SHALL NOT 以手填进度、任务关闭占比或其他新算法替代。既有任务状态、优先级和时间字段保持不变。

#### Scenario: 未定义新进度口径
- **WHEN** 日志条能力停用后查看任务
- **THEN** 不呈现或生成任务进度，但任务既有状态与时间仍可按原规则使用
