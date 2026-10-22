## Why
用户要求以图标替代截止日期和任务详情的重复文字标签，删除不再有展示意义的创建人，并提供多个真实页面任务示例，以改善卡片流的阅读密度。

## What Changes
- 日期与详情使用现有 PaperGlyph 图标，保留 Tooltip 和无障碍名称。
- 删除创建人展示，保留关联人。
- 输出三项不同状态、不同内容长度的页面渲染示例。

## Capabilities
### Modified Capabilities
- `frontend--field-task-overview`: 简化移动端卡片字段标签。

## Impact
仅修改总表页面、既有页面测试和规格；不修改任务权限与后端数据结构。
