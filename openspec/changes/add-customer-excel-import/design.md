# Design

## Context

当前 `dev` 为 3f57a48f。客户已有授权、对接和任务引用；`membership` 与 `customer_membership` 两表仍存在，`memb` 权限仍登记。真实 Excel 有 20 列，但本轮只使用客户名称、会员到期日、权益已返金额、活动参与次数、未中奖次数和下单时间；序号、会员备注、收货人、手机号、收货地址及其它订单列均无关。

本变更把旧“会员目录/关系/ID 绑定”方案整体替换为单表客户导入，并按 `retire_capabilities` 退役两个会员能力。

## Goals / Non-Goals

**Goals:**

- 删除 `membership` 与 `customer_membership`，把会员日期、返利并入客户；同步撤下 `memb` 权限和所有旧会员写入口。
- 按同名客户的 `(membershipExpiresOn, sourceOrderAt)` 判新，整行创建/更新/跳过，不合并不同源行。
- 新客户使用服务端正常 ID；合法客户名称 trim 后二进制精确匹配，不新增名称唯一约束。
- 只从六个必需列取值；联系方式/地址/无关订单列不读、不校验、不覆盖。
- 创始人 preview 只读、commit 单事务；一次导入只记一条 `CUSTOMER_IMPORT` 审计。

**Non-Goals:**

- 不迁移旧会员定义/关系数据、不备份、不做运行时兼容或回退。
- 不保留会员目录、关系列表、`memb` 权限、会员审计新增写入或会员页面。
- 不按序号/ID 绑定、不替换主键、不改外键级联、不新增客户名称唯一约束。
- 不建订单/导入任务/批次表，不造 UUID 令牌或额外 SPEC 检查器。

## Decisions

### D1 数据模型与一次性退役

V65（当前规划号，实施再核）：
- `customer` 新增：
  - `membership_expires_on DATE NULL`
  - `benefits_returned_amount DECIMAL(18,2) NULL`
  - `activity_participation_count INT NOT NULL DEFAULT 0`
  - `no_win_count INT NOT NULL DEFAULT 0`
  - `source_order_at DATETIME(3) NULL`（UTC 毫秒，只读导入元数据）
- 删除 `customer_membership`、`membership` 两表；旧会员关系/定义数据可弃，不迁入客户、不备份、不保留旧 API 或兼容读取。
- 公共数据模型规范同步移除会员关系的运行时物理删除例外，登记两表的一次性退役；保留 customer_user 的人工/定时收回规则及其它业务历史约束。
- 删除 `role_permission` 中 `memb` 行；`cust` 矩阵保持。
- 重建 `ck_business_audit_target_present`，只额外允许 `CUSTOMER_IMPORT+CUSTOMER+空 targetId+success`；其它成功空 target 继续拒绝。
- 客户名称不加唯一约束。匹配查询使用 `WHERE BINARY TRIM(name) = BINARY :trimmedName`（与文件内 `name.trim()` 精确比较一致）；多个命中返回歧义。
- 客户新字段正常通过 `cust` 权限维护；`sourceOrderAt` 例外为只读，只由导入写入。`can_view_membership` 继续门控 `membershipExpiresOn` 与 `benefitsReturnedAmount`。
- 历史审计记录、动作码和标签只读保留；不新增会员审计写入。

### D2 六必需列与精确解析

- 文件仍为单 `.xlsx`，≤5 MiB，只读第一个工作表。必需业务列仅：
  `用户名称、会员到期日、会员权益已省金额、活动参与次数、未中奖次数、下单时间`。
- 序号、会员备注、收货人、手机号、收货地址、订单编号/交易单号/快递/商品/订单金额/实付/状态/支付状态全部忽略；缺失、为空或非法均不阻止。
- 直接读 OOXML 原始数字文本；金额/次数/时间不先转 double。金额为十进制字符串、最多 16 位整数和 2 位小数；次数非负整数；日期 `DATE`，空为 null；下单时间按 Asia/Shanghai 无时区墙钟解析为 UTC 毫秒，写入 `sourceOrderAt`。
- 客户名称 trim 后必填≤128 码点；到期日过期只记录，不自动失效/通知。金额/次数/日期非法才阻断该行。

### D3 同名判新、整行更新和行级冲突

- 同文件按 trim 后精确客户名称分组；组内按 `(membershipExpiresOn, sourceOrderAt)` 选最大：
  - 到期日非空大于 null；两个有效日期取较晚；
  - 日期相同取 `sourceOrderAt` 较晚；历史数据 sourceOrderAt 为空时排在有效时间前；
  - 键完全相同且全部可导入字段一致：折叠/跳过；
  - 键完全相同但内容不同：逐行冲突，用户可编辑会员到期日或 X 排除；不静默选择、不拼接字段。
- 所有有效行初始 `included=true`；首列 X 只有点击才排除，可恢复。
- 与库内同名客户比较同一判新键：入参键更大 → 整行更新；更小 → 跳过；相同且内容一致 → 跳过；相同且内容不同 → 行级冲突。
- 库内同名客户多于一个 → 歧义错误，不任选、不合并、不改 ID。
- 较新整行更新客户可导入字段；较旧/相同内容跳过；绝不合并不同源行的到期日、金额和统计。

### D4 客户字段与写入边界

- 新客户：服务端正常 ID；`customerType=ORDINARY`、`notes=null`、`contactName/contactPhone/address=null`。
- 既有客户：类型/备注默认保持原值，草稿主动编辑后才提交新值；未编辑时请求省略对应字段。联系方式/电话/地址不在导入 DTO，更新时 MUST NOT 清空或覆盖。
- 导入只写客户名称、类型、备注、会员到期日、返利、两个统计、`sourceOrderAt`；不写授权、对接、任务。
- `sourceOrderAt` 为只读字段，普通客户新建/编辑 DTO 不接受；导入行携带派生值。
- 客户名称不唯一；同名多条是数据歧义，不是合并/改名入口。

### D5 Preview / Commit / IEC

```json
// POST /api/customers/import/preview 请求（只含 included 行）
{"rows":[{
  "row":2,
  "sourceOrderAt":1790814600000,
  "customer":{
    "name":"客户甲","customerType":"ORDINARY","notes":null,
    "membershipExpiresOn":"2027-12-31",
    "benefitsReturnedAmount":"123.45",
    "activityParticipationCount":12,"noWinCount":3
  }
}]}
```

- `row` 为原 Excel 1-based 行号，稳定行标识；不含序号、联系方式、地址、会员名或关系动作。
- `sourceOrderAt` 为只读 UTC 毫秒；`membershipExpiresOn` 可为 null；金额为字符串。
- `customerType`、`notes` 在用户未主动编辑时从请求省略，新建由服务端采用普通/null 默认，更新沿用旧值；主动编辑才提交，显式 `notes=null` 表示清空。相同判新键下按上述默认/保留规则得到的实际可导入字段比较内容。

```json
// preview 200 data
{
  "rows":[{
    "row":2,
    "status":"CREATE|UPDATE|SKIP|CONFLICT",
    "matchedCustomerId":null,
    "existing":{
      "customerType":null,
      "notes":null,
      "membershipExpiresOn":null,
      "sourceOrderAt":null,
      "updatedAt":null
    },
    "errors":[]
  }],
  "summary":{"create":1,"update":0,"skip":0,"conflict":0}
}
```

- Preview 只读；错误放 `rows[].errors`，不写任何表。
- 提交请求在 preview 行上增加 `expectedCustomerId`、`expectedCustomerUpdatedAt`（无匹配为 null）；服务端在事务内重新按名称和判新键复核。
- 成功提交 `data` 返回 `created/updated/skipped` 计数、`skippedRows:[{row,name,reason}]` 和 `errors:[]`；失败复用 `ApiResponse/ApiError`，以 `error.fields[rows.{row}.{field}]` 定位行/字段，不返回完整草稿。
- 提交全有或全无：所有创建/更新应用行在一个事务；任何字段、歧义、同键内容冲突、预览目标变化或 DB 失败全部回滚。跳过行不写。
- `expectedCustomerUpdatedAt` 用于预览目标一致性；不引入签名票据、版本表或新锁字段。

### D6 审计

- `CUSTOMER_IMPORT` 目标类型 `CUSTOMER`，批量无单一客户时 targetId 为空；`AuditAction.CUSTOMER_IMPORT(CUSTOMER,false)`。
- 一次请求只记一条；成功同事务、失败回滚后独立事务。详情只含 created/updated/skipped 计数、行号范围等有界摘要，不含姓名、联系方式、地址、完整草稿或自由文本。
- 仅 V65 CHECK 放行 `CUSTOMER_IMPORT+CUSTOMER+null+success`；其它成功空 target 仍拒绝。
- 历史会员 action 只读显示；删除会员审计新写入口和构造。
- 管理端动作标签补 `CUSTOMER_IMPORT=客户批量导入`；历史 `CUSTOMER_MEMBERSHIP_ADD/REMOVE`/`MEMBERSHIP_*` 标签保留只读。

### D7 APP 草稿与页面

- 仅创始人从客户列表进入导入；选择 `.xlsx`。六必需列缺失/重复才阻止；其它列忽略。
- 草稿列：客户名称、客户类型、备注、会员到期日、权益已返金额、活动参与次数、未中奖次数、下单时间（只读）。不含序号、联系方式/地址或会员名称。
- 单元格点击就地编辑（名称/类型/备注/日期/金额/次数）；4 logical px 内边距、密集字号 14、固定表头、双向滚动。下单时间只读，不得改写。
- 首列只有 X，4 logical px，tooltip/读屏语义，不显示可见小字；所有有效行默认 included，点击才排除。
- 客户名称匹配唯一既有客户时整行浅绿；未匹配无特殊底色；无会员颜色/绑定/目录。
- 行级冲突显示状态和错误；用户可编辑到期日或 X 排除。Preview 的 CREATE/UPDATE/SKIP/CONFLICT 与提交摘要一致；失败保留草稿。
- 客户详情不再有会员关系列表，显示客户会员日期/返利（按 `can_view_membership`），并可手工维护客户字段；四项授权仍保留。
- 旧会员目录入口、页面、API 适配全部移除；会话门/路由边界沿用客户页。

### D8 建议文件与失效边界

- APP 新增两个文件：`customer_import.dart`（解析/判新/模型）、`customer_import_page.dart`（草稿/编辑/preview/commit）；不要按字段拆更多文件。
- 服务端新增 `CustomerImportDtos` + `CustomerImportService`，复用现有客户仓储和单一事务；不建导入实体/任务表/仓储。
- 删除 membership/customer_membership 的 API、DTO、实体、仓储、服务、页面、`memb` 权限和新增审计写入口；历史审计只读。
- 不修改历史归档；不额外造订单、任务、备份、回退或 SPEC 检查器。`.openspec.yaml` 声明 `retire_capabilities: true`，由官方 sync/archive 删除两个会员规格。

## Risks / Trade-offs

- **退役数据不可恢复**：两张会员表直接删除且无备份；历史审计仍可读，但不迁入客户。
- **同名歧义**：无唯一约束时多个同名客户必须逐行报错；用户需清理或改名后重导，不能自动选择。
- **空到期日**：按未知/最旧处理，不等同永久会员；过期日期不触发任何自动副作用。
- **键相同内容冲突**：不静默选一行；必须编辑到期日或排除。
- **联系方式保留**：导入 DTO 不含 contact/address，服务端更新必须窄写，避免把旧值清空。
- **历史审计**：动作码/标签保留只读，但旧会员写端点已不存在，不能从历史记录重新触发写。
