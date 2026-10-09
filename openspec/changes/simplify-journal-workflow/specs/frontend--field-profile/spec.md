## REMOVED Requirements

### Requirement: 个人数据统计以日志条为口径
**Reason**: 日志条取消，活跃度及工作量暂时隐藏。
**Migration**: 使用暂时隐藏活跃度与工作量，不创造替代统计口径。

### Requirement: 统计随数据变化
**Reason**: 当前不再展示上述统计，不保留其刷新要求。
**Migration**: 个人信息展示和修改保留，统计恢复后另行确定来源与更新规则。

## ADDED Requirements

### Requirement: 暂时隐藏活跃度与工作量
“我的”页面 SHALL 暂时隐藏活跃度热力图和工作量，不用零值、旧值或新的算法模拟这些指标；SHALL NOT 改用日志数量、任务数量或完成率替代。个人信息、职称展示及原有个人信息修改入口 SHALL 保留。

#### Scenario: 隐藏统计
- **WHEN** 用户进入“我的”页面
- **THEN** 不呈现活跃度热力图或工作量，个人信息与修改入口仍按原要求提供
