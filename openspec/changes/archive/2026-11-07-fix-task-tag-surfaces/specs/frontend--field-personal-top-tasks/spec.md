# Spec Delta

## ADDED Requirements

### Requirement: 候选任务行整行使用首标签底色

个人十大任务选择列表中的每个候选任务行 SHALL 由最外层卡片承载该任务首个有效标签的 `AppColors.tagTint` 派生底色，SHALL NOT 只在复选框、状态标签或其它局部元素上着色。无有效标签时 SHALL 使用 `AppColors.tagTint(null)` 的中性回退。

#### Scenario: 候选行整行着色

- **WHEN** 个人十大任务选择列表渲染一条带有效首标签的候选任务
- **THEN** 该候选任务最外层卡片背景等于该标签的 `AppColors.tagTint` 派生色

#### Scenario: 候选行无标签回退

- **WHEN** 个人十大任务选择列表渲染一条没有有效标签的候选任务
- **THEN** 该候选任务最外层卡片背景等于 `AppColors.tagTint(null)`
