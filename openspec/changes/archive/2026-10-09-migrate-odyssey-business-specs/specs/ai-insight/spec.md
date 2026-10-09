# Spec Delta

## ADDED Requirements

### Requirement: 呈现用户画像与建议
AI 分析页面 SHALL 呈现用户画像、近期建议与职业规划建议。报告的生成、个人信息上下文、日期粒度和可见范围 SHALL 引用 `backend--ai-report`。

#### Scenario: 生成画像与建议
- **WHEN** 用户已积累日志内容并进入 AI 分析页面
- **THEN** 系统呈现该用户的画像，以及近期建议与职业规划建议

#### Scenario: 建议随近期数据调整
- **WHEN** 用户的近期日志或任务数据发生变化后再次查看
- **THEN** 分析结果反映变化后的数据，而不是固定不变

## REMOVED Requirements

### Requirement: 分析结果的可见范围由权限矩阵决定

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--ai-report；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 分析报告以「人 + 天」为粒度

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--ai-report；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 由日志与个人信息生成画像与建议

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--ai-report（生成和上下文）、ai-insight（页面呈现）；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 触发时机为日志变动之后

**Reason**: 后端报告生成合同归入报告表模块，旧混合规格清退其已吸收要求。

**Migration**: 迁至 backend--ai-report；问题状态仍见 QUESTIONS.md。

### Requirement: 模型输出为一次性 JSON，键为固定集合

**Reason**: 后端报告生成合同归入报告表模块，旧混合规格清退其已吸收要求。

**Migration**: 迁至 backend--ai-report；问题状态仍见 QUESTIONS.md。

### Requirement: 分析由外部大模型服务完成

**Reason**: 后端报告生成合同归入报告表模块，旧混合规格清退其已吸收要求。

**Migration**: 迁至 backend--ai-report；问题状态仍见 QUESTIONS.md。

### Requirement: 不降级，禁止旁路

**Reason**: 后端报告生成合同归入报告表模块，旧混合规格清退其已吸收要求。

**Migration**: 迁至 backend--ai-report；问题状态仍见 QUESTIONS.md。

### Requirement: 先完成日志条编辑，再进入分析

**Reason**: 需求方取消该处理或计算依据，清退失效要求。

**Migration**: 无替代实体或处理；仍有效的页面呈现与未决计算口径保留。

### Requirement: 由日志拆解出日志条

**Reason**: 需求方取消该处理或计算依据，清退失效要求。

**Migration**: 无替代实体或处理；仍有效的页面呈现与未决计算口径保留。

### Requirement: 拆解时自动提供上下文

**Reason**: 需求方取消该处理或计算依据，清退失效要求。

**Migration**: 无替代实体或处理；仍有效的页面呈现与未决计算口径保留。
