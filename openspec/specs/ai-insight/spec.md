# ai-insight Specification

## Purpose

AI 分析页面的客观数据、画像与建议呈现。报告自动生成、日志原文输入、模型 JSON 与失败约束统一引用 backend--ai-report。

## Requirements

### Requirement: 呈现客观数据
AI 分析页面 SHALL 呈现客观数据，其中 SHALL 包含任务的时间与状态、以及日志的记录情况。

> 需求材料提到「待办完成率」。任务状态与完成率分子统一引用 `task-management`：只有进行中终止为已关闭的任务计为完成，审核驳回记录为独立的已驳回状态。统计分母及日期窗口见 QUESTIONS.md Q-64，页面不另行定义计算公式。

#### Scenario: 客观数据呈现
- **WHEN** 用户进入 AI 分析页面
- **THEN** 页面以卡片或图表呈现任务的时间与状态、日志记录等客观数据

#### Scenario: 客观数据来自既有记录
- **WHEN** 呈现客观数据
- **THEN** 数据由系统中的任务与日志计算得出，不需要用户另行录入

### Requirement: 呈现用户画像与建议
AI 分析页面 SHALL 呈现用户画像、近期建议与职业规划建议。报告的生成、个人信息上下文、日期粒度和可见范围 SHALL 引用 `backend--ai-report`。

#### Scenario: 生成画像与建议
- **WHEN** 用户已积累日志内容并进入 AI 分析页面
- **THEN** 系统呈现该用户的画像，以及近期建议与职业规划建议

#### Scenario: 建议随近期数据调整
- **WHEN** 用户的近期日志或任务数据发生变化后再次查看
- **THEN** 分析结果反映变化后的数据，而不是固定不变
