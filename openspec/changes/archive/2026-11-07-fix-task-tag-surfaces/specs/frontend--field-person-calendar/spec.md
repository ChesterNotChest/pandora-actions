# Spec Delta

## ADDED Requirements

### Requirement: 人员详情紧凑日卡整卡使用首标签底色

人员详情日视图的紧凑任务卡 SHALL 与本人日视图使用同一任务外层背景规则：最外层卡片背景取该任务首个有效标签的 `AppColors.tagTint` 派生色，SHALL NOT 只染左侧色条或状态 chip。无有效标签时 SHALL 使用 `AppColors.tagTint(null)`。

#### Scenario: 紧凑日卡整卡着色

- **WHEN** 人员详情日视图渲染一条带有效首标签的紧凑任务卡
- **THEN** 最外层紧凑任务卡背景等于该标签的 `AppColors.tagTint` 派生色

#### Scenario: 紧凑日卡无标签回退

- **WHEN** 人员详情日视图渲染一条没有有效标签的紧凑任务卡
- **THEN** 最外层紧凑任务卡背景等于 `AppColors.tagTint(null)`

### Requirement: 人员详情月溢出任务行整行使用首标签底色

人员详情月视图点击 `+n` 打开的简单任务列表 SHALL 让每一行任务的最外层背景使用该任务首个有效标签的 `AppColors.tagTint` 派生色；头像圆点、状态文字或标签 chip SHALL NOT 代替整行背景。无有效标签时 SHALL 使用 `AppColors.tagTint(null)`。

#### Scenario: 溢出列表行整行着色

- **WHEN** 人员详情月 `+n` 列表渲染一条带有效首标签的任务
- **THEN** 该任务 `ListTile` 的整行背景等于该标签的 `AppColors.tagTint` 派生色

#### Scenario: 溢出列表行无标签回退

- **WHEN** 人员详情月 `+n` 列表渲染一条没有有效标签的任务
- **THEN** 该任务 `ListTile` 的整行背景等于 `AppColors.tagTint(null)`
