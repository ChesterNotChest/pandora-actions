# 提案：修复管理端主题与响应式布局

## Why

管理端跟随深色主题时，固定浅色背景与主题文字混用，导致内容难以辨认。不同尺寸和缩放下也需要保证组件相对布局稳定、操作可达。

## What Changes

- 浅色桌面以 1600×900、浏览器 100% 的参考效果为基线；深色和浅色都保持前景与背景一致、内容清晰可读。
- 不同窗口、系统缩放、浏览器缩放和字号下，通过断点、重排和滚动保持组件、内容与操作可达，不以整体缩小页面代替布局适配。
- 永久移除管理端系统信息页面、导航入口和路由，保留系统日志。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--admin-shell`：管理端主题、导航及工作区的适配。
- `frontend--admin-reference-appearance`：参考图与缩放适配。
- `frontend--admin-system`：清退系统信息页面。
- `frontend--admin-operation-audit`：更新系统日志的导航关系。

## Impact

影响管理端 Web 主题、布局、导航、路由与测试；不调整员工端、后端业务接口或权限。
