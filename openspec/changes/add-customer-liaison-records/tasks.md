# Tasks

## 1. 数据事实与只读仓储

- [X] 1.1 按 design D-A1 修订未发布 `liaison` 迁移：`id/customer_id/author_user_id/liaison_at/content`，`author_user_id BIGINT NOT NULL` 外键 `app_user(user_id)`，客户外键、`(customer_id, liaison_at, id)` 索引、作者外键支撑索引和 1–4000 码点内容约束；不新增作者姓名快照、附件、历史、通知或 createdAt/deletedAt。dev 已合入 `V62__single_admin_account.sql`，本变更迁移已重编号为当前可用 `V63__customer_liaison.sql` 并保留单管理员 V62；已应用旧 V62 的局部测试库可重建，不新增兼容迁移/回填/备份。用真实 MySQL 迁移后核对列、索引、外键和约束。
- [X] 1.2 新增只读 `Liaison` 实体（含 `authorUserId`）与 `CustomerLiaisonRepository`：只提供 `countByCustomerId` 和带作者分页查询；将现有 `findByCustomerIdOrderByLiaisonAtDescIdDesc` 替换为 `findPageWithAuthorName`，不保留无姓名旧方法；分页查询一次 `left join User` 投影 `realName`，不暴露 save/delete/update，不逐条查询用户或 N+1。
- [X] 1.3 扩展并运行 `CustomerLiaisonMysqlTest`，覆盖 `backend--customer-liaison` →「对接记录最小字段与稳定排序」→「最小字段往返」「作者投影与历史可见性」「同毫秒排序」「正文完整返回」及「客户对接记录只读分页」→「只读查询」；断言六项字段（含 `authorUserId`/`authorName`）、作者正确对应、同页多作者、离职作者仍显示、空白姓名回退用户 ID、姓名按当前用户事实投影、同毫秒 id 倒序、4000 码点/空串边界、只读不写库。

## 2. 读取服务、授权与 HTTP 契约

- [X] 2.1 在 `CustomerOperations` 抽取 `requireVisibleCustomer(actor, customerId)` 并让客户详情 `get` 复用：`cust view=mng` 校验客户存在；其他在职人员先校验本人当前有效 `customer_user`，无关系 403，避免泄露客户存在性；由 2.4 的授权用例验证。
- [X] 2.2 新增 `CustomerLiaisonService` 与 `GET /api/customers/{id}/liaisons`：使用统一 `PageResult`、默认 size 20、范围 1–100；返回 `id/customerId/authorUserId/authorName/liaisonAt/content`；`authorName` 由一次分页 join 投影，空名回退 `authorUserId`，不逐条请求用户；空集合、末页、非法分页和字段投影按契约处理；查询不得写库。验证 `backend--customer-liaison` →「客户对接记录只读分页」→「分页与排序」「空集合与末页」「只读查询」。
- [X] 2.3 在 `CustomerDtos` 增加 `LiaisonItem`（含 `authorUserId`/`authorName`），导出 OpenAPI 并确认生成契约包含 `customerId`、作者字段、UTC 毫秒 `liaisonAt` 和分页字段；不手写第二份机器契约。
- [ ] 2.4 扩展并运行 `CustomerLiaisonHttpTest`，覆盖 `backend--customer-liaison` →「对接记录读取沿用客户详情授权」→「创始人与普通关联读取」「授权撤销或到期即时拒绝」「越权与不存在不泄露」「作者身份不授予额外权限」，以及「客户对接记录只读分页」→「空集合与末页」「分页与排序」；断言 `mng` 全量、普通关联人的 403/失权、404 不泄露、作者无关系仍 403 和响应作者字段。当前无 `revoke_at`，到期联验待 `add-customer-authorization-expiry`，不削弱原测试场景。

## 3. 共享生成客户端与 APP 数据层

- [X] 3.1 基于更新后的 OpenAPI 重新生成共享 API 客户端，确认 `apiCustomersIdLiaisonsGet`（生成后的实际方法名）存在且 `CustomerLiaison` 映射包含 `customerId`、`authorUserId`、`authorName`；不修改生成器配置；由 3.3 的契约映射用例验证。
- [X] 3.2 更新 `pandora_actions/lib/field/features/customer/customer_models.dart`：`CustomerLiaison = ({int id, int customerId, int authorUserId, String authorName, DateTime liaisonAt, String content})`；`customer_projection_codec.dart` 映射作者字段；`customer_repository.dart` 增加 `listCustomerLiaisons`；`api/customer_api_repository.dart` 接入生成客户端并保留原始 envelope 解码。
- [X] 3.3 扩展并运行 `pandora_actions/test/api_field/customer_api_repository_test.dart` 的 liaison 用例，验证 `GET /api/customers/{id}/liaisons` 路径、分页参数、`customerId`/`authorUserId`/`authorName` 映射和空 items；对应 `frontend--field-customer-detail` →「客户详情底部对接记录列表」→「分页、空态与失败」的数据层部分。

## 4. APP 客户详情底部列表

- [X] 4.1 在真实页面 `pandora_actions/lib/field/pages/field_customer_detail_page.dart` 的 `FieldCustomerDetailPage` 现有 `_LiaisonSection`/`_LiaisonTimelineRow` 上调整左侧窄时间轴：64px 左栏 + 4px 间距，日期文字本身作为节点、水平中心在 x=32 竖轴上，竖线在日期文字带上下分段留出真实缺口，不另画 4–6px 圆点、不用不透明遮罩；自然行高度 + `IntrinsicHeight`/局部线段，不新建平行页面/路由/timeline 框架/滚动同步器/全局状态/observer；复用 `CustomerDetailController.collection` 做客户切换/失权代际隔离；由 4.3 的页面测试验证。
- [X] 4.2 实现列表行与卡片缺口：显示对接时间（本地 `yyyy-MM-dd HH:mm`）、作者姓名与两行摘要；时间旁作者次要文本折叠/展开均可见；左侧日期文字小字号完整显示 `yyyy-MM-dd`，中心与竖轴重合，节点行竖线上下分段且文字区无遮挡；在 `pandora_actions/lib/core/ui/cheerful_sketch_border.dart` 给 `CheerfulCardShape` 增加可选 `gapOffset` 并传播 `copyWith`/`scale`/`lerp`/`paint`，默认 null 保持居中；仅在 `_LiaisonRow` 复制当前主题 shape 时指定 `gapOffset: 21`，新增 `liaison-card-{id}`，缺口中心与日期/时间头部同 y，折叠/展开/长姓名增高不随卡片居中，其他 Card 不传 offset；节点对齐同日最末头部，跨页合并/新日期/失败保留逻辑不变；左侧总占位约 64+4px、右侧卡片至少增宽 20px；时间轴浅色低对比 1 logical px 并适配深色，不新增维护/删除/导入、按作者操作入口、独立圆点或服务端日期字段/请求。
- [X] 4.3 扩展并运行 `pandora_actions/test/field/customers/customer_liaison_test.dart`，覆盖 `frontend--field-customer-detail` →「客户详情底部对接记录列表」→「列表折叠与行内展开」「作者姓名与历史作者展示」「左侧日期时间轴与同日合并」「对接卡片缺口固定顶部」「分页、空态与失败」「切换客户与失权隔离」「正文完整展示」；时间轴用实际 Flutter 几何、颜色和节点数断言日期文字中心与竖轴重合、竖线两段与文字矩形不相交且缺口非遮罩、无独立圆点、左栏 64+4px、完整日期真实中文字体不截断且不覆盖卡片、右侧卡片增宽、同日最末头部对齐、跨页/失败/展开布局及浅色细线与深色主题；新增卡片缺口测试：测试文件内 `RecordingCanvas implements Canvas`（`noSuchMethod` 兜底未用方法）覆盖 `drawPath`，捕获 `Card.shape.paint` 真正绘制的票券 `Path`，用 `Path.computeMetrics()` 采样左右内凹顶点，断言折叠/展开/64 字长姓名后左右缺口 y 均为 `cardTop+21` 并与日期中心一致、不随高度居中，默认 shape/其他 Card 仍居中；不调用 `getOuterPath`、不新增生产测试 API，不能只检查 `gapOffset` 参数；保留作者、展开、分页、切客户与失权断言。

## 5. 回归验证

- [X] 5.1 运行 `openspec validate add-customer-liaison-records --strict`，并运行 `CustomerLiaisonMysqlTest`、`CustomerLiaisonHttpTest`、`customer_api_repository_test.dart`、`customer_liaison_test.dart`；确认无新增写接口、无删除能力、响应与 APP 模型均含 `customerId`/`authorUserId`/`authorName`，作者姓名不是持久化快照，左侧日期时间轴按本地日期分组且无服务端日期字段/额外请求，且不改动本轮范围外的主规格、通知或导入逻辑。
