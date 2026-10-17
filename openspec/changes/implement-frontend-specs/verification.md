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

## 2026-10-17：发布构建与资源打包

- 管理端 `flutter build web --no-pub --release -t lib/main_admin.dart --base-href=/admins/ --no-web-resources-cdn` 成功。
- 员工端 `flutter build apk --no-pub --release -t lib/main_field.dart` 成功，APK 约 60.2 MB。两次构建均为当时源码快照，后续行为修正后还需最终构建复验。
- 新增构建期 gzip 及资源清单生成与验证，接入既有 `scripts/build-admin-web.sh`，复制到服务端打包目录后再次验证；未改业务 API 或服务端 HTTP 分发实现。
- `python -m unittest discover -s scripts/ci/tests -p test_precompress_admin_web.py -v`：9 条通过，覆盖三类资源解压一致、确定性、损坏、遗漏、越界路径和 MIME 校验。
- 实际 Web 产物验证：42 份原资源、15 份 gzip 变体；主 JS 为 3,009,074 → 879,486 字节，Chromium CanvasKit Wasm 为 5,428,806 → 2,059,127 字节，NotoSansSC 为 17,773,244 → 11,277,057 字节。源字体保持原字节，未裁字。
- 这些数字是构建目录的字节验证，不是最终镜像 HTTP 响应或浏览器可用时间。服务端编码协商、缓存及镜像验收不得据此宣称通过。

## 2026-10-17：DSH 自检执行方式修正

- 原先 `workspace-write` 会触发本机 DSH shell 的 ACL 错误；用户明确授权后，将本次 18 个原会话恢复为 `danger-full-access`，保留 ID 和历史，未创建替代会话。
- 系统信息 owner 已自行执行静态检查及 29 条测试，均通过。其余 owner 复用原会话继续自查与修复，校验进程限制并发，未将运行权限变更写入生产代码。
- 全库首轮测试在刷新超时场景停止推进，保留失败日志后中断，并非通过；各能力自检通过也仍需主代理集成验收。

## 2026-10-17：共享主题与字体回退修正

- 共享浅深色板、字号、字重、胶囊形状及四状态着色的 22 条主题测试通过，相关 5 个文件格式化及定向 `dart analyze` 通过。
- 浏览器首轮本地静态预览发现登录标题仍请求 3 个公网中文字体分片：Material `headlineMedium` 等槽位未覆盖，仍继承默认字体。现已把全部 15 个 Material 文字槽位映射到内嵌 NotoSansSC 及规定字号，并增加两主题全槽位回归测试。
- 修正后重新完成管理端 release 构建，以真实 Chrome 本地静态预览复验：桌面浅色冷加载没有外部资源请求和脚本异常，静态传输约 13.7 MiB；同页切换移动尺寸与深色没有再次下载资源。仅是一次本地预览，不代表最终镜像缓存、五轮冷暖加载或网络耗时验收通过。

## 2026-10-17：AI 报告原文解析

- 范围：报告原文的条目与段落解析、完整首个要点摘要；不依赖 API、加载协调或页面控件。
- 两个文件定向 `dart analyze` 通过；`flutter test --no-pub --concurrency=1 --timeout=30s test/field/ai/ai_report_text_test.dart`：10 条通过。
- 覆盖条目顺序、混合段落、换行归一化、长要点不截断、首段非要点及空值不编造内容。页面三板块和展开交互留待共享组件及页面批次。

## 2026-10-17：人员输入模型与操作边界

- 范围：人员视图值、五类职位及编辑资格、字段结构校验和独立读写端口；资料写入不含密码字段，新建／重置凭据仅经独立结果返回。
- 该批 7 个源码／测试文件格式化及定向 `dart analyze` 通过；模型、校验及未连接端口测试共 56 条通过。
- 姓名／年龄／密码等未确认规则保留 Q-81；未擅自增加长度或强度策略。Q-82 记录部门老总编辑部门记录的前后端描述差异，组织维护按明确前端范围继续实现。
- 人员表单、列表和一次性交付控件仍在后续页面批次，不以模型测试代替其交互验收。

## 2026-10-17：共享交互组件集成修复

- DSH 恢复三份曾被默认 PowerShell 编码写坏的测试；主代理随后接管公共手势集成，移除按下即抢占的刷新识别器，使用原始指针观察和真实纵向滚动起点快照。子按钮、内层浏览与排序把手保留各自手势。
- 刷新偏移和溢出提示保持内容树形稳定，避免草稿与滚动位置重建；修复反馈回位、取消手势、鼠标选字隔离、禁用页眉动作及文本自动回卷。新增真实控件回归，未绕过点击／滚动或删除场景。
- `python .cache/frontend-implementation/self_check.py frontend--design-language`：静态检查无问题，UI 与主题共 212 条测试通过。
- `flutter analyze --no-pub`：全库无问题。此前 794 条错误来自损坏测试，不是通过记录，已保留诊断并完成恢复。
- 员工日志、个人资料、个人十大及任务详情的集成复跑：404 条通过、1 条失败；失败为个人十大新增回归中导航前的拖动顺序尚未改变，已交原 owner 修复。不得把此轮描述为全量测试通过。

## 2026-10-17：共用登录与启动接线

- 两端共用一份登录表单；员工端预留上方品牌留白，小屏与键盘展开后可滚动提交。会话守卫在未登录／准入失败时不构建工作区，启动仅恢复本机会话，不预取业务数据。
- 登录、会话门与启动接线的 33 条测试通过；该批格式化及定向静态检查通过。
- 生产默认鉴权端口明确不可用，未提供模拟登录或测试后门；两端应用根与路由装配随后按页面批次提交。

## 2026-10-17：管理端页面与外壳

- 管理首页、人员生命周期及一次性交付、组织树与维护范围、目标两栏与只读归档、任务管理与公司十大、系统信息及管理端准入／导航全部接入对应页面。
- 完整套件 `flutter test --no-pub --concurrency=1 --timeout=30s`：1699 条通过，其中管理端 635 条；包括真实路由进出归档仍保留目标页状态、权限拒绝、长文本键盘阅读与窄屏。
- 管理端源码及测试格式化后完成定向静态检查；格式化引出的多行 if 风格问题已补大括号，不改变分支行为。
- 管理端最终一轮 release Web 构建通过；入口闭包隔离检查通过（员工端 143 文件、管理端 131、共享 41），压缩清单复验为 42 原资源／15 gzip 变体。HTTP 镜像分发与真实 API 联调仍未据此宣称完成。
