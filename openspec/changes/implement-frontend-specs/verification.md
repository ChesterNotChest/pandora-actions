# 分批验收记录

本记录由主代理维护。仅列出实际执行结果；独立逻辑通过不代表页面、路由、构建或真实 API 联调通过。具体 API 绑定和联调按用户决定后置，不接入运行时 Mock。

## 2026-10-17：实施边界

- 提交 `ecc2e2d`：实施提案、设计、117 项任务和 Q-80 接口边界。
- `openspec validate implement-frontend-specs --strict` 通过；本变更实施现有主规格，不新增需求差异。

## 2026-10-17：管理首页独立逻辑

- 提交 `5d9a3ee`：指标输入模型、独立读取端口、读取控制器、日志日期聚合及相应单元测试。
- 对上述 8 个文件执行 `flutter analyze --no-pub`，无问题。
- `flutter test --no-pub --concurrency=1 test/admin/home/admin_home_models_test.dart test/admin/home/admin_home_controller_test.dart test/admin/home/journal_wall_test.dart`：47 条通过。
- 页面控件与路由接线尚未随此批提交，留待后续批次验证。

## 2026-10-17：系统信息本地读数逻辑

- 范围：平台读数条件导入、构建模式与渲染器事实、展示模型及两份单元测试。
- `flutter analyze --no-pub lib/admin/features/system test/admin/system/runtime_facts_source_test.dart test/admin/system/system_view_model_test.dart`：无问题。
- `flutter test --no-pub --concurrency=1 test/admin/system/runtime_facts_source_test.dart test/admin/system/system_view_model_test.dart`：15 条通过。
- 此批不需要后端端口，不增加远端信息需求。页面控件与 Web 分支运行验证仍待后续批次。

## 2026-10-17：会话与 API 隔离边界

- 范围：共享鉴权接收端口、会话与本地持久化、端隔离、守卫、错误分类、运行时输入模型和未连接适配入口；不绑定具体 HTTP 业务接口。
- 对该批 19 个文件／目录执行 `flutter analyze --no-pub`：无问题。
- `flutter test --no-pub --concurrency=1 test/core/auth/app_failure_test.dart test/core/auth/auth_route_guard_test.dart test/core/auth/auth_session_controller_test.dart test/core/auth/session_store_test.dart test/core/runtime/runtime_info_test.dart`：70 条通过。
- 测试用内存会话存储移至 `test/core/auth/`，生产代码不包含该测试实现。共用登录控件及两端外壳接线尚待各自批次验收。

## 尚未通过的全局检查

- 全库静态检查仍有错误，已按所有权分配修复；不得将上述局部通过描述为全库通过。
- 全量控件测试、两端发布构建与浏览器验收尚未完成。
- 本机测试进程设置 `NO_PROXY=localhost,127.0.0.1,::1`，避免已有代理配置截获 Flutter 测试进程之间的本地通信；不修改机器全局代理。
