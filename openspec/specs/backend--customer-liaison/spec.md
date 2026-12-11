# backend--customer-liaison Specification

## Purpose

客户对接记录以最小事实保存客户、书写人、对接时间和正文，支持具有客户查看权的人员新增，并通过分页接口供客户详情按时间回看；不引入修改、删除、附件或通知字段。书写人姓名只是读取时对当前用户事实的投影，不是对接记录的作者姓名快照列。

## Requirements

### Requirement: 可查看客户的人员新增对接记录

系统 SHALL 提供 `POST /api/customers/{id}/liaisons`，新增权限完全复用当前客户查看权限：创始人或本人有当前有效 customer_user 的在职人员可新增。请求只接受 liaisonAt（UTC 毫秒时刻）和 content（trim 后 1–4000 Unicode 码点）；authorUserId SHALL 由认证身份写入，不接受客户端作者、姓名、客户或记录标识。服务端 SHALL 在单事务内校验并新增记录，返回既有六字段 LiaisonItem，并沿通用业务审计追加一条 CUSTOMER_LIAISON_CREATE、CUSTOMER 目标的成功记录；失败沿既有失败审计处理。不新增权限资源、通知、修改或删除入口。

#### Scenario: 有效关联人员新增并读取

- **WHEN** 创始人或有当前有效客户授权的员工提交合法对接时刻和正文
- **THEN** 保存所属客户、当前登录作者、UTC 毫秒时刻及 trim 后完整正文，返回六字段记录；随后按原时间倒序分页读到该记录，成功写入只有一条业务审计

#### Scenario: 失权拒绝与认证作者

- **WHEN** 无授权、授权已撤销或到期的人员提交，或有权人员请求夹带 authorUserId 等未知字段
- **THEN** 失权请求沿客户授权语义拒绝且不新增记录；有权请求按既有未知字段处理语义执行，作者始终取当前认证身份，客户端字段不得覆盖，不因曾是作者而取得权限

#### Scenario: 正文与时间校验

- **WHEN** 正文为空白、超过 4000 码点，或 liaisonAt 缺失或不是有效时刻
- **THEN** 返回 VALIDATION_FAILED 并定位相应字段，整条不写；合法多行正文及 4000 码点正文完整保存

### Requirement: 对接记录读取沿用客户详情授权

对接记录读取 SHALL 沿用客户详情现有授权：`cust view=mng` 可读任意存在客户；其他在职人员仅当本人存在当前有效 `customer_user` 关系时可读。无关系按客户详情既有语义拒绝，不新增独立权限资源，不按组织层级、任务审核资格、客户管理范围或书写人身份扩大，不提供跨客户或按用户列举入口。列表与客户详情 MUST 使用同一授权事实和时刻。

#### Scenario: 创始人与普通关联读取

- **WHEN** 创始人无个人关联读取任意客户对接记录，管理员仅凭本人一条有效 `customer_user` 关系读取同一客户
- **THEN** 创始人可读该客户全部记录；管理员只能读其有效关联客户的记录；两者都不因客户管理范围、组织层级、任务审核资格或书写人身份扩大到其它客户

#### Scenario: 授权撤销或到期即时拒绝

- **WHEN** 普通人员的 `customer_user` 关系被人工撤销，或到达 `revoke_at` 后读取对接记录
- **THEN** 读取按客户详情既有失权语义拒绝，不返回记录、总数或客户摘要；清理任务是否已运行不影响结果

#### Scenario: 越权与不存在不泄露

- **WHEN** 无关联员工请求某客户记录，或创始人请求不存在客户的记录
- **THEN** 无关联员工在查客户前按客户详情语义拒绝；创始人得到不存在错误；两种路径都不泄露客户是否存在、隐藏名称或跨客户条目

#### Scenario: 作者身份不授予额外权限

- **WHEN** 某在职人员是某客户对接记录的书写人，但没有该客户当前有效 `customer_user` 关系且不是 `cust view=mng`
- **THEN** 读取该客户对接记录仍按客户详情语义拒绝，不返回记录、总数或客户摘要；书写人身份本身不参与授权

### Requirement: 对接记录最小字段与稳定排序

liaison SHALL 持久化 id、customerId、authorUserId、liaisonAt、content 五项；接口在读取时另投影 authorName，响应共 id、customerId、authorUserId、authorName、liaisonAt、content 六字段；authorName 不是持久化列/快照；MUST NOT 增加作者姓名快照、附件、历史、通知、createdAt/updatedAt/deletedAt。authorUserId SHALL 引用写记录的用户（`app_user.user_id`），作者离职/调动不过滤历史，空名回退用户 ID，且不授予客户查看权。liaisonAt SHALL 为 UTC 毫秒，content SHALL 为完整正文（trim 后 1–4000 码点），顺序 SHALL 为 liaisonAt DESC、id DESC。

#### Scenario: 最小字段往返

- **WHEN** 由某个用户书写一条对接记录并读取列表
- **THEN** 只返回 id、customerId、authorUserId、authorName、liaisonAt、content；authorName 等于当前 `app_user.real_name`，不出现作者姓名快照、附件、历史、通知、创建/更新/删除时间等额外字段或列；liaisonAt 为 UTC `Z` 毫秒

#### Scenario: 作者投影与历史可见性

- **WHEN** 同一客户同页存在多个作者的记录，其中一个作者已离职/停用，一个作者的当前姓名为空白，且某条记录的作者姓名在记录写入后发生变化
- **THEN** 每条记录返回自己的 authorUserId 和当前投影的 authorName；离职作者仍显示姓名、历史记录不被过滤；空白姓名回退为 authorUserId 字符串；姓名变化即时反映在投影中，不读取作者姓名快照，也不按记录逐条请求用户

#### Scenario: 同毫秒排序

- **WHEN** 同一客户存在多条 liaisonAt 相同的记录
- **THEN** 按 id DESC 稳定排序，翻页不重复、不跳过

#### Scenario: 正文完整返回

- **WHEN** 一条记录的正文接近 4000 码点并包含内部换行
- **THEN** 列表返回完整正文，不截断、不转义成 HTML；正文最多 4000 码点的边界由数据合同约束

### Requirement: 客户对接记录只读分页

系统 SHALL 提供 `GET /api/customers/{id}/liaisons` 只读分页查询，使用 `page`、`size`、`items`、`total`、`last` 统一分页约定；默认 size 20、合法范围 1–100；无匹配时 items 为空数组。items 元素 SHALL 含 id、customerId、authorUserId、authorName、liaisonAt、content。查询 MUST NOT 写客户、授权、对接记录或任何其它事实。

#### Scenario: 分页与排序

- **WHEN** 某客户有 21 条记录，分别读取第 0 页和第 1 页
- **THEN** 每页最多 20 条，顺序为 liaisonAt DESC、id DESC；total 为 21，last 正确表示是否还有下一页；每项保留自己的 authorUserId 和 authorName

#### Scenario: 空集合与末页

- **WHEN** 客户没有对接记录，或请求 page*size 已不小于 total
- **THEN** 返回 items 为空数组，page/size 回显实际采用值，total/last 正确；不返回其它客户的记录

#### Scenario: 只读查询

- **WHEN** 读取成功、失败或在没有记录时重复请求
- **THEN** 不新增/修改/删除任何行，不补建授权或客户关系；失败可重试且不留下部分数据
