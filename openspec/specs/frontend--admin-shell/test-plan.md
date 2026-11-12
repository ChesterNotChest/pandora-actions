# frontend--admin-shell 测试覆盖

规格：[spec.md](spec.md)

本台账只记录本轮新增的「管理端侧栏提供登出入口」及其定向验证；既有布局、导航、准入与长文本场景继续由现有 shell 测试覆盖，本轮未逐条重审，不把定向结果写成全量复核。

本 change 另增量追加「移除 Web 任务管理」「登录不按职位拦截」等场景；这些行已按本轮实现复核，结果见下方。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid | 验证范围或缺口 |
|---|---|---|---|---|
| 管理端侧栏提供登出入口 | 桌面和窄屏均可见 | 已覆盖 | [admin_logout_test.dart](../../../pandora_actions/test/admin/shell/admin_logout_test.dart)::侧栏底部登出入口 桌面与窄屏侧栏底部都可见，且非管理员职位也显示 | 1280 宽桌面与 720 宽窄屏侧栏均显示“登出”和退出图标，按钮完全位于侧栏内且位于身份信息下方。 |
| 管理端侧栏提供登出入口 | 非管理员职位可见 | 已覆盖 | [admin_logout_test.dart](../../../pandora_actions/test/admin/shell/admin_logout_test.dart)::侧栏底部登出入口 桌面与窄屏侧栏底部都可见，且非管理员职位也显示 | 已准入团队长身份可见且入口可操作，不读取或判断管理员职位。 |
| 管理端侧栏提供登出入口 | 确认退出 | 已覆盖 | [admin_logout_test.dart](../../../pandora_actions/test/admin/shell/admin_logout_test.dart)::点击先确认；取消保持登录，确认调用注入的退出动作并回登录页<br>[admin_logout_test.dart](../../../pandora_actions/test/admin/shell/admin_logout_test.dart)::确认后服务端撤销、清管理端本机会话并回登录页，员工端会话不变 | 取消不调用退出；确认后真实 `AuthSessionControllerAdminPort` 调用注入仓库的退出动作，管理端存储清除、员工端存储保留，路由回登录页。 |
| 管理端侧栏提供登出入口 | 撤销未成功 | 已覆盖 | [admin_logout_test.dart](../../../pandora_actions/test/admin/shell/admin_logout_test.dart)::撤销失败时保持登录并显示可重试提示，不宣称退出完成 | 撤销失败时管理端会话保留、工作区仍可见、显示“退出未完成，请重试。”且按钮恢复为“登出”。 |
| 管理端导航提供目标管理入口 | 目标管理入口可达 | 已覆盖 | [admin_nav_test.dart](../../../pandora_actions/test/admin/shell/admin_nav_test.dart)::导航中可进入目标管理页 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端导航提供目标管理入口 | 不保留任务管理导航 | 已覆盖 | [admin_nav_test.dart](../../../pandora_actions/test/admin/shell/admin_nav_test.dart)::adminNav_hasNoTaskManagementEntryOrGroupCopy | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端导航提供目标管理入口 | 不扩大操作权限 | 已覆盖 | [admin_nav_test.dart](../../../pandora_actions/test/admin/shell/admin_nav_test.dart)::外壳不提供任何业务动作 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端登录不按职位拦截 | 非管理员以有效凭据登录 | 已覆盖 | [admin_admission_test.dart](../../../pandora_actions/test/admin/shell/admin_admission_test.dart)::employeeCanEnterAdminWorkspace | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端登录不按职位拦截 | 职位变更不触发登录资格拒绝 | 已覆盖 | [admin_admission_test.dart](../../../pandora_actions/test/admin/shell/admin_admission_test.dart)::positionChangeDoesNotClearAdminSession | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端登录不按职位拦截 | 凭据错误仍被拒绝 | 已覆盖 | [admin_admission_test.dart](../../../pandora_actions/test/admin/shell/admin_admission_test.dart)::unknownWrongDisabled_showSameAuthFailure | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端登录不按职位拦截 | 未知账号、错误密码与停用账号同一失败 | 已覆盖 | [admin_admission_test.dart](../../../pandora_actions/test/admin/shell/admin_admission_test.dart)::unknownWrongDisabled_showSameAuthFailure | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端登录不按职位拦截 | 登录开放不扩大业务权限 | 已覆盖 | [admin_admission_test.dart](../../../pandora_actions/test/admin/shell/admin_admission_test.dart)::普通业务权限不足不触发退出管理端 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端不提供任务管理入口、路由或页面 | 导航与页面不再提供任务管理 | 已覆盖 | [admin_routes_test.dart](../../../pandora_actions/test/admin/shell/admin_routes_test.dart)::tasksRouteAndPageBindingsRemoved<br>[admin_page_bindings_test.dart](../../../pandora_actions/test/admin/shell/admin_page_bindings_test.dart)::tasksRouteAndPageBindingsRemoved | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端不提供任务管理入口、路由或页面 | 直接访问任务管理地址 | 已覆盖 | [admin_routes_test.dart](../../../pandora_actions/test/admin/shell/admin_routes_test.dart)::tasksDeepLinkShowsNotFound | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端不提供任务管理入口、路由或页面 | 手机端任务能力保留 | 已覆盖 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::新建任务页提交生成真实领域草稿并回到详情回调<br>[field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::打开视图页面呈现月视图<br>[calendar_api_test.dart](../../../pandora_actions/test/api_field/calendar_api_test.dart)::服务端日期交集与按需分页 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |

## 最近定向验证

- 时间：2026-10-21 +08:00；基线 `14a59ee`，工作区含未提交改动。
- 命令与结果：`flutter test test/admin/shell/admin_logout_test.dart --reporter expanded` → 4 passed；`flutter test test/admin/shell --reporter expanded` → 96 passed；`flutter analyze lib/admin/shell test/admin/shell` → No issues found；`dart format --output=none --set-exit-if-changed`（5 个改动 Dart 文件）→ 0 changed；`openspec validate frontend--admin-shell --type spec --strict` → valid。
- 限制：未运行 Flutter 全量测试、未连接真实服务端或远端；服务端撤销由既有 `AuthSessionController.logout()` 契约与注入的测试仓库验证，不包含真实网络请求或浏览器视觉验收。本机单独执行 `flutter pub get` 已完成依赖解析，但因 Windows 未启用 Developer Mode 在插件符号链接提示后以退出码 1 结束；随后定向测试与 analyze 均正常执行。

## 本轮变更复核

- 时间：2026-10-22 +08:00；交付实现 `68d4f35`、`a07569b`、`88319b2`、`eb930f2`。
- 主 spec SHA256：`f840882e6b808d2ef6af022be5097e8d4788dff6a19f2a02e731acb7596c4e81`。
- 前端：`flutter test --no-pub --reporter expanded` → 2316 通过、0 失败、0 跳过；进程内清空 HTTP(S) 代理，`NO_PROXY=localhost,127.0.0.1,::1`。
- 后端对应认证/权限：`mvnw.cmd -q -Dtest=AuthServiceTest,AuthControllerTest,PermissionEvaluatorTest test` → 23 通过、0 失败、0 跳过。仅对应本轮后端行；不代表数据库或外部模型全套通过。
- 构建：`flutter build web --no-pub -t lib/main_admin.dart --base-href=/admins/` 成功；静态分析无问题。
- 后端全套真实 MySQL：`mvnw.cmd test`，`PANDORA_MYSQL_TEST=true`、`AI_REAL_MODEL_TEST=false` → 778 项中 777 通过、0 失败/错误、1 外部模型人工验收跳过；隔离库与账号已清理。
- 范围：本轮只更新上述变化场景；未受影响的既有条目与有效历史记录保留。完整验证及限制见 [verify.md](../../changes/refine-calendar-time-admin-scope/verify.md)。

### Requirement: 仅管理员提供独立任务历史入口

#### Scenario: 管理员导航

- Test/check:
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::六个条目包含独立任务历史入口，顺序与路径固定
  - [X] pandora_actions/test/admin/shell/admin_nav_test.dart::四个基础条目对五种已认证职位一致可见，系统日志仅管理员可见
- Assertion scope: 导航项及路径包含 task-history，遍历五种职位仅 administrator 能看到任务历史/系统日志，其他基础导航保持。
- Coverage note: 未直接从非管理员深链进入任务历史页面并断言敏感数据为空；导航可见性不代替路由/API 鉴权。
