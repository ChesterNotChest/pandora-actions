# OpenSpec 规格目录

命名规则见 [procedure--spec-naming](specs/procedure--spec-naming/spec.md)。主规格按四类前缀组织：`backend--` 为业务表模块的完整合同，`standard--backend-` 为后端公共技术标准；前端按页面分工，流程与跨端约定独立。

当前共 54 份主规格，其中 14 份后端业务模块、7 份后端技术标准。登录、密码、会话及失败防护统一归 [用户模块](specs/backend--user/spec.md)；职位权限与管理端登录规则归 [权限模块](specs/backend--role-permission/spec.md)；日志保存与报告失败的衔接由 [日志模块](specs/backend--journal/spec.md) 定义，[报告模块](specs/backend--ai-report/spec.md) 引用。两端共用的视觉标准统一归 [前端视觉标准](specs/standard--frontend-visual-style/spec.md)，员工端页眉与下拉刷新等交互归 [员工端统一交互](specs/frontend--design-language/spec.md)。

本轮合并已统一权限至 backend--role-permission，报告至 backend--ai-report；旧裸名、重复权限及旧分析机制不再作为活动规格。原 frontend--field-task 已退役：全任务浏览归 frontend--field-calendar 的月周日视图，完整详情归 frontend--field-task-detail，日志入口另一面改为 frontend--field-personal-top-tasks。历史归档保持原样，当前规则以对应主规格为准。

| 规格 | 用途 |
|---|---|
| [backend--ai-report](specs/backend--ai-report/spec.md) | 定义 AI 分析报告这一张实体表的标识、内容与持有者，以用户和日期确定报告唯一粒度，并规定生成画像与建议所需的输入 |
| [backend--comment](specs/backend--comment/spec.md) | 定义任务与个人日志共用的评论实体、目标类型、正文、作者、分页、发表及所有评论不可删除规则；评论可见范围继承目标资源，独立于原文、任务状态与报告生成 |
| [backend--department](specs/backend--department/spec.md) | 定义部门这一张实体表的标识、名称和负责人，以及创始人建立部门并任命负责人的行为 |
| [backend--goal](specs/backend--goal/spec.md) | 定义目标这一张实体表的业务字段、进行中/已归档两态状态及读取、编辑、归档合同；公司十大目标由独立有序配置选取并接入员工主页 |
| [backend--journal](specs/backend--journal/spec.md) | 定义逐天日志这一张实体表的身份、原文和创建人，以人和日期确定唯一记录 |
| [backend--role-permission](specs/backend--role-permission/spec.md) | 定义职位—权限实体关系这一张配置表的记录形式、权限实体三段语义及权威矩阵，作为各业务表判定访问的共同配置来源 |
| [backend--tag](specs/backend--tag/spec.md) | 定义任务与个人日志共用的标签实体、颜色值与公司级管理合同；标签定义仅由创始人维护，引用随定义修改而更新，删除解除标记但不删除业务目标 |
| [backend--tag-target](specs/backend--tag-target/spec.md) | 定义标签到任务或个人日志的多对多标记关系、编辑资格、重复操作与所选顺序；顺序决定任务标签颜色，并须在保存、刷新、跨设备与并发操作后保持一致 |
| [backend--task](specs/backend--task/spec.md) | 任务表的字段、五状态及上级审核合同：创建按起始层进入待审核或进行中，严格较高职位审核接受或驳回，创建者申请关闭进行中任务、严格上级审核通过或驳回；保留来源派生与起止时间约束，任务优先级概念与字段已废除；查询排序、完成率分子与分母口径已确认，进度以状态表达 |
| [backend--task-user](specs/backend--task-user/spec.md) | 定义任务—用户关系这一张关联表的记录粒度、两端标识与多对多语义，并承载个人十大任务的展示顺序；后端已实现关联人读写、主页前十条、候选分页与个人名单读写，用户与组织事实复用共享模块 |
| [backend--team](specs/backend--team/spec.md) | 定义团队这一张实体表的标识、名称与负责人，以及团队创建与负责人任命按团队权限判定的行为；团队归属一个部门，部门老总管理下属团队及负责人，团队长维护本团队成员 |
| [backend--user](specs/backend--user/spec.md) | 用户模块：资料与人员生命周期，以及登录、密码、会话和登录失败防护；职位权限与管理端登录规则引用权限模块 |
| [backend--user-department](specs/backend--user-department/spec.md) | 定义用户—部门关系这一张关联表的两端标识和多对多归属，以独立记录支持同一用户加入多个部门 |
| [backend--user-team](specs/backend--user-team/spec.md) | 定义用户—团队关系这一张关联表的用户与团队标识、多对多成员归属，以及团队长维护本人负责团队成员关系的行为；后端已实现成员维护与双向分页读取，用户与团队事实复用共享模块 |
| [frontend--admin-goal](specs/frontend--admin-goal/spec.md) | 管理端目标管理页：公司十大目标展示配置与未结束目标池两个列区，独立保存有序配置，并提供新建、编辑与归档 |
| [frontend--admin-goal-archive](specs/frontend--admin-goal-archive/spec.md) | 管理端归档目标页：只读查看已归档目标，查询按目标查看权限放行而与编辑权限分开，本轮不提供恢复、编辑或删除 |
| [frontend--admin-home](specs/frontend--admin-home/spec.md) | 管理员登录后的首页与统计信息：展示在岗人数、部门数、团队数、目标数与绿墙五项真实计数，只在读取时跨来源聚合；个人「我的」页统计按当前自然月口径独立计算 |
| [frontend--admin-organization](specs/frontend--admin-organization/spec.md) | 管理端组织架构页按部门、下属团队、负责人及成员呈现树形关系 |
| [frontend--admin-personnel](specs/frontend--admin-personnel/spec.md) | 管理端人员管理页面保留列表与人员生命周期入口，用户资料与服务端权限来自 backend--user；不再展示、录入或编辑职称，不建立职业序列或晋升通道结构 |
| [frontend--admin-shell](specs/frontend--admin-shell/spec.md) | 管理端跨页面共用的左侧导航与右侧工作区，保留目标管理入口，移除 Web 任务管理；Web 名义上服务管理员，登录不按职位拦截，资源操作仍按权限矩阵判定 |
| [frontend--admin-system](specs/frontend--admin-system/spec.md) | 管理端现有 /system 系统信息页：列出运行平台、构建模式与渲染器信息，并可返回首页 |
| [frontend--client-entrypoints](specs/frontend--client-entrypoints/spec.md) | Flutter 双入口与共享目录边界，以及管理端 release 构建、首屏传输预算和冷暖浏览器加载验收 |
| [frontend--design-language](specs/frontend--design-language/spec.md) | 员工端跨页面共用的呈现与交互约定 |
| [frontend--field-ai](specs/frontend--field-ai/spec.md) | 员工端 AI 分析页面保留任务与日志客观数据，分别展示个人画像、近期建议和职业规划建议；各板块默认原文摘要，独立展开或收起，全文采用统一阅读层级 |
| [frontend--field-calendar](specs/frontend--field-calendar/spec.md) | 员工端视图页面以任务为内容，提供月、周、日三级子视图：月格最多三个任务行、更多以下方省略号提示，支持年月确认选择与按需出现的「回到本月」；周与日点任务项进入完整详情并逐级返回 |
| [frontend--field-home](specs/frontend--field-home/spec.md) | 员工端主页保持公司目标、公司任务、个人关联任务和近期日志四宫格；四格为不可内滚动的固定预览，任务先进入全屏板块再进详情，日志进入全文，溢出以 `+n` 提示，任务主体按首个有效标签着色；顶部保留新建入口与独立待审核铃铛 |
| [frontend--field-home-expanded](specs/frontend--field-home-expanded/spec.md) | 定义从员工端首页四宫格进入的全屏板块页面：目标完整阅读、两类任务列表与今天日志全文；沿用原板块数据范围与权限，允许纵向阅读并承接任务详情导航，返回时逐级恢复来源和查看位置 |
| [frontend--field-journal](specs/frontend--field-journal/spec.md) | 日志页面保留当天编辑、全部历史摘要倒序滚动，全文支持本人近三天日志修改、窗口外只读，恢复用户手动引用任务，引用不依赖 AI 拆解、不生成衍生日志条；翻转的另一面是个人十大任务，本页不再承载任务列表 |
| [frontend--field-navigation](specs/frontend--field-navigation/spec.md) | 员工端跨页面共用导航与日志入口的双面切换：日志面呈现当天编辑和历史阅读，全文支持近三天修改，另一面为个人十大任务且翻转控件带文字说明；未选中的顶层页不产生常驻加载态与无效请求 |
| [frontend--field-personal-top-tasks](specs/frontend--field-personal-top-tasks/spec.md) | 日志入口翻转的另一面：本人从有效关联任务中自选最多十条并持久保存展示顺序，标题进入既有完整详情页；不承接全任务浏览、过滤或创建 |
| [frontend--field-profile](specs/frontend--field-profile/spec.md) | 我的页面保留个人信息与修改入口、确认退出登录，活跃度与工作量按当前自然月真实数据统计；取消职称和晋升通道 |
| [frontend--field-tag-management](specs/frontend--field-tag-management/spec.md) | 定义 App 内供创始人维护共享标签的独立页面及颜色编辑流程：真实持久化的创建、改名、改色和删除；其他用户通过任务与日志选择标签，不显示不可执行的管理入口 |
| [frontend--field-task-overview](specs/frontend--field-task-overview/spec.md) | 视图页眉进入的授权任务三列表格（名字、标签、关联人），后两列最多两个及 +n；分类下拉同行横滑，组合状态、范围、时间与关键词服务端分页 |
| [frontend--field-task-detail](specs/frontend--field-task-detail/spec.md) | 独立任务详情页面呈现名称、详情、关联人、截止时间及真实四状态，进度直接显示真实状态，不换算百分比；不恢复日志条、职称或已废除的任务优先级与紧急程度，任务审核与终止遵循后端合同 |
| [procedure--ci-pipeline](specs/procedure--ci-pipeline/spec.md) | 流水线怎么跑：编译在流水线完成而部署目标不承担编译、客户端产物先于服务端打包、镜像在部署目标构建、凭据不落版本库，以及任一阶段失败即阻断后续 |
| [procedure--prototype-workflow](specs/procedure--prototype-workflow/spec.md) | 每次需求修改后检查规格对齐并将未决问题登记到 QUESTIONS.md；原型这一整套做法：规格与未决问题只留在 master、代码单向流向原型分支、原型按正式内容构建并连真实后端、员工端 APK 由本机构建而持续集成只覆盖服务端与管理端 Web、不审不查的豁免只到原型为止，以及它在未决问题清零后如何结束 |
| [procedure--spec-naming](specs/procedure--spec-naming/spec.md) | 规格库自身的命名、分类与迁移规则：四类门类前缀、后端一表一规格、前端一页一规格、公共能力独立、只依已确认内容划分，以及迁移记录与历史归档的要求 |
| [standard--api-read-pattern](specs/standard--api-read-pattern/spec.md) | 跨两端共用的读取合同：集合读取按场景返回分页摘要、单对象读取返回详细获取，并规定同一资源权限、稳定排序、分页结束、空结果与不存在的判据；不限定方法命名 |
| [standard--backend-admin-web-hosting](specs/standard--backend-admin-web-hosting/spec.md) | 管理端 `/admins` 同源静态托管、预压缩协商、缓存及版本更新、深链与缺失资源边界，以及最终镜像 HTTP 验收 |
| [standard--backend-api-contract](specs/standard--backend-api-contract/spec.md) | 接口定义如何只有一份且不漂移：契约由服务端实现派生并随版本库提交，两端据此生成客户端而不手写，导出与生成的链路本身由持续集成把关 |
| [standard--backend-containerized-deployment](specs/standard--backend-containerized-deployment/spec.md) | 服务端的部署形态：单一容器同时承载接口与管理端产物、镜像不含构建工具链、配置经环境变量注入、内存受限运行、数据库不对公网暴露、数据持久化，以及容器的健康检查 |
| [standard--backend-data-access](specs/standard--backend-data-access/spec.md) | 服务端与数据库之间的那层规矩：连接池按环境区分，数据形状按其变更原因分处 `schema/`（实体）与 `requests/`（通讯形状），表结构只由版本化迁移脚本演进 —— 应用启动时不建表、不改表 |
| [standard--backend-data-model-common](specs/standard--backend-data-model-common/spec.md) | 全体实体共同适用的逻辑删除与多公司预留约束 |
| [standard--backend-server-foundation](specs/standard--backend-server-foundation/spec.md) | 服务端的地基：分层的目录结构与各层职责、所有业务接口共用的统一响应体、集中且不泄露内部信息的异常处理、健康检查端点，以及按环境分离的配置 |
| [standard--backend-transport-security](specs/standard--backend-transport-security/spec.md) | 对外流量的加密：以 TLS 提供服务并拒绝明文、证书自签名且 SAN 含实际访问地址、证书与口令经挂载与环境变量注入而不进镜像，未注入时行为与引入本能力前一致 |
| [standard--client-certificate-trust](specs/standard--client-certificate-trust/spec.md) | 客户端如何信任服务端证书：系统信任的正常证书链照常通过、固定主机按证书 SHA-256 指纹校验、非固定主机不额外放行自签证书、Web 交由浏览器校验而不假称指纹固定，以及固定值随证书轮换联动发布与验证入口 |
| [standard--code-style](specs/standard--code-style/spec.md) | 仓库级的提交、脚本与业务规格书写规范：提交信息的内容与格式、保证规范生效的 Git 钩子、脚本入库时的换行与执行位，以及后端业务按表、前端业务按页面的 SPEC 粒度 |
| [standard--codearts-traceability](specs/standard--codearts-traceability/spec.md) | backend/frontend 主规格末尾的 CodeArts 需求项链接、跨模块页面归属、待录入状态与双向追溯维护 |
| [standard--pull-request-format](specs/standard--pull-request-format/spec.md) | 规定团队 PR 如何表达本次新增与修复，让模板和自动校验共享清晰边界；栏目不要求凑数，自动检查负责结构，评审继续确认描述是否符合实际变更 |
| [standard--frontend-visual-style](specs/standard--frontend-visual-style/spec.md) | 两端共用的纸面与柔和手账视觉语言：浅深双主题色板、NotoSansSC 文字层级、手绘轮廓、图标系列、组件状态、尺寸档位和本地视觉资源统一维护；参考图内容不转为业务要求 |
| [standard--repo-layout](specs/standard--repo-layout/spec.md) | 仓库自身的形状：顶层只留三个目录、客户端工程同时承载两端、忽略规则覆盖三套工具链 |
| [standard--scope-boundaries](specs/standard--scope-boundaries/spec.md) | 系统做什么、不做什么：以汇总展示既有信息为主、只服务内部人员、提供任务上级审核、不做通用流程执行与地图，排期只呈现；并定下单公司前提下预留多公司余地、权限按职位角色判定这两条边界 |
| [standard--self-contained-build](specs/standard--self-contained-build/spec.md) | 无外网可用的架构约束：引擎与中文字形随产物分发，字体优化保留覆盖，Web 大资源构建期预压缩；仅服务端 AI 报告可按部署期配置调用外部模型，持续集成守住资源与入包要求 |
| [standard--test-coverage](specs/standard--test-coverage/spec.md) | 定义 Java 与 Flutter 回归测试执行后的代码覆盖率记录、有效范围及基线使用方式，帮助团队发现缺少测试的代码；指标独立于测试断言和业务场景正确性，避免把报告数字当成验收完成 |

## 任务进度与归档入口（2026-10-21）

当前需求以 `specs/` 主规格为准；change 中的 proposal、delta、任务清单及验证文件记录当时过程，不能覆盖后续主规格。归档表示记录收口，不表示新一轮运行验收、独立质量审查或市场准入已通过。

- [活动任务与归档索引](changes/README.md)：当前活动记录、历史验收限制及分批归档入口。
- [全部历史归档](changes/archive/)：历史正文与证据不删除、不追改；本次归档各带 `archive-review.md` 记录同步与替代依据。
