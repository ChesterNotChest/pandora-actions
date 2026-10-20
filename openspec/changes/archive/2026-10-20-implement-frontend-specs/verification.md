# 分批验收记录

## 2026-10-20：feat-task 同步 dev 的合并验收

- 合并基线为 `feat-task@538bee3` 与 `dev@299dd69`；保留双方提交历史。本轮未合入尚待审查的 `fix-questions-alpha`，任务内容与关联人仍沿用本分支既有原子编辑；待 PR #22 合入 dev 后再同步相应新设计。
- 首页右上采用 dev 的 `GET /api/tasks/assigned/upcoming-home`，右下读取当日日志。删除已退役的公司任务手选配置运行代码；V21 历史迁移原样保留。保留本分支关键字、日期过滤及个人十大重复顺序返回 409 的实现。
- 后端在隔离源码副本与本机临时 MySQL 执行 `clean verify`：55 个测试类、483 项通过，失败、错误、跳过均为 0。验证后源文件清单比对无漂移；既有重复顺序用例亦单独验证 38 项通过。证据：`.cache/feat-task-dev-sync/full-backend-20261020-151810/`、`backend/duplicate-order/`。
- 通过实际运行的 SpringDoc 导出 50 条路径、90 个 schema，同步两份 OpenAPI 快照；真实生成客户端两次结果相同，锁文件未变。契约 SHA256 为 `93ffa3e78caeafc149e334f8af48a0180740faefed0fe7de473ba672f284844e`，生成物集合 SHA256 为 `553179bcc62d9bdd4819a151eb55ae86fc02a72354f0fcdc59f3544e366b7731`。证据：`.cache/feat-task-dev-sync/contracts/`。
- DSH 完成合并后前端适配修复：创建团队按当前 dev 契约校验负责人必填；空关键字不发送 query 参数；日历范围在生成客户端边界保留现有 `LocalDateTime` 业务分量。本轮没有迁移后端时间架构，API 时区及精度仍见 `Q-feat-task-9`。
- `flutter analyze --no-pub` 无问题；受影响 7 个测试文件 60 项通过；完整 `flutter test --no-pub --reporter expanded` 2174 项通过，失败及跳过均为 0。改动的 5 个 Dart 文件格式检查零变化。证据：`.cache/feat-task-dev-sync/frontend-final/`。
- 49 份主规格严格校验通过；`resolve-task-contract-gaps`、`implement-task-frontend` 活跃变更严格校验通过。已答复问题仅清退，未答复的任务/团队失效关系、时间解释与精度、文本边界保留在 QUESTIONS；物理外键等实现缺口保留为未完成任务。
- 本轮未构建部署产物、未执行设备或浏览器 E2E、未部署、未追踪 Jenkins。上述测试不代替页面视觉与部署验收。

## 2026-10-19：既定任务契约补齐（待本轮统一验证）

本轮在 feat-task 处理 Q-107、Q-115、Q-116：新增公司十大任务独立配置的 GET／PUT `/api/tasks/company-top` 和分页候选 GET `/api/tasks/company-top/candidates`，以 `revision` 防止配置覆盖，逐条保存 `displayed` 与列表顺序；管理端配置与员工首页适配器接入真实端点。任务及人员列表的 `keyword`、任务列表的 `rangeStart`／`rangeEnd` 由服务端过滤后分页；日历不再扫描全部可见任务。任务编辑及重提在同一请求中提交 `assigneeUserIds`，内容和关联人同事务保存，不再通过两次写入完成一次编辑。

适配器回归已按新合同更新，覆盖原子写入拒绝不产生部分保存、保存后人员姓名刷新失败仍提示已保存、公司配置 revision 冲突、搜索与日期分页，以及首页独立公司任务配置。测试执行和生成物复验由本轮统一验证补记；此处不提前宣称通过。Q-117 可选字段清空仍未确认，不随本轮扩展。

以下历史记录保持原快照含义，其中旧缺口、两步提交和测试数量不代表本轮当前状态；本轮未据此宣称完整页面、发布构建、生产部署或外部 AI 服务验收完成。

## 2026-10-18：首页内容密度与四区分隔（第 25 组）

用户要求首页所有任务状态不显示可见文字，并明确优先利用内容空间，允许去掉四个独立外框。本轮将四区统一到一个内容面，以细十字分隔；任务标题最多两行、日志摘要最多三行，目标原文完整换行，取消空状态行和横向跑马灯。首页取消完整页眉，安全区后保留 48px 顶部操作区和圆形加号。状态底色及读屏语义保留。

依据用户核实的原始需求，右上「公司十大任务」改为本人有效关联且有权查看、东八区今天或未来截止的最近十条，完整候选集按截止时间和 ID 排序后取十条，包含今天已过去时刻和全部任务状态；后端新增只读 `upcoming-home` 端点，撤销误引的管理端手选配置。右下改为「今天的日志」，未写时显示提醒及真实写日志入口，不用历史补位。左上数据不变；左下仅更名「个人十大任务」，既有查询与排序不变。无新表、字段或迁移。独立变更 `align-home-dashboard-content` 记录完整契约及分工。

官方 DSH 完成实现及 107 项首页、27 项框架、2 项真实生成客户端适配测试，格式、静态分析及相关严格规格校验通过。后端 57 项专项（含两项真实 SQLite SQL）通过；两份 OpenAPI 除新端点外语义无变化，客户端经清理缓存后由生成器重新产出。主代理亲自审阅正常字号浅色、窄屏放大字号深色及全四区成功的真实 Flutter Widget 渲染，并要求修正右上样例时间顺序及无意义标题前缀。各区独立滚动、回滚不拖动整页、下拉刷新、空态无重试及失败可重试的回归保留。证据在本地 `.cache/ui-audit/home-density-final/` 和 `home-data-final/`；测试夹具仅用于测试，不注入生产。

旧 `home-ongoing-compact` 是已被取代的中间方案，不代表最终结果。

### dev 与 APK 实际发布

代码版 `ccf48fe` 经 Jenkins 第 8 次成功构建部署：前端 2016、后端 456 项全部通过，后端零跳过；契约、严格规格、Web 发布及资源门禁通过。主代理核对线上提交、真实资源哈希、TLS、gzip/缓存/304、深链及健康 UP，并在真实 1493×722/100% 浏览器审阅部门成员、添加表单和人员归属详情，零运行时异常、零业务读取失败，未为验收改写业务数据。

v5 APK 已分发：`https://10.126.59.25:20008/downloads/pandora-field-ui-layout-v5-20261018.apk`，67048569 字节，SHA-256 `aff073bc32df14259434ed5c7f571ba75885d857adad836e9a20794227909dd8`，上传及实际下载哈希一致。新首页读取、空结果、未认证 401 与真实部门成员读取已验证；非空排序和成员写入由真实数据库及回归覆盖，不把测试夹具冒充生产端到端验收。没有重启 Jenkins，旧发布和旧 APK 保留。

### 本轮集成验证

完整前端门禁通过：452 个文件格式检查零变化、静态分析无问题、2016 项测试通过，行覆盖率 18213/20762（87.72%），未采集分支覆盖率。全量规格 56 项严格验证通过；基础设施 86 项通过，一个平台条件跳过。旧首页页眉审计的八条失败已改为验证当前明确局部例外，其余页面标准页眉断言保留，16 项专项全部通过。

管理端 release 构建通过，首屏静态正文上界 16754950 字节，低于 16777216 字节预算；42 份资源与 15 份 gzip 变体验证通过。员工端 v5 release 构建完成，SHA-256 为 `aff073bc32df14259434ed5c7f571ba75885d857adad836e9a20794227909dd8`，273 个生产 Dart 文件构建前后哈希一致。此处记录本地构建，待新后端部署完成后再发布 APK，不以构建成功代替线上验收。

管理端成员闭环由独立 `complete-admin-membership-flow` 记录。主代理亲自审阅部门成员、团队候选、人员归属及缺部门恢复入口；人员详情往返使用真实 production bindings 与 GoRouter 验证。用户报告的创建团队错误在访问日志中对应多次 400，但响应正文未记录，不将转述当作唯一根因。可确定人员、部门和维护权限时，表单提供「加入所属部门」及显式确认，成功后保留草稿、由用户再次提交原操作；未知目标和无权限不提供错误补救。

## 2026-10-18：Web 复核、格内滚动及 dev 发布（第 24 组）

用户要求将本轮及上一轮已完成的布局修正通过 PR 合入 `dev`，并完成开发环境部署。以下分别记录发布前验证与实际发布验收；第 24.4 项已由 Jenkins 第 7 次成功构建及线上核对完成。

- 管理端任务页移除重复工作区边距，工具栏按动作、状态、关键字查询分组；公司十大任务优先呈现已选名单，预览移到其后并限制内滚区域，窄桌面五条已选任务首屏完整可见。组织树窄桌面堆叠时增加真实列表空间，保留详情内滚与固定动作；人员字段标签宽随字体缩放。未改变页面业务、权限或生产数据接线。
- 官方 DSH 完成 694 项管理端测试及 40 项真实生产 Widget 渲染回归，输出 48 张截图。主代理亲自审阅任务页、已选名单、组织树及详情、人员详情、深色等实际图。入口为本地 `.cache/ui-audit/web-final/index.html`，报告和专项日志同目录；夹具只在测试中。
- 首页栏目中段下滑时整页跟随移动已经复现并修复。共享堆叠容器改用可被刷新仲裁识别的标准 sliver viewport；新增真实首页手势回归证明当前栏目回滚至顶时其余四格外框不移动、不发刷新请求，起点新下拉仍可刷新。旧实现会把其他格从 y=76 移至 y=150；首页与共享 UI 专项 305 项通过。
- 用户看到的「任务05」「已驳回状态样本」来自原验收 seed 名称。仅精确清理 `pandora_dev` 原清单中的 8 条任务名称与 2 条目标内容，按 ID、所有者、旧文案及事务守卫核验；非名称字段指纹和其他表校验和不变。未修改日志、状态、日期、关联或真实用户原文，未新增标题字段、前端删词规则或后端业务改动。证据保留在本地 `business-seed/name-normalization-*.json`。
- Jenkins 原第 4 次构建的首个失败为 `JournalMysqlTest` 复用从 1 开始的模拟身份，撞上持久测试库上次留下的日志唯一键。测试身份改为 JVM 独立区间与进程共享递增序列；每个日志测试按自己创建的身份清理，清理前检查连接为测试库。新增旧残留身份回归；不改业务唯一键、执行顺序或跳过检查。日志专项 17 项通过，默认顺序真实 MySQL 全量 445 项通过且零跳过。验证脚本显式关闭本机 `.env` 和外部 AI，避免把本机配置混入 CI 判据；原始失败日志和最终运行日志均保留在 `ci-isolation/`。

| 发布前检查 | 实际结果 |
|---|---|
| `python scripts/ci/run_checks.py frontend` | 449 个文件格式检查无变更；静态分析无问题；1966 项测试通过 |
| 行覆盖率 | 17864 / 20413，87.51%；未采集分支覆盖率 |
| `openspec validate --all --strict` | 54 项通过 |
| 管理端 release | 入口隔离、预压缩、本地运行时和预算检查通过；首屏静态正文上界 16750565 字节，低于 16777216；42 份资源、15 份 gzip 变体通过 |
| 员工端 release | `main_field.dart`，`1.0.0-dev.20261018.ui+4`，66983033 字节 |
| 构建一致性 | 冻结并复核 275 个生产 Dart 文件，构建后变更列表为空 |

新版 APK 以独立版本名发布：`https://10.126.59.25:20008/downloads/pandora-field-ui-layout-v4-20261018.apk`，SHA-256 `57cd3c2ea38b1578c09f208c253e4a4bb50fae0cc5a2d9c42345309805caa39d`。上传和实际 HTTPS 下载哈希均已核对，旧 APK 保留。本组不以旧 APK 的原生截图作为新版本登录后验收。

本地集成日志与部署核对脚本在 `.cache/ui-audit/dev-delivery/`。开发环境沿用 `10.126.59.25:20008`、现有证书和同端口 SSH/HTTPS 分流；Jenkins 无需重启。实际合并与线上验收结果如下。

首次远端前端检查发现 54 项管理端截图测试无法加载图标字体：测试按小写 `materialicons-regular.otf` 查找 SDK 文件，而构建机 Flutter SDK 实际提供 `MaterialIcons-Regular.otf`；Windows 文件系统未暴露该差异。管理端与首页测试辅助均已统一到 SDK 的实际文件名，保留字体加载与渲染断言，不跳过这些检查。该修正仅在测试辅助中，生产 Dart 文件哈希和已构建产物保持一致。GitHub 回归 `39131389842` 的前端、后端、契约、规格和质量门禁全部通过后，PR #19 于 2026-10-18 合入 dev，合并提交为 `efe9d2491b644e5e46b57870f5e3b2da5ccfdd12`。

Jenkins 第 5 次构建由 SCM 定时检查自动触发，证实 dev 更新能够进入部署流水线；该次前端 1958 项通过、8 项失败，未执行发布。失败来自日历截图辅助要求仓库根预先存在 `.cache`，而缓存不属于干净 checkout；并非生产日历布局断言失败。后续修正以 `pandora_actions/pubspec.yaml` 与 `scripts/ci/run_checks.py` 两个受版本管理的文件定位仓库，同步移除个人十大和日志截图辅助中的同类依赖；输出目录按需创建，不依赖 `.git` 必须为目录，不改生产代码或放宽测试断言。实际修复验证及后续发布结果继续追加到本组。

官方 DSH 在没有 `.cache`、`.git` 或构建目录的隔离临时副本验证该修正：日历 10 项、个人十大 3 项、日志 5 项全部通过，测试自行创建 18 张截图。三个受影响文件的格式与静态分析通过，主代理复核定位逻辑、输出目录创建和原断言保持情况；不重复本地全量，继续由真实 Jenkins 完整验证。报告为本地 `dev-delivery/clean-checkout-fix.md`。PR 合并后的生产源码 Git 树与发布前 `128b46b` 完全一致；切换 dev 时出现的 17 个文件字节哈希差异均仅为 checkout 的 LF/CRLF 转换。

### 实际 dev 发布验收

- PR #19 经全部 GitHub 必要检查通过后按用户既有 bypass 授权合入 dev。后续测试辅助修正提交 `604e118f02bf96f09dfe8037761f76defbb06e1a`；Jenkins 第 7 次构建成功，前端 1966 项、真实 MySQL 后端 445 项全部通过，后端零跳过，规格、基础设施、管理端 release 及契约漂移检查均通过。未跳过构建门禁，未重启 Jenkins，未变更 master 或部署拓扑。
- 主代理 SSH 核对 `deployed-sha` 与 `origin/dev` 同为 `604e118f02bf96f09dfe8037761f76defbb06e1a`，当前发布链接指向该提交的独立目录。健康为 UP；旧发布与既有健康失败回退机制保留。
- 管理端入口为 `https://10.126.59.25:20008/admins/`。固定 CA 校验通过；线上 JS、bootstrap、CanvasKit WASM 与 NotoSansSC 字体的 SHA-256 与本次 Jenkins 产物一致，适用大资源 gzip、资源重新验证及条件请求 304 均通过。首页、组织、归档、人员和任务深链接返回真实 Flutter 入口。
- 真实 API 登录、会话读取与退出后 401 通过。官方 DSH 采集禁用浏览器缓存和 Service Worker 的真实页面及请求记录，主代理亲自审阅首页、任务、目标、组织、人员、归档和系统页面；包含 1366 与 1024 桌面。组织和归档的空状态与真实数据一致，不伪装业务填充；截图不替代没有真实数据可执行的组织维护流程验收。
- 证据为本地 `dev-delivery/jenkins-7.log`、`deployment-verification.json`、`release-acceptance.*`、`web-final/live/after-pages-strict.json` 与 `after-*.png`。员工端以当前生产 Widget 回归与 v4 APK 构建、下载哈希核对为依据，不宣称完成新 APK 登录后的原生全流程验收。

## 2026-10-18：用户确认 SVG 后的最终校正（第 23 组）

本节记录第 23 组，取代下方上一轮布局描述作为当前交付依据。用户确认的六张 SVG 冻结于本地 `approved-layouts-v7/`，原 arrangement-goal-svg 与冻结 SVG 未重画。主代理亲自对照实际生产组件截图核查，DSH 的自查报告不替代最终验收。

- 月视图年月选择、前后月箭头移入真实正常页眉；删除正文重复工具栏，正文从星期行开始。五周月均分可用高度，六周/放大字体不足时整张网格滚动。跨天条连续、跨周分段，每天最多三条与省略号遵守既有列表顺序。月、周任务条只显示名称。
- 周视图日期重叠任务向下分行，互不遮挡；不重叠者可同行，全部任务可滚动查看。日视图保留名称、状态、日期和人员层级；读取契约没有人员姓名时如实显示缺失，不伪造姓名。
- 日志仅一篇正文。旧工作/计划内容合并读取并保留引用，异常旧编码保留原文；无数据库迁移或历史记录批量写入。引用选择为独立页面，勾选确认后才改草稿，已选引用为胶囊 Tag。「引用任务」入口收紧；正文框内圆形 √ 仅在有变更时可用，保存等待期间的新编辑不会被响应覆盖。
- 正常页眉保留结构高度与纸面背景，无分割线、刷新或栏目占位标题。日志/个人十大切换固定在页眉，保留草稿与页面状态。个人十大添加入口为同一滚动列表末尾的虚线加号条，标题独占主行，状态次行，不额外渲染任务序号或内部 ID。
- 移除本人资料及归档的常驻只读徽标；实际权限、只读行为和辅助技术语义仍受测试约束。
- 首页四宫格研究单独产出三张 SVG（390 浅色、360/1.3 字号、390 深色），已目视复核，未将待用户确认的方案直接改入生产首页。额外一层委派被平台深度限制拒绝，实际由官方 DSH 直接完成，未把失败委派计作审查结果。

### 当前证据与边界

本地 `.cache/ui-audit/implementation-v3/index.html` 汇总 21 张当前生产 Widget 截图，并列展示已确认月视图与真实实现；相对图片链接检查无缺失。`.cache/ui-audit/home-design-research/index.html` 为首页设计研究入口。缓存资源不进入版本库，关键行为已写入主规格。

截图使用真实生产组件、NotoSansSC 和 MaterialIcons，包含窄屏、1.3 字号、深色、滚动及编辑交互；测试夹具仅存在于测试。键盘由 viewInsets 模拟，不冒充真实 IME 或登录后的原生全流程验收。当前代码和构建尚未部署到开发容器。

已只读核对开发库 `pandora_dev.journal`：`id BIGINT`、`content LONGTEXT`、`creator_id BIGINT`、`business_date DATE`、`disabled BOOLEAN`，唯一键为 `(creator_id, business_date)`，可见日期索引为 `(disabled, business_date, id)`。没有独立工作/计划字段或日志任务关联表；本次单正文纠正无需改表。

### 本组最终门禁与产物

| 检查 | 实际结果 |
|---|---|
| `python scripts/ci/run_checks.py frontend` | 447 个文件格式检查零变更；全量静态分析无问题；1925 项测试通过 |
| 行覆盖报告 | 17797 / 20367，87.38%；未采集分支覆盖率 |
| `openspec validate --all --strict` | 54 项通过 |
| `python scripts/ci/run_checks.py frontend-build` | 管理端 release、入口隔离、本地运行时资源、预压缩校验通过；首屏静态正文上界 16750079 字节，低于 16777216 字节预算；42 份资源、15 份 gzip 变体校验通过 |
| 员工端 Android release | `main_field.dart`，`1.0.0-dev.20261018.ui+3`；新 APK 66917497 字节 |
| 构建源码一致性 | 构建前冻结 275 个生产 Dart 文件哈希，全部构建完成后再次核对，变更列表为空 |

全量回归首次发现一处任务详情返回测试仍以无页眉的来源替身依赖旧悬浮切换。来源夹具已改为实际 `PageHeader` 动作，保留返回原面、路径及草稿等原有行为断言，专项六项通过后重新执行完整门禁通过。任务创建的两处测试补充滚动到提交按钮并等待布局，不改变生产行为或删除断言。

本地 APK：`.cache/apk/pandora-field-ui-layout-v3-20261018.apk`，SHA-256 `05FA7EFADDD695434E928B02ED989880BAA2F3BC7931EECD2137977088B4ACEF`。沿用现有开发服务地址、证书 pin 与开发签名；本组未把旧版本的原生启动截图冒充新 APK 原生验收。

本地日志：`.cache/ui-audit/implementation-v3/` 下 `frontend-check.log`、`web-build.log`、`apk-build.log`、`spec-validation.log`、`production-source.json`；各模块保留专项测试与渲染报告。当前内容按共享页眉、日志/名单、日历三批本地提交，未推送或部署。

## 2026-10-18：上一轮实际界面校正与开发库业务数据（历史）

本轮基于 `dev@b41b86c`，在 `fix/ui-layout-audit` 修正 ActualOutcome 暴露的布局问题。日历内容组织以既有 `arrangement-goal-svg` 为依据，颜色、字体和交互遵循现行主规格；不重新生成旧 SVG。以下为本轮最终验证结果，不沿用旧构建或旧测试结果替代。

- 日历：月网格按视口与实际周数计算行高，标准字号的 360×800 六周月完整可见，放大字体时整张网格滚动。周轴使用日号与星期两行，完整年月在范围和语义标签保留；实测 `MM.DD` 在七列大字号下仍过窄，因此主规格明确采用日号。任务行使用原主题行高。日/周正常空结果不再呈现重试按钮。
- 日志：取消编辑区内的固定裁切，70% 为编辑区最低高度，长内容由整页滚动；输入默认 3/2 行，保留最大 5/4 行、引用、保存、重写和历史入口。真实状态栏及 64 高导航约束下，360×800 默认编辑区占正文 70.9%，历史入口位于导航之上。键盘场景用 `viewInsets` 模拟，验证草稿和操作可达，不冒充真实 IME 截图。
- 首页及管理端：共享空态只保留业务动作和辅助技术刷新，失败恢复保留。首页移除重复边距并保留四格等大；Web 修复指标等高、绿墙月份标签、目标池窄列以及组织详情高度溢出。独立回归捕获并修复了指标等高后刷新遇到 intrinsic/LayoutBuilder 的报错；保留既有刷新测试并新增回归，不删除刷新反馈。
- DSH 专项测试：日历 93、日志 142、共享及首页 178、管理端相关 152 项通过。这些范围存在交叠，不相加当作全量测试数。截图使用真实生产 Widget、内嵌 NotoSansSC 及 MaterialIcons，测试夹具只在 test 内。截图为审阅证据，几何、滚动、语义及交互断言承担回归门禁，不宣称已有跨平台像素基线。
- 开发库 `pandora_dev` 已给 `ChesterNotChest`（user_id=2）补入 8 条任务及 8 条有效关联、2 条目标、4 个业务日的日志；公司目标仅使用原空闲展示位 8/9，保留原目标及展示位。任务包含跨日、长标题和四种已有状态；待审核/驳回为历史状态验收样本，不代表当前创始人新建任务流程。
- 官方 DSH 数据会话 `19f5f608-3bab-4e00-83b7-56e00889b68e` 已完成，37 项检查通过，重跑新增数为零，回滚事务 dry-run 后数据未变化。主 Agent 另外通过 SSH 只读核对数据库、目标账号、任务状态计数、关联数、目标数与日志日期范围。未修改账号、权限、组织或迁移，未伪造 AI 报告，未重启服务。创建清单、脚本和撤销保护位于本地 `.cache/ui-audit/business-seed/`，不进入版本库。
- 数据落库时 dev 仍部署 `afa35b8`；本轮前端布局改动尚未部署。首页“公司十大任务”的适配器仍明确报告后端能力缺失，业务种子不改变这个接口接缝，也不把失败伪装成正常空结果。

### 本轮最终门禁与产物

| 检查 | 当前结果 |
| --- | --- |
| `python scripts/ci/run_checks.py frontend` | 437 个文件格式检查无变化；全量 analyze 无问题；1891 项测试通过 |
| 行覆盖报告 | 17518 / 20034，87.44%；仅报告，不代表已采集分支覆盖率 |
| `openspec validate --all --strict` | 54 项通过 |
| `python scripts/ci/run_checks.py frontend-build` | 管理端 release、入口隔离、压缩产物及首屏预算校验通过；静态上界 16750241 字节，预算 16777216 字节；42 份资源、15 份 gzip 变体校验通过 |
| 员工端 Android release | `main_field.dart`，1.0.0-dev.20261018.ui+2，API 24–36，arm64-v8a / armeabi-v7a / x86_64 |
| Android 原生启动检查 | E 盘 WHPX 命令行模拟器、Android 16/API 36；APK 安装成功、Activity 启动成功，登录页实际截图通过目视复核；未使用目标账号口令，不宣称完成登录后的全流程原生验收 |

全量门禁首次发现测试代码中 1 处废弃语义 API 和 3 处多余导入；修正为按 view 派发真实语义动作并删除多余导入后，重新运行完整 frontend 门禁通过。最终发布构建与验收源码的生产 Dart 文件哈希一致；之后仅更新本验收文档和任务勾选。

本地交付：

- `.cache/ui-audit/fixes/index.html`：63 张最终生产 Widget 审阅截图入口；另有 `native-login.png` 原生启动截图。各模块 `report.md` 保留具体断言、几何和已验证范围。旧无壳日志图仅留作对照，不进入最终首屏结论。
- `.cache/apk/pandora-field-ui-audit-20261018.apk`：66720889 字节，SHA-256 `BF4012F1AC90E0E16B0DB544FC0FF5544CD793B9C01F9183FDC050DF62058687`，连接既有开发服务并使用该服务证书 pin。该 APK 保留既有开发签名，不作正式发布签名验收。
- `.cache/ui-audit/business-seed/`：37 项只读验收及幂等证据；撤销脚本已加全字段/内容哈希及新增关联保护，14 项本地守卫测试通过，默认仅只读核对并生成计划，不执行删除。敏感连接配置和本地业务清单不提交。
- 日志：`frontend-check.log`、`web-build.log`、`apk-build.log`、`spec-validation.log`，均在 `.cache/ui-audit/fixes/`。

## 2026-10-18：真实 API 接入最终验收

本轮代码验收快照为 `c86826350b9b93094433bb3b1ea5d5adfbbd659e`，包含 `dev@ab29569`。员工端、管理端与共享认证三个 DSH 会话均已完成并验收，使用 `deepseek-official`／`deepseek-flash` 和本任务授权的 `danger-full-access`。生产入口均注入真实生成客户端的适配器，不使用运行时 Mock。

### 最终回归与产物

| 项目 | 实际结果 |
|---|---|
| Flutter 全量测试 | 1811 条通过；格式检查 423 文件、0 变更；静态分析无问题 |
| 前端覆盖率 | 行覆盖 17294／19818，87.26%；未采集分支覆盖率 |
| 后端全量 | 独立 MySQL 8、真实迁移，`clean verify` 444 条通过，失败／错误／跳过均为 0；按类名字母序执行以复核夹具隔离 |
| 后端覆盖率 | 行覆盖 2435／2675，91.03%；分支覆盖 916／1212，75.58% |
| 基础设施与规格 | 基础设施 85 条通过、1 条 Windows 符号链接权限跳过；OpenSpec 严格检查 54 项通过 |
| 契约与生成物 | 实际服务重新导出与两份快照一致，43 paths／65 operations；真实 build_runner 执行完成，写入 0 个输出，生成目录无漂移 |
| 管理端 release | 构建及入口隔离检查通过；首屏静态正文上界 16,749,310 字节，低于 16 MiB；42 份原资源、15 份 gzip 变体校验通过 |
| 员工端 release | APK 构建通过，66,704,481 字节；aapt2 确认包含 INTERNET 权限 |
| 服务端打包 | JAR 打包通过，112,655,886 字节；内嵌管理端 58／58 个文件与最终 Web 目录逐字节一致，无缺失或额外资源 |

最终 APK SHA-256：`c9157b9f54e9b59d8444e4055a6f3ddf3e350e686aaef13a404bac408a1525cf`。最终 JAR SHA-256：`e9da3a93bea677a4420f2b8cc15b0f5e71e9695cb492a185badabefaa07ba005`。

### 真实通路与修正

- 真实 Flutter 适配器连接独立本机 HTTP 服务和 MySQL：管理员登录、首页统计、目标创建与 revision 配置、本人资料、两段日志及空白原文往返、报告失败的已保存载荷、历史读取和退出撤销均通过。报告测试显式不配置外部模型，验证失败语义，不宣称外部 AI 生成已经验收。
- 使用最终 JAR 和独立数据库启动服务，在真实 Edge 中操作管理端登录表单并进入首页；登录、`me` 和部门／团队／在岗人员／目标／日志绿墙五项请求均为 HTTP 200，无脚本异常。该结果证明登录及首页真实装配，不替代五轮冷暖缓存性能测量或生产镜像部署验收。
- `e1e6e6e` 修正管理端两步保存和写入后回读失败的反馈；`b875eea` 修正员工端会话切换缓存隔离、改密后的本地会话清理及任务部分保存反馈；失败时保留已确认的写入事实和用户草稿，不自动回滚或重试。
- `f563f39` 清理真实 HTTP 组合测试自己创建的随机夹具，消除与组织汇总测试的执行顺序污染。随后干净全量及远端 backend 作业均通过。
- `c868263` 修正旧 `me` 结果及异步凭据清理覆盖新登录的竞态；新增的三个复现用例在旧实现均失败，修正后通过，并已纳入上述 1811 条全量测试。

### 提交、CI 与验收边界

变更已按共享认证、管理端、员工端及后续修正分别提交并推送。代码快照的 [Regression CI](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39099700999) 中 specs、contract、backend、frontend 和 quality-gate 全部成功；refresh-client 是条件性跳过。该快照的 PR 格式检查及客户端生成产物作业亦成功。

[PR17](https://github.com/ChesterNotChest/pandora-actions/pull/17) 的目标分支仍为 dev，GitHub 判定 MERGEABLE；合并门禁仍要求人工 review（REVIEW_REQUIRED）。本轮只推送 feat-frontend，没有执行合并或代替人工审批。收尾文档提交之后的最新检查以 PR 页面为准。

后端尚无公司十大任务配置／全局候选、部分服务端搜索和日期过滤、任务内容与关联人原子更新，以及可选资料字段明确清空的契约；分别记录于 QUESTIONS 的 Q-107、Q-115～Q-117。前端对这些限制显式反馈，不伪造成功或用其他业务数据替代。逐页接入矩阵见 [真实 API 接入记录](api-integration.md)。原生端部署仍需构建时配置真实 `PANDORA_API_BASE_URL`；本轮没有变更线上部署。

本机详细日志及浏览器截图留在被忽略的 `.cache/`，包括 `frontend-all-final-tests.log`、`frontend-backend-full.log`、`frontend-final-contract-export.log`、`frontend-generated-final.log`、`frontend-api-web-build-final.log`、`frontend-api-apk-build-final.log`、`frontend-api-jar-verification-final.json`、`frontend-live-adapter-test.log`、`frontend-browser-result.json` 和 `frontend-browser-home.png`。

## 2026-10-18：恢复真实 API 接入（初期记录，已由上述验收取代）

- `551803a` 合并 `origin/dev`，`7e8c729` 补齐双方未决问题和本轮第 21 组任务；`aa83343` 按用户恢复接入的决定清退 Q-96，清退不代表联调完成。
- `2ec8d99` 补齐管理端任务逻辑删除路径；`TaskDeletionTest` 三条回归通过，验证权限拒绝、详情和列表不可见，以及删除不写完成时间。
- 新增 `FrontendCredentialFlowMysqlTest`，在独立 MySQL 8 实例、真实迁移和真实认证／仓储实现下通过，未替换 `CurrentActorPort` 或外部事实端口。覆盖管理员和员工登录、管理端职位拒绝、组织读写及负责人姓名、目标读取、任务提交审核删除、改密重置的会话撤销与退出。外部模型显式不配置，验证报告失败响应独立携带已保存日志，原文可重新读取，报告读取如实返回失败尝试。
- `30ee7d5` 让默认 Web 构建使用当前页面源作为后端地址，支持显式构建配置覆盖；两个运行时测试通过，原生端不猜测后端地址。
- 入口静态校验已对齐真实接入边界：生成客户端允许用于隔离的 API 适配层与指定生产装配点，页面、控件、控制器和领域端口仍禁止直接消费生成类型。当前两个入口闭包保持隔离，共享代码只在 core，静态校验通过。
- 此阶段员工端、管理端适配器和共享层仍在集成；当时尚未执行的整体验收现已在本记录首节完成，以下局部证据保留其历史范围。

本记录由主代理维护。仅列出实际执行结果；独立逻辑通过不代表页面、路由、构建或真实 API 联调通过。首轮 API 后置为历史边界；2026-10-18 已恢复真实接入，逐页映射与限制见 [真实 API 接入记录](api-integration.md)。不接入运行时 Mock。

## 2026-10-17：实施边界

- 提交 `ecc2e2d`：实施提案、设计、117 项任务和 Q-96 接口边界。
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
- 姓名／年龄／密码等未确认规则保留 Q-97；未擅自增加长度或强度策略。Q-98 记录部门老总编辑部门记录的前后端描述差异，组织维护按明确前端范围继续实现。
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
- 页面消费端口无 HTTP 序列化及端点推断，默认未配置数据源时明确不可用；实际 API 绑定仍按 Q-96 后置。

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
- 以上不是生产数据库启动、镜像部署或真实鉴权／业务联调。最终镜像的已登录页面冷暖验收仍按 Q-96 依赖后续接口及真实凭据，未伪造登录或通过报告。

## 2026-10-17：最终本机验证及浏览器测试工具限制

- 最终常规 Flutter 套件：1700 条全部通过；最终 release APK 构建成功（约 60.2 MB）。
- 另尝试在真实 Chrome 执行控件套件，本机 Flutter 3.47.5 测试服务器存在 Windows 路径问题：子目录选择器的反斜线未转义；改用根入口后，CanvasKit 路由又因 Windows 路径与固定斜线前缀不匹配而返回 404（SDK `flutter_web_platform.dart` 的 `_localCanvasKitHandler`）。测试在加载阶段未开始，已停止并保留日志，不计为控件测试通过，也不修改 SDK／生产代码绕过。
- 早期临时汇总入口曾撤回，原有全部功能测试保留。之后使用根目录专用入口及测试服务器资源映射完成真实 Chrome 验证，结果见后续记录。生产 release 产物的预览与实际 JAR HTTP 验证不受该测试服务器问题影响。

## 2026-10-17：真实 Chrome 控件验收

- 将原有刷新、登录、日志、个人十大拖动与管理端目标场景组合为显式浏览器入口，使用测试目录内既有应用输入及记录端口，不接入任何业务 API Mock。
- 针对本机 SDK 测试服务器的 CanvasKit 路径问题，仅向本机 Flutter 测试宿主映射安装 SDK 的真实 JS／Wasm 原文件；未修改 SDK 或生产代码，未拦截业务请求。辅助脚本限制宿主和资源范围。
- 实际 Chrome 执行 87 条全部通过，覆盖按钮点击、纵向／横向滚动、双向重排、取消、保存草稿、日志历史、主题／小屏／字号及目标两栏和全文阅读。保留原常规套件的全部场景，不以调用回调代替真实手势。
- 浏览器专用入口显式调用，常规 `*_test.dart` 集合保持独立；操作步骤与已知 SDK 限制已写入前端 README。真实已登录最终镜像冷暖测量仍按 Q-96 后置，不以这次控件验收替代。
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
- Q-94、Q-97、Q-98 保留待确认的业务边界，Q-95 继续暂缓手动 AI 触发；实现中的临时处理已如实登记。保留本次 OpenSpec 变更及任务记录供后续审查，不自动归档。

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

## 2026-10-17：同步 dev 与前端审查修正

### 同步与边界

- 将前端原头 `5cdcc9b8f5646befe7ada6fc86dc614a91a0b4b7` 的 20 个提交 rebase 到 `dev@9967785eba192e06ff44900ac9fb81896d0e5cf0`，保留本地备份分支 `backup/feat-frontend-before-rebase-20261017-5cdcc9b`。重放无文本冲突；range-diff 核对前端提交保留，仅 QUESTIONS 上游历史上下文变化。
- dev 的目标、日志契约及其生成客户端完整保留，两份 OpenAPI 当前相同，共 10 个 path、15 个 operation。页面具体 API 绑定仍按 Q-96 后置，不以新契约已存在推断已完成联调，也不引入运行时 Mock 或演示登录。
- 前端未决问题原 Q-78～Q-82 改为 Q-94～Q-98，清除与上游日志历史及其他后端分支的编号碰撞，并避开 task 分支当前已占用的 Q-89～Q-93；所有前端代码、测试与覆盖记录同步引用，历史问题不重编号，问题内容和用户决定不变。task 分支的 Q-89～Q-93 保留其自身原号，不纳入前端重编号。
- 本轮补丁未改动后端业务 API、权限矩阵或迁移。相对 dev 的两处服务端文件仍为前端此前提交的静态托管实现及测试。

### 审查意见逐项处置

审查来源是 PR11 中针对旧前端脚手架的 C1～C18；PR17 当前没有独立 review 或行内意见。按当前前端代码判定，不将旧分支或未推送工作树的观察直接套用到本分支。

| 意见 | 当前证据与处置 |
| --- | --- |
| C1 契约漂移 | 上游 dev 的服务端快照、客户端输入及生成客户端一并进入本分支；不覆盖为 task 分支的独立契约。完整再导出与生成漂移由 PR contract 作业核验。 |
| C2 删除生成客户端 | 不采纳。保留服务端同源契约与派生文件，页面经独立端口消费，不因暂缓绑定移除同步门禁。 |
| C3 include_paths 注释 | 已修正为 path/operation 正则白名单、空列表不过滤；未改变生成器选项。 |
| C4 Jenkins contract | 确认 Jenkins 未调用该检查；完整运行需要独立 CI_DB 测试库。保留 GitHub Actions 已配置隔离 MySQL 的必需 contract 门禁；Jenkins 接线须随隔离测试库配置落实，本轮未变更线上 Jenkins 或借用业务库。 |
| C5 release 网络权限 | main AndroidManifest 增加 INTERNET，供后续真实 API 使用；没有增加全局明文流量放行。 |
| C6 未使用依赖 | 旧结论不适用：会话存储使用 flutter_secure_storage，http/chopper/json_annotation/collection 服务于生成客户端。dio、cupertino_icons 未绑定业务，暂随后续适配依赖清理处理，未以此删除已使用插件。 |
| C7 可变字体字重 | 不采纳静态字重替换。Flutter 自 3.41 起按 FontWeight 自动应用可变字体 wght 轴，当前 SDK 为 3.47.5；保留完整内嵌中文字体及既有预压缩预算。[官方依据](https://docs.flutter.dev/release/breaking-changes/font-weight-variation)。 |
| C8 SDK 版本 | 当前实际 Flutter 3.47.5 / Dart 3.13.4 与 CI 一致；格式门禁直接使用选定 Flutter 附带 Dart，避免另一套 PATH SDK。 |
| C9 恒真类型断言 | 删除无关类型互斥断言；保留真实入口启动、RuntimeScope、共享依赖边界及构建入口闭包检查。 |
| C10 格式门禁 | 共享 frontend 检查在 analyze/test 前执行 lib/test/tool 的严格格式检查；配套测试覆盖 SDK 选择、格式失败停止及缺失 Dart 不回落 PATH。 |
| C11 覆盖率 | 保留规格确定的 report-only 口径，不凭旧脚手架数字新增覆盖率阈值；数字不替代逐场景行为证据。 |
| C12 生成文件 lint | 保留仅针对生成文件 unused_import 的窄例外，不整体排除生成客户端，以继续发现实际编译或分析问题。 |
| C13 平台身份 | Web 名称、描述与横竖屏配置已有实现；Android 应用 ID 和正式签名仍待发布身份／凭据确定，不擅自发明签名配置。 |
| C14 Web 路由 | 当前入口已按 kIsWeb 限定 URL 策略；不重复修改。 |
| C15 占位页 | 当前 18 份前端能力已有页面、控制器、端口和测试，不再是审查中的占位脚手架。 |
| C16 API 暂缓原因 | 当前 design、QUESTIONS 与 README 明确这是用户决定，不再归因于空契约或本机工具链阻塞；owner 阶段空契约观察标注为历史。 |
| C17 管理端角色／两种十大 | 当前有效规格和实现采用含团队长的四职位准入；归档旧规则不覆盖主规格。主页自动前十与个人手选名单按两份现行规格区分。 |
| C18 数据接缝与列表能力 | 已有页面 repository/operation ports、加载与分页协调器、统一日期格式和相应测试，不引入审查建议的生产样例源。 |

DSH 会话 `fa4ea371-ac81-4ae0-ac5d-daa21ce051c3` 以官方 Flash 只读复核。接受其 SDK／权限／注释与编号核对；另修正其指出的测试异常路径断言遗漏和环境变量默认值提前求值。生成代码也参与真实格式门禁，不以排除目录掩盖问题。

实际 Windows 发布验证暴露两处既存工具路径问题：`python3` 命中 Microsoft Store 占位程序，以及关闭 MSYS 参数转换后 `/e/...` 根路径不能传给 Windows 原生 Python。runner 默认传当前 Python、Windows 下传所选 Flutter 的缓存 Dart，并保留显式工具覆盖；脚本在 Git Bash 下将根路径转换为 `E:/...`。`/admins/` 基础路径仍禁止 MSYS 转换。五项 runner 测试覆盖格式失败停止、SDK 选择、缺失缓存、Python 默认值和显式覆盖短路，不以字符串匹配替代构建验证。

### 后端 API 只读成型度

以下保留旧只读快照作为历史：dev `9967785`、task `96ae19c`、user/AI `2f8811e`、department/team `e97e6b6`，以及 task `a1205eb`（当时 10/15、contract 失败）。其中 a1205eb 与 2f8811e 的具体结论已过期；dev 与 department/team 的计数仍分别为 10/15、7/15。DSH 会话 `9be58a86-3550-4dde-8a2b-129f99c29af9` 完成只读增量但旧会话为 read-only、无法写入；主代理已用 git show／REST 逐项交叉验证，未改权限、未重开会话。以下不是合并或部署验收。

| 历史快照（旧时点） | path / operation | 当时结论 |
| --- | --- | --- |
| dev `9967785` | 10 / 15 | 目标、日志公开接口；身份/组织事实仍为部署配置。 |
| task `96ae19c` | 6 / 8 | task-user/user-team 关系尚未交付（仅该旧时点）。 |
| task `a1205eb` | 10 / 15 | 关系实现已存在但 OpenAPI 未导出；contract 失败。 |
| user/AI `2f8811e` | 8 / 11 | 旧版本覆盖问题（已被后续 `writeIfSourceCurrent` 取代）。 |
| department/team `e97e6b6` | 7 / 15 | 组织接口；旧角色表及分页口径。 |

旧四快照合计 31/49 仅适用于该组旧时点，不是最新接口总数；a1205eb 的 10/15 与 contract 失败也不再是最新结论。

#### 当前只读结论（2026-10-17 最终增量）

- **feat-task `2cf28c8bf1a7276779e915c9d07d5f83ade48580`**：server/client JSON 相同，23 paths / 33 operations，已包含 task-user 与 user-team 端点；4 个 generated Dart 已更新。CI run [39030124521](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39030124521)：contract/backend/frontend/specs/quality-gate/pr-format success，refresh-client skipped。旧 a1205eb 的 10/15 与 contract 失败仅是该时点历史。
- **feat/ai-user-report `e028736c0ef668034c3b34026deb907c04f80a6d`**：server/client JSON 相同，18 paths / 26 operations（已吸收 dev 目标/日志的 10/15，并新增 AI/报告端点）；`InsightService` 实现 `JournalReportPort`，`JournalService` 经保存/重写触发；`AIReportRepository.writeIfSourceCurrent` 使用原子 `INSERT ... SELECT ... WHERE journal.id/content ... ON DUPLICATE KEY UPDATE`，并有 `staleResultDoesNotOverwrite` 测试，已有防旧结果覆盖措施。本轮只读未运行测试，不把旧 2f8811e 的覆盖问题当作新 head 仍未修复。CI run [39032291193](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39032291193)：contract/backend/frontend/specs/quality-gate/pr-format success，refresh-client skipped。
- **dev `9967785` 仍 10/15、department/team `e97e6b6` 仍 7/15**。各分支 CI 绿只证明各自检查通过，不表示组合合并已验收。
- 合流注意点（不作为对他人职责范围的审查意见）：Flyway V7 撞号（task V7 `task` / AI V7 `business_schema` / org V7 `user_team`）；`app_user` 的 BIGINT 对 org INT UNSIGNED；`user_team` 的 task V9 BIGINT+disabled 对 org V7 INT UNSIGNED+status；分页 task 0-based `PageResponse.hasNext` / AI-dev 0-based `PageResult.last` / org 1-based `PageResult.hasNext`；org 旧 `role_permission` 对 dev-AI `role_permissions`；task `ConfiguredOrganizationFacts` 尚待真实组织事实接入。
- 未修改任何后端，未写 GitHub 评论；公开 AI API 仍只读，但 `InsightService`、`ExternalModelClient` 生成实现确实存在。

## 2026-10-17：同步 dev 后本地发布验收

- 推送前收尾快照：代码/编号批次已提交 `704b663`（37 files），本地已 rebase 到 `dev@9967785`；检查时远端 `feat-frontend`/PR17 为 `5cdcc9b`，21 个 OpenSpec 文档随本次验收提交收尾。以下结果为本地验证，不能代替新提交的远端 CI。
- PR17 正文已实际编辑并通过格式校验，20.3 已勾选。用户随后授权推送 rebase 后的分支；远端最终 head 和 CI 结果以 PR 检查列表为准，本记录不提前宣称新 CI 已通过。

### 重编号与最终源码

- 前端活跃问题按原 Q-78～Q-82 映射重编号为 Q-94～Q-98，覆盖 QUESTIONS.md 活跃条目、README、本变更的 design/tasks/verification/coverage、源码注释、运行时 metadata 字符串及测试预期。task 分支的 Q-89～Q-93 保持原号；历史归档 Q-80/Q-81 未改。收尾前的 58 个 tracked 差异文件是历史快照；其中代码/编号批次已 commit `704b663`（37 files），21 个 OpenSpec 文档随本次验收提交入库。
- 使用 E:/flutter 自带 Dart 3.13.4 执行 `dart format lib test tool`：372 文件、0 changed；`--set-exit-if-changed` 严格检查再次通过。`flutter analyze --no-pub` 无问题。重编号后受影响的 11 个测试文件加 `test/entrypoints_test.dart` 共 228 条通过（含入口 15 条）。日志：`.cache/frontend-sync/format-r2.log`、`format-r2-strict.log`、`analyze-r2.log`、`frontend-r2-tests.log`。
- 此前 1700 条全量与 87 条真实 Chrome 场景仍对应重编号前/更早快照；本轮未重跑全量，也未重跑 Chrome。待推送后由 CI 运行最终 1699 条；当前未触发远端 CI，不能写成已在本地全量通过 1699。

### 构建与产物（最终值）

- Web release 构建在重编号后的源码上顺序重跑：`python scripts/ci/run_checks.py frontend-build` 退出 0，117.0 秒；管理端真实产物 42 份原资源、15 个 gzip 变体，入口闭包隔离通过（员工端 143、管理端 131、共享 41 个文件）；首屏静态正文上界 16,666,100 字节，低于 16 MiB（16,777,216 字节）预算。日志为 `.cache/frontend-sync/web-build-final.log`。当前 SDK 为 Flutter 3.47.5／Dart 3.13.4。
- 员工端 release APK 在重编号后的源码上重建：在 `pandora_actions` 执行 `E:\flutter\bin\flutter.bat build apk --no-pub --release -t lib/main_field.dart`，退出码 0，Gradle `assembleRelease` 用时 146.8 秒。产物 `build/app/outputs/flutter-apk/app-release.apk` 为 63,165,537 字节，SHA-256 为 `1A836DBF4BB769AC9DDCAC8E63A1F1A14C4B1102E08430A4CF6ED173B6087490`。日志为 `.cache/frontend-sync/apk-build-final.log`。首轮已接受的 63,165,537 字节／`C42A05D7...` 是重编号前快照，最终值以本条为准。
- 以 Android SDK build-tools 36.0.0 的 `aapt2.exe`（2.20-13193326）执行 `dump permissions`，确认 APK 含 `android.permission.INTERNET`；输出存 `.cache/frontend-sync/apk-permissions-final.txt`，结构化证据存 `.cache/frontend-sync/apk-verification-final.json`。应用 ID 仍为 `com.example.pandora_actions`，未改应用 ID 或签名配置。
- 真实 Web JAR 在最终静态源上重建：在 `pandora_server` 执行 `mvnw.cmd -B -ntp -DskipTests package`，退出码 0，`BUILD SUCCESS`，用时 12.050 秒。`-DskipTests` 跳过测试执行（仍编译 12 个测试源文件），因此本次打包不作为新测试结果。产物 `target/server-0.0.1-SNAPSHOT.jar` 为 112,125,240 字节，SHA-256 为 `CCFF8224D07ED031C215D41E87A106B20BE597640B2C52252FB51CD8674C0DF3`；日志为 `.cache/frontend-sync/maven-package-final.log`，打包证据为 `.cache/frontend-sync/maven-package-evidence-final.json`。最终 JAR 与首轮字节相同；本轮字段重编号未改变管理端 Web 产物。
- 用 Python 3.13.13 的 `zipfile`／`hashlib` 只读核对 JAR 的 `BOOT-INF/classes/static/admins/`：JAR 内与静态源目录均有 58 个文件，58/58 逐字节一致，缺失、额外、内容不一致均为 0。58 个文件由 42 份原资源、15 个 gzip 变体和 `admin-web-assets.json` 清单组成；静态源目录合计 84,315,401 字节（42 原资源 60,285,189 字节、15 个 gzip 24,016,044 字节、清单 14,168 字节）。
- 清单复核：42 个原资源的大小与 SHA-256 全部匹配，15 个 gzip 变体的压缩字节哈希及解压后哈希全部匹配，`.last_build_id` 也列入清单并与源文件一致。脚本为 `.cache/frontend-sync/verify_jar_assets.py`，完整文件清单与哈希证据存 `.cache/frontend-sync/jar-verification.json`；首轮证据保留为 `jar-verification-round1.json`。
- 关键资源字节：`main.dart.js` 3,006,055 → 878,534；Chromium CanvasKit Wasm 5,428,806 → 2,059,127；NotoSansSC 17,773,244 → 11,277,057。JAR 核对仅证明打包内容与静态源一致，不等同于服务启动、镜像部署或 HTTP 运行验收；本轮未启动服务、未部署镜像、未改凭据。

### 回归与边界

- 重编号前共享前端检查退出 0：格式检查 372 个文件为 0 变化，静态分析无问题，1700 条常规测试通过；随后仅删除 1 条恒真断言并单独执行入口测试 15 条。该 1700 条是早先快照结果，本轮重编号后只重跑受影响 228 条，未重跑最终全量；待推送后由 CI 运行最终 1699 条，当前未触发远端 CI，因此不得写成已在本地通过 1699 条。
- 收尾时仅校正 `UnavailableProfileRepository` 的不可见诊断文字，去除注释中重复的 Q-96，并把“服务端契约按 Q-96 后置”改为“具体 API 绑定按 Q-96 后置”；精确依赖该诊断的 `test/field/profile/profile_models_test.dart` 同步后 **27 条通过**。该校正发生在既有 release 构建之后，按用户要求未重跑编译，故上述 APK/Web/JAR 数值对应校正前源码，不宣称包含该最后文字校正。
- 基础设施 86 项中 85 项通过、1 项因 Windows 文件符号链接权限跳过；后端 `verify` 58 项中 37 项执行通过、21 项 MySQL 测试按环境开关跳过；OpenSpec 严格检查 52 项通过（`openspec validate --all --strict`，日志 `openspec-all-strict-final.log`）。跳过项按环境原因如实保留，不表述为相应测试全部通过。
- 当前只读契约与合流接缝集中见上文“后端 API 只读成型度”；各分支 CI 绿不等同组合合并验收，旧 a1205eb 的 10/15/contract 失败与 2f8811e 的覆盖问题均已显式标为历史。
- 后端 API 结果沿用上文只读审查，不新增业务审查。公开 AI API 仍只读，但 `InsightService`、`ExternalModelClient` 确实已有生成实现；task/AI 最新只读结论见上文。页面具体 API 绑定仍按 Q-96 后置，生产入口无 Mock、演示登录或假保存。
- 本轮 DSH 在用户授权的 `danger-full-access` 下完成问题重编号、APK／JAR 本地构建、只读核对、收尾诊断文字校正与验收文档写入；主代理负责分批提交、PR 正文编辑及获授权后的分支推送。除获授权的前端编号引用、验收文档、缓存日志／脚本和标准 ignored 构建目录外，本次文档及编号修正未修改业务逻辑、API 契约、生成客户端、后端文件或构建脚本。
