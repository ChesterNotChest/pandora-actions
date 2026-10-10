## REMOVED Requirements

### Requirement: 个人数据统计以日志条为口径
**Reason**: 日志条数据来源取消，但统计位置保留。
**Migration**: 展示活跃度与工作量，口径待Q-60确认。

## ADDED Requirements

### Requirement: 展示活跃度与工作量
「我的」页面 SHALL 保留活跃度贡献热力图与工作量展示。两项统计的计算口径 SHALL 以 QUESTIONS.md Q-60 的后续答复为准，SHALL NOT 自行采用未确认的计算公式或以虚构数值填充。

口径未确认前 SHALL 保留展示区域并明确显示“统计口径待定”，不生成虚构热力图或零值指标。

#### Scenario: 展示保留
- **WHEN** 审查「我的」页面设计
- **THEN** 仍有活跃度贡献热力图与工作量展示位置，计算口径等待 Q-60 答复

### Requirement: 统计随数据变化
个人统计 SHALL 反映当前数据，SHALL NOT 呈现过期数值。

#### Scenario: 统计数据更新
- **WHEN** 按最终确认的统计口径计算所需的数据发生变化后回到「我的」
- **THEN** 展示数值与当前数据一致
