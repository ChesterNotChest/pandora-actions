# Spec Delta

## REMOVED Requirements

### Requirement: 任务与用户的关联为多对多

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--task-user；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 用户记录其职位、职称与个人信息

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--user、backend--user-department、backend--user-team；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 部门与团队的负责人

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--department、backend--team；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 团队与部门之间没有硬关联

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--team；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: AI 分析报告以用户加日期为粒度

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--ai-report；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。
