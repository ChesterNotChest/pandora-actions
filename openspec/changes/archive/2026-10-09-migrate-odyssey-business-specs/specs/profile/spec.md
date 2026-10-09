# Spec Delta

## ADDED Requirements

### Requirement: 展示活跃度与工作量
「我的」页面 SHALL 保留活跃度贡献热力图与工作量展示。两项统计的计算口径 SHALL 以 QUESTIONS.md Q-60 的后续答复为准，SHALL NOT 自行采用未确认的计算公式或以虚构数值填充。

#### Scenario: 展示保留
- **WHEN** 审查「我的」页面设计
- **THEN** 仍有活跃度贡献热力图与工作量展示位置，计算口径等待 Q-60 答复

## MODIFIED Requirements

### Requirement: 统计随数据变化
个人统计 SHALL 反映当前数据，SHALL NOT 呈现过期数值。

#### Scenario: 统计数据更新
- **WHEN** 按最终确认的统计口径计算所需的数据发生变化后回到「我的」
- **THEN** 展示数值与当前数据一致

## REMOVED Requirements

### Requirement: 个人数据统计以日志条为口径

**Reason**: 需求方取消该处理或计算依据，清退失效要求。

**Migration**: 无替代实体或处理；仍有效的页面呈现与未决计算口径保留。
