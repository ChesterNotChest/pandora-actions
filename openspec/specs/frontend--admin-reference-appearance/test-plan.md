# frontend--admin-reference-appearance Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 管理端参考图视觉

#### Scenario: 浏览管理端

- Test/check:
  - [X] `pandora_actions/test/admin/shell/admin_shell_theme_test.dart::浅色导航与账户区保持参考图取色`
  - [X] `pandora_actions/test/admin/shell/admin_shell_theme_test.dart::浅色工作区保持参考图渐变`
  - [ ] `pandora_actions/test/admin/admin_reference_appearance_test.dart::浏览管理端`
- Assertion scope: 已有测试断言浅色导航、账户区取色及工作区渐变；计划检查各页面面板层级及数据、权限和交互。
- Coverage note: 跨页面视觉和业务操作的测试为计划项，尚未创建或确认。

#### Scenario: 展开日志

- Test/check:
  - [X] `pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::detailUsesThreeColumnsAtReferenceAndStacksAtLargeText`
  - [ ] `pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::展开日志复制脱敏内容`
- Assertion scope: 参考宽度前后快照并排；较窄宽度及放大字号时上下堆叠。计划检查元信息布局和复制内容脱敏。
- Coverage note: 元信息布局和复制脱敏的测试为计划项，尚未创建或确认。

#### Scenario: 查看运行环境

- Test/check:
  - [X] `pandora_actions/test/admin/shell/admin_routes_test.dart::系统信息旧地址不再提供页面，系统日志仍保留`
- Assertion scope: 旧系统信息路径不再绑定页面，访问时显示找不到页面，系统日志路由保留。

### Requirement: 日志日期筛选保持完整可读

#### Scenario: 日志日期与操作图标同屏显示

- Test/check:
  - [X] `pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::referencePageWidthKeepsSevenFiltersOnOneRow`
  - [X] `pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::compactDateClearAndCalendarActionsStayOperable`
  - [ ] `pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::窄屏日期完整可见且操作可用`
- Assertion scope: 参考宽度断言日期文字完整可见，清除和日历操作可用；计划验证窄屏同等行为。
- Coverage note: 窄屏下完整日期与两种操作的联合验证尚未确认。

### Requirement: 主题和尺寸变化保持可用

#### Scenario: 参考桌面尺寸

- Test/check:
  - [X] `pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::referencePageWidthKeepsSevenFiltersOnOneRow`
  - [X] `pandora_actions/test/admin/goal/admin_goal_responsive_test.dart::1600×900、100%：保持等高并排双列`
  - [ ] `pandora_actions/test/admin/admin_reference_appearance_test.dart::参考桌面尺寸`
- Assertion scope: 日志七个筛选字段同一行；目标配置和目标池在 1600×900 等高并排。计划核对参考图布局及十条配置与底部操作同时可见。
- Coverage note: 导航、标题、卡片、表格与参考图的完整比较，以及十条配置和底部操作同屏尚未确认。

#### Scenario: 主题或可用空间变化

- Test/check:
  - [X] `pandora_actions/test/admin/shell/admin_shell_theme_test.dart::深色导航、选中项与账户区使用深色角色且文字对比度达标`
  - [X] `pandora_actions/test/admin/shell/admin_shell_theme_test.dart::窄屏、常规与宽屏下浅深色均不溢出且账户区可见`
  - [X] `pandora_actions/test/admin/shell/admin_shell_theme_test.dart::极小窗口与大字号可通过双向滚动访问外壳`
  - [ ] `pandora_actions/test/admin/admin_reference_appearance_test.dart::主题或可用空间变化`
- Assertion scope: 深色导航部分对比度、不同窗口主题下外壳布局及极小窗口滚动；计划检查各业务页面的对比和操作可达性。
- Coverage note: 业务页面在不同缩放和主题下的完整可用性尚未确认。
