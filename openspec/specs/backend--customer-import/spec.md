# backend--customer-import Specification

## Purpose

定义管理端 Web 的管理员客户 Excel 导入的只读预览、同名客户判新、整行创建/更新/跳过和原子提交；只处理客户一行字段，不引入会员、绑定、订单、批次或导入任务。

## Requirements

### Requirement: 导入全有或全无

系统 SHALL 提供 `POST /api/customers/import`，仅允许管理员。该仅管理员准入只授予导入写权限，SHALL NOT 授予管理员客户列表/详情/搜索的一般读取权限，也 SHALL NOT 改变客户 `cust` 矩阵或其他客户 API 权限；非导入客户字段维护仍走 `cust`。请求携带 preview 得到的行与 `expectedCustomerId/expectedCustomerUpdatedAt`；服务端 MUST 在单一事务内重新按会员备注映射的客户名称和 `(membershipExpiresOn, sourceOrderAt)` 复核，执行创建、更新或跳过。任一行字段非法、同名歧义、预览目标变化、同日同时间不同内容或数据库失败 MUST 使全部应用行回滚，不得部分成功。旧行跳过不是写入；冲突不是跳过。成功摘要 SHALL 返回 created、updated、skipped 计数和逐行跳过原因；错误沿用既有 `ApiResponse`/`ApiError`。

#### Scenario: 创建、更新和跳过一次提交

- **WHEN** 管理员提交预览一致的多行，分别命中新客户、较新既有客户和较旧既有客户
- **THEN** 同一事务创建新客户、整行更新较新客户、跳过较旧客户；摘要计数和跳过原因为真实结果

#### Scenario: 任一失败整单回滚

- **WHEN** 多行中一行字段非法、同名歧义、预览目标已变、同键内容冲突或数据库失败
- **THEN** 返回 `VALIDATION_FAILED` 或 `IMPORT_PREVIEW_STALE` 并定位行；所有创建/更新均回滚，跳过不留下部分写入

### Requirement: 同名判新与整行更新

客户判新键 SHALL 为 `(membershipExpiresOn, sourceOrderAt)`：到期日较晚者优先；到期日期相同再用 `sourceOrderAt` 较晚者；到期日为空视为未知并排序在所有有效日期之前，sourceOrderAt 为空的历史数据也排在有效时间之前，均不是永久会员。入参键较大时整行更新客户可导入字段，较小时跳过；键相同且全部可导入字段一致时跳过，键相同但内容不同 MUST 返回行级冲突，等待用户修改或排除；MUST NOT 合并不同源行的字段。`sourceOrderAt` 为 UTC 毫秒元数据，只读，不随普通客户编辑改写；到期日过期只记录，不自动失效/通知。

#### Scenario: 到期日优先于下单时间

- **WHEN** 文件行或库内同名客户分别为较晚到期日/较旧下单时间与较早到期日/较新下单时间
- **THEN** 较晚到期日的整行胜出；到期日相同才比较 sourceOrderAt，较晚者更新

#### Scenario: 空到期日与同键冲突

- **WHEN** 到期日为空的行与有日期行比较，或到期日和 sourceOrderAt 都相同但内容不同
- **THEN** 空日期排在前面；同键同内容跳过，同键不同内容返回行级冲突，不静默选择或拼接字段

### Requirement: 客户名称与字段写入边界

导入 SHALL 以「会员备注」映射的客户名称、按 trim 后显式二进制/大小写重音敏感规则匹配唯一客户，且与文件内去重规则一致；「会员名称」/「用户名称」MUST NOT 参与匹配或去重。MUST NOT 增加客户名称唯一约束。新客户使用当前服务端正常 ID 生成，类型默认 PERSONAL（个人）、备注 null、联系方式/电话/地址留空；既有客户名称、联系方式/电话/地址/备注和类型/备注未被草稿主动编辑时保持原值。导入只接受 PERSONAL/ENTERPRISE；ORDINARY 等旧值按现有请求体绑定规则整单拒绝，不逐行解析、不兼容或双写。导入 MUST NOT 因源手机号/收货人/地址无关而清空既有值，也不检查这些源列。除 sourceOrderAt 为导入只读元数据外，客户名称/类型/备注/到期日/返利/统计均通过 `cust` 权限维护；`preview`/`commit` 的仅管理员授权是本条的唯一例外，非导入客户字段维护仍走 `cust`，不改变客户 `cust` 矩阵、其它客户 API 或测试 fixture 的创始人写读权限。

#### Scenario: 新客户默认与既有资料保留

- **WHEN** 新客户导入且源联系人/电话/地址/序号缺失或非法，或既有客户导入同行
- **THEN** 新客户以正常 ID 创建，类型个人（PERSONAL）、备注/联系方式/地址为空；既有客户联系方式、地址、备注保持原值；无关源列不导致行拒绝

#### Scenario: 同名歧义与精确比较

- **WHEN** 库内存在 trim 后同名但大小写/重音不同的客户，或恰好多个同名客户
- **THEN** 大小写/重音按精确规则区分；多个完全同名客户返回逐行歧义，不选择、不合并、不改 ID

#### Scenario: 既有类型与备注主动编辑

- **WHEN** 导入较新同名客户行，分别未编辑类型/备注、主动改为企业并改备注、主动清空备注
- **THEN** 未编辑时请求省略对应字段并保留旧值；主动编辑时仅写入所选类型（PERSONAL/ENTERPRISE）或新备注，显式 notes=null 清空备注；各情况的联系方式、电话和地址均保持原值

#### Scenario: 旧类型字面量沿用现有请求体拒绝

- **WHEN** 管理员调用预览或提交且请求体含 customerType=ORDINARY
- **THEN** 在进入导入服务前沿用现有 DTO/Jackson 枚举绑定失败返回 HTTP 400 `VALIDATION_FAILED` 且 `error.fields.body` 存在；不返回逐行 rows/summary，不创建或更新任何客户，不新增 `rows.<行号>.customerType` 或逐行解析，不兼容或双写

### Requirement: 管理员只读导入预览

系统 SHALL 提供 `POST /api/customers/import/preview`，仅允许管理员。该授权只用于导入预审，不授予客户列表/详情/搜索读取，也不改变 `cust` 读矩阵或其它客户 API 权限。请求只接受已映射、已去重的完整导入行（源行号、名称、类型、备注、到期日、返利、两个统计、合法下单时间推导的 `sourceOrderAt`），MUST NOT 含联系方式/地址或会员名称；`customer.name` MUST 取会员备注，会员名称/用户名称 MUST NOT 参与匹配；空 `sourceOrderAt` 只用于既有历史值比较。服务端按 trim 后精确名称匹配，成功响应的 `data` 仅含 `rows` 与 `summary`；同名多个 MUST 返回歧义。预览 MUST NOT 写业务表、文件或批次。

#### Scenario: 管理员预览创建、更新、跳过和歧义

- **WHEN** 管理员提交含新名称、唯一既有名称、较旧唯一既有名称和重复既有名称的行，名称均由会员备注映射
- **THEN** 分别返回 CREATE、UPDATE、SKIP、CONFLICT 及 matchedCustomerId/既有键/错误；数据库客户、授权、对接和任务均不变化，重复名称不被任选

#### Scenario: 预览结果不扩大客户读取权限

- **WHEN** 管理员提交一条命中唯一既有客户的完整导入行，随后以同一管理员调用客户列表/详情/搜索
- **THEN** 预览成功响应的 `data` 仅含 `rows`/`summary`；`rows[]` 仅含 `row`、`status`、可空 `matchedCustomerId`、可空 `existing`、`errors`，`existing` 仅含 `customerType`、`notes`、`membershipExpiresOn`、`sourceOrderAt`、`updatedAt`，`summary` 仅含 `create`/`update`/`skip`/`conflict` 计数；不含完整客户、名称集合、联系人/电话/地址、授权/created 或可分页结果。客户列表/详情/搜索仍按未改变的 `cust` 读矩阵授权，管理员普通读取仍为 `slf`，导入准入不产生额外读取范围

#### Scenario: 非管理员预览拒绝

- **WHEN** 创始人、员工或仅客户查看者调用预览
- **THEN** 返回 FORBIDDEN，不返回匹配、数量或草稿内容；不写客户、授权、对接或任务，失败审计 MAY 按既有审计规则记录
