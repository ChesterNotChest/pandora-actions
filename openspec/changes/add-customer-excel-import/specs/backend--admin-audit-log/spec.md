# Spec Delta

## MODIFIED Requirements

### Requirement: 系统日志记录成功与失败的业务写入

系统 SHALL 为任一已认证用户在现有业务写接口上成功提交的变更各追加一条审计记录，并 SHALL 为已识别且已认证的写操作失败追加一条失败记录，不按 Web/APP 来源或操作者职位排除。记录 SHALL 包含 UTC 毫秒时刻、真实操作者 id/姓名/职位快照、稳定动作码、目标类型、目标 id（创建失败尚无 id、GOAL_HOME 或客户批量导入时可为空，不得伪造 0/负数）、按需关联、成功标志、失败码/安全原因及操作前后快照。操作者 SHALL 取自认证身份；未认证、无操作者、读取、登录/登出、自动 AI 报告生成/重试 SHALL NOT 记录。一次请求 SHALL 只有一个终态，复合写入 SHALL NOT 拆成重复事件。

#### Scenario: 不同职位和入口的成功写入

- **WHEN** 员工在员工端保存日志、团队长在管理端调整成员、管理员创建人员
- **THEN** 分别产生一条带真实操作者、动作、目标、成功标志与可用结构化详情的记录，不因来源或职位被排除

#### Scenario: 已认证失败写入产生失败记录

- **WHEN** 已认证用户对已识别的业务写接口提交被拒绝的请求（403、400、409 或 500）
- **THEN** 原业务不提交，失败审计在原事务回滚后追加一条 success=false 的记录，带稳定错误码/安全原因与可用详情；原始 HTTP 状态不变

#### Scenario: 读取不产生系统日志

- **WHEN** 用户读取任务、日志、标签、评论、人员、审计或系统信息
- **THEN** 不新增系统日志记录

#### Scenario: 登录、未认证与自动 AI 不产生系统日志

- **WHEN** 未认证请求、登录/登出、读取或自动 AI 报告生成/重试发生
- **THEN** 不新增系统日志记录，也不伪造操作者或系统用户

#### Scenario: 创建失败不伪造目标 id

- **WHEN** 创建类写操作在生成业务 id 前失败，或客户批量导入成功但不存在单一客户目标
- **THEN** 失败创建 targetId 为空；CUSTOMER_IMPORT 成功时 targetType=CUSTOMER、targetId 为空，不写 0/负数/UUID；单客户成功创建仍带真实新 id

## REMOVED Requirements

### Requirement: 客户当前会员关系增删留痕

**Reason**: customer_membership、会员目录和对应增删接口全部退役，不再产生新的会员关系审计；历史记录仍需只读保留。

**Migration**: 删除 CUSTOMER_MEMBERSHIP_ADD/REMOVE 的新写入口与审计构造；历史 action 记录、标签和详情原样只读，不回写或删除。新审计由 CUSTOMER_IMPORT 取代。

## ADDED Requirements

### Requirement: 客户批量导入一次终态审计

系统 SHALL 为客户 Excel 导入使用固定动作码 `CUSTOMER_IMPORT`，目标类型为 `CUSTOMER`，批量目标无单一客户时 targetId SHALL 为空，动作定义 MUST 标记 targetRequired=false。V65 MUST 删除并重建 `ck_business_audit_target_present`，只额外放行 `action_code='CUSTOMER_IMPORT' AND target_type='CUSTOMER' AND target_id IS NULL AND success=TRUE`；其它非 GOAL_HOME 的成功空 target MUST 继续拒绝。一次请求 MUST 只追加一条终态审计，不得按客户拆成多条；成功与业务同事务，失败在原事务回滚后独立追加。详情只含 created/updated/skipped 计数和 Excel 行号范围等有界摘要，不含姓名、联系方式、地址、完整草稿或自由文本。APP/Web 展示同一中文标签“客户批量导入”；历史会员动作标签只读保留。

#### Scenario: 成功导入一条审计

- **WHEN** 一次 CUSTOMER_IMPORT 成功创建、更新和跳过多个客户
- **THEN** 只新增一条成功审计，targetType=CUSTOMER、targetId 为空，详情含 created/updated/skipped 有界计数；不按客户拆成多条；数据库 CHECK 放行

#### Scenario: 其它成功空目标仍拒绝

- **WHEN** 非 CUSTOMER_IMPORT 的成功审计写入 CUSTOMER 空 targetId，或其它非 GOAL_HOME 成功空 target
- **THEN** CHECK/审计入口拒绝，不因批量例外放宽其它动作

#### Scenario: 失败导入独立留痕

- **WHEN** 导入因字段、歧义、预览变化或数据库失败整体回滚
- **THEN** 业务无部分写入；失败审计在原业务回滚后独立追加一条，安全错误码不被审计错误覆盖
