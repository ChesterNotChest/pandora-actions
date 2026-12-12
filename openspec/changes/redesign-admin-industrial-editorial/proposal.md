# Proposal

## Why
现有管理端的蓝色卡片视觉与新提供的工业编辑风参考图不同，需要统一重设计十个画面，同时延续已投入使用的业务能力。

## What Changes
- 更新登录、侧栏、首页、人员及合同、组织及部门归档、目标、目标归档、系统日志、任务历史的浅色视觉与布局。
- 延续真实数据、权限和交互，适配深色主题、窄窗口及缩放；截图中的示例数值和内容不作为数据源。
- 以一个 change 管理统一视觉和跨页面验收，实施分为基础框架与业务页面两个阶段。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--admin-reference-appearance`: 将管理端浅色参考视觉更新为工业编辑风，并覆盖十个参考画面。
- `standard--frontend-visual-style`: 为管理员 Web 端明确视觉例外，员工端沿用既有规范。

## Impact

影响 Flutter Web 管理端主题、登录、导航及各业务页面，现有接口和权限契约保持不变；通过公共视觉标准中的管理端例外消解冲突；员工端保持原有视觉规则。
