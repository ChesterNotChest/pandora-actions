## MODIFIED Requirements

### Requirement: 分析结果属于当前用户

分析结果 SHALL 归属于其对应的用户。其可见范围 SHALL 由权限矩阵判定，SHALL NOT 默认只有本人可见。

> 前一变更（`define-field-app-presentation`）曾把本条写成「SHALL NOT 在用户之间共享或相互可见」。那一条是**推断出来的**，需求材料并未如此陈述；而权限矩阵明确给出 AI 报告的「看」为「自己或下级」。故在此改正。

#### Scenario: 本人可见
- **WHEN** 用户查看分析结果
- **THEN** 能看到属于自己的分析结果

#### Scenario: 依矩阵放行
- **WHEN** 一名用户查看另一名用户的分析结果
- **THEN** 系统依权限矩阵判定，而不是一律拒绝
