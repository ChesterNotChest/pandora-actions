# Spec Delta

## MODIFIED Requirements

### Requirement: 任务的可见属性
任务 SHALL 具有名称、进度、详情、关联人、截止时间、紧急程度。关联人的记录与多对多约束 SHALL 引用 `backend--task-user`。

#### Scenario: 查看一个任务
- **WHEN** 用户查看任一任务
- **THEN** 可见其名称、进度、详情、关联人、截止时间与紧急程度

## REMOVED Requirements

### Requirement: 任务的关联人为多对多

**Reason**: 关联表规则已由 backend--task-user 承载，清退旧位置的重复定义，不改变任务自身规则。

**Migration**: 多对多约束及「一个任务多名关联人」场景迁至 backend--task-user；任务可见属性引用该规格。
