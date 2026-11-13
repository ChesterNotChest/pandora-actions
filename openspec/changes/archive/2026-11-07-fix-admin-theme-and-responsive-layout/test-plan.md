# Test Plan

## frontend--admin-shell

### Requirement: 管理端导航提供目标管理入口

#### Scenario: 目标管理入口可达

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::导航中可进入目标管理页
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::七条业务路由都渲染在同一个外壳里
- Assertion scope: `导航中可进入目标管理页` 断言存在 `admin-nav-goals`，标签为「目标管理」；点击后渲染目标页、目标项 selected、首页项不再 selected。`七条业务路由...` 的 route map 包含首页、人员、组织、目标、归档目标、系统日志六项，并逐项断言 `AdminNavRail`、`AdminWorkArea` 与该路由内容同时存在。
- Coverage note: 导航用例进入的是测试页面而非生产目标页；生产目标页入口不在本场景验证。归档返回由 `pandora_actions/test/admin/goal/admin_goal_archive_page_test.dart::进入归档页再返回：目标页未保存草稿保留` 覆盖。`七条业务路由...` 的用例名沿用旧文案，实际 map 是六项。

#### Scenario: 不保留任务管理导航

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::adminNav_hasNoTaskManagementEntryOrGroupCopy
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::任务管理入口与分组文案不再出现在导航中
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::tasksRouteAndPageBindingsRemoved
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::tasksDeepLinkShowsNotFound
- Assertion scope: 单元用例断言没有任何导航项 id/path/label/description 含任务；运营分组名称为「目标」，分组条目只有 goals，且不包含旧「目标与任务」。widget 用例断言无 `admin-nav-tasks`、无「任务管理」/「目标与任务」文案、「目标」仍在。路由用例断言 `/tasks` 不在 `businessPaths`、`capabilities` 或页面绑定中。深链用例断言 `/tasks` 显示「找不到该页面」，且不渲染首页或任务页面。
- Coverage note: 深链用例只排除了跳回首页/任务页，不排除其他重定向；没有单独的「不发生任何重定向」断言。

#### Scenario: 不扩大操作权限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::permissionsIdentityStateAndLogicalDeletion
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::部门老总只读：没有增改入口，也没有拖动把手与叉号
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::管理员可见全部写入入口
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::四个基础条目对五种已认证职位一致可见，系统日志仅管理员可见
- Assertion scope: 后端用例逐一遍历职位：所有职位都能读取同一目标与 creatorId；管理员/创始人可编辑；其他职位编辑、归档、停用、创建均返回 403，读取结果保持不变。前端部门老总用例即使 `canEdit` 被误报为 true，也不呈现新建、归档、编辑、选择、保存、撤销、拖动把手或移除按钮，且数据仍可见；管理员用例断言新建、归档、选择、保存、拖动把手、移出入口存在；未断言目标池编辑与撤销。导航用例断言五个已认证职位下基础条目均可见，系统日志入口仅管理员出现。
- Coverage note: `GoalMysqlTest` 是真实 MySQL 用例，映射已确认但本计划不声明其执行结果；前端用例验证的是展示层资格，不替代服务端授权。本 change 未新增真实 API 联调。

### Requirement: 管理端清退系统信息页面

#### Scenario: 访问旧地址

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::系统信息旧地址不再提供页面，系统日志仍保留
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::systemGroupContainsOnlySystemLog
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::每个分组对应一条业务闭环而不是页面类型
- Assertion scope: 路由用例断言 `/system` 不在 `businessPaths`、没有页面绑定、`/audit` 仍在；已准入时访问 `/system` 显示「找不到该页面」且无「系统信息」。导航 widget 用例断言无「系统信息」、系统日志入口存在且点击后选中；分组模型用例断言系统与运行时分组条目恰为 `['audit']`。
- Coverage note: 旧地址用例同时覆盖 `frontend--admin-reference-appearance` 的「查看运行环境」场景；没有单独的 system 页面组件测试。

## frontend--admin-reference-appearance

### Requirement: 管理端参考图视觉

#### Scenario: 浏览管理端

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::七条业务路由都渲染在同一个外壳里
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::显示五项真实数值，真实零显示 0
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员以列表看到人员、职位、电话、MBTI 与在职/已离职
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::按视口可见需求取下一页，末页由服务端 hasMore 显式给出后停止
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::搜索与状态筛选作为查询条件交给数据层，可清除
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口，详情只读
  - [X] pandora_actions/test/admin/organization/admin_organization_page_test.dart::部门下展示团队、负责人与成员关系
  - [X] pandora_actions/test/admin/organization/admin_organization_page_test.dart::筛选只影响呈现，清除后恢复
  - [X] pandora_actions/test/admin/organization/admin_organization_page_test.dart::员工身份没有任何维护入口
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::展示配置列区与标题为「目标池」的表格列区同时存在
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::目标池分页有明确末页并可继续加载
  - [X] pandora_actions/test/admin/goal/admin_goal_page_test.dart::按住把手拖动改变展示顺序（只改草稿，不立即保存）
  - [X] pandora_actions/test/admin/goal/admin_goal_archive_page_test.dart::进入归档页再返回：目标页未保存草稿保留
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::adminRouteShowsSystemLogListNotRuntimeFacts
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::pageSizeSelectorOffers20_50_100
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::nonAdminDeepLinkStillRendersServerDenied
- Assertion scope: 六条业务路由都在同一个导航+工作区外壳中渲染。首页四个计数真实值（含真实 0）与五个区域均 ready；人员列表显示字段/状态，分页按服务端 `hasMore` 停止，搜索关键词交给数据层并可清除（状态筛选控件未在该用例操作），非管理员无写入口且详情只读；组织树展示部门、团队、负责人、成员，筛选只影响呈现，员工仅验证无创建/编辑/删除部门与编辑团队名入口（成员增删/任命负责人未断言）；目标页两个列区与「目标池」标题同时存在，目标池可加载更多，拖动只改草稿不保存，归档页返回后目标页未保存草稿仍在；系统日志页显示筛选/记录且不复制运行环境读数，页大小 20/50/100 且切换后从第一页读取，非管理员深链显示服务端拒绝。
- Coverage note: 这些用例分散覆盖六个页面，没有单一用例同时验证全部 THEN；页面数据来自 fake repository，不是真实 API。首页用例名写「五项」，实际只断言四个数值与五个区域 ready；状态筛选用例名写「搜索与状态筛选」，测试体只操作搜索关键词。六页内容面板的统一蓝色/奶油色/白色层级未由这些功能测试断言，仅由 `verification.md` 的 1600×900 截图目视核对；状态筛选的数据层传递、员工成员增删/任命负责人入口的否定断言也未覆盖。真实浏览器截图与只读夹具的边界见 `verification.md`。

#### Scenario: 展开日志

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::expandedDetailRendersBeforeAndAfterJsonTrees
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::copyProducesRedactedJsonSnapshotText
  - [X] pandora_actions/test/admin/audit/admin_audit_detail_test.dart::truncationMarkersAreVisibleForBothSnapshots
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::detailUsesThreeColumnsAtReferenceAndStacksAtLargeText
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::detailStaysReadableAtNarrowLargeTextWithLongJsonKeys
- Assertion scope: 展开详情显示业务时间与 UTC 毫秒、before/after JSON 树与状态值，不显示 requestBody/responseBody/原始请求/字段差异/完整正文；复制只包含脱敏后的结构化文本，不包含 requestBody/responseBody/password/token；截断快照显示 before/after 截断提示。1284 宽度下 before/after 并排，1024/1.3 字号下堆叠；360/2.0 字号下长 JSON key 换行、复制入口可滚动到达。
- Coverage note: 浏览器证据只有系统日志列表页，没有展开详情的独立截图；本场景的断言来自 widget 测试，不把截图当作详情覆盖。

#### Scenario: 查看运行环境

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::系统信息旧地址不再提供页面，系统日志仍保留
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::systemGroupContainsOnlySystemLog
- Assertion scope: `/system` 不再有路由或页面绑定，已准入时显示「找不到该页面」且没有「系统信息」；系统日志入口仍存在并可打开。
- Coverage note: 与 `frontend--admin-shell` 的「访问旧地址」共用同一组用例；没有单独的运行环境读数组件测试。

### Requirement: 主题和尺寸变化保持可用

#### Scenario: 参考桌面尺寸

- Test/check:
  - [X] pandora_actions/test/admin/goal/admin_goal_visual_audit_test.dart::1600x900 十项配置与底部操作同时可见
  - [X] pandora_actions/test/admin/goal/admin_goal_visual_audit_test.dart::1600x900 目标池十行与第十行归档操作不被底部遮挡
  - [X] pandora_actions/test/admin/goal/admin_goal_responsive_test.dart::1600×900、100%：保持等高并排双列
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::referencePageWidthKeepsSevenFiltersOnOneRow
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::detailUsesThreeColumnsAtReferenceAndStacksAtLargeText
  - [X] pandora_actions/test/admin/personnel/admin_personnel_responsive_test.dart::1600×900、100%：保持参考工具栏与宽屏表格
  - [X] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::1600×900、100%：成员与团队完整可见，动作区固定在卡片底部
  - [X] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::1600×900、100%：团队详情成员完整可见，动作区贴近底部
  - [X] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::1600×900、100%：仍为并排主从布局，不出现整页滚动
  - [X] pandora_actions/test/admin/goal_archive/admin_goal_archive_responsive_test.dart::1600×900、100%：保持宽屏列头与右侧刷新入口
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::工作区按视觉基线保留 24 边距并公布自身矩形
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::浅色导航与账户区保持参考图取色
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::浅色工作区保持参考图渐变
- Assertion scope: 1600×900 目标页十项配置逐项可命中且第十项在保存动作上方，保存可命中（撤销仅测量位置，未断言可命中）；目标池十行与第十行归档操作不被底部遮挡；目标页两栏等高并排；系统日志 1284 内容宽七字段同一行、日期/清除/日历完整、字段宽度顺序与前两个间距固定；系统日志详情 before/after 并排；人员 1600 宽保留宽屏表格列头（姓名/电话号码/查看），搜索/状态筛选工具栏未断言；组织 1600 宽并排主从，3 名部门成员直接可见、团队详情 2 名成员直接可见、动作贴底；部门下属团队数量 2 未由测试断言，仅截图；归档 1600 宽保留列头与刷新入口；外壳工作区边距 48/78 与矩形公布；浅色导航/工作区取参考图色。
- Coverage note: 仓库中没有用户参考图文件，测试验证的是布局约束与关键几何，不是与参考图的像素级 diff；人员用例名写「参考工具栏」，实际只断言宽屏表格列头与查看入口，搜索/状态筛选工具栏未断言；组织部门下属团队数量 2 只来自截图；撤销仅测量位置，未断言可命中。浏览器 1600×900 截图见 `verification.md`。

#### Scenario: 主题或可用空间变化

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::深色导航、选中项与账户区使用深色角色且文字对比度达标
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::深色工作区渐变使用深色层级且固定外壳文字可读
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::窄屏、常规与宽屏下浅深色均不溢出且账户区可见
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::极小窗口与大字号可通过双向滚动访问外壳
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::窗口变窄仍保留左侧导航与可见文字标签
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::文字放大后工作区仍可用且无溢出异常
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::wideTableFallsBackToStackedCardsAtLargeText
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::1366ReferenceWidthKeepsPageSizeLabelReadable
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::narrowLargeTextFilterWrapsThenScrollsOnlyWhenNeeded
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::pagerStaysReachableAndOperableAtNarrowLargeText
  - [X] pandora_actions/test/admin/personnel/admin_personnel_responsive_test.dart::960×540、1.5 字号：整页可滚动，列表页脚与行内动作可达
  - [X] pandora_actions/test/admin/personnel/admin_personnel_responsive_test.dart::800×600、2 倍字号：搜索与筛选重排，不横向溢出
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::深色主题与放大文字下仍完整呈现列表
  - [X] pandora_actions/test/admin/organization/admin_organization_page_test.dart::文字放大后改为上下堆叠且不裁切控件
  - [X] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::800×600、1.5 字号：身份与动作重排，整页滚动后详情动作可达
  - [X] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::800×600、2 倍字号：空态也滚动而不是压扁溢出
  - [X] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::1024×768：上下主从布局中详情动作与成员滚动可达
  - [X] pandora_actions/test/admin/organization/admin_organization_responsive_test.dart::800×600、100%：在组织树列表上滚动会带动整页到详情
  - [X] pandora_actions/test/admin/goal/admin_goal_responsive_test.dart::800×600、2 倍字号：两列上下排列且关键动作可滚动到达
  - [X] pandora_actions/test/admin/goal_archive/admin_goal_archive_responsive_test.dart::800×600、2 倍字号：失败态可滚动，恢复入口可达
- Assertion scope: 深色导航/选中项/账户区/工作区渐变使用深色角色，选中文字与标记对比度达标；浅深色实际六组（720@1.0、720@1.3、959@1.0、960@1.0、1024@1.0、1366@1.0）不溢出、账户区与登出可见；320×240、2 倍字号启用双向滚动并确实可滚动。系统日志在 1.6 字号改为堆叠卡片，1366 宽页大小字段宽度 >= 90 且标签完整，320/240 极窄宽度按需横向滚动并保留完整日期，320/2.0 下翻页区可滚动可达；人员 960/1.5 整页滚动可达页脚与行内动作，800/2.0 搜索与状态筛选控件仍在且无布局异常，深色 1.3 字体仍完整；组织 1.6 字号上下堆叠，800/1.5、1024 与 800×600 树区域拖动到达详情动作，800/2.0 只覆盖空态滚动；目标 800/2.0 双列上下排列且关键动作可达；归档 800/2.0 失败态可滚动且重新读取可命中。
- Coverage note: 组织页 200% 缩放的浏览器滚轮断言在 `verification.md` 与 `evidence/org-scroll-verification.json`，不是本计划的 test/check；这里的 `800×600、100%：在组织树列表上滚动...` 是 widget 测试，覆盖的是 800×600 外层滚动。200% 适配仍在范围内，本计划只按现有真实浏览器/772 测试证据收口，不把未逐项复验的 200% 页面写成全面通过。组织 800/2.0 详情动作与其余宽度 1.3 字号未覆盖；真实 API 未联调。

## frontend--admin-operation-audit

### Requirement: 管理端提供只读系统日志入口

#### Scenario: 管理员打开系统日志

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::adminRouteShowsSystemLogListNotRuntimeFacts
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::systemGroupContainsOnlySystemLog
  - [X] pandora_actions/test/admin/audit/admin_audit_responsive_layout_test.dart::referencePageWidthKeepsSevenFiltersOnOneRow
- Assertion scope: 生产审计路由显示「系统日志」、起止日期/操作者/动作/目标类型筛选、操作者/动作/目标记录，且不出现运行平台、构建模式、渲染器、CanvasKit 或 debug。系统与运行时分组不出现「系统信息」，系统日志入口存在且点击后进入并选中。1284 内容宽下七个筛选字段同一行，日期完整，列表摘要与末页标签可见。
- Coverage note: 页面数据来自 fake audit repository，未连真实 API；七字段同行是 1284 内容宽（1600 视口扣外壳）的断言。

#### Scenario: 非管理员被拒绝

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::nonAdminDeepLinkStillRendersServerDenied
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::forbiddenClearsRowsTotalAndLoading
- Assertion scope: 创始人深链进入时导航不出现审计入口，页面显示拒绝标题/说明与返回入口；同一页面已有记录和总数加载成功后，下一次请求返回 `forbidden` 时清空记录、总数与加载态，移除筛选控件，只保留拒绝说明与返回入口。
- Coverage note: 403 由 fake repository 抛出，未连真实服务端；THEN 的「旧账号」分支未覆盖，用例只演示同一页面旧查询的清理，没有切换账号。

#### Scenario: 页面只读

- Test/check:
  - [X] pandora_actions/test/admin/audit/admin_audit_page_test.dart::systemLogPageHasNoEditDeleteClearOrExportActions
- Assertion scope: 页面所有 `PaperButton` 标签都落在筛选、重置、翻页、重试、返回、展开、收起、复制白名单内；不存在「导出」「清空」「编辑记录」「删除记录」。
- Coverage note: 只检查页面动作入口，不证明服务端对审计数据不可写；审计写入路径由后端合同另行约束。

#### Scenario: 仅 Web 管理端提供入口

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::四个基础条目对五种已认证职位一致可见，系统日志仅管理员可见
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::管理端路由不含员工端路径
- Assertion scope: 五种已认证职位下基础导航条目一致可见，系统日志仅管理员出现；管理端路由不含日历、日志、个人十大任务、AI、我的等员工端路径，业务路径 6 条且 capability 映射一一对应。
- Coverage note: 只检查 Web 管理端导航/路由；APP 不出现审计入口、员工端原日历与日志补写入口不变均未在本 plan 中由测试覆盖，不能据此声称两端已验证。

## frontend--admin-system

本 change 只含两条 REMOVED requirements，没有 Scenario；不虚构场景映射。移除由 `frontend--admin-shell` 的「访问旧地址」检查：`pandora_actions/test/admin/shell/admin_routes_test.dart::系统信息旧地址不再提供页面，系统日志仍保留` 断言 `/system` 不在 `businessPaths`、无页面绑定，旧地址显示未找到，系统日志保留。
