# Proposal

## Why

旧计划只做 `.xlsx` 原始结构预览且不导入，已不满足真实 20 列客户导出的使用场景。创始人需要从 APP 客户页把真实文件变成可编辑、可排除、可绑定的紧凑草稿，按同一文件内的最新订单行写入客户、会员和当前关系。

## What Changes

- 客户列表仅向创始人增加「导入」入口；选择单个 `.xlsx`，按映射所需列和下单时间识别，忽略无关订单列，不要求未使用的订单列非空。
- 生成映射后的可编辑草稿，包含客户所有创建字段、客户统计、会员名称/到期日/权益已省金额及下单时间；行默认 `included=true`，首列只有 X 排除入口，点击才排除。下单时间只用于本次文件选新和草稿编辑，不存客户表。
- 序号直接映射为客户主键：新行以序号显式建客户；匹配行更新；绑定既有客户时把目标客户原 ID 替换为序号，真实 `customer_user`、`customer_task`、`liaison`、`customer_membership` 四类外键 ON UPDATE CASCADE，保留授权、对接、任务和会员关系的身份与内容。历史审计快照不回写，冲突整单回滚。
- 序号/金额/次数/时间从 xlsx 原始数字文本精确解析，支持大整数 ID；金额使用十进制字符串 + `DECIMAL(18,2)`，不使用 double 或浮点 round。下单时间仅按文件墙钟用于本次选新和草稿编辑，不持久化。
- 同序号不同订单时间取更晚整行；同时间不同数据或时间缺失在草稿中作为行级冲突，用户编辑时间或排除；完全相同行折叠。客户和会员字段都只取这一行，不保留较早行的会员；去重后的行直接更新/插入。
- 客户新增活动参与次数、未中奖次数；客户会员关系新增日期型到期日、权益已省金额；删除 `membership.benefits_content`；会员名称 TRIM 后按 `utf8mb4_0900_as_cs` 区分大小写/重音全局唯一。客户统计属于现有客户可见字段，不做导入私有权限。
- 增加创始人专用 preview 与单事务 import；preview 不写库，提交按显式动作全有或全无；会员名称无同名时共享创建一条定义，同名且已绑定/未绑定分别绑定或更新，空会员名无会员动作且不删除既有关系。**BREAKING** 删除会员权益正文，旧正文不保留、不兼容读取。
- 一次导入只记录一条 `CUSTOMER_IMPORT` 审计，批量目标 targetId 可空，详情只含计数和有界摘要；数据库 CHECK 只精确放行该动作/目标组合。管理端补统一中文动作标签，不建批次表、UUID 令牌或导入任务。
- 不导入订单表、不保存未映射订单列、不做 OSS 上传、备份、兼容回退、运维系统或额外 SPEC 检查器，不新增底部栏目或顶层路由。

## Capabilities

### New Capabilities

- `backend--customer-import`: 创始人客户导入的只读预览、精确主键/绑定替换、当前文件选新、全有或全无写入与安全摘要。

### Modified Capabilities

- `backend--customer`: 客户统计、客户详情字段裁剪，以及当前会员日期/金额投影。
- `backend--customer-membership`: 当前会员关系扩展到期日、权益已省金额和导入更新语义。
- `backend--membership`: 删除会员权益正文，会员名称 TRIM 后按 case/accent 精确唯一。
- `backend--admin-audit-log`: 允许批量导入以空 targetId 记录一条 `CUSTOMER_IMPORT` 终态审计，并收紧 CHECK 只放行该组合。
- `frontend--admin-operation-audit`: 增加 `CUSTOMER_IMPORT` 的中文动作标签。
- `frontend--field-customer-list`: 真实列映射、精确解析、可编辑草稿、行级冲突、三会员格状态与提交反馈；会员目录移除权益正文。
- `frontend--field-customer-detail`: 当前会员展示到期日与权益已省金额，移除权益正文。
- `standard--frontend-visual-style`: 仅导入草稿首列图标不显示常驻小字，保留 tooltip/语义和命中范围。

## Impact

- APP：新增导入解析/页面两个文件，改客户列表、路由、模型/仓储/API、会员目录与详情；依赖系统文件选择器和纯 Dart OOXML 读取，不引入 OSS。
- 服务端：V65 迁移（客户统计、会员关系日期/金额、删除权益正文、会员名称 TRIM + `utf8mb4_0900_as_cs` 唯一、四类真实外键 CASCADE、审计 CHECK）、客户/会员 DTO 与投影、导入 preview/import 服务、OpenAPI 重新生成。
- 数据：删除权益正文为不可恢复变更；不改写既有审计历史，不重建客户关系行；不新增订单/批次/任务表。
- 业务规则：序号主键、绑定替换、当前文件最新行、三会员格同色优先、默认 included 和行级冲突均已明确，无停工等待项。
