## MODIFIED Requirements

### Requirement: 日志读写采用日志资源权限
日志模块 SHALL 根据创建人提供资源归属事实，并引用 `backend--role-permission` 的 `jrnl` 查看和增改配置。非管理员 SHALL 只能写自己的日志；请求中的创建人 SHALL NOT 代替经过认证的操作者身份。

#### Scenario: 查看下级日志
- **WHEN** 配置为自己或下级的操作者读取其他用户日志
- **THEN** 创建人须属于 `backend--role-permission` 定义的当前有效下级；团队长限本人负责团队员工，部门老总限本人负责部门团队长和员工，范围外返回 `FORBIDDEN`

#### Scenario: 非管理员写他人日志
- **WHEN** 非管理员请求创建或改写另一名用户的日志
- **THEN** 按日志增改的自己准则拒绝，不保存原文或触发报告

### Requirement: 日志按下级范围提供只读列表

日志模块 SHALL 提供只读列表 `GET /api/journals/subordinates`，接受可选 `creatorKeyword`（创建人姓名或账号字面子串）、`start`、`end`（业务日期，缺省为当前业务日期及此前九个业务日）、`page`（默认 0）与 `size`（默认 20，1–100）。

集合 SHALL 只包含当前操作者按 `backend--role-permission` 的 `jrnl` 查看准则可见、且创建人不是本人的日志；即管理员覆盖全部创建人，其余职位只覆盖权限规格定义的当前有效下级，不因职位较低而跨组织放行。准则为无查看权时 SHALL 返回权限拒绝。列表 SHALL 逐条包含日志标识、正文、创建人标识、创建人姓名、创建人职位名称与业务日期；分页与 `total` SHALL 使用同一谓词，排序 SHALL 按业务日期倒序并以日志标识兜底。

本接口 SHALL 始终排除本人，仅提供读取，不扩大权限；查看范围沿用现有矩阵（管理员 `mng`，其他职位 `hie`）。

#### Scenario: 上级读到下级日志

- **WHEN** 职位为团队长的操作者请求 `GET /api/journals/subordinates`
- **THEN** 返回其下属在最近十个业务日的日志，按日期倒序，每条带创建人姓名与职位名称

#### Scenario: 本人日志不在该列表

- **WHEN** 操作者本人在同一日期区间有日志，且其下属也有日志
- **THEN** 结果只包含下属日志，本人日志仍通过按创建人查询的既有接口读取

#### Scenario: 无下属职位得到空集合

- **WHEN** 职位为员工的操作者请求该列表
- **THEN** 返回空集合与 `total=0`，不返回权限拒绝

#### Scenario: 日期区间非法

- **WHEN** `start` 晚于 `end` 或日期无法解析
- **THEN** 返回可识别的参数失败，不返回无边界的全部日志

#### Scenario: 无查看权

- **WHEN** 操作者的 `jrnl` 查看准则为不通过
- **THEN** 返回权限拒绝，不返回任何日志
