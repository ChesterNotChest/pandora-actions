# Tasks

## 1. 数据事实与只读仓储

- [ ] 1.1 按 design D-A1 新增 `liaison` 前向迁移：`id/customer_id/liaison_at/content`、客户外键、`(customer_id, liaison_at, id)` 索引和 1–4000 码点内容约束；迁移序号按当前 head 取下一个可用值，不新增作者、附件、历史、通知或 createdAt/deletedAt。用真实 MySQL 迁移后核对列、索引、外键和约束，迁移脚本可重复启动由 Flyway 版本保证。
- [ ] 1.2 新增只读 `Liaison` 实体与 `CustomerLiaisonRepository`：只提供 `countByCustomerId` 和按 `liaison_at DESC, id DESC` 分页查询，不暴露 save/delete/update；完成仓储实现后由 1.3 的真实 MySQL 用例验证。
- [ ] 1.3 实现并运行 `CustomerLiaisonMysqlTest`，覆盖 `backend--customer-liaison` →「对接记录最小字段与稳定排序」→「最小字段往返」「同毫秒排序」「正文完整返回」及「客户对接记录只读分页」→「只读查询」；断言四项字段（含 `customerId`）、同毫秒 id 倒序、4000 码点/空串边界、只读不写库。

## 2. 读取服务、授权与 HTTP 契约

- [ ] 2.1 在 `CustomerOperations` 抽取 `requireVisibleCustomer(actor, customerId)` 并让客户详情 `get` 复用：`cust view=mng` 校验客户存在；其他在职人员先校验本人当前有效 `customer_user`，无关系 403，避免泄露客户存在性；由 2.4 的授权用例验证。
- [ ] 2.2 新增 `CustomerLiaisonService` 与 `GET /api/customers/{id}/liaisons`：使用统一 `PageResult`、默认 size 20、范围 1–100；返回 `id/customerId/liaisonAt/content`，空集合、末页、非法分页和字段投影按契约处理；查询不得写库。验证 `backend--customer-liaison` →「客户对接记录只读分页」→「分页与排序」「空集合与末页」「只读查询」。
- [ ] 2.3 在 `CustomerDtos` 增加 `LiaisonItem`，导出 OpenAPI 并确认生成契约包含 `customerId`、UTC 毫秒 `liaisonAt` 和分页字段；不手写第二份机器契约。
- [ ] 2.4 实现并运行 `CustomerLiaisonHttpTest`，覆盖 `backend--customer-liaison` →「对接记录读取沿用客户详情授权」→「创始人与普通关联读取」「授权撤销或到期即时拒绝」「越权与不存在不泄露」，以及「客户对接记录只读分页」→「空集合与末页」「分页与排序」；断言 `mng` 全量、普通关联人的 403/失权、404 不泄露和响应 `customerId`。

## 3. 共享生成客户端与 APP 数据层

- [ ] 3.1 基于更新后的 OpenAPI 重新生成共享 API 客户端，确认 `apiCustomersIdLiaisonsGet`（生成后的实际方法名）存在且 `CustomerLiaison` 映射包含 `customerId`；不修改生成器配置；由 3.3 的契约映射用例验证。
- [ ] 3.2 更新 `pandora_actions/lib/field/features/customer/customer_models.dart`：`CustomerLiaison = ({int id, int customerId, DateTime liaisonAt, String content})`；`customer_repository.dart` 增加 `listCustomerLiaisons`；`api/customer_api_repository.dart` 接入生成客户端并保留原始 envelope 解码。
- [ ] 3.3 实现并运行 `pandora_actions/test/api_field/customer_api_repository_test.dart` 的 liaison 用例，验证 `GET /api/customers/{id}/liaisons` 路径、分页参数、`customerId` 映射和空 items；对应 `frontend--field-customer-detail` →「客户详情底部对接记录列表」→「分页、空态与失败」的数据层部分。

## 4. APP 客户详情底部列表

- [ ] 4.1 在真实页面 `pandora_actions/lib/field/pages/field_customer_detail_page.dart` 的 `FieldCustomerDetailPage` 现有 `ListView` 底部增加私有 `_LiaisonSection`（创始人管理区/普通人会员投影之后，`!editing` 时显示），不新建平行页面或路由；复用 `CustomerDetailController.collection` 做客户切换/失权代际隔离；由 4.3 的页面测试验证。
- [ ] 4.2 实现列表行：显示对接时间（本地 `yyyy-MM-dd HH:mm`）与两行摘要；点击在原位置展开完整正文、再次点击收起；支持空态“暂无对接记录”、失败重试、加载更多（共 N 条）和局部加载态；不新增维护/删除/导入动作。
- [ ] 4.3 实现并运行 `pandora_actions/test/field/customers/customer_liaison_test.dart`，覆盖 `frontend--field-customer-detail` →「客户详情底部对接记录列表」→「列表折叠与行内展开」「分页、空态与失败」「切换客户与失权隔离」「正文完整展示」；断言底部位置、逐行展开、分页追加、错误重试、切客户旧响应不串入和长正文完整显示。

## 5. 回归验证

- [ ] 5.1 运行 `openspec validate add-customer-liaison-records --strict`，并运行 `CustomerLiaisonMysqlTest`、`CustomerLiaisonHttpTest`、`customer_api_repository_test.dart`、`customer_liaison_test.dart`；确认无新增写接口、无删除能力、响应与 APP 模型均含 `customerId`，且不改动本轮范围外的主规格、通知或导入逻辑。
