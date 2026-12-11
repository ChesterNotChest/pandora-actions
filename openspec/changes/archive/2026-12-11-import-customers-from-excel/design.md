# Design

## Context

`simplify-customer-membership-model`（A）删除两张会员表，给客户增加 `membershipExpiresOn`、`benefitsReturnedAmount`、`activityParticipationCount`、`noWinCount`，并保留客户投影、四项授权、收回 picker/物理删除和对接时间轴。B 在 A 的最终模型上实现 Excel 导入；当前主规格仍是 A 之前的状态，B 不把当前 main 的旧会员内容机械覆盖到 A 的结果上。

## Goals / Non-Goals

**Goals:**

- V66 只新增只读 `source_order_at`，在六个必需列上完成预览、判新、整行更新/跳过和单事务提交。
- 用 trim 后二进制精确名称匹配，不新增唯一约束；多命中逐行 `CONFLICT`。
- 一次导入一条 `CUSTOMER_IMPORT` 审计，V66 CHECK 只放行该空目标例外。
- APP 提供紧凑草稿、X 排除、唯一匹配浅绿和 X 图标例外。

**Non-Goals:**

- 不重复添加 A 的四个客户字段，不重新引入 membership/customer_membership、`memb`、会员目录/关系页面或会员写审计。
- 不迁移/备份会员数据，不做运行时兼容/回退，不新增订单/导入任务/批次表、UUID 令牌或 SPEC 检查器/CI 脚本。
- 不按序号/ID 绑定，不替换主键，不改外键级联，不新增客户名称唯一约束。
- 不改 PR124 的收回 picker/最早分钟、物理删除语义或客户详情对接时间轴；B 只在 A 的客户详情之外增加列表导入入口。

## Decisions

### D1 V66 数据模型与 A 的边界

- V66（当前规划号，实施再核）只新增 `customer.source_order_at DATETIME(3) NULL`（UTC 毫秒，只读导入元数据）；A 的四个字段、两张会员表 DROP、`memb` 删除和审计 REMOVED 不重复。
- `source_order_at` 只由导入写入，普通 create/PATCH 拒绝；客户名称不加唯一约束，匹配查询使用 `WHERE BINARY TRIM(name) = BINARY :trimmedName`。
- 不建导入实体/任务/批次/订单表；不保存上传文件或原始草稿。

### D2 六必需列与精确解析

- 单 `.xlsx`，≤5 MiB，只读第一个工作表。必需业务列仅：用户名称、会员到期日、会员权益已省金额、活动参与次数、未中奖次数、下单时间。
- 序号、会员备注、收货人、手机号、收货地址、订单编号/交易单号/快递/商品/订单金额/实付/状态/支付状态全部忽略；缺失、为空或非法均不阻止。
- 直接读 OOXML 原始数字文本；金额/次数/时间不先转 double。金额为十进制字符串，最多 16 位整数和 2 位小数；次数非负整数；日期 `DATE`，空为 null；下单时间按 Asia/Shanghai 无时区墙钟解析为 UTC 毫秒。
- 客户名称 trim 后必填≤128 码点；空日期最旧，过期只记录。既有 contact/address 不在导入 DTO，更新不得清空或覆盖。

### D3 同名判新、整行更新和行级冲突

- 同文件按 trim 后精确客户名称分组；组内按 `(membershipExpiresOn, sourceOrderAt)` 选最大：到期日非空大于 null，有效日期取较晚；日期相同取 `sourceOrderAt` 较晚，空时间排前；键相同且全部可导入字段一致时折叠/跳过；键相同但内容不同保留行级冲突，用户可编辑到期日或 X 排除。
- 与库内同名客户比较同一判新键：入参键更大 → 整行更新；更小 → 跳过；相同且内容一致 → 跳过；相同且内容不同 → 行级冲突。库内同名多于一个 → 歧义错误，不任选、不合并、不改 ID。
- 较新整行更新客户可导入字段；不拼接不同源行。所有有效行初始 `included=true`；首列 X 只有点击才排除，可恢复。新客户使用服务端正常 ID、类型普通、备注/联系方式/地址为空；既有 contact/address 不因源列覆盖或清空。
- 类型/备注未主动编辑时请求省略，服务端保留旧值；主动编辑才提交，显式 `notes=null` 清空。同名同键下主动编辑内容不同仍按旧决策判冲突，不为导入方便改判新规则。

### D4 Preview / Commit 与审计

- `POST /api/customers/import/preview` 只读，请求含原 Excel 行号、`sourceOrderAt` 和客户可导入字段；返回 `CREATE|UPDATE|SKIP|CONFLICT`、matchedCustomerId、既有键/updatedAt、逐行错误和摘要。
- `POST /api/customers/import` 在单一事务内重新按名称和判新键复核，使用 `expectedCustomerId/expectedCustomerUpdatedAt` 检查预览目标；任一字段/歧义/同键冲突/预览变化/DB 失败全部回滚。成功返回 created/updated/skipped 和 `skippedRows`；失败复用 `ApiResponse/ApiError`。
- 一次请求只记录一条 `CUSTOMER_IMPORT`：targetType=CUSTOMER、targetId 空；成功同事务，失败独立事务。详情只含计数和行号范围等有界摘要。
- 服务端新增 `CustomerImportDtos` + `CustomerImportService`，复用现有客户仓储和单一事务；不建导入实体/任务表/仓储。
- V66 删除并重建 `ck_business_audit_target_present`，只额外放行 `CUSTOMER_IMPORT+CUSTOMER+null+success`；其它成功空 target 仍拒绝。管理端/APP 中文标签为“客户批量导入”。

### D5 APP 草稿与页面

- A 验收前可独立交付本地入口、选文件、六列解析与只读校验草稿。入口位于客户列表页眉，与「新建客户」并列，仅创始人可见，当前会员入口仍由 A 处理。本地草稿保留原行号与字段错误，可检查解析结果，但不提供预览或入库操作。权限或路由会话变化后丢弃本地结果。A 验收后再接入同名判新、完整编辑草稿、服务端预览/提交、审计和最终验收。

- 仅创始人从客户列表进入导入；选择 `.xlsx`。六必需列缺失/重复才阻止；其它列忽略。
- 草稿列：客户名称、客户类型、备注、会员到期日、权益已返金额、活动参与次数、未中奖次数、下单时间（只读）。不含序号、联系方式/地址或会员名称。
- 单元格点击就地编辑（名称/类型/备注/日期/金额/次数）；4 logical px 内边距、密集字号 14、固定表头、双向滚动。
- 首列只有 X，4 logical px，tooltip/读屏语义，不显示可见小字；所有有效行默认 included，点击才排除。客户名称匹配唯一既有客户时整行浅绿；未匹配无特殊底色；无会员颜色/绑定/目录。
- 行级冲突显示状态和错误；Preview 的 CREATE/UPDATE/SKIP/CONFLICT 与提交摘要一致；失败保留草稿。退出/换账号关闭，迟到结果不显示。
- APP 新增 `customer_import.dart`（解析/判新/模型）和 `customer_import_page.dart`（草稿/编辑/preview/commit），不按字段拆更多文件。

### D6 旧计划归属与衔接

- A 已承接：客户四个字段及投影、customer_user 旧会员列表表述、审计会员关系 REMOVED、role/common、frontend list 去目录保留新建资料、frontend detail 会员字段/四项授权、两个会员能力 REMOVED。
- B 承接：`backend--customer` 的原 `sourceOrderAt 只读`场景独立为 ADDED 只读元数据 requirement；`backend--customer-import` 全部；审计导入 MODIFIED/ADDED；frontend list 在 A 最终 requirement 上加导入；frontend audit 标签；visual style 图标例外。
- B 的 `frontend--field-customer-list` MODIFIED 从 A 的最终文本出发（去目录、保留新建和资料维护），只增加导入；不从当前 main 覆盖 A。B 的审计 MODIFIED 不包含 A 已 REMOVED 的会员关系 requirement。
- 归档同步主规格时，`frontend--field-customer-list` Purpose 第二步改为：`APP 客户列表从我的页进入，承载服务端授权后的客户摘要与创始人的新建、资料维护和 Excel 导入入口，保持既有五个底部栏目以及分页和失败反馈方式。` B 不再重复 A 的 Purpose 变更。
- 保留 PR124 收回 picker/物理删除/对接时间轴；B 不修改 `frontend--field-customer-detail`。

### D7 Preview / Commit / IEC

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

### D8 建议文件与失效边界

- APP 新增两个文件：`customer_import.dart`（解析/判新/模型）、`customer_import_page.dart`（草稿/编辑/preview/commit）；不要按字段拆更多文件。
- 服务端新增 `CustomerImportDtos` + `CustomerImportService`，复用现有客户仓储和单一事务；不建导入实体/任务表/仓储。

## Risks / Trade-offs

- **同名歧义**：无唯一约束时多个同名客户必须逐行报错；用户需清理或改名后重导，不能自动选择。
- **空到期日/过期**：空日期按最旧处理，不等同永久会员；过期日期不触发任何自动副作用。
- **同键内容冲突**：不静默选一行；必须编辑到期日或排除；主动编辑类型/备注后内容不同仍冲突。
- **联系方式保留**：导入 DTO 不含 contact/address，服务端更新必须窄写，避免清空旧值。
- **历史审计**：动作码/标签只读保留，旧会员写端点已不存在；B 只新增 CUSTOMER_IMPORT，不新增会员写入口。
