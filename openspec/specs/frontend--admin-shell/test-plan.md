# frontend--admin-shell 测试覆盖

规格：[spec.md](spec.md)

本台账只记录本轮新增的「管理端侧栏提供登出入口」及其定向验证；既有布局、导航、准入与长文本场景继续由现有 shell 测试覆盖，本轮未逐条重审，不把定向结果写成全量复核。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid | 验证范围或缺口 |
|---|---|---|---|---|
| 管理端侧栏提供登出入口 | 桌面和窄屏均可见 | 已覆盖 | [admin_logout_test.dart](../../../pandora_actions/test/admin/shell/admin_logout_test.dart)::侧栏底部登出入口 桌面与窄屏侧栏底部都可见，且非管理员职位也显示 | 1280 宽桌面与 720 宽窄屏侧栏均显示“登出”和退出图标，按钮完全位于侧栏内且位于身份信息下方。 |
| 管理端侧栏提供登出入口 | 非管理员职位可见 | 已覆盖 | [admin_logout_test.dart](../../../pandora_actions/test/admin/shell/admin_logout_test.dart)::侧栏底部登出入口 桌面与窄屏侧栏底部都可见，且非管理员职位也显示 | 已准入团队长身份可见且入口可操作，不读取或判断管理员职位。 |
| 管理端侧栏提供登出入口 | 确认退出 | 已覆盖 | [admin_logout_test.dart](../../../pandora_actions/test/admin/shell/admin_logout_test.dart)::点击先确认；取消保持登录，确认调用注入的退出动作并回登录页<br>[admin_logout_test.dart](../../../pandora_actions/test/admin/shell/admin_logout_test.dart)::确认后服务端撤销、清管理端本机会话并回登录页，员工端会话不变 | 取消不调用退出；确认后真实 `AuthSessionControllerAdminPort` 调用注入仓库的退出动作，管理端存储清除、员工端存储保留，路由回登录页。 |
| 管理端侧栏提供登出入口 | 撤销未成功 | 已覆盖 | [admin_logout_test.dart](../../../pandora_actions/test/admin/shell/admin_logout_test.dart)::撤销失败时保持登录并显示可重试提示，不宣称退出完成 | 撤销失败时管理端会话保留、工作区仍可见、显示“退出未完成，请重试。”且按钮恢复为“登出”。 |

## 最近定向验证

- 时间：2026-10-21 +08:00；基线 `14a59ee`，工作区含未提交改动。
- 命令与结果：`flutter test test/admin/shell/admin_logout_test.dart --reporter expanded` → 4 passed；`flutter test test/admin/shell --reporter expanded` → 96 passed；`flutter analyze lib/admin/shell test/admin/shell` → No issues found；`dart format --output=none --set-exit-if-changed`（5 个改动 Dart 文件）→ 0 changed；`openspec validate frontend--admin-shell --type spec --strict` → valid。
- 限制：未运行 Flutter 全量测试、未连接真实服务端或远端；服务端撤销由既有 `AuthSessionController.logout()` 契约与注入的测试仓库验证，不包含真实网络请求或浏览器视觉验收。本机单独执行 `flutter pub get` 已完成依赖解析，但因 Windows 未启用 Developer Mode 在插件符号链接提示后以退出码 1 结束；随后定向测试与 analyze 均正常执行。
