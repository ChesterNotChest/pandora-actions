# Test Plan

所有未勾选行均待新增或复核。下列断言为实施目标，现有用例也要核实新版断言。路径相对仓库根，从 pandora_actions 执行 flutter test。截图补充视觉对照，不代替行为测试。

执行矩阵覆盖十幅画面，1600×1000、1600×900、1366×768、1284×800、1024×768、960×720、800×600，各取 1.0、1.3、1.5 倍文字与浅深色组合。800×600 追加 2.0 倍，200 宽侧栏单测。桌面同排与同屏按 1600×900、100% 缩放和 1.0 字号验收。浏览器另测 100% 和 125% 缩放。

## frontend--admin-home

### Requirement: 旧首页地址兼容

#### Scenario: 旧根地址与返回栈

- Test/check:
  - [X] pandora_actions/integration_test/admin_legacy_root_test.dart::旧根地址与返回栈
- Assertion scope: 从已知前页访问 /admins/，恢复准入后断言地址为 /admins/goals，只出现目标管理，首页构建与四计数、绿墙调用均为零。浏览器返回回到前页，无重复跳转。
- Coverage note: 浏览器集成测试待建。七项旧要求的删除由官方 verify 核查。

## frontend--admin-shell

### Requirement: 管理端侧栏常驻明暗切换

#### Scenario: 登出与明暗切换同行常驻

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::登出与明暗切换同行常驻
- Assertion scope: 测量 200 宽及常规侧栏两控件同行，切换位于右侧，命中区互不重叠，检查可见状态、提示、读屏名称和键盘激活。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 切换明暗保留页面状态

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::切换明暗保留页面状态
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::切换明暗保留人员查询和合同草稿且不重读
- Assertion scope: 记录切换前后路由、会话和准入快照、人员筛选、页码、选择、已加载行、滚动位置和合同草稿。仅亮度改变，请求计数不变。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 管理端没有风格切换

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::管理端没有风格切换
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::浅色导航与账户区保持参考图取色
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::浅色工作区使用平实中性色背景
- Assertion scope: 遍历侧栏与设置，仅有明暗切换。记录偏好读取键，无员工风格读取及 cartoon 控件。核对 adminLight 浅灰导航、黑色选中项、账户边框及白色工作面，深色沿用原角色。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 加载、登录、准备和工作区主题连贯

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::加载、登录、准备和工作区主题连贯
- Assertion scope: 逐帧推进字体加载、登录、准备与工作区，验证相同亮度控制器、浅色 adminLight 与原深色的实际颜色和无额外局部主题覆盖。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 已准入用户可见并可用

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::已准入用户可见并可用
- Assertion scope: 在职管理员准入后能操作切换，权限快照和受限操作集合不变。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

### Requirement: 管理端导航提供目标管理入口

#### Scenario: 目标管理入口可达

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::目标管理入口可达
- Assertion scope: 逐组断言概览的目标管理、客户导入，组织与人事的人员管理、组织架构，系统与运行时的系统日志、任务历史。共六项，无首页、空组或归档入口，打开目标页且高亮。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 不保留任务管理导航

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::不保留任务管理导航
- Assertion scope: 无任务管理分组、条目或占位，/tasks 显示未找到，部门归档只读查看不增加入口。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 不扩大操作权限

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::不扩大操作权限
- Assertion scope: 模拟目标只读权限并直达和点击目标页，确认不能执行写操作，服务端拒绝时无成功提示或越权更新。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 登录成功默认落点

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::登录成功默认落点
- Assertion scope: 分别完成登录、已准入直达 /login，最终均为 /goals，标题、面包屑和选中项为目标管理，返回无循环。以构建与请求探针断言无首页帧、导入计数或绿墙调用。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 业务深链和准入

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::业务深链和准入
- Assertion scope: 恢复会话中隐藏工作区，未准入访问根或深链回登录。已准入刷新含查询串的人员、导入和目标归档链接，路径与参数不丢，归档高亮目标，未知路径仍未找到。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

### Requirement: 管理端导航提供客户导入入口与直接路由授权

#### Scenario: 导入入口可达

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::导入入口可达
- Assertion scope: 点击概览组目标管理后的客户导入，核对 /customer-import、选中项和标题。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 管理员直达与非管理员回登录

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::管理员直达与非管理员回登录
- Assertion scope: 管理员直达显示导入区，非管理员回登录且无导入和计数请求。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 已准入会话的预览提交无权态

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_metrics_test.dart::已准入会话的预览提交无权态
  - [X] pandora_actions/test/admin/customers/customer_import_page_test.dart::预览提交FORBIDDEN清空草稿与匹配
- Assertion scope: 分别拒绝预览或提交，草稿、匹配、编辑、排除、摘要、数量和指标清空；只显示无权态且会话未退出。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 管理端会话切换

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_metrics_test.dart::管理端会话切换
  - [X] pandora_actions/test/admin/customers/customer_import_page_test.dart::管理端会话切换清空草稿与迟到结果
- Assertion scope: 注入延迟计数、文件选择、预览及提交，换账号或退出准入后草稿、编辑、排除、匹配和指标均清空，迟到结果不回填。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

## frontend--admin-customer-import

### Requirement: 导入工作区展示四项实时指标

#### Scenario: 真实计数与零值

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_metrics_test.dart::真实计数与零值
  - [X] pandora_actions/test/admin/customers/customer_import_live_test.dart::核对来源计数与归档口径
- Assertion scope: 未选文件即读取四个原计数接口，断言值与返回一致、真实零为 0、常规数字 ≤32、窄屏换行可读，无任务、效率、绿墙、客户查询。受控数据中同时放入离职用户、逻辑删除部门/团队/目标和未删除已归档目标，核对四项实数。
- Coverage note: 组件与受控环境联测均待建。仅模拟返回值不能证明后端过滤，需联测已有数据源并核查未新增统计表或持久化快照。

#### Scenario: 刷新不影响导入

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_metrics_test.dart::刷新不影响导入
- Assertion scope: 预览含备注、类型和排除的草稿，记录文件、滚动和请求。刷新只重读四项，刷新中有提示，显示本轮成功时间，文件、编辑、预览和位置不变，导入请求不增加；逆序完成旧请求不能回写。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 指标部分失败

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_metrics_test.dart::指标部分失败
- Assertion scope: 逐项模拟超时、拒绝和失败，验证无权与暂不可用分开，未改成零，其余计数可见且可选文件和预览。重试只读失败项，全失败无假时间。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 会话与导入拒绝

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_metrics_test.dart::会话与导入拒绝
- Assertion scope: 离页、退出、换账号后旧读数和迟到结果不可见。导入预览与提交分别返回 FORBIDDEN 后仅保留无权态，两区均清空，管理端会话仍在。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

### Requirement: 预览提交与创建/更新/跳过恢复

#### Scenario: 创建、更新、跳过摘要

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_page_test.dart::创建、更新、跳过摘要
- Assertion scope: 提交前检查当前预览中逐行结果、库内到期日和错误。以新客户、较新和较旧记录核对仅提交未排除客户行，提交成功显示真实创建、更新、跳过数与跳过原因，清空草稿。
- Coverage note: 计划补充页面断言，尚未确认。

#### Scenario: 冲突或失败保留

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_page_test.dart::冲突或失败保留
  - [X] pandora_actions/test/admin/customers/customer_import_live_test.dart::冲突批次无部分写入
- Assertion scope: 同名歧义、同键不同内容、预览目标变化时检查批次未部分写入。普通失败保留草稿、X 和错误，无部分成功。FORBIDDEN 清空两区；退出或换账号关闭旧页，迟到选择、预览、提交均不回显。
- Coverage note: 页面用例与受控环境联测待建，需比较提交前后数据，单凭页面提示无法确认原子性。

## frontend--client-entrypoints

### Requirement: 员工端登录表单下移并预留上方品牌区域

#### Scenario: 常规竖屏上方留白

- Test/check:
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::常规竖屏上方留白
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::classic登录仍保留上方连续留白
- Assertion scope: classic 常规竖屏键盘收起时检查卡片下移、连续留白且没有占位图片、框或文字。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 键盘与小屏适配

- Test/check:
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::键盘与小屏适配
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::双风格小屏大字键盘下字段错误和提交均可达
- Assertion scope: 两种员工风格用小屏、大字及键盘组合，验证品牌可收缩，滚动可操作账号、密码、错误提示与提交。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 新风格登录装饰与共享逻辑

- Test/check:
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::新风格登录装饰与共享逻辑
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::cheerful员工登录装饰与管理端隔离且失败关闭
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::管理端变体不套用员工端下移位置
- Assertion scope: 确认同一 SharedLoginPage 和表单实现，cheerful 员工端有原创装饰，管理端无装饰或下移留白。两端认证失败不调用成功回调。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 管理端共享登录布局

- Test/check:
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::管理端共享登录布局
- Assertion scope: 检查两端唯一表单与管理端双栏、浅色品牌及深色同布局，窄屏上下重排并滚动。大字两字段等高，通过键盘切换密码明文与遮蔽、错误和提交可达，连击只请求一次，认证或准入失败不进入工作区。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

## frontend--admin-reference-appearance

### Requirement: 管理端参考图视觉

#### Scenario: 浏览管理端

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::浏览管理端
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::十画面截图
- Assertion scope: 遍历六入口和目标归档，核对浅色侧栏、标题、层级面包屑和归档父级，窄屏抽屉可选择。用非样例数据检查人员筛选排序分页、归档返回及被拒操作。
- Coverage note: 新测试待建。十张图的间距、文字层次由人工复核。跨页用例抽查代表操作，其他页面行为由下列分项及各业务回归承接。

#### Scenario: 登录与客户导入

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::登录与客户导入
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::管理端共享登录布局
  - [X] pandora_actions/test/admin/customers/customer_import_page_test.dart::导入草稿视觉与预览失效
- Assertion scope: 桌面品牌与表单双栏，密码默认遮蔽且可切换显隐。四指标下方可选文件、预览、确认。测量固定表头、4 内边距、14 字号，匹配浅绿和普通行、X 提示及读屏无小字。修改类型、备注、排除后旧预览不可提交，冲突阻断，同一会话普通提交失败保留草稿，FORBIDDEN 清空两区并显示无权，退出或换账号丢弃旧数据，成功显示摘要并清空草稿。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 人员及合同

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::人员及合同
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::授权人员编辑离职与重置密码
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::合同历史与附件操作
- Assertion scope: 验证双栏、关键词与状态请求、所选详情联动。切换资料与合同前后核对左表合同状态列与服务端将到期、已到期、无合同、无有效合同分类，无需提示时无标记，无权限时隐藏该列。分别编辑并保存、确认离职、重置他人密码，核对目标人员、写入和反馈。切换合同历史，打开新建、选择 PDF 并确认附件操作可达。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 组织及部门归档

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::组织及部门归档
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::组织拖动及任命权限
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::部门归档只读历史
- Assertion scope: 验证组织树和用户池并排、搜索过滤、折叠、拖入和移回、任命与清空负责人后的请求和刷新。拒绝时不改变归属。归档可读任务及版本且无编辑、恢复、拖入或任命。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 目标与归档

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::目标与归档
- Assertion scope: 测量双栏等高，执行选择、移出、拖动、撤销、保存并核对顺序。构造新草稿后进入只含归档项的列表，验证无编辑删除恢复，返回保留草稿和滚动，深链返回目标管理。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 系统日志及任务历史

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::系统日志及任务历史
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::wallTotalsAre52WeekAndSeparateFromListTotal
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::取消不请求，默认不恢复关系，勾选项独立传递
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::恢复失败保留上下文，不显示成功，允许刷新重试
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::恢复后时间线及来源刷新
- Assertion scope: 实测六筛选和容量提示、翻页与 52 周统计接口总计/成功/失败，改变筛选页码不改统计。任务搜索翻页、等宽三列、窄屏分步、未选留白、选任务后不自动选版本且详情仍留白、显式选择后只读详情。验证恢复确认、取消零请求、默认两项关闭、失败保留和重试、成功新版本来源及时间线刷新。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 展开日志

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::展开日志
- Assertion scope: 宽屏选择后左表右详情且无弹窗，检查更换记录、关闭、窄屏原位返回保留筛选与页码、元信息、前后快照与字段中文释义。复制只含脱敏内容，无密码、令牌或原始请求。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 查看运行环境

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::系统信息旧地址不再提供页面，系统日志仍保留
- Assertion scope: 访问 /system 显示未找到且不提供系统信息，/audit 仍可用。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

### Requirement: 主题和尺寸变化保持可用

#### Scenario: 参考桌面尺寸

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::参考桌面尺寸
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::referencePageWidthKeepsAllFiltersAndButtonsOnOneRow
  - [X] pandora_actions/test/admin/goal/admin_goal_visual_audit_test.dart::1600x900 十项配置与底部操作同时可见
- Assertion scope: 1600×900 浅色 100% 下核对导航、标题、卡片和表格相对布局，六条件及自动容量提示同行，目标十槽及底部保存撤销可见可点击。
- Coverage note: 映射待复核，间距与视觉层级另对照 SVG 截图。

#### Scenario: 主题或可用空间变化

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::主题或可用空间变化
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::narrowLargeTextKeepsSingleRowAndScrollsToActions
  - [X] pandora_actions/test/admin/goal/admin_goal_responsive_test.dart::800×600、2 倍字号：两列上下排列且关键动作可滚动到达
- Assertion scope: 遍历开头矩阵检查两主题对比、无溢出和遮挡，窄屏登录重排、导航展开关闭、表格滚动、长文本及末行动作可达。
- Coverage note: 矩阵用例待建，浏览器实际缩放及系统缩放由人工实机复核。

## frontend--admin-organization

### Requirement: 组织分区底色标识

#### Scenario: 组织各分区可辨识

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::组织各分区可辨识
- Assertion scope: 浅色根区域和收起头部为浅中性底，用户池更深，深色仍分层。展开、收起、授权拖入后刷新，越权无成功写入。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

## frontend--admin-operation-audit

### Requirement: 系统日志页面提供最近52周操作结果热力图

#### Scenario: 52周网格与标签

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::renders52WeeksWithMonthAndWeekdayLabels
- Assertion scope: 检查热力图为 52 列×7 行、周一开始并含本周；显示月份标签与周一/三/五标签，未来日期不渲染格子
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 颜色分级与空/失败/混合

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::mapsSuccessFailureEmptyAndMixedCellStyles
- Assertion scope: 检查分别显示中性灰、绿色四级、红色四级、红/绿斜线混合；级别按当日计数相对最大值分四级，不把空日或失败日显示为绿色
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: tooltip 与读屏语义

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::tooltipAndSemanticsExposeCounts
- Assertion scope: 检查文案包含业务日期、成功数、失败数、总数和状态（无操作/成功/失败/好坏参半）；不把绿/红说成服务器存活或运行状态
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 宽屏布局与窄 Web 滚动

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::wideLayoutKeepsWallAndSummarySideBySide
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::narrowWebScrollsWallWithoutShrinkingCells
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::桌面首屏可见分页并向下滚动查看独立统计
- Assertion scope: 检查统计卡独立位于列表下方，首屏可见统计标题和分页，宽屏墙与汇总并排；窄 Web 墙横向滚动且格子不压缩、不换行，图例仍可读
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 汇总与列表总数分开

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::wallTotalsAre52WeekAndSeparateFromListTotal
- Assertion scope: 检查墙汇总仍标注“最近52周”总量，列表总数标注当前筛选范围；两者不混用，墙不随列表筛选/分页改变
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 日格不联动列表

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_stats_test.dart::dayCellDoesNotChangeListFilters
- Assertion scope: 检查不改变列表筛选/页码，不导航到新路由；日格仅用于展示与 tooltip/读屏（参考交互无日格点击）
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

### Requirement: 放大操作统计汇总卡

#### Scenario: 汇总卡扩大并对齐

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::汇总卡扩大并对齐
- Assertion scope: 测量统计卡右侧中性汇总区不小于现有宽高、顶部与墙对齐、标题和汇总字号保留放大档位，深色角色不变，窄屏堆叠无溢出且数字完整。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

### Requirement: 系统日志筛选与分页使用服务端结果

#### Scenario: 应用筛选与翻页

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::应用筛选与翻页
- Assertion scope: 合法输入后核对请求带相同条件、稳定顺序和连续页无重复遗漏。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 非法日期区间

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::非法日期区间
- Assertion scope: 单端、逆序和超过 31 日逐项验证原位提示和不发请求。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 重置筛选

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::重置筛选
- Assertion scope: 检查最近七个业务日、空关键词、全部选项、保持当前容量和请求第一页。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 按结果筛选

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::按结果筛选
- Assertion scope: 分别断言 success 省略、true、false，无 onlyFailed，保留其他条件从第一页读。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 切换每页条数

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::切换每页条数
- Assertion scope: 从零基页 3 容量 20 改为容量 50 请求页 1，沿用筛选，翻页仍为 50，last 截止。验证容量上下限 1 和 100。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

#### Scenario: 紧凑筛选保留应用语义

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::紧凑筛选保留应用语义
- Assertion scope: 宽屏同排，窄屏可访问全部条件，选择不立即查询，应用及重置可用。
- Coverage note: 映射待新增或按新合同复核，尚未确认断言。

### Requirement: 日志详情使用可理解的文字与差异标记

#### Scenario: 字段新增、删除和修改

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::字段新增、删除和修改
- Assertion scope: 比较前后快照中对象、数组与标量，核对增删标识、变化颜色和不变值，检查嵌套字段名以及空对象、空数组变化标记。
- Coverage note: 检查可比较的安全快照。

#### Scenario: 部分或缺失快照

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::truncationMarkersAreVisibleForBothSnapshots
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::triggerOperationShowsBadgeAndEmptyAfterState
- Assertion scope: 截断与缺失快照显示提示，无虚假增删。
- Coverage note: 使用截断和触发式动作夹具，两例均待补无虚假增删断言。

#### Scenario: 同页查看与切换日志

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::同页查看与切换日志
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::展开日志
- Assertion scope: 验证宽屏右侧独立滚动、切换记录更新和关闭前后列表滚动位置一致，无额外请求或详情弹窗。窄屏原位返回保留条件页码，筛选、翻页或失权时清除旧详情。
- Coverage note: 06 采集右侧打开状态，另测窄屏返回。

#### Scenario: 安全快照字段中文释义

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::安全快照字段中文释义
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::copyProducesRedactedJsonSnapshotText
- Assertion scope: 对照后端快照键集合，核对中文释义、嵌套、未知键、原值、空值与复制文本，字段释义不改变差异标记，不追加网络查询。
- Coverage note: 仅解释安全字段，不改变复制协议。

## standard--frontend-visual-style

### Requirement: 两端共用视觉语言并适应各自操作环境

#### Scenario: 同一操作跨页面出现

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::管理端跨页同类组件保持统一基线
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::同一操作跨页面出现
- Assertion scope: 在同一端和同一风格下，不同页面呈现同类按钮、输入框、标签或提示，核对其颜色角色、字重、轮廓、圆角和状态表现一致，不由页面各自选择一套外观，比较同一端同风格下两个页面的实际组件样式及焦点状态。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

#### Scenario: 管理端呈现业务表格

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::员工风格配置不改变管理端主题和布局
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::管理端跨页同类组件保持统一基线
- Assertion scope: 员工端启用 cheerful 后在桌面管理端展示人员列表或组织关系，核对管理端保持自身主题、桌面布局与操作密度，不出现员工端插画或导航。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

### Requirement: 浅色与深色主题使用同一组语义角色

#### Scenario: 系统切换深色

- Test/check:
  - [X] pandora_actions/test/core/ui/gesture_and_frame_test.dart::主题切换只更新视觉，不重置页面状态与滚动位置
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::系统切换深色
- Assertion scope: 无显式明暗偏好时，在未保存编辑和滚动后切换系统深色，核对页面采用暖炭底色、暖浅文字与深色粉彩角色，当前页面和编辑状态保留，不混入浅色背景块。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

#### Scenario: 两主题显示同一任务

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::两主题显示同一任务
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::两主题显示同一任务
- Assertion scope: 同一任务分别在浅色和深色主题显示，核对状态名称、映射角色与业务含义相同，采用各自主题的色值且文字均可读。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

### Requirement: 以温暖中性色和柔和粉彩建立色彩层级

#### Scenario: 页面整体观感

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::页面整体观感
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::员工端不受影响
- Assertion scope: 将员工端首页、列表与表单以及管理端目标、导入与登录并排检查，核对员工端浅色各自风格底色、管理端浅色白色工作面与工作区浅灰侧栏、两端深色原色板和文字清晰度，辅助色只区分信息，不压过正文。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

#### Scenario: 颜色不被推断成业务规则

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::颜色不被推断成业务规则
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::颜色不被推断成业务规则
- Assertion scope: 将参考图中的浅绿或珊瑚粉用于项目页面，核对不据此新增“已完成”“紧急”等语义；业务状态仍以已有规格和明确文字为准。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

### Requirement: 轮廓层级用于建立重点而不围住全部数据

#### Scenario: 重点与普通信息并存

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::重点与普通信息并存
- Assertion scope: 同一页面同时有主要操作、普通列表和辅助分隔线，核对主要操作的轮廓明确，普通数据区更轻，视觉重量能够区分层级。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

#### Scenario: 手绘图标位于列表中

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::手绘图标位于列表中
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::手绘图标位于列表中
- Assertion scope: 一行同时包含手绘图标与文本，核对图标保持手绘形态，文本及各行对齐规整，点击区域不随装饰轮廓变化。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

### Requirement: 图标采用同一系列的手绘轮廓语言

#### Scenario: 导航图标并排展示

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::导航图标并排展示
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::导航图标并排展示
- Assertion scope: 检查同一导航栏内的全部图标，核对其轮廓、填色和细节程度属于同一系列，且入口名称来自本项目导航规格。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

#### Scenario: 复用参考图风格

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::复用参考图风格
- Assertion scope: 核对应用素材清单与打包资源不包含参考 SVG 及已知裁片。
- Coverage note: 用例待建，组件测试不能证明绘制来源。人工比对源文件、图标轮廓和配色，排查直接裁切的角色、广告或图标。

### Requirement: 组件状态在轻松外观下仍清晰且一致

#### Scenario: 输入失败

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::输入失败
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::双风格小屏大字键盘下字段错误和提交均可达
- Assertion scope: 表单校验失败，核对有明确错误文字及字段定位，错误不只表现为边框变色，也不被装饰插画覆盖。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

#### Scenario: 管理端键盘操作

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::管理端键盘操作
- Assertion scope: 用户用键盘切换焦点至可操作控件，核对焦点位置清晰可见，自定义外观不取消焦点提示。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

### Requirement: 圆角与间距使用有限的统一档位

#### Scenario: 两端文字动作按钮采用胶囊外形

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::文字动作按钮按端使用统一轮廓
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::普通主题与显式详情按钮边界保持
- Assertion scope: 核对管理端两主题各类文字按钮为直角、无阴影、视觉高度 28、命中高度 44，员工端保留独立的办公与卡通外观。
- Coverage note: 管理端按钮断言待更新。员工端样例不能穷举全部交互与颜色角色，需结合员工端风格回归。

#### Scenario: 多个页面并排检查

- Test/check:
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::管理端跨页同类组件保持统一基线
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::多个页面并排检查
- Assertion scope: 对比多个页面的卡片、按钮与信息间距，核对同类组件采用相同档位，差异可由组件用途或信息密度解释。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

#### Scenario: 任务表格标签使用有界紧凑尺寸

- Test/check:
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::任务表格标签使用有界紧凑尺寸
- Assertion scope: 任务总表的任务名称单元格显示已有标签，核对标签胶囊字号为 `12sp`、行高为 `1.3`、水平内边距为 `6`、垂直内边距为 `1`、标签间距为 `4 / 2`，圆角仍为 `8`；该例外仅限本表标签，共享标签默认值、其他页面（含既有首页、日历局部例外）及非标签组件继续遵循原有档位。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

### Requirement: SVG-2 员工端浅色色板

#### Scenario: 无标签与已有标签

- Test/check:
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::无标签与已有标签
- Assertion scope: 员工端浅色页面显示任务，核对首标签 #C8E9BC 与 #FFDAA1 分别保持其准确原色，无有效标签显示浅灰，不按状态或序号猜测标签颜色。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

### Requirement: 共享紧凑卡通动作按钮

#### Scenario: 卡通主题自动覆盖全部文字动作按钮

- Test/check:
  - [X] pandora_actions/test/core/ui/cheerful_button_coverage_test.dart::卡通主题自动覆盖共享及全部原生文字按钮并保留图标按钮
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::卡通主题自动覆盖全部文字动作按钮
- Assertion scope: 在卡通主题浅深色下查看共享按钮、各类原生文字按钮、日志局部动作及带图标和文字的按钮，核对无须显式启用即采用统一卡通主次外观与紧凑尺寸，文字清晰且可点击；纯图标按钮外观不变。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

#### Scenario: 弹窗按钮继承主题且保持交互

- Test/check:
  - [X] pandora_actions/test/core/ui/cheerful_button_coverage_test.dart::弹窗原生按钮保留按压焦点禁用及既有危险底色
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::弹窗按钮继承主题且保持交互
- Assertion scope: 在卡通主题中打开含确认、取消及禁用动作的弹窗，并按压、取消按压或使用键盘激活动作，核对弹窗文字按钮采用同一外观，按下位移、焦点和禁用正确，取消按压不执行动作，危险或状态底色保留。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

#### Scenario: 普通主题与显式详情按钮边界保持

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::普通主题与显式详情按钮边界保持
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::普通主题与显式详情按钮边界保持
- Assertion scope: 核对管理端两主题各类文字按钮为直角、无阴影、视觉高度 28、命中高度 44，员工端保留独立的办公与卡通外观。
- Coverage note: 管理端按钮断言待更新。员工端样例不能穷举全部交互与颜色角色，需结合员工端风格回归。

#### Scenario: 两种员工主题共用紧凑外观

- Test/check:
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::两种员工主题共用紧凑外观
  - [X] pandora_actions/test/core/ui/paper_button_cartoon_test.dart::compact cartoon buttons share both employee themes
- Assertion scope: 分别在办公、卡通及其浅深色主题查看编辑与申请验收按钮，核对按钮均采用相同卡通轮廓和主次角色，常规尺寸紧凑，文字可读；按钮内部反馈不遮挡详情。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

#### Scenario: 按下焦点与提交状态保持真实交互

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::按下焦点与提交状态保持真实交互
  - [X] pandora_actions/test/core/ui/paper_button_cartoon_test.dart::cartoon button preserves press focus and async exclusion
- Assertion scope: 用户按下、取消按压、键盘激活或在异步提交期间重复点击动作，核对按下与释放有即时反馈、焦点可见，原动作只执行一次；提交结束或失败后正确恢复，禁用动作不执行。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

#### Scenario: 窄屏大字下按钮可操作

- Test/check:
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::窄屏大字下按钮可操作
  - [X] pandora_actions/test/core/ui/paper_button_cartoon_test.dart::long cartoon actions fit narrow large text
- Assertion scope: 在320逻辑像素宽度及1.5倍文字下查看长动作名称，核对按钮能够换行排列或增高，不横向溢出、不裁掉操作文字，保留至少48的点击区域。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

### Requirement: 管理员 Web 工业编辑视觉例外

#### Scenario: 管理端浅色外观

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::管理端浅色外观
- Assertion scope: 管理员 Web 以浅色主题打开登录或业务页面，核对使用白底与墨色的工业编辑层级，选中导航为黑底，主按钮为矩形，普通数据以细线分隔，常规操作控件视觉高度不超过 28，PaperIconButton 视觉 28、命中 44 或 48。正文和说明文字对比度至少 4.5:1，操作图形与焦点至少 3:1，禁用与加载状态明确且不接受重复操作。核对工作区直角外框和独立统计卡圆角、顶线、内部分隔、线性图标和重点标注。分别采样登录及各工作区最终合成颜色、测量普通字号几何及图标命中区，检查灰绿、灰蓝、陶红点缀与深色原色板，按 Tab 检验焦点并尝试重复提交。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。

#### Scenario: 管理端明暗轮廓一致

- Test/check:
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::管理端明暗轮廓一致
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::操作统计独立卡在加载、失败和重试成功时保留圆角
- Assertion scope: 两主题对照工作区卡、输入框、标签与按钮的直角，核对深色底色。管理端真实外壳下检查统计卡加载、失败及重试成功三态外框圆角和边线。
- Coverage note: 共享组件对照用例待新增。通过十画面明暗截图补查导航和业务局部轮廓、汇总卡圆角、图标与深色配色。

#### Scenario: 员工端不受影响

- Test/check:
  - [X] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::员工端不受影响
  - [X] pandora_actions/test/field/style/field_style_isolation_test.dart::员工风格配置不改变管理端主题和布局
- Assertion scope: 员工端显示相同类别的导航与按钮，核对继续遵循员工端既有视觉规范，不继承管理端例外，分别比较 classic、cheerful 两种亮度下导航、按钮和色板。
- Coverage note: 具名用例待建立。组件几何、颜色和交互用断言检查。对照十幅 SVG 逐图复核直角工作区外框、主分区深色顶线、内部浅色细分隔、线性图标与重点标注配色，并核对日志统计卡保留业务圆角。
