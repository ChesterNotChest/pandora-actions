# frontend--field-ai Specification

## Purpose

员工端 AI 分析页面的客观数据呈现。画像、近期建议和职业规划建议由 backend--ai-analysis 的既有要求提供，报告及可见范围由 backend--ai-report 承载。

## Scope

- 规格类型：单页面。
- 对应对象：员工端 AI 分析页。
- 实现状态：规格已确认；当前 master 未实现业务页面。

## Requirements

### Requirement: 呈现客观数据
AI 分析页面 SHALL 呈现客观数据，其中 SHALL 包含任务的时间与状态、以及日志的记录情况。

> 需求材料提到「待办完成率」。任务没有独立于「已关闭」的完成态（见 `backend--task`），故「完成率」按**已关闭占比**计算。

#### Scenario: 客观数据呈现
- **WHEN** 用户进入 AI 分析页面
- **THEN** 页面以卡片或图表呈现任务的时间与状态、日志记录等客观数据

#### Scenario: 客观数据来自既有记录
- **WHEN** 呈现客观数据
- **THEN** 数据由系统中的任务与日志计算得出，不需要用户另行录入

## Related Specifications

- [画像与建议的生成、呈现要求](../backend--ai-analysis/spec.md)
- [报告与可见范围](../backend--ai-report/spec.md)
