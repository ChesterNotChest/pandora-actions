# Spec Delta

## REMOVED Requirements

### Requirement: 职称与职位名是两个不同的概念

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--user；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 职称由序列与层级两个维度确定

**Reason**: 需求方取消职业序列和阶梯层级结构，不再保留这些比较与排布要求。

**Migration**: 不迁入用户模块，不提供替代结构。

### Requirement: 职称网格

**Reason**: 需求方取消职业序列和阶梯层级结构，不再保留这些比较与排布要求。

**Migration**: 仅有效职称名称以平面集合保留在 backend--user，不保留层级网格。

### Requirement: 并列关系

**Reason**: 需求方取消职业序列和阶梯层级结构，不再保留这些比较与排布要求。

**Migration**: 不迁入用户模块，不提供替代结构。

### Requirement: 大小级关系

**Reason**: 需求方取消职业序列和阶梯层级结构，不再保留这些比较与排布要求。

**Migration**: 不迁入用户模块，不提供替代结构。

### Requirement: 职称的用途

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--user；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 职称只由管理员编辑

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--user（服务端限制）、personnel-management（页面入口）；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。
