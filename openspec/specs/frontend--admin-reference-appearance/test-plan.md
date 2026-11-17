# frontend--admin-reference-appearance Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 管理端参考图视觉

#### Scenario: 浏览管理端

- Test/check:
  - [X] `pandora_actions/test/admin/shell/admin_shell_theme_test.dart::浅色导航与账户区保持参考图取色`
  - [X] `pandora_actions/test/admin/shell/admin_shell_theme_test.dart::浅色工作区保持参考图渐变`
  - [X] `pandora_actions/test/admin/ui_audit/admin_pages_screenshot_test.dart::首页截图`
  - [X] `pandora_actions/test/admin/ui_audit/admin_pages_screenshot_test.dart::人员页截图`
  - [X] `pandora_actions/test/admin/ui_audit/admin_pages_screenshot_test.dart::组织页截图`
  - [X] `pandora_actions/test/admin/ui_audit/admin_pages_screenshot_test.dart::目标页截图`
  - [X] `pandora_actions/test/admin/ui_audit/admin_pages_screenshot_test.dart::目标归档页截图`
  - [X] `pandora_actions/test/admin/ui_audit/admin_pages_screenshot_test.dart::系统日志页截图（展开 JSON 树）`
- Assertion scope: 浅色导航/账户区取色与浅色工作区渐变符合参考图；六个管理端页面在 1600×900 真实渲染、无布局异常并输出截图。
- Coverage note: 截图用例只断言无布局异常与文件生成，没有像素基线或参考图逐项比对；各页真实数据、权限、筛选、分页、排序与返回由各页功能用例分别覆盖，没有单个跨页视觉+业务端到端用例。

#### Scenario: 展开日志

- Test/check:
  - [X] `pandora_actions/test/admin/audit/admin_audit_detail_test.dart::expandedDetailRendersBeforeAndAfterJsonTrees`
  - [X] `pandora_actions/test/admin/audit/admin_audit_detail_test.dart::copyProducesRedactedJsonSnapshotText`
  - [X] `pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::detailUsesThreeColumnsAtReferenceAndStacksAtLargeText`
- Assertion scope: 展开后显示操作前/后 JSON 树与业务时间；复制文本包含脱敏快照且不含 password/token/requestBody 等敏感字段；参考宽度快照并排，放大字号后纵向堆叠。

#### Scenario: 查看运行环境

- Test/check:
  - [X] `pandora_actions/test/admin/shell/admin_routes_test.dart::系统信息旧地址不再提供页面，系统日志仍保留`
- Assertion scope: 旧 /system 地址不再绑定页面，访问显示“找不到该页面”；系统日志路由仍保留。

### Requirement: 日志日期筛选保持完整可读

#### Scenario: 日志日期与操作图标同屏显示

- Test/check:
  - [X] `pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::referencePageWidthKeepsSevenFiltersOnOneRow`
  - [X] `pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::compactDateClearAndCalendarActionsStayOperable`
  - [X] `pandora_actions/test/admin/audit/admin_audit_page_test.dart::filtersShowFullDatesAndKeepExplicitApplyAt600`
  - [X] `pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::narrowLargeTextFilterWrapsThenScrollsOnlyWhenNeeded`
- Assertion scope: 参考宽度七个筛选字段同处一行，日期文字实际可见区容得下完整日期，清除与日历操作可点击；600 宽度日期文本仍完整；320/240 宽度筛选区重排或横向滚动后日期仍完整。
- Coverage note: 清除与日历操作在参考宽度被真实点击；最窄宽度只断言日期完整与字段存在，没有在同一窄屏用例中同时点击两种操作。

### Requirement: 主题和尺寸变化保持可用

#### Scenario: 参考桌面尺寸

- Test/check:
  - [X] `pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::referencePageWidthKeepsSevenFiltersOnOneRow`
  - [X] `pandora_actions/test/admin/goal/admin_goal_responsive_test.dart::1600×900、100%：保持等高并排双列`
  - [X] `pandora_actions/test/admin/goal/admin_goal_visual_audit_test.dart::1600x900 十项配置与底部操作同时可见`
  - [X] `pandora_actions/test/admin/goal/admin_goal_visual_audit_test.dart::1600x900 目标池十行与第十行归档操作不被底部遮挡`
  - [X] `pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::1600×900、100%：仍为并排主从布局，不出现整页滚动`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_responsive_test.dart::1600×900、100%：保持参考工具栏与宽屏表格`
- Assertion scope: 参考宽度日志七个筛选字段同一行；目标页双列等高，十条配置逐项可命中，第十项不被底部操作遮挡，保存动作可见可命中，撤销按钮存在并参与几何测量；组织页保持并排主从且无整页滚动；人员页保持参考工具栏与宽屏表格。
- Coverage note: 没有单个用例对首页、人员、组织、目标、归档或日志的导航、标题、卡片和表格做完整参考图像素比对。

#### Scenario: 主题或可用空间变化

- Test/check:
  - [X] `pandora_actions/test/admin/shell/admin_shell_theme_test.dart::深色导航、选中项与账户区使用深色角色且文字对比度达标`
  - [X] `pandora_actions/test/admin/shell/admin_shell_theme_test.dart::深色工作区渐变使用深色层级且固定外壳文字可读`
  - [X] `pandora_actions/test/admin/shell/admin_shell_theme_test.dart::窄屏、常规与宽屏下浅深色均不溢出且账户区可见`
  - [X] `pandora_actions/test/admin/shell/admin_shell_theme_test.dart::极小窗口与大字号可通过双向滚动访问外壳`
  - [X] `pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::narrowLargeTextFilterWrapsThenScrollsOnlyWhenNeeded`
  - [X] `pandora_actions/test/admin/goal/admin_goal_responsive_test.dart::800×600、2 倍字号：两列上下排列且关键动作可滚动到达`
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_responsive_test.dart::800×600、2 倍字号：搜索与筛选重排，不横向溢出`
  - [X] `pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::800×600、1.5 字号：身份与动作重排，整页滚动后详情动作可达`
- Assertion scope: 深色导航/选中项/账户区与工作区文字达到对比度要求；多窗口尺寸浅深色外壳不溢出、账户区可见；极小窗口双向滚动可达；日志、目标、人员、组织页在窄屏/大字号下重排或滚动，关键动作可达且无横向溢出。
- Coverage note: 深色与缩放/窄屏组合按外壳和页面分别覆盖，没有对每个业务页同时枚举深色+大字号+窄屏的全部组合。
