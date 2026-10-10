## ADDED Requirements

### Requirement: 任务进度展示口径待定
任务 SHALL 保留进度展示位置，但计算口径仍待 QUESTIONS.md Q-61 确认。未确认时 SHALL 标明“统计口径待定”，不输出零值、虚构百分比、日志数量或其他未经确认的公式；SHALL NOT 新增任务进度存储列。

#### Scenario: 进度口径未确认
- **WHEN** 任务详情展示进度区域且尚无已确认算法
- **THEN** 显示口径待定状态，不生成进度数值
