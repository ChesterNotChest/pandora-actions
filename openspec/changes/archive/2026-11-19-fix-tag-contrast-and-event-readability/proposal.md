# Proposal

## Why

首标签保留深色原色时，展开任务卡等位置仍沿用页面深墨文字，影响名称、日期、标签和图标阅读。事件纪条目透明描边无法隔开背景插画，任务列表置顶动作嵌在名称格中也挤占内容。

## What Changes

- 将首页紧凑预览已有的前景对比色算法提为公共主题能力，覆盖 APP 标签底色上的文字与必要图标，按独立胶囊的实际底色取色。
- 事件纪每条以当前主题卡面原色、70%不透明度增加衬底，保留编号及折叠/展开；dev 加一条四行示例。
- 任务列表置顶移到五列数据表左侧独立操作区。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `standard--frontend-visual-style`: 标签背景上的可读前景统一计算。
- `frontend--field-home-expanded`: 事件纪衬底与原有展开阅读。
- `frontend--field-task-overview`: 表格左侧独立置顶操作。

## Impact

仅 Flutter 主题与相关展示控件、定向测试，以及 dev 目标示例数据。复用现有标签、置顶与目标接口，不变更数据库结构或业务查询。
