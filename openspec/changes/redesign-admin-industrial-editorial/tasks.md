# Tasks

路径以仓库为根。Flutter 命令在 `pandora_actions/` 执行。下列场景对应 test-plan.md 同名条目，先补齐具名用例再运行。语义或映射变化须先重新独立审阅。

## 1. 基线与验收准备

- [x] 1.1 执行 `git fetch --all --prune`，复核最新 dev、组织 API、optimize-admin-web-loading 与已归档 PR #133 及其后续导入修改。记录原路由、计数接口、导入表格和共享登录边界及冲突处理，保护未提交内容。
- [x] 1.2 为 `frontend--admin-reference-appearance`「主题和尺寸变化保持可用 / 参考桌面尺寸、主题或可用空间变化」建立矩阵和截图夹具。按 design.md 的十行 SVG 状态逐项核对 1600×1000，另测 1600×900、1366×768、1284×800、1024×768、960×720、800×600，浅深色各 1.0/1.3/1.5 倍，800×600 追加 2 倍，记录当前可见范围。
- [x] 1.3 为 `frontend--admin-home`「旧首页地址兼容 / 旧根地址与返回栈」建立 `integration_test/admin_legacy_root_test.dart` 和独立 Web 运行脚本，写明并实跑浏览器命令。使用挂载于 `/admins/`、支持深链回退的受控站点、有效测试会话与可返回前页，核验真实地址、历史栈及网络请求。常规组件测试不能替代此项。

## 2. 主题和共享入口

- [x] 2.1 原地更新 adminLight，消除导航、账户与工作区旧色值，沿用 VisualBrightnessController。对 `frontend--admin-shell`「管理端侧栏常驻明暗切换 / 登出与明暗切换同行常驻、切换明暗保留页面状态、管理端没有风格切换、加载、登录、准备和工作区主题连贯、已准入用户可见并可用」运行 `flutter test test/admin/shell/admin_shell_theme_test.dart`，检查 200 宽同行、主题源与无重读。
- [x] 2.2 对 `standard--frontend-visual-style`「管理员 Web 工业编辑视觉例外 / 管理端浅色外观、员工端不受影响」及同能力下其余映射逐项实现断言。运行 `flutter test test/admin/ui_audit/industrial_editorial_style_test.dart test/field/style/industrial_editorial_isolation_test.dart test/field/style/field_style_isolation_test.dart`。复测 28 视觉高度、图标命中 44/48、4.5:1 和 3:1、键盘焦点、加载禁用与员工端两风格。人工核查图标来源。
- [x] 2.3 在唯一 SharedLoginPage 的 LoginVariant.admin 内适配双栏与重排，修改旧品牌位置断言。对 `frontend--client-entrypoints`「员工端登录表单下移并预留上方品牌区域 / 常规竖屏上方留白、键盘与小屏适配、新风格登录装饰与共享逻辑、管理端共享登录布局」运行 `flutter test test/core/auth/shared_login_page_test.dart`，采集 00。
- [x] 2.4 修改登录回调、守卫、导航、能力映射与标题，移除首页挂载及空组，保留面包屑和深链。迁移 admin_nav、admin_routes、admin_auth_adapter 等旧首页断言。对 `frontend--admin-shell`「管理端导航提供目标管理入口 / 目标管理入口可达、不保留任务管理导航、不扩大操作权限、登录成功默认落点、业务深链和准入」运行 `flutter test test/admin/shell`，并执行 1.3，确保根地址替换且无循环。

- [x] 2.5 按 PR #156 截图反馈落实 `standard--frontend-visual-style`「管理员 Web 工业编辑视觉例外 / 管理端明暗轮廓一致」。执行 2.2 的样式隔离用例及 `flutter test test/admin/ui_audit/industrial_editorial_regression_test.dart`，核对两主题直角工作区、输入框、按钮、导航及标签，复查独立统计圆角和深色色板。

## 3. 实时指标与客户导入

- [x] 3.1 将四个计数读取接入客户导入，停用原首页和日志绿墙读取。对 `frontend--admin-customer-import`「导入工作区展示四项实时指标 / 真实计数与零值、刷新不影响导入、指标部分失败、会话与导入拒绝」运行 `flutter test test/admin/customers/customer_import_metrics_test.dart`。迁移旧首页测试，确认无额外请求、刷新保留草稿、单项失败独立。
- [x] 3.2 对 `frontend--admin-shell`「管理端导航提供客户导入入口与直接路由授权 / 导入入口可达、管理员直达与非管理员回登录、已准入会话的预览提交无权态、管理端会话切换」运行 `flutter test test/admin/shell/admin_routes_test.dart test/admin/customers/customer_import_page_test.dart`。覆盖两区同时清空和迟到结果隔离。
- [x] 3.3 采用共享表单和表格，保留 4px、字号 14、固定表头、匹配浅绿、X、备注与类型编辑。对 `frontend--admin-reference-appearance`「管理端参考图视觉 / 登录与客户导入」及 `frontend--admin-customer-import`「预览提交与创建/更新/跳过恢复 / 创建、更新、跳过摘要、冲突或失败保留」运行导入页面与视觉回归，采集 02。
- [x] 3.4 在隔离的测试数据环境建立并运行 `flutter test test/admin/customers/customer_import_live_test.dart`，按「真实计数与零值」「冲突或失败保留」核对排除离职与逻辑删除、计入归档目标及冲突批次前后无部分写入。

## 4. 业务工作区

本组视觉场景对应 `frontend--admin-reference-appearance`「管理端参考图视觉」。每项运行 `flutter test test/admin/ui_audit/industrial_editorial_regression_test.dart` 中对应具名用例并采集指定状态。

- [x] 4.1 「目标与归档」实现等高双栏、只读归档和带草稿返回。运行 `flutter test test/admin/goal test/admin/goal_archive test/admin/shell/admin_goal_archive_navigation_test.dart`，复测 1600×900 十槽与底部操作同屏，采集 01、05。
- [x] 4.2 「人员及合同」实现列表、详情和合同原位切换。运行 `flutter test test/admin/personnel`，检查搜索、状态筛选、编辑、离职、重置他人密码、历史及 PDF 附件，采集 03、03b。
- [x] 4.3 「组织及部门归档」及 `frontend--admin-organization`「组织分区底色标识 / 组织各分区可辨识」调整层次，运行 `flutter test test/admin/organization`，验证拖入移回、任命清空、权限及归档历史只读，采集 04、04b。
- [x] 4.4 「展开日志」「系统日志及任务历史」的日志部分对齐 `frontend--admin-operation-audit`「系统日志筛选与分页使用服务端结果 / 切换每页条数」「系统日志页面提供最近52周操作结果热力图 / 汇总与列表总数分开」「放大操作统计汇总卡 / 汇总卡扩大并对齐」及其余映射。运行 `flutter test test/admin/audit`，实测六条件和自动容量提示同排、调整窗口保留位置、独立统计、同页右侧详情、窄屏返回、快照字段释义和脱敏复制，采集 06。
- [x] 4.5 「系统日志及任务历史」的历史部分按等宽三列和窄屏分步实现。运行 `flutter test test/admin/ui_audit/task_history_behavior_test.dart`，验证选择、恢复确认、取消、默认选项、失败重试与成功刷新来源，采集 07。
- [x] 4.6 「浏览管理端」「查看运行环境」逐页验证品牌、面包屑、权限与业务数据，执行 `flutter test test/admin/shell/admin_routes_test.dart` 核对 /system 未找到和 /audit 可达。

## 5. 验收

- [x] 5.1 重跑 1.2 全矩阵和已有 1600×900、800×600 响应式用例。运行管理端、共享登录及员工端隔离回归，单独执行 1.3 浏览器历史检查与 3.4 数据联测。浏览器 100% 和 125% 缩放检查重排、表格滚动、错误提示和末行动作。记录结果与未测项。
- [x] 5.2 对照十张 SVG 提交实现截图及关键深色、窄屏和大字变体供用户审核。核对首页已撤下、四指标只在客户导入、日志统计独立；反馈修正后复测。
- [x] 5.3 审核通过后执行官方 verify、`openspec validate redesign-admin-industrial-editorial --strict` 与 `git diff --check`，解决发现的问题后提交实现。

## Workflow follow-up

- 官方同步主规格时核对首页 Purpose、Scope、历史追踪与旧链接。同步成功后按 anvil-test-plan 逐项更新八份 sidecar，清除旧固定浅色、登录位置、七入口、五指标及手选页大小映射，再归档。

## 验收记录

- 同步到 origin/dev 的 11f7a8485，#136 已合入 dev，按用户确认另建实现 PR。保留组织权限、分段加载与独立导入授权。旧首页五项展示退役，四项计数在客户导入展示，日志绿墙接口留在服务端。
- 管理端、共享登录、员工风格隔离与相关共享组件合计 1123 项通过。另有两项隔离环境用例由 AdminImportLiveTest 启动真实 HTTP 服务并调用 Flutter 测试，核对来源计数和冲突批次写入。Dart 静态分析通过。
- 从 pandora_actions 执行 tool/admin_legacy_root.py 文件头所列构建与浏览器命令。Chrome 100% 与 125% 均通过旧地址替换、返回、归档深链、文件错误、横纵滚动与末行排除。未更改宿主系统的显示缩放设置。
- 浅深色与字号矩阵覆盖 44 个组合，每组检查十个画面。常规桌面并列显示，窄屏按工作区局部滚动或原位切换。第二版浅色桌面、深色桌面与窄屏大字截图对照已获用户审核通过。测试使用夹具，截图不发布到应用资源。

## 2026-12-20 走审修正

- PR #156 走审指出浅色管理端独立日志统计卡圆角丢失。加载、失败和成功三种状态均显式使用 `AppRadius.cardBorder`。浅色直角工作区保留深色顶线，独立圆角卡只绘制沿圆角闭合的细边框。
- 使用管理端浅色主题复现修复前外框半径为 0。修复后，浅深色均验证加载、失败、重试成功时外框半径为 20。日志、管理端样式和员工端样式隔离 113 项、桌面回归 12 项通过。使用测试数据采集 06 展开日志画面及浅深色三种状态截图，保存在本地 `outputs/reviews/pr156/`。
- 用户复核后要求深色与浅色统一轮廓，按 feat-better-for-eyes-16 更新管理端两主题。用户已审核通过新版截图，深色桌面十个画面及两主题统计三态保存在本地 `outputs/reviews/pr156/unified/`。
- 更新后管理端、共享组件、登录及员工端风格隔离定向回归 1220 项通过，2 项真实客户导入环境用例跳过。桌面和 44 组响应式矩阵共 66 项通过，Flutter 静态分析通过。额外运行员工端完整风格目录时，历史清单缺少 `field_customer_directory_page.dart` 导致 `cheerful_route_inventory_test.dart` 失败，原分支已存在此缺项，本次未改动该清单。
