# frontend--admin-shell Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 管理端采用左侧导航加右侧工作区

#### Scenario: 布局

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::进入任一页面都是左导航、右工作区
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::八条业务路由都渲染在同一个外壳里
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::窄窗口可展开完整文字导航并释放工作区宽度
- Assertion scope: 侧栏在工作区左侧且两栏上下对齐，页面矩形落在工作区内；逐条业务路由都在同一外壳内渲染；720/800/1024/1440 宽度与 1.3/1.6 字级下，窄窗口不常驻侧栏而经入口展开完整文字导航，登出与明暗切换可到达，选择页面后导航收起且工作区宽度释放。

### Requirement: 导航按业务闭环组织

#### Scenario: 导航按闭环分组

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::每个分组对应一条业务闭环而不是页面类型
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::每组的展示名与条目名不重复（分组是闭环名，条目才是页面名）
- Assertion scope: 分组顺序固定、成员 id 固定、并集覆盖全部条目且无跨组重复；组名不与条目名同名。

### Requirement: 管理端导航提供目标管理入口

#### Scenario: 目标管理入口可达

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::目标管理入口可达
- Assertion scope: 逐组断言概览的目标管理、客户导入，组织与人事的人员管理、组织架构，系统与运行时的系统日志、任务历史。共六项，无首页、空组或归档入口，打开目标页且高亮。

#### Scenario: 不保留任务管理导航

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::不保留任务管理导航
- Assertion scope: 无任务管理分组、条目或占位，/tasks 显示未找到，部门归档只读查看不增加入口。

#### Scenario: 不扩大操作权限

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::不扩大操作权限
- Assertion scope: 模拟目标只读权限并直达和点击目标页，确认不能执行写操作，服务端拒绝时无成功提示或越权更新。

#### Scenario: 登录成功默认落点

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::登录成功默认落点
- Assertion scope: 分别完成登录、已准入直达 /login，最终均为 /goals，标题、面包屑和选中项为目标管理，返回无循环。以构建与请求探针断言无首页帧、导入计数或绿墙调用。

#### Scenario: 业务深链和准入

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::业务深链和准入
- Assertion scope: 恢复会话中隐藏工作区，未准入访问根或深链回登录。已准入刷新含查询串的人员、导入和目标归档链接，路径与参数不丢，归档高亮目标，未知路径仍未找到。

### Requirement: 管理端侧栏提供登出入口

#### Scenario: 桌面和窄屏均可见

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_logout_test.dart::桌面与窄屏侧栏底部都可见，且非管理员职位也显示
- Assertion scope: 1280×800 与 720×640 下侧栏内都有登出按钮、文字与图标，矩形落在侧栏内且位于身份行下方。

#### Scenario: 非管理员职位可见

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_logout_test.dart::桌面与窄屏侧栏底部都可见，且非管理员职位也显示
- Assertion scope: 团队长（非管理员）会话下入口可见且可点击，身份行显示真实职位。

#### Scenario: 确认退出

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_logout_test.dart::点击先确认；取消保持登录，确认调用注入的退出动作并回登录页
  - [X] pandora_actions/test/admin/shell/admin_logout_test.dart::确认后服务端撤销、清管理端本机会话并回登录页，员工端会话不变
- Assertion scope: 点击先弹确认且未调用退出；取消保持工作区；确认后调用撤销、清管理端存储、员工端存储保留并回登录页。

#### Scenario: 撤销未成功

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_logout_test.dart::撤销失败时保持登录并显示可重试提示，不宣称退出完成
  - [X] pandora_actions/test/admin/shell/admin_logout_test.dart::撤销结果无法确认（超时）时同样保持登录，不宣称退出完成
- Assertion scope: 撤销失败与超时（结果未知）两种情形下管理端存储仍在、工作区仍可见、登录页不出现，显示「退出未完成，请重试。」且按钮恢复为「登出」。

### Requirement: 管理端只读长文本可通过鼠标与键盘完整阅读

#### Scenario: 表格中的长姓名或电话号码

- Test/check:
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::长姓名与长电话号码可在浮层读到完整原值
  - [X] pandora_actions/test/admin/shell/admin_long_text_test.dart::超出列宽时保持列布局并显示省略号
  - [X] pandora_actions/test/admin/shell/admin_long_text_test.dart::悬停显示同一份完整原文
  - [X] pandora_actions/test/admin/shell/admin_long_text_test.dart::键盘 Tab 焦点到达时显示完整原文
  - [X] pandora_actions/test/admin/shell/admin_long_text_test.dart::电话号码逐字符一致：不丢区号与前导零
  - [ ] 覆盖缺口：真实人员表格用例只断言鼠标悬停读到完整电话，未断言表格内键盘焦点读全值（键盘路径只在组件级用例覆盖）。
- Assertion scope: 锚点保留完整原文并单行省略；浮层内容与原文全等（含区号与前导零）；悬停时列宽与相邻列矩形不变。

#### Scenario: 完整阅读浮层的长内容

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_long_text_test.dart::长内容可在浮层内滚动到末尾
  - [X] pandora_actions/test/admin/shell/admin_long_text_test.dart::浮层限制在工作区内且不覆盖当前焦点
  - [X] pandora_actions/test/admin/shell/admin_long_text_test.dart::键盘焦点（可注入节点）到达时显示并可 Escape 关闭
- Assertion scope: 浮层内文本与原文全等、可滚到末尾；浮层矩形落在工作区内且不与锚点重叠；Escape 可关闭。

### Requirement: 管理端仅允许当前在职管理员准入

#### Scenario: 非管理员以有效凭据登录

- Test/check:
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::准入被拒时不进入工作区且不持久化
  - [X] pandora_actions/test/admin/shell/admin_auth_adapter_test.dart::服务端 denied：职位名是管理员也不进入工作区
- Assertion scope: 服务端拒绝准入时登录结果为失败、未登录且不写本机会话；准入被拒的会话不渲染工作区或导航，只显示无资格说明。
- Coverage note: 控制器用例未直接断言登录页组件仍在；适配层用例断言不进入工作区。未真实提交非管理员凭据到后端。

#### Scenario: 职位变更不触发登录资格拒绝

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::服务端明确拒绝准入后清除管理端登录态并返回登录页
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::降级只清管理端键：员工端会话与存储保持不变
- Assertion scope: 工作区收到服务端准入拒绝后清除管理端会话并回到登录页，员工端会话与存储保持不变；普通业务 `403` 不触发该清理。
- Coverage note: 场景名保留旧锚点；实际断言按当前规格的“失权即清理 Web 会话”行为。

#### Scenario: 凭据错误仍被拒绝

- Test/check:
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::凭据错误时保持未登录并保留失败原因
- Assertion scope: 凭据错误后控制器保持未登录、主体为空，失败原因保留且不归因职位。
- Coverage note: 未直接断言界面停留在登录页并渲染统一文案；该 UI 断言仍为缺口。

#### Scenario: 未知账号、错误密码与停用账号同一失败

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::unknownWrongDisabled_showSameAuthFailure
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable
- Assertion scope: 未知账号、错误密码、停用账号三种状态均映射为未登录，展示同一条认证失败，文案不含职位、停用或不存在；后端 HTTP 对三种输入返回同一 `401`，不签发会话。
- Coverage note: 前端用例用同一失败构造模拟三种输入并检查文案/状态，未真实提交三次；后端 HTTP 用例覆盖真实三次提交。

#### Scenario: 登录开放不扩大业务权限

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::普通业务权限不足不触发退出管理端
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::无权限读取显示权限态，文案统一
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::普通 403 只记录失败，不登出也不清存储
- Assertion scope: 普通业务 `403` 只记录失败，不清管理端会话、不跳登录；页面显示统一无权限文案，不把业务拒绝解释为准入拒绝。

### Requirement: 管理端不提供任务管理入口、路由或页面


#### Scenario: 导航与页面不再提供任务管理

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 没有普通任务管理入口、普通任务页面或 `/tasks` 工作区路由；管理员仅可经组织归档树打开只读任务，普通任务列表、表单与写详情仍不可从 Web 打开

#### Scenario: 直接访问任务管理地址

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 显示工作区内的页面不存在状态，不显示任务内容，也不跳回目标管理冒充成功

#### Scenario: 手机端任务能力保留

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
- Assertion scope: 这些能力及其权限判定继续存在，不因 Web 任务管理移除而改变


- Coverage note: 本用例只确认 Web 路由隔离，不覆盖员工端任务、详情、日历的实际权限行为；E 的员工端回归另行验收，D 不修改员工端实现。
#### Scenario: 管理员归档树只读查阅任务

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::归档专用查询分页历史隔离且只允许真实管理员会话
- Assertion scope: 只读显示任务及其历史，不出现编辑、审核、验收、删除、关联、标签或负责人转交入口；该入口不是普通任务管理页面

#### Scenario: 非管理员不获得归档例外

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_routes_test.dart::归档任务只读例外与普通tasks路由隔离
  - [ ] pandora_actions/test/admin/shell/admin_nav_test.dart::归档任务只读不恢复任务导航
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::归档树只读任务
  - [ ] pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart::归档专用查询分页历史隔离且只允许真实管理员会话
- Assertion scope: 返回无权/归档只读说明，不显示任务正文或普通任务页面；归档任务例外仅适用于管理员

### Requirement: 管理端清退系统信息页面

#### Scenario: 访问旧地址

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::系统信息旧地址不再提供页面，系统日志仍保留
- Assertion scope: 业务路径不含 `/system`、forPath('/system') 为 null，访问显示找不到页面；系统日志路由仍在。

### Requirement: 仅管理员提供独立任务历史入口

#### Scenario: 管理员导航

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::六个条目包含客户导入与任务历史入口，顺序与路径固定
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::非管理员四项，管理员另含系统日志与任务历史共六项
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::恢复中禁用重复提交，权限失败清除敏感数据
  - [ ] 覆盖缺口：未以非管理员深链进入 `/task-history` 断言页面不显示历史数据；无权限断言来自注入的 forbidden 失败。
- Assertion scope: 导航含独立任务历史条目；仅管理员可见该入口与系统日志；权限失败显示无权限文案并清除敏感数据。

### Requirement: 工作区准备完成前隐藏左侧栏目

#### Scenario: 准备期间与完成后的栏目可见性

- Test/check:
  - [X] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::businessBuilderNotCalledBeforeReady
- Assertion scope: 准备完成前无 AdminNavRail、无导航项和业务内容；完成后导航与原目标人员页同时出现。

#### Scenario: 失败重试与未知深链

- Test/check:
  - [X] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::failureShowsRetryAndResumes
  - [X] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::unknownRouteHidesNavigationUntilReady
- Assertion scope: 失败时栏目隐藏而重试可操作；重试完成后显示栏目；未知深链准备期间同样无栏目，完成后显示未找到并保留路径。

### Requirement: 紧凑管理页面标题

#### Scenario: 标题区域压缩

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::工作区按视觉基线保留 44 横向边距并公布自身矩形
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::文字放大后工作区仍可用且无溢出异常
- Assertion scope: 内容上边距从旧基线压缩，保持工作区矩形约定及放大文字后的可用性。
- Coverage note: 外壳布局用例覆盖两种侧栏宽度，标题与下方内容另由截图复核。

### Requirement: 管理端品牌首字母大写

#### Scenario: 品牌字样展示

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::八条业务路由都渲染在同一个外壳里
- Assertion scope: 各业务路由实际构建的外壳均包含首字母大写的 Pandora 品牌文字。
- Coverage note: 本机脚本及截图作为交付验收辅助，不代替用户最终视觉审核。

## 缺口汇总

- 登出「结果无法确认」分支（超时/未知结果）未覆盖。
- 真实人员表格内未验证键盘焦点读全文。
- 凭据错误与三种登录失败缺界面级（停留登录页、不创建会话）断言。
- 职位变更未同时断言业务操作按新职位矩阵重新判定。
- 任务管理移除未逐路由断言绑定为空；`/task-history` 非管理员深链缺端到端断言。
- 手机端任务能力保留未断言接口与日历的职位权限判定未被改动。

### Requirement: 首次打开管理端自动显示管理员注册

#### Scenario: 待设置时自动显示

- Test/check:
  - [X] pandora_actions/test/admin/shell/single_admin_web_test.dart::pending administrator setup opens registration automatically
  - [X] pandora_actions/test/admin/shell/single_admin_web_test.dart::setup status failure retries to registration
  - [X] pandora_actions/test/admin/shell/single_admin_web_test.dart::setup status failure retries to login
- Assertion scope: 待设置时无需点击即显示注册页及登录名、姓名、密码、确认、邮箱、手机号、内部设置码字段，可返回既有登录；状态查询失败时显示错误与“重试”按钮。
- Coverage note: 状态接口以 `pending=true/false` 表达待设置/完成；HTTP 用例断言该字段的 true/false，未单独断言响应无其他字段。两条重试用例断言实际再次查询、无 Flutter 异常，且按新状态分别进入注册页或登录页。

#### Scenario: 注册表单提交

- Test/check:
  - [X] pandora_actions/test/admin/shell/single_admin_web_test.dart::registration validates retries and goes to login
- Assertion scope: 两次密码不一致时不发请求并提示；接口失败后显示错误、保留已输入用户名并允许直接重试；成功后回到登录；再次打开且状态完成时不再显示注册页。

### Requirement: 管理员在 Web 修改本人密码

#### Scenario: 管理员本人改密

- Test/check:
  - [X] pandora_actions/test/admin/shell/single_admin_web_test.dart::管理员本人改密
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::changeOwnPasswordRevokesAllSessions
- Assertion scope: 确认不一致不发送请求；匹配时调用本人改密接口，服务端拒绝时保留对话框并显示错误，成功后关闭对话框；真实 HTTP 流程确认旧会话撤销、旧密码被拒、新密码可登录；服务端本人改密撤销会话。
- Coverage note: 表单用例只断言改密对话框关闭，未断言界面返回登录页；真实会话与登录跳转仍待浏览器审阅。


### Requirement: 管理端侧栏常驻明暗切换

#### Scenario: 登出与明暗切换同行常驻

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::登出与明暗切换同行常驻
- Assertion scope: 测量 200 宽及常规侧栏两控件同行，切换位于右侧，命中区互不重叠，检查可见状态、提示、读屏名称和键盘激活。

#### Scenario: 切换明暗保留页面状态

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::切换明暗保留页面状态
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::切换明暗保留人员查询和合同草稿且不重读
- Assertion scope: 记录切换前后路由、会话和准入快照、人员筛选、页码、选择、已加载行、滚动位置和合同草稿。仅亮度改变，请求计数不变。

#### Scenario: 管理端没有风格切换

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::管理端没有风格切换
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::浅色导航与账户区保持参考图取色
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::浅色工作区使用平实中性色背景
- Assertion scope: 遍历侧栏与设置，仅有明暗切换。记录偏好读取键，无员工风格读取及 cartoon 控件。核对 adminLight 浅灰导航、黑色选中项、账户边框及白色工作面，深色沿用原角色。

#### Scenario: 加载、登录、准备和工作区主题连贯

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::加载、登录、准备和工作区主题连贯
- Assertion scope: 逐帧推进字体加载、登录、准备与工作区，验证相同亮度控制器、浅色 adminLight 与原深色的实际颜色和无额外局部主题覆盖。

#### Scenario: 已准入用户可见并可用

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::已准入用户可见并可用
- Assertion scope: 在职管理员准入后能操作切换，权限快照和受限操作集合不变。

### Requirement: 管理端全Web紧凑操作控件

#### Scenario: 全Web控件高度与视觉命中分离

- Test/check:
  - [ ] pandora_actions/test/core/ui/paper_components_test.dart::管理端密度下PaperButton与字段28且无cartoon
  - [ ] pandora_actions/test/core/ui/paper_components_test.dart::PaperIconButton视觉28命中44且默认保持旧行为
  - [ ] pandora_actions/test/core/ui/paper_density_test.dart::无PaperDensityScope时APP默认高度与label不变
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
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::大字组织弹窗可滚动
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::大字审计筛选与表格可滚动
- Assertion scope: 拟建断言系统字级放大后控件/行可自然增高，错误只在当前行展开，页面可滚动到达动作与完整文字；不裁切、不重叠、不把内容压回 28。

#### Scenario: 不使用全局缩放

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::管理端无整页缩放且现有视觉保持
- Assertion scope: 拟建断言全 Web 页面/工作区不存在整页 `Transform`、整页 `FittedBox` 或 browser zoom 式缩放；现有 logo 的局部品牌缩放不作为控件尺寸依据；紧凑尺寸来自共享密度 scope、dense 字段和局部布局。


### Requirement: 管理端页面标题基准

#### Scenario: 每页字号不超过本页实际标题

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_inline_edit_test.dart::人员页字号不超本页实际标题
  - [ ] pandora_actions/test/admin/organization/admin_organization_page_test.dart::组织页字号不超本页实际标题
  - [ ] pandora_actions/test/admin/audit/admin_audit_page_test.dart::审计页字号不超本页实际标题
  - [ ] pandora_actions/test/admin/goal/admin_goal_page_test.dart::目标页字号不超本页实际标题
  - [ ] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart::归档页字号不超本页实际标题
  - [ ] pandora_actions/test/admin/task_history/admin_task_history_page_test.dart::任务历史页字号不超本页实际标题
  - [ ] pandora_actions/test/core/auth/shared_login_page_test.dart::管理端登录字号不超现有标题
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::加载准备页字号不超现有正文层级
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::人员弹窗字号不超所在页面标题
- Assertion scope: 拟建逐页比较本页最大正文/控件文字与当前实际标题字号，断言不超过；工作区 36、登录现有 `headlineMedium`、加载/准备现有正文层级、弹窗不超过所在页面标题；不新增更大字号。

#### Scenario: 不通过调大标题规避

- Test/check:
  - [ ] pandora_actions/test/admin/shell/admin_shell_theme_test.dart::管理端页面标题字号保持基线
- Assertion scope: 拟建断言各页标题字号与本变更基线一致，未被调大；无标题页面未新增更大标题来容纳内容。

### Requirement: 管理端登录输入框一致

#### Scenario: 登录表单

- Test/check:
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::管理端共享登录布局
  - [X] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::登录与客户导入
- Assertion scope: 浅深色下账号和密码框等高，通过“显示密码”控件切换显隐并检查操作提示。

### Requirement: 管理端导航提供客户导入入口与直接路由授权

#### Scenario: 导入入口可达

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::导入入口可达
- Assertion scope: 点击概览组目标管理后的客户导入，核对 /customer-import、选中项和标题。

#### Scenario: 管理员直达与非管理员回登录

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::管理员直达与非管理员回登录
- Assertion scope: 管理员直达显示导入区，非管理员回登录且无导入和计数请求。

#### Scenario: 已准入会话的预览提交无权态

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_metrics_test.dart::已准入会话的预览提交无权态
  - [X] pandora_actions/test/admin/customers/customer_import_page_test.dart::预览提交FORBIDDEN清空草稿与匹配
- Assertion scope: 分别拒绝预览或提交，草稿、匹配、编辑、排除、摘要、数量和指标清空；只显示无权态且会话未退出。

#### Scenario: 管理端会话切换

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_metrics_test.dart::管理端会话切换
  - [X] pandora_actions/test/admin/customers/customer_import_page_test.dart::管理端会话切换清空草稿与迟到结果
- Assertion scope: 注入延迟计数、文件选择、预览及提交，换账号或退出准入后草稿、编辑、排除、匹配和指标均清空，迟到结果不回填。
