# Proposal

## Why

用户确认手机端点击头像后没有出现选图界面。origin/dev@bb13a724 已有头像上传链路，但选图阶段无防重、无明确进行中状态，系统插件异常只显示通用失败，Android 15 及以下没有启用系统 Photo Picker。

## What Changes

- 保留可点击头像，提供明确的“修改头像”按钮并扩大可发现操作区域。
- Android 显式启用插件支持的系统 Photo Picker，旧系统采用插件兼容回退；不新增整库读取权限。
- 选图阶段即时反馈并防重，取消恢复可操作状态；区分权限拒绝、无可用选择器与插件不可用等失败。
- 阻止选图等待期间页面销毁或会话改变后的旧选择继续上传。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-profile`: 可发现的头像选图入口、选择阶段状态与可理解失败。

## Impact

Flutter 我的页、头像选择适配器、依赖声明、定向测试及截图。沿用已有 2 MiB PNG/JPEG 上传、认证接口和存储；无需后端、数据库或 OpenAPI 变更。
