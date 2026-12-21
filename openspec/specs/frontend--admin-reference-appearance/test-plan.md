# frontend--admin-reference-appearance Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 管理端参考图视觉

#### Scenario: 浏览管理端

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::浏览管理端
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::十画面截图
- Assertion scope: 遍历六入口和目标归档，核对浅色侧栏、标题、层级面包屑和归档父级，窄屏抽屉可选择。用非样例数据检查人员筛选排序分页、归档返回及被拒操作。
- Coverage note: 十张图的间距、文字层次由人工复核。跨页用例抽查代表操作，其他页面行为由下列分项及各业务回归承接。

#### Scenario: 登录与客户导入

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::登录与客户导入
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::管理端共享登录布局
  - [X] pandora_actions/test/admin/customers/customer_import_page_test.dart::导入草稿视觉与预览失效
- Assertion scope: 桌面品牌与表单双栏，密码默认遮蔽且可切换显隐。四指标下方可选文件、预览、确认。测量固定表头、4 内边距、14 字号，匹配浅绿和普通行、X 提示及读屏无小字。修改类型、备注、排除后旧预览不可提交，冲突阻断，同一会话普通提交失败保留草稿，FORBIDDEN 清空两区并显示无权，退出或换账号丢弃旧数据，成功显示摘要并清空草稿。

#### Scenario: 人员及合同

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::人员及合同
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::授权人员编辑离职与重置密码
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::合同历史与附件操作
- Assertion scope: 验证双栏、关键词与状态请求、所选详情联动。切换资料与合同前后核对左表合同状态列与服务端将到期、已到期、无合同、无有效合同分类，无需提示时无标记，无权限时隐藏该列。分别编辑并保存、确认离职、重置他人密码，核对目标人员、写入和反馈。切换合同历史，打开新建、选择 PDF 并确认附件操作可达。

#### Scenario: 组织及部门归档

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::组织及部门归档
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::组织拖动及任命权限
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::部门归档只读历史
- Assertion scope: 验证组织树和用户池并排、搜索过滤、折叠、拖入和移回、任命与清空负责人后的请求和刷新。拒绝时不改变归属。归档可读任务及版本且无编辑、恢复、拖入或任命。

#### Scenario: 目标与归档

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::目标与归档
- Assertion scope: 测量双栏等高，执行选择、移出、拖动、撤销、保存并核对顺序。构造新草稿后进入只含归档项的列表，验证无编辑删除恢复，返回保留草稿和滚动，深链返回目标管理。

#### Scenario: 系统日志及任务历史

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::系统日志及任务历史
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::wallTotalsAre52WeekAndSeparateFromListTotal
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::取消不请求，默认不恢复关系，勾选项独立传递
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::恢复失败保留上下文，不显示成功，允许刷新重试
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::恢复后时间线及来源刷新
- Assertion scope: 实测六筛选和容量提示、翻页与 52 周统计接口总计/成功/失败，改变筛选页码不改统计。任务搜索翻页、等宽三列、窄屏分步、未选留白、选任务后不自动选版本且详情仍留白、显式选择后只读详情。验证恢复确认、取消零请求、默认两项关闭、失败保留和重试、成功新版本来源及时间线刷新。

#### Scenario: 展开日志

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::展开日志
- Assertion scope: 宽屏选择后左表右详情且无弹窗，检查更换记录、关闭、窄屏原位返回保留筛选与页码、元信息、前后快照与字段中文释义。复制只含脱敏内容，无密码、令牌或原始请求。

#### Scenario: 查看运行环境

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::系统信息旧地址不再提供页面，系统日志仍保留
- Assertion scope: 访问 /system 显示未找到且不提供系统信息，/audit 仍可用。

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
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::参考桌面尺寸
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::referencePageWidthKeepsAllFiltersAndButtonsOnOneRow
  - [X] pandora_actions/test/admin/goal/admin_goal_visual_audit_test.dart::1600x900 十项配置与底部操作同时可见
- Assertion scope: 1600×900 浅色 100% 下核对导航、标题、卡片和表格相对布局，六条件及自动容量提示同行，目标十槽及底部保存撤销可见可点击。
- Coverage note: 间距与视觉层级另对照 SVG 截图。

#### Scenario: 主题或可用空间变化

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::主题或可用空间变化
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::narrowLargeTextKeepsSingleRowAndScrollsToActions
  - [X] pandora_actions/test/admin/goal/admin_goal_responsive_test.dart::800×600、2 倍字号：两列上下排列且关键动作可滚动到达
- Assertion scope: 遍历开头矩阵检查两主题对比、无溢出和遮挡，窄屏登录重排、导航展开关闭、表格滚动、长文本及末行动作可达。
- Coverage note: 矩阵浏览器实际缩放及系统缩放由人工实机复核。
