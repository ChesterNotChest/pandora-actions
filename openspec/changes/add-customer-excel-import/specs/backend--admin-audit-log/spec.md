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
- **THEN** 失败创建的 targetId 为空；批量导入使用 CUSTOMER_IMPORT 且 targetId 为空，不写 0、负数、批次 UUID 或伪造客户 id；单客户成功创建仍带真实新 id

### Requirement: 客户当前会员关系增删留痕

系统 SHALL 为创始人新增或移除客户当前会员关系分别追加一条业务审计，固定动作码 CUSTOMER_MEMBERSHIP_ADD/REMOVE，目标为客户 id；成功与失败均按既有同事务/独立事务合同记录，每次真实请求一条终态。详情白名单只含关系 id、会员 id、名称、到期日、权益已省金额与客户 id，不得含合同编号、资格或权益正文。非创始人、真实引用失败或重复幂等请求 SHALL 记录本次真实结果，且不得产生与结果不符的成功记录或第二条关系。

#### Scenario: 当前会员关系增删留痕
- **WHEN** 创始人成功加入会员甲、再移除会员甲
- **THEN** 分别产生 CUSTOMER_MEMBERSHIP_ADD 与 CUSTOMER_MEMBERSHIP_REMOVE 各一条成功审计，目标为客户 id，详情只含关系/会员标识、名称、到期日、权益已省金额与客户 id，不含合同、资格或权益正文

#### Scenario: 拒绝与幂等不伪造成功
- **WHEN** 员工尝试增删关系，或创始人重复加入已存在组合，或引用不存在
- **THEN** 员工请求与非法引用记录失败审计且不写成功记录；重复加入仍只有一条关系，每次真实请求各记录一条与本次幂等结果一致的审计，不产生第二条关系或成功移除

## ADDED Requirements

### Requirement: 客户批量导入一次终态审计

系统 SHALL 为客户 Excel 导入使用固定动作码 `CUSTOMER_IMPORT`，目标类型为 `CUSTOMER`，批量目标无法归并为单客户时 targetId SHALL 为空，动作定义 MUST 标记 targetRequired=false。V65 MUST 收紧 `ck_business_audit_target_present`：成功空 target 的唯一新增放行组合是 `CUSTOMER_IMPORT + CUSTOMER`，其它非 GOAL_HOME 的成功空 target MUST 继续被拒绝。一次导入请求 MUST 只追加一条终态审计，不得拆成逐客户或逐会员事件。成功审计与导入业务同事务；失败审计在原事务回滚后按既有独立事务合同追加。详情白名单只含创建、更新、绑定、新定义、新关系计数和序号范围等有界安全摘要，MUST NOT 含姓名、电话、地址、完整草稿、会员金额明细或自由文本。APP/Web 展示同一稳定动作码与中文标签“客户批量导入”，不新增批次实体、任务表或 UUID 令牌。

#### Scenario: 成功导入一条审计

- **WHEN** 一次 CUSTOMER_IMPORT 成功创建/更新/绑定多个客户并挂接会员
- **THEN** 只新增一条成功审计，targetType=CUSTOMER、targetId 为空，详情为有界计数和序号摘要；不按客户或会员拆成多条；数据库 CHECK 放行该组合

#### Scenario: 其它成功空目标仍拒绝

- **WHEN** 任一非 CUSTOMER_IMPORT 的成功审计试图写入 CUSTOMER 空 targetId，或写其它非 GOAL_HOME 空 target
- **THEN** 数据库 CHECK 或审计入口拒绝，不因本次批量例外放宽其它动作

#### Scenario: 失败导入独立留痕

- **WHEN** 导入因校验失败或 preview 冲突整体回滚
- **THEN** 业务无部分写入；失败审计在原事务回滚后独立追加一条，带安全错误码/摘要，原始错误不被审计失败覆盖
