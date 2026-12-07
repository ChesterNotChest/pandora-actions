# Design

## Context

PR124 已合入 `dev`（710e0d5c），数据迁移已用到 V64，下一号按 V65 规划、实施时再核。当前 `customer.id` 为 `BIGINT` 自增，`customer_user`、`customer_task`、`liaison`、`customer_membership` 四个外键均为 `ON UPDATE RESTRICT`；`customer_membership` 只有四列，`membership` 仍保存 `benefits_content`。APP 已有客户列表、详情、会员目录和会话门，但没有 Excel 导入。

本变更把旧“原始结构预览、50×64 截断、不导入”全部替换为真实 20 列导出文件的映射草稿、客户主键绑定和原子写入。只处理客户、会员及导入链路。

## Goals / Non-Goals

**Goals:**

- 仅创始人选择 `.xlsx`，识别映射所需列与下单时间，忽略无关列；生成默认全部 included 的可编辑紧凑草稿。
- 序号直接作为新客户 `id`；匹配既有客户时更新；绑定既有客户时把其原 ID 替换为序号并同步四类引用。
- 同序号按下单时间选新，客户和会员三字段只取该整行；下单时间仅在本次文件和草稿内使用，不持久化。
- 客户/会员/关系的全部写入在一个事务内全有或全无；精确处理整数 ID、金额、日期，下单时间仅用于本次文件选新。
- 删除 `membership.benefits_content`，新增需要的客户统计、会员到期日和已省金额，新增会员名称唯一保障。
- 一次导入只形成一条可安全展示的批量审计，不建批次表、UUID 令牌或额外任务系统。

**Non-Goals:**

- 不导入订单表、不保存未映射订单列、不做 OSS 上传、导入任务表、备份、兼容回退或运维页面。
- 不重建客户授权、对接、任务或会员关系行，不修改历史审计快照。
- 不引入 `external_id` 替代客户主键，不以浮点承担 ID/金额/时间精度。
- 不新增底部栏目、顶层路由或额外 SPEC 检查器。

## Decisions

### D1 序号就是客户主键；绑定使用 native UPDATE

- `序号` 以精确整数字符串进入 APP、API 和预览，服务端最终解析为 `long`；DTO 不使用 JSON number，避免前端/JS double 精度损失。Excel 数值单元格必须从 OOXML 原始数字文本读取，不能先用 `double` 转换再格式化。
- 未匹配且未绑定的有效行：以序号作为新 `customer.id` 显式插入；不触发主键替换，也不存在需要级联的子行。
- 序号匹配既有客户：更新该客户；序号不变。
- 序号未匹配、用户绑定既有客户：在事务内以 native SQL 执行
  `UPDATE customer SET id = :serial, ... WHERE id = :boundCustomerId`，不使用 Hibernate 托管实体直接改 `@Id`。先 flush 本事务此前行的待写变更，再执行 native UPDATE，随后 clear/失效相关持久化上下文并按新 ID 继续；不能在 flush 前 clear 导致此前行的修改丢失，也不能让脏检查把旧 ID 写回。
- 四个 FK 在 V65 中改为 `ON DELETE RESTRICT ON UPDATE CASCADE`：
  `fk_customer_user_customer`、`fk_customer_task_customer`、`fk_liaison_customer`、`fk_customer_membership_customer`，对应 `customer_user.customer_id`、`customer_task.customer_id`、`liaison.customer_id`、`customer_membership.customer_id`。绑定替换时数据库只同步这些 `customer_id`，保留关系行 id、授权/对接内容、任务绑定和会员关系。`customer_user.revoke_at`、人工收回到期物理删除语义保持不变。审计历史快照不回写。
- 绑定前检查序号未被任何客户占用、目标客户存在、预览动作仍成立；任一失败整单回滚。两个行不能绑定同一目标或抢占同一序号。
- 新/改绑后的最大 ID 必须低于下一次自增分配值。使用 MySQL 8 InnoDB 对显式插入或更新 AUTO_INCREMENT 列的原生计数器推进行为，不额外执行 ALTER TABLE；运行时 DDL 会隐式提交，禁止混入导入事务。测试验证下一次普通新建客户 ID 大于所有导入/绑定 ID，不靠 `external_id` 或重建客户绕过。依据：[MySQL 8 自增处理](https://dev.mysql.com/doc/refman/8.0/en/innodb-auto-increment-handling.html)。

### D2 文件列、映射和精确解析

- 只接受 `.xlsx`，上限 5 MiB，只读第一个工作表。必需表头为映射所需 10 列加下单时间，共 11 列：
  `序号、用户名称、会员到期日、会员备注、会员权益已省金额、活动参与次数、未中奖次数、收货人、手机号、收货地址、下单时间`。
  缺任一必需列、必需列重复或表头为空才阻断；无关订单列可缺失、可空、可多出，全部忽略，不要求非空。列顺序不限，按名称匹配。
- 映射：序号→客户 ID；用户名称→客户名称；会员到期日→`customer_membership.expires_on`；会员备注→会员名称；会员权益已省金额→`benefits_saved_amount`；活动参与次数/未中奖次数→客户统计；收货人→联系人；手机号→联系电话；收货地址→客户地址；下单时间→仅本次文件选新/草稿编辑，不写客户表。订单编号、交易单号、快递公司/单号、商品信息、订单金额、实付金额、订单状态、支付状态均忽略。
- 直接读取 xlsx ZIP 内的 OOXML 原始单元格文本（共享字符串/内联字符串/数值 token），`序号`、金额、次数和 Excel 日期时间均不以 double 为中间值。服务端接收 ID/金额的规范字符串；次数精确解析并校验为非负 32 位整数后，以 JSON 整数传输并再次校验。
- ID 仅接受正整数十进制文本，范围 `long`；支持超过 JS `Number.MAX_SAFE_INTEGER` 的序号，不经 JSON number。金额为非负十进制、最多 16 位整数和 2 位小数，不做浮点 `round(double*100)`，不允许科学计数法静默转换；空金额为 null。次数为非负整数；空统计按 0。
- 日期只取日历日：Excel 日期序列按 UTC 日历算术拆年/月/日，文本接受 `yyyy-MM-dd`；得到 `LocalDate`，不产生时刻或时区偏移。
- 下单时间用于同序号比较：Excel 日期序列或文本 `yyyy-MM-dd HH:mm:ss` / `yyyy/MM/dd HH:mm:ss` 按文件墙钟解析为可比较的本地日期时间，不做 UTC 持久化；带 offset/Z 的文本不接受。APP 草稿可编辑该值，关闭页面即丢弃。

### D3 去重、行级冲突和默认 included

- 所有通过文件/字段校验的行初始 `included=true`。首列只有「排除」X 操作，点击才排除，可再次点击恢复；没有默认排除记录、没有常驻状态列或颜色图例。
- 同序号、不同下单时间：保留更晚整行，较早行不进入草稿；被排除后不回退更早行。
- 同序号、同一下单时间且全部映射字段和源值完全相同：折叠为一行。
- 同序号、同一下单时间但数据不同，或下单时间缺失：在草稿中保留为逐行冲突；两行仍默认 included，用户可编辑其中一行的下单时间或排除一行。提交端要求每序号最终只有一行有效，未解决时客户端阻止提交；服务端对重复序号整体拒绝，不做静默选择。
- 空会员名：该行没有会员动作，不删除客户既有会员关系；非空会员只新增或更新本次目标关系，也不删除客户已有的其它会员关系。会员名称 trim 后精确匹配，同批多个相同新名称共享一次定义创建。
- 客户类型/备注：新客户默认 `ORDINARY`，备注 null，均可编辑；既有客户回填原类型/备注并保持可编辑，Excel 不提供时不用默认值覆盖。新客户类型仍可在草稿改选 ENTERPRISE。
- 同名比较统一使用 trim 后、区分大小写及重音的精确文本；V65 先 `TRIM(name)` 归一化并检查存量冲突，再把 `name` 改为 `VARCHAR(64) CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_as_cs` 并加唯一索引。会员名称列、应用查询和唯一约束采用同一规则；全局唯一后，运行时不再存在多条同名定义。

### D4 数据模型与迁移（V65，实施再核）

- `customer` 新增：
  - `activity_participation_count INT NOT NULL DEFAULT 0`
  - `no_win_count INT NOT NULL DEFAULT 0`
- `customer` 新增统计字段；导入的不同时间行只在草稿内按本次选新，客户表不保存下单时间或任何源时间字段。
- `customer_membership` 新增：
  - `expires_on DATE NULL`
  - `benefits_saved_amount DECIMAL(18,2) NULL`
  关系到期与金额都随本次保留的最新订单行更新；没有本次行覆盖时保持原值。直接手工加入关系的两字段为 null。
- `membership`：
  - 删除 `benefits_content`（无备份、无兼容读取）。
  - `name` trim 后全局唯一；V65 先归一化/检查存量重名，重名无法自动裁决时迁移明确失败并报告，不静默合并；成功后加 `utf8mb4_0900_as_cs` 列与唯一索引。全局唯一后不再存在运行时多重同名定义，新增/改名冲突返回 409。
- V65 同时删除并重建 `ck_business_audit_target_present`，只额外允许
  `action_code='CUSTOMER_IMPORT' AND target_type='CUSTOMER' AND target_id IS NULL AND success=TRUE`；其余非 GOAL_HOME 的成功空 target 继续拒绝。`AuditAction.CUSTOMER_IMPORT(CUSTOMER,false)`，`AuditAppender` 的 targetRequired 校验和注释同步。
- `customer` 四类外键均改为 `ON UPDATE CASCADE`（真实表：`customer_user`、`customer_task`、`liaison`、`customer_membership`）；这是绑定替换所必需，普通新客户插入不会触发级联。
- 金额以 `BigDecimal`/`DECIMAL(18,2)` 保存，以固定两位十进制字符串返回；不加浮点字段。`expires_on` 是日历日。
- 客户统计字段是对已授权客户可见的基础客户字段，不另设四 bool 分组，也不是导入私有数据；导入写入不是授权旁路。

### D5 Preview / 提交

1. APP 解析、映射、按本次文件内下单时间选新后，把当前包含行的精确字段发送 `POST /api/customers/import/preview`。服务端校验创始人、字段、主键/绑定冲突、会员匹配和 preview 目标状态，返回逐行客户/会员解析和摘要；不写任何表。
2. 用户在草稿中编辑、排除、修改下单时间或绑定；下单时间变化只用于本次文件内重新选新，不参与数据库时间比较。
3. `POST /api/customers/import` 携带显式动作：
   - 新客户：以序号显式 ID 插入；不要求主键替换或级联；
   - 匹配客户：直接更新；
   - 绑定：只要序号空闲、目标客户有效且用户明确选择，就 native UPDATE 替换目标 ID 并触发四类外键级联；
   - 会员：无动作/共享新定义/挂接既有定义/更新关系；三会员字段取当前去重后的同一行。
4. 服务端在事务内复核 preview 目标仍在、序号未占用、会员唯一键/关系未变化。出现目标变化返回 `IMPORT_PREVIEW_STALE`，全单回滚；匹配/绑定行都按本次草稿更新。
5. 成功响应返回安全摘要：创建/更新/绑定/会员定义/会员关系计数；任何校验/冲突失败则全部应用行回滚，不返回部分成功。
6. preview 和提交均要求 `cust edit=mng`；会员定义写入同时要求 `memb edit=mng`。提交在单事务内按稳定顺序锁客户/会员定义/关系，异常回滚。除绑定时由外键级联同步 `customer_id` 外，不新增、删除或修改授权、对接、任务的业务内容；不写订单或导入任务，不重建任何关系行。
7. 导入服务复用现有实体的窄仓储能力（`save`/`findById`/`lockById` 等）和同一组合边界，不调用会各自写成功审计的 `CustomerOperations.create/patch`、`CustomerMembershipService.add/remove` 等现有 create 门面；整次导入只由 `CustomerImportService` 产生一次 `CUSTOMER_IMPORT` 终态审计，避免一条请求多条成功审计。

### D5.1 最小接口契约（IEC）

稳定行标识直接使用原 Excel 的 1-based 行号；不使用签名票据、批次表或 UUID。`serial`、`boundCustomerId` 和金额均为十进制字符串。以下成功响应示例仅列既有 `ApiResponse.data` 内载荷，外层保持 `success/data/error`；失败复用 `ApiError.code/message/fields`，不另建响应格式。

```json
// POST /api/customers/import/preview 请求（只含 included 行）
{
  "rows": [{
    "row": 2,
    "serial": "9223372036854775000",
    "boundCustomerId": null,
    "customer": {
      "name": "客户甲",
      "customerType": "ORDINARY",
      "contactName": "张三",
      "contactPhone": "13800000000",
      "address": "上海市",
      "notes": null,
      "activityParticipationCount": 12,
      "noWinCount": 3
    },
    "membership": {
      "name": "年卡",
      "expiresOn": "2027-12-31",
      "benefitsSavedAmount": "123456789.10"
    }
  }]
}
```

```json
// preview 200 响应（errors 为逐行/逐字段；可为空）
{
  "rows": [{
    "row": 2,
    "serial": "9223372036854775000",
    "customer": {
      "action": "CREATE",
      "targetCustomerId": null,
      "expectedCustomerUpdatedAt": null,
      "errors": []
    },
    "membership": {
      "action": "NEW_DEFINITION",
      "membershipId": null,
      "relationId": null,
      "expectedMembershipUpdatedAt": null,
      "expectedRelationUpdatedAt": null,
      "errors": []
    }
  }],
  "summary": {"rows": 1, "errors": 0}
}
```

```json
// POST /api/customers/import 请求（提交 preview 的显式动作）
{
  "rows": [{
    "row": 2,
    "serial": "9223372036854775000",
    "boundCustomerId": null,
    "customer": {"name": "客户甲", "customerType": "ORDINARY",
      "contactName": "张三", "contactPhone": "13800000000",
      "address": "上海市", "notes": null,
      "activityParticipationCount": 12, "noWinCount": 3},
    "customerAction": "CREATE",
    "expectedCustomerUpdatedAt": null,
    "membership": {"name": "年卡", "expiresOn": "2027-12-31",
      "benefitsSavedAmount": "123456789.10"},
    "membershipAction": "NEW_DEFINITION",
    "targetMembershipId": null,
    "targetRelationId": null,
    "expectedMembershipUpdatedAt": null,
    "expectedRelationUpdatedAt": null
  }]
}
```

- `customerAction` 仅 `CREATE | UPDATE | BIND`；`BIND` 时 `boundCustomerId` 必填，`serial` 必须是目标替换后的新 ID。`membershipAction` 仅 `NONE | NEW_DEFINITION | LINK | UPDATE`；新增定义、挂接和更新三种动作均携带本行到期日/金额，不能只在更新时写入。`LINK/UPDATE` 必须带对应既有目标 id 和 preview 返回的当前版本；`LINK` 尚无关系，`targetRelationId/expectedRelationUpdatedAt` 为 null；`UPDATE` 两者必填。无会员名时只能 `NONE`。
- `expected*UpdatedAt` 只携带 preview 实际读到的既有行 `updatedAt`，格式为带 Z 和三位小数的 UTC 字符串，用于提交时复核；无目标/新建为 null。不新增签名、批次、版本表或乐观锁字段。
- 提交成功 200：`data` 内含 `created/updated/bound/membershipDefinitionsCreated/membershipRelationsAdded/membershipRelationsUpdated` 计数和 `errors:[]`。提交失败 400/409：`success=false,data=null`，`error.code` 为 `VALIDATION_FAILED` 或 `IMPORT_PREVIEW_STALE`，逐行错误放入 `error.fields`，键固定为 `rows.{原Excel行号}.{字段路径}`（例如 `rows.2.customer.contactPhone`），值为安全中文原因；不写任何应用行、不返回完整原文。预览正常返回的 `data.rows[].errors` 仍按行呈现校验问题。响应不包含时间比较或源时间摘要字段。

### D6 审计：一次导入一条批量终态

- 采用固定动作码 `CUSTOMER_IMPORT`，目标类型为 `CUSTOMER`，批量目标不可归并为单客户时 `targetId` 为空；不建批次表、不造 UUID 令牌。
- V65 MUST 删除并重建 `ck_business_audit_target_present`，只额外放行 `action_code='CUSTOMER_IMPORT' AND target_type='CUSTOMER' AND target_id IS NULL AND success=TRUE`；其它非 GOAL_HOME 的成功空 target 继续拒绝。`AuditAction.CUSTOMER_IMPORT(CUSTOMER,false)`，`AuditAppender` 的 targetRequired 注释/校验同步。
- 一次导入请求只追加一条终态审计。成功与业务同事务；失败在原业务事务回滚后由独立事务记录，原 HTTP 错误不被审计失败覆盖。详情白名单只含创建/更新/绑定计数、序号范围和有界摘要，不含姓名、电话、地址、完整草稿、会员金额明细或自由文本。
- 管理端动作筛选/标签补 `CUSTOMER_IMPORT = 客户批量导入`。APP 无审计页，若共享动作枚举在 APP 侧被读取，仅显示同一中文标签。
- `CustomerImportService` 不调用会各自写成功审计的现有 create 门面，复用窄仓储能力和单一事务，保证一次请求只有一个终态审计。

### D7 紧凑草稿与状态色

- 合法文件生成映射草稿，列包含所有要求字段：序号、客户名称、客户类型、联系人、联系电话、客户地址、备注、活动参与次数、未中奖次数、会员名称、会员到期日、权益已省金额、下单时间。行默认 included；首列 X 是唯一排除入口。
- 表格紧凑如 Excel：固定表头、4 logical px 单元格内边距、密集数据字号 14、横向/纵向滚动、点击单元格原地编辑。没有颜色说明列、状态列或常驻图例；颜色语义由单元格 tooltip/语义标签承担。
- 首列图标并排小间距 4 logical px，仅有工具提示和无障碍语义，不显示可见小字。X 点击才排除；序号未匹配时额外显示绑定图标。客户 ID 匹配/绑定整行浅绿，未匹配无特殊底色。
- 会员名称、到期日、权益已省金额三个格子对**同一行**共用一个会员解析状态，必须同色：新定义三格浅黄、自动绑定三格浅蓝、已绑定更新三格浅绿。演示/测试用三行分别命中三种状态，绝不能一行三格异色。**三个会员格颜色优先于整行浅绿**；颜色不能单独表意，tooltip/semantics 说明“新增定义/自动绑定/更新”。行色只覆盖会员三格以外的格。
- 客户类型/备注按 D3 默认和回填；金额列与到期日一起随最新行更新；三个会员格状态同步显示。
- 会员到期日只记录和展示源日期，不因日期已过自动删除关系、屏蔽会员或新增通知、定时任务。
- 页面沿用 `SessionBoundRoute` + `SessionGate`；退出/换账号关闭并丢弃迟到结果。成功清空并刷新列表，显示创建/更新/绑定摘要；失败保留草稿、排除和绑定选择。

### D8 依赖与文件

- APP 使用 `file_selector` 选文件；用纯 Dart ZIP/XML 读取 OOXML 原始单元格文本，不把序号/金额/时间先转 double。新增 APP 文件保持两个：`customer_import.dart`（解析/映射/去重/模型）与 `customer_import_page.dart`（草稿/编辑/预览与提交状态）；解析在 isolate 中执行。
- 服务端新增 `CustomerImportDtos` + `CustomerImportService`；不建导入实体/任务表/仓储。客户/会员实体、现有仓储查询和 DTO 按需最小扩展；迁移一份 V65；重新导出 OpenAPI 并生成客户端。
- 受影响的既有主规格：
  - `backend--customer` 的客户基础/字段裁剪需补统计字段和会员日期/金额；
  - `backend--customer-membership` 的四列关系/投影需改为六列；
  - `backend--membership` 删除权益正文并加唯一名称；
  - `backend--admin-audit-log` 允许批量导入空 target 并记录一次终态，同时完整修改既有客户会员关系审计白名单；
  - `frontend--admin-operation-audit` 增动作标签；
  - `frontend--field-customer-list` 和 `frontend--field-customer-detail` 的会员目录/详情移除权益正文、展示日期/金额；
  - `standard--frontend-visual-style` 的通用操作图标小字需增加唯一、限定的草稿首列例外。
  - `standard--backend-data-access` 没有字段清单变化；一表一文件、迁移和按场景读取边界不变，字段对应由现有 schema contract 测试更新覆盖，不新增无行为 delta。
  仓库没有独立的 `frontend--field-membership` 主规格；会员 APP 展示由客户详情/列表规格承载，不新增同名 capability。
  - 官方 sync 只同步 requirement，不会自动修正 Purpose。实施/归档文档任务需只改 `backend--customer-membership` 与 `backend--membership` 两处已过时的 Purpose 描述（去掉四列/权益正文），不改写历史或无关 Purpose。

## Risks / Trade-offs

- **主键替换**：绑定会改客户主键并触发四类 FK 级联；native UPDATE 后必须清 Hibernate 上下文，禁止实体脏写回旧 ID。冲突一律整单回滚。
- **自增空洞**：InnoDB 原生自增计数器可能因事务回滚留下 ID 空洞；业务行仍全部回滚，不通过运行时 DDL 重置计数器。测试覆盖下一次普通创建 ID 大于所有导入/绑定 ID。
- **原始 OOXML**：直接读原始数值文本比使用 double 更复杂，但这是大整数 ID/金额精度的必要条件。
- **字段删除**：删除 `benefits_content` 不可恢复且无备份；所有读取/审计/前端引用必须同批清除。
- **会员唯一**：V65 唯一约束可能暴露存量重名并阻止迁移；这是明确失败，不静默合并。导入不替用户选择重名定义。
- **审计空目标**：`CUSTOMER_IMPORT` 的 targetId 允许为空，必须由真实批量导入动作使用，不能借空目标掩盖单对象失败。
