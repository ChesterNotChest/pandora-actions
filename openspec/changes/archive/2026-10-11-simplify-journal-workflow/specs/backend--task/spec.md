## ADDED Requirements

### Requirement: 任务进度以状态表达
任务 SHALL 保留进度展示位置，但 SHALL 直接以待审核、已驳回、进行中或已关闭表达进度，不换算为百分比。任务 SHALL NOT 新增进度存储列，也 SHALL NOT 使用日志数量、时间流逝或手动百分比生成进度。

#### Scenario: 进度按状态呈现
- **WHEN** 任务详情展示进度区域
- **THEN** 展示真实任务状态及其文字含义，不生成进度百分比
