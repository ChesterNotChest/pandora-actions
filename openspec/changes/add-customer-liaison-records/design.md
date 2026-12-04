# Design

## Context

- 客户详情由 `FieldCustomerDetailPage` 展示，创始人管理区由 `CustomerDetailRoute.buildManagement` 注入；普通人只看服务端投影。当前没有对接记录表、接口或模型。
- 客户可见性由 `CustomerOperations.requireView/get` 与 `CustomerRepository` 的 `customer_user` 谓词决定；非 `mng` 人员必须存在本人有效授权。
- `standard--backend-data-model-common` 只允许 `customer_membership` 的窄物理删除，禁止其它业务实体任意删除。本轮不讨论对接记录删除，故不修改该主规格。
- `customer.id` 当前为 `BIGINT`；`refactor-resource-uuid-identifiers` 尚未实现，不能提前把本变更改成 UUID 或绑定其迁移版本。

## Goals / Non-Goals

**Goals:**

- 用最小表结构保存客户、对接时间、对接内容三项业务事实。
- 提供只读、稳定排序、可分页的客户详情底部列表。
- 在 APP 行内展开/收起全文，不新增页面或弹窗。
- 复用现有客户详情授权边界，不新增权限资源。
- 把写入/导入/删除留到维护权限确定之后，避免提前假定 CRUD。

**Non-Goals:**

- 不新增创建、编辑、删除、导入、导出接口或界面。
- 不添加作者、附件、历史版本、通知、导入批次、审计字段。
- 不修改 `standard--backend-data-model-common` 的删除约束。
- 不解决全库 UUID；不固定迁移版本号。

## Decisions

### D-A1：`liaison` 最小事实表

拟采用（表名按需求固定为 `liaison`）：

```sql
CREATE TABLE liaison (
  id          BIGINT      NOT NULL AUTO_INCREMENT,
  customer_id BIGINT      NOT NULL,
  liaison_at  DATETIME(3) NOT NULL,
  content     TEXT        NOT NULL,
  PRIMARY KEY (id),
  KEY idx_liaison_customer_time (customer_id, liaison_at, id),
  CONSTRAINT fk_liaison_customer FOREIGN KEY (customer_id)
    REFERENCES customer (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT ck_liaison_content CHECK (CHAR_LENGTH(content) BETWEEN 1 AND 4000)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
```

- `id` 只是技术主键，不承载业务序号；稳定排序用 `(liaison_at DESC, id DESC)`，同毫秒时以 id 倒序兜底。
- `customer_id` 不级联删除：客户即使被逻辑停用，记录仍保留；不新增历史表或备份。
- `content` 只用 `TEXT` 存储，不在客户表复制摘要、作者或附件；应用层未来写入必须 `strip()` 后非空且不超过 4000 个 Unicode 码点。数据库 `CHECK` 只兜底长度/空串，不替代未来写接口的字段错误定位。
- 不增加 `created_at/updated_at`：本轮没有创建时间排序需求，`liaison_at` 是业务对接时间，不能用服务端生命周期时间替代。
- 不给 `content` 建全文索引；读取只需按客户和时间分页。

### D-A2：只读分页 API

`GET /api/customers/{id}/liaisons?page={page}&size={size}`

- 参数与结果沿用 `standard--backend-api-contract`：`page` 从 0，`size` 默认 20、范围 1–100；结果含 `items/page/size/total/last`。
- `items` 元素为 `{ id, customerId, liaisonAt, content }`；`customerId` 是原客户事实的一部分，APP 模型、生成契约和映射必须同时携带，不能只在服务端存在；`liaisonAt` 输出 UTC `Z`、固定 3 位毫秒。
- 排序固定 `liaison_at DESC, id DESC`；先 count 再按页取，`page*size >= total` 时直接返回空页。
- 一次 count + 一次列表查询，批量返回，不逐行查客户。
- 返回完整 `content`，不在服务端截断；客户端折叠只是展示状态。这样点击展开无需第二个请求，也不需要 `contentId`/详情接口。
- 只读事务；查询过程不写库、不补建关系、不改任何客户/授权事实。

### D-A3：读取授权复用客户详情

- 在 `CustomerOperations` 增加公共只读入口 `requireVisibleCustomer(actor, customerId)`：
  - `cust view` 必须是 `mng` 或 `slf`；
  - `mng` 只校验客户存在（不存在 404）；
  - 非 `mng` 先按本人当前有效 `customer_user` 关系校验，无关系返回 403，再查客户（避免泄露存在性）；
  - 客户详情的 `get` 改为复用该方法，保持既有响应与错误顺序不变。
- `CustomerLiaisonService` 调用该入口后直接查 `liaison`，不复制客户字段裁剪逻辑，也不引入新的权限资源。
- 拒绝必须与客户详情一致：`mng` 看不存在客户为 404；非 `mng` 无关系为 403；授权撤销/到期后下一次读取即拒绝；不返回隐藏客户名、总数或跨客户摘要。
- 该继承规则已确定为正式 Requirement，不再作为待用户回答的问题；本轮也不新增维护/导入/删除权限。

### D-A4：后端文件与最小拆分

| 位置 | 改动 |
|---|---|
| `pandora_server/src/resources/db/migration/<next>__customer_liaison.sql` | 新建 `liaison` 表；版本号实施时取当前 head 的下一个可用序号 |
| `pandora_server/src/com/pandora/server/schema/Liaison.java` | 只读实体映射，仅构造/getter，不提供修改方法 |
| `pandora_server/src/com/pandora/server/repositories/CustomerLiaisonRepository/CustomerLiaisonRepository.java` | 继承 `Repository`；只暴露 `countByCustomerId`、按页查询；不暴露 save/delete/update |
| `pandora_server/src/com/pandora/server/services/CustomerLiaisonService.java` | 只读分页、授权入口、DTO 映射 |
| `pandora_server/src/com/pandora/server/requests/CustomerDtos.java` | 增加 `LiaisonItem` 记录，不新建平行 DTO 文件 |
| `pandora_server/src/com/pandora/server/controller/CustomerController.java` | 注入服务并增加 GET 子资源端点 |
| `pandora_server/src/com/pandora/server/services/CustomerModule/CustomerOperations.java` | 抽取 `requireVisibleCustomer` 并让 `get` 复用 |
| OpenAPI/共享生成客户端 | 重新导出契约、重新生成客户端；不手写第二份 DTO |

不新建 `CustomerLiaisonModule` 包：本轮只有一个只读服务和一个仓储，拆 Module 只会增加空层。若后续出现写路径/导入，再按 `backend--customer-liaison` 增加模块边界。

### D-A5：APP 底部列表与行内展开

- `pandora_actions/lib/field/features/customer/customer_models.dart` 增加
  `typedef CustomerLiaison = ({int id, int customerId, DateTime liaisonAt, String content});`
- `pandora_actions/lib/field/features/customer/customer_repository.dart` 增加 `listCustomerLiaisons(int customerId, {page,size})`；返回模型必须带 `customerId`，不能只保留 id/时间/正文。
- `pandora_actions/lib/field/features/customer/api/customer_api_repository.dart` 用生成客户端的 `apiCustomersIdLiaisonsGet`（生成物落地后的实际方法名）接 GET；沿用 `_decode` 对原始 envelope 解码，映射 `customerId`，不手写 JSON 键。
- 真实页面落点是 `pandora_actions/lib/field/pages/field_customer_detail_page.dart` 的 `FieldCustomerDetailPage`（路由 `customer_route_pages.dart` 已 import 该文件），不是另建平行页面。在该页 `ListView` 现有内容之后（创始人管理区/普通人会员投影之后）增加私有 `_LiaisonSection`，仅 `!editing` 时显示；不新增页面或路由。
- 列表行默认显示对接时间与最多两行正文；点击行切换该行展开状态，展开时显示完整 `content`，再次点击收起。多行各自独立，不弹窗、不跳转、不替换详情主内容。
- 时间按设备本地时区显示为 `yyyy-MM-dd HH:mm`，不显示相对时间，不重新计算服务端排序。
- 加载：进入详情后由 section 首次 `loadNext()`；复用 `controller.collection`，自动受 `CustomerDetailController` 的 generation 约束，切客户/失权后的迟到响应不得追加。
- 空态“暂无对接记录”；失败“重试”；还有下一页时“加载更多（共 N 条）”；加载中显示局部进度，不遮挡资料区。
- 该 section 对所有能看详情的人显示，不提供新增/编辑/删除/导入按钮。

### D-A6：字段与输入边界

- `liaisonAt`：绝对时刻，未来写入必须接受带显式 UTC offset 的 ISO 8601，超过 3 位小数拒绝，统一归一为 UTC 毫秒；本轮没有“不得晚于现在”的业务规则，不能自行加未来限制。
- `content`：`strip()` 后必填，1–4000 个 Unicode 码点；保留内部换行与空白，不转 HTML、不截断存储；列表响应原样返回。
- `id`/`customerId`：正整数；路径参数非法或客户不存在按既有 400/404 语义。
- 分页参数非法按 `Paging.requireValid` 返回 `VALIDATION_FAILED(page/size)`。

### D-A7：迁移、ID 与 UUID 联动

- `liaison.customer_id` 的类型必须与 `customer.id` 一致，当前保持 `BIGINT`。不在本变更中提前改成 `CHAR(36)`，也不新增 UUID 映射表。
- 若 `refactor-resource-uuid-identifiers` 先落地，本表迁移必须与该计划同一顺序执行：先改 `customer.id`，再以同类型建立 `liaison.customer_id` 外键；若本变更先落地，UUID 计划负责后续迁移。两边不得各自假定固定迁移版本。
- 迁移文件名在实施时按当前迁移目录下一个可用序号确定；本设计不锁定 V62/V63 等具体编号，避免与并行计划冲突。
- 不建备份表、不双读、不做旧库兼容；`liaison` 是新表，没有存量数据。

### D-A8：权限与写入边界已确定

- 读取授权正式沿用客户详情授权，不再作为待用户回答的问题；规格与测试必须覆盖创始人全量、普通关联、撤销/到期失权、越权/不存在不泄露。
- 用户只要求建表和展示，未要求写、导入、修改或删除能力；本轮不设计这些接口，也不把“未来 CRUD”留成待问项。后续若提出维护需求，另起变更。

### D-A9：后续规格与测试落点

- `backend--customer-liaison` 拟写：记录字段与排序边界、只读分页、沿用客户详情的读取授权、空集合/分页边界。
- `frontend--field-customer-detail` 拟写：底部列表与正文展开、分页/空态/失败、切客户与失权隔离。
- 后端拟建 `tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java`（真实 MySQL 排序/分页/跨客户隔离/`customerId` 映射）与 `CustomerLiaisonHttpTest.java`（mng/普通关联授权、撤销/到期失权、越权/不存在、字段与错误映射）；前端拟建 `pandora_actions/test/field/customers/customer_liaison_test.dart`，并在 `customer_api_repository_test.dart` 验证路径、envelope 与 `customerId`。具体 locator 在 test-plan 中逐场景落。

## Risks / Trade-offs

- 列表返回完整正文，单页最多 100 条时响应体可能较大；用默认 20 条和小正文上限 4000 码点约束，暂不引入预览/详情双接口。
- 只读先行的代价是表暂时没有写入来源；这是用户本轮未要求写/导入能力的有意边界，不能用一个猜测的 CRUD 填补。
- 表名 `liaison` 较通用，但这是需求明确指定的名称；未来若出现其它对接实体，应另起变更而不是在本表加多态列。
- 读取复用客户详情授权意味着一旦客户授权失效，对接记录同步不可见；这符合现有客户范围一致性，但不是独立权限模型。
- 不增加 `created_at` 会让“记录何时入库”不可追溯；当前没有该需求，`liaison_at` 不能被解释为入库时间。
