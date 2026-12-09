# Test Plan

<!-- Mapping only. New/changed tests are planned and remain unchecked until created and their assertions are reviewed. -->

## backend--employee-contract

### Requirement: 到期提醒按页面人员批量读取

#### Scenario: 提醒边界和批量范围

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::提醒窗口只覆盖 0 到 30 天
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::无固定期限返回null
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::提醒分类边界和批量范围
- Assertion scope: 纯函数已断言 30、1、0 返回天数，31、负一天和停用返回 null；拟建新增断言 `daysUntilExpiry(null, start, null, today)` 为 null。拟建数据库用例判断每个合法在职员工返回 EXPIRING/EXPIRED/NO_CONTRACT/NO_VALID_CONTRACT 或不产生条目，0/1/30 为 EXPIRING，31/负值不产生到期提示，并断言合同查询与人员集合查询各一次、结果只含本批合法 id。
- Coverage note: 现有 `reminders` 只断言 3 个到期项和 null，尚未覆盖新增分类与无固定期限；拟建用例未创建，不能记为已覆盖。

#### Scenario: 无合同与已到期明确分类

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderClassifierTest.java::无合同与已到期
- Assertion scope: 拟建断言零合同行返回 NO_CONTRACT 且无 contractId/days；无生效中/未生效合同但只有已过结束日的未停用合同返回 EXPIRED，最近结束合同 id 正确，days 为空。

#### Scenario: 仅停用历史与未来未生效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderClassifierTest.java::仅停用历史与未来未生效
- Assertion scope: 拟建断言只有已停用历史返回 NO_VALID_CONTRACT，只有未来未生效合同不返回条目；两者 daysRemaining 均为空，不把停用历史说成无合同。

#### Scenario: 已离职与未知人员不提示

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::提醒只含合法在职人员
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::提醒排除离职未知与非法id
- Assertion scope: 拟建在服务层构造 ENABLED、DISABLED、不存在和负 id，断言只有合法在职 id 产生条目；已离职、未知和非法 id 不返回合同编号、合同 id 或分类，不把 missing 伪造成已离职或无合同，也不泄露存在性。纯分类器只覆盖合同分类，不承担账号状态过滤。

#### Scenario: 多合同分类优先级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderClassifierTest.java::多合同优先级
- Assertion scope: 拟建断言生效中固定期限 0–30 天为 EXPIRING；生效中但超过 30 天或无固定期限不产生条目；生效中优先；无生效中但存在未生效时不返回已到期；无生效中/未生效且有未停用到期合同时返回 EXPIRED；仅有停用历史时返回 NO_VALID_CONTRACT。

## frontend--admin-personnel

### Requirement: 停用下载和列表到期提示

#### Scenario: 到期边界与停用刷新

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::停用到期合同后转为无有效合同
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::分类边界保留30、1、0与服务端天数
- Assertion scope: 拟建断言 30 显示“合同将在30天后到期”、1 显示“合同将在1天后到期”、0 显示“合同今天到期”；31 和负天数不显示到期提示；停用该合同后只消失“即将到期”，若没有其他未停用合同，行末转为“无有效合同”；若还有其他有效合同，则按其他合同事实显示或无需提示；历史仍可查。

#### Scenario: 下载按所选历史合同

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::选择历史合同改变上方展示；下载按所选执行
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::下载失败与失权不泄露OSS地址
- Assertion scope: 现有用例已断言选择历史行后 `selectedContractId` 改变、下载调用绑定所选 `contractId`、actionMessage 非空；拟建用例补充下载失败/失权时显示受控错误、不返回公开 OSS 地址或签名 URL，且切历史不改变左表状态。
- Coverage note: 现有 `[X]` 不覆盖下载失败、失权与 OSS 泄露断言，新增行为保持待办。

#### Scenario: 批量提醒失败与分页更新

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::提醒读取失败独立提示并可重试，人员表保持可用
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::分页、旧批、同批去重与失权更新
- Assertion scope: 拟建断言每批只请求一次且只带本批去重 id；失败独立提示不阻塞人员表；旧批成功/失败不覆盖新批；非管理员零请求；0/1/30 使用服务端分类和天数，31/负值不提示；停用或新增后对应行末事实失效。

#### Scenario: 无合同与已到期行末状态

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::无合同与已到期行末显示明确文字
- Assertion scope: 拟建断言 NO_CONTRACT 行末显示“无合同”，EXPIRED 行末显示“合同已到期”；两者都不显示“X天后到期”、剩余天数或虚构入口。

#### Scenario: 未生效、仅停用历史、无固定期限和已离职

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::未生效仅停用无固定期限与已离职行末
- Assertion scope: 拟建断言仅有停用历史显示“无有效合同”，未来未生效、无固定期限、生效中但不在 0–30 天窗口和已离职不占位；0、1、30 天的生效中仍显示到期，不被“生效中不占位”覆盖；已离职或未知人员不显示“无合同”，页面不按客户端日期推断或伪造分类。

#### Scenario: 加载与失败不伪称无合同

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::行末读取中与失败状态
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::加载和失败时行末不显示无合同
- Assertion scope: 拟建断言在途未查员工行末显示“合同信息读取中”，失败未查员工显示“合同信息读取失败”并可重试；两种状态都不出现“无合同”“无有效合同”“合同已到期”，人员表仍可用。

### Requirement: 人员右栏字段与合同新建保持稳定网格

#### Scenario: 资料读态与编辑态同网格

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::资料读态切编辑标签值同网格
- Assertion scope: 拟建断言点击“编辑资料”前后，姓名/身份证号/邮箱/电话标签的 x/y 或宽度不跳变，值列起点一致；输入态仍使用共享字段，保存/取消在上方；取消恢复服务器事实。

#### Scenario: 紧凑控件不压缩内容表

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::右栏控件高度28且历史表不压缩
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::合同表单控件高度28且历史表不压缩
- Assertion scope: 拟建断言右栏按钮/输入/选择视觉高度不超过 28，标签值仍对齐；人员表/合同历史表行高、列宽、分页和长文本阅读保持原行为，不因控件上限压扁或裁切。

#### Scenario: 800宽与两倍字级业务输入

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::800宽两倍字级资料输入错误只扩展当前行
- Assertion scope: 拟建断言 800 宽、2x 字级下编辑姓名、非法电话和超长邮箱，错误出现在对应值列下方；标签/值仍对齐，右栏可滚动到动作和错误，不出现整页重排、横向溢出或字段丢失；控件允许自然增高。

#### Scenario: 合同新建复用同一网格

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::合同新建标签值同网格且错误只扩展当前行
- Assertion scope: 拟建断言合同新建的编号、期限类型、日期标签和值使用与资料相同的标签列/值列；空编号、反向日期或无期限结束值的错误只扩展当前行，历史表仍可见，800 宽/2x 可滚动。

#### Scenario: 已提交合同只读且无编辑入口

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::已提交合同没有编辑入口与可写字段
- Assertion scope: 拟建断言 ready 合同详情无编辑按钮、无 `PaperTextField`/可写日期字段、无保存动作；只有新建草稿显示输入；下载/停用仍按原条件出现。

#### Scenario: 只读合同不产生写入请求

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::只读合同切换与窗口变化零写入
  - [ ] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::端到端：读取、下载、停用与提醒不产生编辑请求
- Assertion scope: 拟建断言打开/切换已提交合同、调整宽度或字级不调用 create/update/客户绑定；只有明确停用或新建动作产生对应写入。

## frontend--admin-home

### Requirement: 绿墙及范围展示尺寸

#### Scenario: 绿墙与范围在卡内展示

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::绿墙紧凑且无统计范围面板
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::绿墙16日格13标签不裁切
- Assertion scope: 拟建断言绿墙日格 16、标签字号 13 且显式行高 1.0；1x 下行槽不小于 16、标签不进入相邻格，2x 下行槽按文字行高增高或页面滚动；卡内留白、宽窄屏不溢出；卡面不存在“统计范围”标题、日期范围块或“最近X周”；请求仍携带起止业务日期且范围校验保留。

### Requirement: 首页全量紧凑且不全局缩放

#### Scenario: 首页全量缩小与标题字号上限

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::首页全量缩小且字号不超过本页标题
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::指标与绿墙AsyncRegion最小高度收紧
- Assertion scope: 拟建断言指标数字字号不超过 32，首页标题保持本页实际 36，卡片/绿墙其他文字不超过 36；卡片内边距、间距、绿墙日格与图例小于旧布局，五项真实数据仍显示；指标 `AsyncRegion.minHeight=32`、绿墙 128 或内容自然高，ready 态无额外空白，加载/失败/重试仍显示。

#### Scenario: 不无条件放大且全局不缩放

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::首页无纵向填充和FittedBox但保留横向Expanded
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::宽屏卡片仍按行等宽且不纵向撑满
- Assertion scope: 拟建断言标题行 `Expanded`、指标卡横向 `Expanded` 等宽布局保留；只不存在 `fillHeight` 的纵向 `Expanded`、绿墙 `FittedBox`/整页 `Transform`；宽屏额外空间不把卡片/绿墙纵向撑满，页面正常滚动，操作可达。

#### Scenario: 紧凑控件不压内容容器

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::首页操作控件28且指标卡绿墙不压扁
- Assertion scope: 拟建断言首页“重新读取指标”等操作控件视觉高度不超过 28、命中不缩小；指标卡、绿墙格、图例和文字不被同步压扁或裁切，大字可增高。

### Requirement: 绿墙使用连续八个月窗口且保留范围校验

#### Scenario: 八个月窗口起止

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_controller_test.dart::八个月窗口从当前月前7月1日到今天
  - [ ] pandora_actions/test/admin/home/admin_home_controller_test.dart::八个月窗口跨年正确
- Assertion scope: 拟建断言今天是 2026-09-01 时窗口为 2026-02-01 至 2026-09-01（213 天），不是 84 天；跨年按当前月前 7 个月 1 日计算，截至业务今天。

#### Scenario: 不造未来日期或计数

- Test/check:
  - [ ] pandora_actions/test/admin/home/journal_wall_test.dart::八个月按周对齐且未来只作非数据占位
- Assertion scope: 拟建断言按周对齐多出的未来日期 `isData=false`、不显示计数、不计入最大量/空窗口；最后真实数据日为今天。

#### Scenario: 八个月请求仍保留范围校验

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReaderBoundaryTest.java::八个月窗口合法且逆序拒绝
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::八个月请求仍带起止并保留覆盖校验
- Assertion scope: 拟建断言 8 个自然月 from/to 被接受，start>end 仍 400；适配器/页面继续拒绝越界、重复、负数、无交集/覆盖不足按实际交集呈现；不因删除卡面范围面板删除请求或数据校验。

#### Scenario: 卡面无统计范围但数据完整

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::卡面只有说明网格图例且数据完整
- Assertion scope: 拟建断言卡面不出现“统计范围”、日期范围块或“最近X周”，但读图说明、网格、图例、空窗口提示与真实日期格完整；请求窗口仍覆盖 8 个月。

## frontend--admin-shell

### Requirement: 管理端侧栏常驻明暗切换

#### Scenario: 登出与明暗切换同行常驻

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_logout_test.dart::登出与明暗切换同行且窄栏可用
- Assertion scope: 拟建断言登出按钮与明暗切换控件在同一 Row，登出 `PaperButton` 保留 `expand: true`，两者不启用 cartoon、视觉高度 28、命中至少 44，显示切换目标“夜间/白天”并有准确语义；200 宽侧栏下不重叠、不溢出，也不使用 Material `Switch`。

#### Scenario: 切换明暗保留页面状态

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::切换明暗保留人员筛选分页与合同草稿
- Assertion scope: 拟建断言切换后人员页筛选/分页、所选员工、合同草稿、路由和会话快照不变，只改变现有 adminLight/dark 主题模式；不产生业务请求。

#### Scenario: 管理端没有风格切换

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::管理端保留adminLight与深色且无风格开关
- Assertion scope: 拟建断言侧栏和设置入口没有办公/卡通风格切换；管理端不读取员工风格键，不出现新主题、`cartoon: true` 或平行组件；现有 adminLight/dark 颜色与导航/工作区视觉保持。

#### Scenario: 加载、登录、准备和工作区主题连贯

- Test/check:
  - [ ] pandora_actions/test/admin/loading/admin_app_font_theme_test.dart::字体加载登录准备工作区同一明暗源
- Assertion scope: 拟建断言字体加载、登录、准备门和工作区都由同一明暗 controller 驱动，使用现有 adminLight/dark 主题源，不出现中途闪回其他主题或第二套局部主题。

#### Scenario: 已准入用户可见并可用

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::窄侧栏已准入管理员可切换明暗且保留页面
- Assertion scope: 已准入管理员在窄侧栏看到并使用明暗切换，切换保留页面且不触发登出。

### Requirement: 管理端全Web紧凑操作控件

#### Scenario: 全Web控件高度与视觉命中分离

- Test/check:
  - [ ] pandora_actions/test/core/ui/paper_components_test.dart::管理端密度下PaperButton与字段28且无cartoon
  - [ ] pandora_actions/test/core/ui/paper_components_test.dart::PaperIconButton视觉28命中44且默认保持旧行为
  - [ ] pandora_actions/test/core/ui/paper_density_test.dart::无PaperDensityScope时APP默认高度与label不变
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::首页控件28
  - [ ] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::人员右栏控件28
  - [X] pandora_actions/test/admin/personnel/personnel_table_query_test.dart::表头筛选图标使用共享密度且命中足够
  - [X] pandora_actions/test/admin/organization/organization_dense_tabs_test.dart::默认目录层级树线箭头独立展开及删除回退
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::pagerAndDetailCloseUseDensityControls
  - [ ] pandora_actions/test/admin/goal/admin_goal_page_test.dart::目标页控件28
  - [ ] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart::归档页控件28
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::分页图标使用共享密度且命中足够
  - [ ] pandora_actions/test/core/auth/shared_login_page_test.dart::管理端登录控件28
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::加载与准备页控件28
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::人员弹窗按钮28
- Assertion scope: 拟建共享/逐页断言 `PaperButton` 常规视觉 28、autoHeight、命中 44、无 cartoon；字段 dense 视觉 28；`PaperIconButton` 显式视觉 28/命中 44，未传 `visualSize` 时保持旧行为；全 Web 按钮/输入/选择视觉不超过 28，logo 不放大。本次已覆盖审计翻页/页码、审计详情关闭、任务历史翻页、组织树展开/收起、人员表头筛选：视觉不超过 28、命中不少于 44。

#### Scenario: 迁移字段保留标签与语义

- Test/check:
  - [ ] pandora_actions/test/core/ui/paper_components_test.dart::dense不清除visible label与semanticLabel
  - [ ] pandora_actions/test/core/ui/paper_density_test.dart::PaperDensityScope只收紧密度不清label
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::组织弹窗字段保留label
  - [ ] pandora_actions/test/admin/task_history/admin_task_history_page_test.dart::任务历史筛选字段保留label
- Assertion scope: 拟建断言 scope/dense 只改变 isDense/高度，不移除 `labelText`、helper/error 或 semanticLabel；其他页迁移字段仍有可见标签与准确语义；仅 `PersonnelFieldGridRow` 外置标签时字段 label 为空但同语义 `semanticLabel` 存在，不出现标签消失或无名称输入。

#### Scenario: 表格与内容容器不压缩

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_responsive_test.dart::紧凑控件下人员表宽分页键盘保持
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::合同历史表行高滚动保持
  - [ ] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::组织树/表行高不压缩
  - [ ] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::审计表行高与筛选分页保持
  - [ ] pandora_actions/test/admin/goal/admin_goal_responsive_test.dart::目标表行高与拖拽保持
  - [ ] pandora_actions/test/admin/goal_archive/admin_goal_archive_responsive_test.dart::归档长文本与表格保持
- Assertion scope: 拟建断言各页表格/历史表/组织树/审计表/目标表列宽、行高、分页、筛选、键盘选择、滚动和长文本完整阅读保持原行为；控件高度上限不作用于表格/内容容器。

#### Scenario: 大字与局部扩展

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::大字字段错误局部扩展
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::大字首页可滚动控件自然增高
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::大字组织弹窗可滚动
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::大字审计筛选与表格可滚动
- Assertion scope: 拟建断言系统字级放大后控件/行可自然增高，错误只在当前行展开，页面可滚动到达动作与完整文字；不裁切、不重叠、不把内容压回 28。

#### Scenario: 不使用全局缩放

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::首页无Transform或整页缩放
  - [ ] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::管理端无整页缩放且现有视觉保持
- Assertion scope: 拟建断言全 Web 页面/工作区不存在整页 `Transform`、整页 `FittedBox` 或 browser zoom 式缩放；现有 logo 的局部品牌缩放不作为控件尺寸依据；紧凑尺寸来自共享密度 scope、dense 字段和局部布局。

### Requirement: 管理端页面标题基准

#### Scenario: 每页字号不超过本页实际标题

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::首页字号不超本页36标题
  - [ ] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::人员页字号不超本页实际标题
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::组织页字号不超本页实际标题
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::审计页字号不超本页实际标题
  - [ ] pandora_actions/test/admin/goal/admin_goal_page_test.dart::目标页字号不超本页实际标题
  - [ ] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart::归档页字号不超本页实际标题
  - [ ] pandora_actions/test/admin/task_history/admin_task_history_page_test.dart::任务历史页字号不超本页实际标题
  - [ ] pandora_actions/test/core/auth/shared_login_page_test.dart::管理端登录字号不超现有标题
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::加载准备页字号不超现有正文层级
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::人员弹窗字号不超所在页面标题
- Assertion scope: 拟建逐页比较本页最大正文/控件文字与当前实际标题字号，断言不超过；首页/外壳 36、登录现有 `headlineMedium`、加载/准备现有正文层级、弹窗不超过所在页面标题；不新增更大字号。

#### Scenario: 不通过调大标题规避

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::管理端页面标题字号保持基线
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::首页标题保持36
- Assertion scope: 拟建断言各页标题字号与本变更基线一致，未被调大；无标题页面未新增更大标题来容纳内容。
