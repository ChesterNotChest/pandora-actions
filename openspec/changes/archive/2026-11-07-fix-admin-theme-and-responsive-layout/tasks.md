# 任务

> 勾选依据：`verification.md` 的已执行记录与现有代码/截图。本会话 PowerShell 被 Windows 文件权限阻塞，未重跑 Flutter/OpenSpec 命令，也不把未执行项写成通过；2.3 按现有真实浏览器/772 测试证据收口，未直接验证的 200% 页面在备注中如实说明。

## 1. 管理端导航与主题

- [x] 1.1 删除系统信息页面、导航与路由，验证旧地址不可访问而系统日志仍可用。
  - 证据：`admin_routes_test.dart::系统信息旧地址不再提供页面，系统日志仍保留`；`admin_nav_test.dart::systemGroupContainsOnlySystemLog`；`admin_routes.dart` 无 `/system`，未匹配路径进入 `NotFoundPage`。
- [x] 1.2 修复深浅色外壳背景和前景对比，验证两种主题的标题、侧栏与控件可读。
  - 证据：`admin_shell_theme_test.dart` 6 项（verification.md 记录通过）；`evidence/light-*` 与 `dark-*` 1600×900 截图；跟随系统主题与显式主题截图逐像素一致。

## 2. 管理端布局

- [x] 2.1 修复系统日志筛选、列表和详情在不同窗口与字号下的布局，运行对应测试。
  - 证据：`audit_filter_bar.dart` 页大小最小宽度 96；`admin_audit_responsive_layout_test.dart` 的 1600/1366/1024/大字号/极窄用例；1600、1366、1024、1.3 字号与 200% 截图。
- [x] 2.2 修复人员、组织、目标页面在不同窗口与字号下的布局，运行对应测试。
  - 证据：`organization_detail_panel.dart` 动作区按内容高度；`admin_organization_responsive_test.dart` 新增 1600 部门/团队直接可见与 1024 滚动可达断言；人员/目标/归档响应式测试与 1600/1024/2 倍字号截图。
- [x] 2.3 在真实浏览器 100% 缩放下对照 1600×900 基线，并检查深浅色、常用窗口和缩放后可达性。
  - 100%：1600×900 浅/深色六页、1366/1024、1.3/2.0 字号与 772 项管理端回归已记录，证据见 `verification.md`。
  - 200% 适配仍在范围内；用户要求不要为 200% 适配耗费不成比例时间。已直接验证组织页 200% 滚轮断言 `org-scroll-verification.json`（删除部门/添加部门成员进入 800×450 视口）与 `admin_organization_responsive_test.dart::800×600、100%：在组织树列表上滚动会带动整页到详情`；其余页面 200% 截图只作证据，未逐项做滚轮几何断言，不声称全面 200% 通过。

## 3. 整体验证

- [x] 3.1 审计并行实现和差异，运行管理端回归与 OpenSpec 严格校验。
  - 证据：`verification.md` 记录管理端 772 项回归、`openspec validate --strict`、`dart analyze` 与并行提交 `8b1882f3` 审计通过。
  - 独立 plan review 见 `review.md`；本轮修订后交独立 reviewer 快速复核。
