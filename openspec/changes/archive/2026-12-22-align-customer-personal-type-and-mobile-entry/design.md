# Design

## Context

当前核对的真实实现与基线事实：

- 后端 `CustomerType` 仅有 `ENTERPRISE, ORDINARY`，实体 `Customer` 以 `@Enumerated(EnumType.STRING)` 持久化到 `customer.customer_type VARCHAR(16)`；V56 建立 `ck_customer_type CHECK (customer_type IN ('ENTERPRISE','ORDINARY'))`，后续 V68 只重建目录排序列与索引，未改类型列。DTO（`CustomerDtos`/`CustomerImportDtos`）、`CustomerOperations` 校验与错误文案、`CustomerImportService` 新客户默认类型、审计快照和 OpenAPI 均使用 `ORDINARY`。
- 客户接口：`GET /api/customers`（原列表）与 `GET /api/customers/directory`（员工端客户总表）共用 `CustomerOperations.requireView` / `viewAll` / `visibleUser`、名称关键词 `likePattern` 与 `customer_user` 有效授权谓词；目录另经 `CustomerRepository.searchDirectoryPage`、`countSearch`、`nativeQuery aggregateDirectorySections` 返回 `sections[count,firstOffset]` 与 `result[page,size,total,last]`。目录排序键是数据库列 `directory_group`、`directory_key`、`directory_name_bytes`（由 `CustomerDirectoryKeys` 只按名称派生），不是接口缓存。
- 客户端 `CustomerDirectoryController` 的页缓存是 `_pages`（按页号索引）以及 `_pageRequests`、`_pageFailures`；`_loadFirst` 会清空这些表并递增 `_generation` 丢弃迟到响应。`CustomerApiRepository` 对客户接口使用 `_api.invoke`，没有条件 GET/ETag 的 `cacheKey`；客户页只有 `directoryRevision`（保存成功后递增）用于详情返回刷新。`CustomerDirectoryPage` 的 `sections` 总和必须等于响应实际 `result.total`，编解码器会校验。
- 员工端 `/customers` 的实际路由是 `CustomerDirectoryRoute`/`FieldCustomerDirectoryPage`，带 A–Z/# 索引、关键词搜索和分页；旧 `FieldCustomerListPage` 仅遗留测试/预览入口使用。类型标签分散在目录页、遗留列表页、详情页、表单下拉、任务客户选择/详情区，均为“企业/普通”；管理端导入草稿下拉显式使用 `'ORDINARY'` 与“普通”。
- 移动端客户导入入口在当前 `origin/dev` 基线已由历史提交 `9a7c585c` 移除：`lib/field/features/customer` 无导入 gateway/页面，`field_page_router` 只解析客户目录/详情，`customer_list_page_test.dart` 已断言无导入 tooltip/文字；管理端 Web 导入仅在 `admin/features/customer_import`，后端 `POST /api/customers/import/preview` 与 `/import` 仅 `PermissionEvaluator.canEnterAdmin` 放行，且主规格明确管理员普通客户读取仍为 `slf`。
- OpenAPI 唯一来源为 `pandora_server/openapi.json`，经 `scripts/generate-clients.sh` 复制到 `pandora_actions/openapi/openapi.json` 并生成 `lib/core/api/generated/*`（多处重复的客户类型枚举类需一并再生）。
- 现有错误入口必须沿用：`CustomerDtos.CreateRequest/UpdateRequest` 以字符串接收 `customerType`，服务层 `CustomerOperations.customerType` 校验并定位 `customerType`；`CustomerImportDtos.CustomerImportFields.customerType` 直接声明为 `CustomerType` 枚举，非法值在请求反序列化阶段抛出 `HttpMessageNotReadableException`，由 `GlobalExceptionHandler.handleUnreadable` 统一返回 HTTP 400 `VALIDATION_FAILED` 且 `error.fields.body`（无逐行解析）。

## Goals / Non-Goals

**Goals:**

- 以 `PERSONAL` 和“个人”完成前后端、数据库、契约、生成客户端与界面的统一；旧值只经一次性单向迁移消失。
- 客户总表筛选在服务端与现有权限、关键词、字母分组、分页和 `total` 同源；客户端切换筛选清空页缓存并防止旧响应污染。
- 固化移动端无导入入口、Web 导入与管理员仅导入写权限不变。
- 保持原有目录排序键、客户权限矩阵、导入判新/原子提交行为和字段投影不变。

**Non-Goals:**

- 不新增客户端过滤、独立客户类型缓存列或新的目录排序键；不改 `directory_group`/`directory_key`/`directory_name_bytes` 的含义。
- 不改变管理员普通客户读取矩阵，不给管理员新增客户列表/详情/搜索权限。
- 不保留 `ORDINARY` 兼容别名、双写、回退/降级接口、备份表或备份值，也不为旧客户端提供兼容分支。
- 不改动客户导入同名判新、原子提交、权限字段或移动端其它功能。

## Decisions

### D1：统一新字面量为 `PERSONAL`，界面统一为“个人”

- 后端枚举改为 `ENTERPRISE, PERSONAL`（统一采用 `PERSONAL` 作为“个人”的稳定英文线值）。DTO 描述、服务层校验文案、错误提示、导入默认值、审计投影与 `CustomerSummary` 同步更新。
- 客户端域枚举改为 `enterprise, personal`；`CustomerProjectionCodec` 只接受 `ENTERPRISE`/`PERSONAL`，遇到 `ORDINARY` 或未知值继续抛 `FormatException`，不做旧值映射。`CustomerCreateRequest`/`CustomerUpdateRequest`/导入相关生成枚举改为 `.personal`，所有类型标签统一使用“个人/企业”。
- 管理端导入草稿默认值为 `PERSONAL`、下拉显示“个人/企业”，预览/提交载荷只发送 `PERSONAL`/`ENTERPRISE`；Web 导入入口与管理员准入保持不变。
- 旧 `ORDINARY` 的拒绝方式保持现状：普通客户创建/编辑继续由服务层字符串枚举校验返回 `VALIDATION_FAILED`（字段 `customerType`）；导入请求的 `customerType` 保持 DTO 枚举字段，旧值由现有 Jackson 绑定失败经 `GlobalExceptionHandler` 整单返回 `VALIDATION_FAILED`（字段 `body`），不修改为逐行字符串解析，也不承诺 `rows.<行号>.customerType` 行级错误。
- 所有显示“普通”的客户类型位置（员工端目录、遗留列表、详情、表单、任务客户选择/详情区及测试夹具）同步替换，避免遗留文案。

### D2：真实数据库旧值一次性单向硬迁移

- 在 V68 之后、最新 dev 的 V69 劳动合同月薪迁移之后新增 Flyway 迁移 `V70__customer_personal_type.sql`：先用信息模式/固定约束名安全地 `DROP CHECK ck_customer_type`，执行 `UPDATE customer SET customer_type='PERSONAL', updated_at=updated_at WHERE customer_type='ORDINARY'`，再添加 `CHECK (customer_type IN ('ENTERPRISE','PERSONAL'))` 并更新列注释。
- 显式写回 `updated_at=updated_at`，避免 `ON UPDATE CURRENT_TIMESTAMP(3)` 改写时间戳而影响导入 `expectedCustomerUpdatedAt`、审计与历史核对；不触碰客户 ID、名称、目录排序键、联系方式、会员/来源字段和授权关系。
- 不创建备份表/备份列，不保留 `ORDINARY` 读映射、双写或回退路径；普通客户 API 由服务层字符串枚举校验拒绝旧值，导入 API 沿用现有 DTO/Jackson 请求体绑定失败整单拒绝（不新增逐行解析），数据库 CHECK 拦住绕过服务的旧值写入。旧客户端或旧数据行在升级后必须重新使用新字面量。
- 启动前 `CustomerDirectoryReadiness` 等现有结构校验继续生效；新迁移测试按真实 Flyway 从 V68 前结构升级并重复启动验证只执行一次、约束拒旧值。

### D3：客户总表客户类型筛选走服务端同源查询

- `GET /api/customers/directory` 增加可选查询参数 `customerType`，接受 `PERSONAL`/`ENTERPRISE`；省略视为“全部”。非法值在任何查询前返回 `VALIDATION_FAILED` 并定位 `customerType`，不返回分组或计数。
- 服务层把类型解析为可选枚举后，将同一 `customerType` 谓词下推到 `countSearch`、`searchDirectoryPage`、`aggregateDirectorySections`（以及必要的 repository 方法签名/原生 SQL 参数绑定）；与现有 `pattern`、`visibleUser`、`now` 同时 AND。分页、分组首偏移和 `total` 必须使用同一谓词，禁止先取全部再客户端过滤。
- 名称分组/排序仍只由名称列派生，不因类型筛选新增数据库列或改变索引；筛选只收窄当前查看权限集合，不改变 `cust` 矩阵。当前总表实际调用 `/directory`，因此原 `GET /api/customers` 保持原有参数契约（仅类型字面量随全局枚举更新）；若未来需要该列表也按类型筛选，应另立增量，不在本次隐式扩大接口面。
- OpenAPI 导出需包含新可选参数和更新后的 `CustomerType` 枚举，随后重新生成客户端与枚举副本。

### D4：客户端筛选状态、页缓存与迟到响应

- `CustomerDirectoryController` 持有当前类型筛选（全部/个人/企业，独立于关键词）；`CustomerRepository.listCustomerDirectory` 增加可选类型参数（缺省全部），`CustomerApiRepository` 始终发送当前非空筛选值（`customerType=PERSONAL|ENTERPRISE`），全部时不发送该参数。
- 切换筛选采用与搜索切换相同的 `_loadFirst` 路径：保留关键词、清空 `_pages/_pageRequests/_pageFailures` 与 `sections/total`、递增 `_generation`、重置到首组并重新请求第 0 页；旧筛选/旧关键词的迟到响应因代数不匹配不得写入。切换筛选后若当前组已不存在，按既有规则回退首个非空组；无结果显示空态且索引全部禁用。
- `FieldCustomerDirectoryPage` 顶部复用现有页面样式/主题控件增加“全部/个人/企业”筛选（置于搜索区域顶部，不新增主题或自定义布局体系），切换时调用 controller 新方法并保留搜索框文本；不改变原新建/只读动作与无导入入口。筛选请求失败沿用目录错误重试，重试携带当前筛选与关键词；失权/切账号清空筛选结果与缓存。
- 更新所有实现 `CustomerRepository` 的假实现与测试夹具；`CustomerDirectoryPage` 类型解码拒绝旧值，避免旧服务响应被误显示为个人。

### D5：移动端入口与管理员仅导入写权限保持

- 当前基线已无移动端导入入口，不新增替代入口、不在员工端恢复导入 gateway/DTO/API 调用；以规格和回归测试固化“APP 无客户导入入口”，防止本次筛选/标签改动重新引入导入按钮或接口。
- 管理端 Web 导入入口、`POST /api/customers/import/preview` 与 `/import` 的 `canEnterAdmin` 准入、管理员普通客户读取仍为 `slf` 的矩阵均不改；后端导入 atomic/stale 复核逻辑只改默认类型，旧值由现有 DTO/Jackson 请求体绑定失败整单拒绝，不新增逐行解析。

### D6：测试、契约与主规格/sidecar 同步（纳入实现任务）

- 后端新增/更新迁移、HTTP 与 MySQL 测试覆盖：旧值迁移与约束、旧值 API 拒绝（普通写字段 `customerType`、导入请求绑定 `body`）、企业和个人往返、类型筛选与权限/关键词/分页/分组同源；更新所有用 `ORDINARY` 构造的 fixture 与断言。
- 前端更新客户模型/编解码/仓储/目录/列表/表单/详情/任务客户选择及管理端导入测试；新增筛选控制器与页面用例，验证请求参数（全部/清空筛选不发送 `customerType`）、缓存清空、保留关键词、空态/失败/失权/拒绝旧值；更新管理端导入草稿的实际单元格编辑与跨行隔离用例。
- 更新 `pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 与生成代码，确保两端共用同一契约；不新增 SPEC 检查器或 CI 门禁脚本。
- 实现任务必须包含主规格 Purpose 与主 sidecar 文案全量更新：
  - `openspec/specs/backend--customer/spec.md` Purpose 的“企业或普通类型，普通客户接口由创始人全量维护”改为“企业或个人类型，个人客户接口由创始人全量维护”；
  - `openspec/specs/backend--customer/test-plan.md` 的“创建企业/普通客户后读取”改为“创建企业/个人客户后读取”；
  - `openspec/specs/backend--customer-import/test-plan.md` 的“类型普通”改为“类型个人（PERSONAL）”；
  - `openspec/specs/frontend--admin-customer-import/test-plan.md` 的“默认类型普通/备注空”改为“默认类型个人/备注空”；
  - 其余受影响主 sidecar 同步检查并更新客户类型“普通”文案；保留“普通人员/普通关联/普通创建/普通列表”等非客户类型用语。

## Risks / Trade-offs

- **破坏性线值切换**：旧 `ORDINARY` 在 API/客户端/导入全部失效，需部署顺序与重新生成客户端一致；按用户要求不提供兼容/双写/回退/备份。迁移前旧数据行已完成更新；回退只能依赖发布流程外的事实，不在本次设计内提供回滚脚本。
- **迁移碰 `updated_at`**：若忽略 `ON UPDATE` 会改变导入判新使用的 `updated_at` 期望值；迁移显式保留原时间戳并以隔离 MySQL 迁移测试核对。
- **筛选缓存串数据**：`_pages` 目前仅按页号作为键，若只改谓词不清缓存会混入旧筛选页；设计强制走 `_loadFirst` 清缓存与代数校验，并以页面测试制造迟到响应验证。
- **服务端谓词分叉**：`countSearch`、分页 JPQL 与原生 sections SQL 若漏绑类型条件，会导致 sections 求和与 total 不一致；以同一参数和 MySQL/HTTP 测试锁定三者一致。
- **原生 SQL 可空参数**：`customerType` 省略时需正确绑定 NULL 条件，避免把全部误收窄；测试覆盖缺省全部与非法枚举。
- **旧值错误形态差异**：普通客户创建/编辑通过字符串 DTO 在服务层报 `customerType` 字段错误，导入通过枚举 DTO 在 Jackson 绑定阶段报 `body` 请求体错误；计划按两条现有映射分别断言，不新增行级解析或伪装成同一字段。
- **基线处理**：移动端导入入口在当前基线已经移除，本变更以规格与回归测试固化该边界，不再删除不存在的入口。
