# Design

## Context

基于 dev `d907d3c1`。十张 1600×1000 SVG 位于 `openspec/reference-assets/admin-ui-redesign-v2/svg/`，取代原拼图。画面数与路由数不同。下表按 `pandora_actions/lib/admin/` 中的 `shell/admin_routes.dart`、`admin_nav.dart` 和各页实际行为取舍，路径省略部署前缀 `/admins`。

| SVG | 入口或状态 | 实施与验收边界 |
| --- | --- | --- |
| 00-login | /login | 在 `core/auth/login/shared_login_page.dart` 的 SharedLoginPage 内按 LoginVariant.admin 分栏，共用表单、验证、密码显隐、认证和准入。窄屏改为上下布局。 |
| 01-goals | /goals | 配置与目标池并排，保留十槽、三横把手、移出、撤销与保存。 |
| 02-customer-import | /customer-import | 复用导入工具栏和可编辑预览。接入原首页四项计数，指标刷新与导入草稿独立。 |
| 03-personnel、03b-personnel-contract | /personnel 的详情与合同窗格 | 左表保持选中，右侧原位切换，保留历史、草稿与 PDF 流程。不凭样例添加月历或角色编辑。 |
| 04-organization、04b-org-archive | /org 及部门归档弹窗 | 组织树与用户池分区。归档只读查阅任务及版本，不新增任务管理入口。 |
| 05-goal-archive | /goals/archive | 目标管理子页，保留父项高亮、层级面包屑及返回。 |
| 06-audit | /audit | 保留自动分页和独立统计区。按截图反馈，点击查看后同页左表右详情，窄屏原位切换。06 截图展示已选记录。每页手选与认证防护不在本次范围。 |
| 07-task-history | /task-history | 以等宽三列、显式选择、恢复确认框为准。图中列宽、预选和示例计数不改变业务。 |
| 兼容地址 | / | 准入后替换为 /goals，无独立首页、截图或数据请求。 |

## Goals / Non-Goals

统一桌面信息层级且保持各端原有能力。SVG 仅供评审，不打包为页面、不导入样例数据、字体或纹理滤镜。保留现有业务深链和服务端授权，不新建风格选择、业务端点或员工端视觉变体。

## Decisions

1. 八项规格共享一套外观与跨页验收，保留一个 change，分基础框架和业务工作区实施。拆开发布会让登录、主题与主规格在中间阶段相互矛盾。
2. 在 admin_app.dart 已有 AppTheme 接线中原地更新 AppColors.adminLight，明暗共用 VisualBrightnessController 和原 store。将 admin_nav_rail.dart、admin_work_area.dart、账户边框和导入按钮等硬编码外观改为共享语义角色，禁止页面局部 Theme 或新色板。共享组件按当前端与亮度解析，用管理端主题标记统一明暗轮廓，深色保留原色板和图标，明暗切换不变更控件占位和布局。登录双栏在深色沿用布局，员工端布局独立。
3. 管理端两种亮度统一使用直角工作区外框、导航、表单、标签和操作控件，日志统计独立卡及内部汇总保留业务圆角。浅色使用主分区深色顶线与浅色内部分隔线，线性图标以 Dart 原生绘制，不打包参考图或裁片。保留人员合同提醒列，文案与可见性来自现有权限和服务端提醒。参考桌面侧栏宽 232、内容起点 x=276、常见栏距 24。白底 #FFFFFF、侧栏 #F4F4F4、墨色 #111111、细线与灰绿、灰蓝、陶红点缀。低对比样例色只作装饰，按合成后背景检查文字 ≥4.5:1、操作图形与焦点 ≥3:1。标题遵守现有 36 上限，登录沿用 headlineMedium，不照搬 48 字号。常规操作视觉高度 ≤28，PaperIconButton 视觉 28、命中 44 或 48。表格不随之压缩。保留导入首列 X 的专用语义和尺寸规则。大字增高、重排和局部滚动，禁止整页缩放。
4. PR #133 已归档到 `openspec/changes/archive/2026-12-13-move-customer-excel-import-to-web`，再按 `372178ba` 后的 frontend--admin-customer-import 核对 features/customer_import/customer_import_page.dart。固定表头、4 逻辑像素内边距、字号 14、匹配浅绿、未匹配无特殊底色、类型和备注原位编辑、排除与重新预览都优先于图稿。保留独立预览动作、空态说明与 FORBIDDEN 清理。导入不展示下单时间，不引入客户查询。
5. 详情选择由 AuditTable 按当前记录维护。普通字号可用宽度达到 1200 时分栏，详情独立纵向滚动，列表在不足时局部横滚。小窗口或放大字号可同页切回列表。保留筛选、分页、统计和滚动位置；结果更换或失权时清除旧详情。快照按 audit_snapshot_labels.dart 静态表补充中英文对照，原键、原值、差异和脱敏复制保持不变，不用数据库标识补足图中示例。组织原浅蓝和日志蓝卡由对应 delta 替换。日志主规格同时写有“上方”和首屏分页后下滚查看统计，按实际渲染顺序统一为列表下独立圆角卡，首屏保留统计标题。保留热力图红绿业务语义、现有统计接口、自动分页和脱敏详情。生产 AuditFilterBar 启用 autoPageSize，第七格仅提示自动容量，替换旧手选 20/50/100 条款。按 AuditController.fitPageSize 用旧页码乘旧容量再整除新容量确定零基页码。

6. 在 admin_routes.dart 的会话检查与准入守卫之后，只把根地址和已准入的 /login 重定向至 /goals。admin_app.dart 的登录回调、页面绑定和返回兜底共用目标管理落点。根地址保留匹配但不挂载 AdminHomePage。更新 AdminNav、路由能力映射和 AdminShell 的首页特判，统一标题、面包屑和活动项。按图取消单独的目标分组，保留主规格品牌 Pandora。未准入仍先走原登录或初始化流程，已准入刷新深链不丢路径与查询串。
7. 用 admin_page_dependencies.dart 和 admin_page_bindings.dart 把原 BackendAdminHomeRepository 四个计数方法注入客户导入。只枚举 HomeMetricId.countMetrics，替换旧控制器首次读取、刷新和重试对全部五项的遍历。保持原 GET /api/users/active-count、/api/departments/count、/api/teams/count、/api/goals/count 的解析和单项错误，不再调用 /api/journals/green-wall。后端日志聚合与审计统计 API 继续可用。
8. 指标在已准入且页面可见时加载，手动刷新整组、失败单项可重试，无后台轮询。更新时间按本轮最后一次成功接收的计数显示，部分失败明确标记，全部失败不伪造时间。以会话、页面生命周期和请求代次丢弃迟到响应。刷新不销毁 CustomerImportPage 或重选文件。单项指标拒绝只影响该项；导入 FORBIDDEN 沿用整页无权态，清除指标与草稿，旧响应不能重新填充。切换账号清空两区后按新会话重新加载。

## Risks / Trade-offs

- frontend--admin-home 退役七条旧要求，仅保留旧根地址的兼容行为。四项计数展示迁至 frontend--admin-customer-import，来源模块不变。官方同步时一并更新保留在要求块之外的 Purpose、Scope、边界与追踪说明，保留 CodeArts 链接及历史归属，明确退役去向，避免主文仍宣称五项必显。外壳紧凑控件和标题基准中的历史首页示例不生成新页面，约束覆盖客户导入。
- 旧测试固定侧栏、账户边框、工作区颜色和登录品牌位置。实施时替换过期外观断言，保留共享表单、失败关闭和状态隔离检查。主规格及 sidecar 仅在官方同步阶段更新。
- 同步前复查组织 API 实际绑定、optimize-admin-web-loading 的资源加载边界、客户导入和并行改动。不得为截图预取未打开页面或恢复已删除字段。
- 桌面稿没有深色和窄屏状态。执行测试计划矩阵，采集十图和关键变体，请用户审核实现截图后再提交实现、同步与归档。
