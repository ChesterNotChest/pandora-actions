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

## 早期全局检查（历史）

- 早期全库静态检查和控件测试曾失败，按所有权分配修复；最新通过结果见后续记录，不将早期局部通过作为全库证据。
- 发布构建及浏览器验收分阶段执行，最终镜像的 HTTP 与已登录页仍须单独记录，不能由单元测试推断。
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

## 2026-10-17：员工端页面与导航

- 员工首页四格、日历视图、当天日志与独立历史／只读全文、个人十大、AI 三板块、个人资料与改密、任务详情及五栏导航完成对应页面接线；详情压栈保留来源草稿和位置。
- 全库通过的 1699 条中含员工端 694 条。随后补强个人十大从末项向首项的真实分步拖动、保存顺序与标题区滚动，定向套件 73 条通过；向下拖动与详情往返保草稿的回归继续保留。
- 原 owner 确认先前“SDK／坐标系缺陷”解释不充分，实际是测试落点不足；上移与下移均以真实指针操作验证，未直接调用重排回调。
- 员工端源码与测试完成统一格式化及定向静态检查。第二轮 release APK 构建通过（约 60.2 MB）；后续仅登录底色角色及普通失败文案调整另作定向检查，最终构建快照待后续记录。
- 页面消费端口无 HTTP 序列化及端点推断，默认未配置数据源时明确不可用；实际 API 绑定仍按 Q-80 后置。

## 2026-10-17：最终前端格式与失败提示

- 全部 369 个 Dart 源码、测试及工具文件格式检查通过（0 changed）；全库静态分析无问题。
- 统一登录页采用页面纸面底色，修正归档目标、任务与个人十大默认失败文案，保留不可用状态与恢复操作，移除面向用户的契约／接口开发说明。
- 相应归档、任务、个人十大与登录控件的 236 条回归测试通过；旧失败提示的文字断言同步为普通服务不可用表达，未删除失败／空结果／禁止假保存断言。

## 2026-10-17：入口资源与发布验收工具

- 管理端引导固定使用产物内 CanvasKit，内嵌字体且采用 `/admins/` 基础路径。两端入口与业务目录隔离，页面只消费应用端口。
- 静态资源工具区分互斥引擎与实际依赖，预算未能证明通过时退出码为 3；浏览器工具记录最终地址，拒绝将重定向后的登录页冒充已登录业务页，真实登录准备与页面级就绪标记缺失时不能通过。工具策略测试覆盖这些失败条件。
- 预算及隔离校验已接入 `build-admin-web.sh`，Dart 可从指定的 Flutter SDK 解析；脚本 `bash -n` 通过。
- 第五轮 Web release 构建通过；42 原资源／15 gzip 变体复验通过，静态正文上界为 16,666,874 字节，小于 16 MiB。
- 同一产物的本地真实 Chrome 预览：桌面浅色冷加载 14,371,359 字节，无外部请求／脚本异常；同页移动尺寸与深色切换无重复传输。本地可用时间单次约 0.92 秒，仅作预览证据，不是正式镜像的五轮冷暖验收。

## 2026-10-17：静态托管及实际 JAR 验证

- DSH 完成 `/admins` 静态托管的 gzip／identity 协商、表示内容 ETag、条件请求、MIME、缺资源 404、深链回退及受限路径解析；主代理复查后补齐质量权重排序、URI 中 `+` 保真、非法编码 400 与 GET／HEAD 方法边界。
- 静态托管 19 条测试通过；主代理执行完整 `mvnw package` 成功，服务端 27 条测试全部通过（另含既有响应体及异常映射各 4 条），未修改业务接口、实体、权限、数据库或依赖。
- 实际 Web 产物复制进 classpath 后再次验证清单；JAR 内 57 份资源正文逐项核对原字节／预压缩哈希及解压一致，通过。
- 该实际 JAR 在回环地址启动并临时排除 JDBC／JPA／Flyway，仅验证静态托管：主 JS、Chromium Wasm、NotoSansSC 分别以 gzip 传输 879,385／2,059,127／11,277,057 字节；原 MIME、identity 回退、HEAD 和 ETag 304（正文 0 字节）均通过。入口及 `/admins/org` 深链返回真实入口，缺脚本／字体／引擎为 404，POST 为 405。
- 以上不是生产数据库启动、镜像部署或真实鉴权／业务联调。最终镜像的已登录页面冷暖验收仍按 Q-80 依赖后续接口及真实凭据，未伪造登录或通过报告。

## 2026-10-17：最终本机验证及浏览器测试工具限制

- 最终常规 Flutter 套件：1700 条全部通过；最终 release APK 构建成功（约 60.2 MB）。
- 另尝试在真实 Chrome 执行控件套件，本机 Flutter 3.47.5 测试服务器存在 Windows 路径问题：子目录选择器的反斜线未转义；改用根入口后，CanvasKit 路由又因 Windows 路径与固定斜线前缀不匹配而返回 404（SDK `flutter_web_platform.dart` 的 `_localCanvasKitHandler`）。测试在加载阶段未开始，已停止并保留日志，不计为控件测试通过，也不修改 SDK／生产代码绕过。
- 早期临时汇总入口曾撤回，原有全部功能测试保留。之后使用根目录专用入口及测试服务器资源映射完成真实 Chrome 验证，结果见后续记录。生产 release 产物的预览与实际 JAR HTTP 验证不受该测试服务器问题影响。

## 2026-10-17：真实 Chrome 控件验收

- 将原有刷新、登录、日志、个人十大拖动与管理端目标场景组合为显式浏览器入口，使用测试目录内既有应用输入及记录端口，不接入任何业务 API Mock。
- 针对本机 SDK 测试服务器的 CanvasKit 路径问题，仅向本机 Flutter 测试宿主映射安装 SDK 的真实 JS／Wasm 原文件；未修改 SDK 或生产代码，未拦截业务请求。辅助脚本限制宿主和资源范围。
- 实际 Chrome 执行 87 条全部通过，覆盖按钮点击、纵向／横向滚动、双向重排、取消、保存草稿、日志历史、主题／小屏／字号及目标两栏和全文阅读。保留原常规套件的全部场景，不以调用回调代替真实手势。
- 浏览器专用入口显式调用，常规 `*_test.dart` 集合保持独立；操作步骤与已知 SDK 限制已写入前端 README。真实已登录最终镜像冷暖测量仍按 Q-80 后置，不以这次控件验收替代。
- 最终可复跑命令为 `flutter test --no-pub --platform chrome --timeout=30s test/chrome_ui_acceptance.dart`，配合 `tool/browser_sdk_resource_bridge.mjs`；最终一轮仍为 87 条通过。SDK JS／Wasm 与 release 产物的 SHA-256 相同，映射提供原字节，未替换引擎行为。

## 2026-10-17：最终所有权、公共控件与记录核对

- 18 个原 DSH 会话均已完成，渠道和模型分别为 `deepseek-official`、`deepseek-flash`；覆盖记录逐项映射 111 条 Requirement 和 296 条 Scenario。纠正四处场景数量及导航任务组编号，明确区分 owner 阶段观察与主代理最终结果。
- 发现管理端名单把手和圆形移出控件仍复制公共外观，已提交 `0b20769`：改为引用公共 `ReorderHandle` 与 `PaperIconButton`，仅在业务包装中保留即时拖动、方向键及语义动作；员工端长按行为不变。相关 354 条常规测试与 87 条真实 Chrome 场景再次全部通过。
- 上述修正后再次执行全量 `flutter test --no-pub --concurrency=1 --timeout=30s`：1700 条全部通过（日志 `full-test-controls.log`，退出码 0），不再依赖修正前的全量快照。
- 浏览器专用入口及本机 SDK 资源辅助工具已提交 `13739cf`；不是应用运行时数据源，也不修改 SDK。
- 修正后重新完成两端 release 构建；370 个 Dart 文件格式检查无改动，静态分析无问题，入口隔离检查通过。管理端 42 原资源／15 gzip 变体复验通过，最终静态正文上界为 16,666,023 字节，小于 16 MiB。
- 重新执行 `mvnw package` 成功、27 条服务端测试通过；新 JAR 内 57 份资源正文逐项核对通过，JAR 大小为 112,052,800 字节。实际 JAR 回环 HTTP 再验：主 JS gzip 878,534 字节，Wasm／字体仍为 2,059,127／11,277,057 字节，协商、原 MIME、identity、HEAD、304、深链、缺资源及方法边界均通过。此结果仍仅覆盖静态托管。
- OpenSpec 严格检查为 50 项通过、0 项失败；生成 API 文件相对实施基线无变更，UTF-8 源文件扫描无替换字符。已关闭本轮自建的回环 JAR 与静态预览进程。

## 本轮交付结论与后置边界

- 全部 18 份前端主规格均已交付代码和覆盖记录，主代理完成集成、修复与分批提交；API 与页面消费模型／操作端口保持分离，无生产 Mock、演示登录或假保存。
- 已验证：1700 条常规 Flutter 测试、87 条真实 Chrome 控件测试、27 条服务端测试；两端 release 构建及含实际 Web 资源的 JAR 打包成功；格式、静态分析、入口隔离、资源完整性及 OpenSpec 严格检查通过。
- 按用户决定后置：具体 API 绑定、真实业务联调及依赖真实登录态的最终部署镜像冷暖测量。验收工具已实现并验证真实性判定，未伪造该后置测量的通过数据。
- Q-78、Q-81、Q-82 保留待确认的业务边界，Q-79 继续暂缓手动 AI 触发；实现中的临时处理已如实登记。保留本次 OpenSpec 变更及任务记录供后续审查，不自动归档。

## 独立 DSH 所有权核对

主代理读取 18 个原会话状态，全部为官方渠道 `deepseek-official`、模型 `deepseek-flash`，每份前端规格有不同会话。覆盖记录包含 111 条 Requirement、296 条 Scenario；编号和场景标题用于定位，完成判断仍依据实际实现与测试，不以标题出现即判通过。

| Capability | 原会话 ID |
|---|---|
| `frontend--client-entrypoints` | `a0d1520c-18b4-4329-ae10-6bc414dcdff1` |
| `frontend--design-language` | `e433d3b3-3183-4ecf-b211-efab6124087a` |
| `frontend--field-navigation` | `b2324393-1767-47a2-8a07-f206d5aa520d` |
| `frontend--admin-shell` | `309da9e0-59ba-4c7f-a365-f1ee44a4d3fe` |
| `frontend--admin-goal` | `fa9cba0f-60a8-4270-b900-27e195e89feb` |
| `frontend--admin-goal-archive` | `750b6a3e-337c-4d88-92bc-0e9403de926c` |
| `frontend--admin-home` | `5758c6a7-6849-463c-97ca-1cc5a24144a6` |
| `frontend--admin-organization` | `3c4f8e86-ac96-4bc7-89c4-233519435849` |
| `frontend--admin-personnel` | `13f398c6-cd69-422b-99e9-88e8425366ed` |
| `frontend--admin-system` | `575daadb-9217-40a1-9160-cc8dd6a874ae` |
| `frontend--admin-task` | `cbd77573-6cc5-4608-8f94-6950c8ff6ae4` |
| `frontend--field-ai` | `ac01f820-2eb8-4cb8-a534-0ac258b3ae58` |
| `frontend--field-calendar` | `4adcee9a-2827-476f-9379-7802f1e36c5c` |
| `frontend--field-home` | `423ffb64-a3c9-47fe-a171-095e99465573` |
| `frontend--field-journal` | `79681326-25f7-4d48-9086-e3d330034e95` |
| `frontend--field-personal-top-tasks` | `be5dab31-85cf-495f-ae3d-13835d842ae5` |
| `frontend--field-profile` | `7703fabe-faff-4e98-82b0-27160b6ab691` |
| `frontend--field-task-detail` | `8bbdff14-e00b-47cb-95fd-dfce6571e54b` |
