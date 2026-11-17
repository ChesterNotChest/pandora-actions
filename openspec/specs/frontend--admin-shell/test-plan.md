# frontend--admin-shell Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 管理端采用左侧导航加右侧工作区

#### Scenario: 布局

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::进入任一页面都是左导航、右工作区
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::七条业务路由都渲染在同一个外壳里
  - [X] pandora_actions/test/admin/shell/admin_shell_layout_test.dart::窗口变窄仍保留左侧导航与可见文字标签
- Assertion scope: 侧栏在工作区左侧且两栏上下对齐，页面矩形落在工作区内；逐条业务路由都在同一外壳内渲染；窄屏仍保留侧栏与文字标签。

### Requirement: 导航按业务闭环组织

#### Scenario: 导航按闭环分组

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::每个分组对应一条业务闭环而不是页面类型
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::每组的展示名与条目名不重复（分组是闭环名，条目才是页面名）
- Assertion scope: 分组顺序固定、成员 id 固定、并集覆盖全部条目且无跨组重复；组名不与条目名同名。

### Requirement: 管理端导航提供目标管理入口

#### Scenario: 目标管理入口可达

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::导航中可进入目标管理页
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::归档子路由的上下文归属目标管理
- Assertion scope: 点击目标管理后工作区渲染目标页、目标项选中而首页不选中；归档路由归属 goals 上下文。

#### Scenario: 不保留任务管理导航

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::adminNav_hasNoTaskManagementEntryOrGroupCopy
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::任务管理入口与分组文案不再出现在导航中
- Assertion scope: 条目集合不含 tasks 相关路径与「任务」文案，「目标与任务」分组消失，界面上无任务管理入口。

#### Scenario: 不扩大操作权限

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::外壳不提供任何业务动作
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::获准入的老总与队长也只得到页面上下文，外壳不代发业务动作
- Assertion scope: 部门老总与团队长会话下外壳不出现新建/编辑/删除/归档/重置密码/保存等业务动作。
- Coverage note: 只断言外壳不放行写动作；资源侧拒绝与页面无权限文案由人员与组织页面测试覆盖。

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

### Requirement: 管理端登录不按职位拦截

#### Scenario: 非管理员以有效凭据登录

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::employeeCanEnterAdminWorkspace
  - [X] pandora_actions/test/admin/shell/admin_auth_adapter_test.dart::服务端 granted 不因职位名是员工而被前端拦下（事实优先）
- Assertion scope: 员工职位会话进入工作区且显示真实职位，不出现「职位不足」文案，登录门不出现。

#### Scenario: 职位变更不触发登录资格拒绝

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::positionChangeDoesNotClearAdminSession
  - [ ] 覆盖缺口：未在同一用例断言「资源操作按新职位权限矩阵重新判定」，只断言会话不被清除。
- Assertion scope: 职位由团队长变为员工后工作区仍在、未清会话，身份行更新为新职位。

#### Scenario: 凭据错误仍被拒绝

- Test/check:
  - [X] pandora_actions/test/core/auth/auth_session_controller_test.dart::凭据错误时保持未登录并保留失败原因
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::unknownWrongDisabled_showSameAuthFailure
  - [ ] 覆盖缺口：没有界面级断言「停在登录页并渲染统一认证失败文案」。
- Assertion scope: 失败映射为未登录、未准入，主体为空，提示不含职位信息。

#### Scenario: 未知账号、错误密码与停用账号同一失败

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::unknownWrongDisabled_showSameAuthFailure
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::后端未连接时报告不可用而不是成功
  - [ ] 覆盖缺口：三种输入用同一失败构造模拟，未验证真实三次提交均不创建会话与界面停留。
- Assertion scope: 三种情形状态与文案去重后只有一种，不含「职位/停用/不存在」；后端不可用另行提示。

#### Scenario: 登录开放不扩大业务权限

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_admission_test.dart::普通业务权限不足不触发退出管理端
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::普通业务权限不足不上报外壳，避免误退出管理端
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::无权限读取显示权限态，文案统一
- Assertion scope: 业务 403 不被当成准入拒绝（不上报、不退登录），页面显示统一无权限文案。
- Coverage note: 未覆盖服务端拒绝写操作后的具体提示。

### Requirement: 管理端不提供任务管理入口、路由或页面

#### Scenario: 导航与页面不再提供任务管理

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::tasksRouteAndPageBindingsRemoved
  - [X] pandora_actions/test/admin/shell/admin_page_bindings_test.dart::tasksRouteAndPageBindingsRemoved
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::任务管理入口与分组文案不再出现在导航中
  - [ ] 覆盖缺口：未逐一断言任务列表/表单/详情路由绑定为空，只由业务路径集合与 forPath 返回 null 推导。
- Assertion scope: 业务路径不含 `/tasks`、能力表无该键、生产与未绑定绑定都返回 null。

#### Scenario: 直接访问任务管理地址

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::tasksDeepLinkShowsNotFound
- Assertion scope: 深链 `/tasks` 时外壳仍在并显示找不到页面，不渲染首页或任务页。

#### Scenario: 手机端任务能力保留

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_page_test.dart::新建任务页提交生成真实领域草稿并回到详情回调
  - [X] pandora_actions/test/field/navigation/field_page_router_test.dart::任务详情命中详情页并带出 taskId
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::打开视图页面呈现月视图：月份标题 + 星期表头 + 整月七列网格
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::服务端日期交集与按需分页：日粒度归一、offset 非对齐、total/last 判末页
  - [ ] 覆盖缺口：未断言员工端任务接口与日历的职位权限判定在移除 Web 任务管理后保持不变。
- Assertion scope: 员工端仍能新建任务、详情按 id 命中、日历月视图与共享日历接口分页契约照旧。

### Requirement: 管理端清退系统信息页面

#### Scenario: 访问旧地址

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_routes_test.dart::系统信息旧地址不再提供页面，系统日志仍保留
- Assertion scope: 业务路径不含 `/system`、forPath('/system') 为 null，访问显示找不到页面；系统日志路由仍在。

### Requirement: 仅管理员提供独立任务历史入口

#### Scenario: 管理员导航

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::六个条目包含独立任务历史入口，顺序与路径固定
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::四个基础条目对五种已认证职位一致可见，系统日志仅管理员可见
  - [X] pandora_actions/test/admin/ui_audit/task_history_behavior_test.dart::恢复中禁用重复提交，权限失败清除敏感数据
  - [ ] 覆盖缺口：未以非管理员深链进入 `/task-history` 断言页面不显示历史数据；无权限断言来自注入的 forbidden 失败。
- Assertion scope: 导航含独立任务历史条目；仅管理员可见该入口与系统日志；权限失败显示无权限文案并清除敏感数据。

## 缺口汇总

- 登出「结果无法确认」分支（超时/未知结果）未覆盖。
- 真实人员表格内未验证键盘焦点读全文。
- 凭据错误与三种登录失败缺界面级（停留登录页、不创建会话）断言。
- 职位变更未同时断言业务操作按新职位矩阵重新判定。
- 任务管理移除未逐路由断言绑定为空；`/task-history` 非管理员深链缺端到端断言。
- 手机端任务能力保留未断言接口与日历的职位权限判定未被改动。
