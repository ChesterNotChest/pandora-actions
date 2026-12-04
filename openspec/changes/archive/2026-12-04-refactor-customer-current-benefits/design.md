# Design

## Context

当前客户会员沿 V56 的“签约记录”模型：`customer_membership` 保存 `contract_no`、`signed_on`、`starts_on`、`ends_on`，同一客户多条历史；`customer_user` 保存五项 bool；客户详情返回 `membershipBenefits` 与 `membershipContracts` 两组；APP 有合同编号/三个日期选择器和合同只读组；审计有 `CUSTOMER_MEMBERSHIP_CREATE/UPDATE` 和 `CUSTOMER_MEMBERSHIP` 目标类型。

用户已确认最终语义不是合同：会员定义是权益目录，客户与会员是多对多“当前关系”，同一客户可同时拥有多个会员，同一 `(customer_id, membership_id)` 不重复。关系表只保留四列 `id`、`customer_id`、`membership_id`、`updated_at`；会员定义表五列 `id`、`name`、`benefits_content`、`created_at`、`updated_at`。移除关系就是删除关系行，不保留停用/资格历史。创始人维护定义、当前关系与授权；其他人员只按本人有效 `customer_user.can_view_membership` 读取当前会员名称与权益。`can_view_contract` 随合同信息一起删除，保留其余四项 bool。

本设计同时覆盖 B1 手机号、B2 会员当前关系、B3 授权名单姓名。所有旧数据按用户“假数据可弃、只前向迁移”原则处理，不做旧库兼容、备份、双读或映射表。外部会员源对接不实现；公共 OSS、劳动合同、A/C 主题不修改。

## Goals / Non-Goals

**Goals:**

- 客户非空联系电话与人员规则完全一致：`trim` 后 `^1[3-9][0-9]{9}$`，可空/清空，前后端都校验。
- 以四列多对多关系替换合同历史；同一客户可有多个会员，组合唯一；直接增/删，稳定分页。
- 授权从五项降为四项；`can_view_membership` 读取当前会员名称/权益列表。
- 受控授权名单每行带真实姓名，按客户和创始人权限读取，批量投影，无 N+1、无按用户/跨客户旁路。
- 审计、APP、生成客户端、测试与现行规格全部去除合同术语；旧数据只前向丢弃。
- 交付逐文件改动、接口形状、迁移顺序与测试定位，可直接进入实现。

**Non-Goals:**

- 不实现外部会员源同步、计费、自动履约、资格有效期或会员等级。
- 不修改 `employee_contract` 劳动合同、公共 OSS、A 的客户字段契约、C 的明暗/按钮能力。
- 不保留 `membershipContracts`、`projection=contracts`、合同编号/日期/资格或 `can_view_contract` 的任何兼容分支。
- 不实现、不提交、不部署；不写 `review.md`/`tasks.md`；不创建 checks、scripts、CI 或 PNG。

## Decisions

### D1 最终表结构

```sql
-- 保留会员定义目录（名称/权益/生命周期时间，不含合同或资格）
membership(
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(64) NOT NULL,
  benefits_content TEXT NOT NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
    ON UPDATE CURRENT_TIMESTAMP(3)
);

-- 当前关系：恰好四列；同一客户可多个会员，组合唯一
customer_membership(
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  customer_id BIGINT NOT NULL,
  membership_id BIGINT NOT NULL,
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
    ON UPDATE CURRENT_TIMESTAMP(3),
  UNIQUE KEY uk_customer_membership_pair (customer_id, membership_id),
  KEY idx_customer_membership_customer_updated (customer_id, updated_at, id),
  CONSTRAINT fk_customer_membership_customer
    FOREIGN KEY (customer_id) REFERENCES customer(id)
      ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT fk_customer_membership_membership
    FOREIGN KEY (membership_id) REFERENCES membership(id)
      ON DELETE RESTRICT ON UPDATE RESTRICT
);
```

`customer_user` 删除 `can_view_contract`，保留 `can_view_contact/address/notes/membership` 四项非空默认 false；同时保留 `disabled_at DATETIME(3) NULL` 及 `disable/regrant/isActive` 语义——“四项 bool”只限制 bool 数量，不等于删除撤销时间列。`customer` 表不加会员 id、资格或关系计数缓存。关系移除用物理 `DELETE`；关系表没有 `created_at`、`disabled_at`、`starts_on/ends_on`、合同编号或状态列。该物理删除是 `standard--backend-data-model-common` 的明确唯一新增例外，不推广到 `task_user`、`customer_user`、`customer_task` 或其它实体。

### D2 接口形状

| 方法与路径 | 权限 | 请求/响应 |
|---|---|---|
| `GET /api/customers/{id}` | 同既有客户详情 | 详情内按四项 bool 投影；有会员权益时 `membershipBenefits` 为该客户当前关系首批 20 条及 `items/page/size/total`；无权时整个键不存在；无 `membershipContracts` |
| `GET /api/customers/{id}/memberships?page&size` | 创始人，或本人有效 `can_view_membership` | 当前关系分页；条目含 `relationId/membershipId/name/benefitsContent/updatedAt`，不含合同/日期/资格 |
| `PUT /api/customers/{id}/memberships/{membershipId}` | 仅创始人 | 直接新增；重复组合幂等返回原条目；客户或会员不存在 404；不接收请求体 |
| `DELETE /api/customers/{id}/memberships/{membershipId}` | 仅创始人 | 直接删除关系；不存在的现有组合幂等成功；客户或会员定义不存在 404；不接收请求体 |

`GET` 不支持 `projection`；旧 `management/benefits/contracts` 参数与响应形状删除。列表稳定排序固定为 `updated_at DESC, id DESC`。`CustomerUserView` 增加 `name`（可空），其余 `id/userId/四项 bool/grantedBy/active/createdAt/updatedAt` 保留；授权名单仍只有 `GET /api/customers/{id}/users`，没有按用户或跨客户列表。

### D3 写入、幂等与锁

- 新增：先 `customerRepository.lockById(customerId)`，不存在 404；`membershipRepository.findById(membershipId)`，不存在 404；再查 `findByCustomerIdAndMembershipId`。同一客户的所有关系写请求由该客户行锁串行化；已存在返回原关系（不改 `updated_at`，不写第二行）并作为本次幂等成功。**不捕获唯一键异常后在 rollback-only 事务中强行重读**；数据库意外约束错误按整单失败回滚，不造重试/补偿框架。
- 删除：同样先锁客户并确认会员定义存在；调用窄方法 `deleteByCustomerIdAndMembershipId(customerId,membershipId)`；关系不存在视为幂等成功，不伪造删除。删除是物理 `delete`，不写 `disabled_at`，不产生历史。
- 更新时间使用本次服务端毫秒时刻；同一毫秒内移除再加可得到相同时间值，不增加单调计数或人为抬高时间。
- 两种写操作都只允许 `CustomerOperations.requireManagement(actor)`；员工、仅查看者、其他职位 403。
- 每次真实请求写一条与本次结果一致的终态审计：正常并发新增各自在锁后成功，关系唯一、各自成功审计；删除不存在组合记录本次幂等成功且不伪造已删除。业务失败在原事务回滚后按既有独立事务写失败审计；意外数据库约束失败也为失败，不做二次读取/重试。
- 移除会员定义本身仍不提供删除入口；数据库 RESTRICT 阻止删除仍被引用的定义。

### D4 读取投影与姓名批量

- `CustomerOperations.detail` 的四个 bool 为 contact/address/notes/membership；`CustomerUserGrantSnapshot` 从五项降为四项。`membershipBenefits` 只在该 bool 或创始人 mng 时放入；有有效客户关系但无该 bool 时客户详情仍 200、仅缺少该键，无客户关系时详情 403；会员列表端点无该 bool 时 403。`contracts` 方法、`membershipContracts` 键和 `BenefitsGroup` 日期字段删除。
- `CustomerMembershipService.list(customerId,page,size)` 以 `countByCustomerId` + `findByCustomerIdOrderByUpdatedAtDescIdDesc` 两查询分页；`CustomerOperations` 内嵌组复用同一仓储与方法，首批 20 条。定义名称/权益按 page 内 distinct `membershipId` 一次批量 `findAllById`，不逐条查。
- 授权名单 `CustomerUserService.page` 保持 `requireManagement`、先 `customerRepository.findById`、按客户过滤 active 关系。姓名投影直接写在现有 `CustomerUserRepository` 内，不新增 Query/投影源文件：方法 `findActiveRowsByCustomerId(long customerId, Pageable)` 的 JPQL 返回 `List<Object[]>`（第 0 项 `CustomerUser`，第 1 项 `u.realName`），`left join User u on u.id=cu.userId` 且不筛 `status`，停用用户仍给真实姓名、缺失引用 name 为 null；服务层映射为带 `active=true` 的 `CustomerUserView`。`findActiveRowByCustomerIdAndUserId` 提供 `set` 的单条姓名。分页 + count 共两次查询，不逐人 N+1。
- `set` 返回的 `CustomerUserView` 通过同一仓储方法按 `(customerId,userId)` 取姓名；`remove` 仍无响应体。客户端不得用“员工{id}”伪造姓名：name 为空时显示“未知人员”，短 id 只能作为辅助/可复制信息。

### D5 手机号校验

- 后端 `CustomerOperations` 新增 `optionalPhone`（仅 `contactPhone` 使用）：null→null；`strip()` 空→null；非空要求 11 个 ASCII 字符且匹配 `^1[3-9][0-9]{9}$`；否则 `BusinessException.invalid("contactPhone", ...)`。创建和 PATCH 都调用；PATCH 缺省保持，显式 null/空白清空。DTO `maxLength` 从 32 改为 11，并补 `pattern`；数据库列可保留 `VARCHAR(32)` 作为存储余量，不以迁移改列宽。
- 前端 `CustomerFieldLimits.contactPhone` 改为 11；客户表单与新建客户复用同一判定：`trim` 后空允许；非空必须匹配同一正则；提交前 validator 命中即不发请求。列表只展示服务端返回值，不自行补格式。
- 迁移 `UPDATE customer SET contact_phone=CASE WHEN TRIM(contact_phone) REGEXP '^1[3-9][0-9]{9}$' THEN TRIM(contact_phone) ELSE NULL END WHERE contact_phone IS NOT NULL`，直接归一化为新规则或清空不合法假数据，不保留旧格式兼容。迁移测试覆盖带空格合法号码、非法号码、空串与 null。

### D6 审计动作与目标

- `AuditAction` 删除 `CUSTOMER_MEMBERSHIP_CREATE/UPDATE`，新增 `CUSTOMER_MEMBERSHIP_ADD/REMOVE`，目标类型为 `CUSTOMER`（客户 id 稳定、删除关系后仍可追溯）。
- `AuditTargetType` 删除 `CUSTOMER_MEMBERSHIP`；迁移删除该目标的旧审计行并重建 `ck_business_audit_target_type`，不含该值。`AuditSnapshots.customerMembership` 改为只写 `relationId/customerId/membershipId/name`，不写合同/日期/正文；`customerUser` 快照删除 `canViewContract`。
- 失败审计：非创始人、客户/会员缺失、意外数据库完整性失败按 `CUSTOMER_MEMBERSHIP_ADD/REMOVE` 写失败记录；重复幂等加入/删除不存在组合按本次真实结果写一条成功审计，不产生第二条关系，也不把幂等结果写成失败。并发正常请求因客户行锁串行，各自真实成功并各留一条成功审计；不捕获唯一键异常重读、不重试。客户端动作枚举、标签和筛选同步删除旧合同动作。

### D7 迁移与数据处置

计划新增 `V61__customer_current_membership.sql`（若父在集成时为 A/C 分配了其它版本，保持“B 在 UUID 之前”的顺序重编号）：

1. `DROP TABLE customer_membership`（旧关系/合同数据全部丢弃，符合用户假数据可弃）。
2. 按 D1 重建四列 `customer_membership`；保留 `membership` 五列表。
3. `ALTER TABLE customer_user DROP COLUMN can_view_contract`；旧数据里四项 bool 保留。
4. 删除 `business_audit_log` 中 `target_type='CUSTOMER_MEMBERSHIP'` 或旧合同动作的假数据；删除并重建 `ck_business_audit_target_type`，不含 `CUSTOMER_MEMBERSHIP`。
5. 按 D5 清空非法客户电话。
6. 不新增旧 ID 映射、备份、双读、兼容路由；不修改原始迁移 V1–V60。

### D8 逐文件清单

**后端（`pandora_server/src/com/pandora/server/`）**

- `schema/CustomerMembership.java`：删 `contractNo/signedOn/startsOn/endsOn` 及 getter/构造参数；保留 `id/customerId/membershipId/updatedAt`；`update` 删除，新增仅由构造器建立。
- `schema/CustomerUser.java`：删 `canViewContract`、`isCanViewContract`，`grant/applyGrants/regrant` 参数从五降四；保留 `disabledAt`、`disable/regrant/isActive` 及逻辑撤销语义。
- `requests/CustomerDtos.java`：删 `ContractItem/ContractsGroup/MembershipProjection/MembershipProjectionItem/ManagementItem/CustomerMembershipWrite`；`BenefitsItem` 改为 `relationId,membershipId,name,benefitsContent,updatedAt`；`Detail` 删 `getMembershipContracts`；`CustomerUserWrite` 与 `CustomerUserView` 改四项并加 `name`。
- `requests/CustomerUserGrantSnapshot.java`：四项 bool。
- `repositories/CustomerMembershipRepository.java`：`save`、`findByCustomerIdAndMembershipId`、`findByCustomerIdOrderByUpdatedAtDescIdDesc`、`countByCustomerId`、`deleteByCustomerIdAndMembershipId`；删除按 starts_on 排序、`findByIdAndCustomerId` 和通用 `delete`；不暴露其它物理删除方法。
- `repositories/CustomerUserRepository.java`：五项投影改四项；在现有文件内新增 `findActiveRowsByCustomerId`（JPQL `select cu, u.realName`，left join User，一次取 name）与 `findActiveRowByCustomerIdAndUserId` 单条投影；保留唯一键、锁查询和有效关系过滤；不新增独立 Query/投影源文件。
- `repositories/CustomerRepository.java`：scope 查询不变；后续 UUID change 再换标识类型。
- `services/CustomerMembershipService.java`：`list`、`add`、`remove`；删 management/benefits/contracts/create/update、日期解析和合同编号校验；新增/删除审计。
- `services/CustomerModule/CustomerOperations.java`：`detail/project` 四项；删 `contracts`/`membershipContracts`；`benefits` 改当前关系和更新时间；删除日期字段；`optionalPhone`。
- `services/CustomerUserService.java`：`page/set/view` 四项 + name；保持 `requireManagement` 和按客户查询；不新增跨客户/按用户入口。
- `services/MembershipService.java`：行为不变，仅目录语义/错误文案与合同无关；仍仅创始人。
- `controller/CustomerController.java`：`GET /{id}/memberships` 去掉 projection；`PUT/DELETE /{id}/memberships/{membershipId}`；删除 POST/PATCH 关系。
- `controller/UserRequestJsonStrictness.java`：移除 `CustomerMembershipWrite` 登记；保留 `CustomerUserWrite` 四项严格校验。
- `schema/AuditAction.java`、`schema/AuditTargetType.java`、`services/AdminAuditLogModule/AuditSnapshots.java`：按 D6。
- `tests/...`：见 D9。
- `src/resources/db/migration/V61__customer_current_membership.sql`：按 D7。

**前端（`pandora_actions/lib/`）**

- `field/features/customer/customer_models.dart`：删 `CustomerContract/CustomerMembershipInput/ManagedCustomerMembership`；`CustomerBenefit` 去日期加 `membershipId/updatedAt`；`CustomerUserAccess` 四项；`CustomerFieldLimits.contactPhone=11` 与手机号 validator。
- `field/features/customer/customer_repository.dart`：删 contracts；`listCustomerBenefits` 无 projection；`addCustomerMembership/removeCustomerMembership`；删除 save/update 合同方法。
- `field/features/customer/api/customer_api_repository.dart`：对应新端点；创建/PATCH 电话校验保留 `_optional` 但非法值由表单拦截，服务端仍兜底；移除投影参数。
- `field/features/customer/api/customer_projection_codec.dart`：解析 `membershipBenefits` 新条目；删 contract/management 解码；user name 只接受真实字符串，不用 id 生成。
- `field/features/customer/customer_detail_controller.dart`：collection 类型去合同；成员授权页保持。
- `field/features/customer/widgets/customer_membership_section.dart`：改为“当前会员权益”区；列表展示多个会员名称/权益；新增走会员目录；逐条移除；无日期/合同输入；空态/失败/分页保留。
- `field/features/customer/widgets/customer_user_access_section.dart`：四项开关；名称优先级为真实 name，空时“未知人员”+短 id 辅助，不再 `员工 {userId}`；新增默认四项关闭。
- `field/features/customer/widgets/customer_form_fields.dart`：电话 11 位/正则校验与 counter。
- `field/features/customer/customer_route_pages.dart`、`field/pages/field_customer_detail_page.dart`、`field/pages/field_customer_list_page.dart`：删合同组/合同只读组，会员区改当前关系；列表创建表单电话规则。
- `core/api/generated/openapi.swagger*.dart`：由契约重新生成，不手改；新端点与四项 DTO 进入生成物。
- `admin/features/audit/audit_models.dart`：动作枚举/中文标签改为 ADD/REMOVE，删除旧合同动作；目标类型删除 CUSTOMER_MEMBERSHIP；筛选/复制文本同步。
- `customer_api_contract_test.dart` 等生成契约测试更新，不新增手写 HTTP。

### D9 测试定位

**后端（现有测试文件内改断言/新增测试方法）**

- `tests/CustomerTest/CustomerHttpTest.java`：`未知字段/超限/空名整单拒绝，PATCH 缺省保持且空白清 null` 增加电话 11/12/`111`；`全部新写DTO本地拒绝未知字段` 移除关系写入 DTO；`32 种五 bool 组合` 改 16 种四 bool。
- `tests/CustomerTest/CustomerPermissionMysqlTest.java`：`字段边界与整单拒绝`、`逐组字段不泄露`、`五职位与五 bool 32 种组合` 改当前关系/四项；新增 `手机号规则与清空`。
- `tests/CustomerTest/CustomerMysqlTest.java`：`客户/会员/合同/授权成功审计` 改名/改断言为客户/会员/当前关系/授权；新增关系审计测试或更新 `CustomerMembershipTest`。
- `tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java`：重写为 `同一客户多个会员`、`重复组合幂等与移除重加`、`非法引用与非创始人拒绝`、`当前关系稳定分页`。
- `tests/CustomerMembershipTest/CustomerMembershipHttpTest.java`：重写为 `PUT/DELETE 直接关系与 JSON 无合同字段`、`详情内嵌多会员与无权键不存在`。
- `tests/CustomerUserTest/CustomerUserMysqlTest.java`：`默认只见基本信息` 改四项；新增 `授权分页带真实姓名`、`停用用户姓名保留与缺失引用为空`；`授权分页按 userId ASC...` 保留并加 name。
- 新增/更新 `tests/CustomerUserTest/CustomerUserAccessHttpTest.java`：员工请求 `/{id}/users` 403，创始人只返回该客户名单，无按用户入口。
- `tests/MembershipTest/MembershipMysqlTest.java`：`会员定义与客户投影分离` 改当前关系措辞，长度边界不变。
- `tests/CustomerTest/CustomerFoundationMigrationMysqlTest.java`、`CustomerFoundationMysqlTest.java`：断四列、唯一键、无合同/日期/`can_view_contract`、无 `CUSTOMER_MEMBERSHIP` 审计目标。
- `tests/CustomerTaskTest/CustomerTaskHttpTest.java`：删 `membershipContracts` 存在性断言，覆盖四 bool 投影。
- `tests/AdminAuditLogTest/*`：旧 customer membership 动作/目标改为 ADD/REMOVE + CUSTOMER 目标；失败审计。
- `tests/MembershipTest`、`RolePermissionTest`：矩阵/目录断言只改措辞，权限格不变。

**前端**

- `test/field/customers/customer_membership_test.dart`：`当前会员多选、移除与重新添加`、`无日期/合同输入`、`第二页`。
- `test/field/customers/customer_user_access_test.dart`：`新增授权默认四项关闭，单独授权会员权益并可撤销`、`名单显示真实姓名与未知人员`。
- `test/field/customers/customer_detail_page_test.dart`：`仅会员 bool 的当前关系只读组`、`无 bool 不构建组`、`切客户旧第二页不追加`。
- `test/field/customers/customer_forms_test.dart`、`customer_list_page_test.dart`：`手机号 11 位/非法/清空不请求`、`会员目录第二页`。
- `test/api_field/customer_api_repository_test.dart`、`test/customer_api_contract_test.dart`：新 PUT/DELETE 无请求体、关系页无合同/日期字段、四 bool。
- `test/admin/audit/*`：`CUSTOMER_MEMBERSHIP_ADD/REMOVE` 标签与筛选；旧标签不存在。
- `test/field/customers/customer_visual_preview_test.dart`：只更新会员区/授权四项视觉快照数据，不新增 PNG。

## Risks / Trade-offs

- **数据不可恢复**：旧合同/关系与相关审计被删除。已由用户明确“假数据可弃、只前向迁移”授权；不在迁移中建备份表。
- **迁移版本冲突**：A/C 可能占用下一版本号。实现前由父确认 B 迁移在 UUID 之前并统一编号；只改新迁移，不改 V1–V60。
- **旧客户端**：删除 projection、合同字段与旧路由后旧 APP 会失败。这是 BREAKING；生成客户端必须整体重新生成，不做兼容层。
- **姓名性能**：按客户分页的姓名投影必须一次查询完成；若改为逐条 `users.find` 会退化为 N+1，测试需断言查询次数或使用 SQL 捕获。
- **审计一致性**：关系表物理删除后，审计仍以客户 id 为目标，避免指向已删除关系；需保证失败审计在业务回滚后独立提交。
- **手机号历史值**：迁移清空非法假数据；trim 后合法值保留。读取不静默改写，只有下一次写入重新校验。
