# Spec Delta

## Purpose

客户对接记录以最小事实保存客户、对接时间和正文，并通过只读分页接口供客户详情按时间回看；不引入维护、删除、作者、附件或通知字段。

## ADDED Requirements

### Requirement: 对接记录读取沿用客户详情授权

对接记录读取 SHALL 沿用客户详情现有授权：`cust view=mng` 可读任意存在客户；其他在职人员仅当本人存在当前有效 `customer_user` 关系时可读。无关系按客户详情既有语义拒绝，不新增独立权限资源，不按组织层级、任务审核资格或客户管理范围扩大，不提供跨客户或按用户列举入口。列表与客户详情 MUST 使用同一授权事实和时刻。

#### Scenario: 创始人与普通关联读取

- **WHEN** 创始人无个人关联读取任意客户对接记录，管理员仅凭本人一条有效 `customer_user` 关系读取同一客户
- **THEN** 创始人可读该客户全部记录；管理员只能读其有效关联客户的记录；两者都不因客户管理范围、组织层级或任务审核资格扩大到其它客户

#### Scenario: 授权撤销或到期即时拒绝

- **WHEN** 普通人员的 `customer_user` 关系被人工撤销，或到达 `revoke_at` 后读取对接记录
- **THEN** 读取按客户详情既有失权语义拒绝，不返回记录、总数或客户摘要；清理任务是否已运行不影响结果

#### Scenario: 越权与不存在不泄露

- **WHEN** 无关联员工请求某客户记录，或创始人请求不存在客户的记录
- **THEN** 无关联员工在查客户前按客户详情语义拒绝；创始人得到不存在错误；两种路径都不泄露客户是否存在、隐藏名称或跨客户条目

### Requirement: 对接记录最小字段与稳定排序

liaison SHALL 提供 id、customerId、liaisonAt、content 四项；业务列只有客户、对接时间和正文，id 仅为技术主键；MUST NOT 增加作者、附件、历史、通知、createdAt、updatedAt、deletedAt 等字段。liaisonAt SHALL 以 UTC 毫秒存储和返回；content SHALL 为完整正文，trim 后 1–4000 个 Unicode 码点。读取顺序 SHALL 为 liaisonAt DESC、id DESC。

#### Scenario: 最小字段往返

- **WHEN** 为客户写入一条对接记录并读取列表
- **THEN** 只返回 id、customerId、liaisonAt、content；不出现作者、附件、历史、通知、创建/更新/删除时间等额外字段；liaisonAt 为 UTC `Z` 毫秒

#### Scenario: 同毫秒排序

- **WHEN** 同一客户存在多条 liaisonAt 相同的记录
- **THEN** 按 id DESC 稳定排序，翻页不重复、不跳过

#### Scenario: 正文完整返回

- **WHEN** 一条记录的正文接近 4000 码点并包含内部换行
- **THEN** 列表返回完整正文，不截断、不转义成 HTML；正文最多 4000 码点的边界由数据合同约束

### Requirement: 客户对接记录只读分页

系统 SHALL 提供 `GET /api/customers/{id}/liaisons` 只读分页查询，使用 `page`、`size`、`items`、`total`、`last` 统一分页约定；默认 size 20、合法范围 1–100；无匹配时 items 为空数组。查询 MUST NOT 写客户、授权、对接记录或任何其它事实。

#### Scenario: 分页与排序

- **WHEN** 某客户有 21 条记录，分别读取第 0 页和第 1 页
- **THEN** 每页最多 20 条，顺序为 liaisonAt DESC、id DESC；total 为 21，last 正确表示是否还有下一页

#### Scenario: 空集合与末页

- **WHEN** 客户没有对接记录，或请求 page*size 已不小于 total
- **THEN** 返回 items 为空数组，page/size 回显实际采用值，total/last 正确；不返回其它客户的记录

#### Scenario: 只读查询

- **WHEN** 读取成功、失败或在没有记录时重复请求
- **THEN** 不新增/修改/删除任何行，不补建授权或客户关系；失败可重试且不留下部分数据
